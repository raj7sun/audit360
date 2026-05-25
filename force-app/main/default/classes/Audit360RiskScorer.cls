/**
 * Audit360RiskScorer.cls
 *
 * Purpose : Score a SetupAuditTrail row using the risk matrix.
 *           Called server-side for export, mirrored in audit360RiskScorer.js for UI.
 *
 * Risk Levels  : Critical (4) > High (3) > Medium (2) > Low (1)
 * Base Scores  : mapped from Action type
 * Escalations  : applied as multipliers / overrides per matrix
 */
public without sharing class Audit360RiskScorer {

    public enum RiskLevel { LOW, MEDIUM, HIGH, CRITICAL }

    /* ─── Public entry point ─────────────────────────── */
    public static RiskLevel score(SetupAuditTrail evt) {
        return score(evt.Action, evt.Section, evt.CreatedDate, evt.CreatedById);
    }

    public static RiskLevel score(
        String action,
        String section,
        DateTime createdDate,
        String createdById
    ) {
        if (String.isBlank(action)) return RiskLevel.LOW;

        String a = action.toLowerCase();

        // ── Direct Critical overrides ───────────────────
        if (a.contains('suorgadminlogin'))             return RiskLevel.CRITICAL;
        if (a.contains('sendemailaccesscontrol'))       return RiskLevel.CRITICAL;
        if (a.contains('deactivateduser'))              return RiskLevel.CRITICAL; // cross-module
        if (a.contains('permsetunassign'))              return checkBulkUnassign(a); // bulk check

        // ── High base ───────────────────────────────────
        if (a.contains('dkimrotation'))                 return checkDkimExpiry(a);
        if (a.contains('emailadmin') || section == 'Email Admin')
            return RiskLevel.HIGH;

        // ── Medium base ─────────────────────────────────
        if (a.contains('deactivatedinteractiondefversion'))
            return isOutsideDeployWindow(createdDate) ? RiskLevel.MEDIUM : RiskLevel.LOW;
        if (a.contains('changedvalidationactive'))
            return RiskLevel.MEDIUM; // deactivation in prod

        // ── Low base ────────────────────────────────────
        if (a.contains('permsetassign'))    return RiskLevel.LOW;
        if (a.contains('groupmembership'))  return RiskLevel.LOW;

        // ── Outside business hours escalation ───────────
        if (isOutsideBusinessHours(createdDate)) return RiskLevel.MEDIUM;

        return RiskLevel.LOW;
    }

    /* ─── Escalation helpers ─────────────────────────── */

    // Bulk unassign: ≥20 events in 60s = Critical
    // (Frequency check is done in trigger/batch — here we inspect action text)
    private static RiskLevel checkBulkUnassign(String action) {
        // "bulk" keyword injected by Audit360 batch job into Display field
        if (action.contains('bulk') || action.contains('20+')) return RiskLevel.CRITICAL;
        return RiskLevel.HIGH;
    }

    // DKIM within 5 days of expiry → High
    private static RiskLevel checkDkimExpiry(String action) {
        return RiskLevel.HIGH; // expiry date cross-check done in nightly job
    }

    // Outside 09:00–17:00 org local time
    private static Boolean isOutsideBusinessHours(DateTime dt) {
        if (dt == null) return false;
        Integer hour = dt.hourGmt(); // adjust for org TZ as needed
        return hour < 9 || hour >= 17;
    }

    // Outside a deploy window (Mon–Fri 18:00–22:00 or Sat–Sun)
    private static Boolean isOutsideDeployWindow(DateTime dt) {
        if (dt == null) return true;
        Integer dow  = Integer.valueOf(dt.format('u'));   // 1=Mon … 7=Sun
        Integer hour = dt.hourGmt();
        Boolean isWeekend      = (dow == 6 || dow == 7);
        Boolean isDeployWindow = (hour >= 18 && hour < 22);
        return isWeekend || !isDeployWindow;
    }

    /* ─── String representation for Apex / export ────── */
    public static String scoreAsString(SetupAuditTrail evt) {
        return toTitleCase(score(evt));
    }

    /**
     * scoreFromMap — accepts the Map<String,Object> rows returned by
     * Audit360QueryService.querySetupAuditForExport() so that
     * Audit360ExportService can score rows without a SetupAuditTrail SObject.
     *
     * Expected keys: 'Action', 'Section', 'CreatedDate'
     */
    public static String scoreFromMap(Map<String, Object> row) {
        String   action      = (String)   row.get('Action');
        String   section     = (String)   row.get('Section');
        DateTime createdDate = (DateTime) row.get('CreatedDate');
        String   createdById = (String)   row.get('CreatedById');
        return toTitleCase(score(action, section, createdDate, createdById));
    }

    /* ─── Private: enum → "Critical" / "High" / etc. ── */
    private static String toTitleCase(RiskLevel level) {
        String s = level.name();                        // e.g. "CRITICAL"
        return s.substring(0, 1)
             + s.substring(1).toLowerCase();            // → "Critical"
    }
}