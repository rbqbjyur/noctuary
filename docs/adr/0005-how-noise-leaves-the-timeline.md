---
status: accepted
date: 2026-11-30
---

# How noise leaves the timeline

## Context and Problem Statement

This decision is for noctuary, the analyser, in its 2.x releases. Each
release brings a part of the design: the README says what the current
one reads and writes.

The timeline holds analyst-level actions only: every record a tool's
run keeps (of the event logs, those of the event set) is read, and
noise is then kept off the timeline by noise rules. What counts as
noise, and under which conditions, comes from the artefact knowledge
base; how a rule is written and applied, and what a run says about what
it dropped, is the analyser's. An examiner will ask why records that
the tools wrote are not on the timeline, on what grounds, and how to
see them. Several things make that harder than a list of things to
skip:

- a record that is routine on its own can matter in number, such as
  many failed logons from one source;
- what is routine on one kind of host can be unusual on another;
- the knowledge a rule rests on may not be settled;
- a dropped record leaves no row to carry a caveat.

## Considered Options

- Mark noise on the timeline instead of dropping it.
- Drop noise and only count it.
- Drop noise, count it per rule, and keep every dropped row in a file
  of its own beside the timeline.
- For a rule whose knowledge is not settled: drop as for any rule; or
  keep its rows on the timeline with a caveat.
- Let the analyst turn dropping off, or add rules of their own.

## Decision Outcome

Chosen option: noise is dropped from the timeline by rule, counted per
rule, and every dropped row is kept in a noise file beside the
timeline; a rule applies by its condition whatever the certainty of
the knowledge it rests on, and that certainty is shown on the dropped
row in the noise file and in the rule's entry in the overview, with one
line in the Warnings section for all the rules whose knowledge is not
settled (amended 2026-12-22: a line for each). Because marking noise on
the timeline would leave
the analyst wading through what the timeline is meant to take away;
because counts alone would not tell the analyst which records went;
and because dropping a rule's rows only when its knowledge is settled
would let a grade of certainty decide what the timeline holds, while
the noise file already leaves nothing dropped out of the analyst's
reach.

- A rule applies to a row, after its records are joined into one
  action and after the date window (ADR 0004). A match drops the whole
  row, and each of its records counts as dropped by that rule, unless
  it also sits in a row that is kept, where it counts as in a row.
