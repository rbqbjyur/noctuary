---
status: accepted
date: 2026-11-26
---

# What a run's date window covers

## Context and Problem Statement

This decision is for noctuary, the analyser, in its 2.x releases. Each
release brings a part of the design: the README says what the current
one reads and writes.

An analyst may give a run a date window, an optional start and end in
UTC, to limit the run to what falls between them. Each Eric Zimmerman
tool is run only for what the timeline needs, filtered for it by the
tool itself or by the analyser after an unfiltered run, whichever is
faster end to end, as measured on a preview build that can run either
way (amended 2026-12-12: it read "filtered by the tool itself where it
can"); what a tool writes for its run is kept and never trimmed (not
hashed: amended 2026-12-07, ADR 0009). This decision has the analyser
apply the date window after every run, whether or not the tool
filtered. Several things make a date window harder than a comparison of
two times:

- a tool's own date filter may compare a different time from the one
  the analyser would compare, and its zone and bounds may not be known;
- many tool times are of unknown zone, and some may be in the examined
  host's local time, and ADR 0001 places such times on the timeline
  rather than leave them out;
- some records outside the date window are needed by rows inside it: the
  records that bound an active window or give a row its account through
  a cross-reference, and
  the ones the host facts are read from;
- an action can go on over a time, or have records on both sides of a
  bound (added 2026-12-27).

## Considered Options

- Use a tool's own date filter wherever the tool has one.
- Use a tool's own date filter only where it keeps every record the
  analyser's date window would keep, and apply the date window in the
  analyser after every run.
- For a time not known to be UTC: compare it as UTC; never filter it out
  by the date window; or keep it where, read in any zone from UTC-12:00
  to UTC+14:00, it could fall inside the date window.
- What the date window is compared with (added 2026-12-27): each record,
  before the records are joined; or each row, made of all its records,
  by its own time or, for an action that goes on over a time, by any
  part of it.

## Decision Outcome

Chosen option: the analyser applies the date window itself, to the rows
it has made (amended 2026-12-27: after every run, to its records), and a
tool's own date filter is used only where it keeps every
record the date window would keep (and is the faster: amended
2026-12-12); a time not known to be UTC is kept on the margin of
UTC-12:00 to UTC+14:00. Because a tool's filter that
compares another time, or the same time in an unknown zone, can leave out records that fall inside the date window, and nothing in the kept native
output would show it; and because comparing a time of unknown zone as
UTC can leave out records hours inside the date window, while never
filtering such times out would make the date window do nothing for a
tool whose times are all of unknown zone. The date window is compared
with the rows, because a record left out before the join takes from its
action what would show when it began or that it was under way (added
2026-12-27).

- The bounds are inclusive: `yyyy-MM-dd`, `yyyy-MM-dd HH:mm` or
  `yyyy-MM-dd HH:mm:ss`, with up to seven digits of a second, a `T`,
  and a trailing `Z` or `+00:00`; an end given as a day, minute or
  second covers all of it. Any other offset, or an end before the
  start, is refused.
- The analyser makes the rows of the records of all times, then
  compares each row: it stays where the time it is sorted by is in the
  date window, or where its action goes on over a time and any part of
  that is; one whose time cannot be read stays. A row that stays keeps
  its own time, in the date window or not, and all its records; no other
  record of an action brings its row in. A record on no row that stays is
  counted as filtered out by the analyser after the run (ADR 0003) where
  it is itself outside the date window or stands on a row left out.
  (Amended 2026-12-27: each record's own time was compared, before the
  join. A task's run that began before the date window and ended in it
  stood at its end, as if it had begun then, and one that began before it
  and ended after it had no row.)
