# SPDX-License-Identifier: 0BSD
# Copyright (C) 2026 by outis
#
# The rows of the tables written by hand for the files chosen in a dialog, and
# the paths entered and terms searched for in File Explorer
# (modules\Rows\RegistryLists.ps1), put after those of Config.ps1's
# $HandHeldTables; its kinds of record whose Act ties them into one row in
# $ActRecordKinds.
#
# What the records show and in which words it is said is the knowledge base's:
# that one shows the act, its time and the zone of that time inferred, the
# phrases, the levels and the order of the values its opinion. A choice in a
# dialog is no opening: in the row of a file or folder opened it only adds.

$RecordUses += @(
    @{ Tool = 'RECmd'; Table = 'OpenSavePidlMRU'; Columns = @(); UsedFor = 'files chosen in a dialog' }
    @{ Tool = 'RECmd'; Table = 'LastVisitedPidlMRU'; Columns = @(); UsedFor = 'the program of a dialog' }
    @{ Tool = 'RECmd'; Table = 'TypedPaths'; Columns = @(); UsedFor = 'paths entered in File Explorer' }
    @{ Tool = 'RECmd'; Table = 'WordWheelQuery'; Columns = @(); UsedFor = 'terms searched for in File Explorer' }
    @{ Tool = 'RECmd'; Table = 'RecentDocs'; Columns = @(); UsedFor = 'the shortcuts of the Recent folders, and the files output' }
)

$HandHeldTables['ActionKinds'] += @(
    @{ Name = 'file chosen in a dialog'; Label = 'A file was chosen in a program''s Open or Save dialog'; Place = 1040; Grade = 'none'; RestsOn = 'the name of the action' }
    @{ Name = 'new file named in a dialog'; Label = 'A new file was named in a program''s Save dialog'; Place = 1041; Grade = 'none'; RestsOn = 'the name of the action' }
    @{ Name = 'path entered in Explorer'; Label = 'A path was entered in File Explorer''s address bar'; Place = 1042; Grade = 'none'; RestsOn = 'the name of the action' }
    @{ Name = 'search in Explorer'; Label = 'A term was searched for in File Explorer'; Place = 1043; Grade = 'none'; RestsOn = 'the name of the action' }
)
$HandHeldTables['BroaderActions'] += @(
    @{ Narrower = 'new file named in a dialog'; Broader = 'file chosen in a dialog'; Grade = 'inferred'; RestsOn = 'the broader action' }
)

# Time: the field of its own time, the last write of the key that holds it.
# Shows, AddsTo: the kinds of action it shows, and those it only adds to.
$openedByShortcut = @('file opened', 'new file saved', 'folder opened')
$registryListKinds = @(
    @{ Name = 'OpenSavePidlMRU entry'; Table = 'OpenSavePidlMRU'; Time = 'OpenedOn'; Shows = @('file chosen in a dialog'); AddsTo = $openedByShortcut }
    @{ Name = 'OpenSavePidlMRU entry, new file'; Table = 'OpenSavePidlMRU'; Time = 'OpenedOn'; Shows = @('file chosen in a dialog', 'new file named in a dialog'); AddsTo = $openedByShortcut }
    @{ Name = 'LastVisitedPidlMRU entry'; Table = 'LastVisitedPidlMRU'; Time = 'OpenedOn'; Shows = @(); AddsTo = @('file chosen in a dialog', 'new file named in a dialog') + $openedByShortcut }
    @{ Name = 'TypedPaths key'; Table = 'TypedPaths'; Time = 'LastWriteTimestamp'; Shows = @('path entered in Explorer'); AddsTo = @() }
    @{ Name = 'WordWheelQuery key'; Table = 'WordWheelQuery'; Time = 'LastWriteTimestamp'; Shows = @('search in Explorer'); AddsTo = @() }
)
$ActRecordKinds += 'OpenSavePidlMRU entry', 'OpenSavePidlMRU entry, new file', 'LastVisitedPidlMRU entry'

