---
status: accepted
date: 2026-12-07
---

# Which tool output the analyser reads, and which it keeps

## Context and Problem Statement

This decision is for noctuary, the analyser, in its 2.x releases. Each
release brings a part of the design: the README says what the current
one reads and writes.

Most of the Eric Zimmerman command-line tools the analyser runs can
write CSV, JSON or both, and some write other forms as well. The
analyser reads one form from each tool and builds its own outputs from
it: the timeline, the accounts output and the overview, which are what
the analyst opens. A time it reads must be placed on a UTC timeline; a
value it reads must be the one the tool found; and each row must cite
the file and record it came from (amended 2026-12-07, ADR 0011: the
timeline names the artefact, and the JSON Lines form gives the record).

An examiner will ask:

- which output the analyser read from each tool, and why that one;
- how a time from a tool's output was taken as UTC;
- whether the analyst can open the tool's own output beside the
  timeline;
- whether records recovered from a cleared or damaged event log are
  read.

## Considered Options

Which form is read:

- CSV from every tool, the form most analysts open.
- JSON wherever the tool writes a JSON form that carries every value
  the analyser needs, names its input file and marks its times as UTC;
  CSV otherwise.

For the tools read as CSV, their times:

- Parse what the tool writes by default, in whatever form the
  analysis machine's culture gives it.
- Give the tool a time format whose separators are literal, and read
  only the form tested.
- As the one before, with each tool run in .NET's invariant
  globalisation mode, so that neither the analysis machine's culture
  nor its calendar reaches what the tool writes (added 2026-12-12).

Which tool output is kept:

- Only the form the analyser read.
- That form, and CSV written by the same tool process where the tool
  can write both.
- That form, and CSV from a second run of the tool where it cannot.

EvtxECmd's recovery of records from a log's cleared chunks and slack:

- Not run.
- Run, each recovered record marked as recovered on its row.

## Decision Outcome

Chosen options: JSON wherever it carries everything the analyser
needs, CSV otherwise; invariant mode and only the tested time form,
`yyyy-MM-ddTHH:mm:ss.fffffff`, for CSV (amended 2026-12-12: invariant
mode added, and the literal separators of the form first chosen
dropped);
keep only the form read; recover event log records. Because
the JSON forms write each record's own time with `Z` (EvtxECmd's
TimeCreated and RECmd's LastWriteTimestamp: the knowledge base, each with its
grade where the code relies on it; amended 2026-12-16: it read "write each time
with `Z`"), where the CSV forms of the same tools write the same instants with
no marker and in the analysis machine's culture; because, where the project's
tests compared the two forms, the JSON forms chosen carried the values the
analyser needs from their CSV forms; because the tools' outputs are working
files for the analyser's own outputs, which are what the analyst opens, so a
second form or a second run spends the incident's time on files no
one is expected to read; and because records still recoverable after
a log was cleared are among the first things a responder wants to
see.

- **JSON read.** EvtxECmd's plain JSON (not its full JSON form, which
  names no log and carries no recovered marker), RECmd's batch JSON,
  and the JSON of MFTECmd, PECmd, LECmd, JLECmd, SBECmd,
  RecentFileCacheParser and SQLECmd. JLECmd's inputs whose names
  repeat go to separate runs, each read where it is, so that no two
  give the same output name (amended 2026-12-12: it read "are staged
  so that no two give the same output name"): in the project's tests a
  second file of the same name was written over the first. The tests
  compared the two forms in part (some columns, or the first rows of
  a file); that each JSON form carries every value the analyser needs
  has not been shown in full. 2.0.0 relies on EvtxECmd's and RECmd's
  all the same, and a line of either with a key not tested, or without
  one that is always there, fails processing; for each tool a later
  release brings, it is still to be shown before its form is relied on
  (amended 2026-12-23: it read "is still to be shown for each tool
  before it is relied on"). A `Z`
  marks what the tool writes, not a basis: whether a time counts as
  UTC is still ADR 0001's, as for any tool's time. A time RECmd writes
  as a registry value's data is read only in a form whose order of
  month and day is known: the text it writes for a RegFileTime value
  in invariant mode is not such a form (the knowledge base, run), and how such
  a value is read, where the host facts need one, is settled with the knowledge
  base before it is relied on (added 2026-12-21). One exception is
  known: SQLECmd's JSON over the Windows Timeline database writes the
  analysis machine's local time with no marker (the knowledge base, inferred,
  first shown by the project's test; added 2026-12-12); how it is read is
  decided with the release that reads it.
- **The files of RECmd's plugins.** Where the batch file asks a plugin to
  read a key (ADR 0009), RECmd's own output has a row for each value that
  gives the last write of the key asked for, not of the key below it that
  holds the value. The plugin writes a JSON file of its own, beside RECmd's
  output in a folder named by the time, with the value's own key and time (the
  knowledge base, inferred). The analyser takes the record from there: its
  place is that file and line, and the other key's time is left out. The two
  are held together line by line. A row with no line, a line with no row, a
  line of another value and a key not tested each fail processing (added
  2026-12-31).
- **A registry value that holds a time as its bytes.** Where the batch file
  says so of an entry, RECmd writes the eight bytes as a time,
  `yyyy-MM-dd HH:mm:ss.fffffff` in invariant mode, in UTC and with all seven
  decimals (the project's test, against the plugins' own ISO 8601 times of the
  same values). The times of devices are read so. The text RECmd writes unasked
  for the same values follows the machine's culture and has no fraction (added
  2027-01-01).
