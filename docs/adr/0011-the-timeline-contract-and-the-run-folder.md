---
status: accepted
date: 2026-12-07
---

# The timeline contract and the run folder

## Context and Problem Statement

This decision is for noctuary, the analyser, in its 2.x releases. Each
release brings a part of the design: the README says what the current
one reads and writes.

The analyser writes three outputs of its own for one examined host: the
timeline, the accounts output and the overview, with two noise files
beside them holding what its noise rules dropped (the programs output is
the fourth, added 2026-12-27, below). Their columns,
formats and file names are what an analyst, and any program reading
them, relies on from one release to the next.

Two kinds of reader open them. Experienced incident responders come
first, in this order: Timeline Explorer with a plugin and layout made
for these files, LibreOffice Calc with ODS, Timeline Explorer with the
CSV alone, Calc with the CSV. Agents that run the analyser at an
incident's outset and start from its results come second.

In the project's tests of Timeline Explorer 2026.11.0 and LibreOffice
Calc 26.8.3, on Windows 11:

- Timeline Explorer's grid showed one line per row in every form
  tested; its details pane showed CR LF and LF inside a value as lines,
  and its search and filter matched across them; a lone CR was lost in
  every view tried.
- Timeline Explorer opened neither a JSON document (`.json`) nor a
  JSON Lines file (`.jsonl`) as JSON: its generic plugin split both as
  delimited text.
- A Timeline Explorer plugin of the project's own, unsigned, loaded
  and matched its header; it typed a time column (date filter, sort by
  instant), loaded a "not determined" token as an empty cell, and its
  default layout carried whole-row colour rules. A layout rule named
  `Format0` clashed with an analyst's global rule of the same name on
  a column the file had, and the file did not load; Timeline Explorer
  names the rules it makes `Format0`, `Format1` and so on.
- Calc showed every line of an ODS cell at optimal row height; a tab
  in an ODS cell copied out of Calc as U+0001. Its CSV import, with
  the character set left at Automatic, read UTF-8 without a byte order
  mark as ISO-8859-1.
- In LibreOffice Calc 26.8.3.1, run headless on Linux (amended
  2026-12-12): a sheet holds at most 1,048,576 rows, and rows past
  that were dropped on load without a message; a date-time cell keeps
  about six fraction digits of a second at today's dates and shows at
  most five, rounded; a cell of 99,005 characters was kept whole,
  though Calc shows at most 32,767 characters of a cell; a row is at
  most 115.596 cm high, about 255 lines at the default font; a sheet
  at the row limit, each row two lines, loaded and exported in 63.0 s
  with row heights left to Calc and 18.4 s with heights written in the
  file.

An examiner will ask:

- what each column holds, and how a row's source can be found again;
- how times are written, and which times were converted;
- what a line break inside a cell does in each reader;
- what a colour on the timeline means, and where it is shown;
- which files a run writes, under which names, and in which formats;
- what may change between releases without notice.

## Considered Options

The timeline's columns:

- The analyser's own fourteen columns, Source last.
- l2tcsv's or ForensicTimeliner's header, which Timeline Explorer's
  built-in plugins type and colour.

Source:

- The artefact and, for each record, its place in the kept native
  output (file and line, row or item).
- The artefact and the record's own identity in it (an event record
  number, an MFT entry, a key and value name).
- The artefacts as one analyst names them to another, with no record
  locator.

A line break inside a cell:

- No breaks: values joined on one line, a break shown as a control
  picture.
- Real breaks, inside Details only.

A value of Details too long for a cell, such as a script block (added
2026-12-23):

- Whole in the cell, whatever its length.
- Cut in the cell, the rest in the tool output alone.
- Whole in a text file of its own, which the cell names.

A form for agents:

- CSV only.
- JSON Lines beside the CSVs on every run.
- JSON Lines when asked for, with a choice to leave the CSVs out.

ODS:

- One workbook holding every output.
- One file per output.
- Two workbooks: the outputs an analyst reads, and the noise files.

An ODS sheet with more rows than Calc opens (amended 2026-12-12):

- Further sheets in the same workbook.
- The output's rows in the CSV only.
- The ODS form refused for that output.

Times in ODS (amended 2026-12-12):

- Text, as in the CSV.
- Date-time cells, cut to what Calc shows exactly.

ODS row heights (amended 2026-12-12):

- Optimal, every line of Details shown.
- Written by the analyser, as many lines as Details has up to four.

A time stated in a zone other than UTC:

- Converted to UTC, the basis named.
- Placed unconverted, without a trailing `Z`.

The examined host's name:

- In the run folder's name and the file names.
- In the file names only.
- Neither.

A byte order mark on the CSVs:

- None.
- One, so that spreadsheets read UTF-8 when the file is opened
  directly.

Colour:

- None.
- Whole rows, by tactic or by criticality.
- Cells, each coloured column with colours of its own: Tactics by
  tactic, Criticality by level.

The tactic that colours a Tactics cell, where a row has several:

- The first in ATT&CK's matrix order.
- One fixed for each kind of action.
- The tactic the row's strongest technique serves in that action.

An action that crosses hosts, in `Host`:

- The examined host alone, the other host in Details.
- Source and destination, each by its host name alone.
- Source and destination, each by every name and address its records
  give.

Another side whose address is one of the examined host's own, as the
host facts give them (added 2026-12-20):

- The action taken as not crossing hosts, `Host` naming the examined
  host alone.
- `Host` and the techniques unchanged, a caveat on the row.
- Nothing said.

A side of such an action that its records do not name:

- `not determined (<reason>)` in its place.
- `?` in its place, the reason in Caveats.

Refused logons in number (added 2026-12-22):

- One row for each attempt.
- One row for the attempts that follow one another, alike in place,
  account, logon type and reason.

A logon that got in directly after refused ones (added 2026-12-22):

- Shown by the overview alone.
- Said on the logon's own row too, with their number: of all refused from
  its place, or, amended 2026-12-30, its own account's and beside them those for
  other accounts.

## Decision Outcome

Chosen options: the analyser's own columns; Source as artefacts an
analyst names, with record locators in the JSON Lines form only; real
line breaks in Details only; JSON Lines when asked for, with the CSVs
optional; two ODS workbooks; times converted; the host in the file
names only; no byte order mark; colour on the Tactics and Criticality
cells, the tactic the action serves; an action that crosses hosts as
source and destination, each side by every name and address its
records give, a side they do not name as `?` with its reason in
Caveats (amended 2026-12-08); in ODS, further sheets past Calc's row
limit, times as date-time cells, and rows of up to four lines
(amended 2026-12-12); refused logons that follow one another as one row,
and a logon that got in directly after some saying so on its own row
(added 2026-12-22); a long value whole in a text file of its own (added
2026-12-23). Because the timeline is read
first in Timeline Explorer, where the grid shows a row's first line
and the details pane is where a long value is read; because Source is a
quick reference an analyst reads in passing, as a report would cite it,
not a record locator; because a JSON form costs the analyst nothing only
when it is not written for a run no agent reads; because the noise is
kept for checking, not read by default, and a large noise sheet would
slow the opening of the results; because a time placed unconverted
cannot be sorted with the rest; because an analyst may combine the
outputs of runs on several hosts in one folder; and because every
CSV the analyser writes is read by programs as well as people, and
common CSV readers that are not told of a byte order mark take it into
the first column's name (Python's `csv` module on a file opened as
plain UTF-8; Node's csv-parse with its default settings). Colour goes
on cells, not rows, so that each column keeps colours of its own and
tactic and criticality show at once; it follows the tactic the action
serves, because MITRE defines no main tactic for a technique (it lists
a technique under each tactic it can serve), and the same technique
can serve one tactic in one action and another in the next. Neither
MITRE nor any rule engine, timeline viewer or security platform
examined defines colours for tactics. A crossing names both sides
because an analyst follows it to the other host and filters on that
host's name or address, either of which a case's indicators may carry;
values are written as the records give them, since a lookup made at
analysis time says what a name resolves to then, not when the action
happened. An unnamed side is a mark rather than the full token because
`Host` is a narrow column read at a glance, and the reason is kept on
the row (amended 2026-12-08). A side whose address is one of the
examined host's own gets a caveat and no more, because the registry
gives the addresses the host last held, not when it held each, and
under DHCP another machine may have held the same one when an older
record was written; saying nothing would let a connection the host made
to itself read as one from another host (added 2026-12-20). A long value has a
file because Calc shows at most 32,767 characters of a cell, a script is
read in a text editor and not in a grid, and one value of that length
pushes the row's others out of view; it is cut at a length far under
Calc's so that the row stays readable (added 2026-12-23). In ODS,
rows past Calc's limit go on in further sheets because Calc drops them
silently and every row must
stay in the form the analyst chose; times are date-time cells so that
Calc filters and compares them as times, cut to five digits so that
what it shows is the CSV's value less its last two digits, never a
rounded one; and rows are at most four lines high so that the sheet
scrolls as a table, the full value staying in the cell for search,
filter and copy, and because Calc otherwise works out every row's
height each time the file opens. The noise workbook is kept for
searching, not reading, so it takes no time on row heights or colour
(amended 2026-12-12).

