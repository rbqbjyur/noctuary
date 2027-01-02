---
status: accepted
date: 2026-11-26
---

# What a run's verdict covers

## Context and Problem Statement

This decision is for noctuary, the analyser, in its 2.x releases. Each
release brings a part of the design: the README says what the current
one reads and writes.

A run ends with one verdict, PASS, WARN or FAIL (or STOPPED, for a run
cut off before its work was done or refused before it began), and an
exit code to match. Many things a run meets are not settled, and the
verdict has to say which of them it covers:

- whether the collection given matches its reference hash, or has none;
- whether every file the run read went through its tool and into the
  outputs without error;
- what the collection holds: an artefact the analyser reads may not be
  in it at all;
- what the knowledge base does not yet hold, so that some cells cannot
  be filled;
- rows resting on knowledge that is not settled, or on a time whose
  zone is not known to be UTC.

The evidence rules the analyser follows say that what cannot be
determined is never reported as fine and counts as not passed. A
verdict that grades everything on that list would almost never be
PASS, and a verdict that grades only the run's own processing would
let an unverified input look verified.

## Considered Options

- Grade everything: the input's verification, the processing, every
  artefact not in the collection, every knowledge gap met and every
  caveated row; PASS only when none is met.
- Grade two checks, intake and processing; show the collection's
  contents, the knowledge gaps, the caveats and the host facts without
  grading them.
- The same two checks, with an extracted collection whose files all
  match its manifest counting as an intake PASS.
- Grade the processing only, with the input's verification as
  information.

For how a run that is shown full screen ends (added 2026-12-27):

- The display leaves the screen as the run ends, and the result is
  printed on the terminal the run was started from.
- The display's last frame holds the result and stays until the analyst
  leaves it; nothing is printed after it.
- The same, with a parameter that ends the wait.

## Decision Outcome

Chosen option: two checks, intake and processing, because the
analyser's job is to verify what it was given and to process it
correctly, not to judge the collection. Collecting artefacts is the
collector's scope, and collections differ (latro's, Velociraptor's and
KAPE's targets, an analyst's own), so an artefact not in one is not a
fault of the run. Counting a manifest match as an intake PASS, or
grading the processing alone, would report an input nothing vouches
for as verified, or as fine.

The rule above is read accordingly: the verdict says exactly what it
covers, no check claims what cannot be determined, and a cell that
cannot be filled says so. The rule itself is unchanged.

- Intake:
  - PASS where the collection matches its reference hash: the zip's,
    each zip part's in a latro collection, or one a Velociraptor or
    KAPE collection's own records hold outside the files it covers
    (amended 2026-12-23: it read "each zip part's" for every collector;
    a Velociraptor collection's split zip is checked against the one
    hash its collector's log gives, its zip parts read in order as one
    zip).
  - WARN where it cannot be verified: no reference hash (an extracted
    collection among them, whatever per-file hashes it holds inside it:
    amended 2026-12-12), a mounted image, loose files, or, in a release shipped without
    knowing what a collector's own records hold, that collector's
    collection. The run still processes everything it can. No
    confirmation is asked, since an unverifiable input is not a mode
    the analyst chooses; it is labelled on the reference-hash line, in
    the Warnings section and in the overview. WARN too where the analyst
    skipped the intake check by its parameter, "intake not checked, at
    the analyst's request: not verified" (amended 2026-12-07, ADR 0009).
    Giving the parameter is the confirmation, as for any mode an
    unprompted run is given.
  - FAIL on a mismatch, both hashes named: nothing is analysed, every
    later check is not run, and the verdict is FAIL, not STOPPED.
  - A split zip that is not complete or not in order is refused before
    analysis, naming the zip part, as any other refusal.
