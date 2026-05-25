global class ActiveAccountBatch implements Database.Batchable<SObject> {

    global Database.QueryLocator start(Database.BatchableContext bc) {
        return Database.getQueryLocator(
            'SELECT Id, Name FROM Account WHERE Active__c = true'
        );
    }

    global void execute(Database.BatchableContext bc, List<Account> scope) {
        for(Account acc : scope){
            acc.Name = 'Active - ' + acc.Name;
        }
        update scope;
    }

    global void finish(Database.BatchableContext bc) {}
}