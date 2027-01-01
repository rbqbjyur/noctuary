# SPDX-License-Identifier: 0BSD
# Copyright (C) 2026 by outis
#
# The rows of the tables written by hand for the files and folders opened, by
# the Recent shortcuts and the automatic Jump Lists
# (modules\Rows\OpenedFiles.ps1), put after those of Config.ps1's
# $HandHeldTables; its kinds of record whose Act ties them into one row in
# $ActRecordKinds.
#
# A shortcut and an entry are of one kind of record or another by what they
# show: a file, a new file, a folder, or the folder of a file that was opened
# or saved in it at that moment, whose row they stand in. What the records show,
# and in which words it is said, is the knowledge base's, inferred.

# Of: what the kind shows. Time: the field of its own time. Actions: the kinds
# of action it is a trace of. Place: which record of an act a row is made
# around, the lowest first.
$openedFileKinds = @(
    @{ Name = 'Recent shortcut'; Of = 'file'; Time = 'Modified'; Actions = @('file opened'); Place = 1 }
    @{ Name = 'Recent shortcut, first time'; Of = 'file'; Time = 'Created'; Actions = @('file opened'); Place = 1 }
    @{ Name = 'automatic Jump List entry'; Of = 'file'; Time = 'LastModified'; Actions = @('file opened'); Place = 2 }
    @{ Name = 'Recent shortcut, new file'; Of = 'file'; Time = 'Modified'; Actions = @('file opened', 'new file saved'); Place = 1 }
    @{ Name = 'automatic Jump List entry, new file'; Of = 'file'; Time = 'LastModified'; Actions = @('file opened', 'new file saved'); Place = 2 }
    @{ Name = 'Recent shortcut, folder'; Of = 'folder'; Time = 'Modified'; Actions = @('folder opened'); Place = 1 }
    @{ Name = 'Recent shortcut, folder, first time'; Of = 'folder'; Time = 'Created'; Actions = @('folder opened'); Place = 1 }
    @{ Name = 'automatic Jump List entry, folder'; Of = 'folder'; Time = 'LastModified'; Actions = @('folder opened'); Place = 2 }
    @{ Name = 'Recent shortcut, folder of a file'; Of = 'folder of a file'; Time = 'Modified'; Actions = @('file opened'); Place = 3 }
    @{ Name = 'Recent shortcut, folder of a file, first time'; Of = 'folder of a file'; Time = 'Created'; Actions = @('file opened'); Place = 3 }
    @{ Name = 'automatic Jump List entry, folder of a file'; Of = 'folder of a file'; Time = 'LastModified'; Actions = @('file opened'); Place = 3 }
)

# The zone of each time, UTC on every release: a shortcut's own times by the
# collector's record of its file, and an entry's last use.
$shortcutTimeVerdicts = @(
    @{ Verdict = 'shown'; Releases = @(
            'Windows 7', 'Windows 8', 'Windows 8.1', 'Windows 10 1507', 'Windows 10 1511', 'Windows 10 1607', 'Windows 10 1703', 'Windows 10 1709', 'Windows 10 1803', 'Windows 10 1809'
            'Windows 10 1903', 'Windows 10 1909', 'Windows 10 2004', 'Windows 10 20H2', 'Windows 10 21H1', 'Windows 10 21H2', 'Windows 10 22H2', 'Windows 11 21H2', 'Windows 11 22H2'
            'Windows 11 23H2', 'Windows 11 24H2', 'Windows 11 26H1', 'Windows Server 2008 R2', 'Windows Server 2012', 'Windows Server 2012 R2', 'Windows Server 2016', 'Windows Server 2019'
            'Windows Server 2022', 'Windows Server 2025') }
    @{ Verdict = 'interpolated'; Releases = @('Windows 11 25H2') }
    @{ Verdict = 'extrapolated'; Releases = @('Windows 11 26H2') }
)
$entryTimeVerdicts = @(
    @{ Verdict = 'shown'; Releases = @(
            'Windows 7', 'Windows 8', 'Windows 8.1', 'Windows 10 1507', 'Windows 10 1511', 'Windows 10 1607', 'Windows 10 1703', 'Windows 10 1709', 'Windows 10 1803', 'Windows 10 1809'
            'Windows 10 1903', 'Windows 10 1909', 'Windows 10 2004', 'Windows 10 20H2', 'Windows 10 21H1', 'Windows 10 21H2', 'Windows 11 21H2', 'Windows 11 22H2', 'Windows Server 2008 R2'
            'Windows Server 2012', 'Windows Server 2012 R2', 'Windows Server 2016', 'Windows Server 2019', 'Windows Server 2022') }
    @{ Verdict = 'extrapolated'; Releases = @('Windows 10 22H2', 'Windows 11 23H2', 'Windows 11 24H2', 'Windows 11 25H2', 'Windows 11 26H1', 'Windows 11 26H2', 'Windows Server 2025') }
)

