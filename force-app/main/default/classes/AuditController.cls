public with sharing class AuditController {

    @AuraEnabled(cacheable=true)
    public static List<SetupAuditTrail> getSetupAudit() {
        return [
            SELECT Id, Action, Section, CreatedDate
            FROM SetupAuditTrail
            ORDER BY CreatedDate DESC
            LIMIT 50
        ];
    }

    @AuraEnabled(cacheable=true)
    public static List<AsyncApexJob> getJobs() {
        return [
            SELECT Id, Status, JobType, CreatedDate
            FROM AsyncApexJob
            ORDER BY CreatedDate DESC
            LIMIT 50
        ];
    }

    @AuraEnabled(cacheable=true)
    public static List<EmailMessage> getEmails() {
        return [
            SELECT Id, Subject, Status, MessageDate
            FROM EmailMessage
            ORDER BY MessageDate DESC
            LIMIT 50
        ];
    }

    @AuraEnabled(cacheable=true)
    public static List<Report> getReports() {
        return [
            SELECT Id, Name, LastRunDate
            FROM Report
            ORDER BY LastRunDate DESC
            LIMIT 50
        ];
    }
}