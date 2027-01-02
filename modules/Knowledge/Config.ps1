# SPDX-License-Identifier: 0BSD
# Copyright (C) 2026 by outis
#
# Tables and settings of noctuary, read by noctuary.ps1; not a script to run.

# Change t-csv.
# The CSV files the tools write, as tested: a file with another header is not
# read, and a record that is not of its form is a problem, never a row
# (Read-ToolCsv). One row a header; each tool's rows come with the change that
# reads it:
#   Tool        - the tool's name, as $ToolTable gives it
#   Table       - noctuary's name for what the file holds; two headers of one
#                 table share it
#   NamePattern - the file's name after the 14 digits of its time stamp and _,
#                 a regular expression, letter case aside
#   Header      - every column, in order, letter case included
#   Keep        - the columns read; any other is never looked at
#   Times       - those of Keep that hold a time, each to its form
#                 ($ToolTimeForms); @{} for none
#   NoTime      - the texts that stand for no time, compared exactly
#   JoinBy      - the columns the two readings of a dirty hive are joined by
#                 (Join-HiveReading); @() where they are not
# AppCompatCacheParser's: the knowledge base, 2026.11.0. The place
# of an entry in its cache moves when one is added, so nothing is joined by it.
# SrumECmd's (the knowledge base: run, 2026.11.0): 1601 is an
# EndTime of 0, 0001 a time that is no valid one, 1970 the time of a program
# that has none, such as System (inferred, its code).
# AmcacheParser's file entries, 2026.11.0 (the knowledge base: the
# headers run, the names, the zone and year 1 inferred). A hive with the older
# keys alone gives the newer names with the older headers, so the header
# decides. The entry's key time is no key of JoinBy: it moves when Windows
# writes the entries again. A database is read once. LinkDate, a program file's
# own word, is kept as text.
# RBCmd's, 2026.11.0 (the knowledge base: the header and the form of the time run,
# what the columns hold inferred): year 1 is a deletion time that is no valid one,
# 1601 one of 0. Removed is of the older INFO2 files alone, and is not kept.
$ToolCsvForms = @(
    @{ Tool = 'AppCompatCacheParser'; Table = 'cache entries'; NamePattern = '_AppCompatCache\.csv$'
        Header = @('ControlSet', 'CacheEntryPosition', 'Path', 'LastModifiedTimeUTC', 'Executed', 'Duplicate', 'SourceFile', 'FromSlack')
        Keep = @('ControlSet', 'CacheEntryPosition', 'Path', 'LastModifiedTimeUTC', 'Executed', 'FromSlack')
        Times = @{ LastModifiedTimeUTC = 'csv' }; NoTime = @()
        JoinBy = @('ControlSet', 'Path', 'LastModifiedTimeUTC', 'Executed', 'FromSlack') }
    @{ Tool = 'SrumECmd'; Table = 'AppTimelineProvider'; NamePattern = '^SrumECmd_AppTimelineProvider_Output\.csv$'
        Header = @('Id', 'Timestamp', 'ExeInfo', 'ExeInfoDescription', 'ExeTimestamp', 'SidType', 'Sid', 'UserName', 'UserId', 'AppId', 'EndTime', 'DurationMs'
            'InFocusS', 'PsmForegroundS', 'UserInputS', 'KeyboardInputS', 'MouseInputS', 'DisplayRequiredS', 'AudioInS', 'AudioOutS')
        Keep = @('ExeInfo', 'ExeInfoDescription', 'ExeTimestamp', 'Sid', 'EndTime', 'DurationMs'); Times = @{ EndTime = 'csv'; ExeTimestamp = 'srum-exe' }
        NoTime = @('0001-01-01T00:00:00.0000000', '1601-01-01T00:00:00.0000000', '01/01/1970 00:00:00 +00:00'); JoinBy = @() }
    @{ Tool = 'SrumECmd'; Table = 'AppResourceUseInfo'; NamePattern = '^SrumECmd_AppResourceUseInfo_Output\.csv$'
        Header = @('Id', 'Timestamp', 'ExeInfo', 'ExeInfoDescription', 'ExeTimestamp', 'SidType', 'Sid', 'UserName', 'UserId', 'AppId', 'BackgroundBytesRead'
            'BackgroundBytesWritten', 'BackgroundContextSwitches', 'BackgroundCycleTime', 'BackgroundNumberOfFlushes', 'BackgroundNumReadOperations'
            'BackgroundNumWriteOperations', 'FaceTime', 'ForegroundBytesRead', 'ForegroundBytesWritten', 'ForegroundContextSwitches', 'ForegroundCycleTime'
            'ForegroundNumberOfFlushes', 'ForegroundNumReadOperations', 'ForegroundNumWriteOperations')
        Keep = @('Timestamp', 'ExeInfo', 'Sid'); Times = @{ Timestamp = 'csv' }
        NoTime = @('0001-01-01T00:00:00.0000000', '1601-01-01T00:00:00.0000000'); JoinBy = @() }
    @{ Tool = 'SrumECmd'; Table = 'NetworkUsages'; NamePattern = '^SrumECmd_NetworkUsages_Output\.csv$'
        Header = @('Id', 'Timestamp', 'ExeInfo', 'ExeInfoDescription', 'ExeTimestamp', 'SidType', 'Sid', 'UserName', 'UserId', 'AppId', 'BytesReceived', 'BytesSent'
            'InterfaceLuid', 'InterfaceType', 'L2ProfileFlags', 'L2ProfileId', 'ProfileName')
        Keep = @('Timestamp', 'ExeInfo', 'Sid', 'BytesReceived', 'BytesSent'); Times = @{ Timestamp = 'csv' }
        NoTime = @('0001-01-01T00:00:00.0000000', '1601-01-01T00:00:00.0000000'); JoinBy = @() }
    @{ Tool = 'AmcacheParser'; Table = 'unassociated files'; NamePattern = '^Amcache_UnassociatedFileEntries\.csv$'
        Header = @('ApplicationName', 'ProgramId', 'FileKeyLastWriteTimestamp', 'SHA1', 'IsOsComponent', 'FullPath', 'Name', 'FileExtension', 'LinkDate',
            'ProductName', 'Size', 'Version', 'ProductVersion', 'LongPathHash', 'BinaryType', 'IsPeFile', 'BinFileVersion', 'BinProductVersion', 'Usn',
            'Language', 'Description', 'OriginalFileName', 'Publisher', 'Sha256', 'KeyName', 'AppxPackageFullName', 'AppxPackageRelativeId')
        Keep = @('ApplicationName', 'ProgramId', 'FileKeyLastWriteTimestamp', 'SHA1', 'FullPath', 'Name', 'LinkDate', 'ProductName', 'Size', 'Version',
            'Description', 'OriginalFileName', 'Publisher', 'KeyName')
        Times = @{ FileKeyLastWriteTimestamp = 'csv' }; NoTime = @('0001-01-01T00:00:00.0000000')
        JoinBy = @('ApplicationName', 'ProgramId', 'SHA1', 'FullPath', 'Name', 'LinkDate', 'ProductName', 'Size', 'Version', 'Description',
            'OriginalFileName', 'Publisher', 'KeyName') }
    @{ Tool = 'AmcacheParser'; Table = 'program files'; NamePattern = '^Amcache_AssociatedFileEntries\.csv$'
        Header = @('ApplicationName', 'ProgramId', 'FileKeyLastWriteTimestamp', 'SHA1', 'IsOsComponent', 'FullPath', 'Name', 'FileExtension', 'LinkDate',
            'ProductName', 'Size', 'Version', 'ProductVersion', 'LongPathHash', 'BinaryType', 'IsPeFile', 'BinFileVersion', 'BinProductVersion', 'Usn',
            'Language', 'Description', 'OriginalFileName', 'Publisher', 'Sha256', 'KeyName', 'AppxPackageFullName', 'AppxPackageRelativeId')
        Keep = @('ApplicationName', 'ProgramId', 'FileKeyLastWriteTimestamp', 'SHA1', 'FullPath', 'Name', 'LinkDate', 'ProductName', 'Size', 'Version',
            'Description', 'OriginalFileName', 'Publisher', 'KeyName')
        Times = @{ FileKeyLastWriteTimestamp = 'csv' }; NoTime = @('0001-01-01T00:00:00.0000000')
        JoinBy = @('ApplicationName', 'ProgramId', 'SHA1', 'FullPath', 'Name', 'LinkDate', 'ProductName', 'Size', 'Version', 'Description',
            'OriginalFileName', 'Publisher', 'KeyName') }
    @{ Tool = 'AmcacheParser'; Table = 'older unassociated files'; NamePattern = '^Amcache_(OldFormat_)?UnassociatedFileEntries\.csv$'
        Header = @('ProgramName', 'ProgramID', 'VolumeID', 'VolumeIDLastWriteTimestamp', 'FileID', 'FileIDLastWriteTimestamp', 'SHA1', 'FullPath',
            'FileExtension', 'MFTEntryNumber', 'MFTSequenceNumber', 'FileSize', 'FileVersionString', 'FileVersionNumber', 'FileDescription',
            'SizeOfImage', 'PEHeaderHash', 'PEHeaderChecksum', 'BinProductVersion', 'BinFileVersion', 'LinkerVersion', 'BinaryType', 'IsLocal',
            'GuessProgramID', 'Created', 'LastModified', 'LastModifiedStore', 'LinkDate', 'LanguageID', 'ProductName', 'CompanyName',
            'SwitchBackContext')
        Keep = @('ProgramName', 'ProgramID', 'FileID', 'FileIDLastWriteTimestamp', 'SHA1', 'FullPath', 'FileSize', 'FileVersionString', 'FileDescription',
            'ProductName', 'CompanyName', 'LinkDate')
        Times = @{ FileIDLastWriteTimestamp = 'csv' }; NoTime = @('0001-01-01T00:00:00.0000000')
        JoinBy = @('ProgramName', 'ProgramID', 'FileID', 'SHA1', 'FullPath', 'FileSize', 'FileVersionString', 'FileDescription', 'ProductName', 'CompanyName',
            'LinkDate') }
    @{ Tool = 'AmcacheParser'; Table = 'older program files'; NamePattern = '^Amcache_(OldFormat_)?AssociatedFileEntries\.csv$'
        Header = @('ProgramName', 'ProgramID', 'ProductName', 'VolumeID', 'CompanyName', 'VolumeIDLastWriteTimestamp', 'FileID', 'FileIDLastWriteTimestamp',
            'SHA1', 'FullPath', 'FileExtension', 'MFTEntryNumber', 'MFTSequenceNumber', 'FileSize', 'FileVersionString', 'FileVersionNumber',
            'FileDescription', 'SwitchBackContext', 'SizeOfImage', 'PEHeaderHash', 'PEHeaderChecksum', 'BinProductVersion', 'BinFileVersion',
            'LinkerVersion', 'BinaryType', 'IsLocal', 'GuessProgramID', 'Created', 'LastModified', 'LastModifiedStore', 'LinkDate', 'LanguageID')
        Keep = @('ProgramName', 'ProgramID', 'FileID', 'FileIDLastWriteTimestamp', 'SHA1', 'FullPath', 'FileSize', 'FileVersionString', 'FileDescription',
            'ProductName', 'CompanyName', 'LinkDate')
        Times = @{ FileIDLastWriteTimestamp = 'csv' }; NoTime = @('0001-01-01T00:00:00.0000000')
        JoinBy = @('ProgramName', 'ProgramID', 'FileID', 'SHA1', 'FullPath', 'FileSize', 'FileVersionString', 'FileDescription', 'ProductName', 'CompanyName',
            'LinkDate') }
    @{ Tool = 'AmcacheParser'; Table = 'database unassociated files'; NamePattern = '^Amcache_Databases_UnassociatedFileEntries\.csv$'
        Header = @('ApplicationName', 'ProgramId', 'FileKeyLastWriteTimestamp', 'SHA1', 'IsOsComponent', 'FullPath', 'Name', 'FileExtension', 'LinkDate',
            'ProductName', 'Size', 'Version', 'ProductVersion', 'LongPathHash', 'BinaryType', 'IsPeFile', 'BinFileVersion', 'BinProductVersion', 'Usn',
            'Language', 'Description', 'OriginalFileName', 'Publisher', 'Sha256', 'KeyName', 'AppxPackageFullName', 'AppxPackageRelativeId')
        Keep = @('ApplicationName', 'ProgramId', 'FileKeyLastWriteTimestamp', 'SHA1', 'FullPath', 'Name', 'LinkDate', 'ProductName', 'Size', 'Version',
            'Description', 'OriginalFileName', 'Publisher', 'KeyName')
        Times = @{ FileKeyLastWriteTimestamp = 'csv' }; NoTime = @('0001-01-01T00:00:00.0000000')
        JoinBy = @() }
    @{ Tool = 'AmcacheParser'; Table = 'database program files'; NamePattern = '^Amcache_Databases_AssociatedFileEntries\.csv$'
        Header = @('ApplicationName', 'ProgramId', 'FileKeyLastWriteTimestamp', 'SHA1', 'IsOsComponent', 'FullPath', 'Name', 'FileExtension', 'LinkDate',
            'ProductName', 'Size', 'Version', 'ProductVersion', 'LongPathHash', 'BinaryType', 'IsPeFile', 'BinFileVersion', 'BinProductVersion', 'Usn',
            'Language', 'Description', 'OriginalFileName', 'Publisher', 'Sha256', 'KeyName', 'AppxPackageFullName', 'AppxPackageRelativeId')
        Keep = @('ApplicationName', 'ProgramId', 'FileKeyLastWriteTimestamp', 'SHA1', 'FullPath', 'Name', 'LinkDate', 'ProductName', 'Size', 'Version',
            'Description', 'OriginalFileName', 'Publisher', 'KeyName')
        Times = @{ FileKeyLastWriteTimestamp = 'csv' }; NoTime = @('0001-01-01T00:00:00.0000000')
        JoinBy = @() }
    @{ Tool = 'RBCmd'; Table = 'deleted items'; NamePattern = '^RBCmd_Output\.csv$'
        Header = @('SourceName', 'FileType', 'FileName', 'FileSize', 'DeletedOn', 'Removed')
        Keep = @('SourceName', 'FileType', 'FileName', 'FileSize', 'DeletedOn'); Times = @{ DeletedOn = 'csv' }
        NoTime = @('0001-01-01T00:00:00.0000000', '1601-01-01T00:00:00.0000000'); JoinBy = @() }
)

# What noctuary does with what a tool wrote, so that no filter of its own
# leaves out something it uses: a run stops at its start where one does
# (Get-RecordUseGap). A step that uses a table or a column has its row here;
# the host facts' registry values are not here, their own tests name them.
#   Tool    - the tool's name
#   Table   - a Table of $ToolCsvForms; for RECmd a Fact of its batch file
#   Columns - the columns used; @() for RECmd, whose JSON is read whole
#   UsedFor - what for, in words
$RecordUses = @(
    @{ Tool = 'RECmd'; Table = 'BAM'; Columns = @(); UsedFor = 'a program that was running' }
    @{ Tool = 'RECmd'; Table = 'ShimCache'; Columns = @(); UsedFor = 'the count of the cache''s entries, and when its key was last written' }
    @{ Tool = 'AppCompatCacheParser'; Table = 'cache entries'; Columns = @('ControlSet', 'Path', 'LastModifiedTimeUTC', 'Executed', 'FromSlack'); UsedFor = 'the look-up by path, and the programs no row names' }
    @{ Tool = 'SrumECmd'; Table = 'AppTimelineProvider'; Columns = @('ExeInfo', 'Sid', 'EndTime', 'DurationMs'); UsedFor = 'the account a run ran as, and the use of a program it alone names' }
    @{ Tool = 'SrumECmd'; Table = 'AppResourceUseInfo'; Columns = @('Timestamp', 'ExeInfo', 'Sid'); UsedFor = 'the use of a program or an app in a period' }
    @{ Tool = 'SrumECmd'; Table = 'NetworkUsages'; Columns = @('Timestamp', 'ExeInfo', 'Sid', 'BytesReceived', 'BytesSent'); UsedFor = 'the bytes a use sent and received' }
    @{ Tool = 'AmcacheParser'; Table = 'unassociated files'; Columns = @('SHA1', 'FullPath', 'FileKeyLastWriteTimestamp', 'Size', 'OriginalFileName', 'ProductName', 'Publisher', 'Version'); UsedFor = 'the look-up by path, and a file recorded' }
    @{ Tool = 'AmcacheParser'; Table = 'program files'; Columns = @('SHA1', 'FullPath', 'FileKeyLastWriteTimestamp', 'Size', 'OriginalFileName', 'ProductName', 'Publisher', 'Version'); UsedFor = 'the look-up by path, and a file recorded' }
    @{ Tool = 'AmcacheParser'; Table = 'older unassociated files'; Columns = @('SHA1', 'FullPath', 'FileIDLastWriteTimestamp', 'FileSize', 'ProductName', 'CompanyName', 'FileVersionString'); UsedFor = 'the look-up by path, and a file recorded' }
    @{ Tool = 'AmcacheParser'; Table = 'older program files'; Columns = @('SHA1', 'FullPath', 'FileIDLastWriteTimestamp', 'FileSize', 'ProductName', 'CompanyName', 'FileVersionString'); UsedFor = 'the look-up by path, and a file recorded' }
    @{ Tool = 'AmcacheParser'; Table = 'database unassociated files'; Columns = @('SHA1', 'FullPath', 'FileKeyLastWriteTimestamp', 'Size', 'OriginalFileName', 'ProductName', 'Publisher', 'Version'); UsedFor = 'the look-up by path, and a file recorded' }
    @{ Tool = 'AmcacheParser'; Table = 'database program files'; Columns = @('SHA1', 'FullPath', 'FileKeyLastWriteTimestamp', 'Size', 'OriginalFileName', 'ProductName', 'Publisher', 'Version'); UsedFor = 'the look-up by path, and a file recorded' }
    @{ Tool = 'RECmd'; Table = 'UserAssist'; Columns = @(); UsedFor = 'launches asked for in the shell' }
    @{ Tool = 'RECmd'; Table = 'RecentApps'; Columns = @(); UsedFor = 'launches asked for in the shell' }
    @{ Tool = 'RECmd'; Table = 'RunMRU'; Columns = @(); UsedFor = 'commands opened from the Run box' }
    @{ Tool = 'RECmd'; Table = 'MUICache'; Columns = @(); UsedFor = 'the look-up by path, and the programs no row names' }
    @{ Tool = 'RECmd'; Table = 'program folders'; Columns = @(); UsedFor = 'the path of a known folder, and the indicators that name one' }
    @{ Tool = 'RECmd'; Table = 'shortcut folders'; Columns = @(); UsedFor = 'the path of a known folder' }
    @{ Tool = 'RECmd'; Table = 'profiles'; Columns = @(); UsedFor = 'whose profile a hive is' }
    @{ Tool = 'RECmd'; Table = 'upgrade'; Columns = @(); UsedFor = 'the times that an upgrade of Windows wrote to ShellBags' }
    @{ Tool = 'RBCmd'; Table = 'deleted items'; Columns = @('SourceName', 'FileType', 'FileName', 'FileSize', 'DeletedOn'); UsedFor = 'what a $I file says was deleted, and the judgement of that file' }
)

# Change 1-recmd.
# The registry values noctuary reads are in its batch file for RECmd
# ($HiveBatchFileName), whose comments say what each field of an entry is and
# what the entries rest on. Empty until a run reads the file
# (Invoke-HiveBatchFileReading):
#   Bytes   - the file's, whose SHA-256 was checked: a run writes them into its
#             run folder, for RECmd to read
#   Entries - its entries, a row each (ConvertFrom-HiveBatchText)
$HiveBatchFile = $null
# The fact of the entries that are the evidence that a hive was read.
$HiveReadFact = 'hive read'

