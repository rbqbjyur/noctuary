# SPDX-License-Identifier: 0BSD
# Copyright (C) 2026 by outis
#
# Functions of noctuary, read by noctuary.ps1; not a script to run.

# Stage 2: 2-joins/rows
function Get-ActionGroup {
    # Each kind of action in a broader pair to the name of its group, the kinds
    # connected by broader; a kind in no pair is a group of its own and is no
    # key. -BroaderActions: table by Narrower. Pure.
    param($BroaderActions)
    $groupOf = New-Object 'System.Collections.Generic.Dictionary[string, string]'
    foreach ($pairs in $BroaderActions.Values) {
        foreach ($pair in $pairs) {
            foreach ($kind in @($pair['Narrower'], $pair['Broader'])) {
                if (-not $groupOf.ContainsKey($kind)) { $groupOf[$kind] = $kind }
            }
            $kept = $groupOf[$pair['Narrower']]
            $joined = $groupOf[$pair['Broader']]
            if ($kept -ceq $joined) { continue }
            foreach ($kind in @($groupOf.Keys)) {
                if ($groupOf[$kind] -ceq $joined) { $groupOf[$kind] = $kept }
            }
        }
    }
    return ,$groupOf
}

function Get-ActionWithBroader {
    # Those kinds of action, then every broader kind of any of them, the
    # nearest first, each once. -BroaderActions: table by Narrower. Pure.
    param([string[]]$Actions, $BroaderActions)
    $found = [System.Collections.Generic.List[object]]::new()
    $seen = [System.Collections.Generic.HashSet[string]]::new()
    foreach ($action in $Actions) {
        if ($seen.Add($action)) { $found.Add($action) }
    }
    # The list grows as it is walked, a level after the level before it.
    for ($i = 0; $i -lt $found.Count; $i++) {
        if (-not $BroaderActions.ContainsKey($found[$i])) { continue }
        foreach ($pair in $BroaderActions[$found[$i]]) {
            if ($seen.Add($pair['Broader'])) { $found.Add($pair['Broader']) }
        }
    }
    return ,$found
}

function Join-Occurrence {
    # What one row takes from the occurrences that are one action, in the
    # order given: @{ Actions; Records; Traces; JoinRules; Caveats;
    # PlacedTicks }. Actions: their kinds with no narrower kind among them, by
    # Place. Each record once, with the trace of the first of Actions that
    # traces it, else of a broader kind. Records: the foundational ones, the
    # first occurrence's seed first, then the complementary ones, each by
    # OrderTicks, then Id. -ActionKinds: table by Name. Pure.
    param([object[]]$Occurrences, $ActionKinds, $BroaderActions)
    $broaderThanOne = [System.Collections.Generic.HashSet[string]]::new()
    foreach ($occurrence in $Occurrences) {
        if (-not $BroaderActions.ContainsKey($occurrence['Action'])) { continue }
        foreach ($other in (Get-ActionWithBroader -Actions $occurrence['Action'] -BroaderActions $BroaderActions)) {
            if ($other -cne $occurrence['Action']) { $null = $broaderThanOne.Add($other) }
        }
    }
    $kept = [System.Collections.Generic.List[string]]::new()
    foreach ($occurrence in $Occurrences) {
        $kind = $occurrence['Action']
        if (-not $broaderThanOne.Contains($kind) -and -not $kept.Contains($kind)) { $kept.Add($kind) }
    }
    $actions = $kept.ToArray()
    [Array]::Sort([int[]]@(foreach ($kind in $actions) { $ActionKinds[$kind][0]['Place'] }), $actions)

    # Each record's Id to where it stands in the two lists. A record's rank:
    # its trace's place in Actions, after them all for a broader kind's.
    $position = [System.Collections.Generic.Dictionary[int, int]]::new()
    $records = [System.Collections.Generic.List[object]]::new()
    $traces = [System.Collections.Generic.List[object]]::new()
    $ranks = [System.Collections.Generic.List[int]]::new()
    $joinRules = [System.Collections.Generic.List[string]]::new()
    $caveats = [System.Collections.Generic.List[string]]::new()
    $placedTicks = $null
    foreach ($occurrence in $Occurrences) {
        $rank = [Array]::IndexOf($actions, $occurrence['Action'])
        if ($rank -lt 0) { $rank = $actions.Count }
        for ($i = 0; $i -lt $occurrence['Records'].Count; $i++) {
            $id = $occurrence['Records'][$i]['Id']
            if (-not $position.ContainsKey($id)) {
                $position[$id] = $records.Count
                $records.Add($occurrence['Records'][$i])
                $traces.Add($occurrence['Traces'][$i])
                $ranks.Add($rank)
            } elseif ($rank -lt $ranks[$position[$id]]) {
                $traces[$position[$id]] = $occurrence['Traces'][$i]
                $ranks[$position[$id]] = $rank
            }
        }
        foreach ($rule in $occurrence['JoinRules']) {
            if (-not $joinRules.Contains($rule)) { $joinRules.Add($rule) }
        }
        foreach ($caveat in $occurrence['Caveats']) { $caveats.Add($caveat) }
        if ($occurrence['WrittenLater'] -and $null -eq $placedTicks) { $placedTicks = $occurrence['OrderTicks'] }
    }

    # The order as one text a record: 0 the seed, 1 the other foundational
    # records, 2 the complementary ones; then OrderTicks and Id at one width.
    $seed = $Occurrences[0]['Records'][0]
    $order = [int[]]@(0..($records.Count - 1))
    $keys = [string[]]@(foreach ($i in $order) {
        $class = '2'
        if ($traces[$i]['Part'] -ceq 'foundational') {
            $class = '1'
            if ([object]::ReferenceEquals($records[$i], $seed)) { $class = '0' }
        }
        $class + '|' + $records[$i]['OrderTicks'].ToString('D19') + '|' + $records[$i]['Id'].ToString('D10')
    })
    [Array]::Sort($keys, $order, [System.StringComparer]::Ordinal)
    return @{
        Actions     = $actions
        Records     = [object[]]@(foreach ($i in $order) { $records[$i] })
        Traces      = [object[]]@(foreach ($i in $order) { $traces[$i] })
        JoinRules   = $joinRules.ToArray()
        Caveats     = $caveats.ToArray()
        PlacedTicks = $placedTicks
    }
}

