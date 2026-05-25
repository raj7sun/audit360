import { LightningElement, track } from 'lwc';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';

import getInitialData from '@salesforce/apex/GlobalHistoryController.getInitialData';
import getStatsSummary from '@salesforce/apex/GlobalHistoryController.getStatsSummary';
import getTrackedFieldsForObject from '@salesforce/apex/GlobalHistoryController.getTrackedFieldsForObject';
import getFieldHistory from '@salesforce/apex/GlobalHistoryController.getFieldHistory';
import getTrackingConfigLog from '@salesforce/apex/GlobalHistoryController.getTrackingConfigLog';
import exportFieldHistoryCsv from '@salesforce/apex/GlobalHistoryController.exportFieldHistoryCsv';

export default class GlobalHistoryViewer extends LightningElement {

    // ── Stats ──────────────────────────────────────────────────────────────
    @track caseChanges = '—';
    @track accountChanges = '—';
    @track contactChanges = '—';
    @track objectsTracked = '—';

    // ── Filters ────────────────────────────────────────────────────────────
    @track selectedObject = 'Case';
    @track selectedField = 'All fields';
    @track selectedDateRange = 'Last 7 days';

    @track showObjectDropdown = false;
    @track showFieldDropdown = false;
    @track showDateDropdown = false;

    // ── Operator picklist — client-side only, zero Apex calls ──────────────
    @track selectedOperator = 'Equal';
    @track showOperatorDropdown = false;
    operatorOptions = ['Equal', 'Greater Than', 'Less Than'];

    // ── Search / debounce ─────────────────────────────────────────────────
    @track searchValue = '';
    _debounceTimer = null;
    DEBOUNCE_DELAY = 400;

    // ── Dropdown options ───────────────────────────────────────────────────
    @track objectOptions = [];
    @track fieldOptions = ['All fields'];
    dateOptions = ['Last 7 days', 'Last 30 days', 'Last 90 days', 'This Year'];

    // ── Table / Config data ────────────────────────────────────────────────
    @track filteredHistory = [];
    @track trackingConfigLog = [];
    @track isLoading = false;
    @track currentPage = 1;
    pageSize = 10;

    // ──────────────────────────────────────────────────────────────────────
    // Computed getters
    // ──────────────────────────────────────────────────────────────────────

    // Show operator dropdown only when a specific field is chosen
    get isFieldSelected() {
        return this.selectedField !== 'All fields';
    }

    get isSearchDisabled() {
        return this.selectedField === 'All fields';
    }

    get searchInputClass() {
        return this.isSearchDisabled
            ? 'search-input search-input-disabled'
            : 'search-input';
    }

    get searchInputTitle() {
        return this.isSearchDisabled
            ? 'Select a specific field to enable search'
            : 'Filter by field value';
    }

    // ── displayedHistory — all client-side filtering in one place ──────────
    // Pipeline: filteredHistory → [operator filter] → [search filter] → display
    get displayedHistory() {
        let records = this.filteredHistory;

        // Step 1: Operator filter — only runs when a specific field is selected
        // AND the operator is not the default 'Equal'
        if (this.isFieldSelected && this.selectedOperator !== 'Equal' && this.searchValue) {
            records = this._applyOperatorFilter(records);
        }

        // Step 2: Search text filter — unchanged from original behaviour
        if (this.searchValue && !this.isSearchDisabled && this.selectedOperator === 'Equal') {
            const term = this.searchValue.toLowerCase();
            records = records.filter(rec =>
                (rec.newValueDisplay && rec.newValueDisplay.toLowerCase().includes(term)) ||
                (rec.oldValueDisplay && rec.oldValueDisplay.toLowerCase().includes(term))
            );
        }

        return records;
    }

    // ──────────────────────────────────────────────────────────────────────
    // Operator filter — pure JS, reads already-loaded filteredHistory
    // ──────────────────────────────────────────────────────────────────────