# Change 1-evtx-run.
# The events a run reads, one row an event ID: each event of $RecordKinds
# (Test-TableReference). The tables' script writes the rows.
#   EventId             - the event ID alone: a record's provider is tested
#                         with $RecordKinds
#   WindowOnTimeCreated - whether the date window may leave the record out as
#                         it is read, by its TimeCreated; $false where a
#                         record outside it can still be needed (ADR 0004: one
#                         that bounds an active window), which is then kept
#                         and marked
$EventsToRead = @(
    @{ EventId = 1; WindowOnTimeCreated = $false }
    @{ EventId = 2; WindowOnTimeCreated = $false }
    @{ EventId = 3; WindowOnTimeCreated = $false }
    @{ EventId = 4; WindowOnTimeCreated = $false }
    @{ EventId = 5; WindowOnTimeCreated = $false }
    @{ EventId = 6; WindowOnTimeCreated = $false }
    @{ EventId = 7; WindowOnTimeCreated = $false }
    @{ EventId = 8; WindowOnTimeCreated = $false }
    @{ EventId = 9; WindowOnTimeCreated = $false }
    @{ EventId = 10; WindowOnTimeCreated = $false }
    @{ EventId = 11; WindowOnTimeCreated = $false }
    @{ EventId = 12; WindowOnTimeCreated = $false }
    @{ EventId = 13; WindowOnTimeCreated = $false }
    @{ EventId = 14; WindowOnTimeCreated = $false }
    @{ EventId = 15; WindowOnTimeCreated = $false }
    @{ EventId = 16; WindowOnTimeCreated = $false }
    @{ EventId = 17; WindowOnTimeCreated = $false }
    @{ EventId = 18; WindowOnTimeCreated = $false }
    @{ EventId = 21; WindowOnTimeCreated = $false }
    @{ EventId = 22; WindowOnTimeCreated = $false }
    @{ EventId = 23; WindowOnTimeCreated = $false }
    @{ EventId = 24; WindowOnTimeCreated = $false }
    @{ EventId = 25; WindowOnTimeCreated = $false }
    @{ EventId = 26; WindowOnTimeCreated = $false }
    @{ EventId = 27; WindowOnTimeCreated = $false }
    @{ EventId = 29; WindowOnTimeCreated = $false }
    @{ EventId = 39; WindowOnTimeCreated = $false }
    @{ EventId = 40; WindowOnTimeCreated = $false }
    @{ EventId = 41; WindowOnTimeCreated = $false }
    @{ EventId = 42; WindowOnTimeCreated = $false }
    @{ EventId = 51; WindowOnTimeCreated = $false }
    @{ EventId = 65; WindowOnTimeCreated = $false }
    @{ EventId = 66; WindowOnTimeCreated = $false }
    @{ EventId = 91; WindowOnTimeCreated = $false }
    @{ EventId = 98; WindowOnTimeCreated = $false }
    @{ EventId = 100; WindowOnTimeCreated = $false }
    @{ EventId = 101; WindowOnTimeCreated = $false }
    @{ EventId = 102; WindowOnTimeCreated = $false }
    @{ EventId = 103; WindowOnTimeCreated = $false }
    @{ EventId = 104; WindowOnTimeCreated = $false }
    @{ EventId = 106; WindowOnTimeCreated = $false }
    @{ EventId = 107; WindowOnTimeCreated = $false }
    @{ EventId = 109; WindowOnTimeCreated = $false }
    @{ EventId = 110; WindowOnTimeCreated = $false }
    @{ EventId = 111; WindowOnTimeCreated = $false }
    @{ EventId = 119; WindowOnTimeCreated = $false }
    @{ EventId = 129; WindowOnTimeCreated = $false }
    @{ EventId = 131; WindowOnTimeCreated = $false }
    @{ EventId = 140; WindowOnTimeCreated = $false }
    @{ EventId = 141; WindowOnTimeCreated = $false }
    @{ EventId = 142; WindowOnTimeCreated = $false }
    @{ EventId = 145; WindowOnTimeCreated = $false }
    @{ EventId = 161; WindowOnTimeCreated = $false }
    @{ EventId = 200; WindowOnTimeCreated = $false }
    @{ EventId = 201; WindowOnTimeCreated = $false }
    @{ EventId = 202; WindowOnTimeCreated = $false }
    @{ EventId = 203; WindowOnTimeCreated = $false }
    @{ EventId = 226; WindowOnTimeCreated = $false }
    @{ EventId = 258; WindowOnTimeCreated = $false }
    @{ EventId = 261; WindowOnTimeCreated = $false }
    @{ EventId = 300; WindowOnTimeCreated = $false }
    @{ EventId = 306; WindowOnTimeCreated = $false }
    @{ EventId = 328; WindowOnTimeCreated = $false }
    @{ EventId = 329; WindowOnTimeCreated = $false }
    @{ EventId = 330; WindowOnTimeCreated = $false }
    @{ EventId = 400; WindowOnTimeCreated = $false }
    @{ EventId = 403; WindowOnTimeCreated = $false }
    @{ EventId = 600; WindowOnTimeCreated = $false }
    @{ EventId = 800; WindowOnTimeCreated = $false }
    @{ EventId = 1000; WindowOnTimeCreated = $false }
    @{ EventId = 1001; WindowOnTimeCreated = $false }
    @{ EventId = 1002; WindowOnTimeCreated = $false }
    @{ EventId = 1003; WindowOnTimeCreated = $false }
    @{ EventId = 1005; WindowOnTimeCreated = $false }
    @{ EventId = 1006; WindowOnTimeCreated = $false }
    @{ EventId = 1007; WindowOnTimeCreated = $false }
    @{ EventId = 1008; WindowOnTimeCreated = $false }
    @{ EventId = 1010; WindowOnTimeCreated = $false }
    @{ EventId = 1013; WindowOnTimeCreated = $false }
    @{ EventId = 1015; WindowOnTimeCreated = $false }
    @{ EventId = 1022; WindowOnTimeCreated = $false }
    @{ EventId = 1024; WindowOnTimeCreated = $false }
    @{ EventId = 1025; WindowOnTimeCreated = $false }
    @{ EventId = 1026; WindowOnTimeCreated = $false }
    @{ EventId = 1027; WindowOnTimeCreated = $false }
    @{ EventId = 1028; WindowOnTimeCreated = $false }
    @{ EventId = 1029; WindowOnTimeCreated = $false }
    @{ EventId = 1033; WindowOnTimeCreated = $false }
    @{ EventId = 1034; WindowOnTimeCreated = $false }
    @{ EventId = 1074; WindowOnTimeCreated = $false }
    @{ EventId = 1100; WindowOnTimeCreated = $false }
    @{ EventId = 1102; WindowOnTimeCreated = $false }
    @{ EventId = 1103; WindowOnTimeCreated = $false }
    @{ EventId = 1104; WindowOnTimeCreated = $false }
    @{ EventId = 1105; WindowOnTimeCreated = $false }
    @{ EventId = 1116; WindowOnTimeCreated = $false }
    @{ EventId = 1117; WindowOnTimeCreated = $false }
    @{ EventId = 1118; WindowOnTimeCreated = $false }
    @{ EventId = 1119; WindowOnTimeCreated = $false }
    @{ EventId = 1149; WindowOnTimeCreated = $false }
    @{ EventId = 1401; WindowOnTimeCreated = $false }
    @{ EventId = 1402; WindowOnTimeCreated = $false }
    @{ EventId = 2001; WindowOnTimeCreated = $false }
    @{ EventId = 2003; WindowOnTimeCreated = $false }
    @{ EventId = 2004; WindowOnTimeCreated = $false }
    @{ EventId = 2010; WindowOnTimeCreated = $false }
    @{ EventId = 2100; WindowOnTimeCreated = $false }
    @{ EventId = 2102; WindowOnTimeCreated = $false }
    @{ EventId = 2105; WindowOnTimeCreated = $false }
    @{ EventId = 2106; WindowOnTimeCreated = $false }
    @{ EventId = 3002; WindowOnTimeCreated = $false }
    @{ EventId = 4004; WindowOnTimeCreated = $false }
    @{ EventId = 4100; WindowOnTimeCreated = $false }
    @{ EventId = 4103; WindowOnTimeCreated = $false }
    @{ EventId = 4104; WindowOnTimeCreated = $false }
    @{ EventId = 4105; WindowOnTimeCreated = $false }
    @{ EventId = 4106; WindowOnTimeCreated = $false }
    @{ EventId = 4608; WindowOnTimeCreated = $false }
    @{ EventId = 4616; WindowOnTimeCreated = $false }
    @{ EventId = 4624; WindowOnTimeCreated = $false }
    @{ EventId = 4625; WindowOnTimeCreated = $false }
    @{ EventId = 4627; WindowOnTimeCreated = $false }
    @{ EventId = 4634; WindowOnTimeCreated = $false }
    @{ EventId = 4647; WindowOnTimeCreated = $false }
    @{ EventId = 4648; WindowOnTimeCreated = $false }
    @{ EventId = 4649; WindowOnTimeCreated = $false }
    @{ EventId = 4656; WindowOnTimeCreated = $false }
    @{ EventId = 4657; WindowOnTimeCreated = $false }
    @{ EventId = 4658; WindowOnTimeCreated = $false }
    @{ EventId = 4660; WindowOnTimeCreated = $false }
    @{ EventId = 4662; WindowOnTimeCreated = $false }
    @{ EventId = 4663; WindowOnTimeCreated = $false }
    @{ EventId = 4670; WindowOnTimeCreated = $false }
    @{ EventId = 4672; WindowOnTimeCreated = $false }
    @{ EventId = 4673; WindowOnTimeCreated = $false }
    @{ EventId = 4674; WindowOnTimeCreated = $false }
    @{ EventId = 4688; WindowOnTimeCreated = $false }
    @{ EventId = 4689; WindowOnTimeCreated = $false }
    @{ EventId = 4692; WindowOnTimeCreated = $false }
    @{ EventId = 4693; WindowOnTimeCreated = $false }
    @{ EventId = 4694; WindowOnTimeCreated = $false }
    @{ EventId = 4695; WindowOnTimeCreated = $false }
    @{ EventId = 4697; WindowOnTimeCreated = $false }
    @{ EventId = 4698; WindowOnTimeCreated = $false }
    @{ EventId = 4699; WindowOnTimeCreated = $false }
    @{ EventId = 4700; WindowOnTimeCreated = $false }
    @{ EventId = 4701; WindowOnTimeCreated = $false }
    @{ EventId = 4702; WindowOnTimeCreated = $false }
    @{ EventId = 4719; WindowOnTimeCreated = $false }
    @{ EventId = 4720; WindowOnTimeCreated = $false }
    @{ EventId = 4722; WindowOnTimeCreated = $false }
    @{ EventId = 4723; WindowOnTimeCreated = $false }
    @{ EventId = 4724; WindowOnTimeCreated = $false }
    @{ EventId = 4725; WindowOnTimeCreated = $false }
    @{ EventId = 4726; WindowOnTimeCreated = $false }
    @{ EventId = 4727; WindowOnTimeCreated = $false }
    @{ EventId = 4728; WindowOnTimeCreated = $false }
    @{ EventId = 4729; WindowOnTimeCreated = $false }
    @{ EventId = 4730; WindowOnTimeCreated = $false }
    @{ EventId = 4731; WindowOnTimeCreated = $false }
    @{ EventId = 4732; WindowOnTimeCreated = $false }
    @{ EventId = 4733; WindowOnTimeCreated = $false }
    @{ EventId = 4734; WindowOnTimeCreated = $false }
    @{ EventId = 4735; WindowOnTimeCreated = $false }
    @{ EventId = 4737; WindowOnTimeCreated = $false }
    @{ EventId = 4738; WindowOnTimeCreated = $false }
    @{ EventId = 4740; WindowOnTimeCreated = $false }
    @{ EventId = 4741; WindowOnTimeCreated = $false }
    @{ EventId = 4742; WindowOnTimeCreated = $false }
    @{ EventId = 4743; WindowOnTimeCreated = $false }
    @{ EventId = 4744; WindowOnTimeCreated = $false }
    @{ EventId = 4745; WindowOnTimeCreated = $false }
    @{ EventId = 4746; WindowOnTimeCreated = $false }
    @{ EventId = 4747; WindowOnTimeCreated = $false }
    @{ EventId = 4748; WindowOnTimeCreated = $false }
    @{ EventId = 4749; WindowOnTimeCreated = $false }
    @{ EventId = 4750; WindowOnTimeCreated = $false }
    @{ EventId = 4751; WindowOnTimeCreated = $false }
    @{ EventId = 4752; WindowOnTimeCreated = $false }
    @{ EventId = 4753; WindowOnTimeCreated = $false }
    @{ EventId = 4754; WindowOnTimeCreated = $false }
    @{ EventId = 4755; WindowOnTimeCreated = $false }
    @{ EventId = 4756; WindowOnTimeCreated = $false }
    @{ EventId = 4757; WindowOnTimeCreated = $false }
    @{ EventId = 4758; WindowOnTimeCreated = $false }
    @{ EventId = 4759; WindowOnTimeCreated = $false }
    @{ EventId = 4760; WindowOnTimeCreated = $false }
    @{ EventId = 4761; WindowOnTimeCreated = $false }
    @{ EventId = 4762; WindowOnTimeCreated = $false }
    @{ EventId = 4763; WindowOnTimeCreated = $false }
    @{ EventId = 4767; WindowOnTimeCreated = $false }
    @{ EventId = 4768; WindowOnTimeCreated = $false }
    @{ EventId = 4769; WindowOnTimeCreated = $false }
    @{ EventId = 4770; WindowOnTimeCreated = $false }
    @{ EventId = 4771; WindowOnTimeCreated = $false }
    @{ EventId = 4776; WindowOnTimeCreated = $false }
    @{ EventId = 4778; WindowOnTimeCreated = $false }
    @{ EventId = 4779; WindowOnTimeCreated = $false }
    @{ EventId = 4781; WindowOnTimeCreated = $false }
    @{ EventId = 4798; WindowOnTimeCreated = $false }
    @{ EventId = 4799; WindowOnTimeCreated = $false }
    @{ EventId = 4800; WindowOnTimeCreated = $false }
    @{ EventId = 4801; WindowOnTimeCreated = $false }
    @{ EventId = 4802; WindowOnTimeCreated = $false }
    @{ EventId = 4803; WindowOnTimeCreated = $false }
    @{ EventId = 4902; WindowOnTimeCreated = $false }
    @{ EventId = 4929; WindowOnTimeCreated = $false }
    @{ EventId = 4964; WindowOnTimeCreated = $false }
    @{ EventId = 5001; WindowOnTimeCreated = $false }
    @{ EventId = 5004; WindowOnTimeCreated = $false }
    @{ EventId = 5007; WindowOnTimeCreated = $false }
    @{ EventId = 5010; WindowOnTimeCreated = $false }
    @{ EventId = 5012; WindowOnTimeCreated = $false }
    @{ EventId = 5013; WindowOnTimeCreated = $false }
    @{ EventId = 5031; WindowOnTimeCreated = $false }
    @{ EventId = 5136; WindowOnTimeCreated = $false }
    @{ EventId = 5137; WindowOnTimeCreated = $false }
    @{ EventId = 5138; WindowOnTimeCreated = $false }
    @{ EventId = 5139; WindowOnTimeCreated = $false }
    @{ EventId = 5140; WindowOnTimeCreated = $false }
    @{ EventId = 5141; WindowOnTimeCreated = $false }
    @{ EventId = 5142; WindowOnTimeCreated = $false }
    @{ EventId = 5143; WindowOnTimeCreated = $false }
    @{ EventId = 5144; WindowOnTimeCreated = $false }
    @{ EventId = 5145; WindowOnTimeCreated = $false }
    @{ EventId = 5150; WindowOnTimeCreated = $false }
    @{ EventId = 5151; WindowOnTimeCreated = $false }
    @{ EventId = 5152; WindowOnTimeCreated = $false }
    @{ EventId = 5153; WindowOnTimeCreated = $false }
    @{ EventId = 5154; WindowOnTimeCreated = $false }
    @{ EventId = 5155; WindowOnTimeCreated = $false }
    @{ EventId = 5156; WindowOnTimeCreated = $false }
    @{ EventId = 5157; WindowOnTimeCreated = $false }
    @{ EventId = 5158; WindowOnTimeCreated = $false }
    @{ EventId = 5159; WindowOnTimeCreated = $false }
    @{ EventId = 5168; WindowOnTimeCreated = $false }
    @{ EventId = 5857; WindowOnTimeCreated = $false }
    @{ EventId = 5860; WindowOnTimeCreated = $false }
    @{ EventId = 5861; WindowOnTimeCreated = $false }
    @{ EventId = 6005; WindowOnTimeCreated = $false }
    @{ EventId = 6006; WindowOnTimeCreated = $false }
    @{ EventId = 6008; WindowOnTimeCreated = $false }
    @{ EventId = 6100; WindowOnTimeCreated = $false }
    @{ EventId = 6416; WindowOnTimeCreated = $false }
    @{ EventId = 6422; WindowOnTimeCreated = $false }
    @{ EventId = 6423; WindowOnTimeCreated = $false }
    @{ EventId = 7001; WindowOnTimeCreated = $false }
    @{ EventId = 7002; WindowOnTimeCreated = $false }
    @{ EventId = 7009; WindowOnTimeCreated = $false }
    @{ EventId = 7034; WindowOnTimeCreated = $false }
    @{ EventId = 7035; WindowOnTimeCreated = $false }
    @{ EventId = 7036; WindowOnTimeCreated = $false }
    @{ EventId = 7040; WindowOnTimeCreated = $false }
    @{ EventId = 7045; WindowOnTimeCreated = $false }
    @{ EventId = 8001; WindowOnTimeCreated = $false }
    @{ EventId = 8002; WindowOnTimeCreated = $false }
    @{ EventId = 8003; WindowOnTimeCreated = $false }
    @{ EventId = 8004; WindowOnTimeCreated = $false }
    @{ EventId = 8193; WindowOnTimeCreated = $false }
    @{ EventId = 8194; WindowOnTimeCreated = $false }
    @{ EventId = 8197; WindowOnTimeCreated = $false }
    @{ EventId = 9009; WindowOnTimeCreated = $false }
    @{ EventId = 10000; WindowOnTimeCreated = $false }
    @{ EventId = 10028; WindowOnTimeCreated = $false }
    @{ EventId = 11000; WindowOnTimeCreated = $false }
    @{ EventId = 11707; WindowOnTimeCreated = $false }
    @{ EventId = 11708; WindowOnTimeCreated = $false }
    @{ EventId = 11724; WindowOnTimeCreated = $false }
    @{ EventId = 20001; WindowOnTimeCreated = $false }
    @{ EventId = 20003; WindowOnTimeCreated = $false }
    @{ EventId = 30803; WindowOnTimeCreated = $false }
    @{ EventId = 31001; WindowOnTimeCreated = $false }
    @{ EventId = 31010; WindowOnTimeCreated = $false }
    @{ EventId = 40961; WindowOnTimeCreated = $false }
    @{ EventId = 40962; WindowOnTimeCreated = $false }
    @{ EventId = 53504; WindowOnTimeCreated = $false }
)

# What the time of a record taken in is the end of, as Via in $TakenInRules has
# it: a logon session, whose end gives its row no period, since it is not shown
# to be the user's sign-out. The other end: $ConnectionEndedVia.
$LogonSessionEndedVia = 'logon session ended'

# Stage 2: 2-row-values/reading
# The releases a run can read: those the knowledge base was asked for the
# zones of times on, one by one. A host's release, where
# determined, is written as here. Where it is not, a time field counts as UTC,
# and a trace held on some releases as held, only if every one of these is
# among its releases; a time field of a build between two releases, if both are
# ($ReleaseBuilds).
$ReadableReleases = @(
    'Windows 7', 'Windows 8', 'Windows 8.1', 'Windows 10 1507', 'Windows 10 1511', 'Windows 10 1607', 'Windows 10 1703'
    'Windows 10 1709', 'Windows 10 1803', 'Windows 10 1809', 'Windows 10 1903', 'Windows 10 1909', 'Windows 10 2004'
    'Windows 10 20H2', 'Windows 10 21H1', 'Windows 10 21H2', 'Windows 10 22H2', 'Windows 11 21H2', 'Windows 11 22H2'
    'Windows 11 23H2', 'Windows 11 24H2', 'Windows 11 25H2', 'Windows 11 26H1', 'Windows 11 26H2'
    'Windows Server 2008 R2', 'Windows Server 2012', 'Windows Server 2012 R2', 'Windows Server 2016'
    'Windows Server 2019', 'Windows Server 2022', 'Windows Server 2025'
)

# The build of each of them that the knowledge base gives one for, those from
# Windows 10 on. By it a host of a build between two releases of its own line,
# client or server, is told (Get-ReleaseNeighbour): what both hold is expected
# there, and of it the zone of a time alone is used (ADR 0001).
$ReleaseBuilds = @(
    @{ Release = 'Windows 10 1507'; Build = 10240 }
    @{ Release = 'Windows 10 1511'; Build = 10586 }
    @{ Release = 'Windows 10 1607'; Build = 14393 }
    @{ Release = 'Windows 10 1703'; Build = 15063 }
    @{ Release = 'Windows 10 1709'; Build = 16299 }
    @{ Release = 'Windows 10 1803'; Build = 17134 }
    @{ Release = 'Windows 10 1809'; Build = 17763 }
    @{ Release = 'Windows 10 1903'; Build = 18362 }
    @{ Release = 'Windows 10 1909'; Build = 18363 }
    @{ Release = 'Windows 10 2004'; Build = 19041 }
    @{ Release = 'Windows 10 20H2'; Build = 19042 }
    @{ Release = 'Windows 10 21H1'; Build = 19043 }
    @{ Release = 'Windows 10 21H2'; Build = 19044 }
    @{ Release = 'Windows 10 22H2'; Build = 19045 }
    @{ Release = 'Windows 11 21H2'; Build = 22000 }
    @{ Release = 'Windows 11 22H2'; Build = 22621 }
    @{ Release = 'Windows 11 23H2'; Build = 22631 }
    @{ Release = 'Windows 11 24H2'; Build = 26100 }
    @{ Release = 'Windows 11 25H2'; Build = 26200 }
    @{ Release = 'Windows 11 26H1'; Build = 28000 }
    @{ Release = 'Windows 11 26H2'; Build = 26300 }
    @{ Release = 'Windows Server 2016'; Build = 14393 }
    @{ Release = 'Windows Server 2019'; Build = 17763 }
    @{ Release = 'Windows Server 2022'; Build = 20348 }
    @{ Release = 'Windows Server 2025'; Build = 26100 }
)

# Stage 2: 2-joins/engine
# The kinds of record that are at one of several kinds of action and do not say
# at which: each goes to the nearest of Actions its join rules tie it to, and to
# neither of two equally near. One that goes to none shows the action Otherwise.
#   A BAM value is at a program's start or at its exit (the knowledge base,
#   inferred).
#   A launch asked for in the shell is beside the program's start, or shows only
#   that it was asked for (there, inferred). A shortcut's value is tied to
#   no start itself, and goes with the launch that was made through it.
# The kinds choose in this order, each by the events and the first record of an
# action, never by one another. Those of one Otherwise that a join rule ties as
# that action choose as one: a launch that both keys of a user's hive hold.
$EitherActionRecords = @(
    @{ RecordKind = 'BAM value'; Actions = @('process created', 'process exited'); Otherwise = 'program running'; Grade = 'inferred'
       RestsOn = 'the record that shows the action' }
    @{ RecordKind = 'UserAssist value'; Actions = @('process created'); Otherwise = 'program launch asked for'; Grade = 'inferred'
       RestsOn = 'the record that shows the action' }
    @{ RecordKind = 'RecentApps entry'; Actions = @('process created'); Otherwise = 'program launch asked for'; Grade = 'inferred'
       RestsOn = 'the record that shows the action' }
    @{ RecordKind = 'UserAssist shortcut'; Actions = @('process created'); Otherwise = 'program launch asked for'; Grade = 'inferred'
       RestsOn = 'the record that shows the action' }
)

# Stage 2: 2-logon-sessions/accounts
# Whose account an action is put down to where the owner's decision says it,
# not an acting role: the account in Field, of the RecordKind record, for
# Action and every narrower kind. RequesterField: the account that asked for
# it, for Details; '' for none. SidBegins: the row holds only for an account
# whose SID begins with one of these; none for any. Caveat: what a row put down
# by this one says of what that shows; '' for nothing. DecidedBy: by whom, and
# when.
$AttributionFields = @(
    @{ Action = 'logon'; RecordKind = 'Security 4624'; Field = 'TargetUserName'; RequesterField = 'SubjectUserName'; SidBegins = @(); Caveat = ''; DecidedBy = 'owner 2026-12-21' }
    @{ Action = 'logoff'; RecordKind = 'Security 4634'; Field = 'TargetUserName'; RequesterField = ''; SidBegins = @(); Caveat = ''; DecidedBy = 'owner 2026-12-21' }
    @{ Action = 'logoff'; RecordKind = 'Security 4647'; Field = 'TargetUserName'; RequesterField = ''; SidBegins = @(); Caveat = ''; DecidedBy = 'owner 2026-12-21' }
    @{ Action = 'remote desktop session reconnected'; RecordKind = 'Security 4778'; Field = 'AccountName'; RequesterField = ''; SidBegins = @(); Caveat = ''; DecidedBy = 'owner 2026-12-21' }
    @{ Action = 'remote desktop session disconnected'; RecordKind = 'Security 4779'; Field = 'AccountName'; RequesterField = ''; SidBegins = @(); Caveat = ''; DecidedBy = 'owner 2026-12-21' }
    @{ Action = 'console session switched back to'; RecordKind = 'Security 4778'; Field = 'AccountName'; RequesterField = ''; SidBegins = @(); Caveat = ''; DecidedBy = 'owner 2026-12-21' }
    @{ Action = 'console session switched away from'; RecordKind = 'Security 4779'; Field = 'AccountName'; RequesterField = ''; SidBegins = @(); Caveat = ''; DecidedBy = 'owner 2026-12-21' }
    # The record names the account of the session that was locked, which need not
    # be who locked it (the knowledge base, inferred): the session's own, as of a
    # logoff or a disconnect. A lock was put down so before its row stood here.
    @{ Action = 'session locked'; RecordKind = 'Security 4800'; Field = 'TargetUserName'; RequesterField = ''; SidBegins = @(); Caveat = ''; DecidedBy = 'owner 2027-01-01' }
    @{ Action = 'special privileges assigned to a System logon'; RecordKind = 'Security 4672 where SubjectUserSid is S-1-5-18'; Field = 'SubjectUserName'; RequesterField = ''; SidBegins = @(); Caveat = ''; DecidedBy = 'owner 2026-12-22' }
    # A use is put down to the account SRUM says the program ran as, where that
    # is a user's; any other names nobody ($NotDeterminedActions).
    @{ Action = 'program used in a period'; RecordKind = 'SRUM use in a period'; Field = 'Sid'; RequesterField = ''; SidBegins = @('S-1-5-21-', 'S-1-12-1-'); Caveat = ''; DecidedBy = 'ADR 0011' }
    @{ Action = 'program used in a period'; RecordKind = 'SRUM use by file name'; Field = 'Sid'; RequesterField = ''; SidBegins = @('S-1-5-21-', 'S-1-12-1-'); Caveat = ''; DecidedBy = 'ADR 0011' }
    # An installation that finished is put down to the account in its record's
    # header, where that is a user's: its 11707, or a 1033 whose status is 0.
    # Any other names nobody ($NotDeterminedActions), one that failed too.
    @{ Action = 'software installation finished'; RecordKind = 'MsiInstaller 11707'; Field = 'Header/UserId'; RequesterField = ''; SidBegins = @('S-1-5-21-', 'S-1-12-1-'); Caveat = ''; DecidedBy = 'owner 2026-12-29' }
    @{ Action = 'software installation finished'; RecordKind = 'MsiInstaller 1033 where Status is 0'; Field = 'Header/UserId'; RequesterField = ''; SidBegins = @('S-1-5-21-', 'S-1-12-1-'); Caveat = ''; DecidedBy = 'owner 2026-12-29' }
    # A WinRM client's record names in its header the account the program that
    # asked ran as, whichever account's credentials it gave (the knowledge base,
    # inferred). S-1-5-18 in a 142 is the BITS service's own request: nobody.
    @{ Action = 'WinRM session started'; RecordKind = 'WinRM 6'; Field = 'Header/UserId'; RequesterField = ''; SidBegins = @('S-1-5-21-', 'S-1-12-1-'); Caveat = 'account: the record shows whose program asked, not that the person did it'; DecidedBy = 'owner 2027-01-01' }
    @{ Action = 'WinRM operation failed'; RecordKind = 'WinRM 142'; Field = 'Header/UserId'; RequesterField = ''; SidBegins = @('S-1-5-21-', 'S-1-12-1-'); Caveat = 'account: the record shows whose program asked, not that the person did it'; DecidedBy = 'owner 2027-01-01' }
    @{ Action = 'WinRM connection failed'; RecordKind = 'WinRM 161'; Field = 'Header/UserId'; RequesterField = ''; SidBegins = @('S-1-5-21-', 'S-1-12-1-'); Caveat = 'account: the record shows whose program asked, not that the person did it'; DecidedBy = 'owner 2027-01-01' }
    # An exit whose start is not recorded is put down to the account its own
    # record names, as a start is, though that says whom the process ran as, not
    # who ended it (ADR 0011). Sysmon 5's row stands at the broader kind, so that
    # a 4689 on the same row is taken first: the two can name one account of
    # Windows' own differently.
    @{ Action = 'process exited'; RecordKind = 'Security 4689'; Field = 'SubjectUserName'; RequesterField = ''; SidBegins = @(); Caveat = ''; DecidedBy = 'owner 2026-12-29' }
    @{ Action = 'program running'; RecordKind = 'Sysmon 5'; Field = 'User'; RequesterField = ''; SidBegins = @(); Caveat = ''; DecidedBy = 'owner 2026-12-29' }
)

