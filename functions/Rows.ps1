# SPDX-License-Identifier: 0BSD
# Copyright (C) 2026 by outis
#
# Functions of noctuary, read by noctuary.ps1; not a script to run.

# Stage 2 turns the event records the reader hands on into the timeline's
# rows: event records, then occurrences (one action's records), then rows.
# The forms every step shares are the classes src\KeptRecord.cs,
# src\Occurrence.cs, src\Row.cs and src\RowMatch.cs, made here and nowhere else,
# but for an event's kept record (src\EventRecordKinds.cs);
# each class gives its fields, their types and the piece that writes each. A
# step writes its own fields alone. In PowerShell each reads and is written as
# a hashtable is (src\FieldsByName.cs).

# Every empty list a step gives a record or a row is one of these two objects.
# A step replaces a list, never changes one in place.
$NoStrings = [string[]]@()
$NoObjects = [object[]]@()

function New-KeptRecord {
    # One record as stage 2 keeps it, made once from the reader's
    # (New-ToolRecord), which is then let go; an event's is made in the same form
    # by src\EventRecordKinds.cs. All by 2-row-values/reading bar the last three.
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '',
        Justification = 'Makes an object in memory; changes nothing outside it.')]
    param(
        [int]$Id, [string[]]$Kinds, [System.Collections.Generic.Dictionary[string, object]]$Fields,
        $Time = $null, [string]$TimeText = '', [string]$TimeField = 'TimeCreated', [string]$TimeLabel = 'EvtxECmd TimeCreated',
        [int]$EventId = -1, [long]$RecordNumber = -1,
        [hashtable]$File, [string]$SourceKey = '', [string]$OutputFile = '', [long]$Line, [string]$Recovered = '', [string]$Placement = '',
        [string]$Caveat = '', [bool]$Unasked = $false
    )
    if ($null -eq $Fields) { $Fields = New-Object 'System.Collections.Generic.Dictionary[string, object]' }
    # A loose file is taken to be the examined host's own.
    $installation = 'current'
    if ($null -ne $File -and $File['Installation'] -ceq 'previous') { $installation = 'previous' }
    $record = $CompiledHelperTypes['KeptRecord']::new()
    $record['Id'] = $Id
    $record['Kinds'] = $Kinds
    $record['Fields'] = $Fields
    $record['Time'] = $Time
    $record['TimeText'] = $TimeText
    $record['TimeField'] = $TimeField
    $record['TimeLabel'] = $TimeLabel
    $record['EventId'] = $EventId
    $record['RecordNumber'] = $RecordNumber
    $record['File'] = $File
    $record['SourceKey'] = $SourceKey
    $record['Installation'] = $installation
    $record['OutputFile'] = $OutputFile
    $record['Line'] = $Line
    $record['Recovered'] = $Recovered
    $record['Caveat'] = $Caveat
    $record['Unasked'] = $Unasked
    $record['Placement'] = $Placement
    return $record
}

function New-Row {
    # One row of the timeline. The three given are never empty.
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '',
        Justification = 'Makes an object in memory; changes nothing outside it.')]
    param([string[]]$Actions, [object[]]$Records, [object[]]$Traces)
    $row = $CompiledHelperTypes['Row']::new()
    $row['Actions'] = $Actions
    $row['Records'] = $Records
    $row['Traces'] = $Traces
    return $row
}

function New-Match {
    # What a row says of one indicator, case indicator or condition over
    # several actions that it met.
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '',
        Justification = 'Makes an object in memory; changes nothing outside it.')]
    param([string]$Name, [string]$Indicator, [string]$Behaviour, [string]$Criticality, [string[]]$Techniques = @(), [bool]$OfLaunch = $false)
    $match = $CompiledHelperTypes['RowMatch']::new()
    $match['Name'] = $Name
    $match['Indicator'] = $Indicator
    $match['Behaviour'] = $Behaviour
    $match['Criticality'] = $Criticality
    $match['Techniques'] = $Techniques
    $match['OfLaunch'] = $OfLaunch
    return $match
}

function New-EmptyHostClock {
    # The host's clock with nothing read of it: one stretch, no boot known.
    # New-HostClock (2-joins/clock) starts from it. A place is a time's ticks
    # less the clock's steps before it, so that order and distance are those
    # of time passed.
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '',
        Justification = 'Makes a hashtable in memory; changes nothing outside it.')]
    param()
    $map = New-Object 'System.Collections.Generic.List[object]'
    $map.Add(@{ From = [long]0; To = [DateTime]::MaxValue.Ticks; Shift = [long]0 })
    return @{
        Map             = $map              # List[object] of @{ From; To; Shift }, long: each stretch between two steps in record
                                            # order, both ends in, in the clock's own ticks; a time's place is its ticks less Shift
        SpanStarts      = [long[]]@()       # long[]: the places boot spans 1, 2, ... begin at, ascending
        LogStart        = [long]-1          # long: the smallest place the System log reaches (New-HostClock), -1 with no System log
        Several         = New-Object 'System.Collections.Generic.Dictionary[int, long[]]' # a record's Id to every place of its
                                            # TimeCreated, ascending, where the clock was set back over it; no key for one place
        Settled         = New-Object 'System.Collections.Generic.Dictionary[int, long]' # a record's Id to the one place its
                                            # log's order leaves it, where its time alone has several (Limit-WrittenPlace)
        Splits          = New-Object 'System.Collections.Generic.Dictionary[string, long[]]' # each kind of action a rule's
                                            # NotAcross names to the places it was shown at, ascending; empty where at none
        UtcFields       = New-Object 'System.Collections.Generic.HashSet[string]' # Get-UtcField's, which it was made with
        WrittenKnownUtc = $false            # bool: whether TimeCreated is held in UTC on the host's release
        StepsRead       = $false            # bool: whether the clock's steps were taken out
        Statement       = ''                # string: the overview's line on that; never '' from New-HostClock
    }
}

function New-LogonSession {
    # One logon session, src\LogonSession.cs, as 2-logon-sessions/sessions
    # begins it.
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '',
        Justification = 'Makes an object in memory; changes nothing outside it.')]
    param([string]$LogonId, [int]$BootSpan)
    $session = $CompiledHelperTypes['LogonSession']::new()
    $session['LogonId'] = $LogonId
    $session['BootSpan'] = $BootSpan
    return $session
}

function New-HostSpan {
    # An active window or a running period. By 2-active-windows/windows.
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '',
        Justification = 'Makes a hashtable in memory; changes nothing outside it.')]
    param([ValidateSet('active window', 'running period')][string]$Kind)
    return @{
        Name         = ''        # string: 'W1' on for an active window, once numbered; '' for a running period
        Kind         = $Kind     # string: 'active window' or 'running period'
        Account      = ''        # string: its logon session's; '' for a running period
        Session      = $null     # hashtable or $null: its logon session; $null for a running period
        StartTicks   = [long]-1  # long: the places it runs between, both ends in; once made never -1
        EndTicks     = [long]-1
        Start        = $null     # @{ Time; KnownUtc; Label } (Get-RecordTime's form): the time of the action at that end;
        End          = $null     # $null where no action is there, and the span runs from or to the input's own end
        StartBecause = ''        # string: 'logon', 'logoff' or a word of $WindowEdges' Because; '' where nothing shows it
        EndBecause   = ''
        StartKnown   = $false    # bool: whether the end is recorded; where not, its row gets a caveat
        EndKnown     = $false
        EndNotTold   = $false    # bool: whether its logon session may have ended before the host's stop, or the input's end, that closed it
        StartOutside = $false    # bool: whether StartRecord, or EndRecord, is outside the date window
        EndOutside   = $false
        StartRecord  = $null     # hashtable or $null: the event record behind Start, the one its time is of; $null where Start is
        EndRecord    = $null
        LogonRow     = $null     # hashtable or $null: its logon session's
    }
}

function Group-TableRow {
    # A table's rows by the text of one field, in the table's order: the form
    # in which a function called once a row or a record takes a table, so
    # that it never walks one. Dictionary[string, List[object]], ordinal; a
    # value no row has is no key. Pure.
    param([object[]]$Rows, [string]$Field)
    $groups = [System.Collections.Generic.Dictionary[string, System.Collections.Generic.List[object]]]::new()
    foreach ($row in $Rows) {
        $key = [string]$row[$Field]
        if (-not $groups.ContainsKey($key)) { $groups[$key] = [System.Collections.Generic.List[object]]::new() }
        $groups[$key].Add($row)
    }
    return $groups
}

function Get-RowValue {
    # Each distinct value a row holds of one field of one kind of record: a
    # List[object] of @{ Value; Record; Via }, the row's own records first
    # (Via ''), then those of the cross-references that bring the field.
    # Empty where none holds it; a field written empty gives ''. Values that
    # differ in case are two. Pure. ::new(), since New-Object is over a
    # hundred times slower and this runs several times a row.
    param([hashtable]$Row, [string]$RecordKind, [string]$Field)
    $values = [System.Collections.Generic.List[object]]::new()
    $seen = [System.Collections.Generic.HashSet[string]]::new()
    foreach ($record in $Row['Records']) {
        if ($record['Kinds'] -cnotcontains $RecordKind -or -not $record['Fields'].ContainsKey($Field)) { continue }
        foreach ($value in $record['Fields'][$Field]) {
            if ($seen.Add($value)) { $values.Add(@{ Value = $value; Record = $record; Via = '' }) }
        }
    }
    foreach ($reference in $Row['CrossReferences']) {
        $record = $reference['Record']
        if ($reference['Brings'] -cnotcontains $Field) { continue }
        if ($record['Kinds'] -cnotcontains $RecordKind -or -not $record['Fields'].ContainsKey($Field)) { continue }
        foreach ($value in $record['Fields'][$Field]) {
            if ($seen.Add($value)) { $values.Add(@{ Value = $value; Record = $record; Via = $reference['Via'] }) }
        }
    }
    return ,$values
}

function Test-RowFieldLeftOut {
    # Whether the row has a record of the kind, of its own, and none of them
    # holds the field: the event left it out. $false for a field written
    # empty, and where the row has no such record. Pure.
    param([hashtable]$Row, [string]$RecordKind, [string]$Field)
    $ofKind = $false
    foreach ($record in $Row['Records']) {
        if ($record['Kinds'] -cnotcontains $RecordKind) { continue }
        if ($record['Fields'].ContainsKey($Field)) { return $false }
        $ofKind = $true
    }
    return $ofKind
}

function Add-RowCaveat {
    # Puts one caveat on a row, once: the one way Caveats is written.
    param([hashtable]$Row, [string]$Caveat)
    if ($Row['Caveats'] -cnotcontains $Caveat) { $Row['Caveats'] = [string[]]($Row['Caveats'] + $Caveat) }
}

