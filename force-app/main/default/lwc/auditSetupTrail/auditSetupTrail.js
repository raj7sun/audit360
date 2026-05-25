import { LightningElement, wire, track } from 'lwc';
import getSetupAudit from '@salesforce/apex/AuditController.getSetupAudit';

export default class AuditSetupTrail extends LightningElement {

    @track data = [];
    @track filteredData = [];

    columns = [
        { label: 'Action', fieldName: 'Action' },
        { label: 'Section', fieldName: 'Section' },
        { label: 'Date', fieldName: 'CreatedDate', type: 'date' }
    ];

    @wire(getSetupAudit)
    wiredData({ data, error }) {
        if (data) {
            this.data = data;
            this.filteredData = data;
        }
    }

    handleSearch(event) {
        let keyword = event.target.value.toLowerCase();
        this.filteredData = this.data.filter(row =>
            row.Action.toLowerCase().includes(keyword)
        );
    }
}