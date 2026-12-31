---
status: accepted
date: 2026-11-21
---

# A collection is verified once, on input, and taken as one host

## Context and Problem Statement

This decision is for noctuary, the analyser, in its 2.x releases. Each
release brings a part of the design: the README says what the current
one reads and writes.

The analyser reads one host's triage collection a run: a collector's
zip or the zip parts of its split zip with the collector's log, an
extracted collection, a Velociraptor or KAPE collection, a mounted
image, or loose files. It runs Eric Zimmerman's tools over the files
they need: those on disk where they are, a zip's entries extracted into
a working folder of its own (amended 2026-12-12), and an extracted
collection's event logs copied there where some are left out (ADR 0004;
amended 2026-12-24), and its Recycle Bin `$I` files always, since RBCmd
would also list the deleted folder that lies beside one (amended
2026-12-30).

Two questions decide what intake costs and what an analyst can rely
on afterwards:

- How often the input is hashed: once, against the collector's own
  record, or again at every step (each file extracted, each file
  staged, before and after each tool), and whether the analyser hashes
  what no record vouches for.
- Which host the timeline's rows belong to, when the files given
  carry the host's name in different places, or not at all.

## Considered Options

Verification:

- Verify once, on input: the zip, or each zip part, against the
  SHA-256 the collector's log recorded; nothing beneath a verified zip
  hashed again.
- Hash each entry again as it is extracted and staged, against its
  manifest row, as well as the zip.
- Also check a verified zip's entry list against its manifest, each
  entry by its path and size.
- Hash, once as received, an input no reference hash vouches for (a
  zip without one, loose files), so the run records what it read.
- On a hash mismatch, analyse anyway, with the failed check at the head
  of the Warnings section, rather than stop.
- For an extracted collection, which nothing vouches for: check
  nothing, and report it unverified.
- For a zip with no reference hash: check each entry extracted against
  the CRC-32 the zip stores for it, or test the whole zip once, or
  check nothing (added 2026-12-12).
- For a file stored shorter than the size the collector recorded for it
  (added 2026-12-20): read it as any other; leave it unread; or read
  it and say that it is cut.
- For an upload stored by ranges, with an index of its ranges beside it
  (added 2026-12-21): read the stored bytes as the file; or lay the
  file out from its index before any tool reads it.
- For a file KAPE left out because it had stored the same content under
  another path (added 2026-12-28): name it as not collected; or read it from
  the file stored in its place.
- For a zip in Deflate64, which .NET Framework does not read (added
  2026-12-28): carry a decoder; or refuse it, saying to extract it.
- For a file whose own created and modified times on the host a row needs
  (added 2026-12-30): take those of the copy in the input; take the time a zip
  gives its entry; or take those the collector recorded, and none where it
  recorded none.

The host:

- Take everything given as one host unless something shows otherwise,
  the host's name from the best host basis present, a disagreement
  shown.
- Refuse the run when two host bases disagree.
- Mark every run through the loose fallback "one host assumed, not
  checked", whether or not anything disagrees.
- Let only a hive inside the collection set the host, a hive placed
  beside it counting as a cross-check alone.
- For a System log among loose files, whose place on the host is not
  known (added 2026-12-23): take none as the host's own, so that no boot
  and no active window is established; or take it as the files' one
  host's, and of several one.

## Decision Outcome