function Find-RepeatedRecord {
    # The records that may repeat a record of another file: a record's Id to
    # the files, other than its own, that hold one of its event's own kind,
    # record number and time as written, or one like it by its EventRecordID
    # (AlikeIn), whatever the number in its header. A record with no number or
    # no time is compared with none. Pure.
    param($Occurrences)
    $repeats = [System.Collections.Generic.Dictionary[int, System.Collections.Generic.List[object]]]::new()
    $alikeByKey = [System.Collections.Generic.Dictionary[string, System.Collections.Generic.List[object]]]::new()
    foreach ($occurrence in $Occurrences) {
        foreach ($record in $occurrence['Records']) {
            if ($null -ne $record['AlikeIn']) { $repeats[$record['Id']] = [System.Collections.Generic.List[object]]::new([object[]]$record['AlikeIn']) }
            if ($record['RecordNumber'] -lt 0 -or $record['TimeText'].Length -eq 0) { continue }
            $key = $record['Kinds'][0] + "`n" + $record['RecordNumber'] + "`n" + $record['TimeText']
            $alike = $null
            if (-not $alikeByKey.TryGetValue($key, [ref]$alike)) {
                $alike = [System.Collections.Generic.List[object]]::new()
                $alikeByKey[$key] = $alike
            }
            # A record in several occurrences is one record.
            if (-not $alike.Contains($record)) { $alike.Add($record) }
        }
    }
    foreach ($alike in $alikeByKey.Values) {
        if ($alike.Count -lt 2) { continue }
        foreach ($record in $alike) {
            foreach ($other in $alike) {
                if ([object]::ReferenceEquals($other['File'], $record['File'])) { continue }
                if (-not $repeats.ContainsKey($record['Id'])) { $repeats[$record['Id']] = [System.Collections.Generic.List[object]]::new() }
                if (-not $repeats[$record['Id']].Contains($other['File'])) { $repeats[$record['Id']].Add($other['File']) }
            }
        }
    }
    return ,$repeats
}

