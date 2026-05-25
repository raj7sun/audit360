public class UpdateAccountQueue implements Queueable {

    List<Account> accList;

    public UpdateAccountQueue(List<Account> accList){
        this.accList = accList;
    }

    public void execute(QueueableContext context) {
        for(Account acc : accList){
            acc.Name = 'Queue Updated';
        }
        update accList;
    }
}