# The zone of these times, UTC on every release.
$registryListVerdicts = @(
    @{ Verdict = 'shown'; Releases = @(
            'Windows 7', 'Windows 8', 'Windows 8.1', 'Windows 10 1507', 'Windows 10 1511', 'Windows 10 1607', 'Windows 10 1703', 'Windows 10 1709', 'Windows 10 1803', 'Windows 10 1809'
            'Windows 10 1903', 'Windows 10 1909', 'Windows 10 2004', 'Windows 10 20H2', 'Windows 10 21H1', 'Windows 10 21H2', 'Windows 10 22H2', 'Windows 11 21H2', 'Windows 11 22H2'
            'Windows Server 2008 R2', 'Windows Server 2012', 'Windows Server 2012 R2', 'Windows Server 2016', 'Windows Server 2019', 'Windows Server 2022') }
    @{ Verdict = 'extrapolated'; Releases = @('Windows 11 23H2', 'Windows 11 24H2', 'Windows 11 25H2', 'Windows 11 26H1', 'Windows 11 26H2', 'Windows Server 2025') }
)

foreach ($listKind in $registryListKinds) {
    $listName = $listKind['Name']
    $HandHeldTables['OtherRecordKinds'] += @{ Name = $listName; Tool = 'RECmd'; Table = $listKind['Table']; Grade = 'none'; RestsOn = 'the record in the tool''s output' }
    foreach ($listVerdict in $registryListVerdicts) {
        $HandHeldTables['TimeFields'] += @{ RecordKind = $listName; Field = $listKind['Time']; Verdict = $listVerdict['Verdict']; Releases = $listVerdict['Releases']
            Grade = 'inferred'; RestsOn = 'the zone of the field' }
    }
    $HandHeldTables['FieldRoles'] += @{ RecordKind = $listName; Field = 'SID'; Party = 'account'; Form = 'SID'; Side = 'acting'; OtherHostIn = ''; Grade = 'inferred'; RestsOn = 'whom the field names' }
    foreach ($listAction in $listKind['Shows']) {
        $HandHeldTables['ActionTraces'] += @{ Action = $listAction; RecordKind = $listName; Part = 'foundational'; Side = 'local'; TimeField = $listKind['Time']
            SeedPlace = 1; OwnTimePlace = 0; Releases = @(); Grade = 'inferred'; RestsOn = 'the record that shows the action' }
    }
    foreach ($listAction in $listKind['AddsTo']) {
        $HandHeldTables['ActionTraces'] += @{ Action = $listAction; RecordKind = $listName; Part = 'complementary'; Side = 'local'; TimeField = $listKind['Time']
            SeedPlace = 9; OwnTimePlace = 0; Releases = @(); Grade = 'inferred'; RestsOn = 'the record that shows the action' }
    }
}

# Each first choice of the kind that shows it, so that a new file's phrase has its own.
$dialogTexts = @{
    'file chosen in a dialog'    = '{} was chosen in a program''s Open or Save dialog'
    'new file named in a dialog' = '{} was named as a new file in a program''s Save dialog'
}
$dialogPlace = 0
foreach ($listKind in $registryListKinds) {
    if ($listKind['Table'] -cne 'OpenSavePidlMRU') { continue }
    foreach ($listAction in $listKind['Shows']) {
        $dialogPlace++
        $HandHeldTables['DescriptorPieces'] += @{ Action = $listAction; Piece = 1; InsteadOfLabel = $true; Text = $dialogTexts[$listAction]; FieldPlace = $dialogPlace
            RecordKind = $listKind['Name']; Field = 'ItemInWords'; NoValue = @(); Grade = 'opinion'; RestsOn = 'the phrase of the action' }
        $OwnDetailFields += @(
            @{ Action = $listAction; RecordKind = $listKind['Name']; Field = 'ItemPath'; Rank = 1; Grade = 'none'; RestsOn = 'our own choice' }
            @{ Action = $listAction; RecordKind = $listKind['Name']; Field = 'UnknownProfile'; Rank = 2; Grade = 'none'; RestsOn = 'our own choice' }
        )
    }
    # The program too in the row of a file or folder, where the phrase does not name it.
    foreach ($listAction in $listKind['Shows'] + $listKind['AddsTo']) {
        $OwnDetailFields += @(
            @{ Action = $listAction; RecordKind = $listKind['Name']; Field = 'DialogOf'; Rank = 9; Grade = 'none'; RestsOn = 'our own choice' }
            @{ Action = $listAction; RecordKind = $listKind['Name']; Field = 'Package'; Rank = 9; Grade = 'none'; RestsOn = 'our own choice' }
        )
    }
}
foreach ($listAction in 'file chosen in a dialog', 'new file named in a dialog') {
    $HandHeldTables['DescriptorPieces'] += @{ Action = $listAction; Piece = 2; InsteadOfLabel = $false; Text = ' by {}'; FieldPlace = 1; RecordKind = 'LastVisitedPidlMRU entry'
        Field = 'Program'; NoValue = @(); Grade = 'opinion'; RestsOn = 'the phrase of the action' }
}

