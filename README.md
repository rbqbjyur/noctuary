# noctuary

noctuary is a PowerShell script for the first hour of a live incident. It
takes one Windows host's triage collection, runs Eric Zimmerman's (EZ)
command-line tools over it, and writes a UTC timeline of what happened on the
host: a row for an action, not for each record, with the account behind it,
matches against detection rules, and MITRE ATT&CK techniques.

It does the repetitive part of reading Windows event logs (EVTX) and program
execution artefacts (artifacts) in incident response: joining the records that
belong to one action, working out who was logged on at the time, setting
ordinary noise aside, and sorting what is left by how much it calls for review.
The timeline opens in Timeline Explorer or a spreadsheet, and can also be
written as LibreOffice Calc workbooks (ODS), and as JSON Lines for scripts and
AI agents.

This release reads event logs, Prefetch, BAM, UserAssist, RecentApps, RunMRU,
SRUM, Amcache, the ShimCache and MUICache. Other artefacts follow in later 2.x
releases. noctuary replaces `EvtxAnalyser.bat`, last released as 1.0.6.

![Timeline Explorer with the timeline open, the columns Time (UTC), Criticality, Account, Tactics and Descriptor in view: within 20 seconds localuser creates the account helpdesk2, adds it to security groups, installs a service and creates a scheduled task that runs PowerShell as SYSTEM; the Criticality and Tactics cells are coloured](docs/images/timeline.webp)

## Table of contents