- Rules are data, one table in the knowledge file (ADR 0007; amended
  2026-12-23: in the script), bar those on SRUM's uses, which are in the
  script (ADR 0006; added 2026-12-28), and a second for the contexts
  they ask for (below; added 2026-12-22). Each has a name of the
  analyser's own, the records whose rows it tests, named by what
  identifies them (a Windows event by its channel, provider and ID),
  and conditions on the row values those records gave, all of which
  must hold; one may give several comparisons of which one must hold
  (added 2026-12-22), and a condition may narrow a rule to one kind of
  record, such
  as a 4624 of one logon type. The row values are taken once from a
  row's records when they are joined, deduplicated, each still known
  by the field and kind of record it came from; no rule reads the
  records again. (Amended 2026-12-02: it read "conditions on the values
  of those records".)
  Each comparison is one of a list of named forms (equals,
  one of a set, starts with, ends with, contains, each with its
  opposite), the same list indicators' conditions use, a form added to
  it by name when a condition needs one, a pattern form among them (amended
  2026-12-12, ADR 0008), one for an address within a network, one for a
  SID of Windows' own accounts, and two that compare a value with the
  host facts, the examined host's own account name and the addresses it
  held (the last four added 2026-12-22), and one that compares a value
  with another field of the same record (added 2026-12-25); no other
  program's rule language is emulated.
  (Amended 2026-12-15: it read "a closed list of literal forms" and "no
  pattern language is used"; amended 2026-12-22: the forms listed had "a
  number at most or at least", and neither "contains" nor the
  opposites.) A condition on a value the row values lack is not met, so
  the row is kept.
- A rule drops a known ordinary form of an action, told by its record's
  own values and, where these do not settle it, by the record's context;
  never by an account alone, whether its SID or its name. A service
  logon of SYSTEM by `services.exe`, under its usual process ID, is
  dropped; a logon of SYSTEM in a form no rule describes, one from a
  public address among them, stays, since nothing says that it is
  ordinary (added 2026-12-22).
- A rule on a program tests its full path and the account it ran as; one
  on a service, the key name in the record's own bytes, never the name
  shown, which is in the host's language and can be given to any service.
  What such a rule cannot tell apart, the caveat on each row it drops
  says (amended 2026-12-28: the overview's line does not): a listed service started or stopped
  by a person or an intruder, whom the record does not name, or an
  intruder's code inside a listed program (added 2026-12-25).
- Where such a path is in the Windows folder, the folder is the host's
  own, read from its registry, never taken to be on C:, and a record of
  `Windows.old` goes by that installation's own. Where it is not known,
  the rule is not met on that installation's records. A rule with no
  other path is not applied, and its line in the overview says so,
  where the folder of no installation in the input is known. Where one
  of the two is, the rule counts as applied, and one line of the
  overview says that such a path met no rule on the other's records. On another drive than C: the row's caveat
  says it, since the knowledge base has seen such records with Windows
  on C: alone. The narrower kinds of record that name such a path are
  told the same way; a path written with `%SystemRoot%` or `%windir%`
  is compared as the record writes it (added 2026-12-26).
- A rule on a service also asks the host's SYSTEM hive whether the
  service is set to run the file Windows sets for it, each value whole;
  one that is not, or has no key there, stays on the timeline. The hive
  tells the settings at the collection, not at the event, and not
  whether the file was replaced in place. Without the hive the list
  alone decides, and the rule's line says so (added 2026-12-25).
- Windows stops its services as it ends, and no record says that Windows
  asked for it. Such a stop is dropped by a second record: an end of Windows
  (event 13 of Kernel-General) from 2 s before it to 30 s after it, on Windows
  Server 2022 and 2012 R2. It is dropped only for a service the rule lists:
  those that clean installs of Windows Server start automatically, with BITS,
  `netprofm` and `wuauserv`. The stop of a service for security, remote
  access, shadow copies or backup matters whoever asked for it, and stays.
  Another maker's security agent is one of those, and no list can name them
  all, so the rule lists what goes, not what stays; the services of a server
  role stay with the rest until the knowledge base names them. On Windows
  Server 2022 a per-user service is told the same way, by a name of its
  template's, `_` and hexadecimal digits: its stop at most 2 s from a logoff
  that ended a session (Winlogon 7002), and its start at most 30 s after a
  logon that opened one (7001), or 180 s for one that starts delayed. One
  whose template starts on demand keeps its start. All of this is told by
  time alone, and a person's or an intruder's start or stop in those seconds
  is dropped too, which the caveat on each row says. None of these rules
  takes a record of `Windows.old`, whose release is not read (added
  2027-01-01). The rule on an anonymous network logon with no address, which
  holds on some releases too, takes none either (added 2027-01-01).
- Windows starts many of its services each time it starts, and the record of
  such a start names nobody either. It is dropped on Windows Server 2022 and
  2012 R2 where it is the service's first in the log since Windows started
  (event 12 of Kernel-General), at most 300 s after that. The service must be
  one that clean installs of the release start automatically, and the host's
  hive must have it so: the start type, `ImagePath` and `ServiceDll`. Any later
  start stays, and so does the first start of a service set otherwise, such
  as Defender's on a host where somebody changed its start type. The order
  within a log is that of the record numbers, and the seconds are counted with
  the steps of the clock taken out (ADR 0001) (added 2027-01-01).
- Windows Update and BITS stop by themselves once they have had nothing to do
  for a while. On Windows Server 2022 a stop is dropped where the service had
  run 595 to 660 s (`wuauserv`) or 115 to 125 s (BITS), in the same log with no
  start of Windows between, and the log has a later start of it. A stop after
  any other time stays: it can be an intruder's, and so does the last one, after
  which the service may have been kept from running. That the service ends
  itself after such a time is inferred from the runs of one used host, which
  the row's caveat says (added 2027-01-01).
- Both rules ask more of the hive than the others do: with no SYSTEM hive that
  tells, they drop nothing, since neither the list nor the time alone says how
  this host has the service set (added 2027-01-01).
- A rule can rest on records that are no events. A start or a run that
  Prefetch and BAM alone show, of a program Windows itself starts as a
  matter of course, is dropped by the program's path: a listed program
  below the Windows folder of the installation the record is of, on that
  folder's volume. The folder is read from the registry, never taken to
  be on C:, and its volume is told as below; where either is not known, or
  two volumes could be it, the row stays. These records name no parent,
  command line or service, and Prefetch no account, so a start by an
  intruder, an intruder's code or service in the program, or a file put
  in its place cannot be told from an ordinary one, and is dropped with
  the rest; the rule's caveat says so on each row. A row that also holds
  an event, or a launch asked for in the shell, stays, since it says
  more. A path that a Prefetch file's
  hash does not prove counts too, and its row says so in Details. The
  knowledge base has seen these records with Windows on C: alone; on
  another drive the row's caveat says it (added 2026-12-25). Two programs
  are listed on some releases alone, `mscorsvw.exe` and `TiWorker.exe`, the
  second by the beginning and the end of its path. Each has a rule of its
  own for those releases, which takes no record of `Windows.old`, whose
  release is not read (added 2026-12-31).
- A use that SRUM alone shows is dropped the same way: a listed program by
  its path in the Windows folder, three of them as SYSTEM alone, and
  `svchost.exe` with no group of services or a listed one; and a host of
  services whose name SRUM makes up, by the form of that name. A use on the
  row of a run stays with that row (added 2026-12-28). So are, as SYSTEM,
  `mscorsvw.exe` and `TiWorker.exe` on the releases of their rules by
  Prefetch, and, where SRUM ties no byte sent or received to the use,
  `spoolsv.exe`, `SearchIndexer.exe` and `wininit.exe` as SYSTEM and
  `msdtc.exe` as NETWORK SERVICE (added 2026-12-31).
- Windows' volume is the one with the drive letter of the Windows folder.
  BAM, SRUM and older Prefetch files name a volume by a device number,
  `\Device\HarddiskVolume<n>`, which stands for it for one mount alone.
  Its letter at a record's time is that of the last event 98 of Ntfs in
  the installation's own System log that names the number, from the last
  start of Windows (event 12 of Kernel-General) up to that time. A use in
  a period is asked at both its ends: one that is another volume's leaves
  it out, and one that is Windows' is enough where the other is not told.
  Prefetch files of Windows 10 and 11 name a volume by an ID that it keeps
  until it is formatted. The hash in such a file's name is made of the
  program's path with the device number, so it ties the ID to a number
  and, by the 98s, to a letter at the time of a run. The IDs so tied to
  the Windows folder's letter are Windows', and then no other is.
- Where neither tells (an older Windows, a record from before the log's
  first start, a volume that a 98 names by its GUID), the volume is the
  one that proved paths below the Windows folder name, in Prefetch, in BAM
  and in SRUM's uses of `csrss.exe`, `lsass.exe` and `services.exe` of
  `System32` as SYSTEM; records on a volume that a 98 or a hash shows to
  be another's are left out. Two such volumes leave it unknown, and a
  device number does not hold where any 98 gives it another letter, or
  the letter another number. It is never the volume with more records.
  Records left so are dropped by no rule here, and Warnings say it once
  for each installation. That a 98, the hash and those three uses show the
  volume is inferred. All this replaced a device name held as one for the
  whole collection, and two volumes with a Windows folder left every
  record unknown (amended 2026-12-31).
- The run of a scheduled task is dropped where the task's path and its
  action are together one of the pairs the knowledge base found on clean
  installs of Windows, never where each is only listed, whether the run
  succeeded, failed or was ended, and with all its records. On a release
  whose clean installs were read, only that release's pairs count; on any
  other, or where the release is not known, as below `Windows.old`, all of
  them. A run that somebody asked to be stopped stays, whoever the record
  names: Windows ends its own tasks at their time limit as a matter of course,
  and no such request has been seen of it. A run stays too where the last the
  input shows of the task before it is its creation, or a change by an account
  that is not Windows' own, as the run is put down to that change (ADR 0011),
  and where the order of the run and the task's changes cannot be told. A
  change most likely made by a user's account (ADR 0011) keeps it too (added
  2027-01-01). A change that names nobody does not keep it, since Windows
  changes such tasks by itself, nor does a person's earlier creation or
  change once an update that
  names nobody, or by Windows' own account, has followed; each has its own row.
  The rule's caveat says what it cannot tell: who started the run, its
  arguments, and the file or class behind the action (added 2026-12-28).
- A rule can leave its form to the kind of record: where a narrower kind
  of record shows an action of its own, told by the record's values, the
  rule names that action and has no condition besides. What Windows'
  setup writes of accounts and groups, its reports of failed updates,
  Defender's bookkeeping values and Windows' own WMI consumer are told so.
  A row that shows none of a rule's actions is in none of its counts
  (added 2026-12-26). A 4781 whose old and new names are the same is told
  so too, and dropped only as SYSTEM: that condition is the analyser's
  own (added 2026-12-27). So are the programs Windows itself starts as
  SYSTEM at its start and for a new Windows session, by a 4688: ten pairs
  of a program and its parent, the parent told by its name, or in two of
  them, where that is empty, by its process ID, 0x4. The caveat says what
  it cannot tell: a parent that was set, a file in the program's place,
  code in it, and who opened such a session. A row that an indicator match
  keeps reads as any other start: its text does not call the program
  Windows' own (added 2026-12-31).
- A refresh of Server Manager is told so by the start of its WMI provider.
  The starts of three more providers at most 7 seconds after it are part of
  that row (ADR 0012) and go with it. That tie is by time alone: a start of
  `cimwin32.dll` that another client asked for in those seconds goes too, as
  the caveat says; any other start of it stays. The watch that the Security
  Center service registers for changes to the security products is told so
  too, by its query, its namespace and its account (added 2026-12-31).
- The per-user audit policy table, which Windows makes at each start, is
  noise where it holds no user (4902, `PuaCount` 0). A record with another
  count stays: such a policy can keep a user's acts out of the Security log
  (added 2026-12-31).
- What such a form cannot tell, the caveat on each row says. Of the
  accounts and groups: an intruder's code that runs as SYSTEM writes the
  same record; a 4735 or 4737 does not say what changed; an account an
  intruder names `defaultuser0`, made before any other, looks the same.
  The 4735, 4737 or 4738 that Windows writes beside a rename can look like
  one whose name is unchanged, and goes too; the rename, its 4781, keeps
  its own row (added 2026-12-27).
  Of the reports: three of the eight names do not say who asked for the
  update. Of Defender's values and the WMI consumer: whoever can write
  one leaves the same record. A step of the clean-up of Defender's parts
  is left out of its form, since it can be a sign that Defender was shut
  down (added 2026-12-26). Of the BITS service's watch for remote PowerShell
  sessions, dropped only where that service started in the same process at
  most 10 s before: other code in that process can register the same, and on
  Windows Server 2022 it hosts other services too (added 2026-12-31). Of
  that service's failed request for the host's own WinRM listeners, dropped
  only where the request is on the row and the service started in the same
  process, from 10 s before it to 1 s after: what a program that listens on
  port 5985 in WinRM's place gets from it (added 2026-12-31).
- Defender takes its two update-ring values (`MpEngineRing`, `MpCampRing`)
  away and writes them again unchanged as it starts or updates, each half a
  5007 of its own. Neither record says alone that the value is as it was, so
  each is dropped by the other: the same text on the opposite side, written at
  most 10 s after it was taken away. They stay two rows, and the noise file
  has both. A half with no other, or whose other has other data, stays. The
  caveat says what this cannot tell: who did it, as the record names nobody;
  and that Defender most likely started or was updated then is hidden too
  (added 2027-01-02).
- Where the values of a report have no names, who asked is taken from its
  place in the text only when every value before it has its own form and
  what follows it is what a report has there; else the row stays (added
  2026-12-26).
- A change of the clock in the form of the Windows Time service is
  dropped where it is less than a minute. The bound is the analyser's own,
  and nobody has reviewed it (added 2026-12-26).
- The privileges assigned to SYSTEM's own logon session (logon ID
  `0x3e7`, which its service logons share) are noise even beside a logon
  of SYSTEM that stays: an analyst learns nothing more from them than
  from the logon (added 2026-12-22).