# Kinds of action, with every narrower one, that are never put down to who was
# active then (ADR 0011). A service's start and a driver's load are put down to
# whoever set that up: a start by its installation (Find-ServiceInstall), where
# the note here stands for a start it looks for none of, such as the Event Log
# service's own record; a driver's load has no tie built yet; the end of a
# service, to nobody its records do not name. The others the system may have done by
# itself, a task's update, a service's start type and an installation among
# them; any other act that installs, creates, changes or deletes something is
# not. Note: why, for Attribution.
$NotDeterminedActions = @(
    @{ Action = 'service started'; Note = 'who installed or last changed the service is not tied to its start'; DecidedBy = 'owner 2026-12-22' }
    @{ Action = 'service connect timed out'; Note = 'who installed or last changed the service is not tied to its start'; DecidedBy = 'ADR 0011' }
    @{ Action = 'service stopped'; Note = 'the records do not show who or what stopped the service'; DecidedBy = 'owner 2026-12-22' }
    @{ Action = 'service state changed'; Note = 'the records do not show who or what changed the service''s state'; DecidedBy = 'ADR 0011' }
    @{ Action = 'service terminated unexpectedly'; Note = 'the records do not show who or what ended the service'; DecidedBy = 'ADR 0011' }
    @{ Action = 'driver loaded'; Note = 'who installed the driver is not tied to its load'; DecidedBy = 'ADR 0011' }
    @{ Action = 'command opened from the Run box'; Note = 'the input does not show whose hive holds it'; DecidedBy = 'ADR 0012' }
    @{ Action = 'WMI provider started'; Note = 'whether a person''s act was behind it is not known'; DecidedBy = 'ADR 0011' }
    @{ Action = 'PowerShell provider state changed'; Note = 'whether a person''s act was behind it is not known'; DecidedBy = 'ADR 0011' }
    @{ Action = 'PowerShell engine started'; Note = 'whether a person''s act was behind it is not known'; DecidedBy = 'ADR 0011' }
    @{ Action = 'PowerShell engine stopped'; Note = 'whether a person''s act was behind it is not known'; DecidedBy = 'ADR 0011' }
    @{ Action = 'PowerShell runspace created'; Note = 'whether a person''s act was behind it is not known'; DecidedBy = 'ADR 0011' }
    @{ Action = 'PowerShell runspace pool created'; Note = 'whether a person''s act was behind it is not known'; DecidedBy = 'ADR 0011' }
    @{ Action = 'PowerShell runspace state changed'; Note = 'whether a person''s act was behind it is not known'; DecidedBy = 'ADR 0011' }
    @{ Action = 'restore point created'; Note = 'whether a person''s act was behind it is not known'; DecidedBy = 'ADR 0011' }
    @{ Action = 'Windows error report created'; Note = 'whether a person''s act was behind it is not known'; DecidedBy = 'ADR 0011' }
    @{ Action = 'application error'; Note = 'whether a person''s act was behind it is not known'; DecidedBy = 'ADR 0011' }
    @{ Action = 'application hang'; Note = 'whether a person''s act was behind it is not known'; DecidedBy = 'ADR 0011' }
    @{ Action = 'antimalware scan started'; Note = 'whether a person''s act was behind it is not known'; DecidedBy = 'ADR 0011' }
    @{ Action = 'antimalware scan finished'; Note = 'whether a person''s act was behind it is not known'; DecidedBy = 'ADR 0011' }
    @{ Action = 'antimalware scan stopped'; Note = 'whether a person''s act was behind it is not known'; DecidedBy = 'ADR 0011' }
    @{ Action = 'antimalware scan failed'; Note = 'whether a person''s act was behind it is not known'; DecidedBy = 'ADR 0011' }
    @{ Action = 'antimalware definitions load failed'; Note = 'whether a person''s act was behind it is not known'; DecidedBy = 'ADR 0011' }
    @{ Action = 'antimalware engine update failed'; Note = 'whether a person''s act was behind it is not known'; DecidedBy = 'ADR 0011' }
    @{ Action = 'security intelligence update failed'; Note = 'whether a person''s act was behind it is not known'; DecidedBy = 'ADR 0011' }
    @{ Action = 'real-time protection feature failed'; Note = 'whether a person''s act was behind it is not known'; DecidedBy = 'ADR 0011' }
    @{ Action = 'malware detected'; Note = 'whether a person''s act was behind it is not known'; DecidedBy = 'ADR 0011' }
    @{ Action = 'malware action taken'; Note = 'whether a person''s act was behind it is not known'; DecidedBy = 'ADR 0011' }
    @{ Action = 'malware history deleted'; Note = 'whether a person''s act was behind it is not known'; DecidedBy = 'ADR 0011' }
    @{ Action = 'malware action failed'; Note = 'whether a person''s act was behind it is not known'; DecidedBy = 'ADR 0011' }
    @{ Action = 'suspicious behaviour detected'; Note = 'whether a person''s act was behind it is not known'; DecidedBy = 'ADR 0011' }
    @{ Action = 'WinRM operation failed'; Note = 'whether a person''s act was behind it is not known'; DecidedBy = 'ADR 0011' }
    @{ Action = 'WinRM connection failed'; Note = 'whether a person''s act was behind it is not known'; DecidedBy = 'ADR 0011' }
    @{ Action = 'share connection failed'; Note = 'whether a person''s act was behind it is not known'; DecidedBy = 'ADR 0011' }
    @{ Action = 'SMB connection failed'; Note = 'whether a person''s act was behind it is not known'; DecidedBy = 'ADR 0011' }
    @{ Action = 'DCOM connection failed'; Note = 'whether a person''s act was behind it is not known'; DecidedBy = 'ADR 0011' }
    @{ Action = 'system time adjusted to time zone'; Note = 'whether a person''s act was behind it is not known'; DecidedBy = 'ADR 0011' }
    @{ Action = 'system time synchronised with hardware clock'; Note = 'whether a person''s act was behind it is not known'; DecidedBy = 'ADR 0011' }
    @{ Action = 'time zone bias changed'; Note = 'whether a person''s act was behind it is not known'; DecidedBy = 'ADR 0011' }
    @{ Action = 'wireless association started'; Note = 'whether a person''s act was behind it is not known'; DecidedBy = 'ADR 0011' }
    @{ Action = 'wireless network connected'; Note = 'whether a person''s act was behind it is not known'; DecidedBy = 'ADR 0011' }
    @{ Action = 'wireless network connection failed'; Note = 'whether a person''s act was behind it is not known'; DecidedBy = 'ADR 0011' }
    @{ Action = 'wireless network disconnected'; Note = 'whether a person''s act was behind it is not known'; DecidedBy = 'ADR 0011' }
    @{ Action = 'operating system stopped uncleanly'; Note = 'whether a person''s act was behind it is not known'; DecidedBy = 'ADR 0011' }
    @{ Action = 'restart after unexpected shutdown'; Note = 'whether a person''s act was behind it is not known'; DecidedBy = 'ADR 0011' }
    @{ Action = 'scheduled task not started'; Note = 'whether a person''s act was behind it is not known'; DecidedBy = 'ADR 0011' }
    @{ Action = 'scheduled task updated'; Note = 'whether a person''s act was behind it is not known'; DecidedBy = 'owner 2026-12-22' }
    @{ Action = 'user account locked out'; Note = 'Windows locked the account after refused logons; who made those is not tied to it'; DecidedBy = 'ADR 0011' }
    @{ Action = 'service start type changed'; Note = 'whether a person''s act was behind it is not known'; DecidedBy = 'owner 2026-12-22' }
    @{ Action = 'software installation finished'; Note = 'whether a person''s act was behind it is not known'; DecidedBy = 'owner 2026-12-22' }
    @{ Action = 'software update installed'; Note = 'whether a person''s act was behind it is not known'; DecidedBy = 'ADR 0011' }
    @{ Action = 'program used in a period'; Note = 'whether a person''s act was behind it is not known'; DecidedBy = 'ADR 0011' }
    @{ Action = 'file recorded in Amcache'; Note = 'Amcache does not show whose the file was'; DecidedBy = 'ADR 0012' }
)

# Kinds of action, with every narrower one, that Windows carries out on what
# somebody else did: where the account their record names as acting is one of
# Windows' own, it names nobody, and the note of $NotDeterminedActions stands.
# A person's account there is still whom the row is put down to. A lockout's
# record (4740) names SYSTEM, under the computer's name.
$CarriedOutActions = @(, @{ Action = 'user account locked out'; DecidedBy = 'ADR 0011' })

# The programs that a kind of row is not determined for, whatever account would
# else be put forward (ADR 0011). A row is of one where Action is its action,
# its records are of RecordKind alone and the program's path is Path's
# (Test-PathInPlace); Note says why. UnlessLaunched: of a use, whether a launch
# of the program in the user's hive, in the use's span, leaves the use the
# user's.
$NotDeterminedPrograms = @(
    # Windows' own, which it runs under its own accounts: a Prefetch run names
    # none. That one start ran so is what the knowledge base expects, not shows.
    @{ Action = 'process created'; RecordKind = 'Prefetch run'; DecidedBy = 'ADR 0011'; UnlessLaunched = $false
        Path = '\A{Windows}\\System32\\LogonUI\.exe\z'
        Note = 'Windows runs this program under its own accounts as a rule; who set it off is not recorded' }
    @{ Action = 'process created'; RecordKind = 'Prefetch run'; DecidedBy = 'ADR 0011'; UnlessLaunched = $false
        Path = '\A{Windows}\\(System32|SysWOW64)\\wbem\\WmiPrvSE\.exe\z'
        Note = 'Windows runs this program under its own accounts as a rule; who set it off is not recorded' }
    # Defender's folders: its own, and that of each version of its platform.
    @{ Action = 'process created'; RecordKind = 'Prefetch run'; DecidedBy = 'ADR 0011'; UnlessLaunched = $false
        Path = '\A\\Program Files( \(x86\))?\\Windows Defender\\MpCmdRun\.exe\z'
        Note = 'Windows runs this program under its own accounts as a rule; who set it off is not recorded' }
    @{ Action = 'process created'; RecordKind = 'Prefetch run'; DecidedBy = 'ADR 0011'; UnlessLaunched = $false
        Path = '\A\\ProgramData\\Microsoft\\Windows Defender\\Platform\\[^\\]+(\\X86)?\\MpCmdRun\.exe\z'
        Note = 'Windows runs this program under its own accounts as a rule; who set it off is not recorded' }
    # Windows' own, whose use under a person's account need not be that person's
    # act (the knowledge base, inferred).
    @{ Action = 'program used in a period'; RecordKind = 'SRUM use in a period'; DecidedBy = 'ADR 0011'; UnlessLaunched = $false
        Path = '\A{Windows}\\System32\\taskhostw\.exe\z'
        Note = 'Windows runs scheduled tasks in this program; which one ran as this account is not told' }
    @{ Action = 'program used in a period'; RecordKind = 'SRUM use in a period'; DecidedBy = 'ADR 0011'; UnlessLaunched = $true
        Path = '\A{Windows}\\System32\\cleanmgr\.exe\z'
        Note = 'the person or the disk clean-up task SilentCleanup can have started it' }
)

# Stage 2: 2-active-windows/windows
# Windows' own accounts, by SID: a logon session of one opens no active window
# (the owner, 2026-12-22), so none is put forward for what another record shows.
# Never by name: that of an account that ends in $ can be a person's making.
# A service's own account is one of them, the OpenSSH server's too.
# Name, '' where it is not one account's: what Account gives for a record that
# holds the SID alone, whatever a logon session names it, and by what a record
# that gives the name alone is told to be of it (src\RowAttribution.cs).
# Caveat: what a row dropped as noise by such a SID says of the knowledge it
# rests on, '' where that is settled.
$WindowsOwnSids = @(
    @{ Test = 'equals'; Sid = 'S-1-5-18'; Name = 'SYSTEM'; Caveat = ''; Grade = 'documented'; RestsOn = 'knowledge base' }
    @{ Test = 'equals'; Sid = 'S-1-5-19'; Name = 'LOCAL SERVICE'; Caveat = ''; Grade = 'documented'; RestsOn = 'knowledge base' }
    @{ Test = 'equals'; Sid = 'S-1-5-20'; Name = 'NETWORK SERVICE'; Caveat = ''; Grade = 'documented'; RestsOn = 'knowledge base' }
    @{ Test = 'equals'; Sid = 'S-1-5-7'; Name = 'ANONYMOUS LOGON'; Caveat = ''; Grade = 'documented'; RestsOn = 'knowledge base' }
    @{ Test = 'begins with'; Sid = 'S-1-5-80-'; Name = ''; Caveat = ''; Grade = 'documented'; RestsOn = 'knowledge base' } # a service's virtual account
    @{ Test = 'begins with'; Sid = 'S-1-5-82-'; Name = ''; Caveat = ''; Grade = 'research'; RestsOn = 'knowledge base' } # an IIS application pool's
    @{ Test = 'begins with'; Sid = 'S-1-5-83-'; Name = ''; Caveat = ''; Grade = 'research'; RestsOn = 'knowledge base' } # a virtual machine's
    @{ Test = 'begins with'; Sid = 'S-1-5-90-'; Name = ''; Caveat = ''; Grade = 'research'; RestsOn = 'knowledge base' } # DWM-n, the window manager's
    @{ Test = 'begins with'; Sid = 'S-1-5-96-'; Name = ''; Caveat = 'the kind of SID of UMFD-n is inferred by the knowledge base'; Grade = 'inferred'; RestsOn = 'knowledge base' } # UMFD-n, the font driver host's
    @{ Test = 'begins with'; Sid = 'S-1-5-111-3847866527-469524349-687026318-516638107-1125189541-'; Name = ''; Caveat = 'the kind of SID of the OpenSSH server''s own accounts is inferred by the knowledge base'; Grade = 'inferred'; RestsOn = 'knowledge base' } # the OpenSSH server's, one a connection
)

# The uses in SRUM that show which device Windows' volume is, beside those of
# Prefetch and BAM, where no Ntfs 98 tells it (Get-WindowsVolume): one of
# Programs, paths below the Windows folder, run as Sid. They are those of the
# noise rule on the same three. That these show Windows' volume is inferred.
$WindowsVolumeUse = @{
    RecordKind = 'SRUM use in a period'; Sid = 'S-1-5-18'
    Programs = @('\System32\csrss.exe', '\System32\lsass.exe', '\System32\services.exe')
}

# The kinds of record that a reader puts together itself by what a record says
# and when, in a field Act (Group-ActRecord): $JoinRules of their own tie those
# of one act (JoinRulesOfActs.ps1). Each HandHeld part file adds its own kinds.
$ActRecordKinds = @()

# The kinds of event record that are read and make no row in this build: their
# records are counted as such and not kept (Invoke-RecordKind). A kind goes from
# here once its records are made into rows.
$KindsWithNoRow = @()