- [What it does](#what-it-does)
- [Install](#install)
- [Usage](#usage)
- [What it reads](#what-it-reads)
- [What a run writes](#what-a-run-writes)
- [Who a row is put down to](#who-a-row-is-put-down-to)
- [Indicators, criticality and noise](#indicators-criticality-and-noise)
- [Opening the output](#opening-the-output)
- [What the output shows](#what-the-output-shows)
- [What it does not do](#what-it-does-not-do)
- [Contributing](#contributing)
- [Licence](#licence)

## What it does

- **Records joined into actions.** A start of Windows seen in System 12, System
  6005 and Security 4608 is one row, and so is a program's start seen in Security
  4688, Sysmon 1, Prefetch and UserAssist. Each row names the artefacts and event
  IDs it rests on. What Windows writes on the way to an action stands on that
  action's row too: the network logon and credential check shortly before a
  Remote Desktop logon have no rows of their own. Where no tie between two
  records is known, or their times lie too far apart, one action can stand as two
  rows: the overview names the kinds with no known tie.
- **An account for each row, and why.** The account the records name; else the
  accounts active on the host at the time; else `not determined`, with the
  reason. The active windows behind this are an output of their own.
- **What else is known of a program.** The row of a program's start can also
  give, by the program's path, the file's SHA-1 and original name from Amcache,
  when it was last modified from the ShimCache, and a friendly name and company
  from MUICache. For a start that only Prefetch shows, SRUM can give, by the
  program's file name alone, the account it ran as.
- **Known bad raised.** Rows are tested against 2,097 detection rules from
  SigmaHQ and Hayabusa and 128 further indicators, and against a list of your
  own for the case. One more rule is shipped and not used: `run.log` names it
  with the reason.
- **Known normal set aside.** Rows that fit a noise rule go to a noise file,
  counted per rule. Nothing is deleted.
- **A repeatable run.** Where the collector logged a SHA-256 for its zip, the
  zip is checked against it, once. `run.log` records the versions and SHA-256
  of the script and the tools, each tool's command line, and the outcome for
  each file read.
- **A run shown full screen.** Each part of the work, the warnings and failures as they
  come, and the result at the end.
- **A verdict on the run, never on the host.** PASS, WARN or FAIL says whether
  the input was verified, and whether a file read was found damaged or read only
  in part. [What the output shows](#what-the-output-shows) says how far each
  check sees.

## Install

Download `noctuary-2.2.0.zip` from the [latest
release](https://github.com/rbqbjyur/noctuary/releases/latest), compare its
SHA-256 with the one in the release notes, unblock it, and unpack it into a
folder of its own:

```powershell
Get-FileHash .\noctuary-2.2.0.zip -Algorithm SHA256
Unblock-File .\noctuary-2.2.0.zip
Expand-Archive .\noctuary-2.2.0.zip
```

Files that still carry the mark of a download are refused, by PowerShell or by
noctuary (exit code 3). For a folder already unpacked:

```powershell
Get-ChildItem .\noctuary-2.2.0 -Recurse -File | Unblock-File
```

Where the execution policy lets no script run (Restricted, the default on Windows
clients), allow it for the open window:

```powershell
Set-ExecutionPolicy -Scope Process RemoteSigned -Force
```

`noctuary.ps1` is the file to start; the others belong beside it. It checks each
against `noctuary-files.sha256` and stops if one is missing or is another
version, so replace the folder as a whole.

### Requirements

- Windows with Windows PowerShell 5.1, in FullLanguage mode. Tested on
  Windows 11. No administrator rights and no modules needed.
- Of [Eric Zimmerman's tools](https://ericzimmerman.github.io/), in the .NET 10
  builds, those the input has files for, on `PATH` or in a folder given with
  `-ToolsFolder`, and the .NET 10 runtime they need. Tested with version
  2026.11.0 of each, and EvtxECmd 2026.12.0:

  | Tool | Reads |
  |---|---|
  | EvtxECmd | event logs |
  | RECmd | the SYSTEM, SOFTWARE and SECURITY hives, `NTUSER.DAT`, `UsrClass.dat` and packaged programs' `User.dat` |
  | AppCompatCacheParser | the ShimCache, in the SYSTEM hive |
  | PECmd | Prefetch files |
  | AmcacheParser | `Amcache.hve` |
  | SrumECmd | the SRUM database |
  | RecentFileCacheParser | `RecentFileCache.bcf` (Windows 7 and Server 2008 R2) |
  | SBECmd | ShellBags, in `NTUSER.DAT` and `UsrClass.dat` |
  | LECmd | shortcut files |
  | JLECmd | Jump Lists |
  | RBCmd | Recycle Bin `$I` files |

- Free space in `%TEMP%` for the files extracted from a zip, or the event logs
  and Recycle Bin `$I` files copied from an extracted collection, and in the output folder for the tools'
  output. Below 5 GiB free on either volume, a run warns.

## Usage

```powershell
# Prompted: asks for the input and an optional date window
.\noctuary.ps1

# A collection, results in a new folder under E:\out
.\noctuary.ps1 D:\cases\WKS-07.zip -OutputPath E:\out

# One week, with case indicators, and JSON Lines beside the CSVs
.\noctuary.ps1 D:\cases\WKS-07.zip -StartUtc 2026-10-01 -EndUtc 2026-10-07 `
    -IndicatorPath D:\cases\iocs.txt -JsonLines
```

| Parameter | Meaning |
|---|---|
| `-InputPath` | The collection or files to read (see [What it reads](#what-it-reads)). The only one that can be given by position. |
| `-OutputPath` | Where the run folder is created. Default: the current directory, then the script's folder, then `%TEMP%`, passing over one that is inside the input or the Windows folder. |
| `-StartUtc`, `-EndUtc` | The date window, both ends included: `yyyy-MM-dd`, `yyyy-MM-dd HH:mm` or `yyyy-MM-dd HH:mm:ss`, UTC. A time not known to be UTC is kept from 12 hours before the start to 14 hours after the end, with a caveat. These are shown whole where any part of them is inside: a scheduled task's run, the run of a PowerShell script block whose stop is logged, a Remote Desktop logon or reconnect up to the end of its connection, a network logon up to its logoff, a process up to its exit, a PowerShell engine up to the last error it logged, a use from SRUM, and refused logons or repeated routine actions told as one action. Any of the first six that began before the start, with no end (for an engine, no error) in the records noctuary reads, is not shown. |
| `-ToolsFolder` | A folder holding the tools, used instead of `PATH`. |
| `-IndicatorPath` | Case indicators: a UTF-8 text file, one literal value per line (a file name, an address, an account, a file's SHA-1). A file is found by its SHA-1 only where Amcache holds one (see [What the output shows](#what-the-output-shows)). `#` starts a comment line. |
| `-Ods` | Also write the outputs as two workbooks for LibreOffice Calc (see [Opening the output](#opening-the-output)). |
| `-JsonLines` | Also write each output as JSON Lines. |
| `-NoCsv` | Write no CSV of the outputs; needs `-Ods` or `-JsonLines`. `not-read.csv` is still written. |
| `-LineMode` | Show the run as lines that scroll, not full screen (see [How a run is shown](#how-a-run-is-shown)). |
| `-WithoutTool` | Go on without missing tools, by name (`'PECmd,SrumECmd'`). Their files are not read, and the run is WARN at best. |
| `-SkipIntakeCheck` | Do not hash the collection. The run is labelled not verified, and is WARN at best. |
| `-IndexLimit` | The most files and folders indexed in an input that is no collection. Default: 100,000. |

`Get-Help .\noctuary.ps1 -Full` has the details. A run given any parameter other
than `-Ods`, `-JsonLines`, `-NoCsv` and `-LineMode` never prompts, so it can be
scripted; a script gives `-LineMode` too, or a run in a visible window waits at its
end.

The last question of a prompted run:

![Console: noctuary 2.2.0 asks for the end of the date window, answered with 2026-12-23 12:05:36; above, the input, a Velociraptor collection's zip, and the start already given; below, the parts of the work, from Start and input, running, to Outputs, waiting](docs/images/prompts.webp)

| Exit code | Result | Meaning |
|---|---|---|
| 0 | PASS | The input matched its collector's hash, and no file the run read was found short or damaged. |
| 1 | WARN | The input could not be verified, a file was read in part, or a tool was gone without. |
| 2 | FAIL | The zip does not match its collector's hash (nothing is analysed), a tool failed or reported an error, or a file's records were not all read. |
| 3 | STOPPED | The run was refused or did not finish. The reason is on the screen, and in `run.log` once the run folder exists. |

The last frame of a run:

![Console: the last frame: the input and the date window; no failures and six warnings; 72 timeline rows, 26 of them with an indicator match, by criticality; the noise file's one row; the examined host's name, release, role, time zone, domain and addresses on the left; on the right RESULT: PASS (exit code 0), the Intake and Processing checks each PASS; then the run folder and how to leave](docs/images/end-of-run.webp)

### How a run is shown

A run takes the whole window, from its first question where it asks any. It shows its
settings, the examined host, a row for each part of the work, what the collection holds,
and the failures and warnings as they come, but never timeline rows. Ctrl+C stops the
run.

![Console, animated: noctuary is started and asks for the input and the date window; then each part of the work goes from waiting to done, the running one with its time and, where the work can be counted, a bar, while the examined host's facts appear beside it; the last frame has the six warnings, 72 timeline rows by criticality, and RESULT: PASS (exit code 0)](docs/images/demo.webp)

A prompted run in Windows Terminal. The start, the wait after each answer and the work
are shown at four times their speed.

The host's name, release, role, time zone, domain and addresses come once the registry
hives are read. From 120 columns on they stand left of the work. In a narrower window
they stand below it; one that is also low has room for the name alone. What each rests
on is in `run.log`. Once the rows are attributed, the three accounts with the most days
with a logon in the last 30 days come under them, whatever the date window.

The last frame has the result and the counts. It stays until you press `q` or Ctrl+C,
also from an open shell. The terminal is then as it was before the run, and the result
is in `run.log`.

The window needs 80 columns and 24 rows. A smaller one shows a notice: the run goes on,
but a question waits until the window is large enough. `NO_COLOR` turns the colours off.

With `-LineMode`, a run is shown in line mode, as lines that scroll. So it is where its
input or output is redirected, where nobody can see its window (a scheduled task), and
where the console takes no VT sequences. `run.log` says which it was, and why.

### Run times

One run each on a Windows 11 virtual machine, to give an idea of the time:

| Collection | Zip | Files read | Records read | Timeline rows | Time |
|---|---|---|---|---|---|
| Workstation | 374 MiB | 837 | 32,438 | 5,455 | 3 min 15 s |
| Server | 378 MiB | 45 | 338,187 | 28,520 | 4 min 33 s |

## What it reads

One host per run, in one of these forms:

- **A Velociraptor offline collection**, whatever artefact made it
  (`Windows.Triage.Targets` with `_SANS_Triage`, `Windows.Triage.Latro`, one of
  your own): the zip, the folder of a split zip's parts, or the extracted folder
  (WARN at best). Keep the collector's `.log` beside the zip, under the same name:
  it holds the SHA-256 the zip is checked against. Files taken from a shadow copy
  are not read; `not-read.csv` names those that would be on the live volume.
- **The zip of [latro](https://github.com/rbqbjyur/latro)'s `collector.ps1`**, from Live
  Response: the zip, the folder of its zip parts, or the extracted folder (WARN at
  best), with its `.log` beside the zip as above. It lacks what the running host held
  open, the SYSTEM, SOFTWARE and SECURITY hives among them. Put those you fetch beside
  the zip and give the folder: they are read, and the run is WARN, since the log's hash
  does not cover them. `not-read.csv` names each file not collected, with latro's own
  record of it.
- **KAPE's target output** (`--tdest`), as release 1.3.0.2 writes it: the
  folder with KAPE's copy log beside the drive folders. KAPE leaves out a file
  whose content it has stored already, and names it in its skip log: noctuary
  reads such a file from the one stored in its place, and `run.log` names both.
  KAPE records no SHA-256 of its output, so the run is WARN at best. A zip KAPE
  made (`--zip`) is refused, since Windows PowerShell 5.1 cannot read its
  Deflate64: extract it and give the folder. Files from shadow copies are not
  read; `not-read.csv` names them.
- **Anything else**, as loose files: a folder, a zip or a single file. Event
  logs and hives are recognised by file name, with no collector's record behind
  them, and are taken as one host's. Such a run is WARN at best. A virtual disk
  (`.vhd`, `.vhdx`) is not opened, and `not-read.csv` says so.

From these it reads:

- event logs (`.evtx`), for 293 events: logons and logoffs, Remote Desktop,
  Kerberos, account and group changes, processes, services, scheduled tasks,
  PowerShell, WMI, WinRM, SMB shares, Windows Filtering Platform connections,
  Defender, AppLocker, Sysmon, software installation, starts, stops and sleep,
  clock changes, and cleared logs, among others. In a collection, these are the
  logs in `Windows\System32\winevt\Logs`, and in the same folder under
  `Windows.old`; those whose file name shows a log that none of these events
  is written to are not read. Among loose files, any `.evtx`;
- records EvtxECmd recovers from an event log's unused space, marked as
  recovered;
- Prefetch files, for the start of a program: up to eight run times each;
- BAM, in the SYSTEM hive, for a program that was running, and the account it ran
  as;
- UserAssist and RecentApps, in each user's `NTUSER.DAT`, for a launch asked for
  in the shell;
- RunMRU, in the same hives, for the commands opened from the Run box;
- SRUM, for a program or an app that was used in a period, with the bytes sent
  and received by a program it names by its path; and for the account a program
  ran as, by its file name;
- `Amcache.hve`, the ShimCache and MUICache, for what they add to the rows of
  program starts, runs, uses and launches;
- these three and `RecentFileCache.bcf`, for the programs that no other row names:
  a row for each file Amcache recorded, or for those of one folder recorded at once,
  and the rest in the programs output;
- the SOFTWARE hive, each user's `NTUSER.DAT` and the Startup folders, for the autostart
  entries: the `Run` keys and their like, Winlogon, Active Setup, logon scripts and Group
  Policy's scripts. Services and scheduled tasks are not among them. Their starts are
  read from the event log Shell-Core/Operational;
- the SYSTEM, SOFTWARE and SECURITY hives, with their transaction logs, for the
  host's name, domain, release, role, time zone and last recorded addresses.

What lies below `Windows.old` is read as well, and the host's facts come from the
current installation alone.

`not-read.csv` lists files that were to be read and were not, and what could not
be listed, with the reason. The overview counts the files this release does not
read. It names those another Eric Zimmerman tool reads, by kind and with that
tool: NTFS files such as `$MFT` and `$J`, browser history, Windows Timeline and
User Access Logging. The rest are one number, a log with none of these events and an event
log from any other folder of a collection among them.

## What a run writes

A new folder, `noctuary_<yyyyMMddTHHmmss>Z`:

| File | Content |
|---|---|
| `<host>_timeline.csv` | The timeline, sorted by UTC time |
| `<host>_noise.csv` | The rows a noise rule dropped, with the rule |
| `<host>_accounts.csv` | When each account was active, and when the host was running |
| `<host>_accounts-noise.csv` | The active windows set aside as noise |
| `<host>_programs.csv` | Programs that no row names, from Amcache, the ShimCache, MUICache and `RecentFileCache.bcf` |
| `<host>_autostart.csv` | What starts a program at a start of Windows, a logon or a logoff, without what a clean install of Windows has |
| `<host>_autostart-noise.csv` | The entries a clean install has, and the `desktop.ini` of the Startup folders |
| `<host>_overview.csv` | Warnings, counts, matched rules and their authors, other hosts seen, host facts, the accounts that used the host, what was searched, knowledge gaps |
| `<host>_noctuary.ods`, `<host>_noise.ods` | With `-Ods`: the same outputs as two workbooks, the noise files in the second |
| `values\` | Each value of Details over 1,000 characters, such as a script block, whole in a text file of its own; the row names the file |
| `run.log` | What ran, on what, and the outcome for each file |
| `not-read.csv` | Files that were to be read and were not, and why |
| `case-indicators.txt` | A copy of the case indicators, where given |
| `native\` | The tools' own output, as they wrote it; of event logs, the records of the event IDs noctuary reads |
| `filters\` | The batch file RECmd was given |

The overview, opened in Timeline Explorer:

![Timeline Explorer with the overview open, the columns Section, Item, Value and Count in view: the run's Warnings, the number of timeline rows by criticality, then the indicators that matched, the highest level first, each with its first and last time and its number of rows](docs/images/overview.webp)

The timeline's columns:

| Column | Holds |
|---|---|
| Time (UTC) | The row's time, which the rows are sorted by. One not known to be UTC has no `Z`, and a caveat. One written before the host's clock was set back by an hour or more has a caveat where its event log's order shows it. |
| Time (host local) | The same time in the host's time zone |
| Criticality | `1 critical` to `5 informational`, or `6 not stated` |
| Host | The host; for an action between hosts, `source > destination` |
| Account | The account the action is put down to |
| Attribution | `definitive`, `most likely (reason)`, `active window (W12)` or `not determined (reason)` |
| Tactics | ATT&CK tactics, first the one the action serves (inferred from the record where ATT&CK lists a technique under several); `not told` first where the record does not show which, `not stated` where it is not known |
| Descriptor | What happened, in one phrase. A program is named by its file name, or by its whole path where the folder is part of what matched; Details have the path. |
| Details | The values that matter, one per line |
| Techniques | ATT&CK techniques, strongest first |
| Indicator match | The rules, indicators or case indicators that matched |
| Caveats | What to bear in mind when reading this row |
| Time label | The tool and column the time was read from |
| Source | The artefacts the row rests on, such as `Security.evtx [4624]` |

With `-JsonLines`, each row also gives the place of every record behind it: the
file under `native\` and the line in it.

The programs output has a line for each program, those with an indicator match
first, by criticality:

| Column | Holds |
|---|---|
| Program | Its path. The ShimCache can also hold a folder, a name alone or, as `SIGN.MEDIA=` and a number, a file on a removable, optical or mapped network drive. |
| Criticality | `1 critical` where a case indicator matched, the level of the indicator where one on the file's name did, else `6 not stated` |
| Indicator match | The case indicators and indicators that matched |
| Host | The examined host |
| Account | The user in whose hive MUICache names it |
| Named by | The artefacts that name it |
| SHA-1, Size | From Amcache |
| File modified (UTC) | From the ShimCache |
| Caveats | By when the file was there, and what else to bear in mind |
| Source | As in the timeline |

The autostart entries output has a line for each entry, those with an indicator match
first, by criticality. Its noise file has one column more, the noise rule:

| Column | Holds |
|---|---|
| Name | The registry value's name, Active Setup's component, a policy script's key or the file's name |
| Command | What it starts, as the hive holds it; of a shortcut its target and arguments |
| Criticality | The level of the strongest match, else `6 not stated` |
| Indicator match | The case indicators and indicators that matched. A match says what Windows is set to start, not that it started |
| Techniques | Where an indicator of medium or higher matched: what the entry is if its program is hostile |
| Host | The examined host |
| Account | The user whose hive or folder holds it, `Default profile`, or `not determined` for an entry of the machine. Who set it is not recorded |
| Place | The key or the folder |
| Starts at | Whose logon, or what else, starts it |
| Switched off | In Task Manager or Settings, and since when |
| Starts on record | How many of its starts the log Shell-Core/Operational has. `none logged` does not show that it did not start; `not logged for this place` is a place the log does not cover. A log that was not read, or only in part, is said as that |
| First start on record (UTC), Last start on record (UTC) | When they began |
| Key last written (UTC) | The last write of the whole key, which can be for another of its values |
| File created (UTC) | Of a file in a Startup folder |
| Caveats | What to bear in mind when reading this line |
| Source | As in the timeline |

## Who a row is put down to

The aim is the account a responder would hold responsible, in this order:

1. The account the action's own records name as acting, including one on another host.
   The record of a PowerShell engine's start names none: its row has the account of its
   console's or listener's record, where that record stands on the row. Attribution
   reads `definitive`.
2. Otherwise, every account with an active window at that time. A window opens
   at a logon, unlock, reconnect or resume, and closes at a lock, disconnect,
   sleep, logoff or shutdown; a resume by a timer after which the host slept again
   opens none. Attribution names the windows, which are rows in the accounts output.
3. Otherwise `not determined`, with the reason.

- A finished installation is put down to the user in the header of the installer's
  record. Where the header holds one of Windows' own accounts, or none, it is
  `not determined`, as a failed installation and a software update are.
- A resume by a timer is `not determined`, and so is one that a task of Windows' own
  asked for. Where the host went into hibernation within 10 s of a timer's wake, the
  two are one row.
- A scheduled task's run is put down to whoever created or last changed the task, where
  the logs hold that change. It is never put down to the account it ran as, nor to one
  that asked for the run to be stopped. A task that did not start is put down to whoever
  created or last changed it where a record of that change names them, else it is
  `not determined`. A change that only TaskScheduler 140 shows, and the runs after it,
  are put down to the user it names, `most likely`, where the task's next run was as
  another account; else the change is `not determined`.
- A service's start, or a start that timed out, is put down to whoever installed the
  service, where the logs hold the System 7045 of that installation; the two are tied
  by the service's names. It is `not determined` where no record of the installation
  is tied to it, where the start type was changed in between, or where the order
  cannot be told.
- A program that a task or the service manager starts (Security 4688, Sysmon 1) is put
  down as the task's run or the service's start is, never to the account it ran as,
  and so is what it starts itself in the same logon session. The task is tied by the
  process ID in TaskScheduler 200, or in 129 for a `taskhostw.exe`, whose own starts
  count only until another task has run in it; the service by the command line in System
  7045, or by the program's path where no command line is recorded, which a caveat says.
- A start by an autostart entry in a user's own hive is put down to that user, though who
  set the entry is not recorded, which Details say. One by an entry of the machine, or by
  one that can be either's, is `not determined`. What the program starts itself goes the
  same way.
- Where a start's Security 4688 names two accounts, the row is put down to the person
  who had the program run as the other: its Subject; the one who gave the credentials
  (runas), by the logon's 4624; the account its parent ran as; or, in the session of a
  network logon (SSH, WMI, PsExec), the account that logged on. The row cites that
  record. A caveat says where who gave the other account's password is not recorded. A
  start that Sysmon alone recorded is put down to its parent's account, else its own.
- The row of a process's exit whose start is not recorded is put down to the account
  its own record names (Security 4689, Sysmon 5): as a rule the one the process ran
  as, not shown to be who ended it.
- A command opened from the Run box is put down to the user whose hive holds it, and
  is `not determined` where the input does not show whose that is.
- A launch asked for in the shell is put down to the user whose hive holds it.
  One of Microsoft Edge's or Teams' app ID within four minutes of the profile's
  creation is `not determined`, where the hive still shows when that was: clean
  installs hold one there that nobody need have asked for. A start that Prefetch
  alone shows and a program BAM shows running go by active window: neither says who
  started the program. The account a program ran as is given in Details (`Runs as`).
  Where BAM gives it, only that account's active windows count, and the row is
  `not determined` where it had none at that time.
- The exception is a start that Prefetch alone shows of Windows' own LogonUI.exe,
  MpCmdRun.exe or WmiPrvSE.exe: it is `not determined`, since Windows runs them
  under its own accounts as a rule. They are told by path: the host's Windows
  folder, and for MpCmdRun.exe Defender's folders.
- A row whose records name none but Windows' own accounts, such as a start that SRUM
  says ran as SYSTEM, is `not determined`, not put down to whoever was logged on.
- A use that SRUM counts is put down to the user SRUM names, also where a task or a
  service ran the program as that user and nothing ties the use to that run. One by
  Windows' own accounts, or where SRUM names none, is `not determined`. So is one of
  Windows' own `taskhostw.exe`, which scheduled tasks run in, and one of its
  `cleanmgr.exe`, which the person or a clean-up task can have started, unless the
  user's hive holds a launch of it in the period.
- An action from another host whose records name no account is `not determined`,
  not put down to whoever was logged on locally.
- An account's lockout is `not determined` where its record names SYSTEM, under the
  computer's name, as it does where Windows locked the account after refused logons.
- What Windows may have done by itself, such as an antimalware scan or a change of
  a Defender value that is no setting, is `not determined`.
- Windows' own accounts (SYSTEM, the service accounts) are named only where a
  record names them.

An active window is what the logs show of an account being logged on and
unlocked. It does not show that the account's owner acted. Its start or end may
not be recorded, and it can run through a lock where locks were not audited: the
row's caveats and the overview say so. A network logon opens one too, such as a
share held open for hours: a caveat says for which accounts nothing else shows one
then (`only a network logon shown active for CORP\anna and 2 more`). So does a logon
that `runas`, another account's program or an elevation prompt made, with which
nobody signed in (`only credentials given for a program shown active for CORP\bob`).

Refused logons that follow one another are one action, with a row at the first and one
at the last and their number on both, as long as the address, account, logon type and
reason stay the same. Attempts for other accounts in between do not end it. A pause of an hour, a
successful logon from that address, or a stop or start of the host begins a new
one. A password spray is one action too: at least 5 accounts tried from one address
with one logon type, no more than 5 minutes from one attempt to the next, and
none of them as often as there are accounts. It gives the accounts tried and how
many got in; one that was let in from there before the spray is not counted as
got in. A slower spray keeps an action for each account. A logon that
succeeds after refused ones from its address says so on its own row: how many
were for its account, by name alone, since that account last logged on from there,
and how many for other accounts.
With a date window, an action any part of which is inside keeps all its refused
logons and says how many of them are in the window.

Network logons of another host's computer account that are alike in everything but the
time are told the same way: a row at the first and one at the last, with their number
and the longest session. Account, address, authentication package, level, indicator
matches and caveats are the same for all of them. A pause of an hour, or a stop or
start of the host, begins a new one. A logon that differs, or whose session lasted
over an hour, keeps a row of its own. A name that ends in `$` is not enough: a
record has to show the account as a computer's, or a service ticket to have been
issued for it, which a managed service account can give too.

So are failed security intelligence updates of one error and one source (a pause of six
hours begins a new one), failures to open a share on another host, by share, reason
and status, and the error reports `WUDFVerifierFailure` of the same parameters.

## Indicators, criticality and noise

- An indicator match marks a row and can raise its criticality. It is a lead,
  not proof. The overview names each matched rule with its author.
- Criticality rates how far a row calls for review: the action's own level or
  that of its strongest match, whichever is higher.
- A row that matches a case indicator is critical, and is never dropped as
  noise.
- Where a record leaves out a field that rules need, such as the command line
  in Security 4688, the row says that they could not be tested.
- A program's name or path is tested on Prefetch, BAM, UserAssist, RecentApps and
  SRUM too. Any file can bear a name, so such a match says less than one on an event.
- Noise rules drop known ordinary forms of an action, such as SYSTEM's service
  logons, never an account as a whole. Some rest on knowledge that is not yet
  confirmed: a run's Warnings say how many rows that concerns. A program that
  Windows starts as a matter of course goes there where Prefetch and BAM, or SRUM,
  alone show it; so would an intruder's start of that same program.
- The runs of scheduled tasks that clean installs of the host's Windows release have,
  with the action they have there, go to the noise file too, failed and ended ones among
  them. Where that release is not known or its clean installs were not read, those of
  any release that was go there. A run stays where:
  - it has an indicator match;
  - the last the logs show of the task before the run is its creation, or a change that
    Security 4698 or 4702 puts down to an account not Windows' own, or TaskScheduler
    140 to a user as most likely. Any other change that only a 140 shows does not keep
    the run;
  - the order of the run and the task's changes cannot be told;
  - somebody asked for the run to be stopped.

  The records do not say who started a run, or with what arguments: one that an intruder
  asked for looks the same.

What noctuary knows of these artefacts (what they mean, how they join, what is
normal) is fixed for each release. `run.log` names its version, and the overview
lists the gaps a run met.

## Opening the output

**Timeline Explorer.** The release has an optional plugin that types the times
and colours the Tactics and Criticality cells. Put `TLEFileNoctuary.dll` in
Timeline Explorer's `Plugins` folder and the `.layout` files in
`Layouts\Default`. The date format `yyyy-MM-dd HH:mm:ss.fffffff K` shows a
time's full fraction and its `Z`. A time that is `not determined` shows as an
empty cell. Without the plugin the CSVs open as generic ones. Timeline Explorer
does not open a CSV that holds only its header, which is what an output with no
rows is.

**LibreOffice Calc.** With `-Ods`, `<host>_noctuary.ods` holds the overview, the
timeline, the accounts output, the programs output, the files output and the autostart
entries output, a sheet each, and `<host>_noise.ods` the three noise files. Times are
date-time cells and every other value but the overview's counts is text, so no cell is
evaluated as a formula. The Tactics and Criticality cells of the timeline have the
colours below.

- A row shows up to four lines of its Details; the cell holds them all. Sorting
  a sheet leaves the row heights where they were.
- The name of a long value's file is a link to it. The link holds as long as the
  workbook and `values\` stay in one folder.
- A time shows five digits of its seconds' fraction, cut, not rounded. The
  filter's list shows it without fraction and `Z`. A time not known to be UTC
  stays text, and sorts after all others.
- A tab is four spaces, and the characters U+FFFE and U+FFFF, which no ODS file
  can hold, are U+FFFD.
- An output with more rows than Calc opens on a sheet (1,048,576, the header
  among them) goes on in further sheets, `Timeline (2)` and on.

**Another spreadsheet.** Import the CSV as UTF-8 with every column as text: a cell
that starts with `=` would otherwise be evaluated as a formula.

**A script or an agent.** Use the JSON Lines form, which holds each value's
characters exactly. A value of Details over 1,000 characters is not in it: the
entry gives its length and the file in `values\` that holds it. The CSV writes control characters as visible symbols (U+2400 to U+241F)
and line breaks in Details as CR LF.

### Colours

The plugin's layouts fill two cells of a row, for the timeline and the noise
file; the ODS form does so for the timeline alone. The Tactics colour is that of
the first tactic in the cell.

![Criticality cells: 1 critical, 2 high, 3 medium and 4 low from a strong to a very pale red, 5 informational white, 6 not stated grey](docs/images/colours-criticality.svg)

![Tactics cells: Reconnaissance, Resource Development and Initial Access in blues; Execution, Persistence, Privilege Escalation, Stealth and Defense Impairment in oranges, each paler than the last; Credential Access yellow; Discovery and Collection in greens; Lateral Movement and Command and Control in purples; Exfiltration and Impact in pinks; not told and not stated grey](docs/images/colours-tactics.svg)

## What the output shows

- **A verified run** read the zip its collector's log describes. The check is
  as good as that log, and says nothing of how the collection was made. An
  extracted collection or loose files are never reported as verified.
- **Event logs that pass** had every record they hold read by EvtxECmd: noctuary
  counts the records in each file itself and compares. EvtxECmd writes out those
  of the event IDs noctuary reads and counts the rest.
- **Hives that pass** are ones RECmd reported no damage in. A hive has no
  checksum over its keys and values, so damage RECmd does not notice is not
  seen.
- **Prefetch files that pass** are ones PECmd read with no error and whose ends are
  there. An Amcache hive that passes is one AmcacheParser reported no damage in. A SRUM
  database that passes is one for which SrumECmd reported no lost row in the tables
  noctuary reads. A Prefetch file that is zeros throughout is reported in Warnings as
  not read, and changes no verdict unless the run read no other file.
- **Shortcut files, Jump Lists and Recycle Bin `$I` files that pass** are ones whose
  tool reported no error. LECmd, JLECmd and RBCmd say nothing of some damage, so an
  automatic Jump List passes only where its size, its streams and its entries agree,
  and a `$I` file only where its size is that of its path or the 544 bytes that every
  one of an earlier Windows has. What still passes: a shortcut with zeros in its last
  block of extra data, a Jump List damaged so that it shows no entry or only in a part
  of a shortcut it holds, and a `$I` file with zeros in its size or time or, at 544
  bytes, in a part of its path.
- **A Prefetch run or a BAM value** shows that a program ran, not who started it
  or with what command line. A launch in UserAssist or RecentApps shows that it
  was asked for in that user's shell, bar the two apps
  [above](#who-a-row-is-put-down-to), not that it started. What Amcache, the ShimCache and
  MUICache add is matched by path alone, and does not show that the file there is
  the one that ran.
- **A command from the Run box** (RunMRU) shows that it was opened there, not that a
  program started, and is tied to no start. A user's key is one row, at its last write,
  which dates the newest command alone; opening that same command again does not change
  it. Details list the others, the last opened first, as opened at or before that time.
  Where MRUList and the values do not agree, no command has the time as its own, and a
  caveat says why. Each command is tested, the earlier ones too, against your case
  indicators, the indicators that a command line or a program's path can meet by itself,
  and two for Run box commands alone. A match says that the command was opened; one by
  an indicator on a program's start reads `if it started`. Where a command other than
  the one the time belongs to meets an indicator, the row has the match all the same,
  and a caveat names the command. That none matches shows little: the program's own
  command line can hold more than was typed. A date window goes by the row's time, so
  the earlier commands are kept or left out with the newest.
- **A scheduled task's run** has a row at its start and one at its end, where the logs
  hold the end. They are one action, counted once, with the same Details; each names the
  time of the other. Where no end is recorded there is the first row alone, which does not
  show that the task still ran.
- **A Remote Desktop logon or reconnect** has the same two rows where a record tells by
  when its connection had ended. It had ended by the last row's time, so the length on
  them is the longest it can have been.
- **A use from SRUM** shows that a program or an app was used in a period, not when it
  started or how many times. SRUM writes about once an hour and as Windows shuts down. A
  use has a row at the first of those times and, where there were more, one at the last.
  It lasts until SRUM writes without the program or Windows starts; a start of Windows from before the System log's first
  record is not known. The program can have been closed and opened again in between, and
  two uses of one program do not show that it was closed between them. The row says from
  when on the program can have been in use, when SRUM last wrote the use, and in how
  many of its writings. With a date window, a use is kept whole where any part of it is
  inside. Where another record shows that program running in the period, by its path
  and, where it gives one, its account, the use is on that run's row instead. A
  scheduled task's run of that path takes a use too, one recorded once and under the
  account that the run names, Windows' own among them, where no start, exit or
  Prefetch run takes it and that account's hive holds no launch of it in the period. A
  program that SRUM's application timeline alone names is known by its file name, with
  no folder.
- **A file recorded in Amcache** is a row where no other row names the program. It
  shows that the file was there at some time up to the row's time, not that it ran
  and not when it came. Windows writes many entries at once: a row whose entry was
  written with 20 or more others within a second says so. Of such entries, the files of
  one folder in Program Files, Program Files (x86) or the Windows folder are one row,
  `93 files in c:\program files (x86)\contoso were recorded in Amcache`, with their
  paths in Details. A file elsewhere, in the Windows folder's `Temp`, or with an
  indicator match, has its own. The SHA-1s of the files on such a row are in
  AmcacheParser's CSV in `native\`, by the places JSON Lines gives under `Records`.
- **A line of the programs output** shows as little: that a file of that path was there,
  by the time given where one is known. A program that Amcache, the ShimCache, MUICache
  or `RecentFileCache.bcf` names and a row names too, wherever in the row's records, is
  counted in `run.log` and has no line. The date window does not limit this output: its
  lines have no time. A program that only a row outside the window names is in neither
  the timeline nor this output, unless a case indicator matches it by a value that no
  row left has: then it is a line, whose caveat says so. A row that names a program by
  its file name alone does not take its line away; the line says so. Neither does a
  run of a file at the same path in the other installation, the current one or that
  of `Windows.old`, nor a row that names a short (8.3) path: the line gives the time
  of the first such run, use or launch on the timeline, else of the first in the noise
  file, else of the first outside the date window, or says that the short path can be
  this file. A ShimCache entry `SIGN.MEDIA=<number> <file>` holds no drive letter: its
  line gives each path on a drive other than Windows' that a row, Amcache, the
  ShimCache or MUICache names and that can be this file. Whether it is the same file is
  not known. A line matches an indicator where the file has the name of a tool made for
  attack, such as `mimikatz.exe`, or of the service program of PsExec or a tool like it.
  The match says that such a file was there, not that it ran or that a service was
  installed. For a `PSEXESVC.exe` that the ShimCache names on a share, a caveat says that
  its modified time is most likely when PsExec was used against the host in the path.
  That no such line is there does not show that PsExec was not used.
- **A .dll or .sys file** in Amcache, the ShimCache, MUICache or `RecentFileCache.bcf`
  has no row and no line, unless a case indicator matches it. Nor has a packaged app
  that the ShimCache names by its folder (`...\<package>\Application`): the entry names
  no file.
- **A SHA-1 from Amcache** is on a row only where Amcache holds one for its
  program's path and records the file's size, up to 30 MiB: Amcache hashes no
  more than that of a file. A SHA-1 given as a case indicator is compared, as any
  other, with each whole value of a row and the last part of a path, so it also
  matches a file named by it, but never a hash inside a longer value, such as
  Sysmon's `Hashes`. No match does not show that the file was not there. What
  Amcache holds of a larger file is the SHA-1 of its first 31,457,280 bytes: the
  file's own row or line gives it as that, and a case indicator matches it there.
- **A log cut short** by the collector is reported where the collector recorded
  the file's size or the log itself shows it. Where neither does, a cut can go
  unseen.
- **No match does not mean clean.** noctuary gives the host no verdict. Logs
  that were not enabled, had rolled over or were not collected leave no rows.
  The overview gives one time span for each folder of logs, and names those that
  start or end more than a day inside it; logs that gave no row, failed or have
  no readable first or last time are not in it. It also names the kinds of
  record that many rules need and the input held none of.
- **Not hashed:** noctuary's own output, and an input that no collector's log
  vouches for. Hash them as you would any evidence you hand on.

## What it does not do

- Collect, or read a live system. Collect first, then run it on the result.
- Read artefacts other than those [above](#what-it-reads): no MFT, USN journal
  or browser history in this release.
- Test programs that only the ShimCache, MUICache or `RecentFileCache.bcf` names
  against its rules on a program's start. Case indicators and the indicators on a
  file's name alone are tested on them.
- Build a super-timeline. It holds the actions it knows, not every record: a
  Remote Desktop logon that only the Remote Desktop logs show has no row.
- Correct a wrong clock on the host.
- Read more than one host in a run. Loose files from several hosts would be
  taken as one host's; a difference between the host names it finds is a
  warning.
- Put the terminal back where its process is killed: a shell that is still open can
  be left on the full-screen view.
- Update the tools or EvtxECmd's maps, or open network connections of its own.
  It starts the tools with their error reporting turned off.

## Contributing

Questions and bug reports go in [GitHub
issues](https://github.com/rbqbjyur/noctuary/issues); pull requests are welcome.
Please leave case data out of both.

- `noctuary.ps1` holds the help, the parameters, MAIN and what a run needs to start
  and to end. The other functions are in `modules\`, nine modules with a folder
  each, and the C# is in `src\`.
  Events, joins, descriptors and noise rules are tables in
  `noctuary-knowledge.ps1`, each with its fields described above it. The registry
  values RECmd reads are entries of `RECmd-registry-values.reb`, its fields described
  at its top.
- A clone lacks two files that a run needs: `noctuary-helpers.dll`, built from
  `src\`, and `noctuary-files.sha256`, the list a run checks its files against.
  `build\Build-Helpers.ps1` makes both, with the .NET SDK that `global.json` names:
  run it once, and again after each change in `src\`. After a change to any other
  file a run loads, `build\Write-FileList.ps1` makes the list again.
- A file added to a module's folder is loaded once the module's `.psm1` names it.
- The reasons behind the design are in [docs/adr](docs/adr), and the terms in
  [GLOSSARY.md](GLOSSARY.md).
- The Timeline Explorer plugin is built by `timeline-explorer/build.sh`.

## Licence

[0BSD](LICENSE) (Zero-Clause BSD). Copyright (C) 2024-2026 by outis.
Use it for anything, with no attribution required; provided as is,
with no warranty.

The detection rules, the ATT&CK names and the plugin's third-party code keep
their own licences: [THIRD-PARTY-NOTICES.txt](THIRD-PARTY-NOTICES.txt).