- The actions taken to go on over a time are a scheduled task's run, to
  the record of its end, a PowerShell script block's run, to the record
  of its stop, a Remote Desktop logon or reconnect, to the time its
  connection had ended by, a network logon, to the time it had ended by
  (added 2026-12-30), a process, from its start to its exit (added
  2026-12-30: each was a moment, in a row of its own), a PowerShell engine
  that logged errors, from its start, or from its first error where the start
  is not in the input, to the last of them (added 2026-12-31), a use of a program
  that SRUM counts (ADR 0012), and
  refused logons, or several actions alike in everything but the time (added
  2027-01-02), told as one row, from the first to the last (ADR 0011).
  A caveat says which bound such a row reaches past; for a network logon,
  or a connection it opened, whose logoff was written after the window,
  that it may have ended after it, since it had ended by then, not at it
  (a connection: amended 2026-12-30); for a use, it says
  what SRUM recorded beyond the bound, since a use has no recorded end,
  and a start only where it is known by its file name. SRUM writes a whole
  minute, rounded down, so a use reaches to the end of the minute of its last
  record; where nothing held is before its first record, it is taken to have
  begun up to 65 minutes before it, as long as SRUM's periods last while a
  host is on (both the knowledge base's, inferred; added 2027-01-01). Without a record
  of its end that the analyser reads, such an action is a moment at its
  row's time: one that began before the date window is then not shown, and
  the overview says so. Every other action is a moment. A row of refused
  logons or of actions alike says how many of them are in the date window,
  where not all are; it is shown too where the window lies between two of them and holds none
  (added 2026-12-27). Of an action with two rows (ADR 0012) each row is
  compared by its own time: one outside the date window is left out, the other
  still gives its time. Where the date window lies between the two and holds
  neither, the first row is shown (added 2027-01-01). A USB disk's connection
  is a period from there to its removal, where that is recorded (added
  2027-01-02).
- A tool's filter is used only where the tool runs in .NET's invariant
  globalisation mode (ADR 0009) and the filter is known to compare that
  same time as the tool writes it, against the bounds as given and with
  both bounds inclusive, the knowledge that says so cited with its
  grade (amended 2026-12-16: a tool's filter read the bounds in the
  analysis machine's culture). Where that time's zone is not known to
  be UTC, the filter is given the date window widened by the margin
  (the start less 12 hours, the end plus 14 hours); the analyser then
  applies the date window itself. Any other tool filter is not used:
  the tool runs without its date filter. The records the date window
  would keep are all those of the rows that stay, so a tool whose
  records are joined to others is given no date filter (added
  2026-12-27).
- EvtxECmd is given the IDs of the events the analyser reads, made at
  the run from its event table, and writes out no other record
  (amended 2026-12-24: it was given no filter; measured on one
  collection, neither way was faster beyond the runs' own spread, and
  every record written out was what a log's records were counted
  against). What can never give a row or serve one is left out at the
  first step that can do it at no cost in time. Its filter takes an
  event ID alone, so the analyser still tests which provider wrote a
  record. A log's records are now checked on totals (ADR 0009), and the
  time span the overview gives a log rests on what EvtxECmd's console
  says of all its records, dropped ones among them. It is given no date
  filter: records outside the date window are needed (below).
- Of a collection's event logs, those are read that an event of the
  analyser's event table can be written to, by the knowledge base (added
  2026-12-24). A log is left out only where its file's name shows that
  it is another: it holds `%4`, which stands for the `/` in a log's
  name, and the name of none of those logs that have a `/` in theirs.
  So their archives and copies are read, as is a log whose file name
  tells nothing. A log left
  out is not given to EvtxECmd, nor extracted from a zip, and is counted
  among the input's other files. Ten collections, replayed with and
  without those logs, gave the same rows, with 80 % to 90 % of the logs
  and 37 % to 89 % of the records left out.
- Where a log of an extracted collection is left out, the others are
  copied into the working folder and read there, a folder in one process
  (added 2026-12-24): EvtxECmd takes a folder or one file, and a process for
  each log takes longer than one for the whole folder. A run over one
  collection of 146 logs, 19 of them read, took 95 s, against 130 s with
  the folder read where it is; from its zip, 97 s against 132 s.
- A row whose time's zone basis is not UTC (unknown zone, or host
  local time or the analysis machine's local time not converted) is
  kept where that time, or any part of what its action goes on over,
  could fall inside the date window in some zone
  of the margin, and left out otherwise (amended 2026-12-27: it read
  "a record"). A time that is UTC by the
  analyser's own test, not yet reviewed, is compared as UTC.
- Not limited by the date window: the joins and the programs output, whose
  lines have no time (both added 2026-12-27, ADR 0012), the
  runs that read the host facts, the count of the days with a logon by
  account, over the last 30 days of the input (ADR 0003; added 2026-12-28),
  and the records that open, close or split an active window or give a
  row its account through a cross-reference, or show whether a field of
  the row's own record names the account that acted (added 2026-12-21,
  ADR 0012), and those that show the clock being changed and the host
  starting and stopping, which order the other records and give a row
  no value (added 2026-12-21), and those that show whether a row is
  noise by its context (ADR 0005), which give a row no value either
  (added 2026-12-22), and the refused logons counted on the row of a
  logon that got in directly after them (ADR 0011), which says so (added
  2026-12-22). A row inside the date window whose account rests on a record
  outside it says so.

### Consequences

- A date window given is stated, to the tick, in the console header,
  the run log, the overview and the verdict line, for example "PASS -
  WKS-07: zip verified, each file the run read (143) went through its
  tool, none found short or damaged, date window
  2026-10-01T00:00:00.0000000Z to 2026-10-31T23:59:59.9999999Z (exit
  code 0)" (amended 2026-12-23: the example read "every file read
  processed").
- The Warnings section counts the rows kept on the margin, each row
  carrying its caveat, and the overview's results also count the
  records kept on it, in a row or not (amended 2026-12-23: it said that
  the Warnings count the records too); the overview states, for each
  output of EvtxECmd and RECmd, whether the date window was applied,
  applied with the margin, or not applied (amended 2026-12-28: it said
  so of every tool's).
- Where a tool's times are of unknown zone, the date window narrows its
  rows only to the date window widened by 12 hours before its start and 14
  hours after its end, not exactly.
- A tool may run with no date filter of its own until what its filter
  compares is known, so a run with a date window may take as long as
  one without; its tool output is then not narrowed by date. Joining the
  records and making the rows takes as long as without one (added
  2026-12-27).
- Neither the margin nor any other option catches a wrong clock on the
  examined host.
- The date window narrows what a run covers, and says so; it is not a
  mode unsuitable for evidence, and no confirmation is asked.