function Test-TableReference {
    # Whether the tables of stages 2 and 3 hold together: every name one
    # takes from another is defined there, and no row says what a step could
    # only answer by silently tying or dating nothing. -Tables: each table's
    # name to its value, all in their shapes (Assert-TableShape). A
    # List[object] of problems, each naming the table, the row and the name,
    # of stage 3's tables the table and the name, of what a filter leaves out
    # the tool and its table (Get-RecordUseGap); empty where all hold. Names
    # compare with their case. Pure.
    param([hashtable]$Tables)
    $problems = New-Object 'System.Collections.Generic.List[object]'

    # No two rows of one table alike in these fields.
    $uniqueFields = @(
        @('EventsToRead', 'EventId'), @('RecordKinds', 'Name'), @('OtherRecordKinds', 'Name'), @('EventLogs', 'Log'), @('EventLogs', 'File'),
        @('ActionKinds', 'Name'), @('ActionKinds', 'Place'),
        @('BroaderActions', 'Narrower', 'Broader'), @('ActionTraces', 'Action', 'RecordKind'), @('JoinRules', 'Name'),
        @('WrittenAt', 'Action', 'RecordKind'), @('EitherActionRecords', 'RecordKind'), @('RecordParts', 'RecordKind'), @('CrossReferences', 'Name'), @('TakenInRules', 'Name'), @('TimeFields', 'RecordKind', 'Field', 'Verdict'),
        @('IdentifierValues', 'Identifier', 'Value'), @('SpecialValues', 'RecordKind', 'Field', 'Value'),
        @('DescriptorPieces', 'Action', 'Piece', 'FieldPlace'), @('GroupConditions', 'Name'),
        @('OwnDescriptorPieces', 'Action', 'Piece', 'FieldPlace'), @('OwnDetailOrder', 'Action', 'RecordKind'), @('DataParts', 'RecordKind'),
        @('ClockFields', 'RecordKind'), @('ValueMeanings', 'RecordKind', 'Field', 'Value'), @('MessageReferences', 'RecordKind', 'Field'), @('MessageTexts', 'Number')
    )
    foreach ($unique in $uniqueFields) {
        $tableName = $unique[0]
        $seen = New-Object 'System.Collections.Generic.HashSet[string]'
        $rowNumber = 0
        foreach ($row in $Tables[$tableName]) {
            $rowNumber++
            $values = @(foreach ($field in $unique[1..($unique.Count - 1)]) { $row[$field] })
            if (-not $seen.Add($values -join "`n")) {
                $problems.Add(('table {0} row {1}: a second row of {2}' -f $tableName, $rowNumber, ($values -join ', ')))
            }
        }
    }

    # The names each table defines.
    $defined = @{}
    foreach ($what in @('record kind', 'own record kind', 'event log', 'kind of action', 'event ID', 'identifier', 'release', 'trace', 'time field')) {
        $defined[$what] = New-Object 'System.Collections.Generic.HashSet[string]'
    }
    foreach ($row in $Tables['RecordKinds']) { $null = $defined['record kind'].Add($row['Name']) }
    foreach ($row in $Tables['EventLogs']) { $null = $defined['event log'].Add($row['Log']) }
    foreach ($row in $Tables['ActionKinds']) { $null = $defined['kind of action'].Add($row['Name']) }
    foreach ($row in $Tables['EventsToRead']) { $null = $defined['event ID'].Add([string]$row['EventId']) }
    foreach ($row in $Tables['IdentifierValues']) { $null = $defined['identifier'].Add($row['Identifier']) }
    foreach ($row in $Tables['ActionTraces']) { $null = $defined['trace'].Add($row['Action'] + '|' + $row['RecordKind']) }
    foreach ($row in $Tables['TimeFields']) { $null = $defined['time field'].Add($row['RecordKind'] + '|' + $row['Field']) }
    foreach ($release in $Tables['ReadableReleases']) { $null = $defined['release'].Add($release) }

    # Each event has one kind of its own, the one with no test.
    $testedKinds = New-Object 'System.Collections.Generic.HashSet[string]'
    foreach ($row in $Tables['RecordKindTests']) { $null = $testedKinds.Add($row['RecordKind']) }
    $ownKinds = New-Object 'System.Collections.Generic.Dictionary[string, string]'
    $ownKindOf = New-Object 'System.Collections.Generic.Dictionary[string, string]'
    $rowNumber = 0
    foreach ($row in $Tables['RecordKinds']) {
        $rowNumber++
        $eventName = '{0} {1}' -f $row['Provider'], $row['EventId']
        if ($row['Provider'] -ceq '') { $problems.Add(('table RecordKinds row {0}: ''{1}'' has no provider' -f $rowNumber, $row['Name'])) }
        if ($testedKinds.Contains($row['Name'])) { continue }
        if ($ownKinds.ContainsKey($eventName)) {
            $problems.Add(('table RecordKinds row {0}: ''{1}'' and ''{2}'' are both {3} with no test' -f $rowNumber, $ownKinds[$eventName], $row['Name'], $eventName))
        } else {
            $ownKinds[$eventName] = $row['Name']
            $null = $defined['own record kind'].Add($row['Name'])
        }
    }
    $rowNumber = 0
    foreach ($row in $Tables['RecordKinds']) {
        $rowNumber++
        $eventName = '{0} {1}' -f $row['Provider'], $row['EventId']
        if ($ownKinds.ContainsKey($eventName)) {
            $ownKindOf[$row['Name']] = $ownKinds[$eventName]
        } else {
            $problems.Add(('table RecordKinds row {0}: no kind of {1} without a test' -f $rowNumber, $eventName))
        }
    }

    # A kind of record that is no event's is its own, whatever its tests.
    $rowNumber = 0
    foreach ($row in $Tables['OtherRecordKinds']) {
        $rowNumber++
        if (-not $defined['record kind'].Add($row['Name']) -and $ownKindOf.ContainsKey($row['Name'])) {
            $problems.Add(('table OtherRecordKinds row {0}: ''{1}'' is an event''s kind of record too' -f $rowNumber, $row['Name']))
            continue
        }
        $null = $defined['own record kind'].Add($row['Name'])
        $ownKindOf[$row['Name']] = $row['Name']
    }

    # Table, field, what the field names, and whether '' (no name) is allowed.
    $references = @(
        @('RecordKinds', 'EventId', 'event ID', $false), @('RecordKinds', 'Logs', 'event log', $false),
        @('RecordKindTests', 'RecordKind', 'record kind', $false),
        @('BroaderActions', 'Narrower', 'kind of action', $false), @('BroaderActions', 'Broader', 'kind of action', $false),
        @('ActionTraces', 'Action', 'kind of action', $false), @('ActionTraces', 'RecordKind', 'record kind', $false),
        @('ActionTraces', 'Releases', 'release', $false),
        @('JoinRules', 'Action', 'kind of action', $false), @('JoinRules', 'NotAcross', 'kind of action', $true),
        @('JoinRules', 'LeftKind', 'record kind', $false), @('JoinRules', 'RightKind', 'record kind', $false),
        @('JoinRules', 'Identifier', 'identifier', $true), @('JoinRules', 'ShownOn', 'release', $false),
        @('WrittenAt', 'LaterAction', 'kind of action', $false),
        @('EitherActionRecords', 'RecordKind', 'record kind', $false), @('EitherActionRecords', 'Actions', 'kind of action', $false),
        @('EitherActionRecords', 'Otherwise', 'kind of action', $false),
        @('RecordParts', 'RecordKind', 'record kind', $false),
        @('CrossReferences', 'LeftKind', 'record kind', $false), @('CrossReferences', 'RightKind', 'record kind', $false),
        @('CrossReferences', 'Identifier', 'identifier', $true), @('CrossReferences', 'NotAcross', 'kind of action', $true),
        @('TakenInRules', 'Action', 'kind of action', $false), @('TakenInRules', 'RightAction', 'kind of action', $false),
        @('TakenInRules', 'LeftKind', 'record kind', $false), @('TakenInRules', 'RightKind', 'record kind', $false),
        @('TakenInRules', 'FirstOf', 'record kind', $false), @('TakenInRules', 'Between', 'record kind', $false), @('TakenInRules', 'Identifier', 'identifier', $true), @('TakenInRules', 'Releases', 'release', $false),
        @('TimeFields', 'Releases', 'release', $false),
        @('FieldRoles', 'RecordKind', 'record kind', $false), @('SpecialValues', 'RecordKind', 'record kind', $false),
        @('AttributionFields', 'Action', 'kind of action', $false), @('AttributionFields', 'RecordKind', 'record kind', $false),
        @('NotDeterminedActions', 'Action', 'kind of action', $false),
        @('WindowEdges', 'Action', 'kind of action', $false), @('WindowEdges', 'LogonIdKind', 'record kind', $true),
        @('GroupConditions', 'Action', 'kind of action', $false), @('GroupConditions', 'RecordKind', 'record kind', $false),
        @('DescriptorPieces', 'Action', 'kind of action', $false), @('DescriptorPieces', 'RecordKind', 'record kind', $false),
        @('DetailFields', 'Action', 'kind of action', $false), @('DetailFields', 'RecordKind', 'record kind', $false),
        @('OwnDetailFields', 'Action', 'kind of action', $false), @('OwnDetailFields', 'RecordKind', 'record kind', $false),
        @('OwnDescriptorPieces', 'Action', 'kind of action', $false), @('OwnDescriptorPieces', 'RecordKind', 'record kind', $false),
        @('OwnDetailOrder', 'Action', 'kind of action', $false), @('OwnDetailOrder', 'RecordKind', 'record kind', $false),
        @('DataParts', 'RecordKind', 'own record kind', $false), @('ClockFields', 'RecordKind', 'own record kind', $false),
        @('ValueMeanings', 'RecordKind', 'record kind', $false), @('MessageReferences', 'RecordKind', 'record kind', $false),
        @('AttemptRuns', 'Action', 'kind of action', $false), @('AttemptRuns', 'RecordKind', 'record kind', $false), @('AttemptRuns', 'EndedBy', 'record kind', $false),
        @('AttemptRuns', 'Anonymous', 'record kind', $false),
        @('AttemptLabels', 'Action', 'kind of action', $false),
        @('OpenValueLabels', 'RecordKind', 'record kind', $false), @('OpenValueLabels', 'NotBeside', 'record kind', $false)
    )
    foreach ($reference in $references) {
        $tableName, $field, $what, $emptyAllowed = $reference
        $rowNumber = 0
        foreach ($row in $Tables[$tableName]) {
            $rowNumber++
            foreach ($name in $row[$field]) {
                if ($emptyAllowed -and $name -ceq '') { continue }
                if (-not $defined[$what].Contains([string]$name)) {
                    $problems.Add(('table {0} row {1} field {2}: no {3} ''{4}'' is defined' -f $tableName, $rowNumber, $field, $what, $name))
                }
            }
        }
    }

    # Each event has a log it is written to, and each log an event: a log
    # left out of $EventLogs would be a log not read, with nothing to say so.
    $logsNamed = New-Object 'System.Collections.Generic.HashSet[string]'
    $rowNumber = 0
    foreach ($row in $Tables['RecordKinds']) {
        $rowNumber++
        if (-not $row['Logs']) { $problems.Add(('table RecordKinds row {0}: ''{1}'' has no log' -f $rowNumber, $row['Name'])) }
        foreach ($log in $row['Logs']) { $null = $logsNamed.Add($log) }
    }
    foreach ($row in $Tables['EventLogs']) {
        if (-not $logsNamed.Contains($row['Log'])) { $problems.Add(('table EventLogs: no event of ''{0}'' is read' -f $row['Log'])) }
    }

    # A time a table compares or dates by has its zone, or 'not held', in
    # $TimeFields: under the event's own kind, TimeCreated under ''.
    $timeReferences = @(
        @('ActionTraces', 'RecordKind', 'TimeField', $true),
        @('JoinRules', 'LeftKind', 'LeftTime', $false), @('JoinRules', 'RightKind', 'RightTime', $false),
        @('JoinRules', 'LeftKind', 'BeforeLeftField', $true),
        @('CrossReferences', 'LeftKind', 'LeftTime', $false), @('CrossReferences', 'RightKind', 'RightTime', $false),
        @('CrossReferences', 'LeftKind', 'BeforeLeftField', $true),
        @('TakenInRules', 'LeftKind', 'LeftTime', $false), @('TakenInRules', 'RightKind', 'RightTime', $false)
    )
    foreach ($reference in $timeReferences) {
        $tableName, $kindField, $field, $emptyAllowed = $reference
        $rowNumber = 0
        foreach ($row in $Tables[$tableName]) {
            $rowNumber++
            $name = $row[$field]
            if ($emptyAllowed -and $name -ceq '') { continue }
            $ownKind = ''
            # A kind not defined is named above.
            if ($name -cne 'TimeCreated' -and -not $ownKindOf.TryGetValue($row[$kindField], [ref]$ownKind)) { continue }
            if (-not $defined['time field'].Contains($ownKind + '|' + $name)) {
                $problems.Add(('table {0} row {1} field {2}: no time field ''{3}'' of ''{4}'' is defined' -f $tableName, $rowNumber, $field, $name, $ownKind))
            }
        }
    }
    $rowNumber = 0
    foreach ($row in $Tables['TimeFields']) {
        $rowNumber++
        $kindHolds = $defined['own record kind'].Contains($row['RecordKind'])
        if ($row['Field'] -ceq 'TimeCreated') { $kindHolds = $row['RecordKind'] -ceq '' }
        if (-not $kindHolds) {
            $problems.Add(('table TimeFields row {0} field RecordKind: ''{1}'' is not the own kind of {2}''s event' -f $rowNumber, $row['RecordKind'], $row['Field']))
        }
        if (($row['Verdict'] -ceq 'not held') -ne ($row['Releases'].Count -eq 0)) {
            $problems.Add(('table TimeFields row {0} field Releases: releases go with every verdict but ''not held''' -f $rowNumber))
        }
    }

    # What each row says must agree in itself.
    $rowNumber = 0
    foreach ($row in $Tables['RecordKindTests']) {
        $rowNumber++
        if (($row['Test'] -clike 'is-*' -or $row['Test'] -ceq 'not-exists') -ne ($row['Values'].Count -eq 0)) {
            $problems.Add(('table RecordKindTests row {0} field Values: ''{1}'' has the wrong number of values' -f $rowNumber, $row['Test']))
        }
        if ($row['Test'] -cin 'equals-field', 'not-equals-field' -and $row['Values'].Count -gt 1) {
            $problems.Add(('table RecordKindTests row {0} field Values: ''{1}'' names one field' -f $rowNumber, $row['Test']))
        }
    }
    foreach ($tableName in @('JoinRules', 'CrossReferences', 'TakenInRules')) {
        $rowNumber = 0
        foreach ($row in $Tables[$tableName]) {
            $rowNumber++
            $where = 'table {0} row {1} (''{2}'')' -f $tableName, $rowNumber, $row['Name']
            # A tie with no stated window groups nothing, bar one by an identifier.
            if ($row['WindowSeconds'] -lt 0 -and ($row['WindowSeconds'] -ne -1 -or $row['Basis'] -cne 'identifier')) {
                $problems.Add(('{0} field WindowSeconds: no window is stated' -f $where))
            }
            $noFields = ([int]($row['LeftField'] -ceq '')) + ([int]($row['RightField'] -ceq ''))
            $comparesNone = $row['Compare'] -ceq 'none'
            if ($comparesNone -ne ($row['Basis'] -ceq 'time') -or $noFields -ne $(if ($comparesNone) { 2 } else { 0 })) {
                $problems.Add(('{0}: Basis ''{1}'', Compare ''{2}'' and its two fields do not go together' -f $where, $row['Basis'], $row['Compare']))
            }
            if ($tableName -ceq 'TakenInRules') {
                if (@('equal', 'none', 'number', 'account name', 'hex, any case', 'leading GUID') -cnotcontains $row['Compare']) {
                    $problems.Add(('{0} field Compare: ''{1}'' is no way to compare' -f $where, $row['Compare']))
                }
                if ($row['Between'].Count -ne 0 -and ($row['Between'].Count -ne 2 -or $row['Basis'] -cne 'time')) {
                    $problems.Add(('{0} field Between: two kinds of record, of a rule by time, or none' -f $where))
                }
                if (($row['First'] -ceq '') -ne ($row['FirstOf'].Count -eq 0)) { $problems.Add(('{0}: First and FirstOf go together' -f $where)) }
                if (($row['ProgramField'] -ceq '') -ne ($row['WindowsPrograms'].Count -eq 0)) { $problems.Add(('{0}: WindowsPrograms and ProgramField go together' -f $where)) }
                foreach ($pair in $row['AlsoEqual']) {
                    if ($pair -cnotmatch '\A[^=]+=[^=]+=(equal|number|account name|program path)\z') {
                        $problems.Add(('{0} field AlsoEqual: ''{1}'' is not two fields and how they compare' -f $where, $pair))
                    }
                }
                foreach ($pair in $row['NotDiffering']) {
                    if ($pair -cnotmatch '\A[^=]+=[^=]+\z') { $problems.Add(('{0} field NotDiffering: ''{1}'' is not two fields' -f $where, $pair)) }
                }
            }
            if ($tableName -cne 'JoinRules') { continue }
            $sameAccount = $row['SameAccount']
            if ($sameAccount.Count -ne 0 -and $sameAccount.Count -ne 4) {
                $problems.Add(('{0} field SameAccount: a kind of record and a field expected for each side' -f $where))
            } elseif ($sameAccount.Count -eq 4) {
                foreach ($kind in @($sameAccount[0], $sameAccount[2])) {
                    if (-not $defined['record kind'].Contains($kind)) { $problems.Add(('{0} field SameAccount: no record kind ''{1}'' is defined' -f $where, $kind)) }
                }
            }
            foreach ($kind in @($row['LeftKind'], $row['RightKind'])) {
                if (-not $defined['trace'].Contains($row['Action'] + '|' + $kind)) {
                    $problems.Add(('{0}: ''{1}'' has no trace of ''{2}''' -f $where, $row['Action'], $kind))
                }
            }
        }
    }
    $writtenLater = @(foreach ($row in $Tables['WrittenAt']) { $row['Action'] })
    $rowNumber = 0
    foreach ($row in $Tables['WrittenAt']) {
        $rowNumber++
        if (-not $defined['trace'].Contains($row['Action'] + '|' + $row['RecordKind'])) {
            $problems.Add(('table WrittenAt row {0}: ''{1}'' has no trace of ''{2}''' -f $rowNumber, $row['Action'], $row['RecordKind']))
        }
        if ($writtenLater -ccontains $row['LaterAction']) {
            $problems.Add(('table WrittenAt row {0} field LaterAction: ''{1}'' is itself written later' -f $rowNumber, $row['LaterAction']))
        }
    }
    # A field that names another host is one with such a role itself, on the
    # row's kind of record or the event's own, which every such record is too.
    $hostFields = New-Object 'System.Collections.Generic.HashSet[string]'
    foreach ($row in $Tables['FieldRoles']) {
        if ($row['Party'] -ceq 'host') { $null = $hostFields.Add($row['RecordKind'] + '|' + $row['Field']) }
    }
    $partyForms = @{ host = @('name', 'address', 'port', 'address and port'); account = @('name', 'qualified name', 'domain', 'SID', 'logon ID') }
    $partySides = @{ host = @('source', 'destination'); account = @('acting', 'acted-on', 'runs-as', 'linked') }
    $rowNumber = 0
    foreach ($row in $Tables['FieldRoles']) {
        $rowNumber++
        $ownKind = ''
        $null = $ownKindOf.TryGetValue($row['RecordKind'], [ref]$ownKind)
        if ($row['OtherHostIn'] -cne '' -and -not $hostFields.Contains($row['RecordKind'] + '|' + $row['OtherHostIn']) -and
            -not $hostFields.Contains($ownKind + '|' + $row['OtherHostIn'])) {
            $problems.Add(('table FieldRoles row {0} field OtherHostIn: ''{1}'' of ''{2}'' names no host' -f $rowNumber, $row['OtherHostIn'], $row['RecordKind']))
        }
        if ($partyForms[$row['Party']] -cnotcontains $row['Form'] -or $partySides[$row['Party']] -cnotcontains $row['Side']) {
            $problems.Add(('table FieldRoles row {0}: no {1} has the form ''{2}'' and the side ''{3}''' -f $rowNumber, $row['Party'], $row['Form'], $row['Side']))
        }
    }
    $rowNumber = 0
    foreach ($row in $Tables['WindowEdges']) {
        $rowNumber++
        $named = ([int]($row['LogonIdKind'] -cne '')) + ([int]($row['LogonIdField'] -cne ''))
        if ($named -ne $(if ($row['Reaches'] -ceq 'logon session') { 2 } else { 0 })) {
            $problems.Add(('table WindowEdges row {0}: a logon ID goes with ''logon session'' and with nothing else' -f $rowNumber))
        }
    }
    foreach ($tableName in 'DescriptorPieces', 'OwnDescriptorPieces') {
        $pieceTexts = New-Object 'System.Collections.Generic.Dictionary[string, string]'
        $rowNumber = 0
        foreach ($row in $Tables[$tableName]) {
            $rowNumber++
            # A phrase of our own can be the same whatever the record holds.
            $places = ($row['Text'].Length - $row['Text'].Replace('{}', '').Length) / 2
            $allowed = 'one {}'
            if ($tableName -ceq 'OwnDescriptorPieces') { $allowed = 'one {} or none' }
            if ($places -gt 1 -or ($places -eq 0 -and $allowed -ceq 'one {}')) {
                $problems.Add(('table {0} row {1} field Text: {2} expected in ''{3}''' -f $tableName, $rowNumber, $allowed, $row['Text']))
            }
            $piece = '{0}, piece {1}' -f $row['Action'], $row['Piece']
            $said = '{0}|{1}' -f $row['InsteadOfLabel'], $row['Text']
            if (-not $pieceTexts.ContainsKey($piece)) { $pieceTexts[$piece] = $said }
            if ($pieceTexts[$piece] -cne $said) {
                $problems.Add(('table {0} row {1}: {2} has two texts' -f $tableName, $rowNumber, $piece))
            }
        }
    }

    # Stage 3: 3-evaluator/forms. What each table defines, once each: the
    # table, its field, and what its names are.
    foreach ($defines in @(
            @('Indicators', 'Indicator', 'indicator'), @('DetectionRules', 'Rule', 'detection rule'), @('RuleSets', 'Set', 'rule set'),
            @('Techniques', 'Technique', 'technique'), @('Tactics', 'Tactic', 'tactic'), @('TieStrengths', 'Strength', 'strength'),
            @('NoiseRules', 'Name', 'noise rule'), @('GapStatements', 'Items', 'gap with a statement')
        )) {
        $tableName, $field, $what = $defines
        $defined[$what] = New-Object 'System.Collections.Generic.HashSet[string]'
        foreach ($row in $Tables[$tableName]) {
            foreach ($name in $row[$field]) {
                if (-not $defined[$what].Add($name)) { $problems.Add(('table {0}: ''{1}'' is given twice' -f $tableName, $name)) }
            }
        }
    }
    foreach ($what in 'level', 'role', 'knowledge gap', 'condition of the run') { $defined[$what] = New-Object 'System.Collections.Generic.HashSet[string]' }
    foreach ($level in $Tables['CriticalityLevels']) { $null = $defined['level'].Add($level) }
    foreach ($role in $Tables['HostRoleWords']) { $null = $defined['role'].Add($role) }
    foreach ($word in $Tables['GapConditionWords']) { $null = $defined['condition of the run'].Add($word) }
    foreach ($row in $Tables['KnowledgeGaps']) { $null = $defined['knowledge gap'].Add($row['Item']) }
    $defined['kind of record'] = $defined['record kind']
    $metBy = 'kind of record, kind of action or condition of the run'
    $defined[$metBy] = New-Object 'System.Collections.Generic.HashSet[string]'
    foreach ($name in @($defined['kind of record']) + @($defined['kind of action']) + $Tables['GapConditionWords']) { $null = $defined[$metBy].Add($name) }

    # Table, field, what the field names, and the one word that names nothing.
    # A name not defined is said once a table.
    foreach ($reference in @(
            @('IndicatorTests', 'Indicator', 'indicator', $null), @('ProgramNames', 'Indicator', 'indicator', $null),
            @('IndicatorsLeftOut', 'Indicator', 'indicator', $null), @('KnownNormalCases', 'Indicator', 'indicator', $null),
            @('Indicators', 'Rule', 'detection rule', ''), @('DetectionRules', 'Set', 'rule set', $null),
            @('TechniqueTies', 'Technique', 'technique', $null), @('GroupConditions', 'Techniques', 'technique', $null),
            @('TechniqueTies', 'Serves', 'tactic', 'none'), @('Techniques', 'Tactics', 'tactic', $null),
            @('TechniqueTies', 'Strength', 'strength', $null),
            @('Indicators', 'AlsoOn', 'kind of action', $null), @('Indicators', 'Criticality', 'level', $null), @('GroupConditions', 'Criticality', 'level', $null), @('ActionLevels', 'Criticality', 'level', $null),
            @('TechniqueTies', 'Roles', 'role', $null), @('ActionLevels', 'Roles', 'role', $null), @('TakenInRules', 'Roles', 'role', $null),
            @('HostRoleTests', 'Roles', 'role', $null), @('NoiseRules', 'Roles', 'role', $null), @('NoiseRules', 'Releases', 'release', $null),
            @('HostRoleTests', 'Releases', 'release', $null),
            @('ActionLevels', 'Action', 'kind of action', $null), @('NoiseRules', 'Actions', 'kind of action', $null),
            @('IndicatorTests', 'Kinds', 'kind of record', $null), @('ProgramFields', 'RecordKind', 'kind of record', $null),
            @('KnownNormalCases', 'Kinds', 'kind of record', $null),
            @('SharedFieldNames', 'RecordKind', 'kind of record', $null), @('HexadecimalFields', 'RecordKind', 'kind of record', $null),
            @('EmptyMeansNotRecorded', 'RecordKind', 'kind of record', $null), @('HeaderFields', 'RecordKind', 'kind of record', $null),
            @('NoiseRules', 'Kinds', 'kind of record', $null), @('NoiseContext', 'Rule', 'noise rule', $null), @('NoiseContext', 'RecordKind', 'kind of record', ''),
            @('GapStatements', 'Items', 'knowledge gap', $null), @('GapStatements', 'Met', $metBy, $null),
            @('GapConditionValues', 'Word', 'condition of the run', $null), @('GapConditionValues', 'RecordKind', 'kind of record', $null)
        )) {
        $tableName, $field, $what, $nothing = $reference
        $said = New-Object 'System.Collections.Generic.HashSet[string]'
        foreach ($row in $Tables[$tableName]) {
            foreach ($name in $row[$field]) {
                if ($defined[$what].Contains($name) -or $name -ceq $nothing) { continue }
                if ($said.Add($name)) { $problems.Add(('table {0}: no {1} ''{2}''' -f $tableName, $what, $name)) }
            }
        }
    }
    # The kinds of record each indicator is tested on: no tie could hold on
    # another.
    $testedOn = New-Object 'System.Collections.Generic.HashSet[string]'
    foreach ($row in $Tables['IndicatorTests']) { foreach ($kind in $row['Kinds']) { $null = $testedOn.Add($row['Indicator'] + "`n" + $kind) } }
    foreach ($row in $Tables['TechniqueTies']) {
        $what = 'kind of record'
        if ($row['Of'] -ceq 'indicator') {
            $what = 'indicator'
            if ($row['Roles'].Count -gt 0) { $problems.Add(('table TechniqueTies: a role for the indicator ''{0}''' -f $row['Subject'])) }
            if (($row['Clauses'].Count -gt 0) -ne ($row['Kinds'].Count -gt 0)) {
                $problems.Add(('table TechniqueTies: Clauses without Kinds, or Kinds without Clauses, for the indicator ''{0}''' -f $row['Subject']))
            } else {
                foreach ($kind in $row['Kinds']) {
                    if (-not $testedOn.Contains($row['Subject'] + "`n" + $kind)) { $problems.Add(('table TechniqueTies: the indicator ''{0}'' is not tested on ''{1}''' -f $row['Subject'], $kind)) }
                }
            }
        }
        if (-not $defined[$what].Contains($row['Subject'])) { $problems.Add(('table TechniqueTies: no {0} ''{1}''' -f $what, $row['Subject'])) }
    }
    # An action has one level a role; a row with no role is of every one.
    $rated = New-Object 'System.Collections.Generic.HashSet[string]'
    foreach ($row in $Tables['ActionLevels']) {
        $roles = $row['Roles']
        if ($roles.Count -eq 0) { $roles = $Tables['HostRoleWords'] }
        foreach ($role in $roles) {
            if (-not $rated.Add($row['Action'] + "`n" + $role)) {
                $problems.Add(('table ActionLevels: two levels for ''{0}'' on a {1}' -f $row['Action'], $role))
                break
            }
        }
    }
    foreach ($row in $Tables['NoiseRules']) {
        if ($row['Grade'] -cin @('inferred', 'opinion') -and $row['Caveat'] -ceq '') { $problems.Add(('table NoiseRules: no caveat for ''{0}''' -f $row['Name'])) }
    }
    foreach ($row in $Tables['NoiseContext']) {
        # Which of Field, RecordKind and RecordField each word of Needs reads.
        $given = @($row['Field'], $row['RecordKind'], $row['RecordField'] | ForEach-Object { [int]($_ -cne '') }) -join ''
        $read = @{ 'a record beside' = @('010', '111'); 'the usual value' = @('110'); 'a dropped logon' = @('100'); 'the service''s own file' = @('100')
            'its place in the Windows folder' = @('100', '110'); 'a task of a clean install' = @('110') }
        if ($read[$row['Needs']] -cnotcontains $given) {
            $problems.Add(('table NoiseContext: ''{0}'' of ''{1}'': a Field, a RecordKind or a RecordField missing, or given where it says nothing' -f $row['Needs'], $row['Rule']))
        }
    }

    # That a table is whole: each line came with the piece that landed it.
    # Stage 3: 3-indicators-table. Every one of $Indicators has a row in
    # $IndicatorTests or $ProgramNames, or in $IndicatorsLeftOut.
    $testedIndicators = New-Object 'System.Collections.Generic.HashSet[string]'
    foreach ($tableName in 'IndicatorTests', 'ProgramNames', 'IndicatorsLeftOut') {
        foreach ($row in $Tables[$tableName]) { $null = $testedIndicators.Add($row['Indicator']) }
    }
    foreach ($row in $Tables['Indicators']) {
        if (-not $testedIndicators.Contains($row['Indicator'])) { $problems.Add(('table IndicatorTests: no test for ''{0}''' -f $row['Indicator'])) }
    }
    # Stage 3: 3-noise-table. Every one of $ActionKinds has a row in
    # $ActionLevels.
    $levelledActions = New-Object 'System.Collections.Generic.HashSet[string]'
    foreach ($row in $Tables['ActionLevels']) { $null = $levelledActions.Add($row['Action']) }
    foreach ($row in $Tables['ActionKinds']) {
        if (-not $levelledActions.Contains($row['Name'])) { $problems.Add(('table ActionLevels: no level for ''{0}''' -f $row['Name'])) }
    }
    # Stage 3: 5-overview/gaps. Every item of $KnowledgeGaps is in a row of
    # $GapStatements.
    foreach ($row in $Tables['KnowledgeGaps']) {
        if (-not $defined['gap with a statement'].Contains($row['Item'])) {
            $problems.Add(('table GapStatements: no statement for the knowledge gap ''{0}''' -f $row['Item']))
        }
    }
    # What is done with what the tools wrote, against the filters that let it
    # through.
    foreach ($gap in (Get-RecordUseGap -Uses $Tables['RecordUses'] -CsvForms $Tables['ToolCsvForms'] -BatchEntries $Tables['HiveBatchEntries'])) { $problems.Add($gap) }
    return ,$problems
}

