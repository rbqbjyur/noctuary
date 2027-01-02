---
status: accepted
date: 2026-12-07
---

# Finding the tools and trusting their output

## Context and Problem Statement

This decision is for noctuary, the analyser, in its 2.x releases. Each
release brings a part of the design: the README says what the current
one reads and writes.

The analyser runs the Eric Zimmerman command-line tools that are
installed on the analysis machine, and reads what they write. It is
used in the first hour of a live incident, to get an examiner to the
key artefacts quickly; it is triage, not a forensic examination for
court, which can take weeks. So it records what is quick to record and
needed to cite and repeat its analysis, and spends no run time on
provenance alone.

An examiner will ask:

- where the analyser found each tool, and which build it ran;
- what happens when a tool the input needs is not there;
- how the analyser knows a tool's output is in the form it reads, after
  the tool is updated;
- how it knows a tool read every file it was given, when a tool's exit
  code does not say;
- what it does with a registry hive whose transaction logs hold changes
  not yet written into it;
- whether a tool can change the evidence, read the live machine, or
  send anything over the network;
- what is hashed, and why not more.

## Considered Options

Finding a tool:

- The tools folder given for the run; otherwise PATH; otherwise, in a
  prompted run, a question for a folder.
- The record an installer keeps of what it installed first, then PATH.

A tool the input needs and that is not found:

- Stop the run before analysis.
- Go on, its files not read, as a processing failure.
- Stop, and let the analyst go on knowingly: at a prompt, or by naming
  each tool to go without.

What gates a tool's output:

- The tool's version against the version tested.
- The output's form (a CSV's header, a JSON record's keys) against the
  form tested.

How processing is judged:

- From each tool's exit code.
- From each tool's console: its counts against the files it was given,
  and its lines marking a file read in part or not read.
- From each tool's console, and the records each file holds reconciled
  against the records the tool wrote out (added 2026-12-16).

What gives the number of records an event log file holds (added
2026-12-20):

- The file's own header.
- The tool's console.
- The file's chunks, read by the analyser.

What shows a hive whose transaction logs hold changes not yet written
into it (added 2026-12-16):

- The analyser's own reading of the hive's header.
- The lines of the tool that replays the logs.

A hive whose transaction logs are present:

- Read it once, with its logs applied.
- Read it twice, with and without its logs, and keep where each value
  came from.

What is hashed:

- The input once, against the collector's record, and every output.
- The input once, against the collector's record; outputs not hashed.
- The input once, and each staged input again after each tool's run.

Recording each tool:

- Its path, version, SHA-256 and code signature.
- Those, and the version it prints set against its file's version.
- Those, and each file checked against an installer's record.

## Decision Outcome

Chosen options: the tools folder, then PATH, then a prompted run's
question; stop for a missing tool, with a knowing way on; gate on the
output's form; judge processing from the console and from each
file's records reconciled against what its tool wrote out; read a
dirty hive with its logs both ways, the tool's lines showing which
hives are dirty; hash the input once, never the outputs;
record each tool's path, version, SHA-256 and signature. Because an
analyst may have installed the tools any way at all, and an
installer's record is one installer's, not the analyser's to rely on;
because a timeline without a tool's artefacts should not look
complete, while an experienced analyst who knows a tool is not needed
must not be held up; because a newer tool is presumed to work as the
tested one until its output shows otherwise, and its output's form is
what the analyser actually depends on; because the tools have exited 0
over damaged files and 1 with some outputs written, so an exit code
alone cannot show a whole read; because a tool has dropped the records
of a damaged event log with no line, no error counted and exit 0, and
the records of a damaged hive with only warning lines, so its console
alone cannot show a whole read either (added 2026-12-16); because
neither reading of a hive
whose logs hold pending changes was shown to hold everything the other
does; and because everything after intake derives from the input as
intake checked it, once, so hashing it again spends the incident's
time on provenance alone.

- **Finding a tool.** A tools folder given for the run is used alone.
  Otherwise each tool is looked up on PATH; a prompted run then asks
  for a folder for any tool still missing, naming them. No installer's
  record is read. The newest .NET build found is used; an older build
  only where it is the only one found, under the same gate on its
  output's form. The run log records each tool's path.
