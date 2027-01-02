# The analyser

The language of noctuary, the analyser, in its 2.x releases: one
Windows host's triage collection in, the Eric Zimmerman command-line
tools run over it, and a timeline of what happened on the host out.
Each release brings a part of it: the README says what the current one
reads and writes. A definition says what a term is; what the analyser
does with it is in `docs/adr/`.

Terms marked *(knowledge base)* belong to the domain of the curated
artefact knowledge base the analyser takes its knowledge from (not
public): the word and its meaning are that knowledge base's, given here
in the analyser's words. Where the analyser uses such a word for
something of its own that differs, the entry says how. Terms marked
*(provisional)* belong to that domain too, but the knowledge base has
not given its word yet; until it does, the word shown is the
analyser's own.

## Language

### Actions and records

**Action** *(knowledge base)*:
One occurrence of something that happened on a host, at the level an
analyst writes it up, such as a program running or an account logging
on. The knowledge base holds kinds of action, never an action; one row
of the timeline stands for one action.
_Avoid_: analyst-level event, event (for this)

**Activity** *(knowledge base)*:
A kind of action, never one occurrence of it: simple or composite.

**Simple activity** *(knowledge base)*:
A kind of action one row shows: one action on one host, shown by kinds
of record all written on that host (its traces).

**Composite activity** *(knowledge base)*:
Simple activities in order, each under a label of its own (a step), on
one host or across hosts, which no single record shows, such as a
logon session or a remote desktop session. Its anchor is the step
whose action dates it.

**Broader** and **narrower** *(knowledge base)*:
Of two activities: the broader is one every occurrence of the narrower
also is (an account logged on; an account logged on by remote desktop).
Nothing passes from the broader to the narrower, and a record that
matches the traces of both shows the narrower.
_Avoid_: general action, specific action

**Record** *(knowledge base)*:
One entry an artefact holds that a parser reads on its own, such as an
event record, an MFT file record, a registry key or value, a database
row or a log line.
_Avoid_: event ID (for a record), entry, item

**Event** and **event record** *(knowledge base)*:
An event of a Windows event log, named by its provider and event ID: a
kind of record, never an action or a row. One record of it is an event
record.

**Kind of record** *(knowledge base)*:
The records of one entity (an event, a registry key or value, a file, a
table, a stream) that tests on their fields select, such as a 4624 of
logon type 10. A value that would change what the action is makes
another kind of record, never a varying descriptor. A kind of record
shows a kind of action.