- Processing: every file read went through its tool, each tool's
  output was read, the records each event log holds were reconciled
  against those its tool read, and those against the records it wrote out
  or dropped as of no event the analyser reads (amended 2026-12-16, ADR
  0009; amended 2026-12-24: against those written out;
  amended 2026-12-23: it said so of every file; a hive's records are not
  counted, and its PASS says only that RECmd reported no damage; amended
  2026-12-24: the entries of a SYSTEM hive's ShimCache are, ADR 0009; a
  Prefetch file's records are not, and its PASS says that PECmd wrote it out
  and reported no error in it, and that its end is there; nor are a SRUM
  database's rows, and its PASS says only that SrumECmd reported no row lost
  of what the analyser reads; amended 2026-12-26: the rows of its application
  resource use and network use, once read, are accounted for as the
  records are), every
  event record its tools wrote, every run time a Prefetch file keeps,
  every value RECmd wrote of BAM's and of UserAssist's and every entry of
  RecentApps (all added 2026-12-24), every value of RunMRU (added
  2026-12-27), every value of what a user opened, chose, typed or searched for
  that RECmd wrote (added 2026-12-31), every entry of Amcache, the
  ShimCache, MUICache and RecentFileCache (added 2026-12-28), is accounted
  for (in a row, in the programs output,
  filtered out by the analyser after the run, dropped by a noise rule,
  or not in a row with its reason; what a tool filtered during its own
  run is never part of the sum, and a record not accounted for
  fails the check; amended 2026-12-23: it said so of every record; the
  rows RECmd writes are checked against its own count of them), and every
  output was written (no output is hashed: amended 2026-12-07,
  ADR 0009).
  - WARN where the analyst chose to go on without a tool the input needed, its
    files not read at the analyst's request (amended 2026-12-07, ADR
    0009); and where a hive RECmd's lines show dirty is read without its
    transaction logs, which are not in the input: a part read (amended
    2026-12-12, ADR 0009); so is one that program runs come from, where
    one of its logs is missing, empty or not applied in full (added
    2026-12-24, ADR 0009), and since 2027-01-02 SOFTWARE, which the
    autostart entries come from; so is a hive in which a plugin of RECmd's reports
    that it could not read something (added 2026-12-31, ADR 0009); so is a
    SRUM database SrumECmd read without its transaction logs, or from a copy
    it repaired without them (added 2026-12-24, ADR 0009); and where a cut file is read, since the
    collection holds only a part of it: a part read too, named in
    Warnings (added 2026-12-20, ADR 0002); so is a file with zeros where
    the collector could not read a range of it, and one whose lengths leave
    open whether it is whole (added 2026-12-24, ADR 0002).
    Dirty hives, such SRUM databases, cut files and these two
    are the only things a collection lacks that are graded, and a cut file
    whose records do not reconcile fails as any other file does. (Amended
    2026-12-16, ADR 0009: a file the tool reported damaged, and read in part
    or not at all, was WARN.)
  - WARN too where the file of a long value (ADR 0011) could not be
    written, or at the run's end is gone, cannot be read or has another
    length: the value is still in the tool output, and Warnings and the
    run log name the file (added 2026-12-23).
  - FAIL on a processing error: a tool's run failed or its output
    could not be read; a file whose records the tool did not all write
    out, damage included, and a file a tool's error line names (amended
    2026-12-16, ADR 0009); a Prefetch file PECmd does not read, or reads
    only in part, and one whose end is lost, which PECmd reads with no
    error: a file that ends in zeros where a whole one holds data, or a
    line of PECmd's whose values from the lost part are empty or 0 (added
    2026-12-24; one of zeros alone is not graded, below); a SRUM database of
    which SrumECmd lost rows the analyser reads, a row lost of any other
    table grading nothing (added 2026-12-24, ADR 0009); a file the
    analyser could not read, extract or
    stage; a zip entry that fails its CRC-32 check, in a zip with no
    reference hash (it is not read, and the run goes on: amended
    2026-12-12, which drops the manifest check that stood here); a
    folder in the input that cannot be listed, where a file the release
    reads could be, named in Warnings and among the files not read, the
    run going on (amended 2026-12-12; amended 2026-12-23: it said the
    same of a zip's directory; a zip whose directory cannot be read
    stops the run where it is the input, or lies at the top of the input
    folder or of the subfolder the collection is in, and is not read
    elsewhere); counts that do not reconcile (amended 2026-12-23: an
    output not written stood here too; it stops the run, below); and a
    tool output with lines of an untested form, which are not read, the
    output's other lines being read (amended 2026-12-23, ADR 0009: it
    said that none of its rows are) (amended 2026-12-07, ADR 0009: a
    tool the run needs that is not found stops the run unless the
    analyst goes on without it).
- The verdict is PASS only when both checks pass, WARN when the worse
  is WARN, FAIL when either fails. Exit codes: 0 PASS, 1 WARN, 2 FAIL,
  3 STOPPED (a fatal error, a write that fails for lack of space among
  them, naming the tool: amended 2026-12-12; an output of the analyser's
  that cannot be written, whatever the cause: added 2026-12-23, bar the
  file of a long value, a WARN: amended 2026-12-23; Ctrl+C
  where it can be caught, or the loose
  fallback's index reaching its limit, which stops the run before
  analysis; every later check not run; a tool the input needs not
  found, unless the analyst goes on without it: amended 2026-12-07,
  ADR 0009). A refusal is STOPPED too, exit
  3 (amended 2026-11-26): a run declined before any analysis for how
  it was called (a value or argument not accepted, prompts nobody can
  answer, an output parent that cannot be used, an input inside the
  analysis machine's Windows folder or at its system volume's root)
  shows its block on the console alone, as nothing has been written;
  one declined for what the input holds (two collections, nothing
  readable, a split zip not complete or not in order) writes a run
  folder holding only its run log, the copy of a case indicator file
  where one was given (added 2026-12-28), and `not-read.csv` where the input
  could be listed first, ending in the same block.
