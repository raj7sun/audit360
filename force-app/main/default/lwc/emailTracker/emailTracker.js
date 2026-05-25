import { LightningElement, wire, track } from 'lwc';
import getDashboardData from '@salesforce/apex/EmailDashboardController.getDashboardData';

export default class EmailTracker extends LightningElement {
    // DASHBOARD DATA

    @track data = {
        sentCount: 0,
        readCount: 0,
        repliedCount: 0,
        draftCount: 0,
        failedCount: 0,
        recentEmails: [],
        adminLogs: []
    };
    @track isLoading = false;
    @track kpiList = [];
    allEmails = [];
    wiredResult;
    refreshInterval;
    selectedFilter = 'ALL';
    fromDate;
    toDate;
    isCustom = false;
    searchKey = '';

    // FILTER OPTIONS
    filterOptions = [
        { label: 'All Time', value: 'ALL' },
        { label: 'Custom Range', value: 'CUSTOM' },
        { label: 'This Week', value: 'THIS_WEEK' },
        { label: 'Last Week', value: 'LAST_WEEK' },
        { label: 'This Month', value: 'THIS_MONTH' },
        { label: 'Last Month', value: 'LAST_MONTH' }

    ];

    // CONNECTED CALLBACK
    connectedCallback() {
        this.loadLiveData();
        // POLLING
        this.refreshInterval = setInterval(() => {
            this.loadLiveData();
        }, 10000);
    }
    // DISCONNECTED CALLBACK
    disconnectedCallback() {
        if (this.refreshInterval) {
            clearInterval(this.refreshInterval);
        }
    }

    // LOAD LIVE DATA
    loadLiveData() {
        let dates = this.calculateDates();
        this.isLoading = true;
        getDashboardData({
            startDate: dates.startDate,
            endDate: dates.endDate
        })
            .then(data => {
                this.processData(data);
                this.isLoading = false;
            })
            .catch(error => {
                this.isLoading = false;
                console.error(
                    'Live refresh error:',
                    error
                );
            });
    }
    @track showModal = false;
    handleCloseModal() {
        this.showModal = false;
    }
    // FILTER CHANGE
    handleFilterChange(event) {
        this.selectedFilter =
            event.detail.value;
        if (!this.showModal) {
            this.showModal = true;
        } else {
            this.isCustom = this.selectedFilter == 'CUSTOM';
        }

        // AUTO LOAD
        if (!this.isCustom) {
            this.loadLiveData();
        }
    }

    // FROM DATE
    handleFromDate(event) {
        this.fromDate = event.target.value;
        if (this.fromDate && this.toDate) {
            this.loadLiveData();
        }
    }
    // TO DATE
    handleToDate(event) {
        this.toDate = event.target.value;
        if (this.fromDate && this.toDate) {
            this.loadLiveData();
        }
    }
    // SEARCH KEY
    handleSearchKeyChange(event) {
        this.searchKey = event.target.value;
    }
    handleSearch() {

        this.filterEmails();
    }
    // DATE CALCULATION
    calculateDates() {
        if (this.selectedFilter == 'ALL') {
            return { startDate: null, endDate: null };
        }
        let today = new Date();
        let startDate;
        let endDate;
        switch (this.selectedFilter) {
            // THIS WEEK
            case 'THIS_WEEK':
                let firstDay = today.getDate() - today.getDay();
                startDate = new Date(today);
                startDate.setDate(firstDay);
                endDate = new Date();
                break;

            // LAST WEEK
            case 'LAST_WEEK':
                startDate = new Date(today);
                startDate.setDate(today.getDate() - today.getDay() - 7);
                endDate = new Date(today);
                endDate.setDate(today.getDate() - today.getDay() - 1);
                break;

            // THIS MONTH
            case 'THIS_MONTH': startDate =
                new Date(today.getFullYear(), today.getMonth(), 1);
                endDate = new Date();
                break;
            // LAST MONTH
            case 'LAST_MONTH': startDate = new Date(today.getFullYear(), today.getMonth() - 1, 1);
                endDate = new Date(today.getFullYear(), today.getMonth(), 0);
                break;
            // CUSTOM
            case 'CUSTOM':
                return { startDate: this.fromDate, endDate: this.toDate };
        }

        return {

            startDate:
                startDate
                    .toISOString()
                    .split('T')[0],

            endDate:
                endDate
                    .toISOString()
                    .split('T')[0]
        };
    }

