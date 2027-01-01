# SPDX-License-Identifier: 0BSD
# Copyright (C) 2026 by outis
#
# The rows of the tables written by hand for the shortcuts created outside the
# Recent folders (modules\Rows\CreatedShortcuts.ps1), put after those of
# Config.ps1's $HandHeldTables; its kinds of record whose Act ties them into one
# row in $ActRecordKinds.

$HandHeldTables['OtherRecordKinds'] += @(
    @{ Name = 'shortcut outside the Recent folders'; Tool = 'LECmd'; Table = 'shortcuts'; Grade = 'none'; RestsOn = 'the record in the tool''s output' }
)
$HandHeldTables['TimeFields'] += @(
    @{ RecordKind = 'shortcut outside the Recent folders'; Field = 'Created'; Verdict = 'shown'; Releases = @(
            'Windows 7', 'Windows 8', 'Windows 8.1', 'Windows 10 1507', 'Windows 10 1511', 'Windows 10 1607', 'Windows 10 1703', 'Windows 10 1709'
            'Windows 10 1803', 'Windows 10 1809', 'Windows 10 1903', 'Windows 10 1909', 'Windows 10 2004', 'Windows 10 20H2', 'Windows 10 21H1'
            'Windows 10 21H2', 'Windows 10 22H2', 'Windows 11 21H2', 'Windows 11 22H2', 'Windows 11 23H2', 'Windows 11 24H2', 'Windows 11 26H1'
            'Windows Server 2008 R2', 'Windows Server 2012', 'Windows Server 2012 R2', 'Windows Server 2016', 'Windows Server 2019'
            'Windows Server 2022', 'Windows Server 2025'); Grade = 'inferred'; RestsOn = 'the zone of the field' }
    @{ RecordKind = 'shortcut outside the Recent folders'; Field = 'Created'; Verdict = 'interpolated'; Releases = @('Windows 11 25H2'); Grade = 'inferred'; RestsOn = 'the zone of the field' }
    @{ RecordKind = 'shortcut outside the Recent folders'; Field = 'Created'; Verdict = 'extrapolated'; Releases = @('Windows 11 26H2'); Grade = 'inferred'; RestsOn = 'the zone of the field' }
)
$HandHeldTables['ActionKinds'] += @(
    @{ Name = 'shortcut made'; Label = 'A shortcut was made outside the Recent folders'; Place = 1050; Grade = 'none'; RestsOn = 'the name of the action' }
)
$HandHeldTables['ActionTraces'] += @(
    @{ Action = 'shortcut made'; RecordKind = 'shortcut outside the Recent folders'; Part = 'foundational'; Side = 'local'; TimeField = 'Created'; SeedPlace = 1; OwnTimePlace = 0; Releases = @(); Grade = 'inferred'; RestsOn = 'the record that shows the action' }
)
$HandHeldTables['DescriptorPieces'] += @(
    @{ Action = 'shortcut made'; Piece = 1; InsteadOfLabel = $true; Text = 'Shortcut {} was made'; FieldPlace = 1; RecordKind = 'shortcut outside the Recent folders'; Field = 'Name'; NoValue = @(); Grade = 'opinion'; RestsOn = 'the phrase of the action' }
    @{ Action = 'shortcut made'; Piece = 2; InsteadOfLabel = $false; Text = ', which points to {}'; FieldPlace = 1; RecordKind = 'shortcut outside the Recent folders'; Field = 'TargetName'; NoValue = @(); Grade = 'opinion'; RestsOn = 'the phrase of the action' }
    @{ Action = 'shortcut made'; Piece = 3; InsteadOfLabel = $false; Text = ' with the arguments {}'; FieldPlace = 1; RecordKind = 'shortcut outside the Recent folders'; Field = 'Arguments'; NoValue = @(); Grade = 'opinion'; RestsOn = 'the phrase of the action' }
)
$HandHeldTables['DetailFields'] += @(
    @{ Action = 'shortcut made'; RecordKind = 'shortcut outside the Recent folders'; Field = 'Shortcut'; Rank = 1; Grade = 'opinion'; RestsOn = 'the order of the values that matter' }
    @{ Action = 'shortcut made'; RecordKind = 'shortcut outside the Recent folders'; Field = 'Target'; Rank = 2; Grade = 'opinion'; RestsOn = 'the order of the values that matter' }
    @{ Action = 'shortcut made'; RecordKind = 'shortcut outside the Recent folders'; Field = 'Arguments'; Rank = 3; Grade = 'opinion'; RestsOn = 'the order of the values that matter' }
    @{ Action = 'shortcut made'; RecordKind = 'shortcut outside the Recent folders'; Field = 'Profile'; Rank = 4; Grade = 'opinion'; RestsOn = 'the order of the values that matter' }
)
$HandHeldTables['ActionLevels'] += @(
    @{ Action = 'shortcut made'; Roles = @(); Criticality = '5 informational'; Grade = 'opinion'; RestsOn = 'knowledge base' }
)
# One with a match is kept, as any row is, and one in a Startup folder, whose
# program starts at a logon.
$HandHeldTables['NoiseRules'] += @(
    @{ Name = 'shortcut made outside the Recent folders'; Kinds = @('shortcut outside the Recent folders'); Roles = @(); Releases = @()
       Actions = @('shortcut made')
       Clauses = @(, @(, @{ Field = 'StartupFolder'; Test = 'not-exists'; Values = @() }))
       Words = 'a shortcut made outside the Recent folders and the Startup folders, with no match'
       Caveat = 'that they most likely come with a new profile or a program is inferred by the knowledge base: an intruder''s own shortcut with no known sign is there too'
       Grade = 'inferred'; RestsOn = 'knowledge base' }
)
$NotDeterminedActions += @(
    @{ Action = 'shortcut made'; Note = 'the records do not show who or what made the shortcut'; DecidedBy = 'ADR 0012' }
)
$OwnDescriptorPieces += @(
    @{ Action = 'shortcut made'; Piece = 90; InsteadOfLabel = $false; Text = ', in a Startup folder, whose shortcuts are opened at logon'; FieldPlace = 1; RecordKind = 'shortcut outside the Recent folders'; Field = 'StartupFolder'; NoValue = @(); Grade = 'none'; RestsOn = 'our own choice' }
)
$OwnDetailFields += @(
    @{ Action = 'shortcut made'; RecordKind = 'shortcut outside the Recent folders'; Field = 'WorkingDirectory'; Rank = 90; Grade = 'none'; RestsOn = 'our own choice' }
    @{ Action = 'shortcut made'; RecordKind = 'shortcut outside the Recent folders'; Field = 'TargetPlace'; Rank = 91; Grade = 'none'; RestsOn = 'our own choice' }
    @{ Action = 'shortcut made'; RecordKind = 'shortcut outside the Recent folders'; Field = 'Modified'; Rank = 92; Grade = 'none'; RestsOn = 'our own choice' }
    @{ Action = 'shortcut made'; RecordKind = 'shortcut outside the Recent folders'; Field = 'CopiedFrom'; Rank = 93; Grade = 'none'; RestsOn = 'our own choice' }
)