function Get-RecordUseGap {
    # What -Uses ($RecordUses) names and noctuary's own filters leave out: a
    # table no row of -CsvForms ($ToolCsvForms) reads, or a fact no entry of
    # -BatchEntries ($HiveBatchEntries) asks RECmd for; and a column that a
    # form of its table does not keep. One text a gap, in the order of -Uses.
    # Names compare with their case. Pure.
    param([object[]]$Uses, [object[]]$CsvForms, [object[]]$BatchEntries)
    foreach ($use in $Uses) {
        $what = '{0} {1}' -f $use['Tool'], $use['Table']
        if ($use['Tool'] -ceq 'RECmd') {
            $filters = @($BatchEntries | Where-Object { $_['Fact'] -ceq $use['Table'] })
            $columns = @()   # RECmd's JSON is read whole
        } else {
            $filters = @($CsvForms | Where-Object { $_['Tool'] -ceq $use['Tool'] -and $_['Table'] -ceq $use['Table'] })
            $columns = $use['Columns']
        }
        if ($filters.Count -eq 0) {
            '{0}: used for {1}, and no filter lets it through' -f $what, $use['UsedFor']
            continue
        }
        foreach ($column in $columns) {
            if (@($filters | Where-Object { $_['Keep'] -cnotcontains $column }).Count -gt 0) {
                '{0}: column {1} used for {2}, and not kept' -f $what, $column, $use['UsedFor']
            }
        }
    }
}

