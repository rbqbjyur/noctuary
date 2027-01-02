---
status: accepted
date: 2026-12-07
---

# How records become a row

## Context and Problem Statement

This decision is for noctuary, the analyser, in its 2.x releases. Each
release brings a part of the design: the README says what the current
one reads and writes.

One row of the timeline stands for one action, such as a program
running or an account logging on. The Eric Zimmerman tools write
records, and one action can leave records in several artefacts, while
one record can show more than one action. The analyser joins the
records of each action into one row, takes the row's values from them
once, and tests indicators, techniques, criticality and noise on those
values (ADRs 0005, 0008).

An examiner will ask:

- on what grounds two records were put in one row, and whose
  knowledge that rests on;
- which time a row is sorted by when its records hold several;
- what happens when a row's records give different values;
- where a value on a row came from when it is not in the row's own
  records;
- how a date window treats an action whose records fall either side
  of a bound;
- how a pattern across several actions, such as many failed logons
  from one source, is shown.

## Considered Options

What decides that records belong to one action:

- Rules of the analyser's own: records that share a value within a
  fixed time of each other, a record fitting two actions given to the
  nearer one.
- The knowledge base's statements of how each action's records relate
  (the values they share, such as a logon ID, their order and timing,
  each record's role, how two occurrences of one action are told
  apart), which the analyser's rules carry.

A record that holds several times, such as a file record holding a
file's creation, modification and access times:

- One row for the record.
- One row for each action it shows.

A joined row's time:

- The earliest time among its records.
- The time the knowledge base ranks as the action's own for that kind
  of action.

Values from a record of another action, such as the logon session
behind a process start:

- The account only, for attribution.
- Every value the cross-reference gives, marked as coming through it.

A date window and an action at its edge:

- Widened by the analyser so that records of an action just outside
  it can join.
- Taken exactly as the analyst gives it, and compared with the rows, not
  with their records (amended 2026-12-27, ADR 0004).

A condition over several actions:

- Every row of the group that meets it is marked.
- Only the row that reaches the count is marked.
- One row of its own for the group, as rule engines write an alert.

A record an action can have but a row lacks:

- Listed on every row that lacks it.
- Not shown on the row; tested only where the knowledge base states
  that the absence is itself a tell.

## Decision Outcome

Chosen options: the knowledge base's statements of how records relate,
carried by the analyser's join rules; one row for each action a record
shows; the time the knowledge base ranks as the action's own; every
value a cross-reference gives; the date window taken exactly; every row of a group
marked; an absence tested only as the knowledge base states it.
Because how the records of an action relate is a fact about artefacts,
which is the knowledge base's to research and state, so rules of the
analyser's own making would be guesses presented as joins; because the
earliest of several times can be when a record was written, not when
the action happened; because a value reached through a cross-reference, such as
the address a logon came from, is part of what the analyst needs to
read the action; because the analyst who sets a date window sets its
margin too; because a row stands for one action, and a pattern is made
of the rows that show it; and because a list of what a row lacks would
repeat on most rows and give the analyst nothing to act on.

- **Join rules** are data, one table in the knowledge file beside the
  noise rules (ADR 0007; amended 2026-12-23: in the script), bar one of two
  Remote Desktop records, which is in the script (ADR 0006; added
  2026-12-28), each with a
  name of the analyser's own and the knowledge it was written from, with
  its certainty and the knowledge base's point in time. What a rule states is the knowledge base's; the analyser
  decides only how rules are written down and applied, and its rules
  take their final form from the knowledge base's answers. Where the
  knowledge base does not state how an action's records relate, the
  release names the knowledge gap (ADR 0003); the analyser has no rule
  of its own in its place, with one exception, refused logons: which of
  them make one row, and which of them a logon came directly after, are
  its own choices (ADR 0011), and claim nothing of how their records
  relate (added 2026-12-22). Actions alike in everything but the time, told as
  one (ADR 0011), are another such choice: nothing is joined, each stays
  an action of its own in their number (added 2027-01-02). The run log
  and the overview count the ties each rule made, one for each record it
  joined to an action's others (amended 2026-12-23: it read "the rows
  each rule made"), and the overview gives each rule's certainty once; a
  row gives none (added 2026-12-21). No parameter turns joining off or
  adds a rule.
- **Order and distance** (added 2026-12-21). Where a join asks for the
  order of two records, or the time between them, the changes made to
  the host's clock are taken out first, as far as the records of those
  changes and the knowledge base's word on their time zone allow; the
  overview says from when they were, or why they were not. A time the
  clock was set back over can be before or after the change; the order
  its log was written in settles which, where it can (added
  2026-12-22). One of the two can fall between a clean stop and the start
  after it in the System log, where Windows was not running and no clock was
  read: the time is then the other, in the boot that it names. That holds more
  than ten seconds from either, and not where the boot after the stop has a
  record of an unclean one, since a boot that the log has nothing of can lie
  between. It holds for an event, a run in a Prefetch file and a value of BAM's,
  and for SRUM's whole minutes from two minutes after the stop on, as the
  knowledge base has it; that it does where a time has two places is inferred.
  Any other time keeps both: a registry key's last write and a file's time can
  lie anywhere in a stop, which does not show either to be the wrong one, and
  of the rest it is not known (amended 2027-01-02: it read as if it held for
  every time). Before, a
  record of the boot stood in none, hours early, and a person's active window
  could run on past the disconnect that ended it (added 2027-01-01). In the
  host's own System log a record's number beside
  that of the record of the change says it whatever the times are, so
  that one stamped a hair past the time the clock went back from is
  still before the change; one of the last three before the change that
  bears the new time already is after it (added 2026-12-30). A clock put
  right while Windows was not running leaves no record of its own: a
  start dated before the clean stop numbered just ahead of it is taken
  as a change of at least that size. Order holds across it; the time
  spent off is not known, so there is no distance over it, and no join
  with a time limit reaches across. That a clock was set forward over a
  stop is not seen (added 2026-12-30).
  Where two records can still be ordered or spaced in more than one way
  and the join holds in only some, they are not joined,
  and the run counts them. A time of unknown zone is ordered
  against, and measured from, no time but one of the same field: so a run
  in a Prefetch file, a value of BAM's or a launch asked for in the shell
  whose time is not held in UTC on the host's release joins nothing but
  such a one (example added 2026-12-24; amended 2026-12-26: it read
  "joins nothing"). Where a join measures one field of a record that is no
  event's from the same field of another, as a shortcut's launch from
  that of what it opened, the distance is that of the times as written,
  whatever their zone and also where the clock was set back over them:
  both were read off one clock. It is wrong only where the clock was
  changed between the two, which the times cannot show (added
  2026-12-26). A launch asked for in the shell and its start, and the same
  launch in UserAssist and in RecentApps, have fields of their own, all
  read off that clock. Where it was set back over them, a time that can be
  before the change or after it is measured as written too, and the nearest
  within the join's limit is joined. Both times have to be known UTC, and a
  start whose place its log settles keeps it. Its weak place: a program
  started at the same reading of the clock before the change and after it,
  whose launch can go to the other start. None is seen. The alternative
  left them apart, one action on two or three rows, each with a caveat
  (added 2026-12-31). So too where a record is taken in (below) by its record
  number, as the one that ends an MSI install is: the numbers of one log
  tell the order themselves, and the distance is that of the times as
  written (added 2026-12-27). A join can go by record number too: the
  record that names a Remote Desktop connection's user and address
  (RemoteConnectionManager 1149) goes with the last 261 before it in the
  same log, at most 60 seconds before, never with the nearest by time; a
  recovered record, or one with no number, is joined to nothing by it. What
  the Remote Desktop client of the examined host writes of a connection it
  tries goes so with the last 1024 before it of the same process ID, in the
  same boot and at most an hour before (added 2026-12-31); two connections
  open at once in one process are not told apart. The row of the 1149
  still says that a connection reached the service, never that anyone
  logged on (added 2026-12-28, reworded 2026-12-30). A
  logon ID ties records only within one boot, and nothing is tied by
  one where the input does not show the boot, bar two joins that ask for
  the two records within 2 seconds of each other instead: a session's
  lock with the switch away from the console, or with the dismissal of
  the screen saver, just before it (amended 2026-12-23: it gave no
  exception). In a join, a logon ID also ties two records of one log file
  where the boot of neither is known, if their times as written lie within
  2 seconds of each other; never where one's boot is known. So a logon has
  its special privileges, and the other logon of a split token, beside it
  too where the clock was set back over them, where they are older than the
  System log, and below `Windows.old` where that installation's own System log
  does not show the boot.
  The 2 seconds are the analyser's own choice, those of the two joins
  before; a look-up of a value in another action's record, and a logon
  session's end, still need the boot (added 2026-12-24).
