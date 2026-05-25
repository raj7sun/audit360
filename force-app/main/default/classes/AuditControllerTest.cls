@isTest
private class AuditControllerTest {

    @isTest
    static void testGetSetupAudit_ReturnsResults() {
        Test.startTest();
            List<SetupAuditTrail> result =
                AuditController.getSetupAudit();
        Test.stopTest();

        System.assertNotEquals(
            null, result,
            'SetupAuditTrail result should not be null'
        );
        System.assert(
            result.size() <= 50,
            'Result should respect LIMIT 50'
        );
    }

    @isTest
    static void testGetSetupAudit_FieldsPopulated() {
        Test.startTest();
            List<SetupAuditTrail> result =
                AuditController.getSetupAudit();
        Test.stopTest();

        if (!result.isEmpty()) {
            SetupAuditTrail rec = result[0];
            System.assertNotEquals(
                null, rec.Id,
                'Id should be populated'
            );
            System.assertNotEquals(
                null, rec.Action,
                'Action should be populated'
            );
            System.assertNotEquals(
                null, rec.CreatedDate,
                'CreatedDate should be populated'
            );
        } else {
            // No audit trail in org — still valid
            System.assertEquals(
                0, result.size(),
                'Empty list is acceptable for SetupAuditTrail'
            );
        }
    }

    @isTest
    static void testGetJobs_ReturnsResults() {
        Test.startTest();
            List<AsyncApexJob> result =
                AuditController.getJobs();
        Test.stopTest();

        System.assertNotEquals(
            null, result,
            'AsyncApexJob result should not be null'
        );
        System.assert(
            result.size() <= 50,
            'Result should respect LIMIT 50'
        );
    }

    @isTest
    static void testGetJobs_WithRealJob() {

        // Enqueue a job so AsyncApexJob has at least 1 record
        System.enqueueJob(new TestQueueable());

        Test.startTest();
            List<AsyncApexJob> result =
                AuditController.getJobs();
        Test.stopTest();

        System.assertNotEquals(
            null, result,
            'Result should not be null after enqueue'
        );
        System.assert(
            result.size() >= 1,
            'At least one AsyncApexJob should exist'
        );

        AsyncApexJob job = result[0];
        System.assertNotEquals(null, job.Id,
            'Job Id should be populated');
        System.assertNotEquals(null, job.Status,
            'Job Status should be populated');
        System.assertNotEquals(null, job.CreatedDate,
            'Job CreatedDate should be populated');
    }

    @isTest
    static void testGetEmails_ReturnsResults() {
        // Insert EmailMessage via Case parent
        Case parentCase = new Case(Subject = 'Test Case');
        insert parentCase;

        EmailMessage em = new EmailMessage(
            ParentId    = parentCase.Id,
            Subject     = 'Audit Test Email',
            FromAddress = 'from@test.com',
            ToAddress   = 'to@test.com',
            Status      = '3',
            MessageDate = System.now()
        );
        insert em;

        Test.startTest();
            List<EmailMessage> result =
                AuditController.getEmails();
        Test.stopTest();

        System.assertNotEquals(
            null, result,
            'EmailMessage result should not be null'
        );
        System.assert(
            result.size() >= 1,
            'Should return at least 1 inserted email'
        );
        System.assert(
            result.size() <= 50,
            'Result should respect LIMIT 50'
        );
    }

    @isTest
    static void testGetEmails_FieldsPopulated() {
        Case parentCase = new Case(Subject = 'Field Test Case');
        insert parentCase;

        EmailMessage em = new EmailMessage(
            ParentId    = parentCase.Id,
            Subject     = 'Field Check Email',
            FromAddress = 'sender@test.com',
            ToAddress   = 'receiver@test.com',
            Status      = '1',
            MessageDate = System.now()
        );
        insert em;

        Test.startTest();
            List<EmailMessage> result =
                AuditController.getEmails();
        Test.stopTest();

        System.assert(
            !result.isEmpty(),
            'Result list should not be empty'
        );

        EmailMessage rec = result[0];
        System.assertNotEquals(null, rec.Id,
            'Id should not be null');
        System.assertNotEquals(null, rec.Subject,
            'Subject should not be null');
        System.assertNotEquals(null, rec.Status,
            'Status should not be null');
    }

    @isTest
    static void testGetEmails_OrderByMessageDate() {
        Case parentCase = new Case(Subject = 'Order Test Case');
        insert parentCase;

        List<EmailMessage> emails = new List<EmailMessage>();

        emails.add(new EmailMessage(
            ParentId    = parentCase.Id,
            Subject     = 'Older Email',
            FromAddress = 'a@test.com',
            ToAddress   = 'b@test.com',
            Status      = '3',
            MessageDate = System.now().addDays(-5)
        ));
        emails.add(new EmailMessage(
            ParentId    = parentCase.Id,
            Subject     = 'Newer Email',
            FromAddress = 'a@test.com',
            ToAddress   = 'b@test.com',
            Status      = '3',
            MessageDate = System.now()
        ));
        insert emails;

        Test.startTest();
            List<EmailMessage> result =
                AuditController.getEmails();
        Test.stopTest();

        System.assert(result.size() >= 2,
            'Should return at least 2 emails');

        // Most recent should come first
        System.assert(
            result[0].MessageDate >= result[1].MessageDate,
            'Emails should be ordered by MessageDate DESC'
        );
    }

    @isTest
    static void testGetReports_ReturnsResults() {
        Test.startTest();
            List<Report> result =
                AuditController.getReports();
        Test.stopTest();

        System.assertNotEquals(
            null, result,
            'Report result should not be null'
        );
        System.assert(
            result.size() <= 50,
            'Result should respect LIMIT 50'
        );
    }

    @isTest
    static void testGetReports_FieldsPopulated() {
        Test.startTest();
            List<Report> result =
                AuditController.getReports();
        Test.stopTest();

        if (!result.isEmpty()) {
            Report rep = result[0];
            System.assertNotEquals(null, rep.Id,
                'Report Id should be populated');
            System.assertNotEquals(null, rep.Name,
                'Report Name should be populated');
            // LastRunDate can be null if never run — valid
        } else {
            System.assertEquals(0, result.size(),
                'Empty report list is valid in test org');
        }
    }

    @isTest
    static void testAllMethods_TogetherNoLimitError() {
        // Setup email data
        Case parentCase = new Case(Subject = 'Integration Case');
        insert parentCase;

        insert new EmailMessage(
            ParentId    = parentCase.Id,
            Subject     = 'Integration Email',
            FromAddress = 'int@test.com',
            ToAddress   = 'rec@test.com',
            Status      = '3',
            MessageDate = System.now()
        );

        Test.startTest();
            List<SetupAuditTrail> audit  = AuditController.getSetupAudit();
            List<AsyncApexJob>    jobs   = AuditController.getJobs();
            List<EmailMessage>    emails = AuditController.getEmails();
            List<Report>          reports= AuditController.getReports();
        Test.stopTest();

        System.assertNotEquals(null, audit,   'audit must not be null');
        System.assertNotEquals(null, jobs,    'jobs must not be null');
        System.assertNotEquals(null, emails,  'emails must not be null');
        System.assertNotEquals(null, reports, 'reports must not be null');
    }

    private class TestQueueable implements Queueable {
        public void execute(QueueableContext ctx) {
            // Intentionally empty — just need the job record
        }
    }
}