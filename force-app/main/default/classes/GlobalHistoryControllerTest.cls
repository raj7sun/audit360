@IsTest
private class GlobalHistoryControllerTest {
    @IsTest
    static void getAvailableObjectsReturnsSupportedObjects() {
        List<String> objects = GlobalHistoryController.getAvailableObjects();

        System.assert(objects.contains('Case'), 'Case should be available for field history.');
        System.assert(objects.contains('Account'), 'Account should be available for field history.');
    }

    @IsTest
    static void getInitialDataDefaultsUnsupportedObject() {
        Test.startTest();
        GlobalHistoryController.InitialDataWrapper data =
            GlobalHistoryController.getInitialData(null, null, 'Last 7 days');
        Test.stopTest();

        System.assertNotEquals(null, data, 'Initial data should be returned.');
        System.assertEquals('Case', data.selectedObject, 'Case should be the default selected object.');
        System.assertNotEquals(null, data.objectOptions, 'Object options should be returned.');
        System.assertNotEquals(null, data.fieldOptions, 'Field options should be returned.');
        System.assertNotEquals(null, data.history, 'History list should be returned.');
    }

    @IsTest
    static void getTrackedFieldsHandlesSupportedAndUnsupportedObjects() {
        List<String> caseFields = GlobalHistoryController.getTrackedFieldsForObject('Case');
        List<String> badFields = GlobalHistoryController.getTrackedFieldsForObject('NotARealObject__c');

        System.assertNotEquals(null, caseFields, 'Supported object field list should not be null.');
        System.assertEquals(0, badFields.size(), 'Unsupported object field lookup should safely return no fields.');
    }

    @IsTest
    static void getFieldHistoryBuildsValidQueries() {
        Test.startTest();
        List<GlobalHistoryController.FieldHistoryWrapper> allFields =
            GlobalHistoryController.getFieldHistory('Case', null, 'Last 7 days');
        List<GlobalHistoryController.FieldHistoryWrapper> oneField =
            GlobalHistoryController.getFieldHistory('Case', 'Status', 'Last 30 days');
        Test.stopTest();

        System.assertNotEquals(null, allFields, 'All-fields history response should not be null.');
        System.assertNotEquals(null, oneField, 'Specific-field history response should not be null.');
    }

    @IsTest
    static void getFieldHistoryRejectsUnsupportedObject() {
        try {
            GlobalHistoryController.getFieldHistory('NotARealObject__c', null, 'Last 7 days');
            System.assert(false, 'Unsupported objects should throw.');
        } catch (AuraHandledException e) {
            System.assert(true, 'Expected AuraHandledException.');
        }
    }

    @IsTest
    static void getStatsSummaryReturnsCounts() {
        Map<String, Object> stats = GlobalHistoryController.getStatsSummary('This Year');

        System.assert(stats.containsKey('caseChanges'), 'Case changes count should be present.');
        System.assert(stats.containsKey('accountChanges'), 'Account changes count should be present.');
        System.assert(stats.containsKey('contactChanges'), 'Contact changes count should be present.');
        System.assertEquals(10, stats.get('objectsTracked'), 'Supported object count should match the controller map.');
    }

    @IsTest
    static void getTrackingConfigLogReturnsList() {
        List<GlobalHistoryController.TrackingConfigWrapper> configs =
            GlobalHistoryController.getTrackingConfigLog();

        System.assertNotEquals(null, configs, 'Tracking config response should not be null.');
    }

    @IsTest
    static void exportFieldHistoryCsvReturnsHeader() {
        String csv = GlobalHistoryController.exportFieldHistoryCsv('Case', null, 'Last 7 days');

        System.assert(csv.startsWith('Field,Old Value,New Value,Changed By,Timestamp'), 'CSV should include a header.');
    }

    @IsTest
    static void wrapperConstructorsSetValues() {
        DateTime ts = DateTime.newInstance(2026, 1, 1, 12, 0, 0);

        GlobalHistoryController.FieldHistoryWrapper history =
            new GlobalHistoryController.FieldHistoryWrapper(
                UserInfo.getUserId(),
                'Status',
                'New',
                null,
                'Test User',
                ts
            );
        GlobalHistoryController.TrackingConfigWrapper config =
            new GlobalHistoryController.TrackingConfigWrapper('Case', 'Case', 'Status (1 fields)', true, '1/1/2026');

        System.assertEquals('Status', history.fieldName, 'Field name should be assigned.');
        System.assertEquals('', history.newValue, 'Null new value should be normalized.');
        System.assertEquals('Case', config.objectName, 'Config object name should be assigned.');
        System.assertEquals(true, config.isActive, 'Config active flag should be assigned.');
    }
}
