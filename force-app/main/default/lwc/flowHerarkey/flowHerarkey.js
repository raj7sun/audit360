import { LightningElement, track } from 'lwc';
import getAllFlows         from '@salesforce/apex/FlowExplorerService.getAllFlows';
import syncFlowHierarchy  from '@salesforce/apex/FlowExplorerService.syncFlowHierarchy';
import getHierarchyFromDB from '@salesforce/apex/FlowExplorerService.getHierarchyFromDB';

const PAGE_SIZE = 10;   // rows per page

function debounce(fn, delay) {
    let timer;
    return function (...args) {
        clearTimeout(timer);
        timer = setTimeout(() => fn.apply(this, args), delay);
    };
}

export default class FlowExplorer extends LightningElement {

    /* ── Loading flags ────────────────────────────────────────────────────── */
    @track isLoading      = true;
    @track isSyncing      = false;
    @track isModalLoading = false;

    /* ── Filter / search ─────────────────────────────────────────────────── */
    @track activeFilter   = 'all';
    @track searchValue    = '';

    /* ── Messages ────────────────────────────────────────────────────────── */
    @track errorMessage = '';
    @track syncMessage  = '';
    @track syncSuccess  = false;

    /* ── Data ────────────────────────────────────────────────────────────── */
    @track _allFlows = [];

    /* ── Pagination ──────────────────────────────────────────────────────── */
    @track currentPage = 1;

    /* ── Modal ───────────────────────────────────────────────────────────── */
    @track showModal        = false;
    @track selectedFlowName = '';
    @track _hierarchyNodes  = [];
    @track _hierarchyStats  = { totalFlows: 0, totalSubflows: 0, maxDepth: 0 };

    _debouncedSearch = debounce(val => {
        this.searchValue = val;
        this.currentPage = 1;   // reset to page 1 on new search
    }, 350);

    /* ── Lifecycle ───────────────────────────────────────────────────────── */
    connectedCallback() { this._loadFlows(); }

    /* ── Data loading ────────────────────────────────────────────────────── */
    _loadFlows() {
        this.isLoading    = true;
        this.errorMessage = '';

        getAllFlows()
            .then(data => {
                console.log('[FlowExplorer] getAllFlows count:', data ? data.length : 0);

                /*
                 * HOW TO CONFIRM Flow_Hierarchy__c data is loading:
                 * Check the first record's lastSynced field:
                 *   "Not synced — click Update Flow Hierarchy"
                 *       → data came from FlowDefinitionView fallback
                 *       → Flow_Hierarchy__c is empty → run sync first
                 *   An actual date/time like "5/26/2026, 3:00 PM"
                 *       → data came from Flow_Hierarchy__c ✅
                 *
                 * Also check hasHierarchyData:
                 *   false → subflow JSON not stored yet → run sync
                 *   true  → Full_Hierarchy_JSON__c is populated ✅
                 */
                if (data && data.length > 0) {
                    console.log('[FlowExplorer] first record lastSynced:', data[0].lastSynced);
                    console.log('[FlowExplorer] first record hasHierarchyData:', data[0].hasHierarchyData);
                    console.log('[FlowExplorer] source:', data[0].lastSynced === 'Not synced — click Update Flow Hierarchy'
                        ? 'FlowDefinitionView FALLBACK — run Update Flow Hierarchy'
                        : 'Flow_Hierarchy__c DB ✅');
                }

                this._allFlows   = (data || []).map(f => this._mapFlow(f));
                this.currentPage = 1;
            })
            .catch(err => {
                console.error('[FlowExplorer] getAllFlows error:', JSON.stringify(err));
                this.errorMessage = err?.body?.message || 'Error loading flows';
            })
            .finally(() => { this.isLoading = false; });
    }