- A restore point that Windows made by itself is dropped where its
  description and the program that asked are together one of the pairs the
  knowledge base holds: a scheduled one, one of Windows Update, one of the
  Windows Modules Installer. The program is told by its whole path in the
  Windows folder, a scheduled one by its whole command line. Any process
  can give either, which the rule's caveat says. One that an installer or
  a person asked for stays, and so does one whose text cannot be split
  into the two (added 2026-12-31).
- Refused logons are not noise, however many: those that follow one
  another are one row of the timeline (ADR 0011), so that their number
  buries nothing (added 2026-12-22).
- A context is one of these: a record of a stated kind beside it, within a
  stated number of seconds and, where the rule asks it, with the same value
  in a stated field, such as the process ID (amended 2026-12-31: it was of
  the same account);
  the value that more than half of the rule's records share since the same
  start of Windows, such as the process ID of `services.exe`; or the logon of
  the same logon session, dropped by a rule, without which its logoff and its
  privileges stay. A fourth, a dropped logon of the same account within a
  stated number of seconds, is gone, and no rule asks for a record of the same
  account now: the credentials a logon was asked for with, and a new or
  deleted local account's place in the group None, stand on the row of the act
  they are part of (ADR 0012; amended 2026-12-27). These are each of one
  sort of rule: the program's place in the host's own Windows folder; the
  service's file in the SYSTEM hive, the one Windows sets for it, and with it
  the service's first start since Windows started, or a run of its usual length
  (these two added 2027-01-01); a scheduled task and action of a clean install,
  with what the input shows of the task before the run (added 2026-12-28); and the start of the same
  PowerShell engine, dropped by a rule, without which its stop stays (added
  2026-12-31). A context is looked for among
  all records of the input, those outside the date window too, which give the
  row nothing and make no row there (added 2026-12-22).