- **A missing tool.** Once the input is listed, and before intake's
  hash, the run works out which tools that input needs and finds them
  all: an input with only event logs never needs the tool for the file
  system's records. A missing tool stops the run there, naming each one
  and where the run looked. A prompted run then offers three
  choices: give a folder, stop (exit 3), or go on without it. An
  unprompted run stops (exit 3) unless the analyst names every missing
  tool to go without on the command line; a missing tool not named still
  stops it, so the option cannot be given by accident or hide another
  missing tool, and a named tool that is found runs as usual, with a
  line saying so. Going on without a tool, either way, makes processing
  WARN (exit 1): the Warnings section, on the console too, names the
  tool, says "its files are not read, at the analyst's request", and
  gives their count and the first one's path; `not-read.csv` lists them
  all (amended 2026-12-23: it said that the Warnings section and the
  console name every file). An input that holds no file the release
  reads stops there too. 2.0.0 did both only after the intake check
  (amended 2026-12-24).
- **The output's form.** Each tool output's form is checked against the
  form tested: a CSV's header exactly, a JSON record's keys each one of
  those tested (some tools leave out an empty key). JSON is judged line
  by line: a line of another form is not read and fails processing, the
  run log naming the output; the output's other lines are still read,
  and the output is kept (amended 2026-12-23: it said that an output of
  another form is not read at all). The version is not a gate, and a
  version other than the one tested is not shown: keeping the tools and
  the analyser current, or reporting a changed form, is the analyst's.
- **Each tool recorded.** The run log records each tool's path, the
  version from its file, the SHA-256 of the program files the run
  starts, those of the plugin libraries RECmd loads included (amended
  2026-12-16), and its Authenticode state and signer; a signature that is
  invalid, or not the tool's vendor's, is a line in the Warnings
  section and stops nothing. Where a tool reads map files, a digest over
  the map files read is recorded, so the output can be reproduced. The
  version a tool prints is not compared with its file's.
