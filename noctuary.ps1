# SPDX-License-Identifier: 0BSD
# Copyright (C) 2026 by outis
#Requires -Version 5.1

<#
.SYNOPSIS
    noctuary 2.0.0-dev: the triage analyser's command line, input listing,
    intake check, tool runs and verdict. It writes no timeline yet.
.DESCRIPTION
    A run checks that PowerShell runs in FullLanguage mode and that each
    of the script's tables has its shape, reads its command line and the
    date window or asks for them, compiles its helpers, checks where the
    input and the output parent lead, creates the run folder
    noctuary_<yyyyMMddTHHmmss>Z in the output parent, writes run.log there
    (what ran, the knowledge it carries, when, by whom, where and on what),
    lists the input, recognising a Velociraptor Windows.Triage.Targets
    collection (zipped, split over zip parts, or extracted) or else reading
    it by the loose fallback, writes not-read.csv, checks a zip, or a split
    zip's parts read in order as one, against the SHA-256 in its
    collector's log (the zip's name with .log for .zip, in its folder),
    chooses the files it reads (event logs; the SYSTEM, SOFTWARE and
    SECURITY hives with their transaction logs), finds the tools those need
    and records them, stages the files, and ends with an exit code.

    A zip that does not match the hash its collector's log gives is not
    analysed: the steps after the check do not run, and the run ends FAIL.
    An input with no such hash (no log, a log without exactly one hash line
    in the collector's form, a log that cannot be read, an extracted
    collection, loose files) is unverified, "no reference hash", and is not
    hashed; run.log says why and names it by path, size and times.

    A file on disk is read where it is. A zip's entries are extracted into
    a working folder in %TEMP%, removed as the run ends, each checked
    against its CRC-32 in the zip unless the zip matched its reference hash;
    an upload the collector stored by ranges is laid out there. A file that
    fails a check, or that the collector padded, is not read: run.log and
    not-read.csv name it. A file the collection holds only a part of is
    read, and named.

    The tools are run, what they write is kept in the run folder, and
    run.log judges each file by it. Not in this build: a timeline or any
    other output.

    The verdict is the worse of two checks. Intake: PASS where a zip matches
    its reference hash, WARN where the input has none, the check was skipped
    or loose files were read from beside the zip, FAIL on a mismatch.
    Processing: PASS where every record of each event log was written out and
    RECmd reported no damage in a hive, WARN where a file was read in part or
    a tool gone without, FAIL otherwise. It says nothing of what the input
    lacks: the Warnings, before the result, name that, with each file or
    check that is no PASS. The console and run.log end with the same Warnings
    and result.

    A prompted run is one given no parameter bar -JsonLines and -NoCsv. It
    asks for the input (a path, in double quotes or not) and the date
    window, and asks again after an answer it does not accept. An input
    refused for where it is or what it holds ends the run and is not asked
    for again. Later it asks only where a tool the input needs is missing
    (a folder to look in, stop, or go on without it: its files are not
    read, and processing is WARN) and where the working folder's or the
    run folder's volume has little free space (go on, or stop). run.log
    holds each question, and each answer as typed. Any other parameter
    makes the run unprompted: it never prompts and needs -InputPath.

    While the run works, QuickEdit is off in its own console window, so
    that a click there cannot pause it; it is as it was found while a
    question waits and once the work has ended. It is left alone where
    the input or output is redirected. run.log names each change.

    Where its window would close as the run ends (started from Explorer),
    the run holds it open, however it ended: Ctrl+C or closing the window
    finishes it, no other key does, and the exit code stays the run's own.
    That is judged so: a visible console window with powershell.exe as its
    only process, started with this script on its command line, without
    -NonInteractive, and ending with it. A run in a language mode other
    than FullLanguage, or one PowerShell refuses to load, does not hold its
    window.

    Every value is taken as text and checked by the script. A refusal
    declines the run before any analysis and exits 3 (STOPPED), naming
    what was refused; nothing is written:
      - an argument noctuary does not take (-Ods and -LineMode among them
        in this release), or a second bare argument;
      - -NoCsv without -JsonLines (no output format left);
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

    A run that stops before its run folder exists (a refusal, the language
    mode, a table not in its shape) says why on the console alone; once the
    folder exists, run.log names where it stopped.

    Exit codes: 0 PASS, 1 WARN, 2 FAIL, 3 STOPPED (a refusal among its
    causes). Exit 1 with no run folder means PowerShell refused the call
    before the script ran: a switch given a value (-JsonLines:yes), a
    parameter given twice, an ambiguous prefix (-In), or a parameter with
    no value at the end of the line. Typed at a prompt, such a call sets
    no exit code: $? is False.

    A run interrupted by Ctrl+C, or by its host stopping it, is STOPPED:
    its console and run.log say so, and its PowerShell process ends at once
    with exit code 3, whatever its -Command had still to run. A shell that
    stays open (a prompt, -NoExit) is left open, its $LASTEXITCODE 3; a
    prompt started without -NoExit and with an argument in a form
    $ShellStartArguments (CONFIG) does not list is closed. An interruption
    before the run's first step, while PowerShell still loads the script, or
    after its last line, just before it exits, can leave exit code 0: before
    the first step nothing is printed and there is no run folder; after the
    last line the console and run.log hold the run's outcome.

    Dot-sourced (as Pester does), the script defines its tables and
    functions and runs nothing.
.PARAMETER InputPath
    The input: a collection's zip, the folder of a split zip's parts, an
    extracted collection's folder, a folder holding one of these at its top
    or one level down, or a loose file. Taken literally, never as a
    wildcard. Position 0; every other parameter is given by name.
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
    A folder holding the tools (EvtxECmd, RECmd), each in the folder or
    in a folder one or two levels down; used alone, in place of PATH.
.PARAMETER IndexLimit
    The most files and folders the loose fallback indexes: a whole number
    of at least 100000 (the default).
.PARAMETER IndicatorPath
    A case indicator file: UTF-8, one literal value per line (a file name,
    an address, an account; no file hashes), blank lines and lines starting
    with # skipped. Never prompted for.
.PARAMETER JsonLines
    Also write the outputs in the JSON Lines form.
.PARAMETER NoCsv
    Write no CSV; refused unless -JsonLines is given.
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
[Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseDeclaredVarsMoreThanAssignments', 'KnowledgeGaps',
    Justification = 'The table shape check reads $KnowledgeGaps through Get-Variable, by name.')]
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
    [switch]$JsonLines,
    [switch]$NoCsv,
    [string]$WithoutTool,
    [switch]$SkipIntakeCheck,
    # Every other argument lands here and is refused.
    [Parameter(ValueFromRemainingArguments = $true)]
    [object[]]$UnknownArgument
)

#region CONFIG
$NoctuaryVersion = '2.0.0-dev'

# The run's outcomes and their exit codes. The codes also rank the checks'
# statuses, PASS < WARN < FAIL: the worst status is the one with the
# highest code (Get-RunOutcome).
$ExitCodes = @{ PASS = 0; WARN = 1; FAIL = 2; STOPPED = 3 }
# The console's colour for each status word; NOT RUN has none.
$StatusColours = @{ PASS = 'Green'; WARN = 'Yellow'; FAIL = 'Red'; STOPPED = 'Red'; INFO = 'Cyan' }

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
# checked at load). Every table in the KNOWLEDGE region needs one here.
#   Form   - 'hashtable' (the table is one hashtable) or 'rows' (an array
#            of hashtables, each a row)
#   Fields - each field the table or each row must hold, and its type:
#            'string', 'string-or-null', 'integer' or 'boolean'. No other
#            field is allowed.
# $ExitCodes has no shape: the exit path reads it to report this check's
# failure, so its Pester tests check it instead.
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
    # Change 1-tools
    ToolTable = @{
        Form   = 'rows'
        Fields = @{ Name = 'string'; ProgramFile = 'string'; LibraryFile = 'string'; Reads = 'string' }
    }
    ToolEnvironment = @{
        Form   = 'hashtable'
        Fields = @{
            'Exceptionless__Enabled' = 'string'; 'Exceptionless:Enabled' = 'string-or-null'
            'DOTNET_SYSTEM_GLOBALIZATION_INVARIANT' = 'string'
        }
    }
    # Change 1-intake-forms.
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
        Fields = @{ Name = 'string'; Source = 'string' }
    }
    # Change 1-staging
    FilesToReadRules = @{
        Form   = 'rows'
        Fields = @{ Kind = 'string'; HostFolder = 'string'; NamePattern = 'string' }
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
    # Change 1-recmd
    HiveBatchEntries = @{
        Form   = 'rows'
        Fields = @{ HiveType = 'string'; Fact = 'string'; KeyPath = 'string'; ValueName = 'string-or-null' }
    }
    HiveConsoleLines = @{
        Form   = 'rows'
        Fields = @{ Shows = 'string'; Pattern = 'string'; Reading = 'string-or-null'; Caveat = 'string-or-null' }
    }
    HiveValueSources = @{
        Form   = 'hashtable'
        Fields = @{ HiveFile = 'string'; Logs = 'string'; BeforeLogs = 'string'; WithoutLogs = 'string'; NotDetermined = 'string' }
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
    # Change 1-host-facts
    HostRoles = @{
        Form   = 'hashtable'
        Fields = @{ WinNT = 'string'; LanmanNT = 'string'; ServerNT = 'string' }
    }
    # Change 1-verdict
    StatusColours = @{
        Form   = 'hashtable'
        Fields = @{ PASS = 'string'; WARN = 'string'; FAIL = 'string'; STOPPED = 'string'; INFO = 'string' }
    }
}

# Change 1-tools: the tools 2.0.0 runs (ADR 0009), one row a tool.
#   Name        - the tool's name, as -WithoutTool takes it and the run log
#                 gives it
#   ProgramFile - the file a run starts, looked for in each folder
#   LibraryFile - the program library of the tool's .NET build beside it;
#                 hashed and its signature read with the program file
#   Reads       - the kind of input file it reads: an input holding none
#                 does not need the tool
# The file names: the knowledge base at 1c513dcc, the files of one install
# of each tool's .NET 10 build (run: RECmd 2026.11.0; EvtxECmd 2026.11.0,
# carried to 2026.12.0, extrapolated). The .NET Framework 4.7.2 builds are
# one program file each, with no library (inferred, the vendor's zips of
# EvtxECmd 2026.12.0 and RECmd 2026.11.0).
$ToolTable = @(
    @{ Name = 'EvtxECmd'; ProgramFile = 'EvtxECmd.exe'; LibraryFile = 'EvtxECmd.dll'; Reads = 'event logs' }
    @{ Name = 'RECmd'; ProgramFile = 'RECmd.exe'; LibraryFile = 'RECmd.dll'; Reads = 'registry hives' }
)

# Each tool process's own environment (ADR 0009), on top of noctuary's own:
# each variable set to its value, or removed where the value is $null.
# - Exceptionless__Enabled=false turns off the tools' error reporting client
#   (the knowledge base at 1c513dcc: EvtxECmd inferred from its code and run
#   with no network row, 2026.11.0 carried to 2026.12.0, extrapolated; RECmd
#   2026.11.0 inferred from its code; the name matched case-sensitively, the
#   value read by Boolean.TryParse; whether outputs differ with it is an
#   open question, and the .NET Framework 4.7.2 builds' behaviour with it is
#   not shown).
# - Exceptionless:Enabled is removed: the client reads that name first and
#   the one above only where no variable has that exact name, so one left in
#   noctuary's environment would mask ours (the knowledge base at
#   1c513dcc: EvtxECmd 2026.11.0's code read with its Exceptionless
#   6.2.0's, inferred; for RECmd, which carries the same client version,
#   the order is not stated, and removing the name is a precaution).
# - DOTNET_SYSTEM_GLOBALIZATION_INVARIANT=1, .NET's invariant globalisation
#   mode: what the tools write does not depend on the analysis machine's
#   culture (the knowledge base at 1c513dcc, inferred from runs under en-US,
#   fi-FI and th-TH, EvtxECmd 2026.12.0 and RECmd 2026.11.0, .NET 10.0.16,
#   no --dt; RECmd's RegFileTime text keeps a form of its own there).
$ToolEnvironment = @{
    'Exceptionless__Enabled'                = 'false'
    'Exceptionless:Enabled'                 = $null
    'DOTNET_SYSTEM_GLOBALIZATION_INVARIANT' = '1'
}

# The tools' vendor, as the subject of their Authenticode signer's
# certificate names it (the knowledge base at 1c513dcc, run: the program file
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
    @{ Name = 'JsonLines'; Value = 'switch'; Run = 'keeps-prompted'; Format = 'other-format'; CheckedBy = '1-command-line' }
    @{ Name = 'NoCsv'; Value = 'switch'; Run = 'keeps-prompted'; Format = 'no-csv'; CheckedBy = '1-command-line' }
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
# the start plus the earliest offset to the end plus the latest. Provisional:
# ADR 0004's UTC-12:00 to UTC+14:00. Whether any time 2.0.0 reads is of
# unknown zone, and so the margin's size, waits for stage 1P's answer.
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
# The run folder's list of what was found and not read, and its columns
# (ADR 0011, "Names").
$NotReadFileName = 'not-read.csv'
$NotReadColumns = @('Path in input', 'Source path', 'Artefact', 'Reason')
# A zip part's name: the zip's name, a dot and a three-digit number from
# 001 (GLOSSARY.md, "Split zip"). Reading a folder of zip parts as one
# split zip is noctuary's own rule, for a zip split by hand: Velociraptor's
# offline collector writes one zip a collection (the knowledge base at
# 1c513dcc, inferred, the code of 0.77.5); of latro it is not held.
$ZipPartNamePattern = '^(?<zip>.+\.zip)\.(?<number>[0-9]{3})$'

# Change 1-intake-verify. The line of a Velociraptor offline collector's
# log that gives its zip's SHA-256 (the knowledge base at 1c513dcc: the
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
# A zip is hashed in pieces of this many bytes (4 MiB): never held whole in
# memory, and a stop of the run is acted on between two pieces.
$HashPieceBytes = 4194304
# A file is copied in pieces of this many bytes (1 MiB), for the same reasons.
$CopyPieceBytes = 1048576

# Change 1-staging.
# The files a run reads: the event logs, and the hives the host facts come
# from with their transaction logs. One row a rule:
#   Kind        - the kind of input file, as $ToolTable's Reads names it
#   HostFolder  - in a collection, the folder the file's host path must be
#                 in, below its drive letter, letter case aside; a loose
#                 file is chosen by its name alone
#   NamePattern - the file's name, a regular expression, letter case aside;
#                 a hive's names itself 'hive', its log's ending 'log'
# The places (the knowledge base at 1c513dcc): the event logs', what the
# collector's rules take, inferred from them; the hives', run, ten
# collections of 0.77.3. EvtxECmd takes *.evtx only (inferred, its code);
# RECmd a hive's name with .LOG, .LOG1 or .LOG2 (inferred, its code).
$FilesToReadRules = @(
    @{ Kind = 'event logs'; HostFolder = 'Windows\System32\winevt\Logs'; NamePattern = '\.evtx$' }
    @{ Kind = 'event logs'; HostFolder = 'Windows.old\Windows\System32\winevt\Logs'; NamePattern = '\.evtx$' }
    @{ Kind = 'registry hives'; HostFolder = 'Windows\System32\config'; NamePattern = '^(?<hive>SYSTEM|SOFTWARE|SECURITY)(?<log>\.LOG[12]?)?$' }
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
$ClosingLine = 'The run is over. Close this window or press Ctrl+C to finish.'

# Change 1-tool-output.
# The keys of each JSON line the tools write, as tested (ADR 0009, "The
# output's form"; ADR 0010): a line with another key, without one that is
# always there, or with a value of another type is not read, and fails its
# file. One row a key:
#   Tool   - the tool's name, as $ToolTable gives it
#   Key    - the key, letter case included
#   Type   - 'text', 'text-or-null', 'number' (whole) or 'true-or-false'
#   Always - whether every line holds it
# EvtxECmd's plain JSON, with --rr (the knowledge base at 1c513dcc: read
# from the code of 2026.11.0, inferred): a key whose value is null is left
# out, none is written as null. 2026.12.0 takes a later version of the
# library that writes the JSON, not read; over one collection's 146 logs,
# with 2026.11.0's maps, both wrote the same 55,851 lines but for 4
# (inferred, a run of each; no damaged log compared). RECmd's
# batch JSON (run, 2026.11.0): the same 15 keys in every line, a null written
# as null; whether a line can hold another or lack one is an open question.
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
)

# Change 1-recmd.
# noctuary's own batch file for RECmd: the registry values the host facts
# need, one row an entry, written into the run folder.
#   HiveType  - the hive it applies to; RECmd takes a hive's type from the
#               file name the hive's own header holds, not from the file's
#   Fact      - what it is read for, in each row's Description and Category
#   KeyPath   - the key below the hive's root; * stands for any characters
#               within one key name, and alone for the root key itself
#   ValueName - the value, letter case aside; $null for every value of the
#               key, or one row for the key itself where it has none
# No two entries may select the same value: each would give its own row.
# CurrentControlSet is not resolved in a hive file, so every control set is
# read, and Select says which was current.
# The entries $HiveReadFact names are the evidence that a hive was read: its
# root key is there whatever else is, and RECmd prints no line that says so.
# What an entry selects and gives: the knowledge base at 1c513dcc, inferred
# from the code of 2026.11.0 and from runs of it; the keys and what they
# hold: the same, run or inferred, mostly Windows 10 and 11 and Windows
# Server 2022.
$HiveReadFact = 'hive read'
$HiveBatchEntries = @(
    @{ HiveType = 'System'; Fact = $HiveReadFact; KeyPath = '*'; ValueName = $null }
    @{ HiveType = 'Software'; Fact = $HiveReadFact; KeyPath = '*'; ValueName = $null }
    @{ HiveType = 'Security'; Fact = $HiveReadFact; KeyPath = '*'; ValueName = $null }
    @{ HiveType = 'System'; Fact = 'control set'; KeyPath = 'Select'; ValueName = 'Current' }
    @{ HiveType = 'System'; Fact = 'zone'; KeyPath = 'ControlSet00*\Control\TimeZoneInformation'; ValueName = $null }
    @{ HiveType = 'Software'; Fact = 'zone'; KeyPath = 'Microsoft\Windows NT\CurrentVersion\Time Zones\*'; ValueName = 'TZI' }
    @{ HiveType = 'Software'; Fact = 'zone'; KeyPath = 'Microsoft\Windows NT\CurrentVersion\Time Zones\*\Dynamic DST'; ValueName = $null }
    @{ HiveType = 'System'; Fact = 'name'; KeyPath = 'ControlSet00*\Control\ComputerName\ComputerName'; ValueName = 'ComputerName' }
    @{ HiveType = 'System'; Fact = 'name'; KeyPath = 'ControlSet00*\Services\Tcpip\Parameters'; ValueName = 'Hostname' }
    @{ HiveType = 'System'; Fact = 'name'; KeyPath = 'ControlSet00*\Services\Tcpip\Parameters'; ValueName = 'NV Hostname' }
    @{ HiveType = 'Software'; Fact = 'release'; KeyPath = 'Microsoft\Windows NT\CurrentVersion'; ValueName = 'CurrentBuild' }
    @{ HiveType = 'Software'; Fact = 'release'; KeyPath = 'Microsoft\Windows NT\CurrentVersion'; ValueName = 'UBR' }
    @{ HiveType = 'Software'; Fact = 'release'; KeyPath = 'Microsoft\Windows NT\CurrentVersion'; ValueName = 'DisplayVersion' }
    @{ HiveType = 'Software'; Fact = 'release'; KeyPath = 'Microsoft\Windows NT\CurrentVersion'; ValueName = 'ReleaseId' }
    @{ HiveType = 'Software'; Fact = 'release'; KeyPath = 'Microsoft\Windows NT\CurrentVersion'; ValueName = 'EditionID' }
    @{ HiveType = 'Software'; Fact = 'release'; KeyPath = 'Microsoft\Windows NT\CurrentVersion'; ValueName = 'ProductName' }
    @{ HiveType = 'System'; Fact = 'release'; KeyPath = 'ControlSet00*\Control\ProductOptions'; ValueName = 'ProductType' }
    @{ HiveType = 'System'; Fact = 'domain'; KeyPath = 'ControlSet00*\Services\Tcpip\Parameters'; ValueName = 'Domain' }
    @{ HiveType = 'System'; Fact = 'domain'; KeyPath = 'ControlSet00*\Services\Tcpip\Parameters'; ValueName = 'NV Domain' }
    @{ HiveType = 'Security'; Fact = 'domain'; KeyPath = 'Policy\PolPrDmS'; ValueName = $null }
    @{ HiveType = 'Security'; Fact = 'domain'; KeyPath = 'Policy\PolPrDmN'; ValueName = $null }
    @{ HiveType = 'Security'; Fact = 'domain'; KeyPath = 'Policy\PolDnDDN'; ValueName = $null }
    @{ HiveType = 'Security'; Fact = 'domain'; KeyPath = 'Policy\PolDnTrN'; ValueName = $null }
    @{ HiveType = 'System'; Fact = 'addresses'; KeyPath = 'ControlSet00*\Services\Tcpip\Parameters\Interfaces\*'; ValueName = 'EnableDHCP' }
    @{ HiveType = 'System'; Fact = 'addresses'; KeyPath = 'ControlSet00*\Services\Tcpip\Parameters\Interfaces\*'; ValueName = 'IPAddress' }
    @{ HiveType = 'System'; Fact = 'addresses'; KeyPath = 'ControlSet00*\Services\Tcpip\Parameters\Interfaces\*'; ValueName = 'DhcpIPAddress' }
    @{ HiveType = 'System'; Fact = 'addresses'; KeyPath = 'ControlSet00*\Services\Tcpip\Parameters\Interfaces\*'; ValueName = 'DhcpServer' }
    @{ HiveType = 'System'; Fact = 'addresses'; KeyPath = 'ControlSet00*\Services\Tcpip\Parameters\Interfaces\*'; ValueName = 'LeaseObtainedTime' }
    @{ HiveType = 'System'; Fact = 'addresses'; KeyPath = 'ControlSet00*\Control\Nsi\{eb004a00-9b1a-11d4-9123-0050047759bc}\7'; ValueName = $null }
    @{ HiveType = 'System'; Fact = 'addresses'; KeyPath = 'ControlSet00*\Control\Nsi\{eb004a00-9b1a-11d4-9123-0050047759bc}\10'; ValueName = $null }
    @{ HiveType = 'System'; Fact = 'Entra ID join'; KeyPath = 'ControlSet00*\Control\CloudDomainJoin\JoinInfo\*'; ValueName = $null }
    @{ HiveType = 'System'; Fact = 'Entra ID join'; KeyPath = 'ControlSet00*\Control\CloudDomainJoin\TenantInfo\*'; ValueName = $null }
)

# RECmd's console lines a hive's reading is judged by (the knowledge base at
# 1c513dcc: the texts run or inferred from the code, 2026.11.0). Matched with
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
# Data after the hive (one of ten collections had it, run): where the bytes
# RECmd counted are not the length the hive's header gives, it says so too
# (Hive length ..., run on a cut hive), which is not here. The two lines
# without that one show that the lengths agree, not that every bin was read
# (inferred). It checks that only with --recover true (Get-HiveArgument).
$HiveConsoleLines = @(
    @{ Shows = 'processing'; Pattern = '^Processing hive '; Reading = $null; Caveat = $null }
    @{ Shows = 'counts'; Pattern = '^Found (?<rows>[0-9,]+) key/value pairs? across (?<hives>[0-9,]+) files?$'; Reading = $null; Caveat = $null }
    @{ Shows = 'nothing on the hive'; Pattern = '^(RECmd version |Author: |https://|Note: |Command line: |Found key |Total search time: |Saving batch mode JSON file to )'; Reading = $null; Caveat = $null }
    @{ Shows = 'one log'; Pattern = '^[A-Za-z]+\.(?i:log)[12]?: (applied [0-9,]+ |no log entries to apply$|its entries \(from sequence number [0-9,]+\) are older than the hive )'; Reading = $null; Caveat = $null }
    @{ Shows = 'data after the hive'; Pattern = '^(hbin header incorrect at absolute offset |Extra, non-zero data found beyond hive length! )'; Reading = $null; Caveat = $null }
    @{ Shows = 'not processed'; Pattern = '^[0-9,]+ hive\(s\) could not be processed'; Reading = $null; Caveat = $null }
    @{ Shows = 'an error'; Pattern = '^There was an error processing |^Could not access '; Reading = $null; Caveat = $null }
    @{ Shows = 'in use'; Pattern = ' is in use\. Rerouting'; Reading = $null; Caveat = $null }
    @{ Shows = 'sequence numbers differ'; Pattern = '^Sequence numbers do not match! '; Reading = $null; Caveat = $null }
    @{ Shows = 'logs applied'; Pattern = '^Transaction logs applied: (?<logs>.+?)\. Sequence numbers '; Reading = 'replayed'; Caveat = $null }
    @{ Shows = 'no log applied'; Pattern = '^No transaction log could be applied\. '; Reading = 'unreplayed'; Caveat = 'read from a hive none of whose transaction logs could be applied' }
    @{ Shows = 'no logs'; Pattern = '^Registry hive is dirty and no transaction logs were found '; Reading = 'unreplayed'; Caveat = 'read from a hive RECmd found no transaction logs for' }
    @{ Shows = 'header checksum wrong'; Pattern = '^The hive''s header checksum is wrong and no transaction logs were found '; Reading = 'unreplayed'; Caveat = 'read from a hive whose header checksum is wrong, and RECmd found no transaction logs for it' }
)

# Where a registry value came from (ADR 0009), a record's ValueSource.
$HiveValueSources = @{
    HiveFile      = 'hive file'                         # a hive not dirty, or the same in both readings of a dirty one
    Logs          = 'transaction logs'                  # only with the logs applied, or changed there
    BeforeLogs    = 'hive before its logs'              # only in the hive file alone
    WithoutLogs   = 'dirty hive read without its logs'  # the reading's caveat goes with it
    NotDetermined = 'not determined'                    # the hive's reading, or its second one, has a problem
}
# How many of one reading's problems run.log names before "and <n> more".
$HiveProblemsShown = 5

# Change 1-evtx-run.
# The events a run reads, one row an event ID. Provisional: a sample, until
# stage 2 gives the rows its actions need (the three are known to the
# knowledge base at 1c513dcc: 1102 and 4624 of the Security log, documented;
# 7045 of the System log, from research).
#   EventId             - the event ID alone: EvtxECmd's filter knows no
#                         provider or channel, so a record's provider is
#                         stage 2's to test
#   WindowOnTimeCreated - whether the date window may leave the record out
#                         by its TimeCreated; $false where a record outside
#                         it can still be needed (ADR 0004: one that bounds
#                         an active window), which is then kept and marked
$EventsToRead = @(
    @{ EventId = 1102; WindowOnTimeCreated = $true }
    @{ EventId = 4624; WindowOnTimeCreated = $false }
    @{ EventId = 7045; WindowOnTimeCreated = $true }
)
# Who first leaves out the records of other events: 'EvtxECmd', by its own
# filter, or 'noctuary', after an unfiltered run. Provisional: stage 1P
# measures both and one goes. The records kept are the same either way, since
# noctuary applies the events and the date window itself after every run.
$EventFilterBy = 'noctuary'
# How many problems of one tool output run.log names before "and <n> more".
$EventLogProblemsShown = 5

# Change 1-processing.
# What EvtxECmd's console lines show, by the pattern each matches: the ones
# noctuary counts by, and under 'no loss' those that say nothing of a record
# lost. A line of no row fails its log, or the run where it names none:
# EvtxECmd's own error lines are left out so that each does. The knowledge
# base at 1c513dcc, EvtxECmd 2026.11.0: the lines run, but the ones on a
# hidden record, an unknown property name and the maps, inferred from its
# code. 'Records included' is each log's own; 'Events dropped' runs on from
# log to log under -d (run).
$EventLogConsoleLines = @(
    @{ Shows = 'no loss'; Pattern = '^[0-9]+\t\t[0-9,]+$' }
    @{ Shows = 'a log'; Pattern = '^Processing (?<path>.+)\.\.\.$' }
    @{ Shows = 'counts'; Pattern = '^Records included: (?<included>[0-9,]+) Errors: (?<errors>[0-9,]+) Events dropped: (?<dropped>[0-9,]+)$' }
    @{ Shows = 'files'; Pattern = '^Processed (?<files>[0-9,]+) files? in ' }
    @{ Shows = 'no loss'; Pattern = '^(EvtxECmd version |Author: |https://|Command line: |json output will be saved to |Maps loaded: |Looking for event log files in )' }
    @{ Shows = 'no loss'; Pattern = '^(Event log details$|Flags: |Chunk count: |Stored/Calculated CRC: |Earliest timestamp: |Latest timestamp: |Total event log records found: )' }
    @{ Shows = 'no loss'; Pattern = '^(Recovered records \(--rr\): |Metrics \(including dropped events\)$|Event ID\tCount$)' }
    @{ Shows = 'no loss'; Pattern = '^Record #: [0-9]+ \(timestamp: .*\): Warning! (Time just went backwards!|A hidden record was found!)' }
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

# Change 1-host-facts.
# The host role each ProductType shows (the knowledge base at 1c513dcc,
# inferred: clean installs of Windows 10 1507 to Windows 11 22H2 and Windows
# Server 2008 to 2022, and one Windows Server 2022 promoted and demoted).
$HostRoles = @{ WinNT = 'workstation'; LanmanNT = 'domain controller'; ServerNT = 'server, not a domain controller' }
# The first build of Windows 11, whose ProductName says Windows 10 (the
# knowledge base at 1c513dcc, inferred: 22000 is Windows 11 21H2).
$FirstWindows11Build = 22000
# What each fact is called where no control set can be read, or no hive.
$HostFactLabels = @('Host name', 'Host release', 'Host zone', 'Host role', 'Host domain', 'Host Entra ID', 'Host addresses')

#endregion CONFIG

#region KNOWLEDGE
# What noctuary takes from the artefact knowledge base, at one point in time
# (ADR 0006). Generated from the project's private knowledge snapshot, taken
# at that point in time, and checked against it field by field by the
# snapshot check kept with it: never edited by hand. This region holds only
# statements '$Name = <literal>' in that check's literal subset:
# single-quoted one-line strings, integers, $true, $false, $null, @( ),
# @{ } and comments.
#
# $KnowledgePointInTime: the knowledge base's commit, build and grading the
# snapshot was taken at; the run log records it.
# $KnowledgeGaps: one row for each knowledge gap the snapshot names, a need
# this release does not meet: the item it rests on (Item), its state, grade,
# scope and what it rests on (State, Grade, Scope, RestsOn), and what is
# missing with the default the output shows (Gap).
# $VelociraptorCollectionRoot: the root members of a Velociraptor offline
# collection of Windows.Triage.Targets, by which intake recognises one:
# the folders results/ and uploads/ (folders only in entry names, no
# folder entry), the seven root files, and the results/ member of the
# Uploads source (TargetsUploads, under results/).
$KnowledgePointInTime = @{ Commit = '1c513dcc'; Build = 'build.py 0.30.0'; Grading = 'grading.py 0.15.0' }

$KnowledgeGaps = @(
    @{
        Item    = 'zip-bit11-non-ascii-names'
        State   = 'not-held'
        Grade   = $null
        Scope   = 'Open question; no statement. Seen only: bit 11 on 3 entries whose names hold ~, none on any other of 25,160.'
        RestsOn = 'knowledge base'
        Gap     = 'Whether names above 0x7F carry bit 11 is missing. Default: for the stage session.'
    }
    @{
        Item    = 'zip64-when-written'
        State   = 'not-held'
        Grade   = $null
        Scope   = 'Open question; no statement beyond the ten collections'' absence of Zip64.'
        RestsOn = 'knowledge base'
        Gap     = 'When Zip64 appears is missing. Default: for the stage session.'
    }
    @{
        Item    = 'ntfs-vss-tree'
        State   = 'not-held'
        Grade   = $null
        Scope   = 'No statement; a search for the accessor finds only the rule.'
        RestsOn = 'knowledge base'
        Gap     = 'Missing: the ntfs_vss tree''s stored layout. Default for the stage session: intake lists every uploads/ subtree it does not read; requests.json records the setting.'
    }
    @{
        Item    = 'stored-name-other-collisions-and-extraction'
        State   = 'not-held'
        Grade   = $null
        Scope   = 'Open question; no statement.'
        RestsOn = 'knowledge base'
        Gap     = 'Missing: collisions other than by case, and an extraction''s effect on reserved names, a trailing dot or space and long paths. Default for the stage session: fixtures include such names and the reader reads the zip, not an extraction; an extracted tree may differ from the zip.'
    }
    @{
        Item    = 'idx-accessors-offering-ranges'
        State   = 'not-held'
        Grade   = $null
        Scope   = 'Open question for the accessor list. The live-host list is 0.77.5 offline exe, one run, and can differ between collections: look for the .idx of each file.'
        RestsOn = 'knowledge base'
        Gap     = 'Missing: the accessors that give ranges. Default for the stage session: any upload with an .idx beside it is rebuilt before use; the rule does not depend on the accessor.'
    }
    @{
        Item    = 'sparse-padding-line'
        State   = 'holds'
        Grade   = 'inferred'
        Scope   = 'read from the collector''s code at 0.77.4, not run; carried to 0.77.5 (extrapolated); the row signs: 0.77.5 offline exe, live host'
        RestsOn = 'knowledge base'
        Gap     = 'No run of this line is held: the recorded stored size against the index''s data lengths after padding is code-read only.'
    }
    @{
        Item    = 'manifest-row-without-entry'
        State   = 'not-held'
        Grade   = $null
        Scope   = 'No statement.'
        RestsOn = 'knowledge base'
        Gap     = 'Missing: a uploads.json row naming no entry. Default for the stage session: intake counts uploads.json rows, uploads/ entries and Uploads.json rows and reports any difference.'
    }
    @{
        Item    = 'recmd-regfiletime-order'
        State   = 'not-held'
        Grade   = $null
        Scope   = 'RECmd 2026.11.0; open question on cultures other than en-US, fi-FI and th-TH, and on the form under invariant globalisation'
        RestsOn = 'knowledge base'
        Gap     = 'The order of day and month of a RegFileTime text under invariant globalisation or another culture is not held. Default (the plan''s): never parsed with a guessed order: read from the bytes (DataRaw) or not determined'
    }
    @{
        Item    = 'evtxrun-json-unreadable-time-line'
        State   = 'unknown'
        Grade   = $null
        Scope   = 'EvtxECmd asked at 2026.12.0, the store''s current build; statement at 2026.11.0 only: 2026.12.0 takes a later version of the library that writes the JSON (ServiceStack.Text 10.5.0), not read'
        RestsOn = 'knowledge base'
        Gap     = 'default: for the stage session'
    }
    @{
        Item    = 'evtxrun-inc-shared-ids'
        State   = 'unknown'
        Grade   = $null
        Scope   = 'EvtxECmd asked at 2026.12.0, the store''s current build; statement at 2026.11.0, extrapolated to 2026.12.0'
        RestsOn = 'knowledge base'
        Gap     = 'default: for the stage session'
    }
    @{
        Item    = 'evtxrun-faulted-outputs'
        State   = 'unknown'
        Grade   = $null
        Scope   = 'EvtxECmd asked at 2026.12.0, the store''s current build; statement of the 2026.10.2 slot, beyond-evidence at 2026.12.0 (reason open question)'
        RestsOn = 'knowledge base'
        Gap     = 'default: for the stage session'
    }
    @{
        Item    = 'evtxrun-truncated-record'
        State   = 'unknown'
        Grade   = $null
        Scope   = 'EvtxECmd asked at 2026.12.0, the store''s current build; statement at 2026.11.0, extrapolated to 2026.12.0'
        RestsOn = 'knowledge base'
        Gap     = 'default: for the stage session'
    }
    @{
        Item    = 'host-current-control-set-conflict'
        State   = 'in-conflict'
        Grade   = 'inferred'
        Scope   = 'Windows 11 25H2 (lab run) against books naming no release or condition; an open conflict at 1c513dcc'
        RestsOn = 'knowledge base'
        Gap     = 'Which set was in use when Current names a set that is missing, or differs from the one in use: default for the stage session (1-host-facts)'
    }
    @{
        Item    = 'host-adapter-removed-other-cases'
        State   = 'not-held'
        Grade   = $null
        Scope   = 'Open question; the run covers one card on Windows 11 25H2'
        RestsOn = 'knowledge base'
        Gap     = 'What signs an adapter''s removal, disabling or return leave in those cases is not held. Default: for the stage session (1-host-facts)'
    }
    @{
        Item    = 'host-ipv6-addresses'
        State   = 'not-held'
        Grade   = $null
        Scope   = 'Windows 11 25H2 lab; releases before 25H2 not run (open question)'
        RestsOn = 'knowledge base'
        Gap     = 'The host''s DHCPv6, VPN and tunnel addresses are not held. Default: for the stage session (1-host-facts)'
    }
    @{
        Item    = 'host-entra-join-beyond'
        State   = 'not-held'
        Grade   = $null
        Scope   = 'Open question; the documented live-command reading applies to Windows 11 24H2 and Windows Server 2025'
        RestsOn = 'knowledge base'
        Gap     = 'The Entra ID join beyond what the JoinInfo subkey shows is not held. Default (the plan''s): not determined'
    }
    @{
        Item    = 'vr-accessor-rule'
        State   = 'holds'
        Grade   = 'inferred'
        Scope   = 'Read from the code of Velociraptor 0.77.4 (the collector built for Windows): the accessor by glob at Windows.Triage.Targets build 78968d0 only, the fallback at builds 78968d0 and 85bb175 (their lines read are the same), not run for ntfs_vss; carried to 0.77.5 (extrapolated). The setting''s recording in requests.json is run, 0.77.3, ten collections'
        RestsOn = 'knowledge base'
        Gap     = 'The layout of an ntfs_vss tree is not held, default: for the stage session'
    }
    @{
        Item    = 'vr-zip-zip64-bit11'
        State   = 'unknown'
        Grade   = $null
        Scope   = 'Velociraptor offline collectors 0.77.3, ten collections; the open question is asked at the current build 0.77.4'
        RestsOn = 'knowledge base'
        Gap     = 'When Zip64 or bit 11 is written, and whether names above 0x7F carry bit 11, is not settled; default: for the stage session'
    }
    @{
        Item    = 'vr-host-name-source'
        State   = 'holds'
        Grade   = 'inferred'
        Scope   = 'Read from the code of Velociraptor 0.77.5 (not run) and the ten collections of 0.77.3 and three containers of the collect plugin of 0.77.5 (the values searched); for the 0.77.3 ten the finding that client_info.json described the collecting machine is run; the offline collector''s own exe at 0.77.5 for an image was not run'
        RestsOn = 'knowledge base'
        Gap     = 'The imaged host''s name inside the uploads'' contents was not searched, and an image attached under a letter shows nothing in the container; default: the collector''s name, never the examined host''s'
    }
    @{
        Item    = 'vr-image-remap-signs'
        State   = 'holds'
        Grade   = 'run'
        Scope   = 'Collect plugin of Velociraptor 0.77.5 (commit 2d9912f48), three containers on Windows 11 25H2 (live, attached read-only, remapped VHDX); not the offline collector''s own exe; the search for the host name and the BootTime fit are inferred'
        RestsOn = 'knowledge base'
        Gap     = 'Telling an attached image from a live collection: nothing shown; default: for the stage session'
    }
    @{
        Item    = 'vr-release-in-collection'
        State   = 'holds'
        Grade   = 'run'
        Scope   = 'Velociraptor offline collectors 0.77.3, ten collections, carried (extrapolated); the version resource reading is reported; the .log line seen in one live run of the offline collector 0.77.5 (run)'
        RestsOn = 'knowledge base'
        Gap     = 'The release a collection was made with is in no member of the zip; default: record the release as not determined unless a .log or the executable is given'
    }
    @{
        Item    = 'loose-hive-type-content'
        State   = 'holds'
        Grade   = 'inferred'
        Scope   = 'dfwinreg at commit c6cabee read for its mappings (inferred); the base-block name field is research; releases as the regf format; RECmd''s typing by the base-block name read from the code of 2026.11.0 (inferred)'
        RestsOn = 'knowledge base'
        Gap     = 'A content test for DEFAULT, COMPONENTS, BCD, ELAM, DRIVERS and Syscache.hve is not held; default: an unnamed hive is reported with RECmd''s type Other or not determined'
    }
    @{
        Item    = 'latro-zip-form'
        State   = 'holds'
        Grade   = 'run'
        Scope   = 'The collector (latro) run of 2026-10-27 and the collector''s rounds; event logs on Windows 11 25H2, hives on Windows 11 24H2; the collector''s release is not named in the statements'
        RestsOn = 'knowledge base'
        Gap     = 'Of the collector''s output only this layout, its zip name and its run header''s host field are held, not the files'' forms; default: for the stage session'
    }
    @{
        Item    = 'told-apart-collectors'
        State   = 'not-held'
        Grade   = $null
        Scope   = 'The question was recorded 2026-12-13 and is open; the marks: inferred, the member names, as the zip holds them, which an unpacker could change, of 15 collections of Windows.Triage.Targets with _SANS_Triage by Velociraptor 0.77.3 to 0.77.5; no KAPE output with event logs or NTFS metafiles compared'
        RestsOn = 'knowledge base'
        Gap     = 'latro''s and KAPE''s layouts are not held and follow 2.0.0; default: an unrecognised root falls to the loose fallback'
    }
    @{
        Item    = 'extraction-levels'
        State   = 'holds'
        Grade   = 'inferred'
        Scope   = 'The member names of 15 collections of Windows.Triage.Targets with _SANS_Triage, as the zip holds them, which an unpacker could change: ten of published images (Velociraptor offline collectors 0.77.3, two builds of one collector), three of the collect plugin and one of an offline collector (0.77.5) and one of artifacts collect (0.77.4) on test VMs; lab, its evidence reaching Windows 11 25H2 and Windows Server 2022; counts of what the listings held (inferred); the KAPE outputs held registry hives only, so a KAPE output with event logs or NTFS metafiles is not among those compared'
        RestsOn = 'knowledge base'
        Gap     = 'Whether an unpacker changes the names the marks are read from is not held; default: a level given below the root is not recognised as a collection and is read by the loose fallback'
    }
    @{
        Item    = 'split-collection'
        State   = 'holds'
        Grade   = 'inferred'
        Scope   = 'Velociraptor: read from the code of 0.77.5, not run, where the collector''s call of collect() returns a row; of the targets the collector can be built for, only ZIP was seen in a run. The collector (latro): asked, no statement'
        RestsOn = 'knowledge base'
        Gap     = 'Whether the collector (latro) splits a collection over several zips is not held; default: for the stage session'
    }
    @{
        Item    = 'kape-form'
        State   = 'not-held'
        Grade   = $null
        Scope   = 'KAPE follows 2.0.0'
        RestsOn = 'knowledge base'
        Gap     = 'KAPE''s output layout is not held; default: KAPE follows 2.0.0 and falls to the loose fallback'
    }
    @{
        Item    = 'latro-kape-reference-hash'
        State   = 'not-held'
        Grade   = $null
        Scope   = 'Asked for the collector (latro) and KAPE; neither follows 2.0.0''s SANS_Triage read except latro''s layout (see the forms change)'
        RestsOn = 'knowledge base'
        Gap     = 'A reference hash for latro and KAPE collections is not held; default: for the stage session'
    }
    @{
        Item    = 'vr-cut-file-sign'
        State   = 'holds'
        Grade   = 'inferred'
        Scope   = 'Velociraptor offline collector 0.77.5, its own exe, workshop run with OptTimeout 60 (an 8 GiB file by upload() with accessor file and with ntfs; the plain-copy sign run, the interpretation inferred); that both were equal in every whole copy seen: a live Windows.Triage.Targets run of the same collector with no time limit; the sign for a file with an .idx is read from the code, no run made such a file (inferred)'
        RestsOn = 'knowledge base'
        Gap     = 'What a cut file with an .idx looks like in a run, and which stored-by-ranges files can have a valid data length below the size, is not determined; default: for the stage session'
    }
    @{
        Item    = 'vr-timeout-collection'
        State   = 'holds'
        Grade   = 'inferred'
        Scope   = 'Velociraptor offline collector 0.77.5, its own exe, no password, OptTimeout 60 and 20, three workshop artifacts (an 8 GiB file by upload() with accessor file, the same with ntfs, and System.evtx), one run each; the read-back of the member is inferred'
        RestsOn = 'knowledge base'
        Gap     = 'What can be read of a zip without a central directory, and a stop by an upload limit, are not held; default: for the stage session'
    }
    @{
        Item    = 'vr-padded-range'
        State   = 'holds'
        Grade   = 'inferred'
        Scope   = 'Read from the code of Velociraptor 0.77.4 and 0.77.5 (Container.maybeCollectSparseFile and Close), not run; carried (extrapolated)'
        RestsOn = 'knowledge base'
        Gap     = 'No run produced a padded range, so the comparison and the line are code reading only; default: for the stage session'
    }
    @{
        Item    = 'evtx-resized-log-gap'
        State   = 'not-held'
        Grade   = $null
        Scope   = 'Not seen on Windows 11 25H2 or Windows Server 2022 or on any other release'
        RestsOn = 'knowledge base'
        Gap     = 'A gap in the identifiers of a log resized after it filled is not held. Default (the plan''s): fails the file, a possible false FAIL, shown'
    }
    @{
        Item    = 'evtx-cleared-log-first-id'
        State   = 'not-held'
        Grade   = $null
        Scope   = 'Open question; one lab log on Windows 11 25H2, a copy with the dirty flag set and no record'
        RestsOn = 'knowledge base'
        Gap     = 'What a cleared log''s first identifier is, so what a start past 1 means there, is not held. Default: for the stage session (1-processing)'
    }
    @{
        Item    = 'recmd-damaged-hive-counted'
        State   = 'unknown'
        Grade   = $null
        Scope   = 'RECmd 2026.11.0; open question, to be settled by a workshop; the missing root''s case: inferred from the code, not run'
        RestsOn = 'knowledge base'
        Gap     = 'Whether a hive with a key record or subkey list missing, a value list too short or a broken root key is counted, and its rows and exit code, is an open question (of the last the code alone says that it is counted), as it is for a bad cell in a hive read under -f whose sequence numbers are equal; for a hive cut or zeroed in part it is held by runs. Default: Processing FAIL for a hive of which RECmd prints a line noctuary does not know, whether RECmd counts it or not'
    }
    @{
        Item    = 'recmdrun-batch-json-generated-members'
        State   = 'unknown'
        Grade   = $null
        Scope   = 'RECmd asked at 2026.11.0, the store''s current build; statement at 2026.11.0 itself'
        RestsOn = 'knowledge base'
        Gap     = 'default: for the stage session'
    }
    @{
        Item    = 'recmdrun-regfiletime-invariant-order'
        State   = 'not-held'
        Grade   = $null
        Scope   = 'RECmd asked at 2026.11.0, the store''s current build; statement at 2026.11.0 itself; the kept record of the forms writes digits as d'
        RestsOn = 'knowledge base'
        Gap     = 'RECmd''s text for one kind of time value; default: never parsed with a guessed order: read from its bytes or not determined'
    }
    @{
        Item    = 'recmdrun-two-readings'
        State   = 'holds'
        Grade   = 'inferred'
        Scope   = 'RECmd asked at 2026.11.0, the store''s current build; statement at 2026.11.0 itself'
        RestsOn = 'knowledge base'
        Gap     = 'default: the replayed and the unreplayed reading of one hive come from two runs, with and without the logs beside the hive (or --nl)'
    }
    @{
        Item    = 'recmdrun-damaged-hive-handling'
        State   = 'unknown'
        Grade   = $null
        Scope   = 'RECmd asked at 2026.11.0, the store''s current build; statement at 2026.11.0 itself'
        RestsOn = 'knowledge base'
        Gap     = 'default: for the stage session'
    }
    @{
        Item    = 'recmdrun-raw-read'
        State   = 'unknown'
        Grade   = $null
        Scope   = 'RECmd asked at 2026.11.0, the store''s current build; statement at 2026.11.0 itself'
        RestsOn = 'knowledge base'
        Gap     = 'default: for the stage session'
    }
    @{
        Item    = 'vr-stored-name-case-collision'
        State   = 'holds'
        Grade   = 'inferred'
        Scope   = 'Read from the code of Velociraptor 0.77.4 (the collector built for Windows, auto_windows.go) and Windows.Triage.Targets at 85bb175 and 78968d0, not run; the count of no case equal names: ten collections 0.77.3 (run); carried (extrapolated)'
        RestsOn = 'knowledge base'
        Gap     = 'Collisions of stored names other than by case are not held; default: for the stage session'
    }
    @{
        Item    = 'extraction-awkward-names'
        State   = 'not-held'
        Grade   = $null
        Scope   = 'Asked as the open question of what extraction does to such names'
        RestsOn = 'knowledge base'
        Gap     = 'What extraction does to reserved names, trailing dot or space and over-long paths is not held; default: for the stage session'
    }
    @{
        Item    = 'vr-stored-vs-listed-size'
        State   = 'holds'
        Grade   = 'inferred'
        Scope   = 'Read from the code of Velociraptor 0.77.4 and 0.77.5, not run; the whole-upload sums in the ten collections (inferred)'
        RestsOn = 'knowledge base'
        Gap     = 'No run produced a padded range; default: for the stage session'
    }
    @{
        Item    = 'vr-cut-file-staging'
        State   = 'holds'
        Grade   = 'inferred'
        Scope   = 'Velociraptor offline collector 0.77.5, workshop run with OptTimeout 60, one 8 GiB file by upload() with accessor file and the same file with ntfs (inferred); the sign for a file with an .idx from the code (inferred)'
        RestsOn = 'knowledge base'
        Gap     = 'What a cut file with an .idx looks like, and what RECmd or EvtxECmd read of a cut hive or log from a Velociraptor collection, is not held (RECmd over hives cut or zeroed in a test: items of their own); default: for the stage session'
    }
    @{
        Item    = 'evtxecmd-files-of-2026-12-0'
        State   = 'not-held'
        Grade   = $null
        Scope   = 'EvtxECmd asked at 2026.12.0, the store''s current build'
        RestsOn = 'knowledge base'
        Gap     = 'a build''s own hash and version strings are not recorded for 2026.12.0; default: for the stage session'
    }
    @{
        Item    = 'exceptionless-off-outputs-same'
        State   = 'unknown'
        Grade   = $null
        Scope   = 'EvtxECmd asked at 2026.12.0, RECmd at 2026.11.0; the statements of the 2026.10.2 slot (EvtxECmd) beyond-evidence at 2026.12.0, reason open question'
        RestsOn = 'knowledge base'
        Gap     = 'default: for the stage session'
    }
    @{
        Item    = 'exceptionless-net472-off'
        State   = 'unknown'
        Grade   = $null
        Scope   = 'Open questions at both tools'' current builds'
        RestsOn = 'knowledge base'
        Gap     = 'default: for the stage session'
    }
    @{
        Item    = 'evtxecmd-ctrl-c-outcome'
        State   = 'not-held'
        Grade   = $null
        Scope   = 'EvtxECmd asked at 2026.12.0, the store''s current build'
        RestsOn = 'knowledge base'
        Gap     = 'default: for the stage session (the plan stops a child at Ctrl+C with a stand-in program, not EvtxECmd)'
    }
    @{
        Item    = 'tool-path-lookup'
        State   = 'not-held'
        Grade   = $null
        Scope   = 'Searched: no statement on a tool''s lookup on PATH'
        RestsOn = 'knowledge base'
        Gap     = 'default: for the stage session'
    }
    @{
        Item    = 'tool-child-time-limit'
        State   = 'not-held'
        Grade   = $null
        Scope   = 'Searched: no statement'
        RestsOn = 'knowledge base'
        Gap     = 'Not knowledge-base subjects: noctuary''s own mechanisms, tested with a stand-in program (the card for 1-tools)'
    }
)

$VelociraptorCollectionRoot = @(
    @{
        Item              = 'root-members-exe'
        State             = 'holds'
        Grade             = 'run'
        Scope             = 'Velociraptor offline collector 0.77.3 (collection rules build 78968d0), ten collections of published images made 2026-11-02, each one plain zip with no password; carried to 0.77.4 and 0.77.5 (extrapolated)'
        RestsOn           = 'knowledge base'
        ResultsFolder     = 'results/'
        UploadsFolder     = 'uploads/'
        ClientInfo        = 'client_info.json'
        CollectionContext = 'collection_context.json'
        Requests          = 'requests.json'
        Log               = 'log.json'
        LogIndex          = 'log.json.index'
        Uploads           = 'uploads.json'
        UploadsIndex      = 'uploads.json.index'
        TargetsUploads    = 'Windows.Triage.Targets%2FUploads.json'
    }
)
#endregion KNOWLEDGE

#region FUNCTIONS: Messages
# Every line the script prints or writes to run.log goes through these, the
# text first. The console and the run log differ: run.log is the record,
# the console the run's own lines (the frame is change 1-verdict's).

function Write-ConsoleLine {
    # One line on the console (the host), never on the pipeline.
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSAvoidUsingWriteHost', '',
        Justification = 'The console lines are the host''s by design, never the pipeline''s.')]
    param([string]$Text = '')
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
    if ($env:NO_COLOR -or $Text -cnotmatch '^(?<before>  RESULT: |    \|-[^:]+: |  )(?<status>PASS|WARN|FAIL|STOPPED|INFO)(?<after>\W.*)$') {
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
        StartUtc      = $null       # [DateTime] in UTC, once the language mode passed
        ScriptSha256  = $null       # this script's own SHA-256, lower-case hex
        OutputParent  = $null       # the folder the run folder is made in
        Folder        = $null       # the run folder, once made
        StopStep      = $null       # where a run that stopped stopped
        StopCause     = $null       # why: the error's message
        StopLine      = $null       # the script line the error came from; 0 where no error stopped it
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
        # Change 1-tools
        ToolsFolder      = $null # -ToolsFolder's full path, once checked; $null where not given
        ToolsNamedToGoWithout = @() # the tools -WithoutTool names, as the tool table names them
        Tools            = @{}  # each tool found: its name to its record (Find-RunTool)
        ToolsGoneWithout = @()  # the tools the run goes on without, at the analyst's request: Processing WARN
        ToolWarnings     = @()  # lines for the Warnings section: a tool's signature not Valid, or not its vendor's
        ToolRuns         = @()  # each tool process started, or tried: its record (Invoke-ToolProcess)
        # Change 1-intake-forms.
        CompiledHelpers = @()       # one record a compiled helper (Initialize-CompiledHelper)
        IndexLimit    = $null       # -IndexLimit's value, or its default (ConvertTo-IndexLimit)
        Intake        = $null       # the input's form and listing (Read-InputListing)
        NotReadPath   = $null       # not-read.csv's path, once written; later steps add rows to it
        # Change 1-intake-verify
        IntakeCheck   = $null       # the input against its reference hash (Get-IntakeCheck), once checked or skipped
        LaterStepsNotRunCause = $null # why no later step runs in a run that did not stop (a mismatch), else $null
        # Change 1-staging
        FilesToRead   = @()         # the files the run reads, one record each (New-FileToRead)
        KindsInInput  = @()         # their kinds, for the tools (Find-RunTool)
        CollectorRecords = @{ Uploads = $null; Log = $null } # the listing rows of the collector's uploads.json and log.json
        CollectorRecordProblems = @() # each line, or file, of those two that could not be read
        FreeSpaceWarnings = @()     # lines for the Warnings section: little free space, or not determined
        WorkingFolder = $null       # the working folder while it exists; made for the first file that needs it
        WorkingFolderNotRemoved = $null # the working folder left behind, and why: a line for the Warnings section
        # Change 1-prompts
        ConsoleModeFound = $null    # the console's input mode as found, while QuickEdit is cleared; else $null
        FieldsBeforeRunLog = @()    # run-log fields from before run.log is open, @{ Label; Value }, for Write-RunRecord
        # Change 1-tool-output
        ToolOutputs   = @()         # what was read of each file, one record a file and reading (New-ToolOutput)
        # Change 1-recmd
        HiveReadings  = @()         # each reading of a hive, one RECmd process each (New-HiveReading); any with Problems fails Processing
        HiveRecords   = @()         # the registry values read (New-ToolRecord), a dirty hive's two readings made one
        # Change 1-evtx-run
        EventRecords  = @()         # the event records kept (New-ToolRecord)
        EventLogOutputs = @()       # EvtxECmd's output files, one record a process (New-EventLogOutput)
        # Change 1-processing
        FileOutcomes  = @()         # each file a tool is run for, judged (New-FileOutcome)
        ProcessingProblems = @()    # what fails Processing and is put to no one file, a line each
        ProcessingStatus = $null    # the files' PASS, WARN or FAIL, which Processing's grade rests on
        # Change 1-host-facts
        HostFacts     = $null       # the examined host's facts (Get-HostFactSet), once stated
        # Change 1-verdict
        IntakeGrade   = $null       # Intake's grade (New-CheckGrade), once graded
        ProcessingGrade = $null     # Processing's grade, the same
        Warnings      = @()         # the one list of Warnings, the console's and the overview's: @{ Item; Value; Count; RestsOn }, and Whole
                                    # (ConvertTo-WarningEntry); stage 1's entries (Get-StageWarning), later ones added with +=
    }
}

function Invoke-RunStep {
    # Runs one step of MAIN: records its name in $script:Run.Step, then runs
    # it. A step keeps what it finds in $Run; anything it leaves on the
    # pipeline is discarded, so that nothing reaches the console unformatted.
    # Once a step has set $Run.LaterStepsNotRunCause (the input does not
    # match its reference hash: FAIL, not STOPPED, ADR 0003), no later step
    # runs: each is named in run.log instead. -EndsRun: a step the run's end
    # needs, its grading or the ending itself, which runs all the same.
    param([string]$Step, [scriptblock]$Action, [switch]$EndsRun)
    if ($null -ne $script:Run.LaterStepsNotRunCause -and -not $EndsRun) {
        Write-RunLogField 'Not run' ('{0}: {1}' -f $Step, $script:Run.LaterStepsNotRunCause)
        return
    }
    $script:Run.Step = $Step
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
    # Marks the run stopped, keeping where and why.
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '',
        Justification = 'Sets fields of the run''s state in memory; changes nothing outside it.')]
    param([hashtable]$Run, [string]$Cause, [int]$ScriptLine)
    $Run.StopStep = $Run.Step
    $Run.StopCause = $Cause
    $Run.StopLine = $ScriptLine
}
#endregion FUNCTIONS: Run

#region FUNCTIONS: Tables

function Assert-TableShape {
    # Throws, naming every problem, unless each table has its shape.
    param([string]$ScriptPath)
    $tables = Get-ShapeCheckedTable -ScriptPath $ScriptPath -Shapes $TableShapes
    $problems = @(Get-TableShapeProblem -Tables $tables -Shapes $TableShapes)
    if ($problems.Count -gt 0) {
        throw ((@('a table is not in its shape:') + $problems) -join "`n")
    }
}

function Get-ShapeCheckedTable {
    # Every table the shape check covers, name to value: each table -Shapes
    # names, and each one the KNOWLEDGE region of the script's own file
    # assigns, so that a table added there without a shape is caught. A
    # name with no variable is left out, for the check to report.
    param([string]$ScriptPath, [hashtable]$Shapes)
    $tableNames = @{}
    foreach ($tableName in (Get-KnowledgeRegionTableName -ScriptPath $ScriptPath)) { $tableNames[$tableName] = $true }
    foreach ($tableName in $Shapes.Keys) { $tableNames[$tableName] = $true }
    $tables = @{}
    foreach ($tableName in $tableNames.Keys) {
        # Get-Variable looks from here outward through the calling scopes to
        # the one where CONFIG and KNOWLEDGE defined the tables (the script's,
        # or a test's that dot-sourced it). The PSVariable is taken, not its
        # value, so that an array is not unrolled.
        $variable = Get-Variable -Name $tableName -ErrorAction SilentlyContinue
        if ($null -ne $variable) { $tables[$tableName] = $variable.Value }
    }
    return $tables
}

function Get-KnowledgeRegionTableName {
    # The variable each statement of the KNOWLEDGE region assigns, read by
    # PowerShell's own parser from the script's file.
    param([string]$ScriptPath)
    $tokens = $null
    $parseErrors = $null
    $syntaxTree = [System.Management.Automation.Language.Parser]::ParseFile($ScriptPath, [ref]$tokens, [ref]$parseErrors)
    $regionStarts = @($tokens | Where-Object { $_.Kind -eq 'Comment' -and $_.Text.Trim() -eq '#region KNOWLEDGE' })
    $regionEnds = @($tokens | Where-Object { $_.Kind -eq 'Comment' -and $_.Text.Trim() -eq '#endregion KNOWLEDGE' })
    if ($regionStarts.Count -ne 1 -or $regionEnds.Count -ne 1) {
        throw ("{0}`ndoes not hold one KNOWLEDGE region" -f $ScriptPath)
    }
    foreach ($statement in $syntaxTree.EndBlock.Statements) {
        $inRegion = $statement.Extent.StartOffset -gt $regionStarts[0].Extent.EndOffset -and
            $statement.Extent.EndOffset -lt $regionEnds[0].Extent.StartOffset
        if ($inRegion -and $statement -is [System.Management.Automation.Language.AssignmentStatementAst] -and
            $statement.Left -is [System.Management.Automation.Language.VariableExpressionAst]) {
            $statement.Left.VariablePath.UserPath
        }
    }
}

function Get-TableShapeProblem {
    # The problems found in -Tables (name to value) against -Shapes (name to
    # @{ Form; Fields }, as $TableShapes), one line each naming the table,
    # the row and the field; nothing where every table has its shape. Pure:
    # it reads only its parameters.
    param([hashtable]$Tables, [hashtable]$Shapes)
    foreach ($tableName in ($Tables.Keys | Sort-Object)) {
        $table = $Tables[$tableName]
        $shape = $Shapes[$tableName]
        if ($null -eq $shape) {
            'table {0}: no shape in $TableShapes' -f $tableName
        } elseif ($shape['Form'] -eq 'hashtable') {
            if ($table -is [hashtable]) {
                Get-RowShapeProblem -Where ('table {0}' -f $tableName) -Row $table -Fields $shape['Fields']
            } else {
                'table {0}: a hashtable expected, found {1}' -f $tableName, (Get-TypeNameOfValue $table)
            }
        } elseif ($shape['Form'] -eq 'rows') {
            if ($table -is [array]) {
                $rowNumber = 0
                foreach ($row in $table) {
                    $rowNumber++
                    $where = 'table {0} row {1}' -f $tableName, $rowNumber
                    if ($row -is [hashtable]) {
                        Get-RowShapeProblem -Where $where -Row $row -Fields $shape['Fields']
                    } else {
                        '{0}: a hashtable expected, found {1}' -f $where, (Get-TypeNameOfValue $row)
                    }
                }
            } else {
                'table {0}: an array of rows expected, found {1}' -f $tableName, (Get-TypeNameOfValue $table)
            }
        } else {
            'table {0}: its shape''s Form is neither hashtable nor rows' -f $tableName
        }
    }
    foreach ($tableName in ($Shapes.Keys | Sort-Object)) {
        if (-not $Tables.ContainsKey($tableName)) {
            'table {0}: in $TableShapes, but not defined' -f $tableName
        }
    }
}

function Get-RowShapeProblem {
    # The problems in one row (or one hashtable table) against its fields.
    param([string]$Where, [hashtable]$Row, [hashtable]$Fields)
    foreach ($field in ($Fields.Keys | Sort-Object)) {
        if (-not $Row.ContainsKey($field)) {
            '{0} field {1}: missing' -f $Where, $field
        } elseif (-not (Test-FieldValue -Value $Row[$field] -FieldType $Fields[$field])) {
            '{0} field {1}: {2} expected, found {3}' -f $Where, $field, $Fields[$field], (Get-TypeNameOfValue $Row[$field])
        }
    }
    foreach ($field in ($Row.Keys | Sort-Object)) {
        if (-not $Fields.ContainsKey($field)) {
            '{0} field {1}: not in the table''s shape' -f $Where, $field
        }
    }
}

function Test-FieldValue {
    # Whether a value is of a field type of $TableShapes.
    param($Value, [string]$FieldType)
    if ($FieldType -eq 'string') { return ($Value -is [string]) }
    if ($FieldType -eq 'string-or-null') { return ($null -eq $Value -or $Value -is [string]) }
    if ($FieldType -eq 'integer') { return ($Value -is [int] -or $Value -is [long]) }
    if ($FieldType -eq 'boolean') { return ($Value -is [bool]) }
    throw ('$TableShapes names a field type it does not define: ''{0}''' -f $FieldType)
}

function Get-TypeNameOfValue {
    param($Value)
    if ($null -eq $Value) { return '$null' }
    return $Value.GetType().Name
}
#endregion FUNCTIONS: Tables

#region FUNCTIONS: CompiledHelpers
# The C# helpers (ADR 0007): C# 5 source kept here, in-box assemblies only,
# each added only where a measurement showed PowerShell falls short. At the
# run's start every helper not already loaded in this PowerShell process
# from the same source is compiled, all in one Add-Type call, timed; a
# failure stops the run, and there is no PowerShell fallback.
#
# $CompiledHelpers: one row a helper.
#   Name   - the class's name. Its full type name is
#            Noctuary.Helpers.S<SHA-256 of Source>.<Name>
#            (Get-CompiledHelperTypeName), so a type already loaded is
#            reused only for the same source.
#   Source - C# 5: one namespace block named HELPER_NAMESPACE, which the
#            compile replaces with the hashed name, its using directives
#            inside the block, so that every source joins into one call.
$CompiledHelperNamespaceToken = 'HELPER_NAMESPACE'
$CompiledHelpers = @(
    @{
        # The zip parts of one split zip read as one seekable stream, with
        # nothing joined on disk (ADR 0007: a PowerShell class could not be
        # made to serve; compiled, a 4.25 GiB split zip was read in 15.952 s).
        Name   = 'ZipPartStream'
        Source = @'
namespace HELPER_NAMESPACE {
    using System;
    using System.IO;

    // The zip parts, in order, as one read-only stream that seeks.
    public sealed class ZipPartStream : Stream {
        private readonly FileStream[] parts;
        private readonly long[] starts;
        private readonly long length;
        private long position;

        // Each part opened for reading, others allowed to read only; the
        // stream's length is the parts' lengths at open, added up.
        public ZipPartStream(string[] paths) {
            if (paths == null || paths.Length == 0) { throw new ArgumentException("no zip part given"); }
            parts = new FileStream[paths.Length];
            starts = new long[paths.Length];
            long offset = 0;
            try {
                for (int i = 0; i < paths.Length; i++) {
                    parts[i] = new FileStream(paths[i], FileMode.Open, FileAccess.Read, FileShare.Read);
                    starts[i] = offset;
                    offset += parts[i].Length;
                }
            } catch {
                CloseParts();
                throw;
            }
            length = offset;
        }

        public override bool CanRead { get { return true; } }
        public override bool CanSeek { get { return true; } }
        public override bool CanWrite { get { return false; } }
        public override long Length { get { return length; } }
        public override long Position {
            get { return position; }
            set {
                if (value < 0) { throw new ArgumentOutOfRangeException("value"); }
                position = value;
            }
        }

        public override void Flush() { }
        public override void SetLength(long value) { throw new NotSupportedException("a read-only stream"); }
        public override void Write(byte[] buffer, int offset, int count) { throw new NotSupportedException("a read-only stream"); }

        public override long Seek(long offset, SeekOrigin origin) {
            long target;
            if (origin == SeekOrigin.Begin) { target = offset; }
            else if (origin == SeekOrigin.Current) { target = position + offset; }
            else { target = length + offset; }
            if (target < 0) { throw new IOException("a seek before the stream's start"); }
            position = target;
            return target;
        }

        // Reads across the parts' boundaries until count bytes or the end,
        // never past a part's length at open (a part grown since is read
        // only as far as it was). A part that ends before that length throws.
        public override int Read(byte[] buffer, int offset, int count) {
            if (buffer == null) { throw new ArgumentNullException("buffer"); }
            if (offset < 0 || count < 0 || offset + count > buffer.Length) { throw new ArgumentOutOfRangeException("count"); }
            int total = 0;
            while (count > 0 && position < length) {
                int index = PartAt(position);
                FileStream part = parts[index];
                long partEnd = (index + 1 < parts.Length) ? starts[index + 1] : length;
                int wanted = (int)Math.Min((long)count, partEnd - position);
                part.Position = position - starts[index];
                int read = part.Read(buffer, offset, wanted);
                if (read <= 0) { throw new EndOfStreamException("zip part " + (index + 1) + " ended before its length"); }
                position += read;
                offset += read;
                count -= read;
                total += read;
            }
            return total;
        }

        private int PartAt(long at) {
            for (int i = parts.Length - 1; i >= 0; i--) {
                if (at >= starts[i]) { return i; }
            }
            return 0;
        }

        private void CloseParts() {
            foreach (FileStream part in parts) {
                if (part != null) { part.Dispose(); }
            }
        }

        protected override void Dispose(bool disposing) {
            if (disposing) { CloseParts(); }
            base.Dispose(disposing);
        }
    }
}
'@
    }
    @{
        # Where a path leads: Windows' final path for an open file or folder.
        # Nothing in PowerShell 5.1 or the .NET Framework gives it, and
        # comparing paths as text let a \\?\ path into the Windows folder
        # past the check (round 0.2.2). A share's final path is its server's
        # name for it, so a share of this machine is traced to its folder by
        # the identity Windows gives a file: its volume's serial number, its
        # file index and its creation time, the same through a share and on
        # the volume (seen on Windows 11, 2026-12-21).
        Name   = 'FinalPath'
        Source = @'
namespace HELPER_NAMESPACE {
    using System;
    using System.Collections.Generic;
    using System.ComponentModel;
    using System.IO;
    using System.Runtime.InteropServices;
    using System.Text;
    using Microsoft.Win32.SafeHandles;

    public static class FinalPath {
        private const uint NoAccess = 0;                       // the name only: no content, no attribute read
        private const uint ShareReadWriteDelete = 0x7;
        private const uint OpenExisting = 3;
        private const uint FlagBackupSemantics = 0x02000000;   // needed to open a folder
        private const uint VolumeNameNt = 0x2;                 // \Device\<volume>\..., with or without a drive letter
        private const int LongestPath = 32768;                 // Windows' longest path, its closing NUL included
        private const string NetworkPrefix = @"\Device\Mup\";   // a network path's final path, whatever its server
        private const int NoMoreFiles = 18;                    // ERROR_NO_MORE_FILES: the last volume was the one before
        private const uint FailCriticalErrors = 0x1;           // no dialogue for a drive with no medium in it

        [StructLayout(LayoutKind.Sequential)]
        private struct FileInformation {                       // BY_HANDLE_FILE_INFORMATION
            public uint Attributes;
            public uint CreatedLow;
            public uint CreatedHigh;
            public uint AccessedLow;
            public uint AccessedHigh;
            public uint WrittenLow;
            public uint WrittenHigh;
            public uint VolumeSerial;
            public uint SizeHigh;
            public uint SizeLow;
            public uint Links;
            public uint IndexHigh;
            public uint IndexLow;
        }

        [StructLayout(LayoutKind.Sequential)]
        private struct FileIdDescriptor {                      // FILE_ID_DESCRIPTOR, its union 16 bytes long
            public uint Size;
            public int Type;                                   // 0: a 64-bit file index
            public ulong Index;
            public ulong Unused;
        }

        [DllImport("kernel32.dll", CharSet = CharSet.Unicode, SetLastError = true, EntryPoint = "CreateFileW")]
        private static extern SafeFileHandle CreateFile(string name, uint access, uint share, IntPtr security,
            uint disposition, uint flags, IntPtr template);

        [DllImport("kernel32.dll", CharSet = CharSet.Unicode, SetLastError = true, EntryPoint = "GetFinalPathNameByHandleW")]
        private static extern uint GetFinalPathNameByHandle(SafeFileHandle file, StringBuilder path, uint length, uint flags);

        [DllImport("kernel32.dll", SetLastError = true)]
        private static extern bool GetFileInformationByHandle(SafeFileHandle file, out FileInformation information);

        [DllImport("kernel32.dll", SetLastError = true)]
        private static extern SafeFileHandle OpenFileById(SafeFileHandle onVolume, ref FileIdDescriptor id, uint access,
            uint share, IntPtr security, uint flags);

        [DllImport("kernel32.dll", CharSet = CharSet.Unicode, SetLastError = true, EntryPoint = "GetVolumeInformationW")]
        private static extern bool GetVolumeInformation(string root, IntPtr label, uint labelLength, out uint serial,
            out uint longestName, out uint flags, IntPtr fileSystem, uint fileSystemLength);

        [DllImport("kernel32.dll", CharSet = CharSet.Unicode, SetLastError = true, EntryPoint = "FindFirstVolumeW")]
        private static extern IntPtr FindFirstVolume(StringBuilder root, uint length);

        [DllImport("kernel32.dll", CharSet = CharSet.Unicode, SetLastError = true, EntryPoint = "FindNextVolumeW")]
        private static extern bool FindNextVolume(IntPtr search, StringBuilder root, uint length);

        [DllImport("kernel32.dll")]
        private static extern bool FindVolumeClose(IntPtr search);

        [DllImport("kernel32.dll")]
        private static extern bool SetThreadErrorMode(uint mode, out uint previousMode);

        // The final path of the file or folder at path, every junction, link
        // and drive mapping followed, and a share of this machine traced to
        // its folder. Throws Win32Exception where it cannot be opened or has
        // no such path, IOException where it is on a volume of this machine
        // but cannot be traced there.
        public static string Of(string path) {
            using (SafeFileHandle file = Open(path)) {
                string finalPath = NameOf(file);
                if (!finalPath.StartsWith(NetworkPrefix, StringComparison.OrdinalIgnoreCase)) { return finalPath; }
                return OnThisMachine(file) ?? finalPath;
            }
        }

        // The identity of the file or folder at path as one text, the same
        // whatever path it was opened by; null where its server gives none.
        // Throws Win32Exception where it cannot be opened.
        public static string IdentityOf(string path) {
            using (SafeFileHandle file = Open(path)) {
                FileInformation information;
                if (!GetFileInformationByHandle(file, out information) || !HasIndex(information)) { return null; }
                return Identity(information);
            }
        }

        private static SafeFileHandle Open(string path) {
            SafeFileHandle file = CreateFile(path, NoAccess, ShareReadWriteDelete, IntPtr.Zero,
                OpenExisting, FlagBackupSemantics, IntPtr.Zero);
            if (file.IsInvalid) { throw new Win32Exception(Marshal.GetLastWin32Error()); }
            return file;
        }

        private static string NameOf(SafeFileHandle file) {
            StringBuilder finalPath = new StringBuilder(LongestPath);
            uint length = GetFinalPathNameByHandle(file, finalPath, (uint)finalPath.Capacity, VolumeNameNt);
            if (length == 0) { throw new Win32Exception(Marshal.GetLastWin32Error()); }
            if (length >= finalPath.Capacity) { throw new InvalidOperationException("a final path longer than Windows allows"); }
            return finalPath.ToString();
        }

        private static bool HasIndex(FileInformation information) {
            return information.IndexHigh != 0 || information.IndexLow != 0;
        }

        private static string Identity(FileInformation information) {
            return String.Format("{0:x8} {1:x8}{2:x8} {3:x8}{4:x8}", information.VolumeSerial,
                information.IndexHigh, information.IndexLow, information.CreatedHigh, information.CreatedLow);
        }

        // The final path on this machine of a file opened through a network
        // path: that of the file of the same identity on a volume here with
        // its volume's serial number. Null where there is none, so that the
        // file is another machine's. Throws IOException where a volume has
        // the number and cannot say, or two hold such a file (a volume and
        // its copy).
        private static string OnThisMachine(SafeFileHandle file) {
            FileInformation wanted;
            if (!GetFileInformationByHandle(file, out wanted) || !HasIndex(wanted)) { return null; }
            FileIdDescriptor id = new FileIdDescriptor();
            id.Size = (uint)Marshal.SizeOf(typeof(FileIdDescriptor));
            id.Index = ((ulong)wanted.IndexHigh << 32) | wanted.IndexLow;
            string traced = null;
            foreach (string root in VolumesWithSerial(wanted.VolumeSerial)) {
                using (SafeFileHandle volume = Open(root))
                using (SafeFileHandle found = OpenFileById(volume, ref id, NoAccess, ShareReadWriteDelete, IntPtr.Zero, FlagBackupSemantics)) {
                    if (found.IsInvalid) {
                        int error = Marshal.GetLastWin32Error();
                        if (error == 2 || error == 3 || error == 87) { continue; }   // no file of that index
                        throw new IOException("it is on a volume of this machine that cannot open a folder by its index (Windows error " +
                            error + "): give its path on this machine, not a share's");
                    }
                    FileInformation information;
                    if (!GetFileInformationByHandle(found, out information)) { throw new Win32Exception(Marshal.GetLastWin32Error()); }
                    if (Identity(information) != Identity(wanted)) { continue; }
                    if (traced != null) {
                        throw new IOException("two volumes of this machine hold it, one a copy of the other: give its path on this machine, not a share's");
                    }
                    traced = NameOf(found);
                }
            }
            return traced;
        }

        // The roots (\\?\Volume{...}\) of this machine's volumes that have
        // the serial number; one that gives none (no medium, no file system)
        // is passed over: nothing is shared from it.
        private static List<string> VolumesWithSerial(uint wanted) {
            List<string> roots = new List<string>();
            StringBuilder root = new StringBuilder(64);        // 49 characters and a NUL
            uint previousMode;
            SetThreadErrorMode(FailCriticalErrors, out previousMode);
            try {
                IntPtr search = FindFirstVolume(root, (uint)root.Capacity);
                if (search == new IntPtr(-1)) { throw new Win32Exception(Marshal.GetLastWin32Error()); }
                try {
                    do {
                        uint serial, longestName, flags;
                        if (GetVolumeInformation(root.ToString(), IntPtr.Zero, 0, out serial, out longestName, out flags, IntPtr.Zero, 0) &&
                                serial == wanted) {
                            roots.Add(root.ToString());
                        }
                    } while (FindNextVolume(search, root, (uint)root.Capacity));
                    int error = Marshal.GetLastWin32Error();
                    if (error != NoMoreFiles) { throw new Win32Exception(error); }
                } finally {
                    FindVolumeClose(search);
                }
            } finally {
                SetThreadErrorMode(previousMode, out previousMode);
            }
            return roots;
        }
    }
}
'@
    }
    @{
        # Change 1-staging: a stream read through it, with the CRC-32 (the
        # zip format's: reflected polynomial 0xEDB88320) of what was read.
        # Compiled because it works byte by byte over every entry extracted.
        Name   = 'Crc32Stream'
        Source = @'
namespace HELPER_NAMESPACE {
    using System;
    using System.IO;

    // Reads another stream forward, unchanged; does not own it.
    public sealed class Crc32Stream : Stream {
        private static readonly uint[] Table = MakeTable();
        private readonly Stream source;
        private uint register = 0xFFFFFFFF;

        public Crc32Stream(Stream source) {
            if (source == null) { throw new ArgumentNullException("source"); }
            this.source = source;
        }

        // The CRC-32 of the bytes read so far.
        public uint Crc32 { get { return ~register; } }

        private static uint[] MakeTable() {
            uint[] table = new uint[256];
            for (uint i = 0; i < 256; i++) {
                uint value = i;
                for (int bit = 0; bit < 8; bit++) {
                    value = ((value & 1) != 0) ? (value >> 1) ^ 0xEDB88320 : value >> 1;
                }
                table[i] = value;
            }
            return table;
        }

        public override int Read(byte[] buffer, int offset, int count) {
            int read = source.Read(buffer, offset, count);
            for (int i = offset; i < offset + read; i++) {
                register = Table[(register ^ buffer[i]) & 0xFF] ^ (register >> 8);
            }
            return read;
        }

        public override bool CanRead { get { return true; } }
        public override bool CanSeek { get { return false; } }
        public override bool CanWrite { get { return false; } }
        public override long Length { get { throw new NotSupportedException("a forward-only stream"); } }
        public override long Position {
            get { throw new NotSupportedException("a forward-only stream"); }
            set { throw new NotSupportedException("a forward-only stream"); }
        }
        public override void Flush() { }
        public override long Seek(long offset, SeekOrigin origin) { throw new NotSupportedException("a forward-only stream"); }
        public override void SetLength(long value) { throw new NotSupportedException("a read-only stream"); }
        public override void Write(byte[] buffer, int offset, int count) { throw new NotSupportedException("a read-only stream"); }
    }
}
'@
    }
    @{
        # Change 1-prompts: this process's own console window. Nothing in
        # PowerShell 5.1 or the .NET Framework reads or sets QuickEdit,
        # counts a console's processes or tells whether its window shows.
        Name   = 'ConsoleWindow'
        Source = @'
namespace HELPER_NAMESPACE {
    using System;
    using System.ComponentModel;
    using System.Runtime.InteropServices;

    public static class ConsoleWindow {
        private const int StandardInput = -10;   // STD_INPUT_HANDLE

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

        // How many processes are attached to the console, this one included
        // (the whole count, even where the list is too short to hold it).
        public static int CountProcesses() {
            uint[] processIds = new uint[16];
            uint count = GetConsoleProcessList(processIds, (uint)processIds.Length);
            if (count == 0) { throw new Win32Exception(Marshal.GetLastWin32Error()); }
            return (int)count;
        }

        public static bool IsVisible() { return IsWindowVisible(GetConsoleWindow()); }
    }
}
'@
    }
)

function Get-CompiledHelperTypeName {
    # A helper's full type name: Noctuary.Helpers.S<the SHA-256 of its
    # source as the script holds it, lower-case hex>.<Name>. Pure.
    param([string]$Name, [string]$Source)
    $sha256 = [System.Security.Cryptography.SHA256]::Create()
    try {
        $digest = $sha256.ComputeHash([System.Text.Encoding]::UTF8.GetBytes($Source))
    } finally {
        $sha256.Dispose()
    }
    $hex = -join ($digest | ForEach-Object { $_.ToString('x2') })
    return 'Noctuary.Helpers.S{0}.{1}' -f $hex, $Name
}

function Initialize-CompiledHelper {
    # Compiles, in one Add-Type call, every helper whose type is not loaded
    # in this process, and returns one record a helper: Name, TypeName,
    # Loaded (already loaded by an earlier run) and Seconds (the one call's
    # time for a helper it compiled, $null for one already loaded). A
    # compile that fails throws, naming the compiler's first error.
    param([object[]]$Helpers)
    $records = @()
    $sourcesToCompile = @()
    foreach ($helper in $Helpers) {
        $typeName = Get-CompiledHelperTypeName -Name $helper['Name'] -Source $helper['Source']
        $loaded = $null -ne ($typeName -as [type])
        if (-not $loaded) {
            $namespace = $typeName.Substring(0, $typeName.LastIndexOf('.'))
            $sourcesToCompile += $helper['Source'].Replace($CompiledHelperNamespaceToken, $namespace)
        }
        $records += @{ Name = $helper['Name']; TypeName = $typeName; Loaded = $loaded; Seconds = $null }
    }
    if ($sourcesToCompile.Count -gt 0) {
        $stopwatch = [System.Diagnostics.Stopwatch]::StartNew()
        try {
            Add-Type -TypeDefinition ($sourcesToCompile -join "`n") -Language CSharp -ErrorAction Stop
        } catch {
            throw ("the compiled helpers could not be compiled:`n{0}" -f (Get-ErrorMessage $_.Exception))
        }
        $stopwatch.Stop()
        foreach ($record in ($records | Where-Object { -not $_.Loaded })) {
            if ($null -eq ($record.TypeName -as [type])) {
                throw ("the compiled helpers were compiled, but this is not loaded:`n{0}" -f $record.TypeName)
            }
            $record.Seconds = $stopwatch.Elapsed.TotalSeconds
        }
    }
    return ,$records
}

function Write-CompiledHelperRecord {
    # One run-log line a helper: compiled with the one call's time, or
    # already loaded in this process by an earlier run; its type name.
    param([object[]]$Records)
    foreach ($record in $Records) {
        if ($record.Loaded) {
            $how = 'already loaded in this process, same source'
        } else {
            $how = 'compiled in one call, {0} s' -f
                $record.Seconds.ToString('0.000', [Globalization.CultureInfo]::InvariantCulture)
        }
        Write-RunLogField 'Helper' ("{0}: {1}`n{2}" -f $record.Name, $how, $record.TypeName)
    }
}

function Get-CompiledHelperType {
    # The loaded type of the helper of that name in $CompiledHelpers; throws
    # where it has not been compiled (Initialize-CompiledHelper).
    param([string]$Name)
    $helper = @($CompiledHelpers | Where-Object { $_['Name'] -eq $Name })[0]
    return [type](Get-CompiledHelperTypeName -Name $helper['Name'] -Source $helper['Source'])
}

function New-ZipPartStream {
    # The compiled ZipPartStream over the zip parts given, in order.
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '',
        Justification = 'Makes a stream that reads; changes nothing outside it.')]
    param([string[]]$Paths)
    return (New-Object -TypeName (Get-CompiledHelperType -Name 'ZipPartStream').FullName -ArgumentList (, [string[]]$Paths))
}
#endregion FUNCTIONS: CompiledHelpers

#region FUNCTIONS: CommandLine
# Change 1-command-line: the parameters given, the refusals of how the run
# was called, the input's path and the case indicator file checked, and the
# output parent chosen ("Command line and removed behaviours"; ADR 0003,
# 0008). A refusal is thrown, its cause starting with $RefusalPrefix: the
# run is STOPPED (exit 3) before its run folder exists, so the cause goes to
# the console alone.

function Read-CommandLine {
    # The step 'reading the command line'. Keeps the caller's
    # $PSDefaultParameterValues for the run log and clears it for the run;
    # keeps each common parameter given for the run log; refuses a call
    # noctuary does not take; keeps each parameter given in
    # $Run.Arguments and whether the run is a prompted one in $Run.Prompted;
    # checks that the input is there and reads the case indicator file. Where
    # the input leads is checked once the helpers are compiled
    # (Assert-InputLocation), the other parameters' values by the steps that
    # use them ($CommandLineParameters, CheckedBy).
    param([hashtable]$Run, [System.Collections.IDictionary]$BoundParameters)
    Write-ConsoleOpening   # before a prompted run's questions
    $callerDefaults = Get-CallerParameterDefault
    $Run.CallerParameterDefaults = @(Format-ParameterDefault -Defaults $callerDefaults)
    # A variable of the script's own scope hides the caller's from every
    # command the script calls, and leaves the caller's session as it was.
    $script:PSDefaultParameterValues = @{}

    # A common parameter, typed or bound by the caller's defaults, is taken
    # and changes nothing: MAIN sets the preference variables it would set.
    $Run.CommonParameters = @(Format-CommonParameter -Bound $BoundParameters -Parameters $CommandLineParameters)

    $refusals = @(Get-CommandLineRefusal -Given $BoundParameters -Parameters $CommandLineParameters)
    if ($refusals.Count -gt 0) { throw ($RefusalPrefix + ($refusals -join "`n")) }
    $Run.Arguments = ConvertTo-RunArgument -Given $BoundParameters -Parameters $CommandLineParameters
    $Run.Prompted = Test-PromptedRun -Arguments $Run.Arguments -Parameters $CommandLineParameters
    if ($Run.Prompted) {
        # It was given no value to check below.
        Read-PromptedRunInput -Run $Run
        return
    }

    if (-not $Run.Arguments.ContainsKey('InputPath')) {
        throw ("{0}-InputPath is needed:`na run given any other parameter never prompts" -f $RefusalPrefix)
    }
    $Run.InputFullPath = Resolve-InputPath -Text $Run.Arguments['InputPath']

    if ($Run.Arguments.ContainsKey('IndicatorPath')) {
        $indicatorFullPath = Resolve-GivenPath -ParameterName 'IndicatorPath' -Text $Run.Arguments['IndicatorPath']
        $Run.CaseIndicators = @(Read-CaseIndicatorFile -Path $indicatorFullPath)
    }
}

function Resolve-InputPath {
    # The input's full path from the text given for it, on the command line
    # or as an answer. Refuses one where nothing is.
    param([string]$Text)
    $inputFullPath = Resolve-GivenPath -ParameterName 'InputPath' -Text $Text
    if (-not (Test-Path -LiteralPath $inputFullPath)) {
        throw ("{0}-InputPath {1}:`nnothing there, or it cannot be reached" -f $RefusalPrefix, $inputFullPath)
    }
    return $inputFullPath
}

function Get-CallerParameterDefault {
    # The caller's $PSDefaultParameterValues, read before the script clears
    # it for the run; $null where the caller has none.
    $variable = Get-Variable -Name 'PSDefaultParameterValues' -ErrorAction SilentlyContinue
    if ($null -eq $variable) { return $null }
    return $variable.Value
}

function Format-ParameterDefault {
    # Each entry of a $PSDefaultParameterValues as "<key> = <value>", in
    # the order of the keys, for the run log.
    param([System.Collections.IDictionary]$Defaults)
    if ($null -eq $Defaults) { return }
    foreach ($key in ($Defaults.Keys | Sort-Object)) { '{0} = {1}' -f $key, $Defaults[$key] }
}

function Format-CommonParameter {
    # Each common parameter among -Bound (the parameters bound, name to
    # value), for the run log, in name order: -Name for a switch given,
    # -Name:$false for one given as off, else -Name 'value'. Every name
    # bound that is neither a row of -Parameters (rows as
    # $CommandLineParameters) nor the parameter that collects unknown
    # arguments is a common one: the param() block declares nothing else.
    # Pure, bar that parameter's name (CONFIG).
    param([System.Collections.IDictionary]$Bound, [object[]]$Parameters)
    $parameterNames = @($Parameters | ForEach-Object { $_['Name'] })
    foreach ($name in ($Bound.Keys | Sort-Object)) {
        if ($parameterNames -contains $name -or $name -eq $UnknownArgumentParameterName) { continue }
        $value = $Bound[$name]
        if ($value -is [System.Management.Automation.SwitchParameter]) {
            if ($value.IsPresent) { '-' + $name } else { '-{0}:$false' -f $name }
        } else {
            "-{0} '{1}'" -f $name, $value
        }
    }
}

function Get-CommandLineRefusal {
    # Why noctuary refuses a call, one reason a line; nothing where it takes
    # it. -Given: each parameter bound, name to value; a common parameter
    # among them is taken. -Parameters: rows as $CommandLineParameters.
    # Pure, bar the name of the parameter that collects unknown arguments
    # (CONFIG).
    param([System.Collections.IDictionary]$Given, [object[]]$Parameters)
    if ($Given.ContainsKey($UnknownArgumentParameterName)) {
        $quoted = @($Given[$UnknownArgumentParameterName] | ForEach-Object { "'{0}'" -f $_ })
        "arguments noctuary does not take:`n  {0}" -f ($quoted -join ' ')
    }
    $arguments = ConvertTo-RunArgument -Given $Given -Parameters $Parameters
    $noCsvGiven = @($Parameters | Where-Object { $_['Format'] -eq 'no-csv' -and $arguments.ContainsKey($_['Name']) })
    $otherFormats = @($Parameters | Where-Object { $_['Format'] -eq 'other-format' })
    $otherFormatsGiven = @($otherFormats | Where-Object { $arguments.ContainsKey($_['Name']) })
    if ($noCsvGiven.Count -gt 0 -and $otherFormatsGiven.Count -eq 0) {
        "-{0} without {1}:`n  the run would write no output" -f $noCsvGiven[0]['Name'],
            (@($otherFormats | ForEach-Object { '-' + $_['Name'] }) -join ' or ')
    }
}

function ConvertTo-RunArgument {
    # $Run.Arguments from the parameters given: each row of -Parameters
    # given, its name to its text ('text') or to $true ('switch'). A switch
    # given as off (-JsonLines:$false) is left out, as not given. Pure.
    param([System.Collections.IDictionary]$Given, [object[]]$Parameters)
    $arguments = @{}
    foreach ($parameter in $Parameters) {
        $name = $parameter['Name']
        if (-not $Given.ContainsKey($name)) { continue }
        if ($parameter['Value'] -eq 'switch') {
            if ([bool]$Given[$name]) { $arguments[$name] = $true }
        } else {
            $arguments[$name] = [string]$Given[$name]
        }
    }
    return $arguments
}

function Test-PromptedRun {
    # Whether a run is a prompted one: no parameter given bar those that
    # keep it prompted (-Parameters' Run). Pure.
    param([hashtable]$Arguments, [object[]]$Parameters)
    foreach ($parameter in $Parameters) {
        if ($Arguments.ContainsKey($parameter['Name']) -and $parameter['Run'] -ne 'keeps-prompted') { return $false }
    }
    return $true
}

function Resolve-GivenPath {
    # A path given on the command line as a full file-system path, resolved
    # by PowerShell against its current location, never as a wildcard.
    # Refuses text that is empty or no file-system path.
    param([string]$ParameterName, [string]$Text)
    if ([string]::IsNullOrWhiteSpace($Text)) {
        throw ('{0}-{1} was given no value' -f $RefusalPrefix, $ParameterName)
    }
    $provider = $null
    $drive = $null
    try {
        $fullPath = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($Text, [ref]$provider, [ref]$drive)
    } catch {
        throw ("{0}-{1} '{2}'`nis not a path: {3}" -f $RefusalPrefix, $ParameterName, $Text, (Get-ErrorMessage $_.Exception))
    }
    if ($provider.Name -ne 'FileSystem') {
        throw ("{0}-{1} '{2}'`nis not a file-system path" -f $RefusalPrefix, $ParameterName, $Text)
    }
    return $fullPath
}

function ConvertTo-ComparablePath {
    # A full path in the form Test-PathInside compares: backslashes, and no
    # separator at its end.
    param([string]$Path)
    return $Path.Replace('/', '\').TrimEnd('\')
}

function Get-FinalPath {
    # The final path of a file or folder that is there (the FinalPath
    # helper): \Device\<volume>\..., one text for one place, whatever
    # junction, link, short name, \\?\ form, drive mapping or share of this
    # machine -Path, a full path, goes through. Throws where it cannot be
    # read, and where it is a share of this machine that cannot be traced to
    # its folder. Another server's is \Device\Mup\<server>\<share>\...:
    # two names of one server give two (Get-OutputFinalPath).
    param([string]$Path)
    return (Get-CompiledHelperType -Name 'FinalPath')::Of((ConvertTo-ExtendedLengthPath $Path))
}

function Get-FinalPathToCreate {
    # The final path a folder has, or would have once made: that of the
    # nearest folder above it that is there, then the names not there yet,
    # which can lead nowhere else. Throws where nothing above is there, or
    # where one cannot be opened for any other reason.
    param([string]$Path)
    $notThere = @(2, 3)   # ERROR_FILE_NOT_FOUND, ERROR_PATH_NOT_FOUND
    $existing = $Path
    $finalPath = $null
    while ($null -eq $finalPath) {
        try {
            $finalPath = Get-FinalPath -Path $existing
        } catch {
            $cause = $_.Exception.GetBaseException()
            if ($cause -isnot [System.ComponentModel.Win32Exception] -or $notThere -notcontains $cause.NativeErrorCode) { throw }
            $above = [System.IO.Path]::GetDirectoryName($existing)
            if ([string]::IsNullOrEmpty($above)) { throw }
            $existing = $above
        }
    }
    $namesNotThere = $Path.Substring($existing.Length).Trim('\')
    if ($namesNotThere -eq '') { return $finalPath }
    return $finalPath.TrimEnd('\') + '\' + $namesNotThere
}

function Get-OutputFinalPath {
    # The final path of a folder to write to (Get-FinalPathToCreate), to
    # compare with -InputFinalPath, the input's (or $null). Where both are on
    # another server, whose folder can be reached by two names or shares, and
    # -Path or a folder above it is the input by its identity, it is given as
    # a place inside -InputFinalPath. Throws as Get-FinalPathToCreate does.
    param([string]$Path, [string]$InputFinalPath)
    $networkPrefix = '\Device\Mup\'
    $finalPath = Get-FinalPathToCreate -Path $Path
    foreach ($place in @($finalPath, $InputFinalPath)) {
        if (-not $place.StartsWith($networkPrefix, [StringComparison]::OrdinalIgnoreCase)) { return $finalPath }
    }
    $helper = Get-CompiledHelperType -Name 'FinalPath'
    $inputIdentity = $helper::IdentityOf('\\?\UNC\' + $InputFinalPath.Substring($networkPrefix.Length))
    if ($null -eq $inputIdentity) { return $finalPath }
    # A folder not there, or closed to this account, is not the input, which
    # was opened just above.
    $notTheInput = @(2, 3, 5)   # ERROR_FILE_NOT_FOUND, ERROR_PATH_NOT_FOUND, ERROR_ACCESS_DENIED
    $names = $finalPath.Substring($networkPrefix.Length).TrimEnd('\').Split('\')
    for ($count = $names.Count; $count -ge 2; $count--) {   # down to <server>\<share>
        try {
            $identity = $helper::IdentityOf('\\?\UNC\' + ($names[0..($count - 1)] -join '\'))
        } catch {
            $cause = $_.Exception.GetBaseException()
            if ($cause -isnot [System.ComponentModel.Win32Exception] -or $notTheInput -notcontains $cause.NativeErrorCode) { throw }
            continue
        }
        if ($identity -eq $inputIdentity) {
            $namesBelow = @($names | Select-Object -Skip $count)
            return ((@($InputFinalPath.TrimEnd('\')) + $namesBelow) -join '\')
        }
    }
    return $finalPath
}

function Test-PathInside {
    # Whether -Path is -Folder or inside it, both final paths (Get-FinalPath,
    # Get-OutputFinalPath), compared without regard to case. Pure.
    param([string]$Path, [string]$Folder)
    $comparablePath = ConvertTo-ComparablePath $Path
    $comparableFolder = ConvertTo-ComparablePath $Folder
    return ($comparablePath.Equals($comparableFolder, [StringComparison]::OrdinalIgnoreCase) -or
        $comparablePath.StartsWith($comparableFolder + '\', [StringComparison]::OrdinalIgnoreCase))
}

function Get-InputLocationRefusal {
    # Why an input is refused for where it leads: inside the analysis
    # machine's Windows folder, to its system volume's root, or somewhere
    # that cannot be read. $null where none of these. Every path full.
    param([string]$InputPath, [string]$WindowsFolder, [string]$SystemVolumeRoot)
    try {
        $inputFinalPath = Get-FinalPath -Path $InputPath
    } catch {
        return ("-InputPath {0}:`nwhere it leads could not be read:`n{1}" -f $InputPath, (Get-ErrorMessage $_.Exception))
    }
    if (Test-PathInside -Path $inputFinalPath -Folder (Get-FinalPath -Path $WindowsFolder)) {
        return ("-InputPath {0}`nis inside the Windows folder {1}" -f $InputPath, $WindowsFolder)
    }
    if ((ConvertTo-ComparablePath $inputFinalPath).Equals((ConvertTo-ComparablePath (Get-FinalPath -Path $SystemVolumeRoot)),
            [StringComparison]::OrdinalIgnoreCase)) {
        return ("-InputPath {0}`nis the system volume's root" -f $InputPath)
    }
    return $null
}

function Assert-InputLocation {
    # The step 'checking where the input leads': refuses an input inside
    # this machine's Windows folder, or its system volume's root. After the
    # helpers are compiled, which it needs.
    param([string]$InputPath)
    $refusal = Get-InputLocationRefusal -InputPath $InputPath -WindowsFolder ([Environment]::GetFolderPath('Windows')) `
        -SystemVolumeRoot ([System.IO.Path]::GetPathRoot([Environment]::SystemDirectory))
    if ($null -ne $refusal) { throw ($RefusalPrefix + $refusal) }
}

function Select-OutputParent {
    # The default output parent: the first of -Candidates (rows @{ Name;
    # Path; FinalPath; Problem }, in order; Path $null where the candidate
    # has no file-system folder; FinalPath $null, and Problem why, where it
    # could not be read) whose run folder would sit neither inside
    # -InputFolder (the input where it is a folder, else $null) nor inside
    # -WindowsFolder, both final paths. Returns @{ Path; Skipped }: Path
    # $null where none can be used; Skipped, "<name> <path>: <why>" for each
    # candidate passed over. Pure.
    param([object[]]$Candidates, [string]$InputFolder, [string]$WindowsFolder)
    $skipped = @()
    foreach ($candidate in $Candidates) {
        $path = $candidate['Path']
        if ([string]::IsNullOrEmpty($path)) {
            $skipped += ('{0}: not a file-system folder' -f $candidate['Name'])
        } elseif ($null -eq $candidate['FinalPath']) {
            $skipped += ("{0} {1}:`n  where it leads could not be read: {2}" -f $candidate['Name'], $path, $candidate['Problem'])
        } elseif (-not [string]::IsNullOrEmpty($InputFolder) -and (Test-PathInside -Path $candidate['FinalPath'] -Folder $InputFolder)) {
            $skipped += ("{0} {1}:`n  the run folder would sit inside the input" -f $candidate['Name'], $path)
        } elseif (Test-PathInside -Path $candidate['FinalPath'] -Folder $WindowsFolder) {
            $skipped += ("{0} {1}:`n  the run folder would sit inside the Windows folder" -f $candidate['Name'], $path)
        } else {
            return @{ Path = $path; Skipped = $skipped }
        }
    }
    return @{ Path = $null; Skipped = $skipped }
}

function Get-OutputParent {
    # The step 'choosing the output parent'. A given -OutputPath is used as
    # given, created where it does not exist, and refused where its run
    # folder would sit inside the input (by their final paths, read before
    # anything is created), where it is a file or where it cannot be
    # created. Otherwise the default: the current directory, the
    # script's folder, then %TEMP%, by Select-OutputParent, each skipped
    # one kept in $Run.OutputParentsSkipped. A folder that cannot be written
    # stops the run when the run folder is created in it.
    param([hashtable]$Run)
    $inputFolder = $null
    if (Test-Path -LiteralPath $Run.InputFullPath -PathType Container) { $inputFolder = Get-FinalPath -Path $Run.InputFullPath }
    if ($Run.Arguments.ContainsKey('OutputPath')) {
        $givenPath = Resolve-GivenPath -ParameterName 'OutputPath' -Text $Run.Arguments['OutputPath']
        try {
            # Normalised once (a trailing dot or space goes), so that the
            # path checked is the path used.
            $outputParent = [System.IO.Path]::GetFullPath($givenPath)
            $outputFinalPath = Get-OutputFinalPath -Path $outputParent -InputFinalPath $inputFolder
        } catch {
            throw ("{0}-OutputPath {1}:`nwhere it leads could not be read:`n{2}" -f $RefusalPrefix, $givenPath, (Get-ErrorMessage $_.Exception))
        }
        if ($null -ne $inputFolder -and (Test-PathInside -Path $outputFinalPath -Folder $inputFolder)) {
            throw ("{0}-OutputPath {1}:`nthe run folder would sit inside the input" -f $RefusalPrefix, $outputParent)
        }
        if (Test-Path -LiteralPath $outputParent -PathType Leaf) {
            throw ("{0}-OutputPath {1}`nis a file" -f $RefusalPrefix, $outputParent)
        }
        if (-not (Test-Path -LiteralPath $outputParent -PathType Container)) {
            try {
                $null = [System.IO.Directory]::CreateDirectory($outputParent)
            } catch {
                throw ("{0}-OutputPath {1}`ncannot be created:`n{2}" -f $RefusalPrefix, $outputParent, (Get-ErrorMessage $_.Exception))
            }
        }
        return $outputParent
    }
    $location = Get-Location
    $currentDirectory = $null
    if ($location.Provider.Name -eq 'FileSystem') { $currentDirectory = [System.IO.Path]::GetFullPath($location.ProviderPath) }
    $temporaryFolder = $null
    if (-not [string]::IsNullOrEmpty($env:TEMP)) { $temporaryFolder = [System.IO.Path]::GetFullPath($env:TEMP) }
    $candidates = @(
        @{ Name = 'the current directory'; Path = $currentDirectory }
        @{ Name = 'the script''s folder'; Path = [System.IO.Path]::GetDirectoryName($Run.ScriptPath) }
        @{ Name = '%TEMP%'; Path = $temporaryFolder }
    )
    foreach ($candidate in $candidates) {
        $candidate['FinalPath'] = $null
        if ([string]::IsNullOrEmpty($candidate['Path'])) { continue }
        try {
            $candidate['FinalPath'] = Get-OutputFinalPath -Path $candidate['Path'] -InputFinalPath $inputFolder
        } catch {
            $candidate['Problem'] = Get-ErrorMessage $_.Exception
        }
    }
    $choice = Select-OutputParent -Candidates $candidates -InputFolder $inputFolder `
        -WindowsFolder (Get-FinalPath -Path ([Environment]::GetFolderPath('Windows')))
    $Run.OutputParentsSkipped = @($choice['Skipped'])
    if ($null -eq $choice['Path']) {
        throw ((@('{0}no output parent can be used; give -OutputPath:' -f $RefusalPrefix) + $choice['Skipped']) -join "`n")
    }
    return $choice['Path']
}

function Read-CaseIndicatorFile {
    # The case indicators in the file -IndicatorPath names (ADR 0008).
    # Refuses a file that is not there, cannot be read, is not UTF-8 or
    # holds a line with a control character.
    param([string]$Path)
    if (-not (Test-Path -LiteralPath $Path -PathType Leaf)) {
        throw ("{0}-IndicatorPath {1}:`nno such file" -f $RefusalPrefix, $Path)
    }
    # Strict: a byte sequence that is not UTF-8 throws, never becomes U+FFFD.
    $strictUtf8 = New-Object System.Text.UTF8Encoding -ArgumentList $false, $true
    try {
        $text = $strictUtf8.GetString([System.IO.File]::ReadAllBytes($Path))
    } catch {
        throw ("{0}-IndicatorPath {1}`ncannot be read as UTF-8:`n{2}" -f $RefusalPrefix, $Path, (Get-ErrorMessage $_.Exception))
    }
    $indicators = ConvertFrom-CaseIndicatorText -Text $text
    $problems = @($indicators['Problems'])
    if ($problems.Count -gt 0) {
        $shown = @($problems | Select-Object -First $CaseIndicatorProblemsShown)
        if ($problems.Count -gt $shown.Count) { $shown += ('and {0} more lines' -f ($problems.Count - $shown.Count)) }
        throw ((@('{0}-IndicatorPath {1}:' -f $RefusalPrefix, $Path) + $shown) -join "`n")
    }
    return $indicators['Values']
}

function ConvertFrom-CaseIndicatorText {
    # The case indicators in a case indicator file's text (ADR 0008): one
    # literal value per line, lines ending CRLF or LF, a leading BOM not
    # part of the first; blank lines and lines starting # skipped. Returns
    # @{ Values; Problems }: Problems names each line holding a control
    # character (a tab or a lone CR among them) by its number and the
    # character's code. Pure.
    param([string]$Text)
    if ($Text.Length -gt 0 -and $Text[0] -eq [char]0xFEFF) { $Text = $Text.Substring(1) }
    $values = @()
    $problems = @()
    $lineNumber = 0
    foreach ($line in ($Text -split '\r?\n')) {
        $lineNumber++
        $controlCharacters = @($line.ToCharArray() | Where-Object { [char]::IsControl($_) })
        if ($controlCharacters.Count -gt 0) {
            $problems += ('line {0} holds the control character U+{1:X4}' -f $lineNumber, [int]$controlCharacters[0])
        } elseif (-not [string]::IsNullOrWhiteSpace($line) -and -not $line.StartsWith('#', [StringComparison]::Ordinal)) {
            $values += $line
        }
    }
    return @{ Values = $values; Problems = $problems }
}
#endregion FUNCTIONS: CommandLine

#region FUNCTIONS: Prompts
# Change 1-prompts: a prompted run's questions ("Command line and removed
# behaviours", Q4), QuickEdit kept off while the run works, and the closing
# prompt ("The display", Q12). A Ctrl+C at a question stops the run as one
# during the work does: PowerShell stops the script, and MAIN's finally ends
# it (STOPPED, exit 3).

function Read-PromptedRunInput {
    # A prompted run's questions up front: the input, kept in
    # $Run.InputFullPath, and the date window, kept in $Run.DateWindow, each
    # shown as the run took it; QuickEdit is cleared after the last. Refuses
    # a run with nobody to answer.
    param([hashtable]$Run)
    $nobodyBecause = Get-NobodyToAnswerCause -InputRedirected ([Console]::IsInputRedirected) `
        -OutputRedirected ([Console]::IsOutputRedirected) -ProcessArguments ([System.Environment]::GetCommandLineArgs()) -ScriptPath $Run.ScriptPath
    if ($null -ne $nobodyBecause) {
        throw ("{0}-InputPath is needed:`nnobody can be asked for the input, since`n{1}" -f $RefusalPrefix, $nobodyBecause)
    }
    # Compiled before the first question, so that nothing but a call stands
    # between the last answer and QuickEdit cleared.
    $Run.CompiledHelpers = Initialize-ConsoleWindowHelper
    Write-ConsoleSection -Title 'Input'
    $Run.InputFullPath = Read-AcceptedAnswer -Run $Run -Subject 'Input' -Question @(
        'The path of the input, with no default: a collection''s zip, the folder of a'
        '  split zip''s parts, an extracted collection''s folder, or a loose file'
    ) -Expected @('the path of a file or folder that is there and can be reached') `
        -GetMeaning { param($Text) ConvertFrom-InputAnswer -Text $Text }
    Write-ConsoleField 'Input' $Run.InputFullPath
    Write-ConsoleSection -Title 'Date window'
    $Run.DateWindow = Read-DateWindowAnswer -Run $Run
    Disable-QuickEdit -Run $Run
    Write-ConsoleField 'Date window' (Format-DateWindow -DateWindow $Run.DateWindow)
}

function Get-NobodyToAnswerCause {
    # Why nobody can answer a question, or $null where somebody can. A shell
    # started -NonInteractive shows it on its command line alone. Pure.
    param([bool]$InputRedirected, [bool]$OutputRedirected, [string[]]$ProcessArguments, [string]$ScriptPath)
    if ($InputRedirected) { return 'its input is redirected' }
    if ($OutputRedirected) { return 'its output is redirected' }
    if (Test-ShellStartedWith -ProcessArguments $ProcessArguments -ScriptPath $ScriptPath -SwitchName '-NonInteractive' -ShortestForm '-noni') {
        return 'its shell was started with -NonInteractive'
    }
    return $null
}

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

function Write-ConsoleSection {
    # A section's opening on the console: a blank line, a rule, the title.
    param([string]$Title)
    Write-ConsoleLine
    Write-ConsoleLine ('-' * 79)
    Write-ConsoleLine $Title
}

function Read-AcceptedAnswer {
    # Asks a question until its answer is accepted, and returns what the
    # answer means. -Question and -Expected: the lines of the question and of
    # what follows "Invalid input: ". -GetMeaning: a script block that is
    # given the text typed and returns @{ Accepted; Value }, Value a text or
    # $null for none. The question goes to the run log once, and every answer
    # under -Subject, as typed and as taken.
    param([hashtable]$Run, [string]$Subject, [string[]]$Question, [string[]]$Expected, [scriptblock]$GetMeaning)
    Add-RunLogField -Run $Run -Label 'Question' -Value ($Question -join "`n")
    while ($true) {
        foreach ($line in $Question) { Write-ConsoleLine $line }
        $typed = Read-PromptLine
        $meaning = & $GetMeaning $typed
        if ($meaning.Accepted) {
            if ($null -eq $meaning.Value) { $taken = 'none' } else { $taken = $meaning.Value }
            Add-RunLogField -Run $Run -Label 'Answer' -Value ("{0}: '{1}'`ntaken as: {2}" -f $Subject, $typed, $taken)
            return $meaning.Value
        }
        Add-RunLogField -Run $Run -Label 'Answer' -Value ("{0}: '{1}'`nnot accepted, asked again" -f $Subject, $typed)
        foreach ($line in (('Invalid input: ' + ($Expected -join "`n  ")) -split "`n")) { Write-ConsoleLine $line }
    }
}

function Read-PromptLine {
    # One line typed at "> ". Throws where the console's input has ended. A
    # question left open (a Ctrl+C at it) has its line ended, so that the
    # run's ending starts on one of its own.
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSAvoidUsingWriteHost', '',
        Justification = 'The console lines are the host''s by design, never the pipeline''s.')]
    param()
    Write-Host '> ' -NoNewline
    $lineEnded = $false
    try {
        $typed = Read-Host
        $lineEnded = $true
    } finally {
        if (-not $lineEnded) { Write-ConsoleLine }
    }
    if ($null -eq $typed) { throw 'a question was not answered: the console''s input has ended' }
    return $typed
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

function ConvertFrom-InputAnswer {
    # What an answer to the input's question means: the input's full path,
    # accepted where something is there. Any refusal of the text is an answer
    # not accepted.
    param([string]$Text)
    try {
        return @{ Accepted = $true; Value = (Resolve-InputPath -Text (Get-UnquotedPath -Text $Text)) }
    } catch {
        return @{ Accepted = $false; Value = $null }
    }
}

function Get-UnquotedPath {
    # A path typed, or pasted by Explorer's "Copy as path", without the pair
    # of double quotes around it, which no path holds; else the text as it
    # is. Pure.
    param([string]$Text)
    if ($Text -match '^\s*"([^"]*)"\s*$') { return $Matches[1] }
    return $Text
}

function Read-DateWindowAnswer {
    # The date window from a prompted run's two answers (New-DateWindow), or
    # $null for none. An end before the start asks for both again.
    param([hashtable]$Run)
    while ($true) {
        $startText = Read-AcceptedAnswer -Run $Run -Subject 'Date window, start' -Expected $DateWindowBoundForms `
            -Question (@('The first time to keep (default: none):') + @($DateWindowBoundForms | ForEach-Object { '  ' + $_ })) `
            -GetMeaning { param($Text) ConvertFrom-DateWindowBoundAnswer -Text $Text -ParameterName 'StartUtc' }
        $endText = Read-AcceptedAnswer -Run $Run -Subject 'Date window, end' -Expected $DateWindowBoundForms `
            -Question @('The last time to keep, in the same forms (default: none); a day, minute or', '  second is kept whole') `
            -GetMeaning { param($Text) ConvertFrom-DateWindowBoundAnswer -Text $Text -ParameterName 'EndUtc' }
        try {
            return New-DateWindow -StartText $startText -EndText $endText
        } catch {
            # Each bound was accepted by itself: what is left is their order.
            Add-RunLogField -Run $Run -Label 'Answer' -Value "Date window: its end is before its start`nnot accepted, both asked again"
            Write-ConsoleLine 'Invalid input: an end that is not before the start; both are asked again'
        }
    }
}

function ConvertFrom-DateWindowBoundAnswer {
    # What an answer to a date window question means: $null (no bound) for a
    # blank one, else the text, accepted where it is a bound. Pure.
    param([string]$Text, [string]$ParameterName)
    $boundText = $Text.Trim()
    if ($boundText -eq '') { return @{ Accepted = $true; Value = $null } }
    try {
        $null = ConvertFrom-DateWindowBoundText -Text $boundText -ParameterName $ParameterName
        return @{ Accepted = $true; Value = $boundText }
    } catch {
        return @{ Accepted = $false; Value = $null }
    }
}

function Read-Choice {
    # A question answered by a number: returns the Answer of the row of
    # -Choices (@{ Answer; Text }) chosen, -DefaultAnswer for a blank answer.
    param([hashtable]$Run, [string]$Subject, [string[]]$Question, [hashtable[]]$Choices, [string]$DefaultAnswer)
    $numbers = @(1..$Choices.Count)
    $choiceLines = @(foreach ($number in $numbers) {
        $choice = $Choices[$number - 1]
        if ($choice['Answer'] -eq $DefaultAnswer) { $mark = ' (default)' } else { $mark = '' }
        '  {0}. {1}{2}' -f $number, $choice['Text'], $mark
    })
    return (Read-AcceptedAnswer -Run $Run -Subject $Subject -Question ($Question + $choiceLines) `
        -Expected @('enter one of ' + ($numbers -join ' ')) `
        -GetMeaning { param($Text) ConvertFrom-ChoiceAnswer -Text $Text -Choices $Choices -DefaultAnswer $DefaultAnswer })
}

function ConvertFrom-ChoiceAnswer {
    # What an answer to a numbered question means: the Answer of the choice
    # of that number, or -DefaultAnswer for a blank one. Pure.
    param([string]$Text, [hashtable[]]$Choices, [string]$DefaultAnswer)
    $numberText = $Text.Trim()
    if ($numberText -eq '') { return @{ Accepted = $true; Value = $DefaultAnswer } }
    foreach ($number in 1..$Choices.Count) {
        if ($numberText -ceq [string]$number) { return @{ Accepted = $true; Value = $Choices[$number - 1]['Answer'] } }
    }
    return @{ Accepted = $false; Value = $null }
}

function Read-MissingToolChoice {
    # A prompted run's question for the tools still missing (ADR 0009): give
    # a folder, stop, or go on without them. Returns @{ Choice = 'folder',
    # 'stop' or 'continue'; Folder = the folder given, else $null }.
    param([hashtable]$Run, [string[]]$MissingNames, [string]$PlaceLookedIn)
    Restore-QuickEdit -Run $Run
    Write-ConsoleSection -Title 'Tools'
    $folder = $null
    do {
        $choice = Read-Choice -Run $Run -Subject 'Missing tools' -Choices $MissingToolChoices -DefaultAnswer 'stop' -Question @(
            'The input needs tools that were not found: {0}' -f ($MissingNames -join ', ')
            '  looked in {0}' -f $PlaceLookedIn
            'What next?')
        if ($choice -eq 'folder') {
            $folder = Read-AcceptedAnswer -Run $Run -Subject 'Tools folder' `
                -Question @('The path of the folder holding the tools (blank: back to the choices)') `
                -Expected @('the path of a folder that is there and can be listed') `
                -GetMeaning { param($Text) ConvertFrom-ToolsFolderAnswer -Text $Text }
        }
    } while ($choice -eq 'folder' -and $null -eq $folder)
    if ($choice -eq 'folder') { Write-ConsoleField 'Tools folder' $folder }
    if ($choice -eq 'continue') { Write-ConsoleField 'Going without' ($MissingNames -join ', ') }
    Disable-QuickEdit -Run $Run
    return @{ Choice = $choice; Folder = $folder }
}

function ConvertFrom-ToolsFolderAnswer {
    # What an answer to the tools folder's question means: $null for a blank
    # one, else the folder's full path, accepted where it can be listed. Any
    # refusal of the text is an answer not accepted.
    param([string]$Text)
    if ($Text.Trim() -eq '') { return @{ Accepted = $true; Value = $null } }
    try {
        $folder = Resolve-GivenPath -ParameterName 'ToolsFolder' -Text (Get-UnquotedPath -Text $Text)
        $null = [System.IO.Directory]::GetFileSystemEntries($folder)
        return @{ Accepted = $true; Value = $folder }
    } catch {
        return @{ Accepted = $false; Value = $null }
    }
}

function Confirm-LittleFreeSpace {
    # A prompted run's question whether to go on with little free space.
    # -Places: those short of it, rows as Get-FreeSpaceWarning's. Throws
    # where the answer is to stop.
    param([hashtable]$Run, [object[]]$Places)
    Restore-QuickEdit -Run $Run
    Write-ConsoleSection -Title 'Free space'
    $question = @('Less than {0} bytes free for:' -f (Format-Count $FreeSpaceLeastBytes))
    foreach ($place in $Places) {
        $question += '  {0}: {1} bytes' -f $place.Name, (Format-Count $place.FreeBytes)
        $question += '    {0}' -f $place.Path
    }
    $choice = Read-Choice -Run $Run -Subject 'Free space' -Question ($question + 'What next?') -Choices $FreeSpaceChoices -DefaultAnswer 'stop'
    if ($choice -eq 'stop') { throw "stopped at the question whether to go on`nwith little free space" }
    Disable-QuickEdit -Run $Run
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
        Write-ConsoleField 'QuickEdit' $outcome
    }
    # A run log that cannot be written is told of as its ending is written.
    try { Add-RunLogField -Run $Run -Label 'QuickEdit' -Value $outcome } catch { }
    $Run.ConsoleModeFound = $null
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

function Wait-ClosingPrompt {
    # Holds the window open once the run is over, where it would close with
    # it, until a Ctrl+C; every other key is read and ignored. Ctrl+C is read
    # as a key here, so that it does not stop the script and the exit code
    # stays the run's own (-ExitCode). Never throws, and changes no outcome.
    param([string]$ScriptPath, [int]$ExitCode)
    $stoppedHere = $true
    try {
        if (Test-WindowClosesWithRun -ScriptPath $ScriptPath) {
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
#endregion FUNCTIONS: Prompts

#region FUNCTIONS: RunRecord

function Get-RunFolderName {
    # noctuary_<yyyyMMddTHHmmss>Z for the run's start (ADR 0011), in the
    # invariant culture, so that no calendar or digits of the machine's own
    # enter it.
    param([DateTime]$StartUtc)
    if ($StartUtc.Kind -ne [DateTimeKind]::Utc) { throw 'the run folder''s name needs a UTC time' }
    return $RunFolderPrefix + $StartUtc.ToString("yyyyMMdd'T'HHmmss'Z'", [Globalization.CultureInfo]::InvariantCulture)
}

function Format-UtcTime {
    # A UTC time as the run log writes it: yyyy-MM-ddTHH:mm:ssZ.
    param([DateTime]$Utc)
    if ($Utc.Kind -ne [DateTimeKind]::Utc) { throw 'the run log''s times must be UTC' }
    return $Utc.ToString("yyyy-MM-dd'T'HH:mm:ss'Z'", [Globalization.CultureInfo]::InvariantCulture)
}

function Get-FileSha256 {
    param([string]$Path)
    return (Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash.ToLowerInvariant()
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

function Open-RunLog {
    # Points the run-log helpers at run.log and creates it, empty. Pointed
    # first, so that a run interrupted here still writes its ending there; a
    # file that cannot be created is not the run's log.
    param([string]$Path)
    $script:RunLogPath = $Path
    $stream = $null
    try {
        $stream = [System.IO.File]::Open($Path, [System.IO.FileMode]::CreateNew, [System.IO.FileAccess]::Write)
    } catch {
        $script:RunLogPath = $null
        throw
    } finally {
        # In the finally, which an interruption runs: left open, the file
        # would be locked against the ending.
        if ($null -ne $stream) { $stream.Dispose() }
    }
}

function Get-RegistryValueOrNull {
    # A registry value, or $null where the key or the value can't be read.
    param([string]$KeyPath, [string]$ValueName)
    try {
        return Get-ItemPropertyValue -LiteralPath $KeyPath -Name $ValueName -ErrorAction Stop
    } catch {
        return $null
    }
}

function Get-OperatingSystemName {
    # The analysis machine's OS as a person names it (console-output, OS
    # names): CIM's caption, then the release (DisplayVersion, else
    # ReleaseId). The name is recorded, never used for a decision.
    $currentVersionKey = 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion'
    try {
        $product = (Get-CimInstance -ClassName Win32_OperatingSystem -ErrorAction Stop).Caption
    } catch {
        $product = $null
    }
    if (-not $product) { return 'not determined' }
    $release = Get-RegistryValueOrNull -KeyPath $currentVersionKey -ValueName 'DisplayVersion'
    if (-not $release) { $release = Get-RegistryValueOrNull -KeyPath $currentVersionKey -ValueName 'ReleaseId' }
    if (-not $release) { return $product.Trim() }
    return ('{0} {1}' -f $product.Trim(), $release)
}

function Write-RunRecord {
    # The run log's opening: what ran, the knowledge it carries, when, by
    # whom, where, on what, and in which language mode.
    param([hashtable]$Run)
    Write-RunLogLine 'noctuary run log'
    Write-RunLogField 'Ran' ('noctuary {0} (SHA-256 {1})' -f $NoctuaryVersion, $Run.ScriptSha256)
    Write-RunLogField 'Knowledge base' ('{0} ({1}, {2})' -f $KnowledgePointInTime['Commit'],
        $KnowledgePointInTime['Build'], $KnowledgePointInTime['Grading'])
    Write-RunLogField 'Started' (Format-UtcTime $Run.StartUtc)
    $account = Get-RunAccount
    Write-RunLogField 'Account' $account
    Write-RunLogField 'Machine' ([System.Environment]::MachineName)
    $operatingSystem = Get-OperatingSystemName
    Write-RunLogField 'OS' $operatingSystem
    Write-RunLogField 'PowerShell' ('{0} {1}' -f $PSVersionTable.PSEdition, $PSVersionTable.PSVersion)
    Write-RunLogField 'Language mode' ([string]$ExecutionContext.SessionState.LanguageMode)
    Write-RunLogField 'Output parent' $Run.OutputParent
    Write-RunLogField 'Run folder' $Run.Folder
    if ($Run.Prompted) { $mode = 'prompted' } else { $mode = 'unprompted' }
    Write-RunLogField 'Mode' $mode
    Write-RunLogField 'Arguments' (Format-RunArgument -Arguments $Run.Arguments -Parameters $CommandLineParameters)
    if ($Run.CommonParameters.Count -gt 0) {
        Write-RunLogField 'Common params' ("taken, changing nothing:`n" + ($Run.CommonParameters -join "`n"))
    }
    if ($Run.OutputParentsSkipped.Count -gt 0) { Write-RunLogField 'Skipped' ($Run.OutputParentsSkipped -join "`n") }
    if ($Run.CallerParameterDefaults.Count -gt 0) {
        Write-RunLogField 'Caller defaults' ("cleared for the run:`n" + ($Run.CallerParameterDefaults -join "`n"))
    }
    if ($null -ne $Run.CaseIndicators) { Write-RunLogField 'Case indicators' ('{0} values read' -f $Run.CaseIndicators.Count) }
    foreach ($field in $Run.FieldsBeforeRunLog) { Write-RunLogField $field.Label $field.Value }
    Write-RunLogField 'Date window' (Format-DateWindow -DateWindow $Run.DateWindow)
    Write-ConsoleHeader -Run $Run -OperatingSystem $operatingSystem -Account $account -Mode $mode
}

function Format-RunArgument {
    # The parameters given, one a line, in the order of -Parameters (rows as
    # $CommandLineParameters): -Name 'value', or -Name for a switch; 'none'
    # where none was given. Pure.
    param([hashtable]$Arguments, [object[]]$Parameters)
    $lines = @()
    foreach ($parameter in $Parameters) {
        $name = $parameter['Name']
        if (-not $Arguments.ContainsKey($name)) { continue }
        if ($parameter['Value'] -eq 'switch') { $lines += '-' + $name } else { $lines += ("-{0} '{1}'" -f $name, $Arguments[$name]) }
    }
    if ($lines.Count -eq 0) { return 'none' }
    return ($lines -join "`n")
}
#endregion FUNCTIONS: RunRecord

#region FUNCTIONS: Intake
# Change 1-intake-forms: the input's form, recognised from its listing, and
# the listing (ADR 0002; ticket "Collections: what is accepted"). 2.0.0
# recognises one form, a Velociraptor Windows.Triage.Targets collection,
# zipped, as the zip parts of one split zip, or extracted (its root given);
# any other input is read by the loose fallback. Nothing here reads a
# file's content: a zip's directory is its listing.

function ConvertTo-IndexLimit {
    # -IndexLimit's value, checked once: $null (not given) gives the least,
    # the default; otherwise digits only, a whole number of at least the
    # least. Anything else throws, naming the parameter and the value. Pure.
    param([AllowNull()][object]$Given)
    if ($null -eq $Given) { return [long]$IndexLimitLeast }
    $limit = [long]0
    $isWholeNumber = "$Given" -match '^[0-9]+$' -and
        [long]::TryParse("$Given", [Globalization.NumberStyles]::None, [Globalization.CultureInfo]::InvariantCulture, [ref]$limit)
    if (-not $isWholeNumber -or $limit -lt $IndexLimitLeast) {
        throw ("{0}-IndexLimit takes a whole number of at least {1},`nthe most files and folders the loose fallback indexes;`ngiven: '{2}'" -f
            $RefusalPrefix, (Format-Count $IndexLimitLeast), $Given)
    }
    return $limit
}

function Format-Count {
    # A count as the run log writes it: digits grouped by commas.
    param([long]$Count)
    return $Count.ToString('#,0', [Globalization.CultureInfo]::InvariantCulture)
}

function Get-CollectionRootFile {
    # The seven files at a collection's root, by $VelociraptorCollectionRoot.
    $root = $VelociraptorCollectionRoot[0]
    return @($root['ClientInfo'], $root['CollectionContext'], $root['Requests'], $root['Log'],
        $root['LogIndex'], $root['Uploads'], $root['UploadsIndex'])
}

function Test-HoldsCollectionRootFile {
    # Whether names (a folder's children, or a zip's root entries) hold any
    # root file of a collection: such a folder or zip is a collection, whole
    # or not, never loose files. Pure.
    param([string[]]$Names)
    foreach ($name in (Get-CollectionRootFile)) {
        if ($Names -contains $name) { return $true }
    }
    return $false
}

function Get-CollectionRootMatch {
    # How a listing's paths (relative to its root, '/' or '\' between parts)
    # match a collection's root: Recognised where every member is there;
    # otherwise Absent names each member not there. Compared without case.
    # Pure.
    param([string[]]$Paths)
    $root = $VelociraptorCollectionRoot[0]
    $normalised = @($Paths | ForEach-Object { $_.Replace('\', '/') })
    $absent = @()
    foreach ($folder in @($root['ResultsFolder'], $root['UploadsFolder'])) {
        if (-not @($normalised | Where-Object { $_.StartsWith($folder, [StringComparison]::OrdinalIgnoreCase) }).Count) { $absent += $folder }
    }
    foreach ($file in @((Get-CollectionRootFile) + ($root['ResultsFolder'] + $root['TargetsUploads']))) {
        if ($normalised -notcontains $file) { $absent += $file }
    }
    return @{ Recognised = ($absent.Count -eq 0); Absent = $absent }
}

function Get-ZipPartSet {
    # The split zips among a folder's file names: one row a zip name (Zip,
    # as the first part's name gives it), its Parts' names in number order,
    # and Problem: $null where they are numbered from 001 without a gap,
    # else the first part missing or out of the numbering. Pure.
    param([string[]]$Names)
    $sets = [ordered]@{}
    foreach ($name in $Names) {
        if ($name -match $ZipPartNamePattern) {
            $key = $Matches['zip'].ToLowerInvariant()
            if (-not $sets.Contains($key)) { $sets[$key] = @{ Zip = $Matches['zip']; Numbered = @{} } }
            $sets[$key].Numbered[[int]$Matches['number']] = $name
        }
    }
    foreach ($set in $sets.Values) {
        $numbers = @($set.Numbered.Keys | Sort-Object)
        $problem = $null
        for ($expected = 1; $expected -le $numbers.Count; $expected++) {
            if ($numbers[$expected - 1] -ne $expected) {
                if ($numbers[0] -lt 1) {
                    $problem = 'zip part {0} is outside the numbering from 001' -f $set.Numbered[$numbers[0]]
                } else {
                    $problem = 'zip part {0}.{1:000} is not in the folder' -f $set.Zip, $expected
                }
                break
            }
        }
        @{ Zip = $set.Zip; Parts = @($numbers | ForEach-Object { $set.Numbered[$_] }); Problem = $problem }
    }
}

function Get-ZipPartLengthProblem {
    # Why zip parts' lengths do not fit one split zip, or $null: every part
    # but the last as long as the first, the last no longer (ADR 0002: "of
    # the collector's fixed size"; no collector's size is held, so the
    # first part's stands for it). Pure.
    param([string[]]$Names, [long[]]$Lengths)
    for ($i = 1; $i -lt $Lengths.Count; $i++) {
        $isLast = $i -eq $Lengths.Count - 1
        if ((-not $isLast -and $Lengths[$i] -ne $Lengths[0]) -or ($isLast -and $Lengths[$i] -gt $Lengths[0])) {
            return ('zip part {0} is {1} bytes, the first {2}' -f $Names[$i], (Format-Count $Lengths[$i]), (Format-Count $Lengths[0]))
        }
    }
    return $null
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

function New-NotReadRow {
    # A row of not-read.csv: what was found and not read, and why.
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '',
        Justification = 'Makes a hashtable in memory; changes nothing outside it.')]
    param([string]$Path, [string]$Reason, [string]$SourcePath = 'not determined (not read)',
        [string]$Artefact = 'not determined (not read)')
    return @{ Path = $Path; SourcePath = $SourcePath; Artefact = $Artefact; Reason = $Reason }
}

function Open-ZipStream {
    # A zip, or a split zip's zip parts as one stream, opened for reading.
    param([string[]]$Paths)
    if ($Paths.Count -eq 1) {
        return [System.IO.File]::Open($Paths[0], [System.IO.FileMode]::Open, [System.IO.FileAccess]::Read, [System.IO.FileShare]::Read)
    }
    return (New-ZipPartStream -Paths $Paths)
}

function Get-ZipListing {
    # A zip's entries, or a split zip's through the ZipPartStream: one row
    # an entry, Path its name as stored and Length. .NET's zip reader reads
    # the central directory (Zip64 included); names are decoded as UTF-8
    # whether bit 11 marks them so or not, so that no machine's code page
    # enters them (knowledge gap zip-bit11-non-ascii-names: the collector's
    # names above 0x7F are not held), and an entry whose name is not valid
    # UTF-8 (U+FFFD in it) goes to NotRead. Throws where the directory
    # cannot be read.
    param([string[]]$Paths)
    Add-Type -AssemblyName System.IO.Compression
    $files = New-Object 'System.Collections.Generic.List[object]'
    $notRead = New-Object 'System.Collections.Generic.List[object]'
    $stream = Open-ZipStream -Paths $Paths
    try {
        $archive = New-Object System.IO.Compression.ZipArchive -ArgumentList @($stream,
            [System.IO.Compression.ZipArchiveMode]::Read, $false, [System.Text.Encoding]::UTF8)
        try {
            # get_Entries(), not the property: it throws where the directory is
            # damaged, and PowerShell 5.1 would give $null, an empty zip.
            foreach ($entry in $archive.get_Entries()) {
                if ($entry.FullName.Contains([string][char]0xFFFD)) {
                    $notRead.Add((New-NotReadRow -Path $entry.FullName -Reason 'its name is not valid UTF-8, so it is not matched to anything'))
                } elseif (-not $entry.FullName.EndsWith('/')) {
                    $files.Add(@{ Path = $entry.FullName; Length = $entry.Length })
                }
            }
        } finally {
            $archive.Dispose()
        }
    } finally {
        $stream.Dispose()
    }
    return @{ Files = $files; NotRead = $notRead }
}

function Get-FolderListing {
    # Every file below a folder, through extended-length paths: one row a
    # file, Path relative to the folder and Length. A reparse point
    # (junction, link) is listed, never entered or read; a folder that
    # cannot be listed goes to NotRead and Unlisted, and the walk goes on.
    # -Loose, the loose fallback's walk: every file and folder counts
    # against -IndexLimit, one past it throws (STOPPED, ADR 0003); a folder
    # holding a collection's root file, a zip and a zip part are never read
    # into (ticket "Collections", question 2): each goes to NotRead.
    param([string]$Folder, [switch]$Loose, [long]$IndexLimit, [string]$ShownFolder)
    $files = New-Object 'System.Collections.Generic.List[object]'
    $notRead = New-Object 'System.Collections.Generic.List[object]'
    $unlisted = New-Object 'System.Collections.Generic.List[object]'
    $root = New-Object System.IO.DirectoryInfo -ArgumentList $Folder
    # Paths are cut from FullName, whose form is the root's own (\\?\ kept).
    $rootLength = $root.FullName.TrimEnd('\').Length + 1
    $pending = New-Object 'System.Collections.Generic.Stack[System.IO.DirectoryInfo]'
    $pending.Push($root)
    $indexed = [long]0
    while ($pending.Count -gt 0) {
        $directory = $pending.Pop()
        $relativeFolder = if ($directory.FullName.Length -ge $rootLength) { $directory.FullName.Substring($rootLength) } else { '' }
        try {
            # @() inside the try: the enumeration is lazy and can throw part-way
            $children = @($directory.EnumerateFileSystemInfos())
        } catch {
            $unlisted.Add($relativeFolder)
            $notRead.Add((New-NotReadRow -Path $relativeFolder -Reason ('its folder could not be listed: {0}' -f (Get-ErrorMessage $_.Exception))))
            continue
        }
        if ($Loose -and $relativeFolder -ne '' -and (Test-HoldsCollectionRootFile -Names @($children | ForEach-Object { $_.Name }))) {
            $notRead.Add((New-NotReadRow -Path $relativeFolder -Reason 'a collection, not read by the loose fallback: give this path'))
            continue
        }
        foreach ($child in $children) {
            $indexed++
            if ($Loose -and $indexed -gt $IndexLimit) {
                throw ("the loose fallback indexed {0} files and folders,`nits limit, and stops before analysis; -IndexLimit raises it:`n{1}" -f
                    (Format-Count $IndexLimit), $ShownFolder)
            }
            $path = $child.FullName.Substring($rootLength)
            if (($child.Attributes -band [System.IO.FileAttributes]::ReparsePoint) -ne 0) {
                $notRead.Add((New-NotReadRow -Path $path -Reason 'a junction or link, not followed'))
            } elseif ($child -is [System.IO.DirectoryInfo]) {
                $pending.Push($child)
            } elseif ($Loose -and ($child.Name -like '*.zip' -or $child.Name -match $ZipPartNamePattern)) {
                $notRead.Add((New-NotReadRow -Path $path -Reason 'a zip, not read by the loose fallback: give its path'))
            } else {
                $files.Add(@{ Path = $path; Length = $child.Length })
            }
        }
    }
    return @{ Files = $files; NotRead = $notRead; Unlisted = $unlisted; Indexed = $indexed }
}

function Read-ZipInput {
    # A zip or a split zip's zip parts: its listing, whether it is a
    # collection, and, where its root holds a root file of a collection but
    # not every member, the members not there (RootMembersAbsent): such a
    # zip is not a collection, and goes to the loose fallback (ticket
    # "Collections": a form that does not match goes to the fallback).
    param([string[]]$Paths, [string]$Shown)
    try {
        $listing = Get-ZipListing -Paths $Paths
    } catch {
        throw ("{0}:`nits zip directory could not be read:`n{1}" -f $Shown, (Get-ErrorMessage $_.Exception))
    }
    $entryNames = @($listing.Files | ForEach-Object { $_.Path })
    $match = Get-CollectionRootMatch -Paths $entryNames
    $rootNames = @($entryNames | Where-Object { -not $_.Contains('/') })
    $absent = @()
    if (-not $match.Recognised -and (Test-HoldsCollectionRootFile -Names $rootNames)) { $absent = $match.Absent }
    return @{ Listing = $listing; Recognised = $match.Recognised; RootMembersAbsent = $absent }
}

function Test-ReparsePoint {
    # Whether a file-system entry is a junction or link (a reparse point). Pure.
    param([System.IO.FileSystemInfo]$Entry)
    return (($Entry.Attributes -band [System.IO.FileAttributes]::ReparsePoint) -ne 0)
}

function Find-ZipCollection {
    # The collections among one folder's zips and split zips: a row each,
    # Packing ('zip' or 'split zip'), Paths (the zip parts' paths), Names
    # (their names in the folder), Name (as shown: -Shown, then the zip's
    # name) and Read (Read-ZipInput's). -Files: the folder's files, links
    # left out. A zip whose directory cannot be read, or a split zip not
    # complete, is refused with -RefuseBroken (the folder given), else
    # passed over (one level down, where the listing names its folder).
    param([string]$Folder, [object[]]$Files, [string]$Shown, [switch]$RefuseBroken)
    $found = @()
    foreach ($zip in @($Files | Where-Object { $_.Name -like '*.zip' })) {
        try {
            $read = Read-ZipInput -Paths @($zip.FullName) -Shown ($Shown + $zip.Name)
        } catch {
            if ($RefuseBroken) { throw }
            continue
        }
        if ($read.Recognised) { $found += @{ Packing = 'zip'; Paths = @($zip.FullName); Names = @($zip.Name); Name = $Shown + $zip.Name; Read = $read } }
    }
    foreach ($set in @(Get-ZipPartSet -Names @($Files | ForEach-Object { $_.Name }))) {
        try {
            $parts = Get-SplitZipPart -Folder $Folder -Set $set
            $read = Read-ZipInput -Paths $parts -Shown ($Shown + $set.Zip)
        } catch {
            if ($RefuseBroken) { throw }
            continue
        }
        if ($read.Recognised) { $found += @{ Packing = 'split zip'; Paths = $parts; Names = $set.Parts; Name = $Shown + $set.Zip; Read = $read } }
    }
    return $found
}

function Get-SplitZipPart {
    # A split zip's zip parts as extended-length paths, in order, once their
    # numbering and lengths fit; otherwise the split zip is refused, naming
    # the zip part (ADR 0002).
    param([string]$Folder, [hashtable]$Set)
    if ($null -ne $Set.Problem) { throw ("the split zip {0}`nis not complete or not in order:`n{1}" -f $Set.Zip, $Set.Problem) }
    $paths = @($Set.Parts | ForEach-Object { [System.IO.Path]::Combine($Folder, $_) })
    $lengths = [long[]]@($paths | ForEach-Object { (New-Object System.IO.FileInfo -ArgumentList $_).Length })
    $problem = Get-ZipPartLengthProblem -Names $Set.Parts -Lengths $lengths
    if ($null -ne $problem) { throw ("the split zip {0}`nis not complete or not in order:`n{1}" -f $Set.Zip, $problem) }
    return ,$paths
}

function Read-InputListing {
    # Recognises the input's form from its listing and lists it. A folder:
    # its root a collection (extracted); else one collection at its top or
    # one level down (a zip, a split zip or an extracted root), the files in
    # the folder the collection sits in loose files beside it, everything
    # else not read; else the loose fallback. A zip or a zip part:
    # that zip or split zip, else the loose fallback over its entries. Any
    # other file: the loose fallback, that file alone. Two collections are
    # refused. Returns the intake's state for $Run.Intake: InputPath (full),
    # Recognised, Packing ('zip', 'split zip' or 'extracted' for a
    # collection; 'folder', 'zip', 'split zip' or 'file' for the loose
    # fallback), CollectionRoot (the subfolder that is an extracted
    # collection's root, one level down; '' otherwise), ZipParts (their
    # paths, \\?\ form), Files (Path: a zip's
    # entry name, '/' between parts, or a path relative to the folder given,
    # '\'; Length; Beside, on a loose file beside a collection), NotRead
    # (rows for not-read.csv), Unlisted (folders not listed) and Indexed
    # (the loose fallback's count, else $null), and RootMembersAbsent (where
    # the input given holds part of a collection's root: the members not
    # there; it is read by the loose fallback). -InputPath is the full path
    # the command line's step checked.
    param([string]$InputPath, [long]$IndexLimit)
    $fullPath = $InputPath
    $extended = ConvertTo-ExtendedLengthPath $fullPath
    $intake = @{
        InputPath = $fullPath; Recognised = $false; Packing = $null; CollectionRoot = ''; ZipParts = @(); Indexed = $null
        RootMembersAbsent = @()
        Files     = New-Object 'System.Collections.Generic.List[object]'
        NotRead   = New-Object 'System.Collections.Generic.List[object]'
        Unlisted  = New-Object 'System.Collections.Generic.List[object]'
    }
    if ([System.IO.Directory]::Exists($extended)) {
        $top = @((New-Object System.IO.DirectoryInfo -ArgumentList $extended).EnumerateFileSystemInfos())
        # A junction or link is never opened or entered: the rows beside a
        # collection, or the loose fallback's walk, name it.
        $topFiles = @($top | Where-Object { $_ -is [System.IO.FileInfo] -and -not (Test-ReparsePoint $_) })
        # Each collection found, a row: Packing and Name (as a refusal shows
        # it); Root and Listing for an extracted one, Paths and Read for a
        # zip or split zip; Folder ('' for the folder given, else the
        # subfolder it sits in), its Names there and Entries, all that folder
        # holds.
        $collections = @()
        if (Test-HoldsCollectionRootFile -Names @($topFiles | ForEach-Object { $_.Name })) {
            $listing = Get-FolderListing -Folder $extended
            $match = Get-CollectionRootMatch -Paths @($listing.Files | ForEach-Object { $_.Path })
            if ($match.Recognised) {
                $collections += @{ Packing = 'extracted'; Name = [System.IO.Path]::GetFileName($fullPath); Root = ''; Listing = $listing }
            } else {
                # Part of a collection's root: not a collection; the folder
                # goes on to its zips, then to the loose fallback.
                $intake.RootMembersAbsent = $match.Absent
            }
        }
        foreach ($found in @(Find-ZipCollection -Folder $extended -Files $topFiles -Shown '' -RefuseBroken)) {
            $found['Folder'] = ''
            $found['Entries'] = $top
            $collections += $found
        }
        # Collections are looked for one level down too (ticket "Collections",
        # question 2), so that a second one is refused, a zip beside its own
        # extracted folder among them; each folder directly inside is looked
        # in, an extracted collection's own included.
        foreach ($subfolder in @($top | Where-Object { $_ -is [System.IO.DirectoryInfo] -and -not (Test-ReparsePoint $_) })) {
            try {
                $children = @($subfolder.EnumerateFileSystemInfos())
            } catch {
                continue   # named by the rows beside a collection or the loose fallback's walk
            }
            $files = @($children | Where-Object { $_ -is [System.IO.FileInfo] -and -not (Test-ReparsePoint $_) })
            if (Test-HoldsCollectionRootFile -Names @($files | ForEach-Object { $_.Name })) {
                $subListing = Get-FolderListing -Folder $subfolder.FullName
                if ((Get-CollectionRootMatch -Paths @($subListing.Files | ForEach-Object { $_.Path })).Recognised) {
                    $collections += @{ Packing = 'extracted'; Name = $subfolder.Name; Root = $subfolder.Name; Listing = $subListing
                        Folder = ''; Names = @($subfolder.Name); Entries = $top }
                }
            }
            foreach ($found in @(Find-ZipCollection -Folder $subfolder.FullName -Files $files -Shown ($subfolder.Name + '\'))) {
                $found['Folder'] = $subfolder.Name
                $found['Entries'] = $children
                $collections += $found
            }
        }
        if ($collections.Count -gt 1) {
            throw ("{0}`nholds {1} collections:`n{2}`nthis release reads one a run: give the path of one" -f
                $fullPath, $collections.Count, (@($collections | ForEach-Object { '  {0} ({1})' -f $_.Name, $_.Packing }) -join "`n"))
        }
        if ($collections.Count -eq 1) {
            $collection = $collections[0]
            $intake.Recognised = $true
            $intake.Packing = $collection.Packing
            if ($collection.Packing -eq 'extracted') {
                $intake.CollectionRoot = $collection.Root
                Add-ListingToIntake -Intake $intake -Listing $collection.Listing -Under $collection.Root
                if ($collection.Root -eq '') { return $intake }   # the input is the collection: nothing sits beside it
                $readSubfolder = $collection.Root
            } else {
                $intake.ZipParts = $collection.Paths
                Add-ListingToIntake -Intake $intake -Listing $collection.Read.Listing
                $readSubfolder = $collection.Folder
            }
            if ($readSubfolder -ne '') {
                # The look one level down passed over a zip it could not read.
                # In the subfolder now read, it is refused as at the top.
                $subfolder = New-Object System.IO.DirectoryInfo -ArgumentList ([System.IO.Path]::Combine($extended, $readSubfolder))
                $files = @($subfolder.EnumerateFiles() | Where-Object { -not (Test-ReparsePoint $_) })
                $null = Find-ZipCollection -Folder $subfolder.FullName -Files $files -Shown ($readSubfolder + '\') -RefuseBroken
            }
            Add-NeighbourToIntake -Intake $intake -Entries $collection.Entries -CollectionNames $collection.Names -Under $collection.Folder
            if ($collection.Folder -ne '') {
                Add-NeighbourToIntake -Intake $intake -Entries $top -CollectionNames @($collection.Folder) -FilesNotRead
            }
            return $intake
        }
        $listing = Get-FolderListing -Folder $extended -Loose -IndexLimit $IndexLimit -ShownFolder $fullPath
        $intake.Packing = 'folder'
        Add-ListingToIntake -Intake $intake -Listing $listing
        $intake.Indexed = $listing.Indexed
        return $intake
    }
    if (-not [System.IO.File]::Exists($extended)) { throw ("the input is not found:`n{0}" -f $fullPath) }
    $name = [System.IO.Path]::GetFileName($fullPath)
    if ($name -like '*.zip' -or $name -match $ZipPartNamePattern) {
        $paths = @($extended)
        $packing = 'zip'
        if ($name -match $ZipPartNamePattern) {
            $zipName = $Matches['zip']
            $folder = [System.IO.Path]::GetDirectoryName($extended)
            $siblings = @((New-Object System.IO.DirectoryInfo -ArgumentList $folder).EnumerateFiles() | ForEach-Object { $_.Name })
            $set = @(Get-ZipPartSet -Names $siblings | Where-Object { $_.Zip -eq $zipName })[0]
            $paths = Get-SplitZipPart -Folder $folder -Set $set
            $packing = 'split zip'
        }
        $read = Read-ZipInput -Paths $paths -Shown $name
        $intake.Recognised = $read.Recognised
        $intake.RootMembersAbsent = $read.RootMembersAbsent
        $intake.Packing = $packing
        $intake.ZipParts = $paths
        Add-ListingToIntake -Intake $intake -Listing $read.Listing
        if (-not $read.Recognised) {
            $intake.Indexed = [long]$read.Listing.Files.Count
            if ($intake.Indexed -gt $IndexLimit) {
                throw ("the loose fallback indexed {0} entries,`nits limit, and stops before analysis; -IndexLimit raises it:`n{1}" -f
                    (Format-Count $IndexLimit), $fullPath)
            }
        }
        return $intake
    }
    $intake.Packing = 'file'
    $intake.Files.Add(@{ Path = $name; Length = (New-Object System.IO.FileInfo -ArgumentList $extended).Length })
    $intake.Indexed = [long]1
    return $intake
}

function Add-NeighbourToIntake {
    # What a folder holds bar the collection (-CollectionNames, its names
    # there), added to the intake: a file as a loose file beside the
    # collection, or, with -FilesNotRead (the folder given, where the
    # collection sits in a subfolder), a row not read; a subfolder, with its
    # count, and a junction or link, a row not read. -Under: the folder's
    # path in the input, '' for the folder given.
    param([hashtable]$Intake, [object[]]$Entries, [string[]]$CollectionNames, [string]$Under = '', [switch]$FilesNotRead)
    foreach ($entry in $Entries) {
        if ($CollectionNames -contains $entry.Name) { continue }
        if ($Under -eq '') { $path = $entry.Name } else { $path = $Under + '\' + $entry.Name }
        if (Test-ReparsePoint $entry) {
            $reason = 'a junction or link, not followed'
        } elseif ($entry -is [System.IO.DirectoryInfo]) {
            try {
                $holds = '{0} files and folders directly in it' -f (Format-Count @($entry.EnumerateFileSystemInfos()).Count)
            } catch {
                $holds = 'which could not be listed'
            }
            $reason = 'a subfolder beside a collection, {0}: only the files at the top of its folder are read' -f $holds
        } elseif ($FilesNotRead) {
            $reason = 'a file outside the subfolder the collection is in: only the files at the top of that subfolder are read'
        } else {
            $Intake.Files.Add(@{ Path = $path; Length = $entry.Length; Beside = $true })
            continue
        }
        $Intake.NotRead.Add((New-NotReadRow -Path $path -Reason $reason))
    }
}

function Add-ListingToIntake {
    # A listing's files, rows not read and folders not listed, added to the
    # intake's. -Under: the subfolder of the input the listing is of, put
    # before each of its paths; '' for the input itself, or a zip's entries.
    param([hashtable]$Intake, [hashtable]$Listing, [string]$Under = '')
    if ($Under -ne '') {
        foreach ($row in $Listing.Files) { $row.Path = $Under + '\' + $row.Path }
        foreach ($row in $Listing.NotRead) { $row.Path = $Under + '\' + $row.Path }
        $Listing.Unlisted = [object[]]@($Listing.Unlisted | ForEach-Object { $Under + '\' + $_ })
    }
    foreach ($name in @('Files', 'NotRead', 'Unlisted')) {
        if ($Listing.ContainsKey($name)) { $Intake[$name].AddRange($Listing[$name]) }
    }
}

function Write-NotReadFile {
    # not-read.csv in the run folder: its header and the rows given, UTF-8
    # without BOM, CRLF, every cell quoted (ADR 0011, "Names"; code.md,
    # "Conventions"). Later steps add theirs with Add-NotReadRow.
    param([string]$Path, [object[]]$Rows)
    $utf8WithoutBom = New-Object System.Text.UTF8Encoding -ArgumentList $false
    $lines = @(Format-CsvLine -Cells $NotReadColumns)
    foreach ($row in $Rows) { $lines += Format-CsvLine -Cells @($row.Path, $row.SourcePath, $row.Artefact, $row.Reason) }
    [System.IO.File]::WriteAllText($Path, (($lines -join "`r`n") + "`r`n"), $utf8WithoutBom)
}

function Add-NotReadRow {
    # One row appended to not-read.csv.
    param([string]$Path, [hashtable]$Row)
    $utf8WithoutBom = New-Object System.Text.UTF8Encoding -ArgumentList $false
    $line = Format-CsvLine -Cells @($Row.Path, $Row.SourcePath, $Row.Artefact, $Row.Reason)
    [System.IO.File]::AppendAllText($Path, $line + "`r`n", $utf8WithoutBom)
}

function Format-CsvLine {
    # One CSV line, every cell quoted, a quote inside doubled. Pure.
    param([string[]]$Cells)
    return (@($Cells | ForEach-Object { '"' + "$_".Replace('"', '""') + '"' }) -join ',')
}

function Write-IntakeRecord {
    # The run log's lines on the input: its form and packing, what was found
    # and not read, the index limit, and, for the loose fallback, that one
    # host is assumed.
    param([hashtable]$Intake, [long]$IndexLimit)
    Write-RunLogField 'Input' $Intake.InputPath
    if ($Intake.Recognised) {
        Write-RunLogField 'Form' ('a Velociraptor Windows.Triage.Targets collection ({0})' -f $Intake.Packing)
        Write-RunLogField 'Index limit' ('{0} (not used: a collection was recognised)' -f (Format-Count $IndexLimit))
        # The knowledge base (inferred, Velociraptor 0.77.5's code and the
        # collections of 0.77.3): client_info.json names the machine the
        # collector ran on, the examined host only in a live collection, and
        # nothing in the collection says whether it was live or of an image.
        # The zip's name holds that machine's name by default alone (0.77.4's
        # code): whoever builds the collector can change it (0.77.5's).
        Write-RunLogField 'Collector' ("client_info.json names the machine the collector ran on,`n" +
            "shown as the collector's, never as the examined host's")
    } else {
        Write-RunLogField 'Form' ('no collection recognised: the loose fallback ({0})' -f $Intake.Packing)
        if ($Intake.RootMembersAbsent.Count -gt 0) {
            Write-RunLogField 'Part of a root' ("it holds part of a Velociraptor collection's root; not there:`n" +
                ($Intake.RootMembersAbsent -join "`n"))
        }
        Write-RunLogField 'Index limit' ('{0} ({1} files and folders indexed)' -f (Format-Count $IndexLimit), (Format-Count $Intake.Indexed))
        Write-RunLogField 'Host' 'one host assumed, not checked (the loose fallback)'
    }
    # The collection read is named also where the input given is a folder
    # holding it.
    if ($Intake.CollectionRoot -ne '') { Write-RunLogField 'Collection at' $Intake.CollectionRoot }
    if ($Intake.ZipParts.Count -eq 1) { Write-RunLogField 'Zip' $Intake.ZipParts[0] }
    if ($Intake.ZipParts.Count -gt 1) { Write-RunLogField 'Zip parts' ($Intake.ZipParts -join "`n") }
    $beside = @($Intake.Files | Where-Object { $_.ContainsKey('Beside') }).Count
    if ($Intake.Recognised) {
        Write-RunLogField 'Found' ('{0} files in the collection, {1} beside it' -f (Format-Count ($Intake.Files.Count - $beside)), (Format-Count $beside))
    } else {
        Write-RunLogField 'Found' ('{0} files' -f (Format-Count $Intake.Files.Count))
    }
    # A count of the listing alone: later steps add rows, and name each of
    # theirs in run.log (Write-StagingRecord).
    Write-RunLogField 'Not read' ("{0} at the listing, each in {1} with its reason;`na file a later step does not read is added there" -f
        (Format-Count $Intake.NotRead.Count), $NotReadFileName)
    foreach ($folder in $Intake.Unlisted) { Write-RunLogField 'Not listed' ('{0}: a folder that could not be listed' -f $folder) }
}

# Change 1-intake-verify: the input against its reference hash (ADR 0002,
# 0003; ADR 0009, "Skipping the intake check"). In 2.0.0 that is the
# SHA-256 a Velociraptor offline collector's log gives for its zip.

function Invoke-IntakeCheck {
    # The step 'checking the input': checks the input, or skips the check at
    # the analyst's request, keeps the result in $Run.IntakeCheck and writes
    # it to run.log. On a mismatch the run is graded FAIL and no later step
    # runs. A prompted run always checks: -SkipIntakeCheck makes a run
    # unprompted ($CommandLineParameters).
    param([hashtable]$Run)
    $skip = $Run.Arguments.ContainsKey('SkipIntakeCheck')
    $Run.IntakeCheck = Get-IntakeCheck -Intake $Run.Intake -Skip $skip
    Write-IntakeCheckRecord -IntakeCheck $Run.IntakeCheck -Intake $Run.Intake
    if ($Run.IntakeCheck.Result -ceq 'mismatch') {
        $Run.LaterStepsNotRunCause = 'the input failed the intake check'
    }
}

function Get-IntakeCheck {
    # The input's intake check: @{ Result; Expected; Actual; Reason;
    # ReferencePath }. Result:
    #   'verified'          - the zip's SHA-256 is the reference hash
    #   'mismatch'          - it is not
    #   'no reference hash' - nothing to check against; nothing is hashed
    #   'not checked'       - skipped, at the analyst's request
    # Expected is the reference hash and ReferencePath the log it came from;
    # Actual is the zip's own SHA-256 (hex, $null where not hashed). Reason
    # says the result in words, "`n" between its lines. A zip is checked
    # whether or not it is recognised as a collection (with a password, the
    # zip the log's hash covers holds the collection inside another zip). A
    # zip that has a reference hash and cannot be read throws: its check
    # cannot run.
    param([hashtable]$Intake, [bool]$Skip)
    $check = @{ Result = 'no reference hash'; Expected = $null; Actual = $null; Reason = $null; ReferencePath = $null }
    if ($Skip) {
        $check.Result = 'not checked'
        $check.Reason = 'intake not checked, at the analyst''s request: not verified'
        return $check
    }
    if ($Intake.ZipParts.Count -eq 0) {
        if ($Intake.Recognised) { $kind = 'an extracted collection' } else { $kind = 'loose files' }
        $check.Reason = "unverified, no reference hash:`n{0}: the hash in a`ncollector's log is its zip's" -f $kind
        return $check
    }
    $logPath = Get-CollectorLogPath -ZipPath $Intake.ZipParts[0]
    $reference = Read-ReferenceHash -LogPath $logPath
    if ($null -eq $reference.Sha256) {
        $check.Reason = "unverified, no reference hash:`n{0}`n{1}" -f $reference.Problem, $logPath
        return $check
    }
    $check.Expected = $reference.Sha256
    $check.ReferencePath = $logPath
    $check.Actual = Get-ZipSha256 -Paths $Intake.ZipParts
    if ($Intake.ZipParts.Count -eq 1) { $what = 'the zip''s SHA-256' } else { $what = 'the zip parts'' SHA-256, read in order as one zip,' }
    if ($check.Actual -ceq $check.Expected) {
        $check.Result = 'verified'
        $check.Reason = "verified:`n{0}`nis the one its collector's log gives" -f $what
    } else {
        $check.Result = 'mismatch'
        $check.Reason = "mismatch, nothing is analysed:`n{0}`nis not the one its collector's log gives" -f $what
    }
    return $check
}

function Get-CollectorLogPath {
    # Where a zip's collector's log lies: in the zip's folder (the knowledge
    # base at 1c513dcc, for an offline collector made by Velociraptor's
    # CreateCollector artifact: inferred, 0.77.4's code, carried to 0.77.5,
    # extrapolated), under the zip's name with .log for .zip, whatever name
    # the collector was built to give (inferred, 0.77.5's code, for that
    # version alone; seen in one run of it); for a zip part, by its split
    # zip's name.
    # A renamed zip or log is not looked for: the log's hash line names no
    # file, so nothing else would tie the two. -ZipPath ends in .zip, or
    # .zip.<three digits>, in any letter case. Pure.
    param([string]$ZipPath)
    return [System.IO.Path]::ChangeExtension(($ZipPath -replace '\.[0-9]{3}$', ''), '.log')
}

function Read-ReferenceHash {
    # The reference hash in a collector's log: @{ Sha256; Problem }, one of
    # them $null. A log that is not there, is a link (never followed, as in
    # the listing) or cannot be read gives none, and Problem says so.
    param([string]$LogPath)
    $log = New-Object System.IO.FileInfo -ArgumentList $LogPath
    if (-not $log.Exists) { return @{ Sha256 = $null; Problem = 'no collector''s log was found at' } }
    if (Test-ReparsePoint $log) { return @{ Sha256 = $null; Problem = 'the collector''s log is a junction or link, not followed:' } }
    try {
        # ReadLines gives the lines one at a time, as UTF-8.
        return (Get-ReferenceHashFromLine -Lines ([System.IO.File]::ReadLines($LogPath)))
    } catch {
        return @{ Sha256 = $null; Problem = "the collector's log could not be read:`n{0}" -f (Get-ErrorMessage $_.Exception) }
    }
}

function Get-ReferenceHashFromLine {
    # The reference hash in a collector's log's lines: @{ Sha256; Problem },
    # one of them $null. Taken only where the log holds exactly one hash
    # line, in the collector's form. The collector writes one, so with more,
    # equal or not, which is the zip's is not known. Pure.
    param([System.Collections.IEnumerable]$Lines)
    $hashLines = New-Object 'System.Collections.Generic.List[string]'
    foreach ($line in $Lines) {
        if ($line -cmatch $ContainerHashLinePattern) { $hashLines.Add($line) }
    }
    if ($hashLines.Count -eq 0) { return @{ Sha256 = $null; Problem = 'the collector''s log holds no Container hash line:' } }
    if ($hashLines.Count -gt 1) {
        return @{ Sha256 = $null; Problem = 'the collector''s log holds {0} Container hash lines, not one:' -f (Format-Count $hashLines.Count) }
    }
    if ($hashLines[0] -cmatch $ContainerHashLineForm) { return @{ Sha256 = $Matches['sha256']; Problem = $null } }
    return @{ Sha256 = $null; Problem = 'the log''s Container hash line is not in the collector''s form:' }
}

function Get-ZipSha256 {
    # A zip's SHA-256, or that of a split zip's zip parts read in order as
    # one stream, lower-case hex. Throws where a byte cannot be read.
    param([string[]]$Paths)
    try {
        if ($Paths.Count -eq 1) {
            $stream = [System.IO.File]::Open($Paths[0], [System.IO.FileMode]::Open, [System.IO.FileAccess]::Read, [System.IO.FileShare]::Read)
        } else {
            $stream = New-ZipPartStream -Paths $Paths
        }
        try { return (Get-StreamSha256 -Stream $stream) } finally { $stream.Dispose() }
    } catch {
        throw ("the zip could not be hashed against its collector's log:`n{0}`n{1}" -f $Paths[0], (Get-ErrorMessage $_.Exception))
    }
}

function Get-StreamSha256 {
    # The SHA-256 of a stream from where it stands to its end, lower-case
    # hex, read in pieces of $HashPieceBytes.
    param([System.IO.Stream]$Stream)
    $piece = New-Object byte[] $HashPieceBytes
    $sha256 = New-Object System.Security.Cryptography.SHA256CryptoServiceProvider
    try {
        while (($bytesRead = $Stream.Read($piece, 0, $piece.Length)) -gt 0) {
            $null = $sha256.TransformBlock($piece, 0, $bytesRead, $null, 0)
        }
        $null = $sha256.TransformFinalBlock($piece, 0, 0)
        return (-join ($sha256.Hash | ForEach-Object { $_.ToString('x2') }))
    } finally {
        $sha256.Dispose()
    }
}

function Write-IntakeCheckRecord {
    # The run log's lines on the intake check: its result; the reference
    # hash, the log it came from and the zip's own hash, where there is one;
    # else the input by path, size and times (ADR 0002, 0009), which help
    # match a later check to it and do not show its bytes unchanged.
    param([hashtable]$IntakeCheck, [hashtable]$Intake)
    Write-RunLogField 'Intake check' $IntakeCheck.Reason
    if ($null -ne $IntakeCheck.Expected) {
        Write-RunLogField 'Reference hash' ("{0}`nfrom {1}" -f $IntakeCheck.Expected, $IntakeCheck.ReferencePath)
        Write-RunLogField 'Zip SHA-256' $IntakeCheck.Actual
        return
    }
    foreach ($description in (Get-UnverifiedInputDescription -Intake $Intake)) { Write-RunLogField 'Not hashed' $description }
}

function Get-UnverifiedInputDescription {
    # What was given, by path, size and times: one text for the zip, each zip
    # part or the one loose file; for a folder, one text with its files'
    # count and lengths as listed and the folder's own times. The time last
    # accessed is left out: listing the input may have changed it.
    param([hashtable]$Intake)
    $filePaths = @($Intake.ZipParts)
    if ($Intake.Packing -ceq 'file') { $filePaths = @(ConvertTo-ExtendedLengthPath $Intake.InputPath) }
    foreach ($filePath in $filePaths) {
        $file = New-Object System.IO.FileInfo -ArgumentList $filePath
        "{0}`n{1} bytes`n{2}" -f $filePath, (Format-Count $file.Length), (Format-EntryTime -Entry $file)
    }
    if ($filePaths.Count -eq 0) {
        $folder = New-Object System.IO.DirectoryInfo -ArgumentList (ConvertTo-ExtendedLengthPath $Intake.InputPath)
        $listedBytes = [long]0
        foreach ($listedFile in $Intake.Files) { $listedBytes += $listedFile.Length }
        "{0}`n{1} files listed, {2} bytes in all`nthe folder itself:`n{3}" -f $Intake.InputPath, (Format-Count $Intake.Files.Count),
            (Format-Count $listedBytes), (Format-EntryTime -Entry $folder)
    }
}

function Format-EntryTime {
    # A file's or folder's created and modified times, in UTC.
    param([System.IO.FileSystemInfo]$Entry)
    return ('created {0}, modified {1}' -f (Format-UtcTime $Entry.CreationTimeUtc), (Format-UtcTime $Entry.LastWriteTimeUtc))
}
#endregion FUNCTIONS: Intake

#region FUNCTIONS: Staging
# Change 1-staging: what the tools read, staged from the input (ADR 0002,
# 0003, 0009; ticket "Staging evidence for the tools").
#
# What a Velociraptor collection records of an upload, and how it stores one
# by ranges (the knowledge base at 1c513dcc):
# - uploads.json: JSON Lines, one row an upload, an index's own row (Type
#   'idx') among them (run, offline collectors 0.77.3, ten collections,
#   carried to 0.77.5, extrapolated). vfs_path: the host path. _Components:
#   the stored name's parts unescaped, uploads and the accessor first; the
#   stored name decoded part by part equalled them joined with '/' in all
#   24,899 rows (inferred). file_size: the size when the copy was asked for.
#   uploaded_size: the bytes the copy counted, which for a plain copy cut by
#   the time limit is its last read alone (inferred, code of 0.77.5). A
#   member can have no row (inferred).
# - An upload stored by ranges is its ranges of data one after another, with
#   an index beside it, its name with .idx added: {"ranges": [...]}, each
#   range with file_offset (its data's place in the stored bytes, counted
#   from the bytes read), original_offset (its place in the file),
#   file_length (its data's length, none for a sparse range) and length (its
#   length in the file); a field of value 0 is left out (run, 11 indexes of
#   0.77.3; the meanings inferred, code of 0.77.4 and 0.77.5). Laid out so,
#   uploads matched the host's files wherever that was tested (inferred,
#   0.77.5, one live Windows 11 25H2 host).
# - A range that reads short is logged in log.json ('Unable to fully copy
#   range <range> in <stored name> - padding <n> bytes') and padded with
#   zeros, which uploaded_size does not count, so later ranges' file_offset
#   is wrong (inferred, code of 0.77.4 and 0.77.5: no run made one). Where
#   the collection was cancelled, some or all of the zeros can be missing
#   (inferred). No run made a cut upload with an index.

$PaddingLogPhrase = 'Unable to fully copy range'
$RangeIndexSuffix = '.idx'

function ConvertFrom-StoredName {
    # A stored name with each part unescaped, '/' between parts: a run of
    # %XX is the UTF-8 bytes of what it stands for. $null where a % starts no
    # %XX (upper-case hex) or the bytes are not UTF-8: such a name is tied
    # to no row. The escaping: the knowledge base at 1c513dcc, inferred from
    # the code of 0.77.4; the forms seen, run, ten collections. Pure.
    param([string]$StoredName)
    if ($StoredName -cmatch '%(?![0-9A-F]{2})') { return $null }
    $strictUtf8 = New-Object System.Text.UTF8Encoding -ArgumentList $false, $true
    $decoded = New-Object System.Text.StringBuilder
    foreach ($piece in [regex]::Split($StoredName, '((?:%[0-9A-F]{2})+)')) {
        if ($piece.StartsWith('%')) {
            $bytes = [byte[]]@($piece.Substring(1).Split('%') | ForEach-Object { [Convert]::ToByte($_, 16) })
            try { $piece = $strictUtf8.GetString($bytes) } catch { return $null }
        }
        $null = $decoded.Append($piece)
    }
    return $decoded.ToString()
}

function Get-JsonField {
    # A field of an object ConvertFrom-Json made; throws where it is absent.
    param($JsonObject, [string]$Name)
    $property = $JsonObject.PSObject.Properties[$Name]
    if ($null -eq $property) { throw ('it has no {0}' -f $Name) }
    return $property.Value
}

function ConvertTo-ByteCount {
    # A number read from JSON as a count of bytes; throws for anything but a
    # whole number of at least 0. Pure.
    param($Value)
    if (($Value -isnot [int] -and $Value -isnot [long]) -or $Value -lt 0) { throw ('''{0}'' is not a count of bytes' -f $Value) }
    return [long]$Value
}

function ConvertFrom-UploadRecordText {
    # uploads.json's rows by the upload they name: Rows, a dictionary (case
    # kept) from the name ConvertFrom-StoredName gives to an array of
    # @{ HostPath; FileSize; StoredSize }, an index's own rows left out; and
    # Problems, one line for each line that could not be read. Pure.
    param([string]$Text)
    $rows = New-Object 'System.Collections.Generic.Dictionary[string,object]' -ArgumentList ([System.StringComparer]::Ordinal)
    $problems = @()
    $lineNumber = 0
    foreach ($line in $Text.Split("`n")) {
        $lineNumber++
        if ([string]::IsNullOrWhiteSpace($line)) { continue }
        try {
            $record = ConvertFrom-Json -InputObject $line
            $type = Get-JsonField $record 'Type'
            if ($type -ceq 'idx') { continue }
            if ($type -cne '') { throw ('its Type ''{0}'' is not known' -f $type) }
            $row = @{
                HostPath   = [string](Get-JsonField $record 'vfs_path')
                FileSize   = ConvertTo-ByteCount (Get-JsonField $record 'file_size')
                StoredSize = ConvertTo-ByteCount (Get-JsonField $record 'uploaded_size')
            }
            $name = @(Get-JsonField $record '_Components') -join '/'
            if ($rows.ContainsKey($name)) { $rows[$name] = @($rows[$name]) + $row } else { $rows[$name] = @($row) }
        } catch {
            $problems += ('uploads.json line {0} could not be read: {1}' -f $lineNumber, (Get-EvidenceErrorMessage $_.Exception))
        }
    }
    return @{ Rows = $rows; Problems = $problems }
}

function Select-PaddingLogMessage {
    # The messages in log.json's text (JSON Lines, its field message) that
    # say a range was not copied whole. A line that says so and cannot be
    # read as JSON is given as it stands. Pure.
    param([string]$Text)
    foreach ($line in $Text.Split("`n")) {
        if (-not $line.Contains($PaddingLogPhrase)) { continue }
        try { $message = [string](Get-JsonField (ConvertFrom-Json -InputObject $line) 'message') } catch { $message = $line }
        if ($message.Contains($PaddingLogPhrase)) { $message }
    }
}

function Test-PaddingLogged {
    # Whether one of -Messages (Select-PaddingLogMessage) names the upload:
    # its stored name, or that after a '/', between ' in ' and ' - padding '.
    # Matched from the end, so that a name holding ' in ' is matched whole.
    # Pure.
    param([string[]]$Messages, [string]$StoredName)
    foreach ($message in $Messages) {
        $nameEnd = $message.LastIndexOf(' - padding ', [StringComparison]::Ordinal)
        if ($nameEnd -lt 0) { continue }
        $upToName = $message.Substring(0, $nameEnd)
        if ($upToName.EndsWith(' in ' + $StoredName, [StringComparison]::Ordinal) -or
            $upToName.EndsWith(' in /' + $StoredName, [StringComparison]::Ordinal)) { return $true }
    }
    return $false
}

function ConvertFrom-RangeIndexText {
    # An index's ranges in order, each @{ FileOffset; OriginalOffset;
    # FileLength; Length }. Throws, saying why, where the index cannot be
    # followed: another form, or ranges that do not cover the file one after
    # another from its start. Pure.
    param([string]$Text)
    $fields = @{ file_offset = 'FileOffset'; original_offset = 'OriginalOffset'; file_length = 'FileLength'; length = 'Length' }
    $index = ConvertFrom-Json -InputObject $Text
    if ($null -eq $index -or (@($index.PSObject.Properties | ForEach-Object { $_.Name }) -join '|') -cne 'ranges') {
        throw 'it is not one list of ranges'
    }
    $ranges = @()
    $covered = [long]0
    foreach ($entry in @(Get-JsonField $index 'ranges')) {
        $number = $ranges.Count + 1
        if ($entry -isnot [System.Management.Automation.PSCustomObject]) { throw ('its range {0} is not a range' -f $number) }
        $range = @{ FileOffset = [long]0; OriginalOffset = [long]0; FileLength = [long]0; Length = [long]0 }
        foreach ($property in $entry.PSObject.Properties) {
            if (-not $fields.ContainsKey($property.Name)) { throw ('its range {0} has a field not known, {1}' -f $number, $property.Name) }
            $range[$fields[$property.Name]] = ConvertTo-ByteCount $property.Value
        }
        if ($range.OriginalOffset -ne $covered) {
            throw ('its range {0} starts at byte {1}, the one before ends at {2}' -f $number,
                (Format-Count $range.OriginalOffset), (Format-Count $covered))
        }
        if ($range.FileLength -ne 0 -and $range.FileLength -ne $range.Length) {
            throw ('its range {0} is {1} bytes long and has {2} of data' -f $number, (Format-Count $range.Length), (Format-Count $range.FileLength))
        }
        $covered += $range.Length
        $ranges += $range
    }
    if ($ranges.Count -eq 0) { throw 'it lists no range' }
    return ,$ranges
}

function Get-UploadDecision {
    # What is done with one stored upload, judged from lengths alone (ADR
    # 0002, 0003). With an index, S the stored bytes' length, L its ranges of
    # data added up, R what the collector recorded as stored:
    #   cut     S = R, below L  laid out as far as its bytes go, whether or
    #                           not the collector logged a range not whole
    #   padded  S above R, or that log line in any other case: not staged
    #   whole   S = L = R       laid out
    #   anything else           not staged
    # S against R, since the padding zeros are stored and not counted in R;
    # R below L alone would not tell a padded file from a cut one. S = R
    # below L: a copy cancelled in a range logs the line too, and none of
    # the zeros were stored, so the bytes held are at their places (all
    # inferred, the collector's code as read: no run made either).
    # -Records: uploads.json's rows for it (ConvertFrom-UploadRecordText);
    # -Ranges: its index's (ConvertFrom-RangeIndexText), $null with no index.
    # Returns @{ Action; Cut; StoredLength; WholeLength; Reason }:
    #   Action - 'read as stored', 'lay out' or 'not staged' (Processing FAIL)
    #   Cut    - $true where the collection holds less than the file was
    #            (Processing WARN); WholeLength then the length it falls
    #            short of, StoredLength what is held of it
    #   Reason - why, or $null for a whole file. On a file read and not cut,
    #            what is not known of it: a Warnings line, no grade
    # Pure.
    param([long]$StoredLength, [object[]]$Records = @(), [object[]]$Ranges = $null, [bool]$PaddingLogged = $false)
    $decision = @{ Action = 'not staged'; Cut = $false; StoredLength = $StoredLength; WholeLength = $null; Reason = $null }
    if ($Records.Count -gt 1) {
        $decision.Reason = 'the collector''s uploads.json holds {0} rows for it: which lengths are its own is not known' -f $Records.Count
        return $decision
    }
    if ($null -eq $Ranges) {
        $decision.Action = 'read as stored'
        if ($Records.Count -eq 0) {
            $decision.Reason = 'the collector''s uploads.json holds no row for it: whether it is whole is not determined'
            return $decision
        }
        $decision.WholeLength = $Records[0].FileSize
        if ($StoredLength -lt $Records[0].FileSize) {
            $decision.Cut = $true
            $decision.Reason = 'stored shorter than the file: {0} of {1} bytes' -f (Format-Count $StoredLength), (Format-Count $Records[0].FileSize)
        } elseif ($StoredLength -ne $Records[0].StoredSize) {
            $decision.Reason = 'stored in {0} bytes, the collector recorded {1}' -f (Format-Count $StoredLength), (Format-Count $Records[0].StoredSize)
        }
        return $decision
    }
    if ($Records.Count -eq 0) {
        $decision.Reason = 'stored by ranges, and no row of the collector''s uploads.json is there to check its index against'
        return $decision
    }
    $dataLength = [long]0
    $laidOutLength = [long]0
    foreach ($range in $Ranges) {
        $dataLength += $range.FileLength
        $laidOutLength += $range.Length
    }
    $recordedLength = $Records[0].StoredSize
    $lengths = '{0} bytes stored, {1} recorded as stored, {2} of data by its index' -f (Format-Count $StoredLength),
        (Format-Count $recordedLength), (Format-Count $dataLength)
    $cutWithNoPadding = $StoredLength -eq $recordedLength -and $StoredLength -lt $dataLength
    if ($PaddingLogged -and -not $cutWithNoPadding) {
        $decision.Reason = 'stored by ranges, and the collector logged a range it could not copy whole ({0})' -f $lengths
    } elseif ($StoredLength -gt $recordedLength) {
        $decision.Reason = ('stored by ranges, and longer than the collector recorded as stored, the sign of a range it padded: ' +
            'later ranges'' places cannot be relied on ({0})') -f $lengths
    } elseif ($StoredLength -lt $recordedLength -or $StoredLength -gt $dataLength) {
        $decision.Reason = 'stored by ranges, and its lengths do not agree ({0})' -f $lengths
    } else {
        $problem = Get-RangeOffsetProblem -Ranges $Ranges -StoredLength $StoredLength
        if ($null -ne $problem) {
            $decision.Reason = 'stored by ranges, and its index cannot be followed: {0}' -f $problem
            return $decision
        }
        $decision.Action = 'lay out'
        $decision.WholeLength = $dataLength
        if ($cutWithNoPadding) {
            $decision.Cut = $true
            $decision.Reason = 'stored by ranges, shorter than the file: {0} of {1} bytes of data; zeros stand for the rest' -f
                (Format-Count $StoredLength), (Format-Count $dataLength)
        } elseif ($laidOutLength -lt $Records[0].FileSize) {
            $decision.Cut = $true
            $decision.StoredLength = $laidOutLength
            $decision.WholeLength = $Records[0].FileSize
            $decision.Reason = 'stored by ranges that cover less than the file: {0} of {1} bytes' -f
                (Format-Count $laidOutLength), (Format-Count $Records[0].FileSize)
        }
    }
    return $decision
}

function Get-RangeOffsetProblem {
    # Why the ranges' places in the stored bytes cannot be followed, or
    # $null: each range's data starts where the data before it ends, and
    # after a cut at the stored bytes' end, since the collector counts the
    # places from what it read. Pure.
    param([object[]]$Ranges, [long]$StoredLength)
    $dataBefore = [long]0
    for ($i = 0; $i -lt $Ranges.Count; $i++) {
        $expected = [Math]::Min($dataBefore, $StoredLength)
        if ($Ranges[$i].FileOffset -ne $expected) {
            return ('range {0} is placed at stored byte {1}, the data before it ends at {2}' -f ($i + 1),
                (Format-Count $Ranges[$i].FileOffset), (Format-Count $expected))
        }
        $dataBefore += $Ranges[$i].FileLength
    }
    return $null
}

function Write-LaidOutUpload {
    # Writes to -Target the file an upload stored by ranges stands for: each
    # range's data from -Source, read forward once, and zeros for a range
    # with none and for data past -StoredLength (a cut file). The zeros are
    # written, never left to the file system. Throws where the source ends
    # before -StoredLength bytes. The ranges: judged by Get-UploadDecision.
    param([System.IO.Stream]$Source, [System.IO.Stream]$Target, [object[]]$Ranges, [long]$StoredLength)
    $buffer = New-Object byte[] $CopyPieceBytes
    $zeros = New-Object byte[] $CopyPieceBytes
    $storedLeft = $StoredLength
    foreach ($range in $Ranges) {
        $dataLeft = [Math]::Min($range.FileLength, $storedLeft)
        $zerosLeft = $range.Length - $dataLeft
        $storedLeft -= $dataLeft
        while ($dataLeft -gt 0) {
            $read = $Source.Read($buffer, 0, [int][Math]::Min([long]$buffer.Length, $dataLeft))
            if ($read -le 0) { throw ('its stored bytes ended {0} bytes early' -f (Format-Count ($dataLeft + $storedLeft))) }
            $Target.Write($buffer, 0, $read)
            $dataLeft -= $read
        }
        while ($zerosLeft -gt 0) {
            $count = [int][Math]::Min([long]$zeros.Length, $zerosLeft)
            $Target.Write($zeros, 0, $count)
            $zerosLeft -= $count
        }
    }
}

# The files a run reads: chosen from the listing alone, then staged. One
# record a file, in $Run.FilesToRead (New-FileToRead): the steps that run
# the tools read each file at its ReadPath and no other. In an extracted
# collection an upload stored by ranges stays in its folder as its bare
# ranges: that folder is never given to a tool whole where a record in it
# has another ReadPath, or none.

function New-FileToRead {
    # A record of $Run.FilesToRead, before staging.
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '',
        Justification = 'Makes a hashtable in memory; changes nothing outside it.')]
    param([hashtable]$File, [string]$StoredName, [string]$Kind, [string]$Role, $HostPath, [bool]$Beside)
    return @{
        InputPath    = $File.Path       # its path in the input, as listed
        StoredName   = $StoredName      # the same from the collection's root, '/' between parts
        Kind         = $Kind            # the kind of input file ($ToolTable, Reads)
        Role         = $Role            # 'event log', 'hive' or 'hive log'
        Hive         = $null            # a hive log's hive: its record
        HostPath     = $HostPath        # its path on the examined host, or $null (loose files)
        Length       = $File.Length     # its length as the input stores it
        Beside       = $Beside          # whether it is a loose file beside a collection
        Index        = $null            # its index's listing row, where it is stored by ranges
        SetCopied    = $false           # an event log, or a hive for its logs too: whether it is not read in place, one
                                        # of them stored by ranges, or a log of the hive's not staged (Set-FileDecision)
        Decision     = $null            # what is done with it, and why (Get-UploadDecision's form, and its Ranges)
        # Set by staging:
        How          = $null            # 'in place', 'extracted', 'laid out', 'copied', 'not staged' (Processing
                                        # FAIL) or 'not needed' (its tool is not run, at the analyst's request)
        ReadPath     = $null            # where a tool reads it (\\?\ form); $null where it is not read
        Reason       = $null            # why it was not staged, is cut, or what is not known of it
    }
}

$RoleArtefacts = @{
    'event log' = 'an event log'; 'hive' = 'a registry hive'; 'hive log' = 'a registry hive''s transaction log'
}

function Get-SourcePathText {
    # A file's source path as not-read.csv gives it. Pure.
    param([hashtable]$File)
    if ($null -eq $File.HostPath) { return 'not determined (a loose file)' }
    return $File.HostPath
}

function Get-StoredHostPath {
    # The host path (<letter>:\...) a collection's stored name stands for,
    # the device form's \\.\ left out; $null where it stands for none. Pure.
    param([string]$StoredName)
    $decoded = ConvertFrom-StoredName -StoredName $StoredName
    if ($null -eq $decoded) { return $null }
    $uploadsFolder = [regex]::Escape($VelociraptorCollectionRoot[0]['UploadsFolder'])
    if ($decoded -notmatch ('^{0}[^/]+/(?:\\\\\.\\)?(?<path>[a-z]:/.+)$' -f $uploadsFolder)) { return $null }
    return $Matches['path'].Replace('/', '\')
}

function Select-FileToRead {
    # The files of a listing that a run reads, by -Rules ($FilesToReadRules):
    # in a collection by name and host path; loose files, beside a
    # collection too, by name alone. Returns @{ Files; NotRead; UploadRecords;
    # Log }: records in the listing's order, each hive followed by its logs
    # (the files beside it of its name with .LOG, .LOG1 or .LOG2); rows for
    # not-read.csv for the logs with no hive beside them; the listing rows of
    # the collector's uploads.json and log.json. -CollectionRoot: the folder
    # of the input an extracted collection's root is, '' where it is the
    # input itself; its stored names are taken from there. Pure.
    param([object[]]$Files, [bool]$Recognised, [object[]]$Rules, [string]$CollectionRoot = '')
    $byRole = @{}
    foreach ($role in $RoleArtefacts.Keys) { $byRole[$role] = New-Object 'System.Collections.Generic.List[object]' }
    $rootPrefix = "$CollectionRoot".Replace('\', '/').TrimEnd('/')
    if ($rootPrefix -ne '') { $rootPrefix += '/' }
    $indexes = New-Object 'System.Collections.Generic.Dictionary[string,object]' -ArgumentList ([System.StringComparer]::OrdinalIgnoreCase)
    $collectorFiles = @{}
    foreach ($file in $Files) {
        $storedName = $file.Path.Replace('\', '/')
        $inCollection = $Recognised -and -not $file.ContainsKey('Beside') -and
            $storedName.StartsWith($rootPrefix, [StringComparison]::OrdinalIgnoreCase)
        if ($inCollection) { $storedName = $storedName.Substring($rootPrefix.Length) }
        if ($storedName.EndsWith($RangeIndexSuffix, [StringComparison]::OrdinalIgnoreCase)) {
            $indexes[('{0}|{1}' -f $inCollection, $storedName)] = $file
            continue
        }
        if ($inCollection -and -not $storedName.Contains('/')) { $collectorFiles[$storedName] = $file; continue }
        $name = $storedName.Substring($storedName.LastIndexOf('/') + 1)
        foreach ($rule in $Rules) {
            if ($name -notmatch $rule['NamePattern']) { continue }
            if ($Matches.ContainsKey('log')) { $role = 'hive log' } elseif ($Matches.ContainsKey('hive')) { $role = 'hive' } else { $role = 'event log' }
            $hostPath = $null
            if ($inCollection) {
                $hostPath = Get-StoredHostPath -StoredName $storedName
                if ($null -eq $hostPath -or $hostPath.Substring(3, [Math]::Max(0, $hostPath.LastIndexOf('\') - 3)) -ne $rule['HostFolder']) { continue }
            }
            $byRole[$role].Add((New-FileToRead -File $file -StoredName $storedName -Kind $rule['Kind'] -Role $role -HostPath $hostPath `
                -Beside ($Recognised -and -not $inCollection)))
            break
        }
    }
    $logsByHive = New-Object 'System.Collections.Generic.Dictionary[string,object]' -ArgumentList ([System.StringComparer]::OrdinalIgnoreCase)
    foreach ($log in $byRole['hive log']) {
        $key = '{0}|{1}' -f $log.Beside, $log.StoredName.Substring(0, $log.StoredName.LastIndexOf('.'))
        if ($logsByHive.ContainsKey($key)) { $logsByHive[$key] = @($logsByHive[$key]) + $log } else { $logsByHive[$key] = @($log) }
    }
    $chosen = New-Object 'System.Collections.Generic.List[object]'
    foreach ($eventLog in $byRole['event log']) { $chosen.Add($eventLog) }
    foreach ($hive in $byRole['hive']) {
        $chosen.Add($hive)
        $key = '{0}|{1}' -f $hive.Beside, $hive.StoredName
        if (-not $logsByHive.ContainsKey($key)) { continue }
        foreach ($log in @($logsByHive[$key] | Where-Object { $null -eq $_.Hive })) {
            $log.Hive = $hive
            $chosen.Add($log)
        }
    }
    foreach ($file in $chosen) {
        $indexKey = '{0}|{1}{2}' -f ($Recognised -and -not $file.Beside), $file.StoredName, $RangeIndexSuffix
        if (-not $indexes.ContainsKey($indexKey)) { continue }
        $file.Index = $indexes[$indexKey]
        if ($null -ne $file.Hive) { $file.Hive.SetCopied = $true } else { $file.SetCopied = $true }
    }
    $notRead = @(foreach ($log in $byRole['hive log']) {
        if ($null -eq $log.Hive) {
            New-NotReadRow -Path $log.InputPath -SourcePath (Get-SourcePathText $log) `
                -Artefact $RoleArtefacts['hive log'] -Reason 'no hive of its name beside it'
        }
    })
    return @{
        Files = $chosen; NotRead = $notRead
        UploadRecords = $collectorFiles[$VelociraptorCollectionRoot[0]['Uploads']]
        Log = $collectorFiles[$VelociraptorCollectionRoot[0]['Log']]
    }
}

function Invoke-FileChoice {
    # The step 'choosing the files to read': keeps the files in
    # $Run.FilesToRead and their kinds in $Run.KindsInInput, for the tools.
    # Reads no file.
    param([hashtable]$Run)
    # CollectionRoot may be absent from the intake: $null is then taken as ''.
    $chosen = Select-FileToRead -Files $Run.Intake.Files -Recognised $Run.Intake.Recognised -Rules $FilesToReadRules `
        -CollectionRoot $Run.Intake['CollectionRoot']
    $Run.FilesToRead = $chosen.Files
    $Run.CollectorRecords = @{ Uploads = $chosen.UploadRecords; Log = $chosen.Log }
    $Run.KindsInInput = @($chosen.Files | ForEach-Object { $_.Kind } | Sort-Object -Unique)
    foreach ($row in $chosen.NotRead) { Add-NotReadRow -Path $Run.NotReadPath -Row $row }
    $counts = @(foreach ($role in @('event log', 'hive', 'hive log')) {
        $ofRole = @($chosen.Files | Where-Object { $_.Role -eq $role })
        '{0}: {1}' -f $role, (Format-Count $ofRole.Count)
    })
    Write-RunLogField 'Files to read' ($counts -join "`n")
}

function New-Crc32Stream {
    # The compiled Crc32Stream over a stream: reads it, and keeps the CRC-32
    # of what was read.
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '',
        Justification = 'Makes a stream that reads; changes nothing outside it.')]
    param([System.IO.Stream]$Source)
    $helper = @($CompiledHelpers | Where-Object { $_['Name'] -eq 'Crc32Stream' })[0]
    $typeName = Get-CompiledHelperTypeName -Name $helper['Name'] -Source $helper['Source']
    return (New-Object -TypeName $typeName -ArgumentList $Source)
}

function Read-StreamPart {
    # -Count bytes of a stream from -Offset; throws where it ends before.
    param([System.IO.Stream]$Stream, [long]$Offset, [int]$Count)
    if ($Offset -lt 0 -or $Offset + $Count -gt $Stream.Length) { throw 'the zip''s directory lies outside the zip' }
    $bytes = New-Object byte[] $Count
    $Stream.Position = $Offset
    $filled = 0
    while ($filled -lt $Count) {
        $read = $Stream.Read($bytes, $filled, $Count - $filled)
        if ($read -le 0) { throw 'the zip ended before its directory did' }
        $filled += $read
    }
    return ,$bytes
}

function Get-ZipDirectoryCrc32 {
    # Each entry's name and CRC-32 as the zip's central directory records
    # them, in its order: @{ Names; Crc32s }. .NET Framework's zip reader
    # neither checks a CRC-32 nor gives the recorded one. The layout: PKWARE's
    # APPNOTE.TXT 4.3.12 (an entry), 4.3.14 to 4.3.16 (the directory's end,
    # Zip64's among them). Throws where the directory does not follow it.
    param([System.IO.Stream]$Stream)
    # The end record is 22 bytes and a comment of at most 65,535.
    $tailLength = [int][Math]::Min($Stream.Length, [long]65557)
    $tailStart = $Stream.Length - $tailLength
    $tail = Read-StreamPart -Stream $Stream -Offset $tailStart -Count $tailLength
    $end = $tailLength - 22
    while ($end -ge 0 -and [BitConverter]::ToUInt32($tail, $end) -ne 0x06054b50) { $end-- }
    if ($end -lt 0) { throw 'the zip''s directory has no end record' }
    $count = [long][BitConverter]::ToUInt16($tail, $end + 10)
    $size = [long][BitConverter]::ToUInt32($tail, $end + 12)
    $start = [long][BitConverter]::ToUInt32($tail, $end + 16)
    # A field at its highest value stands for the Zip64 end record's.
    if ($count -eq [uint16]::MaxValue -or $size -eq [uint32]::MaxValue -or $start -eq [uint32]::MaxValue) {
        $locator = Read-StreamPart -Stream $Stream -Offset ($tailStart + $end - 20) -Count 20
        if ([BitConverter]::ToUInt32($locator, 0) -ne 0x07064b50) { throw 'the zip''s Zip64 directory is not found' }
        $record = Read-StreamPart -Stream $Stream -Offset ([BitConverter]::ToInt64($locator, 8)) -Count 56
        if ([BitConverter]::ToUInt32($record, 0) -ne 0x06064b50) { throw 'the zip''s Zip64 directory is not found' }
        $count = [BitConverter]::ToInt64($record, 32)
        $size = [BitConverter]::ToInt64($record, 40)
        $start = [BitConverter]::ToInt64($record, 48)
    }
    $directory = Read-StreamPart -Stream $Stream -Offset $start -Count $size
    $names = New-Object 'System.Collections.Generic.List[string]'
    $crc32s = New-Object 'System.Collections.Generic.List[uint32]'
    $at = 0
    for ($i = [long]0; $i -lt $count; $i++) {
        if ($at + 46 -gt $directory.Length -or [BitConverter]::ToUInt32($directory, $at) -ne 0x02014b50) {
            throw ('entry {0} of the zip''s directory cannot be read' -f ($i + 1))
        }
        $nameLength = [BitConverter]::ToUInt16($directory, $at + 28)
        $crc32s.Add([BitConverter]::ToUInt32($directory, $at + 16))
        $names.Add([System.Text.Encoding]::UTF8.GetString($directory, $at + 46, $nameLength))
        $at += 46 + $nameLength + [BitConverter]::ToUInt16($directory, $at + 30) + [BitConverter]::ToUInt16($directory, $at + 32)
    }
    return @{ Names = $names; Crc32s = $crc32s }
}

function Open-InputSource {
    # The input opened for reading its files: @{ Intake; Stream; Archive;
    # Entries }, the last three $null where nothing is read from a zip.
    # Entries: a zip's entries by name, each @{ Entry; Crc32 }, Crc32 the
    # recorded one with -CheckCrc32, else $null; $null for a name two entries
    # share. Throws where the zip's directory read for the CRC-32s is not
    # the one .NET's zip reader read. Close with Close-InputSource.
    param([hashtable]$Intake, [bool]$CheckCrc32)
    $source = @{ Intake = $Intake; Stream = $null; Archive = $null; Entries = $null }
    if ($Intake.ZipParts.Count -eq 0) { return $source }
    Add-Type -AssemblyName System.IO.Compression
    $source.Stream = Open-ZipStream -Paths $Intake.ZipParts
    try {
        if ($CheckCrc32) { $recorded = Get-ZipDirectoryCrc32 -Stream $source.Stream }
        $source.Archive = New-Object System.IO.Compression.ZipArchive -ArgumentList @($source.Stream,
            [System.IO.Compression.ZipArchiveMode]::Read, $false, [System.Text.Encoding]::UTF8)
        $source.Entries = New-Object 'System.Collections.Generic.Dictionary[string,object]' -ArgumentList ([System.StringComparer]::Ordinal)
        $entries = $source.Archive.get_Entries()   # not the property: Get-ZipListing says why
        if ($CheckCrc32 -and $recorded.Names.Count -ne $entries.Count) { throw 'the zip''s directory was read in two ways that differ' }
        for ($i = 0; $i -lt $entries.Count; $i++) {
            $name = $entries[$i].FullName
            $crc32 = $null
            if ($CheckCrc32) {
                if (-not $name.Equals($recorded.Names[$i])) { throw 'the zip''s directory was read in two ways that differ' }
                $crc32 = $recorded.Crc32s[$i]
            }
            if ($source.Entries.ContainsKey($name)) { $source.Entries[$name] = $null } else { $source.Entries[$name] = @{ Entry = $entries[$i]; Crc32 = $crc32 } }
        }
    } catch {
        Close-InputSource -Source $source
        throw
    }
    return $source
}

function Close-InputSource {
    param([hashtable]$Source)
    if ($null -ne $Source.Archive) { $Source.Archive.Dispose() }
    if ($null -ne $Source.Stream) { $Source.Stream.Dispose() }
}

function Test-InZip {
    # Whether a listed file is an entry of the input's zip, not a file on
    # disk. Pure.
    param([hashtable]$Intake, [bool]$Beside)
    return ($Intake.ZipParts.Count -gt 0 -and -not $Beside)
}

function Get-InputFilePath {
    # Where a listed file on disk is, as an extended-length path. Pure.
    param([hashtable]$Intake, [string]$InputPath)
    $root = ConvertTo-ExtendedLengthPath $Intake.InputPath
    if ($Intake.Packing -eq 'file') { return $root }
    return $root.TrimEnd('\') + '\' + $InputPath
}

function Copy-StreamContent {
    # Copies a stream from where it stands to its end, a piece at a time.
    # Not Stream.CopyTo: PowerShell acts on a Ctrl+C between two calls, never
    # inside one, and a large file's copy is one call of many seconds.
    param([System.IO.Stream]$Source, [System.IO.Stream]$Target)
    $piece = New-Object byte[] $CopyPieceBytes
    while (($bytesRead = $Source.Read($piece, 0, $piece.Length)) -gt 0) { $Target.Write($piece, 0, $bytesRead) }
}

function Copy-InputFile {
    # Copies one file of the input to -Target, laid out where -Ranges gives
    # its ranges, and throws where what was read is not the file as listed:
    # another length than -Length, or another CRC-32 than the zip records
    # (where Open-InputSource was asked for them). .NET Framework's zip
    # reader reports neither.
    param([hashtable]$Source, [string]$InputPath, [bool]$Beside, [long]$Length, [System.IO.Stream]$Target, [object[]]$Ranges = $null)
    $crc32 = $null
    if (Test-InZip -Intake $Source.Intake -Beside $Beside) {
        $entry = $Source.Entries[$InputPath]
        if ($null -eq $entry) { throw 'the zip holds two entries of its name' }
        $crc32 = $entry.Crc32
        $stored = $entry.Entry.Open()
    } else {
        $stored = [System.IO.File]::Open((Get-InputFilePath -Intake $Source.Intake -InputPath $InputPath),
            [System.IO.FileMode]::Open, [System.IO.FileAccess]::Read, [System.IO.FileShare]::Read)
    }
    try {
        $reader = $stored
        if ($null -ne $crc32) { $reader = New-Crc32Stream -Source $stored }
        if ($null -ne $Ranges) {
            Write-LaidOutUpload -Source $reader -Target $Target -Ranges $Ranges -StoredLength $Length
            if ($reader.ReadByte() -ne -1) { throw ('it holds more than the {0} bytes listed' -f (Format-Count $Length)) }
        } else {
            Copy-StreamContent -Source $reader -Target $Target
            if ($Target.Length -ne $Length) {
                throw ('{0} bytes of it could be read, {1} are listed' -f (Format-Count $Target.Length), (Format-Count $Length))
            }
        }
        if ($null -ne $crc32 -and $reader.Crc32 -ne $crc32) {
            throw ('damaged in the zip: its CRC-32 is {0:x8}, the zip records {1:x8}' -f $reader.Crc32, $crc32)
        }
    } finally {
        $stored.Dispose()
    }
}

function Read-InputText {
    # A small file of the input (a record of the collector's) as UTF-8 text,
    # checked as Copy-InputFile checks it. -File: its listing row.
    param([hashtable]$Source, [hashtable]$File)
    $bytes = New-Object System.IO.MemoryStream
    Copy-InputFile -Source $Source -InputPath $File.Path -Beside $File.ContainsKey('Beside') -Length $File.Length -Target $bytes
    return [System.Text.Encoding]::UTF8.GetString($bytes.ToArray())
}

function Read-UploadRecord {
    # What the collector recorded of its uploads: @{ Rows; PaddingMessages;
    # Problems }, from uploads.json and log.json (their listing rows, $null
    # where the input is no collection). A file that cannot be read is a
    # problem named, and what it records is not known.
    param([hashtable]$Source, [hashtable]$CollectorRecords)
    $records = @{ Rows = @{}; PaddingMessages = @(); Problems = @() }
    if ($null -ne $CollectorRecords.Uploads) {
        try {
            $uploads = ConvertFrom-UploadRecordText -Text (Read-InputText -Source $Source -File $CollectorRecords.Uploads)
            $records.Rows = $uploads.Rows
            $records.Problems += $uploads.Problems
        } catch {
            $records.Problems += ('{0} could not be read: {1}' -f $CollectorRecords.Uploads.Path, (Get-EvidenceErrorMessage $_.Exception))
        }
    }
    if ($null -ne $CollectorRecords.Log) {
        try {
            $records.PaddingMessages = @(Select-PaddingLogMessage -Text (Read-InputText -Source $Source -File $CollectorRecords.Log))
        } catch {
            $records.Problems += ('{0} could not be read: {1}' -f $CollectorRecords.Log.Path, (Get-EvidenceErrorMessage $_.Exception))
        }
    }
    return $records
}

function Get-FileDecision {
    # What is done with one file to read, in Get-UploadDecision's form. A
    # loose file has no record to judge it by: read as stored, or, with an
    # index beside it, not staged.
    param([hashtable]$Source, [hashtable]$File, [hashtable]$UploadRecords)
    $ranges = $null
    if ($null -ne $File.Index) {
        try {
            $ranges = ConvertFrom-RangeIndexText -Text (Read-InputText -Source $Source -File $File.Index)
        } catch {
            return @{ Action = 'not staged'; Cut = $false; StoredLength = $File.Length; WholeLength = $null
                Reason = 'stored by ranges, and its index cannot be followed: {0}' -f (Get-EvidenceErrorMessage $_.Exception) }
        }
    } elseif ($File.Beside -or -not $Source.Intake.Recognised) {
        return @{ Action = 'read as stored'; Cut = $false; StoredLength = $File.Length; WholeLength = $null; Reason = $null }
    }
    $rows = @()
    $name = ConvertFrom-StoredName -StoredName $File.StoredName
    if ($null -ne $name -and -not $File.Beside -and $UploadRecords.Rows.ContainsKey($name)) { $rows = @($UploadRecords.Rows[$name]) }
    $paddingLogged = Test-PaddingLogged -Messages $UploadRecords.PaddingMessages -StoredName $File.StoredName
    $decision = Get-UploadDecision -StoredLength $File.Length -Records $rows -Ranges $ranges -PaddingLogged $paddingLogged
    $decision['Ranges'] = $ranges
    return $decision
}

function Set-FileDecision {
    # Decides what is done with each of $Run.FilesToRead: 'not needed' where
    # the run goes on without the tool that reads it; not staged where names
    # in the zip differ by letter case alone, or not at all, since the
    # working folder holds one of them; else by Get-FileDecision. A hive one
    # of whose logs is not staged is not read in place, where RECmd would
    # find that log beside it: its set is copied without the log.
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '',
        Justification = 'Sets fields of the run''s state in memory; changes nothing outside it.')]
    param([hashtable]$Run, [hashtable]$Source, [hashtable]$UploadRecords)
    $kindsNotNeeded = @($ToolTable | Where-Object { $Run.ToolsGoneWithout -contains $_['Name'] } | ForEach-Object { $_['Reads'] })
    $nameCounts = New-Object 'System.Collections.Generic.Dictionary[string,int]' -ArgumentList ([System.StringComparer]::OrdinalIgnoreCase)
    foreach ($file in $Run.FilesToRead) {
        if (-not (Test-InZip -Intake $Run.Intake -Beside $file.Beside)) { continue }
        if ($nameCounts.ContainsKey($file.StoredName)) { $nameCounts[$file.StoredName] += 1 } else { $nameCounts[$file.StoredName] = 1 }
    }
    foreach ($file in $Run.FilesToRead) {
        if ($kindsNotNeeded -contains $file.Kind) {
            $file.How = 'not needed'
            $file.Reason = 'its tool was not found and is not run, at the analyst''s request'
        } elseif ((Test-InZip -Intake $Run.Intake -Beside $file.Beside) -and $nameCounts[$file.StoredName] -gt 1) {
            $file.Decision = @{ Action = 'not staged'; Cut = $false; StoredLength = $file.Length; WholeLength = $null
                Reason = 'the zip holds {0} entries of this name, letter case aside' -f $nameCounts[$file.StoredName] }
        } else {
            $file.Decision = Get-FileDecision -Source $Source -File $file -UploadRecords $UploadRecords
        }
        if ($null -ne $file.Hive -and $null -ne $file.Decision -and $file.Decision.Action -eq 'not staged') { $file.Hive.SetCopied = $true }
    }
}

function New-WorkingFolder {
    # Makes the working folder in %TEMP%, noctuary_<start>Z_<random>, and
    # returns its path. Never inside the input, by where both lead, and
    # never one already there: New-Item throws, and no run touches another's.
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '',
        Justification = 'The run''s own temporary folder; noctuary declares no -WhatIf (no ShouldProcess support).')]
    param([string]$TempFolder, [DateTime]$StartUtc, [string]$InputPath)
    $name = '{0}_{1}' -f (Get-RunFolderName -StartUtc $StartUtc), [Guid]::NewGuid().ToString('N').Substring(0, 8)
    $folder = [System.IO.Path]::Combine([System.IO.Path]::GetFullPath($TempFolder), $name)
    $inputFinalPath = Get-FinalPath -Path $InputPath
    if (Test-PathInside -Path (Get-OutputFinalPath -Path $folder -InputFinalPath $inputFinalPath) -Folder $inputFinalPath) {
        throw ("the working folder would sit inside the input:`n%TEMP% is {0}" -f $TempFolder)
    }
    $null = New-Item -ItemType Directory -Path $folder
    return $folder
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

function Get-WorkingFileProblem {
    # Why a stored name cannot be a path below the working folder, or $null:
    # each part a name Windows can hold through a \\?\ path, so none leads
    # out of the folder or into a file's alternate stream. Reserved names and
    # a trailing dot or space are such names. Pure.
    param([string]$StoredName)
    foreach ($part in $StoredName.Split('/')) {
        if ($part -eq '' -or $part -eq '.' -or $part -eq '..' -or $part.Length -gt 255 -or $part -match '[\x00-\x1F<>:"|?*\\]') {
            return ('its name cannot be a path on Windows, at the part ''{0}''' -f $part)
        }
    }
    return $null
}

function Save-WorkingFile {
    # Copies one file to read into the working folder, under its stored
    # name, and returns its path (\\?\ form). Written under another name and
    # moved to its own once Copy-InputFile's checks passed, so that a file
    # that failed is never found beside a hive as its log. What a failure
    # leaves goes with the working folder.
    param([hashtable]$Source, [hashtable]$File, [object[]]$Ranges, [string]$WorkingFolder)
    $problem = Get-WorkingFileProblem -StoredName $File.StoredName
    if ($null -ne $problem) { throw $problem }
    $root = ConvertTo-ExtendedLengthPath $WorkingFolder
    $unchecked = '{0}\unchecked-{1}' -f $root, [Guid]::NewGuid().ToString('N')
    $target = $root + '\' + $File.StoredName.Replace('/', '\')
    $stream = [System.IO.File]::Open($unchecked, [System.IO.FileMode]::CreateNew, [System.IO.FileAccess]::Write, [System.IO.FileShare]::None)
    try {
        Copy-InputFile -Source $Source -InputPath $File.InputPath -Beside $File.Beside -Length $File.Length -Target $stream -Ranges $Ranges
        $stream.Flush()
    } finally {
        $stream.Dispose()
    }
    $null = [System.IO.Directory]::CreateDirectory($target.Substring(0, $target.LastIndexOf('\')))
    [System.IO.File]::Move($unchecked, $target)
    return $target
}

function Test-DiskFull {
    # Whether an error, or one it wraps, is Windows' own for a full volume:
    # ERROR_DISK_FULL (112) or ERROR_HANDLE_DISK_FULL (39), as an HRESULT.
    # Pure.
    param([System.Exception]$Exception)
    while ($null -ne $Exception) {
        if ($Exception.HResult -eq -2147024784 -or $Exception.HResult -eq -2147024857) { return $true }
        $Exception = $Exception.InnerException
    }
    return $false
}

function Get-VolumeFreeSpace {
    # The free bytes this account can use on a path's volume, by its drive
    # letter; $null where that cannot be determined (a share among them).
    param([string]$Path)
    try {
        $root = [System.IO.Path]::GetPathRoot($Path)
        if ($root -notmatch '^[a-z]:\\$') { return $null }
        return (New-Object System.IO.DriveInfo -ArgumentList $root).AvailableFreeSpace
    } catch {
        return $null
    }
}

function Get-FreeSpaceWarning {
    # A line for each of -Places (@{ Name; Path; FreeBytes }) whose volume
    # has less than -LeastBytes free, or whose free space is not determined.
    # Pure.
    param([object[]]$Places, [long]$LeastBytes)
    foreach ($place in $Places) {
        if ($null -eq $place.FreeBytes) {
            'the free space for {0} is not determined ({1})' -f $place.Name, $place.Path
        } elseif ($place.FreeBytes -lt $LeastBytes) {
            'little free space for {0}: {1} bytes, less than {2} ({3})' -f $place.Name, (Format-Count $place.FreeBytes),
                (Format-Count $LeastBytes), $place.Path
        }
    }
}

function Invoke-Staging {
    # The step 'staging the files': gives each of $Run.FilesToRead the path a
    # tool reads it at. A file on disk is read where it is; a zip's entries
    # are extracted into the working folder, and an upload stored by ranges
    # is laid out there, its hive or its hive logs with it. A hive with a log
    # that is not staged is copied there too, without that log: RECmd looks
    # for a hive's logs in the hive's own folder (the knowledge base at
    # 1c513dcc, inferred from its code, 2026.11.0), and a symbolic link there
    # was not used as a log (inferred, a run, 2026.11.0). A file that fails is
    # named and not read, and the run goes on; a full volume stops it.
    # With little free space a prompted run asks whether to go on; an
    # unprompted one goes on, with the warning.
    param([hashtable]$Run)
    $tempFolder = [System.IO.Path]::GetTempPath()
    $places = @(
        @{ Name = 'the working folder'; Path = $tempFolder; FreeBytes = Get-VolumeFreeSpace -Path $tempFolder }
        @{ Name = 'the run folder'; Path = $Run.Folder; FreeBytes = Get-VolumeFreeSpace -Path $Run.Folder }
    )
    $Run.FreeSpaceWarnings = @(Get-FreeSpaceWarning -LeastBytes $FreeSpaceLeastBytes -Places $places)
    foreach ($warning in $Run.FreeSpaceWarnings) { Write-RunLogField 'Free space' $warning }
    # Space that is not determined is warned of, never asked about.
    $placesShort = @($places | Where-Object { $null -ne $_.FreeBytes -and $_.FreeBytes -lt $FreeSpaceLeastBytes })
    if ($Run.Prompted -and $placesShort.Count -gt 0) { Confirm-LittleFreeSpace -Run $Run -Places $placesShort }

    # An entry of a zip that matched its reference hash is not checked again
    # (ADR 0009). No check's result by here is no match.
    $checkCrc32 = $null -eq $Run['IntakeCheck'] -or $Run['IntakeCheck']['Result'] -ne 'verified'
    $source = Open-InputSource -Intake $Run.Intake -CheckCrc32 $checkCrc32
    try {
        $uploadRecords = Read-UploadRecord -Source $source -CollectorRecords $Run.CollectorRecords
        $Run.CollectorRecordProblems = $uploadRecords.Problems
        Set-FileDecision -Run $Run -Source $source -UploadRecords $uploadRecords
        foreach ($file in $Run.FilesToRead) {
            if ($file.How -eq 'not needed') { continue }
            if ($null -ne $file.Hive) { $setCopied = $file.Hive.SetCopied } else { $setCopied = $file.SetCopied }
            $file.Reason = $file.Decision.Reason
            if ($file.Decision.Action -eq 'not staged') {
                $file.How = 'not staged'
            } elseif ($null -ne $file.Hive -and $file.Hive.How -eq 'not staged') {
                $file.How = 'not staged'
                $file.Reason = 'its hive was not staged'
            } elseif (-not $setCopied -and -not (Test-InZip -Intake $Run.Intake -Beside $file.Beside)) {
                $file.How = 'in place'
                $file.ReadPath = Get-InputFilePath -Intake $Run.Intake -InputPath $file.InputPath
            } else {
                if ($null -eq $Run.WorkingFolder) {
                    $Run.WorkingFolder = New-WorkingFolder -TempFolder $tempFolder -StartUtc $Run.StartUtc -InputPath $Run.Intake.InputPath
                    Write-RunLogField 'Working folder' $Run.WorkingFolder
                }
                try {
                    $file.ReadPath = Save-WorkingFile -Source $source -File $file -Ranges $file.Decision['Ranges'] -WorkingFolder $Run.WorkingFolder
                    if ($file.Decision.Action -eq 'lay out') { $file.How = 'laid out' }
                    elseif (Test-InZip -Intake $Run.Intake -Beside $file.Beside) { $file.How = 'extracted' }
                    else { $file.How = 'copied' }
                } catch {
                    if (Test-DiskFull -Exception $_.Exception) {
                        throw ("no space left in the working folder`n{0}`nfor {1}:`n{2}" -f $Run.WorkingFolder, $file.InputPath, (Get-ErrorMessage $_.Exception))
                    }
                    $file.How = 'not staged'
                    $file.Reason = Get-ErrorMessage $_.Exception
                }
            }
        }
    } finally {
        Close-InputSource -Source $source
    }
    Write-StagingRecord -Run $Run -Crc32Checked $checkCrc32 -PaddingMessages $uploadRecords.PaddingMessages
}

function Write-StagingRecord {
    # The run log's lines on staging: how many files were staged how, what
    # was checked, each file cut or not staged with its reason, and what is
    # not known, once for all the files it is not known of. Each file not
    # read also goes to not-read.csv.
    param([hashtable]$Run, [bool]$Crc32Checked, [string[]]$PaddingMessages)
    $counts = @($Run.FilesToRead | Group-Object { $_.How } | Sort-Object Name | ForEach-Object { '{0}: {1}' -f $_.Name, (Format-Count $_.Count) })
    if ($counts.Count -eq 0) { $counts = @('no file') }
    Write-RunLogField 'Staged' ($counts -join "`n")
    if ($Run.Intake.ZipParts.Count -gt 0) {
        if ($Crc32Checked) { $checked = 'each entry read, against the zip''s record of it' } else { $checked = 'not checked: the zip matched its reference hash' }
        Write-RunLogField 'CRC-32' $checked
    }
    if ($null -ne $PaddingMessages -and $PaddingMessages.Count -gt 0) {
        Write-RunLogField 'Padded' ('{0} ranges of uploads the collector logged as not copied whole' -f (Format-Count $PaddingMessages.Count))
    }
    $problems = @($Run.CollectorRecordProblems)
    if ($problems.Count -gt 0) {
        $shown = @($problems | Select-Object -First $CollectorRecordProblemsShown)
        if ($problems.Count -gt $shown.Count) { $shown += ('and {0} more' -f (Format-Count ($problems.Count - $shown.Count))) }
        Write-RunLogField 'Records' ($shown -join "`n")
    }
    $notKnown = [ordered]@{}
    foreach ($file in $Run.FilesToRead) {
        if ($file.How -eq 'not staged' -or $file.How -eq 'not needed') {
            Add-NotReadRow -Path $Run.NotReadPath -Row (New-NotReadRow -Path $file.InputPath -SourcePath (Get-SourcePathText $file) `
                -Artefact $RoleArtefacts[$file.Role] -Reason $file.Reason)
            if ($file.How -eq 'not staged') { Write-RunLogField 'Not staged' ("{0}`n{1}" -f $file.InputPath, $file.Reason) }
        } elseif ($file.Decision.Cut) {
            Write-RunLogField 'Cut' ("{0}`n{1}" -f $file.InputPath, $file.Reason)
        } elseif ($null -ne $file.Reason) {
            if (-not $notKnown.Contains($file.Reason)) { $notKnown[$file.Reason] = @() }
            $notKnown[$file.Reason] += $file.InputPath
        }
    }
    foreach ($reason in $notKnown.Keys) { Write-RunLogField 'Read, but' ((@($reason) + $notKnown[$reason]) -join "`n") }
}
#endregion FUNCTIONS: Staging

#region FUNCTIONS: Tools
# Change 1-tools: finding the tools, recording them, and starting them
# (ADR 0009). The tools are looked for in -ToolsFolder alone where it is
# given, else on PATH; no installer's record is read. Each process is started
# directly, never through a shell, its arguments quoted by one function, and
# stopped and recorded on every way out of its step.

function Get-ToolLookupFolder {
    # The folders a tool is looked for in, in order. With a tools folder: the
    # folder, then each folder directly inside it (-ToolsSubfolderNames), then
    # each folder directly inside those (-NamesInSubfolders: a subfolder's
    # name to the names of the folders in it), and nothing else; the names in
    # ordinal order, one subfolder's after another's. Otherwise each PATH
    # entry in its order, trimmed; an entry that is not a full path (C:\... or
    # \\server\...) is never looked in, since it would resolve against
    # whatever folder is current. Pure: it reads only its parameters.
    param([string]$ToolsFolder, [string[]]$ToolsSubfolderNames = @(), [hashtable]$NamesInSubfolders = @{}, [string]$PathVariable)
    if ($ToolsFolder) {
        $ToolsFolder
        $names = [string[]]@($ToolsSubfolderNames)
        [System.Array]::Sort($names, [System.StringComparer]::OrdinalIgnoreCase)
        foreach ($name in $names) { [System.IO.Path]::Combine($ToolsFolder, $name) }
        foreach ($name in $names) {
            if (-not $NamesInSubfolders.ContainsKey($name)) { continue }
            $namesInside = [string[]]@($NamesInSubfolders[$name])
            [System.Array]::Sort($namesInside, [System.StringComparer]::OrdinalIgnoreCase)
            foreach ($nameInside in $namesInside) { [System.IO.Path]::Combine($ToolsFolder, $name, $nameInside) }
        }
        return
    }
    foreach ($entry in ("$PathVariable" -split ';')) {
        $folder = $entry.Trim()
        if ($folder -match '^[A-Za-z]:\\' -or $folder -match '^\\\\[^\\]') { $folder }
    }
}

function Find-ToolProgram {
    # Every path in -Folders, in their order, where the tool's program file
    # lies. Which one is used: Get-ToolProgramInOrderOfUse.
    param([hashtable]$Tool, [string[]]$Folders)
    # Path.Combine, not Join-Path, which refuses a drive that is not there; a
    # PATH entry holding a character no path may hold is passed over.
    foreach ($folder in $Folders) {
        try { $candidate = [System.IO.Path]::Combine($folder, $Tool['ProgramFile']) } catch [System.ArgumentException] { continue }
        if ([System.IO.File]::Exists($candidate)) { $candidate }
    }
}

function Select-NeededTool {
    # The tools an input needs: each whose kind of input file the input
    # holds. -KindsInInput $null (not known) needs every tool. Pure.
    param([hashtable[]]$Tools, [string[]]$KindsInInput)
    foreach ($tool in $Tools) {
        if ($null -eq $KindsInInput -or $KindsInInput -contains $tool['Reads']) { $tool }
    }
}

function ConvertTo-ToolNameList {
    # -WithoutTool's value as the tools' own names: comma-separated, each
    # one of -Tools' names in any letter case; anything else is refused.
    param([string]$Value, [hashtable[]]$Tools)
    foreach ($item in ($Value -split ',')) {
        $name = $item.Trim()
        $tool = @($Tools | Where-Object { $_['Name'] -ieq $name })
        if ($name -eq '' -or $tool.Count -ne 1) {
            throw ("{0}-WithoutTool takes the names of tools noctuary runs`n({1}), comma-separated;`n'{2}' is not one" -f
                $RefusalPrefix, (@($Tools | ForEach-Object { $_['Name'] }) -join ', '), $name)
        }
        $tool[0]['Name']
    }
}

function Get-MissingToolDecision {
    # What the run does about the tools it needs and has not found: those
    # -WithoutTool names it goes on without; any other stops it; a named
    # tool that is found runs as usual (ADR 0009). Pure.
    param([string[]]$MissingNames, [string[]]$NamedToGoWithout)
    return @{
        GoWithout    = @($MissingNames | Where-Object { $NamedToGoWithout -contains $_ })
        StopFor      = @($MissingNames | Where-Object { $NamedToGoWithout -notcontains $_ })
        NamedButFound = @($NamedToGoWithout | Where-Object { $MissingNames -notcontains $_ })
    }
}

function Get-ToolFileRecord {
    # One program file's SHA-256, Authenticode status and signer.
    param([string]$Path)
    $signature = Get-AuthenticodeSignature -LiteralPath $Path
    $signer = $null
    if ($null -ne $signature.SignerCertificate) { $signer = $signature.SignerCertificate.Subject }
    return @{ Path = $Path; Sha256 = (Get-FileSha256 -Path $Path); SignatureStatus = [string]$signature.Status; Signer = $signer }
}

function Get-ToolSignatureWarning {
    # A Warnings line for each file whose signature is not Valid, or whose
    # signer is not the vendor's. Pure.
    param([hashtable[]]$Files, [string]$VendorSubject)
    foreach ($file in $Files) {
        if ($file['SignatureStatus'] -ne 'Valid') {
            'tool file {0}: its signature is {1}, not Valid' -f $file['Path'], $file['SignatureStatus']
        } elseif ($file['Signer'] -cne $VendorSubject) {
            'tool file {0}: signed by {1}, not by its vendor ({2})' -f $file['Path'], $file['Signer'], $VendorSubject
        }
    }
}

function Read-ToolArgument {
    # The step 'checking the tools arguments', before the run folder is
    # made: refuses a -ToolsFolder that names no folder and a -WithoutTool
    # naming a tool noctuary does not run, and keeps both in $Run.
    param([hashtable]$Run)
    if ($Run.Arguments.ContainsKey('ToolsFolder')) {
        $item = $null
        if ($Run.Arguments['ToolsFolder']) { $item = Get-Item -LiteralPath $Run.Arguments['ToolsFolder'] -ErrorAction SilentlyContinue }
        if ($null -eq $item -or -not $item.PSIsContainer -or $item.PSProvider.Name -ne 'FileSystem') {
            throw ("{0}-ToolsFolder names no folder:`n{1}" -f $RefusalPrefix, $Run.Arguments['ToolsFolder'])
        }
        $Run.ToolsFolder = $item.FullName
    }
    if ($Run.Arguments.ContainsKey('WithoutTool')) {
        $Run.ToolsNamedToGoWithout = @(ConvertTo-ToolNameList -Value $Run.Arguments['WithoutTool'] -Tools $ToolTable)
    }
}

function Find-RunTool {
    # The step 'finding the tools': finds each tool the input needs, records
    # each in run.log, and stops the run (a throw) for one it lacks unless
    # the analyst chose to go on without it.
    param([hashtable]$Run, [string[]]$KindsInInput)
    $toolsFolder = $Run.ToolsFolder
    $namedToGoWithout = @($Run.ToolsNamedToGoWithout)

    $needed = @(Select-NeededTool -Tools $ToolTable -KindsInInput $KindsInInput)
    $found = @{}
    $lookedIn = @(Get-RunToolLookupFolder -ToolsFolder $toolsFolder)
    $placeLookedIn = 'the folders on PATH'   # as a prompted run's question names it
    while ($true) {
        foreach ($tool in $needed) {
            if ($found.ContainsKey($tool['Name'])) { continue }
            $candidates = @(Find-ToolProgram -Tool $tool -Folders $lookedIn)
            if ($candidates.Count -gt 0) { $found[$tool['Name']] = $candidates }
        }
        $missing = @($needed | Where-Object { -not $found.ContainsKey($_['Name']) } | ForEach-Object { $_['Name'] })
        if ($missing.Count -eq 0 -or -not $Run.Prompted) { break }
        $choice = Read-MissingToolChoice -Run $Run -MissingNames $missing -PlaceLookedIn $placeLookedIn
        if ($choice['Choice'] -eq 'continue') { $namedToGoWithout += $missing; break }
        if ($choice['Choice'] -ne 'folder') { break }
        $lookedIn = @(Get-RunToolLookupFolder -ToolsFolder $choice['Folder'])
        $placeLookedIn = $choice['Folder']
    }

    $decision = Get-MissingToolDecision -MissingNames $missing -NamedToGoWithout $namedToGoWithout
    if ($decision.StopFor.Count -gt 0) {
        throw ((@("a tool the input needs was not found: {0}`nlooked in:" -f ($decision.StopFor -join ', ')) + $lookedIn +
            @('-ToolsFolder gives the folder holding it;', '-WithoutTool <name> goes on without it')) -join "`n")
    }
    foreach ($name in $decision.NamedButFound) { Write-RunLogField 'Tool' ('{0}: named by -WithoutTool, but found: run as usual' -f $name) }
    $Run.ToolsGoneWithout = $decision.GoWithout
    foreach ($name in $decision.GoWithout) { Write-RunLogField 'Tool' ('{0}: not found; not run, at the analyst''s request' -f $name) }

    foreach ($tool in $needed) {
        if (-not $found.ContainsKey($tool['Name'])) { continue }
        $record = Get-ToolRecord -Tool $tool -Candidates $found[$tool['Name']]
        $Run.Tools[$tool['Name']] = $record
        $warnings = @(Get-ToolSignatureWarning -Files $record.Files -VendorSubject $ToolVendorSignerSubject)
        $Run.ToolWarnings += $warnings
        Write-RunLogField 'Tool' ((@(Format-ToolRecord -Name $tool['Name'] -Record $record) + $warnings) -join "`n")
    }
    Write-RunLogField 'Tools run with' ((@($ToolEnvironment.Keys | Sort-Object | ForEach-Object {
        if ($null -eq $ToolEnvironment[$_]) { '{0} removed' -f $_ } else { '{0}={1}' -f $_, $ToolEnvironment[$_] }
    })) -join "`n")
}

function Get-SubfolderName {
    # The names of the folders directly inside a folder, hidden ones too; a
    # folder that cannot be listed is thrown.
    param([string]$Folder)
    Get-ChildItem -LiteralPath $Folder -Directory -Force -ErrorAction Stop | ForEach-Object { $_.Name }
}

function Get-RunToolLookupFolder {
    # Get-ToolLookupFolder for this machine: the tools folder's subfolders
    # and the folders inside those listed, or the process's PATH read. A
    # tools folder that cannot be listed stops the run. A subfolder that
    # cannot be is itself still looked in; run.log names it, since a tool in
    # a folder inside it is not found.
    param([string]$ToolsFolder)
    if ($ToolsFolder) {
        $names = @(Get-SubfolderName -Folder $ToolsFolder)
        $namesInSubfolders = @{}
        foreach ($name in $names) {
            $subfolder = [System.IO.Path]::Combine($ToolsFolder, $name)
            try {
                $namesInSubfolders[$name] = @(Get-SubfolderName -Folder $subfolder)
            } catch {
                Write-RunLogField 'Not listed' ("{0}: a folder in the tools folder that could not be listed;`na tool in a folder inside it is not found: {1}" -f
                    $subfolder, (Get-ErrorMessage $_.Exception))
            }
        }
        return @(Get-ToolLookupFolder -ToolsFolder $ToolsFolder -ToolsSubfolderNames $names -NamesInSubfolders $namesInSubfolders)
    }
    return @(Get-ToolLookupFolder -PathVariable ([System.Environment]::GetEnvironmentVariable('PATH')))
}

function Test-ClrHeader {
    # Whether a Windows program, given as a seekable stream, has a CLR header:
    # an entry that is not all zero in its data directory 14 (Microsoft, "PE
    # Format": the file offsets and sizes below). Throws where the stream is
    # not such a program or ends too soon. Reads only the stream, and leaves
    # it open.
    param([System.IO.Stream]$Stream)
    $reader = New-Object System.IO.BinaryReader -ArgumentList $Stream
    $null = $Stream.Seek(0x3C, [System.IO.SeekOrigin]::Begin)
    $signatureOffset = [long]$reader.ReadUInt32()
    $null = $Stream.Seek($signatureOffset, [System.IO.SeekOrigin]::Begin)
    if ($reader.ReadUInt32() -ne 0x00004550) { throw 'no PE signature' }   # 'PE' and two NULs
    $null = $Stream.Seek($signatureOffset + 20, [System.IO.SeekOrigin]::Begin)
    $optionalHeaderSize = $reader.ReadUInt16()
    $optionalHeaderOffset = $signatureOffset + 24
    $null = $Stream.Seek($optionalHeaderOffset, [System.IO.SeekOrigin]::Begin)
    switch ($reader.ReadUInt16()) {
        0x10B { $directoriesOffset = 96 }    # PE32
        0x20B { $directoriesOffset = 112 }   # PE32+
        default { throw 'an optional header that is neither PE32 nor PE32+' }
    }
    $null = $Stream.Seek($optionalHeaderOffset + $directoriesOffset - 4, [System.IO.SeekOrigin]::Begin)
    if ($reader.ReadUInt32() -le 14) { return $false }   # the number of directories: no entry 14
    $entryOffset = $directoriesOffset + 14 * 8
    if ($optionalHeaderSize -lt $entryOffset + 8) { throw 'data directory 14 is outside the optional header' }
    $null = $Stream.Seek($optionalHeaderOffset + $entryOffset, [System.IO.SeekOrigin]::Begin)
    return ($reader.ReadUInt64() -ne 0)   # its address and size, four bytes each
}

function Get-ToolProgramBuild {
    # What a tool's program file shows of its build: ClrHeader 'none',
    # 'present' or 'not determined', the last with the Cause. The .NET 10
    # build's exe has no CLR header, the .NET Framework 4.7.2 build's has one;
    # a .dll or runtimeconfig.json beside the exe does not tell them apart
    # (the knowledge base at 1c513dcc, inferred from the vendor's zips of
    # EvtxECmd 2026.12.0 and RECmd 2026.11.0, not run).
    param([string]$Path)
    try {
        $stream = [System.IO.File]::Open($Path, [System.IO.FileMode]::Open, [System.IO.FileAccess]::Read, [System.IO.FileShare]::Read)
        try { $hasClrHeader = Test-ClrHeader -Stream $stream } finally { $stream.Dispose() }
    } catch {
        return @{ Path = $Path; ClrHeader = 'not determined'; Cause = Get-ErrorMessage $_.Exception }
    }
    if ($hasClrHeader) { return @{ Path = $Path; ClrHeader = 'present'; Cause = $null } }
    return @{ Path = $Path; ClrHeader = 'none'; Cause = $null }
}

function Get-ToolProgramInOrderOfUse {
    # A tool's program files (Get-ToolProgramBuild's), the one to use first:
    # those without a CLR header (the newest .NET build: ADR 0009), then
    # those with one, then those whose build is not determined, each group in
    # the lookup's order. Of several without one, which is the newest is not
    # determined: the first found is used. Pure.
    param([hashtable[]]$Programs)
    foreach ($clrHeader in @('none', 'present', 'not determined')) {
        $Programs | Where-Object { $_['ClrHeader'] -eq $clrHeader }
    }
}

function Get-ToolRecord {
    # What the run log records of a tool: its path and build, the versions
    # its file states, each program file's SHA-256 and signature, and any
    # other candidate found but not used. A build not determined goes to
    # run.log here, before the file is read again: that read can stop the run.
    param([hashtable]$Tool, [string[]]$Candidates)
    $programs = @(Get-ToolProgramInOrderOfUse -Programs @($Candidates | ForEach-Object { Get-ToolProgramBuild -Path $_ }))
    $programPath = $programs[0]['Path']
    if ($programs[0]['ClrHeader'] -eq 'not determined') {
        Write-RunLogField 'Tool' ("{0}: {1}`nbuild: {2}" -f $Tool['Name'], $programPath, (Format-ToolProgramBuild -Program $programs[0]))
    }
    $versionInfo = [System.Diagnostics.FileVersionInfo]::GetVersionInfo($programPath)
    $files = @(Get-ToolFileRecord -Path $programPath)
    $libraryPath = [System.IO.Path]::Combine([System.IO.Path]::GetDirectoryName($programPath), $Tool['LibraryFile'])
    if ([System.IO.File]::Exists($libraryPath)) { $files += Get-ToolFileRecord -Path $libraryPath }
    return @{
        Path = $programPath; Build = $programs[0]
        FileVersion = $versionInfo.FileVersion; ProductVersion = $versionInfo.ProductVersion
        Files = $files; LibraryFound = [System.IO.File]::Exists($libraryPath)
        OtherCandidates = @($programs | Select-Object -Skip 1)
    }
}

function Format-ToolRecord {
    # The run log's lines for one tool; a build not determined is already
    # there (Get-ToolRecord).
    param([string]$Name, [hashtable]$Record)
    '{0}: {1}' -f $Name, $Record.Path
    if ($Record.Build['ClrHeader'] -ne 'not determined') { 'build: {0}' -f (Format-ToolProgramBuild -Program $Record.Build) }
    'file version {0}; product version {1}' -f (Format-StatedValue $Record.FileVersion), (Format-StatedValue $Record.ProductVersion)
    foreach ($file in $Record.Files) {
        '{0}: SHA-256 {1}; signature {2}; signer {3}' -f (Split-Path -Leaf $file['Path']), $file['Sha256'],
            $file['SignatureStatus'], (Format-StatedValue $file['Signer'])
    }
    if (-not $Record.LibraryFound) { 'no program library beside it' }
    foreach ($other in $Record.OtherCandidates) { 'also found, not used: {0} ({1})' -f $other['Path'], (Format-ToolProgramBuild -Program $other) }
}

function Format-ToolProgramBuild {
    # What Get-ToolProgramBuild found, in the run log's words.
    param([hashtable]$Program)
    switch ($Program['ClrHeader']) {
        'none' { return 'no CLR header, as the .NET 10 build' }
        'present' { return 'a CLR header, as the .NET Framework 4.7.2 build' }
    }
    return ('not determined, its header could not be read: {0}' -f $Program['Cause'])
}

function Format-StatedValue {
    param([string]$Value)
    if ($Value) { return $Value }
    return 'not stated'
}

function ConvertTo-ToolArgumentLine {
    # The command line a tool is given, each argument quoted for the
    # parsing Windows programs use (CommandLineToArgvW's): an argument with a
    # space, a tab or a double quote, or an empty one, in double quotes, a
    # double quote inside escaped and the backslashes before it or at the
    # end doubled. No shell parses it, so % ! ^ & mean nothing in it. Pure.
    param([string[]]$Arguments)
    $quoted = foreach ($argument in $Arguments) {
        if ($argument -and $argument -notmatch '[\s"]') {
            $argument
        } else {
            '"' + (($argument -replace '(\\*)"', '$1$1\"') -replace '(\\+)$', '$1$1') + '"'
        }
    }
    return (@($quoted) -join ' ')
}

function New-ToolStartInfo {
    # How a tool process is started: directly (no shell), with no window of
    # its own console (so a Ctrl+C reaches noctuary alone, which stops it),
    # its standard output and error to pipes, and $ToolEnvironment over
    # noctuary's own environment.
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '',
        Justification = 'Makes an object in memory; starts nothing.')]
    param([string]$ProgramPath, [string]$ArgumentLine, [string]$WorkingFolder)
    $startInfo = New-Object System.Diagnostics.ProcessStartInfo
    $startInfo.FileName = $ProgramPath
    $startInfo.Arguments = $ArgumentLine
    $startInfo.WorkingDirectory = $WorkingFolder
    $startInfo.UseShellExecute = $false
    $startInfo.CreateNoWindow = $true
    $startInfo.RedirectStandardOutput = $true
    $startInfo.RedirectStandardError = $true
    foreach ($name in $ToolEnvironment.Keys) {
        if ($null -eq $ToolEnvironment[$name]) {
            $startInfo.EnvironmentVariables.Remove($name)
        } else {
            $startInfo.EnvironmentVariables[$name] = $ToolEnvironment[$name]
        }
    }
    return $startInfo
}

function Invoke-ToolProcess {
    # Runs one tool process and returns its record, which is in $Run.ToolRuns
    # from before the start: Outcome 'not started' (Error says why; nothing
    # thrown), 'exited' (ExitCode), 'stopped' (noctuary stopped it:
    # StopCause 'time limit' or 'the run stopping'), or 'stop not confirmed'.
    # Its standard output and error are copied, byte for byte, to two new
    # files (ConsoleComplete $true where both copies finished). It waits in
    # slices: -TimeLimitSeconds (0: none) and -BetweenWaits, run after each
    # slice, act while the tool blocks. Whatever ends the wait (the limit, an
    # error, a throw from -BetweenWaits, the run stopped by Ctrl+C), finally
    # stops a tool still running and records its outcome; a throw goes on to
    # the caller. The callers are 1-evtx-run's and 1-recmd's.
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSAvoidUsingEmptyCatchBlock', '',
        Justification = 'Each is in the finally that ends the tool: what it meets is judged by the lines after it.')]
    param(
        [hashtable]$Run, [string]$ToolName, [string]$ProgramPath, [string[]]$Arguments,
        [string]$WorkingFolder, [string]$StandardOutputPath, [string]$StandardErrorPath,
        [int]$TimeLimitSeconds = 0, [scriptblock]$BetweenWaits = $null
    )
    $record = @{
        Tool = $ToolName; ProgramPath = $ProgramPath; ArgumentLine = (ConvertTo-ToolArgumentLine -Arguments $Arguments)
        StandardOutputPath = $StandardOutputPath; StandardErrorPath = $StandardErrorPath
        Outcome = 'not started'; StopCause = $null; ExitCode = $null; ProcessId = $null
        StartedUtc = $null; EndedUtc = $null; ConsoleComplete = $null; Error = $null
    }
    $Run.ToolRuns += $record
    Write-RunLogField 'Tool started' ('{0}: "{1}" {2}' -f $ToolName, $ProgramPath, $record.ArgumentLine)
    $process = $null
    $outputFile = $null
    $errorFile = $null
    $copies = @()
    $stopCause = 'the run stopping'
    $closed = $false
    try {
        # The console files opened inside the block whose finally closes
        # them: one left open keeps the working folder from being removed.
        try {
            $outputFile = [System.IO.File]::Open($StandardOutputPath, [System.IO.FileMode]::CreateNew, [System.IO.FileAccess]::Write)
            $errorFile = [System.IO.File]::Open($StandardErrorPath, [System.IO.FileMode]::CreateNew, [System.IO.FileAccess]::Write)
            $process = New-Object System.Diagnostics.Process
            $process.StartInfo = New-ToolStartInfo -ProgramPath $ProgramPath -ArgumentLine $record.ArgumentLine -WorkingFolder $WorkingFolder
        } catch {
            $record.Error = Get-ErrorMessage $_.Exception
            return $record
        }
        # Start() inside the block whose finally stops and records the tool,
        # so that a stop of the run landing just after it is still acted on.
        try {
            $null = $process.Start()
        } catch {
            $record.Error = Get-ErrorMessage $_.Exception
            return $record
        }
        $record.StartedUtc = [DateTime]::UtcNow
        $record.Outcome = 'running'
        $record.ProcessId = $process.Id
        $copies = @($process.StandardOutput.BaseStream.CopyToAsync($outputFile), $process.StandardError.BaseStream.CopyToAsync($errorFile))
        $elapsed = [System.Diagnostics.Stopwatch]::StartNew()
        while (-not $process.WaitForExit($ToolWaitSliceMilliseconds)) {
            if ($TimeLimitSeconds -gt 0 -and $elapsed.Elapsed.TotalSeconds -ge $TimeLimitSeconds) { $stopCause = 'time limit'; break }
            if ($null -ne $BetweenWaits) { $null = & $BetweenWaits }
        }
    } catch {
        $record.Error = Get-ErrorMessage $_.Exception
        throw
    } finally {
        # A finally entered by a stop of the run is run whole, but one already
        # running when the stop lands is cut short, at its next command or
        # loop turn at the latest (run: a console file left open, and the
        # working folder with it). So all of the closing is done again, in a
        # finally that the stop then enters.
        try {
            Close-ToolRun -Record $record -Process $process -Copies $copies -StopCause $stopCause -ConsoleFiles @($outputFile, $errorFile)
            $closed = $true
        } finally {
            if (-not $closed) {
                Close-ToolRun -Record $record -Process $process -Copies $copies -StopCause $stopCause -ConsoleFiles @($outputFile, $errorFile)
            }
        }
    }
    return $record
}

function Close-ToolRun {
    # Ends what Invoke-ToolProcess started: stops the tool where it still
    # runs, records its outcome, closes its console files and its Process
    # object, whichever there are, and writes its "Tool ended" line. Run
    # again after being cut short at any point, it does what was left.
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSAvoidUsingEmptyCatchBlock', '',
        Justification = 'What each meets is judged by the lines after it, or, of a console file or the Process object, is only that it was closed.')]
    param([hashtable]$Record, [System.Diagnostics.Process]$Process, [object[]]$Copies, [string]$StopCause, [object[]]$ConsoleFiles)
    if ($Record.Outcome -in @('not started', 'running')) {
        # .NET calls first, so that the outcome is kept however the step ends.
        # Whether a process was started is asked of the Process object, never
        # of a flag set after Start(), which a stop of the run could land
        # before. get_Id() throws where none was; the property Id would not:
        # PowerShell 5.1 gives $null for a property whose getter throws.
        $started = $true
        try { $null = $Process.get_Id() } catch { $started = $false }
        $stopped = $null -ne $Record.StopCause   # by a closing cut short
        if ($started -and -not $Process.HasExited) {
            $Record.StopCause = $StopCause
            try {
                $Process.Kill()
                $stopped = $true
            } catch [System.InvalidOperationException] {
                # it exited between the test and the kill: confirmed below
            } catch {
                $Record.Error = (@($Record.Error, (Get-ErrorMessage $_.Exception)) | Where-Object { $_ }) -join '; '
            }
            $null = $Process.WaitForExit($ToolStopConfirmMilliseconds)
        }
        if ($started -and -not $Process.HasExited) {
            $Record.Outcome = 'stop not confirmed'
        } elseif ($started) {
            $Record.ExitCode = $Process.ExitCode
            $Record.EndedUtc = $Process.ExitTime.ToUniversalTime()
            $Record.ConsoleComplete = $false
            if ($Copies.Count -eq 2) {
                try { $Record.ConsoleComplete = [System.Threading.Tasks.Task]::WaitAll([System.Threading.Tasks.Task[]]$Copies, $ToolStopConfirmMilliseconds) } catch [System.AggregateException] { }
            }
            # The outcome last: with it set, none of this is done again.
            if ($stopped) { $Record.Outcome = 'stopped' } else { $Record.StopCause = $null; $Record.Outcome = 'exited' }
        } elseif ($null -eq $Record.Error) {
            $Record.Error = $StopCause
        }
    }
    foreach ($resource in @($ConsoleFiles) + $Process) { try { $resource.Dispose() } catch { } }
    if ($Record.Outcome -eq 'not started') { $ending = '{0}: not started: {1}' -f $Record.Tool, $Record.Error } else { $ending = Format-ToolRunOutcome -Record $Record }
    # Written in one go, and not where a closing cut short had just written it.
    $ending = @(Format-FieldLine -Label 'Tool ended' -Value $ending) -join "`r`n"
    if (-not [System.IO.File]::ReadAllText($script:RunLogPath).EndsWith($ending + "`r`n", [StringComparison]::Ordinal)) { Write-RunLogLine $ending }
}

function Format-ToolRunOutcome {
    # The run log's line for how a tool process ended. Pure.
    param([hashtable]$Record)
    $line = '{0} (process {1}): {2}' -f $Record.Tool, $Record.ProcessId, $Record.Outcome
    if ($null -ne $Record.StopCause) { $line += ' by noctuary ({0})' -f $Record.StopCause }
    if ($null -ne $Record.ExitCode) { $line += '; exit code {0}' -f $Record.ExitCode }
    if ($null -ne $Record.EndedUtc) { $line += '; ended ' + (Format-UtcTime $Record.EndedUtc) }
    if ($Record.ConsoleComplete -eq $false) { $line += '; its console not copied whole' }
    if ($null -ne $Record.Error) { $line += '; ' + $Record.Error }
    return $line
}
#endregion FUNCTIONS: Tools

#region FUNCTIONS: ToolOutput
# Change 1-tool-output: one line of a tool's JSON read against the form
# tested ($ToolOutputKeys), and the two records the readers hand on: what was
# read of each file (New-ToolOutput), and each record kept (New-ToolRecord).

function Get-ToolOutputForm {
    # The keys tested of one tool's lines, by name, letter case included. Pure.
    param([string]$Tool, [object[]]$Keys)
    $form = New-Object 'System.Collections.Generic.Dictionary[string,object]' -ArgumentList ([System.StringComparer]::Ordinal)
    foreach ($key in $Keys) { if ($key['Tool'] -eq $Tool) { $form.Add($key['Key'], $key) } }
    if ($form.Count -eq 0) { throw ('no output form is known for {0}' -f $Tool) }
    return $form
}

function ConvertFrom-ToolOutputLine {
    # One line of a tool's JSON as @{ Values; Problem }: its keys to their
    # values, or $null and why the line is not of the form tested. A problem
    # names a key, never a value: a value is evidence. Pure.
    param([string]$Line, [System.Collections.Generic.Dictionary[string, object]]$Form)
    try {
        $parsed = ConvertFrom-Json -InputObject $Line -ErrorAction Stop
    } catch {
        return @{ Values = $null; Problem = 'not a line of JSON' }
    }
    if ($parsed -isnot [System.Management.Automation.PSCustomObject]) { return @{ Values = $null; Problem = 'not a JSON object' } }
    $values = @{}
    foreach ($property in $parsed.PSObject.Properties) {
        if (-not $Form.ContainsKey($property.Name)) {
            return @{ Values = $null; Problem = ('a key of no tested form: ''{0}''' -f $property.Name) }
        }
        $type = $Form[$property.Name]['Type']
        if (-not (Test-ToolOutputValue -Value $property.Value -Type $type)) {
            return @{ Values = $null; Problem = ('the key {0} is not {1}' -f $property.Name, $type) }
        }
        $values[$property.Name] = $property.Value
    }
    foreach ($key in $Form.Values) {
        if ($key['Always'] -and -not $values.ContainsKey($key['Key'])) {
            return @{ Values = $null; Problem = ('the key {0} is missing' -f $key['Key']) }
        }
    }
    return @{ Values = $values; Problem = $null }
}

function Test-ToolOutputValue {
    # Whether a value read from JSON is of a type of $ToolOutputKeys. Pure.
    param($Value, [string]$Type)
    if ($Type -eq 'text') { return ($Value -is [string]) }
    if ($Type -eq 'text-or-null') { return ($null -eq $Value -or $Value -is [string]) }
    if ($Type -eq 'number') { return ($Value -is [int] -or $Value -is [long]) }
    if ($Type -eq 'true-or-false') { return ($Value -is [bool]) }
    throw ('$ToolOutputKeys names a type it does not define: ''{0}''' -f $Type)
}

function ConvertFrom-ToolTimeText {
    # The time a tool's JSON gives as yyyy-MM-ddTHH:mm:ss.fffffffZ, to the
    # tick and of kind Utc; $null for any other text, never a guess. Pure.
    param([string]$Text)
    $time = [DateTime]::MinValue
    $styles = [System.Globalization.DateTimeStyles]::AssumeUniversal -bor [System.Globalization.DateTimeStyles]::AdjustToUniversal
    if ([DateTime]::TryParseExact($Text, "yyyy-MM-dd'T'HH:mm:ss.fffffff'Z'", [System.Globalization.CultureInfo]::InvariantCulture, $styles, [ref]$time)) {
        return $time
    }
    return $null
}

function Get-PathInRunFolder {
    # A path below the run folder, from the run folder: how the outputs name
    # a tool's output file (ADR 0011, Records). Pure.
    param([string]$RunFolder, [string]$Path)
    $prefix = $RunFolder.TrimEnd('\') + '\'
    if (-not $Path.StartsWith($prefix, [StringComparison]::OrdinalIgnoreCase)) { throw ('{0} is not in the run folder' -f $Path) }
    return $Path.Substring($prefix.Length)
}

function New-ToolOutput {
    # A record of $Run.ToolOutputs: what was read of one file in one reading.
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '',
        Justification = 'Makes a hashtable in memory; changes nothing outside it.')]
    param([hashtable]$File, [string]$Reading, [string]$OutputFile, [hashtable]$ToolRun)
    return @{
        File            = $File       # the file read: its record in $Run.FilesToRead
        Reading         = $Reading    # 'event log', 'replayed', 'unreplayed' or 'clean'
        OutputFile      = $OutputFile # the tool's output file, from the run folder; several files can share one
        ToolRun         = $ToolRun    # the process that wrote it: its record in $Run.ToolRuns
        Lines           = 0           # this file's lines in it
        Kept            = 0           # of those: kept as records
        LeftOutByEvent  = 0           # of those: left out by noctuary, not an event it reads
        LeftOutByWindow = 0           # of those: left out by noctuary, outside the date window
        Problems        = @()         # of those: not of the form tested, '<line>: <why>'
    }
}

function New-ToolRecord {
    # One record a tool wrote, as every later step reads it.
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '',
        Justification = 'Makes a hashtable in memory; changes nothing outside it.')]
    param([string]$Tool, [hashtable]$File, [string]$OutputFile, [long]$Line, [hashtable]$Values, [string]$TimeKey)
    $timeText = $Values[$TimeKey]
    return @{
        Tool            = $Tool       # the tool that wrote it
        File            = $File       # the file it is from: its record in $Run.FilesToRead
        OutputFile      = $OutputFile # its place in the tool output: the file, from the run folder,
        Line            = $Line       # and the line, from 1
        AlsoAt          = $null       # its place in the other reading of a dirty hive, @{ OutputFile; Line }, where that holds it too
        ValueSource     = $null       # a registry value's: which reading of its hive holds it (change 1-recmd); $null for an event record
        Values          = $Values     # the tool's keys to their values, as written; a key the tool left out is not in it
        TimeText        = $timeText   # the record's own time as the tool wrote it, or $null
        TimeUtc         = $(if ($null -ne $timeText) { ConvertFrom-ToolTimeText -Text $timeText }) # the same as a DateTime; $null where none was written, or not in the form tested
        WindowPlacement = $null       # 'Inside' or 'Outside' the date window by that time, 'NoTime' where it has none; $null with no date window
    }
}
#endregion FUNCTIONS: ToolOutput

#region FUNCTIONS: DateWindow
# Change 1-date-window: the date window (ADR 0004). The analyst gives each
# bound, both optional, as text; New-DateWindow checks them once, at the
# run's start, and the window it makes is $Run.DateWindow from then on. The
# runs apply it after every tool run, record by record, through
# Get-DateWindowPlacement; a tool's own date filter, where one is used, is
# given Start and End, or MarginStart and MarginEnd where the time it
# compares is not known to be UTC (ADR 0004).

# One bound as given: the date, then optionally a time to the minute, the
# second or up to seven digits of a second, after a space or a T, then
# optionally Z or +00:00 after a time. [0-9], not \d, which takes any
# Unicode digit; \z, not $, which also matches before a final line feed;
# matched case-sensitively ([regex]::Match), so a lower-case t or z is
# refused.
$DateWindowBoundPattern = '^([0-9]{4})-([0-9]{2})-([0-9]{2})(?:[ T]([0-9]{2}):([0-9]{2})(?::([0-9]{2})(?:\.([0-9]{1,7}))?)?(?:Z|\+00:00)?)?\z'

function ConvertFrom-DateWindowBoundText {
    # The first and last instant, in UTC, of what one bound's text names: a
    # day, a minute, a second, or a part of a second as fine as its digits
    # (ADR 0004: an end given as a day, minute or second covers all of it).
    # Returns @{ First; Last }, each a [DateTime] of kind Utc. Throws a
    # refusal naming -ParameterName where the text is not in an accepted
    # form or names no date and time that exists. Pure.
    param([string]$Text, [string]$ParameterName)
    $parts = [regex]::Match($Text, $DateWindowBoundPattern)
    if (-not $parts.Success) {
        throw ((@("{0}-{1} '{2}'`nis not in an accepted form:" -f $RefusalPrefix, $ParameterName, $Text) + $DateWindowBoundForms) -join "`n")
    }
    $hour = '00'; $minute = '00'; $second = '00'
    $unitTicks = [TimeSpan]::TicksPerDay
    if ($parts.Groups[4].Success) {
        $hour = $parts.Groups[4].Value; $minute = $parts.Groups[5].Value
        $unitTicks = [TimeSpan]::TicksPerMinute
    }
    if ($parts.Groups[6].Success) {
        $second = $parts.Groups[6].Value
        $unitTicks = [TimeSpan]::TicksPerSecond
    }
    $fractionTicks = [long]0
    if ($parts.Groups[7].Success) {
        $digits = $parts.Groups[7].Value
        $fractionTicks = [long]::Parse($digits.PadRight(7, '0'), [Globalization.CultureInfo]::InvariantCulture)
        $unitTicks = [long][Math]::Pow(10, 7 - $digits.Length)
    }
    # The invariant culture's Gregorian calendar, never the machine's; a
    # month 13, a 30 February, an hour 24 or a second 60 does not parse.
    $wholeSecondText = '{0}-{1}-{2} {3}:{4}:{5}' -f $parts.Groups[1].Value, $parts.Groups[2].Value,
        $parts.Groups[3].Value, $hour, $minute, $second
    $wholeSecond = [DateTime]::MinValue
    $styles = [Globalization.DateTimeStyles]::AssumeUniversal -bor [Globalization.DateTimeStyles]::AdjustToUniversal
    if (-not [DateTime]::TryParseExact($wholeSecondText, 'yyyy-MM-dd HH:mm:ss',
            [Globalization.CultureInfo]::InvariantCulture, $styles, [ref]$wholeSecond)) {
        throw ("{0}-{1} '{2}'`nnames no date and time that exists" -f $RefusalPrefix, $ParameterName, $Text)
    }
    $first = $wholeSecond.AddTicks($fractionTicks)
    # A unit starts on a multiple of its own length, so its last tick is at
    # most DateTime.MaxValue: 9999-12-31 as an end is the last tick there is.
    return @{ First = $first; Last = $first.AddTicks($unitTicks - 1) }
}

function New-DateWindow {
    # The run's date window from the two bounds' texts, as -StartUtc and
    # -EndUtc gave them ($null where a bound was not given; untyped, so
    # that $null is not turned into an empty text, which is refused):
    # $null where neither was given; otherwise a hashtable holding
    #   StartText, EndText     - the bounds as given, or $null
    #   Start, End             - the first instant of the start's unit and
    #                            the last of the end's, in UTC; both
    #                            inclusive; $null for a bound not given
    #   MarginStart, MarginEnd - Start and End widened by the margin for a
    #                            time not known to be UTC
    # Throws a refusal for a bound not accepted or an end before the start.
    # Pure but for the CONFIG values it reads.
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '',
        Justification = 'Makes a hashtable in memory; changes nothing outside it.')]
    param($StartText, $EndText)
    if ($null -eq $StartText -and $null -eq $EndText) { return $null }
    $window = @{
        StartText = $StartText; EndText = $EndText
        Start = $null; End = $null; MarginStart = $null; MarginEnd = $null
    }
    if ($null -ne $StartText) {
        $window.Start = (ConvertFrom-DateWindowBoundText -Text $StartText -ParameterName 'StartUtc').First
        $window.MarginStart = Get-ShiftedTimeWithinRange -Utc $window.Start -Hours $DateWindowMarginEarliestOffsetHours
    }
    if ($null -ne $EndText) {
        $window.End = (ConvertFrom-DateWindowBoundText -Text $EndText -ParameterName 'EndUtc').Last
        $window.MarginEnd = Get-ShiftedTimeWithinRange -Utc $window.End -Hours $DateWindowMarginLatestOffsetHours
    }
    if ($null -ne $window.Start -and $null -ne $window.End -and $window.End -lt $window.Start) {
        throw ("{0}-EndUtc '{1}'`nends before -StartUtc '{2}' starts" -f $RefusalPrefix, $EndText, $StartText)
    }
    return $window
}

function Get-ShiftedTimeWithinRange {
    # A UTC time moved by a number of hours, held to DateTime's range, so
    # that a bound in the first or last hours there is widened as far as
    # times go. Pure.
    param([DateTime]$Utc, [int]$Hours)
    $ticks = $Utc.Ticks + [long]$Hours * [TimeSpan]::TicksPerHour
    $ticks = [Math]::Max([DateTime]::MinValue.Ticks, [Math]::Min([DateTime]::MaxValue.Ticks, $ticks))
    return New-Object DateTime -ArgumentList ([long]$ticks), ([DateTimeKind]::Utc)
}

function Get-DateWindowPlacement {
    # Where one record's own time falls against the date window (ADR 0004),
    # for the runs to apply after every tool run, per tool output, before
    # records are joined:
    #   'Inside'       - a time known to be UTC, between the bounds
    #   'KeptOnMargin' - a time not known to be UTC (of unknown zone, or a
    #                    local time not converted) that, read in some zone
    #                    of the margin, falls between the bounds: kept, its
    #                    row's caveat and the Warnings count the caller's
    #   'Outside'      - any other: filtered out by noctuary after the run
    # Both bounds inclusive; a bound not given limits nothing. -Time is the
    # time as the record gives it, of kind Utc where -TimeKnownUtc; a time
    # UTC by noctuary's own test not yet reviewed, or a local time already
    # converted, is known to be UTC here (ADR 0001, 0004). A record
    # whose time could not be read is not this function's to place. The
    # caller calls it only where $Run.DateWindow is not $null. Pure.
    param(
        [DateTime]$Time,
        [bool]$TimeKnownUtc,
        [ValidateNotNull()][hashtable]$DateWindow
    )
    if ($TimeKnownUtc) {
        if ($Time.Kind -ne [DateTimeKind]::Utc) { throw 'a time known to be UTC must be of kind Utc' }
        $from = $DateWindow.Start; $to = $DateWindow.End; $kept = 'Inside'
    } else {
        $from = $DateWindow.MarginStart; $to = $DateWindow.MarginEnd; $kept = 'KeptOnMargin'
    }
    # DateTime compares ticks alone, whatever the kind.
    if ($null -ne $from -and $Time -lt $from) { return 'Outside' }
    if ($null -ne $to -and $Time -gt $to) { return 'Outside' }
    return $kept
}

function Format-DateWindow {
    # The date window as the run log states it: to the tick, in UTC (ADR
    # 0004), then the bounds as given; 'none' where no window is given.
    param([hashtable]$DateWindow)
    if ($null -eq $DateWindow) { return 'none' }
    if ($null -eq $DateWindow.Start) { $from = 'no start' } else { $from = Format-DateWindowTime $DateWindow.Start }
    if ($null -eq $DateWindow.End) { $to = 'no end' } else { $to = Format-DateWindowTime $DateWindow.End }
    $given = @()
    if ($null -ne $DateWindow.StartText) { $given += ('-StartUtc ''{0}''' -f $DateWindow.StartText) }
    if ($null -ne $DateWindow.EndText) { $given += ('-EndUtc ''{0}''' -f $DateWindow.EndText) }
    return ('{0} to {1}' -f $from, $to) + "`n" + ('as given: {0}' -f ($given -join ', '))
}

function Format-DateWindowTime {
    # A bound to the tick: yyyy-MM-ddTHH:mm:ss.fffffffZ.
    param([DateTime]$Utc)
    if ($Utc.Kind -ne [DateTimeKind]::Utc) { throw 'a date window''s bound must be UTC' }
    return $Utc.ToString("yyyy-MM-dd'T'HH:mm:ss.fffffff'Z'", [Globalization.CultureInfo]::InvariantCulture)
}
#endregion FUNCTIONS: DateWindow

#region FUNCTIONS: Hives
# Change 1-recmd: the hives read with RECmd, one process a hive, by
# noctuary's own batch file. A hive whose logs were applied is read again as
# the hive file alone, and the two readings are made one.

function ConvertTo-HiveBatchText {
    # The batch file RECmd reads, from $HiveBatchEntries: YAML, each text in
    # single quotes, so that * and { are text. Every entry has its plugins
    # off, so that a key's values come out as themselves, and binary values
    # as their bytes (upper-case hexadecimal pairs joined by hyphens: the
    # knowledge base at 1c513dcc, inferred). Pure.
    param([object[]]$Entries)
    $lines = @('Description: ''The registry values of the host facts''', 'Author: ''outis''', 'Version: ''1''',
        'Id: ''5f0c1f0e-6d0b-4c39-9b53-0d2f3b8f4a61''', 'Keys:')
    foreach ($entry in $Entries) {
        $fields = [ordered]@{ Description = $entry['Fact']; HiveType = $entry['HiveType']; Category = $entry['Fact']; KeyPath = $entry['KeyPath'] }
        if ($null -ne $entry['ValueName']) { $fields['ValueName'] = $entry['ValueName'] }
        $lines += '    -'
        foreach ($name in $fields.Keys) { $lines += '        {0}: ''{1}''' -f $name, $fields[$name].Replace('''', '''''') }
        $lines += @('        Recursive: false', '        DisablePlugin: true', '        IncludeBinary: true')
    }
    return ($lines -join "`r`n") + "`r`n"
}

function Get-HiveArgument {
    # RECmd's arguments for one hive. --nl true: a dirty hive with no log
    # beside it is read as it is, where RECmd would refuse it; one with its
    # logs beside it is replayed all the same (the knowledge base at
    # 1c513dcc, inferred). --recover true: deleted keys and values too. Pure.
    param([string]$HivePath, [string]$BatchPath, [string]$OutputPath)
    $split = $OutputPath.LastIndexOf('\')
    return @('-f', $HivePath, '--bn', $BatchPath, '--json', $OutputPath.Substring(0, $split), '--jsonf', $OutputPath.Substring($split + 1),
        '--nl', 'true', '--recover', 'true', '--co', 'false')
}

function ConvertFrom-HiveConsole {
    # What RECmd's console lines show of the one hive it was given: how many
    # lines show each thing ($HiveConsoleLines), the counts and the log names
    # they hold, and the lines not known. Pure.
    param($Lines, [object[]]$Patterns)
    $console = @{ Shown = @{}; Rows = $null; Hives = $null; LogsApplied = $null; NotKnown = @() }
    foreach ($pattern in $Patterns) { $console.Shown[$pattern['Shows']] = 0 }
    $console.NotKnown = @(foreach ($line in $Lines) {
        $known = $line -eq ''
        foreach ($pattern in $Patterns) {
            if ($line -cmatch $pattern['Pattern']) {
                $known = $true
                $console.Shown[$pattern['Shows']]++
                if ($Matches.ContainsKey('rows')) {
                    $console.Rows = [long]($Matches['rows'].Replace(',', ''))
                    $console.Hives = [long]($Matches['hives'].Replace(',', ''))
                }
                if ($Matches.ContainsKey('logs')) { $console.LogsApplied = $Matches['logs'] }
            }
        }
        if (-not $known) { $line }
    })
    return $console
}

function Get-HiveState {
    # How a hive was read, as @{ Reading; Caveat }: 'replayed', 'unreplayed',
    # 'clean' or 'not determined'. -ShownRead: whether a line of the output
    # shows the hive was read. No line on a hive's state means not dirty only
    # then, and where every line is known: a hive RECmd passed over prints
    # none either. Pure.
    param([hashtable]$Console, [bool]$ShownRead, [object[]]$Patterns)
    $notDetermined = @{ Reading = 'not determined'; Caveat = $null }
    $shown = $Console.Shown
    if (-not $ShownRead -or $shown['processing'] -ne 1) { return $notDetermined }
    if ($shown['an error'] -gt 0 -or $shown['not processed'] -gt 0 -or $shown['in use'] -gt 0) { return $notDetermined }
    $states = @($Patterns | Where-Object { $null -ne $_['Reading'] -and $shown[$_['Shows']] -gt 0 })
    if ($states.Count -gt 1) { return $notDetermined }
    if ($shown['sequence numbers differ'] -gt 0 -and ($states.Count -eq 0 -or $states[0]['Reading'] -eq 'replayed')) { return $notDetermined }
    if ($states.Count -eq 0 -and $Console.NotKnown.Count -gt 0) { return $notDetermined }
    if ($states.Count -eq 0) { return @{ Reading = 'clean'; Caveat = $null } }
    return @{ Reading = $states[0]['Reading']; Caveat = $states[0]['Caveat'] }
}

function Get-HiveReadingProblem {
    # What is wrong with a reading of a hive, as far as RECmd shows it, a
    # line each; none only where RECmd's end, its counts, its output and the
    # hive given all agree, and a line of the output shows the hive was read:
    # that RECmd reported nothing wrong, not that the hive is whole. Pure.
    param([hashtable]$Reading, [hashtable]$Console, [bool]$ShownRead)
    $toolRun = $Reading.ToolRun
    if ($toolRun.Outcome -ne 'exited') { 'RECmd: {0}' -f $toolRun.Outcome }
    elseif ($toolRun.ExitCode -ne 0) { 'RECmd exited with code {0}' -f $toolRun.ExitCode }
    if ($toolRun.Outcome -eq 'not started') { return }
    if ($toolRun.ConsoleComplete -ne $true) { 'RECmd''s console was not copied whole' }
    foreach ($shows in @('processing', 'counts')) {
        if ($Console.Shown[$shows] -ne 1) { 'console lines that show ''{0}'': {1}, 1 expected' -f $shows, $Console.Shown[$shows] }
    }
    foreach ($shows in @('not processed', 'an error', 'in use')) {
        if ($Console.Shown[$shows] -gt 0) { 'RECmd''s console shows ''{0}'' for the hive' -f $shows }
    }
    if ($Console.NotKnown.Count -gt 0) {
        'RECmd''s console holds lines not known: {0}, so part of the hive may not be read; the first: {1}' -f $Console.NotKnown.Count, $Console.NotKnown[0]
    }
    if ($null -ne $Console.Hives -and $Console.Hives -ne 1) { '1 hive was given, RECmd counts {0}' -f $Console.Hives }
    if ($null -ne $Console.Rows -and $Console.Rows -ne $Reading.Output.Lines) {
        'rows RECmd counts: {0}, lines in its output: {1}' -f $Console.Rows, $Reading.Output.Lines
    }
    if ($Reading.Output.Problems.Count -gt 0) { 'lines of its output not read: {0}' -f $Reading.Output.Problems.Count }
    if (-not $ShownRead) { 'no line of the output shows the hive was read: RECmd passed it over, or takes it for another kind of hive by its header' }
    elseif ($Reading.Output.Reading -eq 'not determined') { 'RECmd''s lines do not show whether the hive was not dirty, replayed or read as it is' }
    elseif ($Reading.Alone -and $Reading.Output.Reading -ne 'unreplayed') { 'read alone, the hive is not shown to be dirty, but its logs were applied before' }
}

function New-HiveReading {
    # A record of $Run.HiveReadings: one hive to be read by one process. Its
    # problem until that reading is judged is that it was not made.
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '',
        Justification = 'Makes a hashtable in memory; changes nothing outside it.')]
    param([hashtable]$File, [string]$Name, [bool]$Alone)
    return @{
        File        = $File            # the hive: its record in $Run.FilesToRead
        Name        = $Name            # the reading's name, in its output's and console files' names
        Alone       = $Alone           # whether it is the second reading: the hive file without its logs
        HivePath    = $File.ReadPath   # the path RECmd is given; a second reading's is a copy in the working folder
        OutputPath  = $null            # the JSON file RECmd is to write
        ToolRun     = $null            # the process: its record in $Run.ToolRuns; $null where none was tried
        Output      = $null            # what was read of the output: its record in $Run.ToolOutputs, its Reading 'clean', 'replayed', 'unreplayed' or 'not determined'
        LogsApplied = $null            # the names of the logs RECmd says it applied
        Caveat      = $null            # what rests on this reading says so, and Processing is WARN; $null for none
        DataAfter   = $false           # whether RECmd found data after the length the hive's header gives
        Problems    = @('not read')    # what is wrong with it, as far as RECmd shows it: any fails Processing
        Records     = @()              # its records, until the hive's readings are made one
    }
}

function Copy-HiveAlone {
    # Copies a hive file, without its logs, into a folder of its own and
    # returns the copy's path. Its attributes are cleared, so that a
    # read-only one goes with the working folder.
    param([string]$HivePath, [string]$Folder)
    $null = [System.IO.Directory]::CreateDirectory($Folder)
    $target = $Folder + $HivePath.Substring($HivePath.LastIndexOf('\'))
    [System.IO.File]::Copy($HivePath, $target)
    [System.IO.File]::SetAttributes($target, [System.IO.FileAttributes]::Normal)
    return $target
}

function Invoke-WaitingHiveReading {
    # Runs RECmd for each reading in the queue, side by side: while
    # Invoke-ToolProcess waits for one, its -BetweenWaits comes back here
    # and starts the next, so each call sits inside the one before and all
    # have ended when the first returns. A stop of the run stops them all,
    # through the finally of each. The script block is no closure (a closure
    # would not find this script's functions): it finds $Waiting,
    # $BatchPath and $ConsoleFolder in this function's scope, above
    # Invoke-ToolProcess's, which has none of those names.
    param([hashtable]$Run, [System.Collections.Queue]$Waiting, [string]$BatchPath, [string]$ConsoleFolder)
    while ($Waiting.Count -gt 0) {
        $reading = $Waiting.Dequeue()
        $reading.ToolRun = Invoke-ToolProcess -Run $Run -ToolName 'RECmd' -ProgramPath $Run.Tools['RECmd'].Path `
            -Arguments (Get-HiveArgument -HivePath $reading.HivePath -BatchPath $BatchPath -OutputPath $reading.OutputPath) `
            -WorkingFolder $Run.WorkingFolder `
            -StandardOutputPath ('{0}\{1}.out' -f $ConsoleFolder, $reading.Name) -StandardErrorPath ('{0}\{1}.err' -f $ConsoleFolder, $reading.Name) `
            -BetweenWaits { Invoke-WaitingHiveReading -Run $Run -Waiting $Waiting -BatchPath $BatchPath -ConsoleFolder $ConsoleFolder }
    }
}

function Read-HiveOutput {
    # Reads one reading's JSON line by line into its records and its Output.
    # A line that names another hive than the one given, or a last write
    # time not of the form tested, is a problem, never a record.
    param([hashtable]$Run, [hashtable]$Reading)
    $output = $Reading.Output
    if (-not [System.IO.File]::Exists($Reading.OutputPath)) { return }
    $form = Get-ToolOutputForm -Tool 'RECmd' -Keys $ToolOutputKeys
    $reader = New-Object System.IO.StreamReader -ArgumentList $Reading.OutputPath, ([System.Text.Encoding]::UTF8)
    try {
        $Reading.Records = @(while ($null -ne ($line = $reader.ReadLine())) {
            $output.Lines++
            $read = ConvertFrom-ToolOutputLine -Line $line -Form $form
            $problem = $read.Problem
            if ($null -eq $problem -and $read.Values['HivePath'] -cne $Reading.HivePath) { $problem = 'its HivePath is not the hive given' }
            if ($null -eq $problem) {
                $record = New-ToolRecord -Tool 'RECmd' -File $Reading.File -OutputFile $output.OutputFile -Line $output.Lines `
                    -Values $read.Values -TimeKey 'LastWriteTimestamp'
                if ($null -ne $record.TimeText -and $null -eq $record.TimeUtc) { $problem = 'its LastWriteTimestamp is not of the form tested' }
            }
            if ($null -ne $problem) {
                $output.Problems += '{0}: {1}' -f $output.Lines, $problem
                continue
            }
            if ($null -ne $Run.DateWindow) {
                if ($null -eq $record.TimeUtc) { $record.WindowPlacement = 'NoTime' }
                else { $record.WindowPlacement = Get-DateWindowPlacement -Time $record.TimeUtc -TimeKnownUtc $true -DateWindow $Run.DateWindow }
            }
            $output.Kept++
            $record
        })
    } finally {
        $reader.Dispose()
    }
}

function Complete-HiveReading {
    # Reads what one RECmd process wrote and judges the reading by it. The
    # root key's row shows the hive was read only where RECmd takes the hive
    # for the kind its file name says.
    param([hashtable]$Run, [hashtable]$Reading)
    $Reading.Output = New-ToolOutput -File $Reading.File -Reading 'not determined' -ToolRun $Reading.ToolRun `
        -OutputFile (Get-PathInRunFolder -RunFolder $Run.Folder -Path $Reading.OutputPath)
    $Run.ToolOutputs += $Reading.Output
    Read-HiveOutput -Run $Run -Reading $Reading
    $consoleLines = @()
    if ($Reading.ToolRun.Outcome -ne 'not started') {
        $consoleLines = @(foreach ($path in @($Reading.ToolRun.StandardOutputPath, $Reading.ToolRun.StandardErrorPath)) { [System.IO.File]::ReadAllLines($path) })
    }
    $console = ConvertFrom-HiveConsole -Lines $consoleLines -Patterns $HiveConsoleLines
    $kind = $Reading.HivePath.Substring($Reading.HivePath.LastIndexOf('\') + 1)
    $shownRead = @($Reading.Records | Where-Object { $_.Values['Category'] -ceq $HiveReadFact -and $_.Values['HiveType'] -eq $kind }).Count -gt 0
    $state = Get-HiveState -Console $console -ShownRead $shownRead -Patterns $HiveConsoleLines
    $Reading.Output.Reading = $state.Reading
    $Reading.LogsApplied = $console.LogsApplied
    $Reading.DataAfter = $console.Shown['data after the hive'] -gt 0
    if (-not $Reading.Alone) { $Reading.Caveat = $state.Caveat }
    $Reading.Problems = @(Get-HiveReadingProblem -Reading $Reading -Console $console -ShownRead $shownRead)
}

function Invoke-HiveReadingSet {
    # Runs a set of readings side by side, then judges each. A reading whose
    # hive could not be copied has no path to read, and keeps its problem.
    param([hashtable]$Run, [hashtable[]]$Readings, [string]$BatchPath, [string]$ConsoleFolder)
    $toRun = @($Readings | Where-Object { $null -ne $_.HivePath })
    $waiting = New-Object System.Collections.Queue
    foreach ($reading in $toRun) {
        $reading.OutputPath = '{0}\native\RECmd\{1}.json' -f $Run.Folder, $reading.Name
        $waiting.Enqueue($reading)
    }
    Invoke-WaitingHiveReading -Run $Run -Waiting $waiting -BatchPath $BatchPath -ConsoleFolder $ConsoleFolder
    foreach ($reading in $toRun) { Complete-HiveReading -Run $Run -Reading $reading }
}

function Get-HiveValueKey {
    # What makes a value the same in both readings of its hive: its key
    # path, name, type, data and whether it was deleted, each text with its
    # length before it, so that no two values share one. The key's last
    # write time is not part of it: another value's change moves it. Pure.
    param([hashtable]$Values)
    $parts = foreach ($name in @('KeyPath', 'ValueName', 'ValueType', 'ValueData')) { '{0}:{1}' -f ([string]$Values[$name]).Length, $Values[$name] }
    return (@($parts) + [string]$Values['Deleted']) -join ' '
}

function Join-HiveReading {
    # A replayed hive's two readings made one: a value the same in both is
    # the replayed reading's record, AlsoAt its place in the other; one in a
    # single reading is kept with where it came from. Where a reading has a
    # problem (-NoProblem $false), a value missing from it shows nothing, and
    # where such a value came from is not determined. Pure.
    param([object[]]$Replayed, [object[]]$Alone, [bool]$NoProblem, [hashtable]$Sources)
    $onlyReplayed = $Sources['NotDetermined']
    $onlyAlone = $Sources['NotDetermined']
    if ($NoProblem) { $onlyReplayed = $Sources['Logs']; $onlyAlone = $Sources['BeforeLogs'] }
    $unmatched = New-Object 'System.Collections.Generic.Dictionary[string,object]' -ArgumentList ([System.StringComparer]::Ordinal)
    foreach ($record in $Alone) {
        $record.ValueSource = $onlyAlone
        $key = Get-HiveValueKey -Values $record.Values
        if (-not $unmatched.ContainsKey($key)) { $unmatched[$key] = New-Object System.Collections.Queue }
        $unmatched[$key].Enqueue($record)
    }
    foreach ($record in $Replayed) {
        $record.ValueSource = $onlyReplayed
        $key = Get-HiveValueKey -Values $record.Values
        if ($unmatched.ContainsKey($key) -and $unmatched[$key].Count -gt 0) {
            $same = $unmatched[$key].Dequeue()
            $same.ValueSource = $null
            $record.ValueSource = $Sources['HiveFile']
            $record.AlsoAt = @{ OutputFile = $same.OutputFile; Line = $same.Line }
        }
        $record
    }
    $Alone | Where-Object { $null -ne $_ -and $null -ne $_.ValueSource }
}

function Get-HiveRecord {
    # One hive's records from its reading, and its second one where it has
    # one, each with its ValueSource. Pure.
    param([hashtable]$Reading, [hashtable]$SecondReading, [hashtable]$Sources)
    if ($null -ne $SecondReading) {
        $noProblem = $Reading.Problems.Count -eq 0 -and $SecondReading.Problems.Count -eq 0
        return (Join-HiveReading -Replayed $Reading.Records -Alone $SecondReading.Records -NoProblem $noProblem -Sources $Sources)
    }
    $source = $Sources['NotDetermined']
    if ($Reading.Problems.Count -eq 0) {
        if ($Reading.Output.Reading -eq 'clean') { $source = $Sources['HiveFile'] }
        elseif ($Reading.Output.Reading -eq 'unreplayed') { $source = $Sources['WithoutLogs'] }
    }
    foreach ($record in $Reading.Records) { $record.ValueSource = $source; $record }
}

function Write-PluginLibraryRecord {
    # Records each plugin library RECmd loads, by name and SHA-256 (ADR
    # 0009): a batch run opens every one whatever its entries say (the
    # knowledge base at 1c513dcc, run, 2026.11.0).
    param([string]$ProgramPath)
    $folder = [System.IO.Path]::Combine([System.IO.Path]::GetDirectoryName($ProgramPath), 'Plugins')
    $files = @()
    if ([System.IO.Directory]::Exists($folder)) {
        $files = [System.IO.Directory]::GetFiles($folder, 'RegistryPlugin.*.dll', [System.IO.SearchOption]::AllDirectories)
        [Array]::Sort($files, [System.StringComparer]::OrdinalIgnoreCase)
    }
    $lines = @('{0} in {1}' -f (Format-Count $files.Count), $folder)
    foreach ($file in $files) { $lines += '{0}: SHA-256 {1}' -f $file.Substring($folder.Length + 1), (Get-FileSha256 -Path $file) }
    Write-RunLogField 'RECmd plugins' ($lines -join "`n")
}

function Write-HiveReadingRecord {
    # The run log's lines for one reading of a hive: how it was read, the
    # counts, and the first of its problems.
    param([hashtable]$Reading)
    $lines = @($Reading.File.InputPath)
    if ($Reading.Alone) { $lines[0] += ' (the hive file alone)' }
    if ($null -ne $Reading.Output) {
        $lines += '{0}: {1} lines, {2} kept, {3} not read' -f $Reading.Output.OutputFile, (Format-Count $Reading.Output.Lines),
            (Format-Count $Reading.Output.Kept), (Format-Count $Reading.Output.Problems.Count)
        $how = 'read: {0}' -f $Reading.Output.Reading
        if ($Reading.Output.Reading -eq 'clean') { $how = 'read: not dirty' }
        if ($null -ne $Reading.LogsApplied) { $how += '; logs RECmd says it applied: {0}' -f $Reading.LogsApplied }
        $lines += $how
    }
    if ($null -ne $Reading.Caveat) { $lines += 'caveat: {0}' -f $Reading.Caveat }
    $problems = @($Reading.Problems)
    if ($null -ne $Reading.Output) { $problems += @($Reading.Output.Problems | ForEach-Object { 'line {0}' -f $_ }) }
    $lines += @($problems | Select-Object -First $HiveProblemsShown | ForEach-Object { 'problem: {0}' -f $_ })
    if ($problems.Count -gt $HiveProblemsShown) { $lines += 'and {0} more' -f (Format-Count ($problems.Count - $HiveProblemsShown)) }
    Write-RunLogField 'Hive' ($lines -join "`n")
}

function Invoke-HiveReading {
    # The step 'reading the hives': each hive to read, whatever its name's
    # count, through RECmd into $Run.HiveRecords. A hive RECmd replayed is
    # then read again as the hive file alone, from a copy without its logs.
    # Whether a hive is dirty is RECmd's to say, never noctuary's.
    param([hashtable]$Run)
    if (-not $Run.Tools.ContainsKey('RECmd')) { return }
    $hives = @($Run.FilesToRead | Where-Object { $_.Role -eq 'hive' -and $null -ne $_.ReadPath })
    if ($hives.Count -eq 0) { return }
    if ($null -eq $Run.WorkingFolder) {
        $Run.WorkingFolder = New-WorkingFolder -TempFolder ([System.IO.Path]::GetTempPath()) -StartUtc $Run.StartUtc -InputPath $Run.Intake.InputPath
        Write-RunLogField 'Working folder' $Run.WorkingFolder
    }
    $consoleFolder = '{0}\RECmd-console' -f $Run.WorkingFolder
    $filterFolder = '{0}\filters' -f $Run.Folder
    foreach ($folder in @($consoleFolder, $filterFolder, ('{0}\native\RECmd' -f $Run.Folder))) { $null = [System.IO.Directory]::CreateDirectory($folder) }
    $batchPath = '{0}\RECmd-host-facts.reb' -f $filterFolder
    [System.IO.File]::WriteAllText($batchPath, (ConvertTo-HiveBatchText -Entries $HiveBatchEntries), (New-Object System.Text.UTF8Encoding -ArgumentList $false))
    Write-PluginLibraryRecord -ProgramPath $Run.Tools['RECmd'].Path

    $number = 0
    $firstReadings = @(foreach ($hive in $hives) {
        $number++
        New-HiveReading -File $hive -Name ('{0}-{1}' -f $number, $hive.ReadPath.Substring($hive.ReadPath.LastIndexOf('\') + 1)) -Alone $false
    })
    $Run.HiveReadings = $firstReadings
    Invoke-HiveReadingSet -Run $Run -Readings $firstReadings -BatchPath $batchPath -ConsoleFolder $consoleFolder

    $secondReadings = @{}
    foreach ($reading in $firstReadings) {
        if ($reading.Output.Reading -ne 'replayed') { continue }
        $second = New-HiveReading -File $reading.File -Name ($reading.Name + '-alone') -Alone $true
        $second.HivePath = $null
        $secondReadings[$reading.Name] = $second
        $Run.HiveReadings += $second
        try {
            $second.HivePath = Copy-HiveAlone -HivePath $reading.HivePath -Folder ('{0}\{1}' -f (ConvertTo-ExtendedLengthPath $Run.WorkingFolder), $second.Name)
        } catch {
            if (Test-DiskFull -Exception $_.Exception) {
                throw ("no space left in the working folder`n{0}`nfor {1}:`n{2}" -f $Run.WorkingFolder, $reading.File.InputPath, (Get-ErrorMessage $_.Exception))
            }
            $second.Problems = @('the hive file could not be copied: {0}' -f (Get-ErrorMessage $_.Exception))
        }
    }
    if ($secondReadings.Count -gt 0) {
        Invoke-HiveReadingSet -Run $Run -Readings @($secondReadings.Values) -BatchPath $batchPath -ConsoleFolder $consoleFolder
    }

    foreach ($reading in $firstReadings) {
        $Run.HiveRecords += @(Get-HiveRecord -Reading $reading -SecondReading $secondReadings[$reading.Name] -Sources $HiveValueSources)
    }
    foreach ($reading in $Run.HiveReadings) {
        Write-HiveReadingRecord -Reading $reading
        $reading.Records = @()
    }
    $counts = @($Run.HiveRecords | Group-Object { $_.ValueSource } | Sort-Object Name | ForEach-Object { '{0}: {1}' -f $_.Name, (Format-Count $_.Count) })
    Write-RunLogField 'Registry values' ((@('{0} records' -f (Format-Count $Run.HiveRecords.Count)) + $counts) -join "`n")
}
#endregion FUNCTIONS: Hives

#region FUNCTIONS: EventLogs
# Change 1-evtx-run: the event logs read with EvtxECmd: its plain JSON, with
# the records it recovers (ADR 0010), each line counted for its file. What
# is said of EvtxECmd here is the knowledge base's at 1c513dcc, with its
# grade: its options, filters and exit codes of 2026.10.2 or 2026.11.0,
# carried to 2026.12.0 (extrapolated); the form of its JSON (keys, types,
# times, line breaks) of 2026.11.0, for 2026.12.0 as $ToolOutputKeys says.

function Invoke-EventLogReading {
    # The step 'reading the event logs': runs EvtxECmd over the event logs
    # that have a ReadPath and reads what it wrote. A process or an output
    # that fails is recorded (New-EventLogOutput) and the others still run.
    param([hashtable]$Run)
    $Run.EventRecords = New-Object 'System.Collections.Generic.List[object]'
    $files = @($Run.FilesToRead | Where-Object { $_.Role -eq 'event log' -and $null -ne $_.ReadPath })
    if ($files.Count -eq 0) {
        Write-RunLogField 'Event logs' 'none to read'
        return
    }
    if (-not $Run.Tools.ContainsKey('EvtxECmd')) {
        Write-RunLogField 'Event logs' ('files: {0}, not read: the run goes on without EvtxECmd' -f (Format-Count $files.Count))
        return
    }
    $eventsById = Get-EventToReadById -Events $EventsToRead
    $form = Get-ToolOutputForm -Tool 'EvtxECmd' -Keys $ToolOutputKeys
    $programPath = $Run.Tools['EvtxECmd'].Path
    $mapsFolder = [System.IO.Path]::Combine([System.IO.Path]::GetDirectoryName($programPath), 'Maps')
    $outputFolder = [System.IO.Path]::Combine($Run.Folder, 'native\EvtxECmd')
    $null = [System.IO.Directory]::CreateDirectory((ConvertTo-ExtendedLengthPath $outputFolder))
    if ($null -eq $Run.WorkingFolder) {
        $Run.WorkingFolder = New-WorkingFolder -TempFolder ([System.IO.Path]::GetTempPath()) -StartUtc $Run.StartUtc -InputPath $Run.Intake.InputPath
        Write-RunLogField 'Working folder' $Run.WorkingFolder
    }
    $batches = @(Split-EventLogByFolder -Files $files)
    Write-RunLogField 'Event logs' ("files: {0}, EvtxECmd processes: {1}`nevents read: {2}, filtered by {3}" -f
        (Format-Count $files.Count), (Format-Count $batches.Count), (Format-EventIdList -EventsById $eventsById), $EventFilterBy)
    Write-RunLogField 'EvtxECmd maps' (Get-MapFolderDescription -MapsFolder $mapsFolder)

    # The console's files: a name of this run's own, so that none is there yet.
    $consoleName = 'EvtxECmd-{0}' -f [Guid]::NewGuid().ToString('N').Substring(0, 8)
    $number = 0
    foreach ($batch in $batches) {
        $number++
        $outputName = 'event-logs-{0}.json' -f $number
        $outputPath = [System.IO.Path]::Combine($outputFolder, $outputName)
        $output = New-EventLogOutput -Files $batch.Files -OutputFile (Get-PathInRunFolder -RunFolder $Run.Folder -Path $outputPath)
        $Run.EventLogOutputs += $output
        $Run.ToolOutputs += $output.FileOutputs
        $arguments = Get-EvtxECmdArgument -Batch $batch -OutputFolder $outputFolder -OutputName $outputName -MapsFolder $mapsFolder `
            -FilterBy $EventFilterBy -EventsById $eventsById -DateWindow $Run.DateWindow -ClrHeader $Run.Tools['EvtxECmd']['Build']['ClrHeader']
        $consolePath = [System.IO.Path]::Combine($Run.WorkingFolder, ('{0}-{1}' -f $consoleName, $number))
        $toolRun = Invoke-ToolProcess -Run $Run -ToolName 'EvtxECmd' -ProgramPath $programPath -Arguments $arguments `
            -WorkingFolder $Run.WorkingFolder -StandardOutputPath ($consolePath + '-output.txt') -StandardErrorPath ($consolePath + '-error.txt')
        $output.ToolRun = $toolRun
        foreach ($fileOutput in $output.FileOutputs) { $fileOutput.ToolRun = $toolRun }
        $runProblem = Get-EvtxECmdRunProblem -ToolRun $toolRun
        if ($null -ne $runProblem) { $output.Problems.Add($runProblem) }
        # Read whatever the process's end was (ADR 0009): what it wrote counts.
        try {
            Read-EventLogOutput -Run $Run -Path $outputPath -Output $output -Form $form -EventsById $eventsById
        } catch {
            $output.Problems.Add(('not read past line {0}: {1}' -f (Format-Count $output.Lines), (Get-ErrorMessage $_.Exception)))
        }
        Write-RunLogField 'Tool output' ((Format-EventLogOutput -Output $output -ProblemsShown $EventLogProblemsShown) -join "`n")
    }
}

function New-EventLogOutput {
    # A record of $Run.EventLogOutputs: one EvtxECmd process's output file.
    # A file's lines are all in its own record (New-ToolOutput); what can be
    # put to no one file is here, and is never a pass for the files read.
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '',
        Justification = 'Makes hashtables in memory; changes nothing outside them.')]
    param([object[]]$Files, [string]$OutputFile)
    $fileOutputs = @(foreach ($file in $Files) {
        $fileOutput = New-ToolOutput -File $file -Reading 'event log' -OutputFile $OutputFile -ToolRun $null
        $fileOutput.Problems = New-Object 'System.Collections.Generic.List[string]'
        # For Processing: its lines that are neither recovered nor of a hidden
        # record, and the RecordNumber of each.
        $fileOutput['LiveLines'] = [long]0
        $fileOutput['LiveNumbers'] = New-Object 'System.Collections.Generic.HashSet[long]'
        $fileOutput
    })
    return @{
        OutputFile   = $OutputFile  # the output file, from the run folder
        ToolRun      = $null        # the process: its record in $Run.ToolRuns
        FileOutputs  = $fileOutputs # the records in $Run.ToolOutputs of the files it was given
        Lines        = [long]0      # the lines read; the last one's number
        Unplaced     = New-Object 'System.Collections.Generic.List[string]' # lines put to no file given, '<line>: <why>'
        TimesNotRead = [long]0      # records kept whose TimeCreated is not in the form tested: they have no TimeUtc
        NotParsed    = [long]0      # the lines left out as of a form already parsed, not parsed themselves
        Problems     = New-Object 'System.Collections.Generic.List[string]' # of the process and the file as a whole
    }
}

function Get-EventToReadById {
    # -Events ($EventsToRead) by event ID, a [long], to WindowOnTimeCreated;
    # an ID listed twice is refused. Pure.
    param([object[]]$Events)
    $eventsById = @{}
    foreach ($row in $Events) {
        if ($eventsById.ContainsKey([long]$row['EventId'])) { throw ('$EventsToRead lists event {0} twice' -f $row['EventId']) }
        $eventsById[[long]$row['EventId']] = $row['WindowOnTimeCreated']
    }
    if ($eventsById.Count -eq 0) { throw '$EventsToRead lists no event' }
    return $eventsById
}

function Format-EventIdList {
    # The event IDs in ascending order, joined by commas: EvtxECmd's --inc
    # takes them so (run). Pure.
    param([hashtable]$EventsById)
    return (@($EventsById.Keys | Sort-Object) -join ',')
}

function Split-EventLogByFolder {
    # The files as one process each reads them: @{ Folder; Files }, Folder
    # $null for a file read alone. A folder is read whole (-d) where every
    # .evtx file below it is one of the files, at its ReadPath, a folder of
    # one file too; -d and -f both read a \\?\ path (run; -f inferred from
    # runs, 2026.11.0). What -d takes (inferred): every file below the folder
    # named *.evtx, letter case aside, bar junctions and links and what is
    # below them, which Get-FolderListing leaves out of Files too.
    param([object[]]$Files)
    $remaining = New-Object 'System.Collections.Generic.Dictionary[string,object]' -ArgumentList ([System.StringComparer]::Ordinal)
    $folders = New-Object 'System.Collections.Generic.HashSet[string]' -ArgumentList ([System.StringComparer]::Ordinal)
    foreach ($file in $Files) {
        $remaining.Add($file.ReadPath, $file)
        $folder = $file.ReadPath.Substring(0, $file.ReadPath.LastIndexOf('\'))
        if ($folder.EndsWith(':')) { $folder += '\' }
        $null = $folders.Add($folder)
    }
    # The shortest first: a folder comes before the folders inside it.
    foreach ($folder in @($folders | Sort-Object -Property { $_.Length })) {
        $prefix = $folder.TrimEnd('\') + '\'
        # None left: a folder read whole already holds it.
        if (@($remaining.Keys | Where-Object { $_.StartsWith($prefix, [StringComparison]::Ordinal) }).Count -eq 0) { continue }
        $listing = Get-FolderListing -Folder $folder
        if ($listing.Unlisted.Count -gt 0) { continue }
        $found = @($listing.Files | Where-Object { $_.Path.EndsWith('.evtx', [StringComparison]::OrdinalIgnoreCase) } | ForEach-Object { $prefix + $_.Path })
        if ($found.Count -eq 0 -or @($found | Where-Object { -not $remaining.ContainsKey($_) }).Count -gt 0) { continue }
        @{ Folder = $folder; Files = @(foreach ($path in $found) { $remaining[$path] }) }
        foreach ($path in $found) { $null = $remaining.Remove($path) }
    }
    foreach ($file in $Files) {
        if ($remaining.ContainsKey($file.ReadPath)) { @{ Folder = $null; Files = @($file) } }
    }
}

function Get-EvtxECmdArgument {
    # The arguments of one EvtxECmd process. Pure.
    # - --dedupe false: by default a file whose content a file before it had
    #   is skipped under -d, with no line that says so (inferred; run for
    #   two identical logs).
    # - --rr: the records it recovers too (ADR 0010); --co false: no console
    #   log file (ADR 0009).
    # - --maps: the folder whose digest run.log holds, not a default.
    # - --inc, and --ed for the date window's end, only where EvtxECmd
    #   filters. It has one window for every event, so --ed is given only
    #   where the window may leave out each of them. The text is the form
    #   run, read as UTC, the bound itself kept (run). It is read in the
    #   account's culture unless the invariant mode is on: under th-TH every
    #   record was then dropped, exit code 0 (run). That mode is .NET's, so
    #   --ed is given only to the .NET 10 build, told by its program file
    #   having no CLR header (-ClrHeader, Get-ToolProgramBuild's): a library
    #   file beside it can be left by another build's zip.
    # - Never --sd: it also drops, unseen, each record whose TimeCreated
    #   could not be read (run), which the date window keeps (ADR 0004: a
    #   tool's filter only where it keeps all that the window keeps). --ed
    #   never drops one (inferred).
    param(
        [hashtable]$Batch, [string]$OutputFolder, [string]$OutputName, [string]$MapsFolder,
        [string]$FilterBy, [hashtable]$EventsById, [hashtable]$DateWindow, [string]$ClrHeader
    )
    if ($FilterBy -cnotin @('EvtxECmd', 'noctuary')) { throw ('$EventFilterBy is neither EvtxECmd nor noctuary: ''{0}''' -f $FilterBy) }
    if ($null -ne $Batch.Folder) { @('-d', $Batch.Folder, '--dedupe', 'false') } else { @('-f', $Batch.Files[0].ReadPath) }
    @('--json', $OutputFolder, '--jsonf', $OutputName, '--rr', '--co', 'false', '--maps', $MapsFolder)
    if ($FilterBy -ceq 'noctuary') { return }
    @('--inc', (Format-EventIdList -EventsById $EventsById))
    if ($ClrHeader -ceq 'none' -and $null -ne $DateWindow -and $null -ne $DateWindow.End -and $EventsById.Values -notcontains $false) {
        @('--ed', $DateWindow.End.ToString('yyyy-MM-dd HH:mm:ss.fffffff', [Globalization.CultureInfo]::InvariantCulture))
    }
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

function Read-EventLogOutput {
    # Reads one output file line by line into $Run.EventRecords, and counts
    # each line in -Output: for the file its SourceFile names, as kept, left
    # out or a problem; in Unplaced where it can be put to none of them.
    # SourceFile is the path EvtxECmd was given or found, \\?\ kept (under
    # -d run, under -f inferred from runs, 2026.11.0), so it is compared with
    # ReadPath exactly. Each line holds one JSON object, with no line break
    # inside it (inferred, 2026.11.0; 2026.12.0 as $ToolOutputKeys says); a
    # run that keeps no record writes the byte order mark alone (run).
    # Parsing every line took 100 s of a 122 s run on one collection's 55,851
    # lines, so a line of an event not read is left out unparsed where its
    # text has the shape of one parsed whole and found of the form tested
    # (ADR 0007). The shape is the line with each value replaced by a mark
    # and its type, so it holds every key, and whatever is no value of a type
    # tested: a new key, a value of another type or a cut makes another
    # shape, and that line is parsed. A shape is taken only with a mark for
    # every value parsed, so none in it is nested or given twice.
    param([hashtable]$Run, [string]$Path, [hashtable]$Output, [System.Collections.Generic.Dictionary[string, object]]$Form, [hashtable]$EventsById)
    $extendedPath = ConvertTo-ExtendedLengthPath $Path
    if (-not [System.IO.File]::Exists($extendedPath)) { $Output.Problems.Add('the output file is missing'); return }
    if ((New-Object System.IO.FileInfo -ArgumentList $extendedPath).Length -eq 0) {
        $Output.Problems.Add('the output file is empty, without the byte order mark a finished run writes')
        return
    }
    $outputByPath = New-Object 'System.Collections.Generic.Dictionary[string,object]' -ArgumentList ([System.StringComparer]::Ordinal)
    foreach ($fileOutput in $Output.FileOutputs) { $outputByPath.Add($fileOutput.File.ReadPath, $fileOutput) }
    $eventPattern = New-Object regex -ArgumentList '"EventId":([0-9]{1,9})[,}]', 'Compiled'
    $sourcePattern = New-Object regex -ArgumentList '"SourceFile":"(?:[^"\\]|\\.)*"', 'Compiled'
    $valuePattern = New-Object regex -ArgumentList (':(?:(")(?>(?:[^"\\\x00-\x1f]+|\\(?:["\\/bfnrt]|u[0-9a-fA-F]{4}))*)"|' +
        '-?(?:0|[1-9][0-9]{0,17})|(true|false))(?=[,}])'), 'Compiled'
    $mark = [char]1   # in no line of JSON as it stands: a control character is escaped there
    # Each shape, and whether its lines are live: the Recovered key and
    # HiddenRecord's true are part of it.
    $shapes = New-Object 'System.Collections.Generic.Dictionary[string,bool]' -ArgumentList ([System.StringComparer]::Ordinal)
    $numberPattern = New-Object regex -ArgumentList '"RecordNumber":([0-9]{1,18})[,}]', 'Compiled'
    $isLive = $false
    # By SourceFile, as the text has it: the file a line parsed was put to.
    $outputBySource = New-Object 'System.Collections.Generic.Dictionary[string,object]' -ArgumentList ([System.StringComparer]::Ordinal)
    $reader = New-Object System.IO.StreamReader -ArgumentList $extendedPath, ([System.Text.Encoding]::UTF8)
    try {
        while ($null -ne ($line = $reader.ReadLine())) {
            $Output.Lines++
            $shape = $null
            $eventMatch = $eventPattern.Match($line)
            if ($eventMatch.Success -and -not $EventsById.ContainsKey([long]$eventMatch.Groups[1].Value) -and $line.IndexOf($mark) -lt 0) {
                $shape = $valuePattern.Replace($line, (':{0}$1$2' -f $mark))
                $source = $sourcePattern.Match($line).Value
                $fileOutput = $null
                if ($shapes.TryGetValue($shape, [ref]$isLive) -and $outputBySource.TryGetValue($source, [ref]$fileOutput)) {
                    $fileOutput.Lines++
                    $fileOutput.LeftOutByEvent++
                    if ($isLive) {
                        $fileOutput.LiveLines++
                        $null = $fileOutput.LiveNumbers.Add([long]$numberPattern.Match($line).Groups[1].Value)
                    }
                    $Output.NotParsed++
                    continue
                }
            }
            $read = ConvertFrom-ToolOutputLine -Line $line -Form $Form
            if ($null -ne $read.Values) { $sourceFile = $read.Values['SourceFile'] } else { $sourceFile = Get-LineSourceFile -Line $line }
            if ($null -eq $sourceFile -and $Output.FileOutputs.Count -eq 1) { $sourceFile = $Output.FileOutputs[0].File.ReadPath }
            if ($null -eq $sourceFile -or -not $outputByPath.ContainsKey($sourceFile)) {
                if ($null -ne $read.Problem) { $why = $read.Problem } else { $why = 'its SourceFile is no file EvtxECmd was given' }
                $Output.Unplaced.Add(('{0}: {1}' -f $Output.Lines, $why))
                continue
            }
            $fileOutput = $outputByPath[$sourceFile]
            $fileOutput.Lines++
            if ($null -eq $read.Values) {
                $fileOutput.Problems.Add(('{0}: {1}' -f $Output.Lines, $read.Problem))
                continue
            }
            $isLive = -not $read.Values.ContainsKey('Recovered') -and -not $read.Values['HiddenRecord']
            if ($isLive) {
                $fileOutput.LiveLines++
                $null = $fileOutput.LiveNumbers.Add([long]$read.Values['RecordNumber'])
            }
            $eventId = [long]$read.Values['EventId']
            if (-not $EventsById.ContainsKey($eventId)) {
                $fileOutput.LeftOutByEvent++
                if ($null -ne $shape -and ($shape.Split($mark).Count - 1) -eq $read.Values.Count) {
                    $shapes[$shape] = $isLive
                    $outputBySource[$source] = $fileOutput
                }
                continue
            }
            $record = New-ToolRecord -Tool 'EvtxECmd' -File $fileOutput.File -OutputFile $Output.OutputFile -Line $Output.Lines `
                -Values $read.Values -TimeKey 'TimeCreated'
            if ($null -ne $Run.DateWindow) {
                if ($null -eq $record.TimeUtc) {
                    $record.WindowPlacement = 'NoTime'
                } else {
                    $record.WindowPlacement = Get-DateWindowPlacement -Time $record.TimeUtc -TimeKnownUtc $true -DateWindow $Run.DateWindow
                }
                if ($record.WindowPlacement -eq 'Outside' -and $EventsById[$eventId]) { $fileOutput.LeftOutByWindow++; continue }
            }
            if ($null -ne $record.TimeText -and $null -eq $record.TimeUtc) { $Output.TimesNotRead++ }
            $fileOutput.Kept++
            $Run.EventRecords.Add($record)
        }
    } finally {
        $reader.Dispose()
    }
}

function Get-LineSourceFile {
    # The SourceFile of a line that is not of the form tested, so that its
    # problem is put to its file; $null where the line gives none. Pure.
    param([string]$Line)
    try { $parsed = ConvertFrom-Json -InputObject $Line -ErrorAction Stop } catch { return $null }
    if ($parsed -isnot [System.Management.Automation.PSCustomObject]) { return $null }
    $property = $parsed.PSObject.Properties['SourceFile']
    if ($null -eq $property -or $property.Value -isnot [string]) { return $null }
    return $property.Value
}

function Get-MapFolderDescription {
    # What run.log records of the maps EvtxECmd reads (ADR 0009): their
    # number and one SHA-256 over them all. It reads the *.map files at the
    # top of the folder (inferred); a missing folder only warns, and a map
    # that is not valid ends its run with exit code 1 (inferred; run for one
    # such map). noctuary reads no key a map fills, so maps that cannot be
    # read here stop nothing.
    param([string]$MapsFolder)
    try {
        if (-not [System.IO.Directory]::Exists($MapsFolder)) { return ('{0}: no such folder; no map read' -f $MapsFolder) }
        # EndsWith, since Windows also matches *.map to longer extensions.
        [string[]]$names = @([System.IO.Directory]::GetFiles($MapsFolder) | Where-Object { $_.EndsWith('.map', [StringComparison]::OrdinalIgnoreCase) } |
            ForEach-Object { [System.IO.Path]::GetFileName($_) })
        [Array]::Sort($names, [System.StringComparer]::Ordinal)
        $lines = foreach ($name in $names) { "{0}  {1}`n" -f (Get-FileSha256 -Path ([System.IO.Path]::Combine($MapsFolder, $name))), $name }
        $sha256 = [System.Security.Cryptography.SHA256]::Create()
        try { $hash = $sha256.ComputeHash([System.Text.Encoding]::UTF8.GetBytes((@($lines) -join ''))) } finally { $sha256.Dispose() }
        $digest = [BitConverter]::ToString($hash).Replace('-', '').ToLowerInvariant()
        return ("{0}: {1} map files`nSHA-256 over '<SHA-256>  <name>', a line each, by name:`n{2}" -f
            $MapsFolder, (Format-Count $names.Count), $digest)
    } catch {
        return ('{0}: not recorded: {1}' -f $MapsFolder, (Get-ErrorMessage $_.Exception))
    }
}

function Get-EventLogOutputProblem {
    # Every problem of one output, a line each: of the process and the file,
    # then the lines put to no file, then each file's own. Pure.
    param([hashtable]$Output)
    foreach ($problem in $Output.Problems) { $problem }
    foreach ($unplaced in $Output.Unplaced) { 'line {0}; put to no file' -f $unplaced }
    foreach ($fileOutput in $Output.FileOutputs) {
        foreach ($problem in $fileOutput.Problems) { 'line {0}; from {1}' -f $problem, $fileOutput.File.InputPath }
    }
}

function Format-EventLogOutput {
    # The run log's lines on one output: its counts, then its problems, the
    # first -ProblemsShown of them. Names files and keys, never a value of a
    # record. Pure.
    param([hashtable]$Output, [int]$ProblemsShown)
    $totals = @{ Kept = [long]0; LeftOutByEvent = [long]0; LeftOutByWindow = [long]0; Problems = [long]0 }
    foreach ($fileOutput in $Output.FileOutputs) {
        foreach ($count in @('Kept', 'LeftOutByEvent', 'LeftOutByWindow')) { $totals[$count] += $fileOutput[$count] }
        $totals.Problems += $fileOutput.Problems.Count
    }
    '{0}, of {1} event logs' -f $Output.OutputFile, (Format-Count $Output.FileOutputs.Count)
    'lines: {0}' -f (Format-Count $Output.Lines)
    'kept: {0}' -f (Format-Count $totals.Kept)
    'left out by noctuary, not an event it reads: {0}' -f (Format-Count $totals.LeftOutByEvent)
    if ($Output.NotParsed -gt 0) { 'of these, not parsed, of the form of a line parsed: {0}' -f (Format-Count $Output.NotParsed) }
    'left out by noctuary, outside the date window: {0}' -f (Format-Count $totals.LeftOutByWindow)
    'not of the form tested, or of no file given: {0}' -f (Format-Count ($totals.Problems + $Output.Unplaced.Count))
    if ($Output.TimesNotRead -gt 0) { 'kept, their time not in the form tested: {0}' -f (Format-Count $Output.TimesNotRead) }
    $problemCount = $totals.Problems + $Output.Unplaced.Count + $Output.Problems.Count
    Get-EventLogOutputProblem -Output $Output | Select-Object -First $ProblemsShown | ForEach-Object { 'problem: {0}' -f $_ }
    if ($problemCount -gt $ProblemsShown) { 'and {0} more' -f (Format-Count ($problemCount - $ProblemsShown)) }
}
#endregion FUNCTIONS: EventLogs

#region FUNCTIONS: Processing
# Change 1-processing: each file a tool is run for judged by the records the
# tool wrote out (ADR 0009). An event log's records are counted here, from
# its chunks; a hive's are not, so a hive passes on RECmd's word alone. What
# is said of the event log format is the knowledge base's at 1c513dcc,
# research unless marked: some 850 logs up to Windows 11 26H1 and Windows
# Server 2025.

function New-FileOutcome {
    # A record of $Run.FileOutcomes: one input file, whatever the number of
    # its readings.
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '',
        Justification = 'Makes a hashtable in memory; changes nothing outside it.')]
    param([hashtable]$File)
    return @{
        File        = $File   # its record in $Run.FilesToRead
        Status      = $null   # PASS, WARN or FAIL (Get-ProcessingStatus)
        RecordsHeld = $null   # an event log's records, by the walk of its chunks; $null where not counted
        CutRecordNumber = $null # of a cut event log: the RecordNumber of the record it is cut in, where EvtxECmd wrote that out
        Problems    = New-Object 'System.Collections.Generic.List[string]' # any is a FAIL
        PartsRead   = New-Object 'System.Collections.Generic.List[string]' # why it is read in part, or not at all, where that is a WARN
        Notes       = New-Object 'System.Collections.Generic.List[string]' # shown, never graded
    }
}

function Get-ProcessingStatus {
    # Pure.
    param([int]$Problems, [int]$PartsRead)
    if ($Problems -gt 0) { return 'FAIL' }
    if ($PartsRead -gt 0) { return 'WARN' }
    return 'PASS'
}

function Get-UsedLength {
    # The bytes of a block up to its last one that is not zero. Pure.
    param([byte[]]$Block)
    return [System.Text.Encoding]::GetEncoding(28591).GetString($Block).TrimEnd([char]0).Length
}

function Measure-ChunkRecord {
    # Walks one chunk's records: @{ Count; First; End; DataEnds }, First the
    # first one's identifier, End where the walk stopped, DataEnds whether
    # the chunk's data runs out there, inside a record. A record starts with
    # 2A 2A 00 00, its size (4 bytes) and its identifier (8), and ends with
    # its size again; the next one starts there, up to the free-space offset
    # (inferred). No size or offset read leads outside the block. Pure.
    param([byte[]]$Block)
    $end = [Math]::Min([long]$Block.Length, [long][BitConverter]::ToUInt32($Block, 48))
    $position = 512
    $count = 0
    $first = $null
    $next = $null
    $size = [long]8   # what a record cut inside its signature or size can hold
    while ($position + 28 -le $end) {
        $size = [long]8
        if ([BitConverter]::ToUInt32($Block, $position) -ne 0x2A2A) { break }
        $size = [Math]::Max([long]8, [long][BitConverter]::ToUInt32($Block, $position + 4))
        if ($size -lt 28 -or $position + $size -gt $end) { break }
        if ([BitConverter]::ToUInt32($Block, $position + $size - 4) -ne $size) { break }
        $identifier = [BitConverter]::ToInt64($Block, $position + 8)
        if ($null -eq $first) { $first = $identifier; $next = $identifier }
        if ($identifier -ne $next) { $size = [long]0; break }   # a whole record, out of turn: no end of the data
        $next++
        $count++
        $position += [int]$size
        $size = [long]8
    }
    $dataEnds = $position -lt $end -and $size -gt 0 -and (Get-UsedLength -Block $Block) -le $position + $size
    return @{ Count = $count; First = $first; End = $position; DataEnds = $dataEnds }
}

function Measure-EventLogRecord {
    # The records an event log holds, by its chunks: @{ Records; Runs;
    # CutInRecord; Problems; CutSigns }. Runs: the identifiers walked, @{
    # Block; First; Last; Count } a chunk, in order. CutInRecord: whether
    # the last chunk of a cut file ends inside a record. Problems: why the
    # count cannot be relied on. CutSigns: what a cut leaves (inferred, lab,
    # Windows 11 25H2). A file is taken as cut where staging marked it
    # (-Cut) or it shows a sign (ADR 0002). The count is never taken from
    # the file's header. One function, so that a compiled helper could
    # replace it.
    param([System.IO.Stream]$Stream, [bool]$Cut)
    $blockLength = 65536
    $problems = New-Object 'System.Collections.Generic.List[string]'
    $runs = New-Object 'System.Collections.Generic.List[object]'
    $count = @{ Records = [long]0; Runs = @(); CutInRecord = $false; Problems = $problems; CutSigns = @() }

    $header = New-Object byte[] 4096
    $null = Read-LogBlock -Stream $Stream -Offset 0 -Block $header
    if ([System.Text.Encoding]::ASCII.GetString($header, 0, 7) -cne 'ElfFile') {
        $problems.Add('it is no event log: it does not start as one')
        return $count
    }
    # The signs first, since how the last block is judged rests on them.
    $signedChunks = 0
    $signature = New-Object byte[] 8
    for ($offset = [long]4096; $offset -lt $Stream.Length; $offset += $blockLength) {
        Read-LogBlock -Stream $Stream -Offset $offset -Block $signature
        if (Test-ChunkSignature -Block $signature) { $signedChunks++ }
    }
    $count.CutSigns = @(Get-CutSign -CountedByHeader ([BitConverter]::ToUInt16($header, 42)) -SignedChunks $signedChunks -Length $Stream.Length)
    $takenAsCut = $Cut -or $count.CutSigns.Count -gt 0

    $cutInRecord = $false
    $cutBlockProblem = $null   # what is wrong with the block a cut file ends in; a problem after all where another one follows
    $block = New-Object byte[] $blockLength
    for ($number = 0; 4096 + [long]$number * $blockLength -lt $Stream.Length; $number++) {
        Read-LogBlock -Stream $Stream -Offset (4096 + [long]$number * $blockLength) -Block $block
        $signed = Test-ChunkSignature -Block $block
        if (-not $signed) {
            $usedLength = Get-UsedLength -Block $block
            if ($usedLength -eq 0) { continue }
        }
        if ($null -ne $cutBlockProblem) { $problems.Add($cutBlockProblem); $cutBlockProblem = $null }
        if (-not $signed) {
            $problem = 'the block at offset {0} is not empty and has no chunk signature' -f (Format-Count (4096 + [long]$number * $blockLength))
            if ($takenAsCut -and $usedLength -lt 8) { $cutBlockProblem = $problem } else { $problems.Add($problem) }
            continue
        }
        # Its first and last record, as numbers and as identifiers; an empty
        # chunk has all bits set in both identifiers.
        $firstIdentifier = [BitConverter]::ToInt64($block, 24)
        $lastIdentifier = [BitConverter]::ToInt64($block, 32)
        $byNumber = [BitConverter]::ToInt64($block, 16) - [BitConverter]::ToInt64($block, 8) + 1
        $byIdentifier = $lastIdentifier - $firstIdentifier + 1
        if ($firstIdentifier -eq -1 -and $lastIdentifier -eq -1 -and [BitConverter]::ToUInt32($block, 48) -eq 512) { $byNumber = 0; $byIdentifier = 0 }
        $walk = Measure-ChunkRecord -Block $block
        if ($walk.Count -gt 0) {
            $count.Records += $walk.Count
            $runs.Add(@{ Block = $number; First = $walk.First; Last = $walk.First + $walk.Count - 1; Count = $walk.Count })
        }
        $sameStart = $walk.Count -eq 0 -or $walk.First -eq $firstIdentifier
        # A walk ends at the free-space offset, bar in a chunk damaged or cut
        # (47,803 chunks read): short of it, records can lie past its end that
        # the header's ranges do not give, and EvtxECmd stops at those.
        $recordsEnd = [BitConverter]::ToUInt32($block, 48)
        $sameCount = $byNumber -eq $byIdentifier -and $walk.Count -eq $byIdentifier
        if ($sameCount -and $sameStart -and $walk.End -eq $recordsEnd) { continue }
        $chunkOffset = Format-Count (4096 + [long]$number * $blockLength)
        if ($sameCount -and $sameStart) {
            $problem = 'the chunk at offset {0} gives {1} as the end of its records, a walk of them ends at {2}' -f
                $chunkOffset, (Format-Count $recordsEnd), (Format-Count $walk.End)
        } else {
            $problem = 'the chunk at offset {0} holds {1} records by its record numbers, {2} by its identifiers and {3} by a walk of them' -f
                $chunkOffset, $byNumber, $byIdentifier, $walk.Count
        }
        if (-not $sameStart) { $problem += ', which starts at another identifier than its header gives' }
        $endsInHeader = $takenAsCut -and $walk.Count -eq 0 -and (Get-UsedLength -Block $block) -le 512
        $endsInRecord = $takenAsCut -and $walk.DataEnds -and $sameStart -and $byNumber -eq $byIdentifier -and $walk.Count -lt $byIdentifier
        if ($endsInHeader -or $endsInRecord) { $cutBlockProblem = $problem } else { $problems.Add($problem) }
        $cutInRecord = $endsInRecord
    }
    $count.CutInRecord = $cutInRecord -and $null -ne $cutBlockProblem
    # Not excused by a sign: nothing of it was read, and a log wiped behind
    # its header shows the same one.
    if ($signedChunks -eq 0 -and -not $Cut) { $problems.Add('it holds no chunk of records') }

    # In order of identifier, not of place: a log that wrapped steps back
    # once in the file, and can start past 1 (inferred). A cut of one leaves
    # a gap between the last chunk held and the chunk in the first block
    # (inferred, lab, Windows 11 25H2, cuts between chunks); no other gap is
    # known to be normal, a resized log's included (not held).
    $lastBlock = -1
    if ($runs.Count -gt 0) { $lastBlock = $runs[$runs.Count - 1].Block }
    $count.Runs = @($runs | Sort-Object -Property { $_.First })
    for ($i = 1; $i -lt $count.Runs.Count; $i++) {
        $before = $count.Runs[$i - 1]
        $after = $count.Runs[$i]
        if ($after.First -eq $before.Last + 1) { continue }
        if ($takenAsCut -and $before.Block -eq $lastBlock -and $after.Block -eq 0 -and $after.First -gt $before.Last) { continue }
        $problems.Add(('its records'' identifiers do not run on: {0} comes after {1}' -f $after.First, $before.Last))
    }
    return $count
}

function Test-ChunkSignature {
    # Whether a block starts as a chunk. Pure.
    param([byte[]]$Block)
    return [System.Text.Encoding]::ASCII.GetString($Block, 0, 8) -ceq "ElfChnk`0"
}

function Get-CutSign {
    # What of an event log shows that it may be cut, a line each (ADR 0002).
    # The lengths a whole log was seen with are an observation, not a rule of
    # the format (inferred, lab, Windows 11 25H2). Pure.
    param([int]$CountedByHeader, [int]$SignedChunks, [long]$Length)
    if ($CountedByHeader -gt $SignedChunks) {
        'its header counts {0} chunks, {1} are held with their signature' -f $CountedByHeader, $SignedChunks
    }
    $lengthOver = ($Length - 4096) % (16 * 65536)
    if ($lengthOver -ne 0 -and $lengthOver -ne 65536) { 'its length, {0} bytes, is not one seen of a whole log' -f (Format-Count $Length) }
}

function Read-LogBlock {
    # Fills a block from a stream at -Offset, zeros after the stream's end.
    param([System.IO.Stream]$Stream, [long]$Offset, [byte[]]$Block)
    [Array]::Clear($Block, 0, $Block.Length)
    $Stream.Position = $Offset
    $filled = 0
    while ($filled -lt $Block.Length -and ($bytesRead = $Stream.Read($Block, $filled, $Block.Length - $filled)) -gt 0) { $filled += $bytesRead }
}

function Find-ConsolePath {
    # The path a console line names, of those with characters outside ASCII
    # (-Patterns: a pattern by path); $null where none fits, or more than one.
    # A tool writes in the code page of its console, and gives a character
    # that one lacks as '?' or another (the knowledge base at 1c513dcc,
    # inferred from runs of EvtxECmd 2026.11.0 on Windows 11 25H2, no other
    # code page tried), so what stands for them is not compared, only that
    # it ends no folder. Pure.
    param([string]$Line, [hashtable]$Patterns, [string]$Before = '', [string]$After = '')
    $found = @(foreach ($path in $Patterns.Keys) { if ($Line -cmatch ($Before + $Patterns[$path] + $After)) { $path } })
    if ($found.Count -eq 1) { return $found[0] }
    return $null
}

function ConvertFrom-EventLogConsole {
    # What one EvtxECmd process's console shows: @{ Logs; Problems }. Logs:
    # by each path given (-Paths), its number of 'counts' lines, its records
    # included, its errors, the events dropped at it, and its lines not
    # known, by their number and the first. Problems: the lines not known
    # that name no log, and a count of files that is not the number given.
    # A line belongs to the log it names (by its path as given, else by
    # Find-ConsolePath), else to the one in hand. Pure.
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseLiteralInitializerForHashtable', '',
        Justification = 'Paths are told apart by letter case: an ordinal comparer, which @{} has not.')]
    param([string[]]$Lines, [string[]]$Paths, [object[]]$Patterns)
    $unsurePaths = New-Object hashtable -ArgumentList ([System.StringComparer]::Ordinal)
    foreach ($path in $Paths) {
        if ($path -cmatch '[^\x00-\x7f]') { $unsurePaths[$path] = [regex]::Replace([regex]::Escape($path), '[^\x00-\x7f]+', '[^\\/:*"<>|\x00-\x1f]+') }
    }
    $console = @{
        Logs     = New-Object 'System.Collections.Generic.Dictionary[string,object]' -ArgumentList ([System.StringComparer]::Ordinal)
        Problems = New-Object 'System.Collections.Generic.List[string]'
    }
    foreach ($path in $Paths) { $console.Logs.Add($path, @{ Counts = 0; Included = [long]0; Errors = [long]0; Dropped = [long]0; NotKnown = 0; FirstNotKnown = $null }) }
    $log = $null
    $droppedBefore = [long]0
    $filesLines = 0
    foreach ($line in $Lines) {
        if ($line -eq '') { continue }
        $shows = $null
        foreach ($pattern in $Patterns) { if ($line -cmatch $pattern['Pattern']) { $shows = $pattern['Shows']; break } }
        if ($shows -eq 'no loss') { continue }
        if ($shows -eq 'a log') {
            $log = $null
            $path = $Matches['path']
            if (-not $console.Logs.ContainsKey($path)) { $path = Find-ConsolePath -Line $path -Patterns $unsurePaths -Before '^' -After '$' }
            if ($null -ne $path) { $log = $console.Logs[$path]; continue }
        } elseif ($shows -eq 'counts' -and $null -ne $log) {
            $log.Counts++
            $log.Included = [long]$Matches['included'].Replace(',', '')
            $log.Errors = [long]$Matches['errors'].Replace(',', '')
            $dropped = [long]$Matches['dropped'].Replace(',', '')
            $log.Dropped = $dropped - $droppedBefore
            $droppedBefore = $dropped
            continue
        } elseif ($shows -eq 'files') {
            $log = $null
            $filesLines++
            $files = [long]$Matches['files'].Replace(',', '')
            if ($files -ne $Paths.Count) { $console.Problems.Add(('event logs given: {0}, by EvtxECmd''s count: {1}' -f $Paths.Count, $files)) }
            continue
        }
        $named = $log
        $namedLength = 0
        if ($line.Contains('\\?\')) {
            foreach ($path in $Paths) {
                if ($path.Length -gt $namedLength -and $line.Contains($path)) { $named = $console.Logs[$path]; $namedLength = $path.Length }
            }
            if ($namedLength -eq 0) {
                $path = Find-ConsolePath -Line $line -Patterns $unsurePaths
                if ($null -ne $path) { $named = $console.Logs[$path] }
            }
        }
        # Quoted as inert text, and cut: the console is not kept.
        $quoted = $line -replace '[\x00-\x1f\x7f-\x9f]', '?'
        if ($quoted.Length -gt 200) { $quoted = $quoted.Substring(0, 200) + '...' }
        if ($null -eq $named) { $console.Problems.Add(('a console line of EvtxECmd''s that noctuary does not know: {0}' -f $quoted)); continue }
        $named.NotKnown++
        if ($null -eq $named.FirstNotKnown) { $named.FirstNotKnown = $quoted }
    }
    if ($filesLines -ne 1) { $console.Problems.Add(('console lines that give the number of event logs EvtxECmd read: {0}, 1 expected' -f $filesLines)) }
    return $console
}

function Add-EventLogOutcome {
    # Judges one event log's records: those it holds (-Count) against the
    # lines written out for it (-FileOutput), record by record, so that a
    # line too many never makes up for one too few; then EvtxECmd's own
    # figures for it (-ConsoleLog, $null where there are none) against the
    # same lines. Recovered and hidden records are no part of the first.
    # RecordNumber is the identifier the walk reads (inferred).
    param([hashtable]$Outcome, [hashtable]$Count, [hashtable]$FileOutput, $ConsoleLog)
    $Outcome.RecordsHeld = $Count.Records
    if (-not $Outcome.File.Decision.Cut) { foreach ($sign in $Count.CutSigns) { $Outcome.PartsRead.Add(('it may be cut: {0}' -f $sign)) } }
    foreach ($problem in $Count.Problems) { $Outcome.Problems.Add($problem) }
    foreach ($problem in $FileOutput.Problems) { $Outcome.Problems.Add(('line {0}' -f $problem)) }
    $missing = [long]0
    $firstMissing = $null
    foreach ($run in $Count.Runs) {
        for ($i = 0; $i -lt $run.Count; $i++) {
            if ($FileOutput.LiveNumbers.Contains($run.First + $i)) { continue }
            $missing++
            if ($null -eq $firstMissing) { $firstMissing = $run.First + $i }
        }
    }
    if ($missing -gt 0) {
        $Outcome.Problems.Add(('records it holds, not written out: {0} of {1}, the first with identifier {2}' -f
            (Format-Count $missing), (Format-Count $Count.Records), $firstMissing))
    }
    $extra = $FileOutput.LiveLines - ($Count.Records - $missing)
    $numbersOfNoRecord = @()
    if ($extra -eq 1 -and $Count.CutInRecord) {
        $left = New-Object 'System.Collections.Generic.HashSet[long]' -ArgumentList (, $FileOutput.LiveNumbers)
        foreach ($run in $Count.Runs) { for ($i = 0; $i -lt $run.Count; $i++) { $null = $left.Remove($run.First + $i) } }
        $numbersOfNoRecord = @($left)
    }
    if ($numbersOfNoRecord.Count -eq 1) {
        # EvtxECmd reads the bytes missing from a record as zeros and writes
        # it out with no error (run for a cut inside a record).
        $Outcome.CutRecordNumber = $numbersOfNoRecord[0]
        $Outcome.Notes.Add(('one line, with record number {0}, is of the record the file is cut in, and is left out: its values are not all the record''s own' -f $Outcome.CutRecordNumber))
    } elseif ($extra -gt 0) {
        $Outcome.Problems.Add(('lines of no record its chunks show: {0}' -f (Format-Count $extra)))
    }
    if ($null -eq $ConsoleLog -or $ConsoleLog.Counts -ne 1) {
        $Outcome.Problems.Add('EvtxECmd''s console does not give its counts for it once')
    } else {
        if ($ConsoleLog.Included -ne $FileOutput.Lines) {
            $Outcome.Problems.Add(('records EvtxECmd counts as included: {0}, lines of it in its output: {1}' -f
                (Format-Count $ConsoleLog.Included), (Format-Count $FileOutput.Lines)))
        }
        if ($ConsoleLog.Errors -ne 0) { $Outcome.Problems.Add(('errors EvtxECmd counts: {0}' -f (Format-Count $ConsoleLog.Errors))) }
        # noctuary leaves records out itself, after EvtxECmd ($EventFilterBy).
        if ($ConsoleLog.Dropped -ne 0) { $Outcome.Problems.Add(('events EvtxECmd counts as dropped by itself: {0}' -f (Format-Count $ConsoleLog.Dropped))) }
    }
    if ($null -ne $ConsoleLog -and $ConsoleLog.NotKnown -gt 0) {
        $Outcome.Problems.Add(('console lines of EvtxECmd''s that noctuary does not know: {0}, the first: {1}' -f
            (Format-Count $ConsoleLog.NotKnown), $ConsoleLog.FirstNotKnown))
    }
}

function Add-HiveOutcome {
    # Judges a hive by its reading, or a dirty one's two, as one: what RECmd
    # shows of each (Get-HiveReadingProblem). The number of values a hive
    # holds is not counted. Pure but for -Outcome.
    param([hashtable]$Outcome, [object[]]$Readings)
    if ($Readings.Count -eq 0) { $Outcome.Problems.Add('RECmd was not run on it') }
    foreach ($reading in $Readings) {
        foreach ($problem in $reading.Problems) { $Outcome.Problems.Add($problem) }
        if ($null -ne $reading.Caveat) { $Outcome.PartsRead.Add($reading.Caveat) }
    }
    # Of a hive with a problem the same lines can be of damage inside it.
    if ($Outcome.Problems.Count -eq 0 -and @($Readings | Where-Object { $_.DataAfter }).Count -gt 0) {
        $Outcome.Notes.Add('RECmd found data after the length the hive''s header gives, and did not read it')
    }
}

function Add-StagingOutcome {
    # What staging left of a file: not staged is a problem, cut or not needed
    # a part read. A hive log's goes to its hive's outcome, -Prefix naming it.
    param([hashtable]$Outcome, [hashtable]$File, [string]$Prefix = '')
    if ($File.How -eq 'not needed') {
        $Outcome.PartsRead.Add(('{0}not read: {1}' -f $Prefix, $File.Reason))
    } elseif ($null -eq $File.ReadPath) {
        $Outcome.Problems.Add(('{0}not read: {1}' -f $Prefix, $File.Reason))
    } elseif ($File.Decision.Cut) {
        $Outcome.PartsRead.Add(('{0}{1}' -f $Prefix, $File.Reason))
    }
}

function Add-EventLogOutputOutcome {
    # Judges the event logs one EvtxECmd process read. What is wrong with
    # the process or its output goes to the log it was given, or, of several,
    # to -RunProblems. -OutcomeByPath: the outcomes by ReadPath.
    param([hashtable]$Output, $OutcomeByPath, [System.Collections.Generic.List[string]]$RunProblems)
    $shared = New-Object 'System.Collections.Generic.List[string]'
    foreach ($problem in $Output.Problems) { $shared.Add($problem) }
    if ($Output.Unplaced.Count -gt 0) { $shared.Add(('lines put to no event log: {0}, the first: line {1}' -f (Format-Count $Output.Unplaced.Count), $Output.Unplaced[0])) }
    if ($Output.TimesNotRead -gt 0) { $shared.Add(('records kept, their time not in the form tested: {0}' -f (Format-Count $Output.TimesNotRead))) }
    $paths = @($Output.FileOutputs | ForEach-Object { $_.File.ReadPath })
    $lines = @()
    if ($Output.ToolRun.Outcome -ne 'not started') {
        if ($Output.ToolRun.ConsoleComplete -ne $true) { $shared.Add('EvtxECmd''s console was not copied whole') }
        try {
            # The code page of noctuary's own console, which the tool's hidden
            # one has too unless a user changed the first (Find-ConsolePath).
            $lines = @(foreach ($path in @($Output.ToolRun.StandardOutputPath, $Output.ToolRun.StandardErrorPath)) { [System.IO.File]::ReadAllLines($path, [Console]::OutputEncoding) })
        } catch {
            $shared.Add(('EvtxECmd''s console could not be read: {0}' -f (Get-ErrorMessage $_.Exception)))
        }
    }
    $console = ConvertFrom-EventLogConsole -Lines $lines -Paths $paths -Patterns $EventLogConsoleLines
    foreach ($problem in $console.Problems) { $shared.Add($problem) }
    foreach ($fileOutput in $Output.FileOutputs) {
        $outcome = $OutcomeByPath[$fileOutput.File.ReadPath]
        try {
            $stream = [System.IO.File]::Open($fileOutput.File.ReadPath, [System.IO.FileMode]::Open, [System.IO.FileAccess]::Read, [System.IO.FileShare]::Read)
            try { $count = Measure-EventLogRecord -Stream $stream -Cut $fileOutput.File.Decision.Cut } finally { $stream.Dispose() }
            Add-EventLogOutcome -Outcome $outcome -Count $count -FileOutput $fileOutput -ConsoleLog $console.Logs[$fileOutput.File.ReadPath]
        } catch {
            $outcome.Problems.Add(('its records could not be counted: {0}' -f (Get-ErrorMessage $_.Exception)))
        }
        $fileOutput.LiveNumbers = $null   # read for the last time: up to one number a record
        if ($paths.Count -eq 1) { foreach ($problem in $shared) { $outcome.Problems.Add($problem) } }
    }
    if ($paths.Count -ne 1) { foreach ($problem in $shared) { $RunProblems.Add(('{0}: {1}' -f $Output.OutputFile, $problem)) } }
}

function Remove-CutRecord {
    # Takes the record a cut event log ends in out of $Run.EventRecords,
    # where noctuary reads its event: values that may not be the record's own
    # are never shown as if they were (ADR 0002).
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '',
        Justification = 'Changes records in memory; nothing outside them.')]
    param([hashtable]$Run, [hashtable]$Outcome)
    for ($i = $Run.EventRecords.Count - 1; $i -ge 0; $i--) {
        $record = $Run.EventRecords[$i]
        if (-not [object]::ReferenceEquals($record.File, $Outcome.File) -or $record.Values['RecordNumber'] -ne $Outcome.CutRecordNumber) { continue }
        if ($record.Values.ContainsKey('Recovered') -or $record.Values['HiddenRecord']) { continue }
        $Run.EventRecords.RemoveAt($i)
        foreach ($fileOutput in @($Run.EventLogOutputs | ForEach-Object { $_.FileOutputs })) {
            if ([object]::ReferenceEquals($fileOutput.File, $Outcome.File)) { $fileOutput.Kept-- }
        }
    }
}

function Format-FileOutcome {
    # The run log's lines on one file: its status and path, then what it
    # rests on, the first -ProblemsShown of its problems and, past them, the
    # first of each kind not named yet: the Warnings group the files by kind
    # and leave the other files' names to run.log (Group-FileReason). Pure.
    param([hashtable]$Outcome, [int]$ProblemsShown)
    '{0}  {1}' -f $Outcome.Status, $Outcome.File.InputPath
    if ($Outcome.Status -eq 'PASS' -and $Outcome.File.Role -eq 'hive') { 'RECmd reported no damage' }
    elseif ($Outcome.Status -eq 'PASS') { 'records held: {0}, each written out' -f (Format-Count $Outcome.RecordsHeld) }
    elseif ($null -ne $Outcome.RecordsHeld) { 'records found in it: {0}' -f (Format-Count $Outcome.RecordsHeld) }
    $kinds = @{}
    $named = 0
    foreach ($problem in $Outcome.Problems) {
        $kind = Get-ReasonKind -Reason $problem
        if ($named -ge $ProblemsShown -and $kinds.ContainsKey($kind)) { continue }
        $kinds[$kind] = $true
        $named++
        'problem: {0}' -f $problem
    }
    if ($Outcome.Problems.Count -gt $named) { 'and {0} more' -f (Format-Count ($Outcome.Problems.Count - $named)) }
    foreach ($part in $Outcome.PartsRead) { 'part read: {0}' -f $part }
    foreach ($note in $Outcome.Notes) { 'note: {0}' -f $note }
}

function Invoke-ProcessingCheck {
    # The step 'judging the processing': each file a tool is run for gets one
    # outcome, and Processing's status is the worst of them, FAIL too where
    # something failed that is put to no one file. An input with no file to
    # read is a FAIL: nothing was read that a pass could rest on.
    param([hashtable]$Run)
    $runProblems = New-Object 'System.Collections.Generic.List[string]'
    $outcomes = New-Object 'System.Collections.Generic.List[object]'
    $outcomeByFile = New-Object 'System.Collections.Generic.Dictionary[object,object]'   # by the record itself: two files can share an InputPath
    $logOutcomeByPath = New-Object 'System.Collections.Generic.Dictionary[string,object]' -ArgumentList ([System.StringComparer]::Ordinal)
    foreach ($file in @($Run.FilesToRead | Where-Object { $_.Role -ne 'hive log' })) {
        $outcome = New-FileOutcome -File $file
        $outcomes.Add($outcome)
        $outcomeByFile.Add($file, $outcome)
        Add-StagingOutcome -Outcome $outcome -File $file
        if ($null -eq $file.ReadPath) { continue }
        if ($file.Role -eq 'event log') { $logOutcomeByPath.Add($file.ReadPath, $outcome) }
        else { Add-HiveOutcome -Outcome $outcome -Readings @($Run.HiveReadings | Where-Object { [object]::ReferenceEquals($_.File, $file) }) }
    }
    foreach ($file in @($Run.FilesToRead | Where-Object { $_.Role -eq 'hive log' })) {
        Add-StagingOutcome -Outcome $outcomeByFile[$file.Hive] -File $file -Prefix ('its log {0}: ' -f $file.InputPath)
    }
    $elapsed = [System.Diagnostics.Stopwatch]::StartNew()
    foreach ($output in $Run.EventLogOutputs) { Add-EventLogOutputOutcome -Output $output -OutcomeByPath $logOutcomeByPath -RunProblems $runProblems }
    $elapsed.Stop()
    foreach ($outcome in $logOutcomeByPath.Values) {
        if ($null -ne $outcome.CutRecordNumber) { Remove-CutRecord -Run $Run -Outcome $outcome }
        if ($null -eq $outcome.RecordsHeld -and $outcome.Problems.Count -eq 0) { $outcome.Problems.Add('EvtxECmd was not run on it') }
    }
    foreach ($folder in $Run.Intake.Unlisted) { $runProblems.Add(('a folder that could not be listed, so a file to read may be in it: {0}' -f $folder)) }
    if ($outcomes.Count -eq 0) { $runProblems.Add('the input holds no file that a tool is run for') }

    $counts = @{ PASS = 0; WARN = 0; FAIL = 0 }
    foreach ($outcome in $outcomes) {
        $outcome.Status = Get-ProcessingStatus -Problems $outcome.Problems.Count -PartsRead $outcome.PartsRead.Count
        $counts[$outcome.Status]++
        Write-RunLogField 'File' (@(Format-FileOutcome -Outcome $outcome -ProblemsShown $ProcessingProblemsShown) -join "`n")
    }
    $status = Get-ProcessingStatus -Problems ($counts['FAIL'] + $runProblems.Count) -PartsRead $counts['WARN']
    $lines = @($status, ('files: {0}' -f (Format-Count $outcomes.Count)))
    foreach ($name in @('PASS', 'WARN', 'FAIL')) { $lines += '{0}: {1}' -f $name, (Format-Count $counts[$name]) }
    foreach ($problem in $runProblems) { $lines += 'problem: {0}' -f $problem }
    $lines += 'event logs counted and judged in {0} s' -f $elapsed.Elapsed.TotalSeconds.ToString('0.0', [Globalization.CultureInfo]::InvariantCulture)
    Write-RunLogField 'Processing' ($lines -join "`n")
    $Run.FileOutcomes = $outcomes
    $Run.ProcessingProblems = $runProblems
    $Run.ProcessingStatus = $status
}
#endregion FUNCTIONS: Processing

#region FUNCTIONS: HostFacts
# Change 1-host-facts: the examined host's facts, from the registry values
# RECmd gave ($Run.HiveRecords), and a time converted by the host's zone.
# What each value holds: the knowledge base at 1c513dcc, inferred bar where a
# function says otherwise, mostly from Windows 10 and 11 and Windows Server
# 2022. A fact is a hashtable: Text, what the outputs show; Data, what later
# steps read, $null where it is not determined; Notes, what goes with it;
# AlsoCompared, what else two hives must give alike for the fact to be one.

function Get-HostFactSet {
    # The examined host's facts from every hive read. The SYSTEM hives of the
    # first host basis present give them (ADR 0002); where several stand
    # equal, only what all of them give is stated. Pure.
    param([object[]]$Readings, [object[]]$Records)
    $hives = @(foreach ($reading in $Readings) {
        if (-not $reading.Alone) { Get-HostHive -Reading $reading -Records $Records }
    })
    $systems = @($hives | Where-Object { $_.Kind -eq 'SYSTEM' })
    $rank = $systems | ForEach-Object { $_.Rank } | Sort-Object | Select-Object -First 1
    $chosen = @($systems | Where-Object { $_.Rank -eq $rank })
    $basis = 'not determined (no SYSTEM hive was read)'
    if ($chosen.Count -gt 0) { $basis = 'a SYSTEM hive {0}' -f @('in the collection', 'beside the collection', 'among the loose files')[$rank] }

    $sets = @(foreach ($system in $chosen) { Get-HostFactOfHive -System $system -Hives $hives })
    if ($sets.Count -eq 0) { $sets = @(Get-HostFactOfHive -System $null -Hives $hives) }
    $facts = $sets[0].Facts
    if ($sets.Count -gt 1) {
        $facts = [ordered]@{}
        foreach ($label in $HostFactLabels) { $facts[$label] = Join-HostFact -Facts @($sets | ForEach-Object { $_.Facts[$label] }) }
    }

    $name = $facts['Host name'].Data
    $given = 'no name'
    if ($null -ne $name) { $given = $name }
    $warnings = @(foreach ($system in $systems) {
        $itsName = (Get-HostNameFact -System $system).Data
        if ($null -ne $itsName -and $itsName -ne $name) {
            'the SYSTEM hive {0} names the host {1}; the host facts give {2}' -f $system.InputPath, $itsName, $given
        }
    })
    $usedHives = @($hives | Where-Object { $path = $_.InputPath; @($sets | Where-Object { $_.HivePaths -ccontains $path }).Count -gt 0 })
    return @{
        Name       = $name                               # string, or $null where not determined
        NameReason = $facts['Host name'].Reason          # why Name is $null, else ''
        Basis      = $basis                              # the host basis
        Zone       = $facts['Host zone'].Data            # for ConvertTo- and ConvertFrom-HostLocalTime, or $null
        ZoneReason = $facts['Host zone'].Reason          # why Zone is $null, else ''
        Role       = $facts['Host role'].Data            # one of $HostRoles, or $null
        Domain     = $facts['Host domain'].Data          # @{ Joined; DnsName; ShortName; Sid }, or $null
        Addresses  = [string[]]@($facts['Host addresses'].Data | Where-Object { $null -ne $_ }) # IPv4, each held at some time
        Facts      = $facts                              # each fact whole, by its label in $HostFactLabels
        Hives      = $usedHives                          # the hives they rest on (Get-HostHive), their caveats and problems in Notes
        Warnings   = $warnings                           # lines for the Warnings section: a hive that names another host
    }
}

function Get-HostHive {
    # One hive's values by key path and name, from its replayed reading where
    # it has one, else its only one; BeforeLogs, those only the hive file
    # alone holds. A deleted value is no fact's. Rank: the host basis the
    # hive is (0 in the collection, 1 beside it, 2 loose). Pure.
    param([hashtable]$Reading, [object[]]$Records)
    $file = $Reading.File
    $rank = 2
    if ($null -ne $file.HostPath) { $rank = 0 } elseif ($file.Beside) { $rank = 1 }
    $notes = @()
    if ($null -ne $Reading.Caveat) { $notes += $Reading.Caveat }
    $notes += @($Reading.Problems | ForEach-Object { 'problem: {0}' -f $_ })
    $hive = @{
        Kind       = $file.StoredName.Substring($file.StoredName.LastIndexOf('/') + 1).ToUpperInvariant()
        Folder     = $file.StoredName.Substring(0, $file.StoredName.LastIndexOf('/') + 1)
        InputPath  = $file.InputPath
        Rank       = $rank
        Notes      = $notes
        ControlSet = $null # a SYSTEM hive's current one: its name, or $null where not known
        Values     = (New-Object 'System.Collections.Specialized.OrderedDictionary' -ArgumentList ([System.StringComparer]::OrdinalIgnoreCase))
        BeforeLogs = (New-Object 'System.Collections.Specialized.OrderedDictionary' -ArgumentList ([System.StringComparer]::OrdinalIgnoreCase))
    }
    foreach ($record in $Records) {
        if (-not [object]::ReferenceEquals($record.File, $file) -or $record.Values['Deleted']) { continue }
        $values = $hive.BeforeLogs
        if ($null -ne $Reading.Output -and $record.OutputFile -eq $Reading.Output.OutputFile) { $values = $hive.Values }
        # The root key's own name comes first: ROOT\Select.
        $keyPath = $record.Values['KeyPath']
        $values[('{0}|{1}' -f $keyPath.Substring($keyPath.IndexOf('\') + 1), $record.Values['ValueName'])] =
            ConvertTo-OneLineText -Text $record.Values['ValueData']
    }
    if ($hive.Kind -eq 'SYSTEM') {
        $current = Get-CurrentControlSet -System $hive
        $hive.ControlSet = $current.Name
        $hive.Notes += $current.Notes
    }
    return $hive
}

function Get-CurrentControlSet {
    # The control set a SYSTEM hive's facts are read from, as @{ Name; Notes }:
    # the one Select's Current names. Whether that was the one in use is in
    # conflict (one run set Current by hand), and which one was where it names
    # none there is not held: then the only one there, said so, or none. Pure.
    param([hashtable]$System)
    $sets = @($System.Values.Keys | ForEach-Object { ($_ -split '[\\|]')[0] } | Where-Object { $_ -match '^ControlSet\d{3}$' } | Sort-Object -Unique)
    $current = Get-ValueText -Hive $System -Place 'Select|Current'
    if ($current -match '^\d{1,3}$' -and $sets -contains ('ControlSet{0:D3}' -f [int]$current)) {
        return @{ Name = 'ControlSet{0:D3}' -f [int]$current; Notes = @() }
    }
    if ($current -match '^\d+$') { $current += ', a control set not there' }
    if ($sets.Count -eq 1) { return @{ Name = $sets[0]; Notes = @('Select\Current: {0}; read: {1}, the only one there' -f $current, $sets[0]) } }
    $there = 'none'
    if ($sets.Count -gt 1) { $there = $sets -join ', ' }
    return @{ Name = $null; Notes = @('Select\Current: {0}; control sets there: {1}' -f $current, $there) }
}

function Get-ValueText {
    # A value as a line shows it: its data, 'empty' or 'not there'. An empty
    # one is never said to be none: data zeroed by damage reads so too, with
    # no line from RECmd (the project's round 0.4.3). Pure.
    param([hashtable]$Hive, [string]$Place)
    if ($null -eq $Hive -or -not $Hive.Values.Contains($Place)) { return 'not there' }
    if ($Hive.Values[$Place] -eq '') { return 'empty' }
    return $Hive.Values[$Place]
}

function Get-ValueData {
    # A value's data, or $null where it is empty or not there. Pure.
    param([hashtable]$Hive, [string]$Place)
    if ($null -eq $Hive -or -not $Hive.Values.Contains($Place) -or $Hive.Values[$Place] -eq '') { return $null }
    return $Hive.Values[$Place]
}

function New-HostFact {
    # A host fact. Text: the fact as a line shows it; without it the fact is
    # not determined, for the Reason. Reason: why Data is $null, else ''.
    # AlsoCompared: what else must agree between hives of equal standing. Pure.
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '',
        Justification = 'Makes a hashtable in memory; changes nothing outside it.')]
    param([string]$Text = '', $Data, [string[]]$Notes = @(), [string]$AlsoCompared = '', [string]$Reason = '')
    if ($Text -eq '') { $Text = 'not determined ({0})' -f $Reason }
    return @{ Text = $Text; Data = $Data; Reason = $Reason; Notes = @($Notes | Where-Object { "$_" -ne '' }); AlsoCompared = $AlsoCompared }
}

function Join-HostFact {
    # One fact of several hives of equal standing: the first's where all give
    # the same, letter case aside, with the notes of each; else not
    # determined. Pure.
    param([object[]]$Facts)
    $given = @($Facts | ForEach-Object { '{0}|{1}' -f $_.Text, $_.AlsoCompared } | Sort-Object -Unique)
    if ($given.Count -eq 1) {
        $fact = $Facts[0].Clone()
        $fact.Notes = @($Facts | ForEach-Object { $_.Notes } | Select-Object -Unique)
        return $fact
    }
    return (New-HostFact -Reason ('{0} SYSTEM hives of equal standing differ' -f $Facts.Count))
}

function Get-HostFactOfHive {
    # The facts one SYSTEM hive gives, with the SOFTWARE and SECURITY hives
    # that go with it: those in its folder, else the only one of the input.
    # Returns @{ Facts; HivePaths }. With no SYSTEM hive, or none of its
    # control sets known to be the current one, what rests on one is not
    # determined. Pure.
    param([hashtable]$System, [object[]]$Hives)
    $companions = @{}
    foreach ($kind in @('SOFTWARE', 'SECURITY')) {
        $ofKind = @($Hives | Where-Object { $_.Kind -eq $kind })
        $inFolder = @($ofKind | Where-Object { $null -ne $System -and $_.Folder -eq $System.Folder })
        $companions[$kind] = $null
        if ($inFolder.Count -gt 0) { $companions[$kind] = $inFolder[0] } elseif ($ofKind.Count -eq 1) { $companions[$kind] = $ofKind[0] }
    }
    $facts = [ordered]@{}
    $why = $null
    if ($null -eq $System) { $why = 'no SYSTEM hive was read' } elseif ($null -eq $System.ControlSet) { $why = 'which control set was current is not known' }
    foreach ($label in $HostFactLabels) { $facts[$label] = New-HostFact -Reason $why }
    $facts['Host release'] = Get-HostReleaseFact -Software $companions['SOFTWARE']
    if ($null -eq $why) {
        $facts['Host name'] = Get-HostNameFact -System $System
        $facts['Host zone'] = Get-HostZoneFact -System $System -Software $companions['SOFTWARE']
        $facts['Host role'] = Get-HostRoleFact -System $System
        $facts['Host domain'] = Get-HostDomainFact -System $System -Security $companions['SECURITY']
        $facts['Host Entra ID'] = Get-EntraJoinFact -System $System
        $facts['Host addresses'] = Get-HostAddressFact -System $System
    }
    $used = @(@($System, $companions['SOFTWARE'], $companions['SECURITY']) | Where-Object { $null -ne $_ } | ForEach-Object { $_.InputPath })
    return @{ Facts = $facts; HivePaths = $used }
}

function Get-HostNameFact {
    # The name: Tcpip's Hostname, whole, in its own letter case, and until a
    # restart the name before a rename; where that is empty or not there,
    # ComputerName, in upper case and cut to 15 characters. Each of the
    # others that gives another name is a note: NV Hostname and ComputerName
    # hold a new name before the restart. Pure.
    param([hashtable]$System)
    if ($null -eq $System.ControlSet) { return (New-HostFact -Reason 'which control set was current is not known') }
    $places = [ordered]@{
        'Hostname'     = '{0}\Services\Tcpip\Parameters|Hostname' -f $System.ControlSet
        'NV Hostname'  = '{0}\Services\Tcpip\Parameters|NV Hostname' -f $System.ControlSet
        'ComputerName' = '{0}\Control\ComputerName\ComputerName|ComputerName' -f $System.ControlSet
    }
    $notes = @()
    $name = Get-ValueData -Hive $System -Place $places['Hostname']
    if ($null -eq $name) {
        $hostnameText = Get-ValueText -Hive $System -Place $places['Hostname']
        $name = Get-ValueData -Hive $System -Place $places['ComputerName']
        if ($null -eq $name) {
            return (New-HostFact -Reason ('Hostname: {0}; ComputerName: {1}' -f $hostnameText, (Get-ValueText -Hive $System -Place $places['ComputerName'])))
        }
        $notes += 'from ComputerName (at most 15 characters, upper case); Hostname: {0}' -f $hostnameText
    }
    $shortName = $name.Substring(0, [Math]::Min(15, $name.Length))
    foreach ($label in @('NV Hostname', 'ComputerName')) {
        $other = Get-ValueText -Hive $System -Place $places[$label]
        if ($other -cne $name -and -not ($label -eq 'ComputerName' -and $other -eq $shortName)) { $notes += '{0}: {1}' -f $label, $other }
    }
    foreach ($label in $places.Keys) {
        if ($System.BeforeLogs.Contains($places[$label])) {
            $notes += '{0} in the hive without its logs: {1}' -f $label, $System.BeforeLogs[$places[$label]]
        }
    }
    return (New-HostFact -Text $name -Data $name -Notes $notes)
}

function Get-HostReleaseFact {
    # Product, release and build. The release is DisplayVersion's, or where
    # that is not there (before Windows 10 20H2) ReleaseId's. Pure.
    param([hashtable]$Software)
    $key = 'Microsoft\Windows NT\CurrentVersion|'
    $product = Get-ValueData -Hive $Software -Place ($key + 'ProductName')
    $build = Get-ValueData -Hive $Software -Place ($key + 'CurrentBuild')
    if ($null -eq $product -or $build -notmatch '^\d{1,9}$') {
        return (New-HostFact -Reason ('ProductName: {0}; CurrentBuild: {1}' -f
            (Get-ValueText -Hive $Software -Place ($key + 'ProductName')), (Get-ValueText -Hive $Software -Place ($key + 'CurrentBuild'))))
    }
    if ([int]$build -ge $FirstWindows11Build) { $product = $product.Replace('Windows 10', 'Windows 11') }
    $release = Get-ValueData -Hive $Software -Place ($key + 'DisplayVersion')
    if ($null -eq $release) { $release = Get-ValueData -Hive $Software -Place ($key + 'ReleaseId') }
    $revision = Get-ValueData -Hive $Software -Place ($key + 'UBR')
    $text = 'Microsoft {0}' -f $product
    if ($null -ne $release) { $text += ' {0}' -f $release }
    $buildText = $build
    if ($null -ne $revision) { $buildText += '.{0}' -f $revision }
    $data = @{ Product = $product; Release = $release; Build = [int]$build; Revision = $revision
        Edition = (Get-ValueData -Hive $Software -Place ($key + 'EditionID')) }
    return (New-HostFact -Text ('{0} (build {1})' -f $text, $buildText) -Data $data -AlsoCompared $data.Edition)
}

function Get-HostRoleFact {
    # The host role as far as ProductType shows it: not whether a server is a
    # domain's member. Pure.
    param([hashtable]$System)
    $place = '{0}\Control\ProductOptions|ProductType' -f $System.ControlSet
    $productType = Get-ValueText -Hive $System -Place $place
    if (-not $HostRoles.ContainsKey($productType)) { return (New-HostFact -Reason ('ProductType: {0}' -f $productType)) }
    return (New-HostFact -Text ('{0} (ProductType {1})' -f $HostRoles[$productType], $productType) -Data $HostRoles[$productType])
}

function Get-HostDomainFact {
    # The Active Directory domain, from SECURITY's Policy: PolPrDmS holds its
    # SID, and nothing in no domain; PolPrDmN its short name, or the
    # workgroup's; PolDnDDN its DNS name. No domain is never joined to
    # nothing: Entra ID is a fact of its own. SYSTEM's DNS domain is shown
    # where it is not that name: it can be a suffix set by hand, or a domain
    # just left. Pure.
    param([hashtable]$System, [hashtable]$Security)
    $sidPlace = 'Policy\PolPrDmS|(default)'
    $shortName = ConvertFrom-PolicyName -Bytes (ConvertFrom-HexText (Get-ValueData -Hive $Security -Place 'Policy\PolPrDmN|(default)'))
    $dnsName = ConvertFrom-PolicyName -Bytes (ConvertFrom-HexText (Get-ValueData -Hive $Security -Place 'Policy\PolDnDDN|(default)'))
    $systemDomain = Get-ValueData -Hive $System -Place ('{0}\Services\Tcpip\Parameters|Domain' -f $System.ControlSet)
    $systemNote = $null
    if ($null -ne $systemDomain -and $systemDomain -ne $dnsName) { $systemNote = 'DNS domain in SYSTEM: {0}' -f $systemDomain }
    if ($null -eq $Security -or -not $Security.Values.Contains($sidPlace)) {
        return (New-HostFact -Reason 'PolPrDmS: not there' -Notes $systemNote)
    }
    if ($Security.Values[$sidPlace] -eq '') {
        $workgroup = 'not read'
        if ($null -ne $shortName) { $workgroup = $shortName }
        return (New-HostFact -Text 'in no Active Directory domain' -Data @{ Joined = $false; DnsName = $null; ShortName = $null; Sid = $null } `
            -Notes ('workgroup: {0}' -f $workgroup), $systemNote)
    }
    try {
        $sid = (New-Object System.Security.Principal.SecurityIdentifier -ArgumentList (ConvertFrom-HexText $Security.Values[$sidPlace]), 0).Value
    } catch {
        return (New-HostFact -Reason 'PolPrDmS holds no SID that can be read' -Notes $systemNote)
    }
    $names = @('DNS name not read', 'not read')
    if ($null -ne $dnsName) { $names[0] = $dnsName }
    if ($null -ne $shortName) { $names[1] = $shortName }
    return (New-HostFact -Text ('{0} (short name {1})' -f $names) -Data @{ Joined = $true; DnsName = $dnsName; ShortName = $shortName; Sid = $sid } `
        -Notes $systemNote -AlsoCompared $sid)
}

function Get-EntraJoinFact {
    # A Microsoft Entra ID join, as far as it is held: a subkey of JoinInfo
    # shows one, the keys above it do not; what a join leaves elsewhere, and
    # whether the subkey goes with it, is not held. So never 'not joined'. Pure.
    param([hashtable]$System)
    $prefix = '{0}\Control\CloudDomainJoin\JoinInfo\' -f $System.ControlSet
    $places = @($System.Values.Keys | Where-Object { $_.StartsWith($prefix, [StringComparison]::OrdinalIgnoreCase) })
    if ($places.Count -gt 0) { return (New-HostFact -Text 'joined (a JoinInfo subkey)' -Data $true) }
    return (New-HostFact -Reason 'no JoinInfo subkey; what a join not shown there leaves is not known')
}

function Get-HostAddressFact {
    # The IPv4 addresses last recorded for the host's own interfaces, a
    # removed or disabled one's included: IPAddress (set by hand, several in
    # one value, a space between them as RECmd writes them), DhcpIPAddress (a
    # lease) and bytes 136 to 139 of a Nsi value, 169.254 only (self-assigned).
    # DhcpServer is another host's and never read as one. Pure.
    param([hashtable]$System)
    $interfaces = '{0}\Services\Tcpip\Parameters\Interfaces\' -f $System.ControlSet
    $selfAssigned = '{0}\Control\Nsi\{{eb004a00-9b1a-11d4-9123-0050047759bc}}\7|' -f $System.ControlSet
    $found = @()
    $notes = @()
    foreach ($place in $System.Values.Keys) {
        $data = $System.Values[$place]
        if ($place.StartsWith($selfAssigned, [StringComparison]::OrdinalIgnoreCase)) {
            $bytes = ConvertFrom-HexText $data
            if ($null -ne $bytes -and $bytes.Count -ge 140 -and $bytes[136] -eq 169 -and $bytes[137] -eq 254) {
                $found += @{ Address = $bytes[136..139] -join '.'; How = 'self-assigned' }
            }
            continue
        }
        if (-not $place.StartsWith($interfaces, [StringComparison]::OrdinalIgnoreCase)) { continue }
        $interface, $valueName = $place.Substring($interfaces.Length) -split '\|'
        if ($valueName -notin @('IPAddress', 'DhcpIPAddress')) { continue }
        $how = 'set by hand'
        if ($valueName -eq 'DhcpIPAddress') {
            $how = Get-LeaseText -LeaseObtainedTime (Get-ValueData -Hive $System -Place ('{0}{1}|LeaseObtainedTime' -f $interfaces, $interface))
            if ($data -eq '') { $notes += 'DhcpIPAddress of {0}: empty' -f $interface }
        }
        foreach ($address in @($data -split ' ' | Where-Object { $_ -ne '' -and $_ -ne '0.0.0.0' })) {
            if (Test-IPv4Text -Text $address) { $found += @{ Address = $address; How = $how } }
            else { $notes += '{0} of {1}: {2}, not an IPv4 address' -f $valueName, $interface, $address }
        }
    }
    $text = 'no address in the values read'
    if ($found.Count -gt 0) {
        $text = @($found | ForEach-Object { '{0} ({1})' -f $_.Address, $_.How } | Select-Object -Unique) -join "`n"
        $notes += 'each held at some time, not shown to be held at collection'
    }
    $notes += 'IPv4 only: IPv6, VPN and tunnel addresses are not read'
    return (New-HostFact -Text $text -Data @($found | ForEach-Object { $_.Address } | Select-Object -Unique) -Notes $notes)
}

function Get-LeaseText {
    # How a leased address was got, its last lease or renewal in UTC:
    # LeaseObtainedTime counts seconds from 1970, and on Windows 10 1709 to
    # 1809 reads as a time in 1970, which is no date. Pure.
    param([string]$LeaseObtainedTime)
    if ($LeaseObtainedTime -notmatch '^\d{1,10}$') { return 'leased' }
    $time = (New-Object DateTime -ArgumentList 1970, 1, 1, 0, 0, 0, ([DateTimeKind]::Utc)).AddSeconds([long]$LeaseObtainedTime)
    if ($time.Year -eq 1970) { return 'leased; its lease time reads 1970, no date' }
    return ('leased; last lease or renewal {0}' -f (Format-UtcTime $time))
}

function Test-IPv4Text {
    # Whether a text is an IPv4 address in dotted decimal. Pure.
    param([string]$Text)
    if ($Text -notmatch '^\d{1,3}(\.\d{1,3}){3}$') { return $false }
    return @($Text -split '\.' | Where-Object { [int]$_ -gt 255 }).Count -eq 0
}

function ConvertFrom-HexText {
    # The bytes RECmd writes as upper-case pairs joined by hyphens, or $null
    # for no such text. Pure.
    param([string]$Text)
    if ($Text -notmatch '^[0-9A-F]{2}(-[0-9A-F]{2})*$') { return $null }
    return ,[byte[]]@($Text -split '-' | ForEach-Object { [Convert]::ToByte($_, 16) })
}

function ConvertFrom-PolicyName {
    # The name a Policy key's unnamed value holds: its length and maximum
    # length in bytes (16-bit numbers), four bytes, then the name in UTF-16LE.
    # $null where the bytes are not so: the layout was read on one host for
    # PolPrDmN, and PolDnDDN's is taken as the same only where it fits. Pure.
    param([byte[]]$Bytes)
    if ($null -eq $Bytes -or $Bytes.Count -lt 8) { return $null }
    $length = [BitConverter]::ToUInt16($Bytes, 0)
    if ($length -eq 0 -or $length % 2 -ne 0 -or [BitConverter]::ToUInt16($Bytes, 2) -lt $length -or 8 + $length -gt $Bytes.Count) { return $null }
    return (ConvertTo-OneLineText -Text ([System.Text.Encoding]::Unicode.GetString($Bytes, 8, $length)))
}

function Get-HostZoneFact {
    # The zone SYSTEM names, with its rules from SOFTWARE's Time Zones. A
    # time is converted by these rules alone: ActiveTimeBias need not be the
    # bias in force, and the key's last write does not date a change of zone
    # (both in conflict). DynamicDaylightTimeDisabled is 0 on a fresh install (run)
    # and 1 with the adjustment off: with neither, no time is converted. Pure.
    param([hashtable]$System, [hashtable]$Software)
    $zoneKey = '{0}\Control\TimeZoneInformation|' -f $System.ControlSet
    $keyName = Get-ValueData -Hive $System -Place ($zoneKey + 'TimeZoneKeyName')
    if ($null -eq $keyName) {
        return (New-HostFact -Reason ('TimeZoneKeyName: {0}' -f (Get-ValueText -Hive $System -Place ($zoneKey + 'TimeZoneKeyName'))))
    }
    $notes = @()
    $daylightSetting = Get-ValueText -Hive $System -Place ($zoneKey + 'DynamicDaylightTimeDisabled')
    $daylightOff = $daylightSetting -eq '1'
    if ($daylightOff) { $notes += 'automatic daylight adjustment off: standard time all year, for every time' }
    $rules = 'Microsoft\Windows NT\CurrentVersion\Time Zones\{0}' -f $keyName
    $yearPrefix = $rules + '\Dynamic DST|'
    $years = @{}
    if ($null -ne $Software) {
        foreach ($place in $Software.Values.Keys) {
            if ($place.StartsWith($yearPrefix, [StringComparison]::OrdinalIgnoreCase) -and $place.Substring($yearPrefix.Length) -match '^\d{4}$') {
                $years[[int]$place.Substring($yearPrefix.Length)] = $Software.Values[$place]
            }
        }
    }
    $tzi = Get-ValueData -Hive $Software -Place ($rules + '|TZI')
    $firstEntry = Get-ValueData -Hive $Software -Place ($yearPrefix + 'FirstEntry')
    $lastEntry = Get-ValueData -Hive $Software -Place ($yearPrefix + 'LastEntry')
    $reason = ''
    $zone = New-HostZone -KeyName $keyName -Tzi $tzi -Years $years -FirstEntry $firstEntry -LastEntry $lastEntry -DaylightOff $daylightOff
    if ($null -eq $zone) {
        $notes += 'its rules were not read: no time is given in host local time'
        $reason = 'the rules of the zone {0} were not read' -f $keyName
    } elseif ($daylightSetting -notin @('0', '1')) {
        $zone = $null
        $reason = 'whether the host adjusted for daylight time is not known, DynamicDaylightTimeDisabled: {0}' -f $daylightSetting
        $notes += '{0}: no time is given in host local time' -f $reason
    }
    $given = @($daylightSetting, $tzi, $firstEntry, $lastEntry) + @($years.Keys | Sort-Object | ForEach-Object { '{0} {1}' -f $_, $years[$_] })
    return (New-HostFact -Text $keyName -Data $zone -Notes $notes -AlsoCompared ($given -join '|') -Reason $reason)
}

function New-HostZone {
    # A zone for ConvertTo- and ConvertFrom-HostLocalTime, or $null where its
    # rules cannot be read. -Tzi, and each of -Years (a year to its text): 44
    # bytes as RECmd writes them. -DaylightOff: the host had the automatic
    # adjustment off, which kept its clock on the standard bias over the one
    # change run; since when is not shown, so every time is taken so. Pure.
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '',
        Justification = 'Makes a hashtable in memory; changes nothing outside it.')]
    param([string]$KeyName, [string]$Tzi, [hashtable]$Years, $FirstEntry, $LastEntry, [bool]$DaylightOff)
    $rule = ConvertFrom-ZoneRule -Bytes (ConvertFrom-HexText $Tzi)
    if ($null -eq $rule) { return $null }
    $yearRules = @{}
    foreach ($year in $Years.Keys) { $yearRules[$year] = ConvertFrom-ZoneRule -Bytes (ConvertFrom-HexText $Years[$year]) }
    $hasYears = $FirstEntry -match '^\d{4}$' -and $LastEntry -match '^\d{4}$'
    if ($Years.Count -gt 0 -and -not $hasYears) { return $null }
    return @{
        KeyName     = $KeyName
        Rule        = $rule                                         # for a zone with no Dynamic DST subkey
        YearRules   = $yearRules                                    # the subkey's, by year; $null for one not read
        FirstYear   = $(if ($hasYears) { [int]$FirstEntry })        # $null with no subkey
        LastYear    = $(if ($hasYears) { [int]$LastEntry })
        DaylightOff = $DaylightOff
    }
}

function ConvertFrom-ZoneRule {
    # One rule: the biases in minutes, and the two changes, $null where the
    # zone has no daylight time; $null for bytes not of the form read. A
    # change on a fixed date (its year not 0) is of no form read: none of the
    # 699 rules of the one hive read had one. Pure.
    param([byte[]]$Bytes)
    if ($null -eq $Bytes -or $Bytes.Count -ne 44) { return $null }
    $bias = [long][BitConverter]::ToInt32($Bytes, 0)
    $rule = @{ StandardBias = $bias + [BitConverter]::ToInt32($Bytes, 4); DaylightBias = $bias + [BitConverter]::ToInt32($Bytes, 8); ToStandard = $null; ToDaylight = $null }
    $changes = @(foreach ($offset in @(12, 28)) {
        $field = @(0, 2, 4, 6, 8, 10, 12, 14 | ForEach-Object { [BitConverter]::ToUInt16($Bytes, $offset + $_) })
        if ($field[0] -ne 0 -or $field[1] -gt 12 -or $field[2] -gt 6 -or $field[4] -gt 23 -or $field[5] -gt 59 -or $field[6] -gt 59 -or $field[7] -gt 999) { return $null }
        if ($field[1] -ne 0 -and $field[3] -notin 1..5) { return $null }
        @{ Month = $field[1]; DayOfWeek = $field[2]; Occurrence = $field[3]; TimeOfDay = (New-Object TimeSpan -ArgumentList 0, $field[4], $field[5], $field[6], $field[7]) }
    })
    if ($changes[0].Month -ne 0 -and $changes[1].Month -ne 0) {
        $rule.ToStandard = $changes[0]
        $rule.ToDaylight = $changes[1]
    }
    # An offset from UTC beyond 14 hours is no zone's, and none .NET takes. The
    # daylight one counts only where daylight time comes: Line Islands Standard
    # Time (UTC+14) has none, and a daylight bias that would make it 15 hours.
    if ([Math]::Abs($rule.StandardBias) -gt 840) { return $null }
    if ($null -ne $rule.ToDaylight -and [Math]::Abs($rule.DaylightBias) -gt 840) { return $null }
    return $rule
}

function Get-ZoneRuleOfYear {
    # The rule for a year: the year's own, the first entry's before it and
    # the last entry's after it, or the zone's one rule where it has no
    # entries; $null where that year's was not read. Pure.
    param([hashtable]$Zone, [int]$Year)
    if ($null -eq $Zone.FirstYear) { return $Zone.Rule }
    return $Zone.YearRules[[Math]::Max($Zone.FirstYear, [Math]::Min($Zone.LastYear, $Year))]
}

function Get-ZoneChangeUtc {
    # When a year's change comes, in UTC: its day of the week's first to
    # fourth, or last (5), of the month, at its time by the clock before it,
    # whose bias is given. Pure.
    param([int]$Year, [hashtable]$Change, [long]$BiasBefore)
    $firstOfMonth = New-Object DateTime -ArgumentList $Year, $Change.Month, 1, 0, 0, 0, ([DateTimeKind]::Utc)
    $day = 1 + (($Change.DayOfWeek - [int]$firstOfMonth.DayOfWeek + 7) % 7) + 7 * ($Change.Occurrence - 1)
    while ($day -gt [DateTime]::DaysInMonth($Year, $Change.Month)) { $day -= 7 }
    return $firstOfMonth.AddDays($day - 1).Add($Change.TimeOfDay).AddMinutes($BiasBefore)
}

function Test-YearStart {
    # Whether a change is no change but the state a year begins in: Windows
    # takes January's first given day of the week at 00:00 so, whatever day
    # that is (run: Windows 11 25H2, the project's round 0.9). Pure.
    param([hashtable]$Change)
    return ($Change.Month -eq 1 -and $Change.Occurrence -eq 1 -and $Change.TimeOfDay -eq [TimeSpan]::Zero)
}

function Test-DaylightTime {
    # Whether a zone's rule for a year has daylight time in force at a UTC
    # time: from one change to the other, or outside them where daylight time
    # spans the new year; a change that is the year's start holds from before
    # it, where the clock comes to the year. Pure.
    param([hashtable]$Zone, [hashtable]$Rule, [int]$Year, [DateTime]$Utc)
    if ($Zone.DaylightOff -or $null -eq $Rule.ToDaylight) { return $false }
    $toDaylight = Get-ZoneChangeUtc -Year $Year -Change $Rule.ToDaylight -BiasBefore $Rule.StandardBias
    $toStandard = Get-ZoneChangeUtc -Year $Year -Change $Rule.ToStandard -BiasBefore $Rule.DaylightBias
    if (Test-YearStart -Change $Rule.ToDaylight) { return ($Utc -lt $toStandard) }
    if (Test-YearStart -Change $Rule.ToStandard) { return ($Utc -ge $toDaylight) }
    if ($toDaylight -lt $toStandard) { return ($Utc -ge $toDaylight -and $Utc -lt $toStandard) }
    return ($Utc -ge $toDaylight -or $Utc -lt $toStandard)
}

function ConvertTo-HostLocalTime {
    # A UTC time in host local time, with its offset (a DateTimeOffset), by
    # the rule of the year the host's clock was in: the old year's until that
    # clock comes to the new one, as Windows does (round 0.9.1). $null where the
    # zone is $null or that rule was not read, or for a year at the calendar's
    # ends. The rules are those the hive held when it was written: an earlier
    # change of the host's zone is not in them. Pure.
    param([DateTime]$Utc, [hashtable]$Zone)
    if ($null -eq $Zone -or $Utc.Year -lt 2 -or $Utc.Year -gt 9998) { return $null }
    # No bias is over 14 hours: the first year the clock can have been in.
    $year = $Utc.AddHours(-14).Year
    while ($true) {
        $rule = Get-ZoneRuleOfYear -Zone $Zone -Year $year
        if ($null -eq $rule) { return $null }
        $bias = $rule.StandardBias
        if (Test-DaylightTime -Zone $Zone -Rule $rule -Year $year -Utc $Utc) { $bias = $rule.DaylightBias }
        $local = [DateTime]::SpecifyKind($Utc.AddMinutes(-$bias), [DateTimeKind]::Unspecified)
        if ($local.Year -le $year) { return (New-Object DateTimeOffset -ArgumentList $local, ([TimeSpan]::FromMinutes(-$bias))) }
        $year++
    }
}

function ConvertFrom-HostLocalTime {
    # A host local time in UTC, as @{ Utc; OtherUtc; Case }: the UTC times
    # that ConvertTo-HostLocalTime gives it for; $null as there. Case: 'once';
    # 'repeated', a time the clock showed twice as it went back, Utc the first
    # and OtherUtc the second; 'skipped', one it never showed as it went
    # forward, Utc by the bias before that. Utc is what Windows'
    # TzSpecificLocalTimeToSystemTimeEx gives (round 0.9.1: 144 zones, 2000 to
    # 2027), but in the first hour of 2020 in Volgograd, skipped, for which
    # Windows takes the bias after. A row's caveat says which case. Pure.
    param([DateTime]$Local, [hashtable]$Zone)
    if ($null -eq $Zone -or $Local.Year -lt 2 -or $Local.Year -gt 9998) { return $null }
    $biases = @(foreach ($year in $Local.AddHours(-14).Year..$Local.AddHours(14).Year) {
        $rule = Get-ZoneRuleOfYear -Zone $Zone -Year $year
        if ($null -eq $rule) { return $null }
        $rule.StandardBias
        if ($null -ne $rule.ToDaylight) { $rule.DaylightBias }
    })
    $wallClock = [DateTime]::SpecifyKind($Local, [DateTimeKind]::Utc)
    $possible = @($biases | Sort-Object -Unique | ForEach-Object { $wallClock.AddMinutes($_) })
    $shown = @($possible | Where-Object { (ConvertTo-HostLocalTime -Utc $_ -Zone $Zone).DateTime -eq $Local })
    if ($shown.Count -eq 0) {
        # The earliest possible time is before the clock went forward.
        $before = (ConvertTo-HostLocalTime -Utc $possible[0] -Zone $Zone).Offset
        return @{ Utc = $wallClock.Subtract($before); OtherUtc = $null; Case = 'skipped' }
    }
    if ($shown.Count -eq 1) { return @{ Utc = $shown[0]; OtherUtc = $null; Case = 'once' } }
    return @{ Utc = $shown[0]; OtherUtc = $shown[-1]; Case = 'repeated' }
}

function Format-HostFactLine {
    # A fact as run.log gives it: its text, then a line a note. Pure.
    param([hashtable]$Fact)
    return (@($Fact.Text) + @($Fact.Notes | ForEach-Object { 'note: {0}' -f $_ })) -join "`n"
}

function Write-HostFactRecord {
    # The run log's lines on the host: its basis and the hives the facts rest
    # on, each with its caveats once, then each fact.
    param([hashtable]$HostFacts)
    $lines = @($HostFacts.Basis)
    foreach ($hive in $HostFacts.Hives) {
        $lines += $hive.InputPath
        $lines += @($hive.Notes | Select-Object -First $HiveProblemsShown | ForEach-Object { '  {0}' -f $_ })
        if ($hive.Notes.Count -gt $HiveProblemsShown) { $lines += '  and {0} more' -f (Format-Count ($hive.Notes.Count - $HiveProblemsShown)) }
    }
    Write-RunLogField 'Host basis' ($lines -join "`n")
    foreach ($label in $HostFactLabels) { Write-RunLogField $label (Format-HostFactLine -Fact $HostFacts.Facts[$label]) }
    foreach ($warning in $HostFacts.Warnings) { Write-RunLogField 'Host warning' $warning }
}
#endregion FUNCTIONS: HostFacts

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
            -Detail ($reason + '; both hashes are in Warnings'))
    }
    return (New-CheckGrade -Status 'FAIL' -Covers 'intake not judged' -Detail 'not judged: the intake check gave no result known' -Judged $false)
}

function Get-ProcessingGrade {
    # Processing's grade from what Invoke-ProcessingCheck found, no file
    # judged again: at least WARN where the run went on without a tool the
    # input needed, and FAIL with no result. A PASS says what this build
    # checked and no more: nothing of rows, nor of what the input lacks.
    # -NotRunCause: why it was not run, where it was not. Pure.
    param([string]$ProcessingStatus, [object[]]$FileOutcomes = @(), [int]$ProblemsOfNoFile = 0, [string[]]$ToolsGoneWithout = @(), [string]$NotRunCause = '')
    if ($NotRunCause -ne '') { return (New-CheckGrade -Status 'NOT RUN' -Covers 'processing not run' -Detail $NotRunCause) }
    # A PASS that no file supports is no result either.
    if ($ProcessingStatus -cnotin @('PASS', 'WARN', 'FAIL') -or ($ProcessingStatus -ceq 'PASS' -and $FileOutcomes.Count -eq 0)) {
        return (New-CheckGrade -Status 'FAIL' -Covers 'processing not judged' -Detail 'not judged: the files read have no result' -Judged $false)
    }
    $status = $ProcessingStatus
    if ($status -ceq 'PASS' -and $ToolsGoneWithout.Count -gt 0) { $status = 'WARN' }
    if ($status -ceq 'PASS') {
        $details = @(foreach ($kind in @(@('event log', 'event logs: {0}, each record they hold written out'), @('hive', 'hives: {0}, RECmd reported no damage'))) {
            $ofKind = @($FileOutcomes | Where-Object { $_.File.Role -eq $kind[0] }).Count
            if ($ofKind -gt 0) { $kind[1] -f (Format-Count $ofKind) }
        })
        return (New-CheckGrade -Status 'PASS' -Covers ('each file the run read ({0}) went through its tool, none found short or damaged' -f (Format-Count $FileOutcomes.Count)) -Detail ($details -join '; '))
    }
    $counts = @{ PASS = 0; WARN = 0; FAIL = 0 }
    foreach ($outcome in $FileOutcomes) { $counts[$outcome.Status]++ }
    $total = Format-Count $FileOutcomes.Count
    $detail = 'files: {0}, of them PASS: {1}, WARN: {2}, FAIL: {3}' -f $total, (Format-Count $counts['PASS']), (Format-Count $counts['WARN']), (Format-Count $counts['FAIL'])
    if ($ProblemsOfNoFile -gt 0) { $detail += '; problems put to no one file: {0}' -f (Format-Count $ProblemsOfNoFile) }
    if ($ToolsGoneWithout.Count -gt 0) { $detail += '; gone on without {0}, at the analyst''s request' -f ($ToolsGoneWithout -join ', ') }
    if ($status -ceq 'WARN') {
        $covers = '{0} of {1} files read in part or not at all' -f (Format-Count $counts['WARN']), $total
        if ($counts['WARN'] -eq 0) { $covers = 'gone on without {0}' -f ($ToolsGoneWithout -join ', ') }
    } else {
        $covers = 'processing failed on {0} of {1} files' -f (Format-Count $counts['FAIL']), $total
        if ($counts['FAIL'] -eq 0) { $covers = 'processing failed' }
    }
    return (New-CheckGrade -Status $status -Covers $covers -Detail ($detail + '; see Warnings'))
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
        $zipParts = 0
        if ($null -ne $Run.Intake) { $zipParts = @($Run.Intake.ZipParts).Count }
        $looseFilesRead = @(Get-LooseFileRead -FilesToRead $Run.FilesToRead)
        $intakeGrade = Get-IntakeGrade -IntakeCheck $Run.IntakeCheck -ZipParts $zipParts -LooseFilesRead $looseFilesRead.Count
    }
    $processingGrade = Get-ProcessingGrade -ProcessingStatus $Run.ProcessingStatus -FileOutcomes $Run.FileOutcomes `
        -ProblemsOfNoFile $Run.ProcessingProblems.Count -ToolsGoneWithout $Run.ToolsGoneWithout -NotRunCause $notRunCause
    if ($null -eq $Run.IntakeGrade) {
        # Not twice, where an interruption came after this and before the grades.
        $entries = @(Get-StageWarning -Run $Run -IntakeGrade $intakeGrade -ProcessingGrade $processingGrade)
        $held = @($entries | ForEach-Object { '{0}|{1}' -f $_.Item, $_.Value })
        $Run.Warnings = $entries + @($Run.Warnings | Where-Object { $held -cnotcontains ('{0}|{1}' -f $_.Item, $_.Value) })
    }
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

function Get-ReasonKind {
    # A reason without what differs from file to file: its paths, its numbers
    # and a line it quotes last. A path that can hold spaces is found by the
    # script's own words before it, or by the quotes Windows puts round it.
    # Pure.
    param([string]$Reason)
    $kind = $Reason -replace '(?s)[,;] the first: .*$' -replace '(?s)(may be in it|does not know): .*$', '$1: *' -replace '^its log .*?: ', 'its log *: '
    return $kind -replace "'(?:[A-Za-z]:|\\\\)[^']*'", '*' -replace '\S*[\\/]\S*', '*' -replace '[0-9][0-9,]*', '#'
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

function Get-ProcessingFailureRow {
    # What fails Processing, as Group-FileReason takes it. One cause is one
    # failure: what only follows from it is left out here, and is in run.log.
    # EvtxECmd not started: its event logs have that cause, a row each, and
    # not that nothing was written out or counted. A hive not staged: not
    # that its logs were not either. A text not known here is kept. Pure.
    param([hashtable]$Run)
    $follows = '^(?:not read past line 0: |the output file is missing$|console lines that give the number of event logs EvtxECmd read: 0,|' +
        'EvtxECmd''s console does not give its counts |records it holds, not written out: )'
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
            -not ($null -eq $outcome.File.ReadPath -and $_ -clike 'its log *: not read: its hive was not staged')
        })
        foreach ($reason in ($causes + $left)) { @{ Item = 'FAIL: {0}' -f $outcome.File.Role; File = $outcome.File; Path = $outcome.File.InputPath; Reason = $reason } }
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
    foreach ($toolName in $Run.ToolsGoneWithout) {
        $kind = @($ToolTable | Where-Object { $_['Name'] -eq $toolName })[0]['Reads']
        # A hive's logs are not counted, as in the result block.
        $files = @($Run.FilesToRead | Where-Object { $_.Kind -eq $kind -and $_.Role -ne 'hive log' })
        $value = 'not found: its files are not read, at the analyst''s request'
        if ($files.Count -gt 0) { $value += ': {0}' -f $files[0].InputPath }
        if ($files.Count -gt 1) { $value += '; and {0} more, in {1}' -f (Format-Count ($files.Count - 1)), $NotReadFileName }
        ConvertTo-WarningEntry -Item ('WARN: {0}' -f $toolName) -Value $value -Count $files.Count -RestsOn $NotReadFileName -Whole @($files | Select-Object -First 1 | ForEach-Object { $_.InputPath })
    }
    Group-FileReason -NamedIn 'run.log' -Rows @(
        foreach ($outcome in $Run.FileOutcomes) {
            if ($outcome.File.How -eq 'not needed') { continue }   # its tool's entry names it
            foreach ($part in $outcome.PartsRead) { @{ Item = 'WARN: {0}' -f $outcome.File.Role; File = $outcome.File; Path = $outcome.File.InputPath; Reason = $part } }
        }
        foreach ($outcome in $Run.FileOutcomes) {
            foreach ($note in $outcome.Notes) { @{ Item = 'note, {0}' -f $outcome.File.Role; File = $outcome.File; Path = $outcome.File.InputPath; Reason = $note } }
        }
        foreach ($file in $Run.FilesToRead) {
            if ($null -eq $file.ReadPath -or $null -eq $file.Reason -or $file.Decision.Cut) { continue }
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
        foreach ($tool in $ToolTable) {
            if ($Run.KindsInInput -notcontains $tool['Reads']) { ConvertTo-WarningEntry -Item 'not in the input' -Value $tool['Reads'] }
        }
    }
    if ($null -ne $Run.Intake) {
        if ($Run.Intake.RootMembersAbsent.Count -gt 0) {
            ConvertTo-WarningEntry -Item 'no collection recognised' -Value ('it holds part of a Velociraptor collection''s root; not there: {0}' -f ($Run.Intake.RootMembersAbsent -join '; '))
        }
        # A folder that could not be listed is among Processing's problems.
        Group-FileReason -NamedIn $NotReadFileName -Rows @($Run.Intake.NotRead | Where-Object { $Run.Intake.Unlisted -cnotcontains $_.Path } | ForEach-Object {
            @{ Item = 'not read'; File = $null; Path = $_.Path; Reason = $_.Reason }
        })
    }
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
    if (@($Run.Warnings | Where-Object { $_.Item -ceq $entry.Item -and $_.Value -ceq $entry.Value }).Count -eq 0) { $Run.Warnings += $entry }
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

function Get-ResultBlockLine {
    # The result block's lines: the verdict and what it covers, a row a check,
    # the host, the number of entries in the Warnings and the finish. Pure.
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
        if ($null -eq $hostFacts) { $detail = 'not determined: no host facts were read' }
        elseif ($null -eq $hostFacts['Name']) { $detail = 'not determined: {0}' -f $hostFacts['NameReason'] }
        else { $detail = '{0}, from {1}' -f $hostName, $hostFacts['Basis'] }
        if ($null -ne $Run.Intake -and -not $Run.Intake.Recognised) { $detail += '; one host assumed, not checked (the loose fallback)' }
        $rows += @{ Name = 'Host'; Status = 'INFO'; Detail = $detail }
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
    '  Warnings: {0}, Failures: {1}' -f $entries[0], $entries[1]
    '  Finished: {0}{1}' -f (Format-UtcTime $Finished), $duration
    '=' * 79
}

function Write-ConsoleOpening {
    # The frame's opening: what runs, between two rules.
    Write-ConsoleLine ('=' * 79)
    Write-ConsoleLine ('noctuary {0}: read one host''s triage collection with the EZ tools' -f $NoctuaryVersion)
    Write-ConsoleLine ('=' * 79)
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
        if ($Run.StopLine -gt 0) { $stoppedAt += ' (script line {0})' -f $Run.StopLine }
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

function Write-ConsoleEnd {
    # The console's end: where a stopped run stopped, the Warnings, the
    # result block and the run folder. Written to run in any language mode,
    # for a run stopped by it, as all it calls is.
    param([hashtable]$Run, [hashtable]$Outcome, [DateTime]$Finished)
    if ($null -ne $Run.StopCause) {
        Write-ConsoleSection -Title 'Stopped'
        Write-ConsoleField 'Stopped at' $Run.StopStep
        $first = 'Cause'.PadRight($FieldLabelWidth) + ' : '
        foreach ($causeLine in ($Run.StopCause -split "`n")) {
            foreach ($line in (Split-ConsoleText -First $first -Next (' ' * ($FieldLabelWidth + 4)) -Text $causeLine -Whole (Get-PathLine $causeLine))) { Write-ConsoleLine $line }
            $first = ' ' * ($FieldLabelWidth + 4)
        }
    }
    Write-ConsoleSection -Title 'Warnings'
    foreach ($line in (Get-ConsoleWarningLine -Warnings $Run.Warnings)) { Write-ConsoleStatusLine $line }
    # The run's counts come here, just before the result block, from the
    # stage that makes rows, where the run did not stop (ADR 0003).
    Write-ConsoleLine
    foreach ($line in (Get-ResultBlockLine -Run $Run -Outcome $Outcome -Finished $Finished)) { Write-ConsoleStatusLine $line }
    if ($null -ne $Run.Folder) { Write-ConsoleLine ('Run folder: {0}' -f $Run.Folder) }
}

function Complete-Run {
    # The one exit path: removes the working folder, restores the console's
    # QuickEdit, grades the checks where no step has, or the run has stopped,
    # derives the outcome, ends the run log once it is open, ends the
    # console, and returns the exit code for MAIN's exit. A run log that
    # cannot be ended stops the run (a failed write).
    param([hashtable]$Run)
    Remove-WorkingFolder -Run $Run
    Restore-QuickEdit -Run $Run
    $finished = [DateTime]::UtcNow
    $outcome = Get-GradedOutcome -Run $Run
    if ($null -ne $Run.WorkingFolderNotRemoved) { Add-EndingWarning -Run $Run -Item 'working folder' -Value $Run.WorkingFolderNotRemoved }
    if ($null -ne $script:RunLogPath) {
        try {
            Write-RunLogEnd -Run $Run -Outcome $outcome -Finished $finished
        } catch {
            Add-EndingWarning -Run $Run -Item 'run.log' -Value ('could not be ended: {0}' -f (Get-ErrorMessage $_.Exception))
            if ($null -eq $Run.StopCause) {
                $Run.Step = 'ending the run log'
                Set-RunStopped -Run $Run -Cause (Get-ErrorMessage $_.Exception) -ScriptLine $_.InvocationInfo.ScriptLineNumber
                $outcome = Get-GradedOutcome -Run $Run
            }
        }
    }
    Write-ConsoleEnd -Run $Run -Outcome $outcome -Finished $finished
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
#endregion FUNCTIONS: Exit

#region MAIN
# Dot-sourced (Pester): everything above is defined, and nothing below runs.
if ($MyInvocation.InvocationName -eq '.') { return }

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
    Invoke-RunStep 'checking the tables' { Assert-TableShape -ScriptPath $Run.ScriptPath }
    Invoke-RunStep 'reading the command line' { Read-CommandLine -Run $Run -BoundParameters $ScriptBoundParameters }
    Invoke-RunStep 'checking the date window' {
        # A prompted run's was checked as it was answered.
        if (-not $Run.Prompted) { $Run.DateWindow = New-DateWindow -StartText $Run.Arguments['StartUtc'] -EndText $Run.Arguments['EndUtc'] }
    }
    Invoke-RunStep 'checking the index limit' { $Run.IndexLimit = ConvertTo-IndexLimit -Given $Run.Arguments['IndexLimit'] }
    Invoke-RunStep 'checking the tools arguments' { Read-ToolArgument -Run $Run }
    Invoke-RunStep 'compiling the helpers' {
        # A prompted run has compiled one of them already, before its questions.
        $compiledBefore = @($Run.CompiledHelpers | ForEach-Object { $_.Name })
        $Run.CompiledHelpers += Initialize-CompiledHelper -Helpers @($CompiledHelpers | Where-Object { $_['Name'] -notin $compiledBefore })
    }
    Invoke-RunStep 'clearing QuickEdit' {
        # A prompted run's was cleared after its last answer.
        if (-not $Run.Prompted) { Disable-QuickEdit -Run $Run }
    }
    Invoke-RunStep 'checking where the input leads' { Assert-InputLocation -InputPath $Run.InputFullPath }
    Invoke-RunStep 'choosing the output parent' { $Run.OutputParent = Get-OutputParent -Run $Run }
    Invoke-RunStep 'creating the run folder' { $Run.Folder = New-RunFolder -OutputParent $Run.OutputParent -StartUtc $Run.StartUtc }
    Invoke-RunStep 'opening the run log' { Open-RunLog -Path (Join-Path $Run.Folder $RunLogFileName) }
    Invoke-RunStep 'writing the run record' { Write-RunRecord -Run $Run }
    Invoke-RunStep 'recording the helpers' { Write-CompiledHelperRecord -Records $Run.CompiledHelpers }
    Invoke-RunStep 'listing the input' {
        $Run.Intake = Read-InputListing -InputPath $Run.InputFullPath -IndexLimit $Run.IndexLimit
        $Run.NotReadPath = Join-Path $Run.Folder $NotReadFileName
        Write-NotReadFile -Path $Run.NotReadPath -Rows $Run.Intake.NotRead
        Write-IntakeRecord -Intake $Run.Intake -IndexLimit $Run.IndexLimit
    }
    # On a mismatch no step below runs but the grading and the last
    # (Invoke-RunStep), and the run ends FAIL.
    Invoke-RunStep 'checking the input' { Invoke-IntakeCheck -Run $Run }
    # Before the tools: a missing one stops the run before anything is
    # extracted, and only the kinds the input holds need theirs.
    Invoke-RunStep 'choosing the files to read' { Invoke-FileChoice -Run $Run }
    Invoke-RunStep 'finding the tools' { Find-RunTool -Run $Run -KindsInInput $Run.KindsInInput }
    Invoke-RunStep 'staging the files' { Invoke-Staging -Run $Run }
    Invoke-RunStep 'reading the hives' { Invoke-HiveReading -Run $Run }
    Invoke-RunStep 'reading the event logs' { Invoke-EventLogReading -Run $Run }
    Invoke-RunStep 'judging the processing' { Invoke-ProcessingCheck -Run $Run }
    Invoke-RunStep 'stating the host facts' {
        $Run.HostFacts = Get-HostFactSet -Readings $Run.HiveReadings -Records $Run.HiveRecords
        Write-HostFactRecord -HostFacts $Run.HostFacts
    }
    # After every step above that a Warnings entry comes from, 'stating the
    # host facts' among them, since it reads them once;
    # before any output that gives the grades. It runs after a mismatch too.
    Invoke-RunStep 'grading the checks' -EndsRun { Invoke-CheckGrading -Run $Run }
    Invoke-RunStep 'ending the run' -EndsRun { $Run.ExitCode = Complete-Run -Run $Run }
} catch {
    # Every way out of the steps, an unexpected error included, stops the run.
    # A Ctrl+C at a question could arrive here first, as the error of the
    # read it cut short; it is left to the finally, since 'exit' would lose
    # its code. By name, not type, to run in any language mode.
    if ($_.CategoryInfo.Reason -ne 'PipelineStoppedException') {
        Set-RunStopped -Run $Run -Cause (Get-ErrorMessage $_.Exception) -ScriptLine $_.InvocationInfo.ScriptLineNumber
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
