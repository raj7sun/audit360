public with sharing class FlowExplorerService {
    private static final String API_VERSION = '66.0';
    private static final Integer MAX_JSON_CHARS = 32768;
    private static final Integer SYNC_CHUNK_SIZE = 40;

    public class FlowExplorerException extends Exception {}

    public class FlowRow {
        @AuraEnabled public String flowId;
        @AuraEnabled public String masterLabel;
        @AuraEnabled public String apiName;
        @AuraEnabled public String processType;
        @AuraEnabled public String status;
        @AuraEnabled public Integer versionNumber;
        @AuraEnabled public String lastModifiedDate;
        @AuraEnabled public Integer subflowCount;
        @AuraEnabled public String lastSynced;
        @AuraEnabled public Boolean hasHierarchyData;
    }

    public class SyncResult {
        @AuraEnabled public Boolean success;
        @AuraEnabled public String message;
        @AuraEnabled public String syncedAt;
    }

    public class HierarchyResult {
        @AuraEnabled public List<HierarchyNode> nodes = new List<HierarchyNode>();
        @AuraEnabled public Integer totalFlows = 0;
        @AuraEnabled public Integer totalSubflows = 0;
        @AuraEnabled public Integer maxDepth = 0;
    }

    public class HierarchyNode {
        @AuraEnabled public String flowName;
        @AuraEnabled public String apiName;
        @AuraEnabled public Integer subflowCount = 0;
        @AuraEnabled public List<String> subflowNames = new List<String>();
        @AuraEnabled public Integer depth = 0;
        @AuraEnabled public Boolean isRoot = false;
        @AuraEnabled public String parentFlow;
    }

    private class FlowInfo {
        String flowId;
        String apiName;
        String label;
        String processType;
        String status;
        String latestVersionId;
        Integer versionNumber;
        Datetime lastModifiedDate;
        Set<String> childApiNames = new Set<String>();
    }

    private class ToolingFlow {
        String id;
        String apiName;
        String status;
        Integer versionNumber;
        Datetime lastModifiedDate;
    }

    @AuraEnabled(cacheable=false)
    public static List<FlowRow> getAllFlows() {
        Integer savedHierarchyCount = [SELECT COUNT() FROM Flow_Hierarchy__c];
        List<Flow_Hierarchy__c> savedRows = [
            SELECT Id, Name, Api_Name__c, Process_Type__c, Status_c__c, Version_Number__c,
                   Last_Modified_Date__c, Subflow_Count__c, Last_Synced__c, Full_Hierarchy_JSON__c
            FROM Flow_Hierarchy__c
            WHERE Subflow_Count__c > 0
            ORDER BY Name
            LIMIT 5000
        ];

        if (!savedRows.isEmpty()) {
            List<FlowRow> rows = new List<FlowRow>();
            for (Flow_Hierarchy__c item : savedRows) {
                FlowRow row = new FlowRow();
                row.flowId = item.Id;
                row.masterLabel = item.Name;
                row.apiName = item.Api_Name__c;
                row.processType = item.Process_Type__c;
                row.status = item.Status_c__c;
                row.versionNumber = item.Version_Number__c == null ? null : Integer.valueOf(item.Version_Number__c);
                row.lastModifiedDate = formatDateTime(item.Last_Modified_Date__c);
                row.subflowCount = item.Subflow_Count__c == null ? 0 : Integer.valueOf(item.Subflow_Count__c);
                row.lastSynced = formatDateTime(item.Last_Synced__c);
                row.hasHierarchyData = String.isNotBlank(item.Full_Hierarchy_JSON__c);
                rows.add(row);
            }
            return rows;
        }

        if (savedHierarchyCount > 0) {
            return new List<FlowRow>();
        }

        List<FlowRow> fallbackRows = new List<FlowRow>();
        for (FlowDefinitionView item : [
            SELECT Id, ApiName, Label, ProcessType, IsActive, LastModifiedDate
            FROM FlowDefinitionView
            ORDER BY Label
            LIMIT 5000
        ]) {
            FlowRow row = new FlowRow();
            row.flowId = String.valueOf(item.Id);
            row.masterLabel = item.Label;
            row.apiName = item.ApiName;
            row.processType = item.ProcessType;
            row.status = item.IsActive ? 'Active' : 'Inactive';
            row.versionNumber = null;
            row.lastModifiedDate = formatDateTime(item.LastModifiedDate);
            row.subflowCount = 0;
            row.lastSynced = 'Not synced';
            row.hasHierarchyData = false;
            fallbackRows.add(row);
        }
        return fallbackRows;
    }

    @AuraEnabled
    public static SyncResult syncFlowHierarchy() {
        SyncResult result = new SyncResult();
        List<String> apiNames = new List<String>(loadFlowDefinitions(null).keySet());
        System.enqueueJob(new FlowHierarchySyncJob(apiNames, 0));

        result.success = true;
        result.syncedAt = formatDateTime(System.now());
        result.message = 'Flow hierarchy sync started for ' + apiNames.size() + ' flows. Refresh after a few seconds.';
        return result;
    }

    @AuraEnabled(cacheable=false)
    public static HierarchyResult getHierarchyFromDB(String flowLabel) {
        List<Flow_Hierarchy__c> rows = [
            SELECT Full_Hierarchy_JSON__c
            FROM Flow_Hierarchy__c
            WHERE Name = :flowLabel OR Api_Name__c = :flowLabel
            ORDER BY Last_Synced__c DESC NULLS LAST
            LIMIT 1
        ];

        if (rows.isEmpty() || String.isBlank(rows[0].Full_Hierarchy_JSON__c)) {
            return new HierarchyResult();
        }

        try {
            return (HierarchyResult) JSON.deserialize(rows[0].Full_Hierarchy_JSON__c, HierarchyResult.class);
        } catch (Exception ex) {
            return new HierarchyResult();
        }
    }

    public class FlowHierarchySyncJob implements Queueable, Database.AllowsCallouts {
        private List<String> apiNames;
        private Integer startIndex;

        public FlowHierarchySyncJob(List<String> apiNames, Integer startIndex) {
            this.apiNames = apiNames == null ? new List<String>() : apiNames;
            this.startIndex = startIndex == null ? 0 : startIndex;
        }

        public void execute(QueueableContext context) {
            Integer endIndex = Math.min(startIndex + SYNC_CHUNK_SIZE, apiNames.size());
            Set<String> chunkApiNames = new Set<String>();
            for (Integer i = startIndex; i < endIndex; i++) {
                chunkApiNames.add(apiNames[i]);
            }

            syncFlowSubset(chunkApiNames);

            if (endIndex < apiNames.size()) {
                System.enqueueJob(new FlowHierarchySyncJob(apiNames, endIndex));
            } else {
                System.enqueueJob(new FlowHierarchyRebuildJob());
            }
        }
    }

    public class FlowHierarchyRebuildJob implements Queueable {
        public void execute(QueueableContext context) {
            rebuildHierarchyJsonFromDb();
        }
    }

    private static void syncFlowSubset(Set<String> apiNames) {
        if (apiNames == null || apiNames.isEmpty()) {
            return;
        }

        Datetime syncedAt = System.now();
        Map<String, FlowInfo> allFlowsByApiName = loadFlowDefinitions(null);
        Map<String, FlowInfo> flowsByApiName = loadFlowDefinitions(apiNames);
        Map<String, ToolingFlow> toolingByApiName = fetchToolingFlows();
        Integer metadataErrors = 0;

        for (FlowInfo flow : flowsByApiName.values()) {
            try {
                ToolingFlow tooling = toolingByApiName.get(flow.apiName);
                if (tooling == null) {
                    throw new FlowExplorerException('No tooling flow found for ' + flow.apiName);
                }
                flow.flowId = tooling.id;
                flow.status = tooling.status;
                flow.versionNumber = tooling.versionNumber;
                flow.lastModifiedDate = tooling.lastModifiedDate;
                flow.childApiNames = fetchSubflowsForFlow(tooling.id);
                allFlowsByApiName.get(flow.apiName).childApiNames = flow.childApiNames;
            } catch (Exception ex) {
                metadataErrors++;
            }
        }

        List<Flow_Hierarchy__c> records = new List<Flow_Hierarchy__c>();
        for (FlowInfo flow : flowsByApiName.values()) {
            List<String> childLabels = childLabels(flow, allFlowsByApiName);
            HierarchyResult hierarchy = buildHierarchy(flow.apiName, allFlowsByApiName);
            String hierarchyJson = fitHierarchyJson(hierarchy);

            Flow_Hierarchy__c record = new Flow_Hierarchy__c();
            record.Name = safeName(flow.label);
            record.Api_Name__c = flow.apiName;
            record.Process_Type__c = flow.processType;
            record.Status_c__c = normalizeStatus(flow.status);
            record.Version_Number__c = flow.versionNumber;
            record.Last_Modified_Date__c = flow.lastModifiedDate;
            record.Subflow_Names__c = String.join(childLabels, ', ');
            record.Subflow_Count__c = childLabels.size();
            record.Paren_Flow__c = firstParentLabel(flow.apiName, allFlowsByApiName);
            record.Depth__c = record.Paren_Flow__c == null ? 0 : 1;
            record.Is_Root__c = record.Paren_Flow__c == null;
            record.Root_Flow_Name__c = record.Is_Root__c ? flow.label : record.Paren_Flow__c;
            record.Full_Hierarchy_JSON__c = hierarchyJson;
            record.Last_Synced__c = syncedAt;
            record.Sync_Status__c = metadataErrors == 0 ? 'Success' : 'Partial';
            records.add(record);
        }

        if (!records.isEmpty()) {
            upsert records Flow_Hierarchy__c.Fields.Api_Name__c;
        }
    }

    private static void rebuildHierarchyJsonFromDb() {
        List<Flow_Hierarchy__c> rows = [
            SELECT Id, Name, Api_Name__c, Subflow_Names__c
            FROM Flow_Hierarchy__c
            ORDER BY Name
            LIMIT 5000
        ];

        Map<String, Flow_Hierarchy__c> byApiOrName = new Map<String, Flow_Hierarchy__c>();
        for (Flow_Hierarchy__c row : rows) {
            if (String.isNotBlank(row.Api_Name__c)) {
                byApiOrName.put(row.Api_Name__c, row);
            }
            byApiOrName.put(row.Name, row);
        }

        List<Flow_Hierarchy__c> updates = new List<Flow_Hierarchy__c>();
        for (Flow_Hierarchy__c row : rows) {
            HierarchyResult hierarchy = buildDbHierarchy(row, byApiOrName);
            List<String> childNames = splitChildNames(row.Subflow_Names__c);

            updates.add(new Flow_Hierarchy__c(
                Id = row.Id,
                Subflow_Count__c = childNames.size(),
                Full_Hierarchy_JSON__c = fitHierarchyJson(hierarchy)
            ));
        }

        if (!updates.isEmpty()) {
            update updates;
        }
    }

    private static HierarchyResult buildDbHierarchy(Flow_Hierarchy__c root, Map<String, Flow_Hierarchy__c> byApiOrName) {
        HierarchyResult result = new HierarchyResult();
        addDbHierarchyNode(root, null, 0, true, new Set<Id>(), byApiOrName, result);
        result.totalFlows = result.nodes.size();
        return result;
    }

    private static void addDbHierarchyNode(
        Flow_Hierarchy__c row,
        String parentName,
        Integer depth,
        Boolean isRoot,
        Set<Id> visited,
        Map<String, Flow_Hierarchy__c> byApiOrName,
        HierarchyResult result
    ) {
        if (row == null || visited.contains(row.Id)) {
            return;
        }

        visited.add(row.Id);
        List<String> childNames = splitChildNames(row.Subflow_Names__c);

        HierarchyNode node = new HierarchyNode();
        node.flowName = row.Name;
        node.apiName = row.Api_Name__c;
        node.parentFlow = parentName;
        node.depth = depth;
        node.isRoot = isRoot;
        node.subflowNames = childNames;
        node.subflowCount = childNames.size();
        result.nodes.add(node);
        result.totalSubflows += node.subflowCount;
        result.maxDepth = Math.max(result.maxDepth, depth);

        for (String childName : childNames) {
            addDbHierarchyNode(byApiOrName.get(childName), row.Name, depth + 1, false, visited, byApiOrName, result);
        }
    }

    private static List<String> splitChildNames(String value) {
        List<String> names = new List<String>();
        if (String.isBlank(value)) {
            return names;
        }

        for (String item : value.split(',')) {
            String name = item == null ? null : item.trim();
            if (String.isNotBlank(name)) {
                names.add(name);
            }
        }
        return names;
    }

    private static Map<String, FlowInfo> loadFlowDefinitions(Set<String> apiNameFilter) {
        Map<String, FlowInfo> flowsByApiName = new Map<String, FlowInfo>();
        String query =
            'SELECT Id, ApiName, Label, ProcessType, IsActive, LatestVersionId, LastModifiedDate ' +
            'FROM FlowDefinitionView';
        if (apiNameFilter != null && !apiNameFilter.isEmpty()) {
            query += ' WHERE ApiName IN :apiNameFilter';
        }
        query += ' ORDER BY Label LIMIT 5000';

        for (FlowDefinitionView item : Database.query(query)) {
            FlowInfo info = new FlowInfo();
            info.flowId = String.valueOf(item.Id);
            info.apiName = item.ApiName;
            info.label = item.Label;
            info.processType = item.ProcessType;
            info.status = item.IsActive ? 'Active' : 'Inactive';
            info.latestVersionId = item.LatestVersionId;
            info.lastModifiedDate = item.LastModifiedDate;
            flowsByApiName.put(info.apiName, info);
        }
        return flowsByApiName;
    }

    private static Map<String, ToolingFlow> fetchToolingFlows() {
        Map<String, ToolingFlow> flowsByApiName = new Map<String, ToolingFlow>();
        String query = 'SELECT Id, Definition.DeveloperName, VersionNumber, Status, LastModifiedDate FROM Flow ORDER BY VersionNumber DESC';
        Map<String, Object> response = toolingGet('/tooling/query/?q=' + EncodingUtil.urlEncode(query, 'UTF-8'));
        List<Object> records = (List<Object>) response.get('records');
        if (records == null) {
            return flowsByApiName;
        }

        for (Object item : records) {
            Map<String, Object> record = (Map<String, Object>) item;
            Map<String, Object> definition = (Map<String, Object>) record.get('Definition');
            String apiName = definition == null ? null : (String) definition.get('DeveloperName');
            if (String.isBlank(apiName) || flowsByApiName.containsKey(apiName)) {
                continue;
            }

            ToolingFlow flow = new ToolingFlow();
            flow.id = (String) record.get('Id');
            flow.apiName = apiName;
            flow.status = normalizeStatus((String) record.get('Status'));
            flow.versionNumber = parseInteger(record.get('VersionNumber'));
            flow.lastModifiedDate = parseDatetime(record.get('LastModifiedDate'));
            flowsByApiName.put(apiName, flow);
        }
        return flowsByApiName;
    }

    private static Set<String> fetchSubflowsForFlow(String toolingFlowId) {
        Set<String> subflows = new Set<String>();
        if (String.isBlank(toolingFlowId)) {
            return subflows;
        }

        Map<String, Object> response = toolingGet('/tooling/sobjects/Flow/' + EncodingUtil.urlEncode(toolingFlowId, 'UTF-8'));
        Object metadata = response.get('Metadata');
        collectSubflowNames(metadata, subflows);
        return subflows;
    }

    private static void collectSubflowNames(Object value, Set<String> subflows) {
        if (value instanceof Map<String, Object>) {
            Map<String, Object> mapValue = (Map<String, Object>) value;
            for (String key : mapValue.keySet()) {
                Object childValue = mapValue.get(key);
                String lowerKey = key == null ? '' : key.toLowerCase();
                if ((lowerKey == 'flowname' || lowerKey == 'subflowname') && childValue instanceof String) {
                    String subflowName = (String) childValue;
                    if (String.isNotBlank(subflowName)) {
                        subflows.add(subflowName);
                    }
                }
                collectSubflowNames(childValue, subflows);
            }
        } else if (value instanceof List<Object>) {
            for (Object childValue : (List<Object>) value) {
                collectSubflowNames(childValue, subflows);
            }
        }
    }

    private static HierarchyResult buildHierarchy(String rootApiName, Map<String, FlowInfo> flowsByApiName) {
        HierarchyResult result = new HierarchyResult();
        addHierarchyNode(rootApiName, null, 0, true, new Set<String>(), flowsByApiName, result);
        result.totalFlows = result.nodes.size();
        return result;
    }

    private static String fitHierarchyJson(HierarchyResult hierarchy) {
        String jsonValue = JSON.serialize(hierarchy);
        if (jsonValue == null || jsonValue.length() <= MAX_JSON_CHARS) {
            return jsonValue;
        }

        HierarchyResult compact = new HierarchyResult();
        if (!hierarchy.nodes.isEmpty()) {
            compact.nodes.add(hierarchy.nodes[0]);
        }
        compact.totalFlows = hierarchy.totalFlows;
        compact.totalSubflows = hierarchy.totalSubflows;
        compact.maxDepth = hierarchy.maxDepth;
        return JSON.serialize(compact);
    }

    private static void addHierarchyNode(
        String apiName,
        String parentLabel,
        Integer depth,
        Boolean isRoot,
        Set<String> visited,
        Map<String, FlowInfo> flowsByApiName,
        HierarchyResult result
    ) {
        FlowInfo flow = flowsByApiName.get(apiName);
        if (flow == null || visited.contains(apiName)) {
            return;
        }

        visited.add(apiName);
        HierarchyNode node = new HierarchyNode();
        node.flowName = flow.label;
        node.apiName = flow.apiName;
        node.depth = depth;
        node.isRoot = isRoot;
        node.parentFlow = parentLabel;
        node.subflowNames = childLabels(flow, flowsByApiName);
        node.subflowCount = node.subflowNames.size();
        result.nodes.add(node);
        result.totalSubflows += node.subflowCount;
        result.maxDepth = Math.max(result.maxDepth, depth);

        for (String childApiName : flow.childApiNames) {
            addHierarchyNode(childApiName, flow.label, depth + 1, false, visited, flowsByApiName, result);
        }
    }

    private static List<String> childLabels(FlowInfo flow, Map<String, FlowInfo> flowsByApiName) {
        List<String> labels = new List<String>();
        for (String childApiName : flow.childApiNames) {
            FlowInfo child = flowsByApiName.get(childApiName);
            labels.add(child == null ? childApiName : child.label);
        }
        labels.sort();
        return labels;
    }

    private static String firstParentLabel(String childApiName, Map<String, FlowInfo> flowsByApiName) {
        for (FlowInfo possibleParent : flowsByApiName.values()) {
            if (possibleParent.childApiNames.contains(childApiName)) {
                return possibleParent.label;
            }
        }
        return null;
    }

    private static Map<String, Object> toolingGet(String path) {
        HttpRequest request = new HttpRequest();
        request.setMethod('GET');
        request.setTimeout(120000);
        request.setEndpoint(URL.getOrgDomainUrl().toExternalForm() + '/services/data/v' + API_VERSION + path);
        request.setHeader('Authorization', 'Bearer ' + UserInfo.getSessionId());
        request.setHeader('Content-Type', 'application/json');

        HttpResponse response = new Http().send(request);
        if (response.getStatusCode() < 200 || response.getStatusCode() >= 300) {
            throw new FlowExplorerException('Tooling API failed: ' + response.getStatusCode() + ' ' + response.getBody());
        }
        return (Map<String, Object>) JSON.deserializeUntyped(response.getBody());
    }

    private static String normalizeStatus(String status) {
        if (status == 'Draft' || status == 'InvalidDraft' || status == 'UnderReview') {
            return 'Draft';
        }
        if (status == 'Active') {
            return 'Active';
        }
        return 'Inactive';
    }

    private static Integer parseInteger(Object value) {
        if (value == null) {
            return null;
        }
        if (value instanceof Integer) {
            return (Integer) value;
        }
        if (value instanceof Long) {
            return Integer.valueOf((Long) value);
        }
        if (value instanceof Decimal) {
            return ((Decimal) value).intValue();
        }
        return Integer.valueOf(String.valueOf(value));
    }

    private static Datetime parseDatetime(Object value) {
        if (value == null) {
            return null;
        }
        return (Datetime) JSON.deserialize('"' + String.valueOf(value) + '"', Datetime.class);
    }

    private static String formatDateTime(Datetime value) {
        return value == null ? null : value.format();
    }

    private static String safeName(String value) {
        String nameValue = String.isBlank(value) ? 'Unnamed Flow' : value;
        return nameValue.length() > 80 ? nameValue.substring(0, 80) : nameValue;
    }
}