    _applyOperatorFilter(records) {
        if (!records || records.length === 0) return records;

        // Sniff type from the first record that has a real newValue
        const sample = records.find(r =>
            r.newValueDisplay && r.newValueDisplay !== '—'
        );

        if (!sample) {
            // Every record has a blank new value — operator is meaningless
            this._showTypeError(
                `No new values found for "${this.selectedField}". ` +
                `Cannot apply Greater Than / Less Than.`
            );
            return records;
        }

        const compareValue = this.searchValue ? this.searchValue.trim() : '';
        if (!compareValue) return records;

        const detectedType = this._detectType(compareValue);

        // Text and boolean values cannot be ordered — show error and bail
        if (detectedType === 'text' || detectedType === 'boolean') {
            this._showTypeError(
                `"${compareValue}" is a ${detectedType} value. ` +
                `Greater Than and Less Than only work with numbers or dates.`
            );
            return records;   // return all — never hide data silently on type mismatch
        }

        // Safe to compare — filter by newValue using the chosen operator
        const isGreater = this.selectedOperator === 'Greater Than';

        return records.filter(rec => {
            const val = rec.newValueDisplay;
            if (!val || val === '—') return false;

            if (detectedType === 'number') {
                // Strip commas from formatted numbers like "1,234.56"
                const num = parseFloat(val.replace(/,/g, ''));
                const ref = parseFloat(compareValue.replace(/,/g, ''));
                if (isNaN(num) || isNaN(ref)) return false;
                return isGreater ? num > ref : num < ref;
            }

            if (detectedType === 'date') {
                const d = Date.parse(val);
                const ref = Date.parse(compareValue);
                if (isNaN(d) || isNaN(ref)) return false;
                return isGreater ? d > ref : d < ref;
            }

            return true;
        });
    }

    // ── Detect type from a raw value string ───────────────────────────────
    // Returns: 'number' | 'date' | 'boolean' | 'text'
    _detectType(value) {
        if (!value || value === '—') return 'text';

        const v = value.trim();

        // Boolean — true/false/yes/no
        if (/^(true|false|yes|no)$/i.test(v)) return 'boolean';

        // Number — integer, decimal, negative, comma-formatted (e.g. "1,234.56")
        if (/^-?[\d,]+(\.\d+)?$/.test(v)) return 'number';

        // Date or DateTime — ISO (2024-01-15), MM/DD/YYYY, or anything JS Date.parse handles
        if (
            /^\d{4}-\d{2}-\d{2}/.test(v) ||   // ISO date / datetime
            /^\d{1,2}\/\d{1,2}\/\d{4}/.test(v) ||   // MM/DD/YYYY
            (!isNaN(Date.parse(v)) && isNaN(Number(v)))  // parseable date but not a plain number
        ) return 'date';

        return 'text';
    }

    // ── Warning toast for type mismatch ───────────────────────────────────
    // Resets operator to 'Equal' so the picklist snaps back automatically
    _showTypeError(message) {
        this.dispatchEvent(new ShowToastEvent({
            title: 'Operator Not Applicable',
            message: message,
            variant: 'warning',
            mode: 'dismissible'
        }));
        this.selectedOperator = 'Equal';
    }

    get hasRecords() { return this.displayedHistory.length > 0; }
    get hasTrackingConfig() { return this.trackingConfigLog.length > 0; }
    get totalRecords() { return this.displayedHistory.length; }
    get totalPages() { return Math.max(Math.ceil(this.totalRecords / this.pageSize), 1); }
    get normalizedCurrentPage() { return Math.min(this.currentPage, this.totalPages); }
    get isFirstPage() { return this.normalizedCurrentPage <= 1; }
    get isLastPage() { return this.normalizedCurrentPage >= this.totalPages; }
    get showPagination() { return this.totalRecords > this.pageSize; }
    get paginationLabel() {
        if (!this.hasRecords) return '0 records';

        const start = ((this.normalizedCurrentPage - 1) * this.pageSize) + 1;
        const end = Math.min(start + this.pageSize - 1, this.totalRecords);
        return `${start}-${end} of ${this.totalRecords}`;
    }

    get paginatedHistory() {
        const start = (this.normalizedCurrentPage - 1) * this.pageSize;
        return this.displayedHistory.slice(start, start + this.pageSize);
    }

    get kpiList() {
        const dateLabel = (this.selectedDateRange || 'selected range').toLowerCase();
        return [
            { id: 'caseChanges', number: this.caseChanges, label: 'Case changes', subject: dateLabel, color: 'kpiGreen' },
            { id: 'accountChanges', number: this.accountChanges, label: 'Account changes', subject: dateLabel, color: 'kpiBlue' },
            { id: 'contactChanges', number: this.contactChanges, label: 'Contact changes', subject: dateLabel, color: 'kpiBlue' },
            { id: 'objectsTracked', number: this.objectsTracked, label: 'Objects tracked', subject: 'objects active', color: 'kpiOrange' }
        ];
    }

    // ──────────────────────────────────────────────────────────────────────
    // Lifecycle
    // ──────────────────────────────────────────────────────────────────────

    connectedCallback() {
        this.initComponent();
    }

    disconnectedCallback() {
        if (this._debounceTimer) clearTimeout(this._debounceTimer);
    }

    // ──────────────────────────────────────────────────────────────────────
    // initComponent — unchanged from original
    // ──────────────────────────────────────────────────────────────────────

