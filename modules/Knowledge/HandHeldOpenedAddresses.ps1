# SPDX-License-Identifier: 0BSD
# Copyright (C) 2026 by outis
#
# The rows of the tables written by hand for the pages of Settings, Control
# Panel items, web and app addresses opened, by the same
# (modules\Rows\OpenedAddresses.ps1), put after those of Config.ps1's
# $HandHeldTables; its kinds of record whose Act ties them into one row in
# $ActRecordKinds. That a record shows the opening, its time and the zone of
# that time are inferred by the knowledge base; the phrases, the levels and the
# order of the values in Details are its opinion.

$HandHeldTables['ActionKinds'] += @(
    @{ Name = 'settings page opened'; Label = 'A page of Settings was opened'; Place = 1021; Grade = 'none'; RestsOn = 'the name of the action' }
    @{ Name = 'control panel item opened'; Label = 'A Control Panel item was opened'; Place = 1022; Grade = 'none'; RestsOn = 'the name of the action' }
    @{ Name = 'web address opened'; Label = 'A web address was opened'; Place = 1023; Grade = 'none'; RestsOn = 'the name of the action' }
    @{ Name = 'app address opened'; Label = 'An app''s address was opened'; Place = 1024; Grade = 'none'; RestsOn = 'the name of the action' }
)

# What the records name (Of, in the names of their kinds) and how the Descriptor
# says it, by the field Named. The address that hands a snip back has kinds of
# its own, since it goes into the snip's row: From, the place of their values
# and times, is after those of any other app's address.
$addressesOpened = @(
    @{ Of = 'Settings page'; Action = 'settings page opened'; Text = 'The page of Settings {} was opened'; Named = 'Address'; From = 1 }
    @{ Of = 'Control Panel item'; Action = 'control panel item opened'; Text = 'The Control Panel item {} was opened'; Named = 'Item'; From = 1 }
    @{ Of = 'web address'; Action = 'web address opened'; Text = 'The web address {} was opened'; Named = 'Address'; From = 1 }
    @{ Of = 'app address'; Action = 'app address opened'; Text = 'The app''s address {} was opened'; Named = 'Address'; From = 1 }
    @{ Of = 'snip handed back'; Action = 'app address opened'; Text = 'The app''s address {} was opened'; Named = 'Address'; From = 4 }
)

# A shortcut's modified time is that of the last opening under its name, its
# created time that of the first: a record of each where they are apart, each of
# its own act. A row stands at the shortcut's time. UTC on the releases of each
# verdict; of a list's entry on Windows Server 2016 and 2019 by the document of
# its format alone.
$addressRecords = @(
    @{ Kind = 'Recent shortcut'; Tool = 'LECmd'; Table = 'shortcuts'; TimeField = 'Modified'; Place = 0 }
    @{ Kind = 'Jump List entry'; Tool = 'JLECmd'; Table = 'Jump Lists'; TimeField = 'LastModified'; Place = 2 }
    @{ Kind = 'Recent shortcut, first time'; Tool = 'LECmd'; Table = 'shortcuts'; TimeField = 'Created'; Place = 1 }
)
$addressTimesUtc = @{
    'LECmd' = @{
        shown = @(
            'Windows 7', 'Windows 8', 'Windows 8.1', 'Windows 10 1507', 'Windows 10 1511', 'Windows 10 1607', 'Windows 10 1703', 'Windows 10 1709', 'Windows 10 1803'
            'Windows 10 1809', 'Windows 10 1903', 'Windows 10 1909', 'Windows 10 2004', 'Windows 10 20H2', 'Windows 10 21H1', 'Windows 10 21H2', 'Windows 10 22H2'
            'Windows 11 21H2', 'Windows 11 22H2', 'Windows 11 23H2', 'Windows 11 24H2', 'Windows 11 26H1', 'Windows Server 2008 R2', 'Windows Server 2012'
            'Windows Server 2012 R2', 'Windows Server 2016', 'Windows Server 2019', 'Windows Server 2022', 'Windows Server 2025'
        )
        interpolated = @('Windows 11 25H2')
        extrapolated = @('Windows 11 26H2')
    }
    'JLECmd' = @{
        shown = @(
            'Windows 7', 'Windows 8', 'Windows 8.1', 'Windows 10 1507', 'Windows 10 1511', 'Windows 10 1607', 'Windows 10 1703', 'Windows 10 1709', 'Windows 10 1803'
            'Windows 10 1809', 'Windows 11 22H2', 'Windows Server 2016', 'Windows Server 2019', 'Windows Server 2022'
        )
        interpolated = @(
            'Windows 10 1903', 'Windows 10 1909', 'Windows 10 2004', 'Windows 10 20H2', 'Windows 10 21H1', 'Windows 10 21H2', 'Windows 10 22H2', 'Windows 11 21H2'
            'Windows Server 2008 R2', 'Windows Server 2012', 'Windows Server 2012 R2'
        )
        extrapolated = @('Windows 11 23H2', 'Windows 11 24H2', 'Windows 11 25H2', 'Windows 11 26H1', 'Windows 11 26H2', 'Windows Server 2025')
    }
}

