public with sharing class JobController {

    public class JobWrapper {
        @AuraEnabled public String Id;
        @AuraEnabled public String Name;
        @AuraEnabled public String CreatedByName;
        @AuraEnabled public String LastModifiedByName;
        @AuraEnabled public Datetime CreatedDate;
        @AuraEnabled public String Type;
        @AuraEnabled public String RunStatus;
        //Scheduled specific
        @AuraEnabled public Datetime LastRunTime;
        @AuraEnabled public Datetime NextFireTime;
        @AuraEnabled public String CronTriggerId; // for abort/reschedule
    }

    @AuraEnabled(cacheable=true)
    public static List<JobWrapper> getJobs(String jobType) {

        List<JobWrapper> result = new List<JobWrapper>();

        List<ApexClass> classes = [
            SELECT Id, Name, Body, CreatedBy.Name, LastModifiedBy.Name, CreatedDate
            FROM ApexClass
        ];

        List<AsyncApexJob> jobs = [
            SELECT Id, ApexClass.Name, JobType, Status
            FROM AsyncApexJob
        ];

        //  Scheduled Jobs (CronTrigger)
        List<CronTrigger> cronList = [
            SELECT Id, CronJobDetail.Name, PreviousFireTime, NextFireTime, State
            FROM CronTrigger
        ];

        Map<String, AsyncApexJob> jobMap = new Map<String, AsyncApexJob>();
        for(AsyncApexJob job : jobs){
            jobMap.put(job.ApexClass.Name, job);
        }

        //  Map Scheduled
        Map<String, CronTrigger> cronMap = new Map<String, CronTrigger>();
        for(CronTrigger ct : cronList){
            cronMap.put(ct.CronJobDetail.Name, ct);
        }
        
        for(ApexClass cls : classes){
            String type = '';

            if(cls.Body != null && cls.Body.contains('Database.Batchable')){
                type = 'BatchApex';
            }
            else if(cls.Body != null && cls.Body.contains('Schedulable')){
                type = 'ScheduledApex';
                System.debug('Type '+type);
            }
            else if(cls.Body != null && cls.Body.contains('Queueable')){
                type = 'Queueable';
            }

            if(jobType != 'ALL' && jobType != 'FAILED' && type != jobType){
                continue;
            }

            JobWrapper wrap = new JobWrapper();
            wrap.Id = cls.Id;
            wrap.Name = cls.Name;
            wrap.CreatedByName = cls.CreatedBy.Name;
            wrap.LastModifiedByName = cls.LastModifiedBy.Name;
            wrap.CreatedDate = cls.CreatedDate;
            wrap.Type = type;
			
            //  Scheduled extra fields
          if(type == 'ScheduledApex' && cronMap.containsKey(cls.Name)){
                CronTrigger ct = cronMap.get(cls.Name);
                wrap.CreatedByName = cls.CreatedBy.Name;
                wrap.LastModifiedByName = cls.LastModifiedBy.Name;
                wrap.CreatedDate = cls.CreatedDate;
                wrap.LastRunTime = ct.PreviousFireTime;
                wrap.NextFireTime = ct.NextFireTime;
                wrap.CronTriggerId = ct.Id;
            }

            // Run status
            if(jobMap.containsKey(cls.Name)){
                AsyncApexJob job = jobMap.get(cls.Name);

                if(jobType == 'FAILED'){
                    if(job.Status == 'Failed'){
                        wrap.RunStatus = 'Failed';
                        result.add(wrap);
                    }
                    continue;
                }

                wrap.RunStatus = job.Status;
            } else {
                if(jobType == 'FAILED'){
                    continue;
                }
                wrap.RunStatus = 'Never';
            }

            result.add(wrap);
        }
		return result;
    }

    @AuraEnabled
    public static void abortJob(String cronId){
        System.abortJob(cronId);
    }

  //  @AuraEnabled
    //public static void rescheduleJob(String className){
      //  String cron = '0 0 13 * * ?';
        //System.schedule(className + ' Rescheduled', cron, (Schedulable) Type.forName(className).newInstance());
    //}
    @AuraEnabled
    public static void rescheduleJob(String className, Datetime scheduleTime){
        String cronExp = scheduleTime.second() + ' ' +
                         scheduleTime.minute() + ' ' +
                         scheduleTime.hour() + ' ' +
                         scheduleTime.day() + ' ' +
                         scheduleTime.month() + ' ? ' +
                         scheduleTime.year();
    
        System.schedule(
            className + ' Rescheduled',
            cronExp,
            (Schedulable) Type.forName(className).newInstance()
        );
    }
}