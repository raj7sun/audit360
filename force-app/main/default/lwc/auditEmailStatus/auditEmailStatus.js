import { LightningElement, wire } from 'lwc';
import getEmails from '@salesforce/apex/AuditController.getEmails';

export default class AuditEmailStatus extends LightningElement {

    emails = [];

    columns = [
        { label: 'Subject', fieldName: 'Subject' },
        { label: 'Status', fieldName: 'Status' },
        { label: 'Date', fieldName: 'MessageDate', type: 'date' }
    ];

    @wire(getEmails)
    wiredEmails({ data }) {
        if (data) {
            this.emails = data;
        }
    }
}