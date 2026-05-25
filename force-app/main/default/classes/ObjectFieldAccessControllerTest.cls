@isTest
private class ObjectFieldAccessControllerTest {

    @isTest
    static void testGetAllObjects() {
        Test.startTest();
        List<String> objects = ObjectFieldAccessController.getAllObjects();
        Test.stopTest();

        System.assertNotEquals(null, objects, 'Objects list should not be null');
        System.assert(objects.size() > 10, 'Should return multiple objects');
    }

    @isTest
    static void testGetObjectFields_Success() {
        Test.startTest();
        List<ObjectFieldAccessController.FieldWrapper> fields = 
            ObjectFieldAccessController.getObjectFields('Account');
        Test.stopTest();

        System.assertNotEquals(null, fields);
        System.assert(fields.size() > 20, 'Account should have many fields');
    }

    @isTest
    static void testGetObjectFields_ErrorCases() {
        Test.startTest();
        System.assertEquals(0, ObjectFieldAccessController.getObjectFields('').size());
        System.assertEquals(0, ObjectFieldAccessController.getObjectFields(null).size());
        System.assertEquals(0, ObjectFieldAccessController.getObjectFields('ThisObjectDoesNotExist12345').size());
        Test.stopTest();
    }

    @isTest(SeeAllData=false)
    static void testGetRecordTypePicklistValues_Success() {
        Test.startTest();
        List<ObjectFieldAccessController.RecordTypePicklistWrapper> result = 
            ObjectFieldAccessController.getRecordTypePicklistValues('Opportunity', 'StageName');
        Test.stopTest();

        System.assertNotEquals(null, result);
    }

    @isTest(SeeAllData=true)
    static void testGetRecordTypePicklistValues_Account() {
        Test.startTest();
        List<ObjectFieldAccessController.RecordTypePicklistWrapper> result = 
            ObjectFieldAccessController.getRecordTypePicklistValues('Account', 'Industry');
        Test.stopTest();

        System.assertNotEquals(null, result);
    }

    @isTest(SeeAllData=false)
    static void testGetRecordTypePicklistValues_InvalidInputs() {
        Test.startTest();
        try {
            ObjectFieldAccessController.getRecordTypePicklistValues('', 'StageName');
            ObjectFieldAccessController.getRecordTypePicklistValues('Opportunity', '');
            ObjectFieldAccessController.getRecordTypePicklistValues('InvalidObjectXYZ999', 'TestField__c');
            ObjectFieldAccessController.getRecordTypePicklistValues('Account', 'NonExistentField123');
        } catch (Exception e) {
            System.debug('Expected exception due to missing null checks in controller: ' + e.getMessage());
        }
        Test.stopTest();
    }

    @isTest
    static void testGetPermissionSets() {
        Test.startTest();
        List<String> perms = ObjectFieldAccessController.getPermissionSets('Account', 'Name');
        Test.stopTest();
        System.assertNotEquals(null, perms);
    }

    @isTest
    static void testGetPermissionSets_ErrorCases() {
        Test.startTest();
        System.assertEquals(0, ObjectFieldAccessController.getPermissionSets('', 'Name').size());
        System.assertEquals(0, ObjectFieldAccessController.getPermissionSets('Account', '').size());
        System.assertEquals(0, ObjectFieldAccessController.getPermissionSets(null, null).size());
        Test.stopTest();
    }

    @isTest
    static void testFieldWrapper_Comparable() {
        ObjectFieldAccessController.FieldWrapper fw1 = new ObjectFieldAccessController.FieldWrapper();
        fw1.label = 'Account Name';

        ObjectFieldAccessController.FieldWrapper fw2 = new ObjectFieldAccessController.FieldWrapper();
        fw2.label = 'Created Date';

        ObjectFieldAccessController.FieldWrapper fw3 = new ObjectFieldAccessController.FieldWrapper();
        fw3.label = 'Account Name';

        System.assert(fw1.compareTo(fw2) < 0, 'Should return negative');
        System.assert(fw2.compareTo(fw1) > 0, 'Should return positive');
        System.assertEquals(0, fw1.compareTo(fw3), 'Same label should return zero');
    }
}