# The rows of the knowledge tables that no table script makes, written by hand
# in those tables' forms, by table: those of SRUM, the Run box (RunMRU) and
# Amcache; a join rule, which says why itself; the tie of a logoff to its
# logon of types 2, 7, 10 and 11, which is noctuary's own choice (the owner,
# 2026-12-28); and the field that names the other host of a failed access,
# which the knowledge base gives no one form; and a resume of which it is not
# known whether it was from sleep or from hibernation, in noctuary's own words.
# The first three by hand, because for them the table scripts read the answers
# on events, Prefetch, BAM and the shell's launches alone, and because the
# knowledge base ties no action to AppTimelineProvider's or Amcache's entries
# and gives a Run box command no time of its own. What they hold is the
# knowledge base's at $KnowledgePointInTime, read against it again at each move.
# They are put after the knowledge file's own as it is read, once, so that every
# step and every check of the tables has them as it has the others.
$HandHeldTables = @{
    # Interactive, unlock, remote interactive and cached interactive logons. The
    # logoff of a cached interactive one (11) can give 2.
    RecordKinds = @(
        @{ Name = 'Security 4624 type 2, 7, 10 or 11'; Provider = 'Microsoft-Windows-Security-Auditing'; EventId = 4624; FieldsHeld = $true; Logs = @('Security'); Grade = 'none'; RestsOn = 'the event' }
        @{ Name = 'Security 4634 type 2, 7, 10 or 11'; Provider = 'Microsoft-Windows-Security-Auditing'; EventId = 4634; FieldsHeld = $true; Logs = @('Security'); Grade = 'none'; RestsOn = 'the event' }
        # The 1033 is written for a failed installation too: 0 is success.
        @{ Name = 'MsiInstaller 1033 where Status is 0'; Provider = 'MsiInstaller'; EventId = 1033; FieldsHeld = $true; Logs = @('Application'); Grade = 'none'; RestsOn = 'the event' }
        # By the event's name: the first parameter of the one is a program's file
        # name, of the other the full name of an app's package.
        @{ Name = 'Windows Error Reporting 1001 about a program'; Provider = 'Windows Error Reporting'; EventId = 1001; FieldsHeld = $true; Logs = @('Application'); Grade = 'none'; RestsOn = 'the event' }
        @{ Name = 'Windows Error Reporting 1001 about a packaged app'; Provider = 'Windows Error Reporting'; EventId = 1001; FieldsHeld = $true; Logs = @('Application'); Grade = 'none'; RestsOn = 'the event' }
        # Shows no action: which drive letter a volume's device number stands for
        # (VolumeLetters.cs).
        @{ Name = 'Ntfs 98'; Provider = 'Microsoft-Windows-Ntfs'; EventId = 98; FieldsHeld = $true; Logs = @('System'); Grade = 'none'; RestsOn = 'the event' }
    )
    RecordKindTests = @(
        @{ RecordKind = 'Security 4624 type 2, 7, 10 or 11'; Field = 'LogonType'; Test = 'in'; Values = @('2', '7', '10', '11'); AnyCase = $false; Grade = 'documented'; RestsOn = 'what the code means' }
        @{ RecordKind = 'Security 4634 type 2, 7, 10 or 11'; Field = 'LogonType'; Test = 'in'; Values = @('2', '7', '10', '11'); AnyCase = $false; Grade = 'documented'; RestsOn = 'what the code means' }
        @{ RecordKind = 'MsiInstaller 1033 where Status is 0'; Field = 'Status'; Test = 'equals'; Values = @('0'); AnyCase = $false; Grade = 'inferred'; RestsOn = 'what the code means' }
        @{ RecordKind = 'Windows Error Reporting 1001 about a program'; Field = 'EventName'; Test = 'in'; AnyCase = $true; Grade = 'inferred'; RestsOn = 'what the code means'
           Values = @(
               'APPCRASH', 'BEX', 'BEX64', 'CLR20r3', 'AppHangB1', 'RADAR_PRE_LEAK_64', 'RADAR_PRE_LEAK_WOW64', 'crashpad_log', 'SkyDriveClientError',
               'FaultTolerantHeap', 'MSHTMLLAYOUTHARDASSERT'
           ) }
        @{ RecordKind = 'Windows Error Reporting 1001 about a packaged app'; Field = 'EventName'; Test = 'in'; Values = @('MoAppCrash', 'MoAppHang', 'MoAppHangXProc'); AnyCase = $true; Grade = 'inferred'; RestsOn = 'what the code means' }
    )
    TakenInRules = @(
        @{ Name = 'logoff (Security 4634), part of interactive, unlock, remote interactive or cached interactive logon'; Action = 'logon'; RightAction = 'logoff'
           LeftKind = 'Security 4624 type 2, 7, 10 or 11'; LeftField = 'TargetLogonId'; LeftTime = 'TimeCreated'
           RightKind = 'Security 4634 type 2, 7, 10 or 11'; RightField = 'TargetLogonId'; RightTime = 'TimeCreated'
           Basis = 'identifier'; Identifier = 'logon ID'; Compare = 'number'; Order = 'left first'; Choice = 'nearest'
           WindowSeconds = -1; SameBoot = $true; Between = @()
           AlsoEqual = @(); NotDiffering = @(); OtherHostIn = ''
           WindowsPrograms = @(); ProgramField = ''
           Roles = @(); Releases = @(); First = ''; FirstOf = @()
           Via = $LogonSessionEndedVia; Brings = @('TimeCreated'); Grade = 'inferred'; RestsOn = 'the tie to the record that is part of the action' }
    )
    OtherRecordKinds = @(
        @{ Name = 'SRUM use in a period'; Tool = 'SrumECmd'; Table = 'AppResourceUseInfo'; Grade = 'none'; RestsOn = 'the record in the tool''s output' }
        @{ Name = 'SRUM use by file name'; Tool = 'SrumECmd'; Table = 'AppTimelineProvider'; Grade = 'none'; RestsOn = 'the record in the tool''s output' }
        @{ Name = 'RunMRU key'; Tool = 'RECmd'; Table = 'RunMRU'; Grade = 'none'; RestsOn = 'the record in the tool''s output' }
        # The older tables' too.
        @{ Name = 'Amcache file entry'; Tool = 'AmcacheParser'; Table = 'unassociated files'; Grade = 'none'; RestsOn = 'the record in the tool''s output' }
    )
    TimeFields = @(
        @{ RecordKind = 'SRUM use in a period'; Field = 'Timestamp'; Verdict = 'shown'; Releases = @('Windows 10 1511', 'Windows 10 1607', 'Windows 10 1709', 'Windows 10 1803', 'Windows 10 1809', 'Windows 10 21H2', 'Windows 11 21H2', 'Windows 11 22H2', 'Windows 11 25H2', 'Windows Server 2022'); Grade = 'inferred'; RestsOn = 'the zone of the field' }
        @{ RecordKind = 'SRUM use in a period'; Field = 'Timestamp'; Verdict = 'interpolated'; Releases = @('Windows 10 1703', 'Windows 10 1903', 'Windows 10 1909', 'Windows 10 2004', 'Windows 10 20H2', 'Windows 10 21H1', 'Windows 10 22H2', 'Windows 11 23H2', 'Windows 11 24H2'); Grade = 'inferred'; RestsOn = 'the zone of the field' }
        # The weakest grade of its releases: on Windows Server 2016 and 2019 an opinion, on the others inferred.
        @{ RecordKind = 'SRUM use in a period'; Field = 'Timestamp'; Verdict = 'extrapolated'; Releases = @('Windows 11 26H1', 'Windows 11 26H2', 'Windows Server 2016', 'Windows Server 2019', 'Windows Server 2025'); Grade = 'opinion'; RestsOn = 'the zone of the field' }
        @{ RecordKind = 'SRUM use by file name'; Field = 'EndTime'; Verdict = 'shown'; Releases = @('Windows 10 1709', 'Windows 10 1803', 'Windows 10 1809', 'Windows 10 21H1', 'Windows 10 21H2', 'Windows 11 22H2', 'Windows 11 25H2'); Grade = 'inferred'; RestsOn = 'the zone of the field' }
        @{ RecordKind = 'SRUM use by file name'; Field = 'EndTime'; Verdict = 'interpolated'; Releases = @('Windows 10 1903', 'Windows 10 1909', 'Windows 10 2004', 'Windows 10 20H2', 'Windows 10 22H2', 'Windows 11 21H2', 'Windows 11 23H2', 'Windows 11 24H2'); Grade = 'inferred'; RestsOn = 'the zone of the field' }
        @{ RecordKind = 'SRUM use by file name'; Field = 'EndTime'; Verdict = 'extrapolated'; Releases = @('Windows 11 26H1', 'Windows 11 26H2'); Grade = 'inferred'; RestsOn = 'the zone of the field' }
        @{ RecordKind = 'RunMRU key'; Field = 'LastWriteTimestamp'; Verdict = 'shown'; Releases = @('Windows 7', 'Windows 8', 'Windows 10 1607', 'Windows 10 1803', 'Windows Server 2016'); Grade = 'research'; RestsOn = 'the zone of the field' }
        @{ RecordKind = 'RunMRU key'; Field = 'LastWriteTimestamp'; Verdict = 'interpolated'; Releases = @('Windows 8.1', 'Windows 10 1507', 'Windows 10 1511', 'Windows 10 1703', 'Windows 10 1709', 'Windows Server 2008 R2', 'Windows Server 2012', 'Windows Server 2012 R2'); Grade = 'research'; RestsOn = 'the zone of the field' }
        @{ RecordKind = 'RunMRU key'; Field = 'LastWriteTimestamp'; Verdict = 'extrapolated'; Releases = @('Windows 10 1809', 'Windows 10 1903', 'Windows 10 1909', 'Windows 10 2004', 'Windows 10 20H2', 'Windows 10 21H1', 'Windows 10 21H2', 'Windows 10 22H2', 'Windows 11 21H2', 'Windows 11 22H2', 'Windows 11 23H2', 'Windows 11 24H2', 'Windows 11 25H2', 'Windows 11 26H1', 'Windows 11 26H2', 'Windows Server 2019', 'Windows Server 2022', 'Windows Server 2025'); Grade = 'research'; RestsOn = 'the zone of the field' }
        # The last write of any registry key; both of AmcacheParser's columns for it.
        @{ RecordKind = 'Amcache file entry'; Field = 'KeyLastWriteTimestamp'; Verdict = 'shown'; Releases = @('Windows 7', 'Windows 8', 'Windows 10 1607', 'Windows 10 1709', 'Windows 10 1803', 'Windows 10 1809', 'Windows 10 21H2', 'Windows 11 21H2', 'Windows 11 22H2', 'Windows Server 2016'); Grade = 'inferred'; RestsOn = 'the zone of the field' }
        @{ RecordKind = 'Amcache file entry'; Field = 'KeyLastWriteTimestamp'; Verdict = 'interpolated'; Releases = @('Windows 8.1', 'Windows 10 1507', 'Windows 10 1511', 'Windows 10 1703', 'Windows 10 1903', 'Windows 10 1909', 'Windows 10 2004', 'Windows 10 20H2', 'Windows 10 21H1', 'Windows Server 2008 R2', 'Windows Server 2012', 'Windows Server 2012 R2'); Grade = 'inferred'; RestsOn = 'the zone of the field' }
        @{ RecordKind = 'Amcache file entry'; Field = 'KeyLastWriteTimestamp'; Verdict = 'extrapolated'; Releases = @('Windows 10 22H2', 'Windows 11 23H2', 'Windows 11 24H2', 'Windows 11 25H2', 'Windows 11 26H1', 'Windows 11 26H2', 'Windows Server 2019', 'Windows Server 2022', 'Windows Server 2025'); Grade = 'inferred'; RestsOn = 'the zone of the field' }
    )
    ActionKinds = @(
        # Place: from 1001, past those of the knowledge file, which grows.
        @{ Name = 'program used in a period'; Label = 'A program or an app was used in a period'; Place = 1001; Grade = 'none'; RestsOn = 'the name of the action' }
        @{ Name = 'command opened from the Run box'; Label = 'A command was opened from the Run box'; Place = 1002; Grade = 'none'; RestsOn = 'the name of the action' }
        # No action: that a file was there. Its own kind, so that no rule for one takes it.
        @{ Name = 'file recorded in Amcache'; Label = 'A program''s file was recorded in Amcache'; Place = 1003; Grade = 'none'; RestsOn = 'the name of the action' }
        # A resume from sleep or from hibernation, which of the two not known.
        @{ Name = 'host resumed'; Label = 'The host resumed'; Place = 1004; Grade = 'none'; RestsOn = 'the name of the action' }
    )
    ActionTraces = @(
        @{ Action = 'program used in a period'; RecordKind = 'SRUM use in a period'; Part = 'foundational'; Side = 'local'; TimeField = 'Timestamp'; SeedPlace = 1; OwnTimePlace = 0; Releases = @(); Grade = 'inferred'; RestsOn = 'the record that shows the action' }
        @{ Action = 'program used in a period'; RecordKind = 'SRUM use by file name'; Part = 'foundational'; Side = 'local'; TimeField = 'EndTime'; SeedPlace = 2; OwnTimePlace = 0; Releases = @(); Grade = 'inferred'; RestsOn = 'the record that shows the action' }
        @{ Action = 'command opened from the Run box'; RecordKind = 'RunMRU key'; Part = 'foundational'; Side = 'local'; TimeField = 'LastWriteTimestamp'; SeedPlace = 1; OwnTimePlace = 0; Releases = @(); Grade = 'inferred'; RestsOn = 'the record that shows the action' }
        @{ Action = 'file recorded in Amcache'; RecordKind = 'Amcache file entry'; Part = 'foundational'; Side = 'local'; TimeField = 'KeyLastWriteTimestamp'; SeedPlace = 1; OwnTimePlace = 0; Releases = @(); Grade = 'inferred'; RestsOn = 'the record that shows the action' }
        # On every release: on those that the knowledge base names, it shows the
        # narrower resume from sleep too.
        @{ Action = 'host resumed'; RecordKind = 'Power-Troubleshooter 1 where TargetState is 5 and WakeSourceType is 3'; Part = 'foundational'; Side = 'local'; TimeField = 'WakeTime'; SeedPlace = 1; OwnTimePlace = 1; Releases = @(); Grade = 'inferred'; RestsOn = 'the record that shows the action' }
    )
    BroaderActions = @(
        @{ Narrower = 'host resumed'; Broader = 'host started running'; Grade = 'inferred'; RestsOn = 'the broader action' }
        @{ Narrower = 'host resumed from hibernation'; Broader = 'host resumed'; Grade = 'inferred'; RestsOn = 'the broader action' }
        @{ Narrower = 'host resumed from sleep'; Broader = 'host resumed'; Grade = 'inferred'; RestsOn = 'the broader action' }
    )
    WindowEdges = @(
        @{ Action = 'host resumed'; Edge = 'opens'; Because = 'resume'; Reaches = 'host'; LogonIdKind = ''; LogonIdField = ''; Grade = 'inferred'; RestsOn = 'the record that shows the action' }
    )
    # A tie the knowledge base gives in words alone: the 1149 goes with the last
    # 261 before it in its log, by the log's own order (Choice). Nothing in the
    # two ties them: EvtxECmd does not write out the header's ActivityID.
    JoinRules = @(
        # Usually, never always.
        @{ Name = 'remote desktop service reached, RemoteConnectionManager 261 and RemoteConnectionManager 1149 by record number'; Action = 'remote desktop service reached'
           LeftKind = 'RemoteConnectionManager 261'; LeftField = ''; LeftTime = 'TimeCreated'
           RightKind = 'RemoteConnectionManager 1149'; RightField = ''; RightTime = 'TimeCreated'
           Basis = 'time'; Identifier = ''; Compare = 'none'; Order = 'left first'; Choice = 'last by record number'
           BeforeLeftField = ''; NotAcross = ''; WindowSeconds = 60; SameBoot = $false; SameAccount = @(); AlsoEqual = @()
           SoleCandidate = $false; LeftLogReachesBack = $false; MeasuredAsWritten = $false
           BothWays = $false; Candidate = $false; ShownOn = @(); Grade = 'inferred'; RestsOn = 'the tie between two records of one action' }
    )
    FieldRoles = @(
        @{ RecordKind = 'SRUM use in a period'; Field = 'Sid'; Party = 'account'; Form = 'SID'; Side = 'runs-as'; OtherHostIn = ''; Grade = 'inferred'; RestsOn = 'whom the field names' }
        @{ RecordKind = 'SRUM use by file name'; Field = 'Sid'; Party = 'account'; Form = 'SID'; Side = 'runs-as'; OtherHostIn = ''; Grade = 'inferred'; RestsOn = 'whom the field names' }
        @{ RecordKind = 'RunMRU key'; Field = 'SID'; Party = 'account'; Form = 'SID'; Side = 'acting'; OtherHostIn = ''; Grade = 'inferred'; RestsOn = 'whom the field names' }
        # The header of an installer's record, so that $AttributionFields can read
        # it as a SID. Not side acting: that would name SYSTEM as who installed.
        @{ RecordKind = 'MsiInstaller 11707'; Field = 'Header/UserId'; Party = 'account'; Form = 'SID'; Side = 'runs-as'; OtherHostIn = ''; Grade = 'none'; RestsOn = 'our own choice' }
        @{ RecordKind = 'MsiInstaller 1033 where Status is 0'; Field = 'Header/UserId'; Party = 'account'; Form = 'SID'; Side = 'runs-as'; OtherHostIn = ''; Grade = 'none'; RestsOn = 'our own choice' }
        # And of a WinRM client's, the account its program ran as, for the same
        # use. Not counted among a record's accounts ($UncountedHeaderKinds).
        @{ RecordKind = 'WinRM 6'; Field = 'Header/UserId'; Party = 'account'; Form = 'SID'; Side = 'runs-as'; OtherHostIn = ''; Grade = 'inferred'; RestsOn = 'whom the field names' }
        @{ RecordKind = 'WinRM 142'; Field = 'Header/UserId'; Party = 'account'; Form = 'SID'; Side = 'runs-as'; OtherHostIn = ''; Grade = 'inferred'; RestsOn = 'whom the field names' }
        @{ RecordKind = 'WinRM 161'; Field = 'Header/UserId'; Party = 'account'; Form = 'SID'; Side = 'runs-as'; OtherHostIn = ''; Grade = 'inferred'; RestsOn = 'whom the field names' }
        # The host that was asked for, a name or an address as the program gave
        # it. OtherServer: Set-SmbServer's.
        @{ RecordKind = 'SMBClient 30803'; Field = 'OtherServer'; Party = 'host'; Form = 'name'; Side = 'destination'; OtherHostIn = ''; Grade = 'inferred'; RestsOn = 'whom the field names' }
        @{ RecordKind = 'SMBClient 31010'; Field = 'OtherServer'; Party = 'host'; Form = 'name'; Side = 'destination'; OtherHostIn = ''; Grade = 'inferred'; RestsOn = 'whom the field names' }
        @{ RecordKind = 'DistributedCOM 10028'; Field = 'param1'; Party = 'host'; Form = 'name'; Side = 'destination'; OtherHostIn = ''; Grade = 'inferred'; RestsOn = 'whom the field names' }
    )
    DescriptorPieces = @(
        @{ Action = 'program used in a period'; Piece = 1; InsteadOfLabel = $true; Text = '{} was used in the period to this time'; FieldPlace = 1; RecordKind = 'SRUM use in a period'; Field = 'ExeInfo'; NoValue = @(); Grade = 'opinion'; RestsOn = 'the phrase of the action' }
        @{ Action = 'program used in a period'; Piece = 2; InsteadOfLabel = $false; Text = ' as {}'; FieldPlace = 1; RecordKind = 'SRUM use in a period'; Field = 'Sid'; NoValue = @(); Grade = 'opinion'; RestsOn = 'the phrase of the action' }
        @{ Action = 'program used in a period'; Piece = 1; InsteadOfLabel = $true; Text = '{} was used in the period to this time'; FieldPlace = 2; RecordKind = 'SRUM use by file name'; Field = 'ExeInfo'; NoValue = @(); Grade = 'opinion'; RestsOn = 'the phrase of the action' }
        @{ Action = 'program used in a period'; Piece = 2; InsteadOfLabel = $false; Text = ' as {}'; FieldPlace = 2; RecordKind = 'SRUM use by file name'; Field = 'Sid'; NoValue = @(); Grade = 'opinion'; RestsOn = 'the phrase of the action' }
        @{ Action = 'command opened from the Run box'; Piece = 1; InsteadOfLabel = $true; Text = '{} was opened from the Run box'; FieldPlace = 1; RecordKind = 'RunMRU key'; Field = 'Command'; NoValue = @(); Grade = 'opinion'; RestsOn = 'the phrase of the action' }
        @{ Action = 'file recorded in Amcache'; Piece = 1; InsteadOfLabel = $true; Text = '{} was recorded in Amcache'; FieldPlace = 1; RecordKind = 'Amcache file entry'; Field = 'FullPath'; NoValue = @(); Grade = 'opinion'; RestsOn = 'the phrase of the action' }
        # Of several files on one row (New-RecordedFileRow), which has no FullPath.
        @{ Action = 'file recorded in Amcache'; Piece = 2; InsteadOfLabel = $true; Text = '{} files'; FieldPlace = 1; RecordKind = 'Amcache file entry'; Field = 'Files'; NoValue = @(); Grade = 'opinion'; RestsOn = 'the phrase of the action' }
        @{ Action = 'file recorded in Amcache'; Piece = 3; InsteadOfLabel = $false; Text = ' in {} were recorded in Amcache'; FieldPlace = 1; RecordKind = 'Amcache file entry'; Field = 'Folder'; NoValue = @(); Grade = 'opinion'; RestsOn = 'the phrase of the action' }
        @{ Action = 'host resumed'; Piece = 1; InsteadOfLabel = $false; Text = ' (wake source {})'; FieldPlace = 1; RecordKind = 'Power-Troubleshooter 1'; Field = 'WakeSourceType'; NoValue = @(); Grade = 'opinion'; RestsOn = 'the phrase of the action' }
    )
    DetailFields = @(
        @{ Action = 'program used in a period'; RecordKind = 'SRUM use in a period'; Field = 'ExeInfo'; Rank = 1; Grade = 'opinion'; RestsOn = 'the order of the values that matter' }
        @{ Action = 'program used in a period'; RecordKind = 'SRUM use in a period'; Field = 'Sid'; Rank = 2; Grade = 'opinion'; RestsOn = 'the order of the values that matter' }
        @{ Action = 'program used in a period'; RecordKind = 'SRUM use by file name'; Field = 'ExeInfo'; Rank = 1; Grade = 'opinion'; RestsOn = 'the order of the values that matter' }
        @{ Action = 'program used in a period'; RecordKind = 'SRUM use by file name'; Field = 'Sid'; Rank = 2; Grade = 'opinion'; RestsOn = 'the order of the values that matter' }
        # The command, whichever of the record's three fields has it: one the
        # key's last write does not date can be all the row has.
        @{ Action = 'command opened from the Run box'; RecordKind = 'RunMRU key'; Field = 'Command'; Rank = 1; Grade = 'opinion'; RestsOn = 'the order of the values that matter' }
        @{ Action = 'command opened from the Run box'; RecordKind = 'RunMRU key'; Field = 'OtherCommands'; Rank = 2; Grade = 'opinion'; RestsOn = 'the order of the values that matter' }
        @{ Action = 'command opened from the Run box'; RecordKind = 'RunMRU key'; Field = 'CommandsNotOrdered'; Rank = 3; Grade = 'opinion'; RestsOn = 'the order of the values that matter' }
        @{ Action = 'file recorded in Amcache'; RecordKind = 'Amcache file entry'; Field = 'FullPath'; Rank = 1; Grade = 'opinion'; RestsOn = 'the order of the values that matter' }
        @{ Action = 'file recorded in Amcache'; RecordKind = 'Amcache file entry'; Field = 'SHA1'; Rank = 2; Grade = 'opinion'; RestsOn = 'the order of the values that matter' }
        @{ Action = 'file recorded in Amcache'; RecordKind = 'Amcache file entry'; Field = 'SHA1OfFirstBytes'; Rank = 3; Grade = 'opinion'; RestsOn = 'the order of the values that matter' }
        @{ Action = 'file recorded in Amcache'; RecordKind = 'Amcache file entry'; Field = 'OriginalFileName'; Rank = 4; Grade = 'opinion'; RestsOn = 'the order of the values that matter' }
        @{ Action = 'file recorded in Amcache'; RecordKind = 'Amcache file entry'; Field = 'Size'; Rank = 5; Grade = 'opinion'; RestsOn = 'the order of the values that matter' }
        @{ Action = 'file recorded in Amcache'; RecordKind = 'Amcache file entry'; Field = 'ProductName'; Rank = 6; Grade = 'opinion'; RestsOn = 'the order of the values that matter' }
        @{ Action = 'file recorded in Amcache'; RecordKind = 'Amcache file entry'; Field = 'Publisher'; Rank = 7; Grade = 'opinion'; RestsOn = 'the order of the values that matter' }
        @{ Action = 'file recorded in Amcache'; RecordKind = 'Amcache file entry'; Field = 'Version'; Rank = 8; Grade = 'opinion'; RestsOn = 'the order of the values that matter' }
        @{ Action = 'file recorded in Amcache'; RecordKind = 'Amcache file entry'; Field = 'Folder'; Rank = 9; Grade = 'opinion'; RestsOn = 'the order of the values that matter' }
        @{ Action = 'file recorded in Amcache'; RecordKind = 'Amcache file entry'; Field = 'Files'; Rank = 10; Grade = 'opinion'; RestsOn = 'the order of the values that matter' }
        @{ Action = 'file recorded in Amcache'; RecordKind = 'Amcache file entry'; Field = 'FilePaths'; Rank = 11; Grade = 'opinion'; RestsOn = 'the order of the values that matter' }
    )
    ActionLevels = @(
        @{ Action = 'program used in a period'; Roles = @(); Criticality = '5 informational'; Grade = 'opinion'; RestsOn = 'knowledge base' }
        @{ Action = 'command opened from the Run box'; Roles = @(); Criticality = '5 informational'; Grade = 'opinion'; RestsOn = 'knowledge base' }
        # None is held.
        @{ Action = 'file recorded in Amcache'; Roles = @(); Criticality = '6 not stated'; Grade = 'none'; RestsOn = 'knowledge base' }
        # As the resume from sleep and the one from hibernation.
        @{ Action = 'host resumed'; Roles = @('workstation'); Criticality = '5 informational'; Grade = 'opinion'; RestsOn = 'knowledge base' }
        @{ Action = 'host resumed'; Roles = @('domain controller', 'member server', 'standalone server'); Criticality = '4 low'; Grade = 'opinion'; RestsOn = 'knowledge base' }
    )
    ProgramFields = @(
        @{ RecordKind = 'SRUM use in a period'; Field = 'Program'; Holds = 'path'; Shows = 'match'
           Where = @(); Grade = 'inferred'; RestsOn = 'knowledge base' }
        @{ RecordKind = 'SRUM use by file name'; Field = 'ExeInfo'; Holds = 'name'; Shows = 'match'
           Where = @(); Grade = 'inferred'; RestsOn = 'knowledge base' }
    )
    # Which uses are ordinary: on a use that is a row of its own alone.
    NoiseRules = @(
        @{ Name = 'listed program of Windows used, by SRUM'; Kinds = @('SRUM use in a period'); Roles = @(); Releases = @()
           Actions = @('program used in a period')
           Clauses = @(
            , @(@{ Field = 'ExeInfo'; Test = 'ends-with'; Values = @(
                '\Microsoft.NET\Framework64\v2.0.50727\dw20.exe',
                '\Microsoft.NET\Framework64\v4.0.30319\ngentask.exe',
                '\Microsoft.NET\Framework\v4.0.30319\ngentask.exe', '\servicing\TrustedInstaller.exe',
                '\System32\AggregatorHost.exe', '\System32\AppHostRegistrationVerifier.exe', '\System32\audiodg.exe',
                '\System32\backgroundTaskHost.exe', '\System32\bdeuisrv.exe', '\System32\ClipUp.exe',
                '\System32\Defrag.exe', '\System32\DeviceCensus.exe', '\System32\disksnapshot.exe',
                '\System32\dmclient.exe', '\System32\drvinst.exe', '\System32\dstokenclean.exe', '\System32\dwm.exe',
                '\System32\dxgiadaptercache.exe', '\System32\fontdrvhost.exe', '\System32\lpremove.exe',
                '\System32\mcbuilder.exe', '\System32\MoUsoCoreWorker.exe', '\System32\MusNotification.exe',
                '\System32\netcfg.exe', '\System32\NetCfgNotifyObjectHost.exe', '\System32\oobe\audit.exe',
                '\System32\oobe\FirstLogonAnim.exe', '\System32\oobe\msoobe.exe', '\System32\oobe\oobeldr.exe',
                '\System32\oobe\UserOOBEBroker.exe', '\System32\oobe\windeploy.exe', '\System32\pcaui.exe',
                '\System32\PickerHost.exe', '\System32\poqexec.exe', '\System32\provtool.exe',
                '\System32\RuntimeBroker.exe', '\System32\ServerManagerLauncher.exe', '\System32\sessionmsg.exe',
                '\System32\SgrmBroker.exe', '\System32\sihost.exe', '\System32\smartscreen.exe', '\System32\smss.exe',
                '\System32\Speech_OneCore\common\SpeechModelDownload.exe', '\System32\SppExtComObj.Exe',
                '\System32\sppsvc.exe', '\System32\SrTasks.exe', '\System32\upfc.exe', '\System32\vds.exe',
                '\System32\vdsldr.exe', '\System32\wbem\unsecapp.exe', '\System32\wbem\WMIADAP.exe',
                '\System32\wimserv.exe', '\System32\wlanext.exe', '\System32\wsqmcons.exe', '\System32\WUDFHost.exe',
                '\SystemApps\Microsoft.LockApp_cw5n1h2txyewy\LockApp.exe',
                '\SystemApps\Microsoft.Windows.StartMenuExperienceHost_cw5n1h2txyewy\StartMenuExperienceHost.exe',
                '\SystemApps\MicrosoftWindows.Client.CBS_cw5n1h2txyewy\SearchHost.exe',
                '\SystemApps\MicrosoftWindows.Client.CBS_cw5n1h2txyewy\TextInputHost.exe',
                '\SystemApps\ShellExperienceHost_cw5n1h2txyewy\ShellExperienceHost.exe',
                '\UUS\amd64\MoUsoCoreWorker.exe') }))
           Words = 'one of 61 programs, by its path in the Windows folder, on a row with no run of it known'
           Caveat = 'that these records are routine is inferred by the knowledge base; SRUM names no parent or command line: a use by an intruder, a file put in the place of the program and an intruder''s code in it look the same'
           Grade = 'inferred'; RestsOn = 'knowledge base' }
        @{ Name = 'csrss.exe, lsass.exe or services.exe used as SYSTEM, by SRUM'; Kinds = @('SRUM use in a period'); Roles = @(); Releases = @()
           Actions = @('program used in a period')
           Clauses = @(
            @(, @{ Field = 'ExeInfo'; Test = 'ends-with'; Values = @('\System32\csrss.exe', '\System32\lsass.exe', '\System32\services.exe') }),
            @(, @{ Field = 'Sid'; Test = 'equals'; Values = @('S-1-5-18') }))
           Words = 'one of the three by its path in the Windows folder, as SYSTEM, on a row with no run of it known'
           Caveat = 'that these records are routine is inferred by the knowledge base; SRUM names no parent or command line: a second copy started as SYSTEM, a file put in its place and an intruder''s code in it, as in a theft of credentials from lsass.exe, look the same'
           Grade = 'inferred'; RestsOn = 'knowledge base' }
        @{ Name = 'svchost.exe used, by SRUM'; Kinds = @('SRUM use in a period'); Roles = @(); Releases = @()
           Actions = @('program used in a period')
           Clauses = @(
            , @(@{ Field = 'ExeInfo'; Test = 'ends-with'; Values = @(
                '\System32\svchost.exe', '\System32\svchost.exe [AarSvcGroup]', '\System32\svchost.exe [appmodel]',
                '\System32\svchost.exe [AppReadiness]', '\System32\svchost.exe [AssignedAccessManagerSvc]',
                '\System32\svchost.exe [autoTimeSvc]', '\System32\svchost.exe [AxInstSVGroup]',
                '\System32\svchost.exe [BcastDVRUserService]', '\System32\svchost.exe [BthAppGroup]',
                '\System32\svchost.exe [bthaudiosvc]', '\System32\svchost.exe [Camera]',
                '\System32\svchost.exe [CameraMonitor]', '\System32\svchost.exe [ClipboardSvcGroup]',
                '\System32\svchost.exe [CloudIdServiceGroup]', '\System32\svchost.exe [DcomLaunch]',
                '\System32\svchost.exe [defragsvc]', '\System32\svchost.exe [DevicesFlow]',
                '\System32\svchost.exe [diagnostics]', '\System32\svchost.exe [DialogBlockingService]',
                '\System32\svchost.exe [GPSvcGroup]', '\System32\svchost.exe [GraphicsPerfSvcGroup]',
                '\System32\svchost.exe [ICService]', '\System32\svchost.exe [imgsvc]',
                '\System32\svchost.exe [InvSvcGroup]', '\System32\svchost.exe [KpsSvcGroup]',
                '\System32\svchost.exe [LocalService]', '\System32\svchost.exe [LocalServiceAndNoImpersonation]',
                '\System32\svchost.exe [LocalServiceAndNoImpersonationRedirectionGuard]',
                '\System32\svchost.exe [LocalServiceHttp]', '\System32\svchost.exe [LocalServiceNetworkRestricted]',
                '\System32\svchost.exe [LocalServiceNoNetwork]',
                '\System32\svchost.exe [LocalServiceNoNetworkFirewall]',
                '\System32\svchost.exe [LocalServicePeerNet]', '\System32\svchost.exe [LocalServiceRedirectionGuard]',
                '\System32\svchost.exe [LocalSystemNetworkRestricted]',
                '\System32\svchost.exe [McpManagementServiceGroup]', '\System32\svchost.exe [netprofm]',
                '\System32\svchost.exe [netsvcs]', '\System32\svchost.exe [netsvcsRedirectionGuard]',
                '\System32\svchost.exe [NetworkService]', '\System32\svchost.exe [NetworkServiceAndNoImpersonation]',
                '\System32\svchost.exe [NetworkServiceNetworkRestricted]', '\System32\svchost.exe [osprivacy]',
                '\System32\svchost.exe [osrss]', '\System32\svchost.exe [P9RdrService]',
                '\System32\svchost.exe [PeerDist]', '\System32\svchost.exe [PenService]',
                '\System32\svchost.exe [print]', '\System32\svchost.exe [PrintWorkflow]',
                '\System32\svchost.exe [rdxgroup]', '\System32\svchost.exe [RPCSS]', '\System32\svchost.exe [sdrsvc]',
                '\System32\svchost.exe [SessionEnvSvc]', '\System32\svchost.exe [smbsvcs]',
                '\System32\svchost.exe [smphost]', '\System32\svchost.exe [swprv]', '\System32\svchost.exe [TapiSrv]',
                '\System32\svchost.exe [termsvcs]', '\System32\svchost.exe [UdkSvcGroup]',
                '\System32\svchost.exe [UnistackSvcGroup]', '\System32\svchost.exe [UserProfileService]',
                '\System32\svchost.exe [utcsvc]', '\System32\svchost.exe [WbioSvcGroup]',
                '\System32\svchost.exe [wcssvc]', '\System32\svchost.exe [WebThreatDefense]',
                '\System32\svchost.exe [WepHostSvcGroup]', '\System32\svchost.exe [WerSvcGroup]',
                '\System32\svchost.exe [WSAIFabricSvcGroup]', '\System32\svchost.exe [wsappx]',
                '\System32\svchost.exe [wswpnservice]', '\System32\svchost.exe [wusvcs]') }))
           Words = 'svchost.exe in System32, by its path in the Windows folder, with no group of services named or one of 70, on a row with no run of it known'
           Caveat = 'that these records are routine is inferred by the knowledge base; SRUM names no parent or command line: SRUM names no service: an intruder''s service in one of these groups, a use of it as a cover and a file put in its place look the same'
           Grade = 'inferred'; RestsOn = 'knowledge base' }
        @{ Name = 'service host under a name that SRUM gives it'; Kinds = @('SRUM use in a period'); Roles = @(); Releases = @()
           Actions = @('program used in a period')
           Clauses = @(
            @(, @{ Field = 'ExeInfo'; Test = 'starts-with'; Values = @('svc.') }),
            @(, @{ Field = 'ExeInfo'; Test = 'ends-with'; Values = @('_1234567890abc') }))
           Words = 'a text that begins svc. and ends _1234567890abc, which SRUM gives a host of services, on a row with no run of it known'
           Caveat = 'that these records are routine is inferred by the knowledge base; SRUM names no parent or command line: that such a text is a host of services is inferred too, and it names no service: an intruder''s looks the same'
           Grade = 'inferred'; RestsOn = 'knowledge base' }
        # The two are ordinary on some releases alone, as their starts by Prefetch are.
        @{ Name = 'mscorsvw.exe used as SYSTEM, by SRUM'; Kinds = @('SRUM use in a period'); Roles = @()
           Releases = @(
                'Windows 8', 'Windows 8.1', 'Windows 10 1507', 'Windows 10 1511', 'Windows 10 1607', 'Windows 10 1703', 'Windows 10 1709'
                'Windows 10 1803', 'Windows 10 1809', 'Windows 10 1903', 'Windows 10 1909', 'Windows 10 2004', 'Windows 10 20H2', 'Windows 10 21H1'
                'Windows 10 21H2', 'Windows 10 22H2', 'Windows 11 21H2', 'Windows 11 22H2', 'Windows 11 23H2', 'Windows 11 24H2', 'Windows 11 25H2'
                'Windows Server 2012', 'Windows Server 2012 R2', 'Windows Server 2016', 'Windows Server 2019', 'Windows Server 2022', 'Windows Server 2025')
           Actions = @('program used in a period')
           Clauses = @(
            @(, @{ Field = 'ExeInfo'; Test = 'ends-with'; Values = @('\Microsoft.NET\Framework64\v4.0.30319\mscorsvw.exe', '\Microsoft.NET\Framework\v4.0.30319\mscorsvw.exe') }),
            @(, @{ Field = 'Sid'; Test = 'equals'; Values = @('S-1-5-18') }))
           Words = 'mscorsvw.exe of .NET Framework 4 by its path in the Windows folder, as SYSTEM, on a row with no run of it known'
           Caveat = 'that these records are routine is inferred by the knowledge base; SRUM names no parent or command line: a use by an intruder, a file put in the place of the program and an intruder''s code in it look the same; that native images of .NET code were made, as an installer or an intruder can ask for with ngen.exe, is dropped with it'
           Grade = 'inferred'; RestsOn = 'knowledge base' }
        @{ Name = 'TiWorker.exe used as SYSTEM, by SRUM'; Kinds = @('SRUM use in a period'); Roles = @()
           Releases = @(
                'Windows 8', 'Windows 8.1', 'Windows 10 1507', 'Windows 10 1511', 'Windows 10 1607', 'Windows 10 1703', 'Windows 10 1709'
                'Windows 10 1803', 'Windows 10 1809', 'Windows 10 1903', 'Windows 10 1909', 'Windows 10 2004', 'Windows 10 20H2', 'Windows 10 21H1'
                'Windows 10 21H2', 'Windows 10 22H2', 'Windows 11 21H2', 'Windows 11 22H2', 'Windows 11 23H2', 'Windows 11 24H2', 'Windows 11 25H2'
                'Windows Server 2012', 'Windows Server 2012 R2', 'Windows Server 2016', 'Windows Server 2019', 'Windows Server 2022', 'Windows Server 2025')
           Actions = @('program used in a period')
           Clauses = @(
            @(, @{ Field = 'ExeInfo'; Test = 'contains'; Values = @('\WinSxS\amd64_microsoft-windows-servicingstack_') }),
            @(, @{ Field = 'ExeInfo'; Test = 'ends-with'; Values = @('\TiWorker.exe') }),
            @(, @{ Field = 'Sid'; Test = 'equals'; Values = @('S-1-5-18') }))
           Words = 'TiWorker.exe below a servicing stack''s folder of WinSxS, by its path in the Windows folder, as SYSTEM, on a row with no run of it known'
           Caveat = 'that these records are routine is inferred by the knowledge base; SRUM names no parent or command line: a use by an intruder, a file put in the place of the program and an intruder''s code in it look the same; that Windows was serviced, an update or a feature that a person or an intruder can have asked for, is dropped with it'
           Grade = 'inferred'; RestsOn = 'knowledge base' }
        # The first two clauses together hold each of the four to its own account.
        @{ Name = 'spoolsv.exe, SearchIndexer.exe, wininit.exe or msdtc.exe used with no network use, by SRUM'; Kinds = @('SRUM use in a period'); Roles = @(); Releases = @()
           Actions = @('program used in a period')
           Clauses = @(
            @(@{ Field = 'ExeInfo'; Test = 'ends-with'; Values = @('\System32\spoolsv.exe', '\System32\SearchIndexer.exe', '\System32\wininit.exe') },
              @{ Field = 'Sid'; Test = 'equals'; Values = @('S-1-5-20') }),
            @(@{ Field = 'ExeInfo'; Test = 'ends-with'; Values = @('\System32\msdtc.exe') }, @{ Field = 'Sid'; Test = 'equals'; Values = @('S-1-5-18') }),
            @(, @{ Field = 'BytesSent'; Test = 'not-exists'; Values = @() }),
            @(, @{ Field = 'BytesReceived'; Test = 'not-exists'; Values = @() }))
           Words = 'one of the first three as SYSTEM or msdtc.exe as NETWORK SERVICE, by its path in the Windows folder, with no byte sent or received, on a row with no run of it known'
           Caveat = 'that these records are routine is inferred by the knowledge base; SRUM names no parent or command line: a second copy started under that account, a file put in its place and an intruder''s code or DLL in it look the same; that printing, the index or the transaction coordinator worked, or Windows ran, is dropped with it'
           Grade = 'inferred'; RestsOn = 'knowledge base' }
    )
    NoiseContext = @(
        @{ Rule = 'listed program of Windows used, by SRUM'
           Needs = 'its place in the Windows folder'; Field = 'ExeInfo'; RecordKind = ''; RecordField = ''
           Clauses = @()
           SecondsBefore = 0; SecondsAfter = 0
           Grade = 'inferred'; RestsOn = 'knowledge base' }
        @{ Rule = 'csrss.exe, lsass.exe or services.exe used as SYSTEM, by SRUM'
           Needs = 'its place in the Windows folder'; Field = 'ExeInfo'; RecordKind = ''; RecordField = ''
           Clauses = @()
           SecondsBefore = 0; SecondsAfter = 0
           Grade = 'inferred'; RestsOn = 'knowledge base' }
        @{ Rule = 'svchost.exe used, by SRUM'
           Needs = 'its place in the Windows folder'; Field = 'ExeInfo'; RecordKind = ''; RecordField = ''
           Clauses = @()
           SecondsBefore = 0; SecondsAfter = 0
           Grade = 'inferred'; RestsOn = 'knowledge base' }
        @{ Rule = 'mscorsvw.exe used as SYSTEM, by SRUM'
           Needs = 'its place in the Windows folder'; Field = 'ExeInfo'; RecordKind = ''; RecordField = ''
           Clauses = @()
           SecondsBefore = 0; SecondsAfter = 0
           Grade = 'inferred'; RestsOn = 'knowledge base' }
        @{ Rule = 'TiWorker.exe used as SYSTEM, by SRUM'
           Needs = 'its place in the Windows folder'; Field = 'ExeInfo'; RecordKind = ''; RecordField = ''
           Clauses = @()
           SecondsBefore = 0; SecondsAfter = 0
           Grade = 'inferred'; RestsOn = 'knowledge base' }
        @{ Rule = 'spoolsv.exe, SearchIndexer.exe, wininit.exe or msdtc.exe used with no network use, by SRUM'
           Needs = 'its place in the Windows folder'; Field = 'ExeInfo'; RecordKind = ''; RecordField = ''
           Clauses = @()
           SecondsBefore = 0; SecondsAfter = 0
           Grade = 'inferred'; RestsOn = 'knowledge base' }
    )
}

