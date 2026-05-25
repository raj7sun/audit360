global class DailyReportScheduler implements Schedulable {

    global void execute(SchedulableContext sc) {

        List<Account> accList = [SELECT Name FROM Account LIMIT 10];

        String body = 'Daily Report:\n';
        for(Account acc : accList){
            body += acc.Name + '\n';
        }

        Messaging.SingleEmailMessage mail = new Messaging.SingleEmailMessage();
        mail.setToAddresses(new String[] {'admin@example.com'});
        mail.setSubject('Daily Account Report');
        mail.setPlainTextBody(body);

        Messaging.sendEmail(new Messaging.SingleEmailMessage[] {mail});
    }
}