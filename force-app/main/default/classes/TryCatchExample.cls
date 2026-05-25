public class TryCatchExample {

    public static void createAccount() {

        try {
            Account acc = new Account(); // Name missing → error
            insert acc;

        } catch (Exception e) {
            System.debug('❌ Error: ' + e.getMessage());
        }
    }
}