# Stage 2: 2-correlator
# Conditions over several actions (ADR 0012), each a count: AtLeast rows of
# Action, or a narrower kind, with one value in each of KeyFields (fields of
# their RecordKind record), the first and the last within WithinSeconds. A
# match gives the row Criticality and Techniques. None: no source holds the
# numbers of one. The form of a row:
#   @{ Name = 'refused repeatedly from one address'; Action = 'logon refused'
#      RecordKind = 'Security 4625'; KeyFields = @('IpAddress'); AtLeast = 3
#      WithinSeconds = 60; Criticality = '6 not stated'; Techniques = @() }
$GroupConditions = @()

# Stage 3: 3-refused-logons
# The attempts told as one row, a run of them (our own choice): each of Action,
# or a narrower kind, by one record of RecordKind, that follow one another from
# one address for one account (AccountField, in any letter case) with one value
# in each of SameFields; attempts for another account between them end no run.
# The account's domain, one of SameFields, is part of the account: the field
# whose Form in $FieldRoles is domain. EndedBy: the kind of record of an attempt
# that succeeded, whose AccountField is the same field; one from that address
# ends every account's run from there. No number of attempts and no time between
# two is set. Anonymous: the kind of EndedBy's record that accepted no account:
# it ends the runs too, but is no logon that got in after refused ones, nor one
# that stands between. SpraySameFields: what the attempts of a password spray
# share beside the address, whatever the account and the reason
# (src\SprayFinder.cs).
$AttemptRuns = @(
    @{ Action = 'logon refused'; RecordKind = 'Security 4625'; AccountField = 'TargetUserName'
       SameFields = @('TargetDomainName', 'LogonType', 'Status', 'SubStatus'); EndedBy = 'Security 4624'
       Anonymous = 'Security 4624 type 3 where TargetUserSid is S-1-5-7'; SpraySameFields = @('LogonType') }
)

# What the two rows of several attempts read in place of their kind of action's
# Label ($ActionKinds), after 'First of' or 'Last of', {} their number (our own
# words).
$AttemptLabels = @(
    @{ Action = 'logon refused'; Label = '{} refused logons' }
    @{ Action = 'interactive logon refused'; Label = '{} refused interactive logons (logon type 2)' }
    @{ Action = 'network logon refused'; Label = '{} refused network logons (logon type 3)' }
    @{ Action = 'batch logon refused'; Label = '{} refused batch logons (logon type 4)' }
    @{ Action = 'service logon refused'; Label = '{} refused service logons (logon type 5)' }
    @{ Action = 'network cleartext logon refused'; Label = '{} refused network logons with a cleartext password (logon type 8)' }
    @{ Action = 'new credentials logon refused'; Label = '{} refused logons with new credentials for outbound connections (logon type 9)' }
    @{ Action = 'remote interactive logon refused'; Label = '{} refused Remote Desktop logons (logon type 10)' }
    @{ Action = 'cached interactive logon refused'; Label = '{} refused interactive logons with cached credentials (logon type 11)' }
)

# The actions of which those that follow one another, alike in everything but the
# time, are one row (src\RepeatFolder.cs; our own choice): each of Action alone, by
# records of RecordKind alone. What is shown of them has to be the same; KeyFields,
# the record's own values that have to be the same beside it, an address however
# it is written; a row with a record that has no value in one of them is never in a
# run. TextPart: a part of the record's unnamed text ($DataParts) that one of the
# kind has to have, '' where the kind asks for none; Details gives it of a run
# alone, since those of one action have the whole text. Another PauseSeconds or
# more after the last is a run of its own.
# SidField and NameField: the account, which Get-ComputerAccountSid has to hold
# for another host's computer account; '' where the kind asks for none. EndedVia:
# what a session's end is taken in by (Via); one that lasted longer than the pause
# is a row of its own; '' where there is no session. The words: One and Several of
# them, and SeveralText, what Text, a text of the action's phrase, reads on their
# rows, after 'First of' or 'Last of', <number> their number. The cause of a
# failed update is its error and its source, not the address asked, which holds
# the versions of the day. Of the error reports only those of WUDFVerifierFailure
# have their parameters read, and so are of the kind.
$FoldedKinds = @(
    @{ Action = 'network logon of a name ending in $'; RecordKind = 'Security 4624 type 3'; TextPart = ''
       SidField = 'TargetUserSid'; NameField = 'TargetUserName'
       KeyFields = @('TargetUserSid', 'IpAddress', 'AuthenticationPackageName'); PauseSeconds = 3600; EndedVia = 'logon session ended by'
       One = 'logon'; Several = 'logons'
       Text = 'A network logon by {}'; SeveralText = '<number> network logons by {}' }
    @{ Action = 'security intelligence update failed'; RecordKind = 'Defender 2001'; TextPart = ''
       SidField = ''; NameField = ''
       KeyFields = @('Error Code', 'Error Description', 'Update Source'); PauseSeconds = 21600; EndedVia = ''
       One = 'failed update'; Several = 'failed updates'
       Text = 'A security intelligence update failed'; SeveralText = '<number> failed security intelligence updates' }
    @{ Action = 'share connection failed'; RecordKind = 'SMBClient 31010'; TextPart = ''
       SidField = ''; NameField = ''
       KeyFields = @('ShareName', 'Reason', 'Status'); PauseSeconds = 3600; EndedVia = ''
       One = 'failure'; Several = 'failures'
       Text = 'A share could not be opened on a server'; SeveralText = '<number> failures to open a share on a server' }
    @{ Action = 'Windows error report created'; RecordKind = 'Windows Error Reporting 1001'; TextPart = 'Parameters'
       SidField = ''; NameField = ''
       KeyFields = @('EventName', 'Parameters'); PauseSeconds = 3600; EndedVia = ''
       One = 'report'; Several = 'reports'
       Text = 'A Windows Error Reporting report was created'; SeveralText = '<number> Windows Error Reporting reports' }
)

# What Details gives after the ranked fields by our own choice, in
# $DetailFields' form: the account a record's header names where whether it
# acted is not settled. It is shown for what it is and names nobody in Account
# (a WinRM record's does where it is a person's: $AttributionFields).
# And the sensitive privileges a logon was given, the mark of an administrator's
# session: the knowledge base ranks them for logon alone. A narrower kind it
# ranks nothing for (system logon) takes logon's fields, and has no row here:
# one would stand in their place (src\LeadingValues.cs).
# And a change of the clock in the form of Windows' own time service, ranked as
# the knowledge base ranks any change of the clock, less who acted, which the
# form gives: it has this narrower kind take that order as it is, the account
# first.
# And of a Prefetch run the paths that may be its program's, where the file
# proves none of several, and the file's run count (Get-PrefetchRun).
# And how often a launch was asked for, by each record of it, and on a start's
# row what the launch names where that is no program, and the shortcut it was
# launched through.
# And of a use in a period since when it was, and how often and how much.
# And of a task's action that failed the task and the action: the knowledge base
# ranks the error and the run alone, and where the log no longer holds the run's
# other records, nothing else on the row says which task it was.
# And up to when Defender removed its history, the text that was converted.
$OwnDetailFields = @(
    @{ Action = 'malware history deleted'; RecordKind = 'Defender 1013'; Field = 'TimestampAsWritten'; Rank = 90; Grade = 'none'; RestsOn = 'our own choice' }
    @{ Action = 'process created'; RecordKind = 'Prefetch run'; Field = 'CandidatePath'; Rank = 90; Grade = 'none'; RestsOn = 'our own choice' }
    @{ Action = 'process created'; RecordKind = 'Prefetch run'; Field = 'RunCount'; Rank = 91; Grade = 'none'; RestsOn = 'our own choice' }
    @{ Action = 'process created'; RecordKind = 'UserAssist value'; Field = 'LaunchCount'; Rank = 92; Grade = 'none'; RestsOn = 'our own choice' }
    @{ Action = 'process created'; RecordKind = 'RecentApps entry'; Field = 'LaunchCount'; Rank = 93; Grade = 'none'; RestsOn = 'our own choice' }
    @{ Action = 'process created'; RecordKind = 'UserAssist value'; Field = 'Launched'; Rank = 94; Grade = 'none'; RestsOn = 'our own choice' }
    @{ Action = 'process created'; RecordKind = 'RecentApps entry'; Field = 'Launched'; Rank = 94; Grade = 'none'; RestsOn = 'our own choice' }
    @{ Action = 'process created'; RecordKind = 'UserAssist shortcut'; Field = 'Shortcut'; Rank = 95; Grade = 'none'; RestsOn = 'our own choice' }
    @{ Action = 'program launch asked for'; RecordKind = 'UserAssist value'; Field = 'LaunchCount'; Rank = 90; Grade = 'none'; RestsOn = 'our own choice' }
    @{ Action = 'program launch asked for'; RecordKind = 'RecentApps entry'; Field = 'LaunchCount'; Rank = 91; Grade = 'none'; RestsOn = 'our own choice' }
    @{ Action = 'program launch asked for'; RecordKind = 'UserAssist shortcut'; Field = 'LaunchCount'; Rank = 92; Grade = 'none'; RestsOn = 'our own choice' }
    @{ Action = 'program used in a period'; RecordKind = 'SRUM use in a period'; Field = 'InUseAfter'; Rank = 90; Grade = 'none'; RestsOn = 'our own choice' }
    @{ Action = 'program used in a period'; RecordKind = 'SRUM use in a period'; Field = 'LastRecorded'; Rank = 91; Grade = 'none'; RestsOn = 'our own choice' }
    @{ Action = 'program used in a period'; RecordKind = 'SRUM use in a period'; Field = 'TimesRecorded'; Rank = 92; Grade = 'none'; RestsOn = 'our own choice' }
    @{ Action = 'program used in a period'; RecordKind = 'SRUM use in a period'; Field = 'BytesSent'; Rank = 93; Grade = 'none'; RestsOn = 'our own choice' }
    @{ Action = 'program used in a period'; RecordKind = 'SRUM use in a period'; Field = 'BytesReceived'; Rank = 94; Grade = 'none'; RestsOn = 'our own choice' }
    @{ Action = 'program used in a period'; RecordKind = 'SRUM use by file name'; Field = 'InUseAfter'; Rank = 90; Grade = 'none'; RestsOn = 'our own choice' }
    @{ Action = 'program used in a period'; RecordKind = 'SRUM use by file name'; Field = 'LastRecorded'; Rank = 91; Grade = 'none'; RestsOn = 'our own choice' }
    @{ Action = 'program used in a period'; RecordKind = 'SRUM use by file name'; Field = 'TimesRecorded'; Rank = 92; Grade = 'none'; RestsOn = 'our own choice' }
    @{ Action = 'scheduled task ran'; RecordKind = 'TaskScheduler 202'; Field = 'TaskName'; Rank = 90; Grade = 'none'; RestsOn = 'our own choice' }
    @{ Action = 'scheduled task ran'; RecordKind = 'TaskScheduler 202'; Field = 'ActionName'; Rank = 91; Grade = 'none'; RestsOn = 'our own choice' }
    @{ Action = 'system time changed by Windows time'; RecordKind = 'Security 4616'; Field = 'NewTime'; Rank = 1; Grade = 'none'; RestsOn = 'our own choice' }
    @{ Action = 'system time changed by Windows time'; RecordKind = 'Security 4616'; Field = 'PreviousTime'; Rank = 2; Grade = 'none'; RestsOn = 'our own choice' }
    @{ Action = 'system time changed by Windows time'; RecordKind = 'Security 4616'; Field = 'ProcessName'; Rank = 3; Grade = 'none'; RestsOn = 'our own choice' }
    @{ Action = 'system time changed by Windows time'; RecordKind = 'Security 4616'; Field = 'ProcessId'; Rank = 4; Grade = 'none'; RestsOn = 'our own choice' }
    @{ Action = 'system time changed by Windows time'; RecordKind = 'Security 4616'; Field = 'SubjectLogonId'; Rank = 5; Grade = 'none'; RestsOn = 'our own choice' }
    @{ Action = 'system time changed by Windows time'; RecordKind = 'Kernel-General 1'; Field = 'NewTime'; Rank = 1; Grade = 'none'; RestsOn = 'our own choice' }
    @{ Action = 'system time changed by Windows time'; RecordKind = 'Kernel-General 1'; Field = 'OldTime'; Rank = 2; Grade = 'none'; RestsOn = 'our own choice' }
    @{ Action = 'system time changed by Windows time'; RecordKind = 'Kernel-General 1'; Field = 'ProcessName'; Rank = 3; Grade = 'none'; RestsOn = 'our own choice' }
    @{ Action = 'system time changed by Windows time'; RecordKind = 'Kernel-General 1'; Field = 'ProcessID'; Rank = 4; Grade = 'none'; RestsOn = 'our own choice' }
    @{ Action = 'system time changed by Windows time'; RecordKind = 'Kernel-General 1'; Field = 'Header/UserId'; Rank = 6; Grade = 'none'; RestsOn = 'our own choice' }
    @{ Action = 'system time changed by Windows time'; RecordKind = 'Kernel-General 1'; Field = 'TimeDeltaInMs'; Rank = 7; Grade = 'none'; RestsOn = 'our own choice' }
    @{ Action = 'service start type changed'; RecordKind = 'System 7040'; Field = 'Header/UserId'; Rank = 90; Grade = 'none'; RestsOn = 'our own choice' }
    @{ Action = 'WinRM connection failed'; RecordKind = 'WinRM 161'; Field = 'Header/UserId'; Rank = 90; Grade = 'none'; RestsOn = 'our own choice' }
    @{ Action = 'WinRM operation failed'; RecordKind = 'WinRM 142'; Field = 'Header/UserId'; Rank = 90; Grade = 'none'; RestsOn = 'our own choice' }
    @{ Action = 'batch logon'; RecordKind = 'Security 4672'; Field = 'PrivilegeList'; Rank = 90; Grade = 'none'; RestsOn = 'our own choice' }
    @{ Action = 'cached interactive logon'; RecordKind = 'Security 4672'; Field = 'PrivilegeList'; Rank = 90; Grade = 'none'; RestsOn = 'our own choice' }
    @{ Action = 'cached remote interactive logon'; RecordKind = 'Security 4672'; Field = 'PrivilegeList'; Rank = 90; Grade = 'none'; RestsOn = 'our own choice' }
    @{ Action = 'interactive logon'; RecordKind = 'Security 4672'; Field = 'PrivilegeList'; Rank = 90; Grade = 'none'; RestsOn = 'our own choice' }
    @{ Action = 'logon from another host'; RecordKind = 'Security 4672'; Field = 'PrivilegeList'; Rank = 90; Grade = 'none'; RestsOn = 'our own choice' }
    @{ Action = 'network cleartext logon'; RecordKind = 'Security 4672'; Field = 'PrivilegeList'; Rank = 90; Grade = 'none'; RestsOn = 'our own choice' }
    @{ Action = 'network logon'; RecordKind = 'Security 4672'; Field = 'PrivilegeList'; Rank = 90; Grade = 'none'; RestsOn = 'our own choice' }
    @{ Action = 'new credentials logon'; RecordKind = 'Security 4672'; Field = 'PrivilegeList'; Rank = 90; Grade = 'none'; RestsOn = 'our own choice' }
    @{ Action = 'remote interactive logon'; RecordKind = 'Security 4672'; Field = 'PrivilegeList'; Rank = 90; Grade = 'none'; RestsOn = 'our own choice' }
    @{ Action = 'service logon'; RecordKind = 'Security 4672'; Field = 'PrivilegeList'; Rank = 90; Grade = 'none'; RestsOn = 'our own choice' }
)

