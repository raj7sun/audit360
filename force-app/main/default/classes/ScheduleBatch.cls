global class ScheduleBatch implements Schedulable {

    global void execute(SchedulableContext sc) {
        Database.executeBatch(new AccountBatchExample());
    }
}