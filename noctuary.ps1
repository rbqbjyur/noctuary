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

    The script is one of several files, kept in one folder. modules\ holds
    most of its code, a folder a module, and in it a file a part of the
    work. The knowledge file,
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
    $ShellStartArguments does not list is closed. An interruption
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
    # stand in $CommandLineParameters; a Pester test checks the two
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

#region START
# What a run needs before the module Common can be loaded, and what MAIN alone
# calls as the run ends. All else is in the modules (ADR 0007).

# noctuary's files beside this one, in its own folder. The modules,
# modules\<Module>\<Module>.psm1, each with its part files beside it. The C#
# source, src\<X>.cs. The knowledge file: the knowledge tables,
# '$Name = <literal>' statements and comments. The rules file: indicators and
# detection rules, data. The file list names each, and this script, with its
# SHA-256. It is made when the files are put together for a release or a test,
# or in a clone (build\Write-FileList.ps1), and is in no commit.
#region FILES
$FileListName = 'noctuary-files.sha256'
# In the order they are loaded: one uses those before it alone.
$ModuleNames = @('Common', 'Knowledge', 'Display', 'Collection', 'Tools', 'Host', 'Rows', 'Signs', 'Outputs')
$KnowledgeFileName = 'noctuary-knowledge.ps1'
# What a run says of a file it cannot use.
$FilesBelongTogether = "noctuary's files belong together:`nreplace all of them together"
# The rules file's name, and its format's number (Read-RulesFile).
$RulesFile = @{ Name = 'noctuary-rules.json'; Format = 1 }
#endregion FILES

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

# How long a run whose .NET call a Ctrl+C ended waits for PowerShell's own stop.
$StopWaitSeconds = 5
$ClosingLine = 'The run is over. Close this window or press Ctrl+C to finish.'
# The display, once Common is loaded: its own variable then stands here.
$DisplayShown = $null