# What the messages of Defender say that a record names by %% and their number
# alone ($MessageReferences): Details gives the text with the number beside it.
# One number is the same message in every field. The texts are those of one
# version of Defender (the knowledge base, inferred for the others).
# Not here, so shown as not in the record: 827, the product's name, and 863,
# whose texts are known to differ by version; and 836 to 842, 858, 892 and 896,
# which are sentences that the knowledge base gives in its own words.
$MessageTexts = @(
    @{ Number = 800; Text = 'AntiVirus'; Grade = 'inferred' }
    @{ Number = 801; Text = 'AntiSpyware'; Grade = 'inferred' }
    @{ Number = 802; Text = 'Antimalware'; Grade = 'inferred' }
    @{ Number = 803; Text = 'Full'; Grade = 'inferred' }
    @{ Number = 804; Text = 'Delta'; Grade = 'inferred' }
    @{ Number = 805; Text = 'Full Scan'; Grade = 'inferred' }
    @{ Number = 806; Text = 'Quick Scan'; Grade = 'inferred' }
    @{ Number = 807; Text = 'Custom Scan'; Grade = 'inferred' }
    @{ Number = 808; Text = 'Remove'; Grade = 'inferred' }
    @{ Number = 809; Text = 'Quarantine'; Grade = 'inferred' }
    @{ Number = 810; Text = 'Clean'; Grade = 'inferred' }
    @{ Number = 811; Text = 'Allow'; Grade = 'inferred' }
    @{ Number = 812; Text = 'Unknown'; Grade = 'inferred' }
    @{ Number = 813; Text = 'Suspended'; Grade = 'inferred' }
    @{ Number = 814; Text = 'Allowed'; Grade = 'inferred' }
    @{ Number = 815; Text = 'User'; Grade = 'inferred' }
    @{ Number = 816; Text = 'Scheduled'; Grade = 'inferred' }
    @{ Number = 817; Text = 'Signature Update Folder'; Grade = 'inferred' }
    @{ Number = 818; Text = 'Real-Time Protection'; Grade = 'inferred' }
    @{ Number = 819; Text = 'Downloads and attachments'; Grade = 'inferred' }
    @{ Number = 820; Text = 'System'; Grade = 'inferred' }
    @{ Number = 821; Text = 'Heuristics'; Grade = 'inferred' }
    @{ Number = 822; Text = 'Concrete'; Grade = 'inferred' }
    @{ Number = 823; Text = 'Generic'; Grade = 'inferred' }
    @{ Number = 824; Text = 'Current'; Grade = 'inferred' }
    @{ Number = 825; Text = 'Backup'; Grade = 'inferred' }
    @{ Number = 826; Text = 'Default'; Grade = 'inferred' }
    @{ Number = 828; Text = 'Microsoft Forefront Endpoint Protection'; Grade = 'inferred' }
    @{ Number = 829; Text = 'Microsoft Standalone System Sweeper'; Grade = 'inferred' }
    @{ Number = 830; Text = 'Crash'; Grade = 'inferred' }
    @{ Number = 831; Text = 'Hang'; Grade = 'inferred' }
    @{ Number = 832; Text = 'Not Applicable'; Grade = 'inferred' }
    @{ Number = 833; Text = 'IE Downloads and Outlook Express Attachments'; Grade = 'inferred' }
    @{ Number = 834; Text = 'On Access'; Grade = 'inferred' }
    @{ Number = 835; Text = 'Behavior Monitoring'; Grade = 'inferred' }
    @{ Number = 843; Text = 'Suspicious'; Grade = 'inferred' }
    @{ Number = 844; Text = 'Unknown'; Grade = 'inferred' }
    @{ Number = 845; Text = 'Local machine'; Grade = 'inferred' }
    @{ Number = 846; Text = 'Network share'; Grade = 'inferred' }
    @{ Number = 847; Text = 'Internet'; Grade = 'inferred' }
    @{ Number = 848; Text = 'Executing'; Grade = 'inferred' }
    @{ Number = 849; Text = 'Internal Definition Update Server'; Grade = 'inferred' }
    @{ Number = 850; Text = 'File Share'; Grade = 'inferred' }
    @{ Number = 851; Text = 'Microsoft Malware Protection Center'; Grade = 'inferred' }
    @{ Number = 852; Text = 'Search'; Grade = 'inferred' }
    @{ Number = 853; Text = 'Download'; Grade = 'inferred' }
    @{ Number = 854; Text = 'Install'; Grade = 'inferred' }
    @{ Number = 855; Text = 'Low'; Grade = 'inferred' }
    @{ Number = 856; Text = 'Medium'; Grade = 'inferred' }
    @{ Number = 857; Text = 'High'; Grade = 'inferred' }
    @{ Number = 859; Text = 'Microsoft Update Server'; Grade = 'inferred' }
    @{ Number = 860; Text = 'Microsoft Antimalware'; Grade = 'inferred' }
    @{ Number = 861; Text = 'Microsoft Antimalware'; Grade = 'inferred' }
    @{ Number = 862; Text = 'FastPath'; Grade = 'inferred' }
    @{ Number = 864; Text = 'Signature disable notification'; Grade = 'inferred' }
    @{ Number = 865; Text = 'VDM version'; Grade = 'inferred' }
    @{ Number = 866; Text = 'Timestamp'; Grade = 'inferred' }
    @{ Number = 867; Text = 'No limit'; Grade = 'inferred' }
    @{ Number = 868; Text = 'Manual'; Grade = 'inferred' }
    @{ Number = 869; Text = 'Automatic'; Grade = 'inferred' }
    @{ Number = 870; Text = 'Duration'; Grade = 'inferred' }
    @{ Number = 871; Text = 'None'; Grade = 'inferred' }
    @{ Number = 872; Text = 'Grace period'; Grade = 'inferred' }
    @{ Number = 873; Text = 'Windows Activation Technologies genuine validation failed'; Grade = 'inferred' }
    @{ Number = 874; Text = 'Information Protection Control'; Grade = 'inferred' }
    @{ Number = 875; Text = 'Unknown'; Grade = 'inferred' }
    @{ Number = 876; Text = 'Detected'; Grade = 'inferred' }
    @{ Number = 877; Text = 'Cleaned'; Grade = 'inferred' }
    @{ Number = 878; Text = 'Quarantined'; Grade = 'inferred' }
    @{ Number = 879; Text = 'Removed'; Grade = 'inferred' }
    @{ Number = 880; Text = 'Allowed'; Grade = 'inferred' }
    @{ Number = 881; Text = 'Clean Failed'; Grade = 'inferred' }
    @{ Number = 882; Text = 'Quarantine Failed'; Grade = 'inferred' }
    @{ Number = 883; Text = 'Remove Failed'; Grade = 'inferred' }
    @{ Number = 884; Text = 'Allow Failed'; Grade = 'inferred' }
    @{ Number = 885; Text = 'Unknown'; Grade = 'inferred' }
    @{ Number = 886; Text = 'Network Inspection System'; Grade = 'inferred' }
    @{ Number = 887; Text = 'Not Applicable'; Grade = 'inferred' }
    @{ Number = 888; Text = 'Outgoing traffic'; Grade = 'inferred' }
    @{ Number = 889; Text = 'Incoming traffic'; Grade = 'inferred' }
    @{ Number = 890; Text = 'Block'; Grade = 'inferred' }
    @{ Number = 891; Text = 'Internet Explorer Extension Validation'; Grade = 'inferred' }
    @{ Number = 893; Text = 'Early Launch Antimalware'; Grade = 'inferred' }
    @{ Number = 894; Text = 'TCG Log Inspection'; Grade = 'inferred' }
    @{ Number = 895; Text = 'Remote Server'; Grade = 'inferred' }
    @{ Number = 897; Text = 'AMSI'; Grade = 'inferred' }
    @{ Number = 898; Text = 'AMSI UAC provider'; Grade = 'inferred' }
    @{ Number = 899; Text = 'Windows Defender Advanced Threat Protection'; Grade = 'inferred' }
    @{ Number = 900; Text = 'Shared Signature Root'; Grade = 'inferred' }
    @{ Number = 901; Text = 'Enabled'; Grade = 'inferred' }
    @{ Number = 902; Text = 'Disabled'; Grade = 'inferred' }
)

# The phrases of our own choice, in $DescriptorPieces' form, but that a Text
# can have no {}: it is then the same whatever the record holds. A row stands
# where the knowledge base has no piece for its action and kind of record, one
# from Piece 90 on beside its pieces too, after them, and one from FieldPlace 90
# on in the knowledge base's own piece, where none of its fields has a value
# (Join-OwnTableRow): a Prefetch run with no one path gives its program's name.
$OwnDescriptorPieces = @(
    @{ Action = 'remote desktop service reached'; Piece = 90; InsteadOfLabel = $false; Text = ', refused: wrong user name or password'; FieldPlace = 1; RecordKind = 'RdpCoreTS 140'; Field = 'IPString'; NoValue = @(); Grade = 'none'; RestsOn = 'our own choice' }
    @{ Action = 'process created'; Piece = 1; InsteadOfLabel = $true; Text = 'Process {} was created'; FieldPlace = 90; RecordKind = 'Prefetch run'; Field = 'ExecutableName'; NoValue = @(); Grade = 'none'; RestsOn = 'our own choice' }
    @{ Action = 'PowerShell pipeline executed'; Piece = 90; InsteadOfLabel = $false; Text = ' from script {}'; FieldPlace = 1; RecordKind = 'Windows PowerShell 800'; Field = 'ScriptName'; NoValue = @(); Grade = 'none'; RestsOn = 'our own choice' }
    @{ Action = 'PowerShell pipeline executed'; Piece = 91; InsteadOfLabel = $false; Text = ': {}'; FieldPlace = 1; RecordKind = 'Windows PowerShell 800'; Field = 'CommandLine'; NoValue = @(); Grade = 'none'; RestsOn = 'our own choice' }
    @{ Action = 'scheduled task ran'; Piece = 90; InsteadOfLabel = $false; Text = ': {}'; FieldPlace = 1; RecordKind = 'TaskScheduler 200'; Field = 'ActionName'; NoValue = @(); Grade = 'none'; RestsOn = 'our own choice' }
    @{ Action = 'scheduled task ran'; Piece = 90; InsteadOfLabel = $false; Text = ': {}'; FieldPlace = 2; RecordKind = 'TaskScheduler 201'; Field = 'ActionName'; NoValue = @(); Grade = 'none'; RestsOn = 'our own choice' }
    @{ Action = 'scheduled task ran'; Piece = 91; InsteadOfLabel = $false; Text = ', return code {}'; FieldPlace = 1; RecordKind = 'TaskScheduler 201'; Field = 'ResultCode'; NoValue = @('0'); Grade = 'none'; RestsOn = 'our own choice' }
    # A run that failed, or that Task Scheduler ended, and why: a 111 gives no
    # reason, and a 330 of the same run can stand beside it.
    @{ Action = 'scheduled task ran'; Piece = 92; InsteadOfLabel = $false; Text = ', failed with error {}'; FieldPlace = 1; RecordKind = 'TaskScheduler 103'; Field = 'ResultCode'; NoValue = @(); Grade = 'none'; RestsOn = 'our own choice' }
    @{ Action = 'scheduled task ran'; Piece = 92; InsteadOfLabel = $false; Text = ', failed with error {}'; FieldPlace = 2; RecordKind = 'TaskScheduler 202'; Field = 'ResultCode'; NoValue = @(); Grade = 'none'; RestsOn = 'our own choice' }
    @{ Action = 'scheduled task ran'; Piece = 93; InsteadOfLabel = $false; Text = ', ended by Task Scheduler'; FieldPlace = 1; RecordKind = 'TaskScheduler 329'; Field = 'TaskInstanceId'; NoValue = @(); Grade = 'none'; RestsOn = 'our own choice' }
    @{ Action = 'scheduled task ran'; Piece = 93; InsteadOfLabel = $false; Text = ', ended by Task Scheduler'; FieldPlace = 2; RecordKind = 'TaskScheduler 328'; Field = 'TaskInstanceId'; NoValue = @(); Grade = 'none'; RestsOn = 'our own choice' }
    @{ Action = 'scheduled task ran'; Piece = 93; InsteadOfLabel = $false; Text = ', ended by Task Scheduler'; FieldPlace = 3; RecordKind = 'TaskScheduler 330'; Field = 'TaskInstanceId'; NoValue = @(); Grade = 'none'; RestsOn = 'our own choice' }
    @{ Action = 'scheduled task ran'; Piece = 93; InsteadOfLabel = $false; Text = ', ended by Task Scheduler'; FieldPlace = 4; RecordKind = 'TaskScheduler 111'; Field = 'InstanceId'; NoValue = @(); Grade = 'none'; RestsOn = 'our own choice' }
    @{ Action = 'scheduled task ran'; Piece = 94; InsteadOfLabel = $false; Text = ' at the request of {}'; FieldPlace = 1; RecordKind = 'TaskScheduler 330'; Field = 'UserContext'; NoValue = @(); Grade = 'none'; RestsOn = 'our own choice' }
    @{ Action = 'scheduled task ran'; Piece = 95; InsteadOfLabel = $false; Text = ': it ran longer than the task allows'; FieldPlace = 1; RecordKind = 'TaskScheduler 329'; Field = 'TaskInstanceId'; NoValue = @(); Grade = 'none'; RestsOn = 'our own choice' }
    @{ Action = 'scheduled task ran'; Piece = 96; InsteadOfLabel = $false; Text = ': the computer was no longer idle'; FieldPlace = 1; RecordKind = 'TaskScheduler 328'; Field = 'TaskInstanceId'; NoValue = @(); Grade = 'none'; RestsOn = 'our own choice' }
    @{ Action = 'restore point created'; Piece = 90; InsteadOfLabel = $false; Text = ', asked for by {}'; FieldPlace = 1; RecordKind = 'System Restore 8194'; Field = 'ProcessFileName'; NoValue = @(); Grade = 'none'; RestsOn = 'our own choice' }
    @{ Action = 'software installation finished'; Piece = 1; InsteadOfLabel = $false; Text = ': {}'; FieldPlace = 1; RecordKind = 'MsiInstaller 1033'; Field = 'Product'; NoValue = @(); Grade = 'none'; RestsOn = 'our own choice' }
    @{ Action = 'software installation finished'; Piece = 2; InsteadOfLabel = $false; Text = ' {}'; FieldPlace = 1; RecordKind = 'MsiInstaller 1033'; Field = 'Version'; NoValue = @(); Grade = 'none'; RestsOn = 'our own choice' }
    @{ Action = 'software installation finished'; Piece = 3; InsteadOfLabel = $false; Text = ', status {}'; FieldPlace = 1; RecordKind = 'MsiInstaller 1033'; Field = 'Status'; NoValue = @(); Grade = 'none'; RestsOn = 'our own choice' }
    # An app's report names no program, so its package is said to be one.
    @{ Action = 'Windows error report created'; Piece = 90; InsteadOfLabel = $false; Text = ' of {}'; FieldPlace = 1; RecordKind = 'Windows Error Reporting 1001 about a program'; Field = 'P1'; NoValue = @(); Grade = 'none'; RestsOn = 'our own choice' }
    @{ Action = 'Windows error report created'; Piece = 91; InsteadOfLabel = $false; Text = ' of app package {}'; FieldPlace = 1; RecordKind = 'Windows Error Reporting 1001 about a packaged app'; Field = 'P1'; NoValue = @(); Grade = 'none'; RestsOn = 'our own choice' }
    # The host back into hibernation straight after a timer's wake, which the row
    # of the entry has taken in (Add-TimerWakePair): no other hibernation's row
    # takes in a Kernel-Power 107, and every such wake has one.
    @{ Action = 'host entered hibernation'; Piece = 90; InsteadOfLabel = $true; Text = 'The host passed from sleep into hibernation'; FieldPlace = 1; RecordKind = 'Kernel-Power 107'; Field = '@Via'; NoValue = @(); Grade = 'none'; RestsOn = 'our own choice' }
    @{ Action = 'system time changed'; Piece = 90; InsteadOfLabel = $false; Text = ', {}'; FieldPlace = 1; RecordKind = 'Kernel-General 1'; Field = 'ClockStep'; NoValue = @(); Grade = 'none'; RestsOn = 'our own choice' }
    @{ Action = 'system time changed'; Piece = 90; InsteadOfLabel = $false; Text = ', {}'; FieldPlace = 2; RecordKind = 'Security 4616'; Field = 'ClockStep'; NoValue = @(); Grade = 'none'; RestsOn = 'our own choice' }
    @{ Action = 'system time changed by application'; Piece = 90; InsteadOfLabel = $false; Text = ', {}'; FieldPlace = 1; RecordKind = 'Kernel-General 1'; Field = 'ClockStep'; NoValue = @(); Grade = 'none'; RestsOn = 'our own choice' }
    @{ Action = 'system time adjusted to time zone'; Piece = 90; InsteadOfLabel = $false; Text = ', {}'; FieldPlace = 1; RecordKind = 'Kernel-General 1'; Field = 'ClockStep'; NoValue = @(); Grade = 'none'; RestsOn = 'our own choice' }
    @{ Action = 'system time changed by Windows time'; Piece = 90; InsteadOfLabel = $false; Text = ', {}'; FieldPlace = 1; RecordKind = 'Kernel-General 1'; Field = 'ClockStep'; NoValue = @(); Grade = 'none'; RestsOn = 'our own choice' }
    @{ Action = 'system time changed by Windows time'; Piece = 90; InsteadOfLabel = $false; Text = ', {}'; FieldPlace = 2; RecordKind = 'Security 4616'; Field = 'ClockStep'; NoValue = @(); Grade = 'none'; RestsOn = 'our own choice' }
    @{ Action = 'system time synchronised with hardware clock'; Piece = 90; InsteadOfLabel = $false; Text = ', {}'; FieldPlace = 1; RecordKind = 'Kernel-General 1'; Field = 'ClockStep'; NoValue = @(); Grade = 'none'; RestsOn = 'our own choice' }
    # In place of a phrase of the knowledge base's, which $DescriptorPieces is made
    # without: each says what its own kind of record shows.
    @{ Action = 'credentials validated'; Piece = 1; InsteadOfLabel = $true; Text = '{}''s credentials were checked over NTLM'; FieldPlace = 1; RecordKind = 'Security 4776'; Field = 'TargetUserName'; NoValue = @(); Grade = 'none'; RestsOn = 'our own choice' }
    @{ Action = 'credentials validated'; Piece = 2; InsteadOfLabel = $false; Text = ', from {}'; FieldPlace = 1; RecordKind = 'Security 4776'; Field = 'Workstation'; NoValue = @(); Grade = 'none'; RestsOn = 'our own choice' }
    @{ Action = 'credentials validated'; Piece = 3; InsteadOfLabel = $true; Text = 'A Kerberos ticket-granting ticket was requested for {}'; FieldPlace = 1; RecordKind = 'Security 4768'; Field = 'TargetUserName'; NoValue = @(); Grade = 'none'; RestsOn = 'our own choice' }
    @{ Action = 'credentials validated'; Piece = 4; InsteadOfLabel = $false; Text = ' from {}'; FieldPlace = 1; RecordKind = 'Security 4768'; Field = 'IpAddress'; NoValue = @(); Grade = 'none'; RestsOn = 'our own choice' }
    @{ Action = 'network logon of a name ending in $'; Piece = 1; InsteadOfLabel = $true; Text = 'A network logon by {}'; FieldPlace = 1; RecordKind = 'Security 4624'; Field = 'TargetUserName'; NoValue = @(); Grade = 'none'; RestsOn = 'our own choice' }
    @{ Action = 'network logon of a name ending in $'; Piece = 2; InsteadOfLabel = $false; Text = ' from {}'; FieldPlace = 1; RecordKind = 'Security 4624'; Field = 'IpAddress'; NoValue = @('-', '0.0.0.0'); Grade = 'none'; RestsOn = 'our own choice' }
    # As which of the two accounts that the kind's own test lets through, by the
    # record's SID: its account name is the computer's.
    @{ Action = 'Windows built in group created'; Piece = 1; InsteadOfLabel = $true; Text = 'The built-in group {} was created'; FieldPlace = 1; RecordKind = 'Security 4731'; Field = 'TargetUserName'; NoValue = @(); Grade = 'none'; RestsOn = 'our own choice' }
    @{ Action = 'Windows built in group created'; Piece = 1; InsteadOfLabel = $true; Text = 'The built-in group {} was created'; FieldPlace = 2; RecordKind = 'Security 4727'; Field = 'TargetUserName'; NoValue = @(); Grade = 'none'; RestsOn = 'our own choice' }
    @{ Action = 'Windows built in group created'; Piece = 2; InsteadOfLabel = $false; Text = ' as SYSTEM'; FieldPlace = 1; RecordKind = 'Security 4731'; Field = 'SubjectUserSid'; NoValue = @('S-1-5-7'); Grade = 'none'; RestsOn = 'our own choice' }
    @{ Action = 'Windows built in group created'; Piece = 2; InsteadOfLabel = $false; Text = ' as SYSTEM'; FieldPlace = 2; RecordKind = 'Security 4727'; Field = 'SubjectUserSid'; NoValue = @('S-1-5-7'); Grade = 'none'; RestsOn = 'our own choice' }
    @{ Action = 'Windows built in group created'; Piece = 3; InsteadOfLabel = $false; Text = ' as ANONYMOUS LOGON'; FieldPlace = 1; RecordKind = 'Security 4731'; Field = 'SubjectUserSid'; NoValue = @('S-1-5-18'); Grade = 'none'; RestsOn = 'our own choice' }
    @{ Action = 'Windows built in group created'; Piece = 3; InsteadOfLabel = $false; Text = ' as ANONYMOUS LOGON'; FieldPlace = 2; RecordKind = 'Security 4727'; Field = 'SubjectUserSid'; NoValue = @('S-1-5-18'); Grade = 'none'; RestsOn = 'our own choice' }
    @{ Action = 'Windows built in group written'; Piece = 1; InsteadOfLabel = $true; Text = 'Windows'' own group {} was written'; FieldPlace = 1; RecordKind = 'Security 4735'; Field = 'TargetUserName'; NoValue = @(); Grade = 'none'; RestsOn = 'our own choice' }
    @{ Action = 'Windows built in group written'; Piece = 1; InsteadOfLabel = $true; Text = 'Windows'' own group {} was written'; FieldPlace = 2; RecordKind = 'Security 4737'; Field = 'TargetUserName'; NoValue = @(); Grade = 'none'; RestsOn = 'our own choice' }
    @{ Action = 'Windows built in group written'; Piece = 2; InsteadOfLabel = $false; Text = ' as SYSTEM'; FieldPlace = 1; RecordKind = 'Security 4735'; Field = 'SubjectUserSid'; NoValue = @('S-1-5-7'); Grade = 'none'; RestsOn = 'our own choice' }
    @{ Action = 'Windows built in group written'; Piece = 2; InsteadOfLabel = $false; Text = ' as SYSTEM'; FieldPlace = 2; RecordKind = 'Security 4737'; Field = 'SubjectUserSid'; NoValue = @(); Grade = 'none'; RestsOn = 'our own choice' }
    @{ Action = 'Windows built in group written'; Piece = 3; InsteadOfLabel = $false; Text = ' as ANONYMOUS LOGON'; FieldPlace = 1; RecordKind = 'Security 4735'; Field = 'SubjectUserSid'; NoValue = @('S-1-5-18'); Grade = 'none'; RestsOn = 'our own choice' }
    @{ Action = 'Windows built in group written'; Piece = 4; InsteadOfLabel = $false; Text = ', its name unchanged'; FieldPlace = 1; RecordKind = 'Security 4735'; Field = 'TargetUserName'; NoValue = @(); Grade = 'none'; RestsOn = 'our own choice' }
    @{ Action = 'Windows built in group written'; Piece = 4; InsteadOfLabel = $false; Text = ', its name unchanged'; FieldPlace = 2; RecordKind = 'Security 4737'; Field = 'TargetUserName'; NoValue = @(); Grade = 'none'; RestsOn = 'our own choice' }
    # The member's name for each SID that the kind's own test lets through; that
    # of a 4728 is an account of the host, named by the run's own records.
    @{ Action = 'Windows default member added'; Piece = 1; InsteadOfLabel = $true; Text = 'The default member INTERACTIVE was added'; FieldPlace = 1; RecordKind = 'Security 4732'; Field = 'MemberSid'; NoValue = @('S-1-5-11', 'S-1-5-17'); Grade = 'inferred'; RestsOn = 'knowledge base' }
    @{ Action = 'Windows default member added'; Piece = 2; InsteadOfLabel = $true; Text = 'The default member Authenticated Users was added'; FieldPlace = 1; RecordKind = 'Security 4732'; Field = 'MemberSid'; NoValue = @('S-1-5-4', 'S-1-5-17'); Grade = 'inferred'; RestsOn = 'knowledge base' }
    @{ Action = 'Windows default member added'; Piece = 3; InsteadOfLabel = $true; Text = 'The default member IUSR was added'; FieldPlace = 1; RecordKind = 'Security 4732'; Field = 'MemberSid'; NoValue = @('S-1-5-4', 'S-1-5-11'); Grade = 'inferred'; RestsOn = 'knowledge base' }
    @{ Action = 'Windows default member added'; Piece = 4; InsteadOfLabel = $true; Text = 'The default member {} was added'; FieldPlace = 1; RecordKind = 'Security 4728'; Field = 'MemberSid'; NoValue = @(); Grade = 'none'; RestsOn = 'our own choice' }
    @{ Action = 'Windows default member added'; Piece = 5; InsteadOfLabel = $false; Text = ' to the group {} as SYSTEM'; FieldPlace = 1; RecordKind = 'Security 4732'; Field = 'TargetUserName'; NoValue = @(); Grade = 'none'; RestsOn = 'our own choice' }
    @{ Action = 'Windows default member added'; Piece = 5; InsteadOfLabel = $false; Text = ' to the group {} as SYSTEM'; FieldPlace = 2; RecordKind = 'Security 4728'; Field = 'TargetUserName'; NoValue = @(); Grade = 'none'; RestsOn = 'our own choice' }
    # Of the accounts this kind is of, defaultuser0 alone is one that setup made.
    @{ Action = 'Windows setup account disabled'; Piece = 1; InsteadOfLabel = $true; Text = 'The account {} of Windows'' setup was disabled as SYSTEM'; FieldPlace = 1; RecordKind = 'Security 4725'; Field = 'TargetUserName'; NoValue = @(); Grade = 'none'; RestsOn = 'our own choice' }
    @{ Action = 'Windows setup account disabled'; Piece = 2; InsteadOfLabel = $true; Text = 'The built-in account {} was disabled as SYSTEM, as Windows'' setup does'; FieldPlace = 1; RecordKind = 'Security 4725'; Field = 'TargetUserName'; NoValue = @('defaultuser0'); Grade = 'none'; RestsOn = 'our own choice' }
)

