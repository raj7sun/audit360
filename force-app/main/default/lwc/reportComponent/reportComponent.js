import { LightningElement, track, wire } from 'lwc';
import { NavigationMixin } from 'lightning/navigation';
import getReportFolders from '@salesforce/apex/ReportDashboardController.getReportFolders';
import getReportsByFolder from '@salesforce/apex/ReportDashboardController.getReportsByFolder';
import getAllReports from '@salesforce/apex/ReportDashboardController.getAllReports';
import getDashboardStats from '@salesforce/apex/ReportDashboardController.getDashboardStats';
import getDownloadTrackingLogs from '@salesforce/apex/ReportDashboardController.getDownloadTrackingLogs';

const MAX_VISIBLE_TABS = 5;
export default class ReportComponent extends NavigationMixin(LightningElement) {

    @track allFolders = [];
    @track selectedFolderId = 'ALL';
    @track filteredReports = [];
    @track downloadLogs = [];
    @track isLoadingReports = false;
    @track isLoadingDownloads = false;
    @track allReports = [];
    @track isLoading = false;
    // Stats
    @track todayRunCount = 0;
    @track last7DaysCount = 0;
    @track topFolder = '';
    @track formatCount = 0;
    @track formatsList = '';

    connectedCallback() {
        this.loadFolders();
        this.loadStats();
        this.loadAllReports();
        this.loadDownloadLogs();
    }

    // ─────────────────────────────────────────────
    // DATA LOADING
    // ─────────────────────────────────────────────

    loadFolders() {

        getReportFolders()
            .then(result => {
                //console.log('OUTPUT : 41',JSON.stringify(result));
                const allTab = { id: 'ALL', name: 'All Folders' };
                const folderTabs = (result || []).map(f => ({
                    id: f.Id,
                    name: f.Name
                }));
                this.allFolders = [allTab, ...folderTabs];

            })
            .catch(error => {
                console.error('Error loading folders:', error);
            });
    }

    loadStats() {
        getDashboardStats()
            .then(result => {
                if (result) {
                    console.log('OUTPUT : 58', JSON.stringify(result));
                    this.todayRunCount = result.todayRunCount || 0;
                    this.last7DaysCount = result.last7DaysCount || 0;
                    this.topFolder = result.topFolder || 'N/A';
                    this.formatCount = result.formatCount || 0;
                    this.formatsList = result.formatsList || '';
                }
            })
            .catch(error => {
                console.error('Error loading stats:', error);
            });
    }

    loadAllReports() {
        this.isLoading = true;
        this.isLoadingReports = true;
        getAllReports()
            .then(result => {
                console.log('OUTPUT : 75---', JSON.stringify(result));
                this.allReports = this.formatReports(result || []);
                this.filteredReports = [...this.allReports];
                this.isLoading = false;
                console.log('this.filteredReports  :---', JSON.stringify(this.filteredReports));
            })
            .catch(error => {
                console.error('Error loading reports:', error);
            })
            .finally(() => {
                this.isLoadingReports = false;
            });
    }

    loadDownloadLogs() {
        this.isLoadingDownloads = true;
        getDownloadTrackingLogs()
            .then(result => {
                this.downloadLogs = this.formatDownloadLogs(result || []);
            })
            .catch(error => {
                console.error('Error loading download logs:', error);
            })
            .finally(() => {
                this.isLoadingDownloads = false;
            });
    }

    loadReportsByFolder(folderId) {
        this.isLoadingReports = true;
        getReportsByFolder({ folderId: folderId })
            .then(result => {
                this.filteredReports = this.formatReports(result || []);
            })
            .catch(error => {
                console.error('Error loading reports by folder:', error);
            })
            .finally(() => {
                this.isLoadingReports = false;
            });
    }

    // ─────────────────────────────────────────────
    // FORMATTERS
    // ─────────────────────────────────────────────

    formatReports(reports) {

        return reports.map(r => {

            const lastRun = r.LastRunDate
                ? new Date(r.LastRunDate)
                : null;
            const statusCalculation = r.LastRunDate
                ? new Date(r.LastRunDate)
                : null;

            return {

                id: r.Id,

                name: r.Name,

                folderName: r.FolderName || '',

                folderId: r.OwnerId || '',

                format: r.Format || 'Summary',

                runBy: r.Runby || '',

                formatBadgeClass:
                    this.getFormatBadgeClass(r.Format),

                lastRunDisplay:
                    lastRun
                        ? this.formatLastRun(lastRun)
                        : 'Never',
                staus:
                    statusCalculation
                        ? this.formatStatus(statusCalculation)
                        : 'Never Run',

                url:
                    `/lightning/r/Report/${r.Id}/view`
            };
        });
    }



