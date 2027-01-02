# SPDX-License-Identifier: 0BSD
# Copyright (C) 2026 by outis
#
# Functions of noctuary, read by noctuary.ps1; not a script to run.

# The run's state is one hashtable, $Run, made in MAIN by New-RunState. The
# steps keep what they find in it; Invoke-RunStep records the step in hand
# there, so that a run that stops says where.

function New-RunState {
    # The run's state, which Invoke-RunStep reads from here on: before its
    # first step, or, with -StartUtc and -ScriptSha256, after the ones MAIN
    # runs before this module is loaded.
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '',
        Justification = 'Makes a hashtable in memory; changes nothing outside it.')]
    param([string]$ScriptPath, [Nullable[DateTime]]$StartUtc, [string]$ScriptSha256)
    $state = @{
        ScriptPath    = $ScriptPath # noctuary.ps1's own file
        Step          = 'starting'  # the step in hand (Invoke-RunStep)
        Progress      = New-RunProgress # how far the run is, for a display on another thread to read
        StartUtc      = $null       # [DateTime] in UTC, once the language mode passed
        ScriptSha256  = $null       # this script's own SHA-256, lower-case hex
        OutputParent  = $null       # the folder the run folder is made in
        Folder        = $null       # the run folder, once made
        StopStep      = $null       # where a run that stopped stopped
        StopCause     = $null       # why: the error's message
        StopLine      = $null       # the line the error came from; 0 where no error stopped it
        StopFile      = ''          # the file of noctuary's that line is in, by its path from the script's folder; '' for the script
        ExitCode      = $null       # the run's exit code, once its end is written (Complete-Run)
        # Change 1-command-line
        Arguments     = @{}         # each parameter given: its name to its text, or to $true for a switch given
        Prompted      = $false      # whether the run is a prompted one (nothing given bar the format switches)
        InputFullPath = $null       # the input's full path, once -InputPath is checked
        CaseIndicators = $null      # the case indicator file's values, once read; $null with no -IndicatorPath
        OutputParentsSkipped = @()  # each default output parent skipped: "<path>: <why>"
        CallerParameterDefaults = @() # the caller's $PSDefaultParameterValues, "<key> = <value>", cleared for the run
        CommonParameters = @()        # each common parameter given (Format-CommonParameter), taken and inert
        # Change 1-date-window
        DateWindow    = $null       # the date window (New-DateWindow), or $null where none is given
        DateWindowAnswered = $false # whether a prompted run has the answers to both its questions on it
        # Change 1-tools
        ToolsFolder      = $null # -ToolsFolder's full path, once checked; $null where not given
        ToolsNamedToGoWithout = @() # the tools -WithoutTool names, as the tool table names them
        Tools            = @{}  # each tool found: its name to its record (Find-RunTool)
        ToolsGoneWithout = @()  # the tools the run goes on without, at the analyst's request: Processing WARN
        ToolWarnings     = @()  # lines for the Warnings section: a tool's signature not Valid, or not its vendor's
        ToolRuns         = @()  # each tool process started, or tried: its record (Invoke-ToolProcess)
        # Change 1-intake-forms.
        HelpersLoadedBefore = $false # whether an earlier run in this process loaded the helpers' DLL (Import-CompiledHelper)
        IndexLimit    = $null       # -IndexLimit's value, or its default (ConvertTo-IndexLimit)
        UnwrappedFiles = @{}       # each .gz around a zip, by its path: where it is unwrapped to, or why not; Invoke-Unwrapping's
        Intake        = $null       # the input's form and listing (Read-InputListing)
        NotReadPath   = $null       # not-read.csv's path, once written; later steps add rows to it
        # Change 1-intake-verify
        IntakeCheck   = $null       # the input against its reference hash (Get-IntakeCheck), once checked or skipped
        LaterStepsNotRunCause = $null # why no later step runs in a run that did not stop (a mismatch), else $null
        # Change 1-staging
        FilesToRead   = @()         # the files the run reads, one record each (New-FileToRead)
        CollectorRecords = @{ Uploads = $null; Log = $null; Manifest = $null; ArtifactUploads = @(); ArtifactMatches = @() } # the listing rows of the collector's own records: Velociraptor's
                                    # uploads.json and log.json, latro's collection.csv; for KAPE's output, Kape: Read-KapeRecord's
        RecycleBinItems = @()       # the deleted items the collection holds, by their paths on the host (Get-RecycleBinItem)
        StartupFiles  = @()         # the files of the Startup folders that no tool reads, one record each (New-FileToRead): name, place and times
        CollectorRecordProblems = @() # each line, or file, of those that could not be read
        UncollectedFiles = @()      # what latro's collection.csv, or KAPE's logs, say is not in the collection, of what this release reads (Get-UncollectedFile)
        FreeSpaceWarnings = @()     # lines for the Warnings section: little free space, or not determined
        WorkingFolder = $null       # the working folder while it exists; made for the first file that needs it
        WorkingFolderNotRemoved = $null # the working folder left behind, and why: a line for the Warnings section
        # Change d-detect
        LineModeCause = $null       # why the run goes in line mode; $null where the display can run, or not yet asked (Set-DisplayChoice)
        # Change 1-prompts
        ConsoleModeFound = $null    # the console's input mode as found, while QuickEdit is cleared; else $null
        EndingLines   = @()         # what went wrong as the run ended and the display had the console (Write-EndingField)
        FieldsBeforeRunLog = @()    # run-log fields from before run.log is open, @{ Label; Value }, for Write-RunRecord
        # Change 1-tool-output
        ToolOutputs   = @()         # what was read of each file, one record a file and reading (New-ToolOutput)
        ToolRecords   = @{}         # the records kept of each tool but EvtxECmd and RECmd: the tool's name to an array (New-ToolRecord)
        ShortcutCreatedTimes = $null # @{ Shortcuts; Given }: how many shortcut files LECmd wrote out, and how many of them with their target's
                                    # created time (Invoke-ShortcutReading); $null where it read none
        # Change 1-recmd
        HiveReadings  = @()         # each reading of a hive, one RECmd process each (New-HiveReading); any with Problems fails Processing
        HiveRecords   = @()         # the registry values read (New-ToolRecord), a dirty hive's two readings made one
        # Change 1-evtx-run
        EventRecords  = @()         # the event records kept (New-ToolRecord)
        EventLogOutputs = @()       # EvtxECmd's output files, one record a process (New-EventLogOutput)
        # Change 1-processing
        FileOutcomes  = @()         # each file a tool is run for, judged (New-FileOutcome)
        ProcessingProblems = @()    # what fails Processing and is put to no one file, a line each
        ProcessingStatus = $null    # the files' PASS, WARN or FAIL, or 'not judged', which Processing's grade rests on
        # Change t-judging
        ToolJudgements = @()        # what each tool shows of a file, bar an event log's and a hive's: @{ File; Judgement }, File its record
                                    # in FilesToRead (New-ToolJudgement); Invoke-ProcessingCheck gives each to its file's outcome
        ToolProblems   = @()        # what is wrong with a tool process and is put to no one file, a line each: any fails Processing
        # Change 1-host-facts
        HostFacts     = $null       # the examined host's facts (Get-HostFactSet), once stated
        # Change 1-verdict
        IntakeGrade   = $null       # Intake's grade (New-CheckGrade), once graded
        ProcessingGrade = $null     # Processing's grade, the same
        Warnings      = @()         # the one list of Warnings, the console's and the overview's: @{ Item; Value; Count; RestsOn }, and Whole
                                    # (ConvertTo-WarningEntry); stage 1's entries (Get-StageWarning), later ones added with +=

        # Stage 2, an anchor a piece in the order the steps run. A step that has
        # not run leaves its fields as here.
        # Stage 2: 2-row-values/reading
        Records       = @()         # the records of a kind a run reads (New-KeptRecord), events first, each at its Id; a List[object] once made
        RecordsByKind = $null       # each kind's name to its records in clock order, Dictionary[string, List[object]]
        NoKindRecords = 0           # how many event records were of no kind, and are not in Records
        NoProgramRuns = 0           # how many run times are of a Prefetch file that is no program's, and are not in Records
        NoProgramBamValues = 0      # how many values under BAM's keys are no program's, and are not in Records
        RepeatedEventRecords = 0    # how many event records are a copy, in another file, of one that stays, and are not in Records (Join-RepeatedEventRecord)
        RepeatedBamValues = 0       # how many repeat a BAM value that is in Records: the same program, SID and time
        NoLaunches    = 0           # how many UserAssist values and RecentApps entries hold no launch's time, and are not in Records
        RepeatedLaunches = 0        # how many repeat a launch that is in Records: the same user, program and time
        RunBoxCounts  = $null       # the values of RunMRU that are no record of their own, by why, @{ Further; Repeated; NoCommand } (Add-RunBoxRecord)
        OpenedCounts  = @{}         # what was read of files and folders opened, and of what makes no row in this build, by why it is in no row, each reason as the overview words it, to its number
        OpenedItems   = $null       # what LECmd, JLECmd, SBECmd and RBCmd read, a List[object] of Read-OpenedItem's; $null until the records have their kinds
        OpenedTaken   = [System.Collections.Generic.HashSet[object]]::new() # the tools' records (New-ToolRecord) of those that a reader made a
                                    # record of or counted (Add-OpenedCount): any other is counted once the rows are made (Add-UntakenCount)
        LastAct       = 0           # the number of the last act of Group-ActRecord's and of a USB disk's
        UsbDisksWithNoRow = @()     # @{ Item; Value } of each USB disk and USB storage device that makes no row, for the overview
        FileLines     = [System.Collections.Generic.List[object]]::new() # what a record names with no time of its own, for the files output:
                                    # @{ Text; Kind; User; ListedBy; Said; Latest; Record }: Text the path, address or name; Kind file, folder or
                                    # address; User Get-HiveUser's; ListedBy the kind of record in words; Said what it says of the item;
                                    # Latest the time it had happened by, or $null; Record the tool's
        UntimedFiles  = @()         # the lines of the files output, @{ Items; NamedByRow; Matches; Note; DroppedBy }: Items of FileLines, one item of one user
                                    # (Invoke-UntimedFile); a List[object] once made
        AutostartEntries = @()      # what starts a program at a start of Windows, a logon or the like: a List[object] of New-AutostartEntry's once made
        AutostartStarts = @()       # the starts that autostart entries caused, by the log of them (Add-AutostartStartRecord)
        AutostartLogFiles = @()    # the files, of FilesToRead, that gave a record of that log (the same)
        AutostartCounts = @{ Read = 0; OnLine = 0; State = 0; NoCommand = 0; Idle = 0; FilesRead = 0; FilesOnLine = 0; FilesIdle = 0 } # the values and files read for them, by what became of each
        SrumUseTables = @()         # SRUM's application resource use and network use as read, @{ File; Table; OutputFile; Read }; @() once in Records
        UseRowCounts  = $null       # their rows that are no record of their own, by why, @{ Further; NoProgram; NoTime; NetworkAlone }
        UsePeriods    = $null       # the bounds of each period of use, by its record's Id (Read-SrumUse)
        NoKindTimes   = @{ First = [long]-1; Last = [long]-1 } # the earliest and latest TimeCreated of these and of those of $KindsWithNoRow in ticks, -1 with none: the
                                    # input's first and last record can be one of them, and bounds an active window
        TimesNotRead  = $null       # '<kind> <field>' to how many of its values give no time, Dictionary[string, int]
        UtcFields     = $null       # '<kind>|<field>' of each time held in UTC on this host's release (Get-UtcField)
        HeldTraces    = @()         # the rows of $ActionTraces that stand on this host's release and role (Get-HeldTrace)
        LooseSystemLog = $null      # the loose file taken as the host's own System log, its record in FilesToRead (Find-LooseSystemLog)
        LogReach      = $null       # how far each event log's file reaches (Get-EventLogReach), made only where two hold one record or are one log

        # Stage 2: 2-joins/clock
        HostClock     = $null       # the host's clock (New-EmptyHostClock's form)

        # Stage 2: 2-joins/pairing

        # Stage 2: 2-joins/engine
        Occurrences   = @()         # the actions found, whatever the date window (src\Occurrence.cs)
        SpanOccurrences = $null     # those of the actions that bound a span, change or run a task, install a service or start a program (Get-SpanAction): action to its List[object]
        JoinRuleCounts = $null      # each join rule's name to the ties it made, Dictionary[string, int]
        PairsLeftApart = @()        # each record left untied, @{ Record; Rule; Why }
        UsesOfRun     = $null       # a run's record's Id to the uses in a period its row cites, Dictionary[int, List[object]] (Invoke-UseJoin)
        UsesOfTaskRuns = $null      # of them, the Ids of those a scheduled task's run took, HashSet[int] (Invoke-UseJoin)
        LaunchedUses  = $null       # the Ids of the uses' records whose user's hive holds a launch of the program in their span, HashSet[int] (Invoke-UseJoin)
        TimerWakes    = @()         # the resumes that show no act of a person (Get-TimerWake), once the records are taken in
        ProcessExits  = $null       # each process start with its own exit, @{ Start; Exit } (Get-ProcessExitPair), once made

        # Stage 2: 2-joins/rows
        Rows          = @()         # the timeline's rows (New-Row); a List[object] once made
        RowsOutside   = @()         # the rows the date window took out, a List[object] (Invoke-RowDateWindow); once the records are accounted for, the appraiser's engines' starts alone
        RecordCounts  = $null       # each record counted once, @{ HandedOn; InRows; NotInRows; Dropped } (Get-RecordCount)

        # Stage 2: 2-taken-in
        TakenIn       = [ordered]@{}   # each rule of $TakenInRules, by name, to how many rows it took into another act's (Invoke-TakenInRow)

        # The programs that no other row names
        ProgramEntries = @()        # what Amcache, the ShimCache, MUICache and RecentFileCache name (New-ProgramEntry); a List[object] once made
        ProgramLines  = @()         # the programs no row names, @{ Entries; Matches; Note; DroppedBy; RunsElsewhere; ShortPathNamed; MediumPaths }, the last three where they hold (Invoke-UnnamedProgram); a List[object] once made

        # Stage 2: 2-cross-references
        ServiceStartNotTied = $null # by the Id of the first record of a service's start, or of a program's start by one, why no installation names who (Find-ServiceInstall, Find-StartOrigin)

        # Stage 2: 2-host

        # Stage 2: 2-logon-sessions/sessions
        SrumAccounts  = 0           # how many rows have the account a program ran as from SRUM (Invoke-SrumAccount)
        FileValues    = [ordered]@{}   # each source of values of a program's file ($FileValueSources) to how many rows took some (Invoke-FileValue)
        NotSettled    = [ordered]@{}   # what the steps after the joins looked for, to how many times its order or distance could not be told
        AccountDomains = $null      # the domains whose two names are tied (src\AccountDomains.cs); $null for none
        LogonSessions = @()         # the logon sessions (src\LogonSession.cs); a List[object] once made

        # Stage 2: 2-logon-sessions/accounts
        NameOfSid     = $null       # each account's name by its SID and a time (Get-NameOfSid), once made

        # Change d-panes
        LogonDaysMade = $false      # whether the step that counts them has run
        LogonDays     = $null       # the days with a logon by account (Get-LogonDay); $null too where no Security record has a time

        # Stage 2: 2-active-windows/windows
        RunningPeriods = @()        # the host's running periods (New-HostSpan)
        ActiveWindows = @()         # the active windows (New-HostSpan), in their names' order
        ComputerAccountSids = $null # HashSet[string]: the SIDs of computers' accounts (Get-ComputerAccountSid), once read
        LockStatement = ''          # the overview's line where no lock or no disconnect bounds an active window, else ''
        UntiedDisconnects = @()     # the times LocalSessionManager shows a session disconnected whose logon is not known (Get-SessionChange)

        # Stage 2: 2-correlator
        ConditionCounts = @{}       # each condition over several actions, by name in the table's order: @{ Groups; Rows; NoKey };
                                    # an ordered dictionary once made

        # Stage 2: 2-active-windows/attribution

        # Stage 2: 5-csv
        RowCounts     = $null       # the rows, counted once (Get-RowCount)

        # Stage 2: 2-row-values/order

        # Stage 2: 2-descriptors

        # Stage 3, an anchor a piece. A step that has not run, or not landed,
        # leaves its fields as here, and every reader takes them so.
        # Stage 3: 3-indicators/match
        CaseIndicatorRows = $null   # each value of -IndicatorPath to the rows it is on, 0 too, in the file's order: an ordered
                                    # dictionary; $null with no -IndicatorPath
        CaseIndicatorLines = $null  # and to the lines of the programs output it is on: as CaseIndicatorRows; $null with none tested
        CaseIndicatorFileLines = $null # and to the lines of the files output it is on: as CaseIndicatorLines
        CaseIndicatorEntryLines = $null # and to the autostart entries it is on: as CaseIndicatorLines
        CaseIndicatorAttempts = $null # and to the attempts or repeats those rows stand for, a row of one being one: as CaseIndicatorRows
        ClearedSigns  = @()         # the signs known ordinary forms took off rows, @{ Indicator; Form; Grade; RestsOn; Rows }: a
                                    # List[object] once made
        EngineSignRows = 0          # the rows of a PowerShell engine's start with a sign of its HostApplication
                                    # (Get-RowCommandLineSign)
        UntestedSets  = @()         # the sets of indicators not tested for one field, @{ Name; RecordKind; Field; Why; Indicators;
                                    # Rows }: Name 'U1' on, Why 'left out', 'written empty', 'a folder of the host not known',
                                    # 'the host's name or addresses not known' or 'value of the test not readable'; a List[object] once made
        UntestedFields = @()        # @{ RecordKind; Field; Why; Rows; Of; Indicators }: the rows not tested for it, of those with a
                                    # record of the kind, and how many indicators; a List[object] once made
        FolderNotKnown = @{ Rows = 0; Indicators = 0 } # the rows with an indicator not told for want of a folder of the host, whichever
                                    # way it was put to them, and how many indicators
        UntestedIndicators = @{}    # an indicator's key to the rows it could not be tested on, Dictionary[string, int]
        PatternsTimedOut = @{}      # an indicator's key to the values not tested to their end, Dictionary[string, int]

        # Stage 3: 3-indicators/case-and-order
        CaseIndicatorBytes = $null  # byte[]: the file of -IndicatorPath as read; $null where not given

        # Stage 3: 3-techniques
        TechniquesNotTold = @{}     # '<technique> by <kind of record or sign>' to the rows it is not told on, for a pattern not tested to
                                    # its end: an ordered dictionary once made

        # Stage 3: 3-criticality (none)

        # Stage 3: 3-noise
        NoiseCounts   = @{}         # every noise rule, by name in the table's order: @{ Rows; Records; ByOutput; KeptByMatch;
                                    # KeptForValue; KeptForAction; KeptForContext; Applied; Why; Caveats }; an ordered dictionary
                                    # once made. Records: those of RecordCounts.Dropped; ByOutput: the same for each tool output
                                    # read, 0 too; Caveats: each caveat put on a row to those rows. All but these two and Why: counts

        # Stage 3: 5-csv/one-walk
        Outputs       = @()         # each output file (New-OutputFile), added by its writer (+=) before the file is opened

        # The ODS form
        DetailsCalcCuts = @()       # with -Ods, each row of the timeline and the noise file whose
                                    # Details Calc shows only the start of: its time and Source
        OutputsSplitOverSheets = @() # with -Ods, a line for each output with more rows than Calc opens on a sheet

        ValueFiles    = $null       # the long values' files, in the order they were written, once there is one (Add-ValueFileOutput)
        ValueFilesGone = @()        # those not as written at the run's end, "<name>: <what is wrong>" (Invoke-ValueFileCheck)

        # Stage 3: 5-jsonlines (none)

        # Stage 3: 4-accounts
        AccountsCounts = $null      # @{ Windows; Periods; NoiseWindows; OwnSessions; ComputerSessions; ComputerAccounts; NoBootLogons }, once written

        # Stage 3: 5-overview
        # (none: $Run.Warnings is stage 1's, each entry added with +=)
        KindsNotRead = @()          # what the input holds that a tool not run by this release reads (Get-KindNotRead)
        FilesPassedOver = @()       # not-read.csv's rows of the files Select-FileToRead passes over: a side file with no main file
                                    # beside it, one in a shadow copy, one whose stored name gives no path on a drive (Invoke-FileChoice)
    }
    if ($null -ne $StartUtc) {
        $state.StartUtc = $StartUtc
        $state.ScriptSha256 = $ScriptSha256
        # Its first row has run since then, not since now.
        Set-ProgressStep -Progress $state.Progress -Step 'reading the file list'
        $state.Progress.RowInHand['Since'] = $StartUtc
    }
    $script:Run = $state
    return $state
}

