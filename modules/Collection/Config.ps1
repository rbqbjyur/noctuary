# SPDX-License-Identifier: 0BSD
# Copyright (C) 2026 by outis
#
# Tables and settings of noctuary, read by noctuary.ps1; not a script to run.

# Change 1-command-line: the command line's parameters, one row each in the
# order of the param() block ("Command line and removed behaviours"; ADR
# 0003, 0009, 0011). A rename changes the param() block, its row here and
# the help; the steps that read a value read $Run.Arguments['<Name>'].
#   Name       - the parameter's name, as the param() block declares it
#   Value      - 'text' (a [string], its form checked by the script) or
#                'switch'
#   Run        - 'keeps-prompted' (it only chooses how the output looks:
#                given alone, the run is still a prompted one) or
#                'unprompted' (given, the run is an unprompted one)
#   Format     - 'no-csv' (it writes no CSV), 'other-format' (it writes a
#                format besides CSV) or 'none'
#   CheckedBy  - the change whose step checks the value's form
$CommandLineParameters = @(
    @{ Name = 'InputPath'; Value = 'text'; Run = 'unprompted'; Format = 'none'; CheckedBy = '1-command-line' }
    @{ Name = 'OutputPath'; Value = 'text'; Run = 'unprompted'; Format = 'none'; CheckedBy = '1-command-line' }
    @{ Name = 'StartUtc'; Value = 'text'; Run = 'unprompted'; Format = 'none'; CheckedBy = '1-date-window' }
    @{ Name = 'EndUtc'; Value = 'text'; Run = 'unprompted'; Format = 'none'; CheckedBy = '1-date-window' }
    @{ Name = 'ToolsFolder'; Value = 'text'; Run = 'unprompted'; Format = 'none'; CheckedBy = '1-tools' }
    @{ Name = 'IndexLimit'; Value = 'text'; Run = 'unprompted'; Format = 'none'; CheckedBy = '1-intake-forms' }
    @{ Name = 'IndicatorPath'; Value = 'text'; Run = 'unprompted'; Format = 'none'; CheckedBy = '1-command-line' }
    @{ Name = 'Ods'; Value = 'switch'; Run = 'keeps-prompted'; Format = 'other-format'; CheckedBy = '1-command-line' }
    @{ Name = 'JsonLines'; Value = 'switch'; Run = 'keeps-prompted'; Format = 'other-format'; CheckedBy = '1-command-line' }
    @{ Name = 'NoCsv'; Value = 'switch'; Run = 'keeps-prompted'; Format = 'no-csv'; CheckedBy = '1-command-line' }
    @{ Name = 'LineMode'; Value = 'switch'; Run = 'keeps-prompted'; Format = 'none'; CheckedBy = '1-command-line' }
    @{ Name = 'WithoutTool'; Value = 'text'; Run = 'unprompted'; Format = 'none'; CheckedBy = '1-tools' }
    @{ Name = 'SkipIntakeCheck'; Value = 'switch'; Run = 'unprompted'; Format = 'none'; CheckedBy = '1-intake-verify' }
)

# A zip part's name: the zip's name, a dot and a three-digit number from
# 001 (GLOSSARY.md, "Split zip"). Reading a folder of zip parts as one
# split zip is, for Velociraptor's, noctuary's own rule, for a zip split by
# hand: its offline collector writes one zip a collection (the knowledge base,
# inferred, the code of 0.77.5). latro cuts a zip over 1 GiB so, as a
# rule (there, documented).
$ZipPartNamePattern = '^(?<zip>.+\.zip)\.(?<number>[0-9]{3})$'