- Not graded, always shown:
  - a Prefetch file that is zeros throughout, as the analyser itself
    reads it: a line in Warnings (added 2026-12-24). It holds nothing that
    could be read, or lost in reading. Any other file PECmd refuses is a
    FAIL, whatever its first bytes are. Where every file the run reads is
    such a one, Processing is FAIL, "processing not judged": a PASS would
    rest on no file (added 2026-12-24). The run log lists such a file as
    "not read", never PASS, and counts it apart (added 2026-12-24);
  - the collection's contents: the artefacts the release reads that
    are not in the input are listed as "not in the input", never
    "missing", with no reason given bar the collector's own outcome,
    quoted, where a latro collection's manifest or KAPE's logs have a row
    for the file (amended 2026-12-28: KAPE's logs; amended 2026-12-23: it said so of every collection's manifest;
    2.0.0 quotes no outcome from a Velociraptor collection's); in-scope
    artefacts the release does not read are listed as "not read by this
    release", a line in the overview for each kind the input holds, with the
    Eric Zimmerman tool that reads it and the number of its files (amended
    2026-12-24: 2.0.0 only counted them, among the other files in the input).
    The kinds are those of the tools the release does not run. ShellBags lie
    in user hives the release reads for other keys: their line counts those
    hives, and does not say that one holds any (until 2.3.0, which reads them:
    amended 2026-12-30). The other files not read are
    one count: an event log with none of the analyser's events, a hive it does
    not read (SAM among them, though in scope), and what none of these tools
    reads; those not read for a reason of their own are listed apart. An input that holds nothing of `Windows.old` has
    one line for that, not one for each kind of file (added 2026-12-24).
    Each kind of file the input does hold has a line in the overview with
    the number read, those that failed and those not read (added
    2026-12-24);
  - the knowledge gaps met, the caveats and the host facts; the
    knowledge gaps the run did not meet are counted in the overview and
    named in the run log (added 2026-12-22);
  - free space below the rough threshold the release sets, on the
    working folder's or the run folder's volume: a Warnings line; a
    prompted run also shows the free space and asks whether to go on
    (amended 2026-12-12);
  - `InventoryApplicationFile.db`, which holds the details of the files
    Amcache names on Windows 11, missing or empty: a Warnings line
    (added 2026-12-24).

  A cell that cannot be filled says "not determined" with its reason,
  such as "no active window contains its time" (amended 2026-12-23: it
  gave three reasons, knowledge not held, not read and not in the input,
  the first that held to be shown); where the knowledge base has no
  phrase yet for a kind of
  action, or one that does not say what the row's record shows (added
  2027-01-02: for a time, until the knowledge base's own says it and is taken
  in), the descriptor has one of the analyser's own, and with it its
  own order of the values in Details, and the overview says so once, among the knowledge gaps met (amended 2026-12-22: a
  stand-in, listed in the Warnings section with its rows); a side of an
  action that crosses hosts shows `?` instead, its reason in the row's
  caveats (amended 2026-12-08, ADR 0011). The
  result block gives the graded lines first, then an information line
  for the host with its host basis, and the number of Warnings and of
  Failures (amended 2026-12-23: it had information lines for the
  knowledge gaps and the caveats too; the gaps are in the overview, the
  caveats in the Warnings section). Some FAILs also say, before those numbers
  and in the overview, that the outputs are written and can be used and that
  what is missing is limited to the files that Warnings names or counts: the
  run not stopped, Intake no FAIL, Processing a judged FAIL, a file that failed
  and no problem put to no one file (added 2026-12-28). A FAIL alone read as if
  nothing of the run could be used.
  The Warnings section lists each caveat with its row count, host bases
  that differ, and the other entries decided for intake; the overview
  lists the rest. An event log with no record of the analyser's events
  is named in the run log, not in Warnings: most event
  logs of a host hold none (amended 2026-12-22). A Warnings entry never
  changes the verdict.
  Just before the result block, in every mode, the console gives the
  run's counts as the overview counts them: the timeline's actions and the
  number of rows they are on, the actions with an indicator match, those at
  each criticality level and the noise file's (the last added 2026-12-22;
  amended 2027-01-01: rows were counted, and an action can have two, ADR
  0012); they are shown, never graded (amended 2026-12-12); a run that
  stopped, or whose input
  did not match its reference hash, gives none (added 2026-12-22). On the
  display's last frame they are always there, in their own place or, in a
  low window, after the result (amended 2026-12-27, 2026-12-28,
  2026-12-30).