foreach ($opened in $addressesOpened) {
    foreach ($made in $addressRecords) {
        $kind = $made['Kind'] + ', ' + $opened['Of']
        $place = $opened['From'] + $made['Place']
        $ActRecordKinds += $kind
        $HandHeldTables['OtherRecordKinds'] += @{ Name = $kind; Tool = $made['Tool']; Table = $made['Table']; Grade = 'none'; RestsOn = 'the record in the tool''s output' }
        foreach ($verdict in 'shown', 'interpolated', 'extrapolated') {
            $HandHeldTables['TimeFields'] += @{ RecordKind = $kind; Field = $made['TimeField']; Verdict = $verdict; Releases = $addressTimesUtc[$made['Tool']][$verdict]
                Grade = 'inferred'; RestsOn = 'the zone of the field' }
        }
        $HandHeldTables['ActionTraces'] += @{ Action = $opened['Action']; RecordKind = $kind; Part = 'foundational'; Side = 'local'; TimeField = $made['TimeField']
            SeedPlace = $place; OwnTimePlace = $place; Releases = @(); Grade = 'inferred'; RestsOn = 'the record that shows the action' }
        $HandHeldTables['FieldRoles'] += @{ RecordKind = $kind; Field = 'SID'; Party = 'account'; Form = 'SID'; Side = 'acting'; OtherHostIn = ''; Grade = 'inferred'; RestsOn = 'whom the field names' }
        $HandHeldTables['DescriptorPieces'] += @{ Action = $opened['Action']; Piece = 1; InsteadOfLabel = $true; Text = $opened['Text']; FieldPlace = $place; RecordKind = $kind
            Field = $opened['Named']; NoValue = @(); Grade = 'opinion'; RestsOn = 'the phrase of the action' }
        # The knowledge base puts the profile second: Account gives whose it is.
        $HandHeldTables['DetailFields'] += @(
            @{ Action = $opened['Action']; RecordKind = $kind; Field = 'Address'; Rank = 1; Grade = 'opinion'; RestsOn = 'the order of the values that matter' }
            @{ Action = $opened['Action']; RecordKind = $kind; Field = 'AppId'; Rank = 3; Grade = 'opinion'; RestsOn = 'the order of the values that matter' }
            @{ Action = $opened['Action']; RecordKind = $kind; Field = 'InteractionCount'; Rank = 4; Grade = 'opinion'; RestsOn = 'the order of the values that matter' }
        )
        $OwnDetailFields += @(
            @{ Action = $opened['Action']; RecordKind = $kind; Field = 'SearchedFor'; Rank = 90; Grade = 'none'; RestsOn = 'our own choice' }
            @{ Action = $opened['Action']; RecordKind = $kind; Field = 'FirstOpened'; Rank = 91; Grade = 'none'; RestsOn = 'our own choice' }
            @{ Action = $opened['Action']; RecordKind = $kind; Field = 'LastOpened'; Rank = 92; Grade = 'none'; RestsOn = 'our own choice' }
        )
    }
}

foreach ($kind in $HandHeldTables['ActionKinds']) {
    if ($addressesOpened.Action -cnotcontains $kind['Name']) { continue }
    $HandHeldTables['ActionLevels'] += @{ Action = $kind['Name']; Roles = @(); Criticality = '5 informational'; Grade = 'opinion'; RestsOn = 'knowledge base' }
    # That whoever was active then asked for it, no record shows.
    $NotDeterminedActions += @{ Action = $kind['Name']; Note = 'the input does not show whose profile holds it'; DecidedBy = 'ADR 0012' }
}

# The Xbox Game Bar's check of its list of games and its tips at a game's start.
# Two of its addresses alone: another can be an opening of the overlay itself.
$HandHeldTables['NoiseRules'] += @{
    Name = 'the Game Bar''s own addresses'; Kinds = @('Recent shortcut, app address', 'Recent shortcut, first time, app address', 'Jump List entry, app address')
    Roles = @(); Releases = @(); Actions = @('app address opened')
    Clauses = @(
        @(, @{ Field = 'Address'; Test = 'starts-with'; Values = @('ms-gamingoverlay://kglcheck/', 'ms-gamingoverlay://startuptips/') }),
        # A shortcut names no list.
        @(@{ Field = 'AppId'; Test = 'equals'; Values = @('dd7c3b1adb1c168b') }, @{ Field = 'AppId'; Test = 'not-exists'; Values = @() }))
    Words = 'ms-gamingoverlay://kglcheck/ or ms-gamingoverlay://startuptips/ opened, by the Game Bar''s own Jump List or a Recent shortcut'
    Caveat = 'that the two are the overlay''s own housekeeping in ordinary use is inferred by the knowledge base; the record does not show who opened the address, and startuptips can name the program that was started'
    Grade = 'inferred'; RestsOn = 'knowledge base'
}
