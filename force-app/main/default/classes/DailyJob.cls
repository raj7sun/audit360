global class DailyJob implements Schedulable {

    global void execute(SchedulableContext sc) {
        System.debug('Daily Job Running');
    }
}