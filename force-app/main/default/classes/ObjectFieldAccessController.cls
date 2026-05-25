public with sharing class ObjectFieldAccessController {
    
    /*
==================================================
GET ALL OBJECTS
==================================================
*/
   @AuraEnabled(cacheable=true)
public static List<Map<String, String>> getAllObjects() {

    List<Map<String, String>> objectList =
        new List<Map<String, String>>();

    Map<String, Schema.SObjectType> globalMap =
        Schema.getGlobalDescribe();

    List<String> sortedLabels =
        new List<String>();

    Map<String, String> labelToApi =
        new Map<String, String>();

    for(String objApiName : globalMap.keySet()) {

        Schema.DescribeSObjectResult describeObj =
            globalMap.get(objApiName).getDescribe();

        String label =
            describeObj.getLabel();

        sortedLabels.add(label);

        labelToApi.put(
            label,
            objApiName
        );
    }

    sortedLabels.sort();

    for(String label : sortedLabels) {

        objectList.add(
            new Map<String, String>{
                'label' => label,
                'apiName' => labelToApi.get(label)
            }
        );
    }

    return objectList;
}
    
    /*
==================================================
GET OBJECT FIELDS
==================================================
*/
    @AuraEnabled(cacheable=true)
    public static List<FieldWrapper> getObjectFields(String objectName) {    
        List<FieldWrapper> fieldList = new List<FieldWrapper>();
        
        // CHECK OBJECT NAME
        if(String.isBlank(objectName)) {
            System.debug('Object Name is Blank');
            return fieldList;
        }
        
        // GET OBJECT
        Schema.SObjectType objType =  Schema.getGlobalDescribe().get(objectName);    
        if(objType == null) {
            System.debug('Invalid Object Name : ' + objectName);
            return fieldList;
        }
        
        // GET ALL FIELDS
        Map<String, Schema.SObjectField> fieldMap = objType.getDescribe().fields.getMap();
        
        for(String fieldApiName : fieldMap.keySet()) {        
            Schema.DescribeFieldResult dfr = fieldMap.get(fieldApiName).getDescribe();
            
            FieldWrapper fw = new FieldWrapper();        
            fw.label   = dfr.getLabel();
            fw.apiName = dfr.getName();
            fw.type    = String.valueOf(dfr.getType());        
            fieldList.add(fw);
            
        }
        fieldList.sort();    
        return fieldList;
    }
    
    /*
==================================================
GET RECORD TYPE PICKLIST VALUES
==================================================
*/
    @AuraEnabled(cacheable=true)
    public static List<RecordTypePicklistWrapper> getRecordTypePicklistValues(
        String objectName,
        String fieldName
    ) {
        
        List<RecordTypePicklistWrapper> finalList =
            new List<RecordTypePicklistWrapper>();
        
        /*
==========================================
GET ALL FIELD VALUES
==========================================
*/
        
        List<String> allValues =
            new List<String>();
        
        Schema.DescribeFieldResult dfr =
            Schema.getGlobalDescribe()
            .get(objectName)
            .getDescribe()
            .fields
            .getMap()
            .get(fieldName)
            .getDescribe();
        
        for(Schema.PicklistEntry pe :
            dfr.getPicklistValues()) {
                
                allValues.add(pe.getValue());
            }
        
        /*
==========================================
GET RECORD TYPES
==========================================
*/
        
        List<RecordType> rtList = [
            SELECT Id,
            Name,
            DeveloperName
            FROM RecordType
            WHERE SobjectType = :objectName
            AND IsActive = true
        ];
        
        for(RecordType rt : rtList) {
            
            // OBJECT + FIELD + RECORD TYPE
            
            String objectApiName = objectName;
            String fieldApiName = fieldName;
            String recordTypeDevName = rt.DeveloperName;
            
            /*
==========================================
RECORD TYPE ID
==========================================
*/
            
            Id recordTypeId = Schema.getGlobalDescribe()
                .get(objectApiName)
                .getDescribe()
                .getRecordTypeInfosByDeveloperName()
                .get(recordTypeDevName)
                .getRecordTypeId();
            
            /*
==========================================
GET PICKLIST VALUES
==========================================
*/
            
            ConnectApi.PicklistValuesCollection allPicklists =
                ConnectApi.RecordUi.getPicklistValuesByRecordType(
                    objectApiName,
                    recordTypeId
                );
            
            Map<String, ConnectApi.PicklistValues> picklistFieldsMap =
                allPicklists.picklistFieldValues;
            
            Map<String, String> recordTypePicklistMap =
                new Map<String, String>();
            
            List<String> selectedValues =
                new List<String>();
            
            List<String> unselectedValues =
                new List<String>();
            
            if(picklistFieldsMap.containsKey(fieldApiName)) {
                
                ConnectApi.PicklistValues targetPicklist =
                    picklistFieldsMap.get(fieldApiName);
                
                for(ConnectApi.PicklistValue entry :
                    targetPicklist.values) {
                        
                        recordTypePicklistMap.put(
                            entry.label,
                            entry.value
                        );
                        
                        selectedValues.add(entry.value);
                    }
            }
            
            /*
==========================================
UNSELECTED VALUES
==========================================
*/
            
            for(String val : allValues) {
                
                if(!selectedValues.contains(val)) {
                    unselectedValues.add(val);
                }
            }
            
            /*
==========================================
WRAPPER
==========================================
*/
            
            RecordTypePicklistWrapper wrap =
                new RecordTypePicklistWrapper();
            
            wrap.recordTypeName = rt.Name;
            wrap.selectedValues = selectedValues;
            wrap.unselectedValues = unselectedValues;
            wrap.totalValues = allValues.size();
            wrap.selectedCount = selectedValues.size();
            wrap.unselectedCount = unselectedValues.size();
            
            finalList.add(wrap);
            
            /*
==========================================
DEBUG
==========================================
*/
            
            System.debug(
                '--- Filtered Picklist Mapping for Record Type: '
                + recordTypeDevName +
                ' ---'
            );
            
            System.debug(
                JSON.serializePretty(recordTypePicklistMap)
            );
        }
        
        return finalList;
    }
    
    /*
==================================================
GET PERMISSION SETS
==================================================
*/
  @AuraEnabled(cacheable=true)
public static List<String> getPermissionSets(
    String objectName,
    String fieldName
) {
    List<String> psList = new List<String>();
    
    if(String.isBlank(objectName) || String.isBlank(fieldName)) {
        return psList;
    }
    
    String fullField = objectName + '.' + fieldName;
    
    // Parent.Profile.Name fetches the Profile name for profile-bound permission sets
    List<FieldPermissions> perms = [
        SELECT Parent.Label, 
               Parent.IsOwnedByProfile,
               Parent.Profile.Name, 
               PermissionsRead, 
               PermissionsEdit
        FROM FieldPermissions
        WHERE Field = :fullField
    ];
    
    for(FieldPermissions fp : perms) {
        String access = '';
        
        if(fp.PermissionsEdit) {
            access = 'Read/Edit';
        } else if(fp.PermissionsRead) {
            access = 'Read Only';
        }
        
        if(String.isNotBlank(access)) {
            String displayName = '';
            
            // Check if this record belongs to a Profile or a standard Permission Set
            if(fp.Parent.IsOwnedByProfile && fp.Parent.Profile != null) {
                displayName = fp.Parent.Profile.Name + ' (Profile)';
            } else {
                displayName = fp.Parent.Label + ' (Permission Set)';
            }
            
            psList.add(displayName + ' - ' + access);
        }
    }
    
    return psList;
}

    /*
==================================================
WRAPPERS
==================================================
*/
    
    public class FieldWrapper
        implements Comparable {
            
            @AuraEnabled
            public String label;
            
            @AuraEnabled
            public String apiName;
            
            @AuraEnabled
            public String type;
            
            public Integer compareTo(Object obj) {
                
                FieldWrapper other =
                    (FieldWrapper)obj;
                
                return label.compareTo(other.label);
            }
        }
    
    public class RecordTypePicklistWrapper {
        
        @AuraEnabled
        public String recordTypeName;
        
        @AuraEnabled
        public List<String> selectedValues;
        
        @AuraEnabled
        public List<String> unselectedValues;
        
        @AuraEnabled
        public Integer totalValues;
        
        @AuraEnabled
        public Integer selectedCount;
        
        @AuraEnabled
        public Integer unselectedCount;
    }
}