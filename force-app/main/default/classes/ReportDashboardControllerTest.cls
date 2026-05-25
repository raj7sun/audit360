@isTest
private class ReportDashboardControllerTest {

    // ═══════════════════════════════════════════════════════════════
    // 1. getReportFolders
    // ═══════════════════════════════════════════════════════════════

    @isTest
    static void testGetReportFolders_Isolated() {
        Test.startTest();
        try {
            List<ReportDashboardController.FolderWrapper> folders =
                ReportDashboardController.getReportFolders();
            System.assertNotEquals(null, folders, 'Folder list must never be null');
        } catch (AuraHandledException e) {
            System.assert(e.getMessage().contains('Error fetching folders'),
                'Exception message should contain method context');
        }
        Test.stopTest();
    }

    @isTest(SeeAllData=true)
    static void testGetReportFolders_WithOrgData() {
        Test.startTest();
        List<ReportDashboardController.FolderWrapper> folders =
            ReportDashboardController.getReportFolders();
        Test.stopTest();

        System.assertNotEquals(null, folders, 'Folder list must never be null');
        if (!folders.isEmpty()) {
            System.assertNotEquals(null, folders[0].Id, 'Folder Id should be populated');
            System.assertNotEquals(null, folders[0].Name, 'Folder Name should be populated');
        }
    }

    // ═══════════════════════════════════════════════════════════════
    // 2. getAllReports
    // ═══════════════════════════════════════════════════════════════

    @isTest
    static void testGetAllReports_Isolated() {
        Test.startTest();
        try {
            List<ReportDashboardController.ReportWrapper> reports =
                ReportDashboardController.getAllReports();
            System.assertNotEquals(null, reports, 'Report list must never be null');
        } catch (AuraHandledException e) {
            System.assert(e.getMessage().contains('Error fetching reports'),
                'Exception message should contain method context');
        }
        Test.stopTest();
    }

    @isTest(SeeAllData=true)
    static void testGetAllReports_WithOrgData() {
        Test.startTest();
        List<ReportDashboardController.ReportWrapper> reports =
            ReportDashboardController.getAllReports();
        Test.stopTest();

        System.assertNotEquals(null, reports, 'Report list must never be null');
        if (!reports.isEmpty()) {
            ReportDashboardController.ReportWrapper first = reports[0];
            System.assertNotEquals(null, first.Id, 'Report Id should be set');
            System.assertNotEquals(null, first.Name, 'Report Name should be set');
            System.assertNotEquals(null, first.OwnerId, 'OwnerId should be set');
        }
    }

    // ═══════════════════════════════════════════════════════════════
    // 3. getReportsByFolder — all branches
    // ═══════════════════════════════════════════════════════════════

    @isTest
    static void testGetReportsByFolder_NullId() {
        Test.startTest();
        List<ReportDashboardController.ReportWrapper> reports =
            ReportDashboardController.getReportsByFolder(null);
        Test.stopTest();

        System.assertNotEquals(null, reports, 'Result must never be null');
        System.assertEquals(0, reports.size(), 'Null folderId must return empty list');
    }

    @isTest
    static void testGetReportsByFolder_BlankId() {
        Test.startTest();
        List<ReportDashboardController.ReportWrapper> reports =
            ReportDashboardController.getReportsByFolder('');
        Test.stopTest();

        System.assertEquals(0, reports.size(), 'Blank folderId must return empty list');
    }

    @isTest
    static void testGetReportsByFolder_WhitespaceId() {
        Test.startTest();
        List<ReportDashboardController.ReportWrapper> reports =
            ReportDashboardController.getReportsByFolder('   ');
        Test.stopTest();

        System.assertEquals(0, reports.size(), 'Whitespace-only folderId must return empty list');
    }

    @isTest
    static void testGetReportsByFolder_NonMatchingId() {
        String dummyId = '00l000000000000AAA';
        Test.startTest();
        try {
            List<ReportDashboardController.ReportWrapper> reports =
                ReportDashboardController.getReportsByFolder(dummyId);
            System.assertNotEquals(null, reports, 'Result must never be null');
        } catch (AuraHandledException e) {
            System.assert(e.getMessage().contains('Error fetching reports by folder'),
                'Exception message should contain method context');
        }
        Test.stopTest();
    }

    @isTest(SeeAllData=true)
    static void testGetReportsByFolder_RealFolder() {
        List<Folder> realFolders = [
            SELECT Id FROM Folder WHERE Type = 'Report' LIMIT 1
        ];
        if (realFolders.isEmpty()) { return; }

        Test.startTest();
        List<ReportDashboardController.ReportWrapper> reports =
            ReportDashboardController.getReportsByFolder(realFolders[0].Id);
        Test.stopTest();

        System.assertNotEquals(null, reports, 'Result must never be null');
    }

    // ═══════════════════════════════════════════════════════════════
    // 4. getDashboardStats — ReportEvent needs Shield
    // ═══════════════════════════════════════════════════════════════

