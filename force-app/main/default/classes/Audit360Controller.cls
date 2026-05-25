public with sharing class Audit360Controller {

    @AuraEnabled(cacheable=true)
    public static List<SetupAuditTrail> getSetupAuditTrail(Integer limitSize) {
        if (limitSize == null) {
            limitSize = 200;
        }
        
        String query = 'SELECT Id, Action, Section, Display, CreatedDate, CreatedById, CreatedBy.Name ' +
                       'FROM SetupAuditTrail ' +
                       'ORDER BY CreatedDate DESC ' +
                       'LIMIT :limitSize';
        
        return Database.query(query);
    }


  @AuraEnabled(cacheable=true)
public static Map<String, Integer> getKPICounts() {
    Map<String, Integer> result = new Map<String, Integer>{
        'total'       => 0,
        'critical'    => 0,
        'high'        => 0,
        'emailAdmin'  => 0
    };

    try {
        // ✅ Total Count
        List<SetupAuditTrail> totalResult = [SELECT Id FROM SetupAuditTrail WHERE CreatedDate = LAST_N_DAYS:30];
        
      //  result.put('total', (Integer)totalResult.get('expr0'));
          result.put('total', totalResult.size());
        
        // Risk calculation on recent records
        List<SetupAuditTrail> recentAudits = [
            SELECT Id, Action, Section, Display, CreatedDate, CreatedBy.Name
            FROM SetupAuditTrail 
            WHERE CreatedDate = LAST_N_DAYS:30
            LIMIT 2000
        ];

        Integer critical = 0;
        Integer high = 0;
        Integer emailAdmin = 0;

        for (SetupAuditTrail audit : recentAudits) {
            String riskLevel = calculateRiskLevel(audit);
            
            if (riskLevel == 'Critical') {
                critical++;
            } else if (riskLevel == 'High') {
                high++;
            }
            
            if (audit.Section == 'Email Admin' || 
                (String.isNotBlank(audit.Display) && audit.Display.containsIgnoreCase('email'))) {
                emailAdmin++;
            }
        }

        result.put('critical', critical);
        result.put('high', high);
        result.put('emailAdmin', emailAdmin);

    } catch (Exception e) {
        System.debug('Error in getKPICounts: ' + e.getMessage());
    }

    return result;
}
    // Helper method - Same logic as in LWC
   private static String calculateRiskLevel(SetupAuditTrail audit) {
    Integer score = 0;

    if (String.isNotBlank(audit.Action)) {
        String actionLower = audit.Action.toLowerCase();
        if (actionLower.contains('delete') || 
            actionLower.contains('permission') || 
            actionLower.contains('change') ||
            actionLower.contains('deactivate')) {
            score += 50;
        }
    }

    if (audit.Section == 'Manage Users') {
        score += 40;
    }

    if (score >= 70) return 'Critical';
    if (score >= 40) return 'High';
    if (score >= 20) return 'Medium';
    return 'Low';
}
}