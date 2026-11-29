param(
    [ValidateSet('Build', 'Run')]
    [string]$Action = 'Build',
    [string]$DevEcoHome = 'D:\Program Files\DevEco Studio',
    [string]$CodexWorkspace = 'E:\Codex\Workspace\YunshuTime-harmony',
    [string]$DeviceId = '',
    [ValidatePattern('^[A-Za-z0-9-]{1,24}$')]
    [string]$RunId = (Get-Date -Format 'yyyyMMddHHmmss'),
    [ValidateSet('All', 'Core', 'Verify', 'Restart', 'LocalRecovery', 'Visual', 'Cloud', 'Partner', 'CloudLoginReady', 'LoginAgreement', 'About', 'AppUpdate', 'SemesterDate', 'CourseSections', 'ClockControls', 'ShareTexts', 'ShareOptions', 'MailFallback', 'CloudAutomatic', 'CloudConflict', 'CloudRecovery', 'CloudExamRecovery', 'Transition', 'FilesProbe', 'ImageProbe', 'Image', 'AlbumExport', 'AlbumRecovery', 'CalendarFiles', 'CalendarNative', 'CalendarShare', 'Json', 'Themes', 'NativeSystem', 'NativeObserve', 'NativeToggle', 'ReminderOptions', 'EduObserve', 'EduLogin', 'EduFlow', 'EduAiFlow', 'Background', 'BackgroundLimit', 'BackgroundSeries', 'BackgroundRecovery', 'ExamGrid', 'ExamGridPrepare', 'ExamGridVerify', 'ExamGridRecovery', 'WeekPager', 'Widget', 'WidgetSmallAdd', 'WidgetDisplay', 'WidgetDisplayProbe', 'WidgetRecovery')]
    [string]$Phase = 'All',
    [string]$CredentialsPath = '',
    [string]$OwnedPhotoCleanupUri = '',
    [string]$OwnedHistoryIds = '',
    [string]$OwnedAlbumTitle = '',
    [ValidateSet('', 'light', 'dark', 'system')]
    [string]$ThemeRestoreMode = '',
    [ValidateRange(0, 60000)]
    [int]$ObserveHoldMs = 0,
    [ValidateSet('gxstnu', 'guat')]
    [string]$ObserveSchoolId = 'gxstnu',
    [switch]$InspectEduInput
)

$ErrorActionPreference = 'Stop'
$projectRoot = Split-Path -Parent $PSScriptRoot
$workRoot = Join-Path $CodexWorkspace 'e2e'
$toolTemp = 'E:\Codex\Temp'
$stamp = Get-Date -Format 'yyyyMMdd-HHmmss-fff'
$runRoot = Join-Path $workRoot "$Action-$stamp"
New-Item -ItemType Directory -Path $runRoot, $toolTemp -Force | Out-Null
$previousSdk = $env:DEVECO_SDK_HOME
$previousJava = $env:JAVA_HOME
$previousTemp = $env:TEMP
$previousTmp = $env:TMP
$previousTmpDir = $env:TMPDIR
$previousHvigorHome = $env:HVIGOR_USER_HOME

function Invoke-DeviceCommand {
    param([string]$Command, [string]$LogName)
    $lines = [System.Collections.Generic.List[string]]::new()
    & $script:hdcExe -t $DeviceId shell $Command 2>&1 |
        Tee-Object -FilePath (Join-Path $runRoot $LogName) |
        ForEach-Object {
            $lines.Add([string]$_)
            $_ | Out-Host
        }
    $exitCode = $LASTEXITCODE
    if ($exitCode -ne 0) { throw "hdc failed ($exitCode) during $LogName; private command arguments are not logged" }
    return ($lines -join "`n")
}

