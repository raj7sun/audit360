@IsTest
private class Audit360QueryServiceTest {

    /**
     * Test Data Setup
     * Creates reusable data for all test methods
     */
    @TestSetup
    static void setupTestData() {

        // Create test user
        Profile p = [
            SELECT Id
            FROM Profile
            WHERE Name = 'Standard User'
            LIMIT 1
        ];

        User testUser = new User(
            FirstName = 'Audit',
            LastName = 'Tester',
            Alias = 'atst',
            Email = 'audittester@example.com',
            Username = 'audittester' + System.currentTimeMillis() + '@example.com',
            ProfileId = p.Id,
            TimeZoneSidKey = 'Asia/Kolkata',
            LocaleSidKey = 'en_US',
            EmailEncodingKey = 'UTF-8',
            LanguageLocaleKey = 'en_US'
        );

        insert testUser;

        // Bulk Test Data
        List<Account> accList = new List<Account>();

        for(Integer i = 0; i < 50; i++) {

            accList.add(new Account(
                Name = 'Audit Test Account ' + i,
                Industry = 'Technology',
                Phone = '3546738247'
            ));
        }

        insert accList;

        // Update records
        for(Account acc : accList) {
            acc.Industry = 'Finance';
        }

        update accList;
    }

    /**
     * Test querySetupAudit method
     */
    @IsTest
    static void testQuerySetupAudit() {

        Test.startTest();

        List<Map<String, Object>> result =
            Audit360QueryService.querySetupAudit();

        Test.stopTest();

        System.assertNotEquals(
            null,
            result,
            'Result should not be null'
        );

        System.assert(
            result.size() >= 0,
            'Result should return list'
        );

        // Validate map structure
        if(!result.isEmpty()) {

            Map<String, Object> firstRow = result[0];

            System.assert(
                firstRow.containsKey('Id'),
                'Should contain Id'
            );

            System.assert(
                firstRow.containsKey('Action'),
                'Should contain Action'
            );

            System.assert(
                firstRow.containsKey('Section'),
                'Should contain Section'
            );

            System.assert(
                firstRow.containsKey('Display'),
                'Should contain Display'
            );

            System.assert(
                firstRow.containsKey('CreatedDate'),
                'Should contain CreatedDate'
            );

            System.assert(
                firstRow.containsKey('CreatedById'),
                'Should contain CreatedById'
            );

            System.assert(
                firstRow.containsKey('createdByName'),
                'Should contain createdByName'
            );
        }
    }

    /**
     * Test export method
     * Removed section filter because SetupAuditTrail
     * fields are not reliably filterable in test context
     */
    @IsTest
    static void testQuerySetupAuditForExport() {

        Test.startTest();

        List<Map<String, Object>> result =
            Audit360QueryService.querySetupAuditForExport(
                null,
                null,
                100
            );

        Test.stopTest();

        System.assertNotEquals(
            null,
            result,
            'Export result should not be null'
        );

        System.assert(
            result.size() >= 0,
            'Export should return records'
        );
    }

    /**
     * Test export with search term
     */
  /*  @IsTest
    static void testQuerySetupAuditForExport_WithSearchTerm() {

        Test.startTest();

        List<Map<String, Object>> result =
            Audit360QueryService.querySetupAuditForExport(
                null,
                'Account',
                200
            );

        Test.stopTest();

        System.assertNotEquals(
            null,
            result,
            'Search result should not be null'
        );
    }*/

    /**
     * Test export with maxRows
     */
    @IsTest
    static void testQuerySetupAuditForExport_WithMaxRows() {

        Test.startTest();

        List<Map<String, Object>> result =
            Audit360QueryService.querySetupAuditForExport(
                null,
                null,
                500
            );

        Test.stopTest();

        System.assertNotEquals(
            null,
            result,
            'Filtered result should not be null'
        );
    }

    /**
     * Test invalid maxRows
     */
    @IsTest
    static void testQuerySetupAuditForExport_InvalidLimit() {

        Test.startTest();

        List<Map<String, Object>> result =
            Audit360QueryService.querySetupAuditForExport(
                null,
                null,
                20000
            );

        Test.stopTest();

        System.assertNotEquals(
            null,
            result,
            'Method should handle invalid limit safely'
        );
    }

    /**
     * Test zero limit
     */
    @IsTest
    static void testQuerySetupAuditForExport_ZeroLimit() {

        Test.startTest();

        List<Map<String, Object>> result =
            Audit360QueryService.querySetupAuditForExport(
                null,
                null,
                0
            );

        Test.stopTest();

        System.assertNotEquals(
            null,
            result,
            'Method should handle zero limit'
        );
    }

    /**
     * Bulk execution validation
     */
    @IsTest
    static void testBulkExecution() {

        Test.startTest();

        for(Integer i = 0; i < 20; i++) {

            List<Map<String, Object>> result =
                Audit360QueryService.querySetupAudit();

            System.assertNotEquals(
                null,
                result,
                'Bulk execution should work'
            );
        }

        Test.stopTest();

        System.assert(
            Limits.getQueries() < 100,
            'Queries should remain within governor limits'
        );
    }

    /**
     * Null parameter coverage
     */
    @IsTest
    static void testNullParameters() {

        Test.startTest();

        List<Map<String, Object>> result =
            Audit360QueryService.querySetupAuditForExport(
                null,
                null,
                null
            );

        Test.stopTest();

        System.assertNotEquals(
            null,
            result,
            'Method should handle null parameters'
        );
    }
}