**Artefact** *(knowledge base)*:
A named set of files a collector takes as one thing, such as the event
logs or Prefetch. A record's artefact is the one whose files hold it.
_Avoid_: artifact (except in other parties' names)

**Trace** *(knowledge base)*:
A kind of record as it shows one simple activity: foundational or
complementary, which side of the action the host it is written on is,
the fields it gives, the field that dates the action, and whether it
is always written.

**Foundational** *(knowledge base)*:
Said of a trace that shows the action alone, or that is a member of one
or more of the action's foundational sets.

**Foundational set** *(knowledge base)*:
Two or more traces of a simple activity that together show the action
while no smaller part of them does. Each member is foundational,
though not enough alone.

**Complementary** *(knowledge base)*:
Said of a trace that adds to an action other records show, and that is
in none of its foundational sets: it never shows an action.

**The action's records** *(knowledge base)*:
The records an action rests on, foundational and complementary.
_Avoid_: sources, proof, evidence (for these)

**Occurrence** *(knowledge base)*:
Of a simple activity, the records one action wrote: a seed and the
records its grouping joins tie to it, each record in at most one
occurrence. Of a composite activity, its anchor step's occurrence and
the step occurrences its pairing joins tie to it. The analyser builds
occurrences from records by the knowledge base's rules.

**Seed** *(knowledge base)*:
The record an occurrence of a simple activity grows from: a record of
the first trace, in the activity's seed order, that the occurrence
holds. The other records join to it.

**Occurrence key** *(knowledge base)*:
Of a composite activity, the field of its anchor step's records each
value of which starts an occurrence of its own (one logon, two logon
IDs, two logon sessions).

**Shown occurrence** *(knowledge base)*:
An occurrence holding a foundational record that shows the action
alone, or every member of a foundational set. Only shown occurrences
are counted or paired.

**Record identity** *(knowledge base)*:
Two records with equal values in the fields the knowledge base names,
within what it says (one log file, one hive's two readings), are one
record read twice, never two actions.
_Avoid_: duplicate (for this)

**Written at** *(knowledge base)*:
Said of a trace whose records are written at a later action's
occurrence rather than at their own, such as those written at the next
start after a crash. Such an occurrence has no own time and is placed
just before the occurrence it is written at.

**Given values** *(knowledge base)*:
The values a record gives its action, from the fields its trace names.
Which of them matter on the action's row, and in what order, is the
activity's detail: a rank for each value, the fields that carry it,
and the conditions under which that order holds.
_Avoid_: key values

**Tells apart** *(knowledge base)*:
Of a simple activity, the fields whose values differ between two of its
occurrences, read from the traces named; none where nothing in them
does.

**Descriptor** *(knowledge base; the analyser's differs)*:
In the knowledge base, an activity's label: the phrase for the kind of
action, the same whichever foundational set shows an occurrence, naming
no value a record gives. The analyser's Descriptor, the timeline
column, is the short phrase that says what one action was, written for
its kind of action and filled from the row values; an indicator match
expands it, by an addition in brackets at its end, with what it
matched, such as the indicator's behaviour or the name matched, as a
sign of that behaviour, never as proof; it never replaces it.
_Avoid_: Map/Tag, tag, label (for the analyser's), description, event
name

**Details**:
The row values an analyst needs to read the action, each value once,
in the order of the activity's detail, each under a label in an
analyst's words; also the timeline column that holds them. A long value is
there by its length and its value file alone.
_Avoid_: payload, fields, key values

**Value file**:
The text file in the run folder's `values\` that holds one long value of
Details whole, as the tool wrote it out. A long value is one over 1,000
characters.
_Avoid_: attachment, extract, dump

**Row values**:
A row's values, taken once from the given values of its records when
they are joined, deduplicated and cleaned up, each still known by the
field and kind of record it came from. Every later step reads them,
never the records again.
_Avoid_: compiled values (compiled is said of the C# helpers)

**Row**:
On its own, always a timeline row. It stands for one action, whether
one record shows it or several, from one artefact or more. What Windows
writes as part of the action stands on its row (**Record taken in**). Refused
logons that follow one another, alike in what ADR 0011 names, are one
action there, with two rows: so many attempts over a period. So are the
routine actions ADR 0011 names, such as the network logons of another host's
computer account, where they follow one another alike in everything but the
time. One kind of
row stands for no action: a file recorded in Amcache, or the files of one folder that
Windows recorded there at once, which shows that a program's file was
there and not that it ran (ADR 0012). An action with two ends can have two
rows, and is counted once (**First row** and **last row**).

**First row** and **last row**:
The two timeline rows of one action that went on over a time: the one at its
start and the one at its end. They differ in time and Descriptor alone. Which
kinds of action have them is in ADR 0012.
_Avoid_: start event, end event, pair (for the action), duplicate

**Source** (the column):
The timeline's last column: a quick reference to the artefacts an
action rests on, as one analyst tells another where it was found, each
by a source reference.
_Avoid_: proof, evidence, origin, provenance, citation

**Source reference**:
One entry in Source: an artefact's file, by its name where that name is
unique in the input and the file sits in its usual place, else by its
source path; a file with no source path (a loose file, a collection
entry with no manifest row) by its name alone; with, in brackets, the
event ID, table or key its records come from where the file holds more
than one, such as `Security.evtx [4624]`. It does not locate a record.

**Record locator**:
Where one record a row rests on sits in the kept tool output: the
output file and the record's line, row or item. Given only in the JSON
Lines form of the analyser's outputs.
_Avoid_: source reference (for this), citation

**Source path**:
The path a file had on the examined host, as the collection records
it. A loose file has none known.
_Avoid_: logical path, original path, source (alone)

**Usual place** *(knowledge base)*:
Where a file of an artefact sits on a host by default: where its maker
writes it with no setting changed, on a given release. A place that is
not usual is configured, a backup copy, inside a previous installation,
an older release's layout, or anywhere a user or a program puts it.

**Join** *(knowledge base)*:
How records tie to occurrences: a grouping join ties records of one
action into one occurrence; a pairing join ties occurrences of two
steps of a composite activity, never records. To join is to put
records together by one; the analyser joins the records of one action
into one row.
_Avoid_: correlation, merge, combine, aggregate

**Window** *(knowledge base)*:
The most seconds a join's two records' times can be apart, with what
it rests on. Where none is stated, a join by time or by shared values
is incomplete, never unlimited; a join by an identifier is bounded by
the identifier itself.
_Avoid_: time limit; window (alone, for the analyser's spans: active
window, date window)

**Identifier** *(knowledge base)*:
What a field's value identifies, such as a logon session, a process or
an address, which a join by identifier compares.
_Avoid_: connector

**Equal under** *(knowledge base)*:
Of an identifier: two of its values that a named comparison (host name
forms, hexadecimal case) holds equal identify the same thing.

**Mismatch** *(knowledge base)*:
Of a join: what it means when the two sides' values differ, where a
source or a run says so; not stated where nothing does.

**Within one logon session** *(knowledge base)*:
A join's constraint: both records fall inside one logon session on
their host, from its logon to its end.

**Own time** *(knowledge base)*:
Of a simple activity, which of its records' times dates the action when
several are found, in order of preference; otherwise its seed's
trace's time; none where that time is not held.

**Written time** *(knowledge base)*:
Of an occurrence, the earliest time its records were written, which
places it in order; as against its own time, which dates the action.

**Record-written time** and **action time** *(knowledge base)*:
What a time marks: when the record was written, or when the action
happened, started or ended.
_Avoid_: the record's own time, the action's time

**Join rule**:
The analyser's rule, written from what the knowledge base holds of how
records belong together, saying which records make one action's row.
What it states (the values two records must share, their order, their
window, each record's role) is the knowledge base's; the analyser
decides only how a rule is written down and applied.

**Cross-reference** *(knowledge base)*:
A tie, by an identifier or shared values, from an action to a record of
another action whose values it takes without that record becoming one
of its records, such as a process start's parent or the account behind
a logon ID. The record cross-referenced keeps its own row.
_Avoid_: link, join (for this), reference, lookup

**Record taken in**:
A record that Windows writes as part of another act, such as the network
logon before a Remote Desktop logon, and that stands on that act's row
instead of having one. Unlike a cross-reference it has no row of its own;
unlike the act's own records it dates nothing but the end of a Remote
Desktop connection, of a logon session or of a process, and what was done
to a new account as it was made, and it names the account only where they
name none,
as in the start of a PowerShell engine.
_Avoid_: merged, folded, absorbed record

**Role of a field** *(knowledge base)*:
Whose value a field holds in its event's action: the party it names
(an account, a group, a logon session, a remote desktop session, a
host, a process), as which side (acting, acted-on, source,
destination, linked, runs-as), and in which form (a name, a domain, a
SID, a logon ID, an address and others). A field may have several; a
field whose values name no party has none.

**Acting** and **acted-on** *(knowledge base)*:
Of a field's role: the party that did the action, and the party it was
done to. A host's side is source or destination instead.
_Avoid_: subject, target

**Special value** *(knowledge base)*:
A value a field holds that is acted on as written in practice: one
that holds nothing (a dash, an empty value, a null GUID), or one that
names the host the record is written on (a loopback address, the
host's own name), so the action does not cross hosts.

**Tool output** *(knowledge base)*:
What a tool writes for one run, in its own form, before the analyser
transforms it: all of it, one format or one column. Within the
analyser, the one form it reads from each tool (ADR 0010), a working
file for its own outputs. Nothing the analyser writes itself is tool
output, nor is a tool's console-log file.
_Avoid_: native output, full native output, raw output, EZ output

**Noise** *(knowledge base)*:
What, under a condition the knowledge base states, is routine or benign
activity rather than anything an analyst needs; never "safe to drop"
in general: what the analyser drops is its own rule's doing.
_Avoid_: benign (as a term of its own), normal, whitelisted, false
positive

**Indicator** *(knowledge base)*:
A condition on one row's values that a source holds as a sign of bad
behaviour, as STIX, ATT&CK and Sigma use the word: never proof that the
behaviour happened, never an action, and never a value that goes stale,
such as a hash, an address or a domain. Its behaviour, techniques and
criticality are the knowledge base's statements on it.
_Avoid_: IoC, detection, alert, rule (for this)

**Indicator match** *(knowledge base)*:
A row's match on an indicator, or on a case indicator: matched, not
matched, or unknown where a test reads a value the row's record does not
hold, or cannot be told for another reason. It applies only to a row
holding a record of a kind the indicator tests, or, for one that a
started program's path alone can meet, a Prefetch, BAM, UserAssist,
RecentApps or SRUM record of a path, or, for one that its command line can meet, a
Windows PowerShell 400 that gives the line, or, for one that either can meet, a
command typed in the Run box, on which it is matched or unknown. It is no match
where a **Known ordinary form** of that indicator holds on the row. Never a
verdict that an action was malicious.
_Avoid_: known-bad, hit, detection, alert, finding

**Known ordinary form**:
A program told by its whole path, in a folder that a standard user cannot
write to, or an act told by its record's own values, that a named indicator
matches and that the knowledge base holds as ordinary. It takes that indicator's match off the row, and no other; it
is no **Noise rule**, and drops nothing.
_Avoid_: exception, allowlist, false positive

**Criticality** *(knowledge base; the analyser's rules added)*:
How far a match, or a simple activity alone, calls for an analyst's
review, on Sigma's five levels: informational, low, medium, high and
critical. The knowledge base states it on an indicator and on a simple
activity, for some by host role, never on a kind of record or a
composite activity; where neither a row's action nor a match has one,
its criticality is not stated, never informational. The analyser's own
rules: a row's criticality is the highest of its action's own level and
those of its matches, a case indicator's is critical, and "not stated"
sorts after every level.
_Avoid_: priority, severity, confidence, score, tell scale

**Strength** *(knowledge base)*:
Of an ATT&CK technique's tie to a record or an action: how far it shows
the technique, ranked by whether the tie shows it by itself. A tie with
no strength is not judged, never the weakest.

**Tactic an action serves** *(knowledge base)*:
Of the ATT&CK tactics a technique sits under, the one a recorded action
shown by that technique is for (a service set to start with Windows
serves Persistence; a scheduled task with nothing that recurs,
Execution). It can hang on the record's values. ATT&CK never says which;
where the record does not tell, it is none (noctuary shows `not told`),
and where nothing is held, or no answer takes the value, not stated.

**Certainty** *(knowledge base)*:
How firmly a claim of the knowledge base is established, read from its
grade, how it was derived and how far it reaches.
_Avoid_: confidence

**Evidence** *(knowledge base; the analyser's differs)*:
In the knowledge base, what a claim rests on: a statement's citations.
The analyser also uses the word in its forensic sense, for the data
taken from a host that an analyst is given; a collection is that data,
and the records an action rests on are the action's records.

**Known reason** *(knowledge base)*:
An operating-system or configuration reason, held in the knowledge
base, why an artefact or a kind of record is not on a host: not on that
release or edition, off by default, not configured, not installed.
Never usage.

**The knowledge base**:
How the analyser's text names the curated artefact knowledge base it
takes its knowledge from; at first mention in public text, "a curated
artefact knowledge base, not public".

**Unreviewed test**:
A test the analyser's project ran, on another party's tool or over the
records of real hosts, and sent to
the knowledge base, with its input, output and process, on which the
knowledge base has not yet decided.
_Avoid_: finding

**Browse** *(provisional)*:
The folders that one user opened or left at one place, a drive, a host, a site,
a device or another user's profile, with no pause over 5 minutes between two of
them, as ShellBags has them: one row.

**Connection of a USB disk** *(provisional)*:
The time from a USB disk's coming to its going, as the records have it: one
action. It is the first on record where they hold the disk's first installation too.
_Avoid_: session, mount, insertion

### Inputs

**Input**:
What the analyst gives a run as evidence: one path, and what it brings
with it. Case indicators are given beside it.

**Case indicator**:
A literal value the analyst gives a run for one case, such as a file
name, an address or an account, matched against the values of the
run's rows before any noise rule drops one, against the programs of the
programs output, the items of the files output and the autostart entries. The
knowledge base keeps
the word and never holds one.
_Avoid_: IoC

**Collection** *(knowledge base; the analyser's reaches wider)*:
In the knowledge base, what a collector took from one host in one run.
The analyser also calls a mounted image's Windows disk volume a
collection: one host's artefacts in a recognised form, however packed.
_Avoid_: source, source folder, dataset, case

**Form**:
The layout a collection is in: a collector's (latro's, Velociraptor's,
KAPE's) or a plain Windows layout. Zipped, split or extracted is how a
collector's output is packed, not a form.
_Avoid_: kind, type, input form

**Loose fallback**:
How the analyser reads an input in which it recognises no collection:
each file by its name alone (an event log by its `.evtx` ending, a hive
and its transaction logs by the names Windows gives them), with no
collector's record behind it. A renamed hive is not read.
_Avoid_: fallback (alone), folder mode

**Loose file**:
A file given outside any collection, or beside one. Its host is the
analyst's placement, and its source path is not known.
_Avoid_: associated file, companion file

**Duplicate**:
A file KAPE left out because it had stored one of the same SHA-1
already; the analyser reads it from that one.
_Avoid_: copy

**Transfer wrapper**:
Compression around one file, added to move it, such as a `.gz` around
a downloaded file. It is neither a form nor a way of packing a
collection.
_Avoid_: archive, container

**Split zip**:
One collection's zip delivered as numbered zip parts (`.zip.001`,
`.zip.002`, ...).
_Avoid_: split set, segments, joined zip

**Zip part** *(knowledge base)*:
One numbered file of a zip split across several. A disk volume is
always called a disk volume.
_Avoid_: volume, part (alone)

**Extracted collection**:
A collection's zip unpacked into a folder before the run.
_Avoid_: extracted folder

**Collection root** *(knowledge base)*:
The top folder of a collection, zipped or extracted, where the
collector's own records sit.

**Drive folder** *(knowledge base)*:
A folder below the collection root that stands for one of the host's
drives (latro's and KAPE's: the drive letter as the first folder).

**Mounted image**:
A disk image the analyst has mounted, given at the root of its Windows
disk volume.
_Avoid_: volume root, image root

**Manifest** *(knowledge base)*:
A collection's own list of the files it took or set out to take, and
what happened to each, such as latro's `collection.csv`, or KAPE's copy log
and skip log together.

**Collector's log** *(knowledge base)*:
A collector's own log of its run, such as latro's `.log`, with its
reference hashes where it printed them.
_Avoid_: companion log, the log (alone), the collector's run log

**Outcome** *(knowledge base)*:
A manifest's word for what happened to one file: the collector's own
words, kept as written.
_Avoid_: status, result (for this)

**Uncollected file** *(knowledge base)*:
A file a manifest names that the collector wrote no copy of.
_Avoid_: collection gap, gap (alone), missing file

**Cut file** *(knowledge base)*:
A file whose copy was stopped before its end: the collection holds the
file's beginning, and nothing is said of the rest. Not the ranges a
copy by ranges leaves out because they hold no data, nor an uncollected
file; a copy by ranges can itself be cut.
_Avoid_: truncated file, partial file

### Intake

**Intake**:
The analyser's checking of what it was given against the collector's
own records, before anything from it is analysed.

**Reference hash**:
A SHA-256 the collector recorded outside the files it describes, such
as its log's line for a zip or, in latro's log, for each zip part. A
Velociraptor collector's log gives one for the whole zip, split or not.
A manifest's per-file hashes are not reference hashes.
_Avoid_: source hash, expected hash, known-good hash

**Verified**:
Said of a collection that matches its reference hash at intake: a zip,
or a collection whose collector's own records hold a reference hash
for it. A split zip of latro's is verified only when every zip part is;
one of Velociraptor's when its zip parts, read in order as one zip,
match the one reference hash its log gives.

**Unverified**:
Said of a collection or loose file that no reference hash vouches for
at intake, always with its reason: no reference hash (a zip without
one, loose files, a split zip of latro's with a zip part lacking one,
an extracted collection, whatever per-file hashes it holds inside it),
not verified by the analyser (a mounted image), the collector's records
not held (where what a collector's own records hold is a knowledge gap),
or intake not checked (skipped at the analyst's request).

**Check**:
One named thing a run establishes, with a status of its own.
_Avoid_: test

**Fails the check**:
Said of what disagrees with the record it is compared against: a zip, a
split zip of Velociraptor's taken as one zip, or a zip part of latro's
against its reference hash, a split zip of latro's against the zip
parts its log lists (Velociraptor's log lists none), an entry of a zip
with no reference hash against its CRC-32.

**Not passed**:
Said of a check that could not establish what it checks, whatever the
reason. It is never a pass.

**Processing**:
The second of the two checks a run's verdict rests on, after intake:
that everything the run read went through its tool and into the
outputs without error, the records each event log holds read by its
tool, no damage reported in a hive, each tool's output read, every
event record, every run time of a Prefetch file, every value of BAM,
of UserAssist, of RunMRU and of the keys of what a user opened, chose,
typed or searched for, every entry of RecentApps, of Amcache, the
ShimCache, MUICache and RecentFileCache, and every row of SRUM's
application resource use and network use accounted for, and the
outputs written. It says nothing of what the collection holds.

**Tied**:
Said of the collector's log: latro's belongs to the zip or zip parts its
hash lines name; Velociraptor's, whose hash line names no file, to the
zip or split zip of its own name in its folder (`.log` for `.zip`), so
that renaming either unties them. A log that names no hash is not tied.

### Times

**Tool reading**:
A time or value a row carries under a tool's own column name, word for
word and named as that tool's, because what the column holds is not
yet known. No meaning is claimed for it.
_Avoid_: reading (alone), raw value, observation

**Time label**:
The tool and output column a row's time was read from, word for word,
such as "EvtxECmd TimeCreated". It claims nothing about what the time
marks.

**Row time**:
The time a row is sorted by.

**Zone basis**:
What a time's zone rests on: UTC as the knowledge base states it, UTC
by the analyser's own test not yet reviewed, host local time or the
analysis machine's local time as the knowledge base states it, or
unknown zone.

**Unknown zone**:
Said of a time whose zone is not established.
_Avoid_: unknown time zone

**Host local time**:
A time given in the examined host's own zone.
_Avoid_: local time (alone)

**Date window**:
The optional start and end, in UTC, that an analyst sets for a run,
limiting the run to the actions between them: a moment by its row time,
an action that goes on over a time by any part of it. A time not known
to be UTC is taken to be between them where it could be in some zone
from UTC-12:00 to UTC+14:00.
_Avoid_: date range, time window, window (alone)

### Knowledge a release carries

**Knowledge snapshot**:
Everything the analyser takes from the knowledge base for one
release, at one point in time: each item in the analyser's own words,
with the knowledge base's answer on it and that answer's certainty, or
with the analyser's own unreviewed test it rests on, and each needed
item the knowledge base does not hold. It stays with the project; the
release's code carries what it relies on.
_Avoid_: knowledge cache, export

**Knowledge file**:
The file beside the script, `noctuary-knowledge.ps1`, that holds its
knowledge tables: what events mean, and how they are joined, named, rated
and dropped as noise. It holds literals and comments alone.
_Avoid_: data file, knowledge module

**Rules file**:
The file of data beside the script, `noctuary-rules.json`: the
indicators, and the detection rules most of them were converted from. It
is read as data and never run.
_Avoid_: signatures, rule pack

**File list**:
The file beside the script, `noctuary-files.sha256`, that names each file
a run reads of its own, the script among them, with its SHA-256. It is
made when the files are put together, and a run stops where a file it
names is missing or is another.
_Avoid_: manifest, checksum file

**Point in time**:
The revision of the knowledge base a knowledge snapshot was taken at.
A run names it.
_Avoid_: knowledge version

### What a run cannot say

**Caveat**:
The analyser's own wording on a row, naming something the row rests on
that is not settled, such as a time whose zone is not known to be UTC,
a test of the analyser's own not yet reviewed, a descriptor resting on
knowledge whose certainty is not settled, a file whose collector's
outcome is incomplete or size changed, records that may repeat another
file's, a join that is not settled, another side's address that the
examined host itself held at some time, a field the row's record
left out that indicators read, one caveat for the field however many
indicators it left untested, or another reason an indicator could not be
told. 2.0.0 puts none on a row for its descriptor's knowledge or for the
collector's outcome; those two are for a later release.
_Avoid_: warning, note, marker

**Not determined**:
What the analyser writes where it cannot establish a value, always
with its reason: the knowledge it needs is not held, what would show
it was found but not read or was unreadable, or the input does not
show it. It is never a guess and never left empty. A descriptor for
which the knowledge base has no phrase yet, or one that does not say
what the row's record shows, has one of the analyser's own until it
does. A side of an action that crosses hosts is shown as `?` instead, its
reason in the row's caveats.

**Knowledge gap**:
Knowledge a release's design needs that was not held when the release
was built. A release names each one it has.
_Avoid_: gap (alone)

### Scope and what a run finds

**In scope**:
Said of an artefact in the overlap of latro's artefact scope (what it
collects and what it cannot) and what the Eric Zimmerman command-line
tools fuligin installs read: the scope of the 2.x releases as a whole.
What one release reads is "read by this release"; what one run needs,
"needed by the run".
_Avoid_: coverage, supported

**Found**:
Said of an in-scope artefact in the input, in the collection given or
among the loose files read with it. It says nothing of whether it was
read or what it held.
_Avoid_: present, available, collected, parsed

**Not in the input**:
Said of an artefact the release reads with nothing of it in the input.
It says nothing of the examined host or of how the collection was
made.
_Avoid_: missing, absent, not found, gap

**Not read**:
Said of a file or folder in the input whose records the run does not
take in, always with its reason: given to no tool, its tool gone
without at the analyst's request, or its tool's output not taken in.
_Avoid_: empty, skipped, ignored

**Unreadable**:
Said of a found file that the analyser or its tool could not read.

**Unaccounted for**:
Said of something in the input that nothing accounts for.

### Filtering

**Filter**:
What limits a tool's run to what the timeline needs (the event set,
keys, paths, the date window), whether the tool applies it during its
run or the analyser after it.
_Avoid_: selection, scope

**Filtered out**:
What a filter leaves out.

**Event set**:
The events, each by its channel, provider and ID, whose records a
release can make rows from.

**Noise rule**:
The analyser's rule that keeps one known ordinary form of an action off
the timeline, told by its record's values and, where these do not settle
it, by its context: a record beside it, a value most such records share,
a dropped logon it belongs to, the dropped start of its PowerShell engine,
the file a service is set to run, a service's first start since Windows
started, how long a service ran, a program's place in the host's own Windows
folder, or, for a scheduled task's run, the host's release, the task's last
change and any request to stop the run. Written from a condition the knowledge base holds or from an unreviewed
test, never on an account alone.

**Drop**:
What a noise rule keeps off the timeline.
_Avoid_: filtered out (for this), removed

### Accounts and hosts

**Logon session** *(knowledge base)*:
The span of one logon of one account on one host, from its logon to
its end: a composite activity.
_Avoid_: session (alone)

**Account** *(knowledge base)*:
A security principal (an account, a group or another principal), local
or domain, as a host's records name it. It is never the account the
analyser runs as.
_Avoid_: user

**Lock**, **unlock**, **sleep**, **resume** and **hibernation**
*(knowledge base)*:
A session locked and unlocked; the host entering sleep or hibernation
and resuming from it: simple activities, each with its traces.

**Boot** *(knowledge base)*:
The span from one start of the operating system to its next shutdown,
restart or crash. A fast-startup shutdown and start, and a hibernation
and its resume, lie inside one boot: the kernel is not started again.

**Per-user service** *(provisional)*:
A service that Windows makes for a user at a logon, from a template, and
deletes at the logoff. Its key name is the template's, `_` and hexadecimal
digits.

**Running period** *(knowledge base)*:
A span in which the host was running, from a boot, a resume or a start
from fast startup to the next sleep, hibernation, fast-startup
shutdown, shutdown, restart or crash. Between running periods it was
asleep, hibernated or off.
_Avoid_: power period, uptime, session

**Active window**:
A span in which one account on the examined host is taken as able to
act: inside a logon session, outside any lock, sleep or hibernation.
The analyser builds its active windows from the knowledge base's
activities that make a session active or inactive and that start and
stop the host; the knowledge base holds no active window itself. The
accounts of Windows itself, such as SYSTEM, and accounts known to be a
computer's have none.
_Avoid_: window (alone), session

**Attribution**:
The account or accounts a row's action is put down to, as an analyst
would, with its attribution basis. It is always about accounts, never a
host or a threat actor.
_Avoid_: potential attribution, actor attribution, temporal correlation

**Definitive attribution**:
Attribution where the row's own records name the account, or a
cross-reference the knowledge base holds leads to a record that names
it, or a **Record taken in** names it where they do not. It holds
wherever the account acted from, but never for a row timed only by a
tool's column with no established meaning. A logon, and a
logon session reconnected, disconnected, switched away from or back to,
or ended, is the session's own account's, never that of the account
that requested it; a use that SRUM counts is that of the account it
names, where that is a user's, bar some of Windows' own programs (ADR
0011); a finished installation is that of the account in the header of the
installer's record, where that is a user's, and a WinRM client's session or
failed request that of the account its program ran as, by the record's header,
where that is a user's; a process's exit whose start is not
recorded is that of the account its record names, whatever that account's part
there; any other action is that of the account in a field the knowledge base
gives the acting role on that record, bar an account's lockout whose record names
one of Windows' own accounts, which is nobody's, and a scheduled task's run: it is
that of the account that created or last changed the task, never of one that the run's
own records name, such as the one that asked for it to be stopped (where only
a 140 shows the change, most likely that of the account it names, and only if the task's
next run was as another one: ADR 0011); and a
service's start: it is that of the account that installed the service, where a
record of the installation is tied to the start. A program's start that a task
or the service manager made is attributed as that run or start is, and so is
what it starts itself in the same logon session, in a `taskhostw.exe` only
until another task has run in it. A start whose record names two
accounts is that of the person who had it run as the other, by that record, the
logon's or the parent's; one that Sysmon alone recorded, that of its parent's
account (ADR 0011). A role held
only under a condition counts where the records show the condition met.
The account a failed logon tried is not its attribution. It names the
account the records name, not the person at the keyboard.

**Attribution by active window**:
Attribution where no record names the account of an action made on the
examined host, so the row names every account with an active window
containing its time.
It says who could have acted, not who did; the row says which accounts only a
network logon, or only credentials given for a program, shows active then. For a scheduled task's run
or a program's start by a task,
the time taken is that of the task's creation or last change. A
service's start or stop, a driver's load, and the other kinds of action
ADR 0011 lists as not determined where no record names who acted are
never attributed this way, nor is a row, bar a scheduled task's run, whose
records name Windows' own
accounts alone. Nor is a start by Prefetch alone of LogonUI.exe,
MpCmdRun.exe or WmiPrvSE.exe, Windows' own files by their paths. A value
of BAM's on the row leaves only the active windows of the account it names.

**Attribution basis**:
What a row's attribution rests on: definitive, most likely, by active window,
or not determined.

**Accounts output**:
The analyser's output of the accounts that had active windows on the
examined host, with those active windows, and of the host's running
periods.

**Examined host**:
The one Windows machine whose artefacts a run reads.
_Avoid_: analysed host, target, endpoint, machine (alone)

**Crossing action** *(knowledge base)*:
An action that involves another host besides the one whose records show
it; the role of the traces written on each host says which side it is.

**Source host** and **destination host** *(knowledge base)*:
The host an action that crosses hosts starts from, and the one it
reaches.
_Avoid_: SRC, DEST, origin, client, server, target, peer, other end

**Remote host** *(knowledge base)*:
Of a logon session, the host at its other end, seen from the host it is
on: its source host, named by its logon's host fields.

**Intermediary** and **last hop** *(knowledge base)*:
A host an action that crosses hosts passes through between its source
and its destination, such as a Remote Desktop Gateway, a relay or a
jump host.

**Analysis machine**:
The Windows machine a run executes on, where the tools are installed.
It is never the examined host.
_Avoid_: workstation, analysis host

**Host basis**:
What the examined host's name rests on: a SYSTEM hive inside the
collection, one beside it, one among loose files in an input with no
collection, the collector's log tied by hash, or the zip's or folder's
name; for other loose files, the analyst's placement; otherwise not
determined. A SYSTEM hive and, from 2.2.0, latro's log are taken, and
with neither it is not determined; the others are for a later release.
_Avoid_: host source

**Host role** *(provisional)*:
The kind of machine the examined host is in its network, such as a
workstation, a member server or a domain controller.
_Avoid_: server type, machine role

**Host facts**:
What a run establishes about the examined host, such as its name, its
Windows release, its time zone, its host role, the domain and the tenant
it belongs to, its enrolment in device management, and the IP and MAC
addresses last recorded for it, each with what it rests on.
The display shows them in short, without that.
_Avoid_: host profile, target info

**Day with a logon** *(provisional)*:
A UTC day on which an account logged on, unlocked or reconnected at the
examined host's console or over Remote Desktop, as its Security log
shows. Counted by account over the last 30 days of the input, whatever
the date window. It does not show that a person sat there.
_Avoid_: active day, day of use, interactive logon day

### Runs

**Prompted run**:
A run given no parameter bar the ones that only choose how its output
looks; it asks the analyst for its input and its date window.
_Avoid_: interactive run, interactive mode

**Unprompted run**:
A run given any parameter bar the ones that only choose how its output
looks; it never asks the analyst anything, and needs its input given.
_Avoid_: unattended run, command-line run, batch mode

**Display**:
The full-screen view a run shows from its first question to its last
frame, where someone can see its console and the console takes VT
sequences: its questions, its settings, its progress, what the
collection holds, the examined host and who uses it, its warnings and
failures, its counts and its result block. It never shows rows.
_Avoid_: dashboard, live view, TUI, interactive mode

**Last frame**:
What the display shows once the run is over, stopped runs included: what
the result block says and the counts, with as much of the rest as the
window has room for. It stays until the analyst leaves it.
_Avoid_: end screen, final screen, summary

**Line mode**:
The run's output as lines that scroll (its questions, step lines,
Warnings, counts and result block), used where the display is not:
where nobody can see its console or its input or output is redirected,
without VT, or when asked for.
_Avoid_: plain mode, fallback, text mode

**Refusal**:
The analyser declining a run before any analysis, because of how it
was called or of the input given (what it holds, or where it is): a
usage error. A refused run's verdict is STOPPED.
_Avoid_: rejection

**Tools folder**:
A folder holding the Eric Zimmerman tools as Get-ZimmermanTools lays
them out, or each in a folder one or two levels down, given for a run
in place of looking the tools up.

**Output form**:
The shape of one tool output that the analyser reads: a CSV's header,
or the keys of a JSON record, as tested. An output in a form not
tested is not read. It is never a collection's form.
_Avoid_: output version, format (alone)

**Tool judgement** *(provisional)*:
What one tool shows of one file, or of a dirty hive's two readings
together: what failed, what it read in part, what is worth a note, and
the words a PASS of it rests on. A file's outcome is made of the
judgements of all its tools.
_Avoid_: tool result, tool verdict

**Dirty hive** *(knowledge base)*:
A registry hive whose transaction logs hold data not yet written into
its primary file.

**Replay** *(knowledge base)*:
A tool's applying a hive's transaction-log entries to its primary
file's data, in memory or into a copy.

**Replayed reading** *(knowledge base)*:
A dirty hive read after a tool replayed its transaction logs. It says
nothing of whether every entry the hive needed was applied; which logs
were is what the tool's output says, where it says it. A clean hive has
one reading, and neither this term nor unreplayed reading applies to
it.
_Avoid_: recovered, replayed (alone)

**Unreplayed reading** *(knowledge base)*:
A dirty hive's primary file read as it is, no log entry applied, its
logs missing or skipped by an option. Two readings of one hive in one
run are its replayed and unreplayed readings.
_Avoid_: clean, raw, unreplayed (alone)

### Outputs

**Output parent**:
The folder a run creates its run folder in.
_Avoid_: output folder (for this)

**Timeline**:
The analyser's main output for one examined host: its actions, one row
each, in order of row time, each row naming last the artefacts its
records come from. It is never a super-timeline.
_Avoid_: super-timeline, merged timeline, unified timeline, report

**Programs output**:
The analyser's output of the programs that no row names, a line each,
from Amcache, the ShimCache, MUICache and RecentFileCache. They have no
place on the timeline: what names them gives no time of their own. Case
indicators and the indicators on a file's name alone are tested on them.
_Avoid_: program inventory, execution evidence

**Files output**:
The analyser's output of the files, folders and addresses that a record
names with no time of its own and no row names, a line for each item of a
user. They have no place on the timeline.
_Avoid_: opened files, browser history

**Autostart entry** *(provisional: the knowledge base has no word yet)*:
What makes Windows start a program by itself at one of its own starts, a
logon or a logoff: a value of the registry, or a file in a Startup folder.
Services and scheduled tasks do so too and are not called that here.
_Avoid_: persistence, ASEP, startup item

**Entry's start** *(provisional: the knowledge base has no word yet)*:
One start of an autostart entry by Windows' shell, as its log has it: the
record of its beginning and that of its end, which has the process ID of the
program, 0 where the program did not run. The log names no entry; which one it
was is the most likely by its key and its command.
_Avoid_: launch, trigger, execution

**Autostart entries output**:
The analyser's output of the autostart entries, a line each, whatever the
date window; those that a clean install of Windows has are in its noise
file. They have no place on the timeline there: a key's last write is not
when one of its entries was set.
_Avoid_: persistence output

**Overview**:
The analyser's output that sums up one run for the analyst: the host
facts, its rows counted, those with an indicator match and those at
each criticality level, the case indicators matched and not matched,
the detection rules matched, each with its author, the indicators that
could not be tested, the actions rated high by their own level, the
other hosts, the accounts, the DFIQ part from the release that brings
it, what the run
read, verified, could not read and does not know, and what its noise
rules dropped.
_Avoid_: summary, report

**Run folder**:
The folder one run creates for its outputs and records: the analyser's
outputs, its value files, the tool outputs, the filters it gave a tool, the
run log, the list of what was found and not read or, by the collector's
record, not collected, and a copy of the
case indicator file where one was given.
_Avoid_: output folder, results folder

**Noise file**:
The analyser's output of the rows its noise rules dropped, in the
timeline's columns, with one more, `Noise rule`, just before Source,
naming the rule that dropped each. Kept for checking; not read by
default.

**Accounts noise file**:
The analyser's output of the active windows of logon sessions whose
logon row a noise rule dropped, in the accounts output's columns, with
one more, `Noise rule`, just before Source, naming the rule. An active
window that a row's Attribution names is in the accounts output instead.

**Run log**:
The analyser's own plain-text log of one run, kept with its outputs.
_Avoid_: run record, the collector's log

**Working folder**:
The folder the analyser makes for one run, in the system's temporary
folder, to hold the zip or zip parts it unwraps from a `.gz`, the
evidence files it extracts from a zip for its tools
and the few it copies; removed at the end of the run. Only the run
folder is kept.
_Avoid_: temp folder, scratch folder

**Staging**:
Making an evidence file ready for a tool, with its source path recorded
against it where one is known: giving the tool the file where it is
(the usual case), extracting a zip's entry into the working folder
under its path and name in the zip, or, only where a tool cannot read
the file as stored, writing it there (a file the collector stored by
ranges, laid out with each range at its place, and, where it is a hive
or a transaction log, its hive and that hive's other logs with it; a
file KAPE left out as a duplicate, written under its own name from the
one stored; a
hive to be read without its transaction logs, or, with its other logs,
without one that could not be staged), where its tool would also read
what lies beside it (a Recycle Bin `$I` file), or where that is faster (an
extracted collection's event logs, where some are left out).

## Relationships

- An **Input** holds at most one **Collection**, and any number of
  **Loose files**; an input with no collection is read by the **Loose
  fallback**
- A **Collection** is in one **Form**
- An **Artefact** is held as one or more files; a **Record** comes from
  one **Artefact**
- A **Record** may show more than one **Action**, and is then in one
  row for each
- A **Kind of record** shows a kind of **Action** as a **Trace** of its
  **Activity**; an **Action**'s records include at least one
  **Foundational** record or a whole **Foundational set**, and any
  number of **Complementary** records
- An **Action** is one **Occurrence**, its records tied by **Joins**;
  it has one **Descriptor** and its **Details**; both, and every check
  on a row, are read from its **Row values**
- A **Collection** or **Loose file** is **Verified** or **Unverified**
  at **Intake**; only a **Reference hash** makes it verified
- A row has one **Row time**, with its **Time label** and **Zone
  basis**
- A row has one **Criticality**, the highest of its **Action**'s own
  level and those of its **Indicator matches**; a row matching a **Case
  indicator** has an indicator match and is critical
- An **Indicator** applies only to a row holding a record of a kind it
  tests; one that a started program's path alone can meet also to a row
  of Prefetch, BAM, UserAssist, RecentApps or SRUM records, and one that its
  command line can meet also to a PowerShell engine's start (Windows
  PowerShell 400); one that either can meet also to the commands of a Run box
  key (RunMRU)

## Flagged ambiguities

- "Associated file" (the collector's log and the files beside a
  collection, taken together) is no longer a term: the two are handled
  apart, and the collector's log is the collector's own record.
- "Source" names neither the input nor a collection: an input is what
  the analyst gives, and the records an action rests on are the
  action's records.
- A check that fails has one of three consequences: nothing is
  analysed and the verdict is FAIL (the hash of a zip, of a
  split zip of Velociraptor's or of a zip part of latro's), the input
  is refused and the verdict is STOPPED (a split zip not complete and
  in order; likewise two collections in one input), or one file is
  left unread and processing fails (an entry of a zip with no
  reference hash failing its CRC-32).
- STOPPED covers a run refused before it began as well as one cut off
  before its work was done; a hash mismatch is FAIL, never STOPPED.
- "Verified" and "unverified" are said only of what is given at intake,
  never of a tool or its output.
- "Basis" never stands alone: a zone basis, an attribution basis and a
  host basis are different things. "Time kind" is no longer a term: it
  named the time label, what a time marks and the zone basis at once.
- "Gap" never stands alone.
- What a filter leaves out is never a drop, and a feature taken out of
  the analyser is "removed", never dropped.
- The console header's Host and Account fields name the analysis
  machine and the account the run executes as; the timeline's Host
  column names the examined host, or the source host and destination
  host of an action that crosses hosts, and its Account column the
  accounts the action is attributed to.
- "Timeline" alone is the analyser's output; the Windows artefact is
  always "Windows Timeline".
- "Session" never stands alone: an active window is not a logon
  session, and a logon session may hold several active windows.
- "Window" alone is the knowledge base's limit on a join's times; the
  analyser's spans are active windows and its date window.
- "Workstation" is said only of a host role, never of the analysis
  machine.
- A criticality is not certainty: it says how far a row calls for
  review, never how firmly the knowledge behind it is established.
- "Finding" is not used in the analyser's outputs: a test of its own
  not yet reviewed is an unreviewed test.
- "Descriptor", "Collection" and "Evidence" are the knowledge base's
  words that the analyser uses for something of its own as well; each
  entry says how.
