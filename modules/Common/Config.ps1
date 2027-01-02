# SPDX-License-Identifier: 0BSD
# Copyright (C) 2026 by outis
#
# Tables and settings of noctuary, read by noctuary.ps1; not a script to run.

# noctuary's files, as noctuary.ps1 has them (its region FILES); a Pester test
# holds the two equal, and $ShellStartArguments below.
$FileListName = 'noctuary-files.sha256'
$KnowledgeFileName = 'noctuary-knowledge.ps1'
$HelpersFileName = 'noctuary-helpers.dll'
$HiveBatchFileName = 'RECmd-registry-values.reb'
$FilesBelongTogether = "noctuary's files belong together:`nreplace all of them together"
$RulesFile = @{ Name = 'noctuary-rules.json'; Format = 1 }

$NoctuaryVersion = '2.2.0'

# The run's outcomes and their exit codes. The codes also rank the checks'
# statuses, PASS < WARN < FAIL: the worst status is the one with the
# highest code (Get-RunOutcome).
$ExitCodes = @{ PASS = 0; WARN = 1; FAIL = 2; STOPPED = 3 }
# The console's colour for each status word; NOT RUN has none.
$StatusColours = @{ PASS = 'Green'; WARN = 'Yellow'; FAIL = 'Red'; STOPPED = 'Red'; INFO = 'Cyan' }
# A line of the run's end that has such a status, and where: the verdict's, a
# check's row, an entry's (Write-ConsoleStatusLine, Set-LastFrame).
$StatusLinePattern = '^(?<before>  RESULT: |    \|-[^:]+: |  )(?<status>PASS|WARN|FAIL|STOPPED|INFO)(?<after>\W.*)$'

# The arguments an interactive powershell.exe is started with, each with the
# number of values that follow it: the names its -? lists (Windows PowerShell
# 5.1), and the short forms -nop, -noe, -ep and -exec. Read by
# Test-ShellStartedWith, to tell a value from a command given bare, and by
# Test-ShellStaysOpen, for a shell started without -NoExit: there, a form not
# listed here counts as a process that ends with the run, so that an
# interrupted run never leaves its caller an exit code of 0. No shape in
# $TableShapes, as $ExitCodes has none: the exit path reads it, and its Pester
# tests check it.
$ShellStartArguments = @{
    '-NoExit' = 0; '-noe' = 0; '-NoLogo' = 0; '-NoProfile' = 0; '-nop' = 0; '-NonInteractive' = 0; '-Sta' = 0; '-Mta' = 0
    '-ExecutionPolicy' = 1; '-ep' = 1; '-exec' = 1; '-Version' = 1; '-WindowStyle' = 1; '-InputFormat' = 1
    '-OutputFormat' = 1; '-PSConsoleFile' = 1; '-ConfigurationName' = 1; '-WorkingDirectory' = 1
}