function Assert-TableReference {
    # Throws, naming every problem, unless the tables of stages 2 and 3 hold
    # together (Test-TableReference). Called once their shapes have been
    # checked, the rules file's by the project's tests (Assert-TableShape).
    $problems = Test-TableReference -Tables @{
        EventsToRead = $EventsToRead; ReadableReleases = $ReadableReleases
        RecordKinds = $RecordKinds; OtherRecordKinds = $OtherRecordKinds; RecordKindTests = $RecordKindTests; EventLogs = $EventLogs; TimeFields = $TimeFields
        IdentifierValues = $IdentifierValues; ActionTraces = $ActionTraces; JoinRules = $JoinRules; WrittenAt = $WrittenAt
        EitherActionRecords = $EitherActionRecords; RecordParts = $RecordParts
        ActionKinds = $ActionKinds; BroaderActions = $BroaderActions; CrossReferences = $CrossReferences; TakenInRules = $TakenInRules
        FieldRoles = $FieldRoles; SpecialValues = $SpecialValues; AttributionFields = $AttributionFields; NotDeterminedActions = $NotDeterminedActions
        WindowEdges = $WindowEdges; GroupConditions = $GroupConditions
        DescriptorPieces = $DescriptorPieces; DetailFields = $DetailFields; OwnDetailFields = $OwnDetailFields
        OwnDescriptorPieces = $OwnDescriptorPieces; OwnDetailOrder = $OwnDetailOrder; DataParts = $DataParts; ClockFields = $ClockFields
        ValueMeanings = $ValueMeanings; MessageReferences = $MessageReferences; MessageTexts = $MessageTexts
        AttemptRuns = $AttemptRuns; AttemptLabels = $AttemptLabels; OpenValueLabels = $OpenValueLabels
        # Stage 3: 3-evaluator/forms
        CriticalityLevels = $CriticalityLevels; HostRoleWords = $HostRoleWords; KnowledgeGaps = $KnowledgeGaps
        Indicators = $Indicators; IndicatorTests = $IndicatorTests; ProgramNames = $ProgramNames; IndicatorsLeftOut = $IndicatorsLeftOut
        DetectionRules = $DetectionRules; RuleSets = $RuleSets
        ProgramFields = $ProgramFields; SharedFieldNames = $SharedFieldNames; HexadecimalFields = $HexadecimalFields
        KnownNormalCases = $KnownNormalCases; EmptyMeansNotRecorded = $EmptyMeansNotRecorded; HeaderFields = $HeaderFields
        TechniqueTies = $TechniqueTies; Techniques = $Techniques; Tactics = $Tactics; TieStrengths = $TieStrengths
        ActionLevels = $ActionLevels; HostRoleTests = $HostRoleTests; NoiseRules = $NoiseRules; NoiseContext = $NoiseContext; GapStatements = $GapStatements
        GapConditionWords = $GapConditionWords; GapConditionValues = $GapConditionValues
        # Change t-csv
        RecordUses = $RecordUses; ToolCsvForms = $ToolCsvForms; HiveBatchEntries = $HiveBatchEntries
    }
    if ($problems.Count -gt 0) {
        throw ("the tables do not hold together:`n" + ($problems.ToArray() -join "`n"))
    }
}