Chosen options: verify once, on input, because a zip whose SHA-256
matches the one the collector's log recorded is, at intake, the zip
that log describes (as far as the log itself can be trusted), and
hashing each extracted file again, or checking the entry list, adds
nothing about the zip's integrity (an examiner verifies an image once
and works from it): what either could still catch, the collector's
manifest disagreeing with its own zip or a fault in extraction, is not
looked for beyond what the run meets; hash an input only to compare it
with a hash the collector recorded, because the analyser verifies what
it was given and does not begin a chain of custody of its own; stop on a
mismatch, because the fix for a bad zip is to fetch it again, and
nothing inside it can vouch for it; read an extracted collection as
it is, unchecked, because a manifest in the same folder vouches for
nothing and comparing with it is a second read of the analyst's own
copy (amended 2026-12-12: its files were compared with the manifest as
they were read); check each entry extracted from a zip with no
reference hash against its CRC-32, because that is computed on bytes
already in hand, while a test of the whole zip reads every entry,
those the run does not need too (added 2026-12-12); read a cut file
and say that it is cut, because what it still holds can matter in the
first hour, while nothing else in the collection shows that the rest is
missing (added 2026-12-20); lay out an upload stored by ranges from
its index before any tool reads it, because the stored bytes alone are
not the file (added 2026-12-21); and take the input as one host unless
something shows otherwise, because
the analyser reads one collection a run, attribution needs a single
host, and the people who run it do not mix hosts' artefacts in one
input, with every disagreement shown rather than refused or
reconciled, and a hive placed beside the collection second, after one
inside it, as the analyst's own retrieval.

- The zip is checked against the collector's log: in a latro
  collection, each zip part against its own hash; in a Velociraptor
  one, the zip parts, read in order as one zip, against the log's one
  hash (amended 2026-12-23: it read "the zip, or each zip part", for
  every collection). A mismatch stops the run before analysis, naming
  both hashes.
  A split zip must be complete and in order, every zip part but the last
  of the collector's fixed size, and, where a latro collection's log is
  given, exactly the zip parts the log lists; otherwise it is refused
  before analysis, naming the zip part. 2.0.0 holds no collector's fixed
  size, so the first zip part's length stands for it, and takes no list
  of zip parts from a log: a missing last zip part is not named as
  missing (amended 2026-12-23: the list was said to be checked for every
  collection). From 2.2.0 the list in a latro log is compared before the zip
  is opened, since without its last zip part it cannot be (added 2026-12-28).
- A zip or a zip part in a `.gz`, which a download can add (a transfer
  wrapper), is unwrapped into the working folder and read as if it lay in
  the `.gz`'s place: the reference hash is the zip's or the zip part's own,
  so it is checked unwrapped, against the log in the folder given, and the
  `.gz` is not hashed. What is unwrapped is held to the length and the
  CRC-32 the `.gz` records for it, on the bytes as they are written, since
  .NET Framework's reader takes a `.gz` cut short for a whole one; one that
  does not match is refused, as a zip that cannot be read is. It is told by
  its name, `.zip.gz` or `.zip.<number>.gz`; any other `.gz` is not opened,
  nor is one whose zip or zip part lies beside it under its own name, which
  `not-read.csv` names. A wrapped zip given by its own path is the input, and
  is read whatever lies beside it (added 2026-12-27).
- The analyst may skip the hash checks, the zip's or its zip parts'
  against the log, by a parameter, for
  results before the input is verified; a split zip is still refused
  when it is not complete or not in order. The run is then labelled
  not verified and gives WARN (amended 2026-12-07, ADR 0009; amended
  2026-12-23: it read "the zip's or each zip part's").
- A verified zip is taken as written. Each entry the run reads takes
  its source path from its stored name, which latro does not escape and
  Velociraptor does (amended 2026-12-28: in a latro collection it was to come
  from the manifest row; the name gave that row's path for each of the
  12,460 files of two collections, and still does where the manifest cannot be
  read); an entry it reads with no manifest row is named in the Warnings
  section when met. In a latro collection, so is a manifest row it needs
  whose entry is not in the zip. There, a manifest row that records a
  file the collector could not write is an uncollected file, reported as
  one with the collector's outcome. 2.0.0 does not go through a
  Velociraptor collection's manifest (`uploads.json`) for either
  (amended 2026-12-23: all of this was said of every collection, the
  source path always from the manifest row).