# The fields Details gives, in this order, for these records, the record's
# header last; a text that $DataParts splits (Data, and a 4103's ContextInfo)
# only where it holds more than its parts. Where the knowledge base ranks a
# field other than the header's for the action and kind of record, its order
# comes first, and of these the ones it does not rank follow (Get-OwnDetailRow).
$OwnDetailOrder = @(
    @{ Action = 'PowerShell engine started'; RecordKind = 'Windows PowerShell 400'; Grade = 'none'; RestsOn = 'our own choice'
       Fields = @(
           'HostApplication', 'ScriptName', 'CommandLine', 'CommandName', 'CommandType', 'CommandPath', 'HostName', 'HostVersion',
           'EngineVersion', 'NewEngineState', 'PreviousEngineState', 'HostId', 'RunspaceId', 'PipelineId', 'SequenceNumber', 'Data', 'Binary',
           'Header/ProcessId', 'Header/UserId'
       ) }
    @{ Action = 'PowerShell engine stopped'; RecordKind = 'Windows PowerShell 403'; Grade = 'none'; RestsOn = 'our own choice'
       Fields = @(
           'HostApplication', 'ScriptName', 'CommandLine', 'CommandName', 'CommandType', 'CommandPath', 'HostName', 'HostVersion',
           'EngineVersion', 'NewEngineState', 'PreviousEngineState', 'HostId', 'RunspaceId', 'PipelineId', 'SequenceNumber', 'Data', 'Binary',
           'Header/ProcessId', 'Header/UserId'
       ) }
    @{ Action = 'PowerShell provider state changed'; RecordKind = 'Windows PowerShell 600'; Grade = 'none'; RestsOn = 'our own choice'
       Fields = @(
           'HostApplication', 'ProviderName', 'NewProviderState', 'ScriptName', 'CommandLine', 'CommandName', 'CommandType', 'CommandPath',
           'HostName', 'HostVersion', 'EngineVersion', 'HostId', 'RunspaceId', 'PipelineId', 'SequenceNumber', 'Data', 'Binary',
           'Header/ProcessId', 'Header/UserId'
       ) }
    @{ Action = 'PowerShell pipeline executed'; RecordKind = 'Windows PowerShell 800'; Grade = 'none'; RestsOn = 'our own choice'
       Fields = @(
           'CommandLine', 'ScriptName', 'CommandInvocations', 'UserId', 'HostApplication', 'HostName', 'HostVersion', 'EngineVersion', 'HostId',
           'RunspaceId', 'PipelineId', 'SequenceNumber', 'DetailSequence', 'DetailTotal', 'Data', 'Binary', 'Header/ProcessId', 'Header/UserId'
       ) }
    @{ Action = 'PowerShell pipeline executed'; RecordKind = 'PowerShell 4103'; Grade = 'none'; RestsOn = 'our own choice'
       Fields = @(
           'CommandPath', 'CommandName', 'CommandType', 'ScriptName', 'UserId', 'ConnectedUser', 'HostApplication', 'HostName', 'HostVersion',
           'EngineVersion', 'HostId', 'RunspaceId', 'PipelineId', 'SequenceNumber'
       ) }
    @{ Action = 'application error'; RecordKind = 'Application Error 1000'; Grade = 'none'; RestsOn = 'our own choice'
       Fields = @(
           'AppPath', 'AppName', 'AppVersion', 'ModulePath', 'ModuleName', 'ModuleVersion', 'ExceptionCode', 'FaultingOffset', 'ProcessId',
           'ProcessCreationTime', 'AppTimeStamp', 'ModuleTimeStamp', 'PackageFullName', 'PackageRelativeAppId', 'Data', 'Binary',
           'IntegratorReportId', 'Header/ProcessId', 'Header/UserId'
       ) }
    @{ Action = 'application hang'; RecordKind = 'Application Hang 1002'; Grade = 'none'; RestsOn = 'our own choice'
       Fields = @(
           'ExeFileName', 'AppName', 'AppVersion', 'HangType', 'ProcessId', 'StartTime', 'TerminationTime', 'PackageFullName',
           'PackageRelativeAppId', 'Data', 'Binary', 'ReportId', 'Header/ProcessId', 'Header/UserId'
       ) }
    @{ Action = 'Windows error report created'; RecordKind = 'Windows Error Reporting 1001'; Grade = 'none'; RestsOn = 'our own choice'
       Fields = @(
           'EventName', 'P1', 'P2', 'P3', 'P4', 'P5', 'P6', 'P7', 'P8', 'P9', 'P10', 'Response', 'CabId', 'Bucket', 'BucketType',
           'HashedBucket', 'ReportId', 'ReportStatus', 'Rechecking', 'StorePath', 'AttachedFiles', 'CabGuid', 'Data', 'Binary',
           'Header/ProcessId', 'Header/UserId'
       ) }
    @{ Action = 'software update installed'; RecordKind = 'MsiInstaller 1022'; Grade = 'none'; RestsOn = 'our own choice'
       Fields = @(
           'Product', 'Update', 'Data', 'Binary', 'Header/ProcessId', 'Header/UserId'
       ) }
    @{ Action = 'software installation finished'; RecordKind = 'MsiInstaller 1033'; Grade = 'none'; RestsOn = 'our own choice'
       Fields = @(
           'Product', 'Version', 'Status', 'Manufacturer', 'Language', 'Data', 'Binary', 'Header/ProcessId', 'Header/UserId'
       ) }
    @{ Action = 'software installed'; RecordKind = 'MsiInstaller 11707'; Grade = 'none'; RestsOn = 'our own choice'
       Fields = @(
           'Product', 'Message', 'Data', 'Binary', 'Header/ProcessId', 'Header/UserId'
       ) }
    @{ Action = 'restore point created'; RecordKind = 'System Restore 8194'; Grade = 'none'; RestsOn = 'our own choice'
       Fields = @(
           'Description', 'CommandLine', 'Data', 'Binary', 'Header/ProcessId', 'Header/UserId'
       ) }
    @{ Action = 'file system filter loaded'; RecordKind = 'FilterManager 6'; Grade = 'none'; RestsOn = 'our own choice'
       Fields = @(
           'DeviceName', 'DeviceVersionMajor', 'DeviceVersionMinor', 'DeviceTime', 'FinalStatus', 'ExtraInfoString', 'FilterID',
           'DeviceNameLength', 'ExtraInfoLength', 'Header/ProcessId', 'Header/UserId'
       ) }
    @{ Action = 'service connect timed out'; RecordKind = 'System 7009'; Grade = 'none'; RestsOn = 'our own choice'
       Fields = @(
           'param2', 'param1', 'Binary', 'Header/ProcessId', 'Header/UserId'
       ) }
)

# What Details calls a value that its record leaves open, in place of its
# label in $FieldLabels: Label for Field of RecordKind, a kind that is no event's, where
# the record's WhereField is WhereValue; not where a record of one of NotBeside
# is on the row, which gives the value itself: not the one of a Prefetch run in
# WinSxS, whose start names the program in System32 (Get-PrefetchTiePath).
$OpenValueLabels = @(
    @{ Label = 'Program path (by file name only)'; Field = 'FullPath'; RecordKind = 'Prefetch run'; WhereField = 'PathValidated'; WhereValue = 'False'; NotBeside = @('Security 4688', 'Sysmon 1') }
    @{ Label = 'Program path (by file name only)'; Field = 'FullPath'; RecordKind = 'Prefetch run'; WhereField = 'PathInWinSxS'; WhereValue = 'True'; NotBeside = @() }
    @{ Label = 'Program name (first 29 characters)'; Field = 'ExecutableName'; RecordKind = 'Prefetch run'; WhereField = 'NameAtLimit'; WhereValue = 'True'; NotBeside = @() }
)

# The kinds of record of a program's file that no row is made of, beside
# Amcache's, which $OtherRecordKinds has: an indicator can be tested on them, in
# the programs output (Invoke-ProgramSign).
$FileRecordKinds = @('ShimCache entry', 'MUICache value', 'RecentFileCache entry')

# The roles a host can have, as the tables and $Run.HostFacts.Roles write them.
$HostRoleWords = @('workstation', 'member server', 'standalone server', 'domain controller')

# The values of a record's header that Invoke-RecordKind keeps with its fields,
# as Header/<Value>, beside the process ID and the user ID it keeps of every
# record: for each kind of record those that something reads, in RestsOn. Value:
# EvtxECmd's name for it.
$HeaderFields = @(
    @{ RecordKind = 'PowerShell 4104'; Value = 'Level'; Grade = 'none'; RestsOn = 'an indicator tests it' }
    @{ RecordKind = 'Security 4648'; Value = 'Computer'; Grade = 'none'; RestsOn = 'an indicator tests it' }
    @{ RecordKind = 'Security 4673'; Value = 'Keywords'; Grade = 'none'; RestsOn = 'an indicator tests it' }
)

# Stage 3: 3-evaluator/tests
# The fields a record holds empty where Windows was not set to record them:
# read as left out, never as an empty text. A 4688's command line is empty
# unless a policy fills it. Its parent name is not one of them: written empty,
# it is tested as it stands, read as naming no parent (inferred).
$EmptyMeansNotRecorded = @(
    @{ RecordKind = 'Security 4688'; Field = 'CommandLine'; Grade = 'documented'; RestsOn = 'knowledge base' }
)

# How long one pattern may take on one value, in milliseconds, and how often in
# a run it may take longer before it is tried no more. Well above the slowest
# value met, 3,021 ms: what hangs on the limit hangs on the machine's load.
$PatternTimeLimit = 10000
$PatternTimeOutsAllowed = 5

# The indicators not tested, and why: named in run.log, counted in the
# overview, never a caveat on a row. Written by the indicators' table script.
$IndicatorsLeftOut = @(
    @{ Indicator = 'proc_creation_win_wmiprvse_spawning_process'
       Why = 'it tests LogonId not-equals an empty value, which a field compared as a number cannot be tested against' }
)

# What the word of $GapConditionWords reads that names a kind of record with its
# field.
$GapConditionValues = @(
    @{ Word = 'a network logon from a public address'
       RecordKind = 'Security 4624 type 3 where IpAddress is not -, 0.0.0.0, ::1 or 127.0.0.1'; Field = 'IpAddress' }
)

