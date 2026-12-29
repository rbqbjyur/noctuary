# SPDX-License-Identifier: 0BSD
# Copyright (C) 2026 by outis
#
# Tables and settings of noctuary, read by noctuary.ps1; not a script to run.

# Change 1-tool-output.
# The keys of each JSON line the tools write, as tested (ADR 0009, "The
# output's form"; ADR 0010): a line with another key, without one that is
# always there, or with a value of another type is not read, and fails its
# file. One row a key:
#   Tool   - the tool's name, as $ToolTable gives it
#   Key    - the key, letter case included
#   Type   - 'text', 'text-or-null', 'number' (whole), 'true-or-false' or
#            'list-of-text' (an array of texts, an empty one too)
#   Always - whether every line holds it
# EvtxECmd's plain JSON, with --rr (the knowledge base: read
# from the code of 2026.11.0, inferred): a key whose value is null is left
# out, none is written as null. 2026.12.0 takes a later version of the
# library that writes the JSON, not read; over one collection's 146 logs,
# with 2026.11.0's maps, both wrote the same 55,851 lines but for 4
# (inferred, a run of each; no damaged log compared). RECmd's
# batch JSON (run, 2026.11.0): the same 15 keys in every line, a null written
# as null; whether a line can hold another or lack one is an open question.
# PECmd's JSON (the knowledge base, 2026.11.0): 16 keys in every
# line, the others left out where they have no value; Directories and
# FilesLoaded are where it could not read all of a file.
# RecentFileCacheParser's JSON (the knowledge base, 2026.11.0,
# inferred): one object a file, all ten keys in each, a damaged file's too.
$ToolOutputKeys = @(
    @{ Tool = 'EvtxECmd'; Key = 'RecordNumber'; Type = 'number'; Always = $true }
    @{ Tool = 'EvtxECmd'; Key = 'EventRecordId'; Type = 'text'; Always = $false }
    @{ Tool = 'EvtxECmd'; Key = 'TimeCreated'; Type = 'text'; Always = $false }
    @{ Tool = 'EvtxECmd'; Key = 'EventId'; Type = 'number'; Always = $true }
    @{ Tool = 'EvtxECmd'; Key = 'Level'; Type = 'text'; Always = $false }
    @{ Tool = 'EvtxECmd'; Key = 'Provider'; Type = 'text'; Always = $false }
    @{ Tool = 'EvtxECmd'; Key = 'Channel'; Type = 'text'; Always = $false }
    @{ Tool = 'EvtxECmd'; Key = 'ProcessId'; Type = 'number'; Always = $true }
    @{ Tool = 'EvtxECmd'; Key = 'ThreadId'; Type = 'number'; Always = $true }
    @{ Tool = 'EvtxECmd'; Key = 'Computer'; Type = 'text'; Always = $false }
    @{ Tool = 'EvtxECmd'; Key = 'ChunkNumber'; Type = 'number'; Always = $true }
    @{ Tool = 'EvtxECmd'; Key = 'UserId'; Type = 'text'; Always = $false }
    @{ Tool = 'EvtxECmd'; Key = 'MapDescription'; Type = 'text'; Always = $false }
    @{ Tool = 'EvtxECmd'; Key = 'UserName'; Type = 'text'; Always = $false }
    @{ Tool = 'EvtxECmd'; Key = 'RemoteHost'; Type = 'text'; Always = $false }
    @{ Tool = 'EvtxECmd'; Key = 'PayloadData1'; Type = 'text'; Always = $false }
    @{ Tool = 'EvtxECmd'; Key = 'PayloadData2'; Type = 'text'; Always = $false }
    @{ Tool = 'EvtxECmd'; Key = 'PayloadData3'; Type = 'text'; Always = $false }
    @{ Tool = 'EvtxECmd'; Key = 'PayloadData4'; Type = 'text'; Always = $false }
    @{ Tool = 'EvtxECmd'; Key = 'PayloadData5'; Type = 'text'; Always = $false }
    @{ Tool = 'EvtxECmd'; Key = 'PayloadData6'; Type = 'text'; Always = $false }
    @{ Tool = 'EvtxECmd'; Key = 'ExecutableInfo'; Type = 'text'; Always = $false }
    @{ Tool = 'EvtxECmd'; Key = 'HiddenRecord'; Type = 'true-or-false'; Always = $true }
    @{ Tool = 'EvtxECmd'; Key = 'SourceFile'; Type = 'text'; Always = $true }
    @{ Tool = 'EvtxECmd'; Key = 'Keywords'; Type = 'text'; Always = $false }
    @{ Tool = 'EvtxECmd'; Key = 'ExtraDataOffset'; Type = 'number'; Always = $true }
    @{ Tool = 'EvtxECmd'; Key = 'Payload'; Type = 'text'; Always = $true }
    @{ Tool = 'EvtxECmd'; Key = 'RenderingInfo'; Type = 'text'; Always = $false }
    @{ Tool = 'EvtxECmd'; Key = 'Recovered'; Type = 'text'; Always = $false }
    @{ Tool = 'RECmd'; Key = 'HivePath'; Type = 'text'; Always = $true }
    @{ Tool = 'RECmd'; Key = 'HiveType'; Type = 'text'; Always = $true }
    @{ Tool = 'RECmd'; Key = 'Description'; Type = 'text-or-null'; Always = $true }
    @{ Tool = 'RECmd'; Key = 'Category'; Type = 'text-or-null'; Always = $true }
    @{ Tool = 'RECmd'; Key = 'KeyPath'; Type = 'text'; Always = $true }
    @{ Tool = 'RECmd'; Key = 'ValueName'; Type = 'text-or-null'; Always = $true }
    @{ Tool = 'RECmd'; Key = 'ValueType'; Type = 'text-or-null'; Always = $true }
    @{ Tool = 'RECmd'; Key = 'ValueData'; Type = 'text-or-null'; Always = $true }
    @{ Tool = 'RECmd'; Key = 'ValueData2'; Type = 'text-or-null'; Always = $true }
    @{ Tool = 'RECmd'; Key = 'ValueData3'; Type = 'text-or-null'; Always = $true }
    @{ Tool = 'RECmd'; Key = 'Comment'; Type = 'text-or-null'; Always = $true }
    @{ Tool = 'RECmd'; Key = 'Recursive'; Type = 'true-or-false'; Always = $true }
    @{ Tool = 'RECmd'; Key = 'Deleted'; Type = 'true-or-false'; Always = $true }
    @{ Tool = 'RECmd'; Key = 'LastWriteTimestamp'; Type = 'text-or-null'; Always = $true }
    @{ Tool = 'RECmd'; Key = 'PluginDetailFile'; Type = 'text-or-null'; Always = $true }
    @{ Tool = 'PECmd'; Key = 'SourceFilename'; Type = 'text'; Always = $true }
    @{ Tool = 'PECmd'; Key = 'SourceCreated'; Type = 'text'; Always = $true }
    @{ Tool = 'PECmd'; Key = 'SourceModified'; Type = 'text'; Always = $true }
    @{ Tool = 'PECmd'; Key = 'SourceAccessed'; Type = 'text'; Always = $true }
    @{ Tool = 'PECmd'; Key = 'ExecutableName'; Type = 'text'; Always = $true }
    @{ Tool = 'PECmd'; Key = 'FullPath'; Type = 'text'; Always = $true }
    @{ Tool = 'PECmd'; Key = 'PathValidated'; Type = 'true-or-false'; Always = $true }
    @{ Tool = 'PECmd'; Key = 'Hash'; Type = 'text'; Always = $true }
    @{ Tool = 'PECmd'; Key = 'Size'; Type = 'text'; Always = $true }
    @{ Tool = 'PECmd'; Key = 'Version'; Type = 'text'; Always = $true }
    @{ Tool = 'PECmd'; Key = 'RunCount'; Type = 'text'; Always = $true }
    @{ Tool = 'PECmd'; Key = 'LastRun'; Type = 'text'; Always = $true }
    @{ Tool = 'PECmd'; Key = 'PreviousRun0'; Type = 'text'; Always = $false }
    @{ Tool = 'PECmd'; Key = 'PreviousRun1'; Type = 'text'; Always = $false }
    @{ Tool = 'PECmd'; Key = 'PreviousRun2'; Type = 'text'; Always = $false }
    @{ Tool = 'PECmd'; Key = 'PreviousRun3'; Type = 'text'; Always = $false }
    @{ Tool = 'PECmd'; Key = 'PreviousRun4'; Type = 'text'; Always = $false }
    @{ Tool = 'PECmd'; Key = 'PreviousRun5'; Type = 'text'; Always = $false }
    @{ Tool = 'PECmd'; Key = 'PreviousRun6'; Type = 'text'; Always = $false }
    @{ Tool = 'PECmd'; Key = 'Volume0Name'; Type = 'text'; Always = $true }
    @{ Tool = 'PECmd'; Key = 'Volume0Serial'; Type = 'text'; Always = $true }
    @{ Tool = 'PECmd'; Key = 'Volume0Created'; Type = 'text'; Always = $true }
    @{ Tool = 'PECmd'; Key = 'Volume1Name'; Type = 'text'; Always = $false }
    @{ Tool = 'PECmd'; Key = 'Volume1Serial'; Type = 'text'; Always = $false }
    @{ Tool = 'PECmd'; Key = 'Volume1Created'; Type = 'text'; Always = $false }
    @{ Tool = 'PECmd'; Key = 'Directories'; Type = 'text'; Always = $false }
    @{ Tool = 'PECmd'; Key = 'FilesLoaded'; Type = 'text'; Always = $false }
    @{ Tool = 'PECmd'; Key = 'ParsingError'; Type = 'true-or-false'; Always = $true }
    @{ Tool = 'PECmd'; Key = 'Note'; Type = 'text'; Always = $false }
    @{ Tool = 'RecentFileCacheParser'; Key = 'SourceFile'; Type = 'text'; Always = $true }
    @{ Tool = 'RecentFileCacheParser'; Key = 'SourceCreated'; Type = 'text'; Always = $true }
    @{ Tool = 'RecentFileCacheParser'; Key = 'SourceModified'; Type = 'text'; Always = $true }
    @{ Tool = 'RecentFileCacheParser'; Key = 'SourceAccessed'; Type = 'text'; Always = $true }
    @{ Tool = 'RecentFileCacheParser'; Key = 'Checksum'; Type = 'number'; Always = $true }
    @{ Tool = 'RecentFileCacheParser'; Key = 'CalculatedChecksum'; Type = 'number'; Always = $true }
    @{ Tool = 'RecentFileCacheParser'; Key = 'ChecksumValid'; Type = 'true-or-false'; Always = $true }
    @{ Tool = 'RecentFileCacheParser'; Key = 'FileNames'; Type = 'list-of-text'; Always = $true }
    @{ Tool = 'RecentFileCacheParser'; Key = 'ParseErrors'; Type = 'list-of-text'; Always = $true }
    @{ Tool = 'RecentFileCacheParser'; Key = 'ParsingError'; Type = 'true-or-false'; Always = $true }
)

