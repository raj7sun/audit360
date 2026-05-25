global class DeleteInactiveContactsBatch implements Database.Batchable<SObject> {

    global Database.QueryLocator start(Database.BatchableContext bc) {
        return Database.getQueryLocator(
            'SELECT Id FROM Contact WHERE LastModifiedDate < LAST_N_DAYS:365'
        );
    }

    global void execute(Database.BatchableContext bc, List<Contact> scope) {
        delete scope;
    }

    global void finish(Database.BatchableContext bc) {
        System.debug('Inactive Contacts Deleted');
    }
}