function New-RunProgress {
    # $Run.Progress before the first step. Only the thread that runs the steps
    # changes it, bar a row's counts, which a step's compiled code adds to; a
    # reader on another thread sees each value whole, since no key is added
    # and no row replaced. Written to run in any language mode.
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '',
        Justification = 'Makes a hashtable in memory; changes nothing outside it.')]
    param()
    $rows = @(foreach ($displayRow in $DisplayRows) {
        @{
            Name   = $displayRow['Name']
            Steps  = $displayRow['Steps']
            Status = 'waiting'         # then 'running' and 'done'; STOPPED or NOT RUN where the run ends before
            Since  = $null             # [DateTime] in UTC, when the row began to run
            Verdict = $null            # what its work was judged, once it is: PASS, WARN, FAIL or NOT RUN (Set-RowVerdict)
            Note   = ''                # what the display says beside it
            Tool   = $displayRow['Tool']
            Tells  = $displayRow['Tells']
            Unit   = ''                # the unit of Counts, the step in hand's
            Counts = [long[]]@(0, 0)   # of the step in hand, or the row's last: done, and the total, 0 where not known
        }
    })
    return @{
        Rows      = $rows
        RowInHand = $null   # the row of the step in hand, once there is one
        Step      = ''      # the step in hand
        Counts    = [long[]]@(0, 0) # that row's Counts, for the step to fill or pass on; no row's before the first step
        Stop      = $null   # the CancellationTokenSource a Ctrl+C cancels, once 'watching for Ctrl+C' has made it
        # For the display alone, set where a run is shown as one (Start-Display).
        Title       = ''
        StartUtc    = $null
        StartedText = ''
        Shown       = $null # its other parts as text, made anew once a row that Tells is done (Update-DisplayText)
        Answers     = @()   # the answers to the questions asked while the run works, @{ Label; Value } each (Add-DisplayAnswer)
        OpeningRows = 0     # how many rows of the console the frame's opening took, for the display to take off again
        Ended       = $null # the run's end, put in place whole: the display then shows its last frame (Set-LastFrame)
        Question    = $null # the question that waits, replaced whole at every key: @{ Title; Lines; Invalid; Typed; Caret } (Read-PanelLine)
        LeastWidth  = $DisplayLeastWidth
        LeastHeight = $DisplayLeastHeight
        PanesWidth  = $DisplayPanesWidth
    }
}