- A Velociraptor collection, of whatever artefact, is told by four files side
  by side at its root: `client_info.json`, `collection_context.json`,
  `requests.json` and `log.json`. The collector writes them itself, so they do
  not depend on the artefact, while `uploads.json` and the uploads' folder are
  not there where no file was stored (the knowledge base, inferred). An input
  with some of the four is read by the loose fallback, and Warnings names those
  it lacks (added 2026-12-28: until 2.2.0 the results of
  `Windows.Triage.Targets` had to be there too).
- A latro collection, the zip of its `collector.ps1`, is told by its manifest,
  `collection.csv`, at the root beside at least one drive folder. A drive
  folder alone tells no collector, since KAPE's output has them too (the
  knowledge base, inferred), and such an input is read by the loose fallback.
  Extracted, the manifest and the drive folders are the collection, and any
  other file at its root is a loose file beside it, such as a hive the analyst
  fetched later (added 2026-12-28).
- KAPE's target output is told by a copy log, named by the run's start, at the
  root beside at least one drive folder (the knowledge base, inferred). Its
  logs, its drive folders and its folders of shadow copies are
  the collection, and any other file at its root is a loose file beside it. A
  file of a shadow copy is not read, as in a Velociraptor collection. Several
  runs into one folder are read as one collection, with every copy log's rows
  (added 2026-12-28).
- A file that KAPE's skip log gives as a duplicate is read from the stored file
  that the copy log gives with the same SHA-1, under its own path: a file the
  host held is then not missing from the results because another had its
  content, as the empty transaction log of a hive has another's. The run log
  names each and the file it was read from. SHA-1 is KAPE's own ground for
  leaving it out, and the analyser hashes neither. A path that
  two runs stored with two contents vouches for neither, since which is there is
  not known. Where no stored file has that SHA-1, the file is named as not
  collected (added 2026-12-28).
- A zip of KAPE's in Deflate64 is refused before it is analysed, saying to
  extract it and give the folder: a decoder of the analyser's own would stand
  between the evidence and every result, for a step that common tools do
  (added 2026-12-28).
- A virtual disk (`.vhd`, `.vhdx`), as KAPE can leave, is not opened:
  `not-read.csv` and Warnings name it, saying to give the files copied out
  of it (added 2026-12-28).
- Of a Velociraptor collection the files of the host's live volumes are read. A file
  taken from a shadow copy is not: its stored name gives the shadow copy's
  device, whose number names no volume, and its content is of another time.
  Nor is a file whose stored name gives no path on a drive, since its place on
  the host is not known. Each that would be read otherwise is in
  `not-read.csv`, and Warnings counts them, with no grade: nothing was read
  badly (added 2026-12-28).
- With no reference hash (no log, a log that names no hash, a hash the
  collector could not calculate), the zip is read as it is, not hashed,
  and reported as unverified, "no reference hash"; the run log names it
  by path, size and times. A latro collection's zip parts that do carry
  a hash are still checked against it (amended 2026-12-23: it was said
  of any zip parts). A log that names no hash for the zip is not tied
  to it: nothing from it is used for the host or the version, and it is
  named in Warnings. Each entry the run extracts from such a zip is
  checked against the CRC-32 the zip stores for it, on the bytes as
  they are written, with no second read; an entry that fails is not
  read, fails processing, and is named in Warnings. A verified zip's
  entries are not checked (amended 2026-12-12).
- An extracted collection with no reference hash has nothing that
  vouches for it (a Velociraptor or KAPE collection whose own records
  hold one: below). It is read as it is, where it is, not hashed, and
  reported as unverified, "no reference hash" (amended 2026-12-12: each
  file the run read was compared with its manifest row's SHA-256, the
  collection "manifest only"; a manifest in the same folder vouches
  for nothing, and the compare was a second read of the analyst's own
  copy).