function Select-RowOccurrence {
    # The occurrences that may make a row, in the order given: all but those
    # whose every record only adds to another action shown here, tied by an
    # identifier known to be unique to a record that shows it (ADR 0012): a
    # 4672 of SYSTEM is in its logon's row. A tie by time or shared values does
    # not make the two one, so a 6005 beside a start keeps its row, nor does
    # one between two records that both only add. -Traces: held traces by
    # Action; -JoinRules: the table. Pure.
    param($Occurrences, $Traces, $JoinRules)
    # Such a rule's name to the kind of record it adds.
    $addedKindOf = [System.Collections.Generic.Dictionary[string, string]]::new()
    foreach ($rule in $JoinRules) {
        if ($rule['Basis'] -cne 'identifier' -or $rule['Candidate'] -or -not $Traces.ContainsKey($rule['Action'])) { continue }
        $showing = @(foreach ($trace in $Traces[$rule['Action']]) { if ($trace['Part'] -ceq 'foundational') { $trace['RecordKind'] } })
        $leftShows = $showing -ccontains $rule['LeftKind']
        if ($leftShows -eq ($showing -ccontains $rule['RightKind'])) { continue }
        if ($leftShows) { $addedKindOf[$rule['Name']] = $rule['RightKind'] } else { $addedKindOf[$rule['Name']] = $rule['LeftKind'] }
    }
    $added = [System.Collections.Generic.HashSet[int]]::new()
    foreach ($occurrence in $Occurrences) {
        foreach ($name in $occurrence['JoinRules']) {
            if (-not $addedKindOf.ContainsKey($name)) { continue }
            for ($i = 0; $i -lt $occurrence['Records'].Count; $i++) {
                if ($occurrence['Traces'][$i]['RecordKind'] -ceq $addedKindOf[$name]) { $null = $added.Add($occurrence['Records'][$i]['Id']) }
            }
        }
    }
    $kept = [System.Collections.Generic.List[object]]::new()
    foreach ($occurrence in $Occurrences) {
        foreach ($record in $occurrence['Records']) {
            if ($added.Contains($record['Id'])) { continue }
            $kept.Add($occurrence)
            break
        }
    }
    return ,$kept
}