- Where a row holds several records of a kind the rule tests, each must
  meet it; a row that also shows an action the rule does not name is
  kept (added 2026-12-22). So is one where a single record holds a value
  that speaks against the rule's action, though another record of the row
  shows it; a record that only leaves a value out does not keep it (added
  2026-12-26).
- Dropping a row changes where it is written, and where the active
  windows of a logon it shows are (ADR 0011), and nothing else: its
  records still serve logon sessions, active windows, attribution and
  cross-references (added 2026-12-22).
- Where the knowledge states a count, a rule carries it as a bound:
  the rows that match the rule and share named values, such as the
  account or the source, within a time span, are dropped only while
  the number of records they rest on stays within the bound.
  Past it, every row of the group is kept. No rule has a bound yet
  (added 2026-12-22).
- A rule may hold only on one host role, such as a workstation, a
  member server or a domain controller. The host's role is one of the
  host facts, read
  from the collection with what it rests on. Where a run does not
  establish the role, a rule scoped to a role is not applied and its
  rows are kept. Where the host may still be one of several roles, a
  rule that holds on every one of them is applied (added 2026-12-22). A
  rule may in the same way hold only on some releases of Windows; where
  the host's is another, or is not determined, it is not applied, and the
  run log and the overview say so (added 2026-12-26).