$HandHeldTables['ActionKinds'] += @(
    @{ Name = 'file opened'; Label = 'A file was opened, saved, closed, created or restored from the Recycle Bin'; Place = 1005; Grade = 'none'; RestsOn = 'the name of the action' }
    @{ Name = 'new file saved'; Label = 'A new file was saved'; Place = 1006; Grade = 'none'; RestsOn = 'the name of the action' }
    @{ Name = 'folder opened'; Label = 'A folder was opened or created, or something in it was opened, saved, created, copied or restored'; Place = 1007; Grade = 'none'; RestsOn = 'the name of the action' }
)
$HandHeldTables['BroaderActions'] += @(
    @{ Narrower = 'new file saved'; Broader = 'file opened'; Grade = 'inferred'; RestsOn = 'the broader action' }
)
$openedActionTexts = @{
    'file opened'    = '{} was opened, saved, closed, created or restored from the Recycle Bin'
    'new file saved' = '{} was saved as a new file'
    'folder opened'  = '{} was opened or created, or something in it was opened, saved, created, copied or restored'
}
# The values that say most, in the order Details give them: our own choice.
$openedDetailOrder = @('ItemPath', 'ItemVolume', 'ItemShare', 'ShareLetter', 'UnknownProfile', 'FirstNoted', 'LastNoted', 'NotedAtLeast', 'ListProgram', 'ItemCreated', 'ItemModified', 'ItemSize',
    'ItemMftEntry', 'ItemArguments', 'HostInRecord')

$openedPieces = 0
foreach ($openedKind in $openedFileKinds) {
    $openedName = $openedKind['Name']
    $ActRecordKinds += $openedName
    $openedTool = 'LECmd'
    $openedTable = 'shortcuts'
    $openedVerdicts = $shortcutTimeVerdicts
    if ($openedKind['Time'] -ceq 'LastModified') { $openedTool = 'JLECmd'; $openedTable = 'automatic Jump Lists'; $openedVerdicts = $entryTimeVerdicts }
    $HandHeldTables['OtherRecordKinds'] += @(@{ Name = $openedName; Tool = $openedTool; Table = $openedTable; Grade = 'none'; RestsOn = 'the record in the tool''s output' })
    $openedTimeFields = @($openedKind['Time'])
    if ($openedTool -ceq 'LECmd' -and $openedKind['Of'] -cne 'folder of a file') { $openedTimeFields += 'FirstNoted', 'LastNoted' }
    foreach ($openedField in $openedTimeFields) {
        foreach ($openedVerdict in $openedVerdicts) {
            $HandHeldTables['TimeFields'] += @(
                @{ RecordKind = $openedName; Field = $openedField; Verdict = $openedVerdict['Verdict']; Releases = $openedVerdict['Releases']; Grade = 'inferred'; RestsOn = 'the zone of the field' }
            )
        }
    }
    $HandHeldTables['FieldRoles'] += @(
        @{ RecordKind = $openedName; Field = 'SID'; Party = 'account'; Form = 'SID'; Side = 'acting'; OtherHostIn = ''; Grade = 'inferred'; RestsOn = 'whom the field names' }
    )
    foreach ($openedAction in $openedKind['Actions']) {
        $HandHeldTables['ActionTraces'] += @(
            @{ Action = $openedAction; RecordKind = $openedName; Part = 'foundational'; Side = 'local'; TimeField = $openedKind['Time']; SeedPlace = $openedKind['Place']; OwnTimePlace = 0
               Releases = @(); Grade = 'inferred'; RestsOn = 'the record that shows the action' }
        )
        if ($openedKind['Of'] -ceq 'folder of a file') { continue }
        $openedPieces++
        $HandHeldTables['DescriptorPieces'] += @(
            @{ Action = $openedAction; Piece = 1; InsteadOfLabel = $true; Text = $openedActionTexts[$openedAction]; FieldPlace = $openedPieces; RecordKind = $openedName
               Field = 'ItemInWords'; NoValue = @(); Grade = 'opinion'; RestsOn = 'the phrase of the action' }
        )
        $openedRank = 0
        foreach ($openedField in $openedDetailOrder) {
            $openedRank++
            $OwnDetailFields += @{ Action = $openedAction; RecordKind = $openedName; Field = $openedField; Rank = $openedRank; Grade = 'none'; RestsOn = 'our own choice' }
        }
    }
}
foreach ($openedAction in 'file opened', 'new file saved', 'folder opened') {
    $HandHeldTables['ActionLevels'] += @(@{ Action = $openedAction; Roles = @(); Criticality = '5 informational'; Grade = 'opinion'; RestsOn = 'knowledge base' })
    $NotDeterminedActions += @{ Action = $openedAction; Note = 'the input does not show whose profile holds it'; DecidedBy = 'ADR 0012' }
}

# What these rows rest on, said once in the overview where there is one.
$openedStatements = @(
    @{ Items = @(); Met = @('file opened', 'folder opened')
       Statement = 'A row of a file or folder opened is put down to the user whose profile holds its record: whether this person asked for it, and what the file held, no such record shows. That a file has no such row does not show that it was not opened.' }
    @{ Items = @(); Met = @('file opened', 'folder opened', 'new file saved')
       Statement = 'A shortcut in a Recent folder goes by the file''s name alone, so its first time can be that of another file of the name. Of the times between its first and its last, and of those before the last in a Jump List, no record tells, and the number in Noted at least can be too low.' }
    @{ Items = @(); Met = @('new file saved')
       Statement = 'That a file was saved as a new one is inferred, most likely: its shortcut or its Jump List entry holds no time at which the file was created. One saved as new and opened or saved again since has that time, and its row does not say that it was new.' }
)
foreach ($openedStatement in $openedStatements) { $GapStatements += $openedStatement }