function ConvertTo-ActionRow {
    # The rows of the shown occurrences: @{ Rows; PlacedTicks }, a List of rows
    # and, an entry a row, the OrderTicks of its occurrence written at a later
    # action (-1 where unplaced), else $null. Occurrences of one group of kinds
    # that share a foundational record are one action, one row (ADR 0012); a
    # complementary record unites none. A row gets every caveat that rests on
    # its records; those on its time are Invoke-ActionRow's. -ActionKinds:
    # table by Name; -BroaderActions: table by Narrower. Pure.
    param($Occurrences, $ActionKinds, $BroaderActions, $PairsLeftApart)
    $groupOf = Get-ActionGroup -BroaderActions $BroaderActions
    $repeats = Find-RepeatedRecord -Occurrences $Occurrences

    # For each occurrence, the positions of all that make one row with it: one
    # list, shared by them. $firstHolder: a group and a foundational record's
    # Id to the first occurrence that holds it.
    $together = New-Object 'object[]' $Occurrences.Count
    $firstHolder = New-Object 'System.Collections.Generic.Dictionary[string, int]'
    for ($i = 0; $i -lt $Occurrences.Count; $i++) {
        $occurrence = $Occurrences[$i]
        if (-not $occurrence['Shown']) { continue }
        $together[$i] = [System.Collections.Generic.List[int]]::new()
        $together[$i].Add($i)
        $group = $occurrence['Action']
        if ($groupOf.ContainsKey($group)) { $group = $groupOf[$group] }
        for ($j = 0; $j -lt $occurrence['Records'].Count; $j++) {
            if ($occurrence['Traces'][$j]['Part'] -cne 'foundational') { continue }
            $key = $group + "`n" + $occurrence['Records'][$j]['Id']
            $holder = 0
            if (-not $firstHolder.TryGetValue($key, [ref]$holder)) {
                $firstHolder[$key] = $i
                continue
            }
            $mine = $together[$i]
            $theirs = $together[$holder]
            if ([object]::ReferenceEquals($mine, $theirs)) { continue }
            foreach ($position in $mine) {
                $theirs.Add($position)
                $together[$position] = $theirs
            }
        }
    }

    $apart = New-Object 'System.Collections.Generic.Dictionary[int, System.Collections.Generic.List[object]]'
    foreach ($pair in $PairsLeftApart) {
        $id = $pair['Record']['Id']
        if (-not $apart.ContainsKey($id)) { $apart[$id] = [System.Collections.Generic.List[object]]::new() }
        $apart[$id].Add($pair)
    }

    $rows = [System.Collections.Generic.List[object]]::new()
    $placedTicks = [System.Collections.Generic.List[object]]::new()
    $done = New-Object 'bool[]' $Occurrences.Count
    for ($i = 0; $i -lt $Occurrences.Count; $i++) {
        if ($done[$i] -or -not $Occurrences[$i]['Shown']) { continue }
        $positions = $together[$i]
        foreach ($position in $positions) { $done[$position] = $true }
        # Most rows are one occurrence, taken as it is.
        if ($positions.Count -eq 1) {
            $occurrence = $Occurrences[$i]
            $action = @{
                Actions = [string[]]@($occurrence['Action']); Records = $occurrence['Records']; Traces = $occurrence['Traces']
                JoinRules = $occurrence['JoinRules']; Caveats = $occurrence['Caveats']; PlacedTicks = $null
            }
            if ($occurrence['WrittenLater']) { $action.PlacedTicks = $occurrence['OrderTicks'] }
        } else {
            $positions.Sort()
            $action = Join-Occurrence -Occurrences @(foreach ($position in $positions) { $Occurrences[$position] }) `
                -ActionKinds $ActionKinds -BroaderActions $BroaderActions
        }
        $row = New-Row -Actions $action.Actions -Records $action.Records -Traces $action.Traces
        if ($action.JoinRules.Count -gt 0) { $row['JoinRules'] = $action.JoinRules }
        foreach ($caveat in $action.Caveats) { Add-RowCaveat -Row $row -Caveat $caveat }
        foreach ($record in $action.Records) {
            if ($apart.ContainsKey($record['Id'])) {
                foreach ($pair in $apart[$record['Id']]) {
                    Add-RowCaveat -Row $row -Caveat ('join: may be the same action as another row (' + $pair['Rule'] + ': ' + $pair['Why'] + ')')
                }
            }
            if ($record['Caveat'] -cne '') { Add-RowCaveat -Row $row -Caveat $record['Caveat'] }
            if ($record['Recovered'] -cne '') { Add-RowCaveat -Row $row -Caveat ('record: recovered (' + $record['Recovered'] + ')') }
            if ($repeats.ContainsKey($record['Id'])) {
                foreach ($file in $repeats[$record['Id']]) { Add-RowCaveat -Row $row -Caveat ('record: may repeat a record of ' + $file['InputPath']) }
            }
        }
        $rows.Add($row)
        $placedTicks.Add($action.PlacedTicks)
    }
    return @{ Rows = $rows; PlacedTicks = $placedTicks.ToArray() }
}

function Find-OwnTime {
    # The first time a row's records hold in the own-time order of a kind of
    # action, the kinds tried as given: @{ Read; Record; Field }, Read
    # Get-RecordTime's; $null where none. A field whose text gives no time is
    # passed over. -Traces: held traces by Action. Pure.
    param([hashtable]$Row, $Actions, $Traces, $UtcFields)
    foreach ($action in $Actions) {
        if (-not $Traces.ContainsKey($action)) { continue }
        $ranked = @(foreach ($trace in $Traces[$action]) { if ($trace['OwnTimePlace'] -gt 0) { $trace } })
        if ($ranked.Count -gt 1) { $ranked = @($ranked | Sort-Object -Property { $_['OwnTimePlace'] }) }
        foreach ($trace in $ranked) {
            foreach ($record in $Row['Records']) {
                if ($record['Kinds'] -cnotcontains $trace['RecordKind']) { continue }
                $read = Get-RecordTime -Record $record -RecordKind $record['Kinds'][0] -Field $trace['TimeField'] -UtcFields $UtcFields
                if ($null -ne $read['Time']) { return @{ Read = $read; Record = $record; Field = $trace['TimeField'] } }
            }
        }
    }
    return $null
}

function Get-RowTime {
    # When a row's action was, by the first of these its records give: a field
    # of the own-time order of its kinds of action, then of the nearest broader
    # kind; the seed's dating field; when the seed was written (ADR 0012).
    # @{ Time; KnownUtc; Label; Note; OrderTicks; Others; DatedBy; AsWritten }.
    # OrderTicks: -PlacedTicks where given (an action written at a later one),
    # else the time's place on the host's clock, -1 for none. Others: every
    # other time of the records, each value once a label, bar when the further
    # parts of an event written in parts were. DatedBy: the record
    # the time is of, the seed where there is none. AsWritten: whether the time
    # is when the record was written because no field gives the action's own.
    # Tables: -Traces held by Action, those with no OwnTimePlace left out or
    # not, -BroaderActions by Narrower, the pairs that lead to none of those
    # traces left out or not, -TimeFields by RecordKind. Pure.
    param([hashtable]$Row, $PlacedTicks, $Traces, $BroaderActions, $TimeFields, $UtcFields, [hashtable]$HostClock)
    # No function call that can only give what is here already: most rows are
    # of a kind with no broader one and no own time.
    $actions = $Row['Actions']
    foreach ($action in $actions) {
        if ($BroaderActions.ContainsKey($action)) { $actions = Get-ActionWithBroader -Actions $Row['Actions'] -BroaderActions $BroaderActions; break }
    }
    $dated = $null
    foreach ($action in $actions) {
        if ($Traces.ContainsKey($action)) { $dated = Find-OwnTime -Row $Row -Actions $actions -Traces $Traces -UtcFields $UtcFields; break }
    }
    $asWritten = $false
    if ($null -eq $dated) {
        $seed = $Row['Records'][0]
        $seedField = $Row['Traces'][0]['TimeField']
        if ($seedField -cne '') {
            $read = Get-RecordTime -Record $seed -RecordKind $seed['Kinds'][0] -Field $seedField -UtcFields $UtcFields
            if ($null -ne $read['Time']) { $dated = @{ Read = $read; Record = $seed; Field = $seedField } }
        }
        if ($null -eq $dated) {
            $read = Get-RecordTime -Record $seed -RecordKind $seed['Kinds'][0] -Field $seed['TimeField'] -UtcFields $UtcFields
            $dated = @{ Read = $read; Record = $seed; Field = $seed['TimeField'] }
            $asWritten = $seedField -cne $seed['TimeField'] -and $null -ne $read['Time']
        }
    }
    $time = $dated.Read['Time']
    $note = ''
    if ($null -eq $time) { $note = 'the record''s time cannot be read' }

    $orderTicks = [long]-1
    if ($null -ne $PlacedTicks) {
        $orderTicks = [long]$PlacedTicks
    } elseif ($null -ne $time -and $dated.Field -ceq $dated.Record['TimeField']) {
        $orderTicks = $dated.Record['OrderTicks']
    } elseif ($null -ne $time) {
        # The places are ascending: of several, the smallest.
        foreach ($place in (Get-RecordPlace -Record $dated.Record -RecordKind $dated.Record['Kinds'][0] -Field $dated.Field -HostClock $HostClock)) {
            $orderTicks = $place
            break
        }
    }

    $others = [System.Collections.Generic.List[object]]::new()
    $listed = [System.Collections.Generic.HashSet[string]]::new()
    if ($null -ne $time) { $null = $listed.Add($dated.Read['Label'] + '|' + $time.Ticks) }
    foreach ($record in $Row['Records']) {
        if ($record['PartOf'] -ne -1) { continue }
        $kind = $record['Kinds'][0]
        $fields = [System.Collections.Generic.List[string]]::new()
        $fields.Add($record['TimeField'])
        if ($TimeFields.ContainsKey($kind)) {
            foreach ($timeField in $TimeFields[$kind]) {
                if ($record['Fields'].ContainsKey($timeField['Field']) -and -not $fields.Contains($timeField['Field'])) { $fields.Add($timeField['Field']) }
            }
        }
        foreach ($field in $fields) {
            # The row's own time, listed above.
            if ($field -ceq $dated.Field -and [object]::ReferenceEquals($record, $dated.Record)) { continue }
            $read = Get-RecordTime -Record $record -RecordKind $kind -Field $field -UtcFields $UtcFields
            if ($null -ne $read['Time'] -and $listed.Add($read['Label'] + '|' + $read['Time'].Ticks)) { $others.Add($read) }
        }
    }

    return @{
        Time = $time; KnownUtc = $dated.Read['KnownUtc']; Label = $dated.Read['Label']; Note = $note
        OrderTicks = $orderTicks; Others = [object[]]$others.ToArray(); DatedBy = $dated.Record; AsWritten = $asWritten
    }
}

function Get-RowPlacement {
    # Where a row falls against the date window, by the placements of its
    # records (ADR 0004, 0011): @{ Placement; MarginLabel }. KeptOnMargin where
    # any record is, else Inside where any is, else ''. MarginLabel, '' for a
    # row not on the margin: the label of the time its margin record was placed
    # by, -Label (the row's own) where -DatedBy, the record that dates the row,
    # is on it; else of the first record that is: the TimeField of a trace that
    # shows the action, or its own time where the record only adds to it, or
    # where that is '' or gives no time (Get-RecordPlacement). Pure.
    param([hashtable]$Row, [hashtable]$DatedBy, [string]$Label, $UtcFields)
    if ($DatedBy['Placement'] -ceq 'KeptOnMargin') { return @{ Placement = 'KeptOnMargin'; MarginLabel = $Label } }
    $placement = ''
    for ($i = 0; $i -lt $Row['Records'].Count; $i++) {
        $record = $Row['Records'][$i]
        if ($record['Placement'] -ceq 'Inside') { $placement = 'Inside' }
        if ($record['Placement'] -cne 'KeptOnMargin') { continue }
        $trace = $Row['Traces'][$i]
        $field = $trace['TimeField']
        if ($field -cne '' -and $trace['Part'] -ceq 'foundational') {
            $read = Get-RecordTime -Record $record -RecordKind $record['Kinds'][0] -Field $field -UtcFields $UtcFields
            if ($null -ne $read['Time']) { return @{ Placement = 'KeptOnMargin'; MarginLabel = $read['Label'] } }
        }
        $read = Get-RecordTime -Record $record -RecordKind $record['Kinds'][0] -Field $record['TimeField'] -UtcFields $UtcFields
        return @{ Placement = 'KeptOnMargin'; MarginLabel = $read['Label'] }
    }
    return @{ Placement = $placement; MarginLabel = '' }
}

function Get-RecordCount {
    # Each record the reader handed on, counted once (ADR 0003): @{ HandedOn;
    # InRows; NotInRows; Dropped }, NotInRows each of its reasons to its count,
    # Dropped 0: of InRows, those whose every row a noise rule then drops. A record
    # in no row takes the first reason that fits. The first two, for one that
    # only adds to an action, part by whether a join rule of the action's group
    # names one of its kinds. A record in no row that shows an action alone and
    # fits none is counted nowhere, so that the counts do not add up and the
    # run's reconciliation fails. -Traces: held traces by RecordKind;
    # -JoinRules: the table; -BroaderActions: table by Narrower;
    # -NoKindRecords, -RepeatedEventRecords, -NoProgramRuns,
    # -NoProgramBamValues, -RepeatedBamValues, -NoLaunches, -RepeatedLaunches,
    # -UseRowCounts: $Run's, records counted and not kept; -UsesOfRun: $Run's. Pure.
    param($Records, $Rows, $Traces, $JoinRules, $BroaderActions, $PairsLeftApart, [int]$NoKindRecords, [int]$RepeatedEventRecords = 0, [int]$NoProgramRuns = 0,
        [int]$NoProgramBamValues = 0, [int]$RepeatedBamValues = 0,
        [int]$NoLaunches = 0, [int]$RepeatedLaunches = 0, [hashtable]$UseRowCounts = $null, $UsesOfRun = $null)
    $inRows = New-Object 'System.Collections.Generic.HashSet[int]'
    foreach ($row in $Rows) {
        foreach ($record in $row['Records']) { $null = $inRows.Add($record['Id']) }
    }
    $apart = New-Object 'System.Collections.Generic.HashSet[int]'
    foreach ($pair in $PairsLeftApart) { $null = $apart.Add($pair['Record']['Id']) }
    $groupOf = Get-ActionGroup -BroaderActions $BroaderActions
    # '<group>|<kind of record>' for every kind a rule of the group names.
    $named = New-Object 'System.Collections.Generic.HashSet[string]'
    foreach ($rule in $JoinRules) {
        $group = $rule['Action']
        if ($groupOf.ContainsKey($group)) { $group = $groupOf[$group] }
        $null = $named.Add($group + '|' + $rule['LeftKind'])
        $null = $named.Add($group + '|' + $rule['RightKind'])
    }

    $notInRows = [ordered]@{
        'only adds to an action not found'                        = 0
        'no tie to its action is held'                            = 0
        'not held to show an action on this release'              = 0
        'left apart from another record, with no row of its own'  = 0
        'outside the date window'                                 = 0
        'of no kind this release reads'                           = $NoKindRecords
        'the same event record held again'                        = $RepeatedEventRecords
        'of a Prefetch file that is no program''s'                = $NoProgramRuns
        'a value under BAM''s keys that is no program''s'          = $NoProgramBamValues
        'the same BAM value held again'                           = $RepeatedBamValues
        'of UserAssist or RecentApps, with no launch''s time'      = $NoLaunches
        'the same launch asked for held again'                    = $RepeatedLaunches
        'of SRUM, a use of a program shown with a run of it'      = 0
        'of SRUM, a further row of a use'                         = 0
        'of SRUM, of nothing that is a program or an app'         = 0
        'of SRUM, with no time'                                   = 0
        'of SRUM, network use tied to no such use'                = 0
    }
    $useRows = 0
    if ($null -ne $UseRowCounts) {
        $notInRows['of SRUM, a further row of a use'] = $UseRowCounts['Further']
        $notInRows['of SRUM, of nothing that is a program or an app'] = $UseRowCounts['NoProgram']
        $notInRows['of SRUM, with no time'] = $UseRowCounts['NoTime']
        $notInRows['of SRUM, network use tied to no such use'] = $UseRowCounts['NetworkAlone']
        $notInRows['outside the date window'] = $UseRowCounts['Outside']
        foreach ($count in $UseRowCounts.Values) { $useRows += $count }
    }
    # The uses whose run is in a row, which cites them.
    $withRun = New-Object 'System.Collections.Generic.HashSet[int]'
    if ($null -ne $UsesOfRun) {
        foreach ($pair in $UsesOfRun.GetEnumerator()) { if ($inRows.Contains($pair.Key)) { foreach ($use in $pair.Value) { $null = $withRun.Add($use['Id']) } } }
    }
    foreach ($record in $Records) {
        if ($inRows.Contains($record['Id'])) { continue }
        if ($withRun.Contains($record['Id'])) {
            $notInRows['of SRUM, a use of a program shown with a run of it']++
            continue
        }
        if ($record['Placement'] -ceq 'Outside') {
            $notInRows['outside the date window']++
            continue
        }
        $held = $false
        $addsOnly = $true
        $tieHeld = $false
        foreach ($kind in $record['Kinds']) {
            if (-not $Traces.ContainsKey($kind)) { continue }
            foreach ($trace in $Traces[$kind]) {
                $held = $true
                if ($trace['Part'] -cne 'complementary') { $addsOnly = $false }
                $group = $trace['Action']
                if ($groupOf.ContainsKey($group)) { $group = $groupOf[$group] }
                foreach ($own in $record['Kinds']) {
                    if ($named.Contains($group + '|' + $own)) { $tieHeld = $true }
                }
            }
        }
        if (-not $held) {
            $notInRows['not held to show an action on this release']++
        } elseif ($apart.Contains($record['Id'])) {
            $notInRows['left apart from another record, with no row of its own']++
        } elseif ($addsOnly -and $tieHeld) {
            $notInRows['only adds to an action not found']++
        } elseif ($addsOnly) {
            $notInRows['no tie to its action is held']++
        }
    }
    $handedOn = $Records.Count + $NoKindRecords + $RepeatedEventRecords + $NoProgramRuns + $NoProgramBamValues + $RepeatedBamValues + $NoLaunches + $RepeatedLaunches + $useRows
    return @{ HandedOn = $handedOn; InRows = $inRows.Count; NotInRows = $notInRows; Dropped = 0 }
}

function Test-RecordAccount {
    # Whether every record handed on is in a row or counted with its reason
    # (Get-RecordCount's form): '' where it is, else what fails Processing. Pure.
    param([hashtable]$Counts)
    $accounted = $Counts['InRows']
    foreach ($count in $Counts['NotInRows'].Values) { $accounted += $count }
    if ($accounted -eq $Counts['HandedOn']) { return '' }
    return 'records read: {0}, in a row or left out for a known reason: {1}' -f (Format-Count $Counts['HandedOn']), (Format-Count $accounted)
}

function Invoke-RecordAccount {
    # The step 'accounting for the records': their counts in the run log, and
    # Processing failed where they do not add up (ADR 0003).
    param([hashtable]$Run)
    if ($null -eq $Run['RecordCounts']) { return }
    $lines = @('read: {0}' -f (Format-Count $Run.RecordCounts['HandedOn']); 'in rows: {0}' -f (Format-Count $Run.RecordCounts['InRows']))
    foreach ($reason in $Run.RecordCounts['NotInRows'].Keys) {
        $count = $Run.RecordCounts['NotInRows'][$reason]
        if ($count -gt 0) { $lines += '{0}: {1}' -f $reason, (Format-Count $count) }
    }
    $problem = Test-RecordAccount -Counts $Run.RecordCounts
    if ($problem -cne '') {
        $lines += 'FAIL: ' + $problem
        $Run.ProcessingProblems = @($Run.ProcessingProblems) + $problem
        $Run.ProcessingStatus = 'FAIL'
    }
    Write-RunLogField 'Records' ($lines -join "`n")
}

function Invoke-ActionRow {
    # Makes $Run.Rows from the occurrences, gives each row its time, and counts
    # every record once into $Run.RecordCounts.
    param([hashtable]$Run)
    $kindsByName = Group-TableRow -Rows $ActionKinds -Field 'Name'
    $broaderByNarrower = Group-TableRow -Rows $BroaderActions -Field 'Narrower'
    $timeFieldsByKind = Group-TableRow -Rows $TimeFields -Field 'RecordKind'
    $ownTimesByAction = Group-TableRow -Rows @(foreach ($trace in $Run.HeldTraces) { if ($trace['OwnTimePlace'] -gt 0) { $trace } }) -Field 'Action'
    # The broader pairs that lead to one of these alone, so that the many rows
    # of the other kinds are not asked for their broader kinds.
    $timed = [System.Collections.Generic.HashSet[string]]::new([string[]]@($ownTimesByAction.Keys))
    do {
        $known = $timed.Count
        foreach ($pair in $BroaderActions) { if ($timed.Contains($pair['Broader'])) { $null = $timed.Add($pair['Narrower']) } }
    } while ($timed.Count -gt $known)
    $timedByNarrower = Group-TableRow -Rows @(foreach ($pair in $BroaderActions) { if ($timed.Contains($pair['Broader'])) { $pair } }) -Field 'Narrower'
    $tracesByKind = Group-TableRow -Rows $Run.HeldTraces -Field 'RecordKind'

    $occurrences = Select-RowOccurrence -Occurrences $Run.Occurrences -Traces (Group-TableRow -Rows $Run.HeldTraces -Field 'Action') -JoinRules $JoinRules
    $made = ConvertTo-ActionRow -Occurrences $occurrences -ActionKinds $kindsByName -BroaderActions $broaderByNarrower `
        -PairsLeftApart $Run.PairsLeftApart
    for ($i = 0; $i -lt $made.Rows.Count; $i++) {
        $row = $made.Rows[$i]
        $time = Get-RowTime -Row $row -PlacedTicks $made.PlacedTicks[$i] -Traces $ownTimesByAction -BroaderActions $timedByNarrower `
            -TimeFields $timeFieldsByKind -UtcFields $Run.UtcFields -HostClock $Run.HostClock
        $row['Time'] = $time.Time
        $row['TimeKnownUtc'] = $time.KnownUtc
        $row['TimeLabel'] = $time.Label
        $row['TimeNote'] = $time.Note
        if ($time.Others.Count -gt 0) { $row['OtherTimes'] = $time.Others }
        $row['OrderTicks'] = $time.OrderTicks
        $placed = $null
        foreach ($record in $row['Records']) {
            # With no date window no record has a placement, nor has the row.
            if ($record['Placement'] -ceq '') { continue }
            $placed = Get-RowPlacement -Row $row -DatedBy $time.DatedBy -Label $time.Label -UtcFields $Run.UtcFields
            $row['Placement'] = $placed.Placement
            break
        }

        if ($time.AsWritten -and $null -ne $made.PlacedTicks[$i]) {
            Add-RowCaveat -Row $row -Caveat 'time: when the record was written; the action came before this time'
        } elseif ($time.AsWritten) {
            Add-RowCaveat -Row $row -Caveat 'time: when the record was written; the action''s own time is not recorded'
        }
        if ($null -ne $time.Time -and -not $time.KnownUtc) { Add-RowCaveat -Row $row -Caveat ('time: of unknown zone (' + $time.Label + ')') }
        if ($row['Placement'] -ceq 'KeptOnMargin') { Add-RowCaveat -Row $row -Caveat ('time: kept on the date window''s margin (' + $placed.MarginLabel + ')') }
    }
    $Run.Rows = $made.Rows
    $Run.RecordCounts = Get-RecordCount -Records $Run.Records -Rows $made.Rows -Traces $tracesByKind -JoinRules $JoinRules `
        -BroaderActions $broaderByNarrower -PairsLeftApart $Run.PairsLeftApart -NoKindRecords $Run.NoKindRecords `
        -RepeatedEventRecords $Run.RepeatedEventRecords -NoProgramRuns $Run.NoProgramRuns -NoProgramBamValues $Run.NoProgramBamValues -RepeatedBamValues $Run.RepeatedBamValues `
        -NoLaunches $Run.NoLaunches -RepeatedLaunches $Run.RepeatedLaunches -UseRowCounts $Run['UseRowCounts'] -UsesOfRun $Run['UsesOfRun']
}