    async initComponent() {
        this.isLoading = true;

        try {
            const data = await getInitialData({
                objectName: this.selectedObject,
                fieldName: null,
                dateRange: this.selectedDateRange
            });

            this.objectOptions = data?.objectOptions?.length > 0
                ? data.objectOptions
                : ['Case', 'Account', 'Contact'];

            this.selectedObject = data?.selectedObject || this.objectOptions[0];
            this.fieldOptions = ['All fields', ...(data?.fieldOptions || [])];
            this.selectedField = 'All fields';
            this.selectedOperator = 'Equal';
            this.applyHistory(data?.history);

        } catch (error) {
            this.handleError(error);
        } finally {
            this.isLoading = false;
        }

        setTimeout(() => {
            this.loadStatsBackground();
            this.loadTrackingConfig();
        }, 0);
    }

    async loadStatsBackground() {
        try {
            const result = await getStatsSummary({ dateRange: this.selectedDateRange });
            this.applyStats(result);
        } catch (error) {
            this.handleError(error);
        }
    }

    async loadTrackingConfig() {
        try {
            const result = await getTrackingConfigLog();
            this.trackingConfigLog = (result || []).map((cfg, idx) => ({
                id: cfg.id || String(idx),
                objectName: cfg.objectName,
                fields: cfg.fields,
                status: cfg.isActive ? 'ON' : 'OFF',
                statusClass: cfg.isActive ? 'status-badge on' : 'status-badge off',
                date: cfg.dateIs || cfg.date
            }));
        } catch (error) {
            this.trackingConfigLog = [];
        }
    }

    // ──────────────────────────────────────────────────────────────────────
    // Dropdown handlers — toggles, all close each other
    // ──────────────────────────────────────────────────────────────────────

    toggleObjectDropdown(event) {
        event.stopPropagation();
        this.showObjectDropdown = !this.showObjectDropdown;
        this.showFieldDropdown = false;
        this.showDateDropdown = false;
        this.showOperatorDropdown = false;
    }

    toggleFieldDropdown(event) {
        event.stopPropagation();
        this.showFieldDropdown = !this.showFieldDropdown;
        this.showObjectDropdown = false;
        this.showDateDropdown = false;
        this.showOperatorDropdown = false;
    }

    toggleDateDropdown(event) {
        event.stopPropagation();
        this.showDateDropdown = !this.showDateDropdown;
        this.showObjectDropdown = false;
        this.showFieldDropdown = false;
        this.showOperatorDropdown = false;
    }

    toggleOperatorDropdown(event) {
        event.stopPropagation();
        this.showOperatorDropdown = !this.showOperatorDropdown;
        this.showObjectDropdown = false;
        this.showFieldDropdown = false;
        this.showDateDropdown = false;
    }

    // ──────────────────────────────────────────────────────────────────────
    // Selection handlers
    // ──────────────────────────────────────────────────────────────────────

    async selectObject(event) {
        event.stopPropagation();
        this.selectedObject = event.target.dataset.value;
        this.selectedField = 'All fields';
        this.selectedOperator = 'Equal';
        this.searchValue = '';
        this.resetPagination();
        this.showObjectDropdown = false;
        this.isLoading = true;

        try {
            const [fields, history] = await Promise.all([
                getTrackedFieldsForObject({ objectName: this.selectedObject }),
                getFieldHistory({
                    objectName: this.selectedObject,
                    fieldName: null,
                    dateRange: this.selectedDateRange
                })
            ]);

            this.fieldOptions = ['All fields', ...(fields || [])];
            this.applyHistory(history);

        } catch (e) {
            this.handleError(e);
        } finally {
            this.isLoading = false;
        }
    }

    async selectField(event) {
        event.stopPropagation();
        this.selectedField = event.target.dataset.value;
        this.selectedOperator = 'Equal';   // always reset operator when field changes
        this.searchValue = '';
        this.resetPagination();
        this.showFieldDropdown = false;
        this.isLoading = true;

        try {
            const result = await getFieldHistory({
                objectName: this.selectedObject,
                fieldName: this.selectedField === 'All fields' ? null : this.selectedField,
                dateRange: this.selectedDateRange
            });
            this.applyHistory(result);
        } catch (e) {
            this.handleError(e);
        } finally {
            this.isLoading = false;
        }
    }

    // Operator selection — purely client-side, no Apex, no spinner
    // @track on selectedOperator causes displayedHistory getter to re-evaluate automatically
    selectOperator(event) {
        event.stopPropagation();
        this.selectedOperator = event.target.dataset.value;
        this.resetPagination();
        this.showOperatorDropdown = false;
        // No Apex call. displayedHistory getter re-runs via reactivity.
        // If the type is incompatible, _applyOperatorFilter fires the toast and resets.
    }