# The one helper a run needs to end, so that its source stands here: a row of
# $CompiledHelpers (modules\Common\CompiledHelpers.ps1), which MAIN adds it to.
$ConsoleWindowHelper = @{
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

# The functions of the next part stand in the module Common too, text for text,
# as do the settings above that it has: a module does not see this script's own.
# A Pester test holds each pair equal.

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

function Get-FileSha256 {
    param([string]$Path)
    return (Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash.ToLowerInvariant()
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

function ConvertTo-OneLineText {
    # Text from evidence on one line: each control character bar a tab
    # written as its control picture (U+2400 plus its code). Pure.
    param([string]$Text)
    $characters = foreach ($character in $Text.ToCharArray()) {
        if ([int]$character -lt 0x20 -and [int]$character -ne 9) { [char](0x2400 + [int]$character) } else { $character }
    }
    return (-join $characters)
}

function Test-RunOwnsConsole {
    # Whether the run reads and writes powershell.exe's own console: neither
    # redirected, and not another host's (the ISE, a runspace).
    return ($Host.Name -eq 'ConsoleHost' -and -not [Console]::IsInputRedirected -and -not [Console]::IsOutputRedirected)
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

# These stand here alone.

function Assert-FullLanguageMode {
    # Throws unless PowerShell runs in FullLanguage mode, which the script's
    # .NET calls and the compiled helpers need (ADR 0007). Written
    # to run in any language mode: it reads one property and throws.
    $languageMode = $ExecutionContext.SessionState.LanguageMode
    if ("$languageMode" -ne 'FullLanguage') {
        throw ("PowerShell runs in {0} mode;`nnoctuary runs only in FullLanguage mode" -f $languageMode)
    }
}

function Read-FileList {
    # The file list, checked: @{ Sha256 = the list's own; Sha256Of = each
    # file's name to its SHA-256, in the list's order }. Its form is what
    # sha256sum writes, a file a line, a slash in a name. Throws unless it
    # names -ScriptSha256 for this script, the knowledge file, the rules file,
    # each module's own file and one of C# source; the others are checked
    # before each is used.
    param([string]$Folder, [string]$ScriptSha256)
    # A file in a folder that is no module's is refused, not passed over.
    $form = '\A(?<sha256>[0-9a-f]{64})  (?<name>(modules/(' + ($ModuleNames -join '|') + ')/)?[A-Za-z0-9-]+\.(psm1|ps1|json)|src/[A-Za-z0-9]+\.cs)\z'
    try {
        $list = Read-FileContent -Path (Join-Path $Folder $FileListName)
        $sha256Of = [ordered]@{}
        $lineNumber = 0
        foreach ($line in (($list.Text -replace '\n\z', '') -split '\n')) {
            $lineNumber++
            if ($line -cnotmatch $form -or $sha256Of.Contains($Matches['name'])) {
                throw ('line {0} could not be read' -f $lineNumber)
            }
            $sha256Of[$Matches['name']] = $Matches['sha256']
        }
        $needed = @('noctuary.ps1', $KnowledgeFileName, $RulesFile['Name']) + @($ModuleNames | ForEach-Object { 'modules/{0}/{0}.psm1' -f $_ })
        foreach ($name in $needed) {
            if (-not $sha256Of.Contains($name)) { throw ('it does not name {0}' -f $name) }
        }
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

function Test-InternetMark {
    # Whether Windows has marked a file as from the internet, or as from a
    # site not trusted: the two zones whose scripts PowerShell refuses under
    # RemoteSigned and asks about under Unrestricted. A volume that keeps no
    # marks answers with an error, as a file with none does.
    param([string]$Path)
    try {
        $mark = @(Get-Content -LiteralPath $Path -Stream 'Zone.Identifier' -ErrorAction Stop)
    } catch {
        return $false
    }
    return @($mark -match '^\s*ZoneId\s*=\s*[34]\s*$').Count -gt 0
}

function Assert-LoadedFile {
    # Throws unless a file that PowerShell is to load by its path can be used:
    # the file list names it, it is there, its SHA-256 is the file list's, and
    # it has no mark of the internet. -What: the file in a few words.
    param([string]$Folder, [string]$Name, [hashtable]$List, [string]$What)
    $path = Join-Path $Folder $Name
    $advice = $FilesBelongTogether
    try {
        if (-not $List.Sha256Of.Contains($Name)) { throw 'the file list does not name it' }
        $null = Read-FileContent -Path $path -Sha256 $List.Sha256Of[$Name]
        if (Test-InternetMark -Path $path) {
            $advice = "unblock the archive before it is unpacked,`nor every file of this folder (Unblock-File)"
            throw 'it is marked as from the internet'
        }
    } catch {
        throw ("{0} cannot be used:`n{1}`nfile: {2}`nfolder: {3}`n{4}" -f $What, (Get-ErrorMessage $_.Exception), $Name, $Folder, $advice)
    }
}

function Assert-ModuleFile {
    # Assert-LoadedFile for every file of a module: those the file list names,
    # then those the module's own file loads, which it does whether or not the
    # list names them. That file's line 'foreach ($part in ...' says which; one
    # without it is refused, as a part with no name.
    param([string]$Folder, [string]$Module, [hashtable]$List)
    $names = @($List.Sha256Of.Keys -clike "modules/$Module/*")
    foreach ($name in $names) { Assert-LoadedFile -Folder $Folder -Name $name -List $List -What 'a file of functions' }
    $own = Read-FileContent -Path (Join-Path $Folder "modules/$Module/$Module.psm1")
    $parts = [regex]::Match($own.Text, "(?m)^foreach \(\`$part in '([^)]*)'\) \{").Groups[1].Value
    foreach ($part in ($parts -split "', '")) {
        $name = "modules/$Module/$part.ps1"
        if ($name -cnotin $names) { Assert-LoadedFile -Folder $Folder -Name $name -List $List -What 'a file of functions' }
    }
}

function Get-ModulePath {
    # A module's own file, as Import-Module takes a path with a bracket in it.
    param([string]$Folder, [string]$Module)
    return [WildcardPattern]::Escape((Join-Path $Folder ('modules/{0}/{0}.psm1' -f $Module)))
}

function Remove-LoadedModule {
    # Takes the modules of this folder out of the shell: as a run ends, and as
    # one starts, where a run cut short left some, since Import-Module gives a
    # module already there as it was, whatever its files are now.
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '',
        Justification = 'Takes out the run''s own modules; there is nothing to confirm.')]
    param([string]$Folder)
    $own = (Join-Path $Folder 'modules') + [System.IO.Path]::DirectorySeparatorChar
    Get-Module | Where-Object { $_.Path -and $_.Path.StartsWith($own, [StringComparison]::OrdinalIgnoreCase) } | Remove-Module -Force -ErrorAction SilentlyContinue
}

function Write-EarlyEnd {
    # The console's end of a run that stopped before Common was loaded, in the
    # lines Common's Write-ConsoleEnd has for it (a Pester test compares them).
    # Written to run in any language mode.
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSAvoidUsingWriteHost', '',
        Justification = 'The console lines are the host''s by design, never the pipeline''s.')]
    param([string]$Step, [string]$Cause, $StartedUtc)
    Write-Host ''
    Write-Host ('-' * 79)
    Write-Host 'Stopped'
    Write-Host ('Stopped at     : ' + $Step)
    $first = 'Cause          : '
    foreach ($causeLine in ($Cause -split "`n")) {
        Split-ConsoleText -First $first -Next (' ' * 18) -Text $causeLine -Whole (Get-PathLine $causeLine) | ForEach-Object { Write-Host $_ }
        $first = ' ' * 18
    }
    Write-Host ''
    Write-Host ('-' * 79)
    Write-Host 'Warnings'
    Write-Host '  none'
    Write-Host ''
    Write-Host ('=' * 79)
    $verdict = @(Split-ConsoleText -First '  ' -Next '    ' -Text ('RESULT: STOPPED - stopped while {0}, no run folder made' -f $Step) -Last '(exit code 3)')
    if ($env:NO_COLOR) {
        Write-Host $verdict[0]
    } else {
        Write-Host '  RESULT: ' -NoNewline
        Write-Host 'STOPPED' -NoNewline -ForegroundColor 'Red'
        Write-Host ($verdict[0] -replace '^  RESULT: STOPPED', '')
    }
    $verdict | Select-Object -Skip 1 | ForEach-Object { Write-Host $_ }
    Write-Host '    |-Intake     : NOT RUN: the run stopped before it'
    Write-Host '    |-Processing : NOT RUN: the run stopped before its end'
    Write-Host '  Warnings: none, Failures: none'
    $finished = [DateTime]::UtcNow
    $duration = ''
    if ($null -ne $StartedUtc) {
        $elapsed = $finished - $StartedUtc
        $duration = ', after {0}:{1:00}:{2:00}' -f ($elapsed.Days * 24 + $elapsed.Hours), $elapsed.Minutes, $elapsed.Seconds
    }
    Write-Host ('  Finished: {0}{1}' -f $finished.ToString("yyyy-MM-dd'T'HH:mm:ss'Z'", [Globalization.CultureInfo]::InvariantCulture), $duration)
    Write-Host ('=' * 79)
}

function Get-ConsoleWindowType {
    # The class of $ConsoleWindowHelper, compiled here where a run ended before
    # it compiled its helpers. In the namespace the module Common gives it, so
    # that it is compiled once.
    $name = (Get-CompiledHelperNamespace -Sources $ConsoleWindowHelper['Source']) + '.ConsoleWindow'
    if ($null -eq ($name -as [type])) {
        Add-Type -TypeDefinition $ConsoleWindowHelper['Source'].Replace('HELPER_NAMESPACE', $name.Substring(0, $name.LastIndexOf('.'))) -Language CSharp -ErrorAction Stop
    }
    return ($name -as [type])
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
    $console = Get-ConsoleWindowType
    return ($console::CountProcesses() -eq 1 -and $console::IsVisible())
}

function Wait-ClosingPrompt {
    # Once the run is over: waits on the display's last frame, where it is
    # shown; else holds the window open, where it would close with the run,
    # until a Ctrl+C; every other key is read and ignored. Ctrl+C is read
    # as a key here, so that it does not stop the script and the exit code
    # stays the run's own (-ExitCode). Never throws, and changes no outcome.
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSAvoidUsingWriteHost', '',
        Justification = 'The console lines are the host''s by design, never the pipeline''s.')]
    param([string]$ScriptPath, [int]$ExitCode)
    $stoppedHere = $true
    try {
        $leftLastFrame = $false
        if ($null -ne $script:DisplayShown) { $leftLastFrame = Wait-LastFrame }
        if (-not $leftLastFrame -and (Test-WindowClosesWithRun -ScriptPath $ScriptPath)) {
            $treatedAsInputBefore = [Console]::TreatControlCAsInput
            [Console]::TreatControlCAsInput = $true
            try {
                Write-Host $ClosingLine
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
#endregion START

#region MAIN
# Dot-sourced (Pester): everything above, every module's part files and the
# knowledge tables are defined, all in one scope, and nothing below runs.
if ($MyInvocation.InvocationName -eq '.') {
    $FileList = Read-FileList -Folder $PSScriptRoot -ScriptSha256 (Get-FileSha256 -Path $PSCommandPath)
    $CompiledHelpers = @($ConsoleWindowHelper)
    $ModuleNames | ForEach-Object { Assert-ModuleFile -Folder $PSScriptRoot -Module $_ -List $FileList }
    foreach ($functionFile in @($ModuleNames | ForEach-Object { $FileList.Sha256Of.Keys -like "modules/$_/*.ps1" })) { . (Join-Path $PSScriptRoot $functionFile) }
    $CompiledHelpers += Read-SourceFile -Folder $PSScriptRoot
    # Not Invoke-KnowledgeFileReading, which sets the script's tables: a test
    # that dot-sources this in a scope of its own has them there.
    $KnowledgeTables = Read-ScriptFile -Folder $PSScriptRoot -Name $KnowledgeFileName -What 'the knowledge file'
    . $KnowledgeTables
    foreach ($handHeld in $HandHeldTables.GetEnumerator()) {
        Set-Variable -Name $handHeld.Key -Value ([object[]]((Get-Variable -Name $handHeld.Key -ValueOnly) + $handHeld.Value))
    }
    return
}

# The caller's, for run.log, and cleared for the run, before its first command: a
# variable of this script's own scope hides the caller's from every command it
# calls and leaves the caller's session as it was. Each module does the same.
# A caller may have none, which its strict mode makes an error.
try { $CallerDefaults = $PSDefaultParameterValues } catch { $CallerDefaults = $null }
$PSDefaultParameterValues = @{}
$ErrorActionPreference = 'Stop'
# The run's own preferences, whatever the caller bound: a common parameter,
# typed or supplied by the caller's $PSDefaultParameterValues, is taken
# (Read-CommandLine), so it must change nothing the script calls. Each module
# sets the same for itself.
$VerbosePreference = 'SilentlyContinue'
$DebugPreference = 'SilentlyContinue'
$WarningPreference = 'Continue'
$InformationPreference = 'SilentlyContinue'
Set-StrictMode -Version 2.0

# Read here: inside a step's script block, $PSBoundParameters would be
# the block's own.
$ScriptBoundParameters = $PSBoundParameters
$Run = $null          # the run's state, once Common is loaded (New-RunState)
$StartedUtc = $null
$ExitCode = $null     # the run's exit code, once it has one
$EarlyStep = 'starting'
try {
    # Up to the import of Common, a step calls nothing that is not in this
    # file; nor does the end of a run that stops at one of them.
    $EarlyStep = 'checking the language mode'
    Assert-FullLanguageMode
    $EarlyStep = 'reading the clock'
    $StartedUtc = [DateTime]::UtcNow
    $EarlyStep = 'hashing the script'
    $ScriptSha256 = Get-FileSha256 -Path $PSCommandPath
    $EarlyStep = 'reading the file list'
    $OwnFiles = Read-FileList -Folder $PSScriptRoot -ScriptSha256 $ScriptSha256
    $EarlyStep = 'reading the functions'
    Remove-LoadedModule -Folder $PSScriptRoot
    Assert-ModuleFile -Folder $PSScriptRoot -Module 'Common' -List $OwnFiles
    # Each import stands here, not in a step: a step's script block has a scope
    # of its own.
    $Modules = @(Import-Module -Name (Get-ModulePath -Folder $PSScriptRoot -Module 'Common') -Scope Local -DisableNameChecking -PassThru)
    $Run = New-RunState -ScriptPath $PSCommandPath -StartUtc $StartedUtc -ScriptSha256 $ScriptSha256
    Invoke-RunStep 'reading the functions' {
        foreach ($module in $ModuleNames) { if ($module -ne 'Common') { Assert-ModuleFile -Folder $PSScriptRoot -Module $module -List $OwnFiles } }
        Set-FileList -List $OwnFiles
        Add-CompiledHelper -Helpers (@($ConsoleWindowHelper) + @(Read-SourceFile -Folder $PSScriptRoot))
    }
    foreach ($module in $ModuleNames) {
        if ($module -ne 'Common') { $Modules += Import-Module -Name (Get-ModulePath -Folder $PSScriptRoot -Module $module) -Scope Local -DisableNameChecking -PassThru }
    }
    Invoke-RunStep 'reading the knowledge file' { Invoke-KnowledgeFileReading -Folder $PSScriptRoot }
    Invoke-RunStep 'reading the rules file' { Invoke-RulesFileReading -Run $Run }
    Invoke-RunStep 'checking the tables' {
        Assert-TableShape -Modules $Modules -LeftOut (@(Get-KnowledgeTableName) + $RulesFileTables)
        Assert-TableReference
    }
    Invoke-RunStep 'reading the command line' { Read-CommandLine -Run $Run -BoundParameters $ScriptBoundParameters -CallerDefaults $CallerDefaults }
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
    if ($null -eq $Run) {
        if ($_.CategoryInfo.Reason -ne 'PipelineStoppedException') {
            Write-EarlyEnd -Step $EarlyStep -Cause (Get-ErrorMessage $_.Exception) -StartedUtc $StartedUtc
            $ExitCode = 3
        }
    } elseif ($null -ne $Run.Progress.Stop -and $Run.Progress.Stop.IsCancellationRequested) {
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
    if ($null -eq $Run) {
        if ($null -eq $ExitCode) {
            Set-InterruptedExitCode -ExitCode 3 -ScriptPath $PSCommandPath
            Write-EarlyEnd -Step $EarlyStep -Cause 'the run was interrupted (Ctrl+C, or its host stopping it)' -StartedUtc $StartedUtc
            Wait-ClosingPrompt -ScriptPath $PSCommandPath -ExitCode 3
            exit 3
        }
    } elseif ($null -eq $Run.ExitCode) {
        Set-InterruptedExitCode -ExitCode 3 -ScriptPath $PSCommandPath
        $Run.ExitCode = Complete-UnendedRun -Run $Run
        Wait-ClosingPrompt -ScriptPath $PSCommandPath -ExitCode $Run.ExitCode
        Remove-LoadedModule -Folder $PSScriptRoot
        exit $Run.ExitCode
    }
}

# Every other run's exit. 'exit' at script scope, not [Environment]::Exit:
# under 'powershell.exe -File' it becomes the process's exit code, it works
# in every language mode, and it never closes the shell of someone who ran
# the script from a prompt.
if ($null -ne $Run) { $ExitCode = $Run.ExitCode }
Wait-ClosingPrompt -ScriptPath $PSCommandPath -ExitCode $ExitCode
if ($null -ne $Run) { Remove-LoadedModule -Folder $PSScriptRoot }
exit $ExitCode
#endregion MAIN