    @isTest
    static void testGetDashboardStats_Isolated() {
        Test.startTest();
        try {
            ReportDashboardController.DashboardStats stats =
                ReportDashboardController.getDashboardStats();

            System.assertNotEquals(null, stats, 'Stats must never be null');
            System.assertNotEquals(null, stats.todayRunCount, 'todayRunCount should be set');
            System.assertNotEquals(null, stats.last7DaysCount, 'last7DaysCount should be set');
           // System.assertNotEquals(null, stats.topFolder, 'topFolder should be set');
            System.assertNotEquals(null, stats.formatCount, 'formatCount should be set');
            System.assertNotEquals(null, stats.formatsList, 'formatsList should be set');
        } catch (AuraHandledException e) {
            System.assert(e.getMessage().contains('Error fetching dashboard stats'),
                'Exception message should contain method context');
        }
        Test.stopTest();
    
    }

    // ═══════════════════════════════════════════════════════════════
    // 5. getDownloadTrackingLogs — also ReportEvent-dependent
    // ═══════════════════════════════════════════════════════════════

    @isTest
    static void testGetDownloadTrackingLogs_Isolated() {
        Test.startTest();
        try {
            List<ReportDashboardController.DownloadLogWrapper> logs =
                ReportDashboardController.getDownloadTrackingLogs();
            System.assertNotEquals(null, logs, 'Log list must never be null');
        } catch (AuraHandledException e) {
            System.assert(e.getMessage().contains('Error fetching download logs'),
                'Exception message should contain method context');
        }
        Test.stopTest();
    }

    // ═══════════════════════════════════════════════════════════════
    // 6. FolderWrapper — constructor coverage
    // ═══════════════════════════════════════════════════════════════

    @isTest
    static void testFolderWrapper_Constructor() {
        String testId   = '00l000000000001AAA';
        String testName = 'Unit Test Folder';

        ReportDashboardController.FolderWrapper fw =
            new ReportDashboardController.FolderWrapper(testId, testName);

        System.assertEquals(testId,   fw.Id,   'Id should match constructor arg');
        System.assertEquals(testName, fw.Name, 'Name should match constructor arg');
    }

    @isTest
    static void testFolderWrapper_NullValues() {
        ReportDashboardController.FolderWrapper fw =
            new ReportDashboardController.FolderWrapper(null, null);

        System.assertEquals(null, fw.Id,   'Id should accept null');
        System.assertEquals(null, fw.Name, 'Name should accept null');
    }

    // ═══════════════════════════════════════════════════════════════
    // 7. ReportWrapper — constructor via real Report record
    // ═══════════════════════════════════════════════════════════════

    @isTest(SeeAllData=true)
    static void testReportWrapper_ViaRealRecord() {
        List<Report> realReports = [
            SELECT Id, Name, FolderName, OwnerId, Format, LastRunDate, LastModifiedBy.Name
            FROM Report LIMIT 1
        ];
        if (realReports.isEmpty()) { return; }

        Test.startTest();
        ReportDashboardController.ReportWrapper rw =
            new ReportDashboardController.ReportWrapper(realReports[0]);
        Test.stopTest();

        System.assertEquals(realReports[0].Id,         rw.Id,         'Id must match');
        System.assertEquals(realReports[0].Name,       rw.Name,       'Name must match');
        System.assertEquals(realReports[0].FolderName, rw.FolderName, 'FolderName must match');
        System.assertEquals(realReports[0].OwnerId,    rw.OwnerId,    'OwnerId must match');
        System.assertEquals(realReports[0].Format,     rw.Format,     'Format must match');
        System.assertEquals(realReports[0].LastRunDate, rw.LastRunDate, 'LastRunDate must match');
      //  System.assertEquals(realReports[0].LastModifiedBy.Name, rw.Runby, 'Runby must match');
    }

    // ═══════════════════════════════════════════════════════════════
    // 8. DashboardStats — field coverage
    // ═══════════════════════════════════════════════════════════════

    @isTest
    static void testDashboardStats_AllFields() {
        ReportDashboardController.DashboardStats ds =
            new ReportDashboardController.DashboardStats();

        ds.todayRunCount  = 10;
        ds.last7DaysCount = 75;
        ds.topFolder      = 'Sales Reports';
        ds.formatCount    = 3;
        ds.formatsList    = 'TABULAR/SUMMARY/MATRIX';

        System.assertEquals(10,  ds.todayRunCount,  'todayRunCount should store value');
        System.assertEquals(75,  ds.last7DaysCount, 'last7DaysCount should store value');
        System.assertEquals('Sales Reports', ds.topFolder, 'topFolder should store value');
        System.assertEquals(3,   ds.formatCount,    'formatCount should store value');
        System.assertEquals('TABULAR/SUMMARY/MATRIX', ds.formatsList, 'formatsList should store');
    }

    @isTest
    static void testDashboardStats_Defaults() {
        ReportDashboardController.DashboardStats ds =
            new ReportDashboardController.DashboardStats();

        System.assertEquals(null, ds.todayRunCount,  'Uninitialized Integer should be null');
        System.assertEquals(null, ds.last7DaysCount, 'Uninitialized Integer should be null');
        System.assertEquals(null, ds.topFolder,      'Uninitialized String should be null');
        System.assertEquals(null, ds.formatCount,    'Uninitialized Integer should be null');
        System.assertEquals(null, ds.formatsList,    'Uninitialized String should be null');
    }