# The rows of the run's progress, in the order the work happens ("The display").
#   Name  - what the row is called
#   Tool  - the tool whose files the row is on, as $ToolTable names it, $null
#           for none: once they are judged, the row has their status
#   Tells - whether its steps find what the display shows beside the rows (the
#           collection's contents, the host, Warnings, verdicts, counts), which
#           is then made anew once the row is done: some of it walks every file
#   Steps - MAIN's steps under it, each to the unit its counts are in, '' for a
#           step with nothing to count. Every step of MAIN is under one row, and
#           a row's steps follow one another there; a Pester test holds both.
# New-RunState reads it, before the shape check.
$DisplayRows = @(
    @{ Name = 'Start and input'; Tool = $null; Tells = $true; Steps = @{
            'checking the language mode' = ''; 'reading the clock' = ''; 'hashing the script' = ''; 'reading the file list' = ''
            'reading the functions' = ''; 'loading the helpers' = ''; 'reading the knowledge file' = ''; 'reading the rules file' = ''
            'reading the batch file' = ''; 'checking the tables' = ''; 'reading the command line' = ''; 'checking the date window' = ''; 'checking the index limit' = ''; 'checking the tools arguments' = ''
            'watching for Ctrl+C' = ''; 'checking where the input leads' = ''; 'choosing the output parent' = ''
            'creating the run folder' = ''; 'choosing how the run is shown' = ''; 'clearing QuickEdit' = ''; 'opening the run log' = ''; 'writing the run record' = ''; 'copying the case indicator file' = ''
            'unwrapping the input' = 'bytes'; 'listing the input' = ''; 'choosing the files to read' = ''; 'finding the tools' = '' } }
    @{ Name = 'Intake check'; Tool = $null; Tells = $true; Steps = @{ 'checking the input' = 'bytes' } }
    @{ Name = 'Staging'; Tool = $null; Tells = $true; Steps = @{ 'staging the files' = 'files' } }
    @{ Name = 'Registry hives'; Tool = 'RECmd'; Tells = $true; Steps = @{ 'reading the hives' = 'files'; 'stating the host facts' = '' } }
    @{ Name = 'ShimCaches'; Tool = 'AppCompatCacheParser'; Tells = $false; Steps = @{ 'reading the ShimCaches' = 'files' } }
    @{ Name = 'Amcache hives'; Tool = 'AmcacheParser'; Tells = $false; Steps = @{ 'reading the Amcache hives' = 'files' } }
    @{ Name = 'ShellBags'; Tool = 'SBECmd'; Tells = $false; Steps = @{ 'reading the ShellBags' = 'files' } }
    @{ Name = 'Shortcut files'; Tool = 'LECmd'; Tells = $false; Steps = @{ 'reading the shortcut files' = 'files' } }
    @{ Name = 'Jump Lists'; Tool = 'JLECmd'; Tells = $false; Steps = @{ 'reading the Jump Lists' = 'files' } }
    @{ Name = 'Recycle Bin'; Tool = 'RBCmd'; Tells = $false; Steps = @{ 'reading the Recycle Bin files' = 'files' } }
    @{ Name = 'Prefetch files'; Tool = 'PECmd'; Tells = $false; Steps = @{ 'reading the Prefetch files' = 'files' } }
    @{ Name = 'RecentFileCache files'; Tool = 'RecentFileCacheParser'; Tells = $false; Steps = @{ 'reading the RecentFileCache files' = 'files' } }
    @{ Name = 'SRUM databases'; Tool = 'SrumECmd'; Tells = $false; Steps = @{ 'reading the SRUM databases' = 'files' } }
    @{ Name = 'Event logs'; Tool = 'EvtxECmd'; Tells = $false; Steps = @{ 'reading the event logs' = 'files' } }
    @{ Name = 'Processing check'; Tool = $null; Tells = $true; Steps = @{ 'judging the processing' = 'files' } }
    @{ Name = 'Joining'; Tool = $null; Tells = $false; Steps = @{
            'giving the records their kinds' = 'records'; 'reading the host''s clock' = 'records'; 'joining the records' = 'records'
            'setting the uses beside the runs' = 'records'
            'making the rows' = 'rows'; 'taking in records' = 'rows'; 'tying the openings to the starts' = 'rows'
            'tying the autostart entries to the starts' = 'rows'
            'finding the programs no row names' = ''; 'finding the files no row names' = ''; 'applying the date window' = 'rows' } }
    @{ Name = 'Attribution'; Tool = $null; Tells = $true; Steps = @{
            'taking values from other actions' = 'rows'; 'taking accounts from SRUM' = 'rows'; 'taking values of the programs'' files' = 'rows'
            'naming the hosts' = 'rows'; 'finding the logon sessions' = 'rows'; 'attributing to the accounts the records name' = 'rows'
            'counting the days with a logon' = ''; 'finding the active windows' = ''; 'folding the refused logons' = 'rows'; 'accounting for the records' = 'records' } }
    @{ Name = 'Indicators and noise'; Tool = $null; Tells = $true; Steps = @{
            'testing the indicators' = 'rows'; 'testing the case indicators on the programs' = ''; 'testing the indicators on the programs' = ''
            'testing the case indicators on the files' = ''; 'testing the indicators on the autostart entries' = ''
            'testing conditions over several actions' = ''; 'putting the matches in order' = 'rows'
            'giving the rows their techniques' = 'rows'; 'rating the rows' = 'rows'; 'dropping the noise' = 'rows'
            'attributing by active window' = 'rows'; 'finding the rows from before the clock was set back' = ''; 'folding the repeated actions' = 'rows'
            'folding the files recorded in Amcache' = ''; 'pairing the first and last rows' = 'rows'; 'attributing the USB disks' = ''; 'counting the rows' = 'rows' } }
    @{ Name = 'Outputs'; Tool = $null; Tells = $false; Steps = @{
            'writing the timeline and the noise file' = 'rows'; 'writing the accounts output' = ''; 'writing the programs output' = ''; 'writing the files output' = ''
            'writing the autostart entries output' = ''; 'checking the value files' = 'files'
            'grading the checks' = ''; 'writing the overview' = ''; 'writing the workbooks' = 'rows'; 'ending the run' = '' } }
)