    formatDownloadLogs(logs) {
        return logs.map(log => {
            const eventTime = log.EventDate ? new Date(log.EventDate) : null;
            return {
                id: log.Id,
                reportName: log.reportName || '',
                reportUrl: log.reportId ? `/lightning/r/Report/${log.reportId}/view` : '#',
                downloadedBy: log.downloadedBy || '',
                format: log.Format || 'Summary',
                formatBadgeClass: this.getFormatBadgeClass(log.Format),
                timeDisplay: eventTime ? this.formatTime(eventTime) : '',
                folderName: log.folderName || ''
            };
        });
    }

    getFormatBadgeClass(format) {
        const base = 'format-badge';
        if (!format) return base + ' badge-summary';
        const f = format.toLowerCase();
        if (f === 'matrix') return base + ' badge-matrix';
        if (f === 'tabular') return base + ' badge-tabular';
        if (f === 'csv') return base + ' badge-csv';
        if (f === 'excel') return base + ' badge-excel';
        return base + ' badge-summary';
    }

    formatLastRun(date) {
        const timeStr = date.toLocaleTimeString('en-US', {
            hour: '2-digit',
            minute: '2-digit',
            hour12: false
        });

        const dateStr = date.toLocaleDateString('en-GB'); // dd/mm/yyyy

        return `${dateStr} ${timeStr}`;
    }

    formatStatus(date) {

        // If no date available
        if (!date) {
            return 'Never Run';
        }

        const today = new Date();

        // Remove time part for accurate day comparison
        const todayOnly = new Date(
            today.getFullYear(),
            today.getMonth(),
            today.getDate()
        );

        const runDateOnly = new Date(
            date.getFullYear(),
            date.getMonth(),
            date.getDate()
        );

        // Difference in milliseconds
        const diffTime = todayOnly - runDateOnly;

        // Convert milliseconds into days
        const diffDays = Math.floor(
            diffTime / (1000 * 60 * 60 * 24)
        );

        // Same day
        if (diffDays === 0) {
            return 'Run Today';
        }

        // Yesterday
        if (diffDays === 1) {
            return '1 Day Ago';
        }

        // Older dates
        return `${diffDays} Days Ago`;
    }

    formatTime(date) {
        //return date.toLocaleTimeString('en-US', { hour: '2-digit', minute: '2-digit', hour12: false });
        const timeStr = date.toLocaleTimeString('en-US', {
            hour: '2-digit',
            minute: '2-digit',
            hour12: false
        });

        const dateStr = date.toLocaleDateString('en-GB'); // dd/mm/yyyy

        return `${dateStr} ${timeStr}`;
    }

    // ─────────────────────────────────────────────
    // EVENT HANDLERS
    // ─────────────────────────────────────────────

    handleFolderTabClick(event) {
        const folderId = event.currentTarget.dataset.id;
        this.selectedFolderId = folderId;

        if (folderId === 'ALL') {
            this.filteredReports = [...this.allReports];
        } else {
            this.loadReportsByFolder(folderId);
        }
    }

    handlePicklistChange(event) {
        const folderId = event.target.value;
        if (!folderId) return;
        this.selectedFolderId = folderId;
        this.loadReportsByFolder(folderId);
    }

    handleReportClick(event) {
        event.preventDefault();
        const reportId = event.currentTarget.dataset.id;
        this[NavigationMixin.Navigate]({
            type: 'standard__recordPage',
            attributes: {
                recordId: reportId,
                objectApiName: 'Report',
                actionName: 'view'
            }
        });
    }

    // ─────────────────────────────────────────────
    // COMPUTED / GETTERS
    // ─────────────────────────────────────────────

    get visibleFolderTabs() {
        return this.allFolders.slice(0, MAX_VISIBLE_TABS).map(f => ({
            ...f,
            cssClass: this.selectedFolderId === f.id
                ? 'folder-tab folder-tab-active'
                : 'folder-tab'
        }));
    }

    get showFolderPicklist() {
        return this.allFolders.length > MAX_VISIBLE_TABS;
    }

    get extraFolders() {
        return this.allFolders.slice(MAX_VISIBLE_TABS);
    }

    get hasReports() {
        return this.filteredReports && this.filteredReports.length > 0;
    }

    get hasDownloadLogs() {
        return this.downloadLogs && this.downloadLogs.length > 0;
    }

    get kpiList() {
        return [
            {
                id: 'todayRunCount',
                number: this.todayRunCount,
                label: 'Run Today',
                subject: 'Reports',
                color: 'kpiGreen'
            },
            {
                id: 'last7DaysCount',
                number: this.last7DaysCount,
                label: 'Last 7 Days',
                subject: 'Total Runs',
                color: 'kpiGreen'
            },
            {
                id: 'topFolder',
                number: this.topFolder || 'N/A',
                label: 'Top Folder',
                subject: 'Most Active',
                color: 'kpiBlue'
            },
            {
                id: 'formatCount',
                number: `${this.formatCount} Types`,
                label: 'Formats',
                subject: this.formatsList || 'No Formats',
                color: 'kpiBlue'
            }
        ];
    }
}