- How the result is shown (added 2026-12-27). A run is shown as the
  display, full screen, from its first question on, or once it has a run
  folder where it asks none, where someone can see its console and the
  console takes VT sequences; else, or where the analyst asks for it, in
  line mode, as lines that scroll. The run log says which, and why. The
  verdict, the exit code and the words of the result block are the same
  in both.
  - The display ends on its last frame, chosen over printing the result
    afterwards: the analyst reads the result where the run was followed,
    and gets the terminal back as it was. The result is not lost with
    the frame, since the run log ends with it; only a prompted run
    refused before it has a run folder has the frame alone. The frame
    stays until `q` or Ctrl+C, from Explorer and from an open shell
    alike; every other key is ignored, and what was typed while the run
    worked is dropped, so that no stray key takes the result away.
  - The window's size alone decides where each part of the display stands,
    from the first question to the last frame (added 2026-12-30). A label is
    there before its value is known, and what a window has no room for is
    left out from the start. Chosen over giving each part the lines it needs
    at the moment: there the rows, the bars and the lists moved as the run
    filled them, and the analyst had to look for each again. The price is
    lines that stay empty. One part takes another's place: where a window is
    too low for the rows and the result both, the result stands in the rows'
    place on the last frame.
  - In a window of 80 x 24 or more, the last frame always has the result,
    the run folder, the counts and, for a run that stopped, where and why
    (amended 2026-12-30: the counts had only the lines that were left).
    Where the result is too long for its place, the processing check's list
    of files is cut first, then any other long text, the verdict and the exit
    code never; a text that is cut says that the rest is in the run log. The
    failures and the warnings have a place of their own; a list that is not
    whole says so. In a smaller window it has the verdict and the exit code.
  - From 120 columns on, Windows Terminal's own default, the display has two
    panes: the question, then the examined host's facts, at the left, the
    run's progress at the right. The analyst sees whose collection this is while the
    run works, so a wrong one is noticed early. For that the host facts are
    stated as soon as the registry hives are read. The display gives them in
    short, `not determined` without the reason; what each rests on is in the
    run log and the overview.
  - Under those facts the display has who uses the host: the three accounts with
    most days with a logon in the last 30 days of the input. It is the one thing
    it shows of what the records say, a count and never a row, since it tells the
    analyst which accounts the host is used with. No account is called the
    owner, and a Security log that begins later than those days is named beside
    the counts.
  - Ctrl+C while the run works stops it: STOPPED, exit code 3. On the last
    frame it only leaves, and the exit code stays the run's own.
  - No parameter ends the wait: line mode ends without one from a shell and
    prints the result, and a run nobody watches is in line mode anyway.
- **Files and folders opened, browsed and deleted** (added 2026-12-31). Each
  record of LECmd, JLECmd, SBECmd and RBCmd is in a row, or counted once with
  the reason; what no reader takes is counted as not made into rows by this
  build.

### Consequences

- The verdict line names the examined host and says what it covers,
  for example "PASS - WKS-07: zip verified, each file the run read (143)
  went through its tool, none found short or damaged (exit code 0)"
  (amended 2026-12-23: the example read "every file read processed"),
  and the date window where one is given (ADR 0004;
  amended 2026-11-26).
- One exit code, 3, covers every run that did not finish, refused or
  cut off; a caller that must tell the two apart reads the verdict
  line. The codes are stated in the analyser's help and README and are
  part of its contract: a code changed later is a major version.
- An extracted collection, a mounted image or loose files can at best
  give WARN, since nothing vouches for them (amended 2026-12-28).
- A run with many caveated rows or knowledge gaps can still PASS; the
  analyst reads those in the Warnings section and the overview, not in
  the verdict.
- A collection that holds few of the artefacts the analyser reads is
  processed as given and can PASS; the overview and the display show
  which of them it held and which it did not.
- A script that runs the analyser in a window someone can see waits at the
  end of each run, unless it asks for line mode (added 2026-12-27).
- A process killed during the display can leave the terminal on the
  display's screen (added 2026-12-27).