# Change 1-tools: the tools a run starts (ADR 0009), one row a tool.
#   Name        - the tool's name, as -WithoutTool takes it and the run log
#                 gives it
#   ProgramFile - the file a run starts, looked for in each folder
#   LibraryFile - the program library of the tool's .NET build beside it;
#                 hashed and its signature read with the program file
#   Reads       - the files it reads, in the words the Warnings and the
#                 overview show; which files those are is $FilesToReadRules'
#   LastBuild   - the last Windows build that has such files: an input is said
#                 to lack them only where its host is known to be of that
#                 build or an earlier one. $null: any build has them
#   PassCounted - what a PASS of the processing says of the files whose PASS
#                 rests on this tool, {0} their number
# The file names: the knowledge base, the files of one install
# of each tool's .NET 10 build (run: RECmd 2026.11.0; EvtxECmd 2026.11.0,
# carried to 2026.12.0, extrapolated). The .NET Framework 4.7.2 builds are
# one program file each, with no library (inferred, the vendor's zips of
# EvtxECmd 2026.12.0 and RECmd 2026.11.0).
# RecentFileCacheParser 2026.11.0's two builds are the same way (the knowledge
# base, inferred). LastBuild 7601 is Windows 7 and Server 2008 R2:
# a clean install of a later release has no RecentFileCache.bcf (there,
# inferred; its sources disagree on whether later servers come to have one).
# SrumECmd's: inferred. LECmd's, JLECmd's, SBECmd's and RBCmd's 2026.11.0 are
# the same way (there, inferred).
$ToolTable = @(
    @{ Name = 'EvtxECmd'; ProgramFile = 'EvtxECmd.exe'; LibraryFile = 'EvtxECmd.dll'; Reads = 'event logs this release reads'; LastBuild = $null
        PassCounted = 'event logs: {0}, each record they hold read' }
    @{ Name = 'RECmd'; ProgramFile = 'RECmd.exe'; LibraryFile = 'RECmd.dll'; Reads = 'registry hives'; LastBuild = $null
        PassCounted = 'hives: {0}, RECmd reported no damage' }
    @{ Name = 'PECmd'; ProgramFile = 'PECmd.exe'; LibraryFile = 'PECmd.dll'; Reads = 'Prefetch files'; LastBuild = $null
        PassCounted = 'Prefetch files: {0}, PECmd reported no error in them, and their ends are there' }
    @{ Name = 'RecentFileCacheParser'; ProgramFile = 'RecentFileCacheParser.exe'; LibraryFile = 'RecentFileCacheParser.dll'; Reads = 'RecentFileCache files'; LastBuild = 7601
        PassCounted = 'RecentFileCache files: {0}, their checksum right' }
    @{ Name = 'AppCompatCacheParser'; ProgramFile = 'AppCompatCacheParser.exe'; LibraryFile = 'AppCompatCacheParser.dll'; Reads = 'SYSTEM hives'; LastBuild = $null
        PassCounted = 'hives with a ShimCache: {0}, each entry noctuary counts written out' }
    @{ Name = 'SrumECmd'; ProgramFile = 'SrumECmd.exe'; LibraryFile = 'SrumECmd.dll'; Reads = 'SRUM databases'; LastBuild = $null
        PassCounted = 'SRUM databases: {0}, SrumECmd reported no row lost of the tables noctuary reads' }
    @{ Name = 'AmcacheParser'; ProgramFile = 'AmcacheParser.exe'; LibraryFile = 'AmcacheParser.dll'; Reads = 'Amcache hives'; LastBuild = $null
        PassCounted = 'Amcache hives: {0}, AmcacheParser reported no damage' }
    @{ Name = 'SBECmd'; ProgramFile = 'SBECmd.exe'; LibraryFile = 'SBECmd.dll'; Reads = 'user hives'; LastBuild = $null
        PassCounted = 'user hives: {0}, each ShellBag SBECmd counts written out' }
    @{ Name = 'LECmd'; ProgramFile = 'LECmd.exe'; LibraryFile = 'LECmd.dll'; Reads = 'shortcut files'; LastBuild = $null
        PassCounted = 'shortcut files: {0}, each written out by LECmd' }
    @{ Name = 'JLECmd'; ProgramFile = 'JLECmd.exe'; LibraryFile = 'JLECmd.dll'; Reads = 'Jump Lists'; LastBuild = $null
        PassCounted = 'Jump Lists: {0}, JLECmd reported no error in them, and each entry an automatic one counts is written out' }
    @{ Name = 'RBCmd'; ProgramFile = 'RBCmd.exe'; LibraryFile = 'RBCmd.dll'; Reads = 'Recycle Bin $I files'; LastBuild = $null
        PassCounted = 'Recycle Bin $I files: {0}, RBCmd reported no error in them' }
)