function Set-ProgressStep {
    # The step MAIN has come to, on its row of -Progress: the row before it is
    # done, and its own is running, its counts at 0 for this step; or, with
    # -NotRun, NOT RUN where no step of it has run. A step of no row changes
    # nothing. Written to run in any language mode.
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '',
        Justification = 'Sets fields of the run''s state in memory; changes nothing outside it.')]
    param([hashtable]$Progress, [string]$Step, [switch]$NotRun)
    $row = $Progress.Rows | Where-Object { $_['Steps'].ContainsKey($Step) } | Select-Object -First 1
    if ($null -eq $row) { return }
    $before = $Progress.RowInHand
    if ($null -ne $before -and $before['Name'] -cne $row['Name']) { $before['Status'] = 'done' }
    if ($NotRun) {
        if ($row['Status'] -ceq 'waiting') { $row['Status'] = 'NOT RUN' }
        return
    }
    # The total first: a count is never shown against another step's.
    $row['Counts'][1] = 0
    $row['Counts'][0] = 0
    $row['Unit'] = $row['Steps'][$Step]
    $Progress.Step = $Step
    if ($row['Status'] -cne 'running') { $row['Since'] = [DateTime]::UtcNow }
    $row['Status'] = 'running'
    $Progress.Counts = $row['Counts']
    $Progress.RowInHand = $row
}