- A row with an indicator match is never dropped, nor is that of a logon
  that got in after refused ones (ADR 0011; the last added
  2026-12-22). An event's tie to an
  ATT&CK technique does not override a noise condition: that
  precedence is the analyser's own, since a noise condition is the
  knowledge base's statement of when its records show nothing an
  analyst needs (amended 2026-12-16: it read as if the knowledge base
  set the precedence).
- A rule rests on one answer of the knowledge base or, until the
  knowledge base has decided on it, on an unreviewed test of the
  analyser's own that was sent to it. A rule of the second kind is not
  settled, and each row it drops says so. Where there is neither, or the
  answers conflict, there is no rule, and the release names a knowledge
  gap (amended 2026-12-22: a rule rested on the knowledge base's answer
  alone).
- There is no parameter to turn dropping off or to add a rule.
- **Shortcuts created, the Game Bar's addresses, own folders browsed** (added
  2026-12-31). One rule each, which a match with an indicator overrules.
  - The Game Bar's addresses: two alone, its check of its list of games and its
    tips at a game's start, on an entry of its own Jump List or a Recent
    shortcut. The rule rests on these being the overlay's housekeeping in
    ordinary use, not on nobody having asked for them. Its other addresses
    stay: one can be an opening of the overlay itself.
  - Own folders browsed: every folder of the row on the Windows volume and in no
    other user's profile, or a place of Windows' own shell, such as the Control
    Panel. An intruder at the user's session leaves the same, which each row it
    drops says. A drive with another letter stays on the timeline though nothing
    says what is behind it.
  - Shortcuts created: every one, wherever it points, but for one in a Startup
    folder. Windows and programs make them as a matter of course, and nothing
    in the record tells a person's or an intruder's from those. An intruder's
    own shortcut with no known sign goes to noise too, so the noise file is
    where to look for one. Each row there says so. Until signs are read on
    what a shortcut points to, a case indicator alone keeps one on the
    timeline, as the run log says.
  - Autostart entries have a noise file of their own (ADR 0011). An entry is ordinary
    where a clean install of the host's release has one equal to it: its place, its name
    and its whole command, in any letter case, a user's folder and a version number in
    the command apart (the knowledge base, inferred). Equal by name alone is not enough.
    Where the release is not known or its clean install was not read, an entry that any
    release has is ordinary; a user's own only on a host known to be a Windows client,
    since none was read on a server. An installed program's entries are never ordinary.
    Whether the program that an ordinary entry names was replaced is not checked, which
    the overview says once. An entry with a case indicator is not in the noise file;
    other indicators are not tested on an ordinary one. Of a Startup folder's files
    `desktop.ini` goes there too: every folder read has one, hidden and a system file,
    which most likely starts nothing. Its attributes are not read, so a changed one
    cannot be told (added 2027-01-02).
  - A start by an ordinary autostart entry is noise, on its own row and on that of the
    program's start: where each entry it can be is ordinary, and the program that ran is
    known to have the path the entry names, its drive with it. A path by Windows' own
    variables is on the drive of the host's Windows folder; the volume of a run in
    Prefetch is told to be that one as for the other rules, and a path its file does not
    prove, or a volume nothing tells, keeps the start on the timeline. So does an entry of
    several words with no quotes, unless the program that ran has the whole text, or its
    first word, as its path. A start whose entry is not known by name stays, a start that
    another entry without that mark can have caused too, and so does one with an
    indicator match or of an entry with a case indicator's (added 2027-01-02).