- **Processing judged per input file.** Each tool's console is taken as
  the tool runs and judged once it has ended (amended 2026-12-28), by rules in the script alone (no judgement outside
  them), and the records each file holds are reconciled against the
  records the tool wrote out for it (added 2026-12-16). An event log's
  are reconciled on totals, since EvtxECmd is given the event IDs the
  analyser reads (ADR 0004) and writes out no other record (amended
  2026-12-24: each record was looked for among those written out). The
  records the analyser counts in the log must be as many as EvtxECmd
  says it read, bar those it warns of as hidden and the one the file is
  cut in; those it read and those it recovered must be as many as it
  says it wrote out and dropped; it must have written out as many as it
  says; and each written out, bar those recovered or hidden, must be one
  the log's chunks show, once. That its counts take in the records it
  drops, recovered ones too, is its code (the knowledge base), and was
  so in each of 146 logs read with the filter and without. Which record
  is missing is no longer known, only how many; that a record counted as
  dropped was of an event not read rests on EvtxECmd's word. In a log
  cut inside a record, where no line of that record is written out, one
  whole record too few read could not be told from the cut one not read;
  EvtxECmd reports a record it cannot read as an error (its code), and
  such a log is a WARN in any case. A file fails,
  named in the run's records: where the tool wrote out fewer of its
  records than it holds, whatever the reason, damage included, since
  the run cannot tell records lost to damage from records the tool
  dropped; where a line at error level names it; and where it was not
  read, with no reason the tool gives (amended 2026-12-16: a file the
  tool reported damaged, and read in part or not at all, was WARN, as
  the evidence's state). A run that went wrong fails too: a count of
  the tool's that does not reconcile with the files it was given (for
  RECmd, the hives it found: amended 2026-12-16), and any line at error
  level the analyser has no reading for. The analyser itself counts the
  records an event log file holds, from the file's chunks: the records
  each chunk's header numbers, and a walk of them. It never takes the
  number from the file's header, whose chunk count can be out of date in
  a log not closed cleanly, nor from the tool's console, whose count is of the
  records the tool itself found, and is what this number is set against (the
  knowledge base, research and inferred). A chunk header gives its first and
  last record twice, as record numbers and as identifiers, which can differ
  in a log not closed cleanly (the knowledge base, research): a chunk whose two
  give a different number of records, or whose walk finds another number, fails
  the file, bar what a cut leaves in the last block of a file taken as cut
  (below; amended 2026-12-23: it said that every such chunk does). The chunks
  are taken in order of identifier, not of their place in the file: a log that
  wraps steps back once in file order, and a log's identifiers can begin past
  1, and neither is a gap in them (the knowledge base, inferred). A block that
  is not empty and has no chunk signature may hold records, and a gap in the
  identifiers shows records that no signed chunk holds: either fails the file,
  since the count cannot account for them. The exceptions are for a file taken
  as cut alone. One is what a cut leaves in the last block that is not empty:
  too few bytes for a chunk signature, a chunk cut inside its header, or a
  chunk cut inside a record, where its header's two give the same number of
  records. The other is a gap between the last chunk in the file that
  holds records and the chunk in its first block, which is what a cut of
  a wrapped log leaves: that file is read as ADR 0002 says (the
  knowledge base, inferred; amended 2026-12-20: what shows the records was
  still to be asked of the knowledge base; amended 2026-12-21: the order the
  chunks are taken in, the two header numbers and a cut's gap were not stated;
  amended 2026-12-23: it gave the gap as the one exception). What shows the
  records a hive holds is the knowledge base's to state. A hive's records are
  not counted, so a hive that passes is one RECmd reported no damage in, and no
  more: nothing in a hive file checks the part that holds its keys and values
  (the knowledge base, research), so records lost there with no
  line from RECmd are not seen (added 2026-12-22). A RecentFileCache file holds
  no number of its entries, but a checksum of every other byte of it (the
  knowledge base, inferred), so it passes only where RecentFileCacheParser
  wrote one record for it, found the checksum right and reported no entry it
  could not read; the tool's exit code 0 shows none of that (added 2026-12-24).
  A SRUM database's rows are not counted either: the knowledge base holds no
  number in it to check against. For one that passes, SrumECmd reported no row
  lost of what the analyser reads, and no more is known. The analyser reads the
  application timeline, application resource use and network use (amended
  2026-12-26, ADR 0012: until then the first alone), so what SrumECmd says it
  lost of another table is in the run log and grades nothing. A row lost of
  those three, or of the table that gives every row its account and program
  (`SruDbIdMapTable`), fails the file, and so does a console line on a loss
  that names no table known, a read that did not finish, a missing CSV, or a
  CSV whose rows are not as many as SrumECmd counts. Its exit code is no sign:
  it is 0 also for a database read in part or not opened (the knowledge base,
  inferred; added 2026-12-24). JLECmd and RBCmd pass some damaged files with
  no word of it (the knowledge base, run over copies damaged on purpose; no
  collection has shown one), so what the run already has is set against each
  other. An automatic Jump List fails where its size is no multiple of 512
  bytes, where its file has not as many numbered streams as JLECmd wrote out
  entries, or where an entry has no path or one with zeros in it (the zeros: the
  project's own runs over damaged copies). A Recycle Bin `$I` file fails where
  RBCmd gives no path, or where its size is neither that which its path makes in
  the form of Windows 10 and later, nor the 544 bytes of the form before it. Each
  held for every such file read from the collections (the knowledge base,
  inferred). A file that fails so is said not to be shown read whole, never to
  be damaged: it can be of a form not met. Data after a shortcut's end fails a
  custom Jump List and no automatic one, where whole shortcuts have it too, one
  of them zeros alone. Some damage is still not seen: the README names it
  (added 2026-12-31). Outputs a tool wrote are read even where it
  exits 1, the failure put to its file, or, where one process read several
  event logs, to the run, naming the output (amended 2026-12-23:
  it said to its file in every case). The outcome for each file goes into the
  analyser's records and is summed up in the overview. The console itself is
  not kept, and a tool's own console-log file is turned off where the tool
  has an option for it, otherwise left as the tool wrote it.
- **The registry host facts.** The registry values the host facts need
  are read by the analyser's own batch file for RECmd, which ships with the
  script and is copied into the run folder (amended 2026-12-30: it was
  defined in the script): one process for each hive,
  every entry for them with RECmd's plugins disabled, so that each value comes
  out as itself rather than as a plugin's summary of its key (the
  project's tests showed a plugin's rows in place of the values), and
  binary values included as their bytes. The SECURITY hive is read too,
  for the domain the host belongs to, and the host facts also take the
  addresses the registry last recorded for the host, each set by hand,
  leased or assigned by the host itself (added 2026-12-20). An address
  among them is one the host held at some time, never shown as current
  when the collection was made. A host with no Active Directory domain
  is never read as joined to nothing: an Entra ID join is shown as far
  as the knowledge base can state it, else "not determined" (added
  2026-12-20). What these values show is mostly inferred, from few
  hosts: the addresses' from one Windows 11 25H2 host, an Entra ID
  join's from one Windows 10 1803 host (the knowledge base). Three more are
  read (added 2026-12-27). The MAC addresses are those each adapter's driver
  gave: none is shown to be the maker's own, or of an adapter still in the host
  (the knowledge base, inferred). An enrolment in device management is stated
  with the user it was enrolled for, never as who enrolled it or who uses the
  host, and none found is stated as that, never as "not enrolled" (the
  knowledge base, inferred, from no host that had one). Three entries that
  Windows 11 25H2 has of its own there, with a name where a service's stands,
  are not taken for one, and the overview names them (added 2026-12-28; the
  project's own finding, from one clean install). An Entra ID join has
  its tenant and, as whom the host was joined for, its user; on a host in an
  Active Directory domain too, whom that names is not known, and the overview
  says so.
- **What a user opened, chose, typed or searched for.** The same batch
  file asks for RecentDocs, TypedPaths, WordWheelQuery, Office's lists of
  files and places, Word's Reading Locations, Office's TrustRecords, Paint's
  recent files, and the two keys of the dialogs to open and to save.
  All but the last two are read with plugins disabled, as the host facts'
  values are: a plugin of RECmd's dates some of their rows by another key, gives
  others twice, fails on the key, or, of TrustRecords, leaves out when editing
  or content was enabled (the knowledge base, inferred). The setting for
  recent items and the policies on them are read too: they can tell why an
  opening left no record. The
  dialogs' two keys are read by RECmd's plugins, which read the shell items
  in them, and from the plugin's own file (ADR 0010). Those entries stand
  last in the batch file, since an exception in a plugin ends the hive's
  reading. A plugin's error line is a part read of the hive, processing WARN:
  the plugin could not read something in it, which can be a deleted value that
  RECmd adds by default, and its other rows and the hive's other values stand
  (the knowledge base, inferred). The
  values are read and kept; no row is made from the policies or from Paint's
  list, and the overview counts them as `not made into rows by this build`
  (added 2026-12-31).
- **USB storage and autostart entries.** The same batch file asks for the keys
  of USB devices and disks, of the disks Windows takes for SCSI ones, of
  volumes and their drive letters, and for those that start a program at a
  logon or a start of Windows: the Run keys and their like, the switches of
  Task Manager, Winlogon, Active Setup, a user's Load and Run, logon scripts
  and Group Policy's scripts. Every one is read with plugins disabled. RECmd's
  plugins for USB, USBSTOR and SCSI give a device's four times but not its
  capabilities or container ID, and the one for MountedDevices gives text in
  place of the bytes. The four times are values of eight bytes, which RECmd is
  told to write as times; in the project's test on the SYSTEM hives of ten
  collections each time its plugins gave was the same there, to the last
  decimal (ADR 0010). Only the four properties whose meaning the knowledge
  base holds are asked for, and that is of Windows 10 and 11: Windows 7 keeps
  them in another form, which is not read. What the keys hold is inferred, in
  the main (the knowledge base). Of a key of MountPoints2 the last write is
  what dates it, so both readings of a dirty hive are kept where it alone
  differs. In a Startup folder a shortcut is read by LECmd, as anywhere else;
  of any other file there the name, the place and the times are taken from the
  collection, and no tool is given it. What is about USB disks makes rows (ADR 0012),
  and the values and files of autostart entries have an output of their own (ADR
  0011; both added 2027-01-02).
- **Hives and their transaction logs.** Each hive is read with its
  logs applied where they are in the input. RECmd's own lines show
  which hives it found holding changes not yet written into them and
  replayed: they show that a replay happened, not that the logs were
  the hive's own or that every entry was applied, and nothing more is
  claimed from them (amended 2026-12-16: the analyser read each hive's
  header first, to find such hives). Any other hive is read once. Such
  a hive whose logs are present is read a second time, as the hive file
  alone (staged without its logs), the second readings in parallel, no
  more RECmd processes at once than the machine has logical processors
  (added 2026-12-24).
  Each value keeps where it came from, as far as the two readings show
  it: the hive file (the same in both readings), the transaction logs
  (only with the logs applied, or changed there), or the hive as it was
  before its logs were applied (only in the hive file alone). A value of
  a database beside `Amcache.hve` is named as the database's (added
  2026-12-24). Such a
  hive whose logs are not in the input is read as it is (RECmd given
  `--nl true`, without which it refuses the hive and exits 1: the knowledge
  base, run), with the caveat "read from a hive RECmd found no transaction logs
  for" on what rests on it (amended 2026-12-21: it said the logs were not in
  the input, which RECmd's line does not show, since it passes over a log of 0
  bytes too), and processing WARN. The same applies to each tool that reads
  hives. AppCompatCacheParser and AmcacheParser replay no log given `--nl
  true`, so they are given it from the start only for a hive of which no log
  that holds anything was staged. That is told from the input, since what
  they print of such a hive without it differs between an elevated run
  and one that is not; the part read is then "read from a dirty hive with
  no transaction log to apply" (added 2026-12-24).