# latro's collection and its log. The root, the stored names and the columns:
# the knowledge base. The log's lines: latro's own outputs of 2.3.0
# and 2.4.1, and, for several zip parts and a hash not calculated, its code at
# 2.5.0, no output of either being held.
#   $LatroManifestName      - its manifest, at the root beside a folder a drive
#   $DriveFolderPattern     - such a folder's name: the drive's letter
#   $LatroManifestColumns   - the manifest's columns that are read
#   $LatroLogFirstLineForm  - its log's first line, which tells the log
#   $LatroHostLineForm      - the line that names the machine it ran on
#   $LatroHashHeadings      - the line above its files' hashes
#   $LatroHashLineForm      - a file's line there, a hash or
#       $LatroHashNotCalculated, two spaces and the file's name
# Compared with regard to case, bar the manifest's and the folders' names.
$LatroManifestName = 'collection.csv'
$DriveFolderPattern = '^[A-Za-z]$'
$LatroManifestColumns = @('Artefact', 'Outcome', 'Source', 'Entry', 'Size', 'BytesCopied', 'Detail')
$LatroLogFirstLineForm = '^latro (?<version>[0-9]+(?:\.[0-9]+)+)$'
$LatroHostLineForm = '^Host +: (?<host>.*[^ ]) *$'
$LatroHashHeadings = @('SHA-256 of the zip:', 'SHA-256 of each volume:')
$LatroHashNotCalculated = 'not calculated'
$LatroHashLineForm = '^(?<sha256>[0-9a-f]{64}|not calculated)  (?<name>.+)$'

# KAPE's target output (the knowledge base, documented unless said).
#   $KapeLogNamePattern   - its logs at the root, each named by the run's start,
#       in UTC: a copy log beside a drive folder marks the root (inferred). The
#       skip log is there only where a file was left out; its doubled
#       extension is KAPE's
#   $KapeShadowCopyFolderPattern - a folder of a shadow copy's files, named by
#       VSS and the copy's number (the exact name is not known)
#   $KapeCopyLogColumns, $KapeSkipLogColumns - the logs' columns that are read
#   $KapeDuplicateReason  - the skip log's reason for a file whose content was
#       stored already, under another path
#   $KapeStoredNames      - what it stores under another name than the host's:
#       Stored and OnHost, both below the drive. Of those KapeFiles' targets
#       name, the ones a row of $KindsNotRead looks for
$KapeLogNamePattern = '^(?<start>[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}_[0-9]{2}_[0-9]{2}_[0-9]{7})_(?<log>CopyLog\.csv|SkipLog\.csv\.csv|ConsoleLog\.txt)$'
$KapeShadowCopyFolderPattern = '^VSS.*[0-9]$'
$KapeCopyLogColumns = @('SourceFile', 'DestinationFile', 'FileSize', 'SourceFileSha1')
$KapeSkipLogColumns = @('SourceFile', 'SourceFileSha1', 'Reason')
$KapeDuplicateReason = 'Deduped'
$KapeStoredNames = @(
    @{ Stored = '$Extend\$J'; OnHost = '$Extend\$UsnJrnl:$J' }
    @{ Stored = '$Secure_$SDS'; OnHost = '$Secure:$SDS' }
)

# Where each collector's record of a file has the file's own times on the host,
# all UTC: Velociraptor's and latro's are marked Z, KAPE's by the columns' names
# alone (the knowledge base, inferred). uploads.json, Velociraptor's own
# record, has none: they are in the rows of the artifact that collected, of
# Windows.Triage.Targets and of latro's own.
#   Record            - what the record is called
#   Created, Modified - its columns
#   Form              - how it writes a time, a regular expression: a text of
#                       any other form is no time
$MarkedTimeForm = '\A(?<date>[0-9]{4}-[0-9]{2}-[0-9]{2})T(?<time>[0-9]{2}:[0-9]{2}:[0-9]{2})(?:\.(?<fraction>[0-9]{1,7}))?Z\z'
$CollectorTimes = @{
    'Velociraptor' = @{ Record = 'the artifact''s Uploads rows'; Created = 'Created'; Modified = 'Modified'; Form = $MarkedTimeForm }
    'latro'        = @{ Record = 'collection.csv'; Created = 'Created'; Modified = 'Modified'; Form = $MarkedTimeForm }
    'KAPE'         = @{ Record = 'KAPE''s copy log'; Created = 'CreatedOnUtc'; Modified = 'ModifiedOnUtc'
        Form = '\A(?<date>[0-9]{4}-[0-9]{2}-[0-9]{2}) (?<time>[0-9]{2}:[0-9]{2}:[0-9]{2})\.(?<fraction>[0-9]{7})\z' }
}