- A Velociraptor or KAPE collection is checked once against its own
  records, as a latro collection is: a SHA-256 those records hold
  outside the files it covers is a reference hash, so the collection
  is verified or fails the check. Velociraptor's offline collector
  gives the zip's SHA-256 in the log it writes beside the zip (the
  knowledge base, inferred; added 2026-12-21). Where they hold per-file hashes
  inside the collection only, or none, it is read as it is, "no
  reference hash", with no per-file compare (amended 2026-12-12). Only in a release
  shipped without knowing what those records hold is such a collection
  unverified for that reason, "the collector's records not held"
  (amended 2026-11-26). A mounted image is read unverified,
  "not verified by the analyser", as it is mounted, with no check that
  the mount is read-only: verifying the image, and how it is mounted,
  are left to the analyst and the imager's own tools (amended
  2026-12-12).
- Loose files are not hashed and are unverified, "no reference hash". A
  loose file that shares a name with a file in a latro collection is
  hashed against that file's manifest hash, to find a duplicate; beside
  a Velociraptor collection, 2.0.0 reads it without looking for one
  (amended 2026-12-23: it was said of every collection). 2.2.0 looks for none
  beside a latro collection either: what is fetched by hand is what latro
  could not collect, and an event record read from two files is made one
  (added 2026-12-28).
- Each file the run reads, in a zip or an extracted collection, has its
  stored length set against the size the collector recorded for it as
  its copy began, where it recorded one; nothing is read or hashed for
  this. A stored length below that size, or, for an upload stored by
  ranges, below the lengths its index gives for its ranges of data
  added up, shows a copy shorter than the file was when its copy began:
  a cut file, or a file that shrank while it was copied, which the sign
  does not tell apart (the knowledge base, inferred). A Velociraptor collection
  that reaches its time limit while copying a file leaves a cut file with a row
  in the collection's records, no error, and a collector that exits 0 (the
  knowledge base, run), so none of those shows the cut. The size
  compared is the one recorded for the copy, never a size the host's file
  reached later. Such a file is read and never reported as whole: Warnings
  names it as stored shorter than the file, with both lengths, says of
  one in a Velociraptor collection that the rest was not read and that up
  to 1 MiB before it may be zeros not the file's (below; added 2026-12-24;
  amended 2026-12-28: it said so of every collection's), and
  processing gives WARN (ADR 0003) (added 2026-12-20; amended
  2026-12-21: the sign was read as showing that the collector was
  stopped, and only with no index beside the file, and a cut file was
  said to have hashes matching its stored bytes, which no run showed).
  latro records an outcome too: a file it gives as `size changed`, with as many
  bytes stored as it copied, was read to its end, so it is no cut file, and
  Warnings gives its lengths with no grade; one it gives as `incomplete` is cut
  (added 2026-12-28). KAPE's copy log gives the length it stored: a file shorter
  than that is graded as a cut file, and of a longer one whether it is whole is
  not known (added 2026-12-28).
- An event log is held to the same sign, compared first, and to two of
  its own: a header counting more chunks than it holds with their
  signature, and a length other than 4,096 bytes plus n chunks of 64 KiB,
  n a multiple of 16 or one more than such a multiple. The length is no
  sign where the header shows the log whole: it counts every block of the
  file, each a chunk with its signature, and is not marked in use, or its
  first chunk's number is above its last's, so that the log had wrapped at
  its maximum size, which can be any number of chunks (the knowledge base,
  inferred; amended 2026-12-23: a whole log that had wrapped was said to be
  perhaps cut, in four collections of ten). A log copied while it was
  written to can show neither, so where the collection records no size
  such a cut can go unseen (the knowledge base, inferred). The gap a cut can
  leave in a log's record identifiers is the cut's (ADR 0009) (amended
  2026-12-21: the rule for event logs was to be settled on real collections).
  Where a log is cut inside a record, that record is left out of what the
  run reads, of the log's record count, and of the channels that tell a
  loose System log (amended 2026-12-24: its time, its place in the count and
  its channel were still taken). The log's first and last time are those of
  its records' headers, which the cut leaves whole in a record EvtxECmd reads
  (the knowledge base, by its code; inferred). Where the event ID the cut
  leaves is not one the analyser reads, no line is written out for it (ADR
  0004). EvtxECmd reads its missing
  bytes as zeros. It can write such a record out with values empty, zero or
  cut short and no error, so a value of it may not be the record's own; the
  run log names it by its record number, which was right each time and is
  the one no whole record has. Or it gives an error and writes no line for
  it; that error fails processing for the file, as any error does (ADR 0009)
  (the knowledge base, inferred) (added 2026-12-22; amended 2026-12-23: such a
  record was said to be always written out with no error; amended 2026-12-24:
  the grounds were two runs).