# Stage 2: 2-row-values/reading

function New-PayloadSerializer {
    # What parses the text of a payload, one for a run: an object's members as
    # a Dictionary[string, object], an array as an object[] or an ArrayList.
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '',
        Justification = 'Makes an object in memory; changes nothing outside it.')]
    param()
    Add-Type -AssemblyName System.Web.Extensions
    return New-Object System.Web.Script.Serialization.JavaScriptSerializer
}

function Add-DataPart {
    # The values a record's one unnamed text holds, each put with its fields
    # under a name of its own; the text stays, and where no value of it is left
    # without a name the record has the field DataAllNamed too, with no value:
    # Details leaves that text out. -Parts: a row of $DataParts. Nothing is
    # added where the text does not parse whole, where it does so in two ways,
    # or where the record has a field of such a name.
    param($Fields, [hashtable]$Parts)
    if (-not $Fields.ContainsKey('Data') -or $Fields['Data'] -isnot [string]) { return }
    $text = $Fields['Data']
    $found = [System.Collections.Generic.List[object]]::new() # @(name, value)
    $isAllNamed = $true
    if ($Parts['Names'].Count -gt 0) {
        $from = [System.Collections.Generic.List[int]]::new()
        foreach ($name in $Parts['Names']) {
            $pair = "`t" + $name + '='
            $at = $text.IndexOf($pair, [System.StringComparison]::Ordinal)
            if ($at -lt 0 -or $text.IndexOf($pair, $at + 1, [System.StringComparison]::Ordinal) -ge 0) { return }
            if ($from.Count -gt 0 -and $at -lt $from[$from.Count - 1]) { return }
            $from.Add($at)
        }
        $breaks = [char[]]"`r`n"
        for ($i = 0; $i -lt $from.Count; $i++) {
            # A value's own line breaks at its end cannot be told from those the
            # text puts between its pairs: neither is kept.
            $end = $text.Length
            if ($i + 1 -lt $from.Count) { $end = $from[$i + 1] }
            $start = $from[$i] + $Parts['Names'][$i].Length + 2
            $found.Add(@($Parts['Names'][$i], $text.Substring($start, $end - $start).TrimEnd($breaks)))
        }
        $ahead = $text.Substring(0, $from[0])
        if ($Parts['After'] -cne '') {
            # What stands before the pairs says where the last one's value ends.
            if (-not $ahead.EndsWith(', ', [System.StringComparison]::Ordinal)) { return }
            $value = $ahead.Substring(0, $ahead.Length - 2).TrimEnd($breaks)
            $last = $found[$found.Count - 1]
            if (-not $last[1].StartsWith($value, [System.StringComparison]::Ordinal)) { return }
            $rest = $last[1].Substring($value.Length).TrimStart($breaks)
            if (-not $rest.StartsWith(', ', [System.StringComparison]::Ordinal)) { return }
            $last[1] = $value
            $found.Add(@($Parts['After'], $rest.Substring(2)))
        } elseif (-not [string]::Equals($ahead, ($found[0][1] + ', ' + $found[1][1] + ', '), [StringComparison]::Ordinal)) { return }
    } else {
        # Read from either end, a text of one meaning gives the same values; the
        # first form that does so is the text's.
        $options = [System.Text.RegularExpressions.RegexOptions]'CultureInvariant, Singleline'
        $limit = [TimeSpan]::FromMilliseconds($PatternTimeLimit)
        foreach ($pattern in $Parts['Patterns']) {
            $found.Clear()
            try {
                $match = [regex]::Match($text, $pattern, $options, $limit)
                if (-not $match.Success) { continue }
                $other = [regex]::Match($text, $pattern, ($options -bor [System.Text.RegularExpressions.RegexOptions]::RightToLeft), $limit)
            } catch [System.Text.RegularExpressions.RegexMatchTimeoutException] { continue }
            $isAllNamed = -not $match.Groups['Rest'].Success
            $isOneWay = $true
            foreach ($name in [regex]::new($pattern).GetGroupNames()) {
                if ($name -ceq '0' -or $name -ceq 'Rest') { continue }
                if (-not $match.Groups[$name].Success -and -not $other.Groups[$name].Success) { continue }
                if (-not [string]::Equals($match.Groups[$name].Value, $other.Groups[$name].Value, [StringComparison]::Ordinal)) { $isOneWay = $false; break }
                $found.Add(@($name, $match.Groups[$name].Value))
            }
            if ($isOneWay) { break }
            $found.Clear()
        }
        if ($found.Count -eq 0) { return }
    }
    foreach ($pair in $found) { if ($Fields.ContainsKey($pair[0])) { return } }
    foreach ($pair in $found) { $Fields[$pair[0]] = $pair[1] }
    if ($isAllNamed) { $Fields['DataAllNamed'] = '' }
}

function Add-HangKind {
    # The kinds of a hang (Application Hang 1002) from its record's Binary, as
    # the values of HangType: UTF-16 text, a null character after each and one
    # more at the end (the knowledge base's, inferred). The first is the
    # record's own HangType, which one of Windows 10 1507 to 1803 lacks. Binary
    # then says no more and goes; one of another form, or whose first kind is
    # not the record's, stays, and HangType as it was.
    param($Fields)
    if (-not $Fields.ContainsKey('Binary')) { return }
    $bytes = ConvertFrom-HexText ([string]$Fields['Binary'])
    if ($null -eq $bytes) { return }
    # Refused, not replaced, where the bytes are no UTF-16.
    try { $text = [System.Text.UnicodeEncoding]::new($false, $false, $true).GetString($bytes) } catch [System.Text.DecoderFallbackException] { return }
    if ($text -cnotmatch '\A(?:\P{Cc}+\0)+\0\z') { return }
    $kinds = $text.Substring(0, $text.Length - 2).Split([char]0)
    if ($Fields.ContainsKey('HangType') -and -not [string]::Equals($Fields['HangType'], $kinds[0], [StringComparison]::Ordinal)) { return }
    $Fields['HangType'] = $kinds
    $null = $Fields.Remove('Binary')
}

function Set-FailedActionName {
    # The task's name and the action's name of an action that failed (Task
    # Scheduler 202), each in its own field: Windows Server 2012 R2 writes the
    # two in each other's (the knowledge base's). A task's name begins with \,
    # the root of the tasks' folders; where not exactly one of the two does,
    # both stay as they were.
    param($Fields)
    if (-not $Fields.ContainsKey('TaskName') -or -not $Fields.ContainsKey('ActionName')) { return }
    $task = [string]$Fields['TaskName']
    $action = [string]$Fields['ActionName']
    if ($task.StartsWith('\', [StringComparison]::Ordinal) -or -not $action.StartsWith('\', [StringComparison]::Ordinal)) { return }
    $Fields['TaskName'] = $action
    $Fields['ActionName'] = $task
}

function Add-ClockStep {
    # By how much and which way a record says the host's clock was set, as its
    # field ClockStep; none where either time cannot be read. -ClockField: a
    # row of $ClockFields. The two are of one record and one zone, so their
    # difference holds whatever that zone is.
    param([hashtable]$Record, [hashtable]$ClockField)
    $noUtcFields = [System.Collections.Generic.HashSet[string]]::new()
    $times = foreach ($field in $ClockField['Before'], $ClockField['After']) {
        if (-not $Record['Fields'].ContainsKey($field)) { return }
        $read = Get-RecordTime -Record $Record -RecordKind $ClockField['RecordKind'] -Field $field -UtcFields $noUtcFields
        if ($null -eq $read['Time']) { return }
        $read['Time']
    }
    $ticks = $times[1].Ticks - $times[0].Ticks
    if ($ticks -eq 0) { $text = 'clock not moved' }
    else {
        $text = $(if ($ticks -gt 0) { 'set forward by ' } else { 'set back by ' })
        $size = [TimeSpan]::FromTicks([Math]::Abs($ticks))
        if ($size.Days -gt 0) { $text += '{0} {1} ' -f $size.Days, $(if ($size.Days -eq 1) { 'day' } else { 'days' }) }
        if ($size.Ticks -lt [TimeSpan]::TicksPerMillisecond) { $text += 'less than 1 ms' }
        else { $text += $size.ToString('hh\:mm\:ss\.fff', [System.Globalization.CultureInfo]::InvariantCulture) }
    }
    $Record['Fields']['ClockStep'] = $text
}

function New-KindIndex {
    # The kinds of event record by their event, as src\KindIndex.cs gives a
    # record its kinds: those of $RecordKinds, each with its rows of
    # $RecordKindTests (src\FieldTest.cs). Pure.
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '',
        Justification = 'Makes an object in memory; changes nothing outside it.')]
    param([object[]]$RecordKinds, [object[]]$RecordKindTests)
    $testsByKind = Group-TableRow -Rows $RecordKindTests -Field 'RecordKind'
    $index = $CompiledHelperTypes['KindIndex']::new()
    foreach ($row in $RecordKinds) {
        $tests = $NoObjects
        if ($testsByKind.ContainsKey($row['Name'])) {
            $tests = @(foreach ($test in $testsByKind[$row['Name']]) {
                    $CompiledHelperTypes['FieldTest']::new($test['Field'], $test['Test'], [string[]]$test['Values'], $test['AnyCase'])
                })
        }
        $index.Add($row['Provider'], $row['EventId'], $row['Name'], $tests)
    }
    return $index
}

function Get-HostKindTest {
    # The rows of $RecordKindTests (-Tests) for a host whose Windows folder is
    # -WindowsFolder, '' where not known (ConvertTo-HostTest). Pure.
    param([object[]]$Tests, [string]$WindowsFolder)
    return , [object[]]@(foreach ($test in $Tests) { ConvertTo-HostTest -Test $test -WindowsFolder $WindowsFolder })
}

function ConvertTo-IpAddress {
    # The address a text writes, or $null where it writes none: what .NET
    # takes as one and that holds a ':' or three '.', so that 1234 is none. An
    # IPv4 address written as IPv6 (::ffff:127.0.0.1) is given as the IPv4
    # one, so that it is a loopback or multicast address where that one is.
    param([string]$Text)
    $address = $null
    if (-not ($Text.Contains(':') -or $Text.Split('.').Length -eq 4)) { return $null }
    if (-not [System.Net.IPAddress]::TryParse($Text, [ref]$address)) { return $null }
    if ($address.IsIPv4MappedToIPv6) { return $address.MapToIPv4() }
    return $address
}

