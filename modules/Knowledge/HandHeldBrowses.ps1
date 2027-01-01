# SPDX-License-Identifier: 0BSD
# Copyright (C) 2026 by outis
#
# The rows of the tables written by hand for the folders browsed, by ShellBags
# (modules\Rows\Browses.ps1), put after those of Config.ps1's $HandHeldTables;
# its kinds of record whose Act ties them into one row in $ActRecordKinds.
# What an entry's times are of and that they are UTC, whom an entry names and
# its phrases: the knowledge base. The kind of action, a browse, is noctuary's
# own: several acts at one drive, host, site, device or profile.

$ActRecordKinds += 'ShellBags act'

$HandHeldTables['OtherRecordKinds'] += @(
    @{ Name = 'ShellBags act'; Tool = 'SBECmd'; Table = 'ShellBags'; Grade = 'none'; RestsOn = 'the record in the tool''s output' }
)
$HandHeldTables['TimeFields'] += @(
    # The start of the browse: a time of SBECmd's FirstInteracted or LastInteracted, each the last write of a key.
    @{ RecordKind = 'ShellBags act'; Field = 'ActTime'; Verdict = 'shown'; Releases = @('Windows 7', 'Windows 8', 'Windows 8.1', 'Windows 10 1507', 'Windows 10 1511', 'Windows 10 1607', 'Windows 10 1703', 'Windows 10 1709', 'Windows 10 1803', 'Windows 10 1809', 'Windows 10 1903', 'Windows 10 1909', 'Windows 10 2004', 'Windows 10 20H2', 'Windows 10 21H1', 'Windows 10 21H2', 'Windows 10 22H2', 'Windows 11 21H2', 'Windows 11 22H2', 'Windows Server 2008 R2', 'Windows Server 2012', 'Windows Server 2012 R2', 'Windows Server 2016', 'Windows Server 2019', 'Windows Server 2022'); Grade = 'inferred'; RestsOn = 'the zone of the field' }
    @{ RecordKind = 'ShellBags act'; Field = 'ActTime'; Verdict = 'extrapolated'; Releases = @('Windows 11 23H2', 'Windows 11 24H2', 'Windows 11 25H2', 'Windows 11 26H1', 'Windows 11 26H2', 'Windows Server 2025'); Grade = 'inferred'; RestsOn = 'the zone of the field' }
)
$HandHeldTables['ActionKinds'] += @(
    @{ Name = 'folders browsed'; Label = 'Folders were browsed'; Place = 1010; Grade = 'none'; RestsOn = 'the name of the action' }
)
$HandHeldTables['ActionTraces'] += @(
    @{ Action = 'folders browsed'; RecordKind = 'ShellBags act'; Part = 'foundational'; Side = 'local'; TimeField = 'ActTime'; SeedPlace = 1; OwnTimePlace = 0; Releases = @(); Grade = 'inferred'; RestsOn = 'the record that shows the action' }
)
$HandHeldTables['FieldRoles'] += @(
    @{ RecordKind = 'ShellBags act'; Field = 'SID'; Party = 'account'; Form = 'SID'; Side = 'acting'; OtherHostIn = ''; Grade = 'inferred'; RestsOn = 'whom the field names' }
)
$HandHeldTables['DescriptorPieces'] += @(
    @{ Action = 'folders browsed'; Piece = 1; InsteadOfLabel = $true; Text = '{} was opened in File Explorer or a file dialog, for the first time that ShellBags has'; FieldPlace = 1; RecordKind = 'ShellBags act'; Field = 'FirstOpened'; NoValue = @(); Grade = 'opinion'; RestsOn = 'the phrase of the action' }
    @{ Action = 'folders browsed'; Piece = 2; InsteadOfLabel = $true; Text = '{}, a place below it or the one it lies in was opened or left in File Explorer or a file dialog'; FieldPlace = 1; RecordKind = 'ShellBags act'; Field = 'LastOpenedOrLeft'; NoValue = @(); Grade = 'opinion'; RestsOn = 'the phrase of the action' }
)
$HandHeldTables['ActionLevels'] += @(
    @{ Action = 'folders browsed'; Roles = @(); Criticality = '5 informational'; Grade = 'opinion'; RestsOn = 'knowledge base' }
)
$HandHeldTables['NoiseRules'] += @(
    @{ Name = 'folders browsed on the Windows volume'; Kinds = @('ShellBags act'); Roles = @(); Releases = @()
       Actions = @('folders browsed')
       Clauses = @(, @(, @{ Field = 'PlaceKind'; Test = 'equals'; Values = @('Windows volume') }))
       Words = 'every folder of the browse on the Windows volume, outside the profile of another user, or a place of Windows'' own shell'
       Caveat = 'a person at the user''s session, an intruder among them, leaves the same'
       Grade = 'opinion'; RestsOn = 'our own choice' }
)

$NotDeterminedActions += @{ Action = 'folders browsed'; Note = 'the input does not show whose profile holds it'; DecidedBy = 'ADR 0012' }

$OwnDescriptorPieces += @(
    @{ Action = 'folders browsed'; Piece = 90; InsteadOfLabel = $true; Text = '{} was opened or left in File Explorer or a file dialog at or before this time'; FieldPlace = 1; RecordKind = 'ShellBags act'; Field = 'OpenedOrLeftBy'; NoValue = @(); Grade = 'none'; RestsOn = 'our own choice' }
    @{ Action = 'folders browsed'; Piece = 91; InsteadOfLabel = $true; Text = '{} folders'; FieldPlace = 1; RecordKind = 'ShellBags act'; Field = 'FolderCount'; NoValue = @(); Grade = 'none'; RestsOn = 'our own choice' }
    @{ Action = 'folders browsed'; Piece = 92; InsteadOfLabel = $false; Text = ' in {}'; FieldPlace = 1; RecordKind = 'ShellBags act'; Field = 'InCommon'; NoValue = @(); Grade = 'none'; RestsOn = 'our own choice' }
    @{ Action = 'folders browsed'; Piece = 93; InsteadOfLabel = $false; Text = ' were opened or left in File Explorer or a file dialog'; FieldPlace = 1; RecordKind = 'ShellBags act'; Field = 'FolderCount'; NoValue = @(); Grade = 'none'; RestsOn = 'our own choice' }
    @{ Action = 'folders browsed'; Piece = 94; InsteadOfLabel = $false; Text = ', until {}'; FieldPlace = 1; RecordKind = 'ShellBags act'; Field = 'Until'; NoValue = @(); Grade = 'none'; RestsOn = 'our own choice' }
)

# Ranked from 1, as the knowledge base ranks no field of this action.
$browseRank = 1
foreach ($browseField in 'Browsed', 'InCommon', 'Folders', 'ShellType', 'Where', 'FileSystem', 'MFTEntry', 'MFTSequenceNumber', 'Profile') {
    $OwnDetailFields += @{ Action = 'folders browsed'; RecordKind = 'ShellBags act'; Field = $browseField; Rank = $browseRank; Grade = 'none'; RestsOn = 'our own choice' }
    $browseRank++
}

# What each such row leaves open, said once in the overview.
$GapStatements += @(
    @{ Items = @(); Met = @('folders browsed')
       Statement = 'ShellBags show that a folder was opened or left in File Explorer or a file dialog, that of a program the user ran among them, not who was at the user''s session, nor what was seen or done in the folder. A time not marked as a first one can be of a place below the folder, or of the one it lies in.' }
)