$HandHeldTables['DescriptorPieces'] += @(
    @{ Action = 'path entered in Explorer'; Piece = 1; InsteadOfLabel = $true; Text = '{} was entered in File Explorer''s address bar'; FieldPlace = 1; RecordKind = 'TypedPaths key'
       Field = 'EnteredPath'; NoValue = @(); Grade = 'opinion'; RestsOn = 'the phrase of the action' }
    @{ Action = 'search in Explorer'; Piece = 1; InsteadOfLabel = $true; Text = '{} was searched for in File Explorer'; FieldPlace = 1; RecordKind = 'WordWheelQuery key'
       Field = 'SearchTerm'; NoValue = @(); Grade = 'opinion'; RestsOn = 'the phrase of the action' }
    @{ Action = 'search in Explorer'; Piece = 2; InsteadOfLabel = $false; Text = ' or {}'; FieldPlace = 1; RecordKind = 'WordWheelQuery key'
       Field = 'StartMenu'; NoValue = @(); Grade = 'opinion'; RestsOn = 'the phrase of the action' }
)
$OwnDetailFields += @(
    @{ Action = 'path entered in Explorer'; RecordKind = 'TypedPaths key'; Field = 'EnteredPath'; Rank = 1; Grade = 'none'; RestsOn = 'our own choice' }
    @{ Action = 'path entered in Explorer'; RecordKind = 'TypedPaths key'; Field = 'UnknownProfile'; Rank = 2; Grade = 'none'; RestsOn = 'our own choice' }
    @{ Action = 'path entered in Explorer'; RecordKind = 'TypedPaths key'; Field = 'EnteredBefore'; Rank = 3; Grade = 'none'; RestsOn = 'our own choice' }
    @{ Action = 'search in Explorer'; RecordKind = 'WordWheelQuery key'; Field = 'SearchTerm'; Rank = 1; Grade = 'none'; RestsOn = 'our own choice' }
    @{ Action = 'search in Explorer'; RecordKind = 'WordWheelQuery key'; Field = 'UnknownProfile'; Rank = 2; Grade = 'none'; RestsOn = 'our own choice' }
    @{ Action = 'search in Explorer'; RecordKind = 'WordWheelQuery key'; Field = 'SearchedBefore'; Rank = 3; Grade = 'none'; RestsOn = 'our own choice' }
)

# A shortcut's values of RecentDocs, last in its row.
foreach ($listTrace in $HandHeldTables['ActionTraces']) {
    if ($listTrace['RecordKind'] -cnotlike 'Recent shortcut*' -or $listTrace['RecordKind'] -clike '*first time*' -or $listTrace['RecordKind'] -clike '*folder of a file') { continue }
    $OwnDetailFields += @{ Action = $listTrace['Action']; RecordKind = $listTrace['RecordKind']; Field = 'RecentDocs'; Rank = 99; Grade = 'none'; RestsOn = 'our own choice' }
}

foreach ($listAction in 'file chosen in a dialog', 'new file named in a dialog', 'path entered in Explorer', 'search in Explorer') {
    $HandHeldTables['ActionLevels'] += @{ Action = $listAction; Roles = @(); Criticality = '5 informational'; Grade = 'opinion'; RestsOn = 'knowledge base' }
    $NotDeterminedActions += @{ Action = $listAction; Note = 'the input does not show whose profile holds it'; DecidedBy = 'ADR 0012' }
}

# What these rows leave open, said once in the overview.
$GapStatements += @(
    @{ Items = @(); Met = @('OpenSavePidlMRU entry', 'OpenSavePidlMRU entry, new file')
       Statement = 'That a file was chosen in a dialog does not show whether it was to be opened or saved, nor that it was then opened, read or written, and that it was named as a new one is inferred, most likely. Of the choices of one kind of file the last alone has a time: the others are in the files output.' }
    @{ Items = @(); Met = @('path entered in Explorer', 'search in Explorer')
       Statement = 'That a path was entered or a term searched for in File Explorer does not show that the place opened or that anything was found. The last one of a user alone has a time: those before it are in the Details of its row.' }
)