- **The only candidate** (added 2026-12-25). Some records name nothing
  that ties them to another, so only their time and order do. Where the
  knowledge base holds such a join for the only candidate, a record that
  could belong to two or more is joined to none, however near one of them
  is; a candidate already joined to another record still counts. A join
  may also ask that the log of the earlier record begins before the later
  record: otherwise the one it belongs to may be gone from the log, and
  the next would be taken for it. A log whose first time is not known
  joins nothing by such a rule.
- **An upgraded host** (added 2026-12-24). Records are joined by what they
  name and when, wherever their files lie, below `Windows.old` too: only one
  installation of Windows ran at a time, so their times already keep the
  records of the two apart. The same holds for a look-up of a value in
  another action's record and for whatever else is concluded from several
  records or rows together. An upgrade restarts the host, though its starts
  can be in neither installation's logs. So a process ID or a logon ID in a
  record from below `Windows.old` ties to none in the current logs. The boots
  of that installation, and the changes to its clock, are read from its own
  System log: its records are placed by them, and so is a record that is no
  event's from before the end of that log, such as a use in SRUM, which an
  upgrade carries over. That log's last time runs on into the current log's
  first, so that both stand in one order; no boot of the one is a boot of the
  other, and a time that neither log reaches has none. Where that log does
  not end before the current one begins, or there is one on each of two
  drives, it is not used, and the overview says so (added 2026-12-30: that
  installation had no boots, and its rows from before a clock set back stood
  hours late with no caveat). Refused logons before the upgrade are neither
  told as one row with those after it nor counted before a later logon. A
  scheduled task's run is not put down to a change of a task on the other
  side of the upgrade by the task's name alone: that a task was carried over
  is shown by its ID.
- **A join that is not settled** (added 2026-12-21). A row carries a
  caveat where a join rests on an identifier not known to be unique,
  where the knowledge base holds a join as not shown on the examined
  host's release, and where a record fits two actions equally well and
  is left in a row of its own, so that the two rows may be one action; not
  where the other record is of an event that makes no row, since there is no
  second one to look for (added 2026-12-31).
  Each says what is there, never that a record is missing.
- **A record at one of two actions** (added 2026-12-24). A value of BAM's
  gives a program, the account it ran as and a time, which is that of the
  program's start or of its exit; the value does not say which. The records
  that do show a start or an exit are joined first. The value then goes to
  the nearer of the two within the join's limit, and to neither where they
  are equally near. One that goes to neither is a row that says the program
  was running, never that it was started or exited, and never counts as a
  run. The account it ran as is in Details and in the row's descriptor; it
  is not put forward as the one that acted. It does choose among the
  accounts active then, and where it is one of Windows' own the row names
  nobody (ADR 0011; amended 2026-12-28).
- **A program that Prefetch lists in WinSxS** (added 2026-12-30). On Windows 11
  25H2 a Prefetch file can list `dllhost.exe` or `RuntimeBroker.exe` under a
  folder of `WinSxS`, alone or beside `System32`, where the events of its
  starts name `System32`. A join by path missed those runs, and one start was
  two rows, the second put down to whoever was active. So a path in an
  `AMD64_` folder of `WinSxS`, as those two have, is compared as that of the
  file of the same name in `System32`, on the same volume and in the same
  Windows folder; one in a folder of another form, such as `WOW64_`, is
  compared as it stands. The join's rule and its time limit stay the knowledge
  base's. Not where the file's hash proves the path, as it does for
  `TiWorker.exe`, which runs from there, nor where the file also lists the
  name in any other folder, nor where it lists `WinSxS` alone and a 4688 or a
  Sysmon 1 names a start from that very path: a run is then tied to that start
  or to none. It is compared so in joins alone: the row, its signs, the noise
  rules and the output of programs keep the paths the file lists, and Details
  says that they rest on the file name. That the two paths name one program is
  a finding of the project's own, not in the knowledge this version holds.
- **A launch asked for in the shell** (added 2026-12-24). A value of
  UserAssist or an entry of RecentApps says that a user asked for a
  program and when, never that it started: a launch refused at the
  elevation prompt leaves the same value. Records that show the start are
  joined first. The launch then goes to the nearest start of the same
  program path at most 0.1 seconds before it or 5 seconds after it, and to
  neither where two are equally near. A launch cannot have asked for a start
  that came before it, but the two times are taken apart and can differ by some
  hundredths of a second (the 0.1 added 2027-01-01; until then it was 5 seconds
  on either side, and a start could take a launch asked for seconds after it,
  and its user as definitive). It adds to that start's row and never dates or
  words it. One that goes to none is a row that says the launch was asked
  for; no reason is given for the missing start, and it never counts as a
  run. A launch is never joined to a value of BAM's, which would put two
  records that do not show a start together as one. The same program in both keys of one
  user's hive within 5 seconds is one launch, which goes to a start as
  one, and a start takes one launch, the nearest: never two users'. Where
  the clock was set back over them, their times are measured as written
  ("Order and distance", above; added 2026-12-31).
  The launch is put down to the user whose hive holds it, and so is a
  start it is joined to where no event names the account that acted; both
  are definitive, since the input's profile list leads from the hive to
  the account. Where an event names another account, that one stands and
  Details says who asked. The other way, accounts active at the time,
  would leave out what the input shows. Its weak place: two users who
  start one program within 5 seconds of each other could be taken for one
  another where only Prefetch shows the starts, so Source names the hive.
- **A launch that names no program** (added 2026-12-24). A value of
  UserAssist or an entry of RecentApps can name an app's ID, or a file that
  another program opens (`.msc`, `.bat`, `.cmd`). It is a row too, named for
  what it names, and goes to no start by that name: a start's record gives a
  program's path. An entry of an app that also gives its program's path goes
  to a start by that path; its row is still named for the app, with the path
  in Details. An app's ID in both keys of one user's hive within 5 seconds is
  one launch. A launch through a shortcut leaves a value of the shortcut and,
  mostly, one of what it opened, at nearly the same time. The two are one
  launch, named for what was opened, with the shortcut in Details: the
  shortcut's value goes to the nearest other value within 1 second in the same
  user's hives, and to neither where two are equally near. The time alone ties
  them, since the names often do not agree. A shortcut's value with none so
  near is a row of its own, which does not say what it opened. All records of
  one launch go together: where one of them is joined to a start, all are on
  the start's row. Such a launch is its user's, as a program's is, bar one:
  clean installs of some releases hold a launch of Microsoft Edge or Teams
  that nobody need have asked for, some two to three minutes after the profile was
  made, and nothing in it differs from a person's. A launch of either app
  within four minutes of a new profile's creation is `not determined`, with a
  caveat, though a user's own launch in those minutes then loses its user. The
  creation is the time, finer than a millisecond, that two or more values of
  the user's hive share. Where such a launch is joined to a start that an event
  shows, the start keeps the account the event names, as any start does, and
  has the caveat. Leaving these launches out, as before, hid every app and
  console a user opened; a row for each shortcut beside its program's would
  show one launch twice.