- **Events read by their IDs, and the record numbers the log holds.** EvtxECmd
  is given the event IDs a run uses and writes no other record. What tells
  which autostart entry a start was of is the record before it and the one after,
  so a record left out between them has to be told from one that is gone. The
  analyser counts the records in each log's own chunks to check what EvtxECmd
  read (ADR 0009), and keeps with the log which numbers they have: a number the
  log holds and the output lacks is of another event. In the project's test on
  the eleven such logs of ten collections, 13 of 540 starts could not be told
  from the filtered output alone; with the numbers all were, as with the log
  written out whole, which took a process of its own for each log and ten times
  the lines (added 2027-01-01).
- **CSV read.** AppCompatCacheParser, RBCmd, AmcacheParser, SrumECmd,
  SumECmd and WxTCmd, which write no JSON. Each runs in .NET's
  invariant globalisation mode (ADR 0009), and where it takes a time
  format the analyser gives it `yyyy-MM-ddTHH:mm:ss.fffffff`: ISO 8601
  with the full fraction, written the same whatever the analysis
  machine's zone or culture (amended 2026-12-12, after the project's
  test of the CSV forms' time zones, where it had given
  `yyyy-MM-dd HH':'mm':'ss.fffffff`, to be confirmed by that test).
  In that test, five of these tools (SumECmd not run) wrote the same
  CSV, byte for byte, under two analysis zones and three cultures, and
  the columns whose values could be matched against a logged scenario
  were in UTC: RBCmd's DeletedOn; AmcacheParser's
  FileKeyLastWriteTimestamp and LinkDate; SrumECmd's EndTime,
  EventTimestamp and StartTime. A CSV time column is read as UTC where
  the knowledge base states it UTC, with its grade (ADR 0001); the
  project's test went to it as findings and was taken in (amended
  2026-12-16: those columns were read as UTC, each row that rests on
  one marked as resting on the project's own test until the knowledge
  base had reviewed it). One column has a tested form of its own, which
  `--dt` does not change: SrumECmd's `ExeTimestamp`, `MM/dd/yyyy HH:mm:ss
  +00:00` (added 2026-12-28). A time in any other form fails
  that file's processing (ADR 0003); it is never parsed by guesswork.
  Where the zone of a CSV time column is not established, the time is
  placed as ADR 0001 says for a time without a UTC basis.
- **What is kept.** Each tool writes only the form the analyser reads.
  What it writes for the run is kept in the run folder, never trimmed,
  so that an analyst can check a row against the records it came from
  (amended 2026-12-07, ADR 0011, where it had said "so that every
  row's source can be cited and checked": Source names the artefacts,
  and each record's place is given in the JSON Lines form). No second run
  for another form, no second form, and no copy of a tool's output in
  another form; the two readings of a hive under ADR 0009 are
  unchanged.
- **Recovered event log records.** EvtxECmd runs with record recovery.
  A recovered record's row says that it was recovered and how, as the
  tool reports it (its Recovered value; amended 2026-12-16: it listed
  the ways as "from a cleared chunk, from slack, or after an
  error"). One that is a copy of a live record of another log's file is
  on that record's row, which names both files and does not say that it
  was recovered, since it rests on the live one (ADR 0012, "A record
  read twice"; added 2026-12-26). What it costs is measured; it is not
  left out to save time (the analyser has no timed target: ADR 0007,
  amended 2026-12-12).
- **Console logs.** A tool's own console-log file is not part of its
  tool output: ADR 0009 turns it off where the tool allows, and it is
  never read.
- **Shortcuts, Jump Lists, ShellBags, the Recycle Bin** (added 2026-12-31).
  One reading of the four tools' records tells for all of them whose a record
  is, what it names and where that lies. Of a shortcut's or an entry's values a
  row takes the path, the volume or share, the file's own times, size and MFT
  entry, the arguments and the host's name; every other value stays in the
  tool's output.
- **The users' lists of files** (added 2026-12-31). Of a dialog's item the
  analyser reads the plugin's `Details` for three things alone: whether its
  last part has a modified time, its MFT entry number, and the whole path of
  an item in a library. A date in `Details` is in the analysis machine's
  regional format and is never read. The values of RecentDocs,
  TypedPaths and WordWheelQuery are read from RECmd's batch output, since their
  key's last write is given there; the bytes of a RecentDocs value are read by
  the analyser, and one in a form it does not know is counted as not read.
- **USB disks** (added 2027-01-02). Of Partition/Diagnostic 1006 a row takes the
  disk's state from the range its `IoctlSupport` is in, which differs by release; the
  device from `ParentId`, never the event's own `SerialNumber`, which can be another
  than the device's; the maker, model and size; and the serial number of each volume
  from the boot sectors the event holds. Of the registry it takes each device's,
  disk's and volume's first installation, last connection and last removal, the
  volume's name from `Windows Portable Devices`, its letter from `MountedDevices`, its
  serial number from `EMDMgmt` where no 1006 holds it, and the last write of each
  user's key of it in `MountPoints2`. Each other value stays in the tool's output.
  The time of a device's key is UTC on the releases the knowledge base holds it for;
  on any other its zone is not known, and the row says so.

### Consequences

- An analyst who wants a tool's output in Timeline Explorer runs the
  tool, or opens the analyser's timeline, whose Source names the
  artefacts behind each row; the JSON Lines form gives each record's
  place in the kept output (amended 2026-12-07, ADR 0011, where it had
  said that the timeline cites the JSON record behind each row).
- After a tool update, an output whose CSV header or JSON keys are not
  those tested fails processing (ADR 0009), and so does a CSV time in
  a form not tested. A changed value under a tested key or column is
  not caught by these checks.
- A JSON key a tool writes only for some records (a parse error, a
  record recovered after an error) must be among the forms tested, or
  a file holding one such record fails processing whole.