- An upload stored by ranges, with an index of its ranges beside it, is
  laid out from its index before any tool reads it: each range of data
  at its place, zeros for a range with none. On a live host the
  registry hives, among other files, were stored so; laid out, they
  matched the host's files wherever that was tested, while the stored
  bytes alone were not the file (the knowledge base, run and inferred). A file
  whose index cannot be followed, or whose collector logged a range it could
  not copy whole, is not laid out: it is named in Warnings and fails processing
  (added 2026-12-21). The same holds for a file stored longer than the size the
  collector recorded as stored: the collector fills a range it could not read
  whole with zeros it does not count, and the places its index then
  gives for later ranges are wrong (the knowledge base, inferred), so a padded
  range shows even where that log line is missing. Where the stored length
  matches the recorded size but both end before the index's ranges do, the file
  is a cut file, whether or not that line was logged: it is laid out as far as
  its bytes go, zeros after them, and read (added 2026-12-21).
- A file with no index beside it can hold such zeros too. Nothing is laid
  out, so no place is wrong: each is read as stored. What its lengths
  leave open is named in Warnings, and processing gives WARN (ADR 0003).
  The zeros are told by the lengths, not by the log line, which the
  collector writes for a cut file as well (the knowledge base: cut files, run;
  the rest inferred, none seen):
  - as long as the file was, with fewer bytes recorded as stored: zeros
    stand for a range that could not be read whole. With 1 MiB or less
    recorded it may be whole instead: a plain copy records its last read
    alone;
  - longer than the file was, with fewer bytes recorded than stored: the
    file grew and its copy was cut or read short, so whether it is whole
    is not known;
  - the log line with lengths that show no zeros, or with no lengths
    recorded: whether it is whole is not known.

  The zeros can stand anywhere in it, so the records of such an event log
  are counted as a whole log's, not as a cut file's (added 2026-12-24;
  amended the same day: the log line alone was taken to show zeros, and a
  file that grew was graded only where fewer bytes were recorded than it
  had).
- A copy that a time limit ended can end in up to 1 MiB of zeros that are
  not the file's own. Of a cut file, Warnings says so (above). A file of
  full length can end in them too, with every length agreeing: 1 of
  12,448, and 5 of the 10 cut files with an index, in collections over disk
  images; for a live host it is not known (the knowledge base, run). The
  analyser does not look for such a file of full length, nor for whether a time
  limit ended the collection: it is rare, and no record the analyser reads says
  so. It analyses the collection as it is given, and processing can then give
  PASS for such a file (added 2026-12-24; amended the same day: a run time just
  under a whole second was taken as the sign of an ended collection, and its
  last file as a part read where it ended in zeros; in no release).
- A whole file
  laid out with a range of no data before data, and not only at its end, is
  read, and Warnings says so with no grade: each rebuilt file that was
  compared with the host's own lacked only its end (added 2026-12-24).