    /* ── Sync handler ────────────────────────────────────────────────────── */
    handleSyncClick() {
        this.isSyncing   = true;
        this.syncMessage = '';
        this.syncSuccess = false;

        syncFlowHierarchy()
            .then(result => {
                console.log('[FlowExplorer] sync result:', JSON.stringify(result));
                this.syncSuccess = result.success;
                this.syncMessage = result.message + (result.syncedAt ? ' (' + result.syncedAt + ')' : '');
                if (result.success) this._loadFlows();
            })
            .catch(err => {
                console.error('[FlowExplorer] sync error:', JSON.stringify(err));
                this.syncSuccess = false;
                this.syncMessage = 'Sync failed: ' + (err?.body?.message || 'Unknown error');
            })
            .finally(() => { this.isSyncing = false; });
    }

    handleRefresh() {
        this._allFlows = [];
        this._loadFlows();
    }

    /* ── KPI counts ──────────────────────────────────────────────────────── */
    get totalFlows()    { return this._allFlows.length; }
    get activeFlows()   { return this._allFlows.filter(f => f.status === 'Active').length; }
    get inactiveFlows() { return this._allFlows.filter(f => f.status !== 'Active' && f.flowType !== 'Scheduled').length; }
    get scheduledFlows(){ return this._allFlows.filter(f => f.flowType === 'Scheduled').length; }

    /* ── Banner flags ────────────────────────────────────────────────────── */
    get hasErrorMessage() { return !!this.errorMessage; }
    get hasSyncMessage()  { return !!this.syncMessage; }
    get syncBannerClass() { return this.syncSuccess ? 'sync-banner sync-banner-success' : 'sync-banner sync-banner-error'; }

    /* ── Filter + search (full list, used for pagination too) ────────────── */
    get _filteredFlows() {
        let rows = this._allFlows.filter(f => Number(f.subflowCount) > 0);
        if (this.activeFilter === 'active')    rows = rows.filter(f => f.status === 'Active');
        if (this.activeFilter === 'inactive')  rows = rows.filter(f => f.status !== 'Active');
        if (this.activeFilter === 'scheduled') rows = rows.filter(f => f.flowType === 'Scheduled');
        const q = this.searchValue.trim().toLowerCase();
        if (q) rows = rows.filter(f =>
            f.label.toLowerCase().includes(q) ||
            f.apiName.toLowerCase().includes(q)
        );
        return rows;
    }

    /* ── Pagination ──────────────────────────────────────────────────────── */
    get totalPages()   { return Math.max(1, Math.ceil(this._filteredFlows.length / PAGE_SIZE)); }
    get hasPrev()      { return this.currentPage > 1; }
    get hasNext()      { return this.currentPage < this.totalPages; }

    /*
     * LWC HTML does NOT allow expressions in attributes:
     *   disabled={!hasPrev}   ← LWC1058 error
     *   disabled={!hasNext}   ← LWC1058 error
     * Solution: expose positive boolean getters that the template binds directly.
     */
    get isPrevDisabled() { return !this.hasPrev; }
    get isNextDisabled() { return !this.hasNext; }
    get pageLabel()    { return 'Page ' + this.currentPage + ' of ' + this.totalPages; }
    get pageStart()    { return (this.currentPage - 1) * PAGE_SIZE + 1; }
    get pageEnd()      { return Math.min(this.currentPage * PAGE_SIZE, this._filteredFlows.length); }
    get totalFiltered(){ return this._filteredFlows.length; }

    // This is what the table renders — current page slice only
    get pagedFlows() {
        const start = (this.currentPage - 1) * PAGE_SIZE;
        return this._filteredFlows.slice(start, start + PAGE_SIZE);
    }

    get hasRows()  { return this._filteredFlows.length > 0; }