- **SRUM databases and their transaction logs.** SrumECmd works on a
  copy of the database and replays the logs beside it into the copy.
  Where it says that they could not be replayed, or that it repaired the
  copy without them (`esentutl /p`), the database is a part read,
  processing WARN. It says nothing of a missing log where the database
  opens without one, and neither does the analyser. It is given no
  SOFTWARE hive, whose names no row needs (added 2026-12-24).
- **What a replay leaves out.** RECmd says that logs were applied also
  where one of the two is missing or gave no entry, and no line of its
  says that one is missing (the knowledge base, inferred). So for a dirty hive
  that program runs, what a user opened or chose, or autostart entries come from
  (SYSTEM and the users' hives, those of packaged programs too since 2026-12-31,
  and SOFTWARE since 2027-01-02, for its autostart entries; not SECURITY) the
  analyser looks at the logs itself, and each of these is a part
  read, processing WARN: a `.LOG1` or `.LOG2` that is not in the input or is
  empty; a log that gave no entry to apply; logs that hold an entry above the
  sequence number the replay ended at. One case is no part read (added
  2027-01-01): a log that Velociraptor lists with 0 bytes on the host, in the
  input or not, where the other log's first entry applied has the hive's own
  sequence number. The size shows that the log held no later change as it was
  read, the number that no earlier one is missing (the knowledge base,
  inferred). Neither alone is enough: a log the collector does not list, or
  lists with bytes, and an entry above the hive's number stay a part read. The
  listing is `All_Matches_Metadata.json` of the artifact's results; the
  listing and the copies are not of one instant, and a log written between the
  two would not show. latro's script and KAPE record no such size, so there
  the log stays a part read. In four dirty SYSTEM hives the logs held
  7 to 21 of 41 to 65 last program runs, and no host fact (the project's
  own measure). Logs with none of these signs are not shown whole, and
  the analyser does not say so (added 2026-12-24).