- **Columns**, in order: `Time (UTC)`, `Time (host local)`,
  `Criticality`, `Host`, `Account`, `Attribution`, `Tactics`,
  `Descriptor`, `Details`, `Techniques`, `Indicator match`, `Caveats`,
  `Time label`, `Source` (amended 2026-12-16: `Criticality` and
  `Indicator match` were `Priority` and `Known-bad`, the knowledge
  base's words taking their place). There is no row ID: the order is
  fixed, and Timeline Explorer numbers its lines. `Time (host local)`
  comes from the host's zone setting, `not determined (...)` where the
  UTC time or the zone is not known. `Host` names the examined host, or
  the source and destination where an action crosses hosts. `Account`
  names the accounts the action is attributed to, joined by `; `, each
  with its domain where the record gives one (`CORP\anna`): for a
  logon, or a logon session reconnected, disconnected, switched away
  from or back to, locked (added 2027-01-01) or ended, the session's own
  account, with the account that requested a logon in Details; for any other action the
  account that acted, with an account acted on, or one a process runs
  as, in Details (reworded 2026-12-21: it had read "the accounts that
  acted", which for a logon could be taken as the requesting account,
  often the computer's). `Attribution` is `definitive`, `most likely
  (...)` with its reason (added 2027-01-01), `active window
  (W12; W15)` naming the accounts output's active windows, or `not
  determined (...)`; which of them a row gets is under
  "Attribution" below. `Tactics` and `Techniques` give each ID with its
  name, techniques strongest first; Tactics gives first the tactic the
  row's strongest technique serves in its action, then the row's other
  tactics in ATT&CK's matrix order; where the knowledge base does not
  state that tactic, the cell starts with `not stated`, then gives all
  the row's tactics in matrix order, so that the first is not taken for
  it (added 2026-12-22). The knowledge base can tell that tactic by the
  record's values: its inference, since ATT&CK lists the technique under
  each and names none, which the overview says once; where it says that the record does not tell, or that
  the action serves two at once, the cell starts with `not told` in the
  same way (amended 2026-12-27). `Indicator match` names the indicator,
  or `case indicator: <value>`, and is empty where none matched.
- **Attribution** (added 2026-12-21). It answers whom an analyst would
  put the action down to, in one order for every kind of action: the
  account its own data names, else the accounts active then, and `not
  determined (...)` only after both (added 2026-12-22). The action is
  the act someone is responsible for: for what is set up to run later,
  its setting up or last change, never its run (added 2026-12-22). An
  account that the row's own records, or a cross-reference the
  knowledge base holds, name as having acted is the attribution,
  definitive, wherever it acted from. So is one that a record taken in
  names (ADR 0012) where the row's own records name none, as in the
  start of a PowerShell engine, also where the knowledge base gives the
  rule that ties the two in words alone (added 2026-12-27). A lock
  (Security 4800) is put down to the account of the session that was locked,
  as a logoff or a disconnect is to its session's own. The record does not say
  who locked it, and the accounts active then can be two, or another than the
  one whose session it was (added 2027-01-01). A use that SRUM
  counts is its user's, where the account SRUM names is a user's, told by the
  beginning of its SID: SRUM names who ran the program, also where two people
  were active or no active window is known. It is `not determined (...)` where
  SRUM names one of Windows' own accounts or none, never the accounts active
  then: nothing in it shows a person's act. A program that a scheduled task or
  a service ran as a user stands under that user too, since SRUM does not say
  who set it up (added 2026-12-27); a use that a task's run is shown with (ADR
  0012), of a user's account or one of Windows' own, has no row of its own and
  does not change whom the run's row is put down to (added 2026-12-31).
  A use under a user of Windows' own `taskhostw.exe` or `cleanmgr.exe`, in
  System32 of the host's Windows folder, is `not determined (...)`, with the
  reason: Windows runs scheduled tasks in the first, and nothing in such a use
  shows an act of the person; the second can have been started by the person or
  the disk clean-up task SilentCleanup. One of `cleanmgr.exe` stays the user's
  where that user's hive holds a launch of it in its span (added 2026-12-31).
  A row timed only by
  a tool's column with no established meaning is the exception: it is `not
  determined (...)`, never definitive (ADR 0001). A failed logon is the
  requesting account's where that is a person's, neither the host's own
  nor a system account; else its records are taken as naming none. The
  account tried is never its attribution. Where none is named and the
  action came from another host, the attribution is `not determined
  (...)`, never the accounts active on the examined host, since who
  acted was on the other host; so too for a failed logon whose records
  do not say where it came from. An account whose part in the action
  the knowledge base does not say is in Details, labelled so, and names
  nobody (amended 2026-12-22). An account a record gives by its SID
  alone is written by its fixed name where it is one of Windows' own
  with one (SYSTEM, LOCAL SERVICE, NETWORK SERVICE, ANONYMOUS LOGON),
  since a logon of SYSTEM's SID can name the computer's account
  (amended 2026-12-27); else by the name its logon sessions give the SID
  at the row's time, that of the last session's start or end up to it,
  else of the first after it, since an account has another name once it
  or its host is renamed (amended 2026-12-27); else by that of a record
  of the account's own creation, change, deletion or group listing, else
  by its SID; a group's member given so has its name before the SID,
  `name (SID)`, in Details too (added 2026-12-22, extended 2026-12-22),
  and its name alone in the Descriptor, as has the account a program ran
  as; with no name known the SID stays there (amended 2026-12-31). The
  SID in an event's header has its account's name before it in Details
  in the same way, unless another entry there names that account: it can
  be the only account a row's records give. The name puts nobody in
  Account: on many kinds of record that SID does not settle who acted
  (added 2027-01-01). A SID
  that is part of a path, a key or a file's name is left as it is. A
  logon session's
  account has the name its logoff writes where that is another than the
  logon's own record does, which can be a Microsoft account's address or
  a domain's DNS name: the host's other records have the logoff's. With
  no logoff read, it has the name another session of the same SID and
  the same name at the logon ended with, else the logon's. The logon's
  own row keeps the name its record gives, and the overview lists each
  name of a SID with the first and the last start or end of a session
  that gives it (added 2026-12-27).
  An account of an Active Directory domain has one form of its name,
  `CORP\anna`, the short name in capitals, whichever of the domain's two
  names a record writes: Windows writes `CORP.EXAMPLE\anna` at a Kerberos
  logon, `anna@CORP.EXAMPLE` in a 4769 or 4770 and `corp\anna` at the
  logoff, and one person's rows stood under three accounts. The two names
  are tied by the domain's part of the SID (S-1-5-21-a-b-c, inferred): for
  the host's own domain by its SECURITY hive; for any other, and with no
  such hive, by the names that records give beside such a SID, where one
  with a dot and one without are left once the host's own name and
  `MicrosoftAccount` are taken out. With a third name there is no tie, and
  the first label of the DNS name and a refused logon make none. A
  record that gives no SID, or SYSTEM's, goes by the domain's name
  alone. A short name that stands beside two domains' SIDs is given to
  neither's accounts, since two of them would stand under one name.
  Without a tie the name stays as the record has it; so does that of a
  refused logon, whose account need not be there. A user principal name
  is never read so: what stands before its @ can be another than the
  account's name. Details keep the record's name, as `Account in the
  record` where they do not give it otherwise and it differs by more
  than letter case; a case indicator in either form is met; `run.log`
  lists the names tied (added 2026-12-31). Where no account is named as having
  acted, and every account the row's records and cross-references do
  name, in whatever part, is one of Windows' own, the row is `not
  determined (...)`, never put down to the accounts active then, with the
  account in Details: a start that SRUM says ran as SYSTEM is one such.
  Such a row shows no act of the person signed in, and naming them read as
  if it did. The cost is the few rows with a person behind them, such as
  what an installer they started ran as SYSTEM; the installer's own rows
  name them (added 2026-12-28; until then such rows went to the accounts
  active then). Windows' own are those told by their SID or fixed name,
  and the examined host's own computer account, told by the host's name,
  never by a `$` alone. The account an installed service is to run as and
  the service a Kerberos ticket is for do not count, nor does the SID in a
  record's header where its part is not known, bar that of a change of the
  clock or of a finished installation. A task's run and an action from another host keep their own rules.
  Any other row whose records name no account as having acted is attributed
  by active window: every account with an active window containing the
  row's time. A caveat says once which of them only a network logon
  (logon type 3 or 8) shows active, another at none of the times the row
  stands for, the first by name and how many more: one can stay open for hours
  after a share was last used. It says shown, since a session that was
  locked, or one reconnected with no Security 4778 written, has no
  active window (added 2026-12-31). A second caveat, of the same form, says
  which only credentials given for a program show active: a logon of type 2
  that another person's account asked for, by the Secondary Logon service
  (seclogo, as with runas) or by a program itself (Advapi), or one of type 2
  or 11 by consent.exe, at an elevation prompt. Nobody signed in with it,
  and where no logoff is recorded its active window runs on to the host's
  next stop or the last record; where it ends is not settled here. A logon
  that Windows' setup asks for (OOBE) is a person's first session and is
  none of these. An account with a network logon and such a logon, and no
  other, has neither caveat, since neither would be true of it (added
  2026-12-31). A USB disk is connected and removed by hand, so its rows are
  put down to the accounts alone that had an active window of a logon at the
  console, each row at its own time; with none the row is
  `not determined (...)`. A user's key of the disk's volume names nobody: it
  shows who was signed in while the disk was there, which is in Details (added
  2027-01-02). Of a
  row that holds a value of BAM's it is the account of that value's SID
  alone, with its own active windows; where that account was not active
  then, the row is `not determined (...)`. It is never
  definitive, since a scheduled task can have run the program (added
  2026-12-28). A start of LogonUI.exe, MpCmdRun.exe or WmiPrvSE.exe
  that Prefetch alone shows, so that no record names an account for it,
  is `not determined (...)` in place of the accounts active then, with
  the reason: Windows runs these under its own accounts as a rule, and
  who set the start off is not recorded. A person can start one under
  their own account, which such a start does not show.
  Each is Windows' own file only, told by its path: LogonUI.exe in the
  host's Windows folder, in System32; WmiPrvSE.exe there, in System32 or
  SysWOW64, in wbem; MpCmdRun.exe in Defender's folders, `Windows
  Defender` in either Program Files folder and the platform's under
  ProgramData. A program of the same name elsewhere, or one whose path
  the Prefetch file's hash does not prove, keeps the accounts active
  then (added 2026-12-31). The accounts
  of Windows itself (SYSTEM, the service accounts, anonymous logon, the
  desktop's own) are never put forward that way, since no analyst would
  put an action down to one for being logged on; where a record names
  one as acting, it is the attribution as any other (added 2026-12-22).
  So it is with the OpenSSH server's own accounts, one a connection,
  told by every part of their SID bar the last number, never by their
  name or domain (added 2026-12-24).
  Nor is a computer's account, such as another host's, for the same
  reason. One is told by a record of the account made or changed as a
  computer's (Security 4741, 4742), or by a sign that is no proof: its
  domain's computer groups in a 4627, or a service ticket issued for it
  (4769) under a name that ends in `$`, bar a user-to-user one; never
  by the name alone, and never where a record shows a user's account
  (4720, 4738). One that nothing tells is put forward as any other, and
  the overview says so. A person can act through such an account: its
  logons keep their rows (added 2026-12-22).
  The host's sleep and hibernation are attributed by active window too,
  those that a lock written with them ended counted as open: the lock
  shows whose session it was, not who sent the host to sleep (added
  2026-12-22). A resume by a timer is `not determined` (added 2026-12-31): it
  shows no act of a person, though it does not show that nobody was
  there. One is told where a time that the resume's Kernel-Power 107 says
  the wake was programmed for is at most 2 s from the time the clock was
  then set to, both in UTC. So is a resume whose record names a task of
  Windows' own, one a clean install holds, as having asked for it, and
  the reason names the task, unless that record was written more than
  60 s after its wake: its text can then be another wake's. The active
  windows such a resume reopens stay, since a person may come back. Two
  cases open none, where within 10 s of a timer's wake the host asks for
  sleep again. Into hibernation (Kernel-Power 42 of reason 6), the wake
  and the entry are one row, `The host passed from sleep into
  hibernation`, at the entry's time, `not determined`. Back to sleep
  (reason 7, the system idle), both rows are `not determined`. The sleep
  before the wake keeps its own row, by active window: a person can have
  asked for it. Where the wake's record gives its own time as the
  sleep's, no row shows `Sleep start time` or `Sleep duration`. A
  scheduled task's run is put down to whoever created
  the task or last changed it, in the version that ran: the account the
  record of that change names, else the accounts active at that change;
  never the account it ran as, nor those active at the run, nor one that asked
  for the run to be stopped (the last added 2026-12-28). Where the
  change cannot be tied to the run the attribution is `not determined
  (...)`, its reason saying whether the input shows no such change or
  one whose order with the run cannot be told (added 2026-12-23), and so it is where that change is an update that names
  nobody, with its time: the system updates tasks by itself. An update
  written with the task's creation counts as the creation (added
  2026-12-22), and its 140 stands on the creation's row (ADR 0012, added
  2026-12-31). One case of an update that no 4702 shows is told: where its 140
  names a user's account and the task's next run, its 100, was as another
  one, with no creation, change or deletion of the task between, the update
  and what follows from it (the runs until the next change, one that did not
  start, a program they start) are put down to the account in the 140,
  `most likely (...)`, never `definitive`. The knowledge base infers it from 4 changes, each
  by schtasks /change with no account given, on staged hosts with Windows
  Server 2022; a change of the account the task runs as was not read, and
  could mislead it. A 140 that names the account the task then runs as tells
  nothing (added 2027-01-01, the owner's decision of 2026-12-30).
  A service's start, a start that timed out and a driver's
  load are likewise put down to whoever installed or last changed the
  service or driver, never to the accounts active then (added
  2026-12-22). A service's start takes the account of its installation,
  a 7045: the 4697 joined with it names who installed it, else the 7045's
  header, also where that is SYSTEM. A 4697 with no 7045 ties nothing,
  since the two are not known to write ServiceName alike. The records
  have no identifier in common, so the tie is by names: a 7036 after the
  7045 whose param1 or key name (in Binary) is its ServiceName gives the
  key name, and every later start of that key name is of it, until the
  next installation of that ServiceName. An installation given two
  different key names ties nothing. A start that timed out (7009) has the
  display name alone, and is of the latest installation of that
  ServiceName before it. An installation below `Windows.old` never
  answers for the current one, nor the other way. The row is `not
  determined (...)` where no record of the installation is tied to it,
  where the service's start type was changed in between, whoever the 7040
  names, since that record does not say whether a person made the change,
  or where the order cannot be told. A 7040 that gives a key name is of
  that key alone; for a 7009 either of its names counts (added
  2026-12-31). A start that an autostart entry caused (ADR 0012) is put down to the
  user whose own hive holds the entry, which is the account that signed in, by the
  header of its 9707: that is whose entry it is, and Details say that who set it is
  not recorded. It is so as `most likely (...)` in two cases: the row is of a run in
  Prefetch, which is tied to the entry's start as most likely alone; or the log does
  not show whether the user's key was read or the machine's, so that only the command,
  or its end, speaks for the user's entry. Which value of the user's own key it was can
  be most likely alone too, which changes nothing of whose it is: Details say that
  (added 2027-01-02). A start by an entry of the machine is `not determined (no record shows
  who set the autostart entry)`: there the same header says only who signed in. So is
  one that can be of either (added 2027-01-02). A program's start (4688, Sysmon 1) that a task or the
  service manager made is put down as that run or that start is, never to
  the account the program ran as, which is mostly the computer's. A task
  made it where a TaskScheduler 200 of the same boot names its process ID
  in EnginePID, at most 1 s after the start, and the action's file name is
  the program's. A task whose action is a handler has no program: it runs in
  a taskhostw.exe, and its 200 names that process whether or not the run
  started it. There the start, one in a 4688, is the task's whose TaskScheduler
  129 names the process ID and the file, at most 1 s after the start; a 129 whose TaskName
  begins with NT TASK counts for nothing, and with no 129 it is not known which
  run started the process (added 2027-01-01). The service manager made it
  where the parent is
  services.exe in System32: the service is the one whose last 7045 before
  the start has the start's whole command line as its ImagePath, letter case
  aside and Windows' own folder written out; with no command line
  recorded, the one whose ImagePath begins with the program's path, but
  not for svchost.exe or dllhost.exe, whose path many services share, and a
  caveat says that the path alone tied it. Where
  services of two names fit, none is taken. What such a program starts
  itself is put down as it is, `not determined` included, while the two run
  under one logon ID; in another logon session a person can have acted. What a
  taskhostw.exe starts is so put down only until the first action of another
  task has run in it: from then on no record says for which task it was, and it
  is put down by what the taskhostw.exe would be without the 129 (added
  2027-01-01; our own finding, not reviewed: on a staged host ngentask.exe
  was started in a process that another task's run had started).
  A 4688 can name two accounts, its Subject and, as its Target, the one the
  program ran as, and is then put down, `definitive`, by the first of these
  that holds. (1) The Subject, where a person's: this comes before the
  parent, since a program can name another process as its parent. (2) For
  the first program of a logon session at most 1 s after its 4624 of type 2
  or 9, the Subject of that 4624, a person's: whoever gave the credentials,
  as with runas. (3) What the parent in the same logon session is put down
  by. (4) The account the parent ran as, in any logon session, a person's;
  where the start ran as another, a caveat says that who gave that
  account's password is not recorded. (5) In the session of a network logon
  (4624 of type 3 or 8), the account that logged on, a person's. A start
  that Sysmon 1 alone recorded goes by (3), then (5), then its ParentUser,
  or its User where that is empty, Windows' own accounts included, as the
  row of a Sysmon 5 alone does; what is so found is not handed on by (3),
  since the next start's own record names its parent's account. A person's
  is an account whose SID begins S-1-5-21- or S-1-12-1- and that nothing
  shows to be a computer's. The row cites the record that names the
  account. Any other start is as before: one by a program of Windows' own
  in a person's desktop session, above all, goes by active window. For a
  start in a 4688 the knowledge base holds these ties: to a task's run, by the
  200 or the 129; to a service's installation, by the path alone too where one service has the
  file; (1); (2); and (3) below a start that (2) settles. They were read on
  Windows 11 25H2 and Windows Server 2022 alone. The rest is our own
  finding, measured on staged hosts and not reviewed: (3) below any other
  start, (4), (5), and every tie of a start that Sysmon 1 alone recorded
  (added 2026-12-31). A driver's load has no such tie built yet. A
  service's stop or unexpected end is `not determined
  (...)` too: its records do not show who or what ended it (added
  2026-12-22). A scheduled task that did not start is likewise `not
  determined (...)`, unless the record of its creation or last change
  names who made it (added 2026-12-28). So are these, which the system may have
  carried out by itself, where the records name nobody: a WMI provider's start,
  PowerShell's engine, providers and runspaces changing state (an
  engine's start only where no record of its console or listener stands
  on its row: amended 2026-12-27), an application's error or hang and
  its report, an antimalware scan,
  detection or failed update, a failed WinRM operation or connection, a
  synchronisation of the clock or a change of its time zone bias, a
  wireless network's connection, an unclean stop of the operating
  system with the restart after it, a scheduled task's update, a
  service's start type changed, and an installation or a software
  update finished, failed or not (added 2026-12-22), bar the finished
  installation below, and a restore point created (added 2026-12-31). A finished installation, its 11707 or a 1033
  whose status is 0, is put down to the account in that record's header
  where it is a user's, told by the beginning of its SID: the record
  names who attempted the installation, and in staged installations the
  header named who started each, also where another account's password
  was given. A script can install under the account of a user who did
  not act. One of Windows' own accounts there, or none, leaves the row
  `not determined (...)` (added 2026-12-31, the owner's decision of
  2026-12-29). So is a WinRM client's session or failed request (WinRM 6,
  142 and 161) put down to the account in its record's header where that
  is a user's: the account the asking program ran as, whichever account's
  credentials it gave, which the row's caveat says is not that the person
  did it. Any other account there changes nothing (the knowledge base,
  inferred; added 2027-01-01).
  An account's lockout (4740) is Windows' own answer to refused
  logons: where its record names one of Windows' own accounts as acting, as a
  rule SYSTEM under the computer's name, the row is `not determined (...)`,
  since the knowledge base does not hold a tie from the lockout to the
  refusals before it; a person's account there is still the answer (added
  2026-12-31). Any other
  installing, creating, changing or deleting of something is an act,
  put down to the accounts active then where no record names one:
  antimalware protection turned off is one such (added 2026-12-22). Two
  are not: the deletion of Defender's detection history, and a change of a
  value of Defender's configuration that is none of its settings, both of
  which Defender may do by itself; a changed exclusion or setting stays an
  act (added 2026-12-28). A
  process keeps the account its record names, and a service or batch
  logon the account that logged on, until a tie shows who set up the
  task or service behind it (added 2026-12-22). So the row of a
  process's exit whose start is not recorded is put down to the account
  its own record names, a 4689's or a Sysmon 5's User, definitive, as a
  start is to the account a 4688 names as acting, Windows' own and
  computers' accounts included; one whose record names nobody goes by
  active window (added 2026-12-31: a 4689's account went by active
  window, as one a process runs as). The row says that the program
  exited, not who ended it. A 4689's account is taken as the one the
  process ran as; what it names where another session ended the process,
  and whom a Sysmon 5's User names, are not known, so for such a row
  that User is no longer one whose part names nobody. The overview says
  once that the account may only be the one the process ran as. Where a
  row holds both records the 4689's account alone is taken, since the
  two can name one account of Windows' own differently. A row whose time is of
  unknown zone is placed among the active windows by its record-written
  time, where that is UTC, with a caveat where an account is put forward
  (amended 2026-12-23); a row that cannot be placed among them is
  `not determined (...)`. Where the host's clock was set
  back over a row's time and its log does not say which of two times it
  was, the accounts active at either are named, with a caveat where
  they differ (added 2026-12-22). Attribution by active window comes
  after the noise rules, so no noise rule tests an account attributed
  that way. An active window puts its account forward whether or not a
  noise rule dropped its logon's row: dropping a row never changes an
  attribution (amended 2026-12-22: such an active window gave none).
- **Refused logons** (added 2026-12-22). Attempts that follow one
  another from one place, for one account, of one logon type and refused
  for one reason, are one row: to an analyst the action is so many
  attempts over a period, and a row for each would bury the one logon
  that got in. The place is the address, or the client's name where the
  record gives no address. Each account, its domain with it, has a row
  of its own from a place: an attempt for another account between its
  attempts ends nothing, so that rows from one place can overlap in time
  (amended 2026-12-30: such an attempt ended the row, and one unbroken run
  stood as several). The attempts of a row end where the logon type, the
  reason or whom they are put down to changes, where a logon from that
  place succeeds, whoever it is for, where the host stops or starts, where
  its clock was set back
  over the last of them, and where the next comes an hour or more after
  the last: after such a pause, attempts are an action of their own (the
  analyser's own choice). No number of attempts makes a row. A row
  is whole whatever the date window (ADR 0004): its number, first and
  last are those of all its attempts, and the Descriptor and Details say
  how many are in the window where not all are (`4,623 of them in the
  date window`; amended 2026-12-27). A password spray is the exception,
  below. Those with no place
  are put together by the account, the logon type and the reason, those
  made on the examined host itself apart from those from a host the record
  does not name, and also end where a logon of that account on the
  examined host itself succeeds. It has two rows (ADR 0012), at the first
  attempt and at the last, whose Descriptors say how many there were and
  until or since when (`First of 82 refused network logons (logon type 3) for
  bob, from 203.0.113.50, until ...`; amended 2027-01-01: one row, at the
  first). Details gives the number, the first and the last time and what all
  attempts share, and names each field that differs and that noctuary has a label for, with how many
  values it has. An indicator is tested
  on each attempt and marks the row once, and the row has every
  attempt's caveats, bar that an indicator was not tested on one where
  it matched on another. By active window it is put down to the accounts
  active at any of the attempts, with a caveat where they were not
  active at every one.
- **A password spray** (added 2026-12-30; it stood as a row for each
  account). Refused logons that try many accounts from one place, few
  times each, are one row: the action is the spray, and a row for each
  account hides how many there were. It is the attempts from one address
  (or client's name), of one logon type, each no more than 5 minutes
  after the one before, for at least 5 accounts, whatever the reason.
  An account with as many attempts as there are accounts, or more, is a
  brute force on it or its user's own mistakes: it is taken out, the most
  tried first, and keeps the row it has by the rule above; what is left is
  looked at anew. Both numbers are the analyser's own choice, from one
  staged spray. An attempt whose record names no account is in none. A
  start or stop of the host and a clock set back end a spray; a logon that
  gets in does not. The Descriptor gives the accounts tried and how many
  got in (`19 accounts tried from 203.0.113.50, 1 got in, first of 96 refused
  logons, until ...`; its last row `last of` and `since`), and
  says nothing of who got in where no logon shows it. An account got in
  where its first logon from that place in the input, of the same logon
  type, is within the spray or up to 5 minutes after its last refused
  attempt. One the spray tried that was let in meanwhile, and from there
  before it too, is named in Details alone: the records do not tell its
  user from the spray. The logon keeps its own row. Details gives the logon
  type, which the Descriptor of any other refused logon says, and names the
  accounts refused and those let in, each with its time; JSON Lines has
  them under `Accounts tried`.
- **Actions alike in everything but the time** (added 2027-01-02). Routine actions
  that follow one another, alike in all that is shown of them but their times,
  are one action told as one: how many there were, from when to when. A table
  names the kinds, with the values of the record that have to be the same and
  the pause that ends a run: a network logon of another
  host's computer account (by account, address and authentication package; an
  hour), a failed security intelligence update (by its error and its source, not
  by the address asked, which holds the versions of the day; six hours), a
  share on another host that could not be opened (by share, reason and status; an
  hour), and an error report of the one event name `WUDFVerifierFailure` (by all
  its parameters, read as one text, so that another failure code is another run;
  an hour). One whose record has no value in one of these is never in a run: what
  is not known is not the same. The last three are put down to nobody and have no
  session. An error report can have several records, which have to be alike in
  these too; it counts once, at its first, and Details does not say when the
  others were written. The parameters are in the Details of a run alone, since
  those of one report give its whole text. That a logon is by a computer's
  account is told by a record of the
  account, or by a sign that the knowledge base holds: its domain's group of
  computers at a logon, or a service ticket issued for it. The last is no proof,
  since a managed
  service account can give it too; so the row says only that the name ends in
  `$`. The name alone is never enough: with none of these a logon stands alone,
  and so does one of the examined host's own account. The rows are compared last, once each has its level, indicator
  matches, techniques, account, noise rule and caveats, so that a logon with a
  match or a caveat that the others lack is a row of its own, or in a run of
  those that share it. What stands apart ends no run: not another address, not a
  logon that came after refused ones, and not one whose session lasted longer
  than the pause, which is the one of them to look at. A start or stop of the
  host ends every run. The clock set back ends one whose next action would have a
  time before its last, and what it was set back by counts in a pause: one
  server's clock was put right by a minute or two nearly every hour, which says
  nothing of the logons. The level of a run is that of each
  action in it, never raised by their number. It has two rows, at the first and
  at the last (`First of 232 network logons by PC2$ from 10.0.0.30, until ...`),
  and is whole whatever the date window, as refused logons are; only the time of a logon counts as in the window, not its
  session's. Details gives the number, the first and the last time, of logons the
  longest session and for how many of them that is not known, what all share, and
  how many values each other field has. The alternatives were to drop such logons as
  noise, which would hide where a computer's account was used, and to fold them
  before the indicators are tested, as refused logons are, which would need each
  later step to know of them.
- **A logon after refused ones** (added 2026-12-22). A logon that got in
  after refused ones from its place says so on its own row,
  which on the timeline would else read as any other logon's: the
  Descriptor gives the number of those for its own account and, beside it,
  of those for other accounts, with how many accounts (`after 3 refused
  logons from there, and 26 for 21 other accounts`; `after 14 refused logons
  from there, for 2 other accounts` where none was its own; `from WKS01`
  in place of `from there` where it gives no address). Details gives for each
  the number, the first and the last. Both go back to that account's own
  last logon from that place, which is one from the same address, or, where it
  gives none, from the same client's name, or to the last stop or start of the host,
  whichever is later; another account's logon in between ends neither
  (amended 2026-12-30: one number for all accounts, ended by any
  logon from there, was another person's as often as the account's own).
  So a refused logon can be counted on the logons of several accounts. They
  count whatever their logon type or reason, and however long before, a
  pause of an hour or more among them included. An account is told by its
  name in any letter case, without its domain: a refused logon's
  record gives the domain as the client sent it, often none, so two
  accounts of one name in two domains count as one. One whose record names no
  account is in neither number, and a caveat says so. An
  anonymous logon is passed over: it neither gives the numbers nor ends
  the count, though it ends a row of attempts as any other does. Refused
  logons outside the date window count, with a caveat; so do those whose
  records give the client's name alone, with a caveat where the logon's
  gives an address. Nothing is said of a logon from the examined host
  itself or from an address it held. The numbers are no indicator match
  and change no criticality. The refused logons' own rows stay as they
  are, and the logon's `Records` does not name them.
- **Host, where an action crosses hosts** (amended 2026-12-08): the
  source, ` > `, then the destination, the source first whichever side
  is the examined host (with DC01 examined, a logon to it: `WKS01,
  wks01.corp.example (10.0.0.5) > DC01`; a connection from it: `DC01 >
  FS02`). The examined host is written as the host facts give it, with
  no mark. Each other side gives every host name its row's values hold
  for it, then every address in brackets, comma-joined, each as the
  records give it, with no name lookup; values are put together on one
  side only where the knowledge base says they name the same machine,
  every distinct value kept and only a repeated one written once; a
  side with addresses and no name is its addresses in their brackets
  (`(10.0.0.5) > DC01`, added 2026-12-21); ports go in Details. A value
  a cross-reference brings adds to a side the row's own records make,
  and never makes an action cross hosts (added 2026-12-21). A side its
  records do not name is `?`, and the row's Caveats say which side and
  why; a placeholder value such as `-` is taken as naming nothing only
  where the knowledge base says it means that. Where the value a record
  gives for the other side is one the knowledge base says names the
  examined host itself (such as a loopback address), the action does
  not cross hosts: `Host` names the examined host alone, and the value
  goes in Details. A loopback address (127.0.0.0/8, ::1 in any
  spelling, ::ffff:127.x) in a field that holds an address is such a
  value in every kind of record, an IPv4 one with its port too; a field
  that holds a name is not read as an address (amended 2026-12-30: a
  share access from ::1 showed it as another host, only the kinds the
  knowledge base lists a loopback address for being read so). The same
  is done, with a caveat, where the examined host's own name, or that
  name with a `$` after it, its computer
  account's, is all that names the other side: the host at that
  side writes the name itself, and could write any; with an address
  beside it the sides stay as given (added 2026-12-21). Where the other
  side's address equals one the host facts give as the examined host's
  own (ADR 0009), `Host` and the techniques stay as the records give
  them, and the row's Caveats say that the examined host held that
  address at some time, so that side may be the examined host itself.
  An address with no such match is never taken to be another host's on
  that ground: the registry does not hold every address a host has had,
  such as an IPv6 link-local one (the knowledge base, inferred; added
  2026-12-20). A record a domain controller writes of another host's request
  has the controller as its destination. Where the examined host was not
  determined, its side of a crossing is `?` with a caveat, and a row that
  crosses no hosts has `not determined (...)` (added 2026-12-21). An action
  touching more than two hosts names its source and destination here and the
  others in Details. Details keeps every value that names a host, as its record
  gives it.
- **Source** lists each distinct artefact a row rests on once,
  foundational first, joined by `; `: the file by its name where that
  name is unique in the input and the file sits where that artefact
  normally lives, else by its source path; a file with no source path
  (a loose file, a collection entry with no manifest row) by its name
  alone, since where it came from is not known; with, in brackets, the
  event ID, table or key its records come from where the file holds
  more than one (`Security.evtx [4624]`), one entry for each event ID,
  table or key (`System.evtx [13]; System.evtx [6006]`, added
  2026-12-21). An event record that several files hold (ADR 0012) names
  each of them, the one it was kept from first; two shown by the same
  name are one entry (added 2026-12-26). Where each record sits in the
  kept tool output is given in the JSON Lines form, never in the CSV.
- **Formats.** CSV in UTF-8 without a byte order mark, CRLF, every cell
  quoted, the header too. Criticality's values start with one digit and
  a space, so that an ascending text sort puts "not stated" after the
  stated levels: `1 critical`, `2 high`, `3 medium`, `4 low`, `5
  informational`, `6 not stated` (added 2026-12-21). A recovered event
  log record's caveat is `record: recovered (<how, as the tool reports
  it>)`. The run log and the overview give the script as `noctuary
  <version> (SHA-256 <hex>)`. UTC as `yyyy-MM-ddTHH:mm:ss.fffffffZ`,
  one width so that a text sort is a time sort; a time of unknown zone
  in the same form, unconverted, without `Z`; host local time in the
  same form and width with its offset, `+HH:MM` or `-HH:MM`, in place
  of `Z`. A row whose records hold no time that can be read has `not
  determined (...)` in `Time (UTC)`, and so sorts last (added
  2026-12-21: how was not said). A time stated in host local time or
  the analysis machine's is converted to UTC by that zone's rules for
  the time's own date, as the knowledge base states they are read, and
  `Time (host local)` from UTC the same way, never by the bias in force
  when the host was collected; its caveat names what the conversion
  rested on, the value as written kept in Details. One exception (added
  2027-01-02): the time up to which Defender removed its history, where its
  text has no zone, is converted by the offset in force when its record
  was written, which is how the knowledge base states it is written; it is
  a value of the row, not its time, and the label of the text as written,
  in Details, says that it is the host's local time;
  a time in an hour a clock change repeats or skips says so (amended
  2026-12-16: the method was not named). Rows are sorted by row time,
  then Source, then Details, each compared as text by its UTF-16 code
  units, never by a language's rules (added 2026-12-21), so that two
  runs over the same input write the same order. Where the host's clock
  was set back by an hour or more, a row written before that stands
  later than rows written after it: it stays there, with a caveat that
  says by how much the clock was set back, where its event log holds a
  record written after the change with an earlier time (added
  2026-12-28; the hour is the analyser's own choice). Of a clock put
  right while Windows was not running it says `by at least` (added
  2026-12-30). A row's time is the action's time where a field of its
  record holds it, else the record's own time, and the date window
  compares that same time, and for an action that goes on over a time
  the whole of it (amended 2026-12-27,
  ADR 0004).
- **Labels** (added 2026-12-22). A value is as its source wrote it; what
  it is called is noctuary's own wherever the source's field name is
  inaccurate, vague or open to two readings: the words an analyst would
  use for what the value is in that action. The account a scheduled task's
  run ran as is `Runs as`, where Windows writes `UserContext`, and whoever
  asked for the run to be stopped, under the same name there, is `Stop
  requested by` (added 2026-12-28); the times other records of the action were
  written are `Record written`, bar the last one that shows the end of a
  scheduled task's run, which is `Ended`, with a date window and without
  (amended 2026-12-27: it was `Record written` too, so a row said to have ended
  after the date window did not show which of its times was the end). A label
  says no more than the knowledge base holds of the field: an account
  whose part is not known is labelled as one given, never as one that
  acted. A field noctuary has no label for keeps its own name. A code
  whose meaning the knowledge base states, and noctuary has short words
  for, has them before it, in every form
  (`wrong password (0xC000006A)`), bar a logon
  type that the action's own words give already; any other code is given
  as it stands. A task's return code, which gets no meaning, is in
  hexadecimal in the Descriptor and both ways in Details
  (`2147943726 (0x8007052E)`), and so is the error of a run that failed or
  of a task that did not start. A bug check code other than 0 is in hexadecimal
  with the recorded number after it, in both (`0x3B (59)`; added 2026-12-28).
  The Descriptor of a run that failed, or
  that Task Scheduler ended, says so once, with the error, or the reason where
  a record gives one (added 2026-12-28). A value that only refers to a message
  the record does not hold has the message's text before it, where the
  knowledge base has a short one that is not known to differ by version
  (`Quick Scan (%%806)`, amended 2026-12-27), else is followed by those
  words (`%%827 (message not in the record)`); a logoff's logon type that
  is not its logon's is followed by the logon's (added 2026-12-26). A
  text that packs several unnamed values is given as its parts where the
  analyser can tell them apart, else whole; where it can tell only some
  of them, those and the whole text (added 2026-12-26). The kinds of a hang
  that an Application Hang 1002 holds as bytes are given as text, `Kind of
  hang`, in place of the bytes; bytes of another form, or that do not begin
  with the kind the record names, stay as they are (added 2026-12-28). `Time
  label` alone names the tool and its column, since it says where the row's
  time was read.
- **Programs in the Descriptor** (added 2026-12-31). Where a value of the
  phrase is a program's path, the Descriptor gives the file's name and
  Details the whole path: `Process a.exe was created from explorer.exe`. What
  stands after the path stays, such as the group of services after
  `svchost.exe`. A command line, and a text that can hold one, stays whole.
  The Descriptor keeps the whole path where the folder tells how the row is
  rated: a sign that matches the row, or a known normal case of one, tests the
  folder of that path, or a case indicator is that path. Which signs those are
  is read from their own tests. One that tests the file's name alone, as the
  one of PsExec does, leaves the name.
- **What an error report is about** (added 2027-01-02). The Descriptor of a
  Windows error report has, after the event's name, its first parameter where
  the knowledge base holds that this is a program's file name for that event
  (`APPCRASH of a.exe`), a service host worded as in a crash's row, or the
  full name of an app's package, which is said to be one (`MoAppHang of app
  package <full name>`): such a report names no program, and the crash or the
  hang it is of, where the input has it, names it in Details. For any other
  event the first parameter can be anything, so the event's name stands alone.
- **Line breaks.** Only Details holds them, written CR LF; every other
  cell is one line, its values joined by `; `, and the Descriptor says
  what happened on that line, a value longer than 300 characters cut
  there and ending in `...`, its whole in Details (added 2026-12-22); one
  over 1,000 characters is given by its length alone (added 2026-12-24).
  Details gives values of one line first, as `Label: value`, the most
  telling first, since the grid shows only the first line; then each
  value of several lines, those under five lines before longer ones, as
  `Label:` on a line of its own followed by the value's lines as
  written, with a blank line before the next such value; within each of
  the two groups, the most telling first. A line break that ends a
  Details value adds no line in the CSV and ODS. In every other cell a
  line break inside a value is written as its control pictures, CR as
  U+240D and LF as U+240A (added 2026-12-21). In the CSV and ODS, a
  lone CR, and any other control character below U+0020 bar tab and LF,
  is written as its control picture (U+2400 plus its code), and half of
  a surrogate pair standing alone, which UTF-8 cannot hold, as U+FFFD
  (added 2026-12-22); the JSON
  Lines form keeps the exact value, a line break that ends it included,
  as does the native output.
- **Long values** (added 2026-12-23). A value of Details over 1,000
  characters is written to a text file of its own in the run folder's
  `values\`, as the tool wrote it out, in UTF-8 without a byte order
  mark and with nothing added. EvtxECmd writes a line break or a tab
  inside a value as `, `, so the file has no line breaks where the
  record had them. In the cell that value alone gives way to its length
  and the file's name: `Script block text: (244,955 characters, whole in
  values\20261223T120551.4955281Z_Script-block-text.txt)`. None of the
  value stays there: its start tells nothing of the rest, and a script
  could pass for harmless on it, unread. The name is
  the row's time, without `Z` where the time is not known to be UTC and
  `no-time` where the row has none, and the field's label, anything but
  A to Z, a to z and digits as `-`, at most 60 characters; `_2`, `_3`
  and so on tell apart two values of one time and label. It is always
  `.txt`, whatever the value holds. A value that several rows hold, the
  noise file's among them, is written once, named for the first of them
  in the timeline's order. Indicators and noise rules are tested on the
  whole value, and rows of one time are ordered by it. At its end the
  run reads each file again and checks its length, since an antivirus
  product may block a script, and remove it later; how one that is gone
  or cannot be read is graded: ADR 0003.
- **What a run writes.** The timeline, the noise file, the accounts
  output, the accounts noise file, the programs output (added 2026-12-27),
  the files output (added 2026-12-31), the autostart entries output and its
  noise file (added 2027-01-02) and the overview, each in up to three
  formats. A noise file has one more column than the output it is of,
  `Noise rule`, just before `Source` (added
  2026-12-21: it had no name and no place). A run with no rows writes
  each output with rows as its header alone (an empty file in JSON
  Lines), and the console and the overview say there were none:
  - CSV, always, unless `-NoCsv` is given. `-NoCsv`
    without another format is a refusal (ADR 0003). None of the three
    switches by itself makes a run unprompted.
  - JSON Lines with `-JsonLines`: one object per row, in UTF-8 without a
    byte order mark, each ended by a line feed (added 2026-12-22), keyed
    by the column names, the same values and tokens as the CSV bar
    control pictures and the ODS's four spaces (it keeps the exact
    value), several values as arrays, `Host` as an array of sides (one
    for a row on the examined host alone, source then destination for
    a crossing, each as the CSV writes it; amended 2026-12-08), Details
    as an ordered list of label, value, the source's own field name and
    its kind of record (the last two added 2026-12-22), a value read out of
    another field's text or bytes by the name noctuary gives it, such as
    `HangType` for a hang's kinds in `Binary`, and the task and the action of a
    Task Scheduler 202 by the field each belongs in, where Windows Server 2012
    R2 writes them in each other's (added 2026-12-28), and `Records`,
    each source record's place in the tool output (its file relative to
    the run folder, and its line, row or item). The keys and their form
    (added 2026-12-22): `Host`, `Account`, `Tactics`, `Details`,
    `Techniques`, `Indicator match`, `Caveats` and `Source` are arrays
    whatever they hold, one value or none too, and the other columns
    text; in the accounts output `Caveats` and `Source` are arrays, and
    `Records` gives the records at the two ends; in the programs output
    every column but `Program` and `Criticality` is an array, and `Records`
    gives each entry's place (added 2026-12-27); in the files output every
    column but `File or address`, `Criticality` and `Latest time (UTC)` is an
    array, and `Records` gives each record's place, a line of the tool output
    that holds several of them once (added 2026-12-31); in the autostart
    entries output and its noise file `Indicator match`, `Techniques`, `Host`,
    `Account`, `Caveats` and `Source` are arrays, and `Records` gives each
    registry value's or shortcut's place, none for another file of a Startup
    folder, which no tool reads, or a shortcut LECmd gave nothing of (added
    2027-01-02). An entry of Details has
    `label`, `value`, `record` (the kind of record, empty for one of the
    row's other times) and `field` (empty for what the analyser counted
    itself, and for the time of a process's exit taken from
    that record: added 2026-12-24), and for a long value `file`, its
    file relative to the run folder, and `length`, its characters, a
    number, `value` being the cell's text (added 2026-12-23); one of
    `Records` has `file` and `line`, and
    `cross-referenced`, true, where the row only takes values from that
    record, or `taken in`, true, where the record is part of the row's
    act and has no row of its own (ADR 0012; added 2026-12-27), never
    both, the row's own records first and each place once, every
    place of an event record that several files hold among them (added
    2026-12-26). A row that left indicators untested for a field (ADR
    0008) has one key more, `Indicators not tested`: for each such
    field `record` (the kind of
    record), `field`, `count` and `set`, the set's name in the overview.
    A row of several refused logons has `Attempts`, with `count`,
    `first` and `last`, and in a run with a date window `in date window`,
    how many of them are in it (added 2026-12-27), and its `Records` give
    every attempt's place; one of several actions alike in everything but the
    time has `Repeats`, with the same members and, of logons, `longest session`,
    in whole seconds, rounded up, left out where no length is known, and every
    record's place likewise (added 2027-01-02: another key, since `Attempts` says
    that something was tried); a logon that got in after refused ones has `Refused before` for those of its
    own account, with `count`, `first` and `last`, and `Refused before for
    other accounts`, with `accounts` too, how many; either is left out
    where there are none (amended 2026-12-30). A row of an action with two
    rows (ADR 0012) has `Row`, `first` or `last`, and `Other row`, the time of
    the other, whether or not the date window leaves that one out (added
    2027-01-01). A PowerShell engine that logged
    errors has `Errors in the engine`, with `count`, `blocked`, how many of them
    are scripts that an antivirus blocked, `first` and `last` (added 2026-12-31).
  - ODS with `-Ods`: `<host>_noctuary.ods`, sheets Overview, Timeline,
    Accounts, Programs (added 2026-12-27), Files (added 2026-12-31) and
    Autostart entries (added 2027-01-02); `<host>_noise.ods`, sheets Noise,
    Accounts noise and Autostart noise (added 2027-01-02).
    Each line of Details is its own paragraph, and a tab written as
    four spaces, and U+FFFE and U+FFFF, which no XML file can hold, are
    each U+FFFD (added 2026-12-23) (amended 2026-12-12 from here):
    - Cells: `Time (UTC)`, the accounts output's Start and End and, where
      it holds one time, the programs output's `File modified (UTC)`
      (added 2026-12-28) and the files output's `Latest time (UTC)`
      (added 2026-12-31), and the autostart entries outputs' `Key last written
      (UTC)` and `File created (UTC)` (added 2027-01-02), are date-time cells, written cut to five fraction digits with no
      zone, shown as `YYYY-MM-DD"T"HH:MM:SS.00000"Z"`; a "not
      determined" token or a time of unknown zone in those columns
      stays text. The overview's Count is a number. Every other cell
      is text, and no cell is a formula or a link, bar the name of a
      long value's file in Details, a link to it (amended 2026-12-23),
      relative to the run folder, so that it holds as long as the
      workbook and `values\` stay in one folder (added 2026-12-24).
    - Rows: on the Overview, Timeline and Accounts sheets, a row is as
      high as its Details' lines, wrapped at the column's width, up to
      four lines, its height written in the file; the full value is in
      the cell, bar a long value, which is in its file (amended
      2026-12-23). A sort in Calc leaves the heights at their places in the
      sheet (added 2026-12-23). The Noise and Accounts noise sheets have
      one-line rows and no wrap. Where a Details passes 32,767 characters, which
      Calc does not show whole, the overview counts such rows and the
      run log lists each by its time and Source.
    - A sheet whose rows pass Calc's 1,048,576, header included, goes
      on in further sheets in the same workbook (`Timeline (2)`,
      `Noise (2)`), in order, each with the header; the run log and
      the overview name each, and the console too (the console added
      2026-12-23).
    - Every sheet opens with its header row frozen and filter buttons
      on it; columns have fixed widths, Descriptor and Details the
      widest; the cells' language is none, so no spell check marks
      them; the font is fixed so that a line's height is known.
      `<host>_noctuary.ods` opens on Overview, `<host>_noise.ods` on
      Noise. No sheet is protected.
    - The workbook's metadata names the analyser and its version, the
      creation time in UTC and a title naming the host and the
      workbook, and no person or account.
    - While the run works, the run folder holds each sheet's rows in a
      file ending in `.ods-part`. The workbooks are put together from
      them after the overview, and they are then removed (added
      2026-12-23).
- **Names.** The run folder is `noctuary_<yyyyMMddTHHmmss>Z` in the
  output parent. The outputs are `<host>_timeline`, `<host>_noise`,
  `<host>_accounts`, `<host>_accounts-noise`, `<host>_programs` (added
  2026-12-27), `<host>_files` (added 2026-12-31), `<host>_autostart` and
  `<host>_autostart-noise` (added 2027-01-02) and `<host>_overview`, the
  host as the host facts give it, characters other than letters,
  decimal digits (of any script) and `-` written `_`; where the host
  was not determined, no host part and no `_` before the name
  (`timeline.csv`) (added 2026-12-21: any script, and the `_`). The run
  folder also holds `native\<tool>\` (for RECmd, a file for
  each reading of a hive; the second reading of a replayed hive, made
  without its logs, has `-alone` at the end of its name; amended
  2026-12-23: it put the two readings in `replayed\` and `unreplayed\`
  under it; and beside them a folder named by the time with the files of
  RECmd's plugins, ADR 0010, added 2026-12-31), `filters\` where a tool was
  given a filter (RECmd's batch file; a run that gave RECmd no hive
  has none; amended 2026-12-23), `values\` where Details had a long
  value (added 2026-12-23), the copy of the
  case indicator file (`case-indicators.txt`, added 2026-12-22),
  `run.log` and `not-read.csv`, listing the files the run was to read
  that were given to no tool, the hive logs with no hive beside them,
  and what in the input it could not list, could not match by name or
  did not look into, and the files that the collector's own record says
  are not in the collection and the release would read (added 2026-12-28)
  (its path in the input, its source path, its
  artefact and the reason); any other file the release does not read
  is only counted, in the overview, by kind where a tool the release does
  not run reads it (ADR 0003; amended 2026-12-24) (amended 2026-12-23: it
  said that the file lists whatever was found and not read).
- **A run that stops** once its run folder exists writes its run log,
  naming where it stopped, and leaves the tool output written so far;
  the analyser's own outputs are kept only by a run that reaches its
  end. A run that stops removes those it had already written, `values\`
  counted as one of them (added 2026-12-23), and the run
  log says how many; one that cannot be removed is named on the console
  and in the run log (amended 2026-12-22: the outputs were said to be
  written only by a run that reaches its end). A refusal before the run
  folder is made prints to the console
  alone (ADR 0003).
- **The overview** is a long-form table (Section, Item, Value, Count,
  Rests on), Warnings first, then the results, the indicator matches,
  the actions rated high by their own level, the case indicators, the
  other hosts, the host, the accounts, the programs (added 2026-12-27),
  the files (added 2026-12-31), what was searched, the indicators
  not tested, the noise rules, the joins, the records, the knowledge,
  the notices and the run (added 2026-12-22). The CSV counts what would
  bury the rest, and the JSON Lines form has every line: past 40 lines
  of other hosts, those of informational rows alone, from or to an
  address that is not public or that the examined host held, are one
  line with their number, and the knowledge gaps the run did not meet
  are another; likewise the levels, the date window's margin and no
  place on the clock, each where there is nothing to count, and the
  reasons for
  which the release leaves indicators out, all named in their line (for
  noise rules: ADR 0005). What was searched includes the whole reach of
  the event logs with a row, by every live record their tool wrote out
  (a recovered one says nothing of how far a log reaches), of an
  event the release reads or not and whatever the date window, so that a
  quiet log is not taken for one that ends early; a log judged a FAIL,
  or with no time that can be read, is given none. It is a line a folder
  of them, naming those that start more than a day after its
  first record or end more than a day before its last; and the kinds of
  record of which none was read, naming those that many indicators read.
  A line of the other hosts says which way the action went, from the
  other host or to it. A line of refused logons names the accounts
  tried, one of credentials given explicitly those whose they were,
  never who gave them. A line of the other hosts, the indicator matches
  or the case indicators counts attempts where a row holds several
  refused logons, those that it is of, and says on how many rows where
  the two differ; of several actions alike it counts each, in the word for
  their kind (`logons counted, on 30 rows`), or `acts` where a line has more
  than one kind (added 2027-01-02). In the JSON Lines form `Count` is a
  number, null where a line has none; a line of indicators not tested has the array of
  their titles as its `Value`, and one for a field that rows left out is
  of one set; and each event log with a row has a line, its path as
  `Value`. A line there has keys of its own beside the columns, where
  they apply: `Level`; `First` and `Last`, as the timeline writes a
  time; `Direction` (`from` or `to`); `Other host`; `Action`; `Accounts`,
  `Accounts tried` and `Credentials of`, every one; `Names`, every name of which the CSV
  gives some; `Set`, as the rows name it, and `Includes set`, another
  set that this one holds whole, only the rest of its titles being in
  `Value` (added
  2026-12-22). The line of an account's days with a logon has `Account`,
  `Sid` and `Last day`, the last of those UTC days, `yyyy-MM-dd`: a key of its
  own, since every `Last` is a time (added 2026-12-28).
- **The programs output** (added 2026-12-27) has one line for each program
  that no row names, by its path without regard to case and for each
  installation, those with a match first, by their level (added 2026-12-31),
  and then by path. Its columns:
  Program (the path, as the ShimCache or MUICache writes it where one does),
  Criticality, Indicator match, Host, Account (the user in whose hive MUICache
  names it, else empty), Named by, SHA-1 (where it is of the whole file), Size,
  File modified (UTC), Caveats and Source. It has neither a time nor an
  attribution, since what names these programs gives no time of their own and
  shows no act. A cell with nothing recorded is empty. The first caveat says
  that no run is shown, and by when the file was there: up to the last write
  of the entry's key (Amcache) or the user's (MUICache), before the last write
  of the cache's key (ShimCache), the earliest of each. Of an entry the
  ShimCache gives as `SIGN.MEDIA=<number> <file>` it says that no run is shown
  and, in place of by when, that the file was on a removable, optical or mapped
  network drive, which of them not recorded; a second caveat says that the
  number is made of file sizes and is no serial number or ID of the medium (the
  knowledge base, inferred; added 2026-12-28). Where a row of the same
  installation, or an entry of the four sources, on the timeline, a line or neither,
  names a path of a drive letter and that file, on any drive but that of the Windows
  folder, a caveat for each such path gives it and says what names it (added
  2026-12-31). It can be the entry's file, and that of entries with other numbers
  too, so the line stays. "No run shown" is of the line's own
  path and installation. Two more caveats say what the rows have beside that
  (added 2026-12-31), each only where it holds: that a file at this path ran, was
  used or was launched in the other installation, with the time of the first row on
  the timeline that shows it, where none is there of the first in the noise file,
  and where neither has one of the first outside the date window, and which of the
  three it is; and that a row names a short (8.3) path that can be this file. Of a
  `PSEXESVC.exe` that the ShimCache names on a share, a caveat gives its modified time
  as most likely that of a use of PsExec against the host in the path, by that host's
  clock, and says that from which host is not recorded (the knowledge base, inferred;
  added 2026-12-31). The overview counts the lines with a case indicator and, by level,
  those with an indicator apart (added 2026-12-31). Which programs are in it: ADR 0012;
  which indicators are tested on them: ADR 0008.
- **The accounts output** has one row per active window and one per
  host running period, a `Kind` column telling them apart (`active
  window`, `running period`), sorted by start on the host's clock, a
  running period before an active window of the same start (added
  2026-12-22), with the fields Window (`W1`, `W2`, ...), Kind, Account,
  Logon
  session, Logon kind, Source host, Start, Start because, End, End
  because, Duration, Caveats and Source. Source host is the host the
  action that began a logon session came from, in the form `Host` gives
  it, empty for a local logon session, and `?` with a caveat for a
  remote one whose records do not name it (amended 2026-12-08; the
  column renamed from Remote host, amended 2026-12-12). Logon kind is
  the logon type in words with its number, `remote interactive (logon
  type 10)`, or `logon type <n>` where there is no word for it; where no
  logon record was read, the logoff's, `network (logon type 3, from the
  Security 4634)`, a 2 there as `interactive or cached interactive`, since
  a cached interactive logon's logoff can give it (amended 2026-12-26). What an
  active window's records do not give is said in its cell, never left
  empty, but for Start because and End because, empty beside a Start or
  End that is not recorded: `not determined (no Security 4624 read for
  it)` for Logon kind and Source host, `not determined (no record names
  it)` for Account, `not determined (its end is not recorded)` for End,
  and likewise for Start; `not determined (its end cannot be told)` where
  the input holds a logoff that may be its session's, but not whether it
  came after the logon, a caveat too where the host's stop or the next
  boot closed it, since the logoff may have come before (added
  2026-12-23). Where the next boot or a crash closed it, End
  is the time of that record, with a caveat. Duration is `d.hh:mm:ss`, a
  part of a second cut, for a crash to just before the next boot, since
  its record is written after that boot, or the token of the start or
  end that has no time (added 2026-12-22). Where the host's clock was
  changed inside a span, so that End less Start is not its Duration (by
  a minute or more, or End before Start), a caveat says so: Duration is
  the time that passed (added 2026-12-22). Two records of one resume,
  at most 10 s apart with no stop between, start one running period;
  further apart, the first period ends at the second resume, its end
  not recorded (added 2026-12-22). A resume whose time is of unknown
  zone is placed by that time, not by when its record was written, where
  the record was written at most 10 s after it: the host can have gone
  back to sleep in between (added 2026-12-31). An active window opens at a logon,
  unlock, resume, reconnect or switch back, and closes at a lock, sleep
  or hibernate, disconnect, switch away, logoff, shutdown or crash; a
  reconnect starts a new active window in the same logon session. With
  no closing record, an active window ends at the next shutdown, boot
  or sleep the input shows; with none, its end is not determined and it
  runs to the input's last record for attribution, saying so; likewise
  with no opening record. A resume reopens the active windows the sleep
  closed, not one locked or disconnected before it; a resume by a timer
  after which the host asked for sleep again within 10 s reopens none
  (added 2026-12-31). At a boot, with no
  stop shown before it, a caveat says that the active window's own end
  is not recorded. A crash is recorded at the next start, and its row's
  caveat on its time says that it came before then. Every logon session
  opens active windows, bar those of Windows' own accounts, told by
  their SID, and of computers' accounts, told as under Attribution; the
  overview counts the logon sessions of each (amended 2026-12-22). A
  network logon session that its logoff alone shows
  (logon type 3, no logon record read) opens none before the input's
  first Security record, since no record shows it on the host before
  then (added 2026-12-22). A logon session whose boot is not
  established opens none; the overview counts such logons, Windows' own
  accounts' aside, and a row of that time that no active window
  contains says that its boot is not established (added 2026-12-22).
  The logon sessions of the installation in `Windows.old` open theirs
  too, by the boots of its own System log. None reaches over the upgrade:
  at the latest one ends with that log's last record, its end not
  recorded, and one with no known logon begins no earlier than its own
  installation's System log. An event of one installation dated in the
  other's time takes none of its windows, and its row says that its boot
  is not established. A row that no active window contains says whether
  its time lies before that log or between the two (added 2026-12-30).
  Of a row with several times it can be, or of several attempts, each
  reason is given only where it holds at every one: that no logon record was
  read from before, or that its boot is not established, which says
  `no System log reaches it` where one time lies before the log in
  `Windows.old` and another after it. Else the row says that no active
  window contains its time, or that the account its program ran as was not
  active then (added 2027-01-02).
  The logon records written beside a reconnect, a switch back or an
  unlock begin no logon session, and nor does a logon whose logon ID
  recurs from one session to the next, so that no end can be tied to
  it; each keeps its row. A lock, disconnect, switch away or
  user-initiated logoff that names one of a pair of linked logons
  closes the active windows of both. Where no Security 4800 or 4801 was
  read, the overview says once that an active window may run through a
  lock (added 2026-12-21), and likewise for a disconnect without
  Security 4778 or 4779, with the number of LocalSessionManager 24 and
  25 records where any was read. Where no 4778 or 4779 was read, those
  records close and open active windows themselves (amended 2026-12-31: they
  closed and opened none, so that an account was put forward for days after
  its user had left). They name a session number and no logon ID. The logon
  is that of the last System 7001 of the number in the same start of Windows,
  with no 7002 of it between: the account's last sign-in (logon type 2, 7, 10
  or 11) at most 60 s before that 7001 (inferred). A 24 closes the windows of
  that logon and of its linked one where its address is another host's, or
  `LOCAL` for the console, and the record of the number before it is a 21, 22
  or 25; after a 23 it is the end of a logoff. One with no address closes none.
  A 25 opens them again, from another host or at the console (amended
  2027-01-01: a 24 at the console closed none, so that a user who had switched
  away stayed put forward). Where the logon of a disconnect is not known, nothing
  is closed: a row in that time that names the account by an active window open
  before it has a caveat with the times. Beside a clock set back the start of
  Windows of a 24 can be unknown; its session number is then followed by its own
  log's record numbers, and a row's time compared as written. The overview counts
  the disconnects and reconnects read and those of a known logon. Where a noise rule drops a logon
  session's logon row, its active windows go to the accounts noise file
  instead, bar one that a row's Attribution names, which stays in the
  accounts output, where that name is looked up (amended 2026-12-22:
  they gave no row attribution by active window); a row with an
  indicator match is never dropped.
- **The contract**: the column names and their order, every format
  above, the JSON Lines keys, those inside Details, `Records`,
  `Indicators not tested`, `Attempts`, `Repeats`, `Refused before`, `Errors in the
  engine`, `Row` and `Other row` and the overview's own
  among them (added 2026-12-22), the file names and the
  noise files' rule column. A new column is a minor release and goes
  before Source; a column removed or renamed, or a format changed, is a
  major one. Which
  rows appear, how records join, the wording of the Descriptor and
  Details, Criticality's level names and noise rules' names are not
  contract. Readers find columns by name.
- **A Timeline Explorer plugin and layout** of the analyser's own are
  released with it, optional: the CSV is complete without them. They are
  installed by hand, or fetched by the analysis machine's installer from
  the release (never kept by it), and released again with each release
  that changes the columns. The plugin's source is 0BSD, and code taken
  from Eric Zimmerman's plugin source code ships with its MIT notice.
  The plugin has one class for each of the timeline, the noise file, the
  accounts output and the accounts noise file, matching
  its header as written, its captions the column names; the overview and
  the programs output (added 2026-12-28), as the files output (added
  2026-12-31) and the two of autostart entries (added 2027-01-02), open as a
  generic CSV. It types `Time (UTC)` and the accounts
  output's `Start` and `End`, loads a "not determined" token as an empty
  cell and keeps `Time (host local)` as text, since a typed time with an
  offset is shown in the viewer's zone. Its default layout hides no
  column, gives Descriptor and Details the widest columns and `Time
  (UTC)` room for its full form, and names its rules `noctuary-<name>`,
  never `Format<n>`. It is unsigned; its SHA-256 is published with the
  release. No run loads it.
- **Colour** is on two cells of a row, never the whole row, and never
  the only sign of a value: each colour is the word in its own cell.
  - Tactics: the tactic the row's strongest technique serves in its
    action, where the knowledge base states which one; a light neutral
    fill where a row has tactics and the knowledge base does not state
    which one the action serves, or says that the record does not tell
    (`not told`, amended 2026-12-27); no fill where a row has no tactic.
    Tactics are grouped by meaning, one hue for each group, lighter and
    darker shades within it; light fills under black text, at a
    contrast of at least 7:1.
  - Criticality: red for critical, lightening to white for
    informational; "not stated" has a neutral look of its own, never
    white, so that it never reads as low.
  - Indicator match has no colour of its own: its text and the row's
    criticality carry it.
  - In Timeline Explorer the colours are cell rules in the plugin's
    default layouts for the timeline and the noise file; the accounts
    outputs have none. A CSV opened without the plugin has no colour,
    and the analyser ships no global rules.
  - In ODS the Timeline sheet and the Criticality cells of the Programs
    sheet (added 2026-12-28), the Files sheet (added 2026-12-31) and the
    Autostart entries sheet (added 2027-01-02) carry the same colours as
    standard ODF conditional styles, which Calc applies; the Overview and
    Accounts sheets and the noise workbook have none (amended
    2026-12-12; 2026-12-23: fixed cell fills were to stand in where Calc did
    not apply the styles).
  - The CSV, the JSON Lines form, the run log and the overview carry no
    colour. The README gives the legend: each colour, its word and its
    RGB value. The colours themselves are not contract.
- **The files output** (added 2026-12-31). Off the timeline: the files,
  folders and addresses that a record names with no time of its own. One item
  of one user is one line, whatever number of records name it; the same item of
  another user is another line. A path is compared without regard to letter
  case, an address by its own. Its columns: File or address (the path, the
  address, or a name alone, which a caveat says), Criticality, Indicator match,
  Host, Account (the user whose profile holds the record, `not determined` for a
  loose file), Listed by (the kind of record with its list's ID or its key, and
  what it says of the item), Latest time (UTC), Caveats and Source. `Latest
  time (UTC)` is a time by which what Listed by says had happened, the latest
  where several records give one, and empty where none does: never when the item
  was opened. A caveat of what a record does not show stands only where no other
  record of the item shows an act. Those with a match stand first, then by path or
  address. There is no noise file of it, and no attribution.
  - An item whose whole path or address a row has as a value, in a record that is
    not out of another user's profile, has no line: one file would stand in two
    places. This is asked of the rows of all times and of the noise file's, as for
    the programs output (ADR 0012), and never of a name alone. The date window
    does not limit the output.
  - The criticality is `1 critical` where a case indicator is the whole path or
    address or its last part, else `6 not stated`; no other indicator is tested,
    and the program that lists the item never is. An item that a row names is a
    line after all where a value it matches is on no row.
  - From a custom Jump List come the pages of a browser's categories and the
    files, folders and addresses of another program's, each with the category's
    heading as the list has it. A page's meaning goes by the argument its entry
    starts the browser with, not by the heading, which is in the user's language.
    A closed page was open in that browser profile and was closed by the list's
    last write, its latest time (the knowledge base, inferred from Chromium's
    code; Edge's own was not read): who closed it and when it was visited are not
    known. A page ranked high shows no visit, since the browser adds some of its
    own; nor does one of the earlier Edge's top sites. A program's own tasks,
    told by their category's type, and an entry that names no file, folder or
    address in what is read of it have no line, and the overview counts them. The
    property store of an entry is not read, so an address that stands only there
    is not shown.
  - The run log gives the records handed on, those on a line and those of an item
    that a row names; where they do not add up, Processing fails.
- **The autostart entries output** (added 2027-01-02). Off the timeline: what
  starts a program at a start of Windows, a logon or a logoff, by the registry's
  values and the files in the Startup folders. One entry is one line. Its columns:
  Name, Command (as the hive holds it; a shortcut's target and arguments; another
  file's path), Criticality, Indicator match, Techniques, Host, Account, Place, Starts
  at, Switched off, Starts on record, First start on record (UTC), Last start on record
  (UTC), Key last written (UTC), File created (UTC), Caveats and Source.
  The noise file has Noise rule too. What the places mean is the knowledge base's,
  inferred in the main. Those with a match stand first, by level, then by place,
  account and name. The date window does not limit the output. Services and scheduled
  tasks are not in it, which the overview says once.
  - Account is the user whose hive or folder holds the entry, `Default profile` for
    what each new user's profile takes over, and `not determined (the machine's, for
    no one user)` for the rest. It is not who set the entry, which the registry does
    not record; the overview says so once.
  - The time is the key's last write, and the column says that it is the key's: it
    can be for another of the key's values. The machine's Winlogon key is written at
    each start of Windows, so a caveat there says that it dates no change.
  - Switched off is what StartupApproved holds for the entry, in the list and the hive
    that belong to its place: `since <time>`, or `most likely` where the value's first
    byte or the kind of entry was not seen so in a test. It is never said who did it.
  - An entry that its key no longer has, deleted or there only before the logs, takes
    none of the values beside it: a caveat says that whether it was switched off, a
    script's parameters, or Active Setup's IsInstalled then are not known.
  - Each shortcut chosen from a Startup folder has a line, also where LECmd gave nothing
    of it (of 0 bytes, or refused): its Command then says so.
  - An entry of `Windows.old` and one of the Default profile start nothing here, which
    Starts at says. A value that is there only before a hive's logs are applied, or
    that RECmd recovered, is a line with a caveat. Left out are the copies in
    `RegBack`, the hives of service accounts and the system's own profile, and a value
    with no command.
  - Which entries go to the noise file: ADR 0005; the indicators and techniques: ADR
    0008.
  - Starts on record counts the entry's starts that the log Shell-Core/Operational has,
    and says how many of them can be of another entry (ADR 0012). `none logged` says that
    the log has none, never that the entry did not start: the log keeps its last records
    alone. Where the log does not cover the place, the input has no such log, or it was
    not read, or not whole, it says that in its place, and the overview does too. Which
    file is that log its records tell, whatever its name; one that gave none of them is
    told by its name. The two times are of the first and the last start that ran. The
    overview says how far back the log goes, and how many starts are of an entry not
    known by name.
  - The overview names the users whose Startup folder no file of the collection is
    from: Windows puts a `desktop.ini` there, so such a folder is not known to be empty.
  - The run log gives the values and files read and what became of each; where they do
    not add up, Processing fails.

### Consequences

- An analyst who wants a record's exact place, or an agent that checks
  a row against its records, runs with `-JsonLines`; the CSV names the
  artefacts only.
- Two files with no source path and the same name share one Source
  entry; the JSON Lines form's `Records` tells them apart.
- A line-by-line reading of the CSV, such as `grep` or `head`, splits
  a row whose Details runs to several lines; a CSV parser, or the JSON
  Lines form, does not.
- In Timeline Explorer, the analyst's own date format decides whether
  the fraction and `Z` of `Time (UTC)` show; the README is to give the
  format that shows them, `yyyy-MM-dd HH:mm:ss.fffffff K`. A layout the
  analyst has changed keeps its column order after an upgrade, so a
  column added in a later release lands at the end until that layout is
  removed.
- An analyst who opens the CSV in Timeline Explorer without the
  plugin, or in Calc, sees no colour; the Tactics and Criticality words
  carry the same information.
- Where the knowledge base does not state which tactic an action
  serves, or says that the record does not tell, the Tactics cell shows
  the neutral fill, and the release says so.
- With `-NoCsv -Ods`, the noise files are only in ODS, which a text
  search cannot read.
- In ODS, a Details of more than four lines shows its first four in
  the sheet, the rest held in the cell; a time shows to ten
  microseconds, the CSV and JSON Lines forms keeping all seven digits;
  an output past Calc's row limit is read across further sheets, which
  a sort or filter covers one at a time (amended 2026-12-12). A filter's
  list shows a time without its fraction and `Z`, and a time not known to
  be UTC, being text, sorts after all others (added 2026-12-23).
- Calc's import, with the character set left at Automatic, misread the
  CSV's UTF-8 in the project's test, so UTF-8 is to be chosen in its
  import dialog, and cells imported as text; the README says so.
- Each artefact's usual place, the host's zone setting and its clock
  changes, what opens and closes an active window, and which values
  lead Details for each kind of action, and which actions cross hosts,
  which values name each side and which name the same machine, are
  knowledge the analyser takes from its knowledge base; where it is not
  held, the release says so.
