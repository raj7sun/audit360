public class FailedOnlyHandler {

    // Method to insert records and show only failed ones
    public static void insertAccounts() {

        List<Account> accList = new List<Account>();

        // Dummy Data (1 valid + 1 invalid)
        accList.add(new Account(Name = 'Test Account 1'));
        accList.add(new Account()); // This will fail (Name is required)

        // Insert with partial success
        Database.SaveResult[] results = Database.insert(accList, false);

        // Loop only failed records
        for (Integer i = 0; i < results.size(); i++) {

            if (!results[i].isSuccess()) {

                for (Database.Error err : results[i].getErrors()) {

                    System.debug('❌ Failed Record Index: ' + i);
                    System.debug('❌ Error Message: ' + err.getMessage());
                }
            }
        }
    }
}