    // Page number buttons array
    get pageNumbers() {
        const pages  = [];
        const total  = this.totalPages;
        const curr   = this.currentPage;

        /*
         * Show max 5 page buttons with ellipsis logic:
         *   [1] ... [curr-1] [curr] [curr+1] ... [last]
         * For small page counts show all.
         */
        if (total <= 7) {
            for (let i = 1; i <= total; i++) {
                pages.push({ num: i, label: String(i), isCurrent: i === curr, isEllipsis: false, pageClass: i === curr ? 'pg-btn pg-num pg-current' : 'pg-btn pg-num' });
            }
        } else {
            const show = new Set([1, total, curr, curr - 1, curr + 1].filter(n => n >= 1 && n <= total));
            let prev = 0;
            [...show].sort((a, b) => a - b).forEach(n => {
                if (prev && n - prev > 1) pages.push({ num: -1, label: '...', isCurrent: false, isEllipsis: true });
                pages.push({ num: n, label: String(n), isCurrent: n === curr, isEllipsis: false, pageClass: n === curr ? 'pg-btn pg-num pg-current' : 'pg-btn pg-num' });
                prev = n;
            });
        }
        return pages;
    }

    handlePrev()    { if (this.hasPrev) this.currentPage--; }
    handleNext()    { if (this.hasNext) this.currentPage++; }
    handlePageClick(evt) {
        const n = parseInt(evt.currentTarget.dataset.page, 10);
        if (n > 0) this.currentPage = n;
    }

    /* ── Filter buttons ──────────────────────────────────────────────────── */
    get btnAllClass()       { return this.activeFilter === 'all'       ? 'btn-filter btn-filter-all-selected'       : 'btn-filter'; }
    get btnActiveClass()    { return this.activeFilter === 'active'    ? 'btn-filter btn-filter-active-selected'    : 'btn-filter'; }
    get btnInactiveClass()  { return this.activeFilter === 'inactive'  ? 'btn-filter btn-filter-inactive-selected'  : 'btn-filter'; }
    get btnScheduledClass() { return this.activeFilter === 'scheduled' ? 'btn-filter btn-filter-scheduled-selected' : 'btn-filter'; }

    handleFilterClick(evt) {
        this.activeFilter = evt.currentTarget.dataset.filter;
        this.currentPage  = 1;   // always reset to page 1 when filter changes
    }
    handleSearchInput(evt) { this._debouncedSearch(evt.target.value); }
    clearSearch() {
        this.searchValue = '';
        this.currentPage = 1;
    }

    /* ── Modal ───────────────────────────────────────────────────────────── */
    openSubflowModal(evt) {
        this.selectedFlowName = evt.currentTarget.dataset.flowName;
        this.showModal        = true;
        this.isModalLoading   = true;
        this._hierarchyNodes  = [];
        this._hierarchyStats  = { totalFlows: 0, totalSubflows: 0, maxDepth: 0 };

        getHierarchyFromDB({ flowLabel: this.selectedFlowName })
            .then(result => {
                console.log('[FlowExplorer] hierarchy from DB:', JSON.stringify(result));
                if (!result) return;

                this._hierarchyNodes = (result.nodes || []).map(n => ({
                    flowName        : n.flowName,
                    subflowCount    : n.subflowCount  || 0,
                    subflowNames    : n.subflowNames  || [],
                    depth           : n.depth         || 0,
                    isRoot          : n.isRoot        || false,
                    parentFlow      : n.parentFlow    || null,
                    connector       : n.isRoot ? '┌─' : '├─',
                    nodeClass       : 'tree-node tree-node-depth-' + Math.min(n.depth || 0, 3),
                    subflowNamesStr : (n.subflowNames && n.subflowNames.length)
                                      ? n.subflowNames.join(', ') : '—'
                }));

                this._hierarchyStats = {
                    totalFlows    : result.totalFlows    || 0,
                    totalSubflows : result.totalSubflows || 0,
                    maxDepth      : result.maxDepth      || 0
                };
            })
            .catch(err => {
                console.error('[FlowExplorer] hierarchy error:', JSON.stringify(err));
            })
            .finally(() => { this.isModalLoading = false; });
    }

    closeModal()           { this.showModal = false; }
    clearSyncMessage()     { this.syncMessage = ''; }
    stopPropagation(evt)   { evt.stopPropagation(); }

