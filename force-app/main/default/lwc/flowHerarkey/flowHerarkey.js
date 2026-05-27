import { LightningElement } from 'lwc';

const FLOW_DATA = [
    {
        id: 'customer-onboarding',
        label: 'Customer Onboarding',
        apiName: 'Customer_Onboarding',
        type: 'Screen Flow',
        status: 'Active',
        trigger: 'Manual launch',
        version: 7,
        subflows: [
            { label: 'Create Welcome Task', apiName: 'Create_Welcome_Task', status: 'Active' },
            { label: 'Send Welcome Email', apiName: 'Send_Welcome_Email', status: 'Active' }
        ]
    },
    {
        id: 'case-escalation',
        label: 'Case Escalation',
        apiName: 'Case_Escalation',
        type: 'Record Triggered',
        status: 'Active',
        trigger: 'Case updated',
        version: 4,
        subflows: [
            { label: 'Notify Support Manager', apiName: 'Notify_Support_Manager', status: 'Active' }
        ]
    },
    {
        id: 'daily-compliance-check',
        label: 'Daily Compliance Check',
        apiName: 'Daily_Compliance_Check',
        type: 'Scheduled',
        status: 'Scheduled',
        trigger: 'Daily at 2:00 AM',
        version: 2,
        subflows: [
            { label: 'Audit Permission Changes', apiName: 'Audit_Permission_Changes', status: 'Active' },
            { label: 'Generate Compliance Summary', apiName: 'Generate_Compliance_Summary', status: 'Draft' }
        ]
    },
    {
        id: 'legacy-lead-routing',
        label: 'Legacy Lead Routing',
        apiName: 'Legacy_Lead_Routing',
        type: 'Auto-launched',
        status: 'Inactive',
        trigger: 'Invoked by process',
        version: 1,
        subflows: []
    }
];

export default class FlowHerarkey extends LightningElement {
    flows = this.decorateFlows(FLOW_DATA);
    selectedFilter = 'All';
    searchKey = '';
    selectedFlow;
    errorMessage;

    get totalFlows() {
        return this.flows.length;
    }

    get activeFlows() {
        return this.flows.filter((flow) => flow.status === 'Active').length;
    }

    get inactiveFlows() {
        return this.flows.filter((flow) => flow.status === 'Inactive').length;
    }

    get scheduledFlows() {
        return this.flows.filter((flow) => flow.status === 'Scheduled').length;
    }

    get filteredFlows() {
        const searchTerm = this.searchKey.trim().toLowerCase();

        return this.flows.filter((flow) => {
            const matchesFilter = this.selectedFilter === 'All' || flow.status === this.selectedFilter;
            const matchesSearch =
                !searchTerm ||
                flow.label.toLowerCase().includes(searchTerm) ||
                flow.apiName.toLowerCase().includes(searchTerm) ||
                flow.type.toLowerCase().includes(searchTerm);

            return matchesFilter && matchesSearch;
        });
    }

    get hasFilteredFlows() {
        return this.filteredFlows.length > 0;
    }

    get hasSearchKey() {
        return this.searchKey.length > 0;
    }

    get isModalOpen() {
        return Boolean(this.selectedFlow);
    }

    get allFilterClass() {
        return this.getFilterClass('All', 'btn-filter-all-selected');
    }

    get activeFilterClass() {
        return this.getFilterClass('Active', 'btn-filter-active-selected');
    }

    get inactiveFilterClass() {
        return this.getFilterClass('Inactive', 'btn-filter-inactive-selected');
    }

    get scheduledFilterClass() {
        return this.getFilterClass('Scheduled', 'btn-filter-scheduled-selected');
    }

    handleFilterChange(event) {
        this.selectedFilter = event.currentTarget.dataset.filter;
    }

    handleSearch(event) {
        this.searchKey = event.target.value;
    }

    clearSearch() {
        this.searchKey = '';
    }

    handleRefresh() {
        this.errorMessage = undefined;
        this.flows = this.decorateFlows(FLOW_DATA);
    }

    openHierarchy(event) {
        const flowId = event.currentTarget.dataset.id;
        this.selectedFlow = this.flows.find((flow) => flow.id === flowId);
    }

    closeHierarchy() {
        this.selectedFlow = undefined;
    }

    getFilterClass(filterName, selectedClass) {
        const baseClass = 'btn-filter';
        return this.selectedFilter === filterName ? `${baseClass} ${selectedClass}` : baseClass;
    }

    decorateFlows(flows) {
        return flows.map((flow) => {
            const subflowCount = flow.subflows.length;
            const hasSubflows = subflowCount > 0;

            return {
                ...flow,
                hasSubflows,
                hasNoSubflows: !hasSubflows,
                subflowCount,
                statusClass: this.getStatusClass(flow.status),
                typeClass: this.getTypeClass(flow.type),
                subflowLabel: hasSubflows ? `${subflowCount} subflow${subflowCount === 1 ? '' : 's'}` : 'No subflows'
            };
        });
    }

    getStatusClass(status) {
        const statusClasses = {
            Active: 'badge badge-active',
            Inactive: 'badge badge-inactive',
            Scheduled: 'badge badge-draft',
            Obsolete: 'badge badge-obsolete'
        };

        return statusClasses[status] || 'badge';
    }

    getTypeClass(type) {
        if (type === 'Screen Flow') {
            return 'badge type-badge type-badge-screen';
        }

        if (type === 'Scheduled') {
            return 'badge type-badge type-badge-scheduled';
        }

        if (type === 'Auto-launched') {
            return 'badge type-badge type-badge-autolaunched';
        }

        if (type === 'Record Triggered') {
            return 'badge type-badge type-badge-record';
        }

        return 'badge type-badge';
    }
}