function Test-FieldCondition {
    # Whether a record's field meets one test of $RecordKindTests. A field the
    # record left out meets not-exists and fails every other test; a repeated
    # field's every text has to meet it. Texts compare by their characters:
    # exactly, or with -AnyCase a capital and its small letter alike.
    # equals-field and not-equals-field compare with the text of another field
    # of the record, the one -Values names, and both fail where the record left
    # that out or has it more than once. An event record is given its kinds by
    # the same rule in src\FieldTest.cs. Pure.
    param($Fields, [string]$Field, [string]$Test, [string[]]$Values, [bool]$AnyCase)
    $comparison = if ($AnyCase) { [System.StringComparison]::OrdinalIgnoreCase } else { [System.StringComparison]::Ordinal }
    if ($Test -ceq 'not-exists') { return -not $Fields.ContainsKey($Field) }
    if (-not $Fields.ContainsKey($Field)) { return $false }
    $comparedWith = $Values
    if ($Test -cin 'equals-field', 'not-equals-field') {
        if (-not $Fields.ContainsKey($Values[0]) -or $Fields[$Values[0]] -isnot [string]) { return $false }
        $comparedWith = [string[]]@($Fields[$Values[0]])
    }
    foreach ($text in $Fields[$Field]) {
        if ($Test -clike 'is-*') {
            $address = ConvertTo-IpAddress -Text $text
        } else {
            $found = $false
            foreach ($value in $comparedWith) {
                $found = $found -or $(switch ($Test) {
                    { $_ -in 'starts-with', 'not-starts-with' } { $text.StartsWith($value, $comparison) }
                    'ends-with' { $text.EndsWith($value, $comparison) }
                    'contains' { $text.IndexOf($value, $comparison) -ge 0 }
                    # equals, equals-field, not-equals-field, in, not-in. Not -eq, which passes over some characters.
                    default { [string]::Equals($text, $value, $comparison) }
                })
            }
        }
        $met = switch -CaseSensitive ($Test) {
            'is-address' { $null -ne $address }
            'is-not-address' { $null -eq $address }
            'is-not-loopback' { $null -ne $address -and -not [System.Net.IPAddress]::IsLoopback($address) }
            'is-not-multicast' {
                # IPv4's multicast addresses are 224.0.0.0 to 239.255.255.255.
                $null -ne $address -and -not ($address.IsIPv6Multicast -or ($address.AddressFamily -eq 'InterNetwork' -and
                        $address.GetAddressBytes()[0] -ge 224 -and $address.GetAddressBytes()[0] -le 239))
            }
            { $_ -cin 'not-in', 'not-equals-field', 'not-starts-with' } { -not $found }
            default { $found } # equals, equals-field, in, starts-with, ends-with, contains
        }
        if (-not $met) { return $false }
    }
    return $true
}

function Test-HeldOnRelease {
    # Whether what is held on these releases is held on the host's: it is one
    # of them, or, the host's release not determined (''), every release a run
    # can read is.
    param([string[]]$Releases, [string]$Release, [string[]]$ReadableReleases)
    if ($Release -cne '') { return ($Releases -ccontains $Release) }
    foreach ($readable in $ReadableReleases) {
        if ($Releases -cnotcontains $readable) { return $false }
    }
    return $true
}

function Get-ReadableReleaseName {
    # The name in $ReadableReleases of a host's release (Get-HostReleaseFact's
    # Data, or $null), without its edition; '' where none is it. Pure.
    param($Release)
    $found = ''
    if ($null -eq $Release) { return $found }
    $product = $Release['Product'] + ' '
    foreach ($name in $ReadableReleases) {
        $start = $name + ' '
        # 'Windows 10 1709' is the product's 'Windows 10 ' and the release.
        if ($null -ne $Release['Release'] -and $name.EndsWith(' ' + $Release['Release'], [System.StringComparison]::Ordinal)) {
            $start = $name.Substring(0, $name.Length - $Release['Release'].Length)
        }
        # 'Windows Server 2012' starts the product of a 2012 R2 too.
        if ($name.Length -gt $found.Length -and $product.StartsWith($start, [System.StringComparison]::Ordinal)) { $found = $name }
    }
    return $found
}
function Get-UtcField {
    # The times known to be UTC on the host's release: a HashSet of
    # '<own kind>|<field>', '|TimeCreated' for that one. A field's rows of
    # $TimeFields name its releases together; a 'not held' one names none.
    # Pure.
    param([object[]]$TimeFields, [string]$Release, [string[]]$ReadableReleases)
    $releasesByField = New-Object 'System.Collections.Generic.Dictionary[string, System.Collections.Generic.List[string]]'
    foreach ($row in $TimeFields) {
        if ($row['Verdict'] -ceq 'not held') { continue }
        $key = $row['RecordKind'] + '|' + $row['Field']
        if (-not $releasesByField.ContainsKey($key)) { $releasesByField[$key] = New-Object 'System.Collections.Generic.List[string]' }
        $releasesByField[$key].AddRange([string[]]$row['Releases'])
    }
    $utcFields = New-Object 'System.Collections.Generic.HashSet[string]'
    foreach ($field in $releasesByField.GetEnumerator()) {
        if (Test-HeldOnRelease -Releases $field.Value.ToArray() -Release $Release -ReadableReleases $ReadableReleases) {
            $null = $utcFields.Add($field.Key)
        }
    }
    return ,$utcFields
}

function Get-HeldTrace {
    # The rows of $ActionTraces that stand on the host: those held on every
    # release (no Releases), and those held on the host's; those of a host that
    # is no domain controller only where its release or its role tells that it
    # is none. -HostRoles: every role it may have. Pure.
    param([object[]]$Traces, [string]$Release, [string[]]$ReadableReleases, [string[]]$HostRoles = @())
    $isNoController = (Test-ClientRelease -Release $Release) -or ($HostRoles.Count -gt 0 -and $HostRoles -cnotcontains 'domain controller')
    $held = New-Object 'System.Collections.Generic.List[object]'
    foreach ($trace in $Traces) {
        if ($trace['Side'] -ceq 'no domain controller' -and -not $isNoController) { continue }
        if ($trace['Releases'].Count -eq 0 -or
            (Test-HeldOnRelease -Releases $trace['Releases'] -Release $Release -ReadableReleases $ReadableReleases)) {
            $held.Add($trace)
        }
    }
    return ,$held
}

function Get-RecordTime {
    # One time of a record as @{ Time; KnownUtc; Label }: its own (TimeField),
    # or a field of its payload under its event's own kind (-RecordKind). Time is
    # $null where the field is left out, repeated, or in none of the four
    # forms, and of kind Utc only where -UtcFields holds it: the text never
    # decides the zone, a Z in it included. The steps in C# read a time by the
    # same rule: src\RecordTime.cs, the forms src\PayloadTime.cs. Pure.
    param([hashtable]$Record, [string]$RecordKind, [string]$Field, $UtcFields)
    if ($Field -ceq $Record['TimeField']) {
        # TimeCreated is held for every event at once.
        $key = '|TimeCreated'
        if ($Field -cne 'TimeCreated') { $key = $RecordKind + '|' + $Field }
        $label = $Record['TimeLabel']
        $time = $Record['Time']
    } else {
        $key = $RecordKind + '|' + $Field
        $label = 'EvtxECmd Payload ' + $Field
        $time = $null
        $text = $Record['Fields'][$Field]
        # As EvtxECmd renders a time (run, 2026.11.0), then two the event holds
        # as text and the tool writes as held: Defender's Detection Time (the
        # records read; whether always so is an open question) and Sysmon's
        # UtcTime (seen in --fj output of 2026.10.2).
        $forms = [string[]]@('yyyy-MM-dd HH:mm:ss.fffffff', "yyyy-MM-dd'T'HH:mm:ss.fff'Z'", 'yyyy-MM-dd HH:mm:ss.fff')
        # An unclean stop's Binary, 64 bytes: a Windows SYSTEMTIME in the
        # host's local time, then the same moment in UTC, the one taken.
        if ($text -is [string] -and $text -match '\A[0-9A-F]{2}(?:-[0-9A-F]{2}){63}\z') {
            $bytes = $text.Split('-')
            # Year, month, day of the week, day, hour, minute, second and
            # millisecond, the low byte of each first.
            $parts = @(foreach ($i in 16, 18, 20, 22, 24, 26, 28, 30) { [Convert]::ToInt32($bytes[$i + 1] + $bytes[$i], 16) })
            $text = '{0:d4}-{1:d2}-{3:d2} {4:d2}:{5:d2}:{6:d2}.{7:d3}' -f $parts
        }
        $parsed = [DateTime]::MinValue
        if ($text -is [string] -and [DateTime]::TryParseExact($text, $forms, [System.Globalization.CultureInfo]::InvariantCulture,
                [System.Globalization.DateTimeStyles]::None, [ref]$parsed)) { $time = $parsed }
    }
    $knownUtc = $null -ne $time -and $UtcFields.Contains($key)
    if ($null -ne $time) {
        if ($knownUtc) { $time = [DateTime]::SpecifyKind($time, [DateTimeKind]::Utc) }
        else { $time = [DateTime]::SpecifyKind($time, [DateTimeKind]::Unspecified) }
    }
    return @{ Time = $time; KnownUtc = $knownUtc; Label = $label }
}

function Get-RecordPlacement {
    # Where a record falls against the date window, by the time a row made
    # from it alone is sorted by (ADR 0004): the TimeField of its foundational
    # trace, a narrower kind's before its event's own; its own time where there
    # is none, or the field gives no time. One that shows a period is placed by
    # the whole of it. '' with no date window. -Traces:
    # the held traces by RecordKind. An event record is placed by the same rule
    # in src\EventRecordKinds.cs. Pure.
    param([hashtable]$Record, $Traces, $UtcFields, [hashtable]$DateWindow)
    if ($null -eq $DateWindow) { return '' }
    if ($null -ne $Record['PeriodEnd']) {
        return Get-PeriodPlacement -Start $Record['PeriodStart'] -End $Record['PeriodEnd'] -KnownUtc $Record['PeriodKnownUtc'] -DateWindow $DateWindow
    }
    $field = $Record['TimeField']
    foreach ($kind in $Record['Kinds']) {
        if (-not $Traces.ContainsKey($kind)) { continue }
        foreach ($trace in $Traces[$kind]) {
            if ($trace['Part'] -ceq 'foundational' -and $trace['TimeField'] -cne '') { $field = $trace['TimeField'] }
        }
    }
    $time = Get-RecordTime -Record $Record -RecordKind $Record['Kinds'][0] -Field $field -UtcFields $UtcFields
    if ($null -eq $time['Time'] -and $field -cne $Record['TimeField']) {
        $time = Get-RecordTime -Record $Record -RecordKind $Record['Kinds'][0] -Field $Record['TimeField'] -UtcFields $UtcFields
    }
    if ($null -eq $time['Time']) { return 'NoTime' }
    return Get-DateWindowPlacement -Time $time['Time'] -TimeKnownUtc $time['KnownUtc'] -DateWindow $DateWindow
}

function Get-PlacingField {
    # Each kind of record to the time field of its foundational trace, by which
    # Get-RecordPlacement places a record of it; no key for a kind with none.
    # Dictionary[string, string]. -Traces: the held traces. Pure.
    param([object[]]$Traces)
    $placingFields = [System.Collections.Generic.Dictionary[string, string]]::new()
    foreach ($trace in $Traces) {
        if ($trace['Part'] -ceq 'foundational' -and $trace['TimeField'] -cne '') { $placingFields[$trace['RecordKind']] = $trace['TimeField'] }
    }
    return ,$placingFields
}