function Set-ProgressEnded {
    # A run that came to its end, on its last row, which no later step makes
    # done: done, or NOT RUN where the run left its writing steps out after a
    # mismatch. Written to run in any language mode.
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '',
        Justification = 'Sets a field of the run''s state in memory; changes nothing outside it.')]
    param([hashtable]$Run)
    if ($null -eq $Run.Progress.RowInHand) { return }
    $status = 'done'
    if ($null -ne $Run.LaterStepsNotRunCause) { $status = 'NOT RUN' }
    $Run.Progress.RowInHand['Status'] = $status
}

function Set-ProgressStopped {
    # A run that stopped, on its rows: the one in hand STOPPED, those still
    # waiting NOT RUN. Written to run in any language mode.
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '',
        Justification = 'Sets fields of the run''s state in memory; changes nothing outside it.')]
    param([hashtable]$Progress)
    if ($null -ne $Progress.RowInHand) { $Progress.RowInHand['Status'] = 'STOPPED' }
    foreach ($row in $Progress.Rows) { if ($row['Status'] -ceq 'waiting') { $row['Status'] = 'NOT RUN' } }
}

function Invoke-RunStep {
    # Runs one step of MAIN: records its name in $script:Run.Step and its row
    # in $script:Run.Progress, then runs it. A step keeps what it finds in
    # $Run; anything it leaves on the pipeline is discarded, so that nothing
    # reaches the console unformatted.
    # Once a step has set $Run.LaterStepsNotRunCause (the input does not
    # match its reference hash: FAIL, not STOPPED, ADR 0003), no later step
    # runs: each is named in run.log instead. -EndsRun: a step the run's end
    # needs, its grading or the ending itself, which runs all the same.
    param([string]$Step, [scriptblock]$Action, [switch]$EndsRun)
    if ($null -ne $script:Run.LaterStepsNotRunCause -and -not $EndsRun) {
        Set-ProgressStep -Progress $script:Run.Progress -Step $Step -NotRun
        Write-RunLogField 'Not run' ('{0}: {1}' -f $Step, $script:Run.LaterStepsNotRunCause)
        return
    }
    $script:Run.Step = $Step
    $rowBefore = $script:Run.Progress.RowInHand
    Set-ProgressStep -Progress $script:Run.Progress -Step $Step
    if ((Test-DisplayShown) -and $null -ne $rowBefore -and $rowBefore['Tells'] -and -not [object]::ReferenceEquals($rowBefore, $script:Run.Progress.RowInHand)) {
        & $script:DisplayShown.UpdateText -Run $script:Run
    }
    $null = & $Action
}