- **A scheduled task's run, and a task that did not start** (added
  2026-12-28). A run's logon trigger (Task Scheduler 119, the one trigger whose
  record is read), its start and end, the start and end of its action, its
  failure (103, 202) and its being ended by Task Scheduler (111, 328, 329, 330)
  are records of one action, tied by the ID of that run. A row of its own for
  the failure or the end would show one run twice; left unread, as they were,
  such a run read as any other. Nearly all are tied through the record of the
  start (100): where the input does not hold that, they can stand on rows of
  their own. A task that did not start (101, 203) is another action, since
  nothing ran: its two records are one row where the 101 follows the 203 of the
  same task within a second.
- **A command opened from the Run box** (added 2026-12-27). RunMRU keeps the
  commands a user opened from the Run box and, in MRUList, their order. The
  key's last write dates the newest alone (the knowledge base, inferred). So a
  user's key is one row, at that time, and the others are in its Details as
  opened at or before it. A row for each command would put all but one at a
  time that is not theirs. The row is an action of its own: a value shows no
  start, and none ties it to one. It is put down to the user whose hive holds
  it, or to nobody where the input does not show whose that is, never to the
  accounts active then. Where MRUList is missing, or it and the values do not name each other one
  for one, or a value was deleted, something other than the Run box changed the
  key: its last write then dates no command. The row still stands there, the
  latest that any of them can be, names none in its descriptor and has a caveat.
  A hive read with its transaction logs and without, or a copy of it below
  `Windows.old`, gives a second row only where the key differs in it: that
  dates an earlier command.
- **The account from SRUM** (added 2026-12-24). A start that only Prefetch
  shows does not say what account the program ran as. SRUM's application
  timeline counts a program's use by account and period, and names the
  program by its file name alone. The row takes the account from it only
  where a period of that file name holds the start and every row of that
  file name, in each SRUM database of the input, is of the same account;
  the period by itself gave wrong accounts. So nothing is taken where a
  SRUM database did not pass, since a row lost from it could be of another
  account, nor from an account the OpenSSH server makes for a connection.
  Details labels the value as coming from SRUM by file name only; it is
  not put forward as the account that acted, and the run log counts the
  starts that got none, by reason. Where it is one of Windows' own, and no
  person is named beside it, the start is put down to nobody (ADR 0011;
  amended 2026-12-28). Such a row of SRUM's is a
  cross-referenced record: it makes no row of its own.