- **The ShimCache's entries.** AppCompatCacheParser does not say when it
  stops short in a cache, so its rows are held against the entries the
  analyser counts in the cache's own bytes, which RECmd gives, for each
  control set and each of a dirty hive's two readings, and against the
  tool's own counts; a difference fails the file. On Windows 8 and later
  the entries are walked; Windows 10 and 11 also give a number, which can
  be less than that of the entries, so it is not used. On Windows 7 the
  cache's own number is taken. A form the analyser cannot count, and
  bytes after the last entry that are neither zeros nor an entry, are a
  part read, processing WARN. A cache cut or zeroed at the end of an
  entry looks whole, and the PASS says so (the knowledge base, inferred; added
  2026-12-24).
- **Previous installations.** SYSTEM and SOFTWARE below `Windows.old`
  are read too, for the timeline; the host facts come from the current
  installation alone (added 2026-12-24). A SRUM database there is read
  too, by a process of its own (added 2026-12-24).
- **Users' hives.** `NTUSER.DAT` and `UsrClass.dat` of every folder of
  `Users`, below `Windows.old` too, are read for the timeline; a hive
  with none of the keys read is shown to have been read by its root
  key's row. The hives of Windows' own accounts (DEFAULT, the system
  profile's, LocalService's and NetworkService's) are not read: whether
  one can hold a program's launch is not known (added 2026-12-24).
  A packaged program has a hive of its own in the profile,
  `AppData\Local\Packages\<package>\SystemAppData\Helium\User.dat`, on
  Windows 10 21H2 and Windows 11; on Windows 10 1803 and 1809 it is in
  `ProgramData\Packages\<package>\<the user's SID>\SystemAppData\Helium`, and
  on the releases between it is not known which. Both are looked in. It
  is read by RECmd as the other two are, for the choices made in the program's
  dialogs, Paint's recent files and Office's lists of files and places. Of the
  30 such hives the knowledge base read, none held RecentDocs, TypedPaths,
  WordWheelQuery, UserAssist, RunMRU or ShellBags, which are not asked for; none
  was of an Office, whose lists are expected there. The ShellBags of the
  program's dialogs are in `UserClasses.dat` beside it, which is not read: SBECmd
  can leave out folders of one with no word of it (all the knowledge base,
  inferred). A `.LOG2` that is not in the input is no sign of a loss where such a
  hive is not dirty; of a dirty one it is a part read, as of any other, by the
  same exception (added 2026-12-31, changed 2027-01-01).
- **The evidence.** No input is hashed again after a tool's run. No
  output path the run gives a tool may name a staged input or lie in a
  folder that holds one. No tool is started without its input option,
  so none reads the live analysis machine instead, and the run log
  records each command line. A tool that takes a folder for its own
  temporary copies of the evidence (`--temp`) is given one under the
  run's working folder, removed with it: without it, several write
  such copies into their own install folder (AmcacheParser: the knowledge base;
  SQLECmd, SrumECmd, SumECmd and WxTCmd: the project's findings, not yet
  reviewed by the knowledge base; added 2026-12-12).
- **The network.** Each tool process is started with
  `Exceptionless__Enabled=false` in its own environment, never in the
  machine's, to turn off its error reporting, since an error report
  can carry evidence paths; the run log records it. No command-line
  option for it is known. That the setting stops the network attempts is
  inferred from the code of EvtxECmd and RECmd, and a run of EvtxECmd
  with it showed none, all at version 2026.11.0, EvtxECmd's extrapolated
  to 2026.12.0 (the knowledge base); it is not shown for their .NET Framework
  4.7.2 builds, and whether it changes a tool's outputs is an open question
  (amended 2026-12-23: it said that both are checked).
- **The culture.** Each tool process is also started with
  `DOTNET_SYSTEM_GLOBALIZATION_INVARIANT=1` in its own environment,
  .NET's invariant globalisation mode, so that what a tool writes does
  not depend on the analysis machine's culture: the analyst reads
  ISO 8601 times on a UTC timeline wherever the analysis is done (a
  tool that writes the analysis machine's local time, as SQLECmd's JSON
  over the Windows Timeline database does (the knowledge base, inferred), is
  not changed by it: ADR 0010; added 2026-12-12); the run log records it (added
  2026-12-12; the times read: ADR 0010). The tools still read artefacts written
  under any culture: what they parse is theirs.
- **Hashing.** The input is checked once, at intake (ADR 0002), unless
  the analyst skips that check (below). Nothing in an extracted
  collection is hashed (amended 2026-12-12: the files the run read were
  compared with their manifest rows as staged); the entries extracted
  from a zip with no reference hash are checked against their CRC-32
  as they are written (ADR 0002).
  The analyser's outputs are not hashed, and the run folder holds no
  list of hashes: the batch file and the case indicator copy are still
  written there, so a run can be repeated, and the script's own SHA-256
  and each tool's are recorded (amended 2026-12-23: it named filters
  beside the batch file, the only one written).