function Invoke-TestPhase {
    param([string]$Suite, [int]$ExpectedCount, [string]$Marker, [string]$LogName, [int]$CapacityStep = 0)
    $caseTimeout = if ($Suite -in @('YunshuClockTransition', 'YunshuClockControls', 'YunshuNativeSystem', 'YunshuEduFlow', 'YunshuEduAiFlow', 'YunshuAbout', 'YunshuBackgroundHistoryLimit', 'YunshuExamGridPrepare', 'YunshuWidgetDisplay')) { 1200000 } else { 600000 }
    $command = "aa test -b com.yunshu.timetable -m entry_test -s unittest OpenHarmonyTestRunner -s class $Suite -s e2eRun $RunId -s timeout $caseTimeout -s breakOnError true -w 1800000"
    if ($Suite -eq 'YunshuBackgroundCapacityStep') {
        if ($CapacityStep -lt 1 -or $CapacityStep -gt 11) { throw 'Capacity step must be 1 through 11' }
        $command += " -s e2eBgStep $CapacityStep"
    } elseif ($CapacityStep) { throw 'CapacityStep is limited to the actual native capacity-step suite' }
    if ($OwnedAlbumTitle) {
        if ($Suite -ne 'YunshuAlbumRecovery' -or $OwnedAlbumTitle -notmatch '^课表-第([1-9]|[1-4][0-9]|5[0-2])周-[0-9]{13}$') {
            throw 'OwnedAlbumTitle is limited to the exact prior real product save title in AlbumRecovery'
        }
        $command += " -s e2eAlbumTitle $OwnedAlbumTitle"
    } elseif ($Suite -eq 'YunshuAlbumRecovery') { throw 'AlbumRecovery requires the exact title from the prior genuine product save log' }
    if ($ObserveHoldMs) {
        if ($Suite -ne 'YunshuEduObserve' -or $ObserveHoldMs -lt 1000) { throw 'ObserveHoldMs requires EduObserve and 1000 to 60000 milliseconds' }
        $command += " -s e2eObserveHoldMs $ObserveHoldMs"
    }
    if ($Suite -eq 'YunshuEduObserve') {
        $command += " -s e2eSchool $ObserveSchoolId"
    } elseif ($ObserveSchoolId -ne 'gxstnu') { throw 'ObserveSchoolId is limited to EduObserve' }
    if ($ThemeRestoreMode) {
        if ($Suite -ne 'YunshuWidgetRecovery') { throw 'ThemeRestoreMode is limited to the explicit WidgetRecovery phase' }
        $command += " -s e2eThemeRestoreMode $ThemeRestoreMode"
    }
    if ($OwnedPhotoCleanupUri) {
        if ($Suite -notin @('YunshuBackground', 'YunshuBackgroundRecovery') -or $OwnedPhotoCleanupUri -notmatch '^file://media/Photo/[0-9]+/[A-Za-z0-9_-]+/E2E-bg[A-Za-z0-9-]+-Background-[0-9]+\.png$') {
            throw 'OwnedPhotoCleanupUri is limited to an exact genuine E2E background asset returned by the prior system creation request'
        }
        $command += " -s e2eOwnedPhotoCleanupUri $OwnedPhotoCleanupUri"
    }
    if ($Suite -eq 'YunshuBackgroundRecovery') {
        if (-not $OwnedPhotoCleanupUri -or $OwnedHistoryIds -notmatch '^[1-9]\d*(?:-[1-9]\d*)*$') {
            throw 'BackgroundRecovery requires the exact prior owned photo URI and explicitly identified positive history IDs'
        }
        $command += " -s e2eOwnedHistoryIds $OwnedHistoryIds"
    } elseif ($OwnedHistoryIds) { throw 'OwnedHistoryIds is limited to BackgroundRecovery' }
    if ($Suite -in @('YunshuCloudAccount', 'YunshuPartner', 'YunshuCloudLoginReady', 'YunshuLoginAgreement', 'YunshuShareTexts', 'YunshuShareOptions', 'YunshuCloudAutomatic', 'YunshuCloudConflict', 'YunshuCloudRecovery', 'YunshuCloudExamRecovery', 'YunshuEduLogin', 'YunshuEduFlow', 'YunshuEduAiFlow')) {
        if (-not $CredentialsPath) { throw 'Authenticated phase requires a private JSON CredentialsPath with account and password fields' }
        $credentials = Get-Content -LiteralPath $CredentialsPath -Raw | ConvertFrom-Json
        # This CLI harness accepts a restricted argument alphabet, rather than
        # interpolating arbitrary private text into a device shell command.
        if ([string]$credentials.account -notmatch '^[A-Za-z0-9_@.+-]+$' -or
            [string]$credentials.password -notmatch '^[A-Za-z0-9_@.+-]+$') {
            throw 'Credentials do not fit the safe CLI argument alphabet; use normal UI login for this account'
        }
        $command += " -s e2eAccount $($credentials.account) -s e2ePassword $($credentials.password)"
    }
    if ($InspectEduInput) {
        if ($Suite -ne 'YunshuEduLogin') { throw 'InspectEduInput is limited to the real EduLogin diagnostic' }
        $command += ' -s e2eInspectInput true'
    }
    $report = Invoke-DeviceCommand -Command $command -LogName $LogName
    # Hypium may finishTest(..., 0) even when assertions failed. Require its
    # actual summary, every expected pass, and the final UI assertion marker.
    $summary = [regex]::Match($report, 'Tests run:\s*(\d+),\s*Failure:\s*(\d+),\s*Error:\s*(\d+),\s*Pass:\s*(\d+),\s*Ignore:\s*(\d+)')
    if (-not $summary.Success -or
        [int]$summary.Groups[1].Value -ne $ExpectedCount -or
        [int]$summary.Groups[2].Value -ne 0 -or
        [int]$summary.Groups[3].Value -ne 0 -or
        [int]$summary.Groups[4].Value -ne $ExpectedCount -or
        [int]$summary.Groups[5].Value -ne 0 -or
        -not $report.Contains("$Marker $RunId")) {
        throw "Real UiTest phase failed or incomplete: $Suite. Logs: $runRoot. E2E-$RunId records are retained for diagnosis."
    }
}

