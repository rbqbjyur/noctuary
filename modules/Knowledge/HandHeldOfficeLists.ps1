# SPDX-License-Identifier: 0BSD
# Copyright (C) 2026 by outis
#
# The rows of the tables written by hand for the documents opened, saved, closed
# or trusted in an Office application, by what Office itself keeps
# (modules\Rows\OfficeLists.ps1), put after those of Config.ps1's
# $HandHeldTables; its kinds of record whose Act ties them into one row in
# $ActRecordKinds.
#
# A record of an act in Office shows the broader one of a file opened too, by
# which Windows' own records of the act are on its row. One of an act that shows
# a new file is of the kind ', new file', and its row that of the new file. What
# the records show, and in which words it is said, is the knowledge base's,
# inferred.

# Of: whose zone below its time has. OwnTimePlace: which record of an act its
# row's time is taken of, the lowest first.
$officeRecordKinds = @(
    @{ Name = 'Office File MRU entry'; Table = 'File MRU'; Time = 'EntryTime'; Of = 'Office''s own value'; Action = 'document opened in Office'; Place = 1 }
    @{ Name = 'Office shortcut'; Table = 'shortcuts'; Time = 'Modified'; Of = 'shortcut'; Action = 'document opened in Office'; Place = 2 }
    @{ Name = 'Office shortcut, first time'; Table = 'shortcuts'; Time = 'Created'; Of = 'shortcut'; Action = 'document opened in Office'; Place = 3 }
    @{ Name = 'Office File MRU entry, new file'; Table = 'File MRU'; Time = 'EntryTime'; Of = 'Office''s own value'; Action = 'new file saved'; Place = 3 }
    @{ Name = 'Office shortcut, new file'; Table = 'shortcuts'; Time = 'Modified'; Of = 'shortcut'; Action = 'new file saved'; Place = 4 }
    @{ Name = 'Office shortcut, new file, first time'; Table = 'shortcuts'; Time = 'Created'; Of = 'shortcut'; Action = 'new file saved'; Place = 5 }
    @{ Name = 'Word Reading Locations key'; Table = 'Reading Locations'; Time = 'LastWriteTimestamp'; Of = 'key'; Action = 'document closed in Word'; Place = 1 }
    @{ Name = 'Office TrustRecords value'; Table = 'TrustRecords'; Time = 'EnabledTime'; Of = 'Office''s own value'; Action = 'editing or content enabled'; Place = 1 }
)

# The releases on which each time is known to be UTC, by what it is a time of. Of
# a value that Office itself writes it is known on none of Windows Server.
$officeClients = @(foreach ($release in $ReadableReleases) { if ($release -cnotlike 'Windows Server*') { $release } })
$officeTimeVerdicts = @{
    'Office''s own value' = @(
        @{ Verdict = 'shown'; Releases = @('Windows 7', 'Windows 10 1709') }
        @{ Verdict = 'interpolated'; Releases = @('Windows 8', 'Windows 8.1', 'Windows 10 1507', 'Windows 10 1511', 'Windows 10 1607', 'Windows 10 1703') }
        @{ Verdict = 'extrapolated'; Releases = @(foreach ($release in $officeClients) {
                    if ($release -cnotin 'Windows 7', 'Windows 8', 'Windows 8.1', 'Windows 10 1507', 'Windows 10 1511', 'Windows 10 1607', 'Windows 10 1703', 'Windows 10 1709') { $release } }) }
    )
    'shortcut'            = @(
        @{ Verdict = 'shown'; Releases = @(foreach ($release in $ReadableReleases) { if ($release -cnotin 'Windows 11 25H2', 'Windows 11 26H2') { $release } }) }
        @{ Verdict = 'interpolated'; Releases = @('Windows 11 25H2') }
        @{ Verdict = 'extrapolated'; Releases = @('Windows 11 26H2') }
    )
    # As the last write of any registry key.
    'key'                 = @(
        @{ Verdict = 'shown'; Releases = @('Windows 10 1709') }
        @{ Verdict = 'extrapolated'; Releases = @(foreach ($release in $ReadableReleases) { if ($release -cne 'Windows 10 1709') { $release } }) }
    )
}

# What each fact of RECmd's is used for.
$RecordUses += @(
    @{ Tool = 'RECmd'; Table = 'File MRU'; Columns = @(); UsedFor = 'documents opened or saved in an Office application' }
    @{ Tool = 'RECmd'; Table = 'Place MRU'; Columns = @(); UsedFor = 'the count of its folders, which make no row' }
    @{ Tool = 'RECmd'; Table = 'Reading Locations'; Columns = @(); UsedFor = 'documents closed in Word' }
    @{ Tool = 'RECmd'; Table = 'TrustRecords'; Columns = @(); UsedFor = 'documents whose editing or content was enabled' }
)