# What a knowledge gap means to a responder, in one sentence. Items: of
# $KnowledgeGaps, each in one row; @() where the script stands in for the
# knowledge base, or does not use what it holds, and no item says so. Met: what
# a run must hold for the overview to show it, any one enough: a kind of record
# in a row, a kind of action on a row, or a word of $GapConditionWords. @():
# never shown, since it concerns the build alone, or since no test tells it and
# no row is read wrongly without it.
# Two sample rows until 5-overview/gaps writes them all.
$GapStatements = @(
    # Remote access and other hosts
    @{ Items = @(); Met = @('a record taken in')
       Statement = 'Records that Windows writes as part of another act stand in that act''s row, without times of their own but for the end of a Remote Desktop connection, of a logon session or of a process, even a provider that a PowerShell engine loaded hours later. That they belong to it is inferred from the values they share, such as an account, an address, a product code, a process ID or the ID of a PowerShell engine, and from their times, or, for the console of a PowerShell engine whose record holds no process ID, from their times alone: another act alike in these and close to it in time can be among them.' }
    @{ Items = @(); Met = @('a network logon from a public address')
       Statement = 'A network logon from a public address that has a row of its own may still be the first step of a Remote Desktop connection: look for a Remote Desktop logon or reconnect of the same account from the same address after it. It stands in that one''s row only where it came at most 2 minutes before it and the input shows the host''s boot (a System log that covers it); where the log ends or was cleared within those 2 minutes, that none follows is not shown.' }
    @{ Items = @(); Met = @('remote desktop service reached')
       Statement = 'A connection that reached the remote desktop service is no logon: its row does not show that credentials were given or taken. Windows records only some refusals of a user name or password with the connection, by one source those of a user name that does not exist: a row without ''refused'' was not shown to be let in.' }
    @{ Items = @(); Met = @('a connection with its end')
       Statement = 'The time a connection had ended by, on a Remote Desktop logon or reconnect, is not the end of its session: the session can go on without it and be reconnected.' }
    @{ Items = @(); Met = @('a logon session with its end')
       Statement = 'The end of a logon session on its logon''s row is that of the one logon ID, or the later of a linked pair''s two, often seconds after the logon, and is not shown to be the user''s sign-out: what it ends is not settled.' }
    @{ Items = @('host-intermediary'); Met = @('another host')
       Statement = 'The source host on a row can be a gateway, a relay or a jump host: no row says whether the action began further back.' }
    @{ Items = @('host-own-address-not-told', 'host-own-name-values', 'host-own-session-side'); Met = @('another host')
       Statement = 'A connection the examined host made to its own address or name can read as one from another host: compare the other side with the name and addresses under Host.' }
    @{ Items = @('host-equal-under'); Met = @('another host')
       Statement = 'One machine can stand under several names and addresses: none are taken as the same, so its rows can be spread over several lines of Other hosts.' }

    # Whose action it is
    @{ Items = @('win-lock-audit-off', 'win-lock-other-releases'); Met = @('attribution by active window')
       Statement = 'An account can be named by active window while its screen was locked: a lock is seen only in a 4800, which needs Audit Other Logon/Logoff Events, and which records a lock writes is known from Windows 11 25H2 alone.' }
    @{ Items = @(); Met = @('a name ending in $ by active window')
       Statement = 'An account put forward by active window whose name ends in $ may be another host''s computer account, not a person''s: which of the two is not told, so weigh any other account beside it first.' }
    @{ Items = @('parent-fields-assigned-parent', 'ses-parent-assigned-unseen'); Met = @('Security 4688', 'Sysmon 1')
       Statement = 'The parent on a process start is the one the record names. It can have been assigned (parent spoofing), and neither a 4688 nor a Sysmon 1 shows that.' }
    @{ Items = @('creator-start-record-tie', 'ses-creator-tie-not-held', 'sec-4688-target-subject-role', 'ses-role-4688-subject-unknown'); Met = @('Security 4688')
       Statement = 'Where a 4688 has a Target Subject, its Creator Subject may be neither the caller nor the account the process ran as, so it counts only where the creator''s own start record bears it out.' }
    @{ Items = @('process-start-identifier-fields', 'ses-role-terminal-session'); Met = @('Security 4688', 'Sysmon 1')
       Statement = 'No row says which other row is its parent''s start: follow the parent''s process ID or Sysmon''s ParentProcessGuid in the tool outputs in the run folder. A start that shows no exit may still have ended: its exit may not have been recorded, or may stand on a row of its own, as a 4689 does where the host''s boot is not known (no System log, or a record from before it begins).' }
    @{ Items = @('sec-4689-subject-role', 'ses-role-sysmon5-user'); Met = @('Security 4689', 'Sysmon 5')
       Statement = 'No row says who ended a process: an exit whose start is not recorded is put down to the account its 4689 or Sysmon 5 names, which may only be the one the process ran as.' }
    @{ Items = @('role-7045-header-user'); Met = @('System 7045')
       Statement = 'A service install that only a 7045 shows is put down to the SID in the record''s header. Where it was asked for from another host, that this is the account that asked was read for PsExec and sc.exe on Windows Server 2022 alone.' }
    @{ Items = @('role-header-user-clients'); Met = @('PowerShell 4100', 'PowerShell 4103', 'PowerShell 4104', 'PowerShell 40961', 'PowerShell 40962', 'PowerShell 53504', 'Windows PowerShell 400', 'Windows PowerShell 800')
       Statement = 'A PowerShell row is put down to the account in its record''s header, or in the text of an 800, as a rule the one the process ran as; an engine''s start (Windows PowerShell 400) to that of the console or listener record on its row, and to none where no such record is tied, as where the input does not show the host''s boot (a System log that covers it) and for an engine below Windows.old, whose boots noctuary does not tell. Where a script impersonates, that is expected to be the account it acts as; whose it is in a JEA endpoint with a virtual or RunAs account, or where another program than powershell.exe runs PowerShell, is not known, and no field shows any of these.' }
    @{ Items = @('role-header-user-not-settled'); Met = @('System 7040', 'MsiInstaller 1033', 'MsiInstaller 11707')
       Statement = 'Who changed a service''s start type (7040) is not settled by the record: the SID in its header can be another''s, and the row is never put down to it. A finished installation (MsiInstaller 11707, or a 1033 with status 0) is put down to the user its record''s header names, who need not have acted: a script can install under a user''s account.' }
    @{ Items = @('role-task-106-140'); Met = @('TaskScheduler 106', 'TaskScheduler 140')
       Statement = 'The account a task''s 106 or 140 names can be the one the task runs as or another, and the record does not tell which: who registered or updated the task is the account of a 4698 or 4702 of the same act, where there is one. Where a 140 names a user''s account and the task''s next run was as another, that the user''s account made the change is inferred, from changes by schtasks /change on Windows Server 2022, and the change and the runs after it read ''most likely''; that the person did it is not shown.' }
    @{ Items = @('ses-xref-account-not-held', 'xref-other-activities'); Met = @('attribution by active window', 'an account not determined')
       Statement = 'A row whose record gives a logon ID and no account does not name the account behind that logon ID: look it up in the Logon session column of the accounts output.' }
    @{ Items = @(); Met = @('always')
       Statement = 'Launches asked for in the shell are read from the hives of the users'' profiles alone: those of Windows'' own accounts (SYSTEM, LOCAL SERVICE, NETWORK SERVICE) and of the default profile are not read for them.' }
    @{ Items = @('activity-initiated-by', 'noise-initiator-held', 'noise-initiator-open'); Met = @('always')
       Statement = 'No row says whether a person or Windows itself caused an action, and SYSTEM as the account does not rule a person out.' }
    @{ Items = @('rv-log-cleared-fields'); Met = @('Security 1102', 'System 104')
       Statement = 'On Windows 11 24H2 and Windows Server 2025, a cleared log''s 1102 or 104 can be in a newer form that has not been seen: its row may not name the account that cleared the log.' }
    @{ Items = @(); Met = @('Security 4624', 'Security 4625')
       Statement = 'Whether an account is the host''s own or the domain''s is not told from its SID: of two accounts ending in -500, read the domain before the name.' }
    @{ Items = @('sid-all-services', 'sid-others-not-held', 'acc-sids-not-held'); Met = @('an account shown as its SID')
       Statement = 'Some well-known SIDs are not recognised: where the record gives no name, the row shows the SID alone.' }
    @{ Items = @('ses-fast-startup-logon-id', 'logon-id-across-fast-startup'); Met = @('host shut down for fast startup', 'host started from fast startup')
       Statement = 'Records before and after a fast-startup shutdown are never tied by logon ID, so a logon session that spans one can show without its logon or its end.' }
    @{ Items = @('logoff-4634-after-4647-question'); Met = @('Security 4647')
       Statement = 'A 4647 with no 4634 after it is not known to be unusual: the logon session is taken as ended at the first of the two.' }

    # Indicators, techniques and levels
    @{ Items = @(); Met = @('a sign read on an engine start')
       Statement = 'Some signs on a PowerShell engine''s start (Windows PowerShell 400) are signs of a command line, read from its HostApplication. The double quotes of the line can be missing there, so a sign that rests on one may not show.' }
    @{ Items = @('ordinary-count-4625', 'ordinary-counts-other', 'tie-failed-logons-guessing-spraying', 'tie-kerberos-failures-in-number', 'noise-ordinary-counts', 'noise-ordinary-count-4776-4771', 'noise-ordinary-count-logons'); Met = @('Security 4625', 'Security 4768', 'Security 4771', 'Security 4776')
       Statement = 'How many failed logons or Kerberos failures are ordinary is not known, so no row is marked as password guessing, spraying or account enumeration for their number: judge it from the counts under Other hosts and the rows themselves.' }
    @{ Items = @('conditions-over-several-actions', 'concurrent-process-count', 'crt-composite', 'crt-case-composite'); Met = @('always')
       Statement = 'Each row is rated on its own: no sequence of actions, no logon session or Remote Desktop session as a whole and no second lsass.exe running beside the first is pointed out.' }
    # Not shown: no run can tell it, and no row is read wrongly without it: no output compares two artefacts.
    @{ Items = @('absence-as-tell'); Met = @()
       Statement = 'An action that one artefact shows and another that covers its time does not is not pointed out.' }
    @{ Items = @('ind-name-missing'); Met = @('Security 4688', 'Sysmon 1', 'Security 4697', 'System 7045')
       Statement = 'No indicator is made for the name of evil-winrm, gsecdump.exe, jlaive, responder, secretsdump.py, timestomp.exe or winzapper: search the timeline for them. A case indicator matches only a whole value or file name, extension included, and the file name of evil-winrm, jlaive and responder on Windows is not known.' }
    @{ Items = @('ind-norm-path-form', 'ind-norm-early', 'ind-norm-other-parents'); Met = @('Security 4688', 'Sysmon 1')
       Statement = 'An indicator match on the path or parent of a Windows process can be an ordinary start, above all for explorer.exe and a child of lsass.exe: check the path and parent on the row.' }
    @{ Items = @('eva-parts-unsettled'); Met = @('PowerShell 4104')
       Statement = 'Whether a log holds every part of a long PowerShell script block is not known: where the row''s caveat says parts are not there, an indicator may have missed what they held.' }
    @{ Items = @(); Met = @('Security 4688', 'Sysmon 1')
       Statement = 'A command line padded with line breaks or tabs, to push its end out of sight, is not pointed out: EvtxECmd writes any run of them as one comma and a space.' }
    @{ Items = @('eva-hex-odd-operands'); Met = @('Security 4656', 'Security 4663', 'Sysmon 1')
       Statement = 'Two detection rules test a value whose reading is not settled: LSASS Access From Non System Account can miss a match for it, and WmiPrvSE Spawned A Process is not tested.' }
    @{ Items = @('crt-role-unknown'); Met = @('a level not stated for the role')
       Statement = 'Where the host role is not determined, some kinds of action have the level 6 not stated: such a row is unrated, not low.' }
    @{ Items = @('tec-no-tie', 'tec-words-restriction', 'tec-case-tests-and-words', 'eva-missing-field-tie'); Met = @('always')
       Statement = 'A row with no technique is not shown to be free of one: for many records none is known, and one that rests on more than the record shows, such as pass the hash behind an NTLM logon, is left out.' }
    @{ Items = @('tec-tactic-statements', 'tec-case-registry-pattern', 'tec-case-indicator-alone'); Met = @('a tactic not stated')
       Statement = 'Where Tactics starts with not stated, the tactics after it are all those the row''s techniques can serve, not what the action was shown to be for.' }
    @{ Items = @(); Met = @('a tactic of several')
       Statement = 'Where ATT&CK lists a technique under several tactics, it does not say which one an action serves. The one shown first is inferred from the record''s values, such as a service''s start type or a task''s triggers, and those after it can hold too.' }
    @{ Items = @(); Met = @('a tactic not told')
       Statement = 'Where Tactics starts with not told, the record does not show that the action was for one of the tactics after it, or it was for two at once: a new member of Administrators gains rights and keeps them.' }
    @{ Items = @('tec-strength-ties-order'); Met = @('several techniques')
       Statement = 'Where a row has several techniques, being first does not always mean better shown: those of equal strength are only put in a fixed order.' }

    # The words of a row
    @{ Items = @(); Met = @('a phrase of our own')
       Statement = 'For some kinds of action, such as a PowerShell pipeline run or a software installation finished, the phrase in Descriptor, or a part of it, is noctuary''s own, not the knowledge base''s, and for some so is the order of the values in Details: Details has the values the phrase was made of.' }

    # Noise
    @{ Items = @('noise-case-service-logon', 'noise-case-system-logon', 'noise-case-system-privileges'); Met = @('service logon of a built-in account', 'system logon', 'special privileges assigned to a System logon')
       Statement = 'Most logons by SYSTEM, LOCAL SERVICE and NETWORK SERVICE are in the noise file, none of them with an indicator match. Whether a person''s act, such as starting a service, can lie behind one is not known.' }
    @{ Items = @('noise-case-anonymous-logon'); Met = @('anonymous network logon', 'anonymous network logon with no address')
       Statement = 'Anonymous network logons of one form (NTLM V1, key length 0, no address, no workstation name) up to 60 s after a start of Windows are in the noise file on a workstation of Windows 7 to Windows 10 1607 and, on Windows Server 2012 R2, on a domain controller and a server in no domain, none of them with an indicator match; the server''s were read on one host, Windows 8, 8.1 and 10 1507 are taken to be as the releases beside them, and whether such a logon is ordinary on a workstation in a domain is not known. Any other, one with a loopback address or on another host among them, stays on the timeline.' }
    @{ Items = @('noise-case-dollar-name-logon'); Met = @('network logon of a name ending in $')
       Statement = 'An account name ending in $ does not show a computer account: attackers create such names too. Its rows are never dropped for the name.' }
    @{ Items = @('noise-case-no-word'); Met = @('Sysmon service stopped')
       Statement = 'A row of the Sysmon service stopping is not by itself a sign of tampering: an update, an uninstall or a shutdown stops it too.' }
    @{ Items = @('noise-case-service-started'); Met = @('service state changed')
       Statement = 'On a Windows in another display language than English, a service starting or stopping may read only as a change of its state.' }

    # Times, and records that belong together
    @{ Items = @('rv-zone-unknown', 'zones-of-joined-times', 'rv-zone-defender-detection-time'); Met = @('a time of unknown zone')
       Statement = 'A time without a Z is of unknown zone and can be hours off, and so can its row''s place in the timeline: the detection time of an action of Defender that failed (1118 and 1119) is one, the time of a sleep or a wake in a server''s log another.' }
    @{ Items = @('multi-trace-activities-without-join', 'defender-action-joins', 'rdp-client-and-lsm-ties-open', 'rdp-session-pairing-forms'); Met = @('Sysmon 23', 'Sysmon 26', 'Defender 1118', 'Defender 1119',
        'remote desktop service reached',
        'remote desktop session reconnected', 'remote desktop session disconnected')
       Statement = 'One action can stand as two rows where nothing ties its records: a file deleted (Sysmon 23 and 26), a failed Defender action (1118 and 1119). The steps of one Remote Desktop connection to this host are not tied to each other either, bar any records taken in, which Joins counts.' }
    @{ Items = @('record-shows-several-actions'); Met = @('a record on several rows')
       Statement = 'One record can stand behind several rows, where it shows several actions: rows are not a count of records.' }
    @{ Items = @('powershell-joins', 'identifier-bounds-others'); Met = @('a join caveat')
       Statement = 'A row with the caveat join: not shown on this release may hold a record of another run of the same script block.' }
    @{ Items = @('task-run-joins'); Met = @()
       Statement = 'The records of a scheduled task''s run are tied by its GUID, unique on one host. Whether the log of a previous installation (Windows.old) can hold the same one is not known; none is expected.' }
    @{ Items = @('record-identity-across-inputs'); Met = @('a record that may repeat')
       Statement = 'Two records of two files with the same number and time, but not the same in every value, stand on two rows, each with a caveat: they may be one record.' }
    @{ Items = @('task-registration-writes-140'); Met = @('scheduled task created')
       Statement = 'Creating a scheduled task can also write a record of an update (140): an update within moments of the creation may be no second change.' }
    @{ Items = @('service-ties-without-partner'); Met = @('Security 4697', 'System 7045')
       Statement = 'A 7045 without a 4697 is what an install leaves where the host does not audit service installs; where it does, an instance of a per-user service has a 4697 and no 7045: neither is a sign that a record was removed, as seen on Windows 11 25H2 and Windows Server 2022. Of other releases, and of other installs with only one of the two, it is not known.' }

    # The host
    @{ Items = @('host-ipv6-addresses', 'host-adapter-removed-other-cases'); Met = @('another host')
       Statement = 'The host''s addresses are IPv4 alone, and one of them may belong to an adapter since removed or disabled. IPv6, VPN and tunnel addresses are not read, so a row from one is not recognised as the host''s own.' }
    # Not shown: the Host section's own line says not determined, which no reader takes as not joined.
    @{ Items = @('host-entra-join-beyond'); Met = @()
       Statement = 'An Entra ID join given as not determined does not mean that the host was not joined: ask the tenant''s administrators.' }
    # Not shown: no step of a run reads whether the value was changed while Windows ran, and no case of it is known.
    @{ Items = @('host-current-control-set-conflict'); Met = @()
       Statement = 'The host''s name, zone, role and addresses come from the control set the SYSTEM hive names as current. If that value was changed while Windows ran, another set may have been in use.' }
    @{ Items = @('role-tests-by-server-release', 'role-polprdms-empty-data'); Met = @('role not determined')
       Statement = 'A member server and a standalone server are told apart on Windows Server 2022 alone, but for a standalone server of Windows Server 2012 R2: elsewhere the host role gives both.' }
    @{ Items = @('role-between-action-and-restart', 'role-other-controllers'); Met = @('a server')
       Statement = 'The host role of a server promoted or demoted and not yet restarted reads as if it had been. How a read-only domain controller or a forest''s first one reads is not known.' }
    @{ Items = @('role-past-domain-controller'); Met = @('a server')
       Statement = 'Nothing here says whether a server was once a domain controller.' }

    # What was read, and what the input may leave out
    @{ Items = @('vr-timeout-collection'); Met = @('a Velociraptor collection')
       Statement = 'A collection that ran into the collector''s time limit still opens and can match its reference hash. Look for Timeout Error in the collector''s log before taking an artefact as not on the host.' }
    # Not shown: the Searched section lists what the input lacks and explains none of it, which is all this says.
    @{ Items = @('ovr-logs-default-install'); Met = @()
       Statement = 'An event log that is not in the input is not explained: whether that release has it by default is not known for every log.' }
    @{ Items = @('recmd-damaged-hive-counted', 'recmdrun-damaged-hive-handling'); Met = @('a hive read')
       Statement = 'For a registry hive, Processing PASS means that RECmd reported no damage: a hive damaged in part can lose values without a word, so an empty host fact is not shown to have been empty.' }
    # Not shown: a test would put a log's name into a function, and the two events give no row to read wrongly.
    @{ Items = @('rv-event-providers'); Met = @()
       Statement = 'Events 39 and 40 of the MBAM/Operational log give no rows: look for them in EvtxECmd''s output in the run folder.' }
    @{ Items = @('evtxrun-faulted-outputs'); Met = @('an event log not passed')
       Statement = 'Where Processing fails for an event log, which of its records were not read is not known: treat its rows as incomplete.' }
    @{ Items = @('vr-cut-file-sign', 'vr-cut-file-staging'); Met = @('a cut file')
       Statement = 'A cut file is read as far as it goes: the last record of a cut event log can hold values that are not its own, and a cut hive can lack values. A cut is told only from the sizes the collector recorded.' }
    # Not shown: whether it ever happens is open, and nothing in a collection tells it. Every rebuilt file compared on a volume at rest was whole.
    @{ Items = @('idx-rebuild-rule', 'vr-sparse-which-files'); Met = @()
       Statement = 'A file rebuilt from the collector''s index may lack data that the live host had not yet written to its volume.' }
    @{ Items = @('sparse-padding-line', 'vr-padded-range', 'vr-stored-vs-listed-size'); Met = @('a padded file')
       Statement = 'A file stored by ranges of which the collector could not read one is not read and fails Processing, though part of it may be sound: the collection still holds it. One with no index is read, and can hold zeros in that range.' }
    @{ Items = @('evtx-resized-log-gap'); Met = @('an event log not passed')
       Statement = 'An event log whose maximum size was changed after it filled may fail Processing with nothing lost.' }
    # Not shown: a run claims a clearing only from a record of it, and no step keeps where a log's numbers start.
    @{ Items = @('evtx-cleared-log-first-id'); Met = @()
       Statement = 'An event log whose record numbers do not start at 1 is not reported as cleared: only the record of a clearing shows one.' }
    # Not shown: each such file is in not-read.csv, and the Warnings and the overview count them.
    @{ Items = @('ntfs-vss-tree'); Met = @()
       Statement = 'Files that a Velociraptor collection took from a shadow copy are not read; those of the live volume stored beside them under uploads/ntfs_vss are.' }
    @{ Items = @('manifest-row-without-entry', 'extraction-awkward-names', 'stored-name-other-collisions-and-extraction', 'vr-stored-name-case-collision'); Met = @('an extracted Velociraptor collection')
       Statement = 'A file that the collector stored and the input does not hold, such as one lost when the zip was extracted, is not pointed out: compare with the collector''s uploads.json, or run on the zip.' }
    # Not shown: no step reads the collector's log for the sign, and the host's name comes from its hives.
    @{ Items = @('vr-image-remap-signs', 'vr-host-name-source'); Met = @()
       Statement = 'The collector''s records name the machine it ran on, even where it read an image of the examined host there. A remapped image can show as a message in the collector''s log.json that begins with Applying remapping; one attached under a drive letter leaves no sign.' }
    @{ Items = @('extraction-levels'); Met = @('loose input')
       Statement = 'A collection given below its top folder is read by the loose fallback: files are chosen by name alone, and what the collector recorded of them is not used.' }
    @{ Items = @('kape-form'); Met = @('an extracted KAPE collection with no skip log')
       Statement = 'KAPE names a file whose content it has stored already only in its skip log, and the input holds none: whether files were left out so is not known. The last lines of its console log give their number, as Deduplicated.' }
    @{ Items = @('zip-bit11-non-ascii-names', 'vr-zip-zip64-bit11'); Met = @('a zip name outside ASCII')
       Statement = 'A file in a zip whose name has letters outside ASCII may not be recognised: not-read.csv lists those whose name could not be read.' }
    @{ Items = @('exceptionless-net472-off'); Met = @('a .NET Framework tool')
       Statement = 'If the .NET Framework 4.7.2 build of a tool was used (the run log names it), it is not shown that its error reporting made no network connection from the analysis machine.' }

    # Nothing a responder sees or does changes
    @{ Items = @('zip64-when-written'); Met = @()
       Statement = 'A zip is read the same with or without Zip64 records.' }
    @{ Items = @('idx-accessors-offering-ranges'); Met = @()
       Statement = 'Whether a file with an index beside it is laid out rests on that index and the collector''s record of it, not on how it was collected.' }
    @{ Items = @('recmd-regfiletime-order', 'recmdrun-regfiletime-invariant-order'); Met = @()
       Statement = 'No host fact is read from a time RECmd writes as text, so its order of day and month reaches no output.' }
    @{ Items = @('evtxrun-json-unreadable-time-line'); Met = @()
       Statement = 'A record without a time is given as not determined, whichever way the tool leaves the time out.' }
    @{ Items = @('evtxrun-inc-shared-ids'); Met = @()
       Statement = 'EvtxECmd is given the event IDs alone; which provider wrote a record is tested on each one it writes out.' }
    @{ Items = @('vr-release-in-collection'); Met = @()
       Statement = 'No row, host fact or check rests on which release of the collector made the collection.' }
    @{ Items = @('loose-hive-type-content'); Met = @()
       Statement = 'The hives whose type cannot be told from their content are none this release reads.' }
    @{ Items = @('recmdrun-batch-json-generated-members'); Met = @()
       Statement = 'An output with a key more or fewer than tested is not read, and Processing says so.' }
    @{ Items = @('recmdrun-two-readings'); Met = @()
       Statement = 'It concerns only how the two readings of a dirty hive are made; which reading a value comes from is recorded.' }
    @{ Items = @('recmdrun-raw-read'); Met = @()
       Statement = 'A hive that Windows has in use is not taken as read: Processing fails for it.' }
    @{ Items = @('evtxecmd-files-of-2026-12-0'); Met = @()
       Statement = 'Each tool''s version, SHA-256 and signature are recorded, and none is compared with a known hash.' }
    @{ Items = @('exceptionless-off-outputs-same'); Met = @()
       Statement = 'Every output is judged by its own form and its count of records, with the tools'' error reporting off as in every run.' }
    @{ Items = @('evtxecmd-ctrl-c-outcome'); Met = @()
       Statement = 'It concerns a run that was stopped, which leaves no overview.' }
    @{ Items = @('tool-path-lookup', 'tool-child-time-limit'); Met = @()
       Statement = 'It concerns how the tools are found, started and stopped, not what they read.' }
    @{ Items = @('dsc-values-differ'); Met = @()
       Statement = 'Where two records of a row differ on a value, Details gives both.' }
    @{ Items = @('dsc-no-value-not-researched', 'eva-no-value-sysmon-1', 'rv-no-value-sysmon-other'); Met = @()
       Statement = 'The value is shown as the record writes it.' }
    @{ Items = @('rv-time-sysmon-meaning'); Met = @()
       Statement = 'The time Sysmon gives of a process start or exit is taken as when it happened: inferred, from records of Windows 11 25H2, where a start was within 0.01 s of the Security log''s.' }
    @{ Items = @('crt-combine'); Met = @()
       Statement = 'A row simply has the highest of its action''s own level and those of its matches.' }
    @{ Items = @('eva-system-root-value'); Met = @()
       Statement = 'Where the Windows folder cannot be read, the indicators that need it are named as not tested.' }
    @{ Items = @('noise-normal-on-events'); Met = @()
       Statement = 'What is ordinary is stated for the action, and for the event that records it only of TaskScheduler 110.' }
    @{ Items = @('acc-service-logon-names-open', 'acc-names-localised'); Met = @()
       Statement = 'Windows'' own accounts are told by SID, never by name or language.' }
    @{ Items = @('acc-first-user-rid'); Met = @()
       Statement = 'No output says which account was created first.' }
    @{ Items = @('acc-name-compare'); Met = @()
       Statement = 'An account is shown under the name its records give; only letter case is disregarded where names are compared.' }
    @{ Items = @('ind-licence-open', 'ovr-drl-match', 'ovr-drl-open', 'ovr-licence-texts'); Met = @()
       Statement = 'It concerns the licence of the detection rules, not what a match on one says.' }
    @{ Items = @('jl-id-differ-open', 'jl-pair-one-process'); Met = @()
       Statement = 'A record is located by its line or row in the one tool output it was read from, never by a number or by its values.' }
    @{ Items = @('ovr-log-folder-old'); Met = @()
       Statement = 'It concerns the .evt logs of Windows before Vista, whose releases are not read.' }
    @{ Items = @('ovr-log-file-names-open'); Met = @()
       Statement = 'An event log of a collection is left out only where its file''s name shows that it is a log with no event this release reads.' }
)

# Every empty list of texts a step gives a record or a row is this one object,
# as any other empty list there is $NoObjects. A step replaces a list, never
# changes one in place.
$NoStrings = [string[]]@()

#region KNOWLEDGE: indicators
# The indicators of bad behaviour the knowledge base holds, at
# $KnowledgePointInTime, and the detection rules most of them were converted
# from. Their rows stand in the rules file beside the script, data that is
# read and never run: Microsoft Defender blocks a script that holds them. No
# string of a rule is changed for that. The step 'reading the rules file' fills
# the five tables here, before they are checked. The file and this region are
# written by one table script and held to it by running again.
#
# $RulesFileTables: the tables in the rules file ($RulesFile).
$RulesFileTables = @('Indicators', 'IndicatorTests', 'ProgramNames', 'DetectionRules', 'RuleSets')

# Clauses, here, in $ProgramFields (Where), $KnownNormalCases, $TechniqueTies
# and $NoiseRules, say what a record's values must be: every clause holds, and a clause holds where
# one of its tests does; @() holds for every record. A test: Field; Test, one
# of the words of Get-TableRowProblem, each also with not- before it; Values;
# and, only where $true, Exact (letter case counts), Dashes (every kind of
# dash, and the slash, read as one) and Escaped (\uXXXX in Values stands for
# that character). One clause of one test is written @(, @(@{ ... })).

# $Indicators: Indicator is its key: a converted rule's file name without its
# extension, with ' 2', ' 3' where one rule gives several, else its name. It is
# never shown; Title is. Behaviour: what the knowledge base says it is a sign
# of, '' where it states nothing. Criticality: a cell of $CriticalityLevels.
# LeftOut: how its tests answer for a field the record left out: 'fails', as
# its rule's own language has it (a test is not met, one with not- is), or
# 'unknown', never told. Rule: in $DetectionRules, '' for none.
$Indicators = @()

# $IndicatorTests: one way an indicator matches a record of one of Kinds; a
# second way is a second row.
$IndicatorTests = @()

# $ProgramNames: an indicator that is a program's name, matched wherever a
# field of $ProgramFields holds one of Programs.
$ProgramNames = @()

# $DetectionRules, $RuleSets: the rule an indicator was converted from, and the
# set it is of. A rule's link: Link, Folder, Rule and .yml, with / between.
$DetectionRules = @()
$RuleSets = @()
#endregion KNOWLEDGE: indicators