- Where a row needs a file's own created or modified time on the host, it is the
  one the collector recorded for that file, to the fraction of a second given
  there: from the results of `Windows.Triage.Targets` in a Velociraptor
  collection (its `uploads.json` holds neither time), from the manifest in a
  latro collection, from the copy log in KAPE's. Velociraptor and latro mark
  these times as UTC; that KAPE's are UTC is taken from the names of its columns
  (the knowledge base, inferred). No time is ever taken from the copy in the
  input, whose times are its own, nor from a zip's entry, which gives no created
  time. The time is not known, and said as that, for:
  - a loose file, and a file whose collection has no such record, as one that
    another artefact of Velociraptor's collected;
  - a file that KAPE left out as a duplicate, since the row that names its
    content is another file's;
  - a file whose rows in the record give different times, as several runs into
    one folder can;
  - a time given as 1601 or before, which stands for none, or in a form that is
    not the collector's.

  The results of `Windows.Triage.Targets` are read only where a file the run
  reads needs them, and a line of them that cannot be read is named in Warnings
  (added 2026-12-30).
- The host's name comes from the first host basis present: a SYSTEM
  hive inside the collection (or on the mounted image's Windows disk
  volume); a SYSTEM hive placed beside it, when the folder holding the
  collection is given; in an input with no collection, a SYSTEM hive
  among the loose files; the collector's own record of the host, from a
  log tied to the zip or its zip parts by hash; the zip's or folder's
  name. Every other host basis present is shown with its value. A host
  basis that differs goes in Warnings, naming each value and where it
  came from, and is never reconciled. 2.0.0 takes a SYSTEM hive alone
  as a host basis, and shows another one only where the host name it
  gives differs; from 2.1.0 each other one is shown with the name it
  gives, in the overview and the run log (amended 2026-12-24), and the
  collector's record and the zip's name are for a later release. From 2.2.0
  the host in latro's log is one, where the zip matches the hash that log gives
  (added 2026-12-28). In a Velociraptor
  collection the collector's record and, by default, the zip's name give
  the machine the collector ran on, which is the examined host only in a
  live collection, so neither is a host basis there (the knowledge base,
  inferred) (added 2026-12-23). Two collections in one input are refused. With
  no host basis, the host is "not determined". A run through the loose fallback
  says that one host is assumed, not checked.
- In an input with no collection, a System log is that one host's own,
  as every loose file is, and the host's clock, boots and active windows
  are read from it. It is told by the channel its records name, whatever
  the file is called; an archived one, told by its name, is not taken.
  Of several, the one whose records reach the highest EventRecordID is
  taken: the number in a record's header can start from 1 again in an
  exported log (added 2026-12-23). Its channels and that number are those
  of the records of an event the analyser reads, the others not being
  written out (ADR 0004; amended 2026-12-24: of every record). Of two that
  reach the same, the one that holds more records of any event is taken.
- **A shortcut's own times** (added 2026-12-31). The collector's record of
  the file's times, never those of our copy; a shortcut with no such record
  has no time.

### Consequences

- The check covers the input as received, against the collector's
  log, and is only as good as that log: a zip and a log changed
  together before intake still agree. A verified zip's entries are not
  checked against their manifest rows, bar the stored length of those
  the run reads (amended 2026-12-20), and a fault in extraction or a
  change after intake, to the zip or to an extracted entry, is not
  looked for.
- An input no reference hash vouches for is hashed only to find a loose
  file that duplicates a latro collection's file (amended 2026-12-23: it
  read "a collection's file"), which no release does yet; a zip of that kind is
  checked entry by entry against its own CRC-32, which shows damage,
  not a change made with care, and the run's record
  names it by path, size and times, so it cannot later show which
  bytes it read; that is left to the analyst's own custody of the
  input.
- A loose file placed beside the wrong collection is taken as from that
  collection's host. Only a disagreement between host names, where the
  loose files carry one, shows it.
- Two hosts' files in one folder read without a collection are taken
  as from one host. Where their host names differ, the
  difference is shown in Warnings; the rows are not split. An account
  active on one can then be put forward on the other's rows (added
  2026-12-23).
- An extracted collection with no reference hash, or loose files, can
  never be reported as verified: nothing vouches for them. A file
  changed in an extracted collection after collection is not found by
  the analyser (amended 2026-12-12).