$HandHeldTables['ActionKinds'] += @(
    @{ Name = 'document opened in Office'; Label = 'A document was opened or saved in an Office application'; Place = 1060; Grade = 'none'; RestsOn = 'the name of the action' }
    @{ Name = 'document closed in Word'; Label = 'A document was closed in Word'; Place = 1061; Grade = 'none'; RestsOn = 'the name of the action' }
    @{ Name = 'editing or content enabled'; Label = 'Editing or content was enabled for an Office document'; Place = 1062; Grade = 'none'; RestsOn = 'the name of the action' }
)
$HandHeldTables['BroaderActions'] += @(
    @{ Narrower = 'document opened in Office'; Broader = 'file opened'; Grade = 'inferred'; RestsOn = 'the broader action' }
    @{ Narrower = 'document closed in Word'; Broader = 'file opened'; Grade = 'inferred'; RestsOn = 'the broader action' }
)
$HandHeldTables['ActionLevels'] += @(
    @{ Action = 'document opened in Office'; Roles = @(); Criticality = '5 informational'; Grade = 'opinion'; RestsOn = 'knowledge base' }
    @{ Action = 'document closed in Word'; Roles = @(); Criticality = '5 informational'; Grade = 'opinion'; RestsOn = 'knowledge base' }
    @{ Action = 'editing or content enabled'; Roles = @(); Criticality = '4 low'; Grade = 'opinion'; RestsOn = 'knowledge base' }
)

# The values that say most, after those of a file opened: our own choice.
$officeDetailRanks = @{
    ItemPath = 1; ItemVolume = 2; ItemShare = 3; ShareLetter = 4; UnknownProfile = 5; FirstNoted = 6; LastNoted = 7; ItemCreated = 10; ItemModified = 11; ItemSize = 12; ItemMftEntry = 13
    ItemArguments = 14; HostInRecord = 15; OpenedOrSaved = 16; OfficeApplication = 17; OfficeAccountKey = 18; ClosedLocalTime = 19; EnabledState = 20; NameInRecord = 21
}

foreach ($officeKind in $officeRecordKinds) {
    $officeName = $officeKind['Name']
    $officeTool = 'RECmd'
    $officeFields = @('ItemPath', 'UnknownProfile', 'OpenedOrSaved', 'OfficeApplication', 'OfficeAccountKey')
    if ($officeKind['Of'] -ceq 'shortcut') {
        $officeTool = 'LECmd'
        $officeFields = @('ItemPath', 'ItemVolume', 'ItemShare', 'ShareLetter', 'UnknownProfile', 'FirstNoted', 'LastNoted', 'ItemCreated', 'ItemModified', 'ItemSize', 'ItemMftEntry', 'ItemArguments',
            'HostInRecord', 'OpenedOrSaved')
    }
    if ($officeKind['Table'] -ceq 'Reading Locations') { $officeFields = @('ItemPath', 'UnknownProfile', 'ClosedLocalTime') }
    if ($officeKind['Table'] -ceq 'TrustRecords') { $officeFields = @('ItemPath', 'UnknownProfile', 'ItemCreated', 'OfficeApplication', 'EnabledState', 'NameInRecord') }

    $HandHeldTables['OtherRecordKinds'] += @(@{ Name = $officeName; Tool = $officeTool; Table = $officeKind['Table']; Grade = 'none'; RestsOn = 'the record in the tool''s output' })
    $officeTimeFields = @($officeKind['Time'])
    if ($officeTool -ceq 'LECmd') { $officeTimeFields += 'FirstNoted', 'LastNoted' }
    foreach ($officeField in $officeTimeFields) {
        foreach ($officeVerdict in $officeTimeVerdicts[$officeKind['Of']]) {
            $HandHeldTables['TimeFields'] += @(
                @{ RecordKind = $officeName; Field = $officeField; Verdict = $officeVerdict['Verdict']; Releases = $officeVerdict['Releases']; Grade = 'inferred'; RestsOn = 'the zone of the field' }
            )
        }
    }
    $HandHeldTables['FieldRoles'] += @(
        @{ RecordKind = $officeName; Field = 'SID'; Party = 'account'; Form = 'SID'; Side = 'acting'; OtherHostIn = ''; Grade = 'inferred'; RestsOn = 'whom the field names' }
    )
    # The act, and the broader one by which Windows' own records are on its row: a
    # new file's row stands at their time, any other at Office's.
    $officeActions = @($officeKind['Action'])
    if ($officeKind['Action'] -cne 'editing or content enabled') {
        $ActRecordKinds += $officeName
        $officeActions += 'file opened'
    }
    foreach ($officeAction in $officeActions) {
        $officeOwnTime = 0
        if ($officeAction -cin 'document opened in Office', 'document closed in Word') { $officeOwnTime = $officeKind['Place'] }
        $officeSeed = $officeKind['Place']
        if ($officeAction -ceq 'file opened') { $officeSeed = 4 }
        $HandHeldTables['ActionTraces'] += @(
            @{ Action = $officeAction; RecordKind = $officeName; Part = 'foundational'; Side = 'local'; TimeField = $officeKind['Time']; SeedPlace = $officeSeed; OwnTimePlace = $officeOwnTime
               Releases = @(); Grade = 'inferred'; RestsOn = 'the record that shows the action' }
        )
    }
    # An act in Office has the order of a file opened, its broader action.
    $officeRankedFor = $officeActions[-1]
    if ($officeKind['Action'] -ceq 'new file saved') { $officeRankedFor = 'new file saved' }
    foreach ($officeField in $officeFields) {
        $OwnDetailFields += @{ Action = $officeRankedFor; RecordKind = $officeName; Field = $officeField; Rank = $officeDetailRanks[$officeField]; Grade = 'none'; RestsOn = 'our own choice' }
    }
}

