# Changelog

All notable changes to this project are documented here. The format follows
[Keep a Changelog 1.1.0](https://keepachangelog.com/en/1.1.0/) and the project
uses [Semantic Versioning](https://semver.org/). Dates are UTC.

Versions up to 1.0.x are the EVTX-only batch script `EvtxAnalyser.bat`. From
2.0.0 the tool is noctuary, the PowerShell script `noctuary.ps1`.

## Unreleased

### Added
- The files and folders a user opened are on the timeline, from the shortcuts in the
  Recent folders and the automatic Jump Lists. One row stands for what a user's
  records say of one path within a second, put down to the user whose profile holds
  them. The records do not tell an opening from a saving, a closing, a creation or a
  restoring, and the row says so.
  - A shortcut has a row at its first time and one at its last. The first can have
    been another file of the name, and has a caveat.
  - A file most likely saved as a new one is a row of its own kind.
  - The Descriptor has the file's name, and where it lies when that is a share, another
    volume or another user's profile. Details have the full path, the volume, how often
    it was noted at least, the program of the Jump List and the file's own times and
    size.
  - A caveat names the time at which a file or folder of the same path had been sent to
    the Recycle Bin before.
  - The Warnings name each setting in a user's registry, or for every user, that keeps
    such records from being made.
- Pages of Settings, Control Panel items, web addresses and other apps' addresses that
  a user opened are rows, from the shortcuts in Recent and the automatic Jump Lists. A
  shortcut and a list's entry of one opening are one row. A shortcut with a first and a
  last opening gives a row at each, both times in Details. A row says that Windows was
  asked to open the address, not that a page was reached or a setting changed. It is
  put down to the user whose profile holds the record. Edge's first page in a new
  profile is `not determined`, and so is a snip handed back to its app with no snip
  before it. A Bing search most likely typed in Start has its words in Details. A new
  noise rule takes two addresses the Xbox Game Bar opens in ordinary use.
- The folders a user browsed, from the ShellBags in `UsrClass.dat` and `NTUSER.DAT`:
  one row for those at one drive, host, site, device or profile with no pause over 5
  minutes, put down to the user whose hives they are. The Descriptor names the folder,
  or how many there were and the folder they have in common; Details list each with its
  time and say which was opened for the first time. Browsing on the Windows volume
  alone goes to noise, unless an indicator matches. The times that an upgrade of Windows
  wrote are left out, for which RECmd is asked for two more values. The overview counts
  the entries that make no row, by why.
- Items sent to the Recycle Bin, by its `$I` files (RBCmd), are on the timeline: a row
  for each at the time its record holds, `<name> was sent to the Recycle Bin`. Items of
  one user and one folder, each at most a second after the one before, are one row,
  `<n> items from <folder> were sent to the Recycle Bin`. Details give each one's
  original path and size. The row is put down to the account whose Recycle Bin holds
  the record, and is informational unless a case indicator matches.
- Shortcut files outside the Recent folders, as on a desktop, in a Start menu or on the
  taskbar, make a row each, when the file was created there: `Shortcut <name> was made,
  which points to <program> with the arguments <arguments>`. Details have the whole
  paths, the working directory, the profile, and the time the shortcut was last modified
  where it is another; where that is the earlier one, the shortcut is a copy and Details
  say so. A row is informational and `not determined`, since the records do not show who
  or what made the shortcut. All of them go to the noise file by one new noise rule,
  unless a case indicator matches or the shortcut is in a Startup folder. One in the
  Default profile makes no row and is counted.
- Documents in Office, from what Office keeps in a user's profile, each row put down to
  the user whose profile holds the record:
  - `<name> was opened or saved in <application>`, from the File MRU lists, and `... in
    an Office application` from Office's own folder of shortcuts. Details say, where a
    record tells, whether it was most likely opened or saved. Windows' own shortcut and
    Jump List entries of that act are on the same row, and a new file's row names the
    application.
  - `<name> was closed in Word`, from Word's Reading Locations.
  - `Editing was enabled for <name>` and `Content, such as macros, was enabled for
    <name>`, from TrustRecords, at the level low. Neither shows that a macro ran.
- The autostart entries output, `<host>_autostart`: what starts a program at a start of
  Windows, a logon or a logoff, off the timeline, whatever the date window. From the
  registry: `Run`, `RunOnce`, `RunOnceEx` and `Policies\Explorer\Run`, their 32-bit
  copies, Winlogon's `Shell`, `Userinit` and `VMApplet`, Active Setup, a user's `Load`,
  `Run` and logon script, and Group Policy's scripts; and the files in the Startup
  folders.
  - A line gives the name, the command, the place, whose logon starts it, whether it is
    switched off and since when, and when its key was last written, which can be for
    another value of the key. Who set an entry is not recorded.
  - An entry that a clean install of the host's Windows release has, by its place, name
    and whole command, goes to `<host>_autostart-noise`, and so does a Startup folder's
    `desktop.ini`. The programs such entries name are not checked.
  - Of the indicators, those on a command line or a program's path and those on a
    registry value's data are tested on the other entries of the registry, but not on a
    user's `Load` and logon script or a policy's scripts. One of medium or higher gives
    the entry its ATT&CK technique. Case indicators are tested on every
    entry, and a match keeps an ordinary one out of the noise file.
  - Services and scheduled tasks are not in it.
  - It says how many starts of an entry are on record, and when the first and the last
    began; for an entry with none, `none logged`; and where the log was not read, or only
    in part, that.
- Starts of autostart entries are on the timeline, from Shell-Core/Operational 9707,
  9708, 62408 and 62409. The log covers `Run`, `RunOnce`, the machine's
  `Policies\Explorer\Run` and Active Setup, and names no entry.
  - A program's start (Security 4688, Sysmon 1) that an entry caused, by the process ID,
    names the entry in its Details. So does the one run of the program that Prefetch has
    between the two records of the entry's start, as most likely. Any other start of an
    entry is a row, `An autostart entry ran: <command>`.
  - The entry is found by the key that was read and the end of its command, which is
    what the log keeps of it, so it is the most likely one. Where two entries have that
    end, the row names both; where none read has it, it says so.
  - An entry whose program did not run is a row of its own kind.
  - A start by an entry that a clean install has goes to the noise file, unless an
    indicator matches or the program that ran is not known to be the one it names, on the
    same drive.
  - A start by an entry in a user's own hive is put down to that user, with `Who set the
    entry: not recorded` in Details; any other is `not determined`. It is so as `most
    likely (reason)` where the program's run is tied to the entry's start as most likely,
    or where the log does not show whether the user's key was read or the machine's.
- A file of a Startup folder that the collector's record says it could not collect is
  named in the Warnings and in `not-read.csv`.
- The files output, `<host>_files`: the files, folders and addresses that a record
  names with no time of its own and no row names, a line for each item of a user. It is
  a CSV, JSON Lines with `-JsonLines`, and a sheet `Files` of the results workbook with
  `-Ods`. Case indicators are tested on it, and a date window does not limit it.
- Web pages in the custom Jump Lists of Chrome, Edge and Internet Explorer are lines of
  it, each with its list's own heading. A page under `Recently closed` was open in that
  browser profile and was closed by the latest time given; one under `Most visited`,
  `Top sites` or `Frequent` shows no visit.
- What the users' hives list of files and folders (OpenSavePidlMRU,
  LastVisitedPidlMRU, TypedPaths, WordWheelQuery, RecentDocs). Each list dates its last
  entry alone.
  - A file chosen in a program's Open or Save dialog is in the row of its shortcut made
    within a second, `Chosen in a dialog of: <program>` in its Details, else a row of
    its own: `<name> was chosen in a program's Open or Save dialog by <program>`, or
    `was named as a new file`, most likely. The lists of packaged programs, as Windows
    11's Notepad, are read too. Earlier choices are lines of the files output.
  - The last path a user entered in File Explorer's address bar and the last term
    searched for there are a row each, with the older ones in Details.
  - A value of RecentDocs is named in the row of its shortcut, `In RecentDocs`. One
    whose shortcut is gone or names another item now is a line of the files output.

### Changed
- On a Windows build between two listed releases, such as a preview build, a time that
  is UTC on both releases counts as UTC, where every such time was of unknown zone. The
  release's line in the overview names the two and says that UTC is expected there. Such
  a host gets its clock steps, its uses by SRUM end at each start of Windows, and more
  of its rows have an account. Builds older or newer than every listed release are as
  before, as are the noise rules, which ask for a listed release.
- A scheduled task's run has a row at its start and one at its end, where its end is
  recorded: `Scheduled task X started as Y, ended <time> (2 min 29 s)` and `Scheduled
  task X ended, started <time> (2 min 29 s)`. The two differ in time and Descriptor alone.
  A date window shows the one inside it, and the first where it lies between them.
  In JSON Lines each has `Row`, `first` or `last`, and `Other row`, the other's time.
- So have a Remote Desktop logon or reconnect whose end is recorded, refused logons told
  as one action, and a use that SRUM recorded more than once:
  - `Account X logged on remotely by Remote Desktop (logon type 10) from Y, ended by
    <time> (at most 1 h 31 min)` and `Remote Desktop connection of X from Y had ended by
    this time, connected since <time> (at most 1 h 31 min)`.
  - `First of 82 refused network logons (logon type 3) for X, from Y, until <time>` and
    `Last of 82 ..., since <time>`, in place of `82 logons from the network were refused
    ..., until <time>`. A password spray reads `20 accounts tried from Y, 1 got in, first
    of 96 refused logons, until <time>`, and `last of ..., since <time>`.
  - `X was in use by this time, last recorded <time> (over 3 h)` and `X was last recorded
    in use, first recorded <time> (over 3 h)`. The one row of before said `in use from`
    its first record, which is not when the use began. How many times SRUM recorded it
    is in Details, `Times recorded`.
- Network logons of another host's computer account that follow one another, alike in
  everything but the time, are one action: `First of 232 network logons by PC2$
  from 10.0.0.30, until <time>` and `Last of 232 ..., since
  <time>`, in place of a row for each. The account, address, authentication package,
  level, matches and caveats are the same for all of them. A pause of an hour, a start
  or stop of Windows, and the clock set back to before the last one begin a new one. A
  logon that differs, or whose session lasted over an hour, keeps its own row. A name
  that ends in `$` is not enough: a record has to show the account as a computer's, or a
  service ticket to have been issued for it, which a managed service account can give
  too. Details give the number, the first and the last, and the longest session. JSON
  Lines has them in a new key, `Repeats`, and every record in `Records`. With a date
  window the action is whole, and says how many of its logons are in the window. The
  overview counts each logon.
- So are three more kinds that follow one another, which are put down to nobody and have
  no session: failed security intelligence updates of one error and one source
  (Defender 2001; a pause of six hours begins a new one), failures to open a share
  on another host by share, reason and status (SMBClient 31010; an hour), and the error
  reports `WUDFVerifierFailure` of the same parameters (Windows Error Reporting 1001; an
  hour). `First of 18 failed security intelligence updates: The operation timed out,
  until <time>`. An update or a share that failed for another reason, a report of
  another failure code, and one with a match or a caveat of its own, is not in the run,
  and does not end it. Nor is one, of the logons too, whose record has no value where it
  has to be the same, such as a report whose text does not show where its parameters
  end. Details give the parameters that a run's reports share. A report can have several
  records, and counts once, at its first; all of them are in `Records`.
- These lengths count the time the host slept. None is given where the clock was set
  forward by a minute or more in between for another reason, or was changed over a stop
  of Windows, since the time that passed cannot be told then.
- A date window keeps a use that SRUM last recorded in the minute before it, since SRUM
  rounds its time down to the minute, and one first recorded up to 65 minutes after it
  where nothing in the input tells what the use came after.
- The console, the display and the overview count actions in place of rows, an action
  with two rows once, and say how many rows they are on: `640 actions in 655 rows`. The
  overview's items read `actions on the timeline`, `actions at level high` and so on, and
  a new one counts the actions whose end is not recorded.
- A case indicator that is a domain, a host's name or a host's address also matches a
  web address by its host: `example.org` is met by `https://example.org/a` and by
  `https://www.example.org/`. Before, only the whole address or its last part matched.
- A case indicator that is a domain also matches the hosts in it where a field holds a
  host's name alone: a DNS query (Sysmon 22), the other host of a connection, a logon or
  a refused one. The domain of the examined network, given as an indicator, so raises
  every row that names one of its hosts in full.
- A finished installation (MsiInstaller 11707, or a 1033 with status 0) is put down
  to the user in the header of its record, in place of `not determined`. With one of
  Windows' own accounts there, or none, it is as before, and so are a failed
  installation and a software update.
- A WinRM client's session or failed request (WinRM 6, 142, 161) is put down to the
  user in the header of its record, with a caveat that this shows whose program asked,
  in place of the accounts active then or `not determined`. With any other account
  there it is as before.
- A start of Windows' own LogonUI.exe, MpCmdRun.exe or WmiPrvSE.exe that Prefetch
  alone shows is `not determined`, in place of the accounts active then: Windows
  runs these under its own accounts as a rule, and who set the start off is not
  recorded. A program of the same name in another folder is as before.
- noctuary's functions are PowerShell modules, `modules\`, which PowerShell loads by
  their paths. Each file is still checked against the file list first.
- A run stops, with exit code 3, where one of those files is marked as from the
  internet, whatever the execution policy: the message names the file. Unblock the
  downloaded archive before unpacking it, or every file of the folder
  (`Unblock-File`).
- noctuary's C# comes as one DLL, `noctuary-helpers.dll`, in place of the source in
  `src\`: a run loads it and no longer starts the C# compiler. Built again from the
  source with the SDK `global.json` names, it has the same SHA-256. A clone builds it
  with `build\Build-Helpers.ps1`, which makes the file list too.
- `run.log` names the DLL and its SHA-256 (`Helpers file`), in place of each helper
  compiled (`Helper`).
- The registry values RECmd is asked for are in a file of their own,
  `RECmd-registry-values.reb`, checked against the file list like the others. A run
  copies it into `filters\`, so the batch file there now has comments; what it
  asks for is the same.
- A second run in one PowerShell window stops, with exit code 3, where the first was
  another build's: the message says to open a new window.
- The logoff of a network logon (4634, logon type 3) stands on the row of its logon,
  matched by logon ID in the same boot, in place of a row of its own. Details give
  its time and the longest the logon can have lasted: `Logon session ended by`. A
  logoff whose logon is not in the input keeps its row.
- A date window keeps a network logon that began before it and whose logoff is in it
  or after it.
- `Connection ended` on the row of a Remote Desktop logon or reconnect reads
  `Connection ended by`: the logoff that gives the time can be written minutes after
  the connection ended. Where that time is after the date window, the caveat says that
  the connection may have ended after it, no longer that it did.
- A wake by a timer is `not determined`, in place of the accounts active then, and
  so is a wake that a task of Windows' own asked for, whose reason names the task.
  Where the host went into hibernation within 10 s of a timer's wake, the two are
  one row, `The host passed from sleep into hibernation`, `not determined`. Where
  it went back to sleep within 10 s, both rows are `not determined`. Neither opens
  an active window, so the accounts output no longer has windows of a few seconds
  for them.
- A resume no longer shows `Sleep start time` or `Sleep duration: 0` where its
  record gives the wake's own time as the sleep's.
- A process's exit (Security 4689, Sysmon 5) stands on the row of its start, in place
  of a row of its own. Details give its time (`Exited`) and now its exit code. An exit
  whose start is not in the input keeps its row.
- A program's start (Security 4688, Sysmon 1) that a scheduled task or the service
  manager made is put down as the task's run or the service's start is: to whoever
  created or last changed the task, or installed the service, else `not determined`.
  It was put down to the account the program ran as, often the computer's. What such a
  program starts itself, in the same logon session, is put down the same way. A caveat
  says where a service is tied by the program's path alone. `run.log` counts them
  (`start by a task or a service`).
- A `taskhostw.exe` that a scheduled task's run started, which Task Scheduler 129 tells,
  is put down as that run is. What it starts itself is too, until another task has run
  in it.
- An account of an Active Directory domain has one form of its name throughout,
  `CORP\anna`. Windows writes the domain by its DNS name at a Kerberos logon and by its
  short name elsewhere, so one person's rows stood under `CORP.EXAMPLE\anna`,
  `corp\anna` and `anna@CORP.EXAMPLE`. The two names are tied by the domain's SID, from
  the host's SECURITY hive or the records (inferred), and `run.log` lists them (`Domain
  names`). Without a tie, and for a refused logon, the name is as the record has it.
  Details keep the record's own (`Account in the record`), and a case indicator is met
  in either form. To filter for such an account, use the short name.
- A program's start whose Security 4688 names two accounts is put down to the person who
  had it run as the other: the 4688's Subject, the one who gave the credentials (runas),
  the account its parent ran as, or, in a network logon's session, the account that
  logged on. Most went by active window. A caveat says where who gave the password is
  not recorded. A start that Sysmon alone recorded is put down to its parent's account
  (`ParentUser`), else its own, Windows' own accounts included; it went by active window
  or was `not determined`. `run.log` counts both (`start by an account a record names`).
- A date window keeps a process that started before it and exited in it or after it.
- The row of an exit whose start is not in the input is put down to the account its own
  record names (Security 4689, Sysmon 5), `definitive`, Windows' own accounts included,
  as a start by 4688 is. It went by active window, or was `not determined`. Only one
  whose record names nobody still goes by active window.
- A scheduled task's update that Windows writes with its creation (a TaskScheduler 140
  at the creation or at most 10 seconds after it) stands on the row of the creation, in
  place of a row of its own that read `not determined`. Details give the account the
  140 names as `User given (via task update)`: it is not shown to be who updated the
  task, and nothing is put down to it.
- Attribution has a fourth form, `most likely (reason)`. A scheduled task's change that
  only TaskScheduler 140 shows is put down so to the user it names, where the task's next
  run was as another account and the task was not made, changed or deleted in between.
  The task's runs until its next change, and the programs they start, go to that user
  too, and such a run is no noise. All of these were `not determined`. That the 140 then
  names who made the change is inferred, from `schtasks /change` on Windows Server 2022.
- Refused logons from one address have a row for each account: an attempt for another
  account in between no longer ends the row, so an unbroken run stands as one. Rows
  from one address can now overlap in time.
- An input with user hives, shortcut files, Jump Lists or Recycle Bin `$I` files needs
  SBECmd, LECmd, JLECmd or RBCmd: a run stops where the one it needs is missing, unless
  `-WithoutTool` names it.
- A logon that got in after refused ones gives those for its own account, and those
  for other accounts beside them: `after 3 refused logons from there, and 26 for 21
  other accounts`. Both go back to that account's last logon from there. It was one
  number for every account, which any account's logon ended. In JSON Lines `Refused
  before` holds the account's own alone, and the new key `Refused before for other
  accounts` the rest, with `accounts`; either is left out where there are none.
- A password spray is one row in place of one for each account: refused logons for at
  least 5 accounts from one address, no more than 5 minutes apart. The Descriptor reads
  `19 accounts tried from 203.0.113.50, 1 got in, until ...`; Details names the
  accounts refused and those let in. JSON Lines has them under the new key `Accounts
  tried`. An account tried as often as there are accounts keeps a row of its own.
- A Remote Desktop disconnect or a switch of user at the console closes the account's
  active window, and a reconnect or a switch back opens it again, also where the
  Security log has no 4778 or 4779: LocalSessionManager 24 and 25 are matched to their
  logon by the session number, through System 7001 and 7002. Rows of the time between no
  longer name that account. Where the logon is not known, the window stays open and the
  row's caveat gives the times of the disconnect.
- A row by active window says which accounts only a network logon (logon type 3 or 8)
  shows active then: `account: only a network logon shown active for CORP\anna and 2
  more`. Every name stays. The overview's Warnings count such rows.
- It also says which accounts only credentials given for a program show active then:
  `account: only credentials given for a program shown active for CORP\bob`. That is a
  logon by `runas`, by a program of another account's, or at an elevation prompt:
  nobody signed in with it, and it can have no recorded end. Every name stays.
- The explicit credentials (Security 4648) that Windows writes for a sign-in or an
  unlock at the host itself, or for a batch or service logon, stand on the row of that
  logon, in place of a row that read like a `runas`. Those a person gave, those for
  another host and those `consent.exe` asked for keep their row.
- An unlock reads `Account X unlocked or reconnected to a session (logon type 7)`. The
  second logon of type 7 that `lsass.exe` writes beside an unlock or a logon with cached
  credentials stands on that logon's row: it is no unlock.
- The two records of one PowerShell pipeline, Windows PowerShell's 800 and PowerShell's
  4103, are one row where they name the same runspace and pipeline and follow each other
  by number within 5 seconds. They were a row each. The row is worded by the 800, and
  Details give what ran once.
- Details give the values in a PowerShell 4103's context each under a label of its own,
  no longer the context as one text.
- The errors that PowerShell logged (PowerShell 4100) are read. They stand on the row
  of their engine's start, matched by runspace ID: Details give their number, the times
  of the first and the last (`Errors in the engine`), and the first one's text and
  command. JSON Lines has the new key `Errors in the engine`. A script that an antivirus
  blocked has a row of its own, `high`. Errors whose engine's start is not in the input
  have one row for each engine.
- A date window keeps a PowerShell engine that started before it and logged an error in
  it or after it.
- The write to a Microsoft account that Windows makes at its sign-in with cached
  credentials (Security 4738, no change shown) stands on the row of that logon, except
  where the host is a domain controller or its role is not known.
- What Windows writes beside a new account (Security 4720) stands on the row of its
  creation, in place of up to nine rows: the account enabled (4722), its password set
  (4724), its changes (4738), and its place in the group Users given or taken away (4732,
  4733), each at most 1 s after the 4720 and by the same account. Details give what each
  adds: when the account was enabled and its password set, the group, and the changes of
  its flags. A new password that the same account sets within that second is on that row
  too; of several, Details give the time of the last. A place in any other group, as
  Administrators, keeps its row, and so do a later password, a change that shows a
  delegation, a SID history or another flag, a record by another account, and what stands
  beside an account that Windows' setup creates.
- The change of an account (Security 4738) that Windows writes as a password is set for
  it stands on the row of that password (4724): the nearest at most 1 s from it, by the
  same account in the same logon session, with no change of the account's flags.
- A Remote Desktop connection tried from the examined host has the records its client
  wrote for it on its row (1025, 1027 to 1029, 1102, 1103, 1401, 1402), matched by
  process ID: a row with a 1025 is one whose destination gave it a session. The row of
  its end (1026) names the destination.
- The files Windows recorded in Amcache in one pass, with 20 or more others within a
  second, are one row for each folder in Program Files, Program Files (x86) or the
  Windows folder, with their number and their paths. A file elsewhere, one in the
  Windows folder's `Temp`, one recorded alone and one with an indicator match keep a
  row of their own. The overview counts the entries beside the rows.
- The row of a Windows error report names the program after the event's name, for the
  events whose first parameter is one: `A Windows Error Reporting report was created:
  APPCRASH of a.exe`. The report of a packaged app that crashed or hung (`MoAppCrash`,
  `MoAppHang`, `MoAppHangXProc`) names no program, so its row names the app's package:
  `MoAppHang of app package <full name>`. Details now give that package as `P1` where the
  record's values have no names too, and a case indicator that is that full name meets
  such a row. The row of any other event reads as before.
- A program's path in the Descriptor is its file name: `Process a.exe was created from
  explorer.exe`. Details have the whole path, now on every such row. The Descriptor
  keeps the path where the folder is what an indicator or a known normal case tests, or
  where a case indicator is that path. A command line stays whole.
- An account that a record gives by its SID alone, as a group's new member or the
  account a program ran as (BAM, SRUM), is in the Descriptor by its name: `Program
  a.exe was running as WKS07\anna`. It was `WKS07\anna (S-1-5-21-...)`, which Details
  keep. Where the input gives no name, the SID stays. A case indicator meets such a row
  by the account's name as well as by its SID.
- The SID in an event's header has its account's name before it in Details, where the
  input gives one and no other entry there names the account: `Record header user SID:
  WKS07\anna (S-1-5-21-...)`, and so under `Acting account SID`. It was the SID alone.
  The row's Account, Attribution and indicator matches are as before.
- A run that stops while it still checks its own files holds its window open only
  where it was started from Explorer.
- An indicator can name the examined host's system drive and its two Program Files
  folders, as it could its Windows folder. Where one of them is not known, a path that
  is in no such folder on any drive is now tested; one that is stays not tested, said
  once in the overview's Warnings and no longer in the Caveats of each row.
- Each part of the display keeps its place from the first question to the last frame,
  for a window's size: the progress rows, their bars, the settings, the counts and the
  lists no longer move as the run fills them. A label is there before its value.
- On the display's last frame the result is broken to its pane. In a low window it
  stands where the progress rows were, and a long list of files in it is cut:
  `... the rest in run.log`. The verdict and the exit code are always whole.
- The display's settings that only some runs have, such as a tools folder, stand
  together as `Options`, on one line, or two in a tall window with two panes. `Files to
  read` and `Not in the input` are gone from it: each progress row says how many files it
  has, or `no file to read`.
- The knowledge is that of a later revision of the knowledge base:
  - 93 converted detection rules are gone: most of them for signs of the knowledge
    base's own, 14 in number, which read the same starts and script blocks with their
    ordinary forms left out; two that met every remote thread and nearly every process
    access that Sysmon records; and 13 that were shipped and never tested;
  - a start of a program for remote access (TeamViewer, ZeroTier, Tailscale, NetBird), of
    DumpIt or of Zenmap is a sign, at the level medium; of CCleaner, TrueCrypt or Image
    Steganography, at low. So is a service installed with a command that has no backslash,
    at medium. Each says the program's name or the command's form, not that anything was
    done with it;
  - a Defender setting that was changed (5007) reads as that, from its old to its new
    value, at the level low, and is a sign where the change has Defender scan, block or
    report less, tamper protection turned off in Windows Security among them (`0x4`; a
    change to `0x0` stays at low, with no sign). The values that Defender writes for its
    own bookkeeping, where its platform lies among them, go to noise;
  - a Defender update ring (5007, `MpEngineRing` or `MpCampRing`) that was taken away and
    written again with the same data at most 10 seconds later goes to noise, both records,
    by two new noise rules. One taken away or written alone stays, and so does one written
    with other data. Somebody who did the same in that time looks the same, which the row
    says;
  - a bug check's own record (System 1001) is on the row of the restart after the stop,
    which names the memory dump;
  - a record of Defender's history cleared (1013) reads `Microsoft Defender removed its
    history older than <time>`: the time is the purge's cut-off, which Defender sets as a
    matter of course. Older platforms of Defender write it in the host's local time with no
    zone: it is given in UTC, by the host's offset when the record was written, with the
    record's own text in Details. Where that does not fit the record, or the host's zone is
    not known, it stays as written, and a caveat says that its zone is not known;
  - a driver's service counts as added with a device (UserPnp 20003) only where the
    installation did not update one that was there;
  - the start of the process of a scheduled task (Task Scheduler 129) is read, and stands
    on the row of the task's run;
  - a service installed (Security 4697), a scheduled task created, changed, switched on or
    off or deleted, and a logon that another host refused (SMBClient 31001) give the logon
    they were done in, by logon ID: its type and where it came from;
  - a Windows error report names the program of its application error or hang;
  - a registry value that starts a program, in Sysmon 13, reads `Autostart entry <key> was
    set to start <command>`;
  - `TiWorker.exe` and `mscorsvw.exe` are ordinary on Windows 11 23H2 and 25H2 too, and
    `TiWorker.exe` also on Windows 10 1607 and Windows Server 2012 R2;
  - a lock (Security 4800) is its session's own account's, as before, though its record
    does not say who locked it: its values read `Session account`, no longer `Acting
    account`;
  - a detection time of Defender 1116 and 1117 is UTC on every release, since its text
    says so. One of 1601 is no time: the row then has the time its record was written;
  - a Remote Desktop client's row reads `A remote desktop connection was attempted to`,
    since its record does not show that the connection was made; the host's own reads `A
    connection reached the remote desktop service`, no longer `accepted`. The rows for
    their ends are reworded to match;
  - a connection to the host's Remote Desktop that was refused for its user name or
    password (RdpCoreTS 140) says so on its row, `refused: wrong user name or password`,
    with T1110. Windows writes that record for some refusals alone, by one source those of
    a user name that does not exist, which the overview says once;
  - a wake with target state 5 and wake source 3 is a resume from sleep, no longer from
    hibernation, on Windows 10 1709 to 22H2 and Windows 11 21H2 and 22H2. The running
    period after it starts at the record's own wake time. On any other release, or one
    not known, it reads `The host resumed (wake source 3)`, unless another record of
    the wake tells which of the two it was. Where the zone of a wake's time is not
    known, the running period after it starts at that time too, not when the record
    was written up to 10 s later: its `Duration` can differ by some seconds;
  - Task Scheduler's 110 (a run asked for) stands on the row of the run;
  - a clock change by the Windows Time service names the program, and a failed WinRM
    connection reads `WinRM's client got an error`;
  - a 4738 that names no changed attribute reads `was written to, no change shown`;
  - LocalSessionManager 40 gives five of its reasons in words, such as `replaced by
    another connection (5)`;
  - Winlogon's notices of a session opened (System 7001) and ended (7002) are read. They
    make no row;
  - tests on a path below the Windows folder or the system drive, those of the noise
    rules too, go by the host's own;
  - a start of `svchost.exe` that goes to noise says that the account of a BAM value on
    its row goes with it.
- Some rows say more plainly what their records show; the rows themselves are the same:
  - a request for a Kerberos ticket (Security 4768) reads `A Kerberos ticket-granting
    ticket was requested for X from Y`, a check over NTLM (4776) `X's credentials were
    checked over NTLM, from Y`. Both had read `X's credentials were checked by the host
    authoritative for them`. Neither says whether it was refused, which Details do;
  - `A network logon by X$ from Y`, no longer `by account X$, whose name ends in $`;
  - a clock change in the manner of the Windows Time service says by how much, and no
    longer the two times, which stood there with no `Z`. Details have both;
  - a built-in group was created or written `as SYSTEM` or `as ANONYMOUS LOGON`,
    whichever the record gives, no longer `as SYSTEM or ANONYMOUS LOGON`;
  - `The built-in account Administrator was disabled as SYSTEM, as Windows' setup does`,
    no longer `The account Administrator of Windows' setup`, and Guest likewise;
  - `The default member INTERACTIVE was added to the group Users as SYSTEM`, no longer
    `The default member S-1-5-4 was added to a group as SYSTEM (Users)`;
  - the noise rule `host of services with a made name used, by SRUM` is now called
    `service host under a name that SRUM gives it`.
- A service's start, and a start that timed out, is put down to the account that
  installed the service, where a record of that installation is tied to the start: it
  was `not determined`. The two are tied by the service's names, and an installation
  by SYSTEM reads `SYSTEM`. It stays `not determined` where no record of the
  installation is tied to it, where the service's start type was changed in between, or where the order cannot
  be told, each with its reason. `run.log`'s `Cross-refs` counts the rows.
- WinRM's failed request for its own listeners, which Windows makes as SYSTEM (WinRM 142,
  `Enumeration`, error 2150858770), is one row with the request (145) and its client's
  error (161), matched by process ID. The error was a row of its own, on a host `?`.
  The row goes to noise where the request is shown and the BITS service started in the
  same process, from 10 s before the request to 1 s after it (Bits-Client 306).
- The BITS service's watch for remote PowerShell sessions (WMI-Activity 5860) goes to
  noise where the service started in the same process at most 10 s before (Bits-Client
  306).
- `join: may be the same action as another row` is no longer in the Caveats of a row
  where the other record is of an event that makes no row.
- Of the enrolments in a management service, Windows' own three are told by their GUID
  and their name. One of these names under another GUID counts as an enrolment, also
  where no user is named.
- RECmd is asked for more of the users' hives: RecentDocs, TypedPaths, WordWheelQuery,
  Office's `File MRU`, `Place MRU` and `TrustRecords`, Word's `Reading Locations`, and
  the dialogs' `OpenSavePidlMRU` and `LastVisitedPidlMRU`; and for the setting and the
  policies that can tell why an opening left no record (`Start_TrackDocs`,
  `NoRecentDocsHistory`, `ClearRecentDocsOnExit`, `NoRemoteDestinations`,
  `DisableSearchBoxSuggestions`), SOFTWARE's `NoRecentDocsHistory` too; and for Paint's
  `Recent File List`. No row is made from the policies or from Paint's list: the overview
  counts them as `not made into rows by this build`.
- RECmd is asked for the registry's keys of USB storage (the devices, disks and volumes
  below `Enum` with the times of each, `MountedDevices`, `Windows Portable Devices`,
  `EMDMgmt` and each user's `MountPoints2`) and of autostart entries (`Run`, `RunOnce`,
  `RunOnceEx` and `Policies\Explorer\Run`, `StartupApproved`, Winlogon's `Shell`,
  `Userinit` and `VMApplet`, Active Setup's components, a user's `Load`, `Run` and
  `UserInitMprLogonScript`, and Group Policy's scripts). EvtxECmd is asked for
  Partition/Diagnostic 1006 and Shell-Core/Operational 9703 to 9708, 62408 and 62409. The
  files in the Startup folders that are not shortcuts are noted by name and time.
- USB disks connected and removed are on the timeline, from Partition/Diagnostic 1006
  and the times the registry keeps of each device: a row where a disk was connected, one
  where it was removed, each with the other's time and how long it was there. The first
  connection on record says so. A disk that was in when Windows started, its connection
  not recorded, is a row of its own kind, and so is a removal alone. Details have the
  model, manufacturer, device ID, size, serial number (or that Windows made the ID, which
  then goes with the port), volume name and serial number, last drive letter known, and
  the users signed in while the disk was there. Each row is put down to who was active at
  the console at its own time, never to a Remote Desktop user, else `not determined`. It
  is informational on a workstation, low on a server and medium on a domain controller.
  A row that the registry alone gives says that it keeps the first and the last
  connection and the last removal, and none between. The overview names a USB disk that
  has no time on record.
- The hive of a packaged program (`SystemAppData\Helium\User.dat` in its folder of a
  profile or, by the user's SID, of ProgramData) is read with its transaction logs, for
  the dialogs' keys, Paint's list and Office's `File MRU` and `Place MRU`. The overview
  says where the input has none.
- Processing is WARN for a dirty SOFTWARE hive too where one of its transaction logs is
  missing or empty, gave no entry, or holds entries that were not applied: an autostart
  entry can be in the logs alone. The test is the one for SYSTEM and the users' hives, its
  exception for a log that the collector lists with 0 bytes included.
- Processing is WARN for a hive in which a plugin of RECmd's could not read something. The
  line names the plugin and gives its error; everything else read from the hive stands.
- The statement on a missing KAPE skip log is made only of a folder: a zip with none is
  of a run that left no file out.
- A use that SRUM records once of a program that is the action of a scheduled task
  that ran in its period as the use's account, a user's or one of Windows' own, is on
  that run's row, unless a start, exit or Prefetch run takes it or that account's hive
  holds a launch of it then. It was a row of its own, put down to the user, or `not
  determined` under Windows' own accounts. What the use is a sign of, the case
  indicators it meets and what Amcache, the ShimCache and MUICache hold of its file
  count on the run's row as on its own.
- A use under a user of Windows' own `taskhostw.exe` is `not determined`, and one of its
  own `cleanmgr.exe` that no task's run takes and no launch in the user's hive accounts
  for, each with the reason. They were put down to the user.
- A PowerShell console started as SYSTEM with nothing but the program on its command
  line reads so, at the level medium and with T1059.001. It read as any start of a
  PowerShell engine, informational.
- The PowerShell engines that Windows' compatibility appraiser starts as SYSTEM, told
  by five command lines, each whole, are noise, and so are their stops. One whose
  account no record gives keeps its row, and that of its stop.
- The watch for changes to the security products that the Security Center service
  registers (WMI-Activity 5860) is noise, told by its query, its namespace and LOCAL
  SERVICE.
- A refresh of Server Manager is noise: the start of its WMI provider
  (WMI-Activity 5857), with the first start of `NetTCPIP.dll`, `NetAdapterCim.dll` and
  `cimwin32.dll` at most 7 seconds after it, in one row of the noise file. The tie is
  by time alone, so a start that another client asked for in those seconds is hidden
  with them, which the row says. Any other start of `cimwin32.dll` keeps its row.
- Accesses to another host that failed are rows, at the level low and `not determined`,
  since no record says who asked: a share that could not be opened (SMBClient 31010), a
  try to connect to a server for SMB (SMBClient 30803, a log not read before) and a
  computer that DCOM could not communicate with (DistributedCOM 10028), its row with the
  program that asked.
  None of the three says that a logon was refused.
- What Windows does at each of its starts goes to the noise file: a Security 4688 by which
  it started one of its own programs as SYSTEM, ten pairs of program and parent (some come
  again with a new Windows session), and a 4902 of a per-user audit policy table with no
  user in it. Any other program or parent, and a table with a user in it, stays.
- The stops of 58 of Windows' own services (System 7036) from 30 seconds before an end
  of Windows (Kernel-General 13) to 2 seconds after it go to the noise file, on Windows
  Server 2022 and 2012 R2. A stop of any other service stays: one for security, remote
  access, shadow copies or backup, one of a server role and one of another maker. A
  stop that somebody asked for in that half minute is hidden with them, which the row
  says.
- So do, on Windows Server 2022, the stops and starts of the services Windows makes for
  each user, such as `CDPUserSvc_3a5f1`: a stop at most 2 seconds from a logoff that
  ended a session (Winlogon 7002), a start of `CDPUserSvc_` or `WpnUserService_` at most
  30 seconds after a logon that opened one (7001), and one of `cbdhsvc_` at most 180
  seconds after it. They are matched by time alone, which the row says. None of these
  rules takes a record of `Windows.old`, whose release is not read.
- The starts and stops of the Smart Card Device Enumeration Service (`ScDeviceEnum`,
  System 7036) stay on the timeline. They went to the noise file with those of the
  services that Windows starts and stops by itself, but were read on one host alone,
  an intruded one, beside Remote Desktop logons.
- An anonymous network logon with no address that is a record of `Windows.old` stays on
  the timeline: its noise rule holds on some releases of Windows alone, and that
  installation's release is not read.
- The first starts of 48 of Windows' own services (System 7036) at most 300 seconds
  after a start of Windows (Kernel-General 12) go to the noise file, on Windows Server
  2022 and 2012 R2, where the host's SYSTEM hive has the service starting automatically
  with the files a clean install has. A later start stays, and so does every start of a service
  that is set otherwise. With no SYSTEM hive all of them stay. A start that somebody
  asked for in those five minutes, before Windows had made it, is hidden with them,
  which the row says.
- A stop of `wuauserv` 595 to 660 seconds after its start, and one of `BITS` after 115
  to 125 seconds, go to the noise file on Windows Server 2022, where the log has a
  later start of the service and the SYSTEM hive has Windows' own files for it. A stop
  after any other time stays. That the services end themselves after such a time is
  inferred from one used host, which the row says.
- The row of a service's stop has the time of the start before it, `Started:`, where
  the same log holds it with no start of Windows between.
- RECmd reads the start type of each service (`Start`), for the rule on first starts.
- A start of `mscorsvw.exe` of .NET Framework 4 or of a servicing stack's `TiWorker.exe`
  that Prefetch alone shows goes to the noise file, on the releases of Windows where the
  knowledge base holds it to be ordinary. On another release, on one that is not known,
  and from `Windows.old`, it stays. The same holds of a use of either as SYSTEM that SRUM
  alone shows.
- A use that SRUM alone shows of Windows' own `spoolsv.exe`, `SearchIndexer.exe` or
  `wininit.exe` as SYSTEM, or `msdtc.exe` as NETWORK SERVICE, goes to the noise file. One
  with bytes sent or received stays.
- A restore point that was created (System Restore 8194) is a row: its description
  and the program that asked for it, `not determined`. The lookups of a group's
  members (4799) that its process made as SYSTEM in the 90 seconds before it stand
  on that row, by the process ID, which only Windows 11 was seen to write in the
  8194; they were rows of their own. Details name each such group once. Windows' own, scheduled or before an update,
  are noise, told by the description with the program's whole path. Both can be given
  by anybody, which each such row says.
- A line of the programs output for a ShimCache entry `SIGN.MEDIA=<number> <file>` names
  each path, on a drive other than Windows', that a row, Amcache, the ShimCache or MUICache
  has and that can be its file (`D:\setup.exe can be this file (named by a row)`). The
  line stays, since the path alone does not show that it is one file.
- The programs output is tested for file names that are a sign by the file alone, as
  the row of a file recorded in Amcache is: 25 names of tools made for attack (high) and
  the service programs of PsExec, PAExec, RemCom, CSExec and Winexe (low). Such a line
  has the indicator's name and level and stands before those with no match, below those
  with a case indicator. It says that the file was there, not that it ran. The overview
  and `run.log` count these lines apart from those with a case indicator.
- A line for a `PSEXESVC.exe` that the ShimCache names on a share says that the file's
  modified time is most likely when PsExec was used against the host in the path, by
  that host's clock.

### Fixed
- A dirty registry hive with one transaction log that was empty on the host was `WARN`,
  the log `not in the input` or `empty`, where Velociraptor does not copy an empty file.
  It is no longer, where Velociraptor's own list (`All_Matches_Metadata.json`) gives that
  log 0 bytes and the other log's entries begin at the hive's own sequence number, so
  that no change is missing. In any other case the caveat stays. latro's script and KAPE
  record no such size.
- On a host with no BAM values the device name of Windows' volume was not known, so
  no noise rule on SRUM's uses that goes by the Windows folder dropped anything.
  It is now also read from SRUM's uses of `csrss.exe`, `lsass.exe` and
  `services.exe` in `System32` run as SYSTEM, taken to show Windows' volume
  (inferred). On such a host these uses of Windows' own leave the timeline, a
  known ordinary form can take a sign off a use, and a use under a user of
  Windows' own `taskhostw.exe` or `cleanmgr.exe` reads `not determined` as on
  any other host.
- One program run from the Windows folder of a second volume left Windows' own volume
  unknown, and no noise rule that goes by the Windows folder dropped anything; and
  a device number (`\Device\HarddiskVolume3`) was held to stand for one volume
  throughout, though Windows can give it to another at the next start. Each record
  is now judged by the drive letter its device number had at its own time, by the
  System log's events 98 (Ntfs) since the last start of Windows, and an ID in a
  Prefetch file of Windows 10 or 11 by the hash in that file's name (both inferred).
  The noise rules, the known ordinary forms, the uses that read `not determined`
  and the serial number of Windows' volume go by it. Where nothing tells, the volume
  is the one Windows' own programs are on, as before, unless a 98 gives its number
  another letter or the letter another number. Where two could be it, nothing is
  dropped, and Warnings say so once with the number of records.
- A known ordinary form could take a sign off a row of `Windows.old` by the volume that
  the current installation's records gave Windows, and the other way round. Each
  installation's rows now go by its own records alone, `Windows.old`'s only where its
  own `SOFTWARE` hive gives its Windows folder.
- A line of the programs output said `no run shown` of a file whose run is on the
  timeline for the other installation, the current one or that of `Windows.old`. Its
  caveats now give the time of the first run, use or launch of a file at its path there
  that is on the timeline, else in the noise file, else outside the date window, and
  say which. A line whose file a row can name by a short (8.3) path says so. Which
  programs have a line is as before.
- A packaged app that the ShimCache names by its folder, with `\Application` after it,
  was a line of the programs output, as if a file of that path had been there, with the
  folder's time as `File modified`. It has no line now, and `run.log` counts it with the
  other entries that name no file. A case indicator meets it by its package's name too;
  it is then a line that says what it is, with the folder's time in a caveat. The
  caveat of a line that is there for its match alone, of an entry that names no file,
  now says `it gives no file's path`.
- `Host` no longer names a loopback address as another host, in any kind of record
  and however it is written (127.0.0.0/8, `::1`, `::ffff:127.0.0.1`): a share access
  from `::1` read `(::1) > <host>`. The address stays in Details.
- What SRUM names that is no program makes no row where the application timeline
  gives it either: `System`, `Registry`, `Secure System`, `MemCompression` under
  SYSTEM's account and a virtual machine's `vmmem`. Only a whole name counts, and one
  that begins `vmmem` and has an extension is a program's.
- A start seen by Sysmon and by a Security 4688 with no command line no longer says
  `command line not recorded` beside showing it. The caveat and the Warnings count
  only the indicators that no record of the row could test, and what is left names
  the record: `no command line in Security 4688: indicators not tested`.
- `build\Write-FileList.ps1`, started with `powershell.exe -File` and no parameter,
  ended with an error.
- A terminal slow to answer whether it can show the display left its answer in the
  input: the first question took it as typed and refused the path after it.
- A clock set back while Windows was not running is taken out like any other change of
  the clock: a start dated before the clean stop just ahead of it in the System log
  shows it. Before, the records on both sides were ordered by their times, so a
  person's active windows could run on into the next boot and rows there could name
  them. The caveat of the rows from before it says `by at least`, since the time spent
  off is not known, and `run.log` counts such steps.
- A record of the System log stamped a few hundredths of a second past the time the
  clock was set back from was placed after the change, hours off, and the records
  before it lost their caveat. The log's record numbers now say on which side it is.
- Where Windows started with its clock ahead and the clock was then set back, a record
  of the boot could be taken for one from before the stop, hours early and in no known
  boot: its time was on the clock twice, once while Windows was not running. That time
  is no longer considered for an event, a run in Prefetch or BAM, or, from two minutes
  after the stop on, a use in SRUM; a registry key's or a file's time can lie there. A
  Remote Desktop disconnect there now ends its user's active window, where rows of the
  days after it named that user, and fewer rows have the caveat that the clock was set
  back over their time.
- In logs other than the System log, a time the clock was set back over by less than
  five minutes can now be settled by the order the log was written in.
- A start no longer takes a launch of its program that was asked for more than 0.1 s
  after it. It did up to 5 s after, and could then be put down to that launch's user
  as `definitive`. The launch is now a row of its own, or goes to a start that
  follows it within 5 s, as before.
- Where the clock was set back over a launch asked for in the shell, its records in
  UserAssist and RecentApps and the start it asked for are one row. They were two or
  three, each launch's with the caveat that it may be the same action as another row,
  and a start that only a Prefetch file shows named the accounts active then, not the
  user who asked for it.
- The records below `Windows.old` go by the clock and the boots of that
  installation's own System log. Before, a clock set back that this log alone records
  was not known, so rows from before it stood hours late with no caveat, and none of
  that installation's logon sessions had an active window. Its rows can now name who
  was active, the accounts output has those windows, and records of one boot are
  joined there as in the current logs. No boot, logon session or window reaches over
  the upgrade. `run.log` and the overview's `clock` say what that log gave.
- A row whose time has more than one place on the host's clock, or a run of refused
  logons, took its reason for naming nobody from one of those times alone. `no dated
  Security 4624, 4634 or 4647 read from before this time` now stands only where that
  holds at each of them, and `its boot is not established` only where none is in a known
  boot; else it is `no active window contains its time` or, where only other accounts
  were active, that the account the program ran as was not.
- A Prefetch run of a program its file lists in `WinSxS`, as `dllhost.exe` and
  `RuntimeBroker.exe` on Windows 11 25H2, stands on the row of its start (4688,
  Sysmon 1), which names the program in `System32`. It was a second row of that start,
  put down to whoever was active. Details still give the path the file lists, `by file
  name only`. A program that runs from `WinSxS`, such as `TiWorker.exe`, keeps its path.
- An account's lockout (Security 4740) was put down to the computer's own account,
  `definitive`: its record names SYSTEM, under the computer's name. It is now
  `not determined`. One whose record names a person is still that person's.

## 2.2.0 - 2026-12-29

A run is shown full screen. The timeline gains the programs and apps SRUM shows in
use, the commands of the Run box, and the files only Amcache names; programs with no
time to place them by are an output of their own. Velociraptor collections of any
artefact, latro's zip and KAPE's target output are read as collections. A run over a
large collection takes about a fifth of the time.

### Known issues
- `A remote desktop connection was accepted` stands for a TCP connection that reached
  Remote Desktop, not for a session let in. On a host whose port the internet can
  reach there are many such rows, from scans.
- `A remote desktop connection was started to <host>` reads the same for an attempt
  that was refused or timed out as for one that became a session. The records that
  tell them apart are in `native\`, on no row.
- A refused logon names the account without its domain. Where an attempt gave a wrong
  domain, the row can say that the name does not exist beside an account of that
  name; the domain is in Details.
- A refused logon for another account from the same address ends a row of refused
  logons, so one unbroken run can stand as several rows.
- The row of a changed account (Security 4738) shows three attributes, also where the
  record has `-` for them: the changes to UserAccountControl, the services allowed to
  delegate to, and the SID history. Any other attribute the record gives is only in
  `native\`.
- The explicit credentials (Security 4648) that Windows writes at a sign-in or an
  unlock at the host itself have a row beside the logon's. It reads like a `runas`.
- Where a host wakes by itself, or only to go into hibernation, the rows for that are
  put down to whoever was signed in.
- A Remote Desktop session's active window stays open after a disconnect where the
  Security log has no 4779, though LocalSessionManager shows the disconnect.
- A use from SRUM is put down to the user SRUM names also where a scheduled task ran
  the program as that user.
- An acting account taken from a Security event is `definitive` on every release of
  Windows. That the event names whoever acted is shown only from Windows 10 20H2 and
  Windows Server 2019 on, for some events from later releases.
- Network use in SRUM that fits no use of its program is on no row. The overview
  counts it, and it is in `native\`.
- `no run shown` in the programs output is said of the entry's own installation and
  path. The timeline can have a run of the file in the other installation (current or
  `Windows.old`), or under a short (8.3) path.
- On a host with no BAM values, the noise rules on SRUM's uses that go by the Windows
  folder drop nothing, so ordinary uses stay on the timeline.
- On a build of Windows between two known releases, such as a preview, every time
  whose zone depends on the release is of unknown zone.
- The detection time of Defender 1116 and 1117 is of unknown zone on Windows before
  10 1709 and on Windows Server before 2022 too, though the record writes it with a `Z`.
- A clock set back that only the System log in `Windows.old` records is not known, and
  the rows before it have no caveat.
- On a host whose Windows is not on `C:`, five indicators can match Windows' own
  programs.
- The overview does not say that Amcache's devices and installed programs, and the
  registry's USB, autostart and recent-document keys, are not on the timeline.
- Where two exports of one log overlap, a process's start and its exit can lose their
  tie: the one row lacks `Exited`, the other `Started`.
- Where the terminal is slow to answer as a run starts, the run is shown in line mode
  and the first question can hold an `R` nobody typed. Delete it, or give the path
  again when it is asked for again.
- Processing PASS for a registry hive means that RECmd reported no damage. A hive
  damaged in part can lose values without RECmd printing a line.

### Added
- A run is shown full screen, from its first question to its last frame: its
  settings, the examined host, a row for each part of the work, what the collection
  holds, the failures and warnings as they come, and at the end the result, with the
  counts where there is room for them. It never shows timeline rows. It needs a
  window of 80 x 24, and takes the width there is: from 120 columns on, the host
  stands left of the work. In a smaller window the run goes on, but a question waits
  until it is large enough. `NO_COLOR` turns its colours off.
- Who uses the examined host: the days with a logon by account, over the 30 UTC days up
  to the last event record read, whatever the date window. An unlock and a reconnect
  count as a logon; `runas`, an elevation prompt, network logons and Windows' own
  accounts do not. The account of Windows' setup is not counted either; the overview
  names it. The display has the three accounts with the most days. The overview
  (Accounts) has those and how many more there are, and `-JsonLines` has every one.
  Where the Security log begins later than the 30 days, the display and the overview say
  from when. Such a day does not show that a person sat there: Windows can log an
  account on by itself.
- More of the examined host, on the display and in the overview:
  - the MAC address of each network adapter its SYSTEM hive holds, from Windows 10 and
    Windows Server 2016 on. The overview has every adapter's address, with the adapter's
    kind and whether the address was given locally. It also has any address set for the
    adapter in Windows and, where it is another, the one that was current when it was
    recorded. The display leaves out virtual adapters where there are others. An adapter
    can have been removed long ago;
  - its enrolment in device management (MDM): the service, and the user it was enrolled
    for. Finding none does not show that the host was not enrolled. Three entries that
    Windows 11 25H2 has there of its own are not counted, and the overview names them.
    No host with an enrolment has been read yet;
  - the tenant of its Entra ID join, by name where the hive has it. The overview also
    names the user the host was joined for.
- `-LineMode` shows a run as lines that scroll, as 2.1.0 did. A run is shown so
  without it where its input or output is redirected, where nobody can see its
  window, and where the console takes no VT sequences. `run.log` says which it was,
  and why. A run given no other parameter still prompts.
- A program or an app that SRUM shows was used in a period is on the timeline: one row
  for each program, account and period, at the end of the first of the hours SRUM counts
  it in, with the bytes it sent and received. A period ends where SRUM writes without
  it, or Windows starts, and is kept whole where any part of it is in the date window.
  It is put down to the user SRUM names; one by Windows' own accounts is
  `not determined`. It is informational unless an indicator on the program's path or a
  case indicator matches. Where a start, an exit or a Prefetch run shows the program
  running in the period, the use is on that row, not on one of its own. A program that
  only SRUM's application timeline names has a row by its file name. Uses that are
  ordinary by their path and account go to the noise file, by four new noise rules. A
  use that SRUM recorded more than once reads `<program> was in use from <a> to <b>
  (recorded <n> times) as <account>`, where `<a>` is the row's own time, and has the
  caveat that the use began earlier.
- The commands a user opened from the Run box (RunMRU, in `NTUSER.DAT`) are on the
  timeline: one row for each user's key, at its last write, for the command opened
  last. The earlier ones are in Details, the last opened first, as opened at or
  before that time. Where MRUList and the values do not agree, no command is given
  the time as its own, and a caveat says why. The row is put down to the user whose
  hive holds it, is informational unless an indicator on a command or a case indicator
  matches, and is no sign that a program started.
- Each command of the Run box, the earlier ones too, is tested for indicators. Two are
  the knowledge base's own, both high: one on a command that gives a program something
  to fetch or run from the web, one on a command that hides its text from the user. The
  others are those that rest on a process's command line or path alone
  (`if it started`). So a pasted command shows also where no process creation was
  logged. A match that the row's own command does not give has `(by another command)`
  after its title, and a caveat names each other command that meets an indicator. The
  text can lack what the program's own command line held, so the lack of a match does
  not clear a command.
- A program that no other row names is no longer left in the tools' output alone.
  - A file Amcache recorded is a row at its entry's own time. It says that the file
    was there, not that it ran, and says where Windows wrote the entry together
    with many others.
  - A program that only the ShimCache, MUICache or `RecentFileCache.bcf` names is a
    line of a new output, `<host>_programs`, in the formats of the others: the CSV,
    a sheet of `<host>_noctuary.ods` and JSON Lines. So is an Amcache entry with no
    time.
  - A ShimCache entry that begins `SIGN.MEDIA=` is of a file on a removable, optical or
    mapped network drive. Its line says so. It also says that the entry does not hold
    which of them or its letter, and that the number is no serial number or ID of the
    medium.
  - Case indicators are tested on every entry of the four. A .dll or .sys file,
    otherwise neither a row nor a line, is a line where one matches. A line that
    matches is critical and stands first. The overview counts lines beside rows.
  - The date window limits the rows as it does any other. The lines have no time to
    compare with it, so the programs output is the same with a window and without. The
    exception is a line that is there for its case indicator alone, where every row with
    that value is outside the window.
  - `run.log` says what came of every entry read.
- A collection's zip, or a part of a split zip, that a download put in a `.gz`
  (`x.zip.gz`, `x.zip.001.gz`) is read as it is, given by its path or by its folder. It
  is unwrapped into the working folder first, and the zip inside is checked against
  its collector's log as ever. A `.gz` that is cut or damaged is refused. One whose
  zip lies unpacked beside it is not opened, and `not-read.csv` says so, unless that
  `.zip.gz` is itself the path given.
- A Velociraptor collection of any artefact is read as a collection, told by the four
  files the collector always writes at its root (`client_info.json`,
  `collection_context.json`, `requests.json`, `log.json`). Until now only one of
  `Windows.Triage.Targets` was: any other was read as loose files where its own path was
  given, and not at all inside a folder. `run.log` names the artefacts. A file in a
  shadow copy is not read, nor one whose stored name gives no path on a drive. Each of
  these that would otherwise be read is in `not-read.csv`, and the Warnings and the
  overview count them.
- The zip of latro's `collector.ps1` is read as a collection, told by its
  `collection.csv` beside a drive folder; until now its files were read as loose ones.
  It is read whole, as numbered zip parts, in a `.gz` or extracted:
  - the zip, or each zip part, is checked against its own SHA-256 in latro's log, and a
    zip part that the log lists and the folder lacks is named;
  - each file has its path on the host, and its length is compared with latro's record
    of it: one cut short is WARN;
  - a file that noctuary reads and latro could not collect is in `not-read.csv` with
    latro's own words, and the Warnings and the overview give them;
  - with no SYSTEM hive, the host's name is the one in latro's log, where the zip matches
    the log's hash.
- KAPE's target output is read as a collection, told by its copy log beside a drive
  folder; until now its files were read as loose ones:
  - each file has its path on the host, and its length is compared with the copy log's:
    one shorter is WARN;
  - a file KAPE left out because it had stored the same content already, such as an
    empty transaction log, is read from the file stored in its place. `run.log` names
    both. One left out for another reason that noctuary would read is in
    `not-read.csv`, with KAPE's word for it;
  - without a skip log in the input, the overview says that whether files were left
    out is not known;
  - a zip compressed with Deflate64, as KAPE's are, is refused with what to do:
    Windows PowerShell 5.1 cannot read it, so extract it and give the folder;
  - a file in a shadow copy that would otherwise be read is in `not-read.csv`.
- A virtual disk (`.vhd`, `.vhdx`) among loose files is in `not-read.csv` as not opened,
  and in the Warnings. 2.1.0 did not name it.
- A row written before the host's clock was set back by an hour or more, and so stands
  later than rows written after it, says so in Caveats: `time: written before the host's
  clock was set back by 02:00:00`. It is given where the order of the event log's
  records shows it, for a change that the current System log records. The overview's
  Warnings have the number of such rows on the timeline. The order of the rows is
  unchanged.

### Changed
- Fewer rows are put down to whoever was logged on:
  - a row whose records name none but Windows' own accounts (SYSTEM, the service
    accounts, the host's own computer account) is `not determined`. Among them are
    starts that SRUM says ran as SYSTEM, clock changes by SYSTEM and the host's own
    Kerberos tickets;
  - so is the deletion of Defender's detection history, and a changed Defender value
    that is none of its settings. An exclusion or a setting still goes by active
    window;
  - a row with a BAM value names only the account BAM says the program ran as, where
    that account was active then, and otherwise nobody. 2.1.0 named every account active
    then.

  Many rows that were `not determined` before now give as their reason that their
  records name Windows' own accounts alone.
- A Remote Desktop connection's row (`A remote desktop connection was accepted`) has the
  source address, the user name and its domain from RemoteConnectionManager 1149, a
  record that stood on no row before. The address is in Host, and all three are in
  Details. The 1149 goes with the last 261 before it in its log, by record number, at
  most 60 seconds before. The row does not say that the user logged on. Where no 1149 is
  tied and no other record names the source, the caveat that it is not named stays.
- A bug check code of an unexpected restart is in hexadecimal with the recorded
  number after it, in Details and the Descriptor: `0x3B (59)`. 0 stays `0`.
- A FAIL whose outputs can be used says so, in the result block and the overview:
  `The outputs are written and can be used; what is missing is limited to the files
  that Warnings names or counts.`
- A run shown full screen waits at its end, from an open shell too, until `q` or
  Ctrl+C is pressed; its exit code is then the run's own. The terminal is as it was
  before the run, with no result printed: that is in `run.log`. A script that runs
  noctuary in a window someone can see gives `-LineMode`, or waits at each run's end.
- Where a technique can serve several tactics, Tactics starts with the one the record's
  values tell: a service set to start with Windows, or a task that recurs, is
  Persistence; a task for one run is Execution. ATT&CK itself names none, so this is
  inferred, and the overview says so. Where the record does not tell which, it starts
  with `not told`; `not stated` stays for what the knowledge base has not answered. The
  Timeline Explorer layouts colour `not told` too: replace them with this release's.
- The date window is applied to the rows, once the records of all times are joined, no
  longer to each record. A row's own time decides, but not for a scheduled task's run,
  the run of a PowerShell script block whose stop is logged, or a Remote Desktop logon
  or reconnect up to the end of its connection. Like a use from SRUM, these are there
  whole where any part of them is in the window, and a caveat says where they began
  before it or ended after it. So:
  - a task's run that began before the window and ended in it stands at its start. It
    stood at its end, as if it had begun then. One that began before the window and
    ended after it had no row;
  - any other action with records on both sides of a bound is there only where its own
    time is in the window. It had a row of the records inside alone: a host's resume
    could stand days early, at a record with the clock from before the sleep;
  - a task's or script block's run, or a Remote Desktop logon or reconnect, that
    began before the window, with no end in the records noctuary reads, is not
    shown. The overview says so and counts the rows that reach past a bound;
    `run.log` counts the rows taken out (`Outside window`);
  - a record in the window whose row was taken out is counted in `run.log` as
    `of an action outside the date window`, and the overview's counts of ties made, of
    records left apart and of those taken in cover all records read;
  - a program that the application timeline of SRUM alone names is now one that no
    record names, in the window or outside it. Before, one that a record outside the
    window named had a row by its file name too;
  - the accounts file names the source host of a logon whose row was taken out as it
    does without a window. It gave the address alone.

  A row of several refused logons is whole too; in 2.1.0 it held only the attempts in
  the window. Its number, first and last are those of all the attempts, and it says how
  many are in the window (`52,343 logons ... were refused ..., 4,623 of them in the date
  window`; `in date window` in JSON Lines).
- In Details, the time a scheduled task's run ended is `Ended`, with a date window
  and without. It was `Record written`, as the times of the run's other records
  still are.
- A scheduled task's run no longer has the caveat that its records are joined by an
  identifier not known to be unique: the ID of a run is unique on one host.
- A SRUM database of which SrumECmd lost rows of application resource use or network use
  now fails too, since the run reads those rows.
- The knowledge tables are taken from one later state of the knowledge base, which
  `run.log` and the overview name. No table rests on another state of it any more.
- The detection rules on logons, credentials, accounts, groups, services, scheduled
  tasks and Defender's settings have been weighed one by one, and so have some of
  those on process starts and PowerShell command lines. 149 of the converted rules are
  gone and 74 indicators of the knowledge base's own are new, most of them in a rule's
  place: rows are tested against 2,097 rules and 128 further indicators. The title
  of a rule that is gone stands on no row any more, nor in JSON Lines; a search for it
  can still find a rule that stays, whose longer title holds it. So on their rows:
  - that an account was created, a password changed or reset, a password wrong or
    malware found by Defender matches no rule by itself any more. The row's level
    is that of its action: a malware alert is high, not critical. A reset of the
    built-in Administrator's password, a change of another account's password and
    an account named to pass for a computer's do match;
  - a member added to the local Administrators group is medium, not high, and is
    tied to T1098.007 alone, no longer to T1098 too;
  - a network logon from a public address matches as that, and no longer as an SMB
    logon. It stays high;
  - a service of Defender's or the event log set not to start with Windows, a
    Defender setting that makes it scan, block or report less, and a member added
    to Remote Desktop Users or Remote Management Users now match;
  - disabling the built-in Administrator matches, medium, except for the record Windows'
    own setup writes of it;
  - Domain Admins or Enterprise Admins added to the local Administrators group no
    longer matches, since joining a domain does it. The row stays. Which domain
    the group is of is not tested; the member's SID on the row tells it;
  - `Suspicious Service Name`, which ordinary services matched, is gone. A service with
    the name or the program of a known tool matches;
  - a PowerShell command line that downloads with PowerShell's web client, or that
    fetches from the web and runs what it got, is high, and so is a disguised one:
    encoded code with a hidden window or shortened options, or words written backwards.
    Base64 code or what decodes or unpacks it, shortened options (`-ec`,
    `-exec bypass`), and a script engine on a line that names a temporary, a shared or a
    media folder are medium; each could be high in 2.1.0. `-nop` or `-w hidden` alone,
    which matched nothing of its own, is medium too. A script engine on a line that
    names a user's Documents folder no longer matches by that. Setting the execution
    policy aside is low, not medium. `Stop-Service` by itself no longer matches;
  - a started file whose path does not end in `.exe` is medium, not high, and is now
    told from a Security 4688 too. Seven `.com` programs and seven screen savers of
    Windows, in `C:\Windows\System32` and `C:\Windows\SysWOW64`, are left out;
  - the file name of one of 43 Windows programs outside the Windows folders stays high;
    `pwsh.exe` and `wsl.exe`, which the rule in 2.1.0 had too, no longer match there.
    This indicator and the one on a path not ending in `.exe` go by `C:\Windows`: where
    a host's Windows is elsewhere, Windows' own programs can match them;
  - an attack tool, its command or its file named in a command line or a program's path
    stays high, by one indicator in place of three rules;
  - `PsExec.exe` and `PsExec64.exe` started are one indicator, `PsExec started`, medium
    as before. Programs that list accounts, sessions or the host's details, such as
    `whoami.exe` and `systeminfo.exe`, are one too, low as before;
  - a process start by which Windows' compatibility appraiser runs one script of its own
    as SYSTEM no longer matches `Potential PowerShell Command Line Obfuscation` (high).
    The start of that script's PowerShell engine (Windows PowerShell 400) still can.
- The knowledge base's own indicators show techniques too, where it ties one to them.
  Before, only the converted rules and the records themselves did. One tied to a part of
  an indicator's rows is shown only where its condition holds on the record that
  matched: a download with PowerShell shows T1059.001 where PowerShell is the program
  that started, not on a `schtasks.exe` that was given the line. Where the knowledge
  base states no tactic for it, Tactics goes by what the row's records tell for the same
  technique. A launch only asked for shows no technique by an indicator.
- More of what Windows writes of itself is in the noise file, told by the values of
  its records:
  - its setup's accounts and groups: built-in groups created, or written with their name
    unchanged; an account or a group given the name it had (4781), as built-in groups
    and None are; WDAGUtilityAccount and `defaultuser0` created; Administrator and Guest
    disabled before the computer has its name; `defaultuser0` disabled or deleted;
    built-in accounts written with nothing set but the flags of a disabled account; the
    default members of Users, IIS_IUSRS and None. All but the deletion go there only
    where done as SYSTEM, or, for a built-in group, as ANONYMOUS LOGON too. A 4735 or
    4737 does not say what changed, so a new description or access list of
    Administrators is there too. The 4735, 4737 or 4738 that Windows writes beside a
    rename can be there as well; the rename keeps its row;
  - error reports (Application 1001) of failed updates by Windows Update, the
    Microsoft Store and Windows' servicing. Where the report names DISM, Windows
    Defender or another program as the one that asked, it stays, and so do crashes
    and hangs; an older `WindowsUpdateFailure` names nobody and goes. An update
    somebody made fail looks the same, so many such failures are worth a look in
    the noise file. In another display language than English, reports whose values
    have no names stay;
  - Microsoft Defender's bookkeeping (5007): nine values set to their default or
    taken back from it, the service having begun to run, a step of its start, the
    result of an intelligence update. A step of the clean-up of its parts stays;
  - the registration of Windows' own permanent WMI event consumer (5861, `SCM Event
    Log Consumer`), by its namespace, filter, consumer and definition together;
  - a change of the clock by less than a minute in the form of the Windows Time service
    (Kernel-General 1, Security 4616). A larger one stays, as does one where a
    record names another account or program.
- What Windows writes as part of another act stands on that act's row and has no
  row of its own:
  - the network logon (Security 4624, port 0) up to 2 minutes before a Remote Desktop
    logon or reconnect of the same account from the same address. The row gains the
    client's name, the network logon's ID and its authentication package. Where the
    address is public, that network logon stood at high beside the Remote Desktop
    logon's medium: only the medium row is left. One with no such logon or reconnect
    within 2 minutes after it keeps its row, at high, as does each where the input does
    not show the host's boot (no System log that covers it): the overview then says
    where to look;
  - the logoff (4634) of such a network logon, however long after it. Details give
    its time as `Connection ended` where it was written after the Remote Desktop
    logon or reconnect, the latest where there are several. The session can go on
    without that connection, which the overview says once. The logoff of any other
    network logon keeps its row;
  - the logoff (4634) of an interactive, unlock, Remote Desktop or cached
    interactive logon (types 2, 7, 10 and 11), on the row of the logon with its
    logon ID in the same boot. Details give its time as `Logon session ended`, the
    later one where the row stands for two linked logons. It is not shown to be the
    user's sign-out, which the overview says once, and a date window treats the row
    by the logon's time alone. A logoff that a 4647 shows too, one with no logon in
    the input, and one whose boot or order cannot be told keep their row;
  - the explicit credentials (4648) that SYSTEM gives for the host itself up to 5 s
    before a Remote Desktop logon, by the same process, for the same account and
    address;
  - the credentials check (4776) before a logon or a refused network logon;
  - on a domain controller, the tickets it asks of itself (4768, 4769) for a Remote
    Desktop logon;
  - the explicit credentials (4648) behind a logon of the window manager or the font
    driver host;
  - the record that ends an MSI install (1033), beside its 11707, whose row gains
    the version, language, status and manufacturer;
  - a new local account's addition to the group None (4728), and a deleted one's
    removal from it (4729);
  - what the start of a PowerShell engine (Windows PowerShell 400) writes: the providers
    it loads (600), its console (40961, 40962) and its IPC listener (53504). A provider
    the engine loads later, even by hours, goes there too, and the row does not say
    when. The row is now put down to the account that a console's or listener's record
    names; it was `not determined`. These two are tied by process ID. Where the 400
    holds none (of the releases seen, only Windows 11 writes it), the one engine that
    started between a console's two records is taken for that console's, by time alone.
    Where no such record is tied, as with an engine whose record was written just before
    its console's first, they keep rows of their own and the engine's row stays
    `not determined`. The same holds where the input does not show the host's boot, and
    below `Windows.old`, whose boots noctuary does not tell. A provider that a module
    brings, such as ActiveDirectory, keeps its row.

  Source on the row names these events, and `Records` in JSON Lines marks each
  `taken in`. An indicator of such a record still matches, on the row it stands on,
  and case indicators are tested on it as on the row's own. In the accounts output the
  Source host of such a Remote Desktop session gains the client's name. That a
  record belongs to the act is inferred from the values they share and their times,
  so another act alike in these can be among them: the overview says so and counts
  the rows, as `run.log` does. Where the order or the nearest act cannot be told, the
  row stays.
- An anonymous network logon with no address goes to the noise file only on a
  workstation of Windows 7 to Windows 10 1607 and, on Windows Server 2012 R2, on a
  domain controller or a server in no domain. On any other host, or where its release or
  role is not determined, it stays.
- The host role tells a server in no domain on Windows Server 2012 R2 too, not on
  Windows Server 2022 alone.
- The C# source noctuary compiles as a run starts is in files of its own, `src\*.cs`,
  which the file list names; it was text in a file of functions. They are compiled
  together, so `run.log` has one `Helper` entry for them all and one for the console
  window's, where it had one for each helper.
- A run over a large collection is faster: the server collection under Run times in
  the README takes 4 min 33 s, where 2.1.0 took 22 min 32 s, and the workstation
  collection 3 min 15 s, where it took 3 min 57 s, with more read in both. Most of
  the work from an event record to its row is now done in that C# source, on typed
  objects in place of PowerShell hashtables. This changes no output.
- Crashes, hangs, MSI installs and updates, service time-outs and PowerShell engine
  starts and stops read in the knowledge base's words, and Details give its values
  first, with noctuary's others after them. So:
  - a crash (Application 1000) reads `a.exe failed with an error in module m.dll,
    exception c0000005`, a hang (1002) `a.exe stopped responding`. The program's
    full path is in Details, no longer in Descriptor;
  - a crash of `svchost.exe_SENS` reads `svchost.exe (read as service SENS)` in
    Descriptor. Details keep the name as recorded;
  - the program, module, exception, process ID and report ID of a crash or hang,
    the product code of an MSI install (11707) and the account of a PowerShell 800
    have labels of their own. The process ID is labelled as hexadecimal, which a
    record can give without `0x`;
  - under `Kind of hang`, Details give every kind that the Binary of a hang's record
    names, such as `likely not suspended or closed in time (Quiesce)`, in place of
    Binary's bytes (in JSON Lines the field is `HangType`). Where the bytes have another
    form, or begin with another kind than the record's own, they stay.
- A PowerShell pipeline that a Windows PowerShell 800 shows is put down to the
  account the record names, not to who was active.
- The indicators on a process's command line are now tested on the start of a
  PowerShell engine too (Windows PowerShell 400), whose `HostApplication` is the
  command line of the process it started in. An encoded command or a download
  shows there also where process creation was not logged with its command line.
  `HostApplication` can lack the line's double quotes, so an indicator that rests
  on one may not match; the overview says so where it matters.
- A known issue of 2.1.0 is withdrawn: that a process start only the Security log shows
  can stand some 10 s late after a restart. The late record is Sysmon's, and 2.1.0
  already goes by the time Sysmon gives for the start. The issue is taken out of the
  2.1.0 entry below; it was true of 2.0.0.
- Where the text of what an indicator is a sign of is over 101 characters, Descriptor
  gives the indicator's title (`matches: ...`), and the overview gives the whole text
  once, on the indicator's line under Indicator matches.
- More codes have words before them in Details: the Kerberos results of a 4768,
  4769 or 4771 (`no error (0x0)`), the encryption type of a ticket
  (`AES256-CTS-HMAC-SHA1-96 (0x12)`), eight error codes of a failed update of
  Defender's (`network timeout (0x80072ee2)`), and a refused logon's sub-status
  0xC0000380, `wrong PIN, a smart card's or another`.
- Details give the encryption type of every Kerberos ticket (4768, 4769), after the
  values that say most. Before, only a renewed one (4770) had it.
- A 4738 whose every attribute is `-` reads `User account X was written to, no change
  shown, by Y`, no longer `was changed`: the record does not say what was. One with
  an attribute given reads as before.
- A PowerShell provider's start (Windows PowerShell 600) reads `PowerShell provider
  ActiveDirectory started, by powershell.exe ...`, no longer `changed to Started`.
- A scheduled task's run that failed, or that Task Scheduler ended, says so on its
  row (TaskScheduler 103, 111, 202, 328, 329, 330): `, failed with error 0x8007052E`,
  `, ended by Task Scheduler: it ran longer than the task allows`. A task that did not
  start has a row of its own (101, 203), with the error.
- The run of a scheduled task that clean installs of Windows have, with the action they
  have under its path, goes to the noise file, whether it succeeded, failed or was
  ended. A run stays where its action is another one or, where clean installs of the
  host's own release were read, one seen on other releases alone. It also stays where
  somebody asked for it to be stopped (TaskScheduler 330), or where the last the input
  shows of the task before the run is its creation, or a change by an account not
  Windows' own. The records do not say who started a run: one that somebody asked for
  looks the same.
- The return code of a scheduled task's run is in hexadecimal in the Descriptor
  (`, return code 0x8007052E`) and both ways in Details
  (`2147943726 (0x8007052E)`).
- A Defender value that is only a reference to a message has that message's text
  before it in Details: `Quick Scan (%%806)`. The texts are those of one version of
  Defender; another version can word one differently. Where the text is not held, or
  is known to differ by version, Details says so: `%%827 (message not in the record)`.
- A Defender 5013 is described as `A change to an antimalware setting was blocked,
  ignored or reverted by tamper protection`.
- Where the Windows folder of an installation is not known, as with loose event logs and
  no SOFTWARE hive, no noise rule that asks for a file's whole path in that folder is met
  on that installation's records. Ordinary rows that 2.1.0 dropped then stay on the
  timeline, and the overview says so.
- Where a collection holds the System log twice, the host's clock is read from the
  one that reaches the highest EventRecordID, then the one with more records. It
  went by the number in the records' headers, which an export can count anew.

### Fixed
- An event record that two event logs' files hold, such as an older export of a log
  beside the log itself, or a record recovered from another log's file, is one
  record. It made two rows, could give one boot a second running period in the
  accounts output and could end an active window early. The row's Source names each
  file, Records in JSON Lines gives each place, and `run.log` counts the copies as
  `the same event record held again`. Two records are one only where every value of
  the event is the same; two that differ stay on two rows, each with a caveat.
- A PowerShell script block whose parts lie in two overlapping copies of a log is one
  row with the whole text.
- The noise rules on Windows' own programs go by the host's own Windows folder, and
  for a record of `Windows.old` by that installation's, no longer by `C:\Windows`;
  so does the narrower description of a group look-up. On a host with Windows
  elsewhere these ordinary rows now go to the noise file, and a program under
  `C:\Windows` there is no longer taken for Windows' own.
- A launch through a shortcut and the launch of what it opened are one row also
  where the host's clock was set back over them or their time is of unknown zone.
- A process start (Security 4688) that names a target account and is put down to
  its creator account now says so in Caveats where that reading is not shown on the
  host's release, or the release is not determined: `account: named as the
  process's creator, a reading not shown on this release`. It is shown from
  Windows 10 20H2 and Windows Server 2019 on, not from 21H2 as the 2.1.0 entry
  says.
- Two event logs whose paths are alike once the console writes `?` for characters its
  code page lacks are no longer given to one EvtxECmd process. Where they were, one or
  both failed processing.
- The loose fallback skips a subfolder as a collection only where it holds all
  seven files of a collection's root, by their names. One that holds some of them,
  such as a `log.json` alone, is read like any other folder.
- A Security 4781 that writes an account's name again unchanged is described as
  that, informational, and no longer as a changed name.
- A scheduled task's run whose records give `(NONE)` for the account is no longer
  described as "ran as (NONE)".
- An account whose host was renamed has, on a row whose records give its SID alone,
  the name of the row's own time. It had the first name the input gives, so a row
  after the rename named the host by its old name.
- An account that logs on under another name than its host's own records have, such
  as a Microsoft account's address or a domain's DNS name, has one name: the one its
  logoff writes. Its active windows and the rows put down to them had the name of the
  logon, and one row could give both. The logon's own row keeps the name its record
  gives. The overview's line on a SID of several names has the names that sessions
  end with too, and the times of the sessions' ends beside those of their logons.
- A logoff whose Security 4634 gives another logon type than its session's 4624
  did, as after a cached interactive logon, has both in Details:
  `interactive (2); cached interactive (11) in its logon`. In the accounts output
  a session known from a logoff of type 2 alone is `interactive or cached
  interactive (logon type 2, from the Security 4634)`.
- A Kerberos ticket record whose address is `::1` (4768, 4769, 4770) is read as a
  request from the domain controller itself. It is no longer listed as from
  another host, and its row is attributed as any other local action is.
- A crash or hang whose record gives its values without names now names its
  program, module and exception, where the text can be read in one way only. The
  text itself is left out of Details where every value of it stands there under a
  name, the app's package and the kind of a hang (`Quiesce`) among them. An error
  report of a program's crash, hang or leak gives that program as `P1`.
- A crash for which Windows names no module is no longer described as "in module
  unknown".
- The overview says that the account a TaskScheduler 106 or 140 names can be the
  one the task runs as or another, which the record does not tell.
- A record that gives SYSTEM by its SID alone is shown as `SYSTEM`. Where the first
  logon session of that SID names the computer's account, it was shown as that
  account. LOCAL SERVICE, NETWORK SERVICE and ANONYMOUS LOGON go by their fixed
  names in the same way.
- The Intake line of a zip that does not match its reference hash says that both
  hashes are listed above, no longer that they are in Warnings.

## 2.1.0 - 2026-12-26

Program execution joins the timeline: Prefetch, BAM, UserAssist and RecentApps,
with SRUM, Amcache, the ShimCache and MUICache looked up for their rows. The
outputs can also be written as ODS workbooks. noctuary now comes as an archive of
several files.

### Known issues
- A Security 4781 that writes an account's name again unchanged, as Windows does
  at setup for its built-in groups and accounts, is described as a changed name,
  with the same name twice.
- Processing PASS for a registry hive means that RECmd reported no damage. A
  hive damaged in part can lose values without RECmd printing a line.
- A process start (Security 4688) that names a target account can be put down to
  its creator account as `definitive` on every release of Windows. That reading
  is held only for Windows 10 21H2 and later and for Windows Server 2019 and
  2022.
- A launch through a shortcut and the launch of what it opened are two rows where
  the clock was set back over them or their time is of unknown zone. Each has a
  caveat.
- A record that two event logs' files hold makes two rows, each with a caveat.
  In the accounts output it can give one boot a second running period, or end an
  active window some seconds early.
- On a host whose Windows is not on `C:`, the noise rules that test the path of a
  program of Windows in an event drop nothing, so its ordinary rows stay on the
  timeline. The rules for Prefetch and BAM go by the host's own Windows folder.
- The loose fallback skips a subfolder that holds a file named as one at a
  collection's root, such as `log.json`. `not-read.csv` names the subfolder;
  given as the input, it is read.
- Two event logs whose paths differ only in characters the console's code page
  lacks both fail processing.
- A network logon from a public address is matched by "External Remote SMB Logon
  from Public IP" at high, though nothing on the row shows SMB. Most are the first
  half of a Remote Desktop logon, which has a row of its own.
- A scheduled task's run whose records give `(NONE)` for the account is described
  as "ran as (NONE)": the records do not name the account.

### Added
- Each run time a Prefetch file keeps, up to eight, is on the timeline as a
  process start. It is joined to the nearest Security 4688 or Sysmon 1 of the
  same program path within 2 s, whose time and values the row then has, and has a
  row of its own where there is none. Where a start or an exit has both a
  Security and a Sysmon event, this join and those of BAM and of launches, below,
  go by the Security event's time alone. Such a row is put down to the accounts
  active at the time. Details gives the file's run count on its latest run. A
  path the file's hash does not prove is labelled `by file name only`; where the
  file holds several paths that may be the program's, Details gives each and the
  row names the program alone. A run time the file holds more than once is one
  row with a caveat. `NTOSBOOT` and the files of names beginning `Op-` are no
  program's and make no row.
- Each program or app package BAM names in the SYSTEM hive, with the account it
  ran as and a time, is on the timeline. BAM does not say whether the time is a
  start's or an exit's. A value within 1 s of a start or an exit of the same
  program path is part of that row, the nearer one's, and of neither where both
  are as near; the account must be the same where a Security 4688 or 4689 names
  the one the program ran as. A value beside neither has a row of its own,
  `Program <path> was running as <account>`, put down to the accounts active at
  the time and not to the one it ran as. The same program, account and time held
  twice, as in two control sets, is one record. One RECmd recovered after its
  deletion has a caveat.
- Each launch of an `.exe` that a user asked for in the shell, from UserAssist and
  RecentApps in the users' `NTUSER.DAT`, is on the timeline. It shows that the
  user asked for the program, not that it started. A launch within 5 s of a
  start of the same program path (Security 4688, Sysmon 1 or Prefetch) is part
  of that row, the nearest one's, and of none where two are as near: Details
  gives when it was asked for (`Launch asked for`) and how often in all
  (`Launch count in UserAssist`, `Launch count in RecentApps`), and a start whose
  events name no account is put down to the user whose hive holds the launch,
  as `definitive`. A launch beside no start has a row of its own, `Launch of
  <path> was asked for in the shell`, informational, put down to that user. One
  that both keys hold for one user is one launch. A folder written as a GUID is
  resolved from the host's own registry; one that cannot be is joined to
  nothing.
- So is each launch that names no program: an app's ID (`Launch of <app ID> was
  asked for in the shell`) or an `.msc`, `.bat` or `.cmd` file. It is joined to no
  start by that name; a RecentApps entry that also gives the app's program is
  joined by that path. A launch through a shortcut is one row with that of what
  it opened, within 1 s in the same user's hive, and Details names the
  `Shortcut`; a shortcut with no such launch has a row of its own, which does not
  say what it opened. A launch of Microsoft Edge's or Teams' app ID within four
  minutes of a new profile's creation is `not determined`, with a caveat: clean
  installs hold one there that nobody need have asked for. A start that an event
  shows keeps the account the event names.
- A run time of a Prefetch file, a time of BAM's or a launch's time not known to
  be UTC on the host's release is joined to nothing, and has a caveat. The row of
  such a run time or time of BAM's is `not determined`; that of a launch is still
  its user's.
- A process start that only Prefetch shows has in Details the account the
  program ran as, `Runs as SID (via SRUM, by file name only)`, where SRUM's
  application timeline settles it: a period of that file name holds the start,
  and all of that name's rows in the input's SRUM databases are of one account.
  The row is not put down to that account. Nothing is taken where a SRUM
  database did not pass; `run.log` counts the starts that got no account, by
  reason.
- The rows of a process start, a running program and a launch asked for in the
  shell say in Details what else the input holds of the file at the program's
  path: from Amcache its SHA-1 (`File SHA-1`) and, where it is another name
  than the file's, its original name (`Original file name`); from the ShimCache
  when the file was last modified (`File last modified`); and from MUICache,
  only where Amcache has no entry of the file, its `Friendly name` and
  `Company`. Each is labelled `by path only`: it shows that a file was at that
  path, not that it ran, nor that it is the file that ran. Where a source holds
  several values for the path, all are given. Amcache's SHA-1 is of a file's
  first 31,457,280 bytes, so it is given only where the recorded size shows
  that this was the whole file. On a host with a `Windows.old`, a row takes the
  values of the installation that ran at its time, by the times of the two
  installations' event logs, and none where these do not tell. A path of a
  Prefetch file that its hash does not prove, and one on a network share, take
  nothing. `run.log` counts the rows that took values and those that did not,
  by reason.
- A program made for attack, such as `mimikatz.exe`, is looked for by its name in
  Prefetch, BAM, UserAssist and RecentApps too, so a row that only these show
  can have the match. The match is on the file's name alone, which any file can
  bear. Prefetch cuts a name to 29 characters; no name looked for is as long.
- An indicator on a process start that the program's path alone can meet, such
  as a `svchost.exe` outside `System32`, is tested on the path from Prefetch,
  BAM, UserAssist and RecentApps too, where the row has no Security 4688 or
  Sysmon 1. Prefetch and BAM give no drive letter, and some Prefetch files no
  folder: a row matches only where every path its record can stand for does.
  `run.log` counts the indicators that could not be told for that reason, and
  those not tested there because they need other values, such as the command
  line. On the row of a launch asked for alone the match reads `if it started,
  sign of: ...`, its title ends with `(if it started)`, and it adds no
  technique. All other indicators are still tested on events alone.
- Explicit credentials given for a logon on another host (Security 4648) are an
  indicator, at level low. It does not match where the target is `localhost`, the
  host itself by its full name, its short name or its computer account's, or
  where either account is a computer's. Where the target is an address the
  examined host held at some time the match stands, with a caveat.
- A start of `PsExec64.exe` is an indicator, at level medium, as one of
  `PsExec.exe` was already. The file's name alone is tested, in Prefetch, BAM,
  UserAssist and RecentApps too. Administrators use the program, so a match does
  not show an intruder. Where Sysmon gives the file's original name, the row has
  both matches.
- A start of `soffice.bin` in the folder OpenOffice 4 or LibreOffice installs to
  (`C:\Program Files (x86)\OpenOffice 4\program`,
  `C:\Program Files\LibreOffice\program`) is ordinary and no match of `Proc Exec
  (Non-Exe Filetype)`. Every other match on such a row stands, and so does this
  one for the same name in any other folder or on another drive, or where the
  drive cannot be told. A program that someone with an administrator's rights put
  at one of these paths loses the match too. `run.log` and the overview count the
  rows.
- A start or a run that Prefetch and BAM alone show, of `svchost.exe` (Prefetch
  only) or one of 44 other programs Windows starts as a matter of course, goes to
  the noise file. The program is told by its path in the host's own Windows
  folder, whatever its drive; on another path, or where the folder or its volume
  is not known, the row stays. So does a row with an event, a UserAssist or
  RecentApps entry, or an indicator match. Prefetch and BAM do not say who or
  what started a program, so a start by an intruder, or an intruder's service in
  `svchost.exe`, is dropped too where nothing else recorded it: each such row
  says so. The overview and `run.log` count the rows by rule.
- A file's SHA-1 can be given as a case indicator (`-IndicatorPath`). It matches
  the rows that have it from Amcache as `File SHA-1`. A hash that is only a part
  of a record's value is not compared.
- A process start's row says in Details when the process exited (`Exited`),
  where the start's own log file holds the exit: a Sysmon 5 by ProcessGuid, a
  Security 4689 by process ID and only where the System log shows both records
  to be of one boot. The exit keeps its own row, which says when the process
  started (`Started`).
- A start of `explorer.exe` that matches the indicator on its parent and has the
  values of the start Windows makes itself, when Explorer is started elevated
  with no shell running, says so in a caveat. The match and its level stand: an
  intruder can make the same values.
- The row of a Windows Error Reporting report names the crash (Application Error
  1000) or the hang (Application Hang 1002) it is of, by the report's ID, and
  gives its time in Details (`Application error`, `Application hang`). Where the
  values of the 1000 or the 1002 have no names, the ID is taken from their text
  and stands in the Details of the crash's or the hang's row.
- Where an indicator matches only by a pattern that may have read across lines,
  the row says so in one caveat, with the titles. EvtxECmd writes line breaks in
  a script or a command line as a comma and a space, so a pattern meant for one
  line can read on into the next.
- `-Ods` writes the outputs as two workbooks for LibreOffice Calc,
  `<host>_noctuary.ods` (overview, timeline and accounts output) and
  `<host>_noise.ods` (both noise files), beside the CSVs or, with `-NoCsv`, in
  their place. An output with more rows than Calc opens on a sheet goes on in
  further ones, which the overview, `run.log` and the console name. The name of a
  long value's file is a link to it.

### Changed
- A missing tool is reported, and in a prompted run asked about, before a zip is
  hashed for the intake check, no longer after it. An input that holds no file
  noctuary reads stops the run before the hash too, so that such a zip is
  STOPPED (exit code 3) without being checked against its reference hash.
- `-O` alone is no longer enough for `-OutputPath`, since `-Ods` begins with it
  too.
- noctuary is several files in one folder. `noctuary.ps1` is still the one to
  start; most of its functions are in `functions\`, the knowledge tables in
  `noctuary-knowledge.ps1`, and the indicators, as before, in
  `noctuary-rules.json`.
- A file list, `noctuary-files.sha256`, names each of these with its SHA-256, in
  place of the hash the script held of its rules file. A run stops if the list is
  missing, or if a file it names is missing or has another SHA-256, and `run.log`
  names the list with its own SHA-256. In a clone, `build\Write-FileList.ps1`
  makes the list.
- Where a run stopped on an error in one of the files in `functions\`, the
  place given is the line in that file.
- The shape of the knowledge tables is checked by the project's tests and no
  longer at the start of a run.
- The knowledge tables are taken from a later state of the knowledge base. Four
  things come from states later still: that `soffice.bin` is ordinary software,
  the programs Windows starts as a matter of course, the indicator on explicit
  credentials with the detection rules dropped beside it, and the one on
  `PsExec64.exe`. `run.log` names each state.
- A process start or exit that Sysmon alone recorded stands at the time Sysmon
  gives for the action, not at the time the record was written.
- A Sysmon record of a process start or exit is joined to the Security log's by
  that time, within 2 s, where 2.0.0 took the times the two were written, within
  30 s.
- Sysmon's own time is given as UTC on every release of Windows noctuary reads.
  2.0.0 did so on Windows 11 26H1 and Windows Server 2025 alone.
- The two records of a service install (System 7045, Security 4697) are joined by
  the service's path, within 1 s, where 2.0.0 took the name, within 10 s.
- Details of a System 7045 begins with the service's path, and calls the name
  that record gives `Service display name`, no longer `Service name`.
- An accepted remote desktop connection (RdpCoreTS 131) is one row with the
  listener's record (RemoteConnectionManager 261) and the connection's name
  (RdpCoreTS 65) only where it is the only one accepted over TCP in the second
  before them, in a log that begins before them. 2.0.0 took the nearest, which on
  a busy server could be another address's connection. The listener's record
  then has a row of its own, with no address and a caveat that it may be the same
  action as another row.
- A logon of the OpenSSH server's own account, `sshd_<number>`, is described as
  one and no longer as any service's logon.
- The account in a TaskScheduler 106 or 140 is labelled `User given`, no longer
  `Runs as`: the record does not tell whose account it is. A 106 that gives it as
  a SID is now read too.
- In a System 1074, the computer's name in brackets after the program's is taken
  off before an indicator on a program's name is tested. 2.0.0 matched such a name
  anywhere in the value, the computer's own included. Where other text stands
  beside the name, the indicator is not tested, and a caveat says so.
- The names that tell four kinds of record apart are compared in any letter case:
  `PSEXESVC.exe` in Security 4648, `rdpclip.exe` in Security 4688,
  `Zone.Identifier` in Sysmon 15, `BITS` and `TrustedInstaller` in System 7040.
  2.0.0 took them only as written here.
- A driver's install that only a System 7045 records (service type `kernel mode
  driver`) is described as a driver service's, at the level low. 2.0.0 gave it as
  any service's, at informational. Where a Security 4697 records the install too,
  the row takes the System 7045's time, and Details gives the service's type and
  start type as each record writes them, in words and as a number. An install in
  the form of Microsoft Defender's own (`MpKslDrv.sys` in a folder of its
  definition updates, by SYSTEM) is described as one, at informational: it comes
  again and again where Defender runs, and an intruder's driver can take the same
  form. Its Details leaves out the type and the start type, which that form has
  fixed: `kernel mode driver` and `demand start`.
- Details no longer gives a `-` that stands for no value in Security 4688: the
  domain of the Subject account, the name and domain of the Target account. Nor
  does it give the port in a Security 4648 of a logon to `localhost` from a
  loopback address, or from none the record holds. In Security 4798 and 4799 the
  `-` and `0x0` of a lookup whose program the record does not name are not given
  either.
- A user's groups looked up by `svchost.exe` as SYSTEM (Security 4798), and a
  local group's members by `svchost.exe` or `VSSVC.exe` as SYSTEM (Security
  4799), go to the noise file. The program's full path in `C:\Windows\System32`
  and the account are both tested.
- So do the lookups of more programs of Windows, by full path and account: a
  user's groups by `taskhostw.exe`, `LogonUI.exe`, `CompatTelRunner.exe` or
  `DeviceCensus.exe` as SYSTEM, and by `explorer.exe`, `taskhostw.exe`,
  `PickerHost.exe`, `RuntimeBroker.exe` or `SettingSyncHost.exe` of the account
  each runs as; a local group's members by `SearchIndexer.exe`, `srtasks.exe`,
  `CompatTelRunner.exe`, `msoobe.exe` or the Windows Modules Installer's
  `TiWorker.exe` as SYSTEM, and by `svchost.exe` as NETWORK SERVICE. A lookup by
  any other program or account, or one whose record names no program, stays on
  the timeline. One by an intruder's code inside such a process, or by a file put
  in its place, goes to the noise file too.
- The starts (System 7036) of 41 services that Windows starts and stops by itself
  go to the noise file, and the stops of 38 of them: those of `BITS`, `wuauserv`
  and `netprofm` stay. The service is told by the key name in the event's binary
  data, not by the name shown. The event does not say who started or stopped it,
  so a start or stop of such a service by a person or an intruder goes there too.
  Every other service's stays. So does a listed one's that is not set to run the
  file Windows sets for it on the host's release, by `ImagePath` and `ServiceDll`
  in the SYSTEM hive as it was collected, or that has no key there: the rule's
  line in the overview names it. On a release with no such values held, those of
  any other release do. A file replaced at the same path does not show. With no
  SYSTEM hive read the list alone decides, and the rule's line says so.
- The starts without an error (WMI-Activity 5857) of 15 of Windows' own WMI
  providers, told by path, go to the noise file. The event does not say what used
  the provider, so an intruder's use of one goes there too. A start with an error,
  and one of any other provider, `cimwin32.dll` among them, stays.
- Processing is WARN for a dirty SYSTEM, `NTUSER.DAT` or `UsrClass.dat` hive
  where a transaction log is missing or empty, gave no entry, or holds entries
  that were not applied. For SYSTEM 2.0.0 gave PASS where RECmd said that logs
  were applied.
- The SYSTEM and SOFTWARE hives below `Windows.old` are read too. The host facts
  still come from the current installation alone.
- Records are joined by what they name and when, wherever their files lie, below
  `Windows.old` too. What an upgrade ends is not carried over it: a process ID or
  a logon ID in `Windows.old` ties to none in the current logs, refused logons
  before it are not told as one row with those after it, nor counted before a
  later logon, and a scheduled task's run is not put down to a change of a task
  of that name on the other side of it. 2.0.0 could do the last two.
- Where the input holds nothing of `Windows.old`, the overview says so in one
  line, not in one for each kind of file looked for there.
- The overview counts the Prefetch files, SRUM databases, Amcache hives and
  RecentFileCache files read, a line for each of these the input holds, as it does
  event logs and registry hives, with those that failed and those not read.
- The overview names what the input holds that this release does not read and
  another Eric Zimmerman tool does, a line for each kind with that tool and the
  number of files: shortcut files, Jump Lists, ShellBags, Recycle Bin `$I` files,
  NTFS files such as `$MFT` and `$J`, browser history, Windows Timeline and User
  Access Logging databases. The line for ShellBags counts the user hives, whether
  or not one holds any. These files are no longer among `other files in the input`.
- `run.log` and the Processing check count records read, no longer event records
  alone: the run times of Prefetch files, the values of BAM and the launches of
  UserAssist and RecentApps are among them. The overview's kinds of record with
  none read name those that are no event's too.
- The refusal of an input with nothing to read names every kind of file noctuary
  reads. 2.0.0's named event logs and registry hives.
- RECmd also reads the values of BAM and the ShimCache, and the file each service
  is set to run (`ImagePath`, `ServiceDll`). Its batch file in `filters\` is now
  `RECmd-registry-values.reb`.
- Prefetch files are read with PECmd, those below `Windows.old` too.
  Processing is FAIL where PECmd does not read one, reads it only
  in part, or reads one whose end is lost; one that is zeros throughout is a
  Warning and not graded, `not read` in `run.log`, and Processing is FAIL where
  the run read no other file. A run whose input has Prefetch files needs PECmd,
  or `-WithoutTool PECmd`.
  A `.pf` file in a folder below the Prefetch folder is not read; `run.log` names
  it where PECmd wrote it out all the same.
- A SYSTEM hive is also read by AppCompatCacheParser, now one of the tools an
  input with a SYSTEM hive needs. The entries it writes out are checked against
  those noctuary counts in the ShimCache itself: Processing is FAIL where they
  differ, WARN where noctuary cannot count them.
- `Amcache.hve` is read with AmcacheParser, below `Windows.old` too, with its
  transaction logs and the `.db` files beside it. An input that holds one needs
  AmcacheParser, as one with event logs needs EvtxECmd. The Warnings and the
  overview say where the input holds none, and where
  `InventoryApplicationFile.db`, which holds the details of its files, is
  missing or empty.
- The `NTUSER.DAT` and `UsrClass.dat` of each folder of `Users`, below
  `Windows.old` too, are read for UserAssist, RecentApps and MUICache, and the
  SOFTWARE hive for the profile list and the folders of programs and shortcuts.
  The hives of Windows' own accounts are not read, and the overview says so.
- The JSON of EvtxECmd, RECmd, PECmd and RecentFileCacheParser is read in less
  time, and so are the knowledge tables.
- No more RECmd processes run at once than the machine has logical processors.
  2.0.0 started one for every hive at once.
- `RecentFileCache.bcf` (Windows 7 and Server 2008 R2), below `Windows.old` too,
  is read with RecentFileCacheParser, which an input holding one now needs. No
  row shows its entries yet. Processing is FAIL where its checksum is not right
  or the tool could not read it whole.
- SRUM databases (`SRUDB.dat`) are read with SrumECmd, those below `Windows.old`
  too, for the account a start ran as. An input that holds one needs
  SrumECmd, unless `-WithoutTool` names it. Processing is FAIL where SrumECmd
  lost rows of a table noctuary reads, and WARN where it read the database
  without its transaction logs.
- 40 detection rules that only name an action, or are the first step of a rule
  that counts over several records, are no longer shipped. 2.0.0 shipped them
  and did not use them.
- Four more rules, all of level informational, that 2.0.0 did use are no longer
  shipped: `pipe_created_powershell_execution_pipe`,
  `posh_pm_decompress_commands`, `proc_creation_win_conhost_legacy_option` and
  `registry_set_new_application_appcompat`. No detection rule of that level is
  left.
- A collection's event logs whose file name shows a log that no event noctuary
  reads is written to are no longer read. 2.0.0 read every `.evtx` in the folder.
  Archives and copies of the logs it reads, logs whose file name tells nothing
  and loose logs are read as before. Where the input holds none it reads, the
  overview and the Warnings say `event logs this release reads`, not `event logs`.
- EvtxECmd is given the event IDs noctuary reads (`--inc`), so `native\EvtxECmd`
  holds the records of those alone. 2.0.0 had every record written out and left
  the others out itself. A log's check is made on totals: the records noctuary
  counts in it, those EvtxECmd says it read, and those it wrote out or dropped. A
  log that fails says how many of its records were not read, no longer which is
  the first.
- Of several loose System logs, the one taken as the host's own is that whose
  records of an event noctuary reads reach the highest number; 2.0.0 went by
  every record.
- Where such logs are left out of an extracted collection, the others are copied
  into the working folder and read there, which is faster. 2.0.0 read them where
  they are.
- A value of Details over 1,000 characters, such as a script block, goes to a
  text file of its own in the run folder's `values\`. In every form of the
  outputs the field gives its length and the file's name instead. Before, the
  cell held it whole, past what LibreOffice Calc shows of one. The Descriptor
  gives the length alone, no longer the value's first 300 characters.
- The run reads those files again at its end. One that is gone or cannot be
  read, as an antivirus product may block or remove a script, makes Processing
  a WARN, named in Warnings and `run.log`.
- The warning on rows whose time is of unknown zone names each file they were read
  from, with its number of rows.
- Where the input holds a SYSTEM hive beside the one the host's name is taken
  from (one beside a collection, say), the overview and `run.log` show it and the
  name it gives. 2.0.0 showed it only where that name differs.

### Fixed
- Two records tied by a logon ID, such as a logon's (Security 4624) and that of
  its special privileges (4672), or the two logons of a split token, are joined
  where the System log does not show the boot of either, if they are in one log
  file and were written within 2 s of each other. Where the clock had been set
  back over them, or they were older than the System log, 2.0.0 left the
  privileges out and gave the two logons a row each.
- Where the input holds a change of a scheduled task whose order with the task's
  run cannot be told, the run's `not determined` says so. 2.0.0 said that the
  input does not show when the task was created or last changed.
- The date window's bounds as given stand on a line each, in the header, at the
  prompt and in `run.log`, and no longer pass the console's 80 columns.
- The console says `1 row`, no longer `1 rows`.
- The overview and `run.log` count the values taken from other actions, the
  processes' creators and the ends of logon sessions that could not be told.
  2.0.0 said that they were not counted.
- An active window whose logoff is in the input, but not whether it came after
  the logon, says that its end cannot be told. 2.0.0 said that its end is not
  recorded, or nothing where the host was shut down later.
- The records of one Windows Error Reporting report make one row, at the time of
  the first. The report's ID is taken from a record whose values have no names
  too, and stands in Details. 2.0.0 made a row for each record.
- The 11 indicators on a Windows process started by an unexpected parent, such as
  `svchost.exe` by another than `services.exe`, no longer match where Sysmon did
  not record the parent's name: `ParentImage` is `-`, `?` in older logs, or empty.
  In 2.0.0 such a match is false. Where the name is `-` or `?` and no Security 4688
  of the start gives it, the row has the caveat `parent name not recorded`.
  A converted detection rule that does not leave these values out itself can still
  match.
- Nine converted detection rules no longer match on a value that Sysmon writes
  where it has none: six on a process start whose parent, or its command line, is
  `-` or `?`, and three on a Sysmon 3 or 8 whose program is `<unknown process>`.
- A Remote Desktop session's record (LocalSessionManager 21, 22, 24 and 25) with
  an empty address no longer shows T1021.001: it does not say that the session
  came from another host.
- `<unknown process>`, which Sysmon writes where it cannot name a program, is no
  longer given as the program's name. The name in the Security 4689 of the same
  exit is given instead, where there is one.
- Where the host audits service installs, the install of a service whose display
  name differs from its name makes one row, with both names in Details. 2.0.0
  made two.
- A process start recorded by both Sysmon and the Security log makes one row
  where Sysmon's record was written first. 2.0.0 made two.
- A row whose records name no account is no longer put down to the OpenSSH
  server's own account (`VIRTUAL USERS\sshd_<number>`) by active window: its
  logon sessions open none, told by their SID.
- A process start (Security 4688) whose parent name is empty no longer carries
  the caveat `parent name not recorded: indicators not tested`: the empty name is
  read as naming no parent (inferred), and the indicators are tested on it. An
  empty command line is still read as not recorded.
- In a cut event log, the record the file is cut in no longer sets the first
  time of the log's time span: where that record gave a false time, such as
  1601-01-01, the overview showed the log as starting then. It is no longer
  counted among the log's records either, and a channel that only it names no
  longer keeps a loose System log from being taken as the host's own.
- A file the collector could not read a range of, and stored whole with zeros
  there, is Processing WARN, and named in the Warnings and as `Part read` in
  `run.log`. So is a file that grew while it was copied and whose copy was cut or
  read short. 2.0.0 read both and could give PASS.
- The line on a cut file says that the rest was not read, and that up to 1 MiB
  before it may be zeros that are not the file's.
- A file rebuilt from the collector's index with a gap inside it, not only at its
  end, is named in the Warnings and in `run.log`, with no grade.
- A value made up only of characters that Windows' text comparison passes over,
  such as a NUL, is no longer taken as empty, and one that holds such a character
  no longer as the value it otherwise equals (`-`, an account's name, a SID). In
  2.0.0 such a value could be left out of a row, or put records together that do
  not belong together.
- Three lines on limits in the overview, on event logs that fail Processing and
  on files the collector could not read a range of, stand only in a run with such
  a log or file. 2.0.0 gave all three wherever Processing was not PASS.
- Details gives the process ID of a permitted network connection (Security 5156)
  from Windows 11 25H2 too, whose records spell the field `ProcessId`. 2.0.0 left
  it out without a word.
- A hive with pages of size 0 after its last bin, and other data after them, no
  longer makes Processing FAIL. RECmd counts such pages as read and says that the
  bytes read are not the hive's length. That line is no failure where the hive is
  not dirty, its bins follow one another up to the end its header gives, and
  RECmd read each of them; anywhere else it still is, and the problem gives the
  offsets.

## 2.0.0 - 2026-12-23

A rewrite. noctuary takes one Windows host's triage collection, runs EvtxECmd
and RECmd over it and writes a timeline of actions, where 1.0.6 wrote one CSV
per event log.

### Known issues
- On a host running the OpenSSH server, a row whose records name no account can
  be put down to `VIRTUAL USERS\sshd_<number>`, the server's own account and not
  a person's.
- Processing PASS for a registry hive means that RECmd reported no damage. A
  hive damaged in part can lose values without RECmd printing a line.
- A process start (Security 4688) that names a target account can be put down to
  its creator account as `definitive` on every release of Windows. That reading
  is held only for Windows 10 21H2 and later and for Windows Server 2019 and
  2022.
- A process start stands at the time its record was written, which just after a
  restart can be some 10 s after the start. Where the host also ran Sysmon and
  the Sysmon 1 was written before the 4688, the one start makes two rows.
- A record that two event logs' files hold makes two rows, each with a caveat.
  In the accounts output it can give one boot a second running period, or end an
  active window some seconds early.
- One Windows Error Reporting report makes a row for each of its records.
- The install of a service whose display name differs from its name makes two
  rows, one from System 7045 and one from Security 4697, where the host audits
  service installs.
- A scheduled task's run whose order with the task's changes cannot be told
  gives the reason "the input does not show when the task was created or last
  changed", though the input holds the change. Its attribution, `not
  determined`, is right.
- A logon session whose end could not be tied to one record says that its end is
  not recorded. Such undecided ties are counted for joins, not for session ends
  or for records looked up from another row.
- The loose fallback skips a subfolder that holds a file named as one at a
  collection's root, such as `log.json`. `not-read.csv` names the subfolder;
  given as the input, it is read.
- Two event logs whose paths differ only in characters the console's code page
  lacks both fail processing.
- A long PowerShell script block stands whole in Details. It can pass what Excel
  holds in one cell (32,767 characters) and what Python's `csv` module reads by
  default (131,072).

### Added
- Input: a Velociraptor `Windows.Triage.Targets` collection (SANS_Triage),
  zipped, split over zip parts or extracted; any other folder or file by the
  loose fallback, which chooses files by name. One host a run.
- Intake check: a zip, or a split zip read as one, against the SHA-256 in its
  collector's log. A mismatch is FAIL and nothing is analysed; an input with no
  such hash makes intake WARN. Where no hash vouches for a zip, each entry the
  run reads is checked against its CRC-32, the others are not.
  `-SkipIntakeCheck` skips the check against the log; intake is then WARN.
- Timeline: one row an action, its records joined, with criticality, account,
  attribution, ATT&CK tactics and techniques, indicator match, caveats and
  source. Times are in UTC, marked `Z`, and in the host's local time where its
  zone is known; a time of unknown zone is not converted and has no `Z`.
- Attribution: the account the records name, else the accounts with an active
  window at the action's time, else `not determined` with the reason. For a
  scheduled task's run it is the account a record names as having created or
  last changed the task, else the accounts active at that time, never those
  active at the run. Where no record names who acted, an action that came from
  another host, or that the system may have carried out by itself (a task's
  update among them), is `not determined`.
- Accounts output: each account's active windows and the host's running periods.
- Indicators of bad behaviour, most converted from Sigma and Hayabusa rules and
  read from `noctuary-rules.json`, which must stand beside the script.
  `-IndicatorPath` adds case indicators: file names, addresses, accounts.
- Noise rules: rows known to be ordinary go to a noise file, with the rule that
  dropped them. A row with an indicator match is never dropped.
- Refused logons that follow one another from one place, for one account, logon
  type and reason are one row, with their number, first and last. A logon that
  got in directly after refused ones says so.
- Host facts from the SYSTEM, SOFTWARE and SECURITY hives: name, release, time
  zone, role, domain, Entra ID join and IPv4 addresses. A hive with pending
  transaction logs is read with and without them.
- Overview: warnings, counts, indicator matches, other hosts, what was searched,
  what each noise rule dropped, and the gaps in the knowledge the run rests on.
- Verdict on two checks, intake and processing. Processing fails for an event
  log where EvtxECmd wrote out fewer records than the log holds or gave an error
  for it. Exit codes: 0 PASS, 1 WARN, 2 FAIL, 3 STOPPED (a refusal among its
  causes).
- `run.log`: the script's version and SHA-256, when, by whom, where and on what
  it ran; each tool's path, version, SHA-256 and signature; each file's outcome.
  `not-read.csv` lists what was found and not read, with the reason.
- Command line: `-InputPath`, `-OutputPath`, `-StartUtc`, `-EndUtc`,
  `-ToolsFolder`, `-WithoutTool`, `-IndexLimit`, `-IndicatorPath`, `-JsonLines`,
  `-NoCsv`, `-SkipIntakeCheck`. Without parameters it prompts, as 1.0.6 did.
- JSON Lines output (`-JsonLines`), with each record's place in the tool output.
- Optional Timeline Explorer plugin with default layouts.
- `THIRD-PARTY-NOTICES.txt`: the licences of ATT&CK, the detection rules and the
  plugin's third-party code.

### Changed
- Needs Windows PowerShell 5.1 in FullLanguage mode, and RECmd as well as
  EvtxECmd where the input holds a registry hive.
- Every `.evtx` file in the collection's event log folder is read, and that of
  `Windows.old`, where 1.0.6 read 14 logs by name. Events read go from 92 to
  285, among them Sysmon, Defender, process creation, share access and directory
  changes.
- Records that only add to an action another record shows make no row of their
  own: Security 4608 and 4672 (but SYSTEM's own), System 9009, RdpCoreTS 98 and
  131 over UDP, RDPClient 1102, RemoteConnectionManager 1149,
  LocalSessionManager 21 to 25 and 41. Without the Security log, a Remote
  Desktop logon that only these show is not on the timeline. `run.log` counts
  such records.
- EvtxECmd runs without an event or date filter, and its whole output is kept in
  the run folder with RECmd's. 1.0.6 kept filtered CSVs and deleted those of 306
  bytes or less.
- The date window is applied after the tools have run. It takes seconds and
  fractions of a second, `T`, `Z` and `+00:00`, and keeps a time not known to be
  UTC where it could fall inside the window in some zone.
- Tools are looked for in `-ToolsFolder`, else on `PATH`; a prompted run then
  asks. The script's own folder is no longer looked in.
- The run folder is `noctuary_<yyyyMMddTHHmmss>Z`, by default in the current
  directory, else beside the script, else in `%TEMP%`. One that would put it
  inside the input or the Windows folder is passed over.
- The window is held open at the end only where it would close with the run.

### Fixed
- Events are matched by provider and event ID. 1.0.6 matched the ID alone, so
  another provider's event of the same ID in that log came out too.
- An error from EvtxECmd, or a log it did not read in full, no longer passes
  without a word.

### Removed
- Live-host analysis: a blank answer no longer reads the analysis machine's own
  event logs, and an input inside its Windows folder is refused. Collect the
  host first.
- Map sync before a run. noctuary makes no network connection of its own; keep
  EvtxECmd's maps current yourself.
- Events no longer read: Application 1042; Security 507, 1101 and 4609; Winlogon
  811 and 812; WinRM 8, 15, 16, 33 and 168. EvtxECmd's output in the run folder
  still holds them.
- `EvtxAnalyser.bat`.

## 1.0.6 - 2026-10-13

### Fixed
- An invalid date no longer makes the whole run repeat with the bad date
  passed to EvtxECmd; only that prompt is asked again.
- After an invalid entry, a blank answer again selects the default EVTX
  directory or an unbounded date.
- Output folder timestamp is UTC, marked `Z`, and no longer depends on
  regional date/time settings (no space in the name before 10:00).
- Dates must be real (month, day incl. leap years, hour, minute) and the end
  not before the start.
- Paths: quoted input ("Copy as path") and `!` are accepted; the default EVTX
  directory follows `%SystemRoot%`; no error when EvtxECmd writes no CSV.
- A header-only CSV that cannot be deleted is reported as such, not as
  deleted.

## 1.0.5 - 2026-01-15

### Added
- Security: 4768, 4769 (Kerberos TGT and service ticket requests).

### Fixed
- Output folder timestamp no longer uses `wmic`, which is not present on current
  Windows 11 releases.

## 1.0.4 - 2025-03-14

### Added
- Blank EVTX directory defaults to `C:\Windows\System32\winevt\Logs`; the
  directory is checked to exist.
- Date input: start and end are each optional (blank = unbounded), date-only
  input is accepted (start 00:00, end 23:59), format is validated.
- Header-only CSVs (306 bytes or less) are deleted after parsing.
- System: 9009. TerminalServices-LocalSessionManager/Operational: 23.

### Changed
- Removed the "All time / specific date range" menu in favour of the optional
  start and end prompts.

## 1.0.3 - 2025-02-18

### Added
- Application: 1022, 1033, 1034, 1042, 11707.
- SmbClient/Security: 31001. TaskScheduler/Operational: 106, 140, 141, 200, 201.
- Security: 507, 4697, 4698, 4699, 4700, 4701, 4702.
- System: 7035, 7036, 7040.

## 1.0.2 - 2024-09-26

### Added
- EvtxECmd.exe is looked for next to the script, otherwise its directory is
  prompted for.
- Output goes to a timestamped `EvtxAnalyser_<timestamp>` folder next to the
  script, created only when a log is parsed.
- Logs missing from the EVTX directory are skipped.
- EvtxECmd maps are synced only when 1.1.1.1 answers a ping.

### Changed
- Logs, event IDs and output names held in one indexed table, processed in a
  loop.

## 1.0.1 - 2024-09-25

### Added
- Optional date range (UTC) passed to EvtxECmd as `--sd` / `--ed`.

## 1.0.0 - 2024-09-19

### Added
- Banner with script name, version, author and requirements.

### Removed
- Merged `combined_output.csv`.

## 0.9.0 - 2024-08-22

### Added
- First version: runs EvtxECmd against a user-supplied EVTX directory with a
  per-log event ID filter, one CSV per log, and syncs EvtxECmd maps first.
- Logs: System, Security, PowerShell/Operational,
  RemoteDesktopServices-RdpCoreTS/Operational,
  TerminalServices-LocalSessionManager/Operational,
  TerminalServices-RDPClient/Operational,
  TerminalServices-RemoteConnectionManager/Operational, Winlogon/Operational,
  WinRM/Operational, WMI-Activity/Operational, Windows PowerShell.
- Merges all CSVs into `combined_output.csv`.
- Must sit in the same directory as EvtxECmd.exe; output goes there too.
