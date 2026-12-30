---
status: accepted
date: 2026-12-02
---

# One script to start, with compiled helpers from its own source

## Context and Problem Statement

This decision is for noctuary, the analyser, in its 2.x releases. Each
release brings a part of the design: the README says what the current
one reads and writes.

The analyser is a Windows PowerShell 5.1 script run on an examiner's
analysis machine, where the Eric Zimmerman tools it runs are already
installed. It carries its code and the tables that hold its knowledge.
Some of its work PowerShell alone does too slowly or could not be made
to do: checking the CRC-32 of each entry extracted from a zip with no
reference hash (ADR 0002; amended 2026-12-12: it read "of every entry
in a collection's zip"), and reading a zip split into zip parts without
first joining them into one file on disk. An examiner will ask what
code a run executed and whether it can be read; a contributor will ask
why the tables are not in data files, and why a PowerShell tool
compiles C#.

## Considered Options

- Where the code and tables live: one script; a script with data
  files beside it; a script with a module beside it; a script with its
  functions and its data in files beside it, which it reads and parses
  itself (added 2026-12-23); a script with several modules and its data
  beside it (added 2026-12-29).
- How those files are held to account (added 2026-12-23): the script
  holds the SHA-256 of each; a list of them kept in the source; a list
  made when the files are put together.
- The form of the tables in the script: PowerShell literals; CSV text
  read at load.
- Work PowerShell falls short on: PowerShell only; C# compiled at run
  time from source in the script; the same from source in `.cs` files
  beside it (added 2026-12-26); a precompiled library shipped with
  the script.
- The form of the records and rows the steps hand on (added 2026-12-26):
  PowerShell hashtables; classes read by their fields alone, every step
  rewritten with them; classes that PowerShell still reads as hashtables.
- When compiled code is built, and what happens if it can't be: at
  the start of every run, stopping the run on failure; when first
  needed; with a PowerShell fallback.

## Decision Outcome

Chosen option: one script to start, `noctuary.ps1`, with files beside it:
most of its functions, in PowerShell modules, a file for each part of the
work (amended 2026-12-29: they were in no module); its C#, as one DLL built
from source in the repository (amended 2026-12-29: the source itself);
its knowledge tables, as PowerShell literals; the indicators and the
detection rules,
read as data; and a file list that names each of these and the script
with its SHA-256, made when the files are put together (amended
2026-12-23: the functions and the knowledge tables were in the script,
which held the SHA-256 of the rules file; amended 2026-12-22: every table
was in the script);
C# only where a measurement shows PowerShell falls short, built from its
`.cs` files before the release, the same bytes from the same source, and
loaded at the start of a run, a failure stopping the run, with no PowerShell
fallback (amended 2026-12-29: it was compiled with Add-Type at the start of
each run, from `.cs` files in the release and one helper's source in the
script; amended 2026-12-26: from text in a file of functions). Because an examiner still starts one script, and one hash, the
file list's, still stands for everything a run was made of, while each
part of the work, and the knowledge, is read, changed and reviewed in a
file of its own (amended 2026-12-23: it read "because one file is one
thing to hash, publish and read, with the knowledge beside the code that
uses it, where data files would each need checking against a list only the
script could hold"); because hashes held in the source, in the script or
in a list, would have to change with every change to any file, and two
changes made side by side would collide there (added 2026-12-23);
because the rules, as literals, keep a script from loading
(Consequences), so that they are a file of data (added 2026-12-22);
because literals hold the tables' types
and nesting (a noise rule's
several conditions, a join's several records) without a parser of the
analyser's own; because a CRC-32 in PowerShell was far too slow for a
collection's zip, and a PowerShell class could not be made to serve as
a stream over a split zip's zip parts in the form tried, where a
compiled one read them with nothing written to disk; because the C# source
is read in the same diff as the rest of the code, and whoever doubts the DLL
builds it again and compares its SHA-256 (amended 2026-12-29: it read "where
a library would be a binary no diff shows", from when no compiler tried gave
the same bytes twice); and because a failure found
at the start costs the examiner nothing, while two code paths would
each need testing.

The project's measurements behind this, one run each, warm cache, on
Windows 11 with Windows PowerShell 5.1:

| Measured | Result |
|---|---|
| CRC-32 in PowerShell, over 1 MiB | 2.08 MiB/s |
| Compiled CRC-32 inside a read of a zip's entries (read and inflate included) | 281.85 MiB/s |
| A PowerShell class as a stream over a split zip's zip parts | failed at load, in the one form tried |
| Compiled stream over a 4.25 GiB split zip | 15.952 s, its compile included; nothing written to disk |
| Compiled JSON reader that parses every line, against PowerShell's | 12.6 % faster (9.8 % with its compile) |

A row's form, on the same kind of machine, medians of several passes; the
time of the loop around each, 0.6 us, is in the first two (added
2026-12-26):

| Measured | Hashtable | Class read as a hashtable |
|---|---|---|
| Reading a text by its name, in PowerShell | 1.2 us | 0.8 us |
| Setting a text by its name, in PowerShell | 1.1 us | 0.7 us |
| Making a row | 118 us | 17 us |
| Memory a row takes | 1,208 bytes | 376 bytes |

The steps still in PowerShell take as long with either form: over one
collection, five runs of each, 328 s of processor time with hashtables and
319 s with the classes, where runs of one form differ by more than that
(added 2026-12-26).

- A run reads its own files and no others of noctuary's: the script, the
  file list, the files of functions, the DLL, the knowledge file, the rules
  file and the batch file for RECmd (amended 2026-12-30: without the batch
  file; amended 2026-12-29: the C# source in the DLL's place;
  amended 2026-12-26: without the C# source; amended
  2026-12-23: the script and the rules file; amended 2026-12-22: the script
  alone). The script's own SHA-256 is compared
  with the file list's as the run starts; each other file is compared
  before anything of it is used (amended 2026-12-29: each was read once;
  a module's files and the DLL are read again as they are loaded). A list or a
  file that is missing, or a file that is another, stops the run before any
  input is read. The README, licence and third-party notices ship beside them and
  are never read.
- The file list, `noctuary-files.sha256`, is in the form sha256sum writes
  and checks. A release ships with its list; in a clone,
  `build/Write-FileList.ps1` makes one, which `build/Build-Helpers.ps1` runs
  once it has built the DLL (amended 2026-12-29: a clone had no DLL to
  build). The list shows that the files are
  those it was made from, not who made it: someone who can change a file
  can make the list again. What settles that is the list's own SHA-256,
  which `run.log` records, against the one published with the release.
  (Added 2026-12-23.)
- The files of functions, `modules/<module>/<part>.ps1`, hold function
  definitions, and the tables and settings those functions read; one that
  more than one file reads stands, as a rule, in its module's `Config.ps1`
  (amended 2026-12-29: they were in one folder, `functions/`, and held the
  few values only they used; the script held the others; amended
  2026-12-26: and the helpers' source). One of them, the display's, is also
  loaded in a runspace of its own, so that it redraws while the run works
  (added 2026-12-28; amended 2026-12-29: it was made a module in memory).
  What a run needs before the first module is loaded, and the end of a run
  that gets no further, stay in the script, so that a run with a file missing
  still ends STOPPED with the reason (amended 2026-12-29: all that a run
  needs to end stayed there). (Added 2026-12-23.)
- The modules are nine, `modules/<module>/<module>.psm1`, each loading its
  part files and naming what the others may use of it. A module uses only
  those loaded before it. The script loads them by their paths, in that
  order, with `Import-Module`. Before a module is loaded, every file it
  loads is checked: the list names it, it is there, its SHA-256 is the
  list's, and Windows has not marked it as from the internet or as from a
  site not trusted. A file that fails stops the run with exit code 3, as does one
  PowerShell refuses to load. A module keeps its own state and takes none of
  the caller's preferences or parameter defaults. The modules are taken out
  of the shell as a run ends and as one starts, since PowerShell would give a
  second run in the same shell those of the first, whatever the files are by
  then. A few short functions stand both in the script, which needs them
  before the first module, and in the module Common, and a test holds each
  pair equal. (Added 2026-12-29.)
- The C# source, `src/<name>.cs`, each file named for its main class, is
  built into one DLL, `noctuary-helpers.dll`, for the .NET Framework, by
  `build/Build-Helpers.ps1` with the .NET SDK. `global.json` names the SDK,
  and `src/packages.lock.json` the two packages of reference assemblies the
  build alone needs, with their hashes. The same source gives the same bytes
  in any folder, so building it again checks the DLL: an archive is made only
  where a second build, in another folder, has the SHA-256 of the first. A
  release carries the DLL, unsigned, and not the source, which its tag has. As
  files of their own, a reader's editor and a diff show the source as C#, and
  one file can use another's class. (Amended 2026-12-29: a release carried the
  source, which each run read and compiled; the console window's helper stood
  in the script. Added 2026-12-26.)
- A run loads the DLL by its path, once the modules are loaded, and checks it
  first as it does their files. .NET keeps one DLL of a name in a process until
  the process ends. A later run in the same shell uses the one already loaded,
  and its log says so; where that one is another build's, the run stops and
  says to open a new window. (Added 2026-12-29.)
- A run that stops before the DLL is loaded has no helper to ask whether its
  window would close with it. It waits for a key where explorer.exe started
  powershell.exe, and nowhere else. (Added 2026-12-29.)
- A tool's record, a kept record, an occurrence, a row and a match are each a
  class in that source, which gives its fields, their types and what each
  holds. A step in C# reads a field as such; a step in PowerShell reads and
  sets it by its name, as in a hashtable, so that a step can move to C# by
  itself while the others stay as they are. A step that sets a name the class
  does not have stops the run, where a hashtable took it. (Added 2026-12-26.)
- In the other decision records, "the script" means these files together,
  except where one is named. (Added 2026-12-23.)
- The rules file, `noctuary-rules.json`, holds the indicators, their
  tests and the detection rules most were converted from, as plain JSON,
  a row a line. It is read as data and nothing in it is ever run.
- The knowledge file, `noctuary-knowledge.ps1`, holds the tables of what
  events mean and how they are joined, named, rated and dropped as noise:
  assignments of literals, and the comments that say what each field is
  and what each row rests on, which JSON would lose. The project's tests
  refuse anything else in it. (Added 2026-12-23.)
- The script reads the knowledge file once, hashes those bytes, and
  has PowerShell parse and run those same bytes; it never starts it by its
  path (amended 2026-12-29: so it did each `.ps1` file beside it). (Added
  2026-12-23.)
- The batch file for RECmd, `RECmd-registry-values.reb`, names the registry
  values a run reads, in RECmd's own form, with comments that say what each
  field is and what the entries rest on. It is the one copy of them. A run
  reads it once, checks those bytes against the file list, takes the entries
  from them for its own checks, and writes the same bytes into the run
  folder's `filters\`, where RECmd reads them. noctuary reads only the one
  form the file is written in, and stops at anything else in it. The
  project's tests refuse a table that uses a key or a value no entry asks
  for. (Added 2026-12-30: the entries were a table of the script, which wrote
  the batch file from it, so that what RECmd was given could be read only
  after a run.)
- The tools, and what they ship (maps, batch files), come from the
  analysis machine or a tools folder.
- Each filter a run uses is noctuary's own: given on the tool's
  command line where it takes one, otherwise a file that ships with the
  script, copied into the run folder (amended 2026-12-30: it was written
  from the script; no longer hashed there: amended 2026-12-07, ADR
  0009). A batch file the tool ships may be used instead where it
  covers what a run needs with little more. Which filters a tool may
  apply is unchanged: a tool's own date filter only where it keeps
  every record the date window would keep (ADR 0004).
- Each table of the script that has a shape stated is checked at load: its
  required fields present, no unknown fields, each value of its type. A
  table that fails stops the run before any input is read. The tables of
  the two files beside it, with the rows the script adds to them (ADR 0006),
  are not checked for this at a run (amended 2026-12-28; amended 2026-12-23: they
  were, about 2 s of the 10 before a run's first question for the rules
  file's, estimated): each file is used only
  with the SHA-256 the file list gives, so its rows are those the project's
  tests checked. That test runs on Windows PowerShell 5.1 on every build
  whose script, knowledge file or rules file changed, the release's among
  them, since the hash does not show a change on the script's side. Every
  run still checks each line of the rules file, its tables' names and
  numbers of rows, and what the rows of either file refer to in other
  tables.
- Compiled helpers are C# 5 and use only assemblies Windows ships; nothing is
  installed for them (shown on Windows 11; other releases not yet tested). The
  run log names the DLL with its SHA-256. (Amended 2026-12-29: every helper not
  yet loaded from the same source was compiled as a run started, C# 5 being
  what the compiler in the .NET Framework takes, and the run log gave each
  compile with its time; one helper was compiled by itself where that came
  too late. Amended 2026-12-26: each helper's type name carried a hash of its
  own.)
- A helper is added only where a measurement shows PowerShell falls
  short. There is no timed target to measure against (amended
  2026-12-12): the time a step takes is weighed against what a first
  responder would spend doing the same work by hand, and a helper is
  worth it where it cuts the responder's wait, not where it saves
  time nobody would notice. The tests of conditions are one: in
  PowerShell, on Windows 11 with Windows PowerShell 5.1, a process start
  unlike any before it took about 20 ms, and making the indicators'
  tests ready 11 s to 12 s; the helper's own time there is not measured
  yet (added 2026-12-22). The text of the JSON Lines form is another: it
  took about a third of the time a row took to write, measured in
  PowerShell 7 alone (added 2026-12-22). The text of an ODS sheet's row is
  a third: about 0.30 ms a row in PowerShell and 0.03 ms compiled, on
  Windows 11 with Windows PowerShell 5.1, and one real timeline has
  180,246 rows (added 2026-12-23). The records and rows are a fourth
  (second table above; added 2026-12-26). Reading EvtxECmd's JSON output
  is a fifth. A compiled reader that gives every line to .NET's own JSON
  parser was only 12.6 % faster (table above), since that parser takes
  most of a line's time. So the compiled reader reads for itself the one
  plain form EvtxECmd writes: an object whose keys are those tested, once
  each, and whose values are texts, whole numbers, true or false. Any
  other line it leaves to PowerShell's reader, which alone says what is
  wrong with a line. No line is read otherwise than before. Over 262,574
  records, on Windows 11 with Windows PowerShell 5.1, two runs of each, it
  took 6 s where PowerShell's reader took 122 s and 126 s, and the process
  held at most 842 MiB where it had held 1,507 MiB. The other tools' output
  stays in PowerShell: it is short beside the event logs' (amended
  2026-12-26: all of the tools' JSON output stayed there). What reading the
  host's clock does with every record, finding its place on the clock and
  putting it in order, is a sixth: over the same collection, on Windows 11
  with Windows PowerShell 5.1, one run of each, the step took 42 s before
  and 5 s after (added 2026-12-27). Giving the event records their kinds
  and writing the timeline and the noise file are a seventh and an eighth:
  over the same collection, one run of each, days apart, 195 s before and
  22 s after, and 375 s before and 41 s after. .NET Framework's own
  serializer still parses a payload's JSON, and a row's Descriptor is
  still made in PowerShell. A rule that a step left in PowerShell needs as
  well stands in both languages, and a change to it is made in both (added
  2026-12-27). Naming the rows' hosts and making the rows are a ninth and a
  tenth: over the same collection, one run of each, days apart, 69 s before
  and 1 s after, and 136 s before and 4 s after. What a value says of a host
  stands in C# alone, and the steps in PowerShell ask it. Which records make
  a row, and the row's time, stand in C# alone too; a record's time, the
  first place of a time on the host's clock and the adding of a caveat stand
  in both languages, and a test compares the two (added 2026-12-27). Joining
  the records, finding the logon sessions, folding the refused logons into
  runs and testing the indicators are an eleventh to a fourteenth: over the
  same collection, measured in PowerShell 7 alone, one run of each, 26 s
  before and 2 s after, 8 s and 3 s, 7 s and 1 s, and 13 s and 2 s. Which
  records a rule ties, and which are one action, stand in C# alone, and the
  steps in PowerShell ask it; the parts of an event and the logs' first
  times stay in PowerShell. What a row's records match, leave untested
  and say of it, programs' names and the case indicators stand in C#; the
  signs of a path or a command line alone, the known normal cases and the
  ordinary forms stand in PowerShell, asked only of the rows the C# gives
  back (added 2026-12-27). Putting the rows down to the accounts their
  records name and dropping the noise are a fifteenth and a sixteenth: over
  the same collection, measured in PowerShell 7 alone, one run of each, 27 s
  before and less than 1 s after, and 31 s before and 2 s after. Whom its
  records put a row down to stands in C# alone, and a logon session's key
  too; the names of SIDs are gathered in PowerShell. Which rule drops a row,
  why a row stays, what a rule asks beyond its record's values and the count
  of the dropped records stand in C#; the rules stay tables, and what is
  made of them once a run stays in PowerShell (added 2026-12-27).
- A run whose helpers can't be loaded, or whose PowerShell language
  mode is not FullLanguage, stops with the cause named.
- Each run records the script's own SHA-256 beside its version, and the
  file list's. The list names every file of code and knowledge the run
  read, the DLL among them, so the list's
  hash identifies the code and the knowledge a run used (amended
  2026-12-29: the helpers' type names were tied to their source; amended
  2026-12-23: the script's did, holding the rules file's). The run log
  names the DLL, the knowledge file and the rules file with their SHA-256 too.

### Consequences

- The Timeline Explorer plugin released with the analyser (ADR 0011)
  is a compiled library, built from source in the repository, as the helpers'
  DLL is since 2026-12-29. It is
  optional and no part of a run: the script never loads it, and the
  reasons above are about the run. (Added 2026-12-07.)
- No run starts a compiler. PowerShell starting the C# compiler on files in a
  temporary folder is also how some attacks run code: published detection rules
  look for it, noctuary's own among them, so a security product on the analysis
  machine could report it or block it. None was seen to. What comes with the DLL
  is a binary in the release, which its source, the build and the published
  SHA-256 answer for, and a step a clone needs before its first run. It is no
  faster to speak of: the compile took a median of 1.1 s over 78 runs, on
  Windows 11 with Windows PowerShell 5.1. (Added 2026-12-29.)
- The indicators are apart from the script because of what they are:
  many are converted from public detection rules, and name the commands,
  tools and strings those rules look for. As PowerShell literals,
  Microsoft Defender refused to load the file that held them; read as
  data, the same rules raised no detection. Tried on one test machine,
  Windows 11 25H2 with Windows PowerShell 5.1 and Defender at its
  defaults; the few rules not published elsewhere, a later Defender and
  other security products were not tried. An exclusion on every analysis
  machine was the other way, and was not chosen. Nothing in the file is
  encoded, split or reordered to pass a security product: a character
  outside printable ASCII in a value that is compared, such as a wide
  space, is written `\uXXXX`, and marked so, for a reader to see it. The
  files are released, and replaced, together. (Added 2026-12-22; amended
  2026-12-23.)
- The modules are loaded by PowerShell itself, by their paths, because each
  then has a scope of its own: what a part of the work gives the others is
  written down and checked, where in one scope any function could use any
  other. Two things come with it. A file is hashed, and then read again to be
  loaded, so that a change made between the two would not be seen; whoever
  could make one could make the list again too. And Windows' mark of the
  internet counts again. A release is a downloaded archive: one
  unpacked by Explorer before it is unblocked marks every file. PowerShell's
  RemoteSigned policy then refuses a module, and Unrestricted asks about each
  file. So a run looks for the mark first and stops, naming the file and how to
  unblock it, under every policy alike, Bypass too, where PowerShell itself
  would have loaded it. The archive unblocked before it is unpacked leaves no
  mark. (Added 2026-12-29.)
- The knowledge file is parsed from the bytes that were hashed, never started
  by its path, because of what an examiner would meet (amended 2026-12-29: so
  were the files of functions). Windows marks files unpacked from a downloaded
  archive as from the internet. With the script unblocked, PowerShell's
  RemoteSigned policy still refused a second script started by its path,
  and Unrestricted asked about each one again; parsed by the script, a file
  is neither refused nor asked about. On the same kind of machine as above,
  with Defender on, this layout got to its command line no later than the
  one script with its rules file (a median of 5.7 s against 6.9 s, six
  starts each, part of the difference the check of the tables' shape), and
  there was no detection. The knowledge as JSON was no faster.
  (Added 2026-12-23.)
- An analysis machine whose security product blocks the DLL, or
  that enforces a constrained language mode, stops every run until the
  examiner allows it; the analyser does not run in a reduced form
  (amended 2026-12-29: it was the compiler that a product could block; on one
  test machine, Windows 11 25H2 with Windows PowerShell 5.1 and
  Microsoft Defender on, 2.0.0's helpers compiled with no detection).
- The code is long, and its tables, the knowledge file's among them,
  are read in PowerShell's syntax;
  the project's own checks read that syntax rather than the analyser
  being shaped around them.