    async selectDate(event) {
        event.stopPropagation();
        this.selectedDateRange = event.target.dataset.value;
        this.resetPagination();
        this.showDateDropdown = false;
        this.isLoading = true;

        try {
            const [history, stats] = await Promise.all([
                getFieldHistory({
                    objectName: this.selectedObject,
                    fieldName: this.selectedField === 'All fields' ? null : this.selectedField,
                    dateRange: this.selectedDateRange
                }),
                getStatsSummary({ dateRange: this.selectedDateRange })
            ]);

            this.applyHistory(history);
            this.applyStats(stats);

        } catch (e) {
            this.handleError(e);
        } finally {
            this.isLoading = false;
        }
    }

    // ──────────────────────────────────────────────────────────────────────
    // Search — debounced, client-side filter only
    // ──────────────────────────────────────────────────────────────────────

    handleSearchInput(event) {
        const val = event.target.value;
        if (this._debounceTimer) clearTimeout(this._debounceTimer);
        this._debounceTimer = setTimeout(() => {
            this.searchValue = val;
            this.resetPagination();
        }, this.DEBOUNCE_DELAY);
    }

    clearSearch() {
        this.searchValue = '';
        this.resetPagination();
        const input = this.template.querySelector('.search-input');
        if (input) input.value = '';
    }

    goToFirstPage() {
        this.currentPage = 1;
    }

    goToPreviousPage() {
        this.currentPage = Math.max(this.normalizedCurrentPage - 1, 1);
    }

    goToNextPage() {
        this.currentPage = Math.min(this.normalizedCurrentPage + 1, this.totalPages);
    }

    goToLastPage() {
        this.currentPage = this.totalPages;
    }

    handlePageSizeChange(event) {
        this.pageSize = Number(event.target.value);
        this.resetPagination();
    }

    // ──────────────────────────────────────────────────────────────────────
    // Button handlers — unchanged from original
    // ──────────────────────────────────────────────────────────────────────

    openTrackingConfig() {
        this.dispatchEvent(new ShowToastEvent({
            title: 'Tracking Config', message: 'Tracking Config panel opened.', variant: 'info'
        }));
    }
    @track showModal = false;
    handleCloseModal() {
        this.showModal = false;
    }
    async exportCsv() {
        if (!this.showModal) {
            this.showModal = true;
        } else {
            try {
                const csvData = await exportFieldHistoryCsv({
                    objectName: this.selectedObject,
                    fieldName: this.selectedField === 'All fields' ? null : this.selectedField,
                    dateRange: this.selectedDateRange
                });

                if (csvData) {
                    const base64 = btoa(unescape(encodeURIComponent(csvData)));
                    const dataUri = 'data:text/csv;base64,' + base64;
                    const fileName = `FieldHistory_${this.selectedObject}_${new Date().toISOString().slice(0, 10)}.csv`;

                    const link = document.createElement('a');
                    link.href = dataUri;
                    link.download = fileName;
                    link.style.display = 'none';
                    this.template.querySelector('.audit360-container').appendChild(link);
                    link.click();
                    this.template.querySelector('.audit360-container').removeChild(link);

                    this.dispatchEvent(new ShowToastEvent({
                        title: 'Success', message: 'CSV exported successfully!', variant: 'success'
                    }));
                }
            } catch (error) {
                this.handleError(error);
            }
        }
    }

    // ──────────────────────────────────────────────────────────────────────
    // Helpers — unchanged from original
    // ──────────────────────────────────────────────────────────────────────

    applyStats(result) {
        if (!result) return;
        this.caseChanges = this.formatNumber(result.caseChanges);
        this.accountChanges = this.formatNumber(result.accountChanges);
        this.contactChanges = this.formatNumber(result.contactChanges);
        this.objectsTracked = this.formatNumber(result.objectsTracked);
    }

    applyHistory(result) {
        this.filteredHistory = (result || []).map((rec, idx) => ({
            id: rec.id || String(idx),
            fieldName: rec.fieldName,
            oldValueDisplay: rec.oldValue || '—',
            oldValueClass: rec.oldValue ? 'old-value' : 'empty-dash',
            newValueDisplay: rec.newValue || '—',
            newValueClass: rec.newValue ? 'new-value' : 'empty-dash',
            changedBy: rec.changedBy,
            timestamp: rec.timestamp
        }));
        this.resetPagination();
    }

    resetPagination() {
        this.currentPage = 1;
    }

    formatNumber(num) {
        if (!num && num !== 0) return '0';
        if (num >= 1000000) return (num / 1000000).toFixed(1) + 'M';
        if (num >= 1000) return Math.round(num / 1000) + 'K';
        return String(num);
    }

    handleError(error) {
        const msg = error?.body?.message || error?.message || 'An unexpected error occurred.';
        this.dispatchEvent(new ShowToastEvent({ title: 'Error', message: msg, variant: 'error' }));
    }
}