# RECmd's console lines a hive's reading is judged by (the knowledge base:
# the texts run or inferred from the code, 2026.11.0). Matched with
# regard to case.
#   Shows   - what the line shows, once a hive
#   Reading - for a line on the hive's state: what the reading is then
#   Caveat  - what rests on such a reading says so; Processing WARN
# A hive read with none of the lines that have a Reading was not dirty
# ('clean'), but only where the output shows that it was read: a hive passed
# over prints none. Every line that hives with no known damage gave is here,
# as 170 kept batch runs and the stage's own printed them (run, 2026.11.0),
# so that any other is a problem: of a cut or damaged hive RECmd prints lines
# of many forms, and exits 0. They come on standard output, warnings and
# errors too: of the runs whose standard error was looked at, only one that an
# exception ended wrote there (run, 2026.11.0). It is read all the same, by
# this one table.
# Known lines alone never show a hive whole, only that RECmd reported no
# damage: it passes over a page whose bin size is 0 with no line, and checks
# no checksum of what the bins hold (inferred, its code), and a value whose
# data was zeroed came out empty with no line (inferred, a run).
# Data after the length in the header (one of ten collections had it, run),
# which can itself be wrong: where the bytes RECmd counted are not that
# length, it says so too ('bytes read not the length'), of a cut hive as of
# one with empty pages after its last bin, which RECmd steps over and counts.
# So that line is a problem unless the hive's own bins show the second
# (Get-HiveLengthProblem). The two lines without that one show that the
# lengths agree, not that every bin was read (inferred). It checks that only
# with --recover true (Get-HiveArgument).
# "Transaction logs applied" does not say that an entry was applied, and no
# line says that a log is missing (the knowledge base, inferred):
# what the logs themselves show of that is Get-HiveLogPart's.
$HiveConsoleLines = @(
    @{ Shows = 'processing'; Pattern = '^Processing hive '; Reading = $null; Caveat = $null }
    @{ Shows = 'counts'; Pattern = '^Found (?<rows>[0-9,]+) key/value pairs? across (?<hives>[0-9,]+) files?$'; Reading = $null; Caveat = $null }
    @{ Shows = 'nothing on the hive'; Pattern = '^(RECmd version |Author: |https://|Note: |Command line: |Found key |Total search time: |Saving batch mode JSON file to )'; Reading = $null; Caveat = $null }
    @{ Shows = 'one log'; Pattern = '^[^\\/:]+\.(?i:log)[12]?: (applied [0-9,]+ |its entries \(from sequence number [0-9,]+\) are older than the hive )'; Reading = $null; Caveat = $null }
    @{ Shows = 'log with no entries'; Pattern = '^[^\\/:]+\.(?i:log)[12]?: no log entries to apply$'; Reading = $null; Caveat = $null }
    @{ Shows = 'log not after the last'; Pattern = '^[^\\/:]+\.(?i:log)[12]?: its entries are not after the last one applied$'; Reading = $null; Caveat = $null }
    @{ Shows = 'data after the length in the header'; Pattern = '^(hbin header incorrect at absolute offset 0x(?<stop>[0-9A-F]+)!!! |Extra, non-zero data found beyond hive length! )'; Reading = $null; Caveat = $null }
    @{ Shows = 'bytes read not the length'; Pattern = '^Hive length \(0x[0-9A-F]+\) does not equal bytes read \(0x(?<read>[0-9A-F]+)\)!! '; Reading = $null; Caveat = $null }
    @{ Shows = 'not processed'; Pattern = '^[0-9,]+ hive\(s\) could not be processed'; Reading = $null; Caveat = $null }
    @{ Shows = 'an error'; Pattern = '^There was an error processing |^Could not access '; Reading = $null; Caveat = $null }
    @{ Shows = 'in use'; Pattern = ' is in use\. Rerouting'; Reading = $null; Caveat = $null }
    @{ Shows = 'sequence numbers differ'; Pattern = '^Sequence numbers do not match! '; Reading = $null; Caveat = $null }
    @{ Shows = 'logs applied'; Pattern = '^Transaction logs applied: (?<logs>.+?)\. Sequence numbers have been updated to 0x(?<sequence>[0-9A-F]+)\. '; Reading = 'replayed'; Caveat = $null }
    @{ Shows = 'no log applied'; Pattern = '^No transaction log could be applied\. '; Reading = 'unreplayed'; Caveat = 'read from a hive none of whose transaction logs could be applied' }
    @{ Shows = 'no logs'; Pattern = '^Registry hive is dirty and no transaction logs were found '; Reading = 'unreplayed'; Caveat = 'read from a hive RECmd found no transaction logs for' }
    @{ Shows = 'header checksum wrong'; Pattern = '^The hive''s header checksum is wrong and no transaction logs were found '; Reading = 'unreplayed'; Caveat = 'read from a hive whose header checksum is wrong, and RECmd found no transaction logs for it' }
)

