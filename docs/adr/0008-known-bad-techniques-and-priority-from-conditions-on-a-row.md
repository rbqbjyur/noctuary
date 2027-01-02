---
status: accepted
date: 2026-12-02
---

# Indicator matches, techniques and criticality from conditions on a row

(Amended 2026-12-16: it was titled "Known-bad, techniques and priority
from conditions on a row". The knowledge base's words "indicator
match" and "criticality" replace the analyser's placeholders
"known-bad" and "priority" throughout.)

## Context and Problem Statement

This decision is for noctuary, the analyser, in its 2.x releases. Each
release brings a part of the design: the README says what the current
one reads and writes.

The analyser is an aid for the first hour of an incident: it keeps
noise off the timeline it makes of one host's records and brings
forward what an analyst should look at first. It does not do the
analysis or write the report. Three things decide what is brought
forward:

- indicator matches: what in the input matches an indicator, a
  condition the knowledge base holds as a sign of bad behaviour, or a
  case indicator the analyst gives;
- the ATT&CK techniques a row is tagged with;
- the order in which an analyst can sort rows so that leads come first.

Detection rule sets such as SigmaHQ's and Hayabusa's already describe
bad behaviour, in Sigma's rule format. The analyser takes its artefact
knowledge from a curated knowledge base, which takes such rule sets in
among its sources and converts their rules into conditions of its own.
An examiner will ask why the analyser runs no Sigma rules, why a row
carries the techniques it does and no others, what its ordering rests
on, and whether it ever says a host is clean.

## Considered Options

- Where indicators come from: the knowledge base's conditions alone;
  those and case indicators given at run time.
- Detection rules: an evaluator of Sigma's rule format written in
  PowerShell; rules translated into the analyser's own form, carrying
  the rule authors' attribution on every match; the knowledge base's
  own conditions only, the rule sets among its sources; the knowledge
  base's conditions, those it converts from the rule sets included
  (added 2026-12-16); programs made for attack only.
- Which techniques a row carries: every technique tied to any of its
  kinds of record; those whose tie's condition holds on this row; those
  of rows with an indicator match only; and for each, all shown or a
  ranked few.
- What brings leads forward: a threshold on the knowledge's
  certainty; a number score; ordered categories of how likely a row is
  to be a tell.
- How a match that cannot be tested on a row shows (added 2026-12-16):
  in the overview only; one caveat on the row for each indicator; one
  caveat on the row for each field the row's record left out.
- What a row with no indicator match has for a criticality (added
  2026-12-20): "not stated"; its action's own level.
- Where the author of a matched detection rule is named, as the rules'
  licence asks (added 2026-12-20): on every row the rule matched; once
  in the overview; in the third-party notices file alone.
- Whether the overview gives the host a state of its own.

## Decision Outcome

Chosen option: a row's indicator matches, techniques and criticality
all come from conditions the knowledge base states, tested on the
row's own values in the analyser's own form; detection rule sets reach
the analyser only through the knowledge base, as the conditions it
converts them into; the analyst may add case indicators; and every
row carries a criticality, one of the knowledge base's levels, by
which leads can be sorted first. Because an evaluator of another
program's rule format is a second interpreter to keep in step with
that format, which the project's coding rules refuse; because rule
content the analyser copied itself would bring a second source of
knowledge, beside the knowledge base and outside its certainty, while
what the knowledge base converts carries its certainty and its
source's terms (amended 2026-12-16: the rule sets were not used beyond
the knowledge base's own conditions); because a technique tied to a
kind of record would put on every row made from that kind everything
the kind can show; because a search of the timeline misses the rows a
noise rule dropped, while a case indicator is tested before any noise
rule; because a number score would claim a precision the analyser does
not have; and because what an analyst needs is not how certain the
knowledge is but how far this particular thing calls for review.
A match that cannot be tested shows once for each field the row's
record left out, because the missing field is what the analyst needs
to know; one line for each indicator it left untested would bury the
row's other values under consequences of that one fact (added
2026-12-16). An action's own level is the lowest a row can have, because
the knowledge base rates each simple activity with how common it is
already weighed, and a match is a further reason to review a row, never
a reason to review it less; and a matched rule's author is named once,
in the overview, because the licence asks for the author with messages
based on matches, in any reasonable manner, not on each of them, and a
name on every row would not help an analyst read it (added
2026-12-20).