### Consequences

- Every drop is accounted for in the run's reconciliation (ADR 0003):
  each record a tool wrote is in a row, filtered out by the analyser
  after the run, dropped by a noise rule, or not in a row with its
  reason.
- The run log counts drops per rule and per tool output, a rule that
  dropped nothing included, and per rule the rows kept, by reason: an
  indicator match, a value it tests not recorded, another action on the
  row, a context not met (amended 2026-12-22: it gave the second alone).
- The overview gives one entry per rule: its name, its condition in
  words, the knowledge it rests on with its certainty, its count, and
  the rows kept, by the same reasons (the last added 2026-12-22); a
  rule not applied because the host's role was not established is named
  with that reason. In the CSV, the rules applied that dropped and kept
  no row have one entry together, which names them (added 2026-12-22).
- The noise file holds every dropped row in the timeline's columns,
  with one more naming the rule that dropped it. Its Source names the
  artefacts each row rests on, as the timeline's does, and its JSON
  Lines form gives each record's place in the kept tool output
  (amended 2026-12-07, ADR 0011, where it had said that its source
  references locate each record in the kept tool output; no output
  is hashed: amended 2026-12-07, ADR 0009).
- A drop resting on knowledge that is not settled carries its caveat
  on its row in the noise file, and the Warnings section has one line
  for all such rules together, with the number of rows they dropped; the
  overview's entries say which they are (amended 2026-12-22: a line a
  rule, which was noise itself).
- Each rule records the knowledge it was written from, in words, with
  its certainty and the knowledge snapshot's point in time; the run log
  and the overview name that point in time.
- An analyst who doubts a rule reads its rows in the noise file; the
  timeline itself cannot be widened to include them.