    /* ── Hierarchy getters ───────────────────────────────────────────────── */
    get hierarchyNodes()         { return this._hierarchyNodes; }
    get hierarchyTableRows()     { return this._hierarchyNodes; }
    get hasHierarchyNodes()      { return this._hierarchyNodes.length > 0; }
    get hierarchyTotalFlows()    { return this._hierarchyStats.totalFlows; }
    get hierarchyTotalSubflows() { return this._hierarchyStats.totalSubflows; }
    get hierarchyDepth()         { return this._hierarchyStats.maxDepth; }

    /* ── Map Apex DTO → display object ──────────────────────────────────── */
    _mapFlow(f) {
        const type   = this._formatType(f.processType);
        const status = f.status || 'Inactive';

        /*
         * ROOT CAUSE of version showing v— and subflow count showing 0:
         *
         * f.versionNumber comes from Flow_Hierarchy__c.Version_Number__c
         * Apex returns Number fields as actual numbers, including 0.
         * The old check (f.versionNumber > 0) treated 0 as missing → showed '—'
         * Fix: show '—' only when null/undefined, show 0 when genuinely 0.
         *
         * f.subflowCount = 0 is VALID (leaf flow, no subflows).
         * The button must still render — just disabled when count is 0.
         * Show the actual count (even 0) in the pill so user knows it's synced.
         */
        const vc          = f.versionNumber;
        const sc          = f.subflowCount;
        const hasSubflows = (sc != null && sc > 0);

        // Log raw values once so developer can confirm mapping in console
        console.log('[_mapFlow]', f.masterLabel,
            '| version:', vc,
            '| subflowCount:', sc,
            '| lastModifiedDate:', f.lastModifiedDate,
            '| lastSynced:', f.lastSynced
        );

        return {
            id              : f.flowId,
            label           : f.masterLabel        || '—',
            apiName         : f.apiName            || f.masterLabel || '—',
            flowType        : type,
            status          : status,
            // Show '—' only when null/undefined — show actual number including 0
            lastModifiedDate: (f.lastModifiedDate != null && f.lastModifiedDate !== '')
                              ? f.lastModifiedDate : '—',
            versionNumber   : (vc != null) ? vc : '—',
            subflowCount    : (sc != null) ? sc : 0,
            lastSynced      : f.lastSynced         || 'Not synced',
            hasHierarchyData: f.hasHierarchyData   || false,
            statusClass     : this._statusClass(status),
            typeClass       : this._typeClass(f.processType),
            // ENABLED when subflowCount > 0, DISABLED when 0 (leaf flow)
            isSubflowDisabled: !hasSubflows,
            subflowBtnClass : hasSubflows
                              ? 'btn-subflow'
                              : 'btn-subflow btn-subflow-disabled',
            subflowBtnTitle : hasSubflows ? 'View flow hierarchy' : 'No subflows configured'
        };
    }

    _formatType(t) {
        const map = {
            Flow: 'Screen Flow', AutoLaunchedFlow: 'Auto-Launched',
            Workflow: 'Workflow', InvocableProcess: 'Process Builder',
            CustomEvent: 'Platform Event', ActionCadenceFlow: 'Cadence',
            Survey: 'Survey', OrchestrationFlow: 'Orchestration'
        };
        return map[t] || t || 'Unknown';
    }

    _statusClass(s) {
        const m = {
            Active: 'badge badge-active', Inactive: 'badge badge-inactive',
            Draft: 'badge badge-draft',   Obsolete: 'badge badge-obsolete'
        };
        return m[s] || 'badge badge-inactive';
    }

    _typeClass(t) {
        if (!t) return 'badge type-badge';
        if (t === 'Flow')             return 'badge type-badge-screen';
        if (t === 'AutoLaunchedFlow') return 'badge type-badge-autolaunched';
        if (t.toLowerCase().includes('schedule')) return 'badge type-badge-scheduled';
        if (t.toLowerCase().includes('record'))   return 'badge type-badge-record';
        return 'badge type-badge';
    }
}