- **Skipping the intake check.** An analyst short of time, for
  containment, may skip the intake check with a parameter: the run then
  says "intake not checked, at the analyst's request: not verified" in
  its header, Warnings section, run log and overview, records the
  input's path, size and times, which help match a later check to it
  but do not show that its bytes are unchanged, and gives WARN (exit
  1). Giving the parameter is the
  confirmation; a prompted run always checks. The later check is a
  normal run of the same input; there is no mode that only verifies.

The two parameters this adds, for going on without a tool and for
skipping the intake check, join the command line of ADR 0003; their
names are settled with the help.

### Consequences

- A run on an analysis machine missing a tool its input needs never
  gives a timeline that looks complete without the analyst choosing it.
- After a tool update that changes an output's form, that output fails
  processing until the analyser is updated; the analyst sees which.
- A damaged file whose records the tool did not all write out fails
  processing, so a collection holding one gives Processing FAIL (added
  2026-12-16).
- A dirty hive with its logs costs two readings in place of one. If the hive file alone is shown never to add anything to
  the reading with logs applied, the second reading goes.
- What a tool's console prints for a partial or failed read, and its
  counts, and what shows the records each file holds, must be known for
  each tool and each kind of file before its outputs are judged by
  them; a line the analyser has no reading for fails processing until
  it does.
- A run folder can no longer be checked against hashes of its own:
  the outputs derive from the input as intake checked it, and an
  analyst who hands them on hashes them as any evidence they hand on.