function Find-LooseSystemLog {
    # The host's own System log in an input with no collection, whose files
    # are all taken as one host's (ADR 0002): its record in
    # $Run.FilesToRead, or $null. With no path on the host to tell it by, a
    # System log is a file whose records all name that channel, whatever the
    # file's name; not one archived, by its name (inferred), as in
    # Get-SystemLogFile. Of several, the one whose records reach the highest
    # EventRecordID; of those that reach the same, the one that holds more
    # records, then the first read. Not RecordNumber, which starts from 1
    # again in an exported log (seen in one export of Security and System
    # logs; whether every export does so is not held).
    # -EventLogOutputs: $Run's. The number reached and the channels are those of
    # the records written out, of an event noctuary reads (EventLogOutputReader.cs),
    # inside the date window or not; the number of records, of all. Pure.
    param($EventLogOutputs)
    $found = $null
    foreach ($output in $EventLogOutputs) {
        foreach ($fileOutput in $output['FileOutputs']) {
            if ($null -eq $fileOutput['HighestSystemRecordId'] -or $fileOutput['HoldsOtherChannel']) { continue }
            if ((Get-SourceFileName -File $fileOutput['File']) -like 'Archive-*') { continue }
            if ($null -ne $found) {
                if ($fileOutput['HighestSystemRecordId'] -lt $found['HighestSystemRecordId']) { continue }
                if ($fileOutput['HighestSystemRecordId'] -eq $found['HighestSystemRecordId'] -and $fileOutput['Records'] -le $found['Records']) { continue }
            }
            $found = $fileOutput
        }
    }
    if ($null -eq $found) { return $null }
    return $found['File']
}

function Get-EventLogReach {
    # How far each event log's file reaches, by the records the reader handed
    # on: a Dictionary, the file to @{ Highest; Records; First }: the highest
    # EventRecordID of its live records (neither recovered nor hidden), -1 with
    # none, how many those are, and the place in -Records of its first record,
    # live or not. Pure.
    param($Records)
    $reach = [System.Collections.Generic.Dictionary[object, hashtable]]::new()
    $number = [long]0
    for ($i = 0; $i -lt $Records.Count; $i++) {
        $file = $Records[$i]['File']
        if (-not $reach.ContainsKey($file)) { $reach[$file] = @{ Highest = [long]-1; Records = 0; First = $i } }
        $values = $Records[$i]['Values']
        if ($values.ContainsKey('Recovered') -or $values['HiddenRecord']) { continue }
        $ofFile = $reach[$file]
        $ofFile['Records']++
        if (-not [long]::TryParse([string]$values['EventRecordId'], [Globalization.NumberStyles]::None, [Globalization.CultureInfo]::InvariantCulture, [ref]$number)) { continue }
        if ($number -gt $ofFile['Highest']) { $ofFile['Highest'] = $number }
    }
    return ,$reach
}

function Select-FurthestLog {
    # Of -Files, several files of one event log, the one whose live records
    # reach the highest EventRecordID; of those that reach the same, the one
    # with more of them, then the first read. The one order for the copy that
    # stays of a record that several files hold and for the System log the
    # host's clock is read from; Find-LooseSystemLog has the same. -LogReach:
    # Get-EventLogReach's. Pure.
    param([object[]]$Files, $LogReach)
    $furthest = $Files[0]
    foreach ($file in $Files) {
        $one = $LogReach[$file]
        $other = $LogReach[$furthest]
        if ($one['Highest'] -ne $other['Highest']) {
            if ($one['Highest'] -gt $other['Highest']) { $furthest = $file }
        } elseif ($one['Records'] -ne $other['Records']) {
            if ($one['Records'] -gt $other['Records']) { $furthest = $file }
        } elseif ($one['First'] -lt $other['First']) {
            $furthest = $file
        }
    }
    return $furthest
}

function Test-SameEventRecord {
    # Whether two lines of EvtxECmd have the same in each of
    # $EventRecordValues; a key left out is the same only as one left out.
    # -One, -Other: the lines' Values. Pure.
    param([hashtable]$One, [hashtable]$Other)
    foreach ($key in $EventRecordValues) { if (-not [object]::Equals($One[$key], $Other[$key])) { return $false } }
    return $true
}

function Group-EventRecordCopy {
    # The records of one time that may be one event record: of those at
    # -Places in -Records, each set of two or more with the same computer,
    # channel and EventRecordID, its places as an int[] in the order given; a
    # List of these. A record that lacks one of the three, or has it empty, is
    # in none. Pure.
    param($Records, [int[]]$Places)
    $byIdentity = [System.Collections.Generic.Dictionary[string, System.Collections.Generic.List[int]]]::new()
    foreach ($place in $Places) {
        $values = $Records[$place]['Values']
        $parts = @([string]$values['Computer'], [string]$values['Channel'], [string]$values['EventRecordId'])
        if ($parts -ccontains '') { continue } # A value left out is '' here too.
        $identity = $parts -join "`n"
        if (-not $byIdentity.ContainsKey($identity)) { $byIdentity[$identity] = [System.Collections.Generic.List[int]]::new() }
        $byIdentity[$identity].Add($place)
    }
    $sets = [System.Collections.Generic.List[int[]]]::new()
    foreach ($set in $byIdentity.Values) { if ($set.Count -gt 1) { $sets.Add($set.ToArray()) } }
    return ,$sets
}

function Select-KeptCopy {
    # Which copy of one event record stays, of those at -Places in
    # $Run.EventRecords, its place: a live one before one recovered or hidden;
    # of several the one of the loose file taken as the host's System log
    # ($Run.LooseSystemLog), else, of live ones, that of the log that
    # reaches furthest (Select-FurthestLog), else the first read. Makes
    # $Run.LogReach the first time it is asked for.
    param([hashtable]$Run, [int[]]$Places)
    $records = $Run.EventRecords
    $live = [int[]]@(foreach ($place in $Places) {
            $values = $records[$place]['Values']
            if (-not $values.ContainsKey('Recovered') -and -not $values['HiddenRecord']) { $place }
        })
    if ($live.Length -eq 1) { return $live[0] }
    $among = $live
    if ($live.Length -eq 0) { $among = $Places }
    foreach ($place in $among) { if ([object]::ReferenceEquals($records[$place]['File'], $Run.LooseSystemLog)) { return $place } }
    if ($live.Length -eq 0) { return $among[0] }
    if ($null -eq $Run.LogReach) { $Run.LogReach = Get-EventLogReach -Records $records }
    $furthest = Select-FurthestLog -Files @(foreach ($place in $live) { $records[$place]['File'] }) -LogReach $Run.LogReach
    foreach ($place in $live) { if ([object]::ReferenceEquals($records[$place]['File'], $furthest)) { return $place } }
}

function New-HeldPlace {
    # Where one copy of an event record is, for HeldAt: what Source and Records
    # say of a record. -Read: the reader's record. Pure.
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '',
        Justification = 'Makes a hashtable in memory; changes nothing outside it.')]
    param([hashtable]$Read)
    return @{ File = $Read['File']; EventId = [int]$Read['Values']['EventId']; SourceKey = ''; OutputFile = $Read['OutputFile']; Line = $Read['Line'] }
}

function Get-AlikeFile {
    # The files that hold another of -Stay, the records of one identity that
    # stay beside each other: of one held at several places (HeldAt) each of
    # them. -Record's own file is one only where another file holds it too: two
    # of one file alone repeat nothing. An object[], none for none. Pure.
    param([hashtable]$Record, $Stay)
    $files = [System.Collections.Generic.List[object]]::new()
    foreach ($other in $Stay) {
        if ([object]::ReferenceEquals($other, $Record)) { continue }
        $heldAt = @($other) # Each has a File, a record as a place it is held at.
        if ($null -ne $other['HeldAt']) { $heldAt = $other['HeldAt'] }
        foreach ($held in $heldAt) {
            if ($null -eq $Record['HeldAt'] -and [object]::ReferenceEquals($held['File'], $Record['File'])) { continue }
            if (-not $files.Contains($held['File'])) { $files.Add($held['File']) }
        }
    }
    return ,$files.ToArray()
}

function Join-RepeatedEventRecord {
    # Makes one of an event record that several files hold: of those in
    # $Run.EventRecords with the same time, computer, channel and
    # EventRecordID, the copy Select-KeptCopy gives stays, and each other that
    # is of another file and the same in every other value of the event
    # (Test-SameEventRecord) is left out: its place is $null, and it is counted
    # in $Run.RepeatedEventRecords. The one that stays then has HeldAt set,
    # every place it is held at (New-HeldPlace), an object[], its own first.
    # What is left of them is gone through the same way; of several that stay
    # each has AlikeIn set, the other files that hold one (Get-AlikeFile).
    # A record with no time is compared with none.
    param([hashtable]$Run)
    $records = $Run.EventRecords
    $count = $records.Count
    # Sorted by time rather than kept in a dictionary: few records share one.
    $ticks = [long[]]::new($count)
    $places = [int[]]::new($count)
    for ($i = 0; $i -lt $count; $i++) {
        $time = $records[$i]['TimeUtc']
        $ticks[$i] = -1
        if ($null -ne $time) { $ticks[$i] = $time.Ticks }
        $places[$i] = $i
    }
    [Array]::Sort($ticks, $places)
    $leftOut = [System.Collections.Generic.List[int]]::new()
    $next = 0
    while ($next -lt $count) {
        $first = $next
        $file = $records[$places[$first]]['File']
        $severalFiles = $false
        do {
            if (-not [object]::ReferenceEquals($records[$places[$next]]['File'], $file)) { $severalFiles = $true }
            $next++
        } while ($next -lt $count -and $ticks[$next] -eq $ticks[$first])
        if (-not $severalFiles -or $ticks[$first] -lt 0) { continue }
        $ofOneTime = [int[]]$places[$first..($next - 1)]
        [Array]::Sort($ofOneTime)   # the order read
        foreach ($copies in (Group-EventRecordCopy -Records $records -Places $ofOneTime)) {
            $stay = [System.Collections.Generic.List[object]]::new()
            $left = $copies
            while ($left.Length -gt 0) {
                $keptPlace = Select-KeptCopy -Run $Run -Places $left
                $kept = $records[$keptPlace]
                $stay.Add($kept)
                $heldAt = [System.Collections.Generic.List[object]]::new()
                $heldAt.Add((New-HeldPlace -Read $kept))
                $apart = [System.Collections.Generic.List[int]]::new()
                foreach ($place in $left) {
                    if ($place -eq $keptPlace) { continue }
                    $copy = $records[$place]
                    if ([object]::ReferenceEquals($copy['File'], $kept['File']) -or -not (Test-SameEventRecord -One $kept['Values'] -Other $copy['Values'])) {
                        $apart.Add($place)
                        continue
                    }
                    $heldAt.Add((New-HeldPlace -Read $copy))
                    $leftOut.Add($place)
                }
                if ($heldAt.Count -gt 1) { $kept['HeldAt'] = $heldAt.ToArray() }
                $left = $apart.ToArray()
            }
            foreach ($one in $stay) {
                $alikeIn = Get-AlikeFile -Record $one -Stay $stay
                if ($alikeIn.Length -gt 0) { $one['AlikeIn'] = $alikeIn }
            }
        }
    }
    # Last, so that $Run.LogReach is of every record whenever it is made.
    foreach ($place in $leftOut) { $records[$place] = $null }
    $Run.RepeatedEventRecords = $leftOut.Count
}

function Add-OtherRecord {
    # Puts a record that is no event's, just made, in -Records and under its
    # kind in -RecordsByKind, with its placement in the date window. A time of
    # it that cannot be read is counted in -TimesNotRead. -TracesByKind: the
    # held traces by RecordKind.
    param([hashtable]$Record, [hashtable]$Run, $Records, $RecordsByKind, $TimesNotRead, $TracesByKind)
    if ($null -ne $Run.DateWindow) {
        $Record['Placement'] = Get-RecordPlacement -Record $Record -Traces $TracesByKind -UtcFields $Run.UtcFields -DateWindow $Run.DateWindow
    }
    $Records.Add($Record)
    $kind = $Record['Kinds'][0]
    if (-not $RecordsByKind.ContainsKey($kind)) { $RecordsByKind[$kind] = [System.Collections.Generic.List[object]]::new() }
    $RecordsByKind[$kind].Add($Record)
    if ($null -ne $Record['Time']) { return }
    $counted = $kind + ' ' + $Record['TimeField']
    if ($TimesNotRead.ContainsKey($counted)) { $TimesNotRead[$counted]++ } else { $TimesNotRead[$counted] = 1 }
}

