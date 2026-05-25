import { LightningElement, wire } from 'lwc';
import getJobs from '@salesforce/apex/AuditController.getJobs';

export default class AuditJobMonitor extends LightningElement {

    jobs = [];

    columns = [
        { label: 'Job Type', fieldName: 'JobType' },
        { label: 'Status', fieldName: 'Status' },
        { label: 'Created Date', fieldName: 'CreatedDate', type: 'date' }
    ];

    @wire(getJobs)
    wiredJobs({ data }) {
        if (data) {
            this.jobs = data;
        }
    }
}