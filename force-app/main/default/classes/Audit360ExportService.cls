/**
 * Audit360ExportService.cls  — v3
 *
 * FIX 3: CSV now exports ALL filtered rows regardless of current page.
 *        The LWC passes section + searchTerm; Apex re-queries up to 10,000 rows.
 * FIX 1: Date and Time exported as separate columns.
 * FIX 2: CreatedBy.Name exported as "User" column.
 */
public with sharing class Audit360ExportService {

    public class ExportRequest {
        @AuraEnabled public String  section    { get; set; }
        @AuraEnabled public String  searchTerm { get; set; }
        @AuraEnabled public Integer maxRows    { get; set; }
    }

    @AuraEnabled
    public static String generateCSV(ExportRequest request) {

        // FIX 3: query ALL matching rows — not limited to the current page
        List<Map<String, Object>> rows = Audit360QueryService.querySetupAuditForExport(
            request.section,
            request.searchTerm,
            request.maxRows
        );

        return buildCsv(rows);
    }

    private static String buildCsv(List<Map<String, Object>> rows) {
        List<String> lines = new List<String>();

        // FIX 1: separate Date and Time columns
        // FIX 2: User column uses Name
        lines.add('Date,Time,Section,Action,Event (Display),User,Risk');

        for (Map<String, Object> r : rows) {
            DateTime dt = (DateTime) r.get('CreatedDate');

            // FIX 1: split datetime into date + time strings
            String datePart = dt != null ? dt.format('yyyy-MM-dd')  : '';
            String timePart = dt != null ? dt.format('HH:mm')       : '';

            // FIX 2: prefer Name, fall back to Id
            String userName = (String) r.get('createdByName');
            if (String.isBlank(userName)) {
                userName = (String) r.get('CreatedById');
            }

            lines.add(
                csvField(datePart)                    + ',' +
                csvField(timePart)                    + ',' +
                csvField((String) r.get('Section'))   + ',' +
                csvField((String) r.get('Action'))    + ',' +
                csvField((String) r.get('Display'))   + ',' +
                csvField(userName)                    + ',' +
                csvField(Audit360RiskScorer.scoreFromMap(r))
            );
        }

        return String.join(lines, '\n');
    }

    private static String csvField(String val) {
        if (val == null) return '""';
        return '"' + val.replace('"', '""') + '"';
    }
}