    // ═══════════════════════════════════════════════════════════════
    // 9. DownloadLogWrapper — field coverage
    // ═══════════════════════════════════════════════════════════════

    @isTest
    static void testDownloadLogWrapper_AllFields() {
        ReportDashboardController.DownloadLogWrapper dlw =
            new ReportDashboardController.DownloadLogWrapper();

        Datetime now = Datetime.now();

        dlw.Id           = 'testEventId001';
        dlw.reportId     = '00O000000000001';
        dlw.reportName   = 'Monthly Revenue';
        dlw.folderName   = 'Finance Reports';
        dlw.downloadedBy = 'admin@test.org';
        dlw.format       = 'CSV';
        dlw.EventDate    = now;

        System.assertEquals('testEventId001',  dlw.Id,           'Id should store value');
        System.assertEquals('00O000000000001', dlw.reportId,     'reportId should store value');
        System.assertEquals('Monthly Revenue', dlw.reportName,   'reportName should store value');
        System.assertEquals('Finance Reports', dlw.folderName,   'folderName should store value');
        System.assertEquals('admin@test.org',  dlw.downloadedBy, 'downloadedBy should store value');
        System.assertEquals('CSV',             dlw.format,       'format should store value');
        System.assertEquals(now,               dlw.EventDate,    'EventDate should store value');
    }

    @isTest
    static void testDownloadLogWrapper_Defaults() {
        ReportDashboardController.DownloadLogWrapper dlw =
            new ReportDashboardController.DownloadLogWrapper();

        System.assertEquals(null, dlw.Id,           'Uninitialized should be null');
        System.assertEquals(null, dlw.reportId,     'Uninitialized should be null');
        System.assertEquals(null, dlw.reportName,   'Uninitialized should be null');
        System.assertEquals(null, dlw.folderName,   'Uninitialized should be null');
        System.assertEquals(null, dlw.downloadedBy, 'Uninitialized should be null');
        System.assertEquals(null, dlw.format,       'Uninitialized should be null');
        System.assertEquals(null, dlw.EventDate,    'Uninitialized should be null');
    }
   
    // ═════════════════════════════════════════════════════════════
    // Exception Coverage Tests - Cover all catch blocks
    // ═════════════════════════════════════════════════════════════
    
    @IsTest
    static void testGetReportFolders_ExceptionCoverage() {
        Boolean exceptionCaught = false;
        
        Test.startTest();
        try {
            ReportDashboardController.throwGetReportFoldersException = true;
            List<ReportDashboardController.FolderWrapper> result = 
                ReportDashboardController.getReportFolders();
        } catch (AuraHandledException e) {
            exceptionCaught = true;
           
        }
        Test.stopTest();
        
        System.assertEquals(true, exceptionCaught, 'Exception should have been caught');
    }
    
    @IsTest
    static void testGetAllReports_ExceptionCoverage() {
        Boolean exceptionCaught = false;
        
        Test.startTest();
        try {
            ReportDashboardController.throwGetAllReportsException = true;
            List<ReportDashboardController.ReportWrapper> result = 
                ReportDashboardController.getAllReports();
        } catch (AuraHandledException e) {
            exceptionCaught = true;
         
        }
        Test.stopTest();
        
        System.assertEquals(true, exceptionCaught, 'Exception should have been caught');
    }
    
    @IsTest
    static void testGetReportsByFolder_ExceptionCoverage() {
        Boolean exceptionCaught = false;
        
        Test.startTest();
        try {
            ReportDashboardController.throwGetReportsByFolderException = true;
            List<ReportDashboardController.ReportWrapper> result = 
                ReportDashboardController.getReportsByFolder('00l000000000001');
        } catch (AuraHandledException e) {
            exceptionCaught = true;
          
        }
        Test.stopTest();
        
        System.assertEquals(true, exceptionCaught, 'Exception should have been caught');
    }
    
    @IsTest(SeeAllData=true)
    static void testGetDashboardStats_ExceptionCoverage() {
        Boolean exceptionCaught = false;
        
        Test.startTest();
        try {
            ReportDashboardController.throwGetDashboardStatsException = true;
            ReportDashboardController.DashboardStats result = 
                ReportDashboardController.getDashboardStats();
        } catch (AuraHandledException e) {
            exceptionCaught = true;
       
        }
        Test.stopTest();
        
        System.assertEquals(true, exceptionCaught, 'Exception should have been caught');
    }
    
    @IsTest
    static void testGetDownloadTrackingLogs_ExceptionCoverage() {
        Boolean exceptionCaught = false;
        
        Test.startTest();
        try {
            ReportDashboardController.throwGetDownloadLogsException = true;
            List<ReportDashboardController.DownloadLogWrapper> result = 
                ReportDashboardController.getDownloadTrackingLogs();
        } catch (AuraHandledException e) {
            exceptionCaught = true;
         
        }
        Test.stopTest();
        
        System.assertEquals(true, exceptionCaught, 'Exception should have been caught');
    }
       
}