# The document as the record says it that knows most of its place: a shortcut has
# the volume's name and type, a value of the registry the path alone.
$officePhrases = @(
    @{ Action = 'document opened in Office'; Text = '{} was opened or saved'; Kinds = @('Office shortcut', 'Office shortcut, first time', 'Recent shortcut', 'Recent shortcut, first time', 'automatic Jump List entry', 'Office File MRU entry') }
    @{ Action = 'document closed in Word'; Text = '{} was closed in Word'; Kinds = @('Recent shortcut', 'Recent shortcut, first time', 'automatic Jump List entry', 'Word Reading Locations key') }
)
foreach ($officePhrase in $officePhrases) {
    $officePlace = 0
    foreach ($officeName in $officePhrase['Kinds']) {
        $officePlace++
        $HandHeldTables['DescriptorPieces'] += @(
            @{ Action = $officePhrase['Action']; Piece = 1; InsteadOfLabel = $true; Text = $officePhrase['Text']; FieldPlace = $officePlace; RecordKind = $officeName
               Field = 'ItemInWords'; NoValue = @(); Grade = 'opinion'; RestsOn = 'the phrase of the action' }
        )
    }
}
$HandHeldTables['DescriptorPieces'] += @(
    @{ Action = 'document opened in Office'; Piece = 2; InsteadOfLabel = $false; Text = ' in {}'; FieldPlace = 1; RecordKind = 'Office File MRU entry'; Field = 'InApplication'; NoValue = @(); Grade = 'opinion'; RestsOn = 'the phrase of the action' }
    @{ Action = 'document opened in Office'; Piece = 2; InsteadOfLabel = $false; Text = ' in {}'; FieldPlace = 2; RecordKind = 'Office shortcut'; Field = 'InApplication'; NoValue = @(); Grade = 'opinion'; RestsOn = 'the phrase of the action' }
    @{ Action = 'document opened in Office'; Piece = 2; InsteadOfLabel = $false; Text = ' in {}'; FieldPlace = 3; RecordKind = 'Office shortcut, first time'; Field = 'InApplication'; NoValue = @(); Grade = 'opinion'; RestsOn = 'the phrase of the action' }
    # A value has one of the three.
    @{ Action = 'editing or content enabled'; Piece = 1; InsteadOfLabel = $true; Text = 'Editing was enabled for {}'; FieldPlace = 1; RecordKind = 'Office TrustRecords value'; Field = 'EditingEnabledFor'; NoValue = @(); Grade = 'opinion'; RestsOn = 'the phrase of the action' }
    @{ Action = 'editing or content enabled'; Piece = 2; InsteadOfLabel = $true; Text = 'Content, such as macros, was enabled for {}'; FieldPlace = 1; RecordKind = 'Office TrustRecords value'; Field = 'ContentEnabledFor'; NoValue = @(); Grade = 'opinion'; RestsOn = 'the phrase of the action' }
    @{ Action = 'editing or content enabled'; Piece = 3; InsteadOfLabel = $true; Text = 'Editing or content was enabled for {}'; FieldPlace = 1; RecordKind = 'Office TrustRecords value'; Field = 'EnabledFor'; NoValue = @(); Grade = 'opinion'; RestsOn = 'the phrase of the action' }
)

$NotDeterminedActions += @(
    @{ Action = 'document opened in Office'; Note = 'the input does not show whose profile holds it'; DecidedBy = 'ADR 0012' }
    @{ Action = 'document closed in Word'; Note = 'the input does not show whose profile holds it'; DecidedBy = 'ADR 0012' }
    @{ Action = 'editing or content enabled'; Note = 'the input does not show whose profile holds it'; DecidedBy = 'ADR 0012' }
)

# What these rows rest on, said once in the overview where there is one.
$GapStatements += @(
    @{ Items = @(); Met = @('document opened in Office')
       Statement = 'A document opened or saved in an Office application is put down to the user whose profile holds its record: whether a person had it opened, or a program that drives the application, is not known. Each list has a document once, at its last such act; which of the two it was is most likely, by when the document was last modified.' }
    @{ Items = @(); Met = @('document closed in Word')
       Statement = 'Of a document Word keeps the last closing alone, and not who or what closed it. That a document has no such row does not show that it was not closed.' }
    @{ Items = @(); Met = @('editing or content enabled')
       Statement = 'That editing or content was enabled for a document shows neither that a macro ran nor that the document has one. That a document has no such row does not show that nothing was enabled for it.' }
)
