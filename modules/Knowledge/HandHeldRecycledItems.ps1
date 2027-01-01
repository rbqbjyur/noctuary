# SPDX-License-Identifier: 0BSD
# Copyright (C) 2026 by outis
#
# The rows of the tables written by hand for the items sent to the Recycle Bin,
# by its $I files (modules\Rows\RecycledItems.ps1), put after those of
# Config.ps1's $HandHeldTables; its kinds of record whose Act ties them into one
# row in $ActRecordKinds.

$ActRecordKinds += 'Recycle Bin $I file'
$HandHeldTables['OtherRecordKinds'] += @(
    @{ Name = 'Recycle Bin $I file'; Tool = 'RBCmd'; Table = 'deleted items'; Grade = 'none'; RestsOn = 'the record in the tool''s output' }
)
# Of Windows Server 2008 R2 and 2012 nothing is held, so no row says it there.
$HandHeldTables['TimeFields'] += @(
    @{ RecordKind = 'Recycle Bin $I file'; Field = 'DeletedOn'; Verdict = 'shown'; Releases = @('Windows 7', 'Windows 8', 'Windows 8.1', 'Windows 10 1607', 'Windows 10 1709', 'Windows 10 1803', 'Windows 10 1809', 'Windows 11 21H2', 'Windows 11 22H2', 'Windows Server 2012 R2', 'Windows Server 2022'); Grade = 'inferred'; RestsOn = 'the zone of the field' }
    @{ RecordKind = 'Recycle Bin $I file'; Field = 'DeletedOn'; Verdict = 'interpolated'; Releases = @('Windows 10 1507', 'Windows 10 1511', 'Windows 10 1703', 'Windows 10 1903', 'Windows 10 1909', 'Windows 10 2004', 'Windows 10 20H2', 'Windows 10 21H1', 'Windows 10 21H2', 'Windows Server 2016', 'Windows Server 2019'); Grade = 'inferred'; RestsOn = 'the zone of the field' }
    @{ RecordKind = 'Recycle Bin $I file'; Field = 'DeletedOn'; Verdict = 'extrapolated'; Releases = @('Windows 10 22H2', 'Windows 11 23H2', 'Windows 11 24H2', 'Windows 11 25H2', 'Windows 11 26H1', 'Windows 11 26H2', 'Windows Server 2025'); Grade = 'inferred'; RestsOn = 'the zone of the field' }
)
$HandHeldTables['ActionKinds'] += @(
    @{ Name = 'item sent to the Recycle Bin'; Label = 'An item was sent to the Recycle Bin'; Place = 1030; Grade = 'none'; RestsOn = 'the name of the action' }
)
$HandHeldTables['ActionTraces'] += @(
    @{ Action = 'item sent to the Recycle Bin'; RecordKind = 'Recycle Bin $I file'; Part = 'foundational'; Side = 'local'; TimeField = 'DeletedOn'; SeedPlace = 1; OwnTimePlace = 0; Releases = @(); Grade = 'inferred'; RestsOn = 'the record that shows the action' }
)
$HandHeldTables['FieldRoles'] += @(
    @{ RecordKind = 'Recycle Bin $I file'; Field = 'SID'; Party = 'account'; Form = 'SID'; Side = 'acting'; OtherHostIn = ''; Grade = 'inferred'; RestsOn = 'whom the field names' }
)
$HandHeldTables['DescriptorPieces'] += @(
    @{ Action = 'item sent to the Recycle Bin'; Piece = 1; InsteadOfLabel = $true; Text = '{} was sent to the Recycle Bin'; FieldPlace = 1; RecordKind = 'Recycle Bin $I file'; Field = 'NameAndPlace'; NoValue = @(); Grade = 'opinion'; RestsOn = 'the phrase of the action' }
    # Of several in one go.
    @{ Action = 'item sent to the Recycle Bin'; Piece = 2; InsteadOfLabel = $true; Text = '{} items'; FieldPlace = 1; RecordKind = 'Recycle Bin $I file'; Field = 'ItemCount'; NoValue = @(); Grade = 'opinion'; RestsOn = 'the phrase of the action' }
    @{ Action = 'item sent to the Recycle Bin'; Piece = 3; InsteadOfLabel = $false; Text = ' from {} were sent to the Recycle Bin'; FieldPlace = 1; RecordKind = 'Recycle Bin $I file'; Field = 'Folder'; NoValue = @(); Grade = 'opinion'; RestsOn = 'the phrase of the action' }
)
$HandHeldTables['DetailFields'] += @(
    @{ Action = 'item sent to the Recycle Bin'; RecordKind = 'Recycle Bin $I file'; Field = 'ItemLine'; Rank = 1; Grade = 'opinion'; RestsOn = 'the order of the values that matter' }
    @{ Action = 'item sent to the Recycle Bin'; RecordKind = 'Recycle Bin $I file'; Field = 'SID'; Rank = 2; Grade = 'opinion'; RestsOn = 'the order of the values that matter' }
)
$HandHeldTables['ActionLevels'] += @(
    @{ Action = 'item sent to the Recycle Bin'; Roles = @(); Criticality = '5 informational'; Grade = 'opinion'; RestsOn = 'knowledge base' }
)
$NotDeterminedActions += @(
    @{ Action = 'item sent to the Recycle Bin'; Note = 'the input does not show whose Recycle Bin it is'; DecidedBy = 'ADR 0012' }
)
$GapStatements += @(
    @{ Items = @(); Met = @('item sent to the Recycle Bin')
       Statement = 'An item sent to the Recycle Bin is put down to the account whose bin holds its record: a script run by that account leaves the same as a person at the desktop. The row does not say whether the item is still there, was restored or was destroyed.' }
)