function Set-RunStopped {
    # Marks the run stopped, keeping where and why. -ScriptName: the path of
    # the file -ScriptLine is in. Written to run in any language mode.
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '',
        Justification = 'Sets fields of the run''s state in memory; changes nothing outside it.')]
    param([hashtable]$Run, [string]$Cause, [int]$ScriptLine, [string]$ScriptName)
    $Run.StopStep = $Run.Step
    $Run.StopCause = $Cause
    $Run.StopLine = $ScriptLine
    $Run.StopFile = ''
    if ($ScriptName -and $ScriptName -ne $Run.ScriptPath) {
        $folder = (Split-Path -Parent $Run.ScriptPath) + '\'
        if ($ScriptName.StartsWith($folder, [StringComparison]::OrdinalIgnoreCase)) { $ScriptName = $ScriptName.Substring($folder.Length) }
        $Run.StopFile = $ScriptName
    }
    Set-ProgressStopped -Progress $Run.Progress
}

function Get-RunFolderName {
    # noctuary_<yyyyMMddTHHmmss>Z for the run's start (ADR 0011), in the
    # invariant culture, so that no calendar or digits of the machine's own
    # enter it.
    param([DateTime]$StartUtc)
    if ($StartUtc.Kind -ne [DateTimeKind]::Utc) { throw 'the run folder''s name needs a UTC time' }
    return $RunFolderPrefix + $StartUtc.ToString("yyyyMMdd'T'HHmmss'Z'", [Globalization.CultureInfo]::InvariantCulture)
}

function New-RunFolder {
    # Makes the run folder in the output parent and returns its path. A
    # folder of that name already there (a run started in the same second)
    # is never reused: New-Item throws.
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '',
        Justification = 'The run folder is the run''s own record; noctuary declares no -WhatIf (no ShouldProcess support).')]
    param([string]$OutputParent, [DateTime]$StartUtc)
    $folder = Join-Path $OutputParent (Get-RunFolderName -StartUtc $StartUtc)
    $null = New-Item -ItemType Directory -Path $folder
    return $folder
}