- An indicator is a sign of bad behaviour of any kind the knowledge
  base's sources describe, a program made for attack being one kind
  among them; others are, for instance, a system process run from a
  folder other than its own. Every kind of indicator the knowledge base
  holds is used, those it converts from detection rules included
  (amended 2026-12-16), bar the few left out below (amended 2026-12-22).
  An indicator is tested on the row values, taken
  once from the records of its action when they are joined into its
  row, so a process start carries its parent's values where its records
  give them, and before any noise rule drops a row (ADR 0005). The
  conditions use one list of named forms, those the knowledge base's
  conditions need, a pattern form among them where a condition needs
  one, applied by the same evaluator as the noise rules; no other
  program's rule format is emulated. Noise rules use the same list
  (amended 2026-12-12: it read "Noise rules keep their forms"; amended
  2026-12-15: it read "one closed list of literal forms" and "no
  pattern language is used").
- Some converted rules are left out until the knowledge base says how
  they are to be read: those that only name an action and say nothing
  against it, whose match would repeat the descriptor and keep known
  noise on the timeline; one that ordinary services meet by the way
  their path is written; the first steps of rules that count over
  several records; and one with a test value that cannot be read. The
  run log names each with its reason, and the overview counts them by
  reason (added 2026-12-22). The knowledge base has since set aside most
  of those that only name an action, and all of the first steps: they
  are no longer shipped, and no longer named (amended 2026-12-23). It
  has now set aside every converted rule of level informational, the
  rest of those that only name an action among them; none is shipped
  (amended 2026-12-25). It has also set aside the rule that ordinary
  services met by the way their path is written, which leaves one rule
  shipped and not tested, the one with a test value that cannot be read
  (amended 2.2.0). Thirteen more are shipped and not tested: they test only
  that Sysmon's configuration names the rule a record passed, which it does
  for ordinary records too. That is a finding of the project's own, which
  the knowledge base has not reviewed (added 2026-12-30). It has since set
  them aside: none is shipped (amended 2027-01-01).
- An indicator that another host is named in a record compares the field
  with the name of the host that wrote the record. That name is often the
  full one, so the match is also taken off the row where the field holds
  the examined host's short name or its computer account's, as the host
  facts give them. Where the host's name is not known the match stands.
  Where the field holds an address the examined host held at some time
  the match stands too, and the row carries the caveat on that address
  (added 2026-12-25).
- On a record taken in from another act's row (ADR 0012) only an
  indicator that is a sign of the record itself is tested, such as a
  ticket under RC4 or an attack tool's workstation name. One that is a
  sign of an action, such as a network logon from a public address, is
  not: the row's own act answers for that, and has signs of its own. The
  exception is a session reconnected from a public address, where the
  network logon before it is what shows the sign. The knowledge base says
  which of the two an indicator is. Case indicators are tested on
  such a record as on the row's own, never on the name of the host that
  wrote it (added 2026-12-27).
- A use that a scheduled task's run takes (ADR 0012) is tested as the row
  it would have been: its program's indicators, the known ordinary forms
  that take one away, its technique ties, its file values and the case
  indicators read it as there, and what they give stands on the run's row,
  since a task's events give none of it. A use that a process's start or
  exit or a Prefetch run takes is not tested so: those rows test the same
  path themselves. A count of rows counts the run's row once, however many
  uses it takes (added 2026-12-31).
- A converted rule that the knowledge base has not weighed itself raises
  a row's criticality as any other match does, for as long as the
  knowledge base is replacing such rules with statements of its own
  (added 2026-12-22).
- A match is matched, not matched or unknown, as the knowledge base
  reads an indicator on a row (added 2026-12-16). An indicator applies
  only to a row holding a record of a kind it tests, bar the path and
  the command line of a process's start, below: a row of another kind gets
  nothing from it. A
  test that reads a field the row's record left out is unknown, never a
  no-match. An empty command line in a Security 4688 record is read as
  left out, since Windows writes it empty unless a policy fills it. An
  empty parent name there is tested as it stands, read as naming no
  parent, which is inferred (amended 2.1.0). The exception is a
  converted rule's test that excludes a value: it holds on a field left
  out, as the rule's own format reads it (added 2026-12-22). The row
  then carries one caveat for each such field, naming the field and how
  many indicators it left untested (`parent name not recorded:
  indicators not tested (4)`), never one for each indicator. In the JSON
  Lines form the row names the set of indicators each such field left
  untested; the Warnings section has a line for each kind of record,
  field and reason, with its rows and its number of indicators (a folder of
  the host that is not known has one line for the host, over every way an
  indicator is put to a row, and no caveat: amended 2026-12-30), and the
  overview's JSON Lines form one for each set, with the titles; the run
  log gives, for each field, the number of indicators and of rows
  (amended 2026-12-22: the overview counted, for each indicator, the
  rows it could not be tested on). An indicator that one of the row's own
  records tests on a field is not untested for another of them that lacks
  the field, the two being of one act: a Security 4688 without a command
  line beside a Sysmon 1 with one. Where indicators are still left and
  another record holds the field, the caveat does not say it is not
  recorded but names the record that lacks it (`no command line in
  Security 4688: indicators not tested (26)`), and the Warnings section
  gives those rows a line of their own. On a row of several attempts each
  attempt counts by itself, and a record taken in tests nothing for the
  row's own (added 2026-12-31).
- An indicator on a process's start whose tests can all be met by the new
  process's path alone, exclusions included, is also put to the path that
  Prefetch, BAM, UserAssist, RecentApps or a use from SRUM (the last added
  2026-12-28) gives, on a row with no Security
  4688 and no Sysmon 1 of the start: the knowledge base states that it is
  read there too (inferred). Where such an indicator has other ways to
  match, those are not looked at there. Prefetch and BAM name the volume by
  an ID or a number, so the drive letter is open, and some Prefetch files
  give a name with no folder: the row matches only where every path the
  record can stand for does. An indicator that only some of them would
  match is not told; it gives no caveat, since nearly all such rows are
  Windows' own programs in the Windows folder, and the run log says once
  how many there were. UserAssist and RecentApps show that a launch was
  asked for, not that the program started, so a match on a row of such a
  launch alone reads `if it started, sign of: ...`, its title ends with
  `(if it started)`, and it puts no technique on the row; its criticality
  stands (added 2.1.0).
- An indicator on a process's start that tests the command line, alone or
  with the new process's path, is also put to the `HostApplication` of a
  Windows PowerShell 400, the command line of the process the engine started
  in: the knowledge base states that it is read there too (inferred). It is
  not where the row holds a Security 4688 or a Sysmon 1 of the start with its
  command line, which answers. Where such an indicator has other ways to
  match, by the parent say, those are not looked at there, nor is one that
  the path alone meets. `HostApplication` can lack the double quotes of the
  line, and may name the program with no folder: the row matches only where
  neither leaves the test open. A match is the indicator's own, its
  criticality and techniques with it, since the engine did start; no known
  ordinary form is read for it. The run log says once how many indicators
  were put to how many rows and how many were not looked at, and the overview,
  where a row has such a match, that the quotes may be missing; the row says
  nothing of it (added 2.2.0).
- Each command of a Run box key (RunMRU) is tested on its own, those with no
  time of their own too: on the value as the hive holds it by the knowledge
  base's two indicators of such a command, and on the text as typed by those on
  a process's start that test the command line, the path or both and nothing
  else (inferred). The text can lack what the start's own line holds, so an
  indicator is met or not known, never told to be absent: a test that a text is
  not there counts only on a whole path that was typed. What is not known gives
  no caveat, and the run log says once how many indicators were not looked at.
  A match says that the command was opened. One by an indicator on a start reads
  `(if it started)`, as on a launch asked for, and puts no technique on the row;
  one of the other two shows a technique where the tie's condition holds on a
  command of the key. Where the key's last write dates a command, a match
  that this one does not give has `(by another command)` after its title,
  before any `(if it started)`. A caveat names each command that meets an indicator and
  whose own time is not known; its match raises the row all the same. SigmaHQ's
  rules on Sysmon's record of the key are not used on the value (added 2.2.0).
- Where Sysmon wrote that it could not name the parent of a process (`-`,
  or `?` in older logs), no indicator of the knowledge base's own takes
  that as another parent, and the row carries the caveat `parent name not
  recorded`, unless the Security log's record of the start names it. A
  converted rule that does not leave these values out itself may match
  there (added 2.1.0).
- Where the knowledge base holds the values of an ordinary start that an
  indicator matches all the same, one of two things follows, set by hand for
  each such form. By default the match and its level stand, since an
  intruder can make the same values, and the row says so in a caveat, only
  where its records hold them all: Explorer started by Windows itself. For a
  known ordinary form, a program told by its whole path in a folder that a
  standard user cannot write to, the indicator it names is no match on that
  row: the specific wins over the generic. Every other match on the row
  stands, a case indicator's too, and still keeps the row from every noise
  rule; the row's descriptor, techniques and criticality follow the matches
  left; and the indicator keeps its level on every other row. A form that
  tests the path alone also holds on the path that Prefetch, BAM, UserAssist,
  RecentApps or a use from SRUM (the last added 2026-12-28) gives, where each such record of the row gives it. The volume
  such a record names is taken as the Windows folder's drive only where it
  is shown to be that folder's own, at the record's time (ADR 0005; by
  installation, and by time, since 2026-12-31); any other volume and a
  name with no folder hold no form. A path the Prefetch file's hash does not
  prove holds none either, and shows no volume. The run log and the overview count the rows by indicator and form;
  the rows themselves say nothing (added 2.1.0). An act told by its record's
  own values is such a form too, for the indicator it names, where the
  knowledge base holds those values as ordinary: the built-in Administrator
  disabled as SYSTEM while the computer still has the name `MINWINPC`, as
  Windows is set up, and Domain Admins or Enterprise Admins put into the
  host's Administrators, as a domain join or a promotion to domain
  controller does. Every record of that kind on the row must hold them. The
  first row then goes by its noise rule (ADR 0005). The second stays on the
  timeline, without the match: its record says nothing of a join, and whose
  domain the member's SID is of is not tested, so an intruder who puts that
  group back, or who joins the host to a domain of their own, leaves the same
  record (added 2.2.0). The third is the PowerShell that Windows' compatibility
  appraiser starts, no match for the converted rule "Potential PowerShell
  Command Line Obfuscation": a Security 4688 or a Sysmon 1 with the two
  programs at their paths in the host's Windows folder, started as SYSTEM, and
  the whole command line, compared whole with letter case ignored. A record
  without the parent's path keeps the match (added 2026-12-28).
- An indicator is unknown, with a caveat that says why, in four more
  cases: its test needs the examined host's Windows folder, which is not
  known; the value it tests for cannot be read; a pattern was not tested
  to its end within the time limit; or the name of a program made for
  attack stands inside a text, such as a command line, or in a field not
  known to name the program that acted: there it can be an argument or a
  folder, not what ran (added 2026-12-22). That is of the indicators that are a
  program's name alone. The knowledge base's own on a command line that names
  an attack tool, one of its commands or its script tests the line for those
  names and is met there (added 2026-12-28).
- EvtxECmd writes the line breaks and tabs in a value that is one text as a
  comma and a space, and nothing in its output tells them from the text's own
  (the knowledge base, runs). A pattern that takes no line break may then have
  read on into the next line. Such a match stays, and its row has one caveat,
  whatever the number of such matches, with their titles: leaving the match out
  could hide a real one. A match is told so where it no longer holds with each
  comma and space read as a line break; an exclusion that such a pattern makes
  is not looked at (added 2.1.0).
- A program is matched by its name, never by a file hash: it is as
  noteworthy in every artefact that names it as in one that records its
  hash.
- A technique is on a row when the knowledge base ties it to the row's
  action, to one of its records, or to an indicator the row matches,
  and the tie's own condition holds on the row's values. Every such
  technique is shown, the strongest tie first, as the knowledge base
  rates it; none is cut to keep a top few. A tie whose strength the
  knowledge base has not judged comes after the judged ones, shown as
  "strength not stated", never as the weakest (added 2026-12-20). The
  order among techniques of one strength is an arrangement, not a claim
  (added 2026-12-22). Two
  kinds of tie put no technique on a row: one the knowledge base holds
  as support only, showing a step before the technique or what it
  leaves, never the technique itself; and one with a restriction held
  in words, even where every condition that can be tested holds, since
  the row cannot show that the restriction is met (added 2026-12-20).
  Nor does a tie whose test reads a field the record left out; a
  technique not told because a pattern was not tested to its end is
  named in the Warnings section (added 2026-12-22). A tie of an indicator
  can take only a part of the indicator's rows: its condition is then tested
  on the record that the indicator matched, by the path or the command line
  alone where that is what matched, and no other record of the row makes up
  for a value that record lacks. So a command line with PowerShell's download
  in it shows PowerShell's technique only where PowerShell is the program that
  started, not on the `schtasks.exe` that was given the line. A row whose only
  action is a launch asked for has no technique by an indicator, one met by the
  program's name included. Where the knowledge base has not stated which tactic
  an indicator's technique serves, the row takes what the row's own record
  tells for the same technique (added 2.2.0).
- Every row has a criticality, one of the knowledge base's five levels
  (Sigma's: informational, low, medium, high, critical), rating how far
  the row, its action with its values, calls for an analyst's review:
  how strongly it indicates malice, and how common it is on a host of
  its role. A kind of action can be common while one row of it, with
  its values, is not: running a program is common, running a credential
  theft tool is not. The knowledge base states a criticality on each
  indicator and on each simple activity, the latter weighing how common
  it is and, for some, differing by host role. A row's criticality is
  the highest of its action's own level and those of its matches, so a
  match can raise it and never lower it (amended 2026-12-20: it was the
  highest of its matches alone; amended 2026-12-16: a priority, one of a
  set of ordered categories agreed with the knowledge base, which a
  row's action could also earn). Where an action's level differs by host
  role and the examined host's role is not known, its own level is not
  stated: no role is assumed (added 2026-12-20). Where the host may
  still be one of several roles, what holds for every one of them is
  used, a level or a technique's tie alike (added 2026-12-22). A row
  that shows two actions has the higher of their levels, and none stated
  where one of them has none; its matches count either way (added
  2026-12-22).
- A row of which nothing is stated has the criticality "not stated".
  It is never shown as low or as informational: only known noise is
  kept off the timeline, never the unknown. Each criticality value
  carries an order prefix, so that sorting the column as text, in
  ascending order, puts the top level first and "not stated" last. The
  timeline is in order of row time until the analyst sorts it.
- Case indicators are given in an optional UTF-8 text file on the
  command line, never prompted for: one literal value per line, such as
  a file name, an address, an account or a file's SHA-1, with blank
  lines and lines starting `#` skipped, compared without regard to case.
  A case indicator matches a row's value when equal to it whole, or to a
  path's last part; one that is an IPv4 address also matches that
  address with a port, in a field known to hold the two (added
  2026-12-22); one that is a host's name or address also matches a web
  address by its host, and one that is a domain every host in it, there and
  in a field known to hold a host's name, as of a DNS query, never by a
  part of a label, nor an address with other text before it, as in a
  command line (added 2027-01-01). An account that a record gives by its SID alone is met by
  its SID and by the name the row shows for it (added 2026-12-31). A
  SHA-1 matches the one Amcache holds of the program's file, which a row
  takes by the file's path (ADR 0012); a hash that is
  only a part of a record's value is not compared (added 2.1.0: it read
  "no file hashes"). They are tested on the programs that no row names too,
  by path, file name, original file name and SHA-1, where a match makes the
  line of the programs output critical (added 2026-12-27; ADR 0012). Of the
  indicators only those that a record of a file alone can meet are tested on
  them: names that are a sign by the file's presence (amended 2026-12-31: it
  read "no other indicator is, since a line shows no action"). Such a match
  says that the file was there, never that it ran, and gives the line the
  indicator's level. Case indicators are read on the lines of the files
  output too, by the path or address and its last part (added 2026-12-31;
  ADR 0011); no other indicator is, since such a line shows no action. On an
  autostart entry (ADR 0011) case indicators are read by its name, command and path, a
  shortcut's target and arguments (added 2027-01-02). An entry of the registry that
  is not ordinary (ADR 0005) is tested against two kinds of indicator too: those of a
  process's creation that its command line and path alone can meet, as on a command
  of the Run box, and those of a registry value set that say something of its data (the
  knowledge base, inferred). One that the place alone could meet is not read, since
  every entry there would match, and one of a program in a suspicious folder is not
  read on `RunOnce` and `RunOnceEx`, where a set-up starts its own next step from a Temp
  folder: the overview says so where there is such an entry. Such a match says what
  Windows is set to start, never that it started, and of an entry switched off only
  that the command stands there; no match is no all-clear. Load, a user's logon script and a
  policy's scripts, and the files of a Startup folder, are tested against case
  indicators alone. Where an indicator of medium or higher matches, the entry has the
  technique of its place, as what it would be if its program is hostile; the overview
  names each indicator that matched, with its rule's author (added 2027-01-02). A row
  matching one has an indicator match, is never
  dropped by a noise rule, and is critical. A file that cannot be read,
  or a line holding a control character, is refused before the run
  starts.
- A match shows on its row: its techniques; its descriptor, the
  action's own expanded, by an addition in brackets at its end (amended
  2026-12-23: it read "by a prefix, an addition or a change"), with what
  it matched, such as the indicator's behaviour or the name matched, for
  an indicator and a case indicator alike, as a sign of that behaviour,
  never as proof that it happened; its criticality; and which indicator
  or case indicator it matched, an indicator converted from a detection
  rule by the rule's title, never with its author (added 2026-12-20).
  Of several matches the descriptor names one, a case indicator first,
  else the one of the highest criticality, with the number of the
  others; `Indicator match` names them all (added 2026-12-22). Where what
  an indicator is a sign of is over 101 characters, the descriptor gives the
  indicator's title in its place, `matches: ...`, as for one that states no
  behaviour, and the overview the whole text once, on the indicator's line
  (added 2.2.0).
  The descriptor is what an analyst reads first on a row, so the match
  shows there and not only in a column of
  its own. It is not repeated in the Warnings section: a match is a lead
  in the evidence, not a doubt about the run's results.