    // PROCESS DATA
    processData(data) {
        const total =
            (data.sentCount || 0) +
            (data.readCount || 0) +
            (data.repliedCount || 0) +
            (data.draftCount || 0) +
            (data.failedCount || 0);
        const percent = (val) =>
            total
                ? (
                    (val / total) * 100
                ).toFixed(1)
                : 0;
        // STORE EMAILS
        this.allEmails =
            (data.recentEmails || [])
                .map(email => {
                    let statusLabel =
                        this.getStatusLabel(
                            email.Status,
                            email.IsBounced
                        );
                    return {
                        ...email,
                        statusLabel,
                        statusClass:
                            'status ' +
                            statusLabel.toLowerCase(),
                        dotClass:
                            'dot ' +
                            statusLabel.toLowerCase(),
                        time:
                            this.formatTime(
                                email.CreatedDate
                            ),
                        fromAddress:
                            email.FromAddress || 'N/A',
                        toAddress:
                            email.ToAddress || 'N/A'
                    };
                });
        // MAIN DATA
        this.data = {
            ...data,
            sentPercent:
                percent(data.sentCount),
            readPercent:
                percent(data.readCount),
            repliedPercent:
                percent(data.repliedCount),
            draftPercent:
                percent(data.draftCount),
            failedPercent:
                percent(data.failedCount),
            recentEmails:
                this.allEmails
        };
        // KPI DATA
        this.kpiList = [
            {
                id: 1,
                number: data.sentCount,
                label: 'Sent',
                subject: 'Emails',
                color: 'kpiGreen'
            },
            {
                id: 2,
                number: data.readCount,
                label: 'Read',
                subject: 'Opened',
                color: 'kpiBlue'
            },
            {
                id: 3,
                number: data.repliedCount,
                label: 'Replied',
                subject: 'Responses',
                color: 'kpiOrange'
            },
            {
                id: 4,
                number: data.draftCount,
                label: 'Draft',
                subject: 'Pending',
                color: 'kpiSlety'
            },
            {
                id: 5,
                number: data.failedCount,
                label: 'Failed',
                subject: 'Bounced',
                color: 'kpiRed'
            }
        ];
        // SEARCH FILTER
        this.filterEmails();
    }
    // FILTER EMAILS
    filterEmails() {
        let filteredEmails =
            [...this.allEmails];
        if (this.searchKey) {
            const keyword =
                this.searchKey.toLowerCase();
            filteredEmails =
                filteredEmails.filter(email => {
                    const subject =
                        (email.Subject || '')
                            .toLowerCase();
                    const fromAddress =
                        (email.fromAddress || '')
                            .toLowerCase();
                    const toAddress =
                        (email.toAddress || '')
                            .toLowerCase();
                    return (
                        subject.includes(keyword)
                        ||
                        fromAddress.includes(keyword)
                        ||
                        toAddress.includes(keyword)
                    );
                });
        }

        this.data = {
            ...this.data,
            recentEmails:
                filteredEmails
        };
    }
    // DELIVERY BAR WIDTH
    get sentStyle() {
        return `width:${this.data.sentPercent}%`;
    }
    get readStyle() {
        return `width:${this.data.readPercent}%`;
    }
    get repliedStyle() {
        return `width:${this.data.repliedPercent}%`;
    }
    get draftStyle() {
        return `width:${this.data.draftPercent}%`;
    }
    get failedStyle() {
        return `width:${this.data.failedPercent}%`;
    }
    // FILTER LABEL

    get selectedFilterLabel() {
        switch (this.selectedFilter) {
            case 'THIS_WEEK':
                return 'This Week';
            case 'LAST_WEEK':
                return 'Last Week';
            case 'THIS_MONTH':
                return 'This Month';
            case 'LAST_MONTH':
                return 'Last Month';
            case 'CUSTOM':
                return 'Custom Range';
            default:
                return 'All Time';
        }
    }
    // STATUS LABEL
    getStatusLabel(status, isBounced) {
        if (isBounced === true) {
            return 'Failed';
        }
        switch (String(status)) {
            case '3':
                return 'Sent';
            case '2':
                return 'Replied';
            case '1':
                return 'Read';
            case '0':
                return 'Draft';
            default:
                return 'Sent';
        }
    }
    // FORMAT TIME
    formatTime(dateStr) {
        const d = new Date(dateStr);
        const datePart =
            d.toLocaleDateString(
                'en-IN',
                {
                    month: 'short',
                    day: 'numeric',
                    year: 'numeric'
                }
            );
        const timePart =
            d.toLocaleTimeString(
                'en-IN',
                {
                    hour: '2-digit',
                    minute: '2-digit',
                    hour12: true
                }
            );
        return `${datePart} • ${timePart}`;
    }
    renderedCallback() {

        if (this.loaded) {
            return;
        }

        const dateInputs = this.template.querySelectorAll(
            'lightning-input[data-ui]'
        );

        if (dateInputs.length > 0) {

            dateInputs.forEach(input => {

                const style = document.createElement('style');

                style.innerText = `
                .slds-form-element__help {
                    display: none !important;
                }

                .slds-form-element {
                    padding-bottom: 0 !important;
                    margin-bottom: 0 !important;
                }
            `;

                try {
                    input.appendChild(style);
                } catch (e) {
                    console.error(e);
                }
            });

            this.loaded = true;
        }
    }


}