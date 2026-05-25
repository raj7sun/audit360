public with sharing class Audit360ExportedService {

    @AuraEnabled
    public static String generateCSV(String filterSection, String searchTerm) {
        try {
            // Build dynamic query
            String query = 'SELECT CreatedDate, Section, Action, Display, CreatedBy.Name ' +
                          'FROM SetupAuditTrail ' +
                          'WHERE CreatedDate = LAST_N_DAYS:180 ';

            if (String.isNotBlank(filterSection) && filterSection != 'All') {
                query += 'AND Section = :filterSection ';
            }

            query += 'ORDER BY CreatedDate DESC LIMIT 10000';

            List<SetupAuditTrail> auditRecords = Database.query(query);

            // Generate CSV content with BOM for Excel
            String csvContent = '\uFEFF"Time","Section","Action","Event","User"\n';

            for (SetupAuditTrail rec : auditRecords) {
                String createdDate = rec.CreatedDate != null 
                    ? rec.CreatedDate.format('yyyy-MM-dd HH:mm:ss') 
                    : '';

                String userName = rec.CreatedBy?.Name != null 
                    ? rec.CreatedBy.Name.replace('"', '""') 
                    : 'System';

                String display = String.isNotBlank(rec.Display) 
                    ? rec.Display.replace('"', '""') 
                    : '';

                csvContent += '"' + createdDate + '",' +
                             '"' + (rec.Section != null ? rec.Section : '') + '",' +
                             '"' + (rec.Action != null ? rec.Action : '') + '",' +
                             '"' + display + '",' +
                             '"' + userName + '"\n';
            }

            // Create ContentVersion
            ContentVersion cv = new ContentVersion();
            cv.VersionData = Blob.valueOf(csvContent);
            cv.Title = 'Audit360_Export_' + Datetime.now().format('yyyyMMdd_HHmmss');
            cv.PathOnClient = 'Audit360_Export_' + Datetime.now().format('yyyyMMdd_HHmmss') + '.csv';
            cv.IsMajorVersion = true;

            insert cv;

            // Return ContentDocument Id for download
            ContentVersion insertedCv = [SELECT ContentDocumentId 
                                       FROM ContentVersion 
                                       WHERE Id = :cv.Id LIMIT 1];

            return insertedCv.ContentDocumentId;

        } catch (Exception e) {
            System.debug('=== Export Error ===');
            System.debug(e.getMessage());
            System.debug(e.getStackTraceString());
            
            // Throw user-friendly error
            throw new AuraHandledException('Failed to generate CSV: ' + e.getMessage());
        }
    }
}