try {
    $env:DEVECO_SDK_HOME = Join-Path $DevEcoHome 'sdk'
    $env:JAVA_HOME = Join-Path $DevEcoHome 'jbr'
    $env:TEMP = $toolTemp
    $env:TMP = $toolTemp
    $env:TMPDIR = $toolTemp
    $buildState = Join-Path $CodexWorkspace 'build-state'
    $hvigorHome = Join-Path $buildState 'hvigor-home'
    $ohpmCache = Join-Path $buildState 'ohpm-cache'
    New-Item -ItemType Directory -Path $hvigorHome, $ohpmCache -Force | Out-Null
    $env:HVIGOR_USER_HOME = $hvigorHome
    if ($Action -eq 'Build') {
        $nodeExe = Join-Path $DevEcoHome 'tools\node\node.exe'
        $ohpmCli = Join-Path $DevEcoHome 'tools\ohpm\bin\pm-cli.js'
        $hvigorCli = Join-Path $DevEcoHome 'tools\hvigor\bin\hvigorw.js'
        foreach ($toolPath in @($nodeExe, $ohpmCli, $hvigorCli)) {
            if (-not (Test-Path -LiteralPath $toolPath -PathType Leaf)) { throw "Missing DevEco tool: $toolPath" }
        }
        $snapshotRoot = Join-Path $runRoot 'project'
        New-Item -ItemType Directory -Path (Join-Path $snapshotRoot 'entry'), (Join-Path $snapshotRoot 'hvigor') -Force | Out-Null
        # Copy verbatim. Never rewrite source, signing, profiles, or canonical
        # artifacts. All generated build/.test/.hvigor files stay in this copy.
        Copy-Item -LiteralPath (Join-Path $projectRoot 'AppScope') -Destination $snapshotRoot -Recurse
        Copy-Item -LiteralPath (Join-Path $projectRoot 'libs') -Destination $snapshotRoot -Recurse
        Copy-Item -LiteralPath (Join-Path $projectRoot 'entry\src') -Destination (Join-Path $snapshotRoot 'entry') -Recurse
        foreach ($name in @('build-profile.json5', 'oh-package.json5', 'hvigorfile.ts')) {
            Copy-Item -LiteralPath (Join-Path $projectRoot $name) -Destination $snapshotRoot
        }
        foreach ($name in @('build-profile.json5', 'oh-package.json5', 'hvigorfile.ts')) {
            Copy-Item -LiteralPath (Join-Path $projectRoot "entry\$name") -Destination (Join-Path $snapshotRoot 'entry')
        }
        Copy-Item -LiteralPath (Join-Path $projectRoot 'hvigor\hvigor-config.json5') -Destination (Join-Path $snapshotRoot 'hvigor')
        $privateSigning = Join-Path $projectRoot '.local\signing.json'
        if (Test-Path -LiteralPath $privateSigning -PathType Leaf) {
            New-Item -ItemType Directory -Path (Join-Path $snapshotRoot '.local') -Force | Out-Null
            Copy-Item -LiteralPath $privateSigning -Destination (Join-Path $snapshotRoot '.local\signing.json')
            $privateFingerprints = Join-Path $projectRoot '.local\signing-fingerprints.json'
            if (Test-Path -LiteralPath $privateFingerprints -PathType Leaf) {
                Copy-Item -LiteralPath $privateFingerprints -Destination (Join-Path $snapshotRoot '.local\signing-fingerprints.json')
            }
        }
        Push-Location -LiteralPath $snapshotRoot
        try {
            & $nodeExe $ohpmCli install --cache $ohpmCache 2>&1 | Tee-Object -FilePath (Join-Path $runRoot 'ohpm.log')
            if ($LASTEXITCODE -ne 0) { throw 'Test dependency installation failed' }
            & $nodeExe $hvigorCli --mode module -p module=entry@ohosTest -p product=default -p buildMode=debug assembleHap --no-daemon 2>&1 |
                Tee-Object -FilePath (Join-Path $runRoot 'build.log')
            if ($LASTEXITCODE -ne 0) { throw "Test HAP build failed. Logs: $runRoot" }
            if ((Test-Path -LiteralPath $privateSigning -PathType Leaf) -and
                (Select-String -LiteralPath (Join-Path $runRoot 'build.log') -SimpleMatch 'No signingConfig found' -Quiet)) {
                throw 'SDK did not recognize the private test signing configuration'
            }
        } finally { Pop-Location }
        $artifacts = Join-Path $runRoot 'artifacts'
        New-Item -ItemType Directory -Path $artifacts -Force | Out-Null
        $hapFiles = @(Get-ChildItem -LiteralPath (Join-Path $snapshotRoot 'entry\build\default\outputs\ohosTest') -Filter '*.hap' -File)
        if ($hapFiles.Count -eq 0) { throw 'Build finished without an ohosTest HAP' }
        if ((Test-Path -LiteralPath $privateSigning -PathType Leaf) -and
            @($hapFiles | Where-Object { $_.Name.EndsWith('-signed.hap') }).Count -eq 0) {
            throw 'Private signing configuration exists, but the test build produced no signed HAP'
        }
        foreach ($hap in $hapFiles) { Copy-Item -LiteralPath $hap.FullName -Destination $artifacts }
        Get-ChildItem -LiteralPath $artifacts -Filter '*.hap' -File | ForEach-Object {
            Get-FileHash -LiteralPath $_.FullName -Algorithm SHA256
        } | Format-List | Out-String | Tee-Object -FilePath (Join-Path $runRoot 'sha256.txt')
        Write-Output "Build only; no device command executed. Test HAPs: $artifacts"
        Write-Output 'Coordinate the sole UI agent to install the matching test HAP alongside the existing Debug app; do not uninstall/clear app data.'
        Write-Output ".\scripts\e2e.ps1 -Action Run -DeviceId '<QA24 hdc target>' -RunId $RunId"
    } else {
        if (-not $DeviceId -or $DeviceId -notmatch '^[A-Za-z0-9._:-]+$') {
            throw 'Run requires an explicit hdc DeviceId; no implicit/default target is allowed'
        }
        $script:hdcExe = Join-Path $DevEcoHome 'sdk\default\openharmony\toolchains\hdc.exe'
        if (-not (Test-Path -LiteralPath $script:hdcExe -PathType Leaf)) { throw 'Missing SDK hdc.exe' }
        Write-Output 'The coordinator must provide UI exclusivity, an unlocked Debug app, and automatic cloud backup disabled.'
        if ($Phase -eq 'ReminderOptions') {
            Invoke-TestPhase -Suite 'YunshuReminderOptions' -ExpectedCount 1 -Marker 'E2E_REMINDER_OPTIONS_VERIFIED' -LogName 'reminder-options.log'
        } elseif ($Phase -eq 'AppUpdate') {
            Invoke-TestPhase -Suite 'YunshuAppUpdate' -ExpectedCount 1 -Marker 'E2E_APP_UPDATE_VERIFIED' -LogName 'app-update.log'
        } elseif ($Phase -eq 'Partner') {
            Write-Output 'Partner phase uses the explicitly authorized test account and performs read-only relation/timetable queries.'
            Invoke-TestPhase -Suite 'YunshuPartner' -ExpectedCount 1 -Marker 'E2E_PARTNER_VERIFIED' -LogName 'partner.log'
        } elseif ($Phase -eq 'SemesterDate') {
            Invoke-TestPhase -Suite 'YunshuSemesterDate' -ExpectedCount 1 -Marker 'E2E_SEMESTER_DATE_VERIFIED' -LogName 'semester-date.log'
        } elseif ($Phase -eq 'WidgetRecovery') {
            if (-not $ThemeRestoreMode) { throw 'WidgetRecovery requires the original observed ThemeRestoreMode' }
            Invoke-TestPhase -Suite 'YunshuWidgetRecovery' -ExpectedCount 1 -Marker 'E2E_WIDGET_RECOVERY_VERIFIED' -LogName 'widget-recovery.log'
        } elseif ($Phase -eq 'WidgetSmallAdd') {
            Invoke-TestPhase -Suite 'YunshuWidgetSmallAdd' -ExpectedCount 1 -Marker 'E2E_WIDGET_SMALL_ADD_VERIFIED' -LogName 'widget-small-add.log'
        } elseif ($Phase -eq 'WidgetDisplayProbe') {
            Invoke-TestPhase -Suite 'YunshuWidgetDisplayProbe' -ExpectedCount 1 -Marker 'E2E_WIDGET_LIST_PROBE_CAPTURED' -LogName 'widget-list-probe.log'
        } elseif ($Phase -eq 'WidgetDisplay') {
            Invoke-TestPhase -Suite 'YunshuWidgetDisplay' -ExpectedCount 1 -Marker 'E2E_WIDGET_DISPLAY_VERIFIED' -LogName 'widget-display.log'
        } elseif ($Phase -eq 'Widget') {
            Invoke-TestPhase -Suite 'YunshuWidget' -ExpectedCount 1 -Marker 'E2E_WIDGET_VERIFIED' -LogName 'widget.log'
        } elseif ($Phase -eq 'CalendarFiles') {
            Invoke-TestPhase -Suite 'YunshuCalendarFiles' -ExpectedCount 1 -Marker 'E2E_CALENDAR_FILES_VERIFIED' -LogName 'calendar-files.log'
        } elseif ($Phase -eq 'CalendarNative') {
            Invoke-TestPhase -Suite 'YunshuCalendarNative' -ExpectedCount 1 -Marker 'E2E_CALENDAR_NATIVE_VERIFIED' -LogName 'calendar-native.log'
        } elseif ($Phase -eq 'CloudConflict') {
            Invoke-TestPhase -Suite 'YunshuCloudConflict' -ExpectedCount 1 -Marker 'E2E_CLOUD_CONFLICT_VERIFIED' -LogName 'cloud-conflict.log'
        } elseif ($Phase -eq 'CalendarShare') {
            Invoke-TestPhase -Suite 'YunshuCalendarShare' -ExpectedCount 1 -Marker 'E2E_CALENDAR_SHARE_VERIFIED' -LogName 'calendar-share.log'
        } elseif ($Phase -eq 'AlbumRecovery') {
            Invoke-TestPhase -Suite 'YunshuAlbumRecovery' -ExpectedCount 1 -Marker 'E2E_ALBUM_RECOVERED' -LogName 'album-recovery.log'
        } elseif ($Phase -eq 'AlbumExport') {
            Invoke-TestPhase -Suite 'YunshuAlbumExport' -ExpectedCount 1 -Marker 'E2E_ALBUM_EXPORT_VERIFIED' -LogName 'album-export.log'
        } elseif ($Phase -eq 'WeekPager') {
            Invoke-TestPhase -Suite 'YunshuWeekPager' -ExpectedCount 1 -Marker 'E2E_WEEK_PAGER_VERIFIED' -LogName 'week-pager.log'
        } elseif ($Phase -eq 'Background') {
            Invoke-TestPhase -Suite 'YunshuBackground' -ExpectedCount 1 -Marker 'E2E_BACKGROUND_VERIFIED' -LogName 'background.log'
        } elseif ($Phase -eq 'BackgroundLimit') {
            Invoke-TestPhase -Suite 'YunshuBackgroundHistoryLimit' -ExpectedCount 1 -Marker 'E2E_BACKGROUND_CAPACITY_VERIFIED' -LogName 'background-limit.log'
        } elseif ($Phase -eq 'BackgroundSeries') {
            for ($capacityStep = 1; $capacityStep -le 11; $capacityStep++) {
                Invoke-TestPhase -Suite 'YunshuBackgroundCapacityStep' -ExpectedCount 1 -Marker 'E2E_BACKGROUND_CAPACITY_STEP_VERIFIED' -LogName "background-capacity-step-$capacityStep.log" -CapacityStep $capacityStep
                if ($capacityStep -lt 11) {
                    $stop = Invoke-DeviceCommand -Command 'aa force-stop com.yunshu.timetable' -LogName "background-capacity-stop-$capacityStep.log"
                    if ($stop -notmatch 'force stop process successfully') { throw 'Normal capacity process restart not acknowledged; own actual history and evidence retained' }
                }
            }
            if (-not (Select-String -LiteralPath (Join-Path $runRoot 'background-capacity-step-11.log') -SimpleMatch '[E2E_BACKGROUND_CAPACITY_SERIES_COMPLETE]' -Quiet)) {
                throw 'Eleven actual selections completed without the final physical-eviction/reuse/complete-cleanup marker'
            }
        } elseif ($Phase -eq 'BackgroundRecovery') {
            Invoke-TestPhase -Suite 'YunshuBackgroundRecovery' -ExpectedCount 1 -Marker 'E2E_BACKGROUND_RECOVERY_VERIFIED' -LogName 'background-recovery.log'
        } elseif ($Phase -in @('ExamGrid', 'ExamGridPrepare', 'ExamGridVerify', 'ExamGridRecovery')) {
            if ($Phase -in @('ExamGrid', 'ExamGridPrepare')) {
                Invoke-TestPhase -Suite 'YunshuExamGridPrepare' -ExpectedCount 1 -Marker 'E2E_EXAM_GRID_READY' -LogName 'exam-grid-prepare.log'
            }
            if ($Phase -eq 'ExamGrid') {
                $stop = Invoke-DeviceCommand -Command 'aa force-stop com.yunshu.timetable' -LogName 'exam-grid-normal-stop.log'
                if ($stop -notmatch 'force stop process successfully') { throw 'Exam grid process restart was not acknowledged; saved own records remain for explicit recovery' }
            }
            if ($Phase -in @('ExamGrid', 'ExamGridVerify')) {
                Invoke-TestPhase -Suite 'YunshuExamGridVerify' -ExpectedCount 1 -Marker 'E2E_EXAM_GRID_VERIFIED' -LogName 'exam-grid-verify.log'
            }
            if ($Phase -eq 'ExamGridRecovery') {
                Invoke-TestPhase -Suite 'YunshuExamGridRecovery' -ExpectedCount 1 -Marker 'E2E_EXAM_GRID_RECOVERED' -LogName 'exam-grid-recovery.log'
            }
        } elseif ($Phase -eq 'EduAiFlow') {
            Invoke-TestPhase -Suite 'YunshuEduAiFlow' -ExpectedCount 1 -Marker 'E2E_EDU_AI_FLOW_VERIFIED' -LogName 'edu-ai-flow.log'
        } elseif ($Phase -eq 'EduFlow') {
            if ($InspectEduInput) { throw 'EduFlow does not run inspection pauses' }
            Invoke-TestPhase -Suite 'YunshuEduFlow' -ExpectedCount 1 -Marker 'E2E_EDU_FLOW_VERIFIED' -LogName 'edu-flow.log'
        } elseif ($Phase -eq 'EduLogin') {
            Invoke-TestPhase -Suite 'YunshuEduLogin' -ExpectedCount 1 -Marker 'E2E_EDU_LOGIN_VERIFIED' -LogName 'edu-login.log'
        } elseif ($Phase -eq 'EduObserve') {
            Invoke-TestPhase -Suite 'YunshuEduObserve' -ExpectedCount 1 -Marker 'E2E_EDU_SURFACE_OBSERVED' -LogName 'edu-observe.log'
        } elseif ($Phase -eq 'NativeToggle') {
            Invoke-TestPhase -Suite 'YunshuNativeToggleObserve' -ExpectedCount 1 -Marker 'E2E_NATIVE_TOGGLE_OBSERVED' -LogName 'native-toggle.log'
        } elseif ($Phase -eq 'NativeObserve') {
            Invoke-TestPhase -Suite 'YunshuNativeObserve' -ExpectedCount 1 -Marker 'E2E_NATIVE_QUERY_OBSERVED' -LogName 'native-observe.log'
        } elseif ($Phase -eq 'ShareTexts') {
            Invoke-TestPhase -Suite 'YunshuShareTexts' -ExpectedCount 1 -Marker 'E2E_SHARE_TEXTS_VERIFIED' -LogName 'share-texts.log'
        } elseif ($Phase -eq 'ShareOptions') {
            Invoke-TestPhase -Suite 'YunshuShareOptions' -ExpectedCount 1 -Marker 'E2E_SHARE_OPTIONS_VERIFIED' -LogName 'share-options.log'
        } elseif ($Phase -eq 'MailFallback') {
            Invoke-TestPhase -Suite 'YunshuMailFallback' -ExpectedCount 1 -Marker 'E2E_MAIL_FALLBACK_VERIFIED' -LogName 'mail-fallback.log'
        } elseif ($Phase -eq 'ClockControls') {
            Invoke-TestPhase -Suite 'YunshuClockControls' -ExpectedCount 1 -Marker 'E2E_CLOCK_CONTROLS_VERIFIED' -LogName 'clock-controls.log'
        } elseif ($Phase -eq 'CourseSections') {
            Invoke-TestPhase -Suite 'YunshuCourseSections' -ExpectedCount 1 -Marker 'E2E_COURSE_SECTIONS_VERIFIED' -LogName 'course-sections.log'
        } elseif ($Phase -eq 'About') {
            Invoke-TestPhase -Suite 'YunshuAbout' -ExpectedCount 1 -Marker 'E2E_ABOUT_VERIFIED' -LogName 'about.log'
        } elseif ($Phase -eq 'LoginAgreement') {
            Invoke-TestPhase -Suite 'YunshuLoginAgreement' -ExpectedCount 1 -Marker 'E2E_LOGIN_AGREEMENT_VERIFIED' -LogName 'login-agreement.log'
        } elseif ($Phase -eq 'CloudLoginReady') {
            Invoke-TestPhase -Suite 'YunshuCloudLoginReady' -ExpectedCount 1 -Marker 'E2E_CLOUD_LOGIN_READY' -LogName 'cloud-login-ready.log'
        } elseif ($Phase -eq 'CloudAutomatic') {
            Invoke-TestPhase -Suite 'YunshuCloudAutomatic' -ExpectedCount 1 -Marker 'E2E_CLOUD_AUTOMATIC_VERIFIED' -LogName 'cloud-automatic.log'
        } elseif ($Phase -eq 'Json') {
            Invoke-TestPhase -Suite 'YunshuJsonRoundTrip' -ExpectedCount 1 -Marker 'E2E_JSON_ROUNDTRIP_VERIFIED' -LogName 'json-roundtrip.log'
        } elseif ($Phase -eq 'Image') {
            Invoke-TestPhase -Suite 'YunshuImageExport' -ExpectedCount 1 -Marker 'E2E_IMAGE_FILE_VERIFIED' -LogName 'image-export.log'
        } elseif ($Phase -eq 'CloudExamRecovery') {
            Invoke-TestPhase -Suite 'YunshuCloudExamRecovery' -ExpectedCount 1 -Marker 'E2E_CLOUD_EXAM_RECOVERY_VERIFIED' -LogName 'cloud-exam-recovery.log'
        } elseif ($Phase -eq 'LocalRecovery') {
            Invoke-TestPhase -Suite 'YunshuLocalOnlyRecovery' -ExpectedCount 1 -Marker 'E2E_LOCAL_RECOVERY_VERIFIED' -LogName 'local-recovery.log'
        } elseif ($Phase -eq 'NativeSystem') {
            Invoke-TestPhase -Suite 'YunshuNativeSystem' -ExpectedCount 1 -Marker 'E2E_NATIVE_SYSTEM_VERIFIED' -LogName 'native-system.log'
        } elseif ($Phase -eq 'Themes') {
            Invoke-TestPhase -Suite 'YunshuThemes' -ExpectedCount 1 -Marker 'E2E_THEMES_VERIFIED' -LogName 'themes.log'
        } elseif ($Phase -eq 'ImageProbe') {
            Invoke-TestPhase -Suite 'YunshuImageFile' -ExpectedCount 1 -Marker 'E2E_IMAGE_SURFACE_OBSERVED' -LogName 'image-file.log'
        } elseif ($Phase -eq 'FilesProbe') {
            Invoke-TestPhase -Suite 'YunshuFilesProbe' -ExpectedCount 1 -Marker 'E2E_FILE_PROBE_VERIFIED' -LogName 'files-probe.log'
        } elseif ($Phase -eq 'Transition') {
            Invoke-TestPhase -Suite 'YunshuClockTransition' -ExpectedCount 1 -Marker 'E2E_CLOCK_TRANSITION_VERIFIED' -LogName 'clock-transition.log'
        } elseif ($Phase -eq 'CloudRecovery') {
            Invoke-TestPhase -Suite 'YunshuCloudRecovery' -ExpectedCount 1 -Marker 'E2E_CLOUD_RECOVERY_VERIFIED' -LogName 'cloud-recovery.log'
        } elseif ($Phase -eq 'Cloud') {
            Write-Output 'Cloud phase uses the explicitly authorized test account and performs real backup/share writes. SMS is not sent.'
            Invoke-TestPhase -Suite 'YunshuCloudAccount' -ExpectedCount 1 -Marker 'E2E_CLOUD_VERIFIED' -LogName 'cloud.log'
        } elseif ($Phase -eq 'Visual') {
            Invoke-TestPhase -Suite 'YunshuLocalOnlyVisual' -ExpectedCount 1 -Marker 'E2E_VISUAL_VERIFIED' -LogName 'visual.log'
        } else {
        if ($Phase -eq 'Restart') {
            Invoke-TestPhase -Suite 'YunshuLocalOnlyCore#prepare_real_UI_records_for_process_restart' -ExpectedCount 1 -Marker 'E2E_CORE_READY' -LogName 'prepare.log'
        } elseif ($Phase -ne 'Verify') {
            Invoke-TestPhase -Suite 'YunshuLocalOnlyCore' -ExpectedCount 4 -Marker 'E2E_CORE_READY' -LogName 'core.log'
        }
        if ($Phase -ne 'Core') {
            # This happens only after aa test has finished. Never force-stop
            # the same bundle while its test runner is executing.
            $stop = Invoke-DeviceCommand -Command 'aa force-stop com.yunshu.timetable' -LogName 'restart-stop.log'
            if ($stop -notmatch 'force stop process successfully') { throw 'aa force-stop did not confirm process termination' }
            $start = Invoke-DeviceCommand -Command 'aa start -b com.yunshu.timetable -m entry -a EntryAbility' -LogName 'restart-start.log'
            if ($start -notmatch 'start ability successfully') { throw 'Normal EntryAbility launch failed' }
            Invoke-TestPhase -Suite 'YunshuLocalOnlyRestart' -ExpectedCount 1 -Marker 'E2E_RESTART_VERIFIED' -LogName 'verify.log'
        }
        }
        Write-Output "Requested real UiTest phase completed. RunId=$RunId Phase=$Phase Logs=$runRoot"
    }
} finally {
    $env:DEVECO_SDK_HOME = $previousSdk
    $env:JAVA_HOME = $previousJava
    $env:TEMP = $previousTemp
    $env:TMP = $previousTmp
    $env:TMPDIR = $previousTmpDir
    $env:HVIGOR_USER_HOME = $previousHvigorHome
}