- **A use from SRUM** (added 2026-12-26). SRUM's application resource use
  counts, about once an hour and as Windows shuts down, what each program
  and account used since the writing before. That shows that the program ran
  in that time and gives no start (the knowledge base, inferred). It is an
  action of its own, a program used in a period:
  - The rows of one program, as SRUM names it, and one account are one period
    while no writing between them lacks the program and Windows did not start
    (amended 2026-12-27: a gap of over two hours ended it). SRUM hardly misses
    a writing: on eight hosts csrss.exe is in all 3,271 between its first and
    its last. So a writing without a program says that SRUM counted nothing for
    it since the one before, which breaks the use without showing that the
    program had ended. A time in which SRUM wrote nothing at all breaks none,
    however long. No number of minutes would do: the longer a gap, the seldomer
    it lies in one run, with no step at any length. A row for each writing would
    give a program that is always on a row an hour.
  - The row stands at the first writing's time, the first by which the
    program is known to have been used, and, where there were two or more, a
    second row at the last's (added 2027-01-01). Details give what the use is
    later than (the writing before, or a later start of Windows), the last
    writing and how many there were. Where there were two or more, each Descriptor gives the
    time of the other row, and the caveat says that the use began before its
    first record (amended 2027-01-01: one Descriptor said `in use from` the
    first record, which is no start). It says used, never running throughout:
    a program closed and opened again within the hour is in both writings. Nor
    do two uses of one program show that it was closed between them. A
    sign-out ends no period either: SRUM names the account, which can have several sessions. Nor
    does a start of Windows from before the System log's first record, which is
    not known. After an upgrade in place the database can go back to before it,
    so the starts in Windows.old's System log count too. On a release whose
    times are not known to be UTC no start is set against SRUM's, and none ends
    a period.
  - With a date window, the periods are made of every row of SRUM's, and a use is
    kept, whole and at its own time, where any part of its period is in the window
    (amended 2026-12-27: rows outside it were left out first, which cut a use).
    Such a use passes over a run whose own row is outside the window, for a
    later one in its period or a row of its own: it would else leave the
    timeline with that run (added 2026-12-27). A process's start and its
    exit are each held against the window by itself for this, so that a
    use beside a process that began before the window and ended after it
    has a row of its own.
  - The host of services is counted with the group of services it held, so each
    group is a use of its own. What SRUM names that is no program (System,
    Registry, Secure System, Memory Compression, a virtual machine's memory)
    makes no row, whichever of SRUM's two tables names it (amended
    2026-12-31: the application timeline's went unasked). Only a whole name
    counts, in any letter case and with no app package; a virtual machine's
    memory is a name that begins `vmmem` and has no extension. The
    application timeline writes Memory Compression as `MemCompression`, which
    has been read under SYSTEM's SID alone, so under another account it keeps
    its row. These are inferred.
  - Where another record shows the same path run in the period, the use tells
    nothing new, and is a cross-reference on that run's row, the first of
    several. Such a record is a start or an exit in it, a start before it with
    its exit after it, or a Prefetch run whose path the file proves. Where the
    record gives an account it has to be the use's; one that cannot be compared
    leaves the use a row of its own, since two rows for one run cost a reader
    less than a use hidden on another account's row. A BAM value tied to no
    start or exit does not settle it. What the use counts is of every run in
    the period, and its label says so.
  - A scheduled task's run is such a record too, from the start of its action
    (its end, where the log no longer holds the start) to the run's last
    record, where no start, exit or Prefetch run takes the use, and more
    narrowly: the use is of one writing, the run names its account, and that
    account's hive holds no launch of the path in the period (added
    2026-12-31; amended 2026-12-31: only a user's use was taken, so one under
    Windows' own accounts stood as a row beside the run it is shown with).
  - Network use adds its bytes to the use of the same program or app and account
    that has a row in its minute, else in the one before or after (amended
    2026-12-27: an app package's was tied to none). A path is compared with
    letter case ignored, a package's name letter for letter. By itself it is no
    action. A host of services has none: network use names the service itself.
  - The application timeline names a program by its file name. A program that
    no other record of the run and no use names is a use by that name, with a
    caveat that its folder is not recorded. SRUM writes that table less often, so
    its periods are ended by the writings of application resource use too.
  - A sign that a started program's path alone can meet is tested on a use as
    on a value of BAM's. An account SRUM gives is the one the program ran as. A
    use that is a row of its own is put down to it where it is a user's, and else
    to nobody (ADR 0011; amended 2026-12-27: it was never the one a row is put
    down to). A run's row that the use is on is never put down to it.
- **What is held of a program's file** (added 2026-12-24). Amcache, the
  ShimCache and MUICache hold a file's hash, original name, modified time,
  friendly name and company by its path. They show that a file was at that
  path, not that it ran, and give no time of a run. So they make no row, join
  nothing and date nothing: the rows of a start, a running program and a launch
  take their values as cross-references, looked up by path alone and labelled
  so. The path is one a record of the row gives whole, or one a Prefetch file's
  own hash proves; of two volumes that are named in one form the names have to
  agree. Several values for one path are all given, each once, since nothing
  says which was the file that ran. Amcache's SHA-1 covers a file's first
  31,457,280 bytes, so it is given only where the recorded size shows the file
  to be no larger: the hash of a part would be taken for the file's. MUICache
  is used only where Amcache has no entry of the file. An installation's
  records are its own: a row takes those of the one that ran at its time, the
  earlier one up to the last time in the event logs below `Windows.old`, the
  current one from the first time in its own logs, and nothing between the two
  or where they overlap. Unlike an account from SRUM, a value is taken from a
  file read in part, since a missing entry changes none that is there.
  RecentFileCache holds only paths and adds nothing to a row.
- **A program that no other row names** (added 2026-12-27; the bullet above
  said until then that these artefacts make no row). What Amcache, the
  ShimCache, MUICache and RecentFileCache alone name is given, and said to
  be no run:
  - An Amcache file entry has a time, the last write of its key. It is a row at
    that time, a file recorded in Amcache: the one kind of row that stands for no
    action. Its caveat says that the file was there at some time up to then.
    An entry written with 20 or more others of its hive within a second is
    tied to no run, and says so. One written alone is no sign of a run, and
    has no words on it. No account is put forward: `not determined`. No level
    is held for it, so it is `6 not stated`.
  - Such entries of one hive, none written more than a second after the one
    before, are one pass (added 2026-12-31). Those of a pass whose files lie
    in one folder next below the Windows folder or a Program Files folder are
    one row, at the first entry's time: the folder, the number of files, and
    their paths, as any long value in a file of their own (ADR 0011). A row
    for each says no more, and hid the few files that lie elsewhere. JSON
    Lines lists every entry under `Records`, a file's second too, which the
    number leaves out. A file elsewhere or straight in one of those three
    folders, one in the Windows folder's `Temp`, which is no installation
    folder, an entry not of a pass, and one with an indicator match keep a
    row of their own: the rows are made and tested one by one, and only then
    folded. Where a Program Files folder or the Windows folder is not known
    from the registry, its usual path on any drive is taken. The row is not a
    run of an action, so it has no `Attempts`.
  - The others, and an Amcache entry without a time, have no place on a timeline.
    They are lines of the programs output (ADR 0011), one for each program.
  - A program is named by a row where a value of any of the row's records, the
    noise file's rows among them, holds its path, whole or inside a command
    line, on a volume that does not contradict it, of the same installation. So
    a program that another one's command line only mentions is not here either.
    A file opened, saved, browsed to or sent to the Recycle Bin, and the target of
    a shortcut that was created, is not named by that row (added 2026-12-31): it
    shows that the file was there or was pointed to, nothing of a run, and would
    take what the programs output has of it from where an analyst looks.
    A path with an environment variable other than the Windows folder's, or in
    its 8.3 form, is not recognised as the same. The line stays, and says what the
    rows do have (added 2026-12-31): a run, a use or a launch of a file at its path
    in the other installation, or a short path of its own installation that can be
    its file: as many folders, and each short name's letters before the `~` the
    start of the long one, blanks and dots left out. Other files can have that short
    path too, so it ties nothing. A name with no folder (SRUM's
    application timeline, a Prefetch file whose path is not known) could be
    another file's: it takes no program away, and is a caveat.
  - .dll and .sys files are left out. A case indicator is still tested on them,
    and one that matches is a line. So is one on an entry with no path, and on a
    value that Amcache holds of a program a row names where no row has the value:
    the one case of a program that is both on a line and in a row.
  - A ShimCache entry that names a packaged app is left out the same way: a text
    with tabs, or (added 2026-12-31) the app's folder with `\Application` after
    it, where the folder's name ends in an underscore and the 13 characters of
    the publisher's ID, or is `ImmersiveControlPanel` in the Windows folder. It
    names no file, and its modified time is the folder's (the knowledge base,
    inferred). A case indicator meets the second form by the folder's name too,
    and the line gives the folder's time in a caveat, never as `File modified`.
    A path that ends so in any other folder is a file's and has its line.
  - Whether a row names a program is asked of the rows of all times, before the
    date window is applied (ADR 0004). The window then takes out Amcache's rows as
    any other. The other sources give no time of the program, so it does not limit
    the programs output. A program that only a row outside the window names is so
    in neither: it is known at another time. A case indicator that matches its
    entry by a value that no row left has still makes a line, Amcache's entries
    among them: "not matched" would be said of a value that the host holds.
  - The run log accounts for every entry read, and one it cannot account for
    fails Processing.
- **A record that shows several actions** gives one row for each, each
  row with its own time. Which of a record's times mark an action is
  the knowledge base's. Two kinds of action a record shows of one
  happening, neither the broader (a logon over the network; a logon
  from another host), are one action and one row, named by the more
  telling kind, for a logon its logon type; the row keeps both kinds,
  so an indicator of either applies to it (added 2026-12-21). The
  record is still counted once in the run's reconciliation (ADR 0003):
  in a kept row where any of its rows is kept. An action makes no
  row of its own where each of its records only adds to another action
  of the run, tied by an identifier known to be unique to a record that
  shows that action: the special privileges assigned to a logon of
  SYSTEM are part of that logon's row. Two actions joined by time or by
  shared values alone keep a row each, such as the Event Log service's
  start beside the operating system's (added 2026-12-22), bar a record
  taken in, below (amended 2026-12-27).
- **A record taken in** (added 2026-12-27). Windows writes some records
  as part of another act: the network logon and the credential check
  before a Remote Desktop logon, the logoff of a network logon, the
  logoff of an interactive, unlock, Remote Desktop or cached interactive
  logon (added 2026-12-28), the explicit credentials that SYSTEM gives for one
  of these, or for a batch or service logon (amended 2026-12-31: it was for a
  Remote Desktop logon alone), what lsass.exe writes beside an unlock or a
  cached interactive logon, a write to a Microsoft account beside its cached
  interactive logon (both added 2026-12-31, below), the tickets a domain
  controller asks of itself for one, the credentials check before a
  logon or a refused one, the explicit credentials behind a logon of the
  window manager or the font driver host, an installer's closing record,
  a new or deleted account's place in the group None, what stands beside
  a new account (that it was enabled, its password set, its changes, its
  place in the group Users given or taken away) and the change beside a
  new password (both added 2027-01-02, below), the lookups of a
  group's members by the process that asks for a restore point (added
  2026-12-31), the providers,
  console and listener of a PowerShell engine as it starts, the client's error
  of WinRM's failed request for its own listeners (added 2026-12-31). The
  knowledge base ties each to its act, but for the logoff of a logon of
  type 2, 7, 10 or 11, or of a network logon that opens no Remote Desktop
  connection, whose tie to its logon is noctuary's own choice, by
  the account, address or identifier they share, and within some seconds, or 2 minutes for a
  network logon, unless the identifier is that act's alone, as a
  PowerShell engine's is, or a logon ID's within one boot. A row whose
  every record that shows its action is such a part of one other row's
  act has no row of its own: its records stand on that row, all of them,
  marked as taken in. It goes to the nearest such row, and on to that
  one's where it goes in turn. The logoff of a network logon goes where
  that logon does: into the Remote Desktop logon's or reconnect's row, or,
  where the logon keeps its row, into that one (amended 2026-12-30: there it
  kept a row of its own, so that one act had two).
  Where the order or the nearest cannot be told, or a record belongs to
  another act or to none, the row stays whole. So do a logoff, a network
  logon and a PowerShell console or listener where the host's boot is not known,
  since the knowledge base ties them to their act within one boot alone:
  where the input does not show it (amended 2026-12-30: below `Windows.old`
  too, whose boots were not read).
  One such rule is no tie of the knowledge base's. A console and a
  listener are tied to their engine by process ID, which of the releases
  read only those of Windows 11 write into the engine's record. For the
  others the knowledge base says in words what is most likely: the one
  engine of a console host that started between the two records of one
  console is that console's, and a listener's record of the same process
  between them is too. noctuary ties them so, within one boot, and ties
  nothing where there are two such engines or none, or where one lies
  between the records of two consoles. The alternatives were to leave
  those rows apart, the engine's `not determined` beside the console's
  account, or to put a caveat on each such row; the overview says once
  that these are tied by their times alone.
  At an unlock and a cached interactive logon lsass.exe writes a logon of
  type 7 of its own, with its own explicit credentials and its own logoff
  (added 2026-12-31). It is no unlock: it goes into the logon beside it, and
  its credentials with it. Its logoff ends a session that is over in
  milliseconds, so it gives that row no `Logon session ended`. The unlock
  itself is the type 7 that names `User32`, a kind of action of its own, since
  a logon at the console and one that returns to a session are not one act.
  The knowledge base has it on the examined host alone. noctuary goes by the
  address in the record, as for any logon: another host's there says that the
  session was in use over Remote Desktop, and a row without that host and its
  technique would hide it. Explicit credentials that consent.exe asked for are
  an elevation, and those of an account other than SYSTEM an act of whoever
  gave them, such as a `runas`: both keep their row, beside a logon too.
  A sign-in with a Microsoft account's cached credentials writes the account
  with nothing shown as changed (4738); it goes into that logon only where the
  host is known to be no domain controller.
  A new account's records go into its creation where they name it, were
  written by the same account and stand at most 1 s after the 4720 (added
  2027-01-02). A new password that somebody sets within that second is then
  no row: the records do not tell it from the creation's own, of which Windows
  often writes two within 0.1 s. Details give the time of the last one; JSON
  Lines lists each record. Kept as rows
  are a place in any other group, which gives the account its rights; a
  change that shows a delegation, a SID history or a flag other than an
  ordinary new account's; and what stands beside an account that Windows'
  setup creates, for which the knowledge base holds no such tie: a noise rule
  takes that creation, and would take them with it. The knowledge base
  counts a 4738 by ANONYMOUS LOGON, which a domain controller can write
  beside a creation or a new password, as part of the act too; it names
  another account than the act's, so it keeps its row.
  The row that takes them in keeps its own time, techniques and phrase,
  and the account its own records name. Where they name none, and the
  record taken in names who acted, the row is put down to that account:
  the start of a PowerShell engine holds none, and its console's and its
  listener's records do. The alternative was to leave such a row `not
  determined`, with the account in its Details. It gains what the ties
  bring, marked as through them (the client's name and the network
  logon's ID and authentication package; a product's version, language
  and manufacturer; the SID in a PowerShell record's header, and the
  process ID where the engine's own record holds none; the groups looked
  up, added 2026-12-31; when a new account was enabled and its password set,
  its group, and its flags that changed, added 2027-01-02), a Source
  reference for each kind of record, and those indicators that are a
  sign of a record (ADR 0008). A noise rule reads its own records alone,
  and what it took in is dropped or kept with it.
  A timer's wake after which the host goes into hibernation within 10 s
  stands on the row of that entry (added 2026-12-31): the host passes from sleep
  into hibernation, one act. The tie is noctuary's own, by time within
  one boot: the knowledge base holds no action for the two together. No
  sleep time is brought where the wake's record gives its own time as the
  sleep's (ADR 0011).
  Rows are folded once they are made. Joining these records as the act's
  own was the alternative: every step that reads a row's records would
  have had to tell them apart, and one that did not would have moved the
  row's time or account without a word.
  That such a record belongs to the act is inferred: another act alike in
  the values that tie them, such as one by the same account from the same
  address, in that time can be among them, which the overview says
  once. Where a network logon from a public address keeps its row, the
  overview says to look for the Remote Desktop logon after it.
  The logoff of a network logon taken in says by when the connection had
  ended, and Details give the latest such time after the row's own as
  `Connection ended by` (amended 2026-12-30: it was `Connection ended`,
  but Windows can write the logoff minutes after the end). After is told
  with the changes to the host's clock taken out ("Order and distance",
  above), and both times stand as they were written: where the clock was
  set back between the two, the end can read earlier than the row. The
  session can go on without its connection and be reconnected, so this is
  not the session's end, which the overview says once. The logoff that is
  among a reconnect's own records is not that end.
  On the row of a network logon itself the same record is no connection's
  end. Windows can write it minutes after the session is over, so it says
  that the logon had ended by its time and how long it can have lasted at
  most: Details give `Logon session ended by`, the time and that length in
  whole seconds, rounded up (added 2026-12-30). The length is the time that
  passed, as for an action with two rows (below), and is left out
  where the clock was set back over either time so that its place cannot
  be told. A network logon whose row has no such line has no end recorded;
  that is never said to be a session still open. Its period, for the date
  window, goes to that time (ADR 0004). The alternative was a pair of
  rows, one for each end: a network logon is one act, mostly over within
  seconds, and a second row for each told nothing the first does not.
  The logoff of a logon of type 2, 7, 10 or 11 with no 4647 goes into the
  row of the logon with its logon ID (added 2026-12-28). Details give the
  latest such time as `Logon session ended`, beside `Connection ended by`
  where the row has both. It is the end of that logon session, often
  seconds after the logon, and is not shown to be the user's sign-out:
  what it ends is not settled, which the overview says once. A row of its
  own read as if the user had signed out. So it gives the row no period,
  and a date window treats the row by its own time. A logoff that a 4647
  shows too keeps its row, `Account X logged off`. So does one after a
  fast startup, since a logon ID is not tied across one.
  A process's exit goes into the row of its start (added 2026-12-30; it
  was a row of its own, each of the two naming the other's time). The
  records of it are a 4689, tied to its 4688 by process ID in one boot, and
  a Sysmon 5, tied to its Sysmon 1 by ProcessGuid, in one log file each and
  by the order of their record numbers. Where a row of an exit holds both,
  one of them tied is enough, since the two are one exit; where they name
  two starts, the row stays. What else the row held, such as a value of
  BAM's, goes along. Details give the time of the exit as `Exited`, the
  4689's before the Sysmon 5's, and the exit code. The account of the exit
  is the one the start names, at times by its name alone, and is not given
  again. Who acted, the criticality and the techniques are the start's. Its
  period, for the date window, goes to that exit (ADR 0004). An exit whose
  start is not in the input, or is tied to none, keeps its row, and nothing
  on it says that its start was not recorded.
  A task's update written with its creation goes into the row of the creation
  (added 2026-12-31; it was a row of its own, reading `not determined` beside
  a creation that names an account). Windows can write a TaskScheduler 106
  and a 140 for one registration, and one registration is one act. The tie is
  noctuary's own: the same TaskName as written, both records from below
  `Windows.old` or neither, the 140 at or after the creation and no further
  from it than the creation's own records are tied, with no deletion of the
  task between, and none for a task one of whose creations, updates or
  deletions has no time that can be read. It is the test by which a task's
  run is put down (ADR 0011). Where the clock was set back over the update,
  or over a creation or deletion of the task, how far apart they are or
  their order is open, and the update keeps its row. The 140 gives the row
  no time, and puts it down to nobody: the account it names is not
  shown to be who updated the task, and Details give it as `User given (via
  task update)`. An update further off or after a deletion keeps its row, and
  so does one whose row holds a 4702, which names who updated.
  The errors that PowerShell logged in an engine (PowerShell 4100) go into the
  row of the engine's start, a Windows PowerShell 400 (added 2026-12-31; the
  record was not read). The tie is the knowledge base's: the same runspace ID,
  the 400 the nearest before the error. An engine can log thousands, so Details
  give their number, the times of the first and the last, and the first one's
  text and command; each record is in `Records`. The row stays the engine's:
  its account, its level and its techniques are not the errors'. An error whose
  engine's start is not in the input is a row of its own, `PowerShell logged an
  error`, and the first of a runspace takes the others in the same way. A script
  that an antivirus blocked, by the error ID the record names and not by its
  message, keeps its row, since that is an act to be read by itself; the
  engine's row counts it too and cites it. Nothing says of an engine without
  such a record that it ran without error: PowerShell does not log every one.
  The row does not show when any other record it took in was written. For
  a provider that a PowerShell engine loaded long after its start, tied by
  the engine's ID with no bound of time, that can be hours, which the
  overview says too.
- **An action that several records show together** (added 2026-12-31). Where
  no one record shows a narrower kind of action, but some of the row's records
  do together, those taken in among them, the row is of that kind once every
  record is on it. With one of them missing it stays of the broader kind.
- **An action with two rows** (added 2027-01-01). An action that goes on over a
  time and whose end is recorded has a row at its start and one at its end, so
  that a reader who comes to the end on the timeline meets it there and need
  not know of a row hours or days above. Which kinds do is fixed by the kind
  and never by how long an action went on, so that a kind reads the same way
  throughout: a scheduled task's run, a Remote Desktop logon or reconnect,
  whose end is the time its connection had ended by, several refused logons
  told as one action (ADR 0011), several actions alike in everything but the time
  (ADR 0011; added 2027-01-02), and a use that SRUM recorded more than once,
  whose two rows stand at its first and its last record. A PowerShell script
  block's run, a single network logon and a process have one row: most are over within
  seconds, and a second row for each would tell little. A use that SRUM
  recorded once has one row too, and is not counted as without an end. It stays
  one action: both rows have its account, criticality, indicator matches, caveats, records and Details, the
  noise rules take or leave both, and every count takes it once. Only their
  times and Descriptors differ, and of a USB disk who it is put down to, since
  another person can take it out (added 2027-01-02): each Descriptor says which end the row stands
  at, gives the time of the other, and how long the action went on, left out
  where that cannot be told. It is the time that passed: the changes to the
  host's clock are taken out, all but one forward from the hardware clock, as at a
  return from sleep, which is time the host slept through. Of any other change
  forward by a minute or more the record does not tell whether the clock was slow
  or had stood still, as while a virtual machine is suspended, and over a stop of
  Windows at which the clock was changed the time is not known: with either in
  between, no length is given. Nor is one where an end has a time that the clock
  passed over at a return from sleep, as SRUM's whole minutes can have: it can lie
  before the sleep or after it.
  Where the last row's time is one by which the action had ended, the length is
  the longest it can have been, `at most 8 h 5 min`, rounded up; of a use it is
  the time between its first and its last record, `over 3 h`. Refused logons
  and actions alike give none: nothing went on between them.
  An action whose records show its end alone has one row, at that time, whose
  Descriptor says that the start is not recorded: a second row, and a length,
  would give it a start that nothing shows.
  Where the end is not recorded there is the first row alone; the overview
  counts these, and nothing says that the action is still going on. An end that
  reads earlier than the start, since the clock was set back in between, stands
  where its time puts it. The alternatives were the end in Details alone, as
  before, which shows nothing at the place where the action ended, and two rows
  that each stand for themselves, which would count, rate and match an action twice.
- **A service's stop shows when the service had started** (added 2027-01-01).
  Its start and its stop (System 7036) are two acts, often of two causes, and
  keep a row each. The stop's row has the time of the start it ended, `Started`
  in Details, and the start's record among its `Records`, as
  `cross-referenced`; no sign, account or host is taken from it. The two are
  tied within one log by the service's key name and the order of the record
  numbers: the service's record before the stop must be a start, and no start
  of Windows may lie between. Otherwise the row says nothing of a start.
- **Row values** are taken once from a row's records, each value kept
  by the field and kind of record it came from; nothing is chosen
  between records. Records that differ in what tells one action from
  another are different actions, in different rows.
- **An event written in parts** (added 2026-12-22). Where Windows
  writes one event as several records, each with a part of one text (a
  long PowerShell script block), the parts are put together in their
  order before anything reads them, as the knowledge base says they
  join, and make one row, dated by the first. Source and the JSON Lines
  form's `Records` name every part. Where the input does not hold each
  part once, a caveat says which are there.
- **The row time** of a joined row is the action's time from the field
  the knowledge base ranks highest for that kind of action, among those
  its records hold; every other time is in Details (ADR 0011 sets a
  one-record row's), bar when the further parts of an event written in parts
  were (amended 2026-12-22). Of two such times that are the same under one
  label, one known to be UTC and one not, the one known is given (added
  2026-12-28). An action recorded only at a later one, such as a crash at the
  next start, and holding no time of its own, has its record-written time with
  a caveat; among active windows it is placed just before the action it was
  recorded at (added 2026-12-21).
- **A cross-reference** brings values from a record of another action
  onto a row, each marked as coming through it ("via logon session")
  (amended 2026-12-16: "link", now the knowledge base's word
  cross-reference). They are tested against case indicators alone: the
  other indicators, the techniques' ties and the noise rules read the
  row values its own records gave, since the record a value comes from has its own
  row, and one logon would else mark every row that takes a value from
  it (amended 2026-12-22: indicators and noise rules tested them like
  any other row value). The cross-referenced artefact is named in Source
  after the row's own, and its
  record in the JSON Lines form's `Records`, marked as cross-referenced.
  That record keeps its own row; one taken in, above, has none. Which records are cross-referenced,
  and on what, is
  the knowledge base's.
  Where the knowledge base has a cross-reference bring the time its
  record was written, Details gives it under what that record is to the
  row: a Windows Error Reporting report's row gives the time of the
  crash (`Application error`) or the hang (`Application hang`) it is of
  (added 2026-12-24).
- **The date window** is taken exactly as given, and compared with the
  rows once they are made: a row that stays has all its records, those
  outside the date window among them (amended 2026-12-27, ADR 0004: a
  record outside it joined nothing). Records of other actions serve such
  a row too, as ADR 0004 says: those that open, close
  or split an active window, or give a row its account through a
  cross-reference, are used from outside the date window, the row
  saying so, and make no row there. So is a record that shows whether a
  field of a row's own record names the account that acted, such as a
  process start's creator's own start record, where the knowledge base
  gives that field's role only under a condition such a record tests
  (added 2026-12-21), and so are the records that show the clock being
  changed and the host starting and stopping, which give a row no
  value, so that the row says nothing of them (added 2026-12-21), and
  those that show whether a row is noise by its context (ADR 0005),
  which give a row no value either (added 2026-12-22), and the refused
  logons counted on the row of a logon that got in directly after them
  (ADR 0011), the row saying so (added 2026-12-22).
- **A condition over several actions** is tested after each row's own
  indicator test and before any noise rule. Every row of a group that
  meets it has an indicator match: its descriptor expanded, Indicator
  match naming the condition, its techniques and criticality from
  it. A row of several refused logons (ADR 0011) counts as each of its
  attempts, and is marked once (added 2026-12-22). The overview
  counts each group once. How such a condition is stated is the
  knowledge base's.
- **A row says nothing of records it lacks.** The overview and the
  list of what was found and not read say what the input held. Where
  the knowledge base states that an absence is itself a tell, it is
  tested as a condition over several records and marks the row.
- **A record read twice**, such as the two readings of a dirty hive, is
  one record before any join, wherever the two agree (ADR 0009). So is
  an event record that several files hold, such as a log and an older
  export of it, or a log and another log's file a copy was recovered
  from: records with the same computer, channel, EventRecordID and time
  are one where every other value of the event is the same too (the knowledge
  base, inferred from the copies and exports read; no source says it). It is
  counted once, and the row cites every place (ADR 0011). The number in the
  record's header is no part of it, since an export can count it anew. A live
  copy stays before a recovered one; of several, that of the loose file taken
  as the host's own System log (ADR 0002), else that of the log whose records
  reach the highest EventRecordID, then of the one with more records, then
  the first read. The host's clock is read from the System log by the
  same order. Where one value differs, both stay, and a row on each says
  in a caveat that it may repeat the other's record; so does one with no
  EventRecordID whose header number and time a record of another file
  has. An event's parts are put together across files
  that hold a record of its kind in common. Any other tie that needs its
  records in one file, such as a process's start with its exit, is not
  made where an older log alone holds the one and the other is kept from
  the log that reaches further: the exit then keeps a row, though the
  older log holds both. Not known: whether the four also tell a
  record in an export made with a query or by Event Viewer, in an export
  beside the live file of the same log, or in a log of forwarded events
  (amended 2026-12-26: both were kept, each row with a caveat, until the
  knowledge base said which fields make the two one record).
- **Prior art.** plaso writes one timeline entry for each time of a
  record and joins none; its separation of a record's values from its
  times is the same split as row values and row time. Sigma's correlation rules
  group records by shared fields within a time span; the analyser
  takes no rule format from them (ADR 0008), and a correlation's alert
  row, a pattern beside the rows it is made of, is not one action
  (amended 2026-12-22: "standing for many records", which a row of
  several refused logons does too).
- **Records of one act on a file or folder** (added 2026-12-31). The reader
  compares user, path and time, and gives the records of one act one value,
  by which the join rules tie them: a path has several forms and the bounds
  are below a second, where a join rule's window is in whole seconds. Never by
  the time alone.
  A record as near to two records of its act is in no doubt: both are in one row.
- **A file or folder opened** (added 2026-12-31). From the Recent shortcuts
  and the automatic Jump Lists. Neither tells an opening from a saving, a
  closing, a creation or a restoring (the knowledge base, inferred), so the
  row names them all, and never says "last opened".
  - A shortcut is written once for each name and again whenever an item of that
    name is noted, so its own two times, by the collector's record of its file,
    are two acts: a row at each where they are more than a second apart, both
    times on both. The first can have been another item of the name and says so.
    Where the item it names now was created over a second later, the first row has
    the name alone. Within that second it tells nothing: a program that saves a
    new file can have it noted before it makes it.
  - An entry has its last use in that list alone. Entries and shortcuts of one
    user and one path at most a second apart are one act; further apart each is
    a row, and nothing is said of the gap. How often is the highest count of the
    act's entries, as "at least", and is not given for a folder.
  - A folder's records at most a second from a file that lies directly in it go
    into the file's row: Windows notes both. Beside another file, or a file
    further down, the folder keeps its row.
  - A file whose record holds no time at which it was created was saved as a new
    one, most likely: a narrower action. An entry tells so only where it was used
    once at most and outside Windows Explorer's lists.
  - A path that was sent to the Recycle Bin earlier, by any user, puts a caveat
    on the row with that time: it can be of the restoring, or of another item.
  - It is put down to the user whose profile holds the record, or to nobody where
    the input does not show whose that is, never to the accounts active then.
  - An item whose record does not tell a file from a folder, as one inside a zip
    file, is a row of a file opened that says so in a caveat.
  - No row: an entry Windows makes in a new profile, a library or a place of the
    shell, and an entry with no time. A shortcut whose own times no collector
    recorded is a line of the files output: LECmd's times are those of the copy
    it read.
  - Which program's a Jump List is comes from the names in UserAssist and
    RecentApps that give the list's ID, else from the IDs the knowledge base
    holds, always as most likely; otherwise the ID stands, with JLECmd's name
    for it beside it.
  - A setting that keeps such records from being made is told in the Warnings, by
    user, only where its value is in the hive. Without one a missing record stays
    unexplained.
- **An address or a Control Panel item opened** (added 2026-12-31). From the
  same records, told by its form. A page of Settings, a web address and
  any other app's address are told by how the address begins, an item of the
  Control Panel by its place in Windows' shell, never by the file attributes.
  The shortcut and the list's entry of one user are one row where they name
  the same and lie at most 1 s apart. A shortcut made more than 1 s before it
  was last modified gives a row at each time. It goes by its name, so a caveat
  on the first says that this opening can have been of another item. The
  address by which Windows hands a snip back is part of the snip's row where
  it follows it by at most 15 s: it is the end of that act. The row says that
  Windows was asked to open the item, never that something was changed there,
  nor that a web page was reached. It is put down to the user whose profile
  holds the record. Two are `not determined`, since most likely nobody asked:
  Edge's first page in a new profile, and a snip handed back whose snip is not
  among the records. A category of the Control Panel makes no row: it comes
  with what was opened in it.
- **Folders browsed** (added 2026-12-31). From ShellBags: the acts of one
  user at one place, a drive, a host, a site, a device or another user's
  profile, with no pause over 5 minutes, are one row. The pause is the
  analyser's own choice.
  - An entry of `UsrClass.dat` gives the first opening of a place that lists
    no other, and, where it is the first of its list, when the place, one below
    it or the one it lies in was last opened or left (the knowledge base,
    inferred). The row says which, and never "last opened". One act writes a
    last time to every entry on the way to its place: of those at most 0.05 s
    apart the deepest is the place, and none is where a first opening is as
    near. The way is on that place's own drive, host or site or on the Windows
    volume; an entry anywhere else is an act of its own. The last write of an entry that lists others is no time of its place.
  - A place that `NTUSER.DAT` holds too is counted once, from `UsrClass.dat`.
    One that `NTUSER.DAT` alone holds was opened at or before its time, which
    the row says; where it lists others it has no time to give a row.
  - An entry that changed between the two readings of a hive gives an act for
    each time it had.
  - An upgrade of Windows writes times of its own. None from the last write of
    the newest key `Source OS` in SYSTEM to SOFTWARE's `InstallDate` is an act.
    Where the hives do not tell either, nothing is left out and the overview
    says so.
  - A drive's letter names no disk: it can be a stick or a share. The row says
    so, unless a shortcut or a Jump List's entry of the same user names the same
    folder, made at the same time by at most 2 s: then it gives that one's
    share, or volume. Such a record stays a row of its own. A folder's item with
    an MFT entry number and no sequence number is of a file system other than NTFS,
    which the row says (the knowledge base, inferred).
  - Each act keeps its time in the row's Details. The records of a browse have
    its start as their time, as those of a program's use do.
  - It is put down to the user whose profile holds the hive, or to nobody where
    the input does not show whose that is.
- **An item sent to the Recycle Bin** (added 2026-12-31). From its $I file;
  items sent in one go are one row. "Sent" and never "deleted": the record
  says neither that the item was destroyed nor that it is still there. One go
  is one user's items from one folder, each at most a second after the one
  before. That bound is our own: in one go, times at most 0.1 s apart were
  seen, and none between that and a second. The row stands at the first one's
  time, by which alone a date window takes it, and names the folder; Details
  give each item's original path, its size and its time where that is another.
  A folder sent is one record, which does not say that it is a folder, so its
  row reads as a file's. Its size is that of all files below it (the knowledge
  base, inferred).
  The row is put down to the account whose SID names the $I file's folder, or
  to nobody where the input does not show that folder, never to the accounts
  active then; such a file is put together with no other. A script run by the
  account leaves the same record, which the overview says once. No opening of
  the same path is joined to it: that is another act.
- **A shortcut created** (added 2026-12-31). From a shortcut outside the
  Recent folders. Each `.lnk` file is one row, when its own file was created
  there, and is joined to nothing. The row says what the shortcut would open,
  never that this was opened. It is `not determined` in a user's own profile
  too: neither the profile nor the file's owner tells who made it, and most
  come with a new profile or a program's installation (the knowledge base,
  inferred). One last modified more than a second before it was created is a
  copy, as one pinned to the taskbar can be: the time is the copying's, and
  Details say so. Its modified time makes no second row. One in a Startup
  folder says that it is opened at logon. One in the Default profile makes no
  row and is counted. Those that a new profile gets as copies have rows: the
  knowledge base leaves them out by when the profile's folder was created,
  which nothing noctuary reads gives. One whose created time is not known is a
  line of the files output.
- **A file chosen in a dialog, a path entered, a term searched for** (added
  2026-12-31). From the lists in the user's hive. A list is in the order of
  use, and its key's last write dates the first entry alone (the knowledge
  base, inferred). So each key gives one act at most, at that time.
  - A program's Open or Save dialog writes the file under every ending and
    under its own, at most 0.05 s apart: one choice. The program is the first of
    its own list, written at most 0.05 s away in the same hive. An ID that a
    program gave its dialog names no program.
  - A choice at most 1 s from a shortcut of the same path in the same profile is
    in the row of that file or folder, whose Details name the program. The row
    keeps its words, since a choice does not show that the file was then opened
    or saved. With no such shortcut the choice is a row of its own. The two
    whole paths are compared, never the times alone: a library's item by the
    path that the value also holds. A path through a known folder that the
    shell calls by a name of its own (`Personal`) ties to none, since no record
    read says which folder that is, and the choice is a row of its own.
  - A file that had no modified time and MFT entry 0 when it was chosen was named
    as a new one, most likely: a narrower action.
  - A row of a choice alone has the caveat of a file opened after one of its path
    was sent to the Recycle Bin.
  - The earlier choices have no time and are lines of the files output. A
    program in its list with no choice at its time gives no file, so no row.
  - A path entered in File Explorer's address bar and a term searched for there
    are each a row, with the older ones of the key in its Details: the files
    output is no place for a search, and the Run box's row does the same. On
    Windows 7 a term can have been typed in the Start menu, which the row
    says. They are joined to nothing, and a key with no entry gives no row.
  - A value of RecentDocs is no act of its own. It is in the row of the shortcut
    it names in the same profile, where the item's own name is that of the
    shortcut's item too: a shortcut goes by the name alone, and two values can
    name one. Any other value is a line of the files output, the first of its key
    with the key's last write as its latest time.
  - All are put down to the user whose profile holds the hive, or to nobody where
    the input does not show whose that is.
- **A document opened in Office** (added 2026-12-31). From what Office itself
  keeps in a user's profile. Three actions: opened or saved in an
  application, closed in Word, and editing or content enabled.
  - Each entry of an application's File MRU has a time of its own, so each is a
    row, and not the first of the list alone. It names the application. A
    shortcut in Office's own folder shows the same act without naming one.
    Neither says whether the document was opened or saved (the knowledge base,
    inferred), and nor does the row. Details say which was most likely, where a
    record of the act holds when the document was last modified: at most a second
    before it a saving, over a minute before it an opening. The minute is our
    own.
  - Records of one user and one path are one act: Windows' shortcut or Jump List
    entry at most 5 s from the entry of File MRU, Office's shortcut at most 1 s
    from it, and with no such entry Windows' records at most 1 s from Office's
    shortcut. Office writes its list later than Windows notes the file, hence the
    5 s. Further apart each is a row, and nothing is said of a second opening.
    What Windows noted as one act, its shortcut and its list entry at most 1 s
    apart, goes whole by the one of them that is near enough, here and at a
    closing: half of it would be a second row of the same act.
    Two applications are never one act. The row stands at the time of the entry,
    else of Office's shortcut; that of a new file stays one of a new file, at its
    own time, with the application.
  - A closing is the last write of the document's own key in Reading Locations.
    Word can write Windows' shortcut and list entries anew as it closes one, so
    those at most 2 s after it are on its row, unless they are of an entry of
    File MRU, of Office's shortcut or of a new file.
  - A value of TrustRecords says what was enabled, to the minute, and is tied to
    nothing. Its first time is when the file was created, and is never the row's.
    Where content was enabled, a caveat says that the time is only most likely
    that act's. No row says that a macro ran.
  - A folder in Place MRU and a folder's shortcut in Office's folder make no row.
  - On Windows Server the zone of the time in File MRU and TrustRecords is not
    known, and the row says so.
  - Each is put down to the user whose profile holds the record, or to nobody
    where the input does not show whose that is. The account Office was signed in
    to is in Details as the key's name, never as who did it.
- **An opening and the start of its program** (added 2026-12-31). One row
  only where the records tie them.
- **A USB disk connected and removed** (added 2027-01-02). One action, from the
  disk's coming to its going, with two rows. What ties its records is the disk's
  device and their order, which the analyser settles as it reads them.
  - The log says that a disk is there again whenever something of it changes. That is
    a new connection only after a removal, or after a start of Windows that the disk
    did not come with. What it says up to 30 s after a start is that the disk was in
    already. A disk first met so has an action of another kind, whose connection is
    not recorded; a start with a disk still in makes no row.
  - A removal is the record of the disk gone, or of its safe removal, after which the
    disk can stay in the port. A card taken out of its reader is none.
  - The registry's times join a record of the log where they lie as near to it as the
    knowledge base gives for each key. One with no such record is an action of its
    own, with a caveat that any between are not recorded: our own reading, which the
    knowledge base at this release's commit does not hold. Its later decision on
    such a time replaces it with the next commit taken.
  - `first time on record` stands only where a record of the first installation is on
    the first connection, and no installation before, in `Windows.old`, had the disk.
    Either will do: the registry's first installed time, or a driver record up to 60 s
    after the disk came. It is never said to be the first time ever. The driver
    records of that installation are on the row.
  - Windows names nothing of the USB device in the key of a disk on USB Attached
    SCSI. The disk's ID in a 1006 ties the two, else the container ID both have: our
    own finding, not reviewed by the knowledge base, which gives way to its decision.
  - A USB storage device for which Windows recorded no disk makes no row, and the
    overview names it with its times.
- **An autostart entry's start** (added 2027-01-02). One action of a 9707 and the next
  9708 of the same process, thread and command, at most 60 s later; for an app from a
  package a 62408 and a 62409. What Windows means by them is the knowledge base's,
  inferred.
  - The 9708 alone has the process ID. The start with that ID, the last before the 9708
    in the same boot and not before the 9707, is the one the entry caused, and the
    entry's records go into its row. With the process ID 0 the program did not run: a
    kind of action of its own, tied to no start.
  - With no such record, the one run of the program in Prefetch between the two records
    is most likely this start, and takes them in. A run of a program that is known to
    lie elsewhere than the entry's, in another folder or on another drive, is none of
    them; one whose path its file does not prove, or whose drive nothing tells, can be.
    Where no run left is known to be the entry's program, those known to lie elsewhere
    count too, since the entry can have changed since the start. Several runs, or one
    that two starts can be, leave the entry's start a row of its own, which names their
    times. Nothing is tied by time alone over a wider span.
  - No record names the entry. Its key is that of the 9705 before and the 9706 after, of
    the same process and thread; with neither, and the log whole from a minute before the
    starts in a row with it or to a minute after them, no key was read, and the start is
    most likely of Active Setup. Whether a record is missing between two is told by the
    log's record numbers, and only where the number in each event is that of its record.
    In a log exported from another the two differ, so there the key is at most most
    likely, and Active Setup is not told.
  - Within that key, or in every place the log covers where the key is not known, the
    entry is the one with the logged command, character by character: the whole of it on
    Windows Server 2012 R2, else what follows its last backslash. A user's entry is told
    by the SID, whichever installation the log and the hive are of; one of the machine is
    of the log's own installation. It is always called the
    most likely one. Two with that command are both named, unless the order of the
    readings tells the machine's key from the user's.

### Consequences

- A release joins only the actions whose relations the knowledge base
  states; records of other actions make a row only where they are on
  their own a complete foundational set, the rest are counted as not
  in a row, with the reason (ADR 0003), and the release names what it
  lacks (amended 2026-12-12: it read "records of other actions stay in
  rows of their own").
- A wrong join could put another action's values on a row; the
  knowledge base's research, with scenarios run where data is needed,
  is what stands against it, and the JSON Lines form lists every
  record a row joins.
- A record with several times can give several rows that cite the same
  record.
- An action that is a moment, with records on both sides of a date
  window bound, has a row only where its own time is in the date window.
  Where it does not, the run log counts a record of it inside, on no
  other row, as of an action outside the date window (amended
  2026-12-27: the action appeared without the records outside it, so that
  a host's resume could stand days early, at a record with the clock from
  before the sleep).