# The width of the labels in the run log's and the console's "label : value"
# lines.
$FieldLabelWidth = 14

# The start of every refusal's cause (GLOSSARY.md, "Refusal"; ADR 0003).
$RefusalPrefix = 'refused: '

# The run folder's list of what was found and not read (ADR 0011, "Names").
$NotReadFileName = 'not-read.csv'

# Change 1-staging.
# What a file to read is: a main file, or a side file, read only with the
# main file it stands beside. One row a role, in the order the files are read
# and counted:
#   Role     - its name in run.log and in the Warnings
#   Artefact - the words for it in not-read.csv
#   Called   - the short word for it in a reason: 'its log ...'
#   Main     - the role of its main file; $null for a main file, as are the
#              two below
#   BesideBy - how its main file is found: 'name', the side file's name
#              without its last extension, in the same folder; or 'folder',
#              any name in the same folder
#   NoMain   - the reason in not-read.csv where there is no such main file
#   ReadByFolder - whether one process reads a folder of them: where one of a
#              folder is not staged, or is copied, all of them are copied, so
#              that the folder the tool is given holds those read and no other
#   AlwaysCopied - whether it is copied into the working folder wherever it lies,
#              since its tool would also read what lies beside it
#   TimesKept - whether its rows need the file's own times on the host, from the
#              collector's record of it
$FileRoles = @(
    @{ Role = 'event log'; Artefact = 'an event log'; Called = 'event log'; Main = $null; BesideBy = $null; NoMain = $null; ReadByFolder = $false; AlwaysCopied = $false; TimesKept = $false }
    @{ Role = 'hive'; Artefact = 'a registry hive'; Called = 'hive'; Main = $null; BesideBy = $null; NoMain = $null; ReadByFolder = $false; AlwaysCopied = $false; TimesKept = $false }
    @{ Role = 'hive log'; Artefact = 'a registry hive''s transaction log'; Called = 'log'; Main = 'hive'; BesideBy = 'name'
        NoMain = 'no hive of its name beside it'; ReadByFolder = $false; AlwaysCopied = $false; TimesKept = $false }
    @{ Role = 'Prefetch file'; Artefact = 'a Prefetch file'; Called = 'Prefetch file'; Main = $null; BesideBy = $null; NoMain = $null; ReadByFolder = $true; AlwaysCopied = $false; TimesKept = $false }
    @{ Role = 'RecentFileCache file'; Artefact = 'a RecentFileCache file'; Called = 'RecentFileCache file'; Main = $null; BesideBy = $null; NoMain = $null; ReadByFolder = $false; AlwaysCopied = $false; TimesKept = $false }
    @{ Role = 'SRUM database'; Artefact = 'a SRUM database'; Called = 'database'; Main = $null; BesideBy = $null; NoMain = $null; ReadByFolder = $false; AlwaysCopied = $false; TimesKept = $false }
    @{ Role = 'SRUM side file'; Artefact = 'a file beside a SRUM database'; Called = 'side file'; Main = 'SRUM database'; BesideBy = 'folder'
        NoMain = 'no SRUDB.dat in its folder'; ReadByFolder = $false; AlwaysCopied = $false; TimesKept = $false }
    @{ Role = 'Amcache hive'; Artefact = 'an Amcache hive'; Called = 'hive'; Main = $null; BesideBy = $null; NoMain = $null; ReadByFolder = $false; AlwaysCopied = $false; TimesKept = $false }
    @{ Role = 'Amcache hive log'; Artefact = 'an Amcache hive''s transaction log'; Called = 'log'; Main = 'Amcache hive'; BesideBy = 'name'
        NoMain = 'no hive of its name beside it'; ReadByFolder = $false; AlwaysCopied = $false; TimesKept = $false }
    @{ Role = 'Amcache database'; Artefact = 'an Amcache database'; Called = 'database'; Main = 'Amcache hive'; BesideBy = 'folder'
        NoMain = 'no Amcache.hve in its folder'; ReadByFolder = $false; AlwaysCopied = $false; TimesKept = $false }
    # A shortcut's own times are when it was made and last made anew; of the Jump
    # Lists the automatic ones' created time is needed (the knowledge base).
    @{ Role = 'shortcut file'; Artefact = 'a shortcut file'; Called = 'shortcut file'; Main = $null; BesideBy = $null; NoMain = $null; ReadByFolder = $true; AlwaysCopied = $false; TimesKept = $true }
    @{ Role = 'Jump List'; Artefact = 'a Jump List'; Called = 'Jump List'; Main = $null; BesideBy = $null; NoMain = $null; ReadByFolder = $true; AlwaysCopied = $false; TimesKept = $true }
    # RBCmd lists the files of a deleted folder that lies beside its $I file.
    @{ Role = 'Recycle Bin $I file'; Artefact = 'a Recycle Bin $I file'; Called = '$I file'; Main = $null; BesideBy = $null; NoMain = $null; ReadByFolder = $true; AlwaysCopied = $true; TimesKept = $false }
)