function Invoke-RecordKind {
    # The step 'giving the records their kinds': each record the reader handed
    # on becomes an event record (New-KeptRecord) with its payload's fields,
    # its kinds and its placement in the date window, and is let go; first, one
    # that several files hold is made one (Join-RepeatedEventRecord). One of no
    # kind a run reads is counted, its TimeCreated kept for the input's first
    # and last: what is done with every event record is
    # src\EventRecordKinds.cs's. After them come the runs of the Prefetch files
    # (Add-PrefetchRecord), then BAM's values (Add-BamRecord), then the launches
    # asked for in the shell (Add-LaunchRecord), then the commands opened from
    # the Run box (Add-RunBoxRecord), then the uses in a period (Add-UseRecord).
    param([hashtable]$Run)
    $release = $Run.HostFacts['Release']
    $Run.UtcFields = Get-UtcField -TimeFields $TimeFields -Release $release -ReadableReleases $ReadableReleases
    $Run.HeldTraces = Get-HeldTrace -Traces $ActionTraces -Release $release -ReadableReleases $ReadableReleases -HostRoles $Run.HostFacts['Roles']
    $tracesByKind = Group-TableRow -Rows $Run.HeldTraces -Field 'RecordKind'
    $kindIndex = New-KindIndex -RecordKinds $RecordKinds -RecordKindTests (Get-HostKindTest -Tests $RecordKindTests -WindowsFolder $Run.HostFacts['SystemRoot'])
    # A record of Windows.old is given its kinds by its own installation's folder.
    $previousFolder = Get-PreviousWindowsFolder -Run $Run
    $previousKindIndex = $null
    if ($null -ne $previousFolder) {
        $previousKindIndex = New-KindIndex -RecordKinds $RecordKinds -RecordKindTests (Get-HostKindTest -Tests $RecordKindTests -WindowsFolder $previousFolder)
    }
    # Each kind's payload fields that hold a time, each once: a field can have
    # several rows of $TimeFields, one a verdict.
    $payloadTimes = New-Object 'System.Collections.Generic.Dictionary[string, System.Collections.Generic.HashSet[string]]'
    foreach ($row in $TimeFields) {
        if ($row['Field'] -ceq 'TimeCreated') { continue }
        $kind = $row['RecordKind']
        if (-not $payloadTimes.ContainsKey($kind)) { $payloadTimes[$kind] = New-Object 'System.Collections.Generic.HashSet[string]' }
        $null = $payloadTimes[$kind].Add($row['Field'])
    }
    $headerValues = [System.Collections.Generic.Dictionary[string, string[]]]::new()
    foreach ($group in (Group-TableRow -Rows $HeaderFields -Field 'RecordKind').GetEnumerator()) {
        $headerValues[$group.Key] = [string[]]@(foreach ($row in $group.Value) { $row['Value'] })
    }
    $dataParts = Group-TableRow -Rows $DataParts -Field 'RecordKind'
    $clockFields = Group-TableRow -Rows $ClockFields -Field 'RecordKind'
    $records = New-Object 'System.Collections.Generic.List[object]'
    $recordsByKind = New-Object 'System.Collections.Generic.Dictionary[string, System.Collections.Generic.List[object]]'
    $timesNotRead = New-Object 'System.Collections.Generic.Dictionary[string, int]'
    $Run.LooseSystemLog = Find-LooseSystemLog -EventLogOutputs $Run['EventLogOutputs']
    # For Get-SystemLogFile, which asks when the records are let go.
    if (Test-SystemLogTwice -Files $Run.FilesToRead) { $Run.LogReach = Get-EventLogReach -Records $Run.EventRecords }
    Join-RepeatedEventRecord -Run $Run
    $stop = [System.Threading.CancellationToken]::None
    if ($null -ne $Run.Progress.Stop) { $stop = $Run.Progress.Stop.Token }
    $counts = $Run.Progress.Counts
    if ($null -eq $counts) { $counts = [long[]]@(0, 0) }
    $eventRecords = $CompiledHelperTypes['EventRecordKinds']::new($Run.EventRecords, (New-PayloadSerializer), $records, $recordsByKind, $timesNotRead)
    $eventRecords.Kinds = $kindIndex
    $eventRecords.PreviousKinds = $previousKindIndex
    $eventRecords.KindsWithMadeValues = [System.Collections.Generic.HashSet[string]]::new([string[]]@($dataParts.Keys; $clockFields.Keys; 'TaskScheduler 202'))
    $eventRecords.HeaderValues = $headerValues
    $eventRecords.PayloadTimes = $payloadTimes
    if ($null -ne $Run.DateWindow) {
        $window = $Run.DateWindow
        $eventRecords.SetDateWindow($window.Start, $window.End, $window.MarginStart, $window.MarginEnd, (Get-PlacingField -Traces $Run.HeldTraces), $Run.UtcFields)
    }
    while ($true) {
        try { $hasValuesToMake = $eventRecords.GiveToMadeValues($counts, $stop) } catch {
            $read = $eventRecords.PayloadInHand
            if ($null -eq $read) { throw }
            throw ("the payload of a record cannot be read`n{0} line {1}`n{2}" -f $read['OutputFile'], $read['Line'], (Get-ErrorMessage $_.Exception))
        }
        if (-not $hasValuesToMake) { break }
        # The values made of others come first: a kind can be told by one.
        $record = $eventRecords.InHand
        $ownKind = $eventRecords.OwnKind
        if ($dataParts.ContainsKey($ownKind)) { Add-DataPart -Fields $record['Fields'] -Parts $dataParts[$ownKind][0] }
        if ($ownKind -ceq 'Application Hang 1002') { Add-HangKind -Fields $record['Fields'] }
        if ($ownKind -ceq 'TaskScheduler 202') { Set-FailedActionName -Fields $record['Fields'] }
        if ($clockFields.ContainsKey($ownKind)) { Add-ClockStep -Record $record -ClockField $clockFields[$ownKind][0] }
    }
    $given = @{ Run = $Run; Records = $records; RecordsByKind = $recordsByKind; TimesNotRead = $timesNotRead; TracesByKind = $tracesByKind }
    Add-PrefetchRecord @given
    Add-BamRecord @given
    Add-LaunchRecord @given
    Add-RunBoxRecord @given
    Add-UseRecord @given
    $Run.Records = $records
    $Run.RecordsByKind = $recordsByKind
    $Run.NoKindRecords = $eventRecords.NoKindRecords
    $Run.NoKindTimes = @{ First = $eventRecords.NoKindFirst; Last = $eventRecords.NoKindLast }
    $Run.TimesNotRead = $timesNotRead
    foreach ($counted in ($timesNotRead.Keys | Sort-Object)) {
        Write-RunLogField 'Time not read' ('{0}, records: {1}' -f $counted, (Format-Count $timesNotRead[$counted]))
    }
}

# Stage 2: 2-row-values/order
function Get-FileNameCount {
    # How many of -Files ($Run.FilesToRead) have each file name:
    # Dictionary[string, int], without case as Windows compares names. Pure.
    param([object[]]$Files)
    $counts = [System.Collections.Generic.Dictionary[string, int]]::new([System.StringComparer]::OrdinalIgnoreCase)
    foreach ($file in $Files) {
        $name = Get-SourceFileName -File $file
        if ($counts.ContainsKey($name)) { $counts[$name]++ } else { $counts[$name] = 1 }
    }
    return $counts
}

function Get-SourceFileName {
    # A file's name: of its path on the examined host, else of its path in the
    # input. Pure.
    param([hashtable]$File)
    $path = $File['HostPath']
    if ($null -eq $path) { $path = $File['StoredName'] }
    return $path.Substring($path.LastIndexOfAny([char[]]'\/') + 1)
}

function Get-RowSource {
    # The Source cell (ADR 0011): each file, with an event's ID or a registry
    # value's key, the row rests on, once, in the order of the row's records
    # (foundational first), then of those it takes values from, joined by '; ';
    # of a record that several files hold (HeldAt) each of them, the one it was
    # kept from first. A file is given by its name
    # where one file of the input has it (-FileNames, Get-FileNameCount's) and
    # it sits in its usual place, else by its path on the host; with no such
    # path by its name. Pure.
    param([hashtable]$Row, [System.Collections.Generic.Dictionary[string, int]]$FileNames)
    $entries = [System.Collections.Generic.List[string]]::new()
    $seen = [System.Collections.Generic.HashSet[string]]::new()
    $records = @($Row['Records']; foreach ($reference in $Row['CrossReferences']) { $reference['Record'] })
    $records = @(foreach ($record in $records) { if ($null -ne $record['HeldAt']) { $record['HeldAt'] } else { $record } })
    foreach ($record in $records) {
        $file = $record['File']
        # Get-SourceFileName's name, without a call a record.
        $path = $file['HostPath']
        $name = $path
        if ($null -eq $name) { $name = $file['StoredName'] }
        $name = $name.Substring($name.LastIndexOfAny([char[]]'\/') + 1)
        # An event log's usual place, on any drive letter: every channel's log
        # is in Windows\System32\winevt\logs (inferred; the list of usual places
        # is partial on Server 2016 and 2025 Standard and on Windows 11 Pro
        # 21H2, 22H2 and 24H2, and none is held for 23H2, 25H2 or later
        # clients). A Prefetch file's is Windows\Prefetch, a hive's of the system
        # Windows\System32\config (run), a SRUM database's
        # Windows\System32\sru (run, on clients), Amcache.hve's
        # Windows\AppCompat\Programs (as $FilesToReadRules). A user's hive has none
        # here: its path says whose it is. From index 1, the path's ':' on.
        $usualFolder = ':\Windows\System32\winevt\logs\'
        if ($file['Role'] -ceq 'Prefetch file') { $usualFolder = ':\Windows\Prefetch\' }
        elseif ($file['Role'] -ceq 'SRUM database') { $usualFolder = ':\Windows\System32\sru\' }
        elseif ($file['Role'] -ceq 'Amcache hive') { $usualFolder = ':\Windows\AppCompat\Programs\' }
        elseif ($record['SourceKey']) { $usualFolder = ':\Windows\System32\config\' }
        if ($null -ne $path -and ($FileNames[$name] -ne 1 -or
                -not [string]::Equals($path.Substring(1), $usualFolder + $name, [System.StringComparison]::OrdinalIgnoreCase))) {
            $name = $path
        }
        $entry = $name
        if ($record['EventId'] -ge 0) { $entry += ' [' + $record['EventId'] + ']' }
        elseif ($record['SourceKey']) { $entry += ' [' + $record['SourceKey'] + ']' }
        if ($seen.Add($entry)) { $entries.Add($entry) }
    }
    return ($entries.ToArray() -join '; ')
}

function ConvertTo-TimeText {
    # A time as the outputs write it (ADR 0011): seven digits of a second, one
    # width so that a text sort is a time sort, with Z only where it is known
    # to be UTC; otherwise as it stands, never converted. Pure.
    param([DateTime]$Time, [bool]$KnownUtc)
    $text = $Time.ToString("yyyy-MM-dd'T'HH:mm:ss.fffffff", [System.Globalization.CultureInfo]::InvariantCulture)
    if ($KnownUtc) { return $text + 'Z' }
    return $text
}