- The overview gives the number of actions on the timeline and of the rows
  they are on, the number of
  actions with an indicator match (added 2026-12-12: the console's counts
  are taken from these, ADR 0003), the number of actions at each
  criticality level (amended 2027-01-01: each was of rows; an action with
  two rows, ADR 0012, counts once in every count), "not stated"
  among them, each case indicator
  matched, with its count (ADR 0011; amended 2026-12-22: with its number
  of rows), and the number of those not matched (amended 2026-12-22: it
  read "each not matched"; a file can hold tens of thousands, and its
  copy in the run folder has them), each detection
  rule matched, once, with its author as the rule gives it (added
  2026-12-20), and what was searched: what the run made rows of, within
  the date window (ADR 0004), not the whole collection. It lists no
  rows and gives the host
  no state of its own: a run with no indicator match never says a host
  is clean.

### Consequences

- What the knowledge base does not yet state (a condition, a tie's
  condition and how strongly it shows its technique, a criticality) is
  asked of it; a release whose design needs it waits for the answer,
  unless the owner ships it with the knowledge gap named (ADR 0003).
- A condition that needs several actions together, or a count over
  time, cannot be tested on one row's values. How such a condition is
  stated is asked of the knowledge base; the analyser tests it over the
  rows of a group and marks every row of a group that meets it
  (amended 2026-12-07, ADR 0012).
- A renamed program is not matched by its name, and a record filtered
  out (outside the event set or the date window), or in a file not
  read, is not searched; the overview says what was.
- The third-party content a row carries for this is ATT&CK's technique
  and tactic IDs and names, under ATT&CK's terms, and, for an
  indicator the knowledge base converted from a detection rule, what
  that rule's licence asks of a copy and of a match, under ADR 0006
  (amended 2026-12-16: ATT&CK's was the only such content). That licence
  is the Detection Rule License 1.1: the overview names the author of
  each rule matched, and the third-party notices file carries the
  licence, the links to the rules' sources and the author of every rule
  shipped, matched or not (amended 2026-12-20: what the licence asks was
  still to be asked of the knowledge base).
- The case indicator file is copied into the run folder, so the run
  shows exactly what was matched; the analyser computes no hash of an
  input of its own, and the copy is not hashed (amended 2026-12-07,
  ADR 0009).
- The column took the knowledge base's word and levels, criticality,
  in place of the placeholder priority and its categories (amended
  2026-12-16).