# How many problems with the collector's own records run.log names before
# "and <n> more".
$CollectorRecordProblemsShown = 5

# Two bits of a Windows console's input mode: ENABLE_QUICK_EDIT_MODE, and
# ENABLE_EXTENDED_FLAGS, without which the mode does not tell QuickEdit's
# state.
$ConsoleModeQuickEdit = 0x40
$ConsoleModeExtendedFlags = 0x80

# The smallest window it is drawn in, and reads an answer in.
$DisplayLeastWidth = 80
$DisplayLeastHeight = 24
# The least width it is drawn in two panes in: Windows Terminal's own default.
$DisplayPanesWidth = 120

# Stage 3: 3-evaluator/forms
# A row's criticality, as the cell holds it, the highest first: the number
# before the word keeps them in order wherever they are sorted as text.
$CriticalityLevels = @('1 critical', '2 high', '3 medium', '4 low', '5 informational', '6 not stated')

$RunFolderPrefix = 'noctuary_'
$RunLogFileName = 'run.log'

# Change 1-date-window. The margin a time not known to be UTC is kept on
# (ADR 0004): such a time is kept where, read in some zone whose offset from
# UTC lies between these two, it would fall inside the date window, so from
# the start plus the earliest offset to the end plus the latest: UTC-12:00 to
# UTC+14:00. This release reads such times: some events' own time fields.
$DateWindowMarginEarliestOffsetHours = -12
$DateWindowMarginLatestOffsetHours = 14

# The forms -StartUtc and -EndUtc take (ADR 0004), as a refusal and a
# prompt name them: one line each, to sit under a "label : value" line.
$DateWindowBoundForms = @(
    'yyyy-MM-dd, yyyy-MM-dd HH:mm or yyyy-MM-dd HH:mm:ss, in UTC,'
    'with up to seven digits of a second; a T in place of the'
    'space and a trailing Z or +00:00 are accepted after a time'
)

# What a fact's Short says where it is not determined.
$HostFactNotDetermined = 'not determined'

# How many days, up to that of the last event record read, the days with a logon are
# counted over, and how many accounts the display and the overview show of them.
$LogonDaysCounted = 30
$LogonAccountsShown = 3

# not-read.csv's reasons for a file of a collection whose stored name gives no
# path on a drive (Get-FilePassedOver).
$ShadowCopyReason = 'in a shadow copy: not read by this release'
$NoDrivePathReason = 'its stored name gives no path on a drive, so its place on the host is not known'
# ... and for a virtual disk among loose files, such as KAPE's --vhdx leaves.
$VirtualDiskReason = 'a virtual disk, not opened by this release: give the files copied out of it'