# The rows of latro's own Velociraptor artifact, in the collection's results,
# with the same columns as Windows.Triage.Targets' (above).
$LatroArtifactUploads = 'Windows.Triage.Latro%2FUploads.json'

# The rows of every file the two artifacts found, in the collection's results,
# with its size on the host: an empty one, which is not copied, has a row here
# alone (the knowledge base).
$ArtifactMatchesNames = @('Windows.Triage.Targets%2FAll_Matches_Metadata.json', 'Windows.Triage.Latro%2FAll_Matches_Metadata.json')

# A file is copied in pieces of this many bytes (1 MiB): never held whole in
# memory, and a stop of the run is acted on between two pieces.
$CopyPieceBytes = 1048576

# The files a run reads: the event logs, the hives with their transaction
# logs, the Amcache hives with theirs and their databases, the SRUM databases
# with their logs, the Prefetch files, the shortcuts, Jump Lists and Recycle
# Bin $I files, and the other tools' files. One row a
# role and place; the first that matches a file is its rule. Of a
# collection's event logs, only those an event read can be written to, by
# $EventLogs (Test-EventLogToRead):
#   Role        - what the file is, as $FileRoles names it
#   Tools       - the tools that read it, as $ToolTable names them; @() for a
#                 side file, which its main file's tools read
#   HostFolder  - in a collection, the folder the file's host path must be
#                 in, below its drive letter, letter case aside, * standing
#                 for any one folder's name; a loose file is chosen by its
#                 name alone
#   FoldersBelow - whether a file at any depth below that folder is taken too
#   NotBelow    - a folder, given as HostFolder is, in and below which none is
#                 taken; $null for none
#   NamePattern - the file's name, a regular expression, letter case aside
#   BelowWindowsOld - whether it is also taken from that folder below
#                 Windows.old, a previous installation's
# The places (the knowledge base): the event logs', what the
# collector's rules take, inferred from them; the hives', run, ten
# collections of 0.77.3. EvtxECmd takes *.evtx only (inferred, its code);
# RECmd a hive's name with .LOG, .LOG1 or .LOG2 (inferred, its code).
# SECURITY is read for the host facts alone, which a previous installation
# gives none of. PECmd's -d takes *.pf (the knowledge base,
# inferred, its code). RecentFileCache.bcf's place, below Windows.old too:
# the knowledge base, inferred. SRUM's (there, inferred):
# SrumECmd takes from the database's folder each SRU*.log, .chk and .jrs;
# SRUDB.jfm it does not open, and it is kept beside the database it belongs
# to. Amcache.hve and its databases (there, run and inferred): AmcacheParser
# reads every .db file beside the hive once one is an Inventory*.db, each
# with its -wal and -journal (inferred, its code). A user's two hives (the
# knowledge base): of every folder of Users, Default's too. A packaged
# program's own hive (there, inferred): on Windows 10 21H2 and Windows 11 in its
# package's folder of a profile, on Windows 10 1803 and 1809 in ProgramData, by the
# user's SID; on the releases between, not known. RECmd alone is given it: SBECmd
# takes no file of its name, and none read held ShellBags. Those of the program's
# dialogs are in UserClasses.dat beside it, which is not read: SBECmd can lose
# folders of one and not say so. The
# hives of Windows' own accounts (DEFAULT, and those of systemprofile,
# LocalService and NetworkService) are not read: whether one can hold a launch
# is not known. A $I file's (there, research): in the folder of the user's
# SID, on any volume; without that folder on FAT and exFAT volumes, where
# whether Windows itself writes one is open. What lies deeper is a deleted
# folder's content, and Windows.old has no Recycle Bin. A $I file and the
# deleted $R file have the same six characters after the two (there,
# research), so a loose .lnk is taken for one by the whole of such a name.
# The Jump Lists' places (there): one in the Default profile is nobody's act.
# The shortcuts' (there): a profile's Recent folder, Office's, the desktop and
# the Start menu, Public's desktop and the machine's Start menu; they are taken
# from anywhere in a profile, since a shortcut can be put anywhere.
$FilesToReadRules = @(
    @{ Role = 'event log'; Tools = @('EvtxECmd'); HostFolder = 'Windows\System32\winevt\Logs'; FoldersBelow = $false; NotBelow = $null; NamePattern = '\.evtx$'; BelowWindowsOld = $true }
    @{ Role = 'hive'; Tools = @('RECmd', 'AppCompatCacheParser'); HostFolder = 'Windows\System32\config'; FoldersBelow = $false; NotBelow = $null; NamePattern = '^SYSTEM$'; BelowWindowsOld = $true }
    @{ Role = 'hive'; Tools = @('RECmd'); HostFolder = 'Windows\System32\config'; FoldersBelow = $false; NotBelow = $null; NamePattern = '^SOFTWARE$'; BelowWindowsOld = $true }
    @{ Role = 'hive log'; Tools = @(); HostFolder = 'Windows\System32\config'; FoldersBelow = $false; NotBelow = $null; NamePattern = '^(SYSTEM|SOFTWARE)\.LOG[12]?$'; BelowWindowsOld = $true }
    @{ Role = 'hive'; Tools = @('RECmd'); HostFolder = 'Windows\System32\config'; FoldersBelow = $false; NotBelow = $null; NamePattern = '^SECURITY$'; BelowWindowsOld = $false }
    @{ Role = 'hive log'; Tools = @(); HostFolder = 'Windows\System32\config'; FoldersBelow = $false; NotBelow = $null; NamePattern = '^SECURITY\.LOG[12]?$'; BelowWindowsOld = $false }
    @{ Role = 'Prefetch file'; Tools = @('PECmd'); HostFolder = 'Windows\Prefetch'; FoldersBelow = $false; NotBelow = $null; NamePattern = '^.+\.pf$'; BelowWindowsOld = $true }
    @{ Role = 'RecentFileCache file'; Tools = @('RecentFileCacheParser'); HostFolder = 'Windows\AppCompat\Programs'; FoldersBelow = $false; NotBelow = $null; NamePattern = '^RecentFileCache\.bcf$'; BelowWindowsOld = $true }
    @{ Role = 'SRUM database'; Tools = @('SrumECmd'); HostFolder = 'Windows\System32\SRU'; FoldersBelow = $false; NotBelow = $null; NamePattern = '^SRUDB\.dat$'; BelowWindowsOld = $true }
    @{ Role = 'SRUM side file'; Tools = @(); HostFolder = 'Windows\System32\SRU'; FoldersBelow = $false; NotBelow = $null; NamePattern = '^(SRU.*\.(log|chk|jrs)|SRUDB\.jfm)$'; BelowWindowsOld = $true }
    @{ Role = 'Amcache hive'; Tools = @('AmcacheParser'); HostFolder = 'Windows\AppCompat\Programs'; FoldersBelow = $false; NotBelow = $null; NamePattern = '^Amcache\.hve$'; BelowWindowsOld = $true }
    @{ Role = 'Amcache hive log'; Tools = @(); HostFolder = 'Windows\AppCompat\Programs'; FoldersBelow = $false; NotBelow = $null; NamePattern = '^Amcache\.hve\.LOG[12]?$'; BelowWindowsOld = $true }
    @{ Role = 'Amcache database'; Tools = @(); HostFolder = 'Windows\AppCompat\Programs'; FoldersBelow = $false; NotBelow = $null; NamePattern = '^.+\.db(-wal|-journal)?$'; BelowWindowsOld = $true }
    @{ Role = 'hive'; Tools = @('RECmd', 'SBECmd'); HostFolder = 'Users\*'; FoldersBelow = $false; NotBelow = $null; NamePattern = '^NTUSER\.DAT$'; BelowWindowsOld = $true }
    @{ Role = 'hive log'; Tools = @(); HostFolder = 'Users\*'; FoldersBelow = $false; NotBelow = $null; NamePattern = '^NTUSER\.DAT\.LOG[12]?$'; BelowWindowsOld = $true }
    @{ Role = 'hive'; Tools = @('RECmd', 'SBECmd'); HostFolder = 'Users\*\AppData\Local\Microsoft\Windows'; FoldersBelow = $false; NotBelow = $null; NamePattern = '^UsrClass\.dat$'; BelowWindowsOld = $true }
    @{ Role = 'hive log'; Tools = @(); HostFolder = 'Users\*\AppData\Local\Microsoft\Windows'; FoldersBelow = $false; NotBelow = $null; NamePattern = '^UsrClass\.dat\.LOG[12]?$'; BelowWindowsOld = $true }
    @{ Role = 'hive'; Tools = @('RECmd'); HostFolder = 'Users\*\AppData\Local\Packages\*\SystemAppData\Helium'; FoldersBelow = $false; NotBelow = $null; NamePattern = '^User\.dat$'; BelowWindowsOld = $true }
    @{ Role = 'hive log'; Tools = @(); HostFolder = 'Users\*\AppData\Local\Packages\*\SystemAppData\Helium'; FoldersBelow = $false; NotBelow = $null; NamePattern = '^User\.dat\.LOG[12]?$'; BelowWindowsOld = $true }
    @{ Role = 'hive'; Tools = @('RECmd'); HostFolder = 'ProgramData\Packages\*\*\SystemAppData\Helium'; FoldersBelow = $false; NotBelow = $null; NamePattern = '^User\.dat$'; BelowWindowsOld = $true }
    @{ Role = 'hive log'; Tools = @(); HostFolder = 'ProgramData\Packages\*\*\SystemAppData\Helium'; FoldersBelow = $false; NotBelow = $null; NamePattern = '^User\.dat\.LOG[12]?$'; BelowWindowsOld = $true }
    # Before the two below: of a loose file its name alone tells, and a deleted shortcut's $I file ends in .lnk too.
    @{ Role = 'Recycle Bin $I file'; Tools = @('RBCmd'); HostFolder = '$Recycle.Bin'; FoldersBelow = $true; NotBelow = '$Recycle.Bin\*\*'; NamePattern = '^\$I[0-9A-Z]{6}(\.|$)'; BelowWindowsOld = $false }
    @{ Role = 'Jump List'; Tools = @('JLECmd'); HostFolder = 'Users\*\AppData\Roaming\Microsoft\Windows\Recent\AutomaticDestinations'; FoldersBelow = $false; NotBelow = 'Users\Default'
        NamePattern = '^[0-9a-f]+\.automaticDestinations-ms$'; BelowWindowsOld = $true }
    @{ Role = 'Jump List'; Tools = @('JLECmd'); HostFolder = 'Users\*\AppData\Roaming\Microsoft\Windows\Recent\CustomDestinations'; FoldersBelow = $false; NotBelow = 'Users\Default'
        NamePattern = '^[0-9a-f]+\.customDestinations-ms$'; BelowWindowsOld = $true }
    @{ Role = 'shortcut file'; Tools = @('LECmd'); HostFolder = 'Users\*'; FoldersBelow = $true; NotBelow = $null; NamePattern = '^(?!\$R[0-9A-Z]{6}\.lnk$).*\.lnk$'; BelowWindowsOld = $true }
    @{ Role = 'shortcut file'; Tools = @('LECmd'); HostFolder = 'ProgramData\Microsoft\Windows\Start Menu'; FoldersBelow = $true; NotBelow = $null
        NamePattern = '^(?!\$R[0-9A-Z]{6}\.lnk$).*\.lnk$'; BelowWindowsOld = $true }
)

# The Startup folders, a user's own and that of all users, in the form of
# $FilesToReadRules, of any name: each file directly in one is opened at a logon (the knowledge
# base, inferred). A shortcut there is LECmd's, by the rules above. Of any other
# file the name, the place and the times tell what noctuary says of it: it is
# taken from a collection's listing, its content not read (Get-StartupFile).
$StartupFolders = @(
    @{ HostFolder = 'Users\*\AppData\Roaming\Microsoft\Windows\Start Menu\Programs\Startup'; FoldersBelow = $false; NotBelow = $null; BelowWindowsOld = $true }
    @{ HostFolder = 'ProgramData\Microsoft\Windows\Start Menu\Programs\Startup'; FoldersBelow = $false; NotBelow = $null; BelowWindowsOld = $true }
)
