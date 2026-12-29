# SPDX-License-Identifier: 0BSD
# Copyright (C) 2026 by outis
#Requires -Version 5.1

<#
.SYNOPSIS
    noctuary 2.2.0: runs the EZ tools over one Windows host's triage
    collection and writes a timeline of actions with attribution, indicator
    matches and ATT&CK techniques, an accounts output and an overview.
.DESCRIPTION
    A run checks that PowerShell runs in FullLanguage mode, reads its own
    files and checks each against its file list, checks its tables, reads
    its command line and the date window or asks for them, compiles its
    helpers, checks where the input and the output parent lead, creates the
    run folder noctuary_<yyyyMMddTHHmmss>Z in the output parent, writes
    run.log there (what ran, the knowledge it carries, when, by whom, where
    and on what), unwraps a zip or zip part that is in a .gz into a working
    folder in %TEMP%, lists the input, recognising a Velociraptor
    collection of any artefact, a collection of latro's or KAPE's target
    output (zipped, split over zip parts, or in a folder) or else reading
    it by the loose fallback, writes
    not-read.csv, chooses the files it reads (event logs; the SYSTEM,
    SOFTWARE and SECURITY hives and each user's NTUSER.DAT and UsrClass.dat,
    with their transaction logs; Amcache.hve with its transaction logs and
    databases; Prefetch files; RecentFileCache.bcf; SRUDB.dat with the files
    beside it), finds the tools those need and records them, checks a zip,
    or a split zip's parts read in order as one (each of latro's alone),
    against the SHA-256 in its collector's log (the zip's name with .log for
    .zip, in the folder given),
    stages the files, and ends with an exit code.

    A zip that does not match the hash its collector's log gives, or one
    zip part of latro's that does not, is not analysed: the steps after the
    check do not run, and the run ends FAIL.
    An input with no such hash (no log, a log without exactly one hash line
    in the collector's form, a log that cannot be read, an extracted
    collection, KAPE's output, loose files) is unverified, "no reference hash", and is not
    hashed; run.log says why and names it by path, size and times.

    A file on disk is read where it is, bar an extracted collection's event
    logs: where some hold no event noctuary reads, the others are copied
    into a working folder in %TEMP%, removed as the run ends. A zip's
    entries are extracted into that folder, each checked
    against its CRC-32 in the zip unless the zip matched its reference hash;
    an upload the collector stored by ranges is laid out there. A file that
    fails a check, or a file stored by ranges that the collector padded, is
    not read: run.log and not-read.csv name it. A file the collection holds
    only a part of, or a padded one stored whole, is read, and named.

    The tools are run, what they write is kept in the run folder, and
    run.log judges each file by it. The records of one action are joined
    into a row, put down to an account where the records or the active
    windows allow it, tested against the indicators and rated. Rows a noise
    rule names go to the noise file. The run folder then holds the timeline,
    the noise file, the accounts output, its noise file and the overview, as
    CSV, as JSON Lines and as two ODS workbooks for LibreOffice Calc, the
    noise files in the second; one of these forms, or several.

    The verdict is the worse of two checks. Intake: PASS where a zip matches
    its reference hash, WARN where the input has none, the check was skipped
    or loose files were read from beside the zip, FAIL on a mismatch.
    Processing: PASS where every record of each event log was read and every
    entry counted in a ShimCache written out, RECmd reported no damage in a
    hive, AmcacheParser none in an Amcache hive, PECmd no error in a
    Prefetch file, whose end is there, and SrumECmd no row lost of the tables
    noctuary reads of a SRUM database, and a RecentFileCache file's checksum
    is right and each entry read, WARN where a file was read in part or a
    tool gone without, FAIL otherwise; a Prefetch file of zeros alone is
    named in the Warnings and not graded, and processing is FAIL where the
    run read no other file. It says nothing of what the input lacks: the
    Warnings, before the result, name that, with each file or check that is
    no PASS. run.log ends with the Warnings and the result, and so does the
    console in line mode; the display's last frame has the same result, and
    as many of the Warnings as the window has room for.

    A run is shown as the display, full screen, from its first question, or
    once its run folder exists where it asks none, to its last frame: its
    settings, the examined host once the registry hives are read, a row for
    each part of the work, what the collection holds, the Failures and
    Warnings as they come, and at the end the result, with the counts where
    the window has room for them. From 120 columns on, the host stands left of
    the rows. It needs a window of 80 x 24 or more. A smaller one shows a notice: the run goes on, but a question waits
    until the window is large enough. The last frame stays until q or Ctrl+C
    is pressed, whatever started the run; no other key leaves it. Then the
    terminal is as it was before the run, with nothing printed, and the exit
    code is the run's own. NO_COLOR, where set, takes the colours away in both
    modes.

    A run is shown in line mode, as lines that scroll, where -LineMode is
    given; in a PowerShell host that is no console; where its input or output
    is redirected or its shell was started with -NonInteractive; where nobody
    can see the console's window; and where the console takes no VT sequences
    or does not answer one. A display that ends by an error leaves the run in
    line mode too. run.log says how the run was shown, and why in line mode.
    A script that runs noctuary in a window someone can see waits at each
    run's last frame, unless it gives -LineMode.

    A prompted run is one given no parameter bar -Ods, -JsonLines, -NoCsv
    and -LineMode. It asks for the input (a path, in double quotes or not)
    and the date window, and asks again after an answer it does not accept.
    An input refused for where it is or what it holds ends the run and is not
    asked for again. Later it asks only where a tool the input needs is missing
    (a folder to look in, stop, or go on without it: its files are not
    read, and processing is WARN) and where the working folder's or the
    run folder's volume has little free space (go on, or stop). run.log
    holds each question, and each answer as typed. Any other parameter
    makes the run unprompted: it never prompts and needs -InputPath.

    While the run works, QuickEdit is off in its own console window, so
    that a click there cannot pause it; it is as it was found while a
    question waits and once the work has ended. It is left alone where
    the input or output is redirected. run.log names each change.

    In line mode, where its window would close as the run ends (started from
    Explorer), the run holds it open, however it ended: Ctrl+C or closing the
    window finishes it, no other key does, and the exit code stays the run's
    own. That is judged so: a visible console window with powershell.exe as
    its only process, started with this script on its command line, without
    -NonInteractive, and ending with it. A run in a language mode other than
    FullLanguage, or one PowerShell refuses to load, does not hold its window.

    Every value is taken as text and checked by the script. A refusal
    declines the run before any analysis and exits 3 (STOPPED), naming
    what was refused; nothing is written:
      - an argument noctuary does not take, or a second bare argument;
      - -NoCsv without -Ods or -JsonLines (no output format left);
      - -StartUtc or -EndUtc not in an accepted form, or an end before the
        start; -IndexLimit not a whole number of at least 100000;
        -ToolsFolder naming no folder; -WithoutTool naming a tool noctuary
        does not run;
      - a prompted run with nobody to answer: its input or output is
        redirected, or its shell was started with -NonInteractive;
      - -InputPath missing in an unprompted run, not a file-system path,
        or naming nothing that exists; an input inside the Windows folder,
        or the system volume's root, or whose final path cannot be read;
      - an -IndicatorPath that is not a file, cannot be read as UTF-8, or
        holds a line with a control character;
      - an -OutputPath that is not a file-system path, whose run folder
        would sit inside the input, whose final path cannot be read, that
        is a file, or that cannot be created; with no -OutputPath given, no
        default that can be used.
    Whether one path is inside another is judged by the final paths Windows
    gives for both, so a junction, a link, a short name, a \\?\ path and a
    subst or mapped drive are seen through; so is a share of this machine,
    traced to its folder by the volume's serial number and the file index
    (one on a volume that cannot open a folder by its index, such as FAT32
    or exFAT, is refused: give its path on this machine). Two paths to
    another server are compared by the same numbers. Not seen: a share of
    another server that begins inside the input, and a server that gives no
    such numbers.

    Common parameters (-Verbose, -ErrorAction, ... and their aliases)
    are taken, typed or supplied by the caller's $PSDefaultParameterValues,
    and change nothing: the run sets its own preference variables, and
    run.log names each one given. The caller's $PSDefaultParameterValues
    is cleared for the run, so that it changes nothing the script calls.

    The script is one of several files, kept in one folder. functions\ holds
    most of its code, a file a part of the work. The knowledge file,
    noctuary-knowledge.ps1, holds the tables of what events mean and how
    they are joined, named and rated. The rules file, noctuary-rules.json,
    holds the indicators of bad behaviour and the detection rules most were
    converted from; it is read as data, never run. The file list,
    noctuary-files.sha256, names each of these and the script with its
    SHA-256, in the form sha256sum writes and checks: a run without it, or
    with a file missing or another than it names, is STOPPED before any
    input is read, so all are kept, and replaced, together. run.log gives
    the list's own SHA-256.

    An input is refused for what it holds too, once the run folder exists:
    two or more collections, a split zip not complete or not in order, or no
    file this release reads.

    A run that stops before its run folder exists (a refusal, the language
    mode, one of noctuary's own files, a table) says why on the console
    alone, on the last frame where the display is shown by then; once the
    folder exists, run.log names where it stopped.

    Exit codes: 0 PASS, 1 WARN, 2 FAIL, 3 STOPPED (a refusal among its
    causes). Exit 1 with no run folder means PowerShell refused the call
    before the script ran: a switch given a value (-JsonLines:yes), a
    parameter given twice, an ambiguous prefix (-In), or a parameter with
    no value at the end of the line. Typed at a prompt, such a call sets
    no exit code: $? is False.

    A run interrupted by Ctrl+C, or by its host stopping it, is STOPPED:
    its console and run.log say so, and its PowerShell process ends with exit
    code 3, whatever its -Command had still to run: at once in line mode, else
    once its last frame is left, by q or a second Ctrl+C. A shell that
    stays open (a prompt, -NoExit) is left open, its $LASTEXITCODE 3; a
    prompt started without -NoExit and with an argument in a form
    $ShellStartArguments (CONFIG) does not list is closed. An interruption
    before the run's first step, while PowerShell still loads the script, or
    after its last line, just before it exits, can leave exit code 0: before
    the first step nothing is printed and there is no run folder; after the
    last line run.log holds the run's outcome, as the console does in line
    mode.

    Dot-sourced (as Pester does), the script defines its tables and
    functions and runs nothing.
.PARAMETER InputPath
    The input: a collection's zip, the folder of a split zip's parts, an
    extracted collection's folder, a folder holding one of these at its top
    or one level down, or a loose file. A zip or a zip part can be in a .gz
    named for it (x.zip.gz). Taken literally, never as a wildcard.
    Position 0; every other parameter is given by name.
.PARAMETER OutputPath
    The output parent: the folder the run folder is created in, created if
    it does not exist. Default: the current directory, then the script's
    folder, then %TEMP%, skipping one whose run folder would sit inside the
    input or inside the Windows folder.
.PARAMETER StartUtc
    The date window's start, inclusive, UTC: yyyy-MM-dd, yyyy-MM-dd HH:mm
    or yyyy-MM-dd HH:mm:ss with up to seven digits of a second; a T for
    the space, and a trailing Z or +00:00, accepted. Default: none.
.PARAMETER EndUtc
    The date window's end, inclusive, in the forms of -StartUtc; an end
    given as a day, minute or second covers all of it. Default: none.
.PARAMETER ToolsFolder
    A folder holding the tools (EvtxECmd, RECmd, PECmd,
    RecentFileCacheParser, AppCompatCacheParser, SrumECmd, AmcacheParser),
    each in the folder or in a folder one or two levels down; used alone, in
    place of PATH.
.PARAMETER IndexLimit
    The most files and folders the loose fallback indexes: a whole number
    of at least 100000 (the default).
.PARAMETER IndicatorPath
    A case indicator file: UTF-8, one literal value per line (a file name,
    an address, an account, a file's SHA-1), blank lines and lines starting
    with # skipped. A SHA-1 matches where Amcache holds it of the program's
    file. Never prompted for.
.PARAMETER Ods
    Also write the outputs as two workbooks for LibreOffice Calc:
    <host>_noctuary.ods (overview, timeline, accounts) and <host>_noise.ods.
    An output with more rows than Calc opens goes on in further sheets.
.PARAMETER JsonLines
    Also write the outputs in the JSON Lines form.
.PARAMETER NoCsv
    Write no CSV; refused unless -Ods or -JsonLines is given.
.PARAMETER LineMode
    Show the run in line mode, as lines that scroll, whatever the console
    can show. Started from a shell, such a run ends without waiting for a
    key.
.PARAMETER WithoutTool
    Go on without the named missing tools, comma-separated in one quoted
    value ('RECmd,EvtxECmd'): their files are not read, and processing is
    WARN.
.PARAMETER SkipIntakeCheck
    Skip the intake check against the collection's reference hash: the run
    is labelled "intake not checked, at the analyst's request: not
    verified" and is WARN at best.
.PARAMETER UnknownArgument
    Not a parameter: it collects every argument noctuary does not take,
    so that the run refuses it (exit 3).
.EXAMPLE
    powershell.exe -File .\noctuary.ps1 -InputPath D:\cases\WKS-07.zip
.EXAMPLE
    .\noctuary.ps1 D:\cases\WKS-07.zip -OutputPath E:\out -JsonLines
#>
[CmdletBinding(PositionalBinding = $false)]
param(
    # Change 1-command-line. No comment stands between the help above and
    # this block, so that PowerShell finds the help. PositionalBinding off:
    # every parameter bar -InputPath is given by name. Every value is a
    # [string], checked by the script, so that a value not accepted is
    # noctuary's refusal, never PowerShell's binding error. The names also
    # stand in $CommandLineParameters (CONFIG); a Pester test checks the two
    # agree.
    [Parameter(Position = 0)]
    [string]$InputPath,
    [string]$OutputPath,
    [string]$StartUtc,
    [string]$EndUtc,
    [string]$ToolsFolder,
    [string]$IndexLimit,
    [string]$IndicatorPath,
    [switch]$Ods,
    [switch]$JsonLines,
    [switch]$NoCsv,
    [switch]$LineMode,
    [string]$WithoutTool,
    [switch]$SkipIntakeCheck,
    # Every other argument lands here and is refused.
    [Parameter(ValueFromRemainingArguments = $true)]
    [object[]]$UnknownArgument
)

#region CONFIG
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

# The shape of each table the shape check covers (ADR 0007: each table is
# checked at load, the knowledge file's and the rules file's by the
# project's tests alone). Every table of the knowledge file needs one here.
#   Form   - 'hashtable' (the table is one hashtable), 'rows' (an array of
#            hashtables, each a row), 'clause rows' (the same, of the tables
#            that state conditions: the one form a field of the type
#            'clauses' may stand in) or 'strings' (an array of strings, with
#            no Fields)
#   Fields - each field the table or each row must hold, and its type:
#            'string', 'string-or-null', 'integer', 'integer-or-null',
#            'boolean', 'string-list' (an array of strings, @() too), 'string-table'
#            (a hashtable of strings to strings, @{} too), 'clauses' (what
#            a record's values must be: Get-TableRowProblem), or
#            'one of: <word>, <word>', a closed list of words, matched with
#            their case: any other word is refused here, at load, so no
#            function that reads one tests for it. No other field is
#            allowed.
# $ExitCodes has no shape: the exit path reads it to report this check's
# failure, so its Pester tests check it instead.
# The grades of a row of stage 2's knowledge tables; 'none' for what the
# knowledge base defines rather than states (a kind of record, a label).
$KnowledgeGradeWords = 'one of: run, research, documented, catalogued, reported, inferred, opinion, assumed, none'
$TableShapes = @{
    KnowledgePointInTime = @{
        Form   = 'hashtable'
        Fields = @{ Commit = 'string'; Build = 'string'; Grading = 'string' }
    }
    KnowledgeGaps = @{
        Form   = 'rows'
        Fields = @{
            Item = 'string'; State = 'string'; Grade = 'string-or-null'
            Scope = 'string'; RestsOn = 'string'; Gap = 'string'
        }
    }
    CommandLineParameters = @{
        Form   = 'rows'
        Fields = @{
            Name = 'string'; Value = 'string'; Run = 'string'; Format = 'string'
            CheckedBy = 'string'
        }
    }
    DisplayRows = @{
        Form   = 'rows'
        Fields = @{ Name = 'string'; Tool = 'string-or-null'; Tells = 'boolean'; Steps = 'string-table' }
    }
    # Change 1-tools
    ToolTable = @{
        Form   = 'rows'
        Fields = @{ Name = 'string'; ProgramFile = 'string'; LibraryFile = 'string'; Reads = 'string'; LastBuild = 'integer-or-null'; PassCounted = 'string' }
    }
    ToolEnvironment = @{
        Form   = 'hashtable'
        Fields = @{
            'Exceptionless__Enabled' = 'string'; 'Exceptionless:Enabled' = 'string-or-null'
            'DOTNET_SYSTEM_GLOBALIZATION_INVARIANT' = 'string'
        }
    }
    # Change 1-intake-forms.
    VelociraptorRootMark = @{ Form = 'strings' }
    LatroManifestColumns = @{ Form = 'strings' }
    LatroHashHeadings = @{ Form = 'strings' }
    LatroOutcomesOfMany = @{ Form = 'strings' }
    KapeCopyLogColumns = @{ Form = 'strings' }
    KapeSkipLogColumns = @{ Form = 'strings' }
    KapeStoredNames = @{
        Form   = 'rows'
        Fields = @{ Stored = 'string'; OnHost = 'string' }
    }
    VelociraptorCollectionRoot = @{
        Form   = 'rows'
        Fields = @{
            Item = 'string'; State = 'string'; Grade = 'string-or-null'
            Scope = 'string'; RestsOn = 'string'
            ResultsFolder = 'string'; UploadsFolder = 'string'; ClientInfo = 'string'
            CollectionContext = 'string'; Requests = 'string'; Log = 'string'
            LogIndex = 'string'; Uploads = 'string'; UploadsIndex = 'string'
            TargetsUploads = 'string'
        }
    }
    CompiledHelpers = @{
        Form   = 'rows'
        Fields = @{ Name = 'string'; Namespace = 'string-or-null'; Source = 'string' }
    }
    # Change 1-staging
    FileRoles = @{
        Form   = 'rows'
        Fields = @{
            Role = 'string'; Artefact = 'string'; Called = 'string'
            Main = 'string-or-null'; BesideBy = 'string-or-null'; NoMain = 'string-or-null'
            ReadByFolder = 'boolean'
        }
    }
    FilesToReadRules = @{
        Form   = 'rows'
        Fields = @{ Role = 'string'; Tools = 'string-list'; HostFolder = 'string'; NamePattern = 'string'; BelowWindowsOld = 'boolean' }
    }
    KindsNotRead = @{
        Form   = 'rows'
        Fields = @{ Kind = 'string'; Tool = 'string'; NamePattern = 'string'; HostPattern = 'string'; InHivesRead = 'boolean' }
    }
    # Change 1-prompts
    MissingToolChoices = @{
        Form   = 'rows'
        Fields = @{ Answer = 'string'; Text = 'string' }
    }
    FreeSpaceChoices = @{
        Form   = 'rows'
        Fields = @{ Answer = 'string'; Text = 'string' }
    }
    # Change 1-tool-output
    ToolOutputKeys = @{
        Form   = 'rows'
        Fields = @{ Tool = 'string'; Key = 'string'; Type = 'string'; Always = 'boolean' }
    }
    EventRecordValues = @{ Form = 'strings' }
    # Change t-judging
    ToolConsoleLines = @{
        Form   = 'rows'
        Fields = @{ Tool = 'string'; Shows = 'string'; Pattern = 'string'; Grade = 'one of: none, logged, note, part, problem'; Text = 'string-or-null' }
    }
    # Change t-shimcache, for t-amcache too
    ParserHiveLines = @{
        Form   = 'rows'
        Fields = @{ Shows = 'string'; Pattern = 'string'; Reading = 'string-or-null' }
    }
    # Change t-csv
    ToolCsvForms = @{
        Form   = 'rows'
        Fields = @{
            Tool = 'string'; Table = 'string'; NamePattern = 'string'; Header = 'string-list'
            Keep = 'string-list'; Times = 'string-table'; NoTime = 'string-list'; JoinBy = 'string-list'
        }
    }
    RecordUses = @{
        Form   = 'rows'
        Fields = @{ Tool = 'string'; Table = 'string'; Columns = 'string-list'; UsedFor = 'string' }
    }
    # Change t-srum
    SrumTables = @{
        Form   = 'rows'
        Fields = @{ Name = 'string'; Id = 'string'; CountLine = 'string-or-null'; Read = 'boolean' }
    }
    ProgramRunFields = @{
        Form   = 'rows'
        Fields = @{ RecordKind = 'string'; Path = 'string'; Sid = 'string-list'; Name = 'string'; Proved = 'boolean' }
    }
    # Change 1-recmd
    HiveKinds = @{
        Form   = 'rows'
        Fields = @{ NamePattern = 'string'; HiveType = 'string'; HoldsRuns = 'boolean' }
    }
    HiveBatchEntries = @{
        Form   = 'rows'
        Fields = @{ HiveType = 'string'; Fact = 'string'; KeyPath = 'string'; ValueName = 'string-or-null'; Recursive = 'boolean' }
    }
    HiveConsoleLines = @{
        Form   = 'rows'
        Fields = @{ Shows = 'string'; Pattern = 'string'; Reading = 'string-or-null'; Caveat = 'string-or-null' }
    }
    HiveValueSources = @{
        Form   = 'hashtable'
        Fields = @{ HiveFile = 'string'; Logs = 'string'; BeforeLogs = 'string'; WithoutLogs = 'string'; NotDetermined = 'string'; Database = 'string' }
    }
    # Change 1-evtx-run
    EventsToRead = @{
        Form   = 'rows'
        Fields = @{ EventId = 'integer'; WindowOnTimeCreated = 'boolean' }
    }
    # Change 1-processing
    EventLogConsoleLines = @{
        Form   = 'rows'
        Fields = @{ Shows = 'string'; Pattern = 'string' }
    }
    # Change 1-verdict
    StatusColours = @{
        Form   = 'hashtable'
        Fields = @{ PASS = 'string'; WARN = 'string'; FAIL = 'string'; STOPPED = 'string'; INFO = 'string' }
    }

    # Stage 2's tables, an anchor a piece in the order the steps run. The
    # fields' meaning is above each table (the knowledge file, CONFIG).
    # Stage 2: 2-row-values/reading
    ReadableReleases = @{ Form = 'strings' }
    CreatorSubjectReleases = @{ Form = 'strings' }
    RecordKinds = @{
        Form   = 'rows'
        Fields = @{
            Name = 'string'; Provider = 'string'; EventId = 'integer'; FieldsHeld = 'boolean'; Logs = 'string-list'
            Grade = $KnowledgeGradeWords; RestsOn = 'string'
        }
    }
    OtherRecordKinds = @{
        Form   = 'rows'
        Fields = @{ Name = 'string'; Tool = 'string'; Table = 'string'; Grade = $KnowledgeGradeWords; RestsOn = 'string' }
    }
    RecordKindTests = @{
        Form   = 'rows'
        Fields = @{
            RecordKind = 'string'; Field = 'string'
            Test = 'one of: equals, equals-field, not-equals-field, in, not-in, starts-with, not-starts-with, ends-with, contains, not-exists, is-address, is-not-address, is-not-loopback, is-not-multicast'
            Values = 'string-list'; AnyCase = 'boolean'
            Grade = $KnowledgeGradeWords; RestsOn = 'string'
        }
    }
    EventLogs = @{
        Form   = 'rows'
        Fields = @{ Log = 'string'; File = 'string'; Grade = $KnowledgeGradeWords; RestsOn = 'string' }
    }
    TimeFields = @{
        Form   = 'rows'
        Fields = @{
            RecordKind = 'string'; Field = 'string'
            Verdict = 'one of: shown, interpolated, extrapolated, not held'; Releases = 'string-list'
            Grade = $KnowledgeGradeWords; RestsOn = 'string'
        }
    }

    # Stage 2: 2-joins/clock

    # Stage 2: 2-joins/pairing
    IdentifierValues = @{
        Form   = 'rows'
        Fields = @{
            Identifier = 'string'; Value = 'string'; Means = 'one of: no value, recurs'
            Grade = $KnowledgeGradeWords; RestsOn = 'string'
        }
    }

    # Stage 2: 2-joins/engine
    ActionTraces = @{
        Form   = 'rows'
        Fields = @{
            Action = 'string'; RecordKind = 'string'; Part = 'one of: foundational, complementary'
            Side = 'one of: local, no domain controller, source, destination, domain controller, domain controller or local, either'
            TimeField = 'string'; SeedPlace = 'integer'; OwnTimePlace = 'integer'; Releases = 'string-list'
            Grade = $KnowledgeGradeWords; RestsOn = 'string'
        }
    }
    JoinRules = @{
        Form   = 'rows'
        Fields = @{
            Name = 'string'; Action = 'string'
            LeftKind = 'string'; LeftField = 'string'; LeftTime = 'string'
            RightKind = 'string'; RightField = 'string'; RightTime = 'string'
            Basis = 'one of: identifier, time, shared values'; Identifier = 'string'
            Compare = 'one of: equal, none, number, account name, program path'
            Order = 'one of: left first, right first, any'; Choice = 'one of: nearest, every, last by record number'
            BeforeLeftField = 'string'; NotAcross = 'string'
            WindowSeconds = 'integer'; SameBoot = 'boolean'; SameAccount = 'string-list'
            SoleCandidate = 'boolean'; LeftLogReachesBack = 'boolean'; BothWays = 'boolean'; Candidate = 'boolean'
            ShownOn = 'string-list'; Grade = $KnowledgeGradeWords; RestsOn = 'string'
        }
    }
    WrittenAt = @{
        Form   = 'rows'
        Fields = @{
            Action = 'string'; RecordKind = 'string'; LaterAction = 'string'; WindowSeconds = 'integer'
            Grade = $KnowledgeGradeWords; RestsOn = 'string'
        }
    }
    ActionPeriods = @{
        Form   = 'rows'
        Fields = @{ Action = 'string'; EndKinds = 'string-list'; EndLabel = 'string' }
    }
    RecordParts = @{
        Form   = 'rows'
        Fields = @{
            RecordKind = 'string'; WholeBy = 'string'; Number = 'string'; Total = 'string'; Joined = 'string'
            Grade = $KnowledgeGradeWords; RestsOn = 'string'
        }
    }

    # Stage 2: 2-joins/rows
    ActionKinds = @{
        Form   = 'rows'
        Fields = @{
            Name = 'string'; Label = 'string'; Place = 'integer'; Grade = $KnowledgeGradeWords; RestsOn = 'string'
        }
    }
    BroaderActions = @{
        Form   = 'rows'
        Fields = @{
            Narrower = 'string'; Broader = 'string'; Grade = $KnowledgeGradeWords; RestsOn = 'string'
        }
    }

    # Stage 2: 2-cross-references
    CrossReferences = @{
        Form   = 'rows'
        Fields = @{
            Name = 'string'
            LeftKind = 'string'; LeftField = 'string'; LeftTime = 'string'
            RightKind = 'string'; RightField = 'string'; RightTime = 'string'
            Basis = 'one of: identifier, time, shared values'; Identifier = 'string'
            Compare = 'one of: equal, none, number, account name'
            Order = 'one of: left first, right first, any'; Choice = 'one of: nearest, every'
            BeforeLeftField = 'string'; NotAcross = 'string'
            WindowSeconds = 'integer'; SameBoot = 'boolean'
            Via = 'string'; Brings = 'string-list'; Grade = $KnowledgeGradeWords; RestsOn = 'string'
        }
    }

    # Stage 2: 2-taken-in
    TakenInRules = @{
        Form   = 'rows'
        Fields = @{
            Name = 'string'; Action = 'string'; RightAction = 'string'
            LeftKind = 'string'; LeftField = 'string'; LeftTime = 'string'
            RightKind = 'string'; RightField = 'string'; RightTime = 'string'
            Basis = 'one of: identifier, time, shared values'; Identifier = 'string'
            Compare = 'string'   # its words are checked by Test-TableReference: one holds a comma
            Order = 'one of: left first, right first, any'; Choice = 'one of: nearest, every'
            WindowSeconds = 'integer'; SameBoot = 'boolean'; Between = 'string-list'
            AlsoEqual = 'string-list'; NotDiffering = 'string-list'; OtherHostIn = 'string'
            WindowsPrograms = 'string-list'; ProgramField = 'string'
            Roles = 'string-list'; Releases = 'string-list'
            First = 'one of: , by time, by record number'; FirstOf = 'string-list'
            Via = 'string'; Brings = 'string-list'; Onward = 'boolean'; Grade = $KnowledgeGradeWords; RestsOn = 'string'
        }
    }

    # Stage 2: 2-host
    FieldRoles = @{
        Form   = 'rows'
        Fields = @{
            RecordKind = 'string'; Field = 'string'; Party = 'one of: host, account'
            Form = 'one of: name, qualified name, domain, SID, logon ID, address, port, address and port'
            Side = 'one of: source, destination, acting, acted-on, runs-as, linked'; OtherHostIn = 'string'
            Grade = $KnowledgeGradeWords; RestsOn = 'string'
        }
    }
    SpecialValues = @{
        Form   = 'rows'
        Fields = @{
            RecordKind = 'string'; Field = 'string'; Value = 'string'
            Means = 'one of: no value, examined host'; Grade = $KnowledgeGradeWords; RestsOn = 'string'
        }
    }

    # Stage 2: 2-logon-sessions/sessions

    # Stage 2: 2-logon-sessions/accounts
    AttributionFields = @{
        Form   = 'rows'
        Fields = @{
            Action = 'string'; RecordKind = 'string'; Field = 'string'; RequesterField = 'string'; SidBegins = 'string-list'; DecidedBy = 'string'
        }
    }
    NotDeterminedActions = @{
        Form   = 'rows'
        Fields = @{ Action = 'string'; Note = 'string'; DecidedBy = 'string' }
    }
    GivenAccounts = @{ Form = 'rows'; Fields = @{ Field = 'string'; Form = 'one of: qualified name, SID'; RecordKinds = 'string-list'; DecidedBy = 'string' } }
    ServiceAccountFields = @{ Form = 'strings' }
    DefenderSettings = @{
        Form   = 'rows'
        Fields = @{ Test = 'one of: equals, below'; Name = 'string'; Grade = $KnowledgeGradeWords; RestsOn = 'string' }
    }

    # Stage 2: 2-active-windows/windows
    WindowEdges = @{
        Form   = 'rows'
        Fields = @{
            Action = 'string'; Edge = 'one of: opens, closes, bounds'
            Because = 'one of: unlock, lock, resume, sleep, hibernation, reconnect, disconnect, switch back, switch away, shutdown, crash, boot'
            Reaches = 'one of: logon session, host'; LogonIdKind = 'string'; LogonIdField = 'string'
            Grade = $KnowledgeGradeWords; RestsOn = 'string'
        }
    }
    WindowsOwnSids = @{
        Form   = 'rows'
        Fields = @{ Test = 'one of: equals, begins with'; Sid = 'string'; Name = 'string'; Caveat = 'string'; Grade = $KnowledgeGradeWords; RestsOn = 'string' }
    }

    LaterKnowledge = @{ Form = 'rows'; Fields = @{ Commit = 'string'; Of = 'string' } }

    # Stage 2: 2-correlator
    GroupConditions = @{
        Form   = 'rows'
        Fields = @{
            Name = 'string'; Action = 'string'; RecordKind = 'string'; KeyFields = 'string-list'
            AtLeast = 'integer'; WithinSeconds = 'integer'; Criticality = 'string'; Techniques = 'string-list'
        }
    }

    # Stage 2: 2-active-windows/attribution

    # Stage 3: 3-refused-logons
    AttemptRuns = @{
        Form   = 'rows'
        Fields = @{
            Action = 'string'; RecordKind = 'string'; AccountField = 'string'; SameFields = 'string-list'; EndedBy = 'string'; Anonymous = 'string'
        }
    }
    AttemptLabels = @{ Form = 'rows'; Fields = @{ Action = 'string'; Label = 'string' } }
    OpenValueLabels = @{
        Form   = 'rows'
        Fields = @{ Label = 'string'; Field = 'string'; RecordKind = 'string'; WhereField = 'string'; WhereValue = 'string'; NotBeside = 'string-list' }
    }

    # Stage 2: 5-csv
    TimelineColumns = @{ Form = 'strings' }

    # Stage 2: 2-row-values/order

    # Stage 2: 2-descriptors
    DescriptorPieces = @{
        Form   = 'rows'
        Fields = @{
            Action = 'string'; Piece = 'integer'; InsteadOfLabel = 'boolean'; Text = 'string'
            FieldPlace = 'integer'; RecordKind = 'string'; Field = 'string'; NoValue = 'string-list'
            Grade = $KnowledgeGradeWords; RestsOn = 'string'
        }
    }
    OwnDescriptorPieces = @{
        Form   = 'rows'
        Fields = @{
            Action = 'string'; Piece = 'integer'; InsteadOfLabel = 'boolean'; Text = 'string'
            FieldPlace = 'integer'; RecordKind = 'string'; Field = 'string'; NoValue = 'string-list'
            Grade = $KnowledgeGradeWords; RestsOn = 'string'
        }
    }
    EitherActionRecords = @{
        Form   = 'rows'
        Fields = @{ RecordKind = 'string'; Actions = 'string-list'; Otherwise = 'string'; Grade = $KnowledgeGradeWords; RestsOn = 'string' }
    }
    OwnDetailOrder = @{
        Form   = 'rows'
        Fields = @{ Action = 'string'; RecordKind = 'string'; Fields = 'string-list'; Grade = $KnowledgeGradeWords; RestsOn = 'string' }
    }
    DataParts = @{
        Form   = 'rows'
        Fields = @{ RecordKind = 'string'; Names = 'string-list'; After = 'string'; Patterns = 'string-list'; Grade = $KnowledgeGradeWords; RestsOn = 'string' }
    }
    ClockFields = @{
        Form   = 'rows'
        Fields = @{ RecordKind = 'string'; Before = 'string'; After = 'string'; Grade = $KnowledgeGradeWords; RestsOn = 'string' }
    }
    ValueMeanings = @{
        Form   = 'rows'
        Fields = @{ RecordKind = 'string'; Field = 'string'; Value = 'string'; Meaning = 'string'; Grade = $KnowledgeGradeWords; RestsOn = 'string' }
    }
    MessageReferences = @{
        Form   = 'rows'
        Fields = @{ RecordKind = 'string'; Field = 'string'; Grade = $KnowledgeGradeWords; RestsOn = 'string' }
    }
    MessageTexts = @{
        Form   = 'rows'
        Fields = @{ Number = 'integer'; Text = 'string'; Grade = $KnowledgeGradeWords }
    }
    FieldLabels = @{
        Form   = 'rows'
        Fields = @{ Label = 'string'; Field = 'string'; RecordKinds = 'string-list' }
    }
    DetailFields = @{
        Form   = 'rows'
        Fields = @{
            Action = 'string'; RecordKind = 'string'; Field = 'string'; Rank = 'integer'; Grade = $KnowledgeGradeWords; RestsOn = 'string'
        }
    }
    OwnDetailFields = @{
        Form   = 'rows'
        Fields = @{
            Action = 'string'; RecordKind = 'string'; Field = 'string'; Rank = 'integer'; Grade = $KnowledgeGradeWords; RestsOn = 'string'
        }
    }

    # Stage 3's tables, an anchor a piece. The fields' meaning is above each
    # table (KNOWLEDGE: indicators, the knowledge file, CONFIG).
    # Stage 3: 3-evaluator/forms
    CriticalityLevels = @{ Form = 'strings' }
    HostRoleWords = @{ Form = 'strings' }
    HeaderFields = @{
        Form   = 'rows'
        Fields = @{ RecordKind = 'string'; Value = 'one of: Level, Keywords, Computer'; Grade = $KnowledgeGradeWords; RestsOn = 'string' }
    }

    # Stage 3: 3-evaluator/tests
    SharedFieldNames = @{
        Form   = 'rows'
        Fields = @{ RecordKind = 'string'; Shared = 'string'; Field = 'string' }
    }
    HexadecimalFields = @{
        Form   = 'rows'
        Fields = @{ RecordKind = 'string'; Field = 'string'; Grade = $KnowledgeGradeWords; RestsOn = 'string' }
    }
    EmptyMeansNotRecorded = @{
        Form   = 'rows'
        Fields = @{ RecordKind = 'string'; Field = 'string'; Grade = $KnowledgeGradeWords; RestsOn = 'string' }
    }

    # Stage 3: 3-evaluator/index (no table)

    # Stage 3: 3-indicators/match
    RulesFile = @{
        Form   = 'hashtable'
        Fields = @{ Name = 'string'; Format = 'integer' }
    }
    RulesFileTables = @{ Form = 'strings' }
    Indicators = @{
        Form   = 'rows'
        Fields = @{
            Indicator = 'string'; Title = 'string'; Behaviour = 'string'; Criticality = 'string'
            Of = 'one of: record, action'; AlsoOn = 'string-list'
            LeftOut = 'one of: fails, unknown'; Rule = 'string'; Grade = $KnowledgeGradeWords; RestsOn = 'string'
        }
    }
    IndicatorTests = @{
        Form   = 'clause rows'
        Fields = @{ Indicator = 'string'; Kinds = 'string-list'; Clauses = 'clauses' }
    }
    ProgramNames = @{
        Form   = 'rows'
        Fields = @{ Indicator = 'string'; Programs = 'string-list' }
    }
    ProgramFields = @{
        Form   = 'clause rows'
        Fields = @{
            RecordKind = 'string'; Field = 'string'; Holds = 'one of: path, name, text, path and host'; Shows = 'one of: match, unknown'; Where = 'clauses'
            Grade = $KnowledgeGradeWords; RestsOn = 'string'
        }
    }
    KnownNormalCases = @{
        Form   = 'clause rows'
        Fields = @{
            Indicator = 'string'; Form = 'string'; Clears = 'boolean'; Kinds = 'string-list'; Clauses = 'clauses'; Caveat = 'string'
            Grade = $KnowledgeGradeWords; RestsOn = 'string'
        }
    }
    DetectionRules = @{
        Form   = 'rows'
        Fields = @{ Rule = 'string'; Set = 'string'; Folder = 'string'; Author = 'string' }
    }
    RuleSets = @{
        Form   = 'rows'
        Fields = @{ Set = 'string'; Words = 'string'; Link = 'string'; Licence = 'string' }
    }
    FieldWords = @{
        Form   = 'rows'
        Fields = @{ Field = 'string'; Words = 'string' }
    }
    IndicatorsLeftOut = @{
        Form   = 'rows'
        Fields = @{ Indicator = 'string'; Why = 'string' }
    }

    # Stage 3: 3-indicators/case-and-order (no table)

    # Stage 3: 3-techniques
    TechniqueTies = @{
        Form   = 'clause rows'
        Fields = @{
            Of = 'one of: record, indicator'; Subject = 'string'; Technique = 'string'; Strength = 'string'; Serves = 'string-list'
            Roles = 'string-list'; FromOtherHost = 'boolean'; Kinds = 'string-list'; Clauses = 'clauses'; Grade = $KnowledgeGradeWords; RestsOn = 'string'
        }
    }
    Techniques = @{
        Form   = 'rows'
        Fields = @{ Technique = 'string'; Name = 'string'; Tactics = 'string-list' }
    }
    Tactics = @{
        Form   = 'rows'
        Fields = @{ Tactic = 'string'; Name = 'string'; Place = 'integer' }
    }
    TieStrengths = @{
        Form   = 'rows'
        Fields = @{ Strength = 'string'; Rank = 'integer' }
    }

    # Stage 3: 3-criticality
    ActionLevels = @{
        Form   = 'rows'
        Fields = @{ Action = 'string'; Roles = 'string-list'; Criticality = 'string'; Grade = $KnowledgeGradeWords; RestsOn = 'string' }
    }

    # Stage 3: 3-host-role
    HostRoleTests = @{
        Form   = 'rows'
        Fields = @{
            Statement = 'string'; Roles = 'string-list'; HiveType = 'one of: System, Security'; KeyPath = 'string'; ValueName = 'string'
            Test = 'one of: equals, present, not-empty, empty'; Value = 'string'; Releases = 'string-list'
            Grade = $KnowledgeGradeWords; RestsOn = 'string'
        }
    }

    # Stage 3: 3-noise
    NoiseRules = @{
        Form   = 'clause rows'
        Fields = @{
            Name = 'string'; Kinds = 'string-list'; Roles = 'string-list'; Releases = 'string-list'; Actions = 'string-list'; Clauses = 'clauses'
            Words = 'string'; Caveat = 'string'; Grade = $KnowledgeGradeWords; RestsOn = 'string'
        }
    }
    NoiseContext = @{
        Form   = 'clause rows'
        Fields = @{
            Rule = 'string'; Needs = 'one of: a record beside, the usual value, a dropped logon, the service''s own file, its place in the Windows folder, a task of a clean install'; Field = 'string'
            RecordKind = 'string'; RecordField = 'string'
            Clauses = 'clauses'; SecondsBefore = 'integer'; SecondsAfter = 'integer'; Grade = $KnowledgeGradeWords; RestsOn = 'string'
        }
    }
    ServiceFiles = @{
        Form   = 'rows'
        Fields = @{
            Service = 'string'; ImagePath = 'string'; ParametersDll = 'string'; KeyDll = 'string'; Releases = 'string-list'
            Grade = $KnowledgeGradeWords; RestsOn = 'string'
        }
    }
    CleanInstallTasks = @{
        Form   = 'rows'
        Fields = @{ ActionName = 'string'; TaskNames = 'string-list'; Releases = 'string-list'; Grade = $KnowledgeGradeWords; RestsOn = 'string' }
    }

    # Stage 3: 5-csv/one-walk
    NoiseColumns = @{ Form = 'strings' }

    # Stage 3: 5-jsonlines (no table)

    # Stage 3: 4-accounts
    AccountsColumns = @{ Form = 'strings' }
    ProgramsColumns = @{ Form = 'strings' }
    AccountsNoiseColumns = @{ Form = 'strings' }
    LogonTypes = @{
        Form   = 'rows'
        Fields = @{ LogonType = 'string'; Words = 'string'; Grade = $KnowledgeGradeWords; RestsOn = 'string' }
    }

    # The ODS form's (functions\Ods.ps1)
    OdsWorkbooks = @{
        Form   = 'rows'
        Fields = @{ Output = 'string'; Title = 'string' }
    }
    OdsSheets = @{
        Form   = 'rows'
        Fields = @{ Output = 'string'; Workbook = 'string'; Name = 'string'; Styled = 'boolean' }
    }
    OdsRowHeights = @{ Form = 'strings' }
    OdsColumnForms = @{
        Form   = 'rows'
        Fields = @{ Outputs = 'string-list'; Name = 'string'; Width = 'integer'; Kind = 'one of: text, time, count, details' }
    }
    OdsFills = @{
        Form   = 'rows'
        Fields = @{ Column = 'string'; Start = 'string'; Fill = 'string' }
    }

    # Stage 3: 5-overview
    OverviewColumns = @{ Form = 'strings' }
    GapConditionWords = @{ Form = 'strings' }
    GapConditionValues = @{
        Form   = 'rows'
        Fields = @{ Word = 'string'; RecordKind = 'string'; Field = 'string' }
    }
    CaveatMeanings = @{
        Form   = 'rows'
        Fields = @{ Holds = 'string'; Means = 'string' }
    }
    GapStatements = @{
        Form   = 'rows'
        Fields = @{ Items = 'string-list'; Met = 'string-list'; Statement = 'string' }
    }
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
            'reading the functions' = ''; 'reading the knowledge file' = ''; 'reading the rules file' = ''; 'checking the tables' = ''
            'reading the command line' = ''; 'checking the date window' = ''; 'checking the index limit' = ''; 'checking the tools arguments' = ''
            'compiling the helpers' = ''; 'checking where the input leads' = ''; 'choosing the output parent' = ''
            'creating the run folder' = ''; 'choosing how the run is shown' = ''; 'clearing QuickEdit' = ''; 'opening the run log' = ''; 'writing the run record' = ''; 'copying the case indicator file' = ''
            'recording the helpers' = ''; 'unwrapping the input' = 'bytes'; 'listing the input' = ''; 'choosing the files to read' = ''; 'finding the tools' = '' } }
    @{ Name = 'Intake check'; Tool = $null; Tells = $true; Steps = @{ 'checking the input' = 'bytes' } }
    @{ Name = 'Staging'; Tool = $null; Tells = $true; Steps = @{ 'staging the files' = 'files' } }
    @{ Name = 'Registry hives'; Tool = 'RECmd'; Tells = $true; Steps = @{ 'reading the hives' = 'files'; 'stating the host facts' = '' } }
    @{ Name = 'ShimCaches'; Tool = 'AppCompatCacheParser'; Tells = $false; Steps = @{ 'reading the ShimCaches' = 'files' } }
    @{ Name = 'Amcache hives'; Tool = 'AmcacheParser'; Tells = $false; Steps = @{ 'reading the Amcache hives' = 'files' } }
    @{ Name = 'Prefetch files'; Tool = 'PECmd'; Tells = $false; Steps = @{ 'reading the Prefetch files' = 'files' } }
    @{ Name = 'RecentFileCache files'; Tool = 'RecentFileCacheParser'; Tells = $false; Steps = @{ 'reading the RecentFileCache files' = 'files' } }
    @{ Name = 'SRUM databases'; Tool = 'SrumECmd'; Tells = $false; Steps = @{ 'reading the SRUM databases' = 'files' } }
    @{ Name = 'Event logs'; Tool = 'EvtxECmd'; Tells = $false; Steps = @{ 'reading the event logs' = 'files' } }
    @{ Name = 'Processing check'; Tool = $null; Tells = $true; Steps = @{ 'judging the processing' = 'files' } }
    @{ Name = 'Joining'; Tool = $null; Tells = $false; Steps = @{
            'giving the records their kinds' = 'records'; 'reading the host''s clock' = 'records'; 'joining the records' = 'records'
            'setting the uses beside the runs' = 'records'
            'making the rows' = 'rows'; 'taking in records' = 'rows'; 'finding the programs no row names' = ''; 'applying the date window' = 'rows' } }
    @{ Name = 'Attribution'; Tool = $null; Tells = $true; Steps = @{
            'taking values from other actions' = 'rows'; 'taking accounts from SRUM' = 'rows'; 'taking values of the programs'' files' = 'rows'
            'naming the hosts' = 'rows'; 'finding the logon sessions' = 'rows'; 'attributing to the accounts the records name' = 'rows'
            'counting the days with a logon' = ''; 'finding the active windows' = ''; 'folding the refused logons' = 'rows'; 'accounting for the records' = 'records' } }
    @{ Name = 'Indicators and noise'; Tool = $null; Tells = $true; Steps = @{
            'testing the indicators' = 'rows'; 'testing the case indicators on the programs' = ''; 'testing conditions over several actions' = ''; 'putting the matches in order' = 'rows'
            'giving the rows their techniques' = 'rows'; 'rating the rows' = 'rows'; 'dropping the noise' = 'rows'
            'attributing by active window' = 'rows'; 'finding the rows from before the clock was set back' = ''; 'counting the rows' = 'rows' } }
    @{ Name = 'Outputs'; Tool = $null; Tells = $false; Steps = @{
            'writing the timeline and the noise file' = 'rows'; 'writing the accounts output' = ''; 'writing the programs output' = ''; 'checking the value files' = 'files'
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
# SrumECmd's: inferred.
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
)

# Each tool process's own environment (ADR 0009), on top of noctuary's own:
# each variable set to its value, or removed where the value is $null.
# - Exceptionless__Enabled=false turns off the tools' error reporting client
#   (the knowledge base: EvtxECmd inferred from its code and run
#   with no network row, 2026.11.0 carried to 2026.12.0, extrapolated; RECmd
#   2026.11.0 inferred from its code; the name matched case-sensitively, the
#   value read by Boolean.TryParse; whether outputs differ with it is an
#   open question, and the .NET Framework 4.7.2 builds' behaviour with it is
#   not shown).
# - Exceptionless:Enabled is removed: the client reads that name first and
#   the one above only where no variable has that exact name, so one left in
#   noctuary's environment would mask ours (the knowledge base:
#   EvtxECmd 2026.11.0's code read with its Exceptionless
#   6.2.0's, inferred; for RECmd, which carries the same client version,
#   the order is not stated, and removing the name is a precaution).
# - DOTNET_SYSTEM_GLOBALIZATION_INVARIANT=1, .NET's invariant globalisation
#   mode: what the tools write does not depend on the analysis machine's
#   culture (the knowledge base, inferred from runs under en-US,
#   fi-FI and th-TH, EvtxECmd 2026.12.0 and RECmd 2026.11.0, .NET 10.0.16,
#   no --dt; RECmd's RegFileTime text keeps a form of its own there).
$ToolEnvironment = @{
    'Exceptionless__Enabled'                = 'false'
    'Exceptionless:Enabled'                 = $null
    'DOTNET_SYSTEM_GLOBALIZATION_INVARIANT' = '1'
}

# The tools' vendor, as the subject of their Authenticode signer's
# certificate names it (the knowledge base, run: the program file
# and library of one install each, RECmd 2026.11.0 and EvtxECmd 2026.11.0,
# EvtxECmd's carried to 2026.12.0, extrapolated; the chain and revocation
# were not recorded). A signature not Valid, or by another signer, is a
# warning (ADR 0009), never a stop.
$ToolVendorSignerSubject = 'CN=ZimTech LLC, O=ZimTech LLC, S=Indiana, C=US'

# A tool process is waited on in slices of this length, so that a time limit
# and a stop of the run are acted on while the tool blocks (issue class
# time-limit-unreachable); and its stop is confirmed for at most this long.
$ToolWaitSliceMilliseconds = 200
$ToolStopConfirmMilliseconds = 10000

$RunFolderPrefix = 'noctuary_'
$RunLogFileName = 'run.log'
# The width of the labels in the run log's and the console's "label : value"
# lines.
$FieldLabelWidth = 14

# Change 1-command-line: the command line's parameters, one row each in the
# order of the param() block ("Command line and removed behaviours"; ADR
# 0003, 0009, 0011). A rename changes the param() block, its row here and
# the help; the steps that read a value read $Run.Arguments['<Name>'].
#   Name       - the parameter's name, as the param() block declares it
#   Value      - 'text' (a [string], its form checked by the script) or
#                'switch'
#   Run        - 'keeps-prompted' (it only chooses how the output looks:
#                given alone, the run is still a prompted one) or
#                'unprompted' (given, the run is an unprompted one)
#   Format     - 'no-csv' (it writes no CSV), 'other-format' (it writes a
#                format besides CSV) or 'none'
#   CheckedBy  - the change whose step checks the value's form
$CommandLineParameters = @(
    @{ Name = 'InputPath'; Value = 'text'; Run = 'unprompted'; Format = 'none'; CheckedBy = '1-command-line' }
    @{ Name = 'OutputPath'; Value = 'text'; Run = 'unprompted'; Format = 'none'; CheckedBy = '1-command-line' }
    @{ Name = 'StartUtc'; Value = 'text'; Run = 'unprompted'; Format = 'none'; CheckedBy = '1-date-window' }
    @{ Name = 'EndUtc'; Value = 'text'; Run = 'unprompted'; Format = 'none'; CheckedBy = '1-date-window' }
    @{ Name = 'ToolsFolder'; Value = 'text'; Run = 'unprompted'; Format = 'none'; CheckedBy = '1-tools' }
    @{ Name = 'IndexLimit'; Value = 'text'; Run = 'unprompted'; Format = 'none'; CheckedBy = '1-intake-forms' }
    @{ Name = 'IndicatorPath'; Value = 'text'; Run = 'unprompted'; Format = 'none'; CheckedBy = '1-command-line' }
    @{ Name = 'Ods'; Value = 'switch'; Run = 'keeps-prompted'; Format = 'other-format'; CheckedBy = '1-command-line' }
    @{ Name = 'JsonLines'; Value = 'switch'; Run = 'keeps-prompted'; Format = 'other-format'; CheckedBy = '1-command-line' }
    @{ Name = 'NoCsv'; Value = 'switch'; Run = 'keeps-prompted'; Format = 'no-csv'; CheckedBy = '1-command-line' }
    @{ Name = 'LineMode'; Value = 'switch'; Run = 'keeps-prompted'; Format = 'none'; CheckedBy = '1-command-line' }
    @{ Name = 'WithoutTool'; Value = 'text'; Run = 'unprompted'; Format = 'none'; CheckedBy = '1-tools' }
    @{ Name = 'SkipIntakeCheck'; Value = 'switch'; Run = 'unprompted'; Format = 'none'; CheckedBy = '1-intake-verify' }
)
# The param() block's last parameter, which collects every argument
# noctuary does not take; not in $CommandLineParameters, since it is
# refused whenever it holds anything.
$UnknownArgumentParameterName = 'UnknownArgument'
# The start of every refusal's cause (GLOSSARY.md, "Refusal"; ADR 0003).
$RefusalPrefix = 'refused: '
# How many lines a refused case indicator file names before "and <n> more".
$CaseIndicatorProblemsShown = 5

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

# Change 1-intake-forms.
# -IndexLimit: the most files and folders the loose fallback indexes. The
# parameter takes a whole number of at least this, which is also the
# default, so it only raises the limit (ticket "Command line and removed
# behaviours", Q23).
$IndexLimitLeast = 100000
# The files that side by side mark the root of a Velociraptor collection,
# whatever artefact it is of: the collector writes the four itself, client_info.json
# at times with nothing in it (the knowledge base, inferred from
# the code of 0.77.3 to 0.77.6; every collection held or listed has them). No other
# name at the root is asked for: uploads.json, its index and uploads/ are not
# there in a collection that stored no file.
$VelociraptorRootMark = @('client_info.json', 'collection_context.json', 'requests.json', 'log.json')
# The run folder's list of what was found and not read, and its columns
# (ADR 0011, "Names").
$NotReadFileName = 'not-read.csv'
$NotReadColumns = @('Path in input', 'Source path', 'Artefact', 'Reason')
# A zip part's name: the zip's name, a dot and a three-digit number from
# 001 (GLOSSARY.md, "Split zip"). Reading a folder of zip parts as one
# split zip is, for Velociraptor's, noctuary's own rule, for a zip split by
# hand: its offline collector writes one zip a collection (the knowledge base,
# inferred, the code of 0.77.5). latro cuts a zip over 1 GiB so, as a
# rule (there, documented).
$ZipPartNamePattern = '^(?<zip>.+\.zip)\.(?<number>[0-9]{3})$'

# Change 1-intake-verify. The line of a Velociraptor offline collector's
# log that gives its zip's SHA-256 (the knowledge base: the
# line and its form, run, one collection by the offline collector 0.77.5
# with no password; that the hash is the zip's, inferred from that run and
# from the code of 0.77.4 and 0.77.5; with a password, the outer zip's, from
# the code alone). The collector writes the line once, as it closes the zip,
# and into no member of the zip; the code does not ensure that a line
# reaches the log.
#   $ContainerHashLinePattern - any line whose text starts as that line's
#       does, whole or not. A file's name holding the words does not match:
#       it stands later in its line.
#   $ContainerHashLineForm    - the line in the collector's form, the only
#       one a hash is taken from. Both are matched with regard to case.
$ContainerHashLinePattern = '^\[[^\]]*\] +[^ ]+ +Container hash'
$ContainerHashLineForm = '^\[INFO\] [0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}Z Container hash (?<sha256>[0-9a-f]{64})$'
# latro's collection and its log. The root, the stored names and the columns:
# the knowledge base. The log's lines: latro's own outputs of 2.3.0
# and 2.4.1, and, for several zip parts and a hash not calculated, its code at
# 2.5.0, no output of either being held.
#   $LatroManifestName      - its manifest, at the root beside a folder a drive
#   $DriveFolderPattern     - such a folder's name: the drive's letter
#   $LatroManifestColumns   - the manifest's columns that are read
#   $LatroLogFirstLineForm  - its log's first line, which tells the log
#   $LatroHostLineForm      - the line that names the machine it ran on
#   $LatroHashHeadings      - the line above its files' hashes
#   $LatroHashLineForm      - a file's line there, a hash or
#       $LatroHashNotCalculated, two spaces and the file's name
# Compared with regard to case, bar the manifest's and the folders' names.
$LatroManifestName = 'collection.csv'
$DriveFolderPattern = '^[A-Za-z]$'
$LatroManifestColumns = @('Artefact', 'Outcome', 'Source', 'Entry', 'Size', 'BytesCopied', 'Detail')
$LatroLogFirstLineForm = '^latro (?<version>[0-9]+(?:\.[0-9]+)+)$'
$LatroHostLineForm = '^Host +: (?<host>.*[^ ]) *$'
$LatroHashHeadings = @('SHA-256 of the zip:', 'SHA-256 of each volume:')
$LatroHashNotCalculated = 'not calculated'
$LatroHashLineForm = '^(?<sha256>[0-9a-f]{64}|not calculated)  (?<name>.+)$'
# The outcomes in latro's manifest that name no file: what was there is not
# known (there, inferred).
$LatroOutcomesOfMany = @('folder not listed', 'artefact failed', 'not collected')
# KAPE's target output (the knowledge base, documented unless said).
#   $KapeLogNamePattern   - its logs at the root, each named by the run's start,
#       in UTC: a copy log beside a drive folder marks the root (inferred). The
#       skip log is there only where a file was left out; its doubled
#       extension is KAPE's
#   $KapeShadowCopyFolderPattern - a folder of a shadow copy's files, named by
#       VSS and the copy's number (the exact name is not known)
#   $KapeCopyLogColumns, $KapeSkipLogColumns - the logs' columns that are read
#   $KapeDuplicateReason  - the skip log's reason for a file whose content was
#       stored already, under another path
#   $KapeStoredNames      - what it stores under another name than the host's:
#       Stored and OnHost, both below the drive. Of those KapeFiles' targets
#       name, the ones a row of $KindsNotRead looks for
$KapeLogNamePattern = '^(?<start>[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}_[0-9]{2}_[0-9]{2}_[0-9]{7})_(?<log>CopyLog\.csv|SkipLog\.csv\.csv|ConsoleLog\.txt)$'
$KapeShadowCopyFolderPattern = '^VSS.*[0-9]$'
$KapeCopyLogColumns = @('SourceFile', 'DestinationFile', 'FileSize', 'SourceFileSha1')
$KapeSkipLogColumns = @('SourceFile', 'SourceFileSha1', 'Reason')
$KapeDuplicateReason = 'Deduped'
$KapeStoredNames = @(
    @{ Stored = '$Extend\$J'; OnHost = '$Extend\$UsnJrnl:$J' }
    @{ Stored = '$Secure_$SDS'; OnHost = '$Secure:$SDS' }
)
# The method by which a zip's directory says that an entry is compressed with
# Deflate64 (PKWARE's APPNOTE.TXT 4.4.5), as KAPE's zip is. .NET Framework does
# not read it (seen on 5.1).
$ZipMethodDeflate64 = 9
# A zip is hashed in pieces of this many bytes (4 MiB): never held whole in
# memory, and a stop of the run is acted on between two pieces.
$HashPieceBytes = 4194304
# A file is copied in pieces of this many bytes (1 MiB), for the same reasons.
$CopyPieceBytes = 1048576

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
$FileRoles = @(
    @{ Role = 'event log'; Artefact = 'an event log'; Called = 'event log'; Main = $null; BesideBy = $null; NoMain = $null; ReadByFolder = $false }
    @{ Role = 'hive'; Artefact = 'a registry hive'; Called = 'hive'; Main = $null; BesideBy = $null; NoMain = $null; ReadByFolder = $false }
    @{ Role = 'hive log'; Artefact = 'a registry hive''s transaction log'; Called = 'log'; Main = 'hive'; BesideBy = 'name'
        NoMain = 'no hive of its name beside it'; ReadByFolder = $false }
    @{ Role = 'Prefetch file'; Artefact = 'a Prefetch file'; Called = 'Prefetch file'; Main = $null; BesideBy = $null; NoMain = $null; ReadByFolder = $true }
    @{ Role = 'RecentFileCache file'; Artefact = 'a RecentFileCache file'; Called = 'RecentFileCache file'; Main = $null; BesideBy = $null; NoMain = $null; ReadByFolder = $false }
    @{ Role = 'SRUM database'; Artefact = 'a SRUM database'; Called = 'database'; Main = $null; BesideBy = $null; NoMain = $null; ReadByFolder = $false }
    @{ Role = 'SRUM side file'; Artefact = 'a file beside a SRUM database'; Called = 'side file'; Main = 'SRUM database'; BesideBy = 'folder'
        NoMain = 'no SRUDB.dat in its folder'; ReadByFolder = $false }
    @{ Role = 'Amcache hive'; Artefact = 'an Amcache hive'; Called = 'hive'; Main = $null; BesideBy = $null; NoMain = $null; ReadByFolder = $false }
    @{ Role = 'Amcache hive log'; Artefact = 'an Amcache hive''s transaction log'; Called = 'log'; Main = 'Amcache hive'; BesideBy = 'name'
        NoMain = 'no hive of its name beside it'; ReadByFolder = $false }
    @{ Role = 'Amcache database'; Artefact = 'an Amcache database'; Called = 'database'; Main = 'Amcache hive'; BesideBy = 'folder'
        NoMain = 'no Amcache.hve in its folder'; ReadByFolder = $false }
)
# The files a run reads: the event logs, the hives with their transaction
# logs, the Amcache hives with theirs and their databases, the SRUM databases
# with their logs, the Prefetch files and the other tools' files. One row a
# role and place; the first that matches a file is its rule. Of a
# collection's event logs, only those an event read can be written to, by
# $EventLogs (Test-EventLogToRead):
#   Role        - what the file is, as $FileRoles names it
#   Tools       - the tools that read it, as $ToolTable names them; @() for a
#                 side file, which its main file's tools read
#   HostFolder  - in a collection, the folder the file's host path must be
#                 in, below its drive letter, letter case aside, * standing
#                 for any one folder's name; a loose file is chosen by its
#                 name alone
#   NamePattern - the file's name, a regular expression, letter case aside
#   BelowWindowsOld - whether it is also taken from that folder below
#                 Windows.old, a previous installation's
# The places (the knowledge base): the event logs', what the
# collector's rules take, inferred from them; the hives', run, ten
# collections of 0.77.3. EvtxECmd takes *.evtx only (inferred, its code);
# RECmd a hive's name with .LOG, .LOG1 or .LOG2 (inferred, its code).
# SECURITY is read for the host facts alone, which a previous installation
# gives none of. PECmd's -d takes *.pf (the knowledge base,
# inferred, its code). RecentFileCache.bcf's place, below Windows.old too:
# the knowledge base, inferred. SRUM's (there, inferred):
# SrumECmd takes from the database's folder each SRU*.log, .chk and .jrs;
# SRUDB.jfm it does not open, and it is kept beside the database it belongs
# to. Amcache.hve and its databases (there, run and inferred): AmcacheParser
# reads every .db file beside the hive once one is an Inventory*.db, each
# with its -wal and -journal (inferred, its code). A user's two hives (the
# knowledge base): of every folder of Users, Default's too. The
# hives of Windows' own accounts (DEFAULT, and those of systemprofile,
# LocalService and NetworkService) are not read: whether one can hold a launch
# is not known.
$FilesToReadRules = @(
    @{ Role = 'event log'; Tools = @('EvtxECmd'); HostFolder = 'Windows\System32\winevt\Logs'; NamePattern = '\.evtx$'; BelowWindowsOld = $true }
    @{ Role = 'hive'; Tools = @('RECmd', 'AppCompatCacheParser'); HostFolder = 'Windows\System32\config'; NamePattern = '^SYSTEM$'; BelowWindowsOld = $true }
    @{ Role = 'hive'; Tools = @('RECmd'); HostFolder = 'Windows\System32\config'; NamePattern = '^SOFTWARE$'; BelowWindowsOld = $true }
    @{ Role = 'hive log'; Tools = @(); HostFolder = 'Windows\System32\config'; NamePattern = '^(SYSTEM|SOFTWARE)\.LOG[12]?$'; BelowWindowsOld = $true }
    @{ Role = 'hive'; Tools = @('RECmd'); HostFolder = 'Windows\System32\config'; NamePattern = '^SECURITY$'; BelowWindowsOld = $false }
    @{ Role = 'hive log'; Tools = @(); HostFolder = 'Windows\System32\config'; NamePattern = '^SECURITY\.LOG[12]?$'; BelowWindowsOld = $false }
    @{ Role = 'Prefetch file'; Tools = @('PECmd'); HostFolder = 'Windows\Prefetch'; NamePattern = '^.+\.pf$'; BelowWindowsOld = $true }
    @{ Role = 'RecentFileCache file'; Tools = @('RecentFileCacheParser'); HostFolder = 'Windows\AppCompat\Programs'; NamePattern = '^RecentFileCache\.bcf$'; BelowWindowsOld = $true }
    @{ Role = 'SRUM database'; Tools = @('SrumECmd'); HostFolder = 'Windows\System32\SRU'; NamePattern = '^SRUDB\.dat$'; BelowWindowsOld = $true }
    @{ Role = 'SRUM side file'; Tools = @(); HostFolder = 'Windows\System32\SRU'; NamePattern = '^(SRU.*\.(log|chk|jrs)|SRUDB\.jfm)$'; BelowWindowsOld = $true }
    @{ Role = 'Amcache hive'; Tools = @('AmcacheParser'); HostFolder = 'Windows\AppCompat\Programs'; NamePattern = '^Amcache\.hve$'; BelowWindowsOld = $true }
    @{ Role = 'Amcache hive log'; Tools = @(); HostFolder = 'Windows\AppCompat\Programs'; NamePattern = '^Amcache\.hve\.LOG[12]?$'; BelowWindowsOld = $true }
    @{ Role = 'Amcache database'; Tools = @(); HostFolder = 'Windows\AppCompat\Programs'; NamePattern = '^.+\.db(-wal|-journal)?$'; BelowWindowsOld = $true }
    @{ Role = 'hive'; Tools = @('RECmd'); HostFolder = 'Users\*'; NamePattern = '^NTUSER\.DAT$'; BelowWindowsOld = $true }
    @{ Role = 'hive log'; Tools = @(); HostFolder = 'Users\*'; NamePattern = '^NTUSER\.DAT\.LOG[12]?$'; BelowWindowsOld = $true }
    @{ Role = 'hive'; Tools = @('RECmd'); HostFolder = 'Users\*\AppData\Local\Microsoft\Windows'; NamePattern = '^UsrClass\.dat$'; BelowWindowsOld = $true }
    @{ Role = 'hive log'; Tools = @(); HostFolder = 'Users\*\AppData\Local\Microsoft\Windows'; NamePattern = '^UsrClass\.dat\.LOG[12]?$'; BelowWindowsOld = $true }
)
# What the input holds that a Zimmerman tool reads and this release does not
# run: the overview gives each kind found a line. A release that reads one
# takes its row out. Of other files not read (an event log with no event read,
# a hive not read, what none of these tools reads) there is only a count. The
# first row that matches a file is its kind: a deleted shortcut's $I file is
# the Recycle Bin's.
#   Kind        - its words in the overview
#   Tool        - the tool that reads it
#   NamePattern - the file's name as stored, a regular expression, letter case
#                 aside; a loose file is of the kind by it alone
#   HostPattern - in a collection, the file's host path below its drive, and
#                 below Windows.old; '' where its name is enough
#   InHivesRead - whether it lies in hives read for other keys: the line then
#                 counts those hives, since whether one holds any is not known
# Which tool reads which files, and their places: the knowledge base,
# run, but documented for SQLECmd.
$KindsNotRead = @(
    @{ Kind = 'Recycle Bin $I files'; Tool = 'RBCmd'; NamePattern = '^\$I(?!30$)'; HostPattern = '^\$Recycle\.Bin\\([^\\]+\\)?[^\\]+$'; InHivesRead = $false }
    @{ Kind = 'shortcut files (.lnk)'; Tool = 'LECmd'; NamePattern = '\.lnk$'; HostPattern = ''; InHivesRead = $false }
    @{ Kind = 'Jump Lists'; Tool = 'JLECmd'; NamePattern = '\.(automatic|custom)Destinations-ms$'; HostPattern = ''; InHivesRead = $false }
    @{ Kind = 'ShellBags, in user hives'; Tool = 'SBECmd'; NamePattern = '^(NTUSER|UsrClass)\.DAT$'; HostPattern = ''; InHivesRead = $true }
    @{ Kind = 'NTFS files ($MFT, $J, $LogFile, $Boot, $Secure:$SDS)'; Tool = 'MFTECmd'; NamePattern = '(^\$(MFT|LogFile|Boot)|\$J|\$SDS)$'
        HostPattern = '^(\$MFT|\$LogFile|\$Boot|\$Extend\\\$UsnJrnl:\$J|\$Secure:\$SDS)$'; InHivesRead = $false }
    @{ Kind = 'browser history databases'; Tool = 'SQLECmd'; NamePattern = '^(History|places\.sqlite)$'
        HostPattern = '\\(User Data[^\\]*\\[^\\]+|Opera Software\\Opera Stable(\\[^\\]+)?)\\History$|\\Mozilla\\Firefox\\Profiles\\[^\\]+\\places\.sqlite$'; InHivesRead = $false }
    @{ Kind = 'Windows Timeline databases'; Tool = 'WxTCmd'; NamePattern = '^ActivitiesCache\.db$'; HostPattern = '\\AppData\\Local\\ConnectedDevicesPlatform\\'; InHivesRead = $false }
    @{ Kind = 'User Access Logging databases'; Tool = 'SumECmd'; NamePattern = '^(Current|SystemIdentity|\{[0-9a-f-]{36}\})\.mdb$'; HostPattern = '^Windows\\System32\\LogFiles\\Sum\\'; InHivesRead = $false }
)
# Less free space than this on the working folder's or the run folder's
# volume is a warning. Provisional (5 GiB): the test runs set it.
$FreeSpaceLeastBytes = 5368709120
# How many problems with the collector's own records run.log names before
# "and <n> more".
$CollectorRecordProblemsShown = 5

# Change 1-prompts.
# The choices of a prompted run's two later questions, numbered from 1 in
# this order. A blank answer is 'stop' in both.
#   Answer - what the choice means to the code that asked
#   Text   - the choice as the console shows it
$MissingToolChoices = @(
    @{ Answer = 'folder'; Text = 'Give a folder to look in' }
    @{ Answer = 'stop'; Text = 'Stop the run' }
    @{ Answer = 'continue'; Text = 'Go on without: their files are not read, processing is WARN' }
)
$FreeSpaceChoices = @(
    @{ Answer = 'continue'; Text = 'Go on; a volume that fills up stops the run' }
    @{ Answer = 'stop'; Text = 'Stop the run' }
)
# Two bits of a Windows console's input mode: ENABLE_QUICK_EDIT_MODE, and
# ENABLE_EXTENDED_FLAGS, without which the mode does not tell QuickEdit's
# state.
$ConsoleModeQuickEdit = 0x40
$ConsoleModeExtendedFlags = 0x80
# Change d-detect: the flag of a console's output mode that has it act on VT
# sequences (ENABLE_VIRTUAL_TERMINAL_PROCESSING), and how long the answer to a
# VT query is waited for: 30 to 47 ms where one came (workshop display-1).
$ConsoleModeVirtualTerminal = 0x4
$CursorPositionLimitMilliseconds = 1000
# Change d-frame: the file of functions the display's module is made from.
$DisplayFile = 'Display.ps1'
# The smallest window it is drawn in, and reads an answer in.
$DisplayLeastWidth = 80
$DisplayLeastHeight = 24
# The least width it is drawn in two panes in: Windows Terminal's own default.
$DisplayPanesWidth = 120
# How many of the host's IP addresses, and of its MAC addresses, it shows.
$DisplayAddresses = 3
# How long a run whose .NET call a Ctrl+C ended waits for PowerShell's own stop.
$StopWaitSeconds = 5
$ClosingLine = 'The run is over. Close this window or press Ctrl+C to finish.'

# Change 1-tool-output.
# The keys of each JSON line the tools write, as tested (ADR 0009, "The
# output's form"; ADR 0010): a line with another key, without one that is
# always there, or with a value of another type is not read, and fails its
# file. One row a key:
#   Tool   - the tool's name, as $ToolTable gives it
#   Key    - the key, letter case included
#   Type   - 'text', 'text-or-null', 'number' (whole), 'true-or-false' or
#            'list-of-text' (an array of texts, an empty one too)
#   Always - whether every line holds it
# EvtxECmd's plain JSON, with --rr (the knowledge base: read
# from the code of 2026.11.0, inferred): a key whose value is null is left
# out, none is written as null. 2026.12.0 takes a later version of the
# library that writes the JSON, not read; over one collection's 146 logs,
# with 2026.11.0's maps, both wrote the same 55,851 lines but for 4
# (inferred, a run of each; no damaged log compared). RECmd's
# batch JSON (run, 2026.11.0): the same 15 keys in every line, a null written
# as null; whether a line can hold another or lack one is an open question.
# PECmd's JSON (the knowledge base, 2026.11.0): 16 keys in every
# line, the others left out where they have no value; Directories and
# FilesLoaded are where it could not read all of a file.
# RecentFileCacheParser's JSON (the knowledge base, 2026.11.0,
# inferred): one object a file, all ten keys in each, a damaged file's too.
$ToolOutputKeys = @(
    @{ Tool = 'EvtxECmd'; Key = 'RecordNumber'; Type = 'number'; Always = $true }
    @{ Tool = 'EvtxECmd'; Key = 'EventRecordId'; Type = 'text'; Always = $false }
    @{ Tool = 'EvtxECmd'; Key = 'TimeCreated'; Type = 'text'; Always = $false }
    @{ Tool = 'EvtxECmd'; Key = 'EventId'; Type = 'number'; Always = $true }
    @{ Tool = 'EvtxECmd'; Key = 'Level'; Type = 'text'; Always = $false }
    @{ Tool = 'EvtxECmd'; Key = 'Provider'; Type = 'text'; Always = $false }
    @{ Tool = 'EvtxECmd'; Key = 'Channel'; Type = 'text'; Always = $false }
    @{ Tool = 'EvtxECmd'; Key = 'ProcessId'; Type = 'number'; Always = $true }
    @{ Tool = 'EvtxECmd'; Key = 'ThreadId'; Type = 'number'; Always = $true }
    @{ Tool = 'EvtxECmd'; Key = 'Computer'; Type = 'text'; Always = $false }
    @{ Tool = 'EvtxECmd'; Key = 'ChunkNumber'; Type = 'number'; Always = $true }
    @{ Tool = 'EvtxECmd'; Key = 'UserId'; Type = 'text'; Always = $false }
    @{ Tool = 'EvtxECmd'; Key = 'MapDescription'; Type = 'text'; Always = $false }
    @{ Tool = 'EvtxECmd'; Key = 'UserName'; Type = 'text'; Always = $false }
    @{ Tool = 'EvtxECmd'; Key = 'RemoteHost'; Type = 'text'; Always = $false }
    @{ Tool = 'EvtxECmd'; Key = 'PayloadData1'; Type = 'text'; Always = $false }
    @{ Tool = 'EvtxECmd'; Key = 'PayloadData2'; Type = 'text'; Always = $false }
    @{ Tool = 'EvtxECmd'; Key = 'PayloadData3'; Type = 'text'; Always = $false }
    @{ Tool = 'EvtxECmd'; Key = 'PayloadData4'; Type = 'text'; Always = $false }
    @{ Tool = 'EvtxECmd'; Key = 'PayloadData5'; Type = 'text'; Always = $false }
    @{ Tool = 'EvtxECmd'; Key = 'PayloadData6'; Type = 'text'; Always = $false }
    @{ Tool = 'EvtxECmd'; Key = 'ExecutableInfo'; Type = 'text'; Always = $false }
    @{ Tool = 'EvtxECmd'; Key = 'HiddenRecord'; Type = 'true-or-false'; Always = $true }
    @{ Tool = 'EvtxECmd'; Key = 'SourceFile'; Type = 'text'; Always = $true }
    @{ Tool = 'EvtxECmd'; Key = 'Keywords'; Type = 'text'; Always = $false }
    @{ Tool = 'EvtxECmd'; Key = 'ExtraDataOffset'; Type = 'number'; Always = $true }
    @{ Tool = 'EvtxECmd'; Key = 'Payload'; Type = 'text'; Always = $true }
    @{ Tool = 'EvtxECmd'; Key = 'RenderingInfo'; Type = 'text'; Always = $false }
    @{ Tool = 'EvtxECmd'; Key = 'Recovered'; Type = 'text'; Always = $false }
    @{ Tool = 'RECmd'; Key = 'HivePath'; Type = 'text'; Always = $true }
    @{ Tool = 'RECmd'; Key = 'HiveType'; Type = 'text'; Always = $true }
    @{ Tool = 'RECmd'; Key = 'Description'; Type = 'text-or-null'; Always = $true }
    @{ Tool = 'RECmd'; Key = 'Category'; Type = 'text-or-null'; Always = $true }
    @{ Tool = 'RECmd'; Key = 'KeyPath'; Type = 'text'; Always = $true }
    @{ Tool = 'RECmd'; Key = 'ValueName'; Type = 'text-or-null'; Always = $true }
    @{ Tool = 'RECmd'; Key = 'ValueType'; Type = 'text-or-null'; Always = $true }
    @{ Tool = 'RECmd'; Key = 'ValueData'; Type = 'text-or-null'; Always = $true }
    @{ Tool = 'RECmd'; Key = 'ValueData2'; Type = 'text-or-null'; Always = $true }
    @{ Tool = 'RECmd'; Key = 'ValueData3'; Type = 'text-or-null'; Always = $true }
    @{ Tool = 'RECmd'; Key = 'Comment'; Type = 'text-or-null'; Always = $true }
    @{ Tool = 'RECmd'; Key = 'Recursive'; Type = 'true-or-false'; Always = $true }
    @{ Tool = 'RECmd'; Key = 'Deleted'; Type = 'true-or-false'; Always = $true }
    @{ Tool = 'RECmd'; Key = 'LastWriteTimestamp'; Type = 'text-or-null'; Always = $true }
    @{ Tool = 'RECmd'; Key = 'PluginDetailFile'; Type = 'text-or-null'; Always = $true }
    @{ Tool = 'PECmd'; Key = 'SourceFilename'; Type = 'text'; Always = $true }
    @{ Tool = 'PECmd'; Key = 'SourceCreated'; Type = 'text'; Always = $true }
    @{ Tool = 'PECmd'; Key = 'SourceModified'; Type = 'text'; Always = $true }
    @{ Tool = 'PECmd'; Key = 'SourceAccessed'; Type = 'text'; Always = $true }
    @{ Tool = 'PECmd'; Key = 'ExecutableName'; Type = 'text'; Always = $true }
    @{ Tool = 'PECmd'; Key = 'FullPath'; Type = 'text'; Always = $true }
    @{ Tool = 'PECmd'; Key = 'PathValidated'; Type = 'true-or-false'; Always = $true }
    @{ Tool = 'PECmd'; Key = 'Hash'; Type = 'text'; Always = $true }
    @{ Tool = 'PECmd'; Key = 'Size'; Type = 'text'; Always = $true }
    @{ Tool = 'PECmd'; Key = 'Version'; Type = 'text'; Always = $true }
    @{ Tool = 'PECmd'; Key = 'RunCount'; Type = 'text'; Always = $true }
    @{ Tool = 'PECmd'; Key = 'LastRun'; Type = 'text'; Always = $true }
    @{ Tool = 'PECmd'; Key = 'PreviousRun0'; Type = 'text'; Always = $false }
    @{ Tool = 'PECmd'; Key = 'PreviousRun1'; Type = 'text'; Always = $false }
    @{ Tool = 'PECmd'; Key = 'PreviousRun2'; Type = 'text'; Always = $false }
    @{ Tool = 'PECmd'; Key = 'PreviousRun3'; Type = 'text'; Always = $false }
    @{ Tool = 'PECmd'; Key = 'PreviousRun4'; Type = 'text'; Always = $false }
    @{ Tool = 'PECmd'; Key = 'PreviousRun5'; Type = 'text'; Always = $false }
    @{ Tool = 'PECmd'; Key = 'PreviousRun6'; Type = 'text'; Always = $false }
    @{ Tool = 'PECmd'; Key = 'Volume0Name'; Type = 'text'; Always = $true }
    @{ Tool = 'PECmd'; Key = 'Volume0Serial'; Type = 'text'; Always = $true }
    @{ Tool = 'PECmd'; Key = 'Volume0Created'; Type = 'text'; Always = $true }
    @{ Tool = 'PECmd'; Key = 'Volume1Name'; Type = 'text'; Always = $false }
    @{ Tool = 'PECmd'; Key = 'Volume1Serial'; Type = 'text'; Always = $false }
    @{ Tool = 'PECmd'; Key = 'Volume1Created'; Type = 'text'; Always = $false }
    @{ Tool = 'PECmd'; Key = 'Directories'; Type = 'text'; Always = $false }
    @{ Tool = 'PECmd'; Key = 'FilesLoaded'; Type = 'text'; Always = $false }
    @{ Tool = 'PECmd'; Key = 'ParsingError'; Type = 'true-or-false'; Always = $true }
    @{ Tool = 'PECmd'; Key = 'Note'; Type = 'text'; Always = $false }
    @{ Tool = 'RecentFileCacheParser'; Key = 'SourceFile'; Type = 'text'; Always = $true }
    @{ Tool = 'RecentFileCacheParser'; Key = 'SourceCreated'; Type = 'text'; Always = $true }
    @{ Tool = 'RecentFileCacheParser'; Key = 'SourceModified'; Type = 'text'; Always = $true }
    @{ Tool = 'RecentFileCacheParser'; Key = 'SourceAccessed'; Type = 'text'; Always = $true }
    @{ Tool = 'RecentFileCacheParser'; Key = 'Checksum'; Type = 'number'; Always = $true }
    @{ Tool = 'RecentFileCacheParser'; Key = 'CalculatedChecksum'; Type = 'number'; Always = $true }
    @{ Tool = 'RecentFileCacheParser'; Key = 'ChecksumValid'; Type = 'true-or-false'; Always = $true }
    @{ Tool = 'RecentFileCacheParser'; Key = 'FileNames'; Type = 'list-of-text'; Always = $true }
    @{ Tool = 'RecentFileCacheParser'; Key = 'ParseErrors'; Type = 'list-of-text'; Always = $true }
    @{ Tool = 'RecentFileCacheParser'; Key = 'ParsingError'; Type = 'true-or-false'; Always = $true }
)
# The other values of an event in such a line, by key, for telling a record
# that two files hold: two records of two files with the same Computer, Channel,
# EventRecordId and TimeCreated are one read twice where each of these is the
# same too, and two where one differs (the knowledge base, inferred
# from the copies and exports read). Not among them: RecordNumber,
# ChunkNumber, ExtraDataOffset, HiddenRecord, Recovered and SourceFile, which
# say where the record lay, and the keys a map makes from the payload.
$EventRecordValues = @('Provider', 'EventId', 'Level', 'Keywords', 'ProcessId', 'ThreadId', 'UserId', 'Payload', 'RenderingInfo')

# Change t-csv.
# The CSV files the tools write, as tested: a file with another header is not
# read, and a record that is not of its form is a problem, never a row
# (Read-ToolCsv). One row a header; each tool's rows come with the change that
# reads it:
#   Tool        - the tool's name, as $ToolTable gives it
#   Table       - noctuary's name for what the file holds; two headers of one
#                 table share it
#   NamePattern - the file's name after the 14 digits of its time stamp and _,
#                 a regular expression, letter case aside
#   Header      - every column, in order, letter case included
#   Keep        - the columns read; any other is never looked at
#   Times       - those of Keep that hold a time, each to its form
#                 ($ToolTimeForms); @{} for none
#   NoTime      - the texts that stand for no time, compared exactly
#   JoinBy      - the columns the two readings of a dirty hive are joined by
#                 (Join-HiveReading); @() where they are not
# AppCompatCacheParser's: the knowledge base, 2026.11.0. The place
# of an entry in its cache moves when one is added, so nothing is joined by it.
# SrumECmd's (the knowledge base: run, 2026.11.0): 1601 is an
# EndTime of 0, 0001 a time that is no valid one, 1970 the time of a program
# that has none, such as System (inferred, its code).
# AmcacheParser's file entries, 2026.11.0 (the knowledge base: the
# headers run, the names, the zone and year 1 inferred). A hive with the older
# keys alone gives the newer names with the older headers, so the header
# decides. The entry's key time is no key of JoinBy: it moves when Windows
# writes the entries again. A database is read once. LinkDate, a program file's
# own word, is kept as text.
$ToolCsvForms = @(
    @{ Tool = 'AppCompatCacheParser'; Table = 'cache entries'; NamePattern = '_AppCompatCache\.csv$'
        Header = @('ControlSet', 'CacheEntryPosition', 'Path', 'LastModifiedTimeUTC', 'Executed', 'Duplicate', 'SourceFile', 'FromSlack')
        Keep = @('ControlSet', 'CacheEntryPosition', 'Path', 'LastModifiedTimeUTC', 'Executed', 'FromSlack')
        Times = @{ LastModifiedTimeUTC = 'csv' }; NoTime = @()
        JoinBy = @('ControlSet', 'Path', 'LastModifiedTimeUTC', 'Executed', 'FromSlack') }
    @{ Tool = 'SrumECmd'; Table = 'AppTimelineProvider'; NamePattern = '^SrumECmd_AppTimelineProvider_Output\.csv$'
        Header = @('Id', 'Timestamp', 'ExeInfo', 'ExeInfoDescription', 'ExeTimestamp', 'SidType', 'Sid', 'UserName', 'UserId', 'AppId', 'EndTime', 'DurationMs'
            'InFocusS', 'PsmForegroundS', 'UserInputS', 'KeyboardInputS', 'MouseInputS', 'DisplayRequiredS', 'AudioInS', 'AudioOutS')
        Keep = @('ExeInfo', 'ExeInfoDescription', 'ExeTimestamp', 'Sid', 'EndTime', 'DurationMs'); Times = @{ EndTime = 'csv'; ExeTimestamp = 'srum-exe' }
        NoTime = @('0001-01-01T00:00:00.0000000', '1601-01-01T00:00:00.0000000', '01/01/1970 00:00:00 +00:00'); JoinBy = @() }
    @{ Tool = 'SrumECmd'; Table = 'AppResourceUseInfo'; NamePattern = '^SrumECmd_AppResourceUseInfo_Output\.csv$'
        Header = @('Id', 'Timestamp', 'ExeInfo', 'ExeInfoDescription', 'ExeTimestamp', 'SidType', 'Sid', 'UserName', 'UserId', 'AppId', 'BackgroundBytesRead'
            'BackgroundBytesWritten', 'BackgroundContextSwitches', 'BackgroundCycleTime', 'BackgroundNumberOfFlushes', 'BackgroundNumReadOperations'
            'BackgroundNumWriteOperations', 'FaceTime', 'ForegroundBytesRead', 'ForegroundBytesWritten', 'ForegroundContextSwitches', 'ForegroundCycleTime'
            'ForegroundNumberOfFlushes', 'ForegroundNumReadOperations', 'ForegroundNumWriteOperations')
        Keep = @('Timestamp', 'ExeInfo', 'Sid'); Times = @{ Timestamp = 'csv' }
        NoTime = @('0001-01-01T00:00:00.0000000', '1601-01-01T00:00:00.0000000'); JoinBy = @() }
    @{ Tool = 'SrumECmd'; Table = 'NetworkUsages'; NamePattern = '^SrumECmd_NetworkUsages_Output\.csv$'
        Header = @('Id', 'Timestamp', 'ExeInfo', 'ExeInfoDescription', 'ExeTimestamp', 'SidType', 'Sid', 'UserName', 'UserId', 'AppId', 'BytesReceived', 'BytesSent'
            'InterfaceLuid', 'InterfaceType', 'L2ProfileFlags', 'L2ProfileId', 'ProfileName')
        Keep = @('Timestamp', 'ExeInfo', 'Sid', 'BytesReceived', 'BytesSent'); Times = @{ Timestamp = 'csv' }
        NoTime = @('0001-01-01T00:00:00.0000000', '1601-01-01T00:00:00.0000000'); JoinBy = @() }
    @{ Tool = 'AmcacheParser'; Table = 'unassociated files'; NamePattern = '^Amcache_UnassociatedFileEntries\.csv$'
        Header = @('ApplicationName', 'ProgramId', 'FileKeyLastWriteTimestamp', 'SHA1', 'IsOsComponent', 'FullPath', 'Name', 'FileExtension', 'LinkDate',
            'ProductName', 'Size', 'Version', 'ProductVersion', 'LongPathHash', 'BinaryType', 'IsPeFile', 'BinFileVersion', 'BinProductVersion', 'Usn',
            'Language', 'Description', 'OriginalFileName', 'Publisher', 'Sha256', 'KeyName', 'AppxPackageFullName', 'AppxPackageRelativeId')
        Keep = @('ApplicationName', 'ProgramId', 'FileKeyLastWriteTimestamp', 'SHA1', 'FullPath', 'Name', 'LinkDate', 'ProductName', 'Size', 'Version',
            'Description', 'OriginalFileName', 'Publisher', 'KeyName')
        Times = @{ FileKeyLastWriteTimestamp = 'csv' }; NoTime = @('0001-01-01T00:00:00.0000000')
        JoinBy = @('ApplicationName', 'ProgramId', 'SHA1', 'FullPath', 'Name', 'LinkDate', 'ProductName', 'Size', 'Version', 'Description',
            'OriginalFileName', 'Publisher', 'KeyName') }
    @{ Tool = 'AmcacheParser'; Table = 'program files'; NamePattern = '^Amcache_AssociatedFileEntries\.csv$'
        Header = @('ApplicationName', 'ProgramId', 'FileKeyLastWriteTimestamp', 'SHA1', 'IsOsComponent', 'FullPath', 'Name', 'FileExtension', 'LinkDate',
            'ProductName', 'Size', 'Version', 'ProductVersion', 'LongPathHash', 'BinaryType', 'IsPeFile', 'BinFileVersion', 'BinProductVersion', 'Usn',
            'Language', 'Description', 'OriginalFileName', 'Publisher', 'Sha256', 'KeyName', 'AppxPackageFullName', 'AppxPackageRelativeId')
        Keep = @('ApplicationName', 'ProgramId', 'FileKeyLastWriteTimestamp', 'SHA1', 'FullPath', 'Name', 'LinkDate', 'ProductName', 'Size', 'Version',
            'Description', 'OriginalFileName', 'Publisher', 'KeyName')
        Times = @{ FileKeyLastWriteTimestamp = 'csv' }; NoTime = @('0001-01-01T00:00:00.0000000')
        JoinBy = @('ApplicationName', 'ProgramId', 'SHA1', 'FullPath', 'Name', 'LinkDate', 'ProductName', 'Size', 'Version', 'Description',
            'OriginalFileName', 'Publisher', 'KeyName') }
    @{ Tool = 'AmcacheParser'; Table = 'older unassociated files'; NamePattern = '^Amcache_(OldFormat_)?UnassociatedFileEntries\.csv$'
        Header = @('ProgramName', 'ProgramID', 'VolumeID', 'VolumeIDLastWriteTimestamp', 'FileID', 'FileIDLastWriteTimestamp', 'SHA1', 'FullPath',
            'FileExtension', 'MFTEntryNumber', 'MFTSequenceNumber', 'FileSize', 'FileVersionString', 'FileVersionNumber', 'FileDescription',
            'SizeOfImage', 'PEHeaderHash', 'PEHeaderChecksum', 'BinProductVersion', 'BinFileVersion', 'LinkerVersion', 'BinaryType', 'IsLocal',
            'GuessProgramID', 'Created', 'LastModified', 'LastModifiedStore', 'LinkDate', 'LanguageID', 'ProductName', 'CompanyName',
            'SwitchBackContext')
        Keep = @('ProgramName', 'ProgramID', 'FileID', 'FileIDLastWriteTimestamp', 'SHA1', 'FullPath', 'FileSize', 'FileVersionString', 'FileDescription',
            'ProductName', 'CompanyName', 'LinkDate')
        Times = @{ FileIDLastWriteTimestamp = 'csv' }; NoTime = @('0001-01-01T00:00:00.0000000')
        JoinBy = @('ProgramName', 'ProgramID', 'FileID', 'SHA1', 'FullPath', 'FileSize', 'FileVersionString', 'FileDescription', 'ProductName', 'CompanyName',
            'LinkDate') }
    @{ Tool = 'AmcacheParser'; Table = 'older program files'; NamePattern = '^Amcache_(OldFormat_)?AssociatedFileEntries\.csv$'
        Header = @('ProgramName', 'ProgramID', 'ProductName', 'VolumeID', 'CompanyName', 'VolumeIDLastWriteTimestamp', 'FileID', 'FileIDLastWriteTimestamp',
            'SHA1', 'FullPath', 'FileExtension', 'MFTEntryNumber', 'MFTSequenceNumber', 'FileSize', 'FileVersionString', 'FileVersionNumber',
            'FileDescription', 'SwitchBackContext', 'SizeOfImage', 'PEHeaderHash', 'PEHeaderChecksum', 'BinProductVersion', 'BinFileVersion',
            'LinkerVersion', 'BinaryType', 'IsLocal', 'GuessProgramID', 'Created', 'LastModified', 'LastModifiedStore', 'LinkDate', 'LanguageID')
        Keep = @('ProgramName', 'ProgramID', 'FileID', 'FileIDLastWriteTimestamp', 'SHA1', 'FullPath', 'FileSize', 'FileVersionString', 'FileDescription',
            'ProductName', 'CompanyName', 'LinkDate')
        Times = @{ FileIDLastWriteTimestamp = 'csv' }; NoTime = @('0001-01-01T00:00:00.0000000')
        JoinBy = @('ProgramName', 'ProgramID', 'FileID', 'SHA1', 'FullPath', 'FileSize', 'FileVersionString', 'FileDescription', 'ProductName', 'CompanyName',
            'LinkDate') }
    @{ Tool = 'AmcacheParser'; Table = 'database unassociated files'; NamePattern = '^Amcache_Databases_UnassociatedFileEntries\.csv$'
        Header = @('ApplicationName', 'ProgramId', 'FileKeyLastWriteTimestamp', 'SHA1', 'IsOsComponent', 'FullPath', 'Name', 'FileExtension', 'LinkDate',
            'ProductName', 'Size', 'Version', 'ProductVersion', 'LongPathHash', 'BinaryType', 'IsPeFile', 'BinFileVersion', 'BinProductVersion', 'Usn',
            'Language', 'Description', 'OriginalFileName', 'Publisher', 'Sha256', 'KeyName', 'AppxPackageFullName', 'AppxPackageRelativeId')
        Keep = @('ApplicationName', 'ProgramId', 'FileKeyLastWriteTimestamp', 'SHA1', 'FullPath', 'Name', 'LinkDate', 'ProductName', 'Size', 'Version',
            'Description', 'OriginalFileName', 'Publisher', 'KeyName')
        Times = @{ FileKeyLastWriteTimestamp = 'csv' }; NoTime = @('0001-01-01T00:00:00.0000000')
        JoinBy = @() }
    @{ Tool = 'AmcacheParser'; Table = 'database program files'; NamePattern = '^Amcache_Databases_AssociatedFileEntries\.csv$'
        Header = @('ApplicationName', 'ProgramId', 'FileKeyLastWriteTimestamp', 'SHA1', 'IsOsComponent', 'FullPath', 'Name', 'FileExtension', 'LinkDate',
            'ProductName', 'Size', 'Version', 'ProductVersion', 'LongPathHash', 'BinaryType', 'IsPeFile', 'BinFileVersion', 'BinProductVersion', 'Usn',
            'Language', 'Description', 'OriginalFileName', 'Publisher', 'Sha256', 'KeyName', 'AppxPackageFullName', 'AppxPackageRelativeId')
        Keep = @('ApplicationName', 'ProgramId', 'FileKeyLastWriteTimestamp', 'SHA1', 'FullPath', 'Name', 'LinkDate', 'ProductName', 'Size', 'Version',
            'Description', 'OriginalFileName', 'Publisher', 'KeyName')
        Times = @{ FileKeyLastWriteTimestamp = 'csv' }; NoTime = @('0001-01-01T00:00:00.0000000')
        JoinBy = @() }
)

# What noctuary does with what a tool wrote, so that no filter of its own
# leaves out something it uses: a run stops at its start where one does
# (Get-RecordUseGap). A step that uses a table or a column has its row here;
# the host facts' registry values are not here, their own tests name them.
#   Tool    - the tool's name
#   Table   - a Table of $ToolCsvForms; for RECmd a Fact of $HiveBatchEntries
#   Columns - the columns used; @() for RECmd, whose JSON is read whole
#   UsedFor - what for, in words
$RecordUses = @(
    @{ Tool = 'RECmd'; Table = 'BAM'; Columns = @(); UsedFor = 'a program that was running' }
    @{ Tool = 'RECmd'; Table = 'ShimCache'; Columns = @(); UsedFor = 'the count of the cache''s entries, and when its key was last written' }
    @{ Tool = 'AppCompatCacheParser'; Table = 'cache entries'; Columns = @('ControlSet', 'Path', 'LastModifiedTimeUTC', 'Executed', 'FromSlack'); UsedFor = 'the look-up by path, and the programs no row names' }
    @{ Tool = 'SrumECmd'; Table = 'AppTimelineProvider'; Columns = @('ExeInfo', 'Sid', 'EndTime', 'DurationMs'); UsedFor = 'the account a run ran as, and the use of a program it alone names' }
    @{ Tool = 'SrumECmd'; Table = 'AppResourceUseInfo'; Columns = @('Timestamp', 'ExeInfo', 'Sid'); UsedFor = 'the use of a program or an app in a period' }
    @{ Tool = 'SrumECmd'; Table = 'NetworkUsages'; Columns = @('Timestamp', 'ExeInfo', 'Sid', 'BytesReceived', 'BytesSent'); UsedFor = 'the bytes a use sent and received' }
    @{ Tool = 'AmcacheParser'; Table = 'unassociated files'; Columns = @('SHA1', 'FullPath', 'FileKeyLastWriteTimestamp', 'Size', 'OriginalFileName', 'ProductName', 'Publisher', 'Version'); UsedFor = 'the look-up by path, and a file recorded' }
    @{ Tool = 'AmcacheParser'; Table = 'program files'; Columns = @('SHA1', 'FullPath', 'FileKeyLastWriteTimestamp', 'Size', 'OriginalFileName', 'ProductName', 'Publisher', 'Version'); UsedFor = 'the look-up by path, and a file recorded' }
    @{ Tool = 'AmcacheParser'; Table = 'older unassociated files'; Columns = @('SHA1', 'FullPath', 'FileIDLastWriteTimestamp', 'FileSize', 'ProductName', 'CompanyName', 'FileVersionString'); UsedFor = 'the look-up by path, and a file recorded' }
    @{ Tool = 'AmcacheParser'; Table = 'older program files'; Columns = @('SHA1', 'FullPath', 'FileIDLastWriteTimestamp', 'FileSize', 'ProductName', 'CompanyName', 'FileVersionString'); UsedFor = 'the look-up by path, and a file recorded' }
    @{ Tool = 'AmcacheParser'; Table = 'database unassociated files'; Columns = @('SHA1', 'FullPath', 'FileKeyLastWriteTimestamp', 'Size', 'OriginalFileName', 'ProductName', 'Publisher', 'Version'); UsedFor = 'the look-up by path, and a file recorded' }
    @{ Tool = 'AmcacheParser'; Table = 'database program files'; Columns = @('SHA1', 'FullPath', 'FileKeyLastWriteTimestamp', 'Size', 'OriginalFileName', 'ProductName', 'Publisher', 'Version'); UsedFor = 'the look-up by path, and a file recorded' }
    @{ Tool = 'RECmd'; Table = 'UserAssist'; Columns = @(); UsedFor = 'launches asked for in the shell' }
    @{ Tool = 'RECmd'; Table = 'RecentApps'; Columns = @(); UsedFor = 'launches asked for in the shell' }
    @{ Tool = 'RECmd'; Table = 'RunMRU'; Columns = @(); UsedFor = 'commands opened from the Run box' }
    @{ Tool = 'RECmd'; Table = 'MUICache'; Columns = @(); UsedFor = 'the look-up by path, and the programs no row names' }
    @{ Tool = 'RECmd'; Table = 'program folders'; Columns = @(); UsedFor = 'the path of a known folder' }
    @{ Tool = 'RECmd'; Table = 'shortcut folders'; Columns = @(); UsedFor = 'the path of a known folder' }
    @{ Tool = 'RECmd'; Table = 'profiles'; Columns = @(); UsedFor = 'whose profile a hive is' }
)

# Change t-recmd-system.
# The kinds of hive RECmd is given, by file name; the first row that matches
# is the hive's (Get-HiveKind):
#   NamePattern - the file's whole name, a regular expression, letter case
#                 aside
#   HiveType    - the word RECmd's output has for the kind; its batch file's
#                 can be another ($HiveBatchEntries)
#   HoldsRuns   - whether a program's run, or a look-up of one, comes from
#                 it: of a dirty one, what its transaction logs show that
#                 RECmd did not apply is then a part read. The latest runs can
#                 be in the logs alone: of four dirty SYSTEM hives read with
#                 and without them, 7 to 21 of the 41 to 65 BAM values
#                 differed, and no host fact (the project's own measure)
$HiveKinds = @(
    @{ NamePattern = '^SYSTEM$'; HiveType = 'System'; HoldsRuns = $true }
    @{ NamePattern = '^SOFTWARE$'; HiveType = 'Software'; HoldsRuns = $false }
    @{ NamePattern = '^SECURITY$'; HiveType = 'Security'; HoldsRuns = $false }
    @{ NamePattern = '^NTUSER\.DAT$'; HiveType = 'NtUser'; HoldsRuns = $true }
    @{ NamePattern = '^UsrClass\.dat$'; HiveType = 'UsrClass'; HoldsRuns = $true }
)

# Change 1-recmd.
# noctuary's own batch file for RECmd: the registry values noctuary reads, one
# row an entry, written into the run folder.
#   HiveType  - the hive it applies to, in the batch file's word, which for
#               NTUSER.DAT is not the output's ($HiveKinds); RECmd takes a
#               hive's type from the file name the hive's own header holds,
#               not from the file's
#   Fact      - what it is read for, in each row's Description and Category
#   KeyPath   - the key below the hive's root; * stands for any characters
#               within one key name, and alone for the root key itself
#   ValueName - the value, letter case aside; $null for every value of the
#               key, or one row for the key itself where it has none
#   Recursive - whether the keys below it are read too
# No two entries may select the same value: each would give its own row.
# CurrentControlSet is not resolved in a hive file, so every control set is
# read, and Select says which was current.
# The entries $HiveReadFact names are the evidence that a hive was read: its
# root key is there whatever else is, and RECmd prints no line that says so.
# What an entry selects and gives: the knowledge base, inferred
# from the code of 2026.11.0 and from runs of it; the keys and what they
# hold: the same, run or inferred, mostly Windows 10 and 11 and Windows
# Server 2022. BAM's two keys, the older one of Windows 10 1709 and 1803, and
# the ShimCache's value: the knowledge base, inferred. The
# users' keys, the folders and the profile list: the same (runs of RECmd on
# Linux over the user hives of ten used hosts). RecentApps is read with what
# lies below an entry, which for mstsc.exe holds where Remote Desktop went and
# when. The Run box's key, the network adapters' addresses and the enrolments:
# the knowledge base, inferred, the enrolments from no host that had one. The
# files of every service are read, though $ServiceFiles names 41: an entry for
# each of those took RECmd no less time (the project's own measure).
# The folders and the profile list tell what a known folder's GUID in a
# program's path stands for, and whose profile a user's hive is.
$HiveReadFact = 'hive read'
# The fact whose values are dated by their key's last write alone, so that two
# readings of a hive with another last write hold two states of it.
$KeyTimedFact = 'RunMRU'
$HiveBatchEntries = @(
    @{ HiveType = 'System'; Fact = $HiveReadFact; KeyPath = '*'; ValueName = $null; Recursive = $false }
    @{ HiveType = 'Software'; Fact = $HiveReadFact; KeyPath = '*'; ValueName = $null; Recursive = $false }
    @{ HiveType = 'Security'; Fact = $HiveReadFact; KeyPath = '*'; ValueName = $null; Recursive = $false }
    @{ HiveType = 'System'; Fact = 'control set'; KeyPath = 'Select'; ValueName = 'Current'; Recursive = $false }
    @{ HiveType = 'System'; Fact = 'zone'; KeyPath = 'ControlSet00*\Control\TimeZoneInformation'; ValueName = $null; Recursive = $false }
    @{ HiveType = 'Software'; Fact = 'zone'; KeyPath = 'Microsoft\Windows NT\CurrentVersion\Time Zones\*'; ValueName = 'TZI'; Recursive = $false }
    @{ HiveType = 'Software'; Fact = 'zone'; KeyPath = 'Microsoft\Windows NT\CurrentVersion\Time Zones\*\Dynamic DST'; ValueName = $null; Recursive = $false }
    @{ HiveType = 'System'; Fact = 'name'; KeyPath = 'ControlSet00*\Control\ComputerName\ComputerName'; ValueName = 'ComputerName'; Recursive = $false }
    @{ HiveType = 'System'; Fact = 'name'; KeyPath = 'ControlSet00*\Services\Tcpip\Parameters'; ValueName = 'Hostname'; Recursive = $false }
    @{ HiveType = 'System'; Fact = 'name'; KeyPath = 'ControlSet00*\Services\Tcpip\Parameters'; ValueName = 'NV Hostname'; Recursive = $false }
    @{ HiveType = 'Software'; Fact = 'release'; KeyPath = 'Microsoft\Windows NT\CurrentVersion'; ValueName = 'CurrentBuild'; Recursive = $false }
    @{ HiveType = 'Software'; Fact = 'release'; KeyPath = 'Microsoft\Windows NT\CurrentVersion'; ValueName = 'UBR'; Recursive = $false }
    @{ HiveType = 'Software'; Fact = 'release'; KeyPath = 'Microsoft\Windows NT\CurrentVersion'; ValueName = 'DisplayVersion'; Recursive = $false }
    @{ HiveType = 'Software'; Fact = 'release'; KeyPath = 'Microsoft\Windows NT\CurrentVersion'; ValueName = 'ReleaseId'; Recursive = $false }
    @{ HiveType = 'Software'; Fact = 'release'; KeyPath = 'Microsoft\Windows NT\CurrentVersion'; ValueName = 'EditionID'; Recursive = $false }
    @{ HiveType = 'Software'; Fact = 'release'; KeyPath = 'Microsoft\Windows NT\CurrentVersion'; ValueName = 'ProductName'; Recursive = $false }
    @{ HiveType = 'System'; Fact = 'release'; KeyPath = 'ControlSet00*\Control\ProductOptions'; ValueName = 'ProductType'; Recursive = $false }
    @{ HiveType = 'Software'; Fact = 'Windows folder'; KeyPath = 'Microsoft\Windows NT\CurrentVersion'; ValueName = 'SystemRoot'; Recursive = $false }
    @{ HiveType = 'System'; Fact = 'role'; KeyPath = 'ControlSet00*\Services\NTDS\Parameters'; ValueName = $null; Recursive = $false }
    @{ HiveType = 'System'; Fact = 'domain'; KeyPath = 'ControlSet00*\Services\Tcpip\Parameters'; ValueName = 'Domain'; Recursive = $false }
    @{ HiveType = 'System'; Fact = 'domain'; KeyPath = 'ControlSet00*\Services\Tcpip\Parameters'; ValueName = 'NV Domain'; Recursive = $false }
    @{ HiveType = 'Security'; Fact = 'domain'; KeyPath = 'Policy\PolPrDmS'; ValueName = $null; Recursive = $false }
    @{ HiveType = 'Security'; Fact = 'domain'; KeyPath = 'Policy\PolPrDmN'; ValueName = $null; Recursive = $false }
    @{ HiveType = 'Security'; Fact = 'domain'; KeyPath = 'Policy\PolDnDDN'; ValueName = $null; Recursive = $false }
    @{ HiveType = 'Security'; Fact = 'domain'; KeyPath = 'Policy\PolDnTrN'; ValueName = $null; Recursive = $false }
    @{ HiveType = 'System'; Fact = 'addresses'; KeyPath = 'ControlSet00*\Services\Tcpip\Parameters\Interfaces\*'; ValueName = 'EnableDHCP'; Recursive = $false }
    @{ HiveType = 'System'; Fact = 'addresses'; KeyPath = 'ControlSet00*\Services\Tcpip\Parameters\Interfaces\*'; ValueName = 'IPAddress'; Recursive = $false }
    @{ HiveType = 'System'; Fact = 'addresses'; KeyPath = 'ControlSet00*\Services\Tcpip\Parameters\Interfaces\*'; ValueName = 'DhcpIPAddress'; Recursive = $false }
    @{ HiveType = 'System'; Fact = 'addresses'; KeyPath = 'ControlSet00*\Services\Tcpip\Parameters\Interfaces\*'; ValueName = 'DhcpServer'; Recursive = $false }
    @{ HiveType = 'System'; Fact = 'addresses'; KeyPath = 'ControlSet00*\Services\Tcpip\Parameters\Interfaces\*'; ValueName = 'LeaseObtainedTime'; Recursive = $false }
    @{ HiveType = 'System'; Fact = 'addresses'; KeyPath = 'ControlSet00*\Control\Nsi\{eb004a00-9b1a-11d4-9123-0050047759bc}\7'; ValueName = $null; Recursive = $false }
    @{ HiveType = 'System'; Fact = 'addresses'; KeyPath = 'ControlSet00*\Control\Nsi\{eb004a00-9b1a-11d4-9123-0050047759bc}\10'; ValueName = $null; Recursive = $false }
    @{ HiveType = 'System'; Fact = 'MAC addresses'; KeyPath = 'ControlSet00*\Control\NetworkSetup2\Interfaces\*\Kernel'; ValueName = 'PermanentAddress'; Recursive = $false }
    @{ HiveType = 'System'; Fact = 'MAC addresses'; KeyPath = 'ControlSet00*\Control\NetworkSetup2\Interfaces\*\Kernel'; ValueName = 'CurrentAddress'; Recursive = $false }
    @{ HiveType = 'System'; Fact = 'MAC addresses'; KeyPath = 'ControlSet00*\Control\Class\{4d36e972-e325-11ce-bfc1-08002be10318}\*'; ValueName = 'NetCfgInstanceId'; Recursive = $false }
    @{ HiveType = 'System'; Fact = 'MAC addresses'; KeyPath = 'ControlSet00*\Control\Class\{4d36e972-e325-11ce-bfc1-08002be10318}\*'; ValueName = 'Characteristics'; Recursive = $false }
    @{ HiveType = 'System'; Fact = 'MAC addresses'; KeyPath = 'ControlSet00*\Control\Class\{4d36e972-e325-11ce-bfc1-08002be10318}\*'; ValueName = 'NetworkAddress'; Recursive = $false }
    @{ HiveType = 'System'; Fact = 'Entra ID join'; KeyPath = 'ControlSet00*\Control\CloudDomainJoin\JoinInfo\*'; ValueName = $null; Recursive = $false }
    @{ HiveType = 'System'; Fact = 'Entra ID join'; KeyPath = 'ControlSet00*\Control\CloudDomainJoin\TenantInfo\*'; ValueName = $null; Recursive = $false }
    @{ HiveType = 'Software'; Fact = 'MDM enrolment'; KeyPath = 'Microsoft\Enrollments\*'; ValueName = 'ProviderID'; Recursive = $false }
    @{ HiveType = 'Software'; Fact = 'MDM enrolment'; KeyPath = 'Microsoft\Enrollments\*'; ValueName = 'UPN'; Recursive = $false }
    @{ HiveType = 'System'; Fact = 'service files'; KeyPath = 'ControlSet00*\Services\*'; ValueName = 'ImagePath'; Recursive = $false }
    @{ HiveType = 'System'; Fact = 'service files'; KeyPath = 'ControlSet00*\Services\*'; ValueName = 'ServiceDll'; Recursive = $false }
    @{ HiveType = 'System'; Fact = 'service files'; KeyPath = 'ControlSet00*\Services\*\Parameters'; ValueName = 'ServiceDll'; Recursive = $false }
    @{ HiveType = 'System'; Fact = 'BAM'; KeyPath = 'ControlSet00*\Services\bam\State\UserSettings\*'; ValueName = $null; Recursive = $false }
    @{ HiveType = 'System'; Fact = 'BAM'; KeyPath = 'ControlSet00*\Services\bam\UserSettings\*'; ValueName = $null; Recursive = $false }
    @{ HiveType = 'System'; Fact = 'ShimCache'; KeyPath = 'ControlSet00*\Control\Session Manager\AppCompatCache'; ValueName = 'AppCompatCache'; Recursive = $false }
    @{ HiveType = 'NTUSER'; Fact = $HiveReadFact; KeyPath = '*'; ValueName = $null; Recursive = $false }
    @{ HiveType = 'UsrClass'; Fact = $HiveReadFact; KeyPath = '*'; ValueName = $null; Recursive = $false }
    @{ HiveType = 'NTUSER'; Fact = 'UserAssist'; KeyPath = 'Software\Microsoft\Windows\CurrentVersion\Explorer\UserAssist\*\Count'; ValueName = $null; Recursive = $false }
    @{ HiveType = 'NTUSER'; Fact = 'RecentApps'; KeyPath = 'Software\Microsoft\Windows\CurrentVersion\Search\RecentApps'; ValueName = $null; Recursive = $true }
    @{ HiveType = 'NTUSER'; Fact = 'RunMRU'; KeyPath = 'Software\Microsoft\Windows\CurrentVersion\Explorer\RunMRU'; ValueName = $null; Recursive = $false }
    @{ HiveType = 'UsrClass'; Fact = 'MUICache'; KeyPath = 'Local Settings\Software\Microsoft\Windows\Shell\MuiCache'; ValueName = $null; Recursive = $false }
    @{ HiveType = 'Software'; Fact = 'program folders'; KeyPath = 'Microsoft\Windows\CurrentVersion'; ValueName = 'ProgramFilesDir'; Recursive = $false }
    @{ HiveType = 'Software'; Fact = 'program folders'; KeyPath = 'Microsoft\Windows\CurrentVersion'; ValueName = 'ProgramFilesDir (x86)'; Recursive = $false }
    @{ HiveType = 'Software'; Fact = 'shortcut folders'; KeyPath = 'Microsoft\Windows\CurrentVersion\Explorer\User Shell Folders'; ValueName = 'Common Programs'; Recursive = $false }
    @{ HiveType = 'NTUSER'; Fact = 'shortcut folders'; KeyPath = 'Software\Microsoft\Windows\CurrentVersion\Explorer\User Shell Folders'; ValueName = 'Programs'; Recursive = $false }
    @{ HiveType = 'Software'; Fact = 'profiles'; KeyPath = 'Microsoft\Windows NT\CurrentVersion\ProfileList\*'; ValueName = 'ProfileImagePath'; Recursive = $false }
)

# RECmd's console lines a hive's reading is judged by (the knowledge base:
# the texts run or inferred from the code, 2026.11.0). Matched with
# regard to case.
#   Shows   - what the line shows, once a hive
#   Reading - for a line on the hive's state: what the reading is then
#   Caveat  - what rests on such a reading says so; Processing WARN
# A hive read with none of the lines that have a Reading was not dirty
# ('clean'), but only where the output shows that it was read: a hive passed
# over prints none. Every line that hives with no known damage gave is here,
# as 170 kept batch runs and the stage's own printed them (run, 2026.11.0),
# so that any other is a problem: of a cut or damaged hive RECmd prints lines
# of many forms, and exits 0. They come on standard output, warnings and
# errors too: of the runs whose standard error was looked at, only one that an
# exception ended wrote there (run, 2026.11.0). It is read all the same, by
# this one table.
# Known lines alone never show a hive whole, only that RECmd reported no
# damage: it passes over a page whose bin size is 0 with no line, and checks
# no checksum of what the bins hold (inferred, its code), and a value whose
# data was zeroed came out empty with no line (inferred, a run).
# Data after the length in the header (one of ten collections had it, run),
# which can itself be wrong: where the bytes RECmd counted are not that
# length, it says so too ('bytes read not the length'), of a cut hive as of
# one with empty pages after its last bin, which RECmd steps over and counts.
# So that line is a problem unless the hive's own bins show the second
# (Get-HiveLengthProblem). The two lines without that one show that the
# lengths agree, not that every bin was read (inferred). It checks that only
# with --recover true (Get-HiveArgument).
# "Transaction logs applied" does not say that an entry was applied, and no
# line says that a log is missing (the knowledge base, inferred):
# what the logs themselves show of that is Get-HiveLogPart's.
$HiveConsoleLines = @(
    @{ Shows = 'processing'; Pattern = '^Processing hive '; Reading = $null; Caveat = $null }
    @{ Shows = 'counts'; Pattern = '^Found (?<rows>[0-9,]+) key/value pairs? across (?<hives>[0-9,]+) files?$'; Reading = $null; Caveat = $null }
    @{ Shows = 'nothing on the hive'; Pattern = '^(RECmd version |Author: |https://|Note: |Command line: |Found key |Total search time: |Saving batch mode JSON file to )'; Reading = $null; Caveat = $null }
    @{ Shows = 'one log'; Pattern = '^[^\\/:]+\.(?i:log)[12]?: (applied [0-9,]+ |its entries \(from sequence number [0-9,]+\) are older than the hive )'; Reading = $null; Caveat = $null }
    @{ Shows = 'log with no entries'; Pattern = '^[^\\/:]+\.(?i:log)[12]?: no log entries to apply$'; Reading = $null; Caveat = $null }
    @{ Shows = 'log not after the last'; Pattern = '^[^\\/:]+\.(?i:log)[12]?: its entries are not after the last one applied$'; Reading = $null; Caveat = $null }
    @{ Shows = 'data after the length in the header'; Pattern = '^(hbin header incorrect at absolute offset 0x(?<stop>[0-9A-F]+)!!! |Extra, non-zero data found beyond hive length! )'; Reading = $null; Caveat = $null }
    @{ Shows = 'bytes read not the length'; Pattern = '^Hive length \(0x[0-9A-F]+\) does not equal bytes read \(0x(?<read>[0-9A-F]+)\)!! '; Reading = $null; Caveat = $null }
    @{ Shows = 'not processed'; Pattern = '^[0-9,]+ hive\(s\) could not be processed'; Reading = $null; Caveat = $null }
    @{ Shows = 'an error'; Pattern = '^There was an error processing |^Could not access '; Reading = $null; Caveat = $null }
    @{ Shows = 'in use'; Pattern = ' is in use\. Rerouting'; Reading = $null; Caveat = $null }
    @{ Shows = 'sequence numbers differ'; Pattern = '^Sequence numbers do not match! '; Reading = $null; Caveat = $null }
    @{ Shows = 'logs applied'; Pattern = '^Transaction logs applied: (?<logs>.+?)\. Sequence numbers have been updated to 0x(?<sequence>[0-9A-F]+)\. '; Reading = 'replayed'; Caveat = $null }
    @{ Shows = 'no log applied'; Pattern = '^No transaction log could be applied\. '; Reading = 'unreplayed'; Caveat = 'read from a hive none of whose transaction logs could be applied' }
    @{ Shows = 'no logs'; Pattern = '^Registry hive is dirty and no transaction logs were found '; Reading = 'unreplayed'; Caveat = 'read from a hive RECmd found no transaction logs for' }
    @{ Shows = 'header checksum wrong'; Pattern = '^The hive''s header checksum is wrong and no transaction logs were found '; Reading = 'unreplayed'; Caveat = 'read from a hive whose header checksum is wrong, and RECmd found no transaction logs for it' }
)

# Where a registry value, or an entry a parser read out of a hive, came from
# (ADR 0009), a record's ValueSource.
$HiveValueSources = @{
    HiveFile      = 'hive file'                         # a hive not dirty, or the same in both readings of a dirty one
    Logs          = 'transaction logs'                  # only with the logs applied, or changed there
    BeforeLogs    = 'hive before its logs'              # only in the hive file alone
    WithoutLogs   = 'dirty hive read without its logs'  # the reading's caveat goes with it
    NotDetermined = 'not determined'                    # the hive's reading, or its second one, has a problem
    Database      = 'Amcache database'                  # no hive: a database beside Amcache.hve
}
# How many of one reading's problems run.log names before "and <n> more".
$HiveProblemsShown = 5

# Change 1-evtx-run.
# The events a run reads, one row an event ID: each event of $RecordKinds
# (Test-TableReference). The tables' script writes the rows.
#   EventId             - the event ID alone: a record's provider is tested
#                         with $RecordKinds
#   WindowOnTimeCreated - whether the date window may leave the record out as
#                         it is read, by its TimeCreated; $false where a
#                         record outside it can still be needed (ADR 0004: one
#                         that bounds an active window), which is then kept
#                         and marked
$EventsToRead = @(
    @{ EventId = 1; WindowOnTimeCreated = $false }
    @{ EventId = 2; WindowOnTimeCreated = $false }
    @{ EventId = 3; WindowOnTimeCreated = $false }
    @{ EventId = 4; WindowOnTimeCreated = $false }
    @{ EventId = 5; WindowOnTimeCreated = $false }
    @{ EventId = 6; WindowOnTimeCreated = $false }
    @{ EventId = 7; WindowOnTimeCreated = $false }
    @{ EventId = 8; WindowOnTimeCreated = $false }
    @{ EventId = 9; WindowOnTimeCreated = $false }
    @{ EventId = 10; WindowOnTimeCreated = $false }
    @{ EventId = 11; WindowOnTimeCreated = $false }
    @{ EventId = 12; WindowOnTimeCreated = $false }
    @{ EventId = 13; WindowOnTimeCreated = $false }
    @{ EventId = 14; WindowOnTimeCreated = $false }
    @{ EventId = 15; WindowOnTimeCreated = $false }
    @{ EventId = 16; WindowOnTimeCreated = $false }
    @{ EventId = 17; WindowOnTimeCreated = $false }
    @{ EventId = 18; WindowOnTimeCreated = $false }
    @{ EventId = 21; WindowOnTimeCreated = $false }
    @{ EventId = 22; WindowOnTimeCreated = $false }
    @{ EventId = 23; WindowOnTimeCreated = $false }
    @{ EventId = 24; WindowOnTimeCreated = $false }
    @{ EventId = 25; WindowOnTimeCreated = $false }
    @{ EventId = 26; WindowOnTimeCreated = $false }
    @{ EventId = 27; WindowOnTimeCreated = $false }
    @{ EventId = 29; WindowOnTimeCreated = $false }
    @{ EventId = 39; WindowOnTimeCreated = $false }
    @{ EventId = 40; WindowOnTimeCreated = $false }
    @{ EventId = 41; WindowOnTimeCreated = $false }
    @{ EventId = 42; WindowOnTimeCreated = $false }
    @{ EventId = 51; WindowOnTimeCreated = $false }
    @{ EventId = 65; WindowOnTimeCreated = $false }
    @{ EventId = 66; WindowOnTimeCreated = $false }
    @{ EventId = 91; WindowOnTimeCreated = $false }
    @{ EventId = 98; WindowOnTimeCreated = $false }
    @{ EventId = 100; WindowOnTimeCreated = $false }
    @{ EventId = 101; WindowOnTimeCreated = $false }
    @{ EventId = 102; WindowOnTimeCreated = $false }
    @{ EventId = 103; WindowOnTimeCreated = $false }
    @{ EventId = 104; WindowOnTimeCreated = $false }
    @{ EventId = 106; WindowOnTimeCreated = $false }
    @{ EventId = 107; WindowOnTimeCreated = $false }
    @{ EventId = 109; WindowOnTimeCreated = $false }
    @{ EventId = 111; WindowOnTimeCreated = $false }
    @{ EventId = 119; WindowOnTimeCreated = $false }
    @{ EventId = 131; WindowOnTimeCreated = $false }
    @{ EventId = 140; WindowOnTimeCreated = $false }
    @{ EventId = 141; WindowOnTimeCreated = $false }
    @{ EventId = 142; WindowOnTimeCreated = $false }
    @{ EventId = 161; WindowOnTimeCreated = $false }
    @{ EventId = 200; WindowOnTimeCreated = $false }
    @{ EventId = 201; WindowOnTimeCreated = $false }
    @{ EventId = 202; WindowOnTimeCreated = $false }
    @{ EventId = 203; WindowOnTimeCreated = $false }
    @{ EventId = 226; WindowOnTimeCreated = $false }
    @{ EventId = 258; WindowOnTimeCreated = $false }
    @{ EventId = 261; WindowOnTimeCreated = $false }
    @{ EventId = 300; WindowOnTimeCreated = $false }
    @{ EventId = 328; WindowOnTimeCreated = $false }
    @{ EventId = 329; WindowOnTimeCreated = $false }
    @{ EventId = 330; WindowOnTimeCreated = $false }
    @{ EventId = 400; WindowOnTimeCreated = $false }
    @{ EventId = 403; WindowOnTimeCreated = $false }
    @{ EventId = 600; WindowOnTimeCreated = $false }
    @{ EventId = 800; WindowOnTimeCreated = $false }
    @{ EventId = 1000; WindowOnTimeCreated = $false }
    @{ EventId = 1001; WindowOnTimeCreated = $false }
    @{ EventId = 1002; WindowOnTimeCreated = $false }
    @{ EventId = 1003; WindowOnTimeCreated = $false }
    @{ EventId = 1005; WindowOnTimeCreated = $false }
    @{ EventId = 1006; WindowOnTimeCreated = $false }
    @{ EventId = 1007; WindowOnTimeCreated = $false }
    @{ EventId = 1008; WindowOnTimeCreated = $false }
    @{ EventId = 1010; WindowOnTimeCreated = $false }
    @{ EventId = 1013; WindowOnTimeCreated = $false }
    @{ EventId = 1015; WindowOnTimeCreated = $false }
    @{ EventId = 1022; WindowOnTimeCreated = $false }
    @{ EventId = 1024; WindowOnTimeCreated = $false }
    @{ EventId = 1025; WindowOnTimeCreated = $false }
    @{ EventId = 1026; WindowOnTimeCreated = $false }
    @{ EventId = 1027; WindowOnTimeCreated = $false }
    @{ EventId = 1028; WindowOnTimeCreated = $false }
    @{ EventId = 1029; WindowOnTimeCreated = $false }
    @{ EventId = 1033; WindowOnTimeCreated = $false }
    @{ EventId = 1034; WindowOnTimeCreated = $false }
    @{ EventId = 1074; WindowOnTimeCreated = $false }
    @{ EventId = 1100; WindowOnTimeCreated = $false }
    @{ EventId = 1102; WindowOnTimeCreated = $false }
    @{ EventId = 1103; WindowOnTimeCreated = $false }
    @{ EventId = 1104; WindowOnTimeCreated = $false }
    @{ EventId = 1105; WindowOnTimeCreated = $false }
    @{ EventId = 1116; WindowOnTimeCreated = $false }
    @{ EventId = 1117; WindowOnTimeCreated = $false }
    @{ EventId = 1118; WindowOnTimeCreated = $false }
    @{ EventId = 1119; WindowOnTimeCreated = $false }
    @{ EventId = 1149; WindowOnTimeCreated = $false }
    @{ EventId = 1401; WindowOnTimeCreated = $false }
    @{ EventId = 1402; WindowOnTimeCreated = $false }
    @{ EventId = 2001; WindowOnTimeCreated = $false }
    @{ EventId = 2003; WindowOnTimeCreated = $false }
    @{ EventId = 2004; WindowOnTimeCreated = $false }
    @{ EventId = 2010; WindowOnTimeCreated = $false }
    @{ EventId = 2100; WindowOnTimeCreated = $false }
    @{ EventId = 2102; WindowOnTimeCreated = $false }
    @{ EventId = 2105; WindowOnTimeCreated = $false }
    @{ EventId = 2106; WindowOnTimeCreated = $false }
    @{ EventId = 3002; WindowOnTimeCreated = $false }
    @{ EventId = 4004; WindowOnTimeCreated = $false }
    @{ EventId = 4103; WindowOnTimeCreated = $false }
    @{ EventId = 4104; WindowOnTimeCreated = $false }
    @{ EventId = 4105; WindowOnTimeCreated = $false }
    @{ EventId = 4106; WindowOnTimeCreated = $false }
    @{ EventId = 4608; WindowOnTimeCreated = $false }
    @{ EventId = 4616; WindowOnTimeCreated = $false }
    @{ EventId = 4624; WindowOnTimeCreated = $false }
    @{ EventId = 4625; WindowOnTimeCreated = $false }
    @{ EventId = 4627; WindowOnTimeCreated = $false }
    @{ EventId = 4634; WindowOnTimeCreated = $false }
    @{ EventId = 4647; WindowOnTimeCreated = $false }
    @{ EventId = 4648; WindowOnTimeCreated = $false }
    @{ EventId = 4649; WindowOnTimeCreated = $false }
    @{ EventId = 4656; WindowOnTimeCreated = $false }
    @{ EventId = 4657; WindowOnTimeCreated = $false }
    @{ EventId = 4658; WindowOnTimeCreated = $false }
    @{ EventId = 4660; WindowOnTimeCreated = $false }
    @{ EventId = 4662; WindowOnTimeCreated = $false }
    @{ EventId = 4663; WindowOnTimeCreated = $false }
    @{ EventId = 4670; WindowOnTimeCreated = $false }
    @{ EventId = 4672; WindowOnTimeCreated = $false }
    @{ EventId = 4673; WindowOnTimeCreated = $false }
    @{ EventId = 4674; WindowOnTimeCreated = $false }
    @{ EventId = 4688; WindowOnTimeCreated = $false }
    @{ EventId = 4689; WindowOnTimeCreated = $false }
    @{ EventId = 4692; WindowOnTimeCreated = $false }
    @{ EventId = 4693; WindowOnTimeCreated = $false }
    @{ EventId = 4694; WindowOnTimeCreated = $false }
    @{ EventId = 4695; WindowOnTimeCreated = $false }
    @{ EventId = 4697; WindowOnTimeCreated = $false }
    @{ EventId = 4698; WindowOnTimeCreated = $false }
    @{ EventId = 4699; WindowOnTimeCreated = $false }
    @{ EventId = 4700; WindowOnTimeCreated = $false }
    @{ EventId = 4701; WindowOnTimeCreated = $false }
    @{ EventId = 4702; WindowOnTimeCreated = $false }
    @{ EventId = 4719; WindowOnTimeCreated = $false }
    @{ EventId = 4720; WindowOnTimeCreated = $false }
    @{ EventId = 4722; WindowOnTimeCreated = $false }
    @{ EventId = 4723; WindowOnTimeCreated = $false }
    @{ EventId = 4724; WindowOnTimeCreated = $false }
    @{ EventId = 4725; WindowOnTimeCreated = $false }
    @{ EventId = 4726; WindowOnTimeCreated = $false }
    @{ EventId = 4727; WindowOnTimeCreated = $false }
    @{ EventId = 4728; WindowOnTimeCreated = $false }
    @{ EventId = 4729; WindowOnTimeCreated = $false }
    @{ EventId = 4730; WindowOnTimeCreated = $false }
    @{ EventId = 4731; WindowOnTimeCreated = $false }
    @{ EventId = 4732; WindowOnTimeCreated = $false }
    @{ EventId = 4733; WindowOnTimeCreated = $false }
    @{ EventId = 4734; WindowOnTimeCreated = $false }
    @{ EventId = 4735; WindowOnTimeCreated = $false }
    @{ EventId = 4737; WindowOnTimeCreated = $false }
    @{ EventId = 4738; WindowOnTimeCreated = $false }
    @{ EventId = 4740; WindowOnTimeCreated = $false }
    @{ EventId = 4741; WindowOnTimeCreated = $false }
    @{ EventId = 4742; WindowOnTimeCreated = $false }
    @{ EventId = 4743; WindowOnTimeCreated = $false }
    @{ EventId = 4744; WindowOnTimeCreated = $false }
    @{ EventId = 4745; WindowOnTimeCreated = $false }
    @{ EventId = 4746; WindowOnTimeCreated = $false }
    @{ EventId = 4747; WindowOnTimeCreated = $false }
    @{ EventId = 4748; WindowOnTimeCreated = $false }
    @{ EventId = 4749; WindowOnTimeCreated = $false }
    @{ EventId = 4750; WindowOnTimeCreated = $false }
    @{ EventId = 4751; WindowOnTimeCreated = $false }
    @{ EventId = 4752; WindowOnTimeCreated = $false }
    @{ EventId = 4753; WindowOnTimeCreated = $false }
    @{ EventId = 4754; WindowOnTimeCreated = $false }
    @{ EventId = 4755; WindowOnTimeCreated = $false }
    @{ EventId = 4756; WindowOnTimeCreated = $false }
    @{ EventId = 4757; WindowOnTimeCreated = $false }
    @{ EventId = 4758; WindowOnTimeCreated = $false }
    @{ EventId = 4759; WindowOnTimeCreated = $false }
    @{ EventId = 4760; WindowOnTimeCreated = $false }
    @{ EventId = 4761; WindowOnTimeCreated = $false }
    @{ EventId = 4762; WindowOnTimeCreated = $false }
    @{ EventId = 4763; WindowOnTimeCreated = $false }
    @{ EventId = 4767; WindowOnTimeCreated = $false }
    @{ EventId = 4768; WindowOnTimeCreated = $false }
    @{ EventId = 4769; WindowOnTimeCreated = $false }
    @{ EventId = 4770; WindowOnTimeCreated = $false }
    @{ EventId = 4771; WindowOnTimeCreated = $false }
    @{ EventId = 4776; WindowOnTimeCreated = $false }
    @{ EventId = 4778; WindowOnTimeCreated = $false }
    @{ EventId = 4779; WindowOnTimeCreated = $false }
    @{ EventId = 4781; WindowOnTimeCreated = $false }
    @{ EventId = 4798; WindowOnTimeCreated = $false }
    @{ EventId = 4799; WindowOnTimeCreated = $false }
    @{ EventId = 4800; WindowOnTimeCreated = $false }
    @{ EventId = 4801; WindowOnTimeCreated = $false }
    @{ EventId = 4802; WindowOnTimeCreated = $false }
    @{ EventId = 4803; WindowOnTimeCreated = $false }
    @{ EventId = 4902; WindowOnTimeCreated = $false }
    @{ EventId = 4929; WindowOnTimeCreated = $false }
    @{ EventId = 4964; WindowOnTimeCreated = $false }
    @{ EventId = 5001; WindowOnTimeCreated = $false }
    @{ EventId = 5004; WindowOnTimeCreated = $false }
    @{ EventId = 5007; WindowOnTimeCreated = $false }
    @{ EventId = 5010; WindowOnTimeCreated = $false }
    @{ EventId = 5012; WindowOnTimeCreated = $false }
    @{ EventId = 5013; WindowOnTimeCreated = $false }
    @{ EventId = 5031; WindowOnTimeCreated = $false }
    @{ EventId = 5136; WindowOnTimeCreated = $false }
    @{ EventId = 5137; WindowOnTimeCreated = $false }
    @{ EventId = 5138; WindowOnTimeCreated = $false }
    @{ EventId = 5139; WindowOnTimeCreated = $false }
    @{ EventId = 5140; WindowOnTimeCreated = $false }
    @{ EventId = 5141; WindowOnTimeCreated = $false }
    @{ EventId = 5142; WindowOnTimeCreated = $false }
    @{ EventId = 5143; WindowOnTimeCreated = $false }
    @{ EventId = 5144; WindowOnTimeCreated = $false }
    @{ EventId = 5145; WindowOnTimeCreated = $false }
    @{ EventId = 5150; WindowOnTimeCreated = $false }
    @{ EventId = 5151; WindowOnTimeCreated = $false }
    @{ EventId = 5152; WindowOnTimeCreated = $false }
    @{ EventId = 5153; WindowOnTimeCreated = $false }
    @{ EventId = 5154; WindowOnTimeCreated = $false }
    @{ EventId = 5155; WindowOnTimeCreated = $false }
    @{ EventId = 5156; WindowOnTimeCreated = $false }
    @{ EventId = 5157; WindowOnTimeCreated = $false }
    @{ EventId = 5158; WindowOnTimeCreated = $false }
    @{ EventId = 5159; WindowOnTimeCreated = $false }
    @{ EventId = 5168; WindowOnTimeCreated = $false }
    @{ EventId = 5857; WindowOnTimeCreated = $false }
    @{ EventId = 5860; WindowOnTimeCreated = $false }
    @{ EventId = 5861; WindowOnTimeCreated = $false }
    @{ EventId = 6005; WindowOnTimeCreated = $false }
    @{ EventId = 6006; WindowOnTimeCreated = $false }
    @{ EventId = 6008; WindowOnTimeCreated = $false }
    @{ EventId = 6100; WindowOnTimeCreated = $false }
    @{ EventId = 6416; WindowOnTimeCreated = $false }
    @{ EventId = 6422; WindowOnTimeCreated = $false }
    @{ EventId = 6423; WindowOnTimeCreated = $false }
    @{ EventId = 7009; WindowOnTimeCreated = $false }
    @{ EventId = 7034; WindowOnTimeCreated = $false }
    @{ EventId = 7035; WindowOnTimeCreated = $false }
    @{ EventId = 7036; WindowOnTimeCreated = $false }
    @{ EventId = 7040; WindowOnTimeCreated = $false }
    @{ EventId = 7045; WindowOnTimeCreated = $false }
    @{ EventId = 8001; WindowOnTimeCreated = $false }
    @{ EventId = 8002; WindowOnTimeCreated = $false }
    @{ EventId = 8003; WindowOnTimeCreated = $false }
    @{ EventId = 8004; WindowOnTimeCreated = $false }
    @{ EventId = 8193; WindowOnTimeCreated = $false }
    @{ EventId = 8194; WindowOnTimeCreated = $false }
    @{ EventId = 8197; WindowOnTimeCreated = $false }
    @{ EventId = 9009; WindowOnTimeCreated = $false }
    @{ EventId = 10000; WindowOnTimeCreated = $false }
    @{ EventId = 11000; WindowOnTimeCreated = $false }
    @{ EventId = 11707; WindowOnTimeCreated = $false }
    @{ EventId = 11708; WindowOnTimeCreated = $false }
    @{ EventId = 11724; WindowOnTimeCreated = $false }
    @{ EventId = 20001; WindowOnTimeCreated = $false }
    @{ EventId = 20003; WindowOnTimeCreated = $false }
    @{ EventId = 31001; WindowOnTimeCreated = $false }
    @{ EventId = 40961; WindowOnTimeCreated = $false }
    @{ EventId = 40962; WindowOnTimeCreated = $false }
    @{ EventId = 53504; WindowOnTimeCreated = $false }
)
# How many problems of one tool output run.log names before "and <n> more".
$EventLogProblemsShown = 5

# Change 1-processing.
# What EvtxECmd's console lines show, by the pattern each matches: the ones
# noctuary counts by, and under 'no loss' those that say nothing of a record
# lost. A line of no row fails its log, or the run where it names none:
# EvtxECmd's own error lines are left out so that each does. The knowledge
# base, EvtxECmd 2026.11.0: the lines run, but the ones on a
# hidden record, an unknown property name and the maps, inferred from its
# code. 'Records included' is each log's own; 'Events dropped' runs on from
# log to log under -d (run). The records found, the recovered and the two times
# are of every record, dropped ones among them (146 logs of one collection, with
# --inc and without).
$EventLogConsoleLines = @(
    @{ Shows = 'no loss'; Pattern = '^[0-9]+\t\t[0-9,]+$' }
    @{ Shows = 'a log'; Pattern = '^Processing (?<path>.+)\.\.\.$' }
    @{ Shows = 'counts'; Pattern = '^Records included: (?<included>[0-9,]+) Errors: (?<errors>[0-9,]+) Events dropped: (?<dropped>[0-9,]+)$' }
    @{ Shows = 'records found'; Pattern = '^Total event log records found: (?<records>[0-9,]+)$' }
    @{ Shows = 'records recovered'; Pattern = '^Recovered records \(--rr\): (?<records>[0-9,]+), included above ' }
    @{ Shows = 'a hidden record'; Pattern = '^Record #: [0-9]+ \(timestamp: .*\): Warning! A hidden record was found!' }
    @{ Shows = 'first time'; Pattern = '^Earliest timestamp: (?:(?<day>[0-9]{4}-[0-9]{2}-[0-9]{2}) (?<time>[0-9]{2}:[0-9]{2}:[0-9]{2}\.[0-9]{7}))?$' }
    @{ Shows = 'last time'; Pattern = '^Latest timestamp:   (?:(?<day>[0-9]{4}-[0-9]{2}-[0-9]{2}) (?<time>[0-9]{2}:[0-9]{2}:[0-9]{2}\.[0-9]{7}))?$' }
    @{ Shows = 'files'; Pattern = '^Processed (?<files>[0-9,]+) files? in ' }
    @{ Shows = 'no loss'; Pattern = '^(EvtxECmd version |Author: |https://|Command line: |json output will be saved to |Maps loaded: |Looking for event log files in )' }
    @{ Shows = 'no loss'; Pattern = '^(Event log details$|Flags: |Chunk count: |Stored/Calculated CRC: )' }
    @{ Shows = 'no loss'; Pattern = '^(Metrics \(including dropped events\)$|Event ID\tCount$)' }
    @{ Shows = 'no loss'; Pattern = '^Record #: [0-9]+ \(timestamp: .*\): Warning! Time just went backwards!' }
    @{ Shows = 'no loss'; Pattern = '^Record # [0-9]+ \(Event Record Id: .*\): In map for event .+ not found! Replacing with empty string' }
    @{ Shows = 'no loss'; Pattern = '^Unknown property name .+! Dropping mapping value of ' }
    @{ Shows = 'no loss'; Pattern = '^Warning: Administrator privileges not found!' }
    @{ Shows = 'no loss'; Pattern = '^Maps directory .+ does not exist!' }
    @{ Shows = 'no loss'; Pattern = '^A map for event id .+ already exists\. Map .+ will be skipped' }
    @{ Shows = 'no loss'; Pattern = '^Files with errors$' }   # each is named by a line of its own, which fails it
)
# How many of one file's problems run.log names before "and <n> more", bar
# the first of each further kind, named too (Format-FileOutcome).
$ProcessingProblemsShown = 5

# Change t-shimcache, for t-amcache too.
# What the console of AppCompatCacheParser and AmcacheParser shows of how
# they read a hive; $ToolConsoleLines has each row for both. The library that
# reads a hive for them is RECmd's, so the patterns are $HiveConsoleLines'
# own, bar two: unlike RECmd they refuse a dirty hive with no log beside it
# unless --nl is given, and with --nl they replay none (the knowledge base,
# run and inferred, 2026.11.0). A hive with no log is given --nl, so
# 'no logs', the refusal, is of a hive that has one: nothing says how it was
# read.
#   Shows   - what the line shows, the row's name
#   Pattern - the line, matched with regard to case
#   Reading - what the reading then is (Get-ParserHiveState); $null for a line
#             that alone does not say
$HivePatternOf = @{}   # $HiveConsoleLines' patterns by their Shows
foreach ($hiveLine in $HiveConsoleLines) { $HivePatternOf[$hiveLine['Shows']] = $hiveLine['Pattern'] }
$ParserHiveLines = @(
    @{ Shows = 'one log'; Pattern = $HivePatternOf['one log']; Reading = $null }
    @{ Shows = 'log with no entries'; Pattern = $HivePatternOf['log with no entries']; Reading = $null }
    @{ Shows = 'log not after the last'; Pattern = $HivePatternOf['log not after the last']; Reading = $null }
    @{ Shows = 'sequence numbers differ'; Pattern = $HivePatternOf['sequence numbers differ']; Reading = $null }
    @{ Shows = 'logs applied'; Pattern = $HivePatternOf['logs applied']; Reading = 'replayed' }
    @{ Shows = 'no log applied'; Pattern = $HivePatternOf['no log applied']; Reading = 'unreplayed' }
    @{ Shows = 'read without its logs'; Reading = 'unreplayed'
        Pattern = '^Registry hive is dirty(, but --nl was provided| and transaction logs were found in the same directory, but --nl was provided| and no transaction logs were found in the same directory\. )' }
    @{ Shows = 'no logs'; Pattern = '^Registry hive is dirty and no transaction logs were found in the same directory! '; Reading = 'not determined' }
)

# What a parser's second reading of a replayed hive is where it does not show a
# dirty hive. The text names the reading itself.
$ReadAloneNotDirty = 'read alone, the hive is not shown to be dirty, but its logs were applied before'

# Change t-judging.
# The console lines a file is judged by, of each tool but RECmd
# ($HiveConsoleLines) and EvtxECmd ($EventLogConsoleLines). One row a kind of
# line; a line counts for every row it matches:
#   Tool    - the tool's name, as $ToolTable gives it
#   Shows   - what the line shows, the row's name: once a tool
#   Pattern - the line, matched with regard to case
#   Grade   - what it is to the file: 'none', nothing by itself; 'logged',
#             for run.log alone; 'note', for the Warnings too; 'part', a part
#             read; 'problem', a FAIL
#   Text    - the words for it, however many its lines; $null: its first line
# PECmd's three are graded nothing by themselves: a file it did not read has no
# line in its JSON, and is judged by that; the first gives the reason.
# RecentFileCacheParser's: the knowledge base, 2026.11.0, inferred;
# the line of a file of zeros run.
# SrumECmd's (the knowledge base: its code, 2026.11.0, inferred;
# most of them seen in runs): the lines that 'complete', 'count', 'loss',
# 'number of problems', 'error' and 'export error' show are judged by
# Get-SrumJudgement. That it has no administrator rights is no sign of a failed
# read, nor of a whole one.
$ToolConsoleLines = @(
    @{ Tool = 'PECmd'; Shows = 'a file not read'; Pattern = '^  (?<path>.+) ==> \((?<reason>.*)\)$'; Grade = 'none'; Text = $null }
    @{ Tool = 'PECmd'; Shows = 'found'; Pattern = '^Found (?<found>[0-9,]+) Prefetch files$'; Grade = 'none'; Text = $null }
    @{ Tool = 'PECmd'; Shows = 'processed'; Pattern = '^Processed (?<read>[0-9,]+) out of (?<of>[0-9,]+) files in '; Grade = 'none'; Text = $null }
    @{ Tool = 'RecentFileCacheParser'; Shows = 'a file not read'; Pattern = '^Error processing file (?<path>.+?): (?<reason>[^\\]+)$'; Grade = 'none'; Text = $null }
    foreach ($parserName in @('AppCompatCacheParser', 'AmcacheParser')) {
        foreach ($hiveLine in $ParserHiveLines) {
            @{ Tool = $parserName; Shows = $hiveLine['Shows']; Pattern = $hiveLine['Pattern']; Grade = 'none'; Text = $null }
        }
    }
    # AppCompatCacheParser's others: the knowledge base, 2026.11.0,
    # of runs or read from its code.
    @{ Tool = 'AppCompatCacheParser'; Shows = 'nothing on the hive'; Pattern = '^(AppCompatCache Parser version |Author: |https://|Command line: |Console log: |\*\*\*The following ControlSet00x keys will be exported: )'; Grade = 'none'; Text = $null }
    @{ Tool = 'AppCompatCacheParser'; Shows = 'processing'; Pattern = '^Processing hive '''; Grade = 'none'; Text = $null }
    @{ Tool = 'AppCompatCacheParser'; Shows = 'not an administrator'; Pattern = '^Warning: Administrator privileges not found!$'; Grade = 'none'; Text = $null }
    @{ Tool = 'AppCompatCacheParser'; Shows = 'entries found'; Pattern = '^Found (?<entries>[0-9,]+) cache entries for (?<form>\S+) in ControlSet(?<set>[0-9]+)$'; Grade = 'none'; Text = $null }
    @{ Tool = 'AppCompatCacheParser'; Shows = 'entries from slack'; Pattern = '^Recovered (?<entries>[0-9,]+) entries that are no longer in the cache from its value''s slack in ControlSet(?<set>[0-9]+)$'; Grade = 'none'; Text = $null }
    @{ Tool = 'AppCompatCacheParser'; Shows = 'no caches'; Pattern = '^No caches were found!$'; Grade = 'none'; Text = $null }
    @{ Tool = 'AppCompatCacheParser'; Shows = 'cache not known'; Pattern = '^Unable to determine operating system! '; Grade = 'none'; Text = $null }
    @{ Tool = 'AppCompatCacheParser'; Shows = 'output written'; Pattern = '^Results saved to '''; Grade = 'none'; Text = $null }
    @{ Tool = 'AppCompatCacheParser'; Shows = 'cut hive'; Pattern = '^The hive is truncated: '; Grade = 'problem'; Text = $null }
    @{ Tool = 'AppCompatCacheParser'; Shows = 'entry not parsed'; Pattern = 'Error parsing cache entry'; Grade = 'problem'; Text = $null }
    @{ Tool = 'AppCompatCacheParser'; Shows = 'past the end'; Pattern = 'past the end of the data'; Grade = 'problem'; Text = $null }
    @{ Tool = 'AppCompatCacheParser'; Shows = 'no value'; Pattern = '^''AppCompatCache'' value not found for '; Grade = 'problem'; Text = $null }
    @{ Tool = 'AppCompatCacheParser'; Shows = 'an error'; Pattern = '^There was an error: '; Grade = 'problem'; Text = $null }
    @{ Tool = 'SrumECmd'; Shows = 'complete'; Pattern = '^Processing complete!$'; Grade = 'none'; Text = $null }
    @{ Tool = 'SrumECmd'; Shows = 'count'; Pattern = '^(?<label>[A-Za-z ]+ count): +(?<rows>[0-9,]+)$'; Grade = 'none'; Text = $null }
    @{ Tool = 'SrumECmd'; Shows = 'loss'; Pattern = '^\t?(?<line>(?<table>SruDbIdMapTable|\{[0-9A-F]{8}(-[0-9A-F]{4}){3}-[0-9A-F]{12}\}(LT)?)[: ].*)$'; Grade = 'none'; Text = $null }
    @{ Tool = 'SrumECmd'; Shows = 'number of problems'; Pattern = '^(?<problems>[0-9,]+) problem\(s\) found while reading the database '; Grade = 'none'; Text = $null }
    @{ Tool = 'SrumECmd'; Shows = 'error'; Pattern = '^Error processing file! Message:'; Grade = 'none'; Text = $null }
    @{ Tool = 'SrumECmd'; Shows = 'export error'; Pattern = '^Error exporting ''(?<name>[^'']+)'' data!'; Grade = 'none'; Text = $null }
    @{ Tool = 'SrumECmd'; Shows = 'not in the map'; Pattern = 'are not in SruDbIdMapTable'; Grade = 'logged'; Text = $null }
    @{ Tool = 'SrumECmd'; Shows = 'not replayed'; Pattern = 'could not be replayed'; Grade = 'part'; Text = 'read without its transaction logs' }
    @{ Tool = 'SrumECmd'; Shows = 'id in use'; Pattern = '^Id [0-9,]+ in use from LT table\. Incrementing by [0-9,]+$'; Grade = 'none'; Text = $null }
    @{ Tool = 'SrumECmd'; Shows = 'repaired'; Pattern = 'a copy was repaired with esentutl /p'; Grade = 'part'; Text = 'read from a copy SrumECmd repaired without its logs' }
    @{ Tool = 'SrumECmd'; Shows = 'not an administrator'; Pattern = '^Warning: Administrator privileges not found!$'; Grade = 'none'; Text = $null }
    @{ Tool = 'SrumECmd'; Shows = 'not there'; Pattern = '^File ''.*'' not found\. Exiting$'; Grade = 'none'; Text = $null }
    @{ Tool = 'SrumECmd'; Shows = 'nothing on the database'; Grade = 'none'; Text = $null
        Pattern = '^(SrumECmd version |Author: |https://|Command line: |Console log: |Processing ''.*''\.\.\.$|CSV output will be saved to |Processing completed in )' }
    # AmcacheParser's, 2026.11.0 (the knowledge base, run or
    # inferred from its code; 'is in old format', a hive with the older keys
    # alone, from the consoles of runs). What it says of a device, a driver or
    # a program is for run.log: no file entry is lost by it.
    @{ Tool = 'AmcacheParser'; Shows = 'nothing on the hive'; Pattern = '^(AmcacheParser version |Author: |https://|Command line: |Console log: |Results saved to: |Total parsing time: |Total [A-Za-z ]+ found: [0-9,]+$)| (is in new format \(registry hive, Root\\Inventory\* keys\)|is in old format \(registry hive, Root\\File and Root\\Programs keys\)|also has old format entries \(Root\\File and Root\\Programs keys\), as hives upgraded from Windows 8 can)$'; Grade = 'none'; Text = $null }
    @{ Tool = 'AmcacheParser'; Shows = 'data found'; Pattern = '^Amcache data found: '; Grade = 'none'; Text = $null }
    @{ Tool = 'AmcacheParser'; Shows = 'not an administrator'; Pattern = '^Warning: Administrator privileges not found!$'; Grade = 'none'; Text = $null }
    @{ Tool = 'AmcacheParser'; Shows = 'files counted'; Pattern = '^Found (?<unassociated>[0-9,]+) unassociated file entry and (?<program>[0-9,]+) program file entries \(across '; Grade = 'none'; Text = $null }
    @{ Tool = 'AmcacheParser'; Shows = 'older files counted'; Pattern = '^Found (?<unassociated>[0-9,]+) unassociated file entries and (?<program>[0-9,]+) program file entries \(across '; Grade = 'none'; Text = $null }
    @{ Tool = 'AmcacheParser'; Shows = 'databases begin'; Pattern = '^Processing the Amcache databases in '; Grade = 'none'; Text = $null }
    @{ Tool = 'AmcacheParser'; Shows = 'on the databases'; Pattern = '^\S+: [0-9,]+ rows$| has the new format SQLite databases \(Inventory\*\.db\)$'; Grade = 'none'; Text = $null }
    @{ Tool = 'AmcacheParser'; Shows = 'rest of an error'; Pattern = '^(System\.\S+: |   at |Please send the following text to |Key data: |Row data: )'; Grade = 'none'; Text = $null }
    @{ Tool = 'AmcacheParser'; Shows = 'unknown value name'; Pattern = '^Unknown value name (in InventoryApplication|when processing \S+) at path '; Grade = 'logged'; Text = $null }
    @{ Tool = 'AmcacheParser'; Shows = 'dates left empty'; Pattern = '^Dates that are not valid were left empty: '; Grade = 'logged'; Text = $null }
    @{ Tool = 'AmcacheParser'; Shows = 'other kind not parsed'; Pattern = '^Error parsing (?!FileEntry )\S+ at '; Grade = 'logged'; Text = $null }
    @{ Tool = 'AmcacheParser'; Shows = 'other rows not parsed'; Pattern = '^[0-9,]+ (?!FileEntry )\S+ rows could not be parsed '; Grade = 'logged'; Text = $null }
    @{ Tool = 'AmcacheParser'; Shows = 'no programs'; Pattern = '^Hive does not contain a Root\\InventoryApplication key'; Grade = 'logged'; Text = $null }
    @{ Tool = 'AmcacheParser'; Shows = 'no files'; Pattern = '^Hive does not contain a Root\\InventoryApplicationFile key'; Grade = 'note'; Text = $null }
    @{ Tool = 'AmcacheParser'; Shows = 'file entry not parsed'; Pattern = '^Error parsing FileEntry at '; Grade = 'problem'; Text = $null }
    @{ Tool = 'AmcacheParser'; Shows = 'file rows not parsed'; Pattern = '^[0-9,]+ FileEntry rows could not be parsed '; Grade = 'problem'; Text = $null }
    @{ Tool = 'AmcacheParser'; Shows = 'value not read'; Pattern = '^Error getting ValueData for '; Grade = 'problem'; Text = $null }
    @{ Tool = 'AmcacheParser'; Shows = 'not read'; Pattern = 'could not be read'; Grade = 'problem'; Text = $null }
    @{ Tool = 'AmcacheParser'; Shows = 'damaged'; Pattern = 'is damaged \('; Grade = 'problem'; Text = $null }
    @{ Tool = 'AmcacheParser'; Shows = 'stopped'; Pattern = ' stopped after '; Grade = 'problem'; Text = $null }
    @{ Tool = 'AmcacheParser'; Shows = 'cut hive'; Pattern = '^The hive is truncated: '; Grade = 'problem'; Text = $null }
    @{ Tool = 'AmcacheParser'; Shows = 'an error'; Pattern = 'There was an error'; Grade = 'problem'; Text = $null }
)

# Change t-srum.
# The tables of a SRUM database SrumECmd writes, and the one all of them have
# their accounts and programs from (the knowledge base, inferred,
# its code; run, 2026.11.0). One row a table:
#   Name      - as in its CSV's name; a Table of $ToolCsvForms where it is read
#   Id        - how a console line on a row or a table lost begins for it
#   CountLine - the words before the colon of its row count's line; $null for
#               the map, which has none
#   Read      - whether noctuary reads its CSV: only where $RecordUses has a use
#               for it. SrumECmd has no option to leave the others out
# Of a program's account the application timeline alone tells, application
# resource use least of all.
$SrumTables = @(
    @{ Name = 'AppTimelineProvider'; Id = '{5C8CF1C7-7257-4F13-B223-970EF5939312}'; CountLine = 'AppTimelineProvider count'; Read = $true }
    @{ Name = 'AppResourceUseInfo'; Id = '{D10CA2FE-6FCF-4F6D-848E-B2E99266FA89}'; CountLine = 'App Resource Usage count'; Read = $true }
    # Its second table's lines, {...}LT, are taken by it too.
    @{ Name = 'EnergyUsage'; Id = '{FEE4E14F-02A9-4550-B5CE-5FA2DA202E37}'; CountLine = 'Energy Usage count'; Read = $false }
    @{ Name = 'vfuprov'; Id = '{7ACBBAA3-D029-4BE4-9A7A-0885927F1D8F}'; CountLine = 'vfuprov count'; Read = $false }
    @{ Name = 'NetworkConnections'; Id = '{DD6636C4-8929-4683-974E-22C046A43763}'; CountLine = 'Network Connection count'; Read = $false }
    @{ Name = 'NetworkUsages'; Id = '{973F5D5C-1D90-4944-BE8E-24B94231A174}'; CountLine = 'Network Usage count'; Read = $true }
    @{ Name = 'PushNotifications'; Id = '{D10CA2FE-6FCF-4F6D-848E-B2E99266FA86}'; CountLine = 'Push Notification count'; Read = $false }
    @{ Name = 'ProcessorTime'; Id = '{DC3D3B50-BB90-5066-FA4E-A5F90DD8B677}'; CountLine = 'ProcessorTime count'; Read = $false }
    @{ Name = 'SizeInBytes'; Id = '{841A7317-3805-518B-C2EA-AD224CB4AF84}'; CountLine = 'SizeInBytes count'; Read = $false }
    @{ Name = 'TotalUsed'; Id = '{17F4D97B-F26A-5E79-3A82-90040A47D13D}'; CountLine = 'TotalUsed count'; Read = $false }
    @{ Name = 'NetworkBytes'; Id = '{EEE2F477-0659-5C47-EF03-6D6BEFD441B3}'; CountLine = 'NetworkBytes count'; Read = $false }
    @{ Name = 'SruDbIdMapTable'; Id = 'SruDbIdMapTable'; CountLine = $null; Read = $false }
)

# Change r2-srum.
# How a row cites the application timeline's row it has an account from
# (Invoke-SrumAccount). It is of no kind in $OtherRecordKinds: a row of SRUM's
# is looked up, makes no row and is not accounted for as a record.
#   RecordKind    - what the outputs call that record
#   SidField      - its field, as in $ToolCsvForms
#   Via           - what Details says of the value: SRUM gives no path
#   ConnectionSid - how the SID begins of the account the OpenSSH server makes
#                   for each connection (as in $WindowsOwnSids): never given
#   Grade, RestsOn - of the rule, for the overview
$SrumUse = @{
    RecordKind = 'SRUM application timeline row'; SidField = 'Sid'; Via = 'SRUM, by file name only'
    ConnectionSid = 'S-1-5-111-3847866527-469524349-687026318-516638107-1125189541-'
    Grade = 'inferred'; RestsOn = 'knowledge base'
}

# The uses of programs that SRUM counts, as an action (functions\ProgramUses.ps1).
#   Action     - the kind of action of a use that no run is known of
#   RunActions - the kinds of action whose row a use goes with
#   Kinds      - a row a table: Table, as in $ToolCsvForms; the Name of its
#                record; TimeField, the column that dates it; GivesStart,
#                whether its rows say when a use began, not only when it was
#                written; Caveat, its row's, and RepeatedCaveat, that of a use
#                recorded more than once
#   RepeatedText - the Descriptor's phrase of such a use: {0} the program, {1}
#                and {2} the first and the last writing, {3} their number
#   Via, TimeLabel, Brings - how a run's row cites such a use, and the fields
#                it takes: what they count is of every run in the period
$SrumPeriodUse = @{
    Action = 'program used in a period'; RunActions = @('process created', 'process exited')
    RepeatedText = '{0} was in use from {1} to {2} (recorded {3} times)'
    Kinds = @(
        @{ Table = 'AppResourceUseInfo'; Name = 'SRUM use in a period'; TimeField = 'Timestamp'; GivesStart = $false
           Caveat = 'time: the end of a period in which it was used, not a start'
           RepeatedCaveat = 'time: the first record of the use, which began earlier' }
        @{ Table = 'AppTimelineProvider'; Name = 'SRUM use by file name'; TimeField = 'EndTime'; GivesStart = $true
           Caveat = 'time: the end of a period in which a program of this file name was used, not a start; its folder is not recorded'
           RepeatedCaveat = 'time: the first record of the use, which began earlier; its folder is not recorded' }
    )
    Via = 'SRUM, by path, of every run in a period'; TimeLabel = 'Use in a period recorded'
    Brings = @('Sid', 'InUseAfter', 'LastRecorded', 'TimesRecorded', 'BytesSent', 'BytesReceived')
}
# What the time of a record taken in is the end of, as Via in $TakenInRules has
# it: a Remote Desktop connection, whose end gives its row a period, or a logon
# session, whose end gives none: it is not shown to be the user's sign-out.
$ConnectionEndedVia = 'connection ended'
$LogonSessionEndedVia = 'logon session ended'
# The kinds of action that go on for a time and whose end a record of the row,
# or one taken into it, gives, for the date window (Get-RowPeriod): such a row
# is kept where any part of that time is in it. A use of a program in SRUM is
# one too, by its own record. For the label of that end in Details too
# (src\DetailLabels.cs).
#   Action   - the kind of action; its row's time is the start
#   EndKinds - the kinds of record that show the end, by when each was written:
#              the latest there is taken; @() where the end is the time that a
#              record taken in brings ($TakenInRules), its connection's, and no
#              record of the row's own: a reconnect's logoff is of its new logon
#   EndLabel - what Details calls the time of that end; '' for the label of any
#              other record's time, 'Record written'
$ActionPeriods = @(
    @{ Action = 'scheduled task ran'; EndLabel = 'Ended'
       EndKinds = @('TaskScheduler 201', 'TaskScheduler 102', 'TaskScheduler 103', 'TaskScheduler 111', 'TaskScheduler 202', 'TaskScheduler 328', 'TaskScheduler 329', 'TaskScheduler 330') }
    @{ Action = 'PowerShell script block run'; EndKinds = @('PowerShell 4106'); EndLabel = '' }
    @{ Action = 'remote interactive logon'; EndKinds = @(); EndLabel = '' }
    @{ Action = 'remote desktop session reconnected'; EndKinds = @(); EndLabel = '' }
)
# What a row says that reaches past a bound of the date window (Get-PeriodCaveat).
$PeriodCaveats = @{
    'began before'          = 'time: began before the date window'
    'ended after'           = 'time: ended after the date window'
    'first recorded before' = 'time: first recorded before the date window'
    'may have begun before' = 'time: may have begun before the date window'
    'last recorded after'   = 'time: last recorded after the date window'
    'first recorded after'  = 'time: first recorded after the date window, the use may lie in it'
}
# What SRUM names that is no program (the knowledge base, inferred):
# Windows' own parts, and a virtual machine's memory, whose name begins so.
$SrumNoPrograms = @{ Names = @('Memory Compression', 'Registry', 'System', 'System Interrupts'); Prefix = 'vmmem' }
# Where a record of a process's start or exit gives the program's path and the
# account it ran as, by kind of record. Sid: the first with an account's SID; a
# 4688's Target is set only where the new process has another token than its
# creator. Name: the field of a record that gives a name alone. Proved: whether
# the path counts only where the file proves it (Get-PrefetchRun).
$ProgramRunFields = @(
    @{ RecordKind = 'Security 4688'; Path = 'NewProcessName'; Sid = @('TargetUserSid', 'SubjectUserSid'); Name = ''; Proved = $false }
    @{ RecordKind = 'Sysmon 1'; Path = 'Image'; Sid = @(); Name = 'User'; Proved = $false }
    @{ RecordKind = 'Prefetch run'; Path = 'FullPath'; Sid = @(); Name = ''; Proved = $true }
    @{ RecordKind = 'BAM value'; Path = 'ValueName'; Sid = @('SID'); Name = ''; Proved = $false }
    @{ RecordKind = 'Security 4689'; Path = 'ProcessName'; Sid = @('SubjectUserSid'); Name = ''; Proved = $false }
    @{ RecordKind = 'Sysmon 5'; Path = 'Image'; Sid = @(); Name = 'User'; Proved = $false }
)

# Change r2-look-ups.
# How a row cites what it has of its program's file (Invoke-FileValue), in the
# order Details gives it. Like SRUM's, these records are of no kind in
# $OtherRecordKinds. That each shows a file of that path was there, and not
# that it ran, is the knowledge base's, inferred.
#   Name       - the source
#   RecordKind - what the outputs call its record
#   SourceKey  - of one in a registry hive, its key, which Source names
#   Via        - what Details says of the value: nothing but the path ties it
#   Fields     - the fields a row can take, Amcache's and the ShimCache's as in
#                $ToolCsvForms, MUICache's as its values' names end
#   Grade, RestsOn - of the rule, for the overview
$FileValueSources = @(
    @{ Name = 'Amcache'; RecordKind = 'Amcache file entry'; SourceKey = ''; Via = 'Amcache, by path only'
       Fields = @('SHA1', 'OriginalFileName'); Grade = 'inferred'; RestsOn = 'knowledge base' }
    @{ Name = 'ShimCache'; RecordKind = 'ShimCache entry'; SourceKey = 'AppCompatCache'; Via = 'ShimCache, by path only'
       Fields = @('LastModifiedTimeUTC'); Grade = 'inferred'; RestsOn = 'knowledge base' }
    @{ Name = 'MUICache'; RecordKind = 'MUICache value'; SourceKey = 'MuiCache'; Via = 'MUICache, by path only'
       Fields = @('FriendlyAppName', 'ApplicationCompany'); Grade = 'inferred'; RestsOn = 'knowledge base' }
)
# The first bytes of a file that Amcache's SHA-1 is of (there, inferred): of a
# larger file it is no hash of the file, and is not given.
$AmcacheHashedBytes = 31457280
# The sources of the programs that no other row names (Invoke-UnnamedProgram),
# in the order Named by gives them. What each shows: the knowledge base,
# inferred. RecentFileCache's times: none is held there.
#   Name       - the source
#   RecordKind - what its record is called; Amcache's makes a row
#   SourceKey  - as in $FileValueSources
#   ByWords    - how the time by which the file was there bounds it: of
#                Amcache and MUICache the last write of the key, of the ShimCache
#                that of the cache's
#   Action, TimeField, Caveat - of Amcache's rows: the kind of action, the field
#                that dates it ($TimeFields), and what every such row says
$ProgramSources = @(
    @{ Name = 'Amcache'; RecordKind = 'Amcache file entry'; SourceKey = ''; ByWords = 'up to'
       Action = 'file recorded in Amcache'; TimeField = 'KeyLastWriteTimestamp'
       Caveat = 'no run shown: the file was there at some time up to this one' }
    @{ Name = 'ShimCache'; RecordKind = 'ShimCache entry'; SourceKey = 'AppCompatCache'; ByWords = 'before'; Action = ''; TimeField = ''; Caveat = '' }
    @{ Name = 'MUICache'; RecordKind = 'MUICache value'; SourceKey = 'MuiCache'; ByWords = 'up to'; Action = ''; TimeField = ''; Caveat = '' }
    @{ Name = 'RecentFileCache'; RecordKind = 'RecentFileCache entry'; SourceKey = ''; ByWords = ''; Action = ''; TimeField = ''; Caveat = '' }
)
# How many other entries of its hive, within 1 s, make an Amcache entry's time
# one that is tied to no run (there, inferred).
$AmcacheWrittenTogether = 20
# On a row or a line of a program whose file name another record gives with no folder.
$NamedAloneCaveat = 'another record gives a program of this file name with no folder: it can be this one'
# What comes of an entry of those sources, each of one: Fate, as the code calls
# it; Words, the run log's; Note, the caveat of a line that is there for its case
# indicator alone, '' where none is.
$ProgramEntryFates = @(
    @{ Fate = 'row'; Words = 'made a row'; Note = 'here for its match alone: a value it matched is on no row' }
    @{ Fate = 'line'; Words = 'in the programs output'; Note = '' }
    @{ Fate = 'named'; Words = 'of a program that a row names'; Note = 'here for its match alone: other records name the program, and a value it matched is on no row' }
    @{ Fate = 'library'; Words = 'a .dll or .sys file'; Note = 'here for its match alone: a .dll or .sys file' }
    @{ Fate = 'no file'; Words = 'no path, or a packaged app''s text'; Note = 'here for its match alone: no path recorded' }
    @{ Fate = 'repeated'; Words = 'the same entry held again'; Note = '' }
)
# The fields that hold the path of the program a row is of, by kind of record:
# the first of them a record has.
$ProgramPathFields = @{
    'Security 4688' = @('NewProcessName'); 'Sysmon 1' = @('Image'); 'Prefetch run' = @('FullPath'); 'BAM value' = @('ValueName')
    'UserAssist value' = @('Program'); 'RecentApps entry' = @('Program', 'AppPath')
    'SRUM use in a period' = @('Program')
}

# Change 1-host-facts.
# The first build of Windows 11, whose ProductName says Windows 10 (the
# knowledge base, inferred: 22000 is Windows 11 21H2).
$FirstWindows11Build = 22000
# What each fact is called where no control set can be read, or no hive.
$HostFactLabels = @('Host name', 'Host release', 'Host zone', 'Host role', 'Host domain', 'Host Entra ID', 'Host MDM', 'Host addresses', 'Host MAC addresses')
# What a fact's Short says where it is not determined.
$HostFactNotDetermined = 'not determined'
# Change d-panes: those the display shows, in its order, each to its label there.
$DisplayHostLabels = [ordered]@{
    'Host name' = 'Name'; 'Host release' = 'Release'; 'Host role' = 'Role'; 'Host zone' = 'Time zone'; 'Host domain' = 'Domain'
    'Host Entra ID' = 'Entra ID'; 'Host MDM' = 'MDM'; 'Host addresses' = 'Addresses'; 'Host MAC addresses' = 'MAC'
}
# The services a host is enrolled in device management with, by the ProviderID
# an enrolment's key has (the knowledge base, inferred): what an
# output calls it. Any other is called by its ProviderID.
$ManagementServices = @{
    'MS DM Server'      = 'Microsoft Intune'
    'MAM SyncML Server' = 'MAM SyncML Server (apps alone)'   # by its name it manages apps, not the host
}
# The ProviderID of entries that Windows 11 25H2 has of its own on a clean
# install, on a host no service manages (a finding of the project's, not yet
# reviewed by the knowledge base): none is an enrolment where it names no user.
$WindowsOwnEnrolments = @('Cloud Authority', 'Deploy Authority', 'Local Authority')
# How the name begins that stands in an enrolment where no user made it.
$EnrolmentPlaceholder = 'fooUser@'
# The network adapter class, whose entries tell a physical adapter from a virtual one.
$AdapterClass = '{4d36e972-e325-11ce-bfc1-08002be10318}'

# How many days, up to that of the last event record read, the days with a logon are
# counted over, and how many accounts the display and the overview show of them.
$LogonDaysCounted = 30
$LogonAccountsShown = 3
# What an account's own logon at the host has in its Security 4624 (inferred):
# this LogonProcessName, whole, its closing space included, and a TargetUserSid
# that begins as one of these, the second a Microsoft Entra account's.
$OwnLogonProcess = 'User32 '
$OwnLogonSidBeginnings = @('S-1-5-21-', 'S-1-12-1-')
# The account that Windows' setup makes for the first start: the end of its SID
# and its name. Its logons are set-up, no use of the host.
$SetupAccount = @{ SidEnd = '-1000'; Name = 'defaultuser0' }

# Stage 2: 2-row-values/reading
# The releases a run can read: those the knowledge base was asked for the
# zones of times on, one by one. A host's release, where
# determined, is written as here. Where it is not, a time field counts as UTC,
# and a trace held on some releases as held, only if every one of these is
# among its releases.
$ReadableReleases = @(
    'Windows 7', 'Windows 8', 'Windows 8.1', 'Windows 10 1507', 'Windows 10 1511', 'Windows 10 1607', 'Windows 10 1703'
    'Windows 10 1709', 'Windows 10 1803', 'Windows 10 1809', 'Windows 10 1903', 'Windows 10 1909', 'Windows 10 2004'
    'Windows 10 20H2', 'Windows 10 21H1', 'Windows 10 21H2', 'Windows 10 22H2', 'Windows 11 21H2', 'Windows 11 22H2'
    'Windows 11 23H2', 'Windows 11 24H2', 'Windows 11 25H2', 'Windows 11 26H1', 'Windows 11 26H2'
    'Windows Server 2008 R2', 'Windows Server 2012', 'Windows Server 2012 R2', 'Windows Server 2016'
    'Windows Server 2019', 'Windows Server 2022', 'Windows Server 2025'
)
# The releases on which a 4688 whose Target is set is shown to name, as its
# Subject, whoever started the process, where the Subject is in its creator's
# session (the knowledge base, inferred: shown on Windows 10 20H2,
# Windows 11 25H2 and Windows Server 2019, carried to the others here; not
# known on an earlier release).
$CreatorSubjectReleases = @(
    'Windows 10 20H2', 'Windows 10 21H1', 'Windows 10 21H2', 'Windows 10 22H2', 'Windows 11 21H2', 'Windows 11 22H2'
    'Windows 11 23H2', 'Windows 11 24H2', 'Windows 11 25H2', 'Windows 11 26H1', 'Windows 11 26H2'
    'Windows Server 2019', 'Windows Server 2022', 'Windows Server 2025'
)

# Stage 2: 2-joins/clock
# How far behind any record numbered before it in its log a record's time can
# be with no recorded step of the clock between them: up to 202 seconds, at a
# server's start after a crash, in ten collections (noctuary's finding, not
# yet decided by the knowledge base).
$LogOrderToleranceSeconds = 300
# The record the event log writes as it starts can be numbered before those of
# the stop it follows, hours earlier where the host was off (the knowledge
# base, inferred): nothing after it is held to its time, and its
# place is by the start of the host, at most $LogOrderToleranceSeconds before
# it (up to 297 seconds: noctuary's finding, as above).
$NumberedBeforeOlder = @('EventLog 6005')
# How far apart two times read off the clock in one act can be.
$SameActSeconds = 60
# How far apart two records of one resume can be: the most its records' ties
# by time allow between Kernel-General 1 and Power-Troubleshooter 1.
$SameResumeSeconds = 10
# From how many seconds on a span whose two times, taken from each other, do
# not give its Duration says that the clock was changed inside it.
$ClockChangedSeconds = 60
# A record written after a step of the clock can be stamped less than this
# before the time the clock went on from: up to 0.014 seconds in ten
# collections (as above).
$StepStampSeconds = 1
# From how many seconds on a step back of the clock puts a caveat on the rows
# that so stand too late (Invoke-SetBackCaveat). At an hour a row is far enough
# from its place to mislead; one server's clock was set back by 1 to 20 minutes
# about 100 times, which would put it on rows that are not (our own choice).
$LeastSetBackSeconds = 3600
# How far apart, in seconds and as written, two records of one log file with one
# logon ID can be and still be of one action where the boot of neither is known:
# our own choice (ADR 0012, "Order and distance").
$UnknownBootSeconds = 2

# Stage 2: 2-joins/pairing

# Stage 2: 2-joins/engine
# The kinds of record that are at one of several kinds of action and do not say
# at which: each goes to the nearest of Actions its join rules tie it to, and to
# neither of two equally near. One that goes to none shows the action Otherwise.
#   A BAM value is at a program's start or at its exit (the knowledge base,
#   inferred).
#   A launch asked for in the shell is beside the program's start, or shows only
#   that it was asked for (there, inferred). A shortcut's value is tied to
#   no start itself, and goes with the launch that was made through it.
# The kinds choose in this order, each by the events and the first record of an
# action, never by one another. Those of one Otherwise that a join rule ties as
# that action choose as one: a launch that both keys of a user's hive hold.
$EitherActionRecords = @(
    @{ RecordKind = 'BAM value'; Actions = @('process created', 'process exited'); Otherwise = 'program running'; Grade = 'inferred'
       RestsOn = 'the record that shows the action' }
    @{ RecordKind = 'UserAssist value'; Actions = @('process created'); Otherwise = 'program launch asked for'; Grade = 'inferred'
       RestsOn = 'the record that shows the action' }
    @{ RecordKind = 'RecentApps entry'; Actions = @('process created'); Otherwise = 'program launch asked for'; Grade = 'inferred'
       RestsOn = 'the record that shows the action' }
    @{ RecordKind = 'UserAssist shortcut'; Actions = @('process created'); Otherwise = 'program launch asked for'; Grade = 'inferred'
       RestsOn = 'the record that shows the action' }
)

# Stage 2: 2-joins/rows

# Stage 2: 2-cross-references
# What the row of a task's run, or of a task that did not start, takes from the
# task's creation or last change is marked by.
$TaskChangeVia = 'task creation or change'

# Stage 2: 2-host

# Stage 2: 2-logon-sessions/sessions

# Stage 2: 2-logon-sessions/accounts
# Whose account an action is put down to where the owner's decision says it,
# not an acting role: the account in Field, of the RecordKind record, for
# Action and every narrower kind. RequesterField: the account that asked for
# it, for Details; '' for none. SidBegins: the row holds only for an account
# whose SID begins with one of these; none for any. DecidedBy: by whom, and
# when.
$AttributionFields = @(
    @{ Action = 'logon'; RecordKind = 'Security 4624'; Field = 'TargetUserName'; RequesterField = 'SubjectUserName'; SidBegins = @(); DecidedBy = 'owner 2026-12-21' }
    @{ Action = 'logoff'; RecordKind = 'Security 4634'; Field = 'TargetUserName'; RequesterField = ''; SidBegins = @(); DecidedBy = 'owner 2026-12-21' }
    @{ Action = 'logoff'; RecordKind = 'Security 4647'; Field = 'TargetUserName'; RequesterField = ''; SidBegins = @(); DecidedBy = 'owner 2026-12-21' }
    @{ Action = 'remote desktop session reconnected'; RecordKind = 'Security 4778'; Field = 'AccountName'; RequesterField = ''; SidBegins = @(); DecidedBy = 'owner 2026-12-21' }
    @{ Action = 'remote desktop session disconnected'; RecordKind = 'Security 4779'; Field = 'AccountName'; RequesterField = ''; SidBegins = @(); DecidedBy = 'owner 2026-12-21' }
    @{ Action = 'console session switched back to'; RecordKind = 'Security 4778'; Field = 'AccountName'; RequesterField = ''; SidBegins = @(); DecidedBy = 'owner 2026-12-21' }
    @{ Action = 'console session switched away from'; RecordKind = 'Security 4779'; Field = 'AccountName'; RequesterField = ''; SidBegins = @(); DecidedBy = 'owner 2026-12-21' }
    @{ Action = 'special privileges assigned to a System logon'; RecordKind = 'Security 4672 where SubjectUserSid is S-1-5-18'; Field = 'SubjectUserName'; RequesterField = ''; SidBegins = @(); DecidedBy = 'owner 2026-12-22' }
    # A use is put down to the account SRUM says the program ran as, where that
    # is a user's; any other names nobody ($NotDeterminedActions).
    @{ Action = 'program used in a period'; RecordKind = 'SRUM use in a period'; Field = 'Sid'; RequesterField = ''; SidBegins = @('S-1-5-21-', 'S-1-12-1-'); DecidedBy = 'ADR 0011' }
    @{ Action = 'program used in a period'; RecordKind = 'SRUM use by file name'; Field = 'Sid'; RequesterField = ''; SidBegins = @('S-1-5-21-', 'S-1-12-1-'); DecidedBy = 'ADR 0011' }
)
# Kinds of action, with every narrower one, that are never put down to who was
# active then (ADR 0011). A service's start and a driver's load are put down to
# whoever set that up, and no tie to it is built yet; the end of a service, to
# nobody its records do not name. The others the system may have done by
# itself, a task's update, a service's start type and an installation among
# them; any other act that installs, creates, changes or deletes something is
# not. Note: why, for Attribution.
$NotDeterminedActions = @(
    @{ Action = 'service started'; Note = 'who installed or last changed the service is not tied to its start'; DecidedBy = 'owner 2026-12-22' }
    @{ Action = 'service connect timed out'; Note = 'who installed or last changed the service is not tied to its start'; DecidedBy = 'ADR 0011' }
    @{ Action = 'service stopped'; Note = 'the records do not show who or what stopped the service'; DecidedBy = 'owner 2026-12-22' }
    @{ Action = 'service state changed'; Note = 'the records do not show who or what changed the service''s state'; DecidedBy = 'ADR 0011' }
    @{ Action = 'service terminated unexpectedly'; Note = 'the records do not show who or what ended the service'; DecidedBy = 'ADR 0011' }
    @{ Action = 'driver loaded'; Note = 'who installed the driver is not tied to its load'; DecidedBy = 'ADR 0011' }
    @{ Action = 'command opened from the Run box'; Note = 'the input does not show whose hive holds it'; DecidedBy = 'ADR 0012' }
    @{ Action = 'WMI provider started'; Note = 'whether a person''s act was behind it is not known'; DecidedBy = 'ADR 0011' }
    @{ Action = 'PowerShell provider state changed'; Note = 'whether a person''s act was behind it is not known'; DecidedBy = 'ADR 0011' }
    @{ Action = 'PowerShell engine started'; Note = 'whether a person''s act was behind it is not known'; DecidedBy = 'ADR 0011' }
    @{ Action = 'PowerShell engine stopped'; Note = 'whether a person''s act was behind it is not known'; DecidedBy = 'ADR 0011' }
    @{ Action = 'PowerShell runspace created'; Note = 'whether a person''s act was behind it is not known'; DecidedBy = 'ADR 0011' }
    @{ Action = 'PowerShell runspace pool created'; Note = 'whether a person''s act was behind it is not known'; DecidedBy = 'ADR 0011' }
    @{ Action = 'PowerShell runspace state changed'; Note = 'whether a person''s act was behind it is not known'; DecidedBy = 'ADR 0011' }
    @{ Action = 'Windows error report created'; Note = 'whether a person''s act was behind it is not known'; DecidedBy = 'ADR 0011' }
    @{ Action = 'application error'; Note = 'whether a person''s act was behind it is not known'; DecidedBy = 'ADR 0011' }
    @{ Action = 'application hang'; Note = 'whether a person''s act was behind it is not known'; DecidedBy = 'ADR 0011' }
    @{ Action = 'antimalware scan started'; Note = 'whether a person''s act was behind it is not known'; DecidedBy = 'ADR 0011' }
    @{ Action = 'antimalware scan finished'; Note = 'whether a person''s act was behind it is not known'; DecidedBy = 'ADR 0011' }
    @{ Action = 'antimalware scan stopped'; Note = 'whether a person''s act was behind it is not known'; DecidedBy = 'ADR 0011' }
    @{ Action = 'antimalware scan failed'; Note = 'whether a person''s act was behind it is not known'; DecidedBy = 'ADR 0011' }
    @{ Action = 'antimalware definitions load failed'; Note = 'whether a person''s act was behind it is not known'; DecidedBy = 'ADR 0011' }
    @{ Action = 'antimalware engine update failed'; Note = 'whether a person''s act was behind it is not known'; DecidedBy = 'ADR 0011' }
    @{ Action = 'security intelligence update failed'; Note = 'whether a person''s act was behind it is not known'; DecidedBy = 'ADR 0011' }
    @{ Action = 'real-time protection feature failed'; Note = 'whether a person''s act was behind it is not known'; DecidedBy = 'ADR 0011' }
    @{ Action = 'malware detected'; Note = 'whether a person''s act was behind it is not known'; DecidedBy = 'ADR 0011' }
    @{ Action = 'malware action taken'; Note = 'whether a person''s act was behind it is not known'; DecidedBy = 'ADR 0011' }
    @{ Action = 'malware history deleted'; Note = 'whether a person''s act was behind it is not known'; DecidedBy = 'ADR 0011' }
    @{ Action = 'malware action failed'; Note = 'whether a person''s act was behind it is not known'; DecidedBy = 'ADR 0011' }
    @{ Action = 'suspicious behaviour detected'; Note = 'whether a person''s act was behind it is not known'; DecidedBy = 'ADR 0011' }
    @{ Action = 'WinRM operation failed'; Note = 'whether a person''s act was behind it is not known'; DecidedBy = 'ADR 0011' }
    @{ Action = 'WinRM connection failed'; Note = 'whether a person''s act was behind it is not known'; DecidedBy = 'ADR 0011' }
    @{ Action = 'system time adjusted to time zone'; Note = 'whether a person''s act was behind it is not known'; DecidedBy = 'ADR 0011' }
    @{ Action = 'system time synchronised with hardware clock'; Note = 'whether a person''s act was behind it is not known'; DecidedBy = 'ADR 0011' }
    @{ Action = 'time zone bias changed'; Note = 'whether a person''s act was behind it is not known'; DecidedBy = 'ADR 0011' }
    @{ Action = 'wireless association started'; Note = 'whether a person''s act was behind it is not known'; DecidedBy = 'ADR 0011' }
    @{ Action = 'wireless network connected'; Note = 'whether a person''s act was behind it is not known'; DecidedBy = 'ADR 0011' }
    @{ Action = 'wireless network connection failed'; Note = 'whether a person''s act was behind it is not known'; DecidedBy = 'ADR 0011' }
    @{ Action = 'wireless network disconnected'; Note = 'whether a person''s act was behind it is not known'; DecidedBy = 'ADR 0011' }
    @{ Action = 'operating system stopped uncleanly'; Note = 'whether a person''s act was behind it is not known'; DecidedBy = 'ADR 0011' }
    @{ Action = 'restart after unexpected shutdown'; Note = 'whether a person''s act was behind it is not known'; DecidedBy = 'ADR 0011' }
    @{ Action = 'scheduled task not started'; Note = 'whether a person''s act was behind it is not known'; DecidedBy = 'ADR 0011' }
    @{ Action = 'scheduled task updated'; Note = 'whether a person''s act was behind it is not known'; DecidedBy = 'owner 2026-12-22' }
    @{ Action = 'service start type changed'; Note = 'whether a person''s act was behind it is not known'; DecidedBy = 'owner 2026-12-22' }
    @{ Action = 'software installation finished'; Note = 'whether a person''s act was behind it is not known'; DecidedBy = 'owner 2026-12-22' }
    @{ Action = 'software update installed'; Note = 'whether a person''s act was behind it is not known'; DecidedBy = 'ADR 0011' }
    @{ Action = 'program used in a period'; Note = 'whether a person''s act was behind it is not known'; DecidedBy = 'ADR 0011' }
    @{ Action = 'file recorded in Amcache'; Note = 'Amcache does not show whose the file was'; DecidedBy = 'ADR 0012' }
)
# A row whose records name nobody as acting, and every account they do name is
# one of Windows' own, is put down to nobody either (ADR 0011). The accounts are
# those of $FieldRoles, in any part, bar $ServiceAccountFields: the service a
# ticket is for and the account an installed service is to run as are neither
# who acted nor whose the action was. With them the accounts below, whose part
# in the action is not held: Field, in the Form of $FieldRoles, of RecordKinds.
$ServiceAccountFields = @('ServiceAccount', 'ServiceName', 'ServiceSid')
$GivenAccounts = @(
    @{ Field = 'Header/UserId'; Form = 'SID'; RecordKinds = @('Kernel-General 1'); DecidedBy = 'ADR 0011' }
    @{ Field = 'Operation_TemporaryEssStarted/User'; Form = 'qualified name'; RecordKinds = @('WMI-Activity 5860'); DecidedBy = 'ADR 0011' }
    @{ Field = 'Sid'; Form = 'SID'; RecordKinds = @('SRUM application timeline row'); DecidedBy = 'ADR 0011' }
    @{ Field = 'User'; Form = 'qualified name'; DecidedBy = 'ADR 0011'; RecordKinds = @(
        'Defender 1000', 'Defender 1001', 'Defender 1002', 'Defender 1005', 'Defender 1006', 'Defender 1007', 'Defender 1008', 'Defender 1010'
        'Defender 1013', 'Defender 2003', 'Sysmon 3', 'Sysmon 5'
    ) }
    @{ Field = 'UserContext'; Form = 'qualified name'; RecordKinds = @('TaskScheduler 106'); DecidedBy = 'ADR 0011' }
    @{ Field = 'UserName'; Form = 'qualified name'; RecordKinds = @('TaskScheduler 140'); DecidedBy = 'ADR 0011' }
)
# Defender's settings, among the values a 5007 says were changed: such a change
# is an act, left to who was active then; that of any other value, which Defender
# may have written by itself, is put down to nobody (ADR 0011). Name: the value's,
# whole, in any case, or, where Test is 'below', that of a key above it.
$DefenderSettings = @(
    @{ Test = 'below'; Name = 'Exclusions'; Grade = 'opinion'; RestsOn = 'knowledge base' }
    @{ Test = 'equals'; Name = 'DisableAntiSpyware'; Grade = 'opinion'; RestsOn = 'knowledge base' }
    @{ Test = 'equals'; Name = 'DisableRemovableDriveScanning'; Grade = 'opinion'; RestsOn = 'knowledge base' }
    @{ Test = 'equals'; Name = 'DisableScanningMappedNetworkDrivesForFullScan'; Grade = 'opinion'; RestsOn = 'knowledge base' }
    @{ Test = 'equals'; Name = 'DisableBlockAtFirstSeen'; Grade = 'opinion'; RestsOn = 'knowledge base' }
    @{ Test = 'equals'; Name = 'DisableAutoExclusions'; Grade = 'opinion'; RestsOn = 'knowledge base' }
    @{ Test = 'equals'; Name = 'SpyNetReporting'; Grade = 'opinion'; RestsOn = 'knowledge base' }
    @{ Test = 'equals'; Name = 'SubmitSamplesConsent'; Grade = 'opinion'; RestsOn = 'knowledge base' }
    @{ Test = 'equals'; Name = 'PUAProtection'; Grade = 'opinion'; RestsOn = 'knowledge base' }
    @{ Test = 'equals'; Name = 'DisableRealtimeMonitoring'; Grade = 'inferred'; RestsOn = 'knowledge base' }
    @{ Test = 'equals'; Name = 'TamperProtection'; Grade = 'inferred'; RestsOn = 'knowledge base' }
)

# Stage 2: 2-active-windows/windows
# Windows' own accounts, by SID: a logon session of one opens no active window
# (the owner, 2026-12-22), so none is put forward for what another record shows.
# Never by name: that of an account that ends in $ can be a person's making.
# A service's own account is one of them, the OpenSSH server's too.
# Name, '' where it is not one account's: what Account gives for a record that
# holds the SID alone, whatever a logon session names it, and by what a record
# that gives the name alone is told to be of it (src\RowAttribution.cs).
# Caveat: what a row dropped as noise by such a SID says of the knowledge it
# rests on, '' where that is settled.
$WindowsOwnSids = @(
    @{ Test = 'equals'; Sid = 'S-1-5-18'; Name = 'SYSTEM'; Caveat = ''; Grade = 'documented'; RestsOn = 'knowledge base' }
    @{ Test = 'equals'; Sid = 'S-1-5-19'; Name = 'LOCAL SERVICE'; Caveat = ''; Grade = 'documented'; RestsOn = 'knowledge base' }
    @{ Test = 'equals'; Sid = 'S-1-5-20'; Name = 'NETWORK SERVICE'; Caveat = ''; Grade = 'documented'; RestsOn = 'knowledge base' }
    @{ Test = 'equals'; Sid = 'S-1-5-7'; Name = 'ANONYMOUS LOGON'; Caveat = ''; Grade = 'documented'; RestsOn = 'knowledge base' }
    @{ Test = 'begins with'; Sid = 'S-1-5-80-'; Name = ''; Caveat = ''; Grade = 'documented'; RestsOn = 'knowledge base' } # a service's virtual account
    @{ Test = 'begins with'; Sid = 'S-1-5-82-'; Name = ''; Caveat = ''; Grade = 'research'; RestsOn = 'knowledge base' } # an IIS application pool's
    @{ Test = 'begins with'; Sid = 'S-1-5-83-'; Name = ''; Caveat = ''; Grade = 'research'; RestsOn = 'knowledge base' } # a virtual machine's
    @{ Test = 'begins with'; Sid = 'S-1-5-90-'; Name = ''; Caveat = ''; Grade = 'research'; RestsOn = 'knowledge base' } # DWM-n, the window manager's
    @{ Test = 'begins with'; Sid = 'S-1-5-96-'; Name = ''; Caveat = 'the kind of SID of UMFD-n is inferred by the knowledge base'; Grade = 'inferred'; RestsOn = 'knowledge base' } # UMFD-n, the font driver host's
    @{ Test = 'begins with'; Sid = 'S-1-5-111-3847866527-469524349-687026318-516638107-1125189541-'; Name = ''; Caveat = 'the kind of SID of the OpenSSH server''s own accounts is inferred by the knowledge base'; Grade = 'inferred'; RestsOn = 'knowledge base' } # the OpenSSH server's, one a connection
)

# What rests on the knowledge base at a later commit than
# $KnowledgePointInTime: the run log and the overview name each (ADR 0006).
# Commit; Of: what rests on it. None now.
$LaterKnowledge = @()

# The rows of the knowledge tables that no table script makes, written by hand
# in those tables' forms, by table: those of SRUM, the Run box (RunMRU) and
# Amcache; a join rule, which says why itself; and the tie of a logoff to its
# logon of types 2, 7, 10 and 11, which is noctuary's own choice (the owner,
# 2026-12-28). The first three by hand, because for them the table scripts read the answers on events, Prefetch, BAM and the
# shell's launches alone, and because the knowledge base ties no action to
# AppTimelineProvider's or Amcache's entries and gives a Run box command no
# time of its own. What they hold is the knowledge base's at
# $KnowledgePointInTime, read against it again at each move. They are put after
# the knowledge file's own as it is read, once, so that every step and every
# check of the tables has them as it has the others.
$HandHeldTables = @{
    # Interactive, unlock, remote interactive and cached interactive logons. The
    # logoff of a cached interactive one (11) can give 2.
    RecordKinds = @(
        @{ Name = 'Security 4624 type 2, 7, 10 or 11'; Provider = 'Microsoft-Windows-Security-Auditing'; EventId = 4624; FieldsHeld = $true; Logs = @('Security'); Grade = 'none'; RestsOn = 'the event' }
        @{ Name = 'Security 4634 type 2, 7, 10 or 11'; Provider = 'Microsoft-Windows-Security-Auditing'; EventId = 4634; FieldsHeld = $true; Logs = @('Security'); Grade = 'none'; RestsOn = 'the event' }
    )
    RecordKindTests = @(
        @{ RecordKind = 'Security 4624 type 2, 7, 10 or 11'; Field = 'LogonType'; Test = 'in'; Values = @('2', '7', '10', '11'); AnyCase = $false; Grade = 'documented'; RestsOn = 'what the code means' }
        @{ RecordKind = 'Security 4634 type 2, 7, 10 or 11'; Field = 'LogonType'; Test = 'in'; Values = @('2', '7', '10', '11'); AnyCase = $false; Grade = 'documented'; RestsOn = 'what the code means' }
    )
    TakenInRules = @(
        @{ Name = 'logoff (Security 4634), part of interactive, unlock, remote interactive or cached interactive logon'; Action = 'logon'; RightAction = 'logoff'
           LeftKind = 'Security 4624 type 2, 7, 10 or 11'; LeftField = 'TargetLogonId'; LeftTime = 'TimeCreated'
           RightKind = 'Security 4634 type 2, 7, 10 or 11'; RightField = 'TargetLogonId'; RightTime = 'TimeCreated'
           Basis = 'identifier'; Identifier = 'logon ID'; Compare = 'number'; Order = 'left first'; Choice = 'nearest'
           WindowSeconds = -1; SameBoot = $true; Between = @()
           AlsoEqual = @(); NotDiffering = @(); OtherHostIn = ''
           WindowsPrograms = @(); ProgramField = ''
           Roles = @(); Releases = @(); First = ''; FirstOf = @()
           Via = $LogonSessionEndedVia; Brings = @('TimeCreated'); Onward = $false; Grade = 'inferred'; RestsOn = 'the tie to the record that is part of the action' }
    )
    OtherRecordKinds = @(
        @{ Name = 'SRUM use in a period'; Tool = 'SrumECmd'; Table = 'AppResourceUseInfo'; Grade = 'none'; RestsOn = 'the record in the tool''s output' }
        @{ Name = 'SRUM use by file name'; Tool = 'SrumECmd'; Table = 'AppTimelineProvider'; Grade = 'none'; RestsOn = 'the record in the tool''s output' }
        @{ Name = 'RunMRU key'; Tool = 'RECmd'; Table = 'RunMRU'; Grade = 'none'; RestsOn = 'the record in the tool''s output' }
        # The older tables' too.
        @{ Name = 'Amcache file entry'; Tool = 'AmcacheParser'; Table = 'unassociated files'; Grade = 'none'; RestsOn = 'the record in the tool''s output' }
    )
    TimeFields = @(
        @{ RecordKind = 'SRUM use in a period'; Field = 'Timestamp'; Verdict = 'shown'; Releases = @('Windows 10 1511', 'Windows 10 1607', 'Windows 10 1709', 'Windows 10 1803', 'Windows 10 1809', 'Windows 10 21H2', 'Windows 11 21H2', 'Windows 11 22H2', 'Windows 11 25H2', 'Windows Server 2022'); Grade = 'inferred'; RestsOn = 'the zone of the field' }
        @{ RecordKind = 'SRUM use in a period'; Field = 'Timestamp'; Verdict = 'interpolated'; Releases = @('Windows 10 1703', 'Windows 10 1903', 'Windows 10 1909', 'Windows 10 2004', 'Windows 10 20H2', 'Windows 10 21H1', 'Windows 10 22H2', 'Windows 11 23H2', 'Windows 11 24H2'); Grade = 'inferred'; RestsOn = 'the zone of the field' }
        # The weakest grade of its releases: on Windows Server 2016 and 2019 an opinion, on the others inferred.
        @{ RecordKind = 'SRUM use in a period'; Field = 'Timestamp'; Verdict = 'extrapolated'; Releases = @('Windows 11 26H1', 'Windows 11 26H2', 'Windows Server 2016', 'Windows Server 2019', 'Windows Server 2025'); Grade = 'opinion'; RestsOn = 'the zone of the field' }
        @{ RecordKind = 'SRUM use by file name'; Field = 'EndTime'; Verdict = 'shown'; Releases = @('Windows 10 1709', 'Windows 10 1803', 'Windows 10 1809', 'Windows 10 21H1', 'Windows 10 21H2', 'Windows 11 22H2', 'Windows 11 25H2'); Grade = 'inferred'; RestsOn = 'the zone of the field' }
        @{ RecordKind = 'SRUM use by file name'; Field = 'EndTime'; Verdict = 'interpolated'; Releases = @('Windows 10 1903', 'Windows 10 1909', 'Windows 10 2004', 'Windows 10 20H2', 'Windows 10 22H2', 'Windows 11 21H2', 'Windows 11 23H2', 'Windows 11 24H2'); Grade = 'inferred'; RestsOn = 'the zone of the field' }
        @{ RecordKind = 'SRUM use by file name'; Field = 'EndTime'; Verdict = 'extrapolated'; Releases = @('Windows 11 26H1', 'Windows 11 26H2'); Grade = 'inferred'; RestsOn = 'the zone of the field' }
        @{ RecordKind = 'RunMRU key'; Field = 'LastWriteTimestamp'; Verdict = 'shown'; Releases = @('Windows 7', 'Windows 8', 'Windows 10 1607', 'Windows 10 1803', 'Windows Server 2016'); Grade = 'research'; RestsOn = 'the zone of the field' }
        @{ RecordKind = 'RunMRU key'; Field = 'LastWriteTimestamp'; Verdict = 'interpolated'; Releases = @('Windows 8.1', 'Windows 10 1507', 'Windows 10 1511', 'Windows 10 1703', 'Windows 10 1709', 'Windows Server 2008 R2', 'Windows Server 2012', 'Windows Server 2012 R2'); Grade = 'research'; RestsOn = 'the zone of the field' }
        @{ RecordKind = 'RunMRU key'; Field = 'LastWriteTimestamp'; Verdict = 'extrapolated'; Releases = @('Windows 10 1809', 'Windows 10 1903', 'Windows 10 1909', 'Windows 10 2004', 'Windows 10 20H2', 'Windows 10 21H1', 'Windows 10 21H2', 'Windows 10 22H2', 'Windows 11 21H2', 'Windows 11 22H2', 'Windows 11 23H2', 'Windows 11 24H2', 'Windows 11 25H2', 'Windows 11 26H1', 'Windows 11 26H2', 'Windows Server 2019', 'Windows Server 2022', 'Windows Server 2025'); Grade = 'research'; RestsOn = 'the zone of the field' }
        # The last write of any registry key; both of AmcacheParser's columns for it.
        @{ RecordKind = 'Amcache file entry'; Field = 'KeyLastWriteTimestamp'; Verdict = 'shown'; Releases = @('Windows 7', 'Windows 8', 'Windows 10 1607', 'Windows 10 1709', 'Windows 10 1803', 'Windows 10 1809', 'Windows 10 21H2', 'Windows 11 21H2', 'Windows 11 22H2', 'Windows Server 2016'); Grade = 'inferred'; RestsOn = 'the zone of the field' }
        @{ RecordKind = 'Amcache file entry'; Field = 'KeyLastWriteTimestamp'; Verdict = 'interpolated'; Releases = @('Windows 8.1', 'Windows 10 1507', 'Windows 10 1511', 'Windows 10 1703', 'Windows 10 1903', 'Windows 10 1909', 'Windows 10 2004', 'Windows 10 20H2', 'Windows 10 21H1', 'Windows Server 2008 R2', 'Windows Server 2012', 'Windows Server 2012 R2'); Grade = 'inferred'; RestsOn = 'the zone of the field' }
        @{ RecordKind = 'Amcache file entry'; Field = 'KeyLastWriteTimestamp'; Verdict = 'extrapolated'; Releases = @('Windows 10 22H2', 'Windows 11 23H2', 'Windows 11 24H2', 'Windows 11 25H2', 'Windows 11 26H1', 'Windows 11 26H2', 'Windows Server 2019', 'Windows Server 2022', 'Windows Server 2025'); Grade = 'inferred'; RestsOn = 'the zone of the field' }
    )
    ActionKinds = @(
        # Place: from 1001, past those of the knowledge file, which grows.
        @{ Name = 'program used in a period'; Label = 'A program or an app was used in a period'; Place = 1001; Grade = 'none'; RestsOn = 'the name of the action' }
        @{ Name = 'command opened from the Run box'; Label = 'A command was opened from the Run box'; Place = 1002; Grade = 'none'; RestsOn = 'the name of the action' }
        # No action: that a file was there. Its own kind, so that no rule for one takes it.
        @{ Name = 'file recorded in Amcache'; Label = 'A program''s file was recorded in Amcache'; Place = 1003; Grade = 'none'; RestsOn = 'the name of the action' }
    )
    ActionTraces = @(
        @{ Action = 'program used in a period'; RecordKind = 'SRUM use in a period'; Part = 'foundational'; Side = 'local'; TimeField = 'Timestamp'; SeedPlace = 1; OwnTimePlace = 0; Releases = @(); Grade = 'inferred'; RestsOn = 'the record that shows the action' }
        @{ Action = 'program used in a period'; RecordKind = 'SRUM use by file name'; Part = 'foundational'; Side = 'local'; TimeField = 'EndTime'; SeedPlace = 2; OwnTimePlace = 0; Releases = @(); Grade = 'inferred'; RestsOn = 'the record that shows the action' }
        @{ Action = 'command opened from the Run box'; RecordKind = 'RunMRU key'; Part = 'foundational'; Side = 'local'; TimeField = 'LastWriteTimestamp'; SeedPlace = 1; OwnTimePlace = 0; Releases = @(); Grade = 'inferred'; RestsOn = 'the record that shows the action' }
        @{ Action = 'file recorded in Amcache'; RecordKind = 'Amcache file entry'; Part = 'foundational'; Side = 'local'; TimeField = 'KeyLastWriteTimestamp'; SeedPlace = 1; OwnTimePlace = 0; Releases = @(); Grade = 'inferred'; RestsOn = 'the record that shows the action' }
    )
    # A tie the knowledge base gives in words alone: the 1149 goes with the last
    # 261 before it in its log, by the log's own order (Choice). Nothing in the
    # two ties them: EvtxECmd does not write out the header's ActivityID.
    JoinRules = @(
        # Usually, never always.
        @{ Name = 'remote desktop connection accepted, RemoteConnectionManager 261 and RemoteConnectionManager 1149 by record number'; Action = 'remote desktop connection accepted'
           LeftKind = 'RemoteConnectionManager 261'; LeftField = ''; LeftTime = 'TimeCreated'
           RightKind = 'RemoteConnectionManager 1149'; RightField = ''; RightTime = 'TimeCreated'
           Basis = 'time'; Identifier = ''; Compare = 'none'; Order = 'left first'; Choice = 'last by record number'
           BeforeLeftField = ''; NotAcross = ''; WindowSeconds = 60; SameBoot = $false; SameAccount = @()
           SoleCandidate = $false; LeftLogReachesBack = $false
           BothWays = $false; Candidate = $false; ShownOn = @(); Grade = 'inferred'; RestsOn = 'the tie between two records of one action' }
    )
    FieldRoles = @(
        @{ RecordKind = 'SRUM use in a period'; Field = 'Sid'; Party = 'account'; Form = 'SID'; Side = 'runs-as'; OtherHostIn = ''; Grade = 'inferred'; RestsOn = 'whom the field names' }
        @{ RecordKind = 'SRUM use by file name'; Field = 'Sid'; Party = 'account'; Form = 'SID'; Side = 'runs-as'; OtherHostIn = ''; Grade = 'inferred'; RestsOn = 'whom the field names' }
        @{ RecordKind = 'RunMRU key'; Field = 'SID'; Party = 'account'; Form = 'SID'; Side = 'acting'; OtherHostIn = ''; Grade = 'inferred'; RestsOn = 'whom the field names' }
    )
    DescriptorPieces = @(
        @{ Action = 'program used in a period'; Piece = 1; InsteadOfLabel = $true; Text = '{} was used in the period to this time'; FieldPlace = 1; RecordKind = 'SRUM use in a period'; Field = 'ExeInfo'; NoValue = @(); Grade = 'opinion'; RestsOn = 'the phrase of the action' }
        @{ Action = 'program used in a period'; Piece = 2; InsteadOfLabel = $false; Text = ' as {}'; FieldPlace = 1; RecordKind = 'SRUM use in a period'; Field = 'Sid'; NoValue = @(); Grade = 'opinion'; RestsOn = 'the phrase of the action' }
        @{ Action = 'program used in a period'; Piece = 1; InsteadOfLabel = $true; Text = '{} was used in the period to this time'; FieldPlace = 2; RecordKind = 'SRUM use by file name'; Field = 'ExeInfo'; NoValue = @(); Grade = 'opinion'; RestsOn = 'the phrase of the action' }
        @{ Action = 'program used in a period'; Piece = 2; InsteadOfLabel = $false; Text = ' as {}'; FieldPlace = 2; RecordKind = 'SRUM use by file name'; Field = 'Sid'; NoValue = @(); Grade = 'opinion'; RestsOn = 'the phrase of the action' }
        @{ Action = 'command opened from the Run box'; Piece = 1; InsteadOfLabel = $true; Text = '{} was opened from the Run box'; FieldPlace = 1; RecordKind = 'RunMRU key'; Field = 'Command'; NoValue = @(); Grade = 'opinion'; RestsOn = 'the phrase of the action' }
        @{ Action = 'file recorded in Amcache'; Piece = 1; InsteadOfLabel = $true; Text = '{} was recorded in Amcache'; FieldPlace = 1; RecordKind = 'Amcache file entry'; Field = 'FullPath'; NoValue = @(); Grade = 'opinion'; RestsOn = 'the phrase of the action' }
    )
    DetailFields = @(
        @{ Action = 'program used in a period'; RecordKind = 'SRUM use in a period'; Field = 'ExeInfo'; Rank = 1; Grade = 'opinion'; RestsOn = 'the order of the values that matter' }
        @{ Action = 'program used in a period'; RecordKind = 'SRUM use in a period'; Field = 'Sid'; Rank = 2; Grade = 'opinion'; RestsOn = 'the order of the values that matter' }
        @{ Action = 'program used in a period'; RecordKind = 'SRUM use by file name'; Field = 'ExeInfo'; Rank = 1; Grade = 'opinion'; RestsOn = 'the order of the values that matter' }
        @{ Action = 'program used in a period'; RecordKind = 'SRUM use by file name'; Field = 'Sid'; Rank = 2; Grade = 'opinion'; RestsOn = 'the order of the values that matter' }
        # The command, whichever of the record's three fields has it: one the
        # key's last write does not date can be all the row has.
        @{ Action = 'command opened from the Run box'; RecordKind = 'RunMRU key'; Field = 'Command'; Rank = 1; Grade = 'opinion'; RestsOn = 'the order of the values that matter' }
        @{ Action = 'command opened from the Run box'; RecordKind = 'RunMRU key'; Field = 'OtherCommands'; Rank = 2; Grade = 'opinion'; RestsOn = 'the order of the values that matter' }
        @{ Action = 'command opened from the Run box'; RecordKind = 'RunMRU key'; Field = 'CommandsNotOrdered'; Rank = 3; Grade = 'opinion'; RestsOn = 'the order of the values that matter' }
        @{ Action = 'file recorded in Amcache'; RecordKind = 'Amcache file entry'; Field = 'FullPath'; Rank = 1; Grade = 'opinion'; RestsOn = 'the order of the values that matter' }
        @{ Action = 'file recorded in Amcache'; RecordKind = 'Amcache file entry'; Field = 'SHA1'; Rank = 2; Grade = 'opinion'; RestsOn = 'the order of the values that matter' }
        @{ Action = 'file recorded in Amcache'; RecordKind = 'Amcache file entry'; Field = 'SHA1OfFirstBytes'; Rank = 3; Grade = 'opinion'; RestsOn = 'the order of the values that matter' }
        @{ Action = 'file recorded in Amcache'; RecordKind = 'Amcache file entry'; Field = 'OriginalFileName'; Rank = 4; Grade = 'opinion'; RestsOn = 'the order of the values that matter' }
        @{ Action = 'file recorded in Amcache'; RecordKind = 'Amcache file entry'; Field = 'Size'; Rank = 5; Grade = 'opinion'; RestsOn = 'the order of the values that matter' }
        @{ Action = 'file recorded in Amcache'; RecordKind = 'Amcache file entry'; Field = 'ProductName'; Rank = 6; Grade = 'opinion'; RestsOn = 'the order of the values that matter' }
        @{ Action = 'file recorded in Amcache'; RecordKind = 'Amcache file entry'; Field = 'Publisher'; Rank = 7; Grade = 'opinion'; RestsOn = 'the order of the values that matter' }
        @{ Action = 'file recorded in Amcache'; RecordKind = 'Amcache file entry'; Field = 'Version'; Rank = 8; Grade = 'opinion'; RestsOn = 'the order of the values that matter' }
    )
    ActionLevels = @(
        @{ Action = 'program used in a period'; Roles = @(); Criticality = '5 informational'; Grade = 'opinion'; RestsOn = 'knowledge base' }
        @{ Action = 'command opened from the Run box'; Roles = @(); Criticality = '5 informational'; Grade = 'opinion'; RestsOn = 'knowledge base' }
        # None is held.
        @{ Action = 'file recorded in Amcache'; Roles = @(); Criticality = '6 not stated'; Grade = 'none'; RestsOn = 'knowledge base' }
    )
    ProgramFields = @(
        @{ RecordKind = 'SRUM use in a period'; Field = 'Program'; Holds = 'path'; Shows = 'match'
           Where = @(); Grade = 'inferred'; RestsOn = 'knowledge base' }
        @{ RecordKind = 'SRUM use by file name'; Field = 'ExeInfo'; Holds = 'name'; Shows = 'match'
           Where = @(); Grade = 'inferred'; RestsOn = 'knowledge base' }
    )
    # Which uses are ordinary: on a use that is a row of its own alone.
    NoiseRules = @(
        @{ Name = 'listed program of Windows used, by SRUM'; Kinds = @('SRUM use in a period'); Roles = @(); Releases = @()
           Actions = @('program used in a period')
           Clauses = @(
            , @(@{ Field = 'ExeInfo'; Test = 'ends-with'; Values = @(
                '\Microsoft.NET\Framework64\v2.0.50727\dw20.exe',
                '\Microsoft.NET\Framework64\v4.0.30319\ngentask.exe',
                '\Microsoft.NET\Framework\v4.0.30319\ngentask.exe', '\servicing\TrustedInstaller.exe',
                '\System32\AggregatorHost.exe', '\System32\AppHostRegistrationVerifier.exe', '\System32\audiodg.exe',
                '\System32\backgroundTaskHost.exe', '\System32\bdeuisrv.exe', '\System32\ClipUp.exe',
                '\System32\Defrag.exe', '\System32\DeviceCensus.exe', '\System32\disksnapshot.exe',
                '\System32\dmclient.exe', '\System32\drvinst.exe', '\System32\dstokenclean.exe', '\System32\dwm.exe',
                '\System32\dxgiadaptercache.exe', '\System32\fontdrvhost.exe', '\System32\lpremove.exe',
                '\System32\mcbuilder.exe', '\System32\MoUsoCoreWorker.exe', '\System32\MusNotification.exe',
                '\System32\netcfg.exe', '\System32\NetCfgNotifyObjectHost.exe', '\System32\oobe\audit.exe',
                '\System32\oobe\FirstLogonAnim.exe', '\System32\oobe\msoobe.exe', '\System32\oobe\oobeldr.exe',
                '\System32\oobe\UserOOBEBroker.exe', '\System32\oobe\windeploy.exe', '\System32\pcaui.exe',
                '\System32\PickerHost.exe', '\System32\poqexec.exe', '\System32\provtool.exe',
                '\System32\RuntimeBroker.exe', '\System32\ServerManagerLauncher.exe', '\System32\sessionmsg.exe',
                '\System32\SgrmBroker.exe', '\System32\sihost.exe', '\System32\smartscreen.exe', '\System32\smss.exe',
                '\System32\Speech_OneCore\common\SpeechModelDownload.exe', '\System32\SppExtComObj.Exe',
                '\System32\sppsvc.exe', '\System32\SrTasks.exe', '\System32\upfc.exe', '\System32\vds.exe',
                '\System32\vdsldr.exe', '\System32\wbem\unsecapp.exe', '\System32\wbem\WMIADAP.exe',
                '\System32\wimserv.exe', '\System32\wlanext.exe', '\System32\wsqmcons.exe', '\System32\WUDFHost.exe',
                '\SystemApps\Microsoft.LockApp_cw5n1h2txyewy\LockApp.exe',
                '\SystemApps\Microsoft.Windows.StartMenuExperienceHost_cw5n1h2txyewy\StartMenuExperienceHost.exe',
                '\SystemApps\MicrosoftWindows.Client.CBS_cw5n1h2txyewy\SearchHost.exe',
                '\SystemApps\MicrosoftWindows.Client.CBS_cw5n1h2txyewy\TextInputHost.exe',
                '\SystemApps\ShellExperienceHost_cw5n1h2txyewy\ShellExperienceHost.exe',
                '\UUS\amd64\MoUsoCoreWorker.exe') }))
           Words = 'one of 61 programs, by its path in the Windows folder, on a row with no run of it known'
           Caveat = 'that these records are routine is inferred by the knowledge base; SRUM names no parent or command line: a use by an intruder, a file put in the place of the program and an intruder''s code in it look the same'
           Grade = 'inferred'; RestsOn = 'knowledge base' }
        @{ Name = 'csrss.exe, lsass.exe or services.exe used as SYSTEM, by SRUM'; Kinds = @('SRUM use in a period'); Roles = @(); Releases = @()
           Actions = @('program used in a period')
           Clauses = @(
            @(, @{ Field = 'ExeInfo'; Test = 'ends-with'; Values = @('\System32\csrss.exe', '\System32\lsass.exe', '\System32\services.exe') }),
            @(, @{ Field = 'Sid'; Test = 'equals'; Values = @('S-1-5-18') }))
           Words = 'one of the three by its path in the Windows folder, as SYSTEM, on a row with no run of it known'
           Caveat = 'that these records are routine is inferred by the knowledge base; SRUM names no parent or command line: a second copy started as SYSTEM, a file put in its place and an intruder''s code in it, as in a theft of credentials from lsass.exe, look the same'
           Grade = 'inferred'; RestsOn = 'knowledge base' }
        @{ Name = 'svchost.exe used, by SRUM'; Kinds = @('SRUM use in a period'); Roles = @(); Releases = @()
           Actions = @('program used in a period')
           Clauses = @(
            , @(@{ Field = 'ExeInfo'; Test = 'ends-with'; Values = @(
                '\System32\svchost.exe', '\System32\svchost.exe [AarSvcGroup]', '\System32\svchost.exe [appmodel]',
                '\System32\svchost.exe [AppReadiness]', '\System32\svchost.exe [AssignedAccessManagerSvc]',
                '\System32\svchost.exe [autoTimeSvc]', '\System32\svchost.exe [AxInstSVGroup]',
                '\System32\svchost.exe [BcastDVRUserService]', '\System32\svchost.exe [BthAppGroup]',
                '\System32\svchost.exe [bthaudiosvc]', '\System32\svchost.exe [Camera]',
                '\System32\svchost.exe [CameraMonitor]', '\System32\svchost.exe [ClipboardSvcGroup]',
                '\System32\svchost.exe [CloudIdServiceGroup]', '\System32\svchost.exe [DcomLaunch]',
                '\System32\svchost.exe [defragsvc]', '\System32\svchost.exe [DevicesFlow]',
                '\System32\svchost.exe [diagnostics]', '\System32\svchost.exe [DialogBlockingService]',
                '\System32\svchost.exe [GPSvcGroup]', '\System32\svchost.exe [GraphicsPerfSvcGroup]',
                '\System32\svchost.exe [ICService]', '\System32\svchost.exe [imgsvc]',
                '\System32\svchost.exe [InvSvcGroup]', '\System32\svchost.exe [KpsSvcGroup]',
                '\System32\svchost.exe [LocalService]', '\System32\svchost.exe [LocalServiceAndNoImpersonation]',
                '\System32\svchost.exe [LocalServiceAndNoImpersonationRedirectionGuard]',
                '\System32\svchost.exe [LocalServiceHttp]', '\System32\svchost.exe [LocalServiceNetworkRestricted]',
                '\System32\svchost.exe [LocalServiceNoNetwork]',
                '\System32\svchost.exe [LocalServiceNoNetworkFirewall]',
                '\System32\svchost.exe [LocalServicePeerNet]', '\System32\svchost.exe [LocalServiceRedirectionGuard]',
                '\System32\svchost.exe [LocalSystemNetworkRestricted]',
                '\System32\svchost.exe [McpManagementServiceGroup]', '\System32\svchost.exe [netprofm]',
                '\System32\svchost.exe [netsvcs]', '\System32\svchost.exe [netsvcsRedirectionGuard]',
                '\System32\svchost.exe [NetworkService]', '\System32\svchost.exe [NetworkServiceAndNoImpersonation]',
                '\System32\svchost.exe [NetworkServiceNetworkRestricted]', '\System32\svchost.exe [osprivacy]',
                '\System32\svchost.exe [osrss]', '\System32\svchost.exe [P9RdrService]',
                '\System32\svchost.exe [PeerDist]', '\System32\svchost.exe [PenService]',
                '\System32\svchost.exe [print]', '\System32\svchost.exe [PrintWorkflow]',
                '\System32\svchost.exe [rdxgroup]', '\System32\svchost.exe [RPCSS]', '\System32\svchost.exe [sdrsvc]',
                '\System32\svchost.exe [SessionEnvSvc]', '\System32\svchost.exe [smbsvcs]',
                '\System32\svchost.exe [smphost]', '\System32\svchost.exe [swprv]', '\System32\svchost.exe [TapiSrv]',
                '\System32\svchost.exe [termsvcs]', '\System32\svchost.exe [UdkSvcGroup]',
                '\System32\svchost.exe [UnistackSvcGroup]', '\System32\svchost.exe [UserProfileService]',
                '\System32\svchost.exe [utcsvc]', '\System32\svchost.exe [WbioSvcGroup]',
                '\System32\svchost.exe [wcssvc]', '\System32\svchost.exe [WebThreatDefense]',
                '\System32\svchost.exe [WepHostSvcGroup]', '\System32\svchost.exe [WerSvcGroup]',
                '\System32\svchost.exe [WSAIFabricSvcGroup]', '\System32\svchost.exe [wsappx]',
                '\System32\svchost.exe [wswpnservice]', '\System32\svchost.exe [wusvcs]') }))
           Words = 'svchost.exe in System32, by its path in the Windows folder, with no group of services named or one of 70, on a row with no run of it known'
           Caveat = 'that these records are routine is inferred by the knowledge base; SRUM names no parent or command line: SRUM names no service: an intruder''s service in one of these groups, a use of it as a cover and a file put in its place look the same'
           Grade = 'inferred'; RestsOn = 'knowledge base' }
        @{ Name = 'host of services with a made name used, by SRUM'; Kinds = @('SRUM use in a period'); Roles = @(); Releases = @()
           Actions = @('program used in a period')
           Clauses = @(
            @(, @{ Field = 'ExeInfo'; Test = 'starts-with'; Values = @('svc.') }),
            @(, @{ Field = 'ExeInfo'; Test = 'ends-with'; Values = @('_1234567890abc') }))
           Words = 'a text that begins svc. and ends _1234567890abc, which SRUM gives a host of services, on a row with no run of it known'
           Caveat = 'that these records are routine is inferred by the knowledge base; SRUM names no parent or command line: that such a text is a host of services is inferred too, and it names no service: an intruder''s looks the same'
           Grade = 'inferred'; RestsOn = 'knowledge base' }
    )
    NoiseContext = @(
        @{ Rule = 'listed program of Windows used, by SRUM'
           Needs = 'its place in the Windows folder'; Field = 'ExeInfo'; RecordKind = ''; RecordField = ''
           Clauses = @()
           SecondsBefore = 0; SecondsAfter = 0
           Grade = 'inferred'; RestsOn = 'knowledge base' }
        @{ Rule = 'csrss.exe, lsass.exe or services.exe used as SYSTEM, by SRUM'
           Needs = 'its place in the Windows folder'; Field = 'ExeInfo'; RecordKind = ''; RecordField = ''
           Clauses = @()
           SecondsBefore = 0; SecondsAfter = 0
           Grade = 'inferred'; RestsOn = 'knowledge base' }
        @{ Rule = 'svchost.exe used, by SRUM'
           Needs = 'its place in the Windows folder'; Field = 'ExeInfo'; RecordKind = ''; RecordField = ''
           Clauses = @()
           SecondsBefore = 0; SecondsAfter = 0
           Grade = 'inferred'; RestsOn = 'knowledge base' }
    )
}

# Stage 2: 2-correlator
# Conditions over several actions (ADR 0012), each a count: AtLeast rows of
# Action, or a narrower kind, with one value in each of KeyFields (fields of
# their RecordKind record), the first and the last within WithinSeconds. A
# match gives the row Criticality and Techniques. None: no source holds the
# numbers of one. The form of a row:
#   @{ Name = 'refused repeatedly from one address'; Action = 'logon refused'
#      RecordKind = 'Security 4625'; KeyFields = @('IpAddress'); AtLeast = 3
#      WithinSeconds = 60; Criticality = '6 not stated'; Techniques = @() }
$GroupConditions = @()

# Stage 3: 3-refused-logons
# The attempts told as one row, a run of them (our own choice): each of Action,
# or a narrower kind, by one record of RecordKind, that follow one another from
# one address for one account (AccountField, in any letter case) with one value
# in each of SameFields. EndedBy: the kind of record of an attempt that
# succeeded, whose AccountField is the same field; one from that address ends
# the run. No number of attempts and no time between two is set. Anonymous: the
# kind of EndedBy's record that accepted no account: it ends the run too, but
# is no logon that got in after refused ones, nor one that stands between.
$AttemptRuns = @(
    @{ Action = 'logon refused'; RecordKind = 'Security 4625'; AccountField = 'TargetUserName'
       SameFields = @('TargetDomainName', 'LogonType', 'Status', 'SubStatus'); EndedBy = 'Security 4624'
       Anonymous = 'Security 4624 type 3 where TargetUserSid is S-1-5-7' }
)
# What a row of several attempts reads in place of its kind of action's Label
# ($ActionKinds), {} their number (our own words).
$AttemptLabels = @(
    @{ Action = 'logon refused'; Label = '{} logons were refused' }
    @{ Action = 'interactive logon refused'; Label = '{} interactive logons were refused (logon type 2)' }
    @{ Action = 'network logon refused'; Label = '{} logons from the network were refused (logon type 3)' }
    @{ Action = 'batch logon refused'; Label = '{} batch logons were refused (logon type 4)' }
    @{ Action = 'service logon refused'; Label = '{} service logons were refused (logon type 5)' }
    @{ Action = 'network cleartext logon refused'; Label = '{} logons from the network with a cleartext password were refused (logon type 8)' }
    @{ Action = 'new credentials logon refused'; Label = '{} logons with new credentials for outbound connections were refused (logon type 9)' }
    @{ Action = 'remote interactive logon refused'; Label = '{} Remote Desktop logons were refused (logon type 10)' }
    @{ Action = 'cached interactive logon refused'; Label = '{} interactive logons with cached credentials were refused (logon type 11)' }
)

# Stage 2: 2-active-windows/attribution

# Stage 2: 5-csv
# The timeline's columns, in order (ADR 0011).
$TimelineColumns = @(
    'Time (UTC)', 'Time (host local)', 'Criticality', 'Host', 'Account', 'Attribution', 'Tactics'
    'Descriptor', 'Details', 'Techniques', 'Indicator match', 'Caveats', 'Time label', 'Source'
)
# A value of Details over this many characters goes to a text file of its own
# in the run folder's values\ (src\ValueFiles.cs).
$LongValueLength = 1000
# The most characters of the field's label in the file's name.
$ValueFileLabelLength = 60

# Stage 2: 2-row-values/order

# Stage 2: 2-descriptors
# The most characters of one value a Descriptor takes; Details has it whole.
# Of one over $LongValueLength it takes none, only its length.
$DescriptorValueLength = 300
# The most characters of what an indicator is a sign of that a Descriptor
# takes; of a longer one, its title. The longest of 2.1.0 had as many, and read
# well in the cell; later ones have up to 463.
$DescriptorSignLength = 101
# What Details gives after the ranked fields by our own choice, in
# $DetailFields' form: the account a record's header names where whether it
# acted is not settled. It is shown for what it is and names nobody in Account.
# And the sensitive privileges a logon was given, the mark of an administrator's
# session: the knowledge base ranks them for logon alone. A narrower kind it
# ranks nothing for (system logon) takes logon's fields, and has no row here:
# one would stand in their place (src\LeadingValues.cs).
# And a change of the clock in the form of Windows' own time service, ranked as
# the knowledge base ranks any change of the clock, less who acted, which the
# form gives: it has this narrower kind take that order as it is, the account
# first.
# And of a Prefetch run the paths that may be its program's, where the file
# proves none of several, and the file's run count (Get-PrefetchRun).
# And how often a launch was asked for, by each record of it, and on a start's
# row what the launch names where that is no program, and the shortcut it was
# launched through.
# And of a use in a period since when it was, and how often and how much.
# And of a task's action that failed the task and the action: the knowledge base
# ranks the error and the run alone, and where the log no longer holds the run's
# other records, nothing else on the row says which task it was.
$OwnDetailFields = @(
    @{ Action = 'process created'; RecordKind = 'Prefetch run'; Field = 'CandidatePath'; Rank = 90; Grade = 'none'; RestsOn = 'our own choice' }
    @{ Action = 'process created'; RecordKind = 'Prefetch run'; Field = 'RunCount'; Rank = 91; Grade = 'none'; RestsOn = 'our own choice' }
    @{ Action = 'process created'; RecordKind = 'UserAssist value'; Field = 'LaunchCount'; Rank = 92; Grade = 'none'; RestsOn = 'our own choice' }
    @{ Action = 'process created'; RecordKind = 'RecentApps entry'; Field = 'LaunchCount'; Rank = 93; Grade = 'none'; RestsOn = 'our own choice' }
    @{ Action = 'process created'; RecordKind = 'UserAssist value'; Field = 'Launched'; Rank = 94; Grade = 'none'; RestsOn = 'our own choice' }
    @{ Action = 'process created'; RecordKind = 'RecentApps entry'; Field = 'Launched'; Rank = 94; Grade = 'none'; RestsOn = 'our own choice' }
    @{ Action = 'process created'; RecordKind = 'UserAssist shortcut'; Field = 'Shortcut'; Rank = 95; Grade = 'none'; RestsOn = 'our own choice' }
    @{ Action = 'program launch asked for'; RecordKind = 'UserAssist value'; Field = 'LaunchCount'; Rank = 90; Grade = 'none'; RestsOn = 'our own choice' }
    @{ Action = 'program launch asked for'; RecordKind = 'RecentApps entry'; Field = 'LaunchCount'; Rank = 91; Grade = 'none'; RestsOn = 'our own choice' }
    @{ Action = 'program launch asked for'; RecordKind = 'UserAssist shortcut'; Field = 'LaunchCount'; Rank = 92; Grade = 'none'; RestsOn = 'our own choice' }
    @{ Action = 'program used in a period'; RecordKind = 'SRUM use in a period'; Field = 'InUseAfter'; Rank = 90; Grade = 'none'; RestsOn = 'our own choice' }
    @{ Action = 'program used in a period'; RecordKind = 'SRUM use in a period'; Field = 'LastRecorded'; Rank = 91; Grade = 'none'; RestsOn = 'our own choice' }
    @{ Action = 'program used in a period'; RecordKind = 'SRUM use in a period'; Field = 'TimesRecorded'; Rank = 92; Grade = 'none'; RestsOn = 'our own choice' }
    @{ Action = 'program used in a period'; RecordKind = 'SRUM use in a period'; Field = 'BytesSent'; Rank = 93; Grade = 'none'; RestsOn = 'our own choice' }
    @{ Action = 'program used in a period'; RecordKind = 'SRUM use in a period'; Field = 'BytesReceived'; Rank = 94; Grade = 'none'; RestsOn = 'our own choice' }
    @{ Action = 'program used in a period'; RecordKind = 'SRUM use by file name'; Field = 'InUseAfter'; Rank = 90; Grade = 'none'; RestsOn = 'our own choice' }
    @{ Action = 'program used in a period'; RecordKind = 'SRUM use by file name'; Field = 'LastRecorded'; Rank = 91; Grade = 'none'; RestsOn = 'our own choice' }
    @{ Action = 'program used in a period'; RecordKind = 'SRUM use by file name'; Field = 'TimesRecorded'; Rank = 92; Grade = 'none'; RestsOn = 'our own choice' }
    @{ Action = 'scheduled task ran'; RecordKind = 'TaskScheduler 202'; Field = 'TaskName'; Rank = 90; Grade = 'none'; RestsOn = 'our own choice' }
    @{ Action = 'scheduled task ran'; RecordKind = 'TaskScheduler 202'; Field = 'ActionName'; Rank = 91; Grade = 'none'; RestsOn = 'our own choice' }
    @{ Action = 'system time changed by Windows time'; RecordKind = 'Security 4616'; Field = 'NewTime'; Rank = 1; Grade = 'none'; RestsOn = 'our own choice' }
    @{ Action = 'system time changed by Windows time'; RecordKind = 'Security 4616'; Field = 'PreviousTime'; Rank = 2; Grade = 'none'; RestsOn = 'our own choice' }
    @{ Action = 'system time changed by Windows time'; RecordKind = 'Security 4616'; Field = 'ProcessName'; Rank = 3; Grade = 'none'; RestsOn = 'our own choice' }
    @{ Action = 'system time changed by Windows time'; RecordKind = 'Security 4616'; Field = 'ProcessId'; Rank = 4; Grade = 'none'; RestsOn = 'our own choice' }
    @{ Action = 'system time changed by Windows time'; RecordKind = 'Security 4616'; Field = 'SubjectLogonId'; Rank = 5; Grade = 'none'; RestsOn = 'our own choice' }
    @{ Action = 'system time changed by Windows time'; RecordKind = 'Kernel-General 1'; Field = 'NewTime'; Rank = 1; Grade = 'none'; RestsOn = 'our own choice' }
    @{ Action = 'system time changed by Windows time'; RecordKind = 'Kernel-General 1'; Field = 'OldTime'; Rank = 2; Grade = 'none'; RestsOn = 'our own choice' }
    @{ Action = 'system time changed by Windows time'; RecordKind = 'Kernel-General 1'; Field = 'ProcessName'; Rank = 3; Grade = 'none'; RestsOn = 'our own choice' }
    @{ Action = 'system time changed by Windows time'; RecordKind = 'Kernel-General 1'; Field = 'ProcessID'; Rank = 4; Grade = 'none'; RestsOn = 'our own choice' }
    @{ Action = 'system time changed by Windows time'; RecordKind = 'Kernel-General 1'; Field = 'Header/UserId'; Rank = 6; Grade = 'none'; RestsOn = 'our own choice' }
    @{ Action = 'system time changed by Windows time'; RecordKind = 'Kernel-General 1'; Field = 'TimeDeltaInMs'; Rank = 7; Grade = 'none'; RestsOn = 'our own choice' }
    @{ Action = 'service start type changed'; RecordKind = 'System 7040'; Field = 'Header/UserId'; Rank = 90; Grade = 'none'; RestsOn = 'our own choice' }
    @{ Action = 'WinRM connection failed'; RecordKind = 'WinRM 161'; Field = 'Header/UserId'; Rank = 90; Grade = 'none'; RestsOn = 'our own choice' }
    @{ Action = 'WinRM operation failed'; RecordKind = 'WinRM 142'; Field = 'Header/UserId'; Rank = 90; Grade = 'none'; RestsOn = 'our own choice' }
    @{ Action = 'batch logon'; RecordKind = 'Security 4672'; Field = 'PrivilegeList'; Rank = 90; Grade = 'none'; RestsOn = 'our own choice' }
    @{ Action = 'cached interactive logon'; RecordKind = 'Security 4672'; Field = 'PrivilegeList'; Rank = 90; Grade = 'none'; RestsOn = 'our own choice' }
    @{ Action = 'cached remote interactive logon'; RecordKind = 'Security 4672'; Field = 'PrivilegeList'; Rank = 90; Grade = 'none'; RestsOn = 'our own choice' }
    @{ Action = 'interactive logon'; RecordKind = 'Security 4672'; Field = 'PrivilegeList'; Rank = 90; Grade = 'none'; RestsOn = 'our own choice' }
    @{ Action = 'logon from another host'; RecordKind = 'Security 4672'; Field = 'PrivilegeList'; Rank = 90; Grade = 'none'; RestsOn = 'our own choice' }
    @{ Action = 'network cleartext logon'; RecordKind = 'Security 4672'; Field = 'PrivilegeList'; Rank = 90; Grade = 'none'; RestsOn = 'our own choice' }
    @{ Action = 'network logon'; RecordKind = 'Security 4672'; Field = 'PrivilegeList'; Rank = 90; Grade = 'none'; RestsOn = 'our own choice' }
    @{ Action = 'new credentials logon'; RecordKind = 'Security 4672'; Field = 'PrivilegeList'; Rank = 90; Grade = 'none'; RestsOn = 'our own choice' }
    @{ Action = 'remote interactive logon'; RecordKind = 'Security 4672'; Field = 'PrivilegeList'; Rank = 90; Grade = 'none'; RestsOn = 'our own choice' }
    @{ Action = 'service logon'; RecordKind = 'Security 4672'; Field = 'PrivilegeList'; Rank = 90; Grade = 'none'; RestsOn = 'our own choice' }
)
# The values that one unnamed text of a record (Data) holds, by our own choice:
# the knowledge base does not settle how EvtxECmd separates them, so a text is
# split only where it parses whole and in one way, and is kept either way
# (Add-DataPart). Names: the pairs <name>=<value> the text holds, in their
# order, the values of the first two standing before them all. After: the name
# of what follows the pairs; there the last pair's value alone stands before
# them. Patterns: the forms the text can have, tried in this order, a group a
# value; a group Rest that takes part says that the text holds more than its
# groups name. An 11707 names the product after a word in the language of
# Windows, so any word is taken there. A 1000 and a 1002 have their values in
# the order of the names later releases of Windows give them (the knowledge
# base, inferred), told by the form of those that have one. After the report's
# ID stand the package and the app's ID in it, both or neither, and last, in a
# 1002 alone, the kind of hang, which one of Windows 10 1507 to 1803 lacks:
# Binary alone gives it there (Add-HangKind). Any other number of values after
# the ID, those of a packaged app's hang on such a release among them, names
# none of them. The three ends such a text can have exclude each other, so that a
# crafted one is not read again for each. Of a text of another form the
# report's ID alone is taken, the one GUID that stands alone in it, none where
# two do; one all zeros is not counted. A 1001's report ID is the GUID with a
# number each side of it that at most a hash or a number and a cabinet's ID
# follow: none where the text does not end so. The event's name is the value
# before the response, known by its English words. The first parameter follows
# the cabinet's ID, and is taken for the events whose first parameter names a
# program, which its version follows. Of a failed update or servicing the
# parameter that names who asked is taken (P1, P8 or P10, by the event), where
# it is one that the kinds of record ask for and every value before it has its
# own form: EvtxECmd leaves an empty value out, so a count alone would not tell
# its place.
$DataParts = @(
    @{ RecordKind = 'Windows PowerShell 400'; After = ''; Patterns = @(); Grade = 'none'; RestsOn = 'our own choice'
       Names = @(
           'NewEngineState', 'PreviousEngineState', 'SequenceNumber', 'HostName', 'HostVersion', 'HostId', 'HostApplication',
           'EngineVersion', 'RunspaceId', 'PipelineId', 'CommandName', 'CommandType', 'ScriptName', 'CommandPath', 'CommandLine'
       ) }
    @{ RecordKind = 'Windows PowerShell 403'; After = ''; Patterns = @(); Grade = 'none'; RestsOn = 'our own choice'
       Names = @(
           'NewEngineState', 'PreviousEngineState', 'SequenceNumber', 'HostName', 'HostVersion', 'HostId', 'HostApplication',
           'EngineVersion', 'RunspaceId', 'PipelineId', 'CommandName', 'CommandType', 'ScriptName', 'CommandPath', 'CommandLine'
       ) }
    @{ RecordKind = 'Windows PowerShell 600'; After = ''; Patterns = @(); Grade = 'none'; RestsOn = 'our own choice'
       Names = @(
           'ProviderName', 'NewProviderState', 'SequenceNumber', 'HostName', 'HostVersion', 'HostId', 'HostApplication', 'EngineVersion',
           'RunspaceId', 'PipelineId', 'CommandName', 'CommandType', 'ScriptName', 'CommandPath', 'CommandLine'
       ) }
    @{ RecordKind = 'Windows PowerShell 800'; After = 'CommandInvocations'; Patterns = @(); Grade = 'none'; RestsOn = 'our own choice'
       Names = @(
           'DetailSequence', 'DetailTotal', 'SequenceNumber', 'UserId', 'HostName', 'HostVersion', 'HostId', 'HostApplication',
           'EngineVersion', 'RunspaceId', 'PipelineId', 'ScriptName', 'CommandLine'
       ) }
    @{ RecordKind = 'MsiInstaller 1022'; Names = @(); After = ''; Grade = 'none'; RestsOn = 'our own choice'
       Patterns = @(, '\A(?<Product>(?:[^,]|,(?! ))+), (?<Update>(?:[^,]|,(?! ))+)(?:, \(NULL\))+\z') }
    @{ RecordKind = 'MsiInstaller 1033'; Names = @(); After = ''; Grade = 'none'; RestsOn = 'our own choice'
       Patterns = @(, '\A(?<Product>.+?), (?<Version>\d[\d.]*), (?<Language>\d+), (?<Status>\d+), (?<Manufacturer>(?!,|\(NULL\)).+?)(?:, \(NULL\))*\z') }
    @{ RecordKind = 'MsiInstaller 11707'; Names = @(); After = ''; Grade = 'none'; RestsOn = 'our own choice'
       Patterns = @(, '\A[^:]{1,40}: (?<Product>.+?) -- (?<Message>.+?)(?:, \(NULL\))*\z') }
    @{ RecordKind = 'Application Error 1000'; Names = @(); After = ''; Grade = 'inferred'; RestsOn = 'where the text holds each value'
       Patterns = @(
           '\A(?<AppName>.+?), (?<AppVersion>\d+(?:\.\d+){3}), (?<AppTimeStamp>[0-9A-Fa-f]{8}), (?<ModuleName>.+?), (?<ModuleVersion>\d+(?:\.\d+){3}), (?<ModuleTimeStamp>[0-9A-Fa-f]{8}), (?<ExceptionCode>[0-9A-Fa-f]{8}), (?<FaultingOffset>[0-9A-Fa-f]{8}(?:[0-9A-Fa-f]{8})?), (?<ProcessId>[0-9A-Fa-f]+), (?<ProcessCreationTime>[0-9A-Fa-f]{16}), (?<AppPath>.+?), (?<ModulePath>.+?), (?<IntegratorReportId>(?![0-]{36})[0-9A-Fa-f]{8}(?:-[0-9A-Fa-f]{4}){3}-[0-9A-Fa-f]{12})(?:(?<Rest>(?!(?:, (?:[^,]|,(?! ))+){2}\z), .*)|, (?<PackageFullName>(?:[^,]|,(?! ))+), (?<PackageRelativeAppId>(?:[^,]|,(?! ))+))?\z'
           '\A(?<Rest>)(?:.*, )?(?<IntegratorReportId>(?![0-]{36})[0-9A-Fa-f]{8}(?:-[0-9A-Fa-f]{4}){3}-[0-9A-Fa-f]{12})(?:, .*)?\z'
       ) }
    @{ RecordKind = 'Application Hang 1002'; Names = @(); After = ''; Grade = 'inferred'; RestsOn = 'where the text holds each value'
       Patterns = @(
           '\A(?<AppName>.+?), (?<AppVersion>\d+(?:\.\d+){3}), (?<ProcessId>[0-9A-Fa-f]+), (?<StartTime>[0-9A-Fa-f]{16}), (?<TerminationTime>\d+), (?<ExeFileName>.+?), (?<ReportId>(?![0-]{36})[0-9A-Fa-f]{8}(?:-[0-9A-Fa-f]{4}){3}-[0-9A-Fa-f]{12})(?:(?<Rest>(?!(?:(?:, (?:[^,]|,(?! ))+){2})?, (?:[^,]|,(?! ))+\z), .*)|(?:, (?<PackageFullName>(?:[^,]|,(?! ))+), (?<PackageRelativeAppId>(?:[^,]|,(?! ))+))?, (?<HangType>(?:[^,]|,(?! ))+))?\z'
           '\A(?<Rest>)(?:.*, )?(?<ReportId>(?![0-]{36})[0-9A-Fa-f]{8}(?:-[0-9A-Fa-f]{4}){3}-[0-9A-Fa-f]{12})(?:, .*)?\z'
       ) }
    @{ RecordKind = 'Windows Error Reporting 1001'; Names = @(); After = ''; Grade = 'inferred'; RestsOn = 'where the text holds each value'
       Patterns = @(
           '\A(?<Rest>)(?:\d+, ){1,2}(?:(?<EventName>StoreAgent(?:ScanForUpdatesFailure0|DownloadFailure1|InstallFailure1)), Not available, \d+, (?<P1>Update;(?:[^,]|,(?! ))*), [0-9A-Fa-f]{8}|(?<EventName>WindowsUpdateFailure3), Not available, \d+, \d+(?:\.\d+){3}, [0-9A-Fa-f]{8}, [0-9A-Fa-f]{8}(?:-[0-9A-Fa-f]{4}){3}-[0-9A-Fa-f]{12}, \w+, \d+, \d+, [0-9A-Fa-f]+, (?<P8>AutomaticUpdates|UpdateOrchestrator|Update;(?:[^,]|,(?! ))*), \{[0-9A-Fa-f]{8}(?:-[0-9A-Fa-f]{4}){3}-[0-9A-Fa-f]{12}\}|(?<EventName>CbsPackageServicingFailure2), Not available, \d+, \d+(?:\.\d+){3}, [^,]+, \d+(?:\.\d+){3}, [^,]+, [^,]+, [0-9A-Fa-f]{8}, [^,]+, [^,]+, [^,]+, (?<P10>WindowsUpdateAgent|FodHelper\(LanguageFeaturesOnDemand\))(?=, \s*(?:\\\\\?\\)?[A-Za-z]:\\)), (?:.*, \d+, (?<ReportId>[0-9A-Fa-f]{8}(?:-[0-9A-Fa-f]{4}){3}-[0-9A-Fa-f]{12}), \d+(?:, (?:[0-9A-Fa-f]{32}|\d+)(?:, (?:\d+|[0-9A-Fa-f]{8}(?:-[0-9A-Fa-f]{4}){3}-[0-9A-Fa-f]{12}))?)?|.*)\z'
           '\A(?<Rest>)(?:.*?, )?(?<EventName>(?i:APPCRASH|BEX|BEX64|CLR20r3|AppHangB1|RADAR_PRE_LEAK_64|RADAR_PRE_LEAK_WOW64|crashpad_log|SkyDriveClientError|FaultTolerantHeap|MSHTMLLAYOUTHARDASSERT)), Not available, \d+, (?<P1>.+?), (?=\d+(?:\.\d+){3}(?:,? |\z))(?:.*, \d+, (?<ReportId>[0-9A-Fa-f]{8}(?:-[0-9A-Fa-f]{4}){3}-[0-9A-Fa-f]{12}), \d+(?:, (?:[0-9A-Fa-f]{32}|\d+)(?:, (?:\d+|[0-9A-Fa-f]{8}(?:-[0-9A-Fa-f]{4}){3}-[0-9A-Fa-f]{12}))?)?|.*)\z'
           '\A(?<Rest>)(?:(?:.*?, )?(?<EventName>[^,]+), Not available, (?:.*?, \d+, (?<ReportId>[0-9A-Fa-f]{8}(?:-[0-9A-Fa-f]{4}){3}-[0-9A-Fa-f]{12}), \d+(?:, (?:[0-9A-Fa-f]{32}|\d+)(?:, (?:\d+|[0-9A-Fa-f]{8}(?:-[0-9A-Fa-f]{4}){3}-[0-9A-Fa-f]{12}))?)?|.*?)|.*?, \d+, (?<ReportId>[0-9A-Fa-f]{8}(?:-[0-9A-Fa-f]{4}){3}-[0-9A-Fa-f]{12}), \d+(?:, (?:[0-9A-Fa-f]{32}|\d+)(?:, (?:\d+|[0-9A-Fa-f]{8}(?:-[0-9A-Fa-f]{4}){3}-[0-9A-Fa-f]{12}))?)?)\z'
       ) }
)
# The host's clock before and after a change, by the record's fields: the row
# value ClockStep is made of the two (Add-ClockStep).
$ClockFields = @(
    @{ RecordKind = 'Kernel-General 1'; Before = 'OldTime'; After = 'NewTime'; Grade = 'none'; RestsOn = 'our own choice' }
    @{ RecordKind = 'Security 4616'; Before = 'PreviousTime'; After = 'NewTime'; Grade = 'none'; RestsOn = 'our own choice' }
)
# The return code of a task's action, and the error of a run that failed or of a
# task that did not start, a decimal number in its record: the Descriptor gives
# it in hexadecimal, as Windows' own lists of codes do, and Details both ways
# (ConvertTo-HexadecimalCode). Never a meaning: a program's
# own exit status can be the same number. By the records' kinds and field.
$ReturnCode = @{ RecordKinds = @('TaskScheduler 101', 'TaskScheduler 103', 'TaskScheduler 201', 'TaskScheduler 202', 'TaskScheduler 203'); Field = 'ResultCode' }
# A bug check code, a decimal number in its record: Details and the Descriptor
# give it in hexadecimal, as Windows' own lists of codes do, with the number as
# recorded after it. 0 reads the same either way and stays.
$BugCheckCode = @{ RecordKinds = @('Kernel-Power 41'); Field = 'BugcheckCode' }
# What the messages of Defender say that a record names by %% and their number
# alone ($MessageReferences): Details gives the text with the number beside it.
# One number is the same message in every field. The texts are those of one
# version of Defender (the knowledge base, inferred for the others).
# Not here, so shown as not in the record: 827, the product's name, and 863,
# whose texts are known to differ by version; and 836 to 842, 858, 892 and 896,
# which are sentences that the knowledge base gives in its own words.
$MessageTexts = @(
    @{ Number = 800; Text = 'AntiVirus'; Grade = 'inferred' }
    @{ Number = 801; Text = 'AntiSpyware'; Grade = 'inferred' }
    @{ Number = 802; Text = 'Antimalware'; Grade = 'inferred' }
    @{ Number = 803; Text = 'Full'; Grade = 'inferred' }
    @{ Number = 804; Text = 'Delta'; Grade = 'inferred' }
    @{ Number = 805; Text = 'Full Scan'; Grade = 'inferred' }
    @{ Number = 806; Text = 'Quick Scan'; Grade = 'inferred' }
    @{ Number = 807; Text = 'Custom Scan'; Grade = 'inferred' }
    @{ Number = 808; Text = 'Remove'; Grade = 'inferred' }
    @{ Number = 809; Text = 'Quarantine'; Grade = 'inferred' }
    @{ Number = 810; Text = 'Clean'; Grade = 'inferred' }
    @{ Number = 811; Text = 'Allow'; Grade = 'inferred' }
    @{ Number = 812; Text = 'Unknown'; Grade = 'inferred' }
    @{ Number = 813; Text = 'Suspended'; Grade = 'inferred' }
    @{ Number = 814; Text = 'Allowed'; Grade = 'inferred' }
    @{ Number = 815; Text = 'User'; Grade = 'inferred' }
    @{ Number = 816; Text = 'Scheduled'; Grade = 'inferred' }
    @{ Number = 817; Text = 'Signature Update Folder'; Grade = 'inferred' }
    @{ Number = 818; Text = 'Real-Time Protection'; Grade = 'inferred' }
    @{ Number = 819; Text = 'Downloads and attachments'; Grade = 'inferred' }
    @{ Number = 820; Text = 'System'; Grade = 'inferred' }
    @{ Number = 821; Text = 'Heuristics'; Grade = 'inferred' }
    @{ Number = 822; Text = 'Concrete'; Grade = 'inferred' }
    @{ Number = 823; Text = 'Generic'; Grade = 'inferred' }
    @{ Number = 824; Text = 'Current'; Grade = 'inferred' }
    @{ Number = 825; Text = 'Backup'; Grade = 'inferred' }
    @{ Number = 826; Text = 'Default'; Grade = 'inferred' }
    @{ Number = 828; Text = 'Microsoft Forefront Endpoint Protection'; Grade = 'inferred' }
    @{ Number = 829; Text = 'Microsoft Standalone System Sweeper'; Grade = 'inferred' }
    @{ Number = 830; Text = 'Crash'; Grade = 'inferred' }
    @{ Number = 831; Text = 'Hang'; Grade = 'inferred' }
    @{ Number = 832; Text = 'Not Applicable'; Grade = 'inferred' }
    @{ Number = 833; Text = 'IE Downloads and Outlook Express Attachments'; Grade = 'inferred' }
    @{ Number = 834; Text = 'On Access'; Grade = 'inferred' }
    @{ Number = 835; Text = 'Behavior Monitoring'; Grade = 'inferred' }
    @{ Number = 843; Text = 'Suspicious'; Grade = 'inferred' }
    @{ Number = 844; Text = 'Unknown'; Grade = 'inferred' }
    @{ Number = 845; Text = 'Local machine'; Grade = 'inferred' }
    @{ Number = 846; Text = 'Network share'; Grade = 'inferred' }
    @{ Number = 847; Text = 'Internet'; Grade = 'inferred' }
    @{ Number = 848; Text = 'Executing'; Grade = 'inferred' }
    @{ Number = 849; Text = 'Internal Definition Update Server'; Grade = 'inferred' }
    @{ Number = 850; Text = 'File Share'; Grade = 'inferred' }
    @{ Number = 851; Text = 'Microsoft Malware Protection Center'; Grade = 'inferred' }
    @{ Number = 852; Text = 'Search'; Grade = 'inferred' }
    @{ Number = 853; Text = 'Download'; Grade = 'inferred' }
    @{ Number = 854; Text = 'Install'; Grade = 'inferred' }
    @{ Number = 855; Text = 'Low'; Grade = 'inferred' }
    @{ Number = 856; Text = 'Medium'; Grade = 'inferred' }
    @{ Number = 857; Text = 'High'; Grade = 'inferred' }
    @{ Number = 859; Text = 'Microsoft Update Server'; Grade = 'inferred' }
    @{ Number = 860; Text = 'Microsoft Antimalware'; Grade = 'inferred' }
    @{ Number = 861; Text = 'Microsoft Antimalware'; Grade = 'inferred' }
    @{ Number = 862; Text = 'FastPath'; Grade = 'inferred' }
    @{ Number = 864; Text = 'Signature disable notification'; Grade = 'inferred' }
    @{ Number = 865; Text = 'VDM version'; Grade = 'inferred' }
    @{ Number = 866; Text = 'Timestamp'; Grade = 'inferred' }
    @{ Number = 867; Text = 'No limit'; Grade = 'inferred' }
    @{ Number = 868; Text = 'Manual'; Grade = 'inferred' }
    @{ Number = 869; Text = 'Automatic'; Grade = 'inferred' }
    @{ Number = 870; Text = 'Duration'; Grade = 'inferred' }
    @{ Number = 871; Text = 'None'; Grade = 'inferred' }
    @{ Number = 872; Text = 'Grace period'; Grade = 'inferred' }
    @{ Number = 873; Text = 'Windows Activation Technologies genuine validation failed'; Grade = 'inferred' }
    @{ Number = 874; Text = 'Information Protection Control'; Grade = 'inferred' }
    @{ Number = 875; Text = 'Unknown'; Grade = 'inferred' }
    @{ Number = 876; Text = 'Detected'; Grade = 'inferred' }
    @{ Number = 877; Text = 'Cleaned'; Grade = 'inferred' }
    @{ Number = 878; Text = 'Quarantined'; Grade = 'inferred' }
    @{ Number = 879; Text = 'Removed'; Grade = 'inferred' }
    @{ Number = 880; Text = 'Allowed'; Grade = 'inferred' }
    @{ Number = 881; Text = 'Clean Failed'; Grade = 'inferred' }
    @{ Number = 882; Text = 'Quarantine Failed'; Grade = 'inferred' }
    @{ Number = 883; Text = 'Remove Failed'; Grade = 'inferred' }
    @{ Number = 884; Text = 'Allow Failed'; Grade = 'inferred' }
    @{ Number = 885; Text = 'Unknown'; Grade = 'inferred' }
    @{ Number = 886; Text = 'Network Inspection System'; Grade = 'inferred' }
    @{ Number = 887; Text = 'Not Applicable'; Grade = 'inferred' }
    @{ Number = 888; Text = 'Outgoing traffic'; Grade = 'inferred' }
    @{ Number = 889; Text = 'Incoming traffic'; Grade = 'inferred' }
    @{ Number = 890; Text = 'Block'; Grade = 'inferred' }
    @{ Number = 891; Text = 'Internet Explorer Extension Validation'; Grade = 'inferred' }
    @{ Number = 893; Text = 'Early Launch Antimalware'; Grade = 'inferred' }
    @{ Number = 894; Text = 'TCG Log Inspection'; Grade = 'inferred' }
    @{ Number = 895; Text = 'Remote Server'; Grade = 'inferred' }
    @{ Number = 897; Text = 'AMSI'; Grade = 'inferred' }
    @{ Number = 898; Text = 'AMSI UAC provider'; Grade = 'inferred' }
    @{ Number = 899; Text = 'Windows Defender Advanced Threat Protection'; Grade = 'inferred' }
    @{ Number = 900; Text = 'Shared Signature Root'; Grade = 'inferred' }
    @{ Number = 901; Text = 'Enabled'; Grade = 'inferred' }
    @{ Number = 902; Text = 'Disabled'; Grade = 'inferred' }
)
# The phrases of our own choice, in $DescriptorPieces' form, but that a Text
# can have no {}: it is then the same whatever the record holds. A row stands
# where the knowledge base has no piece for its action and kind of record, one
# from Piece 90 on beside its pieces too, after them, and one from FieldPlace 90
# on in the knowledge base's own piece, where none of its fields has a value
# (Join-OwnTableRow): a Prefetch run with no one path gives its program's name.
$OwnDescriptorPieces = @(
    @{ Action = 'process created'; Piece = 1; InsteadOfLabel = $true; Text = 'Process {} was created'; FieldPlace = 90; RecordKind = 'Prefetch run'; Field = 'ExecutableName'; NoValue = @(); Grade = 'none'; RestsOn = 'our own choice' }
    @{ Action = 'PowerShell pipeline executed'; Piece = 90; InsteadOfLabel = $false; Text = ' from script {}'; FieldPlace = 1; RecordKind = 'Windows PowerShell 800'; Field = 'ScriptName'; NoValue = @(); Grade = 'none'; RestsOn = 'our own choice' }
    @{ Action = 'PowerShell pipeline executed'; Piece = 91; InsteadOfLabel = $false; Text = ': {}'; FieldPlace = 1; RecordKind = 'Windows PowerShell 800'; Field = 'CommandLine'; NoValue = @(); Grade = 'none'; RestsOn = 'our own choice' }
    @{ Action = 'scheduled task ran'; Piece = 90; InsteadOfLabel = $false; Text = ': {}'; FieldPlace = 1; RecordKind = 'TaskScheduler 200'; Field = 'ActionName'; NoValue = @(); Grade = 'none'; RestsOn = 'our own choice' }
    @{ Action = 'scheduled task ran'; Piece = 90; InsteadOfLabel = $false; Text = ': {}'; FieldPlace = 2; RecordKind = 'TaskScheduler 201'; Field = 'ActionName'; NoValue = @(); Grade = 'none'; RestsOn = 'our own choice' }
    @{ Action = 'scheduled task ran'; Piece = 91; InsteadOfLabel = $false; Text = ', return code {}'; FieldPlace = 1; RecordKind = 'TaskScheduler 201'; Field = 'ResultCode'; NoValue = @('0'); Grade = 'none'; RestsOn = 'our own choice' }
    # A run that failed, or that Task Scheduler ended, and why: a 111 gives no
    # reason, and a 330 of the same run can stand beside it.
    @{ Action = 'scheduled task ran'; Piece = 92; InsteadOfLabel = $false; Text = ', failed with error {}'; FieldPlace = 1; RecordKind = 'TaskScheduler 103'; Field = 'ResultCode'; NoValue = @(); Grade = 'none'; RestsOn = 'our own choice' }
    @{ Action = 'scheduled task ran'; Piece = 92; InsteadOfLabel = $false; Text = ', failed with error {}'; FieldPlace = 2; RecordKind = 'TaskScheduler 202'; Field = 'ResultCode'; NoValue = @(); Grade = 'none'; RestsOn = 'our own choice' }
    @{ Action = 'scheduled task ran'; Piece = 93; InsteadOfLabel = $false; Text = ', ended by Task Scheduler'; FieldPlace = 1; RecordKind = 'TaskScheduler 329'; Field = 'TaskInstanceId'; NoValue = @(); Grade = 'none'; RestsOn = 'our own choice' }
    @{ Action = 'scheduled task ran'; Piece = 93; InsteadOfLabel = $false; Text = ', ended by Task Scheduler'; FieldPlace = 2; RecordKind = 'TaskScheduler 328'; Field = 'TaskInstanceId'; NoValue = @(); Grade = 'none'; RestsOn = 'our own choice' }
    @{ Action = 'scheduled task ran'; Piece = 93; InsteadOfLabel = $false; Text = ', ended by Task Scheduler'; FieldPlace = 3; RecordKind = 'TaskScheduler 330'; Field = 'TaskInstanceId'; NoValue = @(); Grade = 'none'; RestsOn = 'our own choice' }
    @{ Action = 'scheduled task ran'; Piece = 93; InsteadOfLabel = $false; Text = ', ended by Task Scheduler'; FieldPlace = 4; RecordKind = 'TaskScheduler 111'; Field = 'InstanceId'; NoValue = @(); Grade = 'none'; RestsOn = 'our own choice' }
    @{ Action = 'scheduled task ran'; Piece = 94; InsteadOfLabel = $false; Text = ' at the request of {}'; FieldPlace = 1; RecordKind = 'TaskScheduler 330'; Field = 'UserContext'; NoValue = @(); Grade = 'none'; RestsOn = 'our own choice' }
    @{ Action = 'scheduled task ran'; Piece = 95; InsteadOfLabel = $false; Text = ': it ran longer than the task allows'; FieldPlace = 1; RecordKind = 'TaskScheduler 329'; Field = 'TaskInstanceId'; NoValue = @(); Grade = 'none'; RestsOn = 'our own choice' }
    @{ Action = 'scheduled task ran'; Piece = 96; InsteadOfLabel = $false; Text = ': the computer was no longer idle'; FieldPlace = 1; RecordKind = 'TaskScheduler 328'; Field = 'TaskInstanceId'; NoValue = @(); Grade = 'none'; RestsOn = 'our own choice' }
    @{ Action = 'software installation finished'; Piece = 1; InsteadOfLabel = $false; Text = ': {}'; FieldPlace = 1; RecordKind = 'MsiInstaller 1033'; Field = 'Product'; NoValue = @(); Grade = 'none'; RestsOn = 'our own choice' }
    @{ Action = 'software installation finished'; Piece = 2; InsteadOfLabel = $false; Text = ' {}'; FieldPlace = 1; RecordKind = 'MsiInstaller 1033'; Field = 'Version'; NoValue = @(); Grade = 'none'; RestsOn = 'our own choice' }
    @{ Action = 'software installation finished'; Piece = 3; InsteadOfLabel = $false; Text = ', status {}'; FieldPlace = 1; RecordKind = 'MsiInstaller 1033'; Field = 'Status'; NoValue = @(); Grade = 'none'; RestsOn = 'our own choice' }
    @{ Action = 'system time changed'; Piece = 90; InsteadOfLabel = $false; Text = ', {}'; FieldPlace = 1; RecordKind = 'Kernel-General 1'; Field = 'ClockStep'; NoValue = @(); Grade = 'none'; RestsOn = 'our own choice' }
    @{ Action = 'system time changed'; Piece = 90; InsteadOfLabel = $false; Text = ', {}'; FieldPlace = 2; RecordKind = 'Security 4616'; Field = 'ClockStep'; NoValue = @(); Grade = 'none'; RestsOn = 'our own choice' }
    @{ Action = 'system time changed by application'; Piece = 90; InsteadOfLabel = $false; Text = ', {}'; FieldPlace = 1; RecordKind = 'Kernel-General 1'; Field = 'ClockStep'; NoValue = @(); Grade = 'none'; RestsOn = 'our own choice' }
    @{ Action = 'system time adjusted to time zone'; Piece = 90; InsteadOfLabel = $false; Text = ', {}'; FieldPlace = 1; RecordKind = 'Kernel-General 1'; Field = 'ClockStep'; NoValue = @(); Grade = 'none'; RestsOn = 'our own choice' }
    @{ Action = 'system time changed by Windows time'; Piece = 90; InsteadOfLabel = $false; Text = ', {}'; FieldPlace = 1; RecordKind = 'Kernel-General 1'; Field = 'ClockStep'; NoValue = @(); Grade = 'none'; RestsOn = 'our own choice' }
    @{ Action = 'system time changed by Windows time'; Piece = 90; InsteadOfLabel = $false; Text = ', {}'; FieldPlace = 2; RecordKind = 'Security 4616'; Field = 'ClockStep'; NoValue = @(); Grade = 'none'; RestsOn = 'our own choice' }
    @{ Action = 'system time synchronised with hardware clock'; Piece = 90; InsteadOfLabel = $false; Text = ', {}'; FieldPlace = 1; RecordKind = 'Kernel-General 1'; Field = 'ClockStep'; NoValue = @(); Grade = 'none'; RestsOn = 'our own choice' }
)
# The fields Details gives, in this order, for these records, the record's
# header last; a text that $DataParts splits (Data) only where it holds more
# than its parts. Where the knowledge base ranks a field other than the
# header's for the action and kind of record, its order comes first, and of
# these the ones it does not rank follow (Get-OwnDetailRow).
$OwnDetailOrder = @(
    @{ Action = 'PowerShell engine started'; RecordKind = 'Windows PowerShell 400'; Grade = 'none'; RestsOn = 'our own choice'
       Fields = @(
           'HostApplication', 'ScriptName', 'CommandLine', 'CommandName', 'CommandType', 'CommandPath', 'HostName', 'HostVersion',
           'EngineVersion', 'NewEngineState', 'PreviousEngineState', 'HostId', 'RunspaceId', 'PipelineId', 'SequenceNumber', 'Data', 'Binary',
           'Header/ProcessId', 'Header/UserId'
       ) }
    @{ Action = 'PowerShell engine stopped'; RecordKind = 'Windows PowerShell 403'; Grade = 'none'; RestsOn = 'our own choice'
       Fields = @(
           'HostApplication', 'ScriptName', 'CommandLine', 'CommandName', 'CommandType', 'CommandPath', 'HostName', 'HostVersion',
           'EngineVersion', 'NewEngineState', 'PreviousEngineState', 'HostId', 'RunspaceId', 'PipelineId', 'SequenceNumber', 'Data', 'Binary',
           'Header/ProcessId', 'Header/UserId'
       ) }
    @{ Action = 'PowerShell provider state changed'; RecordKind = 'Windows PowerShell 600'; Grade = 'none'; RestsOn = 'our own choice'
       Fields = @(
           'HostApplication', 'ProviderName', 'NewProviderState', 'ScriptName', 'CommandLine', 'CommandName', 'CommandType', 'CommandPath',
           'HostName', 'HostVersion', 'EngineVersion', 'HostId', 'RunspaceId', 'PipelineId', 'SequenceNumber', 'Data', 'Binary',
           'Header/ProcessId', 'Header/UserId'
       ) }
    @{ Action = 'PowerShell pipeline executed'; RecordKind = 'Windows PowerShell 800'; Grade = 'none'; RestsOn = 'our own choice'
       Fields = @(
           'CommandLine', 'ScriptName', 'CommandInvocations', 'UserId', 'HostApplication', 'HostName', 'HostVersion', 'EngineVersion', 'HostId',
           'RunspaceId', 'PipelineId', 'SequenceNumber', 'DetailSequence', 'DetailTotal', 'Data', 'Binary', 'Header/ProcessId', 'Header/UserId'
       ) }
    @{ Action = 'application error'; RecordKind = 'Application Error 1000'; Grade = 'none'; RestsOn = 'our own choice'
       Fields = @(
           'AppPath', 'AppName', 'AppVersion', 'ModulePath', 'ModuleName', 'ModuleVersion', 'ExceptionCode', 'FaultingOffset', 'ProcessId',
           'ProcessCreationTime', 'AppTimeStamp', 'ModuleTimeStamp', 'PackageFullName', 'PackageRelativeAppId', 'Data', 'Binary',
           'IntegratorReportId', 'Header/ProcessId', 'Header/UserId'
       ) }
    @{ Action = 'application hang'; RecordKind = 'Application Hang 1002'; Grade = 'none'; RestsOn = 'our own choice'
       Fields = @(
           'ExeFileName', 'AppName', 'AppVersion', 'HangType', 'ProcessId', 'StartTime', 'TerminationTime', 'PackageFullName',
           'PackageRelativeAppId', 'Data', 'Binary', 'ReportId', 'Header/ProcessId', 'Header/UserId'
       ) }
    @{ Action = 'Windows error report created'; RecordKind = 'Windows Error Reporting 1001'; Grade = 'none'; RestsOn = 'our own choice'
       Fields = @(
           'EventName', 'P1', 'P2', 'P3', 'P4', 'P5', 'P6', 'P7', 'P8', 'P9', 'P10', 'Response', 'CabId', 'Bucket', 'BucketType',
           'HashedBucket', 'ReportId', 'ReportStatus', 'Rechecking', 'StorePath', 'AttachedFiles', 'CabGuid', 'Data', 'Binary',
           'Header/ProcessId', 'Header/UserId'
       ) }
    @{ Action = 'software update installed'; RecordKind = 'MsiInstaller 1022'; Grade = 'none'; RestsOn = 'our own choice'
       Fields = @(
           'Product', 'Update', 'Data', 'Binary', 'Header/ProcessId', 'Header/UserId'
       ) }
    @{ Action = 'software installation finished'; RecordKind = 'MsiInstaller 1033'; Grade = 'none'; RestsOn = 'our own choice'
       Fields = @(
           'Product', 'Version', 'Status', 'Manufacturer', 'Language', 'Data', 'Binary', 'Header/ProcessId', 'Header/UserId'
       ) }
    @{ Action = 'software installed'; RecordKind = 'MsiInstaller 11707'; Grade = 'none'; RestsOn = 'our own choice'
       Fields = @(
           'Product', 'Message', 'Data', 'Binary', 'Header/ProcessId', 'Header/UserId'
       ) }
    @{ Action = 'file system filter loaded'; RecordKind = 'FilterManager 6'; Grade = 'none'; RestsOn = 'our own choice'
       Fields = @(
           'DeviceName', 'DeviceVersionMajor', 'DeviceVersionMinor', 'DeviceTime', 'FinalStatus', 'ExtraInfoString', 'FilterID',
           'DeviceNameLength', 'ExtraInfoLength', 'Header/ProcessId', 'Header/UserId'
       ) }
    @{ Action = 'service connect timed out'; RecordKind = 'System 7009'; Grade = 'none'; RestsOn = 'our own choice'
       Fields = @(
           'param2', 'param1', 'Binary', 'Header/ProcessId', 'Header/UserId'
       ) }
)
# What Details calls a value that its record leaves open, in place of the
# label below: Label for Field of RecordKind, a kind that is no event's, where
# the record's WhereField is WhereValue; not where a record of one of NotBeside
# is on the row, which gives the value itself.
$OpenValueLabels = @(
    @{ Label = 'Program path (by file name only)'; Field = 'FullPath'; RecordKind = 'Prefetch run'; WhereField = 'PathValidated'; WhereValue = 'False'; NotBeside = @('Security 4688', 'Sysmon 1') }
    @{ Label = 'Program name (first 29 characters)'; Field = 'ExecutableName'; RecordKind = 'Prefetch run'; WhereField = 'NameAtLimit'; WhereValue = 'True'; NotBeside = @() }
)
# What Details calls a field's value, in an analyst's words (ADR 0011): Label
# for Field of each of RecordKinds; of '', any kind that has no row of its
# own. A field of no row keeps its own name.
$FieldLabels = @(
    @{ Label = 'Access rights requested'; Field = 'AccessList'; RecordKinds = @('Security 4656', 'Security 5145') }
    @{ Label = 'Access rights used'; Field = 'AccessList'; RecordKinds = @('Security 4662', 'Security 4663') }
    @{ Label = 'Access mask'; Field = 'AccessMask'; RecordKinds = @('Security 4656', 'Security 4662', 'Security 4663') }
    @{ Label = 'Requested access mask'; Field = 'AccessMask'; RecordKinds = @('Security 4674') }
    @{ Label = 'Access check results'; Field = 'AccessReason'; RecordKinds = @('Security 4656', 'Security 5145') }
    @{ Label = 'Session account domain'; Field = 'AccountDomain'; RecordKinds = @('Security 4778', 'Security 4779') }
    @{ Label = 'Account expires'; Field = 'AccountExpires'; RecordKinds = @('Security 4720', 'Security 4738', 'Security 4741', 'Security 4742') }
    @{ Label = 'Runs as'; Field = 'AccountName'; RecordKinds = @('System 7045') }
    @{ Label = 'Session account'; Field = 'AccountName'; RecordKinds = @('Security 4778', 'Security 4779') }
    @{ Label = 'Action attempted'; Field = 'Action Name'; RecordKinds = @('Defender 1118', 'Defender 1119') }
    @{ Label = 'Action taken'; Field = 'Action Name'; RecordKinds = @('Defender 1117') }
    @{ Label = 'Task action'; Field = 'ActionName'; RecordKinds = @('TaskScheduler 200', 'TaskScheduler 201', 'TaskScheduler 202', 'TaskScheduler 203') }
    @{ Label = 'Network adapter'; Field = 'Adapter'; RecordKinds = @('WLAN-AutoConfig 11000') }
    @{ Label = 'Additional actions'; Field = 'Additional Actions String'; RecordKinds = @('Defender 1117') }
    @{ Label = 'Service add status'; Field = 'AddServiceID/AddServiceStatus'; RecordKinds = @('UserPnp 20003') }
    @{ Label = 'Device instance ID'; Field = 'AddServiceID/DeviceInstanceID'; RecordKinds = @('UserPnp 20003') }
    @{ Label = 'Driver file name'; Field = 'AddServiceID/DriverFileName'; RecordKinds = @('UserPnp 20003') }
    @{ Label = 'Service name'; Field = 'AddServiceID/ServiceName'; RecordKinds = @('UserPnp 20003') }
    @{ Label = 'Allowed to delegate to'; Field = 'AllowedToDelegateTo'; RecordKinds = @('Security 4738', 'Security 4742') }
    @{ Label = 'Program name'; Field = 'AppName'; RecordKinds = @('Application Error 1000', 'Application Hang 1002') }
    @{ Label = 'Program path'; Field = 'AppPath'; RecordKinds = @('Application Error 1000') }
    @{ Label = 'Process path'; Field = 'Application'; RecordKinds = @(
        'Security 5031', 'Security 5152', 'Security 5154', 'Security 5155', 'Security 5156', 'Security 5157', 'Security 5158', 'Security 5159'
    ) }
    @{ Label = 'Archived by Sysmon'; Field = 'Archived'; RecordKinds = @('Sysmon 23') }
    @{ Label = 'Modified attribute'; Field = 'AttributeLDAPDisplayName'; RecordKinds = @('Security 5136') }
    @{ Label = 'Value added or deleted'; Field = 'AttributeValue'; RecordKinds = @('Security 5136') }
    @{ Label = 'Audit policy changes'; Field = 'AuditPolicyChanges'; RecordKinds = @('Security 4719') }
    @{ Label = 'Authentication algorithm'; Field = 'Auth'; RecordKinds = @('WLAN-AutoConfig 11000') }
    @{ Label = 'Authentication algorithm'; Field = 'AuthenticationAlgorithm'; RecordKinds = @('WLAN-AutoConfig 8001') }
    @{ Label = 'Authentication package'; Field = 'AuthenticationPackage'; RecordKinds = @('Security 4649') }
    @{ Label = 'Authentication package'; Field = 'AuthenticationPackageName'; RecordKinds = @('Security 4624', 'Security 4625') }
    @{ Label = 'Authentication failure message'; Field = 'authFailureMessage'; RecordKinds = @('WinRM 161') }
    @{ Label = 'Host last known running'; Field = 'Binary'; RecordKinds = @('EventLog 6008') }
    @{ Label = 'Two GUIDs, as bytes'; Field = 'Binary'; RecordKinds = @('MsiInstaller 1022') }
    @{ Label = 'Product code, as bytes'; Field = 'Binary'; RecordKinds = @('MsiInstaller 11707') }
    @{ Label = 'Boot type'; Field = 'BootType'; RecordKinds = @('Kernel-Boot 27') }
    @{ Label = 'Host last known running, the host''s local time'; Field = 'Data'; RecordKinds = @('EventLog 6008') }
    @{ Label = 'Boot mode'; Field = 'BootMode'; RecordKinds = @('Kernel-General 12') }
    @{ Label = 'Wireless network type'; Field = 'BSSType'; RecordKinds = @(
        'WLAN-AutoConfig 8001', 'WLAN-AutoConfig 8002', 'WLAN-AutoConfig 8003', 'WLAN-AutoConfig 11000'
    ) }
    @{ Label = 'Bug check code'; Field = 'BugcheckCode'; RecordKinds = @('Kernel-Power 41') }
    @{ Label = 'Bug check parameter 1'; Field = 'BugcheckParameter1'; RecordKinds = @('Kernel-Power 41') }
    @{ Label = 'Bug check parameter 2'; Field = 'BugcheckParameter2'; RecordKinds = @('Kernel-Power 41') }
    @{ Label = 'Bug check parameter 3'; Field = 'BugcheckParameter3'; RecordKinds = @('Kernel-Power 41') }
    @{ Label = 'Bug check parameter 4'; Field = 'BugcheckParameter4'; RecordKinds = @('Kernel-Power 41') }
    @{ Label = 'Servicing base build'; Field = 'BuildVersion'; RecordKinds = @('Kernel-General 12') }
    @{ Label = 'Process path'; Field = 'CallerProcessName'; RecordKinds = @('Security 4798', 'Security 4799') }
    @{ Label = 'Call trace'; Field = 'CallTrace'; RecordKinds = @('Sysmon 10') }
    @{ Label = 'Threat category'; Field = 'Category Name'; RecordKinds = @(
        'Defender 1006', 'Defender 1007', 'Defender 1015', 'Defender 1116', 'Defender 1117'
    ) }
    @{ Label = 'Audit category'; Field = 'CategoryId'; RecordKinds = @('Security 4719') }
    @{ Label = 'Tamper protection action'; Field = 'Changed Type'; RecordKinds = @('Defender 5013') }
    @{ Label = 'Encryption algorithm'; Field = 'Cipher'; RecordKinds = @('WLAN-AutoConfig 11000') }
    @{ Label = 'Encryption algorithm'; Field = 'CipherAlgorithm'; RecordKinds = @('WLAN-AutoConfig 8001') }
    @{ Label = 'Device class GUID'; Field = 'ClassId'; RecordKinds = @('Security 6416', 'Security 6422', 'Security 6423') }
    @{ Label = 'Device class'; Field = 'ClassName'; RecordKinds = @('Security 6416', 'Security 6422', 'Security 6423') }
    @{ Label = 'Action attempted'; Field = 'Cleaning Action'; RecordKinds = @('Defender 1008') }
    @{ Label = 'Action taken'; Field = 'Cleaning Action'; RecordKinds = @('Defender 1007') }
    @{ Label = 'Source address'; Field = 'ClientAddress'; RecordKinds = @('Security 4778', 'Security 4779') }
    @{ Label = 'Source address and port'; Field = 'ClientIP'; RecordKinds = @('RdpCoreTS 131') }
    @{ Label = 'Source host'; Field = 'ClientName'; RecordKinds = @('Security 4778', 'Security 4779') }
    @{ Label = 'Hardware clock at change'; Field = 'CmosTime'; RecordKinds = @('Kernel-General 1') }
    @{ Label = 'Program path (one of these, by file name only)'; Field = 'CandidatePath'; RecordKinds = @('Prefetch run') }
    @{ Label = 'Command invocations'; Field = 'CommandInvocations'; RecordKinds = @('Windows PowerShell 800') }
    @{ Label = 'Command line'; Field = 'CommandLine'; RecordKinds = @('Security 4688', 'Sysmon 1') }
    @{ Label = 'Pipeline command'; Field = 'CommandLine'; RecordKinds = @('Windows PowerShell 800') }
    @{ Label = 'Compatible IDs'; Field = 'CompatibleIds'; RecordKinds = @('Security 6416', 'Security 6422', 'Security 6423') }
    @{ Label = 'Configuration file'; Field = 'Configuration'; RecordKinds = @('Sysmon 16') }
    @{ Label = 'Feature configuration'; Field = 'Configuration'; RecordKinds = @('Defender 5004') }
    @{ Label = 'Configuration file hash'; Field = 'ConfigurationFileHash'; RecordKinds = @('Sysmon 16') }
    @{ Label = 'Destination connection string'; Field = 'connection'; RecordKinds = @('WinRM 6') }
    @{ Label = 'Connection mode'; Field = 'ConnectionMode'; RecordKinds = @('WLAN-AutoConfig 8001', 'WLAN-AutoConfig 8002', 'WLAN-AutoConfig 8003') }
    @{ Label = 'Connection name'; Field = 'ConnectionName'; RecordKinds = @('RdpCoreTS 65', 'RdpCoreTS 66') }
    @{ Label = 'Transport protocol'; Field = 'ConnType'; RecordKinds = @('RdpCoreTS 131') }
    @{ Label = 'Contents'; Field = 'Contents'; RecordKinds = @('Sysmon 15') }
    @{ Label = 'Execution context'; Field = 'ContextInfo'; RecordKinds = @('PowerShell 4103') }
    @{ Label = 'Creation time given'; Field = 'CreationUtcTime'; RecordKinds = @('Sysmon 15') }
    @{ Label = 'File creation time'; Field = 'CreationUtcTime'; RecordKinds = @('Sysmon 11') }
    @{ Label = 'New creation time'; Field = 'CreationUtcTime'; RecordKinds = @('Sysmon 2') }
    @{ Label = 'Cryptographic algorithms'; Field = 'CryptoAlgorithms'; RecordKinds = @('Security 4694', 'Security 4695') }
    @{ Label = 'New engine version'; Field = 'Current Engine Version'; RecordKinds = @('Defender 2003') }
    @{ Label = 'New security intelligence version'; Field = 'Current security intelligence Version'; RecordKinds = @('Defender 2001') }
    @{ Label = 'New security intelligence version'; Field = 'Current Signature Version'; RecordKinds = @('Defender 2001') }
    @{ Label = 'Data description'; Field = 'DataDescription'; RecordKinds = @('Security 4694', 'Security 4695') }
    @{ Label = 'Destination address'; Field = 'DestAddress'; RecordKinds = @('Security 5152', 'Security 5156', 'Security 5157') }
    @{ Label = 'Destination replication agent'; Field = 'DestinationDRA'; RecordKinds = @('Security 4929') }
    @{ Label = 'Destination host'; Field = 'DestinationHostname'; RecordKinds = @('Sysmon 3') }
    @{ Label = 'Destination address'; Field = 'DestinationIp'; RecordKinds = @('Sysmon 3') }
    @{ Label = 'Destination port'; Field = 'DestinationPort'; RecordKinds = @('Sysmon 3') }
    @{ Label = 'Destination port'; Field = 'DestPort'; RecordKinds = @('Security 5152', 'Security 5156', 'Security 5157') }
    @{ Label = 'Registry value data'; Field = 'Details'; RecordKinds = @('Sysmon 13') }
    @{ Label = 'Detection time'; Field = 'Detection Time'; RecordKinds = @('Defender 1116', 'Defender 1117', 'Defender 1118', 'Defender 1119') }
    @{ Label = 'User given for detection'; Field = 'Detection User'; RecordKinds = @(
        'Defender 1116', 'Defender 1117', 'Defender 1118', 'Defender 1119'
    ) }
    @{ Label = 'Device read'; Field = 'Device'; RecordKinds = @('Sysmon 9') }
    @{ Label = 'Device description'; Field = 'DeviceDescription'; RecordKinds = @('Security 6416', 'Security 6422', 'Security 6423') }
    @{ Label = 'Interface GUID'; Field = 'DeviceGuid'; RecordKinds = @('WLAN-AutoConfig 11000') }
    @{ Label = 'Device instance path'; Field = 'DeviceId'; RecordKinds = @('Security 6416', 'Security 6422', 'Security 6423') }
    @{ Label = 'Filter driver'; Field = 'DeviceName'; RecordKinds = @('FilterManager 6') }
    @{ Label = 'Direction'; Field = 'Direction'; RecordKinds = @('Security 5152', 'Security 5156', 'Security 5157') }
    @{ Label = 'DNS host name'; Field = 'DnsHostName'; RecordKinds = @('Security 4741') }
    @{ Label = 'Domain given'; Field = 'Domain'; RecordKinds = @(
        'Defender 1000', 'Defender 1001', 'Defender 1002', 'Defender 1005', 'Defender 1006', 'Defender 1007', 'Defender 1008', 'Defender 1010'
        'Defender 1013'
    ) }
    @{ Label = 'Domain connected to'; Field = 'DomainName'; RecordKinds = @('RDPClient 1027') }
    @{ Label = 'Active Directory domain'; Field = 'DSName'; RecordKinds = @('Security 5141') }
    @{ Label = 'PowerShell engine version'; Field = 'EngineVersion'; RecordKinds = @(
        'Windows PowerShell 400', 'Windows PowerShell 403', 'Windows PowerShell 600', 'Windows PowerShell 800'
    ) }
    @{ Label = 'Error code'; Field = 'Error Code'; RecordKinds = @(
        'Defender 1005', 'Defender 1008', 'Defender 1010', 'Defender 1118', 'Defender 1119', 'Defender 2001', 'Defender 2003', 'Defender 2004'
        'Defender 3002'
    ) }
    @{ Label = 'Error description'; Field = 'Error Description'; RecordKinds = @(
        'Defender 1005', 'Defender 1008', 'Defender 1010', 'Defender 1118', 'Defender 1119', 'Defender 2001', 'Defender 2003', 'Defender 2004'
        'Defender 3002'
    ) }
    @{ Label = 'Error code'; Field = 'errorCode'; RecordKinds = @('WinRM 142') }
    @{ Label = 'Diagnosis text'; Field = 'EventDescription'; RecordKinds = @('Diagnostics-Networking 6100') }
    @{ Label = 'Event name'; Field = 'EventName'; RecordKinds = @('Windows Error Reporting 1001') }
    @{ Label = 'Source address'; Field = 'EventXML/Address'; RecordKinds = @(
        'LocalSessionManager 21', 'LocalSessionManager 22', 'LocalSessionManager 24', 'LocalSessionManager 25'
    ) }
    @{ Label = 'Listener name'; Field = 'EventXML/listenerName'; RecordKinds = @('RemoteConnectionManager 261') }
    @{ Label = 'Target account'; Field = 'EventXML/Param1'; RecordKinds = @('RemoteConnectionManager 1149') }
    @{ Label = 'Target account domain'; Field = 'EventXML/Param2'; RecordKinds = @('RemoteConnectionManager 1149') }
    @{ Label = 'Source address'; Field = 'EventXML/Param3'; RecordKinds = @('RemoteConnectionManager 1149') }
    @{ Label = 'Disconnect reason code'; Field = 'EventXML/Reason'; RecordKinds = @('LocalSessionManager 40') }
    @{ Label = 'Session ID'; Field = 'EventXML/Session'; RecordKinds = @('LocalSessionManager 40') }
    @{ Label = 'Session ID'; Field = 'EventXML/SessionID'; RecordKinds = @(
        'LocalSessionManager 21', 'LocalSessionManager 22', 'LocalSessionManager 23', 'LocalSessionManager 24', 'LocalSessionManager 25'
        'LocalSessionManager 41'
    ) }
    @{ Label = 'Session ID'; Field = 'EventXML/TargetSession'; RecordKinds = @('LocalSessionManager 39') }
    @{ Label = 'Logged-off account'; Field = 'EventXML/User'; RecordKinds = @('LocalSessionManager 23') }
    @{ Label = 'Logged-on account'; Field = 'EventXML/User'; RecordKinds = @(
        'LocalSessionManager 21', 'LocalSessionManager 22', 'LocalSessionManager 41'
    ) }
    @{ Label = 'Session account'; Field = 'EventXML/User'; RecordKinds = @('LocalSessionManager 24', 'LocalSessionManager 25') }
    @{ Label = 'Exception code'; Field = 'ExceptionCode'; RecordKinds = @('Application Error 1000') }
    @{ Label = 'Program name'; Field = 'ExecutableName'; RecordKinds = @('Prefetch run') }
    @{ Label = 'Program path'; Field = 'ExeFileName'; RecordKinds = @('Application Hang 1002') }
    @{ Label = 'Status code'; Field = 'FailureId'; RecordKinds = @('Security 4693') }
    @{ Label = 'Failure reason'; Field = 'FailureReason'; RecordKinds = @('WLAN-AutoConfig 8002') }
    @{ Label = 'Status code'; Field = 'FailureReason'; RecordKinds = @('Security 4692', 'Security 4694', 'Security 4695') }
    @{ Label = 'Protection feature'; Field = 'Feature Name'; RecordKinds = @('Defender 3002', 'Defender 5004') }
    @{ Label = 'Program path'; Field = 'FullPath'; RecordKinds = @('Prefetch run') }
    @{ Label = 'Access mask'; Field = 'GrantedAccess'; RecordKinds = @('Sysmon 10') }
    @{ Label = 'Handle ID'; Field = 'HandleId'; RecordKinds = @('Security 4660') }
    @{ Label = 'Kind of hang'; Field = 'HangType'; RecordKinds = @('Application Hang 1002') }
    @{ Label = 'Hardware IDs'; Field = 'HardwareIds'; RecordKinds = @('Security 6422', 'Security 6423') }
    @{ Label = 'Hashes'; Field = 'Hash'; RecordKinds = @('Sysmon 15') }
    @{ Label = 'Driver hashes'; Field = 'Hashes'; RecordKinds = @('Sysmon 6') }
    @{ Label = 'File hashes'; Field = 'Hashes'; RecordKinds = @('Sysmon 23', 'Sysmon 26') }
    @{ Label = 'Module hashes'; Field = 'Hashes'; RecordKinds = @('Sysmon 7') }
    @{ Label = 'Process file hashes'; Field = 'Hashes'; RecordKinds = @('Sysmon 1') }
    @{ Label = 'Record header process ID'; Field = 'Header/ProcessId'; RecordKinds = @('') }
    @{ Label = 'Acting account SID'; Field = 'Header/UserId'; RecordKinds = @('Kernel-General 1', 'System 104', 'System 7045') }
    @{ Label = 'Record header user SID'; Field = 'Header/UserId'; RecordKinds = @('') }
    @{ Label = 'Helper class name'; Field = 'HelperClassName'; RecordKinds = @('Diagnostics-Networking 6100') }
    @{ Label = 'Host application'; Field = 'HostApplication'; RecordKinds = @(
        'Windows PowerShell 400', 'Windows PowerShell 403', 'Windows PowerShell 600', 'Windows PowerShell 800'
    ) }
    @{ Label = 'PowerShell host ID'; Field = 'HostId'; RecordKinds = @(
        'Windows PowerShell 400', 'Windows PowerShell 403', 'Windows PowerShell 600', 'Windows PowerShell 800'
    ) }
    @{ Label = 'PowerShell host'; Field = 'HostName'; RecordKinds = @(
        'Windows PowerShell 400', 'Windows PowerShell 403', 'Windows PowerShell 600', 'Windows PowerShell 800'
    ) }
    @{ Label = 'PowerShell host version'; Field = 'HostVersion'; RecordKinds = @(
        'Windows PowerShell 400', 'Windows PowerShell 403', 'Windows PowerShell 600', 'Windows PowerShell 800'
    ) }
    @{ Label = 'New process path'; Field = 'Image'; RecordKinds = @('Sysmon 1') }
    @{ Label = 'Process'; Field = 'Image'; RecordKinds = @('Sysmon 3', 'Sysmon 9') }
    @{ Label = 'Process path'; Field = 'Image'; RecordKinds = @(
        'Sysmon 2', 'Sysmon 5', 'Sysmon 7', 'Sysmon 11', 'Sysmon 13', 'Sysmon 14', 'Sysmon 15', 'Sysmon 17', 'Sysmon 18', 'Sysmon 22', 'Sysmon 23'
        'Sysmon 26'
    ) }
    @{ Label = 'Driver path'; Field = 'ImageLoaded'; RecordKinds = @('Sysmon 6') }
    @{ Label = 'Module path'; Field = 'ImageLoaded'; RecordKinds = @('Sysmon 7') }
    @{ Label = 'Service binary path'; Field = 'ImagePath'; RecordKinds = @('System 7045') }
    @{ Label = 'Initiated by process'; Field = 'Initiated'; RecordKinds = @('Sysmon 3') }
    @{ Label = 'Device instance ID'; Field = 'InstallDeviceID/DeviceInstanceID'; RecordKinds = @('UserPnp 20001') }
    @{ Label = 'Driver description'; Field = 'InstallDeviceID/DriverDescription'; RecordKinds = @('UserPnp 20001') }
    @{ Label = 'Driver name'; Field = 'InstallDeviceID/DriverName'; RecordKinds = @('UserPnp 20001') }
    @{ Label = 'Driver provider'; Field = 'InstallDeviceID/DriverProvider'; RecordKinds = @('UserPnp 20001') }
    @{ Label = 'Driver version'; Field = 'InstallDeviceID/DriverVersion'; RecordKinds = @('UserPnp 20001') }
    @{ Label = 'Install status'; Field = 'InstallDeviceID/InstallStatus'; RecordKinds = @('UserPnp 20001') }
    @{ Label = 'Setup class'; Field = 'InstallDeviceID/SetupClass'; RecordKinds = @('UserPnp 20001') }
    @{ Label = 'Runspace pool instance ID'; Field = 'InstanceId'; RecordKinds = @('PowerShell 8194') }
    @{ Label = 'Task instance ID'; Field = 'InstanceId'; RecordKinds = @('TaskScheduler 100', 'TaskScheduler 102', 'TaskScheduler 103', 'TaskScheduler 111', 'TaskScheduler 119') }
    @{ Label = 'Error report ID'; Field = 'IntegratorReportId'; RecordKinds = @('Application Error 1000') }
    @{ Label = 'Integrity level'; Field = 'IntegrityLevel'; RecordKinds = @('Sysmon 1') }
    @{ Label = 'Network adapter'; Field = 'InterfaceDescription'; RecordKinds = @(
        'WLAN-AutoConfig 8001', 'WLAN-AutoConfig 8002', 'WLAN-AutoConfig 8003'
    ) }
    @{ Label = 'Interface GUID'; Field = 'InterfaceGuid'; RecordKinds = @('WLAN-AutoConfig 8001', 'WLAN-AutoConfig 8002', 'WLAN-AutoConfig 8003') }
    @{ Label = 'Address in the record'; Field = 'IpAddress'; RecordKinds = @('Security 4648') }
    @{ Label = 'Source address'; Field = 'IpAddress'; RecordKinds = @(
        'Security 4624', 'Security 4625', 'Security 4768', 'Security 4769', 'Security 4770', 'Security 4771', 'Security 5140', 'Security 5145'
    ) }
    @{ Label = 'Port in the record'; Field = 'IpPort'; RecordKinds = @('Security 4648') }
    @{ Label = 'Source port'; Field = 'IpPort'; RecordKinds = @(
        'Security 4624', 'Security 4625', 'Security 4768', 'Security 4769', 'Security 4770', 'Security 4771', 'Security 5140', 'Security 5145'
    ) }
    @{ Label = 'Language code'; Field = 'Language'; RecordKinds = @('MsiInstaller 1033') }
    @{ Label = 'Launch asked for'; Field = 'LastAccessedTime'; RecordKinds = @('RecentApps entry') }
    @{ Label = 'Launch asked for'; Field = 'LastRunTime'; RecordKinds = @('UserAssist value', 'UserAssist shortcut') }
    @{ Label = 'Launch count in RecentApps'; Field = 'LaunchCount'; RecordKinds = @('RecentApps entry') }
    @{ Label = 'Launch count in UserAssist'; Field = 'LaunchCount'; RecordKinds = @('UserAssist value') }
    @{ Label = 'Launch count of the shortcut'; Field = 'LaunchCount'; RecordKinds = @('UserAssist shortcut') }
    @{ Label = 'Launched'; Field = 'Launched'; RecordKinds = @('UserAssist value', 'RecentApps entry') }
    @{ Label = 'Adapter MAC address'; Field = 'LocalMac'; RecordKinds = @('WLAN-AutoConfig 11000') }
    @{ Label = 'Device location'; Field = 'LocationInformation'; RecordKinds = @('Security 6416', 'Security 6422', 'Security 6423') }
    @{ Label = 'Backup path'; Field = 'LogFileCleared/BackupPath'; RecordKinds = @('System 104') }
    @{ Label = 'Cleared log'; Field = 'LogFileCleared/Channel'; RecordKinds = @('System 104') }
    @{ Label = 'Acting account domain'; Field = 'LogFileCleared/SubjectDomainName'; RecordKinds = @('Security 1102', 'System 104') }
    @{ Label = 'Acting logon ID'; Field = 'LogFileCleared/SubjectLogonId'; RecordKinds = @('Security 1102') }
    @{ Label = 'Acting account'; Field = 'LogFileCleared/SubjectUserName'; RecordKinds = @('Security 1102', 'System 104') }
    @{ Label = 'Acting account SID'; Field = 'LogFileCleared/SubjectUserSid'; RecordKinds = @('Security 1102') }
    @{ Label = 'Runs as logon ID'; Field = 'LogonId'; RecordKinds = @('Sysmon 1') }
    @{ Label = 'Session logon ID'; Field = 'LogonID'; RecordKinds = @('Security 4778', 'Security 4779') }
    @{ Label = 'Logon process'; Field = 'LogonProcessName'; RecordKinds = @('Security 4624', 'Security 4625', 'Security 4649') }
    @{ Label = 'Logon type'; Field = 'LogonType'; RecordKinds = @('Security 4624', 'Security 4625', 'Security 4634') }
    @{ Label = 'Major version'; Field = 'MajorVersion'; RecordKinds = @('Kernel-General 12') }
    @{ Label = 'Integrity level SID'; Field = 'MandatoryLabel'; RecordKinds = @('Security 4688') }
    @{ Label = 'Manufacturer'; Field = 'Manufacturer'; RecordKinds = @('MsiInstaller 1033') }
    @{ Label = 'Master key ID'; Field = 'MasterKeyId'; RecordKinds = @('Security 4692', 'Security 4693', 'Security 4694', 'Security 4695') }
    @{ Label = 'Max runspaces given'; Field = 'MaxRunspaces'; RecordKinds = @('PowerShell 8194') }
    @{ Label = 'Added member'; Field = 'MemberName'; RecordKinds = @(
        'Security 4728', 'Security 4732', 'Security 4746', 'Security 4751', 'Security 4756', 'Security 4761'
    ) }
    @{ Label = 'Removed member'; Field = 'MemberName'; RecordKinds = @(
        'Security 4729', 'Security 4733', 'Security 4747', 'Security 4752', 'Security 4757', 'Security 4762'
    ) }
    @{ Label = 'Membership expiration time'; Field = 'MembershipExpirationTime'; RecordKinds = @(
        'Security 4728', 'Security 4732', 'Security 4746', 'Security 4751', 'Security 4756', 'Security 4761'
    ) }
    @{ Label = 'Added member SID'; Field = 'MemberSid'; RecordKinds = @(
        'Security 4728', 'Security 4732', 'Security 4746', 'Security 4751', 'Security 4756', 'Security 4761'
    ) }
    @{ Label = 'Removed member SID'; Field = 'MemberSid'; RecordKinds = @(
        'Security 4729', 'Security 4733', 'Security 4747', 'Security 4752', 'Security 4757', 'Security 4762'
    ) }
    @{ Label = 'Installer message'; Field = 'Message'; RecordKinds = @('MsiInstaller 11707') }
    @{ Label = 'Script block part number'; Field = 'MessageNumber'; RecordKinds = @('PowerShell 4104') }
    @{ Label = 'Script block part count'; Field = 'MessageTotal'; RecordKinds = @('PowerShell 4104') }
    @{ Label = 'Minor version'; Field = 'MinorVersion'; RecordKinds = @('Kernel-General 12') }
    @{ Label = 'Min runspaces given'; Field = 'MinRunspaces'; RecordKinds = @('PowerShell 8194') }
    @{ Label = 'Module name'; Field = 'ModuleName'; RecordKinds = @('Application Error 1000') }
    @{ Label = 'Module path'; Field = 'ModulePath'; RecordKinds = @('Application Error 1000') }
    @{ Label = 'Removed naming context'; Field = 'NamingContext'; RecordKinds = @('Security 4929') }
    @{ Label = 'New configuration value'; Field = 'New Value'; RecordKinds = @('Defender 5007') }
    @{ Label = 'New time zone bias'; Field = 'NewBias'; RecordKinds = @('Kernel-General 22') }
    @{ Label = 'New date'; Field = 'NewDate'; RecordKinds = @('Security 4616') }
    @{ Label = 'New engine state'; Field = 'NewEngineState'; RecordKinds = @('Windows PowerShell 400', 'Windows PowerShell 403') }
    @{ Label = 'New user limit'; Field = 'NewMaxUsers'; RecordKinds = @('Security 5143') }
    @{ Label = 'New registry path'; Field = 'NewName'; RecordKinds = @('Sysmon 14') }
    @{ Label = 'New object DN'; Field = 'NewObjectDN'; RecordKinds = @('Security 5138', 'Security 5139') }
    @{ Label = 'New process path'; Field = 'NewProcessName'; RecordKinds = @('Security 4688') }
    @{ Label = 'New provider state'; Field = 'NewProviderState'; RecordKinds = @('Windows PowerShell 600') }
    @{ Label = 'New share comment'; Field = 'NewRemark'; RecordKinds = @('Security 5143') }
    @{ Label = 'New security descriptor'; Field = 'NewSd'; RecordKinds = @('Security 4670') }
    @{ Label = 'New security descriptor'; Field = 'NewSD'; RecordKinds = @('Security 5143') }
    @{ Label = 'New offline caching flags'; Field = 'NewShareFlags'; RecordKinds = @('Security 5143') }
    @{ Label = 'New account name'; Field = 'NewTargetUserName'; RecordKinds = @('Security 4781') }
    @{ Label = 'Clock after the change'; Field = 'NewTime'; RecordKinds = @('Kernel-General 1', 'Security 4616') }
    @{ Label = 'New UserAccountControl flags'; Field = 'NewUacValue'; RecordKinds = @('Security 4741', 'Security 4742') }
    @{ Label = 'New value data'; Field = 'NewValue'; RecordKinds = @('Security 4657') }
    @{ Label = 'New value type'; Field = 'NewValueType'; RecordKinds = @('Security 4657') }
    @{ Label = 'Hidden network'; Field = 'NonBroadcast'; RecordKinds = @('WLAN-AutoConfig 8001') }
    @{ Label = 'Object class'; Field = 'ObjectClass'; RecordKinds = @(
        'Security 5136', 'Security 5137', 'Security 5138', 'Security 5139', 'Security 5141'
    ) }
    @{ Label = 'Object DN'; Field = 'ObjectDN'; RecordKinds = @('Security 5136', 'Security 5137', 'Security 5141') }
    @{ Label = 'Directory object'; Field = 'ObjectName'; RecordKinds = @('Security 4662') }
    @{ Label = 'Object name'; Field = 'ObjectName'; RecordKinds = @('Security 4656', 'Security 4663', 'Security 4670', 'Security 4674') }
    @{ Label = 'Registry key'; Field = 'ObjectName'; RecordKinds = @('Security 4657') }
    @{ Label = 'Calling subsystem'; Field = 'ObjectServer'; RecordKinds = @('Security 4673', 'Security 4674') }
    @{ Label = 'Object type'; Field = 'ObjectType'; RecordKinds = @(
        'Security 4656', 'Security 4662', 'Security 4663', 'Security 4670', 'Security 4674'
    ) }
    @{ Label = 'Registry value name'; Field = 'ObjectValueName'; RecordKinds = @('Security 4657') }
    @{ Label = 'Old configuration value'; Field = 'Old Value'; RecordKinds = @('Defender 5007') }
    @{ Label = 'Old time zone bias'; Field = 'OldBias'; RecordKinds = @('Kernel-General 22') }
    @{ Label = 'Old user limit'; Field = 'OldMaxUsers'; RecordKinds = @('Security 5143') }
    @{ Label = 'Old object DN'; Field = 'OldObjectDN'; RecordKinds = @('Security 5138', 'Security 5139') }
    @{ Label = 'Old share comment'; Field = 'OldRemark'; RecordKinds = @('Security 5143') }
    @{ Label = 'Old security descriptor'; Field = 'OldSd'; RecordKinds = @('Security 4670') }
    @{ Label = 'Old security descriptor'; Field = 'OldSD'; RecordKinds = @('Security 5143') }
    @{ Label = 'Old offline caching flags'; Field = 'OldShareFlags'; RecordKinds = @('Security 5143') }
    @{ Label = 'Old account name'; Field = 'OldTargetUserName'; RecordKinds = @('Security 4781') }
    @{ Label = 'Clock before the change'; Field = 'OldTime'; RecordKinds = @('Kernel-General 1') }
    @{ Label = 'Old value data'; Field = 'OldValue'; RecordKinds = @('Security 4657') }
    @{ Label = 'Old value type'; Field = 'OldValueType'; RecordKinds = @('Security 4657') }
    @{ Label = '802.1X enabled'; Field = 'OnexEnabled'; RecordKinds = @('WLAN-AutoConfig 8001', 'WLAN-AutoConfig 11000') }
    @{ Label = 'WMI event consumer'; Field = 'Operation_ESStoConsumerBinding/CONSUMER'; RecordKinds = @('WMI-Activity 5861') }
    @{ Label = 'WMI event filter'; Field = 'Operation_ESStoConsumerBinding/ESS'; RecordKinds = @('WMI-Activity 5861') }
    @{ Label = 'WMI namespace'; Field = 'Operation_ESStoConsumerBinding/Namespace'; RecordKinds = @('WMI-Activity 5861') }
    @{ Label = 'Filter and consumer definitions'; Field = 'Operation_ESStoConsumerBinding/PossibleCause'; RecordKinds = @('WMI-Activity 5861') }
    @{ Label = 'Provider start result code'; Field = 'Operation_StartedOperational/Code'; RecordKinds = @('WMI-Activity 5857') }
    @{ Label = 'Provider host process'; Field = 'Operation_StartedOperational/HostProcess'; RecordKinds = @('WMI-Activity 5857') }
    @{ Label = 'Provider host process ID'; Field = 'Operation_StartedOperational/ProcessID'; RecordKinds = @('WMI-Activity 5857') }
    @{ Label = 'WMI provider'; Field = 'Operation_StartedOperational/ProviderName'; RecordKinds = @('WMI-Activity 5857') }
    @{ Label = 'WMI provider path'; Field = 'Operation_StartedOperational/ProviderPath'; RecordKinds = @('WMI-Activity 5857') }
    @{ Label = 'Client machine given'; Field = 'Operation_TemporaryEssStarted/ClientMachine'; RecordKinds = @('WMI-Activity 5860') }
    @{ Label = 'WMI namespace'; Field = 'Operation_TemporaryEssStarted/NamespaceName'; RecordKinds = @('WMI-Activity 5860') }
    @{ Label = 'Registration type'; Field = 'Operation_TemporaryEssStarted/PossibleCause'; RecordKinds = @('WMI-Activity 5860') }
    @{ Label = 'Client process ID given'; Field = 'Operation_TemporaryEssStarted/Processid'; RecordKinds = @('WMI-Activity 5860') }
    @{ Label = 'WMI event query'; Field = 'Operation_TemporaryEssStarted/Query'; RecordKinds = @('WMI-Activity 5860') }
    @{ Label = 'User given'; Field = 'Operation_TemporaryEssStarted/User'; RecordKinds = @('WMI-Activity 5860') }
    @{ Label = 'WinRM operation'; Field = 'operationName'; RecordKinds = @('WinRM 142') }
    @{ Label = 'Operation type'; Field = 'OperationType'; RecordKinds = @('Security 4657', 'Security 4662', 'Security 5136') }
    @{ Label = 'Authentication package'; Field = 'PackageName'; RecordKinds = @('Security 4776') }
    @{ Label = 'Initiating process'; Field = 'param1'; RecordKinds = @('User32 1074') }
    @{ Label = 'Listener process ID'; Field = 'param1'; RecordKinds = @('PowerShell 53504') }
    @{ Label = 'New runspace state'; Field = 'param1'; RecordKinds = @('PowerShell 8197') }
    @{ Label = 'Runspace instance ID'; Field = 'param1'; RecordKinds = @('PowerShell 8193') }
    @{ Label = 'Service'; Field = 'param1'; RecordKinds = @('System 7034', 'System 7036', 'System 7040') }
    @{ Label = 'Time-out (ms)'; Field = 'param1'; RecordKinds = @('System 7009') }
    @{ Label = 'Listener AppDomain'; Field = 'param2'; RecordKinds = @('PowerShell 53504') }
    @{ Label = 'New service state'; Field = 'param2'; RecordKinds = @('System 7036') }
    @{ Label = 'Old start type'; Field = 'param2'; RecordKinds = @('System 7040') }
    @{ Label = 'Service'; Field = 'param2'; RecordKinds = @('System 7009') }
    @{ Label = 'Shutdown host'; Field = 'param2'; RecordKinds = @('User32 1074') }
    @{ Label = 'Unexpected termination count'; Field = 'param2'; RecordKinds = @('System 7034') }
    @{ Label = 'New start type'; Field = 'param3'; RecordKinds = @('System 7040') }
    @{ Label = 'Shutdown reason'; Field = 'param3'; RecordKinds = @('User32 1074') }
    @{ Label = 'Shutdown reason code'; Field = 'param4'; RecordKinds = @('User32 1074') }
    @{ Label = 'Shutdown type'; Field = 'param5'; RecordKinds = @('User32 1074') }
    @{ Label = 'Shutdown comment'; Field = 'param6'; RecordKinds = @('User32 1074') }
    @{ Label = 'Acting account'; Field = 'param7'; RecordKinds = @('User32 1074') }
    @{ Label = 'Parent command line'; Field = 'ParentCommandLine'; RecordKinds = @('Sysmon 1') }
    @{ Label = 'Parent process path'; Field = 'ParentImage'; RecordKinds = @('Sysmon 1') }
    @{ Label = 'Parent process path'; Field = 'ParentProcessName'; RecordKinds = @('Security 4688') }
    @{ Label = 'Password last set'; Field = 'PasswordLastSet'; RecordKinds = @('Security 4720', 'Security 4738', 'Security 4741', 'Security 4742') }
    @{ Label = 'Path given'; Field = 'Path'; RecordKinds = @('PowerShell 4104') }
    @{ Label = 'Threat location'; Field = 'Path'; RecordKinds = @(
        'Defender 1008', 'Defender 1010', 'Defender 1116', 'Defender 1117', 'Defender 1118', 'Defender 1119'
    ) }
    @{ Label = 'Threat location'; Field = 'Path Found'; RecordKinds = @('Defender 1006', 'Defender 1008', 'Defender 1015') }
    @{ Label = 'Command invocations'; Field = 'Payload'; RecordKinds = @('PowerShell 4103') }
    @{ Label = 'Radio type'; Field = 'PHYType'; RecordKinds = @('WLAN-AutoConfig 8001') }
    @{ Label = 'Pipeline ID'; Field = 'PipelineId'; RecordKinds = @(
        'Windows PowerShell 400', 'Windows PowerShell 403', 'Windows PowerShell 600', 'Windows PowerShell 800'
    ) }
    @{ Label = 'Pipe name'; Field = 'PipeName'; RecordKinds = @('Sysmon 17', 'Sysmon 18') }
    @{ Label = 'Power button timestamp'; Field = 'PowerButtonTimestamp'; RecordKinds = @('Kernel-Power 41') }
    @{ Label = 'Pre-authentication type'; Field = 'PreAuthType'; RecordKinds = @('Security 4771') }
    @{ Label = 'Old engine version'; Field = 'Previous Engine Version'; RecordKinds = @('Defender 2003') }
    @{ Label = 'Old creation time'; Field = 'PreviousCreationUtcTime'; RecordKinds = @('Sysmon 2') }
    @{ Label = 'Old date'; Field = 'PreviousDate'; RecordKinds = @('Security 4616') }
    @{ Label = 'Previous engine state'; Field = 'PreviousEngineState'; RecordKinds = @('Windows PowerShell 400', 'Windows PowerShell 403') }
    @{ Label = 'Clock before the change'; Field = 'PreviousTime'; RecordKinds = @('Security 4616') }
    @{ Label = 'Primary group RID'; Field = 'PrimaryGroupId'; RecordKinds = @('Security 4720', 'Security 4741') }
    @{ Label = 'Privileges requested'; Field = 'PrivilegeList'; RecordKinds = @('Security 4673', 'Security 4674') }
    @{ Label = 'Privileges used'; Field = 'PrivilegeList'; RecordKinds = @('Security 4656') }
    @{ Label = 'Sensitive privileges assigned'; Field = 'PrivilegeList'; RecordKinds = @('Security 4672') }
    @{ Label = 'Process given'; Field = 'Process Name'; RecordKinds = @(
        'Defender 1006', 'Defender 1015', 'Defender 1116', 'Defender 1117', 'Defender 1118', 'Defender 1119'
    ) }
    @{ Label = 'Process ID'; Field = 'ProcessID'; RecordKinds = @('Kernel-General 1', 'Security 5156', 'Security 5157') }
    @{ Label = 'Process ID'; Field = 'ProcessId'; RecordKinds = @(
        'Security 4616', 'Security 4649', 'Security 4656', 'Security 4657', 'Security 4658', 'Security 4660', 'Security 4663', 'Security 4670'
        'Security 5152', 'Security 5154', 'Security 5155', 'Security 5156', 'Security 5158', 'Security 5159'
    ) }
    @{ Label = 'Process ID (hexadecimal)'; Field = 'ProcessId'; RecordKinds = @('Application Error 1000', 'Application Hang 1002') }
    @{ Label = 'Process name'; Field = 'ProcessName'; RecordKinds = @('Security 4649') }
    @{ Label = 'Process path'; Field = 'ProcessName'; RecordKinds = @(
        'Kernel-General 1', 'Security 4616', 'Security 4624', 'Security 4648', 'Security 4656', 'Security 4657', 'Security 4658', 'Security 4660'
        'Security 4663', 'Security 4670', 'Security 4673', 'Security 4674', 'Security 4689'
    ) }
    @{ Label = 'Product'; Field = 'Product'; RecordKinds = @('MsiInstaller 1022', 'MsiInstaller 1033', 'MsiInstaller 11707') }
    @{ Label = 'Product name'; Field = 'Product Name'; RecordKinds = @('Defender 5001', 'Defender 5010', 'Defender 5012') }
    @{ Label = 'Product version'; Field = 'Product Version'; RecordKinds = @(
        'Defender 5001', 'Defender 5007', 'Defender 5010', 'Defender 5012', 'Defender 5013'
    ) }
    @{ Label = 'Wireless profile name'; Field = 'ProfileName'; RecordKinds = @(
        'WLAN-AutoConfig 8001', 'WLAN-AutoConfig 8002', 'WLAN-AutoConfig 8003'
    ) }
    @{ Label = 'Network profile'; Field = 'Profiles'; RecordKinds = @('Security 5031') }
    @{ Label = 'Program'; Field = 'Program'; RecordKinds = @('UserAssist value', 'RecentApps entry') }
    @{ Label = 'Program'; Field = 'AppPath'; RecordKinds = @('RecentApps entry') }
    @{ Label = 'Programmed wake time AC'; Field = 'ProgrammedWakeTimeAc'; RecordKinds = @('Kernel-Power 107') }
    @{ Label = 'Programmed wake time DC'; Field = 'ProgrammedWakeTimeDc'; RecordKinds = @('Kernel-Power 107') }
    @{ Label = 'Properties'; Field = 'Properties'; RecordKinds = @('Security 4662') }
    @{ Label = 'Protected data flags'; Field = 'ProtectedDataFlags'; RecordKinds = @('Security 4694', 'Security 4695') }
    @{ Label = 'Protocol'; Field = 'Protocol'; RecordKinds = @('Sysmon 3') }
    @{ Label = 'Protocol number'; Field = 'Protocol'; RecordKinds = @(
        'Security 5152', 'Security 5154', 'Security 5155', 'Security 5156', 'Security 5157', 'Security 5158', 'Security 5159'
    ) }
    @{ Label = 'PowerShell provider'; Field = 'ProviderName'; RecordKinds = @('Windows PowerShell 600') }
    @{ Label = 'Users with per-user policy'; Field = 'PuaCount'; RecordKinds = @('Security 4902') }
    @{ Label = 'Per-user audit policy ID'; Field = 'PuaPolicyId'; RecordKinds = @('Security 4902') }
    @{ Label = 'QFE version'; Field = 'QfeVersion'; RecordKinds = @('Kernel-General 12') }
    @{ Label = 'DNS query name'; Field = 'QueryName'; RecordKinds = @('Sysmon 22') }
    @{ Label = 'DNS query results'; Field = 'QueryResults'; RecordKinds = @('Sysmon 22') }
    @{ Label = 'DNS query status'; Field = 'QueryStatus'; RecordKinds = @('Sysmon 22') }
    @{ Label = 'Hardware clock in UTC'; Field = 'RealTimeIsUniversal'; RecordKinds = @('Kernel-General 1') }
    @{ Label = 'Change reason code'; Field = 'Reason'; RecordKinds = @('Kernel-General 1') }
    @{ Label = 'Disconnect reason'; Field = 'Reason'; RecordKinds = @('WLAN-AutoConfig 8003') }
    @{ Label = 'Reason given'; Field = 'Reason'; RecordKinds = @('Defender 3002') }
    @{ Label = 'Sleep reason'; Field = 'Reason'; RecordKinds = @('Kernel-Power 42') }
    @{ Label = 'Failure reason code'; Field = 'ReasonCode'; RecordKinds = @('WLAN-AutoConfig 8002') }
    @{ Label = 'Recovery key ID'; Field = 'RecoveryKeyId'; RecordKinds = @('Security 4692', 'Security 4693') }
    @{ Label = 'Recovery reason given'; Field = 'RecoveryReason'; RecordKinds = @('Security 4693') }
    @{ Label = 'Key backup server'; Field = 'RecoveryServer'; RecordKinds = @('Security 4692') }
    @{ Label = 'Recovery server given'; Field = 'RecoveryServer'; RecordKinds = @('Security 4693') }
    @{ Label = 'Path within share'; Field = 'RelativeTargetName'; RecordKinds = @('Security 5145') }
    @{ Label = 'User given for remediation'; Field = 'Remediation User'; RecordKinds = @('Defender 1117') }
    @{ Label = 'Error report ID'; Field = 'ReportId'; RecordKinds = @('Application Hang 1002') }
    @{ Label = 'Request ticket hash'; Field = 'RequestTicketHash'; RecordKinds = @('Security 4770') }
    @{ Label = 'Request type'; Field = 'RequestType'; RecordKinds = @('Security 4649') }
    @{ Label = 'Resource attributes'; Field = 'ResourceAttributes'; RecordKinds = @('Security 4663') }
    @{ Label = 'Resource URI'; Field = 'resourceUri'; RecordKinds = @('WinRM 91') }
    @{ Label = 'Response ticket hash'; Field = 'ResponseTicketHash'; RecordKinds = @('Security 4770') }
    @{ Label = 'Action return code'; Field = 'ResultCode'; RecordKinds = @('TaskScheduler 201') }
    @{ Label = 'Error'; Field = 'ResultCode'; RecordKinds = @('TaskScheduler 101', 'TaskScheduler 103', 'TaskScheduler 202', 'TaskScheduler 203') }
    @{ Label = 'Signal strength'; Field = 'RSSI'; RecordKinds = @('WLAN-AutoConfig 8002') }
    @{ Label = 'Runspace ID'; Field = 'RunspaceId'; RecordKinds = @(
        'PowerShell 4105', 'PowerShell 4106', 'Windows PowerShell 400', 'Windows PowerShell 403', 'Windows PowerShell 600', 'Windows PowerShell 800'
    ) }
    @{ Label = 'Run count in the Prefetch file'; Field = 'RunCount'; RecordKinds = @('Prefetch run') }
    @{ Label = 'Run time'; Field = 'RunTime'; RecordKinds = @('Prefetch run') }
    @{ Label = 'Group SAM name'; Field = 'SamAccountName'; RecordKinds = @(
        'Security 4727', 'Security 4731', 'Security 4744', 'Security 4749', 'Security 4754', 'Security 4759'
    ) }
    @{ Label = 'New group SAM name'; Field = 'SamAccountName'; RecordKinds = @(
        'Security 4735', 'Security 4737', 'Security 4745', 'Security 4750', 'Security 4755', 'Security 4760'
    ) }
    @{ Label = 'SAM account name'; Field = 'SamAccountName'; RecordKinds = @('Security 4720', 'Security 4738', 'Security 4741', 'Security 4742') }
    @{ Label = 'Scan ID'; Field = 'Scan ID'; RecordKinds = @('Defender 1000', 'Defender 1001', 'Defender 1002', 'Defender 1005') }
    @{ Label = 'Scan scope'; Field = 'Scan Parameters'; RecordKinds = @('Defender 1000', 'Defender 1001', 'Defender 1002', 'Defender 1005') }
    @{ Label = 'Scanned resources'; Field = 'Scan Resources'; RecordKinds = @('Defender 1000') }
    @{ Label = 'Scan duration hours'; Field = 'Scan Time Hours'; RecordKinds = @('Defender 1001') }
    @{ Label = 'Scan duration minutes'; Field = 'Scan Time Minutes'; RecordKinds = @('Defender 1001') }
    @{ Label = 'Scan duration seconds'; Field = 'Scan Time Seconds'; RecordKinds = @('Defender 1001') }
    @{ Label = 'Scan type'; Field = 'Scan Type'; RecordKinds = @('Defender 1000', 'Defender 1001', 'Defender 1002', 'Defender 1005') }
    @{ Label = 'Configuration schema version'; Field = 'SchemaVersion'; RecordKinds = @('Sysmon 4') }
    @{ Label = 'Script block ID'; Field = 'ScriptBlockId'; RecordKinds = @('PowerShell 4104', 'PowerShell 4105', 'PowerShell 4106') }
    @{ Label = 'Script block text'; Field = 'ScriptBlockText'; RecordKinds = @('PowerShell 4104') }
    @{ Label = 'Script'; Field = 'ScriptName'; RecordKinds = @('Windows PowerShell 800') }
    @{ Label = 'Security intelligence attempted'; Field = 'Security intelligence Attempted'; RecordKinds = @('Defender 2004') }
    @{ Label = 'Sequence number'; Field = 'SequenceNumber'; RecordKinds = @(
        'Windows PowerShell 400', 'Windows PowerShell 403', 'Windows PowerShell 600', 'Windows PowerShell 800'
    ) }
    @{ Label = 'Server name'; Field = 'ServerName'; RecordKinds = @('SMBClient 31001') }
    @{ Label = 'Privileged service'; Field = 'Service'; RecordKinds = @('Security 4673') }
    @{ Label = 'Runs as'; Field = 'ServiceAccount'; RecordKinds = @('Security 4697') }
    @{ Label = 'Service binary path'; Field = 'ServiceFileName'; RecordKinds = @('Security 4697') }
    @{ Label = 'Kerberos service'; Field = 'ServiceName'; RecordKinds = @('Security 4771') }
    @{ Label = 'Kerberos service account'; Field = 'ServiceName'; RecordKinds = @('Security 4769', 'Security 4770') }
    @{ Label = 'Service display name'; Field = 'ServiceName'; RecordKinds = @('System 7045') }
    @{ Label = 'Service name'; Field = 'ServiceName'; RecordKinds = @('Security 4697') }
    @{ Label = 'Service principal names'; Field = 'ServicePrincipalNames'; RecordKinds = @('Security 4741') }
    @{ Label = 'Kerberos service account SID'; Field = 'ServiceSid'; RecordKinds = @('Security 4768', 'Security 4769', 'Security 4770') }
    @{ Label = 'Service start type'; Field = 'ServiceStartType'; RecordKinds = @('Security 4697') }
    @{ Label = 'Service type'; Field = 'ServiceType'; RecordKinds = @('Security 4697', 'System 7045') }
    @{ Label = 'Service version'; Field = 'ServiceVersion'; RecordKinds = @('Kernel-General 12') }
    @{ Label = 'Destination session ID'; Field = 'SessionId'; RecordKinds = @('RDPClient 1027') }
    @{ Label = 'Session ID'; Field = 'SessionId'; RecordKinds = @('Security 4800', 'Security 4801', 'Security 4802', 'Security 4803') }
    @{ Label = 'Session name'; Field = 'SessionName'; RecordKinds = @('Security 4778', 'Security 4779') }
    @{ Label = 'Threat severity'; Field = 'Severity Name'; RecordKinds = @(
        'Defender 1006', 'Defender 1007', 'Defender 1010', 'Defender 1015', 'Defender 1116', 'Defender 1117'
    ) }
    @{ Label = 'Share local path'; Field = 'ShareLocalPath'; RecordKinds = @(
        'Security 5140', 'Security 5142', 'Security 5143', 'Security 5144', 'Security 5145'
    ) }
    @{ Label = 'Share name'; Field = 'ShareName'; RecordKinds = @(
        'Security 5140', 'Security 5142', 'Security 5143', 'Security 5144', 'Security 5145'
    ) }
    @{ Label = 'WinRM shell ID'; Field = 'shellId'; RecordKinds = @('WinRM 91') }
    @{ Label = 'Launch asked for by'; Field = 'SID'; RecordKinds = @('UserAssist value', 'RecentApps entry', 'UserAssist shortcut') }
    @{ Label = 'Shortcut'; Field = 'Shortcut'; RecordKinds = @('UserAssist shortcut') }
    @{ Label = 'Runs as SID'; Field = 'SID'; RecordKinds = @('BAM value') }
    @{ Label = 'Runs as SID'; Field = 'Sid'; RecordKinds = @('SRUM application timeline row') }
    @{ Label = 'Runs as SID'; Field = 'Sid'; RecordKinds = @('SRUM use in a period', 'SRUM use by file name') }
    @{ Label = 'Program or app'; Field = 'ExeInfo'; RecordKinds = @('SRUM use in a period') }
    @{ Label = 'Program (file name only)'; Field = 'ExeInfo'; RecordKinds = @('SRUM use by file name') }
    @{ Label = 'Used after'; Field = 'InUseAfter'; RecordKinds = @('SRUM use in a period', 'SRUM use by file name') }
    @{ Label = 'Use last recorded'; Field = 'LastRecorded'; RecordKinds = @('SRUM use in a period', 'SRUM use by file name') }
    @{ Label = 'Times recorded'; Field = 'TimesRecorded'; RecordKinds = @('SRUM use in a period', 'SRUM use by file name') }
    @{ Label = 'Bytes sent'; Field = 'BytesSent'; RecordKinds = @('SRUM use in a period') }
    @{ Label = 'Bytes received'; Field = 'BytesReceived'; RecordKinds = @('SRUM use in a period') }
    @{ Label = 'Command'; Field = 'Command'; RecordKinds = @('RunMRU key') }
    @{ Label = 'Opened at or before this time'; Field = 'OtherCommands'; RecordKinds = @('RunMRU key') }
    @{ Label = 'Opened at or before this time, order not known'; Field = 'CommandsNotOrdered'; RecordKinds = @('RunMRU key') }
    @{ Label = 'Opened by'; Field = 'SID'; RecordKinds = @('RunMRU key') }
    @{ Label = 'File SHA-1'; Field = 'SHA1'; RecordKinds = @('Amcache file entry') }
    @{ Label = 'Original file name'; Field = 'OriginalFileName'; RecordKinds = @('Amcache file entry') }
    @{ Label = 'File path'; Field = 'FullPath'; RecordKinds = @('Amcache file entry') }
    @{ Label = 'SHA-1 of its first 31,457,280 bytes'; Field = 'SHA1OfFirstBytes'; RecordKinds = @('Amcache file entry') }
    @{ Label = 'File size in bytes'; Field = 'Size'; RecordKinds = @('Amcache file entry') }
    @{ Label = 'Product'; Field = 'ProductName'; RecordKinds = @('Amcache file entry') }
    @{ Label = 'Publisher'; Field = 'Publisher'; RecordKinds = @('Amcache file entry') }
    @{ Label = 'File version'; Field = 'Version'; RecordKinds = @('Amcache file entry') }
    @{ Label = 'File last modified'; Field = 'LastModifiedTimeUTC'; RecordKinds = @('ShimCache entry') }
    @{ Label = 'Friendly name'; Field = 'FriendlyAppName'; RecordKinds = @('MUICache value') }
    @{ Label = 'Company'; Field = 'ApplicationCompany'; RecordKinds = @('MUICache value') }
    @{ Label = 'Group SID history'; Field = 'SidHistory'; RecordKinds = @(
        'Security 4735', 'Security 4737', 'Security 4745', 'Security 4750', 'Security 4755', 'Security 4760'
    ) }
    @{ Label = 'SID history'; Field = 'SidHistory'; RecordKinds = @('Security 4720', 'Security 4738', 'Security 4741', 'Security 4742') }
    @{ Label = 'Driver signer'; Field = 'Signature'; RecordKinds = @('Sysmon 6') }
    @{ Label = 'Module signer'; Field = 'Signature'; RecordKinds = @('Sysmon 7') }
    @{ Label = 'Security intelligence attempted'; Field = 'Signatures Attempted'; RecordKinds = @('Defender 2004') }
    @{ Label = 'Driver signature status'; Field = 'SignatureStatus'; RecordKinds = @('Sysmon 6') }
    @{ Label = 'Module signature status'; Field = 'SignatureStatus'; RecordKinds = @('Sysmon 7') }
    @{ Label = 'Driver signed'; Field = 'Signed'; RecordKinds = @('Sysmon 6') }
    @{ Label = 'Module signed'; Field = 'Signed'; RecordKinds = @('Sysmon 7') }
    @{ Label = 'Sleep duration'; Field = 'SleepDuration'; RecordKinds = @('Power-Troubleshooter 1') }
    @{ Label = 'Sleep start time'; Field = 'SleepTime'; RecordKinds = @('Power-Troubleshooter 1') }
    @{ Label = 'Update server or share'; Field = 'Source Path'; RecordKinds = @('Defender 2001') }
    @{ Label = 'Requesting server DNS record'; Field = 'SourceAddr'; RecordKinds = @('Security 4929') }
    @{ Label = 'Local address'; Field = 'SourceAddress'; RecordKinds = @('Security 5154', 'Security 5155', 'Security 5158', 'Security 5159') }
    @{ Label = 'Source address'; Field = 'SourceAddress'; RecordKinds = @('Security 5152', 'Security 5156', 'Security 5157') }
    @{ Label = 'Source replication agent'; Field = 'SourceDRA'; RecordKinds = @('Security 4929') }
    @{ Label = 'Source host'; Field = 'SourceHostname'; RecordKinds = @('Sysmon 3') }
    @{ Label = 'Source process path'; Field = 'SourceImage'; RecordKinds = @('Sysmon 8', 'Sysmon 10') }
    @{ Label = 'Source address'; Field = 'SourceIp'; RecordKinds = @('Sysmon 3') }
    @{ Label = 'Local port'; Field = 'SourcePort'; RecordKinds = @('Security 5154', 'Security 5155', 'Security 5158', 'Security 5159') }
    @{ Label = 'Source port'; Field = 'SourcePort'; RecordKinds = @('Security 5152', 'Security 5156', 'Security 5157', 'Sysmon 3') }
    @{ Label = 'Acting account'; Field = 'SourceUser'; RecordKinds = @('Sysmon 8', 'Sysmon 10') }
    @{ Label = 'SSID'; Field = 'SSID'; RecordKinds = @(
        'WLAN-AutoConfig 8001', 'WLAN-AutoConfig 8002', 'WLAN-AutoConfig 8003', 'WLAN-AutoConfig 11000'
    ) }
    @{ Label = 'Thread start address'; Field = 'StartAddress'; RecordKinds = @('Sysmon 8') }
    @{ Label = 'Thread start function'; Field = 'StartFunction'; RecordKinds = @('Sysmon 8') }
    @{ Label = 'Thread start module'; Field = 'StartModule'; RecordKinds = @('Sysmon 8') }
    @{ Label = 'OS start time'; Field = 'StartTime'; RecordKinds = @('Kernel-General 12') }
    @{ Label = 'Service start type'; Field = 'StartType'; RecordKinds = @('System 7045') }
    @{ Label = 'Sysmon service state'; Field = 'State'; RecordKinds = @('Sysmon 4') }
    @{ Label = 'Exit code'; Field = 'Status'; RecordKinds = @('Security 4689') }
    @{ Label = 'Failure status code'; Field = 'Status'; RecordKinds = @('Security 4625') }
    @{ Label = 'Installation status'; Field = 'Status'; RecordKinds = @('MsiInstaller 1033') }
    @{ Label = 'Result code'; Field = 'Status'; RecordKinds = @('Security 4768', 'Security 4769', 'Security 4771', 'Security 4776') }
    @{ Label = 'Status code'; Field = 'StatusCode'; RecordKinds = @('Security 4929') }
    @{ Label = 'OS shutdown time'; Field = 'StopTime'; RecordKinds = @('Kernel-General 13') }
    @{ Label = 'Audit subcategory GUID'; Field = 'SubcategoryGuid'; RecordKinds = @('Security 4719') }
    @{ Label = 'Audit subcategory'; Field = 'SubcategoryId'; RecordKinds = @('Security 4719') }
    @{ Label = 'Acting account domain'; Field = 'SubjectDomainName'; RecordKinds = @(
        'Security 4616', 'Security 4648', 'Security 4656', 'Security 4657', 'Security 4658', 'Security 4660', 'Security 4662', 'Security 4663'
        'Security 4670', 'Security 4673', 'Security 4674', 'Security 4692', 'Security 4693', 'Security 4694', 'Security 4695', 'Security 4697'
        'Security 4698', 'Security 4699', 'Security 4700', 'Security 4701', 'Security 4702', 'Security 4719', 'Security 4720', 'Security 4722'
        'Security 4723', 'Security 4724', 'Security 4725', 'Security 4726', 'Security 4727', 'Security 4728', 'Security 4729', 'Security 4730'
        'Security 4731', 'Security 4732', 'Security 4733', 'Security 4734', 'Security 4735', 'Security 4737', 'Security 4738', 'Security 4740'
        'Security 4741', 'Security 4742', 'Security 4743', 'Security 4744', 'Security 4745', 'Security 4746', 'Security 4747', 'Security 4748'
        'Security 4749', 'Security 4750', 'Security 4751', 'Security 4752', 'Security 4753', 'Security 4754', 'Security 4755', 'Security 4756'
        'Security 4757', 'Security 4758', 'Security 4759', 'Security 4760', 'Security 4761', 'Security 4762', 'Security 4763', 'Security 4767'
        'Security 4781', 'Security 4798', 'Security 4799', 'Security 5136', 'Security 5137', 'Security 5138', 'Security 5139', 'Security 5140'
        'Security 5141', 'Security 5142', 'Security 5143', 'Security 5144', 'Security 5145', 'Security 6416', 'Security 6422', 'Security 6423'
    ) }
    @{ Label = 'Logged-on account domain'; Field = 'SubjectDomainName'; RecordKinds = @('Security 4672') }
    @{ Label = 'Requester domain'; Field = 'SubjectDomainName'; RecordKinds = @('Security 4624', 'Security 4625', 'Security 4627', 'Security 4964') }
    @{ Label = 'Runs as domain'; Field = 'SubjectDomainName'; RecordKinds = @('Security 4689') }
    @{ Label = 'Subject account domain'; Field = 'SubjectDomainName'; RecordKinds = @('Security 4649', 'Security 4688') }
    @{ Label = 'Acting logon ID'; Field = 'SubjectLogonId'; RecordKinds = @(
        'Security 4616', 'Security 4648', 'Security 4656', 'Security 4657', 'Security 4658', 'Security 4660', 'Security 4662', 'Security 4663'
        'Security 4670', 'Security 4673', 'Security 4674', 'Security 4692', 'Security 4693', 'Security 4694', 'Security 4695', 'Security 4697'
        'Security 4698', 'Security 4699', 'Security 4700', 'Security 4701', 'Security 4702', 'Security 4719', 'Security 4720', 'Security 4722'
        'Security 4723', 'Security 4724', 'Security 4725', 'Security 4726', 'Security 4727', 'Security 4728', 'Security 4729', 'Security 4730'
        'Security 4731', 'Security 4732', 'Security 4733', 'Security 4734', 'Security 4735', 'Security 4737', 'Security 4738', 'Security 4740'
        'Security 4741', 'Security 4742', 'Security 4743', 'Security 4744', 'Security 4745', 'Security 4746', 'Security 4747', 'Security 4748'
        'Security 4749', 'Security 4750', 'Security 4751', 'Security 4752', 'Security 4753', 'Security 4754', 'Security 4755', 'Security 4756'
        'Security 4757', 'Security 4758', 'Security 4759', 'Security 4760', 'Security 4761', 'Security 4762', 'Security 4763', 'Security 4767'
        'Security 4781', 'Security 4798', 'Security 4799', 'Security 5136', 'Security 5137', 'Security 5138', 'Security 5139', 'Security 5140'
        'Security 5141', 'Security 5142', 'Security 5143', 'Security 5144', 'Security 5145', 'Security 6416', 'Security 6422', 'Security 6423'
    ) }
    @{ Label = 'Logon ID'; Field = 'SubjectLogonId'; RecordKinds = @('Security 4672') }
    @{ Label = 'Requester logon ID'; Field = 'SubjectLogonId'; RecordKinds = @('Security 4624', 'Security 4625', 'Security 4627', 'Security 4964') }
    @{ Label = 'Runs as logon ID'; Field = 'SubjectLogonId'; RecordKinds = @('Security 4689') }
    @{ Label = 'Subject logon ID'; Field = 'SubjectLogonId'; RecordKinds = @('Security 4649', 'Security 4688') }
    @{ Label = 'Acting account'; Field = 'SubjectUserName'; RecordKinds = @(
        'Security 4616', 'Security 4648', 'Security 4656', 'Security 4657', 'Security 4658', 'Security 4660', 'Security 4662', 'Security 4663'
        'Security 4670', 'Security 4673', 'Security 4674', 'Security 4692', 'Security 4693', 'Security 4694', 'Security 4695', 'Security 4697'
        'Security 4698', 'Security 4699', 'Security 4700', 'Security 4701', 'Security 4702', 'Security 4719', 'Security 4720', 'Security 4722'
        'Security 4723', 'Security 4724', 'Security 4725', 'Security 4726', 'Security 4727', 'Security 4728', 'Security 4729', 'Security 4730'
        'Security 4731', 'Security 4732', 'Security 4733', 'Security 4734', 'Security 4735', 'Security 4737', 'Security 4738', 'Security 4740'
        'Security 4741', 'Security 4742', 'Security 4743', 'Security 4744', 'Security 4745', 'Security 4746', 'Security 4747', 'Security 4748'
        'Security 4749', 'Security 4750', 'Security 4751', 'Security 4752', 'Security 4753', 'Security 4754', 'Security 4755', 'Security 4756'
        'Security 4757', 'Security 4758', 'Security 4759', 'Security 4760', 'Security 4761', 'Security 4762', 'Security 4763', 'Security 4767'
        'Security 4781', 'Security 4798', 'Security 4799', 'Security 5136', 'Security 5137', 'Security 5138', 'Security 5139', 'Security 5140'
        'Security 5141', 'Security 5142', 'Security 5143', 'Security 5144', 'Security 5145', 'Security 6416', 'Security 6422', 'Security 6423'
    ) }
    @{ Label = 'Logged-on account'; Field = 'SubjectUserName'; RecordKinds = @('Security 4672') }
    @{ Label = 'Logon requested by'; Field = 'SubjectUserName'; RecordKinds = @('Security 4624', 'Security 4625', 'Security 4627', 'Security 4964') }
    @{ Label = 'Runs as'; Field = 'SubjectUserName'; RecordKinds = @('Security 4689') }
    @{ Label = 'Subject account'; Field = 'SubjectUserName'; RecordKinds = @('Security 4649', 'Security 4688') }
    @{ Label = 'Acting account SID'; Field = 'SubjectUserSid'; RecordKinds = @(
        'Security 4616', 'Security 4648', 'Security 4656', 'Security 4657', 'Security 4658', 'Security 4660', 'Security 4662', 'Security 4663'
        'Security 4670', 'Security 4673', 'Security 4674', 'Security 4692', 'Security 4693', 'Security 4694', 'Security 4695', 'Security 4697'
        'Security 4698', 'Security 4699', 'Security 4700', 'Security 4701', 'Security 4702', 'Security 4719', 'Security 4720', 'Security 4722'
        'Security 4723', 'Security 4724', 'Security 4725', 'Security 4726', 'Security 4727', 'Security 4728', 'Security 4729', 'Security 4730'
        'Security 4731', 'Security 4732', 'Security 4733', 'Security 4734', 'Security 4735', 'Security 4737', 'Security 4738', 'Security 4740'
        'Security 4741', 'Security 4742', 'Security 4743', 'Security 4744', 'Security 4745', 'Security 4746', 'Security 4747', 'Security 4748'
        'Security 4749', 'Security 4750', 'Security 4751', 'Security 4752', 'Security 4753', 'Security 4754', 'Security 4755', 'Security 4756'
        'Security 4757', 'Security 4758', 'Security 4759', 'Security 4760', 'Security 4761', 'Security 4762', 'Security 4763', 'Security 4767'
        'Security 4781', 'Security 4798', 'Security 4799', 'Security 5136', 'Security 5137', 'Security 5138', 'Security 5139', 'Security 5140'
        'Security 5141', 'Security 5142', 'Security 5143', 'Security 5144', 'Security 5145', 'Security 6416', 'Security 6422', 'Security 6423'
    ) }
    @{ Label = 'Logged-on account SID'; Field = 'SubjectUserSid'; RecordKinds = @('Security 4672') }
    @{ Label = 'Requester SID'; Field = 'SubjectUserSid'; RecordKinds = @('Security 4624', 'Security 4625', 'Security 4627', 'Security 4964') }
    @{ Label = 'Runs as SID'; Field = 'SubjectUserSid'; RecordKinds = @('Security 4689') }
    @{ Label = 'Subject account SID'; Field = 'SubjectUserSid'; RecordKinds = @('Security 4649', 'Security 4688') }
    @{ Label = 'Failure sub-status code'; Field = 'SubStatus'; RecordKinds = @('Security 4625') }
    @{ Label = 'Acting account domain'; Field = 'TargetDomainName'; RecordKinds = @(
        'Security 4647', 'Security 4769', 'Security 4770', 'Security 4800', 'Security 4801', 'Security 4802', 'Security 4803'
    ) }
    @{ Label = 'Deleted account domain'; Field = 'TargetDomainName'; RecordKinds = @('Security 4726', 'Security 4743') }
    @{ Label = 'Disabled account domain'; Field = 'TargetDomainName'; RecordKinds = @('Security 4725') }
    @{ Label = 'Enabled account domain'; Field = 'TargetDomainName'; RecordKinds = @('Security 4722') }
    @{ Label = 'Explicit credentials account domain'; Field = 'TargetDomainName'; RecordKinds = @('Security 4648') }
    @{ Label = 'Group domain'; Field = 'TargetDomainName'; RecordKinds = @(
        'Security 4727', 'Security 4728', 'Security 4729', 'Security 4730', 'Security 4731', 'Security 4732', 'Security 4733', 'Security 4734'
        'Security 4735', 'Security 4737', 'Security 4744', 'Security 4745', 'Security 4746', 'Security 4747', 'Security 4748', 'Security 4749'
        'Security 4750', 'Security 4751', 'Security 4752', 'Security 4753', 'Security 4754', 'Security 4755', 'Security 4756', 'Security 4757'
        'Security 4758', 'Security 4759', 'Security 4760', 'Security 4761', 'Security 4762', 'Security 4763', 'Security 4799'
    ) }
    @{ Label = 'Logged-off account domain'; Field = 'TargetDomainName'; RecordKinds = @('Security 4634') }
    @{ Label = 'Logged-on account domain'; Field = 'TargetDomainName'; RecordKinds = @('Security 4624', 'Security 4627', 'Security 4964') }
    @{ Label = 'New account domain'; Field = 'TargetDomainName'; RecordKinds = @('Security 4720', 'Security 4741') }
    @{ Label = 'Renamed account domain'; Field = 'TargetDomainName'; RecordKinds = @('Security 4781') }
    @{ Label = 'Runs as domain'; Field = 'TargetDomainName'; RecordKinds = @('Security 4688') }
    @{ Label = 'Source host'; Field = 'TargetDomainName'; RecordKinds = @('Security 4740') }
    @{ Label = 'Target account domain'; Field = 'TargetDomainName'; RecordKinds = @(
        'Security 4625', 'Security 4649', 'Security 4723', 'Security 4724', 'Security 4738', 'Security 4742', 'Security 4768'
    ) }
    @{ Label = 'Target domain'; Field = 'TargetDomainName'; RecordKinds = @('Security 4798') }
    @{ Label = 'Unlocked account domain'; Field = 'TargetDomainName'; RecordKinds = @('Security 4767') }
    @{ Label = 'File path'; Field = 'TargetFilename'; RecordKinds = @('Sysmon 2', 'Sysmon 11', 'Sysmon 15', 'Sysmon 23', 'Sysmon 26') }
    @{ Label = 'Target file name'; Field = 'TargetFileName'; RecordKinds = @('Defender 1015') }
    @{ Label = 'Target process path'; Field = 'TargetImage'; RecordKinds = @('Sysmon 8', 'Sysmon 10') }
    @{ Label = 'Linked logon ID'; Field = 'TargetLinkedLogonId'; RecordKinds = @('Security 4624') }
    @{ Label = 'Acting logon ID'; Field = 'TargetLogonId'; RecordKinds = @('Security 4800', 'Security 4801', 'Security 4802', 'Security 4803') }
    @{ Label = 'Logon ID'; Field = 'TargetLogonId'; RecordKinds = @(
        'Security 4624', 'Security 4627', 'Security 4634', 'Security 4647', 'Security 4964'
    ) }
    @{ Label = 'Runs as logon ID'; Field = 'TargetLogonId'; RecordKinds = @('Security 4688') }
    @{ Label = 'Old registry path'; Field = 'TargetObject'; RecordKinds = @('Sysmon 14') }
    @{ Label = 'Registry path'; Field = 'TargetObject'; RecordKinds = @('Sysmon 13') }
    @{ Label = 'Outbound connections account domain'; Field = 'TargetOutboundDomainName'; RecordKinds = @('Security 4624') }
    @{ Label = 'Outbound connections account'; Field = 'TargetOutboundUserName'; RecordKinds = @('Security 4624') }
    @{ Label = 'Destination host'; Field = 'TargetServerName'; RecordKinds = @('Security 4648') }
    @{ Label = 'Deleted account SID'; Field = 'TargetSid'; RecordKinds = @('Security 4726', 'Security 4743') }
    @{ Label = 'Disabled account SID'; Field = 'TargetSid'; RecordKinds = @('Security 4725') }
    @{ Label = 'Enabled account SID'; Field = 'TargetSid'; RecordKinds = @('Security 4722') }
    @{ Label = 'Group SID'; Field = 'TargetSid'; RecordKinds = @(
        'Security 4727', 'Security 4728', 'Security 4729', 'Security 4730', 'Security 4731', 'Security 4732', 'Security 4733', 'Security 4734'
        'Security 4735', 'Security 4737', 'Security 4744', 'Security 4745', 'Security 4746', 'Security 4747', 'Security 4748', 'Security 4749'
        'Security 4750', 'Security 4751', 'Security 4752', 'Security 4753', 'Security 4754', 'Security 4755', 'Security 4756', 'Security 4757'
        'Security 4758', 'Security 4759', 'Security 4760', 'Security 4761', 'Security 4762', 'Security 4763', 'Security 4799'
    ) }
    @{ Label = 'Locked account SID'; Field = 'TargetSid'; RecordKinds = @('Security 4740') }
    @{ Label = 'New account SID'; Field = 'TargetSid'; RecordKinds = @('Security 4720', 'Security 4741') }
    @{ Label = 'Renamed account SID'; Field = 'TargetSid'; RecordKinds = @('Security 4781') }
    @{ Label = 'Target account SID'; Field = 'TargetSid'; RecordKinds = @(
        'Security 4723', 'Security 4724', 'Security 4738', 'Security 4742', 'Security 4768', 'Security 4771', 'Security 4798'
    ) }
    @{ Label = 'Unlocked account SID'; Field = 'TargetSid'; RecordKinds = @('Security 4767') }
    @{ Label = 'Power state before the wake'; Field = 'TargetState'; RecordKinds = @('Kernel-Power 107') }
    @{ Label = 'Target account'; Field = 'TargetUser'; RecordKinds = @('Sysmon 8', 'Sysmon 10') }
    @{ Label = 'Acting account'; Field = 'TargetUserName'; RecordKinds = @(
        'Security 4647', 'Security 4769', 'Security 4770', 'Security 4800', 'Security 4801', 'Security 4802', 'Security 4803'
    ) }
    @{ Label = 'Deleted account'; Field = 'TargetUserName'; RecordKinds = @('Security 4726', 'Security 4743') }
    @{ Label = 'Disabled account'; Field = 'TargetUserName'; RecordKinds = @('Security 4725') }
    @{ Label = 'Enabled account'; Field = 'TargetUserName'; RecordKinds = @('Security 4722') }
    @{ Label = 'Explicit credentials account'; Field = 'TargetUserName'; RecordKinds = @('Security 4648') }
    @{ Label = 'Group'; Field = 'TargetUserName'; RecordKinds = @(
        'Security 4727', 'Security 4728', 'Security 4729', 'Security 4730', 'Security 4731', 'Security 4732', 'Security 4733', 'Security 4734'
        'Security 4735', 'Security 4737', 'Security 4744', 'Security 4745', 'Security 4746', 'Security 4747', 'Security 4748', 'Security 4749'
        'Security 4750', 'Security 4751', 'Security 4752', 'Security 4753', 'Security 4754', 'Security 4755', 'Security 4756', 'Security 4757'
        'Security 4758', 'Security 4759', 'Security 4760', 'Security 4761', 'Security 4762', 'Security 4763', 'Security 4799'
    ) }
    @{ Label = 'Locked account'; Field = 'TargetUserName'; RecordKinds = @('Security 4740') }
    @{ Label = 'Logged-off account'; Field = 'TargetUserName'; RecordKinds = @('Security 4634') }
    @{ Label = 'Logged-on account'; Field = 'TargetUserName'; RecordKinds = @('Security 4624', 'Security 4627', 'Security 4964') }
    @{ Label = 'New account'; Field = 'TargetUserName'; RecordKinds = @('Security 4720', 'Security 4741') }
    @{ Label = 'Runs as'; Field = 'TargetUserName'; RecordKinds = @('Security 4688') }
    @{ Label = 'Target account'; Field = 'TargetUserName'; RecordKinds = @(
        'Security 4625', 'Security 4649', 'Security 4723', 'Security 4724', 'Security 4738', 'Security 4742', 'Security 4768', 'Security 4771'
        'Security 4776', 'Security 4798'
    ) }
    @{ Label = 'Unlocked account'; Field = 'TargetUserName'; RecordKinds = @('Security 4767') }
    @{ Label = 'Acting account SID'; Field = 'TargetUserSid'; RecordKinds = @(
        'Security 4647', 'Security 4800', 'Security 4801', 'Security 4802', 'Security 4803'
    ) }
    @{ Label = 'Logged-off account SID'; Field = 'TargetUserSid'; RecordKinds = @('Security 4634') }
    @{ Label = 'Logged-on account SID'; Field = 'TargetUserSid'; RecordKinds = @('Security 4624', 'Security 4627', 'Security 4964') }
    @{ Label = 'Runs as SID'; Field = 'TargetUserSid'; RecordKinds = @('Security 4688') }
    @{ Label = 'Target account SID'; Field = 'TargetUserSid'; RecordKinds = @('Security 4625') }
    @{ Label = 'Task XML'; Field = 'TaskContent'; RecordKinds = @('Security 4698', 'Security 4699', 'Security 4700', 'Security 4701') }
    @{ Label = 'New task XML'; Field = 'TaskContentNew'; RecordKinds = @('Security 4702') }
    @{ Label = 'Task instance ID'; Field = 'TaskInstanceId'; RecordKinds = @('TaskScheduler 200', 'TaskScheduler 201', 'TaskScheduler 202', 'TaskScheduler 328', 'TaskScheduler 329', 'TaskScheduler 330') }
    @{ Label = 'Task name'; Field = 'TaskName'; RecordKinds = @(
        'Security 4698', 'Security 4699', 'Security 4700', 'Security 4701', 'Security 4702', 'TaskScheduler 100', 'TaskScheduler 101', 'TaskScheduler 102'
        'TaskScheduler 103', 'TaskScheduler 106', 'TaskScheduler 111', 'TaskScheduler 119', 'TaskScheduler 140', 'TaskScheduler 141', 'TaskScheduler 200'
        'TaskScheduler 201', 'TaskScheduler 202', 'TaskScheduler 203', 'TaskScheduler 328', 'TaskScheduler 329', 'TaskScheduler 330'
    ) }
    @{ Label = 'Threat ID'; Field = 'Threat ID'; RecordKinds = @('Defender 1007', 'Defender 1117') }
    @{ Label = 'Threat name'; Field = 'Threat Name'; RecordKinds = @(
        'Defender 1006', 'Defender 1007', 'Defender 1008', 'Defender 1010', 'Defender 1015', 'Defender 1116', 'Defender 1117', 'Defender 1118'
        'Defender 1119'
    ) }
    @{ Label = 'Ticket encryption type'; Field = 'TicketEncryptionType'; RecordKinds = @('Security 4768', 'Security 4769', 'Security 4770') }
    @{ Label = 'Ticket options'; Field = 'TicketOptions'; RecordKinds = @('Security 4770', 'Security 4771') }
    @{ Label = 'New time zone'; Field = 'Time Zone'; RecordKinds = @('TZUtil 20001') }
    @{ Label = 'Time delta in milliseconds'; Field = 'TimeDeltaInMs'; RecordKinds = @('Kernel-General 1') }
    @{ Label = 'Timestamp given'; Field = 'Timestamp'; RecordKinds = @('Defender 1013') }
    @{ Label = 'Time zone bias in minutes'; Field = 'TimeZoneBias'; RecordKinds = @('Kernel-General 1') }
    @{ Label = 'Token elevation type'; Field = 'TokenElevationType'; RecordKinds = @('Security 4688') }
    @{ Label = 'Server supports SSL'; Field = 'TraceMessage'; RecordKinds = @('RDPClient 1028') }
    @{ Label = 'User name hash'; Field = 'TraceMessage'; RecordKinds = @('RDPClient 1029') }
    @{ Label = 'Transaction ID'; Field = 'TransactionId'; RecordKinds = @('Security 4660') }
    @{ Label = 'Transmitted services'; Field = 'TransmittedServices'; RecordKinds = @('Security 4649') }
    @{ Label = 'Subtree delete'; Field = 'TreeDelete'; RecordKinds = @('Security 5141') }
    @{ Label = 'Device ID'; Field = 'UMDFDeviceInstallBegin/DeviceId'; RecordKinds = @('DriverFrameworks-UserMode 10000') }
    @{ Label = 'Driver framework version'; Field = 'UMDFDeviceInstallBegin/FrameworkVersion'; RecordKinds = @('DriverFrameworks-UserMode 10000') }
    @{ Label = 'Update'; Field = 'Update'; RecordKinds = @('MsiInstaller 1022') }
    @{ Label = 'Update source'; Field = 'Update Source'; RecordKinds = @('Defender 2001') }
    @{ Label = 'Update state'; Field = 'Update State'; RecordKinds = @('Defender 2001') }
    @{ Label = 'Acting account'; Field = 'User'; RecordKinds = @(
        'Sysmon 2', 'Sysmon 7', 'Sysmon 9', 'Sysmon 11', 'Sysmon 13', 'Sysmon 14', 'Sysmon 17', 'Sysmon 18', 'Sysmon 22', 'Sysmon 23', 'Sysmon 26'
    ) }
    @{ Label = 'Runs as'; Field = 'User'; RecordKinds = @('Sysmon 1') }
    @{ Label = 'User given'; Field = 'User'; RecordKinds = @(
        'Defender 1000', 'Defender 1001', 'Defender 1002', 'Defender 1005', 'Defender 1006', 'Defender 1007', 'Defender 1008', 'Defender 1010'
        'Defender 1013', 'Defender 2003', 'Sysmon 3', 'Sysmon 5'
    ) }
    @{ Label = 'UserAccountControl changes'; Field = 'UserAccountControl'; RecordKinds = @('Security 4720', 'Security 4738') }
    @{ Label = 'Runs as'; Field = 'UserContext'; RecordKinds = @('TaskScheduler 100', 'TaskScheduler 101', 'TaskScheduler 102', 'TaskScheduler 103') }
    @{ Label = 'Stop requested by'; Field = 'UserContext'; RecordKinds = @('TaskScheduler 330') }
    # The record does not tell whose account it is: the one the task runs as, or another.
    @{ Label = 'User given'; Field = 'UserContext'; RecordKinds = @('TaskScheduler 106') }
    @{ Label = 'Acting account'; Field = 'UserId'; RecordKinds = @('Windows PowerShell 800') }
    @{ Label = 'Acting account'; Field = 'UserName'; RecordKinds = @('TaskScheduler 141') }
    @{ Label = 'Logged-on account'; Field = 'UserName'; RecordKinds = @('TaskScheduler 119') }
    @{ Label = 'User given'; Field = 'UserName'; RecordKinds = @('TaskScheduler 140') }
    @{ Label = 'User principal name'; Field = 'UserPrincipalName'; RecordKinds = @(
        'Security 4720', 'Security 4738', 'Security 4741', 'Security 4742'
    ) }
    @{ Label = 'UTC time'; Field = 'UtcTime'; RecordKinds = @(
        'Sysmon 1', 'Sysmon 2', 'Sysmon 3', 'Sysmon 4', 'Sysmon 5', 'Sysmon 6', 'Sysmon 7', 'Sysmon 8', 'Sysmon 9', 'Sysmon 10', 'Sysmon 11'
        'Sysmon 13', 'Sysmon 14', 'Sysmon 15', 'Sysmon 16', 'Sysmon 17', 'Sysmon 18', 'Sysmon 22', 'Sysmon 23', 'Sysmon 26'
    ) }
    @{ Label = 'Destination address'; Field = 'Value'; RecordKinds = @('RDPClient 1102') }
    @{ Label = 'Destination host'; Field = 'Value'; RecordKinds = @('RDPClient 1024') }
    @{ Label = 'Disconnect reason code'; Field = 'Value'; RecordKinds = @('RDPClient 1026') }
    @{ Label = 'Setting concerned'; Field = 'Value'; RecordKinds = @('Defender 5013') }
    @{ Label = 'BAM time'; Field = 'ValueData'; RecordKinds = @('BAM value') }
    @{ Label = 'Program'; Field = 'ValueName'; RecordKinds = @('BAM value') }
    @{ Label = 'Hardware IDs'; Field = 'VendorIds'; RecordKinds = @('Security 6416') }
    @{ Label = 'Sysmon version'; Field = 'Version'; RecordKinds = @('Sysmon 4') }
    @{ Label = 'Product version'; Field = 'Version'; RecordKinds = @('MsiInstaller 1033') }
    @{ Label = 'Disk number'; Field = 'VhdDiskNumber'; RecordKinds = @('VHDMP 1', 'VHDMP 2') }
    @{ Label = 'Virtual disk file'; Field = 'VhdFileName'; RecordKinds = @('VHDMP 1', 'VHDMP 2') }
    @{ Label = 'Wake source detail'; Field = 'WakeSourceText'; RecordKinds = @('Power-Troubleshooter 1') }
    @{ Label = 'Wake source type'; Field = 'WakeSourceType'; RecordKinds = @('Power-Troubleshooter 1') }
    @{ Label = 'Wake time'; Field = 'WakeTime'; RecordKinds = @('Power-Troubleshooter 1') }
    @{ Label = 'Source host'; Field = 'Workstation'; RecordKinds = @('Security 4776') }
    @{ Label = 'Workstation in the record'; Field = 'WorkstationName'; RecordKinds = @('Security 4624', 'Security 4625', 'Security 4649') }
)

# Stage 3: 3-evaluator/forms
# A row's criticality, as the cell holds it, the highest first: the number
# before the word keeps them in order wherever they are sorted as text.
$CriticalityLevels = @('1 critical', '2 high', '3 medium', '4 low', '5 informational', '6 not stated')
# The roles a host can have, as the tables and $Run.HostFacts.Roles write them.
$HostRoleWords = @('workstation', 'member server', 'standalone server', 'domain controller')
# The values of a record's header that Invoke-RecordKind keeps with its fields,
# as Header/<Value>, beside the process ID and the user ID it keeps of every
# record: for each kind of record those its indicators test. Value: EvtxECmd's
# name for it.
$HeaderFields = @(
    @{ RecordKind = 'PowerShell 4104'; Value = 'Level'; Grade = 'none'; RestsOn = 'an indicator tests it' }
    @{ RecordKind = 'Security 4648'; Value = 'Computer'; Grade = 'none'; RestsOn = 'an indicator tests it' }
    @{ RecordKind = 'Security 4673'; Value = 'Keywords'; Grade = 'none'; RestsOn = 'an indicator tests it' }
)

# Stage 3: 3-evaluator/tests
# The fields a record holds empty where Windows was not set to record them:
# read as left out, never as an empty text. A 4688's command line is empty
# unless a policy fills it. Its parent name is not one of them: written empty,
# it is tested as it stands, read as naming no parent (inferred).
$EmptyMeansNotRecorded = @(
    @{ RecordKind = 'Security 4688'; Field = 'CommandLine'; Grade = 'documented'; RestsOn = 'knowledge base' }
)
# How long one pattern may take on one value, in milliseconds, and how often in
# a run it may take longer before it is tried no more. Well above the slowest
# value met, 3,021 ms: what hangs on the limit hangs on the machine's load.
$PatternTimeLimit = 10000
$PatternTimeOutsAllowed = 5

# Stage 3: 3-indicators/match
# What stands after a program's name in a field of $ProgramFields that holds a
# path and host: the computer's name, in brackets.
$HostAfterProgram = ' \([^\\()]+\)\z'
# A text that ends in a character no file name can hold.
$NotInFileName = '[<>:"/|?*\x00-\x1F]\z'
# A field in the words of a caveat; one not here is given by its name.
$FieldWords = @(
    @{ Field = 'CommandLine'; Words = 'command line' }
    @{ Field = 'ParentProcessName'; Words = 'parent name' }
)
# The indicators not tested, and why: named in run.log, counted in the
# overview, never a caveat on a row. Written by the indicators' table script.
$IndicatorsLeftOut = @(
    @{ Indicator = 'proc_creation_win_wmiprvse_spawning_process'
       Why = 'it tests LogonId not-equals an empty value, which a field compared as a number cannot be tested against' }
)

# Stage 3: 3-indicators/case-and-order
# The copy of -IndicatorPath's file in the run folder.
$CaseIndicatorCopyName = 'case-indicators.txt'

# Stage 3: 5-csv/one-walk
# The noise file's columns (ADR 0011): the timeline's, and the noise rule.
$NoiseColumns = @(
    'Time (UTC)', 'Time (host local)', 'Criticality', 'Host', 'Account', 'Attribution', 'Tactics'
    'Descriptor', 'Details', 'Techniques', 'Indicator match', 'Caveats', 'Time label', 'Noise rule', 'Source'
)

# Stage 3: 4-accounts
# The columns of the accounts output and of its noise file (ADR 0011).
$AccountsColumns = @(
    'Window', 'Kind', 'Account', 'Logon session', 'Logon kind', 'Source host', 'Start', 'Start because'
    'End', 'End because', 'Duration', 'Caveats', 'Source'
)
$AccountsNoiseColumns = @(
    'Window', 'Kind', 'Account', 'Logon session', 'Logon kind', 'Source host', 'Start', 'Start because'
    'End', 'End because', 'Duration', 'Caveats', 'Noise rule', 'Source'
)

# The columns of the programs output (ADR 0011).
$ProgramsColumns = @(
    'Program', 'Criticality', 'Indicator match', 'Host', 'Account', 'Named by', 'SHA-1', 'Size', 'File modified (UTC)', 'Caveats', 'Source'
)

# Stage 3: 5-overview
# The overview's columns (ADR 0011).
$OverviewColumns = @('Section', 'Item', 'Value', 'Count', 'Rests on')
# The most lines of Other hosts; only the least telling lines are cut.
$OtherHostLinesShown = 40
# The actions, and those narrower, whose lines of Other hosts name the account
# acted on, not who acted: whom a logon was tried for, whose credentials were
# used. By action, the words before the names, as JSON Lines has them for key.
$ActedOnAccountWords = @{
    'logon refused'             = 'Accounts tried'
    'explicit credentials used' = 'Credentials of'
}
# Two choices of noctuary's own for the section Searched. A kind of record of
# which none was read is named where at least so many indicators read it.
$MainKindIndicators = 10
# A log is named where its first record is later than its folder's earliest, or
# its last is earlier than its folder's latest, by more than this: nothing it
# would show of the time before, or after, is there, and that is no sign that
# nothing happened. A day, since a log that is quiet overnight is ordinary.
$LogSpanDiffersBy = [TimeSpan]::FromDays(1)
# Refused logons so far apart, or farther, are two rows: the attempts after such
# a pause are an action of their own. noctuary's own choice.
$RefusedLogonGap = [TimeSpan]::FromHours(1)
# The words of Met that name no kind of record and no kind of action:
# 'always', and a condition of the run. What holds each, of $Run (a row is one
# of $Run.Rows, on the timeline or in the noise file):
#   'role not determined'    HostFacts.Roles holds more than one role
#   'a server'               HostFacts.Roles holds a role but 'workstation'
#   'loose input'            Intake.Recognised is $false
#   'a Velociraptor collection'  Intake.Layout is 'Velociraptor'
#   'an extracted Velociraptor collection'  the same, and Intake.Packing is
#                            'extracted'
#   'a KAPE collection with no skip log'  Intake.Layout is 'KAPE', and no skip
#                            log stands at its root
#   'a zip name outside ASCII'  Intake.Packing is 'zip' or 'split zip', and a
#                            Path of Intake.Files or Intake.NotRead has a
#                            character above '~' (an entry whose name could not
#                            be read stands in NotRead, with U+FFFD in it)
#   'a cut file'             a file of FilesToRead whose Decision.Cut is $true
#   'a padded file'          one whose Decision.Padded is $true
#   'a hive read'            HiveReadings is not empty
#   'a dirty hive'           a hive reading whose Output.Reading is not 'clean'
#   'a .NET Framework tool'  a tool of Tools whose Build.ClrHeader is 'present'
#   'an event log not passed'  an outcome of FileOutcomes whose File is an event
#                            log and whose Status is not PASS
#   'another host'           a row whose OtherSide is not ''
#   'a network logon from a public address'  a row with a record of its own of
#                            Security 4624 type 3 where IpAddress is not -,
#                            0.0.0.0, ::1 or 127.0.0.1, whose IpAddress is a
#                            public address, as Other hosts tells public from
#                            private
#   'a level not stated for the role'  HostFacts.Roles holds more than one
#                            role, and a row's Criticality is '6 not stated'
#   'attribution by active window'  a row whose AttributionBasis is 'active window'
#   'a name ending in $ by active window'  a row whose AttributionBasis is
#                            'active window', with one of Accounts ending in $
#   'an account not determined'     a row whose AttributionBasis is 'not determined'
#   'an account shown as its SID'   a row with one of Accounts beginning 'S-1-'
#   'a time of unknown zone'  a row whose Time, or one of OtherTimes, is not
#                            known to be UTC
#   'a tactic not stated'    a row whose Tactics holds 'not stated'
#   'a tactic not told'      a row whose Tactics holds 'not told'
#   'a tactic of several'    a row whose Tactics starts with a tactic and has
#                            another after it
#   'several techniques'     a row with more than one of Techniques
#   'a join caveat'          a row with a caveat beginning 'join: rests on' or
#                            'join: not shown on this release'
#   'a record that may repeat'  a row with a caveat beginning
#                            'record: may repeat a record of'
#   'a record taken in'      a row with one of CrossReferences marked TakenIn
#   'a connection with its end'  a row with one of CrossReferences marked
#                            TakenIn that has a Time, a connection's end by its
#                            Via ($ConnectionEndedVia)
#   'a logon session with its end'  the same, a logon session's end
#                            ($LogonSessionEndedVia)
#   'a record on several rows'  one record among the Records of two rows
#   'rows in the noise file' a row whose DroppedBy is not ''
#   'a sign read on an engine start'  EngineSignRows is over 0
#   'a phrase of our own'    a row with a value for a piece of its first kind of
#                            action, the Descriptor's, in $OwnDescriptorPieces,
#                            where $DescriptorPieces has none for that action
#                            and kind of record (Get-HeldKind)
$GapConditionWords = @(
    'always', 'role not determined', 'a server', 'loose input', 'a Velociraptor collection', 'an extracted Velociraptor collection', 'a KAPE collection with no skip log', 'a zip name outside ASCII'
    'a network logon from a public address', 'a level not stated for the role'
    'a cut file', 'a padded file', 'a hive read', 'a dirty hive', 'a .NET Framework tool', 'an event log not passed', 'another host'
    'attribution by active window', 'a name ending in $ by active window', 'an account not determined', 'an account shown as its SID'
    'a time of unknown zone'
    'a tactic not stated', 'a tactic not told', 'a tactic of several', 'several techniques', 'a join caveat', 'a record that may repeat', 'a record taken in'
    'a connection with its end', 'a logon session with its end', 'a record on several rows'
    'rows in the noise file', 'a phrase of our own', 'a sign read on an engine start'
)
# What the word of $GapConditionWords reads that names a kind of record with its
# field.
$GapConditionValues = @(
    @{ Word = 'a network logon from a public address'
       RecordKind = 'Security 4624 type 3 where IpAddress is not -, 0.0.0.0, ::1 or 127.0.0.1'; Field = 'IpAddress' }
)
# What a knowledge gap means to a responder, in one sentence. Items: of
# $KnowledgeGaps, each in one row; @() where the script stands in for the
# knowledge base, or does not use what it holds, and no item says so. Met: what
# a run must hold for the overview to show it, any one enough: a kind of record
# in a row, a kind of action on a row, or a word of $GapConditionWords. @():
# never shown, since it concerns the build alone, or since no test tells it and
# no row is read wrongly without it.
# Two sample rows until 5-overview/gaps writes them all.
$GapStatements = @(
    # Remote access and other hosts
    @{ Items = @(); Met = @('a record taken in')
       Statement = 'Records that Windows writes as part of another act stand in that act''s row, without times of their own but for the end of a Remote Desktop connection or of a logon session, even a provider that a PowerShell engine loaded hours later. That they belong to it is inferred from the values they share, such as an account, an address, a product code, a process ID or the ID of a PowerShell engine, and from their times, or, for the console of a PowerShell engine whose record holds no process ID, from their times alone: another act alike in these and close to it in time can be among them.' }
    @{ Items = @(); Met = @('a network logon from a public address')
       Statement = 'A network logon from a public address that has a row of its own may still be the first step of a Remote Desktop connection: look for a Remote Desktop logon or reconnect of the same account from the same address after it. It stands in that one''s row only where it came at most 2 minutes before it and the input shows the host''s boot (a System log that covers it); where the log ends or was cleared within those 2 minutes, that none follows is not shown.' }
    @{ Items = @(); Met = @('a connection with its end')
       Statement = 'A connection''s end on a Remote Desktop logon or reconnect is not the end of its session: the session can go on without it and be reconnected.' }
    @{ Items = @(); Met = @('a logon session with its end')
       Statement = 'The end of a logon session on its logon''s row is that of the one logon ID, or the later of a linked pair''s two, often seconds after the logon, and is not shown to be the user''s sign-out: what it ends is not settled.' }
    @{ Items = @('host-intermediary'); Met = @('another host')
       Statement = 'The source host on a row can be a gateway, a relay or a jump host: no row says whether the action began further back.' }
    @{ Items = @('host-own-address-not-told', 'host-own-name-values', 'host-own-session-side'); Met = @('another host')
       Statement = 'A connection the examined host made to its own address or name can read as one from another host: compare the other side with the name and addresses under Host.' }
    @{ Items = @('host-equal-under'); Met = @('another host')
       Statement = 'One machine can stand under several names and addresses: none are taken as the same, so its rows can be spread over several lines of Other hosts.' }

    # Whose action it is
    @{ Items = @('win-lock-audit-off', 'win-lock-other-releases'); Met = @('attribution by active window')
       Statement = 'An account can be named by active window while its screen was locked: a lock is seen only in a 4800, which needs Audit Other Logon/Logoff Events, and which records a lock writes is known from Windows 11 25H2 alone.' }
    @{ Items = @(); Met = @('a name ending in $ by active window')
       Statement = 'An account put forward by active window whose name ends in $ may be another host''s computer account, not a person''s: which of the two is not told, so weigh any other account beside it first.' }
    @{ Items = @('parent-fields-assigned-parent', 'ses-parent-assigned-unseen'); Met = @('Security 4688', 'Sysmon 1')
       Statement = 'The parent on a process start is the one the record names. It can have been assigned (parent spoofing), and neither a 4688 nor a Sysmon 1 shows that.' }
    @{ Items = @('creator-start-record-tie', 'ses-creator-tie-not-held', 'sec-4688-target-subject-role', 'ses-role-4688-subject-unknown'); Met = @('Security 4688')
       Statement = 'Where a 4688 has a Target Subject, its Creator Subject may be neither the caller nor the account the process ran as, so it counts only where the creator''s own start record bears it out.' }
    @{ Items = @('process-start-identifier-fields', 'ses-role-terminal-session'); Met = @('Security 4688', 'Sysmon 1')
       Statement = 'No row says which other row is its parent''s start: follow the parent''s process ID or Sysmon''s ParentProcessGuid in the tool outputs in the run folder. A start that shows no exit may still have ended: its exit may not have been recorded, or may stand on a row of its own, as a 4689 does where the host''s boot is not known (no System log, or a record from before it begins).' }
    @{ Items = @('sec-4689-subject-role', 'ses-role-sysmon5-user'); Met = @('Security 4689', 'Sysmon 5')
       Statement = 'No row says who ended a process: the account a 4689 or a Sysmon 5 names may only be the one the process ran as.' }
    @{ Items = @('role-7045-header-user'); Met = @('System 7045')
       Statement = 'A service install that only a 7045 shows is put down to the SID in the record''s header. Where it was asked for from another host, whose SID that is is not known.' }
    @{ Items = @('role-header-user-clients'); Met = @('PowerShell 4103', 'PowerShell 4104', 'PowerShell 40961', 'PowerShell 40962', 'PowerShell 53504', 'Windows PowerShell 400', 'Windows PowerShell 800')
       Statement = 'A PowerShell row is put down to the account in its record''s header, or in the text of an 800, as a rule the one the process ran as; an engine''s start (Windows PowerShell 400) to that of the console or listener record on its row, and to none where no such record is tied, as where the input does not show the host''s boot (a System log that covers it) and for an engine below Windows.old, whose boots noctuary does not tell. Whose account that is where a script impersonates, in a JEA endpoint with a virtual or RunAs account, or where another program than powershell.exe runs PowerShell is not known, and no field shows any of these.' }
    @{ Items = @('role-header-user-not-settled'); Met = @('System 7040', 'MsiInstaller 1033', 'MsiInstaller 11707')
       Statement = 'Who changed a service''s start type (7040) or installed software (MsiInstaller 1033 and 11707) is not settled by the record: the SID in its header can be another''s, and the row is never put down to it.' }
    @{ Items = @('role-task-106-140'); Met = @('TaskScheduler 106', 'TaskScheduler 140')
       Statement = 'The account a task''s 106 or 140 names can be the one the task runs as or another, and the record does not tell which: who registered or updated the task is the account of a 4698 or 4702 of the same act, where there is one.' }
    @{ Items = @('ses-xref-account-not-held', 'xref-other-activities'); Met = @('attribution by active window', 'an account not determined')
       Statement = 'A row whose record gives a logon ID and no account does not name the account behind that logon ID: look it up in the Logon session column of the accounts output.' }
    @{ Items = @(); Met = @('always')
       Statement = 'Launches asked for in the shell are read from the hives of the users'' profiles alone: those of Windows'' own accounts (SYSTEM, LOCAL SERVICE, NETWORK SERVICE) and of the default profile are not read for them.' }
    @{ Items = @('activity-initiated-by', 'noise-initiator-held', 'noise-initiator-open'); Met = @('always')
       Statement = 'No row says whether a person or Windows itself caused an action, and SYSTEM as the account does not rule a person out.' }
    @{ Items = @('rv-log-cleared-fields'); Met = @('Security 1102', 'System 104')
       Statement = 'On Windows 11 24H2 and Windows Server 2025, a cleared log''s 1102 or 104 can be in a newer form that has not been seen: its row may not name the account that cleared the log.' }
    @{ Items = @(); Met = @('Security 4624', 'Security 4625')
       Statement = 'Whether an account is the host''s own or the domain''s is not told from its SID: of two accounts ending in -500, read the domain before the name.' }
    @{ Items = @('sid-all-services', 'sid-others-not-held', 'acc-sids-not-held'); Met = @('an account shown as its SID')
       Statement = 'Some well-known SIDs are not recognised: where the record gives no name, the row shows the SID alone.' }
    @{ Items = @('ses-fast-startup-logon-id', 'logon-id-across-fast-startup'); Met = @('host shut down for fast startup', 'host started from fast startup')
       Statement = 'Records before and after a fast-startup shutdown are never tied by logon ID, so a logon session that spans one can show without its logon or its end.' }
    @{ Items = @('logoff-4634-after-4647-question'); Met = @('Security 4647')
       Statement = 'A 4647 with no 4634 after it is not known to be unusual: the logon session is taken as ended at the first of the two.' }

    # Indicators, techniques and levels
    @{ Items = @(); Met = @('a sign read on an engine start')
       Statement = 'Some signs on a PowerShell engine''s start (Windows PowerShell 400) are signs of a command line, read from its HostApplication. The double quotes of the line can be missing there, so a sign that rests on one may not show.' }
    @{ Items = @('ordinary-count-4625', 'ordinary-counts-other', 'tie-failed-logons-guessing-spraying', 'tie-kerberos-failures-in-number', 'noise-ordinary-counts', 'noise-ordinary-count-4776-4771', 'noise-ordinary-count-logons'); Met = @('Security 4625', 'Security 4768', 'Security 4771', 'Security 4776')
       Statement = 'How many failed logons or Kerberos failures are ordinary is not known, so no row is marked as password guessing, spraying or account enumeration for their number: judge it from the counts under Other hosts and the rows themselves.' }
    @{ Items = @('conditions-over-several-actions', 'concurrent-process-count', 'crt-composite', 'crt-case-composite'); Met = @('always')
       Statement = 'Each row is rated on its own: no sequence of actions, no logon session or Remote Desktop session as a whole and no second lsass.exe running beside the first is pointed out.' }
    # Not shown: no run can tell it, and no row is read wrongly without it: no output compares two artefacts.
    @{ Items = @('absence-as-tell'); Met = @()
       Statement = 'An action that one artefact shows and another that covers its time does not is not pointed out.' }
    @{ Items = @('ind-name-missing'); Met = @('Security 4688', 'Sysmon 1', 'Security 4697', 'System 7045')
       Statement = 'No indicator is made for the name of evil-winrm, gsecdump.exe, jlaive, responder, secretsdump.py, timestomp.exe or winzapper: search the timeline for them. A case indicator matches only a whole value or file name, extension included, and the file name of evil-winrm, jlaive and responder on Windows is not known.' }
    @{ Items = @('ind-norm-path-form', 'ind-norm-early', 'ind-norm-other-parents'); Met = @('Security 4688', 'Sysmon 1')
       Statement = 'An indicator match on the path or parent of a Windows process can be an ordinary start, above all for explorer.exe and a child of lsass.exe: check the path and parent on the row.' }
    @{ Items = @('eva-parts-unsettled'); Met = @('PowerShell 4104')
       Statement = 'Whether a log holds every part of a long PowerShell script block is not known: where the row''s caveat says parts are not there, an indicator may have missed what they held.' }
    @{ Items = @(); Met = @('Security 4688', 'Sysmon 1')
       Statement = 'A command line padded with line breaks or tabs, to push its end out of sight, is not pointed out: EvtxECmd writes any run of them as one comma and a space.' }
    @{ Items = @('eva-hex-odd-operands'); Met = @('Security 4656', 'Security 4663', 'Sysmon 1')
       Statement = 'Two detection rules test a value whose reading is not settled: LSASS Access From Non System Account can miss a match for it, and WmiPrvSE Spawned A Process is not tested.' }
    @{ Items = @('crt-role-unknown'); Met = @('a level not stated for the role')
       Statement = 'Where the host role is not determined, some kinds of action have the level 6 not stated: such a row is unrated, not low.' }
    @{ Items = @('tec-no-tie', 'tec-words-restriction', 'tec-case-tests-and-words', 'eva-missing-field-tie'); Met = @('always')
       Statement = 'A row with no technique is not shown to be free of one: for many records none is known, and one that rests on more than the record shows, such as pass the hash behind an NTLM logon, is left out.' }
    @{ Items = @('tec-tactic-statements', 'tec-case-registry-pattern', 'tec-case-indicator-alone'); Met = @('a tactic not stated')
       Statement = 'Where Tactics starts with not stated, the tactics after it are all those the row''s techniques can serve, not what the action was shown to be for.' }
    @{ Items = @(); Met = @('a tactic of several')
       Statement = 'Where ATT&CK lists a technique under several tactics, it does not say which one an action serves. The one shown first is inferred from the record''s values, such as a service''s start type or a task''s triggers, and those after it can hold too.' }
    @{ Items = @(); Met = @('a tactic not told')
       Statement = 'Where Tactics starts with not told, the record does not show that the action was for one of the tactics after it, or it was for two at once: a new member of Administrators gains rights and keeps them.' }
    @{ Items = @('tec-strength-ties-order'); Met = @('several techniques')
       Statement = 'Where a row has several techniques, being first does not always mean better shown: those of equal strength are only put in a fixed order.' }

    # The words of a row
    @{ Items = @(); Met = @('a phrase of our own')
       Statement = 'For some kinds of action, such as a PowerShell pipeline run or a software installation finished, the phrase in Descriptor, or a part of it, is noctuary''s own, not the knowledge base''s, and for some so is the order of the values in Details: Details has the values the phrase was made of.' }

    # Noise
    @{ Items = @('noise-case-service-logon', 'noise-case-system-logon', 'noise-case-system-privileges'); Met = @('service logon of a built-in account', 'system logon', 'special privileges assigned to a System logon')
       Statement = 'Most logons by SYSTEM, LOCAL SERVICE and NETWORK SERVICE are in the noise file, none of them with an indicator match. Whether a person''s act, such as starting a service, can lie behind one is not known.' }
    @{ Items = @('noise-case-anonymous-logon'); Met = @('anonymous network logon', 'anonymous network logon with no address')
       Statement = 'Anonymous network logons of one form (NTLM V1, key length 0, no address, no workstation name) up to 60 s after a start of Windows are in the noise file on a workstation of Windows 7 to Windows 10 1607 and, on Windows Server 2012 R2, on a domain controller and a server in no domain, none of them with an indicator match; the server''s were read on one host, Windows 8, 8.1 and 10 1507 are taken to be as the releases beside them, and whether such a logon is ordinary on a workstation in a domain is not known. Any other, one with a loopback address or on another host among them, stays on the timeline.' }
    @{ Items = @('noise-case-dollar-name-logon'); Met = @('network logon of a name ending in $')
       Statement = 'An account name ending in $ does not show a computer account: attackers create such names too. Its rows are never dropped for the name.' }
    @{ Items = @('noise-case-no-word'); Met = @('Sysmon service stopped')
       Statement = 'A row of the Sysmon service stopping is not by itself a sign of tampering: an update, an uninstall or a shutdown stops it too.' }
    @{ Items = @('noise-case-service-started'); Met = @('service state changed')
       Statement = 'On a Windows in another display language than English, a service starting or stopping may read only as a change of its state.' }

    # Times, and records that belong together
    @{ Items = @('rv-zone-unknown', 'zones-of-joined-times', 'rv-zone-defender-detection-time'); Met = @('a time of unknown zone')
       Statement = 'A time without a Z is of unknown zone and can be hours off, and so can its row''s place in the timeline: Defender''s Detection Time on Windows before 10 1709 and on Windows Server before 2022 is one.' }
    @{ Items = @('multi-trace-activities-without-join', 'powershell-800-4103-join', 'defender-action-joins', 'rdp-client-and-lsm-ties-open', 'rdp-session-pairing-forms'); Met = @('Sysmon 23', 'Sysmon 26', 'PowerShell 4103', 'Windows PowerShell 800', 'Defender 1118', 'Defender 1119',
        'remote desktop connection started', 'remote desktop connection accepted',
        'remote desktop session reconnected', 'remote desktop session disconnected')
       Statement = 'One action can stand as two rows where nothing ties its records: a file deleted (Sysmon 23 and 26), a PowerShell pipeline (800 and 4103), a failed Defender action (1118 and 1119). The steps of one Remote Desktop connection are not tied to each other either, bar any records taken in, which Joins counts.' }
    @{ Items = @('record-shows-several-actions'); Met = @('a record on several rows')
       Statement = 'One record can stand behind several rows, where it shows several actions: rows are not a count of records.' }
    @{ Items = @('powershell-joins', 'identifier-bounds-others'); Met = @('a join caveat')
       Statement = 'A row with the caveat join: not shown on this release may hold a record of another run of the same script block.' }
    @{ Items = @('task-run-joins'); Met = @()
       Statement = 'The records of a scheduled task''s run are tied by its GUID, unique on one host. Whether the log of a previous installation (Windows.old) can hold the same one is not known; none is expected.' }
    @{ Items = @('record-identity-across-inputs'); Met = @('a record that may repeat')
       Statement = 'Two records of two files with the same number and time, but not the same in every value, stand on two rows, each with a caveat: they may be one record.' }
    @{ Items = @('task-registration-writes-140'); Met = @('scheduled task created')
       Statement = 'Creating a scheduled task can also write a record of an update (140): an update within moments of the creation may be no second change.' }
    @{ Items = @('service-ties-without-partner'); Met = @('Security 4697', 'System 7045')
       Statement = 'A 7045 without a 4697 is what an install leaves where the host does not audit service installs; where it does, an instance of a per-user service has a 4697 and no 7045: neither is a sign that a record was removed, as seen on Windows 11 25H2 and Windows Server 2022. Of other releases, and of other installs with only one of the two, it is not known.' }

    # The host
    @{ Items = @('host-ipv6-addresses', 'host-adapter-removed-other-cases'); Met = @('another host')
       Statement = 'The host''s addresses are IPv4 alone, and one of them may belong to an adapter since removed or disabled. IPv6, VPN and tunnel addresses are not read, so a row from one is not recognised as the host''s own.' }
    # Not shown: the Host section's own line says not determined, which no reader takes as not joined.
    @{ Items = @('host-entra-join-beyond'); Met = @()
       Statement = 'An Entra ID join given as not determined does not mean that the host was not joined: ask the tenant''s administrators.' }
    # Not shown: no step of a run reads whether the value was changed while Windows ran, and no case of it is known.
    @{ Items = @('host-current-control-set-conflict'); Met = @()
       Statement = 'The host''s name, zone, role and addresses come from the control set the SYSTEM hive names as current. If that value was changed while Windows ran, another set may have been in use.' }
    @{ Items = @('role-tests-by-server-release', 'role-polprdms-empty-data'); Met = @('role not determined')
       Statement = 'A member server and a standalone server are told apart on Windows Server 2022 alone, but for a standalone server of Windows Server 2012 R2: elsewhere the host role gives both.' }
    @{ Items = @('role-between-action-and-restart', 'role-other-controllers'); Met = @('a server')
       Statement = 'The host role of a server promoted or demoted and not yet restarted reads as if it had been. How a read-only domain controller or a forest''s first one reads is not known.' }
    @{ Items = @('role-past-domain-controller'); Met = @('a server')
       Statement = 'Nothing here says whether a server was once a domain controller.' }

    # What was read, and what the input may leave out
    @{ Items = @('vr-timeout-collection'); Met = @('a Velociraptor collection')
       Statement = 'A collection that ran into the collector''s time limit still opens and can match its reference hash. Look for Timeout Error in the collector''s log before taking an artefact as not on the host.' }
    # Not shown: the Searched section lists what the input lacks and explains none of it, which is all this says.
    @{ Items = @('ovr-logs-default-install'); Met = @()
       Statement = 'An event log that is not in the input is not explained: whether that release has it by default is not known for every log.' }
    @{ Items = @('recmd-damaged-hive-counted', 'recmdrun-damaged-hive-handling'); Met = @('a hive read')
       Statement = 'For a registry hive, Processing PASS means that RECmd reported no damage: a hive damaged in part can lose values without a word, so an empty host fact is not shown to have been empty.' }
    # Not shown: a test would put a log's name into a function, and the two events give no row to read wrongly.
    @{ Items = @('rv-event-providers'); Met = @()
       Statement = 'Events 39 and 40 of the MBAM/Operational log give no rows: look for them in EvtxECmd''s output in the run folder.' }
    @{ Items = @('evtxrun-faulted-outputs'); Met = @('an event log not passed')
       Statement = 'Where Processing fails for an event log, which of its records were not read is not known: treat its rows as incomplete.' }
    @{ Items = @('vr-cut-file-sign', 'vr-cut-file-staging'); Met = @('a cut file')
       Statement = 'A cut file is read as far as it goes: the last record of a cut event log can hold values that are not its own, and a cut hive can lack values. A cut is told only from the sizes the collector recorded.' }
    # Not shown: whether it ever happens is open, and nothing in a collection tells it. Every rebuilt file compared on a volume at rest was whole.
    @{ Items = @('idx-rebuild-rule', 'vr-sparse-which-files'); Met = @()
       Statement = 'A file rebuilt from the collector''s index may lack data that the live host had not yet written to its volume.' }
    @{ Items = @('sparse-padding-line', 'vr-padded-range', 'vr-stored-vs-listed-size'); Met = @('a padded file')
       Statement = 'A file stored by ranges of which the collector could not read one is not read and fails Processing, though part of it may be sound: the collection still holds it. One with no index is read, and can hold zeros in that range.' }
    @{ Items = @('evtx-resized-log-gap'); Met = @('an event log not passed')
       Statement = 'An event log whose maximum size was changed after it filled may fail Processing with nothing lost.' }
    # Not shown: a run claims a clearing only from a record of it, and no step keeps where a log's numbers start.
    @{ Items = @('evtx-cleared-log-first-id'); Met = @()
       Statement = 'An event log whose record numbers do not start at 1 is not reported as cleared: only the record of a clearing shows one.' }
    # Not shown: each such file is in not-read.csv, and the Warnings and the overview count them.
    @{ Items = @('ntfs-vss-tree'); Met = @()
       Statement = 'Files that a Velociraptor collection took from a shadow copy are not read; those of the live volume stored beside them under uploads/ntfs_vss are.' }
    @{ Items = @('manifest-row-without-entry', 'extraction-awkward-names', 'stored-name-other-collisions-and-extraction', 'vr-stored-name-case-collision'); Met = @('an extracted Velociraptor collection')
       Statement = 'A file that the collector stored and the input does not hold, such as one lost when the zip was extracted, is not pointed out: compare with the collector''s uploads.json, or run on the zip.' }
    # Not shown: no step reads the collector's log for the sign, and the host's name comes from its hives.
    @{ Items = @('vr-image-remap-signs', 'vr-host-name-source'); Met = @()
       Statement = 'The collector''s records name the machine it ran on, even where it read an image of the examined host there. A remapped image can show as a message in the collector''s log.json that begins with Applying remapping; one attached under a drive letter leaves no sign.' }
    @{ Items = @('extraction-levels'); Met = @('loose input')
       Statement = 'A collection given below its top folder is read by the loose fallback: files are chosen by name alone, and what the collector recorded of them is not used.' }
    @{ Items = @('kape-form'); Met = @('a KAPE collection with no skip log')
       Statement = 'KAPE names a file whose content it has stored already only in its skip log, and the input holds none: whether files were left out so is not known. The last lines of its console log give their number, as Deduplicated.' }
    @{ Items = @('zip-bit11-non-ascii-names', 'vr-zip-zip64-bit11'); Met = @('a zip name outside ASCII')
       Statement = 'A file in a zip whose name has letters outside ASCII may not be recognised: not-read.csv lists those whose name could not be read.' }
    @{ Items = @('exceptionless-net472-off'); Met = @('a .NET Framework tool')
       Statement = 'If the .NET Framework 4.7.2 build of a tool was used (the run log names it), it is not shown that its error reporting made no network connection from the analysis machine.' }

    # Nothing a responder sees or does changes
    @{ Items = @('zip64-when-written'); Met = @()
       Statement = 'A zip is read the same with or without Zip64 records.' }
    @{ Items = @('idx-accessors-offering-ranges'); Met = @()
       Statement = 'Whether a file with an index beside it is laid out rests on that index and the collector''s record of it, not on how it was collected.' }
    @{ Items = @('recmd-regfiletime-order', 'recmdrun-regfiletime-invariant-order'); Met = @()
       Statement = 'No host fact is read from a time RECmd writes as text, so its order of day and month reaches no output.' }
    @{ Items = @('evtxrun-json-unreadable-time-line'); Met = @()
       Statement = 'A record without a time is given as not determined, whichever way the tool leaves the time out.' }
    @{ Items = @('evtxrun-inc-shared-ids'); Met = @()
       Statement = 'EvtxECmd is given the event IDs alone; which provider wrote a record is tested on each one it writes out.' }
    @{ Items = @('vr-release-in-collection'); Met = @()
       Statement = 'No row, host fact or check rests on which release of the collector made the collection.' }
    @{ Items = @('loose-hive-type-content'); Met = @()
       Statement = 'The hives whose type cannot be told from their content are none this release reads.' }
    @{ Items = @('recmdrun-batch-json-generated-members'); Met = @()
       Statement = 'An output with a key more or fewer than tested is not read, and Processing says so.' }
    @{ Items = @('recmdrun-two-readings'); Met = @()
       Statement = 'It concerns only how the two readings of a dirty hive are made; which reading a value comes from is recorded.' }
    @{ Items = @('recmdrun-raw-read'); Met = @()
       Statement = 'A hive that Windows has in use is not taken as read: Processing fails for it.' }
    @{ Items = @('evtxecmd-files-of-2026-12-0'); Met = @()
       Statement = 'Each tool''s version, SHA-256 and signature are recorded, and none is compared with a known hash.' }
    @{ Items = @('exceptionless-off-outputs-same'); Met = @()
       Statement = 'Every output is judged by its own form and its count of records, with the tools'' error reporting off as in every run.' }
    @{ Items = @('evtxecmd-ctrl-c-outcome'); Met = @()
       Statement = 'It concerns a run that was stopped, which leaves no overview.' }
    @{ Items = @('tool-path-lookup', 'tool-child-time-limit'); Met = @()
       Statement = 'It concerns how the tools are found, started and stopped, not what they read.' }
    @{ Items = @('dsc-values-differ'); Met = @()
       Statement = 'Where two records of a row differ on a value, Details gives both.' }
    @{ Items = @('dsc-no-value-not-researched', 'eva-no-value-sysmon-1', 'rv-no-value-sysmon-other'); Met = @()
       Statement = 'The value is shown as the record writes it.' }
    @{ Items = @('rv-time-sysmon-meaning'); Met = @()
       Statement = 'The time Sysmon gives of a process start or exit is taken as when it happened: inferred, from records of Windows 11 25H2, where a start was within 0.01 s of the Security log''s.' }
    @{ Items = @('crt-combine'); Met = @()
       Statement = 'A row simply has the highest of its action''s own level and those of its matches.' }
    @{ Items = @('eva-system-root-value'); Met = @()
       Statement = 'Where the Windows folder cannot be read, the indicators that need it are named as not tested.' }
    @{ Items = @('noise-normal-on-events'); Met = @()
       Statement = 'What is ordinary is stated for the action, never for the event that records it.' }
    @{ Items = @('acc-service-logon-names-open', 'acc-names-localised'); Met = @()
       Statement = 'Windows'' own accounts are told by SID, never by name or language.' }
    @{ Items = @('acc-first-user-rid'); Met = @()
       Statement = 'No output says which account was created first.' }
    @{ Items = @('acc-name-compare'); Met = @()
       Statement = 'An account is shown under the name its records give; only letter case is disregarded where names are compared.' }
    @{ Items = @('ind-licence-open', 'ovr-drl-match', 'ovr-drl-open', 'ovr-licence-texts'); Met = @()
       Statement = 'It concerns the licence of the detection rules, not what a match on one says.' }
    @{ Items = @('jl-id-differ-open', 'jl-pair-one-process', 'jl-recmd-equal-rows'); Met = @()
       Statement = 'A record is located by its line or row in the one tool output it was read from, never by a number or by its values.' }
    @{ Items = @('ovr-log-folder-old'); Met = @()
       Statement = 'It concerns the .evt logs of Windows before Vista, whose releases are not read.' }
    @{ Items = @('ovr-log-file-names-open'); Met = @()
       Statement = 'An event log of a collection is left out only where its file''s name shows that it is a log with no event this release reads.' }
)
# The caveat of a sign that a command of the Run box meets whose time is not the
# row's (Add-RunBoxMatch): ': ' and the command follow, which the overview's
# count leaves out.
$RunBoxSignCaveat = 'sign met by a command opened at or before this time'
# The caveat of a row that stands later than rows written after it, since the
# clock was then set back (Invoke-SetBackCaveat): ' by ' and by how much follow,
# which the overview's count leaves out.
$SetBackCaveat = 'time: written before the host''s clock was set back'
# What a caveat means for the rows that carry it, in one clause, for the
# overview's Warnings: Holds, a part of the caveat's text; the first row whose
# Holds the caveat has gives Means.
$CaveatMeanings = @(
    @{ Holds = $RunBoxSignCaveat; Means = 'an indicator match on the row is of a command whose own time is not known; the caveat names it' }
    @{ Holds = 'join: rests on an identifier not known to be unique'; Means = 'a record joined to the row may be of another action' }
    @{ Holds = 'join: not shown on this release'; Means = 'the row''s records are joined by a rule shown on other releases of Windows alone' }
    @{ Holds = 'join: may be the same action as another row'; Means = 'one action may stand on two rows' }
    @{ Holds = 'record: joined from the parts that are there'; Means = 'a part of the record''s text is not in the input, so not on the row' }
    @{ Holds = 'record: recovered'; Means = 'the tool recovered a record of the row: it was not among the live records of its log or hive' }
    @{ Holds = 'record: may repeat a record of'; Means = 'one record held by two files may stand on two rows' }
    @{ Holds = 'record: its Prefetch file holds this run time'; Means = 'the program may have been started more than once at that time' }
    @{ Holds = 'record: outside the date window'; Means = 'a value on the row comes from a record outside the date window' }
    @{ Holds = 'time: when the record was written; the action came before'; Means = 'the row stands later on the timeline than its action was' }
    @{ Holds = 'time: when the record was written; the action''s own time'; Means = 'the row may stand later on the timeline than its action was' }
    @{ Holds = 'no run shown'; Means = 'the row shows a program''s file in Amcache, not that the program ran, nor when the file came' }
    @{ Holds = 'or more other entries too, within 1 s'; Means = 'Windows wrote many of Amcache''s entries at once: the time is no sign of when the program ran' }
    @{ Holds = 'another record gives a program of this file name'; Means = 'another row can be of the same program' }
    @{ Holds = 'time: of unknown zone'; Means = 'the time is as its source wrote it, not known to be UTC, so its place among the others is not sure' }
    @{ Holds = 'time: the last write of the Run box''s key'; Means = 'each command on the row was opened at or before its time, not known when' }
    @{ Holds = 'time: kept on the date window''s margin'; Means = 'the action may lie outside the date window' }
    @{ Holds = 'time: began before the date window'; Means = 'the action was under way when the window opens: the row stands at its start, before the window' }
    @{ Holds = 'time: ended after the date window'; Means = 'the action was still under way when the window closes' }
    @{ Holds = 'time: first recorded before the date window'; Means = 'the use went on into the window: the row stands where it was first recorded, before the window' }
    @{ Holds = 'time: may have begun before the date window'; Means = 'the use was first recorded in the window, and may have begun before it' }
    @{ Holds = 'time: last recorded after the date window'; Means = 'the use went on after the window closes' }
    @{ Holds = 'time: first recorded after the date window'; Means = 'the use came before the row''s time, which is after the window, and may lie in the window or after it' }
    @{ Holds = 'time: active windows taken by when the record was written'; Means = 'the accounts put forward were active when the record was written, perhaps not at the action' }
    @{ Holds = 'time: the host''s clock was set back over it'; Means = 'the time was on the clock more than once: the accounts put forward were active at any of the times it can be' }
    @{ Holds = $SetBackCaveat; Means = 'the row stands later on the timeline than rows of acts that came after it' }
    @{ Holds = 'account: active when the task was created or last changed'; Means = 'the accounts put forward are those who can have set the task up, not those active when it ran' }
    @{ Holds = 'account: not every one put forward was active at every attempt'; Means = 'the row stands for several attempts: an account put forward was active at one of them at least' }
    @{ Holds = 'account: named as the process''s creator'; Means = 'whom a process start with a Target account names as its creator is known from other releases of Windows alone' }
    @{ Holds = 'active window: its account is not recorded'; Means = 'an account active then has no name in the records, so it is not among those put forward' }
    @{ Holds = 'active window: its start is not recorded'; Means = 'an account put forward may not have been active yet' }
    @{ Holds = 'active window: its end is not recorded'; Means = 'an account put forward may no longer have been active' }
    @{ Holds = 'active window: its end cannot be told'; Means = 'a logoff is in the input, but not whether it came after the logon: an account put forward may no longer have been active' }
    @{ Holds = 'active window: ended by a lock'; Means = 'an account put forward had locked its session just before' }
    @{ Holds = 'host: '; Means = 'which host the action came from, or reached, is open to that extent' }
    @{ Holds = ': may name the program that acted'; Means = 'an indicator on a program''s name was not tested there, so a match can have been missed' }
    @{ Holds = ': a program''s name stands in its text'; Means = 'an indicator on a program''s name was not tested there, so a match can have been missed' }
    @{ Holds = 'parent name not recorded'; Means = 'Sysmon could not name the parent: no sign of an unexpected one can match, and a detection rule that leaves out some parents can match for that alone' }
    @{ Holds = ': Windows makes this start itself'; Means = 'Windows can have made the start, but an intruder can make the same values: the match stands' }
    @{ Holds = ': a pattern was not tested to its end'; Means = 'an indicator was not tested whole there, so a match can have been missed' }
)
# MITRE's notice for ATT&CK's identifiers and names, as MITRE words it.
$AttackNotice = [string][char]0xA9 + ' 2026 The MITRE Corporation. This work is reproduced and distributed with the permission of The MITRE Corporation.'

#endregion CONFIG

#region FILES
# noctuary's files beside this one, in its own folder (ADR 0007). The files of
# functions, functions\<X>.ps1: function definitions and the few values only they
# use. The C# source, src\<X>.cs ($CompiledHelpers). The knowledge file: the knowledge
# tables, '$Name = <literal>' statements and comments. The rules file:
# $RulesFile, below. The file list names each, and this script, with its
# SHA-256. It is made when the files are put together for a release or a test,
# or in a clone (build\Write-FileList.ps1), and is in no commit.
$FileListName = 'noctuary-files.sha256'
$KnowledgeFileName = 'noctuary-knowledge.ps1'
# What a run says of a file it cannot use.
$FilesBelongTogether = "noctuary's files belong together:`nreplace all of them together"
# Set as each is read. $FileList: Read-FileList. $FunctionFiles,
# $KnowledgeTables: their statements (Read-ScriptFile), which MAIN runs in its
# own scope, so that each function and table is the script's.
$FileList = $null
$FunctionFiles = @()
$KnowledgeTables = $null
#endregion FILES

#region KNOWLEDGE: indicators
# The indicators of bad behaviour the knowledge base holds, at
# $KnowledgePointInTime, and the detection rules most of them were converted
# from. Their rows stand in the rules file beside the script, data that is
# read and never run: Microsoft Defender blocks a script that holds them. No
# string of a rule is changed for that. The step 'reading the rules file' fills
# the five tables here, before they are checked. The file and this region are
# written by one table script and held to it by running again.
#
# $RulesFile: the file's name, in the script's own folder, and its format's
# number (Read-RulesFile). $RulesFileTables: the tables in it.
$RulesFile = @{ Name = 'noctuary-rules.json'; Format = 1 }
$RulesFileTables = @('Indicators', 'IndicatorTests', 'ProgramNames', 'DetectionRules', 'RuleSets')

# Clauses, here, in $ProgramFields (Where), $KnownNormalCases, $TechniqueTies
# and $NoiseRules, say what a record's values must be: every clause holds, and a clause holds where
# one of its tests does; @() holds for every record. A test: Field; Test, one
# of the words of Get-TableRowProblem, each also with not- before it; Values;
# and, only where $true, Exact (letter case counts), Dashes (every kind of
# dash, and the slash, read as one) and Escaped (\uXXXX in Values stands for
# that character). One clause of one test is written @(, @(@{ ... })).

# $Indicators: Indicator is its key: a converted rule's file name without its
# extension, with ' 2', ' 3' where one rule gives several, else its name. It is
# never shown; Title is. Behaviour: what the knowledge base says it is a sign
# of, '' where it states nothing. Criticality: a cell of $CriticalityLevels.
# LeftOut: how its tests answer for a field the record left out: 'fails', as
# its rule's own language has it (a test is not met, one with not- is), or
# 'unknown', never told. Rule: in $DetectionRules, '' for none.
$Indicators = @()

# $IndicatorTests: one way an indicator matches a record of one of Kinds; a
# second way is a second row.
$IndicatorTests = @()

# $ProgramNames: an indicator that is a program's name, matched wherever a
# field of $ProgramFields holds one of Programs.
$ProgramNames = @()

# $DetectionRules, $RuleSets: the rule an indicator was converted from, and the
# set it is of. A rule's link: Link, Folder, Rule and .yml, with / between.
$DetectionRules = @()
$RuleSets = @()
#endregion KNOWLEDGE: indicators

#region FUNCTIONS: Messages
# Every line the script prints or writes to run.log goes through these, the
# text first. The console and the run log differ: run.log is the record,
# the console the run's own lines (the frame is change 1-verdict's). While the
# display is shown it stands in for the console's lines, and none is written.

# The display on its own thread, or $null where none runs. Start-Display makes
# it: @{ Shell; Runspace; Stopping, set to end it; Changed, set to have it draw
# at once; Ended, its thread's handle; KeysTyped, the keys read and not yet
# taken by a question (Read-PanelLine); UpdateText and SetLastFrame,
# Update-DisplayText and Set-LastFrame, which are in no run that stops before the
# files of functions are read; Ending, once the last frame is shown, what line
# mode's ending is printed from should the display end by itself (Set-LastFrame) }.
$DisplayShown = $null

function Test-DisplayShown {
    # Whether the display has the console. One that ended by itself, by an
    # error, no longer has it. Written to run in any language mode, where there
    # is no display.
    return ($null -ne $script:DisplayShown -and -not $script:DisplayShown.Ended.IsCompleted)
}

function Stop-Display {
    # Ends the display and gives the console back to the run's lines: once the
    # user has left the last frame (Wait-LastFrame), or where the display cannot
    # go on. An error that ended it before goes to run.log and changes no
    # outcome. It is forgotten last, so that where an interruption cuts this
    # short, the ending that follows it ends the display.
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '',
        Justification = 'Ends the run''s own display; there is nothing to confirm.')]
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSAvoidUsingEmptyCatchBlock', '',
        Justification = 'A run log that cannot be written is told of as its ending is written.')]
    param([hashtable]$Run)
    $display = $script:DisplayShown
    $null = $display.Stopping.Set()
    # In slices: a stop of the script is acted on between two calls only.
    while (-not $display.Ended.AsyncWaitHandle.WaitOne(100)) { }
    try {
        $null = $display.Shell.EndInvoke($display.Ended)
    } catch {
        try { Add-RunLogField -Run $Run -Label 'Display' -Value ("ended by an error, line mode in its place:`n{0}" -f (Get-ErrorMessage $_.Exception.GetBaseException())) } catch { }
    }
    $display.Shell.Dispose()
    $display.Runspace.Dispose()
    $script:DisplayShown = $null
}

function Write-ConsoleLine {
    # One line on the console (the host), never on the pipeline.
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSAvoidUsingWriteHost', '',
        Justification = 'The console lines are the host''s by design, never the pipeline''s.')]
    param([string]$Text = '')
    if (Test-DisplayShown) { return }
    Write-Host $Text
}

function Write-ConsoleStatusLine {
    # One line on the console, the status it starts with in its colour
    # ($StatusColours): the verdict's, a check's row, a Warnings entry's.
    # Plain where NO_COLOR is set, and where the output is redirected, since
    # Write-Host's colour is the console's own and never text. Plain too where
    # the table gives no colour Write-Host takes: a run's end is printed here.
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSAvoidUsingWriteHost', '',
        Justification = 'The console lines are the host''s by design, never the pipeline''s.')]
    param([string]$Text)
    if (Test-DisplayShown) { return }
    if ($env:NO_COLOR -or $Text -cnotmatch $StatusLinePattern) {
        Write-ConsoleLine $Text
        return
    }
    $parts = $Matches
    Write-Host $parts['before'] -NoNewline
    try {
        Write-Host $parts['status'] -NoNewline -ForegroundColor $StatusColours[$parts['status']]
    } catch {
        Write-Host $parts['status'] -NoNewline
    }
    Write-Host $parts['after']
}

function Write-ConsoleField {
    # A "label : value" line on the console; a value's further lines
    # indented under it.
    param([string]$Label, [string]$Value, [int]$LabelWidth = $FieldLabelWidth)
    foreach ($line in (Format-FieldLine -Label $Label -Value $Value -LabelWidth $LabelWidth)) { Write-ConsoleLine $line }
}

function Write-EndingField {
    # A console field of something that went wrong as the run ends and is no
    # entry of the Warnings. Where the display is shown it is kept for the
    # last frame, or for line mode's ending in its place (Write-ConsoleEnd).
    param([hashtable]$Run, [string]$Label, [string]$Value)
    if (Test-DisplayShown) { $Run.EndingLines += @(Format-FieldLine -Label $Label -Value $Value) }
    else { Write-ConsoleField $Label $Value }
}

function Write-RunLogLine {
    # One line appended to run.log, UTF-8 without BOM, CRLF. Reads
    # $script:RunLogPath, which Open-RunLog sets; a failure is thrown.
    param([string]$Text = '')
    if ($null -eq $script:RunLogPath) { throw 'the run log is not open' }
    $utf8WithoutBom = New-Object System.Text.UTF8Encoding -ArgumentList $false
    [System.IO.File]::AppendAllText($script:RunLogPath, $Text + "`r`n", $utf8WithoutBom)
}

function Write-RunLogField {
    # A "label : value" line in run.log; a value's further lines indented
    # under it.
    param([string]$Label, [string]$Value)
    foreach ($line in (Format-FieldLine -Label $Label -Value $Value)) { Write-RunLogLine $line }
}

function Format-FieldLine {
    # The lines of "label : value": the label padded to -LabelWidth, each
    # further line of the value one column right of where it starts.
    param([string]$Label, [string]$Value, [int]$LabelWidth = $FieldLabelWidth)
    $valueLines = @($Value -split "`n")
    $lines = @($Label.PadRight($LabelWidth) + ' : ' + $valueLines[0])
    foreach ($valueLine in ($valueLines | Select-Object -Skip 1)) {
        $lines += (' ' * ($LabelWidth + 4)) + $valueLine
    }
    return $lines
}

function Get-ErrorMessage {
    # An error's own message on one line: without the wrapper PowerShell puts
    # round a .NET call's ('Exception calling "X" with "1" argument(s): ...'),
    # and without the line breaks (CR LF) Windows and .NET put in theirs. A
    # line feed alone is this script's own layout of a cause, and stays.
    # -Exception is untyped, and its type looked at only where it wraps
    # another, so that the exit path can call this in any language mode. Pure.
    # -AsWritten: every line break left in.
    param($Exception, [switch]$AsWritten)
    while ($null -ne $Exception.InnerException -and $Exception -is [System.Management.Automation.ExtendedTypeSystemException]) {
        $Exception = $Exception.InnerException
    }
    if ($AsWritten) { return $Exception.Message.Trim() }
    return ($Exception.Message -replace '\s*\r\s*', ' ').Trim()
}

function Get-EvidenceErrorMessage {
    # Get-ErrorMessage for an error that can quote the collection's own text:
    # one line whatever that text holds, each control character bar a tab
    # written as its control picture (U+2400 plus its code), as in the
    # timeline's cells (ADR 0011). A line break of Windows' own is written so
    # too, since the two cannot be told apart. Pure.
    param($Exception)
    return (ConvertTo-OneLineText -Text (Get-ErrorMessage $Exception -AsWritten))
}

function ConvertTo-OneLineText {
    # Text from evidence on one line: each control character bar a tab
    # written as its control picture (U+2400 plus its code). Pure.
    param([string]$Text)
    $characters = foreach ($character in $Text.ToCharArray()) {
        if ([int]$character -lt 0x20 -and [int]$character -ne 9) { [char](0x2400 + [int]$character) } else { $character }
    }
    return (-join $characters)
}

function ConvertTo-UnbrokenText {
    # A text of this script's own without the line breaks it is laid out
    # with, for a place that wraps it itself. Pure.
    param([string]$Text)
    return ($Text -replace ' *\n *', ' ')
}

function Add-RunLogField {
    # A run-log field that may come before run.log is open: written at once
    # where it is, else kept in $Run.FieldsBeforeRunLog, which
    # Write-RunRecord writes.
    param([hashtable]$Run, [string]$Label, [string]$Value)
    if ($null -ne $script:RunLogPath) {
        Write-RunLogField $Label $Value
    } else {
        $Run.FieldsBeforeRunLog += @{ Label = $Label; Value = $Value }
    }
}

function Write-ConsoleSection {
    # A section's opening on the console: a blank line, a rule, the title.
    param([string]$Title)
    Write-ConsoleLine
    Write-ConsoleLine ('-' * 79)
    Write-ConsoleLine $Title
}

function Format-UtcTime {
    # A UTC time as the run log writes it: yyyy-MM-ddTHH:mm:ssZ.
    param([DateTime]$Utc)
    if ($Utc.Kind -ne [DateTimeKind]::Utc) { throw 'the run log''s times must be UTC' }
    return $Utc.ToString("yyyy-MM-dd'T'HH:mm:ss'Z'", [Globalization.CultureInfo]::InvariantCulture)
}

function Format-Count {
    # A count as the run log writes it: digits grouped by commas.
    param([long]$Count)
    return $Count.ToString('#,0', [Globalization.CultureInfo]::InvariantCulture)
}

function Format-RowCount {
    # A number of rows with its noun: '1 row', '2,275 rows'. Pure.
    param([long]$Count)
    if ($Count -eq 1) { return '1 row' }
    return (Format-Count $Count) + ' rows'
}

function Format-DateWindow {
    # The date window as the run log states it: to the tick, in UTC (ADR
    # 0004), then the bounds as given, a line each, since the two pass the
    # console's width; 'none' where no window is given.
    param([hashtable]$DateWindow)
    if ($null -eq $DateWindow) { return 'none' }
    if ($null -eq $DateWindow.Start) { $from = 'no start' } else { $from = Format-DateWindowTime $DateWindow.Start }
    if ($null -eq $DateWindow.End) { $to = 'no end' } else { $to = Format-DateWindowTime $DateWindow.End }
    $given = @()
    if ($null -ne $DateWindow.StartText) { $given += ('-StartUtc ''{0}''' -f $DateWindow.StartText) }
    if ($null -ne $DateWindow.EndText) { $given += ('-EndUtc ''{0}''' -f $DateWindow.EndText) }
    return ('{0} to {1}' -f $from, $to) + "`n" + ('as given: {0}' -f ($given -join (",`n" + ' ' * 'as given: '.Length)))
}

function Format-DateWindowTime {
    # A bound to the tick: yyyy-MM-ddTHH:mm:ss.fffffffZ.
    param([DateTime]$Utc)
    if ($Utc.Kind -ne [DateTimeKind]::Utc) { throw 'a date window''s bound must be UTC' }
    return $Utc.ToString("yyyy-MM-dd'T'HH:mm:ss.fffffff'Z'", [Globalization.CultureInfo]::InvariantCulture)
}
#endregion FUNCTIONS: Messages

#region FUNCTIONS: Run
# The run's state is one hashtable, $Run, made in MAIN by New-RunState. The
# steps keep what they find in it; Invoke-RunStep records the step in hand
# there, so that a run that stops says where.

function New-RunState {
    # The run's state before its first step. Made of literals alone, so it
    # can be made in any language mode.
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '',
        Justification = 'Makes a hashtable in memory; changes nothing outside it.')]
    param([string]$ScriptPath)
    return @{
        ScriptPath    = $ScriptPath # this script's own file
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
        CompiledHelpers = @()       # one record a namespace of compiled helpers (Initialize-CompiledHelper)
        IndexLimit    = $null       # -IndexLimit's value, or its default (ConvertTo-IndexLimit)
        UnwrappedFiles = @{}       # each .gz around a zip, by its path: where it is unwrapped to, or why not; Invoke-Unwrapping's
        Intake        = $null       # the input's form and listing (Read-InputListing)
        NotReadPath   = $null       # not-read.csv's path, once written; later steps add rows to it
        # Change 1-intake-verify
        IntakeCheck   = $null       # the input against its reference hash (Get-IntakeCheck), once checked or skipped
        LaterStepsNotRunCause = $null # why no later step runs in a run that did not stop (a mismatch), else $null
        # Change 1-staging
        FilesToRead   = @()         # the files the run reads, one record each (New-FileToRead)
        CollectorRecords = @{ Uploads = $null; Log = $null; Manifest = $null } # the listing rows of the collector's own records: Velociraptor's
                                    # uploads.json and log.json, latro's collection.csv; for KAPE's output, Kape: Read-KapeRecord's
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
        SrumUseTables = @()         # SRUM's application resource use and network use as read, @{ File; Table; OutputFile; Read }; @() once in Records
        UseRowCounts  = $null       # their rows that are no record of their own, by why, @{ Further; NoProgram; NoTime; NetworkAlone }
        UsePeriods    = $null       # the bounds of each period of use, by its record's Id (Read-SrumUse)
        NoKindTimes   = @{ First = [long]-1; Last = [long]-1 } # their earliest and latest TimeCreated in ticks, -1 with none: the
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
        SpanOccurrences = $null     # those of the actions that bound a span or change a task (Get-SpanAction): action to its List[object]
        JoinRuleCounts = $null      # each join rule's name to the ties it made, Dictionary[string, int]
        PairsLeftApart = @()        # each record left untied, @{ Record; Rule; Why }
        UsesOfRun     = $null       # a run's record's Id to the uses in a period its row cites, Dictionary[int, List[object]] (Invoke-UseJoin)
        ProcessExits  = $null       # each process start with its own exit, @{ Start; Exit } (Get-ProcessExitPair), once made

        # Stage 2: 2-joins/rows
        Rows          = @()         # the timeline's rows (New-Row); a List[object] once made
        RowsOutside   = @()         # the rows the date window took out, a List[object], until the records are accounted for (Invoke-RowDateWindow)
        RecordCounts  = $null       # each record counted once, @{ HandedOn; InRows; NotInRows; Dropped } (Get-RecordCount)

        # Stage 2: 2-taken-in
        TakenIn       = [ordered]@{}   # each rule of $TakenInRules, by name, to how many rows it took into another act's (Invoke-TakenInRow)

        # The programs that no other row names
        ProgramEntries = @()        # what Amcache, the ShimCache, MUICache and RecentFileCache name (New-ProgramEntry); a List[object] once made
        ProgramLines  = @()         # the programs no row names, @{ Entries; Matches; Note; DroppedBy } (Invoke-UnnamedProgram); a List[object] once made

        # Stage 2: 2-cross-references

        # Stage 2: 2-host

        # Stage 2: 2-logon-sessions/sessions
        SrumAccounts  = 0           # how many rows have the account a program ran as from SRUM (Invoke-SrumAccount)
        FileValues    = [ordered]@{}   # each source of values of a program's file ($FileValueSources) to how many rows took some (Invoke-FileValue)
        NotSettled    = [ordered]@{}   # what the steps after the joins looked for, to how many times its order or distance could not be told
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
        CaseIndicatorAttempts = $null # and to the attempts those rows stand for, a row of one being one: as CaseIndicatorRows
        ClearedSigns  = @()         # the signs known ordinary forms took off rows, @{ Indicator; Form; Grade; RestsOn; Rows }: a
                                    # List[object] once made
        EngineSignRows = 0          # the rows of a PowerShell engine's start with a sign of its HostApplication
                                    # (Get-RowCommandLineSign)
        UntestedSets  = @()         # the sets of indicators not tested for one field, @{ Name; RecordKind; Field; Why; Indicators;
                                    # Rows }: Name 'U1' on, Why 'left out', 'written empty', 'Windows folder not known' or
                                    # 'value of the test not readable'; a List[object] once made
        UntestedFields = @()        # @{ RecordKind; Field; Why; Rows; Of; Indicators }: the rows with the caveat, of those with a
                                    # record of the kind, and how many indicators; a List[object] once made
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
        Stop      = $null   # the CancellationTokenSource a Ctrl+C cancels, once 'compiling the helpers' has made it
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

function Assert-FullLanguageMode {
    # Throws unless PowerShell runs in FullLanguage mode, which the script's
    # .NET calls (and the compiled helpers to come) need (ADR 0007). Written
    # to run in any language mode: it reads one property and throws.
    $languageMode = $ExecutionContext.SessionState.LanguageMode
    if ("$languageMode" -ne 'FullLanguage') {
        throw ("PowerShell runs in {0} mode;`nnoctuary runs only in FullLanguage mode" -f $languageMode)
    }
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
#endregion FUNCTIONS: Run

#region FUNCTIONS: Files
# noctuary's other files, each read once, checked against the file list, and
# parsed from the bytes that were hashed, never started by its path (ADR 0007).

function Get-FileSha256 {
    param([string]$Path)
    return (Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash.ToLowerInvariant()
}

function ConvertTo-ExtendedLengthPath {
    # An absolute path as \\?\<path> (or \\?\UNC\<server>\...), so that no
    # name is normalised (a trailing dot or space, a reserved name) and no
    # length limit applies (dfir "Scripting style").
    param([string]$Path)
    if ($Path.StartsWith('\\?\')) { return $Path }
    if ($Path.StartsWith('\\')) { return '\\?\UNC\' + $Path.Substring(2) }
    return '\\?\' + $Path
}

function Read-FileList {
    # The file list, checked: @{ Sha256 = the list's own; Sha256Of = each
    # file's name to its SHA-256, in the list's order }. Its form is what
    # sha256sum writes, a file a line, a slash in a name. Throws unless it
    # names -ScriptSha256 for this script, the knowledge file, the rules file,
    # a file of functions and one of C# source; the others are checked as each is read.
    param([string]$Folder, [string]$ScriptSha256)
    try {
        $list = Read-FileContent -Path (Join-Path $Folder $FileListName)
        $sha256Of = [ordered]@{}
        $lineNumber = 0
        foreach ($line in (($list.Text -replace '\n\z', '') -split '\n')) {
            $lineNumber++
            if ($line -cnotmatch '\A(?<sha256>[0-9a-f]{64})  (?<name>(functions/)?[A-Za-z0-9-]+\.(ps1|json)|src/[A-Za-z0-9]+\.cs)\z' -or $sha256Of.Contains($Matches['name'])) {
                throw ('line {0} could not be read' -f $lineNumber)
            }
            $sha256Of[$Matches['name']] = $Matches['sha256']
        }
        foreach ($name in 'noctuary.ps1', $KnowledgeFileName, $RulesFile['Name']) {
            if (-not $sha256Of.Contains($name)) { throw ('it does not name {0}' -f $name) }
        }
        if (@($sha256Of.Keys -like 'functions/*').Count -eq 0) { throw 'it names no file of functions' }
        if (@($sha256Of.Keys -like 'src/*').Count -eq 0) { throw 'it names no file of C# source' }
        if ($sha256Of['noctuary.ps1'] -cne $ScriptSha256) {
            throw ("the SHA-256 it gives noctuary.ps1 is`n{0}`nthis script's is`n{1}" -f $sha256Of['noctuary.ps1'], $ScriptSha256)
        }
        return @{ Sha256 = $list.Sha256; Sha256Of = $sha256Of }
    } catch {
        throw ("the file list cannot be used:`n{0}`nfile: {1}`nfolder: {2}`n{3}`na clone's list is made by build\Write-FileList.ps1" -f
            (Get-ErrorMessage $_.Exception), $FileListName, $Folder, $FilesBelongTogether)
    }
}

function Read-FileContent {
    # A file's text and the SHA-256 of the very bytes it was made from, read
    # once: @{ Text; Sha256 }. Throws why it cannot be read, and, with
    # -Sha256, where its own is another.
    param([string]$Path, [string]$Sha256)
    try {
        $bytes = [System.IO.File]::ReadAllBytes($Path)
    } catch [System.IO.FileNotFoundException], [System.IO.DirectoryNotFoundException] {
        throw 'it is not there'
    } catch {
        throw ("it could not be read:`n{0}" -f (Get-ErrorMessage $_.Exception))
    }
    $algorithm = [System.Security.Cryptography.SHA256]::Create()
    try { $found = [BitConverter]::ToString($algorithm.ComputeHash($bytes)).Replace('-', '').ToLowerInvariant() } finally { $algorithm.Dispose() }
    if ($PSBoundParameters.ContainsKey('Sha256') -and $found -cne $Sha256) { throw ("its SHA-256 is`n{0}`nthe file list's is`n{1}" -f $found, $Sha256) }
    # $false, $true: no BOM expected; bytes that are no UTF-8 throw.
    $utf8 = New-Object System.Text.UTF8Encoding -ArgumentList $false, $true
    try { return @{ Text = $utf8.GetString($bytes); Sha256 = $found } } catch { throw 'it is not UTF-8' }
}

function Read-ScriptFile {
    # The statements of a .ps1 file the file list names, for MAIN to run in its
    # own scope: made from the text whose SHA-256 was checked, never by a
    # second read of the file. -What: the file in a few words. Throws where it
    # cannot be used, naming the file, its folder and what was found.
    param([string]$Folder, [string]$Name, [string]$What)
    $path = Join-Path $Folder $Name
    try {
        $text = (Read-FileContent -Path $path -Sha256 $FileList.Sha256Of[$Name]).Text
        $tokens = $null
        $problems = $null
        # Given its path, so that an error in it names the file and its line.
        $tree = [System.Management.Automation.Language.Parser]::ParseInput($text, $path, [ref]$tokens, [ref]$problems)
        if ($problems.Count -gt 0) { throw ("line {0} could not be read" -f $problems[0].Extent.StartLineNumber) }
        return $tree.GetScriptBlock()
    } catch {
        throw ("{0} cannot be used:`n{1}`nfile: {2}`nfolder: {3}`n{4}" -f $What, (Get-ErrorMessage $_.Exception), $Name, $Folder, $FilesBelongTogether)
    }
}

function Read-FunctionFile {
    # The statements of each file of functions the file list names, in its
    # order: a file added to the folder is read once the list is made again.
    param([string]$Folder)
    foreach ($name in $FileList.Sha256Of.Keys) {
        if ($name -like 'functions/*') { Read-ScriptFile -Folder $Folder -Name $name -What 'a file of functions' }
    }
}

function Read-SourceFile {
    # The rows of $CompiledHelpers for the files of C# source the file list
    # names, in its order, all in one namespace (Get-CompiledHelperNamespace).
    param([string]$Folder)
    $helpers = @(foreach ($name in $FileList.Sha256Of.Keys) {
        if ($name -notlike 'src/*') { continue }
        try {
            @{ Name = $name.Substring(4, $name.Length - 7); Namespace = $null; Source = (Read-FileContent -Path (Join-Path $Folder $name) -Sha256 $FileList.Sha256Of[$name]).Text }
        } catch {
            throw ("a file of C# source cannot be used:`n{0}`nfile: {1}`nfolder: {2}`n{3}" -f (Get-ErrorMessage $_.Exception), $name, $Folder, $FilesBelongTogether)
        }
    })
    $namespace = Get-CompiledHelperNamespace -Sources @($helpers | ForEach-Object { $_['Source'] })
    foreach ($helper in $helpers) { $helper['Namespace'] = $namespace }
    return $helpers
}
#endregion FUNCTIONS: Files

#region FUNCTIONS: CompiledHelpers
# The C# helpers (ADR 0007): C# 5 source, in-box assemblies only, each added
# only where a measurement showed PowerShell falls short. At the run's start
# every helper not already loaded in this PowerShell process from the same
# source is compiled, all in one Add-Type call, timed; a failure stops the
# run, and there is no PowerShell fallback.
#
# $CompiledHelpers: one row a source. ConsoleWindow's stands here, since a run
# needs it to end; the others are the files src\<Name>.cs (Read-SourceFile).
#   Name      - the class PowerShell asks for by it (Get-CompiledHelperType).
#   Namespace - of a file of src\: the one they share, which holds the SHA-256
#               of them all, so that they can use each other's classes and a type
#               already loaded is reused only for the same source; they are
#               compiled together or not at all. $null: one of its own, by
#               its Source alone.
#   Source    - C# 5: one namespace block named HELPER_NAMESPACE, which the
#               compile replaces with the hashed name, its using directives
#               inside the block, so that every source joins into one call.
$CompiledHelperNamespaceToken = 'HELPER_NAMESPACE'
$CompiledHelpers = @(
    @{
        # Change 1-prompts: this process's own console window. Nothing in
        # PowerShell 5.1 or the .NET Framework reads or sets QuickEdit,
        # counts a console's processes or tells whether its window shows.
        # And a Ctrl+C while a .NET call runs, which no PowerShell handler
        # sees before the call returns.
        Name      = 'ConsoleWindow'
        Namespace = $null
        Source    = @'
namespace HELPER_NAMESPACE {
    using System;
    using System.Collections.Generic;
    using System.ComponentModel;
    using System.Runtime.InteropServices;
    using System.Threading;

    public static class ConsoleWindow {
        private const int StandardInput = -10;   // STD_INPUT_HANDLE
        private const int StandardOutput = -11;  // STD_OUTPUT_HANDLE
        private const ushort KeyEvent = 1;       // KEY_EVENT
        private const ushort AltKey = 0x12;      // VK_MENU

        // What a Ctrl+C or Ctrl+Break cancels; null while none is watched for.
        private static volatile CancellationTokenSource stop;

        [DllImport("kernel32.dll", SetLastError = true)]
        private static extern IntPtr GetStdHandle(int which);

        [DllImport("kernel32.dll", SetLastError = true)]
        [return: MarshalAs(UnmanagedType.Bool)]
        private static extern bool GetConsoleMode(IntPtr console, out uint mode);

        [DllImport("kernel32.dll", SetLastError = true)]
        [return: MarshalAs(UnmanagedType.Bool)]
        private static extern bool SetConsoleMode(IntPtr console, uint mode);

        [DllImport("kernel32.dll", SetLastError = true)]
        private static extern uint GetConsoleProcessList([Out] uint[] processIds, uint length);

        [DllImport("kernel32.dll")]
        private static extern IntPtr GetConsoleWindow();

        [DllImport("user32.dll")]
        [return: MarshalAs(UnmanagedType.Bool)]
        private static extern bool IsWindowVisible(IntPtr window);

        // The console's input mode. Throws where standard input is no console.
        public static int GetInputMode() {
            uint mode;
            if (!GetConsoleMode(GetStdHandle(StandardInput), out mode)) { throw new Win32Exception(Marshal.GetLastWin32Error()); }
            return (int)mode;
        }

        public static void SetInputMode(int mode) {
            if (!SetConsoleMode(GetStdHandle(StandardInput), (uint)mode)) { throw new Win32Exception(Marshal.GetLastWin32Error()); }
        }

        // The console's output mode. Throws where standard output is no console.
        public static int GetOutputMode() {
            uint mode;
            if (!GetConsoleMode(GetStdHandle(StandardOutput), out mode)) { throw new Win32Exception(Marshal.GetLastWin32Error()); }
            return (int)mode;
        }

        // How many processes are attached to the console, this one included
        // (the whole count, even where the list is too short to hold it).
        public static int CountProcesses() {
            uint[] processIds = new uint[16];
            uint count = GetConsoleProcessList(processIds, (uint)processIds.Length);
            if (count == 0) { throw new Win32Exception(Marshal.GetLastWin32Error()); }
            return (int)count;
        }

        [DllImport("kernel32.dll", CharSet = CharSet.Unicode, SetLastError = true)]
        [return: MarshalAs(UnmanagedType.Bool)]
        private static extern bool WriteConsoleW(IntPtr console, string text, uint length, out uint written, IntPtr reserved);

        // Writes to the console in Unicode, whatever its code page, which
        // Console.Out keeps to: a name outside it would come out as '?'.
        public static void WriteText(string text) {
            while (text.Length > 0) {
                uint written;
                if (!WriteConsoleW(GetStdHandle(StandardOutput), text, (uint)text.Length, out written, IntPtr.Zero)) { throw new Win32Exception(Marshal.GetLastWin32Error()); }
                text = text.Substring((int)written);
            }
        }

        // INPUT_RECORD, with the fields of a KEY_EVENT_RECORD.
        [StructLayout(LayoutKind.Explicit, CharSet = CharSet.Unicode)]
        private struct InputRecord {
            [FieldOffset(0)] public ushort EventType;
            [FieldOffset(4)] public int KeyDown;
            [FieldOffset(8)] public ushort RepeatCount;
            [FieldOffset(10)] public ushort VirtualKeyCode;
            [FieldOffset(14)] public char Character;
            [FieldOffset(16)] public uint ControlKeyState;
        }

        [DllImport("kernel32.dll", CharSet = CharSet.Unicode, SetLastError = true)]
        [return: MarshalAs(UnmanagedType.Bool)]
        private static extern bool ReadConsoleInputW(IntPtr console, [Out] InputRecord[] records, uint length, out uint read);

        [DllImport("kernel32.dll", SetLastError = true)]
        [return: MarshalAs(UnmanagedType.Bool)]
        private static extern bool FlushConsoleInputBuffer(IntPtr console);

        [DllImport("kernel32.dll", SetLastError = true)]
        private static extern uint WaitForSingleObject(IntPtr handle, uint milliseconds);

        // The keys typed since the last call, waited for no longer than given;
        // none is written to the console. A character put in by its Alt code
        // comes with the release of the Alt key.
        public static ConsoleKeyInfo[] ReadKeys(int milliseconds) {
            List<ConsoleKeyInfo> keys = new List<ConsoleKeyInfo>();
            IntPtr console = GetStdHandle(StandardInput);
            if (WaitForSingleObject(console, (uint)milliseconds) != 0) { return keys.ToArray(); }
            InputRecord[] records = new InputRecord[256];
            uint read;
            if (!ReadConsoleInputW(console, records, (uint)records.Length, out read)) { throw new Win32Exception(Marshal.GetLastWin32Error()); }
            for (int i = 0; i < read; i++) {
                InputRecord record = records[i];
                if (record.EventType != KeyEvent) { continue; }
                if (record.KeyDown == 0 && !(record.VirtualKeyCode == AltKey && record.Character != 0)) { continue; }
                for (int j = 0; j < Math.Max(1, (int)record.RepeatCount); j++) {
                    keys.Add(new ConsoleKeyInfo(record.Character, (ConsoleKey)record.VirtualKeyCode, false, false, false));
                }
            }
            return keys.ToArray();
        }

        // Drops what was typed and not yet read.
        public static void DropKeys() {
            if (!FlushConsoleInputBuffer(GetStdHandle(StandardInput))) { throw new Win32Exception(Marshal.GetLastWin32Error()); }
        }

        public static bool IsVisible() { return IsWindowVisible(GetConsoleWindow()); }

        // From here a Ctrl+C or Ctrl+Break cancels the source, then goes on to
        // PowerShell's own handler, which stops the script as without this.
        public static void CancelOnControlC(CancellationTokenSource source) {
            bool watched = stop != null;
            stop = source;
            if (!watched) { Console.CancelKeyPress += CancelStop; }
        }

        public static void LeaveControlC() {
            Console.CancelKeyPress -= CancelStop;
            stop = null;
        }

        private static void CancelStop(object sender, ConsoleCancelEventArgs e) {
            CancellationTokenSource source = stop;
            if (source != null) { source.Cancel(); }
        }
    }
}
'@
    }
)

function Get-CompiledHelperNamespace {
    # The namespace of sources compiled together: Noctuary.Helpers.S<the
    # SHA-256 of them, one after another as the files hold them, lower-case
    # hex>. Pure.
    param([string[]]$Sources)
    $sha256 = [System.Security.Cryptography.SHA256]::Create()
    try {
        $digest = $sha256.ComputeHash([System.Text.Encoding]::UTF8.GetBytes(-join $Sources))
    } finally {
        $sha256.Dispose()
    }
    return 'Noctuary.Helpers.S' + (-join ($digest | ForEach-Object { $_.ToString('x2') }))
}

$CompiledHelperTypes = @{} # a class's name to its loaded type (Initialize-CompiledHelper)

function Initialize-CompiledHelper {
    # Compiles, in one Add-Type call, every helper given that is not loaded in
    # this process, each with all it shares a namespace with; puts the classes
    # their names give in $CompiledHelperTypes (a source may hold none of its
    # name, only what the others use); and returns one record a namespace:
    # Names, its helpers'; Namespace; Loaded (already loaded by an earlier run)
    # and Seconds (the one call's time, $null where it was loaded). A compile
    # that fails throws, naming the compiler's first error.
    param([object[]]$Helpers)
    $records = @()
    $sourcesToCompile = @()
    foreach ($helper in $Helpers) {
        $namespace = $helper['Namespace']
        if ($null -ne $namespace) {
            $together = @($CompiledHelpers | Where-Object { $_['Namespace'] -ceq $namespace })
        } else {
            $namespace = Get-CompiledHelperNamespace -Sources $helper['Source']
            $together = @($helper)
        }
        if (@($records | Where-Object { $_.Namespace -ceq $namespace }).Count -gt 0) { continue }
        $names = @($together | ForEach-Object { $_['Name'] })
        $loaded = @($names | Where-Object { $null -ne (($namespace + '.' + $_) -as [type]) }).Count -gt 0
        if (-not $loaded) { $sourcesToCompile += @($together | ForEach-Object { $_['Source'].Replace($CompiledHelperNamespaceToken, $namespace) }) }
        $records += @{ Names = $names; Namespace = $namespace; Loaded = $loaded; Seconds = $null }
    }
    if ($sourcesToCompile.Count -gt 0) {
        $stopwatch = [System.Diagnostics.Stopwatch]::StartNew()
        try {
            Add-Type -TypeDefinition ($sourcesToCompile -join "`n") -Language CSharp -ErrorAction Stop
        } catch {
            throw ("the compiled helpers could not be compiled:`n{0}" -f (Get-ErrorMessage $_.Exception))
        }
        $stopwatch.Stop()
    }
    foreach ($record in $records) {
        if (-not $record.Loaded) { $record.Seconds = $stopwatch.Elapsed.TotalSeconds }
        $found = 0
        foreach ($name in $record.Names) {
            $type = ($record.Namespace + '.' + $name) -as [type]
            if ($null -ne $type) { $CompiledHelperTypes[$name] = $type; $found++ }
        }
        if ($found -eq 0) { throw ("the compiled helpers were compiled, but these are not loaded:`n{0}" -f $record.Namespace) }
    }
    return ,$records
}

function Write-CompiledHelperRecord {
    # One run-log line a namespace: its helper, or how many files of src\,
    # compiled with the one call's time or already loaded in this process by
    # an earlier run; and its name, which holds the source's SHA-256.
    param([object[]]$Records)
    foreach ($record in $Records) {
        if ($record.Loaded) {
            $how = 'already loaded in this process, same source'
        } else {
            $how = 'compiled in one call, {0} s' -f
                $record.Seconds.ToString('0.000', [Globalization.CultureInfo]::InvariantCulture)
        }
        $what = $record.Names[0]
        if ($record.Names.Count -gt 1) { $what = '{0} files of src\' -f $record.Names.Count }
        Write-RunLogField 'Helper' ("{0}: {1}`n{2}" -f $what, $how, $record.Namespace)
    }
}

function Get-CompiledHelperType {
    # The loaded type of the helper of that name in $CompiledHelpers; throws
    # where it has not been compiled (Initialize-CompiledHelper).
    param([string]$Name)
    if (-not $CompiledHelperTypes.ContainsKey($Name)) { throw ('the compiled helper {0} is not loaded' -f $Name) }
    return $CompiledHelperTypes[$Name]
}
#endregion FUNCTIONS: CompiledHelpers

#region FUNCTIONS: ConsoleWindow
# The run's own console window: QuickEdit kept off while the run works, and
# the closing prompt ("The display", Q12).

function Test-ShellStartedWith {
    # Whether a powershell.exe was started with a switch of its own
    # (-SwitchName), whole or cut short to -ShortestForm at the least. The
    # shell's own arguments end at the first -File or -Command, short forms
    # included, or at a command given bare; what follows is the script's, or
    # its caller's. They go on after -EncodedCommand and its value, and a
    # slash stands for the dash (seen on 5.1). An argument with neither is
    # the value of the switch before it, as $ShellStartArguments lists it,
    # whole or cut short; one after a form that is neither is a value unless it
    # names the script.
    # Pure, with no .NET call, so that the exit path can call it in any
    # language mode.
    param([string[]]$ProcessArguments, [string]$ScriptPath, [string]$SwitchName, [string]$ShortestForm)
    $scriptFileName = @($ScriptPath -split '[\\/]')[-1]
    $valuesToCome = 0   # of the switch before; $null where it is not listed
    foreach ($argument in ($ProcessArguments | Select-Object -Skip 1)) {
        if ($valuesToCome -gt 0) { $valuesToCome--; continue }
        $argument = $argument -replace '^/', '-'
        if ($argument -notlike '-*') {
            if ($null -ne $valuesToCome -or $argument.IndexOf($scriptFileName, [StringComparison]::OrdinalIgnoreCase) -ge 0) { return $false }
            $valuesToCome = 0
            continue
        }
        if ($argument -eq '-ec' -or ($argument.Length -ge 2 -and '-EncodedCommand'.StartsWith($argument, [StringComparison]::OrdinalIgnoreCase))) {
            $valuesToCome = 1
            continue
        }
        foreach ($name in @('-File', '-Command')) {
            if ($argument.Length -ge 2 -and $name.StartsWith($argument, [StringComparison]::OrdinalIgnoreCase)) { return $false }
        }
        if ($argument.Length -ge $ShortestForm.Length -and $SwitchName.StartsWith($argument, [StringComparison]::OrdinalIgnoreCase)) { return $true }
        $valuesToCome = $ShellStartArguments[$argument]
        if ($null -eq $valuesToCome) {
            $counts = @($ShellStartArguments.Keys | Where-Object { $_.StartsWith($argument, [StringComparison]::OrdinalIgnoreCase) } |
                ForEach-Object { $ShellStartArguments[$_] } | Select-Object -Unique)
            if ($counts.Count -eq 1) { $valuesToCome = $counts[0] }
        }
    }
    return $false
}

function Initialize-ConsoleWindowHelper {
    # Compiles the ConsoleWindow helper by itself, where it is not loaded, and
    # returns its record (Initialize-CompiledHelper).
    return ,(Initialize-CompiledHelper -Helpers @($CompiledHelpers | Where-Object { $_['Name'] -eq 'ConsoleWindow' }))
}

function Test-RunOwnsConsole {
    # Whether the run reads and writes powershell.exe's own console: neither
    # redirected, and not another host's (the ISE, a runspace).
    return ($Host.Name -eq 'ConsoleHost' -and -not [Console]::IsInputRedirected -and -not [Console]::IsOutputRedirected)
}

function Get-QuickEditClearedMode {
    # A console input mode with QuickEdit cleared and nothing else changed;
    # $null where there is nothing to clear: QuickEdit is off, or the mode
    # does not tell. Pure.
    param([int]$Mode)
    if (($Mode -band $ConsoleModeExtendedFlags) -eq 0 -or ($Mode -band $ConsoleModeQuickEdit) -eq 0) { return $null }
    return ($Mode -band (-bnot $ConsoleModeQuickEdit))
}

function Disable-QuickEdit {
    # Clears QuickEdit in the run's own console, so that a click there opens
    # no selection, which would block the run's next line until it is closed.
    # Only that console's input mode is set. The mode found is kept in
    # $Run.ConsoleModeFound before it is changed, for Restore-QuickEdit. A
    # mode that cannot be read or set is recorded and never stops the run.
    param([hashtable]$Run)
    if (-not (Test-RunOwnsConsole)) {
        $outcome = 'left alone: no console of the run''s own'
    } else {
        try {
            $console = Get-CompiledHelperType -Name 'ConsoleWindow'
            $modeFound = $console::GetInputMode()
            $modeCleared = Get-QuickEditClearedMode -Mode $modeFound
            if ($null -eq $modeCleared) {
                $outcome = 'left alone: off, or its state not told (input mode 0x{0:X4})' -f $modeFound
            } else {
                $Run.ConsoleModeFound = $modeFound
                $console::SetInputMode($modeCleared)
                $outcome = 'cleared in this console (input mode 0x{0:X4} to 0x{1:X4})' -f $modeFound, $modeCleared
            }
        } catch {
            $outcome = "could not be cleared, so a click in the window can pause the run:`n{0}" -f (Get-ErrorMessage $_.Exception)
        }
    }
    Add-RunLogField -Run $Run -Label 'QuickEdit' -Value $outcome
}

function Restore-QuickEdit {
    # Gives the console back the input mode Disable-QuickEdit found: before a
    # question, and as the run ends (Complete-Run, which every ending goes
    # through). Never throws. The mode is forgotten last, so that where an
    # interruption cuts this short, the ending that follows it restores it.
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSAvoidUsingEmptyCatchBlock', '',
        Justification = 'A run log that cannot be written is told of as its ending is written.')]
    param([hashtable]$Run)
    if ($null -eq $Run.ConsoleModeFound) { return }
    try {
        (Get-CompiledHelperType -Name 'ConsoleWindow')::SetInputMode($Run.ConsoleModeFound)
        $outcome = 'restored (input mode 0x{0:X4})' -f $Run.ConsoleModeFound
    } catch {
        $outcome = "could not be restored in this console:`n{0}" -f (Get-ErrorMessage $_.Exception)
        Write-EndingField -Run $Run -Label 'QuickEdit' -Value $outcome
    }
    # A run log that cannot be written is told of as its ending is written.
    try { Add-RunLogField -Run $Run -Label 'QuickEdit' -Value $outcome } catch { }
    $Run.ConsoleModeFound = $null
}

function Enable-ControlCCancelling {
    # Makes $Run.Progress.Stop, which a Ctrl+C cancels from here on. PowerShell
    # acts on one only between two calls; a .NET call that is given the
    # source's token ends by itself, with an OperationCanceledException.
    param([hashtable]$Run)
    $Run.Progress.Stop = [System.Threading.CancellationTokenSource]::new()
    (Get-CompiledHelperType -Name 'ConsoleWindow')::CancelOnControlC($Run.Progress.Stop)
}

function Disable-ControlCCancelling {
    # Takes Enable-ControlCCancelling's handler off this process, whose shell
    # can outlive the run. The source is kept: it tells whether it was cancelled.
    param([hashtable]$Run)
    if ($null -eq $Run.Progress.Stop) { return }
    (Get-CompiledHelperType -Name 'ConsoleWindow')::LeaveControlC()
}

function Test-ShellEndsWithScript {
    # Whether a powershell.exe started with these arguments runs the script
    # and then ends: they name its file, and no -NoExit keeps the shell open.
    # A script typed at a prompt is not named there.
    # Explorer's "Run with PowerShell" puts a space either side of the path,
    # so an argument need only hold the file's name. Pure.
    param([string[]]$ProcessArguments, [string]$ScriptPath)
    $scriptFileName = [System.IO.Path]::GetFileName($ScriptPath)
    $argumentsNamingIt = @($ProcessArguments | Select-Object -Skip 1 |
        Where-Object { $_.IndexOf($scriptFileName, [StringComparison]::OrdinalIgnoreCase) -ge 0 })
    return ($argumentsNamingIt.Count -gt 0 -and
        -not (Test-ShellStartedWith -ProcessArguments $ProcessArguments -ScriptPath $ScriptPath -SwitchName '-NoExit' -ShortestForm '-noe'))
}

function Test-WindowClosesWithRun {
    # Whether a window someone can see closes as the run ends, as one opened
    # from Explorer does: the shell ends with the script and is its console's
    # only process, and was not started -NonInteractive, with nobody to close
    # it. Never judged by the parent process, which is explorer.exe for a
    # prompt that stays open too.
    param([string]$ScriptPath)
    $processArguments = [System.Environment]::GetCommandLineArgs()
    if (-not [System.Environment]::UserInteractive -or -not (Test-RunOwnsConsole)) { return $false }
    if (-not (Test-ShellEndsWithScript -ProcessArguments $processArguments -ScriptPath $ScriptPath)) { return $false }
    if (Test-ShellStartedWith -ProcessArguments $processArguments -ScriptPath $ScriptPath -SwitchName '-NonInteractive' -ShortestForm '-noni') { return $false }
    # A run that ended before its helpers were compiled has this one
    # compiled here.
    $null = Initialize-ConsoleWindowHelper
    $console = Get-CompiledHelperType -Name 'ConsoleWindow'
    return ($console::CountProcesses() -eq 1 -and $console::IsVisible())
}

function Wait-LastFrame {
    # Waits on the display's last frame until the user leaves it, by q or
    # Ctrl+C (every other key is read and ignored), then gives the terminal
    # back as it was. Returns whether the user left it: where the display ended
    # by itself, line mode's ending is printed instead. Ctrl+C is a key here
    # since Set-LastFrame, so that the exit code stays the run's own.
    $ending = $script:DisplayShown.Ending
    $console = Get-CompiledHelperType -Name 'ConsoleWindow'
    $left = $false
    try {
        while (-not $left -and (Test-DisplayShown)) {
            foreach ($key in $console::ReadKeys(100)) {
                if ($key.KeyChar -eq 'q' -or $key.KeyChar -eq [char]3) { $left = $true }   # -eq: Q too
            }
        }
    } finally {
        [Console]::TreatControlCAsInput = $ending.TreatedAsInputBefore
        Stop-Display -Run $ending.Run
    }
    if (-not $left) { Write-ConsoleEnd -Run $ending.Run -Outcome $ending.Outcome -Finished $ending.Finished }
    return $left
}

function Wait-ClosingPrompt {
    # Once the run is over: waits on the display's last frame, where it is
    # shown; else holds the window open, where it would close with the run,
    # until a Ctrl+C; every other key is read and ignored. Ctrl+C is read
    # as a key here, so that it does not stop the script and the exit code
    # stays the run's own (-ExitCode). Never throws, and changes no outcome.
    param([string]$ScriptPath, [int]$ExitCode)
    $stoppedHere = $true
    try {
        $leftLastFrame = $false
        if ($null -ne $script:DisplayShown) { $leftLastFrame = Wait-LastFrame }
        if (-not $leftLastFrame -and (Test-WindowClosesWithRun -ScriptPath $ScriptPath)) {
            $treatedAsInputBefore = [Console]::TreatControlCAsInput
            [Console]::TreatControlCAsInput = $true
            try {
                Write-ConsoleLine $ClosingLine
                $controlC = [char]3
                do { $key = [Console]::ReadKey($true) } until ($key.KeyChar -eq $controlC)
            } finally {
                [Console]::TreatControlCAsInput = $treatedAsInputBefore
            }
        }
        $stoppedHere = $false
    } catch {
        # Whether the window closes could not be told, or no key be read: the
        # run ends as it would from a shell.
        $stoppedHere = $false
    } finally {
        # Stopped here all the same (its host, Ctrl+Break): the code is given
        # as an interrupted run's is, since the 'exit' that follows is lost.
        if ($stoppedHere) { Set-InterruptedExitCode -ExitCode $ExitCode -ScriptPath $ScriptPath }
    }
}
#endregion FUNCTIONS: ConsoleWindow

#region FUNCTIONS: Verdict
# Change 1-verdict. First "The grading": the run's two checks, each with a
# status of its own (ADR 0003), and the one list of Warnings. Then "The
# frame": the console's opening, the Warnings section and the result block,
# which ends run.log too. All that the end of a run calls is written to run
# in any language mode, for a run stopped by it.

# The grading.

function New-CheckGrade {
    # What a check came to. Status: PASS, WARN, FAIL or NOT RUN. Covers: its
    # words on the verdict line. Detail: its row in the result block. Judged:
    # $false where a FAIL is that of a check with no result.
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '',
        Justification = 'Makes a hashtable in memory; changes nothing outside it.')]
    param([string]$Status, [string]$Covers, [string]$Detail, [bool]$Judged = $true)
    return @{ Status = $Status; Covers = $Covers; Detail = $Detail; Judged = $Judged }
}

function Get-IntakeGrade {
    # Intake's grade from its check (Get-IntakeCheck): only 'verified' is a
    # PASS, and no result, or one not known, a FAIL. The zip's hash covers
    # the zip alone: with loose files read from beside it (-LooseFilesRead)
    # the input as read is not verified, a WARN (ADR 0002, 0003). Pure.
    param([hashtable]$IntakeCheck, [int]$ZipParts = 1, [int]$LooseFilesRead = 0)
    [string]$result = ''   # as text: a list that holds 'verified' is no result known
    $reason = ''
    if ($null -ne $IntakeCheck) {
        $result = $IntakeCheck['Result']
        $reason = ConvertTo-UnbrokenText $IntakeCheck['Reason']
    }
    if ($result -ceq 'verified') {
        $status = 'PASS'
        $covers = 'zip verified'
        if ($ZipParts -gt 1) { $covers = 'split zip verified' }
        if ($LooseFilesRead -gt 0) {
            $status = 'WARN'
            $covers += ', loose files beside it not'
            $reason += '; loose files read from beside it, not verified: {0}' -f (Format-Count $LooseFilesRead)
        }
        return (New-CheckGrade -Status $status -Covers $covers -Detail $reason)
    }
    if ($result -ceq 'no reference hash') { return (New-CheckGrade -Status 'WARN' -Covers 'input not verified' -Detail $reason) }
    if ($result -ceq 'not checked') {
        return (New-CheckGrade -Status 'WARN' -Covers 'intake not checked, at the analyst''s request' -Detail $reason)
    }
    if ($result -ceq 'mismatch') {
        return (New-CheckGrade -Status 'FAIL' -Covers 'the input does not match its reference hash, nothing analysed' `
            -Detail ($reason + '; both hashes are listed above'))
    }
    return (New-CheckGrade -Status 'FAIL' -Covers 'intake not judged' -Detail 'not judged: the intake check gave no result known' -Judged $false)
}

function Test-FileJudged {
    # Whether anything was found of a file's soundness: something against it,
    # or a tool's words that a PASS rests on. A file with neither, where
    # Processing is no FAIL, was not read: a Prefetch file of zeros alone. A
    # tool with a problem put to no one file has no words for its other files
    # either, and makes Processing a FAIL. Pure.
    param([hashtable]$Outcome)
    if ($Outcome.Problems.Count + $Outcome.PartsRead.Count -gt 0) { return $true }
    return (@($Outcome.Judgements | Where-Object { $null -ne $_.Pass }).Count -gt 0)
}

function Format-StatusCount {
    # '<status>: <count>' for each status a file's outcome can have, a text
    # each; 'not read' only where there is such a file. Pure.
    param([hashtable]$Counts)
    foreach ($name in @('PASS', 'not read', 'WARN', 'FAIL')) {
        if ($name -ceq 'not read' -and $Counts[$name] -eq 0) { continue }
        '{0}: {1}' -f $name, (Format-Count $Counts[$name])
    }
}

function Get-ProcessingGrade {
    # Processing's grade from what Invoke-ProcessingCheck found, no file
    # judged again: at least WARN where the run went on without a tool the
    # input needed, or where a long value's file is not as written
    # (-ValueFilesGone), and FAIL with no result. A PASS says what this build
    # checked and no more, by tool ($ToolTable's PassCounted) for the files
    # whose PASS rests on that tool's words, and nothing of what the input
    # lacks. A file not judged (Test-FileJudged) is counted apart, and with no
    # other file there is no PASS. -RecordsAccounted:
    # the records found in a row or left out for a known reason, -1
    # where they were not counted.
    # -NotRunCause: why it was not run, where it was not. Pure.
    param([string]$ProcessingStatus, [object[]]$FileOutcomes = @(), [int]$ProblemsOfNoFile = 0, [string[]]$ToolsGoneWithout = @(), [string]$NotRunCause = '',
        [int]$RecordsAccounted = -1, [int]$ValueFilesGone = 0)
    if ($NotRunCause -ne '') { return (New-CheckGrade -Status 'NOT RUN' -Covers 'processing not run' -Detail $NotRunCause) }
    $judged = @($FileOutcomes | Where-Object { Test-FileJudged -Outcome $_ }).Count
    $notRead = $FileOutcomes.Count - $judged
    $notReadText = 'Prefetch files of zeros alone, not read: {0}' -f (Format-Count $notRead)
    # A PASS that no file supports is no result either.
    if ($ProcessingStatus -cnotin @('PASS', 'WARN', 'FAIL') -or ($ProcessingStatus -ceq 'PASS' -and $judged -eq 0)) {
        $detail = 'not judged: the files read have no result'
        if ($judged -eq 0 -and $notRead -gt 0) { $detail = 'not judged: no file was read; ' + $notReadText }
        return (New-CheckGrade -Status 'FAIL' -Covers 'processing not judged' -Detail $detail -Judged $false)
    }
    $status = $ProcessingStatus
    if ($status -ceq 'PASS' -and ($ToolsGoneWithout.Count -gt 0 -or $ValueFilesGone -gt 0)) { $status = 'WARN' }
    if ($status -ceq 'PASS') {
        $judgementsPassed = @($FileOutcomes | ForEach-Object { $_.Judgements } | Where-Object { $null -ne $_.Pass })
        $details = @(foreach ($tool in $ToolTable) {
            $ofTool = @($judgementsPassed | Where-Object { $_.Tool -ceq $tool['Name'] }).Count
            if ($ofTool -gt 0) { $tool['PassCounted'] -f (Format-Count $ofTool) }
        })
        if ($RecordsAccounted -ge 0) { $details += 'records read: {0}, each in a row or left out for a known reason' -f (Format-Count $RecordsAccounted) }
        if ($notRead -gt 0) { $details += $notReadText }
        return (New-CheckGrade -Status 'PASS' -Covers ('each file the run read ({0}) went through its tool, none found short or damaged' -f (Format-Count $judged)) -Detail ($details -join '; '))
    }
    $counts = @{ 'PASS' = 0; 'not read' = 0; 'WARN' = 0; 'FAIL' = 0 }
    foreach ($outcome in $FileOutcomes) { $counts[$outcome.Status]++ }
    $total = Format-Count $FileOutcomes.Count
    $detail = 'files: {0}, of them {1}' -f $total, (@(Format-StatusCount -Counts $counts) -join ', ')
    if ($ProblemsOfNoFile -gt 0) { $detail += '; problems put to no one file: {0}' -f (Format-Count $ProblemsOfNoFile) }
    if ($ToolsGoneWithout.Count -gt 0) { $detail += '; gone on without {0}, at the analyst''s request' -f ($ToolsGoneWithout -join ', ') }
    if ($ValueFilesGone -gt 0) { $detail += '; files of long values not as written: {0}' -f (Format-Count $ValueFilesGone) }
    if ($status -ceq 'WARN') {
        $covers = '{0} of {1} files read in part or not at all' -f (Format-Count $counts['WARN']), $total
        if ($counts['WARN'] -eq 0 -and $ToolsGoneWithout.Count -gt 0) { $covers = 'gone on without {0}' -f ($ToolsGoneWithout -join ', ') }
        elseif ($counts['WARN'] -eq 0) {
            $covers = '{0} files of long values not as written' -f (Format-Count $ValueFilesGone)
            if ($ValueFilesGone -eq 1) { $covers = '1 file of long values not as written' }
        }
    } else {
        $covers = 'processing failed on {0} of {1} files' -f (Format-Count $counts['FAIL']), $total
        if ($counts['FAIL'] -eq 0) { $covers = 'processing failed' }
    }
    return (New-CheckGrade -Status $status -Covers $covers -Detail ($detail + '; see Warnings'))
}

function Get-RunIntakeGrade {
    # Intake's grade from what the run holds of its check, once that has run. Pure.
    param([hashtable]$Run)
    $zipParts = 0
    if ($null -ne $Run.Intake) { $zipParts = @($Run.Intake.ZipParts).Count }
    $looseFilesRead = @(Get-LooseFileRead -FilesToRead $Run.FilesToRead)
    return (Get-IntakeGrade -IntakeCheck $Run.IntakeCheck -ZipParts $zipParts -LooseFilesRead $looseFilesRead.Count)
}

function Get-RunProcessingGrade {
    # Processing's grade from what the run holds of it by now; -NotRunCause as
    # Get-ProcessingGrade's. Pure.
    param([hashtable]$Run, [string]$NotRunCause = '')
    $recordsAccounted = -1
    if ($null -ne $Run['RecordCounts']) { $recordsAccounted = $Run.RecordCounts['HandedOn'] }
    return (Get-ProcessingGrade -ProcessingStatus $Run.ProcessingStatus -FileOutcomes $Run.FileOutcomes -RecordsAccounted $recordsAccounted `
        -ProblemsOfNoFile $Run.ProcessingProblems.Count -ToolsGoneWithout $Run.ToolsGoneWithout -NotRunCause $NotRunCause `
        -ValueFilesGone $Run.ValueFilesGone.Count)
}

function Get-RunWarning {
    # The Warnings as the run stands: stage 1's entries by these grades, then
    # those later steps have added. None twice, where an interruption came
    # after stage 1's were kept and before the grades. Pure.
    param([hashtable]$Run, [hashtable]$IntakeGrade, [hashtable]$ProcessingGrade)
    $entries = @(Get-StageWarning -Run $Run -IntakeGrade $IntakeGrade -ProcessingGrade $ProcessingGrade)
    $held = @($entries | ForEach-Object { '{0}|{1}' -f $_.Item, $_.Value })
    $entries
    $Run.Warnings | Where-Object { $held -cnotcontains ('{0}|{1}' -f $_.Item, $_.Value) }
}

function Invoke-CheckGrading {
    # The step 'grading the checks', before the outputs that give the grades:
    # both checks graded into $Run.IntakeGrade and $Run.ProcessingGrade, and
    # stage 1's entries put first in $Run.Warnings. The run's end calls it
    # too (Complete-Run): where the step did not run, and where the run
    # stopped after it. In a stopped run Processing is not run, whatever was
    # judged by then, since it covers the run to its end; Intake keeps its
    # own result where it has one. It writes nothing, so that a full disk
    # cannot fail it, and sets the grades last, so that an interruption
    # leaves none without its Warnings.
    param([hashtable]$Run)
    $stopped = $null -ne $Run.StopCause
    $notRunCause = "$($Run.LaterStepsNotRunCause)"
    if ($stopped) { $notRunCause = 'the run stopped before its end' }
    if ($stopped -and $null -eq $Run.IntakeCheck) {
        $detail = 'the run stopped before it'
        if ($Run.StopStep -ceq 'checking the input') { $detail = 'not finished: the run stopped during it' }
        $intakeGrade = New-CheckGrade -Status 'NOT RUN' -Covers 'intake not run' -Detail $detail
    } else {
        $intakeGrade = Get-RunIntakeGrade -Run $Run
    }
    $processingGrade = Get-RunProcessingGrade -Run $Run -NotRunCause $notRunCause
    if ($null -eq $Run.IntakeGrade) { $Run.Warnings = @(Get-RunWarning -Run $Run -IntakeGrade $intakeGrade -ProcessingGrade $processingGrade) }
    $Run.ProcessingGrade = $processingGrade
    $Run.IntakeGrade = $intakeGrade
}

function ConvertTo-WarningEntry {
    # An entry of $Run.Warnings. Item: what it is on, starting 'FAIL: ' or
    # 'WARN: ' where it says why a check has that status, which is how the
    # result block counts the failures. Value: what there is to say, on one
    # line, inert. Count: the files, or whatever it counts; $null for none.
    # RestsOn: where the run's records hold it. Whole: the paths in Value,
    # which the console keeps unbroken; an entry may have none. An entry
    # changes no grade. Pure.
    param([string]$Item, [string]$Value, $Count = $null, [string]$RestsOn = 'run.log', [string[]]$Whole = @())
    return @{ Item = $Item; Value = (ConvertTo-OneLineText $Value); Count = $Count; RestsOn = $RestsOn; Whole = $Whole }
}

function Get-CalledPattern {
    # A regular expression's alternatives: the short word (Called) of each
    # role of $FileRoles that is a side file's, or a main file's. Pure.
    param([bool]$SideFiles)
    return (@($FileRoles | Where-Object { ($null -ne $_['Main']) -eq $SideFiles } | ForEach-Object { [regex]::Escape($_['Called']) } | Select-Object -Unique) -join '|')
}

function Get-ReasonKind {
    # A reason without what differs from file to file: its paths, its numbers
    # and a line it quotes last. A path that can hold spaces is found by the
    # script's own words before it, or by the quotes Windows puts round it.
    # The number in ' .LOG1' and ' .LOG2' stays: it says which log. Pure.
    param([string]$Reason)
    $sideFile = '^its ({0}) .*?: ' -f (Get-CalledPattern -SideFiles $true)
    $kind = $Reason -replace '(?s)[,;] the first: .*$' -replace '(?s)(may be in it|does not know): .*$', '$1: *' -replace $sideFile, 'its $1 *: '
    return $kind -replace "'(?:[A-Za-z]:|\\\\)[^']*'", '*' -replace '\S*[\\/]\S*', '*' -replace '(?<! \.LOG)[0-9][0-9,]*', '#'
}

function Group-FileReason {
    # Entries of $Run.Warnings from -Rows, @{ Item; File; Path; Reason } each,
    # a file's together: one entry an Item and kind of reason, however many
    # files, with their number and the first one's own reason. The kinds that
    # one file alone has are one entry, its path once, each with how many
    # more reasons of it the file has. File: the file's record, so that one
    # with two such reasons counts once; $null counts each row. -NamedIn: the
    # record that names the others. Pure.
    param([object[]]$Rows, [string]$NamedIn)
    $groups = [ordered]@{}
    foreach ($row in $Rows) {
        $key = '{0}|{1}' -f $row.Item, (Get-ReasonKind -Reason $row.Reason)
        if (-not $groups.Contains($key)) { $groups[$key] = @{ First = $row; LastFile = $row.File; Count = 1; Rows = 1 }; continue }
        $groups[$key].Rows++
        if ($null -eq $row.File -or -not [object]::ReferenceEquals($row.File, $groups[$key].LastFile)) { $groups[$key].Count++ }
        $groups[$key].LastFile = $row.File
    }
    $ofOneFile = @{}   # by Item, then by file: its group, which takes its further ones' reasons
    $entries = @(foreach ($group in $groups.Values) {
        $group.Reasons = @($group.First.Reason)
        if ($group.Count -eq 1 -and $null -ne $group.First.File) {
            if ($group.Rows -gt 1) { $group.Reasons = @('{0} (and {1} more of this kind)' -f $group.First.Reason, (Format-Count ($group.Rows - 1))) }
            if (-not $ofOneFile.ContainsKey($group.First.Item)) { $ofOneFile[$group.First.Item] = @{} }
            $byFile = $ofOneFile[$group.First.Item]
            if ($byFile.ContainsKey($group.First.File)) { $byFile[$group.First.File].Reasons += $group.Reasons; continue }
            $byFile[$group.First.File] = $group
        }
        $group
    })
    foreach ($group in $entries) {
        $value = $group.Reasons -join '; '
        if ("$($group.First.Path)" -ne '') { $value = '{0}: {1}' -f $group.First.Path, $value }
        if ($group.Count -gt 1) { $value += '; and {0} more of this kind, in {1}' -f (Format-Count ($group.Count - 1)), $NamedIn }
        ConvertTo-WarningEntry -Item $group.First.Item -Value $value -Count $group.Count -RestsOn $NamedIn -Whole $group.First.Path
    }
}

function Get-LooseFileRead {
    # The loose files read from beside a collection: their records. Pure.
    param([object[]]$FilesToRead)
    $FilesToRead | Where-Object { $_.Beside -and $null -ne $_.ReadPath }
}

function Get-GoneWithoutText {
    # The part read of a file whose other tools read it: that this one is not
    # run. The Warnings leave it out by these very words, since the tool's own
    # entry names the file. Pure.
    param([string]$Tool)
    return ('{0} was not found and is not run, at the analyst''s request' -f $Tool)
}

function Get-ProcessingFailureRow {
    # What fails Processing, as Group-FileReason takes it. One cause is one
    # failure: what only follows from it is left out here, and is in run.log.
    # EvtxECmd not started: its event logs have that cause, a row each, and
    # not that nothing was written out or counted. A main file not staged:
    # not that its side files were not either. A text not known here is kept.
    # Pure.
    param([hashtable]$Run)
    $follows = '^(?:not read past line 0: |the output file is missing$|console lines that give the number of event logs EvtxECmd read: 0,|' +
        'EvtxECmd''s console does not give its counts )'
    $followsMainFile = '(?s)\Aits (?:{0}) .*: not read: its (?:{1}) was not staged\z' -f (Get-CalledPattern -SideFiles $true), (Get-CalledPattern -SideFiles $false)
    $notStarted = @(foreach ($output in $Run.EventLogOutputs) {
        if ($null -eq $output['ToolRun'] -or $output.ToolRun.Outcome -ne 'not started') { continue }
        @{ Files = @($output.FileOutputs | ForEach-Object { $_.File }); Prefix = '{0}: ' -f $output.OutputFile; Cause = Get-EvtxECmdRunProblem -ToolRun $output.ToolRun }
    })
    foreach ($problem in $Run.ProcessingProblems) {
        $told = @($notStarted | Where-Object {
            $problem.StartsWith($_.Prefix, [StringComparison]::Ordinal) -and ($problem -ceq ($_.Prefix + $_.Cause) -or $problem.Substring($_.Prefix.Length) -cmatch $follows)
        })
        if ($told.Count -eq 0) { @{ Item = 'FAIL: processing'; File = $null; Path = ''; Reason = $problem } }
    }
    foreach ($outcome in $Run.FileOutcomes) {
        $causes = @($notStarted | Where-Object { $_.Files -contains $outcome.File } | ForEach-Object { $_.Cause })
        $left = @($outcome.Problems | Where-Object {
            -not ($causes.Count -gt 0 -and ($causes -ccontains $_ -or $_ -cmatch $follows)) -and
            -not ($null -eq $outcome.File.ReadPath -and $_ -cmatch $followsMainFile)
        })
        foreach ($reason in ($causes + $left)) { @{ Item = 'FAIL: {0}' -f $outcome.File.Role; File = $outcome.File; Path = $outcome.File.InputPath; Reason = $reason } }
    }
}

function Test-PartRead {
    # Whether a file read is a part read by its lengths: Processing WARN. -Decision: Get-UploadDecision's form. Pure.
    param([hashtable]$Decision)
    return ($Decision['Cut'] -or $Decision['Padded'] -or $Decision['WholeNotKnown'])
}

function Get-FilesNotInInput {
    # The files a tool reads that the input has none of, in $ToolTable's words;
    # those of LastBuild only where the examined host's release is known to
    # have them. Pure.
    param([hashtable]$Run)
    $toolsOfInput = @($Run.FilesToRead | ForEach-Object { $_.Tools })
    foreach ($tool in $ToolTable) {
        if ($toolsOfInput -contains $tool['Name']) { continue }
        if ($null -ne $tool['LastBuild']) {
            $release = $null   # the examined host's, where known
            if ($null -ne $Run['HostFacts']) { $release = $Run['HostFacts']['Facts']['Host release'].Data }
            if ($null -eq $release -or $release.Build -gt $tool['LastBuild']) { continue }
        }
        $tool['Reads']
    }
}

function Get-StageWarning {
    # Stage 1's entries of $Run.Warnings, from what the steps kept in $Run,
    # as far as the run got (ADR 0002, 0003, 0009): why each check is no PASS,
    # Intake first; what was read with something to know of it; what was not
    # in the input or not read; then the run's own surroundings.
    param([hashtable]$Run, [hashtable]$IntakeGrade, [hashtable]$ProcessingGrade)
    $check = $Run.IntakeCheck
    [string]$result = ''
    if ($null -ne $check) { $result = $check['Result'] }
    if ($IntakeGrade.Status -in @('WARN', 'FAIL') -and $result -cne 'verified') {
        $value = $IntakeGrade.Detail
        $paths = @()
        if ($null -ne $check) { $paths = @(Get-PathLine $check['Reason']) + $check['ReferencePath'] }
        if ($result -ceq 'mismatch') {
            $value = '{0}; the log''s: {1} ({2}); the zip''s: {3}' -f (ConvertTo-UnbrokenText $check['Reason']), $check['Expected'], $check['ReferencePath'], $check['Actual']
            $differing = @($check['PartHashes'] | Where-Object { $null -ne $_ -and $_.Actual -cne $_.Expected })
            if ($differing.Count -gt 0) {
                $value = '{0} ({1}); {2}' -f (ConvertTo-UnbrokenText $check['Reason']), $check['ReferencePath'],
                    (@($differing | ForEach-Object { '{0}: the log''s {1}, its own {2}' -f $_.Name, $_.Expected, $_.Actual }) -join '; ')
            }
        }
        ConvertTo-WarningEntry -Item ('{0}: intake' -f $IntakeGrade.Status) -Value $value -Whole $paths
    }
    if ($IntakeGrade.Status -ceq 'WARN' -and $result -ceq 'verified') {
        Group-FileReason -NamedIn 'run.log' -Rows @(Get-LooseFileRead -FilesToRead $Run.FilesToRead | ForEach-Object {
            @{ Item = 'WARN: intake'; File = $_; Path = $_.InputPath; Reason = 'read from beside the zip, whose reference hash does not cover it' }
        })
    }
    if (-not $ProcessingGrade.Judged) { ConvertTo-WarningEntry -Item 'FAIL: processing' -Value $ProcessingGrade.Detail }
    Group-FileReason -NamedIn 'run.log' -Rows @(Get-ProcessingFailureRow -Run $Run)
    # After a mismatch no file is read, whatever tools there are.
    $toolsGoneWithout = @()
    if ($null -eq $Run.LaterStepsNotRunCause) { $toolsGoneWithout = @($Run.ToolsGoneWithout) }
    foreach ($toolName in $toolsGoneWithout) {
        # A side file is not counted, as in the result block. The files no
        # tool is left for are told by their tools, not by How, which is not
        # set yet in a run that stopped before staging.
        $files = @($Run.FilesToRead | Where-Object { $null -eq $_.Main -and $_.Tools -contains $toolName })
        $notRead = @($files | Where-Object { @($_.Tools | Where-Object { $Run.ToolsGoneWithout -notcontains $_ }).Count -eq 0 })
        $readByOthers = @($files | Where-Object { $null -ne $_.ReadPath -and $_.ToolsGoneWithout -contains $toolName })
        if ($notRead.Count -gt 0 -or $readByOthers.Count -eq 0) {
            $value = 'not found: its files are not read, at the analyst''s request'
            if ($notRead.Count -gt 0) { $value += ': {0}' -f $notRead[0].InputPath }
            if ($notRead.Count -gt 1) { $value += '; and {0} more, in {1}' -f (Format-Count ($notRead.Count - 1)), $NotReadFileName }
            ConvertTo-WarningEntry -Item ('WARN: {0}' -f $toolName) -Value $value -Count $notRead.Count -RestsOn $NotReadFileName -Whole @($notRead | Select-Object -First 1 | ForEach-Object { $_.InputPath })
        }
        if ($readByOthers.Count -gt 0) {
            $first = $readByOthers[0]
            $toolsLeft = @($first.Tools | Where-Object { $first.ToolsGoneWithout -notcontains $_ })
            $value = 'not found: not run, at the analyst''s request; read by {0} alone: {1}' -f ($toolsLeft -join ' and '), $first.InputPath
            if ($readByOthers.Count -gt 1) { $value += '; and {0} more, in run.log' -f (Format-Count ($readByOthers.Count - 1)) }
            ConvertTo-WarningEntry -Item ('WARN: {0}' -f $toolName) -Value $value -Count $readByOthers.Count -Whole $first.InputPath
        }
    }
    if ($Run.ValueFilesGone.Count -gt 0) {
        $value = $Run.ValueFilesGone[0]
        if ($Run.ValueFilesGone.Count -gt 1) { $value += '; and {0} more, in run.log' -f (Format-Count ($Run.ValueFilesGone.Count - 1)) }
        ConvertTo-WarningEntry -Item 'WARN: long values' -Value ($value + '; the tool output in native\ holds each value') -Count $Run.ValueFilesGone.Count
    }
    Group-FileReason -NamedIn 'run.log' -Rows @(
        foreach ($outcome in $Run.FileOutcomes) {
            if ($outcome.File.How -eq 'not needed') { continue }   # its tool's entry names it
            $toldByTool = @($outcome.File.ToolsGoneWithout | ForEach-Object { Get-GoneWithoutText -Tool $_ })
            foreach ($part in @($outcome.PartsRead | Where-Object { $toldByTool -cnotcontains $_ })) { @{ Item = 'WARN: {0}' -f $outcome.File.Role; File = $outcome.File; Path = $outcome.File.InputPath; Reason = $part } }
        }
        foreach ($outcome in $Run.FileOutcomes) {
            foreach ($note in $outcome.Notes) { @{ Item = 'note, {0}' -f $outcome.File.Role; File = $outcome.File; Path = $outcome.File.InputPath; Reason = $note } }
        }
        foreach ($file in $Run.FilesToRead) {
            if ($null -eq $file.ReadPath -or $null -eq $file.Reason -or (Test-PartRead -Decision $file.Decision)) { continue }
            @{ Item = 'read, {0}' -f $file.Role; File = $file; Path = $file.InputPath; Reason = $file.Reason }
        }
    )
    if ($Run.CollectorRecordProblems.Count -gt 0) {
        $value = $Run.CollectorRecordProblems[0]
        if ($Run.CollectorRecordProblems.Count -gt 1) {
            $value += '; and {0} more, in run.log' -f (Format-Count ($Run.CollectorRecordProblems.Count - 1))
            # Write-StagingRecord writes no more than these.
            if ($Run.CollectorRecordProblems.Count -gt $CollectorRecordProblemsShown) { $value += ', which gives only the first {0} of all' -f $CollectorRecordProblemsShown }
        }
        ConvertTo-WarningEntry -Item 'the collector''s records' -Value $value -Count $Run.CollectorRecordProblems.Count
    }
    if ($null -ne $Run.ProcessingStatus) {
        foreach ($files in (Get-FilesNotInInput -Run $Run)) { ConvertTo-WarningEntry -Item 'not in the input' -Value $files }
    }
    if ($null -ne $Run.Intake) {
        if ($Run.Intake.RootMembersAbsent.Count -gt 0) {
            ConvertTo-WarningEntry -Item 'no collection recognised' -Value ('it holds part of a Velociraptor collection''s root; not there: {0}' -f ($Run.Intake.RootMembersAbsent -join '; '))
        }
        # A folder that could not be listed is among Processing's problems.
        Group-FileReason -NamedIn $NotReadFileName -Rows @($Run.Intake.NotRead | Where-Object { [Array]::IndexOf([string[]]$Run.Intake.Unlisted, $_.Path) -lt 0 } | ForEach-Object {
            @{ Item = 'not read'; File = $null; Path = $_.Path; Reason = $_.Reason }
        })
    }
    Group-FileReason -NamedIn $NotReadFileName -Rows @($Run.FilesPassedOver | Where-Object { @($ShadowCopyReason, $NoDrivePathReason, $VirtualDiskReason) -ccontains $_.Reason } | ForEach-Object {
        @{ Item = 'not read'; File = $null; Path = $_.Path; Reason = $_.Reason }
    })
    Group-FileReason -NamedIn $NotReadFileName -Rows @($Run['UncollectedFiles'] | Where-Object { $null -ne $_ } | ForEach-Object {
        @{ Item = $_.Item; File = $null; Path = $_.Shown; Reason = $_.Reason }
    })
    if ($null -ne $Run['HostFacts']) { foreach ($text in $Run['HostFacts']['Warnings']) { ConvertTo-WarningEntry -Item 'host' -Value $text } }
    foreach ($text in $Run.ToolWarnings) { ConvertTo-WarningEntry -Item 'tool signature' -Value $text -Whole @($Run.Tools.Values | ForEach-Object { $_.Files } | ForEach-Object { $_['Path'] }) }
    # The path is in the first line.
    foreach ($text in $Run.OutputParentsSkipped) { ConvertTo-WarningEntry -Item 'output parent skipped' -Value (ConvertTo-UnbrokenText $text) -Whole ($text -split "`n")[0] }
    foreach ($text in $Run.FreeSpaceWarnings) { ConvertTo-WarningEntry -Item 'free space' -Value $text }
}

function Get-EventLogWithNoEvent {
    # The event logs read, their InputPath each, that gave no record of an
    # event noctuary reads, inside the date window or out of it. Only one
    # judged a PASS or a WARN: what a log that failed holds is not known, nor
    # what one not judged does, in a run that stopped before. Pure.
    param([object[]]$Outputs, [object[]]$FileOutcomes)
    $judged = @($FileOutcomes | Where-Object { $_.Status -eq 'PASS' -or $_.Status -eq 'WARN' } | ForEach-Object { $_.File })
    foreach ($output in $Outputs) {
        foreach ($fileOutput in $output.FileOutputs) {
            if ($fileOutput.Kept + $fileOutput.LeftOutByWindow -eq 0 -and $judged -contains $fileOutput.File) { $fileOutput.File.InputPath }
        }
    }
}

function Add-EndingWarning {
    # What only the run's end can tell, added to $Run.Warnings once, however
    # often the run is ended.
    param([hashtable]$Run, [string]$Item, [string]$Value)
    $entry = ConvertTo-WarningEntry -Item $Item -Value $Value
    if (@($Run.Warnings | Where-Object { $_.Item -ceq $entry.Item -and [string]::Equals($_.Value, $entry.Value, [StringComparison]::Ordinal) }).Count -eq 0) { $Run.Warnings += $entry }
}

# The frame.

function Split-ConsoleText {
    # -Text in lines of at most 79 columns, broken at a space: -First starts
    # the first one, -Next each further one. A word too long for a line (a
    # path, a hash) runs past 79, on a line of its own. -Last: words kept
    # together at the end. -Whole: texts in -Text (paths) never broken at
    # their own spaces. Pure.
    param([string]$First, [string]$Next, [string]$Text, [string]$Last = '', [string[]]$Whole = @())
    # Inert on a console that takes escape sequences: a host's name and an
    # evidence path end up here.
    $control = '[\t\x7f-\x9f]'
    $inert = (ConvertTo-OneLineText $Text) -replace $control, '?'
    $keptSpace = [string][char]1   # stands for a space not broken at: in no text by now
    foreach ($value in $Whole) {
        $value = (ConvertTo-OneLineText $value) -replace $control, '?'
        if ($value.Contains(' ')) { $inert = $inert.Replace($value, $value.Replace(' ', $keptSpace)) }
    }
    $words = @($inert -split ' ')
    if ($Last -ne '') { $words += $Last }
    $line = $First + $words[0]
    foreach ($word in ($words | Select-Object -Skip 1)) {
        if ($line.Length + 1 + $word.Length -gt 79) {
            $line.Replace($keptSpace, ' ')
            $line = $Next + $word
        } else {
            $line += ' ' + $word
        }
    }
    $line.Replace($keptSpace, ' ')
}

function Get-PathLine {
    # The lines of a text of this script's own that are a path, which the
    # console keeps unbroken. Pure.
    param([string]$Text)
    return @(($Text -split "`n") -match '^(?:[A-Za-z]:|\\\\)')
}

function Get-ConsoleWarningLine {
    # The Warnings section's lines: 'none', or each entry's item, count and
    # value. Pure.
    param([object[]]$Warnings)
    if ($null -eq $Warnings -or $Warnings.Count -eq 0) { return '  none' }
    foreach ($entry in $Warnings) {
        $count = ''
        if ($null -ne $entry.Count) { $count = ' ({0})' -f (Format-Count $entry.Count) }
        Split-ConsoleText -First '  ' -Next '    ' -Text ('{0}{1}: {2}' -f $entry.Item, $count, $entry.Value) -Whole $entry['Whole']
    }
}

function Get-ExaminedHostText {
    # The examined host's name and what it is from, or why there is none. Pure.
    param([hashtable]$Run)
    $hostFacts = $Run['HostFacts']
    if ($null -eq $hostFacts) { $text = 'not determined: no host facts were read' }
    elseif ($null -eq $hostFacts['Name']) { $text = 'not determined: {0}' -f $hostFacts['NameReason'] }
    else { $text = '{0}, from {1}' -f $hostFacts['Name'], $hostFacts['Basis'] }
    if ($null -ne $Run.Intake -and -not $Run.Intake.Recognised) { $text += '; one host assumed, not checked (the loose fallback)' }
    return $text
}

function Get-UsableFailText {
    # What the result block and the overview say of a FAIL whose outputs can
    # be used, what is missing being in files that Warnings names or counts; ''
    # where that is not true or not known: it takes a run not stopped, Intake
    # no FAIL, Processing a judged FAIL, a file that failed and no problem put
    # to no one file. Pure.
    param([hashtable]$Run)
    if ($null -ne $Run.StopCause -or $null -eq $Run.IntakeGrade -or $null -eq $Run.ProcessingGrade) { return '' }
    if ($Run.IntakeGrade.Status -cnotin @('PASS', 'WARN') -or $Run.ProcessingGrade.Status -cne 'FAIL' -or -not $Run.ProcessingGrade.Judged) { return '' }
    if ($Run.ProcessingProblems.Count -gt 0 -or @($Run.FileOutcomes | Where-Object { $_.Status -ceq 'FAIL' }).Count -eq 0) { return '' }
    return 'The outputs are written and can be used; what is missing is limited to the files that Warnings names or counts.'
}

function Get-ResultBlockLine {
    # The result block's lines: the verdict and what it covers, a row a check,
    # the host, of some FAILs that the outputs can be used (Get-UsableFailText),
    # the number of entries in the Warnings and the finish. Pure.
    param([hashtable]$Run, [hashtable]$Outcome, [DateTime]$Finished)
    $stopped = $null -ne $Run.StopCause
    $hostFacts = $Run['HostFacts']
    $hostName = 'host not determined'
    if ($null -ne $hostFacts -and $null -ne $hostFacts['Name']) { $hostName = $hostFacts['Name'] }
    if (-not $stopped) {
        $covers = '{0}: {1}, {2}' -f $hostName, $Run.IntakeGrade.Covers, $Run.ProcessingGrade.Covers
        if ($null -ne $Run.DateWindow) { $covers += ', date window {0}' -f ((Format-DateWindow -DateWindow $Run.DateWindow) -split "`n")[0] }
    } elseif ($null -eq $Run.Folder -and $Run.StopCause.StartsWith($RefusalPrefix)) {
        $covers = 'refused before any analysis, no run folder made'
    } else {
        $covers = 'stopped while {0}' -f $Run.StopStep
        if ($null -eq $Run.Folder) { $covers += ', no run folder made' } else { $covers += ', the run folder is not a whole run''s' }
    }
    $paths = @()
    if ($null -ne $Run.IntakeCheck) { $paths = @(Get-PathLine $Run.IntakeCheck['Reason']) }
    $rows = @(
        @{ Name = 'Intake'; Status = $Run.IntakeGrade.Status; Detail = $Run.IntakeGrade.Detail }
        @{ Name = 'Processing'; Status = $Run.ProcessingGrade.Status; Detail = $Run.ProcessingGrade.Detail }
    )
    if (-not $stopped) {
        $rows += @{ Name = 'Host'; Status = 'INFO'; Detail = (Get-ExaminedHostText -Run $Run) }
    }
    $failures = @($Run.Warnings | Where-Object { $_.Item -clike 'FAIL: *' }).Count
    $entries = @(foreach ($number in @((@($Run.Warnings).Count - $failures), $failures)) { if ($number -eq 0) { 'none' } else { Format-Count $number } })
    $duration = ''
    if ($null -ne $Run.StartUtc) {
        $elapsed = $Finished - $Run.StartUtc
        $duration = ', after {0}:{1:00}:{2:00}' -f ($elapsed.Days * 24 + $elapsed.Hours), $elapsed.Minutes, $elapsed.Seconds
    }

    '=' * 79
    Split-ConsoleText -First '  ' -Next '    ' -Text ('RESULT: {0} - {1}' -f $Outcome.Outcome, $covers) -Last ('(exit code {0})' -f $Outcome.ExitCode)
    foreach ($row in $rows) {
        Split-ConsoleText -First ('    |-{0} : ' -f $row.Name.PadRight(10)) -Next ('    |' + ' ' * 16) -Text ('{0}: {1}' -f $row.Status, $row.Detail) -Whole $paths
    }
    $usable = Get-UsableFailText -Run $Run
    if ($usable -ne '') { Split-ConsoleText -First '  ' -Next '    ' -Text $usable }
    '  Warnings: {0}, Failures: {1}' -f $entries[0], $entries[1]
    '  Finished: {0}{1}' -f (Format-UtcTime $Finished), $duration
    '=' * 79
}

function Get-ConsoleOpeningLine {
    # The lines of the frame's opening: what runs, between two rules. Pure.
    '=' * 79
    'noctuary {0}: read one host''s triage collection with the EZ tools' -f $NoctuaryVersion
    '=' * 79
}

function Write-ConsoleOpening {
    # The frame's opening, before it is known how the run is shown: the display
    # takes it off again (Start-Display).
    foreach ($line in (Get-ConsoleOpeningLine)) { Write-ConsoleLine $line }
}

function Write-ConsoleHeader {
    # The header's fields, once run.log is open: the run, as run.log records
    # it, and each choice of the analyst's that the verdict will carry.
    param([hashtable]$Run, [string]$OperatingSystem, [string]$Account, [string]$Mode)
    $fields = [ordered]@{
        'Started'     = Format-UtcTime $Run.StartUtc
        'Host'        = [System.Environment]::MachineName   # the analysis machine (GLOSSARY.md, "Flagged ambiguities")
        'OS'          = $OperatingSystem
        'Account'     = $Account
        'Mode'        = $Mode
        'Script'      = $Run.ScriptPath
        'SHA-256'     = $Run.ScriptSha256
        'Log'         = $script:RunLogPath
        'Input'       = $Run.InputFullPath
        'Date window' = Format-DateWindow -DateWindow $Run.DateWindow
    }
    if ($Run.Arguments.ContainsKey('SkipIntakeCheck')) { $fields['Intake'] = "not checked, at the analyst's request: not verified" }
    if ($Run.ToolsNamedToGoWithout.Count -gt 0) { $fields['Without'] = "{0}: gone without where not found,`nat the analyst's request" -f ($Run.ToolsNamedToGoWithout -join ', ') }
    $fields['Warnings'] = 'at the end of the run, before its result'
    # The longest label's width: a wider one takes the SHA-256 past 79 columns.
    foreach ($label in $fields.Keys) { Write-ConsoleField $label $fields[$label] -LabelWidth 11 }
}

function Get-RunAccount {
    # The account the run runs as, and whether it is elevated.
    $identity = [System.Security.Principal.WindowsIdentity]::GetCurrent()
    $principal = New-Object System.Security.Principal.WindowsPrincipal -ArgumentList $identity
    if ($principal.IsInRole([System.Security.Principal.WindowsBuiltInRole]::Administrator)) { return '{0} (elevated)' -f $identity.Name }
    return $identity.Name
}

function Get-EvtxECmdRunProblem {
    # What is wrong with how a process ended, or $null for exit code 0,
    # which says nothing of damage in a log: EvtxECmd exits 0 over damaged
    # ones (run). Exit code 1 (documented, and run for some of its causes):
    # an argument, a map, an input or an output failed it, for one file or
    # for the whole run. Pure.
    param([hashtable]$ToolRun)
    if ($ToolRun.Outcome -eq 'not started') { return ('EvtxECmd was not started: {0}' -f $ToolRun.Error) }
    if ($ToolRun.Outcome -ne 'exited') { return ('EvtxECmd did not end by itself: {0}' -f $ToolRun.Outcome) }
    if ($ToolRun.ExitCode -eq 0) { return $null }
    if ($ToolRun.ExitCode -eq 1) { return 'EvtxECmd exited with code 1: an argument, a map, an input or an output failed' }
    return ('EvtxECmd exited with code {0}, which noctuary has no reading for' -f $ToolRun.ExitCode)
}
#endregion FUNCTIONS: Verdict

#region FUNCTIONS: Exit

function Get-RunOutcome {
    # The run's outcome and exit code, derived from its result alone:
    # STOPPED where the run stopped; otherwise the worse of its two checks.
    # Each is asked for by name, and any status but PASS and WARN counts as
    # FAIL, one that is missing or NOT RUN included: a verdict nothing
    # supports is never a PASS (fail closed). Pure.
    param([bool]$Stopped, [string]$IntakeStatus, [string]$ProcessingStatus)
    $outcome = 'PASS'
    foreach ($status in @($IntakeStatus, $ProcessingStatus)) {
        $counted = 'FAIL'
        if ($status -cin @('PASS', 'WARN')) { $counted = $status }
        if ($ExitCodes[$counted] -gt $ExitCodes[$outcome]) { $outcome = $counted }
    }
    if ($Stopped) { $outcome = 'STOPPED' }
    return @{ Outcome = $outcome; ExitCode = $ExitCodes[$outcome] }
}

function Write-RunLogEnd {
    # The end of run.log: where a stopped run stopped, the names of the loose
    # files that the Warnings only count, those of the event logs with no
    # event noctuary reads (no Warnings entry: nearly every log of a host is
    # one), then the console's own Warnings and result block.
    param([hashtable]$Run, [hashtable]$Outcome, [DateTime]$Finished)
    if ($null -ne $Run.StopCause) {
        $stoppedAt = $Run.StopStep
        if ($Run.StopLine -gt 0 -and $Run.StopFile) { $stoppedAt += ' (line {0} of {1})' -f $Run.StopLine, $Run.StopFile }
        elseif ($Run.StopLine -gt 0) { $stoppedAt += ' (script line {0})' -f $Run.StopLine }
        Write-RunLogField 'Stopped at' $stoppedAt
        Write-RunLogField 'Cause' $Run.StopCause
    }
    $names = @(Get-LooseFileRead -FilesToRead $Run.FilesToRead | ForEach-Object { $_.InputPath })
    if ($names.Count -gt 0) { Write-RunLogField 'Read beside' ((@('from beside the collection, not part of it:') + $names) -join "`n") }
    $names = @(Get-EventLogWithNoEvent -Outputs $Run.EventLogOutputs -FileOutcomes $Run.FileOutcomes)
    if ($names.Count -gt 0) { Write-RunLogField 'No event read' ((@('no record of an event noctuary reads:') + $names) -join "`n") }
    $lines = @('', 'Warnings') + @(Get-ConsoleWarningLine -Warnings $Run.Warnings) + '' +
        @(Get-ResultBlockLine -Run $Run -Outcome $Outcome -Finished $Finished)
    Write-RunLogLine ($lines -join "`r`n")
}

function Get-StopCauseLine {
    # The lines of a stopped run's end that say why it stopped. Pure.
    param([hashtable]$Run)
    $first = 'Cause'.PadRight($FieldLabelWidth) + ' : '
    foreach ($causeLine in ($Run.StopCause -split "`n")) {
        Split-ConsoleText -First $first -Next (' ' * ($FieldLabelWidth + 4)) -Text $causeLine -Whole (Get-PathLine $causeLine)
        $first = ' ' * ($FieldLabelWidth + 4)
    }
}

function Write-ConsoleEnd {
    # The console's end: where a stopped run stopped, the Warnings, the
    # result block and the run folder. Written to run in any language mode,
    # for a run stopped by it, as all it calls is.
    param([hashtable]$Run, [hashtable]$Outcome, [DateTime]$Finished)
    foreach ($line in $Run.EndingLines) { Write-ConsoleLine $line }
    if ($null -ne $Run.StopCause) {
        Write-ConsoleSection -Title 'Stopped'
        Write-ConsoleField 'Stopped at' $Run.StopStep
        foreach ($line in (Get-StopCauseLine -Run $Run)) { Write-ConsoleLine $line }
    }
    Write-ConsoleSection -Title 'Warnings'
    foreach ($line in (Get-ConsoleWarningLine -Warnings $Run.Warnings)) { Write-ConsoleStatusLine $line }
    # The run's counts, just before the result block, where the run did not
    # stop (ADR 0003), their blank line with them.
    if ($null -eq $Run.StopCause) { Write-ConsoleCount -Run $Run }
    Write-ConsoleLine
    foreach ($line in (Get-ResultBlockLine -Run $Run -Outcome $Outcome -Finished $Finished)) { Write-ConsoleStatusLine $line }
    if ($null -ne $Run.Folder) { Write-ConsoleLine ('Run folder: {0}' -f $Run.Folder) }
}

function Complete-Run {
    # The one exit path: removes the working folder, stops watching for a
    # Ctrl+C, restores the console's QuickEdit, removes a stopped run's
    # outputs, grades the checks where no step has, or the run has stopped,
    # derives the outcome, ends the run log once it is open, sets the last row
    # of the progress, ends the console, or has the display show its last frame
    # (Wait-ClosingPrompt then waits on it), and returns the exit code for
    # MAIN's exit. A run log that cannot be ended stops the run (a failed write).
    param([hashtable]$Run)
    Remove-WorkingFolder -Run $Run
    Disable-ControlCCancelling -Run $Run
    Restore-QuickEdit -Run $Run
    # ADR 0011: the analyser's outputs are those of a run that reached its end.
    $removed = 0
    if ($null -ne $Run.StopCause) { $removed = Remove-RunOutput -Run $Run }
    $removedText = '{0} removed; the run stopped before its end'
    $finished = [DateTime]::UtcNow
    $outcome = Get-GradedOutcome -Run $Run
    $runLogEnded = $false
    if ($null -ne $Run.WorkingFolderNotRemoved) { Add-EndingWarning -Run $Run -Item 'working folder' -Value $Run.WorkingFolderNotRemoved }
    if ($null -ne $script:RunLogPath) {
        try {
            if ($removed -gt 0) { Write-RunLogField 'Outputs' ($removedText -f $removed) }
            Write-RunLogEnd -Run $Run -Outcome $outcome -Finished $finished
            $runLogEnded = $true
        } catch {
            Add-EndingWarning -Run $Run -Item 'run.log' -Value ('could not be ended: {0}' -f (Get-ErrorMessage $_.Exception))
            if ($null -eq $Run.StopCause) {
                $Run.Step = 'ending the run log'
                Set-RunStopped -Run $Run -Cause (Get-ErrorMessage $_.Exception) -ScriptLine $_.InvocationInfo.ScriptLineNumber -ScriptName $_.InvocationInfo.ScriptName
                $outcome = Get-GradedOutcome -Run $Run
                $removed = Remove-RunOutput -Run $Run
            }
            # run.log did not take it.
            if ($removed -gt 0) { Write-EndingField -Run $Run -Label 'Outputs' -Value ($removedText -f $removed) }
        }
    }
    # A stopped run's rows are Set-RunStopped's.
    if ($null -eq $Run.StopCause) { Set-ProgressEnded -Run $Run }
    if (Test-DisplayShown) { & $script:DisplayShown.SetLastFrame -Run $Run -Outcome $outcome -Finished $finished -RunLogEnded $runLogEnded }
    if (-not (Test-DisplayShown)) {
        # Line mode, or a display that ended by itself.
        if ($null -ne $script:DisplayShown) { Stop-Display -Run $Run }
        Write-ConsoleEnd -Run $Run -Outcome $outcome -Finished $finished
    }
    return $outcome.ExitCode
}

function Get-GradedOutcome {
    # The outcome of the run as it stands at its end, its checks graded where
    # they are not, or where the run has stopped since. In a stopped run a
    # grading that fails must not hide why the run stopped: it is an entry
    # of the Warnings.
    param([hashtable]$Run)
    $stopped = $null -ne $Run.StopCause
    if ($stopped -or $null -eq $Run.IntakeGrade -or $null -eq $Run.ProcessingGrade) {
        try {
            Invoke-CheckGrading -Run $Run
        } catch {
            if (-not $stopped) { throw }
            $notGraded = New-CheckGrade -Status 'NOT RUN' -Covers 'not graded' -Detail 'not graded: see Warnings'
            $Run.IntakeGrade = $notGraded
            $Run.ProcessingGrade = $notGraded
            Add-EndingWarning -Run $Run -Item 'Warnings' -Value ('not whole, the checks could not be graded: {0}' -f (Get-ErrorMessage $_.Exception))
        }
    }
    return (Get-RunOutcome -Stopped $stopped -IntakeStatus $Run.IntakeGrade.Status -ProcessingStatus $Run.ProcessingGrade.Status)
}

function Complete-UnendedRun {
    # Ends a run that Complete-Run has not ended: one interrupted at any
    # point (no error stopped it, so this names the interruption), or one
    # whose ending failed. Always STOPPED's exit code. Where run.log already
    # holds an ending, this one follows it and is the one that holds.
    param([hashtable]$Run)
    if ($null -eq $Run.StopCause) {
        Set-RunStopped -Run $Run -Cause 'the run was interrupted (Ctrl+C, or its host stopping it)'
    }
    try {
        $null = Complete-Run -Run $Run
    } catch {
        if ($null -ne $script:DisplayShown) { Stop-Display -Run $Run }
        Write-ConsoleField 'Ending' ("the run could not be ended:`n{0}" -f (Get-ErrorMessage $_.Exception))
        Write-ConsoleStatusLine ('  RESULT: STOPPED - the run could not be ended (exit code {0})' -f $ExitCodes['STOPPED'])
    }
    return $ExitCodes['STOPPED']
}

function Test-ShellStaysOpen {
    # Whether a powershell.exe started with these arguments outlives the run,
    # so that it is not noctuary's to end: -NoExit before the script's name,
    # or no script or command given. -ProcessArguments: the process's
    # arguments, its program first. With no -NoExit they are read from the
    # left, as powershell.exe reads them, a slash standing for the dash
    # (Test-ShellStartedWith), and the first one not in $ShellStartArguments
    # (-File, -Command, a command given bare, a form not known) answers no.
    # Pure.
    param([string[]]$ProcessArguments, [string]$ScriptPath)
    if (Test-ShellStartedWith -ProcessArguments $ProcessArguments -ScriptPath $ScriptPath -SwitchName '-NoExit' -ShortestForm '-noe') { return $true }
    $position = 1
    while ($position -lt $ProcessArguments.Count) {
        $argument = $ProcessArguments[$position] -replace '^/', '-'
        if (-not $ShellStartArguments.ContainsKey($argument)) { return $false }
        $position += 1 + $ShellStartArguments[$argument]
    }
    return $true
}

function Set-InterruptedExitCode {
    # Gives an interrupted run's exit code to whoever reads it. 'exit' does
    # not: while PowerShell stops a script, the process still ends with 0.
    # SetShouldExit ends the process with the code given, a shell included,
    # so it is not called where the shell stays open, nor in a host other
    # than powershell.exe's own console (the ISE, an editor's), whose process
    # is never noctuary's to end; $LASTEXITCODE is set in every case. Only
    # FullLanguage allows these calls: a run interrupted before it is refused
    # for its language mode ends without them.
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '',
        Justification = 'Sets the exit code of a run already ending; there is nothing to confirm.')]
    param([int]$ExitCode, [string]$ScriptPath)
    $global:LASTEXITCODE = $ExitCode
    if ($ExecutionContext.SessionState.LanguageMode -ne 'FullLanguage') { return }
    if ($Host.Name -eq 'ConsoleHost' -and -not (Test-ShellStaysOpen -ProcessArguments ([System.Environment]::GetCommandLineArgs()) -ScriptPath $ScriptPath)) {
        $Host.SetShouldExit($ExitCode)
    }
}

function Get-TimelineCountText {
    # How many rows the timeline has, and how many with a match, from
    # $Run.RowCounts. Pure.
    param([hashtable]$Counts)
    return (Format-RowCount $Counts['Rows']) + '; with an indicator match: ' + (Format-Count $Counts['WithMatch'])
}

function Get-LevelCountText {
    # '<level> <rows>' for each level of criticality, 0 too, a text each. Pure.
    param([hashtable]$Counts)
    foreach ($level in $CriticalityLevels) { $level.Substring(2) + ' ' + (Format-Count ([int]$Counts['ByCriticality'][$level])) }
}

function Get-CountLine {
    # The lines of the run's counts, all six levels always. For a run that did
    # not stop; none where its later steps did not run (RowCounts $null). Pure.
    param([hashtable]$Run)
    $counts = $Run.RowCounts
    if ($null -eq $counts) { return }
    $levels = @(Get-LevelCountText -Counts $counts)
    'Timeline'.PadRight(15) + (Get-TimelineCountText -Counts $counts)
    Split-ConsoleText -First 'Criticality'.PadRight(15) -Next (' ' * 15) -Text ($levels -join ', ') -Whole $levels
    'Noise file'.PadRight(15) + (Format-RowCount $counts['Dropped'])
}

function Get-SheetSplitLine {
    # The lines on each output that goes on in further sheets of its workbook;
    # none where the rows were not counted, as Get-CountLine. Pure.
    param([hashtable]$Run)
    if ($null -eq $Run.RowCounts) { return }
    foreach ($split in $Run.OutputsSplitOverSheets) { Split-ConsoleText -First '  ' -Next '    ' -Text ('INFO: ' + $split) }
}

function Write-ConsoleCount {
    # The run's counts on the console, just before the result block, in every
    # mode (ADR 0003). Called where the run did not stop.
    param([hashtable]$Run)
    foreach ($line in (Get-CountLine -Run $Run)) { Write-ConsoleLine $line }
    foreach ($line in (Get-SheetSplitLine -Run $Run)) { Write-ConsoleStatusLine $line }
}

function Remove-WorkingFolder {
    # Removes the run's working folder, where it made one: called by
    # Complete-Run, which every ending goes through, and not a step, since no
    # step runs after a stop. Never throws: a failure is kept in
    # $Run.WorkingFolderNotRemoved, for the Warnings, and in run.log. The
    # folder is forgotten last, so that where an interruption cuts this
    # short, the ending that follows it removes what is left.
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '',
        Justification = 'The run''s own temporary folder; noctuary declares no -WhatIf (no ShouldProcess support).')]
    param([hashtable]$Run)
    if ($null -eq $Run.WorkingFolder) { return }
    $folder = $Run.WorkingFolder
    $extendedPath = ConvertTo-ExtendedLengthPath $folder
    try {
        if ([System.IO.Directory]::Exists($extendedPath)) { [System.IO.Directory]::Delete($extendedPath, $true) }
        $outcome = '{0}: removed' -f $folder
    } catch {
        $outcome = '{0}: could not be removed, and may hold copies of evidence: {1}' -f $folder, (Get-ErrorMessage $_.Exception)
        $Run.WorkingFolderNotRemoved = $outcome
    }
    try {
        Write-RunLogField 'Working folder' $outcome
    } catch {
        if ($null -ne $Run.WorkingFolderNotRemoved) { $Run.WorkingFolderNotRemoved = '{0} (run.log: {1})' -f $outcome, (Get-ErrorMessage $_.Exception) }
    }
    $Run.WorkingFolder = $null
}

function Remove-RunOutput {
    # Removes each of the analyser's output files of $Run.Outputs that is
    # there, and the folder of long values with all in it, counted as one: a
    # run that stops leaves none (ADR 0011). The tool output and
    # run.log are not in that list. Never throws: a file that cannot be
    # removed is named on the console and, where it takes it, in run.log.
    # Returns the number of files removed, those a failed walk removed itself
    # (marked Removed) among them, each counted once.
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '',
        Justification = 'The run''s own outputs; noctuary declares no -WhatIf (no ShouldProcess support).')]
    param([hashtable]$Run)
    $removed = 0
    foreach ($file in $Run.Outputs) {
        try {
            if ($file['Removed']) {
                $file['Removed'] = $false
                $removed++
                continue
            }
            if ($file['Form'] -ceq 'folder') {
                $extendedPath = ConvertTo-ExtendedLengthPath $file['Path']
                if (-not [System.IO.Directory]::Exists($extendedPath)) { continue }
                [System.IO.Directory]::Delete($extendedPath, $true)
                $removed++
                continue
            }
            if (-not [System.IO.File]::Exists($file['Path'])) { continue }
            [System.IO.File]::Delete($file['Path'])
            $removed++
        } catch {
            $problem = "{0}: could not be removed,`nand is no output of a whole run:`n{1}" -f $file['Path'], (Get-ErrorMessage $_.Exception)
            Write-EndingField -Run $Run -Label 'Output' -Value $problem
            try { Write-RunLogField 'Output' $problem } catch { $null = $_ }
        }
    }
    return $removed
}
#endregion FUNCTIONS: Exit

#region MAIN
# Dot-sourced (Pester): everything above, the files of functions and the
# knowledge tables are defined, and nothing below runs.
if ($MyInvocation.InvocationName -eq '.') {
    $FileList = Read-FileList -Folder $PSScriptRoot -ScriptSha256 (Get-FileSha256 -Path $PSCommandPath)
    $FunctionFiles = @(Read-FunctionFile -Folder $PSScriptRoot)
    foreach ($functionFile in $FunctionFiles) { . $functionFile }
    $CompiledHelpers += Read-SourceFile -Folder $PSScriptRoot
    $KnowledgeTables = Read-ScriptFile -Folder $PSScriptRoot -Name $KnowledgeFileName -What 'the knowledge file'
    . $KnowledgeTables
    foreach ($handHeld in $HandHeldTables.GetEnumerator()) {
        Set-Variable -Name $handHeld.Key -Value ([object[]]((Get-Variable -Name $handHeld.Key -ValueOnly) + $handHeld.Value))
    }
    return
}

$ErrorActionPreference = 'Stop'
# The run's own preferences, whatever the caller bound: a common parameter,
# typed or supplied by the caller's $PSDefaultParameterValues, is taken
# (Read-CommandLine), so it must change nothing the script calls.
$VerbosePreference = 'SilentlyContinue'
$DebugPreference = 'SilentlyContinue'
$WarningPreference = 'Continue'
$InformationPreference = 'SilentlyContinue'
Set-StrictMode -Version 2.0

$RunLogPath = $null   # run.log's path, once Open-RunLog has made it
# Read here: inside a step's script block, $PSBoundParameters would be
# the block's own.
$ScriptBoundParameters = $PSBoundParameters
$Run = New-RunState -ScriptPath $PSCommandPath
try {
    Invoke-RunStep 'checking the language mode' { Assert-FullLanguageMode }
    Invoke-RunStep 'reading the clock' { $Run.StartUtc = [DateTime]::UtcNow }
    Invoke-RunStep 'hashing the script' { $Run.ScriptSha256 = Get-FileSha256 -Path $Run.ScriptPath }
    # Up to the last file of functions, a step calls nothing that is not in this
    # file; nor does the run's end, so that a run can stop at any of them.
    Invoke-RunStep 'reading the file list' { $script:FileList = Read-FileList -Folder $PSScriptRoot -ScriptSha256 $Run.ScriptSha256 }
    Invoke-RunStep 'reading the functions' {
        $script:FunctionFiles = @(Read-FunctionFile -Folder $PSScriptRoot)
        $script:CompiledHelpers += Read-SourceFile -Folder $PSScriptRoot
    }
    # Here, not in the step: a step's script block has a scope of its own.
    foreach ($functionFile in $FunctionFiles) { . $functionFile }
    Invoke-RunStep 'reading the knowledge file' {
        $script:KnowledgeTables = Read-ScriptFile -Folder $PSScriptRoot -Name $KnowledgeFileName -What 'the knowledge file'
    }
    . $KnowledgeTables
    foreach ($handHeld in $HandHeldTables.GetEnumerator()) {
        Set-Variable -Name $handHeld.Key -Value ([object[]]((Get-Variable -Name $handHeld.Key -ValueOnly) + $handHeld.Value))
    }
    Invoke-RunStep 'reading the rules file' { Invoke-RulesFileReading -Run $Run }
    Invoke-RunStep 'checking the tables' {
        Assert-TableShape -LeftOut (@(Get-KnowledgeTableName) + $RulesFileTables)
        Assert-TableReference
    }
    Invoke-RunStep 'reading the command line' { Read-CommandLine -Run $Run -BoundParameters $ScriptBoundParameters }
    Invoke-RunStep 'checking the date window' {
        # A prompted run's was checked as it was answered.
        if (-not $Run.Prompted) { $Run.DateWindow = New-DateWindow -StartText $Run.Arguments['StartUtc'] -EndText $Run.Arguments['EndUtc'] }
    }
    Invoke-RunStep 'checking the index limit' { $Run.IndexLimit = ConvertTo-IndexLimit -Given $Run.Arguments['IndexLimit'] }
    Invoke-RunStep 'checking the tools arguments' { Read-ToolArgument -Run $Run }
    Invoke-RunStep 'compiling the helpers' {
        # A prompted run has compiled one of them already, before its questions.
        $compiledBefore = @($Run.CompiledHelpers | ForEach-Object { $_.Names })
        $Run.CompiledHelpers += Initialize-CompiledHelper -Helpers @($CompiledHelpers | Where-Object { $_['Name'] -notin $compiledBefore })
        Enable-ControlCCancelling -Run $Run
    }
    Invoke-RunStep 'checking where the input leads' { Assert-InputLocation -InputPath $Run.InputFullPath }
    Invoke-RunStep 'choosing the output parent' { $Run.OutputParent = Get-OutputParent -Run $Run }
    Invoke-RunStep 'creating the run folder' { $Run.Folder = New-RunFolder -OutputParent $Run.OutputParent -StartUtc $Run.StartUtc }
    # After the last step that can refuse a value given on the command line: such
    # a run says why on the console and never opens the display.
    Invoke-RunStep 'choosing how the run is shown' {
        # A prompted run's was chosen, and its display started, before its
        # first question.
        if (-not $Run.Prompted) {
            Set-DisplayChoice -Run $Run
            if ($null -eq $Run.LineModeCause) { Start-Display -Run $Run }
        }
    }
    Invoke-RunStep 'clearing QuickEdit' {
        # A prompted run's was cleared after its last answer.
        if (-not $Run.Prompted) { Disable-QuickEdit -Run $Run }
    }
    Invoke-RunStep 'opening the run log' { Open-RunLog -Path (Join-Path $Run.Folder $RunLogFileName) }
    Invoke-RunStep 'writing the run record' { Write-RunRecord -Run $Run }
    # Stage 3: 3-indicators/case-and-order
    Invoke-RunStep 'copying the case indicator file' { Copy-CaseIndicatorFile -Run $Run }
    Invoke-RunStep 'recording the helpers' { Write-CompiledHelperRecord -Records $Run.CompiledHelpers }
    Invoke-RunStep 'unwrapping the input' { Invoke-Unwrapping -Run $Run }
    Invoke-RunStep 'listing the input' {
        $Run.Intake = Read-InputListing -InputPath $Run.InputFullPath -IndexLimit $Run.IndexLimit -Unwrapped $Run.UnwrappedFiles
        $Run.NotReadPath = Join-Path $Run.Folder $NotReadFileName
        Write-NotReadFile -Path $Run.NotReadPath -Rows $Run.Intake.NotRead
        Write-IntakeRecord -Intake $Run.Intake -IndexLimit $Run.IndexLimit
    }
    # Before the tools: only a tool that reads a file of the input is needed.
    Invoke-RunStep 'choosing the files to read' { Invoke-FileChoice -Run $Run }
    # Before the input is checked: hashing a large zip takes minutes, and a
    # missing tool stops the run, or is asked about, before them (ADR 0009).
    Invoke-RunStep 'finding the tools' { Find-RunTool -Run $Run -Files $Run.FilesToRead }
    # On a mismatch no step below runs but the grading and the last
    # (Invoke-RunStep), and the run ends FAIL.
    Invoke-RunStep 'checking the input' { Invoke-IntakeCheck -Run $Run }
    Invoke-RunStep 'staging the files' { Invoke-Staging -Run $Run }
    Invoke-RunStep 'reading the hives' { Invoke-HiveReading -Run $Run }
    # At once: they rest on the hives alone, and the display shows them.
    Invoke-RunStep 'stating the host facts' {
        $Run.HostFacts = Get-HostFactSet -Readings $Run.HiveReadings -Records $Run.HiveRecords -LogHostName ([string]$Run.IntakeCheck['CollectorHost'])
        # Stage 2 looks tables up by it.
        $Run.HostFacts['Release'] = Get-ReadableReleaseName -Release $Run.HostFacts.Facts['Host release'].Data
        Write-HostFactRecord -HostFacts $Run.HostFacts
    }
    # After the hives, whose reading gives the caches its rows are held against.
    Invoke-RunStep 'reading the ShimCaches' { Invoke-ShimCacheReading -Run $Run }
    Invoke-RunStep 'reading the Amcache hives' { Invoke-AmcacheReading -Run $Run }
    Invoke-RunStep 'reading the Prefetch files' { Invoke-PrefetchReading -Run $Run }
    Invoke-RunStep 'reading the RecentFileCache files' { Invoke-RecentFileCacheReading -Run $Run }
    Invoke-RunStep 'reading the SRUM databases' { Invoke-SrumReading -Run $Run }
    Invoke-RunStep 'reading the event logs' { Invoke-EventLogReading -Run $Run }
    Invoke-RunStep 'judging the processing' { Invoke-ProcessingCheck -Run $Run }

    # Stage 2, from records to the timeline: an anchor a piece, in the
    # order the steps run. A piece with no step is called by the ones after it.
    # Stage 2: 2-row-values/reading
    Invoke-RunStep 'giving the records their kinds' { Invoke-RecordKind -Run $Run }

    # Stage 2: 2-joins/clock
    Invoke-RunStep 'reading the host''s clock' { Invoke-HostClock -Run $Run }

    # Stage 2: 2-joins/pairing (no step)

    # Stage 2: 2-joins/engine
    Invoke-RunStep 'joining the records' { Invoke-RecordJoin -Run $Run }
    Invoke-RunStep 'setting the uses beside the runs' { Invoke-UseJoin -Run $Run }

    # Stage 2: 2-joins/rows
    Invoke-RunStep 'making the rows' { Invoke-ActionRow -Run $Run }

    # Stage 2: 2-taken-in
    Invoke-RunStep 'taking in records' { Invoke-TakenInRow -Run $Run }

    # Last of the rows: every other one, of any time, has to be known.
    Invoke-RunStep 'finding the programs no row names' { Invoke-UnnamedProgram -Run $Run }

    # The date window, once every row is whole
    Invoke-RunStep 'applying the date window' { Invoke-RowDateWindow -Run $Run }

    # Stage 2: 2-cross-references
    Invoke-RunStep 'taking values from other actions' { Invoke-CrossReference -Run $Run }
    Invoke-RunStep 'taking accounts from SRUM' { Invoke-SrumAccount -Run $Run }
    Invoke-RunStep 'taking values of the programs'' files' { Invoke-FileValue -Run $Run }

    # Stage 2: 2-host
    Invoke-RunStep 'naming the hosts' { Invoke-RowHost -Run $Run }

    # Stage 2: 2-logon-sessions/sessions
    Invoke-RunStep 'finding the logon sessions' { Invoke-LogonSession -Run $Run }

    # Stage 2: 2-logon-sessions/accounts
    Invoke-RunStep 'attributing to the accounts the records name' { Invoke-RowAccount -Run $Run }

    # Change d-panes, once the accounts have their names
    Invoke-RunStep 'counting the days with a logon' { Invoke-LogonDay -Run $Run }

    # Stage 2: 2-active-windows/windows
    Invoke-RunStep 'finding the active windows' { Invoke-ActiveWindow -Run $Run }

    # Stage 3: 3-refused-logons, once the hosts, the accounts and the running
    # periods are known, and before the steps that walk every row
    Invoke-RunStep 'folding the refused logons' { Invoke-RefusedLogonRun -Run $Run }

    # Stage 2: 2-joins/rows, once no later step takes a row out or folds one
    Invoke-RunStep 'accounting for the records' { Invoke-RecordAccount -Run $Run }

    # Stage 3: 3-indicators/match
    Invoke-RunStep 'testing the indicators' { Invoke-IndicatorTest -Run $Run }
    Invoke-RunStep 'testing the case indicators on the programs' { Invoke-ProgramIndicator -Run $Run }

    # Stage 2: 2-correlator
    Invoke-RunStep 'testing conditions over several actions' { Invoke-ConditionGroup -Run $Run }

    # Stage 3: 3-indicators/case-and-order
    Invoke-RunStep 'putting the matches in order' { Invoke-MatchOrder -Run $Run }

    # Stage 3: 3-techniques, after the conditions, which carry techniques of
    # their own
    Invoke-RunStep 'giving the rows their techniques' { Invoke-RowTechnique -Run $Run }

    # Stage 3: 3-criticality
    Invoke-RunStep 'rating the rows' { Invoke-RowCriticality -Run $Run }

    # Stage 3: 3-noise
    Invoke-RunStep 'dropping the noise' { Invoke-NoiseRule -Run $Run }

    # Stage 2: 2-active-windows/attribution
    Invoke-RunStep 'attributing by active window' { Invoke-WindowAttribution -Run $Run }

    # Stage 2: 2-joins/clock, once every other caveat on a row's time is there
    Invoke-RunStep 'finding the rows from before the clock was set back' { Invoke-SetBackCaveat -Run $Run }

    # Stage 2: 5-csv
    Invoke-RunStep 'counting the rows' { Invoke-RowCount -Run $Run }
    # Stage 3: 5-csv/one-walk, 5-jsonlines
    Invoke-RunStep 'writing the timeline and the noise file' { Invoke-TimelineOutput -Run $Run }

    # Stage 2: 2-row-values/order (no step)

    # Stage 2: 2-descriptors (no step)

    # Stage 3: 4-accounts
    Invoke-RunStep 'writing the accounts output' { Invoke-AccountsOutput -Run $Run }
    Invoke-RunStep 'writing the programs output' { Invoke-ProgramsOutput -Run $Run }

    # The files of long values, as late as the grades allow
    Invoke-RunStep 'checking the value files' { Invoke-ValueFileCheck -Run $Run }

    # After every step above that a Warnings entry comes from, 'stating the
    # host facts' among them, since it reads them once;
    # before any output that gives the grades. It runs after a mismatch too.
    Invoke-RunStep 'grading the checks' -EndsRun { Invoke-CheckGrading -Run $Run }

    # Stage 3: 5-overview
    Invoke-RunStep 'writing the overview' { Invoke-OverviewOutput -Run $Run }
    Invoke-RunStep 'writing the workbooks' { Invoke-WorkbookOutput -Run $Run }

    Invoke-RunStep 'ending the run' -EndsRun { $Run.ExitCode = Complete-Run -Run $Run }
} catch {
    # Every way out of the steps, an unexpected error included, stops the run.
    # A Ctrl+C at a question could arrive here first, as the error of the
    # read it cut short; it is left to the finally, since 'exit' would lose
    # its code. By name, not type, to run in any language mode.
    if ($null -ne $Run.Progress.Stop -and $Run.Progress.Stop.IsCancellationRequested) {
        # A Ctrl+C whose cancelled .NET call came back before PowerShell's own
        # stop, which follows at once and would cut an ending begun here short:
        # it is waited for, and takes the run to the finally. Without it the
        # finally ends the run the same.
        Start-Sleep -Seconds $StopWaitSeconds
    } elseif ($_.CategoryInfo.Reason -ne 'PipelineStoppedException') {
        Set-RunStopped -Run $Run -Cause (Get-ErrorMessage $_.Exception) -ScriptLine $_.InvocationInfo.ScriptLineNumber -ScriptName $_.InvocationInfo.ScriptName
        $Run.ExitCode = Complete-Run -Run $Run
    }
} finally {
    # A Ctrl+C, or the host stopping the script, skips the catch and all that
    # follows this block: only this runs. No exit code by now means the run
    # was interrupted, or its ending failed: STOPPED either way. The code is
    # set first, so that a second interruption finds it set.
    if ($null -eq $Run.ExitCode) {
        Set-InterruptedExitCode -ExitCode $ExitCodes['STOPPED'] -ScriptPath $Run.ScriptPath
        $Run.ExitCode = Complete-UnendedRun -Run $Run
        Wait-ClosingPrompt -ScriptPath $Run.ScriptPath -ExitCode $Run.ExitCode
        exit $Run.ExitCode
    }
}

# Every other run's exit. 'exit' at script scope, not [Environment]::Exit:
# under 'powershell.exe -File' it becomes the process's exit code, it works
# in every language mode, and it never closes the shell of someone who ran
# the script from a prompt.
Wait-ClosingPrompt -ScriptPath $Run.ScriptPath -ExitCode $Run.ExitCode
exit $Run.ExitCode
#endregion MAIN
