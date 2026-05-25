public with sharing class Audit360DashboardController {

    @AuraEnabled(cacheable=true)
    public static Map<String, Object> getKPIData() {

        Map<String, Object> result = new Map<String, Object>();
        
        Integer completed = [SELECT COUNT() FROM AsyncApexJob WHERE Status = 'Completed'];
        Integer failed = [SELECT COUNT() FROM AsyncApexJob WHERE Status = 'Failed'];
        Integer aborted = [SELECT COUNT() FROM AsyncApexJob WHERE Status = 'Aborted'];
        Integer queued = [SELECT COUNT() FROM AsyncApexJob WHERE Status = 'Queued'];

        Decimal successRate = 0;
        Integer total = completed + failed + aborted + queued;
        
        if(total > 0){
            successRate = (Decimal.valueOf(completed) / total) * 100;
        }

        result.put('completed', completed);
        result.put('failed', failed);
        result.put('aborted', aborted);
        result.put('queued', queued);
        result.put('successRate', successRate.setScale(1));

        return result;
    }
}