# Where a registry value, or an entry a parser read out of a hive, came from
# (ADR 0009), a record's ValueSource.
$HiveValueSources = @{
    HiveFile      = 'hive file'                         # a hive not dirty, or the same in both readings of a dirty one
    Logs          = 'transaction logs'                  # only with the logs applied, or changed there
    BeforeLogs    = 'hive before its logs'              # only in the hive file alone
    WithoutLogs   = 'dirty hive read without its logs'  # the reading's caveat goes with it
    NotDetermined = 'not determined'                    # the hive's reading, or its second one, has a problem
    Database      = 'Amcache database'                  # no hive: a database beside Amcache.hve
}

# How many of one reading's problems run.log names before "and <n> more".
$HiveProblemsShown = 5

# Change 1-processing.
# What EvtxECmd's console lines show, by the pattern each matches: the ones
# noctuary counts by, and under 'no loss' those that say nothing of a record
# lost. A line of no row fails its log, or the run where it names none:
# EvtxECmd's own error lines are left out so that each does. The knowledge
# base, EvtxECmd 2026.11.0: the lines run, but the ones on a
# hidden record, an unknown property name and the maps, inferred from its
# code. 'Records included' is each log's own; 'Events dropped' runs on from
# log to log under -d (run). The records found, the recovered and the two times
# are of every record, dropped ones among them (146 logs of one collection, with
# --inc and without).
$EventLogConsoleLines = @(
    @{ Shows = 'no loss'; Pattern = '^[0-9]+\t\t[0-9,]+$' }
    @{ Shows = 'a log'; Pattern = '^Processing (?<path>.+)\.\.\.$' }
    @{ Shows = 'counts'; Pattern = '^Records included: (?<included>[0-9,]+) Errors: (?<errors>[0-9,]+) Events dropped: (?<dropped>[0-9,]+)$' }
    @{ Shows = 'records found'; Pattern = '^Total event log records found: (?<records>[0-9,]+)$' }
    @{ Shows = 'records recovered'; Pattern = '^Recovered records \(--rr\): (?<records>[0-9,]+), included above ' }
    @{ Shows = 'a hidden record'; Pattern = '^Record #: [0-9]+ \(timestamp: .*\): Warning! A hidden record was found!' }
    @{ Shows = 'first time'; Pattern = '^Earliest timestamp: (?:(?<day>[0-9]{4}-[0-9]{2}-[0-9]{2}) (?<time>[0-9]{2}:[0-9]{2}:[0-9]{2}\.[0-9]{7}))?$' }
    @{ Shows = 'last time'; Pattern = '^Latest timestamp:   (?:(?<day>[0-9]{4}-[0-9]{2}-[0-9]{2}) (?<time>[0-9]{2}:[0-9]{2}:[0-9]{2}\.[0-9]{7}))?$' }
    @{ Shows = 'files'; Pattern = '^Processed (?<files>[0-9,]+) files? in ' }
    @{ Shows = 'no loss'; Pattern = '^(EvtxECmd version |Author: |https://|Command line: |json output will be saved to |Maps loaded: |Looking for event log files in )' }
    @{ Shows = 'no loss'; Pattern = '^(Event log details$|Flags: |Chunk count: |Stored/Calculated CRC: )' }
    @{ Shows = 'no loss'; Pattern = '^(Metrics \(including dropped events\)$|Event ID\tCount$)' }
    @{ Shows = 'no loss'; Pattern = '^Record #: [0-9]+ \(timestamp: .*\): Warning! Time just went backwards!' }
    @{ Shows = 'no loss'; Pattern = '^Record # [0-9]+ \(Event Record Id: .*\): In map for event .+ not found! Replacing with empty string' }
    @{ Shows = 'no loss'; Pattern = '^Unknown property name .+! Dropping mapping value of ' }
    @{ Shows = 'no loss'; Pattern = '^Warning: Administrator privileges not found!' }
    @{ Shows = 'no loss'; Pattern = '^Maps directory .+ does not exist!' }
    @{ Shows = 'no loss'; Pattern = '^A map for event id .+ already exists\. Map .+ will be skipped' }
    @{ Shows = 'no loss'; Pattern = '^Files with errors$' }   # each is named by a line of its own, which fails it
)

