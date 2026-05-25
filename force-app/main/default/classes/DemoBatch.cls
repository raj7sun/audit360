global class DemoBatch implements Database.Batchable<SObject> {

    global Database.QueryLocator start(Database.BatchableContext bc) {
        return Database.getQueryLocator('SELECT Id, Name FROM Account LIMIT 5');
    }

    global void execute(Database.BatchableContext bc, List<Account> scope) {
        for(Account acc : scope){
            acc.Name = acc.Name + ' Batch';
        }
        update scope;
    }

    global void finish(Database.BatchableContext bc) {
        System.debug('Batch Done');
    }
}