public class QueueExample implements Queueable {

    public void execute(QueueableContext context) {
        System.debug('Queue Job Running');
    }
}