# Change t-shimcache, for t-amcache too.
# What the console of AppCompatCacheParser and AmcacheParser shows of how
# they read a hive; $ToolConsoleLines has each row for both. The library that
# reads a hive for them is RECmd's, so the patterns are $HiveConsoleLines'
# own, bar two: unlike RECmd they refuse a dirty hive with no log beside it
# unless --nl is given, and with --nl they replay none (the knowledge base,
# run and inferred, 2026.11.0). A hive with no log is given --nl, so
# 'no logs', the refusal, is of a hive that has one: nothing says how it was
# read.
#   Shows   - what the line shows, the row's name
#   Pattern - the line, matched with regard to case
#   Reading - what the reading then is (Get-ParserHiveState); $null for a line
#             that alone does not say
$HivePatternOf = @{}   # $HiveConsoleLines' patterns by their Shows
foreach ($hiveLine in $HiveConsoleLines) { $HivePatternOf[$hiveLine['Shows']] = $hiveLine['Pattern'] }
$ParserHiveLines = @(
    @{ Shows = 'one log'; Pattern = $HivePatternOf['one log']; Reading = $null }
    @{ Shows = 'log with no entries'; Pattern = $HivePatternOf['log with no entries']; Reading = $null }
    @{ Shows = 'log not after the last'; Pattern = $HivePatternOf['log not after the last']; Reading = $null }
    @{ Shows = 'sequence numbers differ'; Pattern = $HivePatternOf['sequence numbers differ']; Reading = $null }
    @{ Shows = 'logs applied'; Pattern = $HivePatternOf['logs applied']; Reading = 'replayed' }
    @{ Shows = 'no log applied'; Pattern = $HivePatternOf['no log applied']; Reading = 'unreplayed' }
    @{ Shows = 'read without its logs'; Reading = 'unreplayed'
        Pattern = '^Registry hive is dirty(, but --nl was provided| and transaction logs were found in the same directory, but --nl was provided| and no transaction logs were found in the same directory\. )' }
    @{ Shows = 'no logs'; Pattern = '^Registry hive is dirty and no transaction logs were found in the same directory! '; Reading = 'not determined' }
)
