# SPDX-License-Identifier: 0BSD
# Copyright (C) 2026 by outis
#
# Functions of noctuary, read by noctuary.ps1; not a script to run.

# Stage 2: 2-taken-in
# Windows writes some records as a part of another act, such as the network
# logon before a Remote Desktop logon. A row all of whose records are such is
# folded into the row of that act ($TakenInRules): its records stand among
# that row's CrossReferences, marked TakenIn, and it has no row of its own. So
# are those of a process's exit, on the row of its start, a task's update
# written with its creation, on the creation's, and the errors logged in a
# PowerShell engine, on the row of its start.
function Get-ShowingRecord {
    # The records of one kind that show a kind of action or a narrower one in
    # a row of theirs: @{ Records; RowOf }, a List of records and a record's Id
    # to its row's place in $Run.Rows. -Shown: for each kind of record, the
    # @{ Row; Actions; Record } of each that shows its row's action.
    # -BroaderActions: table by Narrower. Pure.
    param($Shown, [string]$RecordKind, [string]$Action, $BroaderActions)
    $records = [System.Collections.Generic.List[object]]::new()
    $rowOf = [System.Collections.Generic.Dictionary[int, int]]::new()
    $isOf = [System.Collections.Generic.Dictionary[string, bool]]::new() # a kind of action to whether it is -Action or a narrower one
    if ($Shown.ContainsKey($RecordKind)) {
        foreach ($one in $Shown[$RecordKind]) {
            foreach ($name in $one['Actions']) {
                if (-not $isOf.ContainsKey($name)) { $isOf[$name] = (Get-ActionAndBroader -Action $name -BroaderActions $BroaderActions).Contains($Action) }
                if (-not $isOf[$name] -or $rowOf.ContainsKey($one['Record']['Id'])) { continue }
                $rowOf[$one['Record']['Id']] = $one['Row']
                $records.Add($one['Record'])
            }
        }
    }
    return @{ Records = $records; RowOf = $rowOf }
}

function Find-NextRecord {
    # For each of -Records the first of -Candidates after it, whatever else the
    # rule asks: object[], $null where there is none, or its order cannot be
    # told. -Rule: a row of $TakenInRules as Get-TakenInPair pairs by it, First
    # 'by time': of the same value in
    # the rule's own fields, within its window; or 'by record number': in the
    # same file, a record with no number or a recovered one, whose number says
    # nothing, left out. -Records are on the side the rule has first. Pure.
    param([System.Collections.Generic.List[object]]$Records, [System.Collections.Generic.List[object]]$Candidates, [hashtable]$Rule, $IdentifierValues, [hashtable]$HostClock)
    $next = [object[]]::new($Records.Count)
    if ($Rule['First'] -ceq 'by time') {
        $byTime = $Rule.Clone()
        foreach ($field in 'AlsoEqual', 'NotDiffering') { $byTime[$field] = $NoStrings }
        $side = 'right'
        if ($Rule['Order'] -ceq 'left first') { $side = 'left' }
        $answer = Find-PairedRecord -Seeds $Records -Candidates $Candidates -Rule $byTime -SeedSide $side -IdentifierValues $IdentifierValues -HostClock $HostClock
        for ($i = 0; $i -lt $Records.Count; $i++) { if ($null -ne $answer['Partners'][$i]) { $next[$i] = $answer['Partners'][$i][0] } }
        return ,$next
    }

    # Every record by its position, -Records before -Candidates, under its file.
    $all = [System.Collections.Generic.List[object]]::new($Records)
    $all.AddRange($Candidates)
    $byFile = [System.Collections.Generic.Dictionary[object, System.Collections.Generic.List[int]]]::new()
    for ($i = 0; $i -lt $all.Count; $i++) {
        if ($all[$i]['RecordNumber'] -lt 0 -or $all[$i]['Recovered'] -cne '') { continue }
        if (-not $byFile.ContainsKey($all[$i]['File'])) { $byFile[$all[$i]['File']] = [System.Collections.Generic.List[int]]::new() }
        $byFile[$all[$i]['File']].Add($i)
    }
    foreach ($positions in $byFile.Values) {
        $inOrder = $positions.ToArray()
        $numbers = [long[]]::new($inOrder.Length)
        for ($i = 0; $i -lt $inOrder.Length; $i++) { $numbers[$i] = $all[$inOrder[$i]]['RecordNumber'] }
        [Array]::Sort($numbers, $inOrder)
        # From the last back: the candidate met last is the next one.
        $after = $null
        for ($i = $inOrder.Length - 1; $i -ge 0; $i--) {
            if ($inOrder[$i] -ge $Records.Count) { $after = $all[$inOrder[$i]] } else { $next[$inOrder[$i]] = $after }
        }
    }
    return ,$next
}

function Get-SpanPair {
    # What a row of $TakenInRules with Between ties, in Get-TakenInPair's form. A
    # span goes from a row's record of the first of the two kinds to its record
    # of the second, both ends in. The one left record in it ties the row's own
    # record of the right kind, or, where that is a third kind, each one of the
    # span's process and boot that lies in it. Nothing is tied where two left
    # records may lie in a span, those outside the date window among them, where
    # one may lie in two spans, or where the place or the boot of one to be tied
    # is not known; a left record with no time counts in no span. None of these
    # is NotSettled: another rule may tie the record all the same. Pure.
    param([hashtable]$Rule, [hashtable]$Given)
    $answer = @{ Pairs = [System.Collections.Generic.List[object]]::new(); NotSettled = [System.Collections.Generic.List[object]]::new() }
    if (-not $Given['RecordsByKind'].ContainsKey($Rule['LeftKind'])) { return $answer }
    $opens, $closes = $Rule['Between']
    $openOf = [System.Collections.Generic.Dictionary[int, object]]::new() # a row's place to its record of the first kind
    foreach ($one in $Given['Shown'][$opens]) { $openOf[$one['Row']] = $one['Record'] }
    $rowOfSpan = [System.Collections.Generic.List[int]]::new()
    $first = [System.Collections.Generic.List[object]]::new()
    $last = [System.Collections.Generic.List[object]]::new()
    foreach ($one in $Given['Shown'][$closes]) {
        if ($openOf.ContainsKey($one['Row'])) { $rowOfSpan.Add($one['Row']); $first.Add($openOf[$one['Row']]); $last.Add($one['Record']) }
    }
    $lefts = [System.Collections.Generic.List[object]]::new($Given['RecordsByKind'][$Rule['LeftKind']])
    # Another of the same event may be the span's own: one whose text was not
    # read in parts (Add-DataPart), or whose header names its process, which
    # the left kind's does not. It counts in a span, and ties nothing.
    foreach ($record in $Given['RecordsByKind'][$lefts[0]['Kinds'][0]]) {
        $fields = $record['Fields']
        if (($fields.ContainsKey('Data') -and -not $fields.ContainsKey('DataAllNamed')) -or $fields.ContainsKey('Header/ProcessId')) { $lefts.Add($record) }
    }
    # Every place of each one's time, long[], ascending, empty for none.
    $timePlaces = $CompiledHelperTypes['TimePlaces']::new($Given['HostClock'], $SameActSeconds)
    $leftPlaces = [object[]]::new($lefts.Count)
    for ($i = 0; $i -lt $lefts.Count; $i++) { $leftPlaces[$i] = $timePlaces.Of($lefts[$i], $Rule['LeftTime']) }
    $firstPlaces = [object[]]::new($rowOfSpan.Count)
    $lastPlaces = [object[]]::new($rowOfSpan.Count)
    for ($s = 0; $s -lt $rowOfSpan.Count; $s++) {
        $firstPlaces[$s] = $timePlaces.Of($first[$s], $Rule['RightTime'])
        $lastPlaces[$s] = $timePlaces.Of($last[$s], $Rule['RightTime'])
    }

    # Every place of every left record in order, and which are in each span.
    $places = [System.Collections.Generic.List[long]]::new()
    $owners = [System.Collections.Generic.List[int]]::new()
    for ($i = 0; $i -lt $lefts.Count; $i++) { foreach ($place in $leftPlaces[$i]) { $places.Add($place); $owners.Add($i) } }
    $inOrder = $places.ToArray()
    $ownerOf = $owners.ToArray()
    [Array]::Sort($inOrder, $ownerOf)
    $within = [object[]]::new($rowOfSpan.Count)
    $spansOf = [int[]]::new($lefts.Count)
    for ($s = 0; $s -lt $rowOfSpan.Count; $s++) {
        $within[$s] = [System.Collections.Generic.HashSet[int]]::new()
        if ($firstPlaces[$s].Length -eq 0 -or $lastPlaces[$s].Length -eq 0) { continue }
        $from = $firstPlaces[$s][0]
        $to = $lastPlaces[$s][-1]
        $n = [Array]::BinarySearch($inOrder, $from)
        if ($n -lt 0) { $n = -bnot $n }
        while ($n -gt 0 -and $inOrder[$n - 1] -eq $from) { $n-- }
        for (; $n -lt $inOrder.Length -and $inOrder[$n] -le $to; $n++) { if ($within[$s].Add($ownerOf[$n])) { $spansOf[$ownerOf[$n]]++ } }
    }

    # The records that may go, by the process their header names.
    $ofLeft = Get-ShowingRecord -Shown $Given['Shown'] -RecordKind $Rule['LeftKind'] -Action $Rule['Action'] -BroaderActions $Given['BroaderActions']
    $ofRight = Get-ShowingRecord -Shown $Given['Shown'] -RecordKind $Rule['RightKind'] -Action $Rule['RightAction'] -BroaderActions $Given['BroaderActions']
    $rights = $ofRight['Records']
    $rightPlaces = [object[]]::new($rights.Count)
    $byProcess = [System.Collections.Generic.Dictionary[string, System.Collections.Generic.List[int]]]::new()
    for ($i = 0; $i -lt $rights.Count; $i++) {
        $rightPlaces[$i] = $timePlaces.Of($rights[$i], $Rule['RightTime'])
        $process = [string]$rights[$i]['Fields']['Header/ProcessId']
        if (-not $byProcess.ContainsKey($process)) { $byProcess[$process] = [System.Collections.Generic.List[int]]::new() }
        $byProcess[$process].Add($i)
    }
    $ofSpanAlone = $Rule['Between'] -ccontains $Rule['RightKind']

    for ($s = 0; $s -lt $rowOfSpan.Count; $s++) {
        if ($within[$s].Count -ne 1) { continue }
        $at = @($within[$s])[0]
        $left = $lefts[$at]
        $boot = $left['BootSpan']
        if ($spansOf[$at] -ne 1 -or -not $ofLeft['RowOf'].ContainsKey($left['Id'])) { continue }
        if ($leftPlaces[$at].Length -ne 1 -or $firstPlaces[$s].Length -ne 1 -or $lastPlaces[$s].Length -ne 1) { continue }
        if ($boot -lt 0 -or $first[$s]['BootSpan'] -ne $boot -or $last[$s]['BootSpan'] -ne $boot) { continue }
        $process = [string]$first[$s]['Fields']['Header/ProcessId']
        if (-not $byProcess.ContainsKey($process)) { continue }
        foreach ($i in $byProcess[$process]) {
            $record = $rights[$i]
            $row = $ofRight['RowOf'][$record['Id']]
            if ($ofSpanAlone -and $row -ne $rowOfSpan[$s]) { continue }
            if ($record['BootSpan'] -ne $boot -or $rightPlaces[$i].Length -ne 1) { continue }
            $place = $rightPlaces[$i][0]
            if ($place -lt $firstPlaces[$s][0] -or $place -gt $lastPlaces[$s][0]) { continue }
            $answer['Pairs'].Add(@{ Rule = $Rule; Left = $left; Record = $record; Distance = [Math]::Abs($place - $leftPlaces[$at][0]); Row = $row; Taker = $ofLeft['RowOf'][$left['Id']] })
        }
    }
    return $answer
}

function Get-TakenInPair {
    # What one row of $TakenInRules ties: @{ Pairs; NotSettled }. Pairs: a List
    # of @{ Rule; Row; Record; Taker; Left; Distance }, one for each record that
    # is a part of another row's act: its own row's place and the record, that
    # row's place and the record there it is tied to, and the ticks between.
    # NotSettled: a List of the records whose nearest taker cannot be told. Each
    # goes to its nearest taker; where the table has Choice 'nearest', one record
    # of an act takes the nearest alone. A rule with Between is Get-SpanPair's.
    # -Given: @{ Shown; BroaderActions;
    # IdentifierValues; SpecialValues; FieldRoles; HostClock; RecordsByKind;
    # WindowsPlaces; HostName }, the first as Get-ShowingRecord has it, WindowsPlaces
    # Get-WindowsPlace's by installation. Pure.
    param([hashtable]$Rule, [hashtable]$Given)
    if ($Rule['Between'].Count -gt 0) { return Get-SpanPair -Rule $Rule -Given $Given }
    $answer = @{ Pairs = [System.Collections.Generic.List[object]]::new(); NotSettled = [System.Collections.Generic.List[object]]::new() }
    $ofLeft = Get-ShowingRecord -Shown $Given['Shown'] -RecordKind $Rule['LeftKind'] -Action $Rule['Action'] -BroaderActions $Given['BroaderActions']
    $ofRight = Get-ShowingRecord -Shown $Given['Shown'] -RecordKind $Rule['RightKind'] -Action $Rule['RightAction'] -BroaderActions $Given['BroaderActions']
    if ($ofLeft['Records'].Count -eq 0 -or $ofRight['Records'].Count -eq 0) { return $answer }
    $lefts = [System.Collections.Generic.List[object]]::new()
    foreach ($record in $ofLeft['Records']) {
        if ($Rule['OtherHostIn'] -cne '' -and
            -not (Test-FieldNamesOtherHost -Record $record -Field $Rule['OtherHostIn'] -SpecialValues $Given['SpecialValues'] -FieldRoles $Given['FieldRoles'] -HostName $Given['HostName'])) { continue }
        $lefts.Add($record)
    }
    $programs = [System.Collections.Generic.HashSet[string]]::new([string[]]$Rule['WindowsPrograms'], [System.StringComparer]::OrdinalIgnoreCase)
    $rights = [System.Collections.Generic.List[object]]::new()
    foreach ($record in $ofRight['Records']) {
        if ($programs.Count -gt 0 -and
            -not (Test-WindowsProgram -Path ([string]$record['Fields'][$Rule['ProgramField']]) -Programs $programs -Place $Given['WindowsPlaces'][$record['Installation']])) { continue }
        # A value that names nobody is held of some fields alone, by $SpecialValues.
        $value = $record['Fields'][$Rule['RightField']]
        if ($value -is [string] -and (Get-HostValueMeaning -Kinds $record['Kinds'] -Field $Rule['RightField'] -Value $value -SpecialValues $Given['SpecialValues']) -ceq 'no value') { continue }
        $rights.Add($record)
    }
    if ($lefts.Count -eq 0 -or $rights.Count -eq 0) { return $answer }

    # A record that folds asks for its nearest taker, whatever Choice says.
    $nearest = $Rule.Clone()
    $nearest['Choice'] = 'nearest'
    $nearest['BeforeLeftField'] = ''
    $nearest['NotAcross'] = ''
    $pairing = @{ IdentifierValues = $Given['IdentifierValues']; HostClock = $Given['HostClock'] }
    $takers = Find-PairedRecord -Seeds $rights -Candidates $lefts -Rule $nearest -SeedSide 'right' @pairing

    # And the other way round: a taker's Id to its place in -Seeds there.
    $taken = $null
    $placeOfLeft = [System.Collections.Generic.Dictionary[int, int]]::new()
    for ($i = 0; $i -lt $lefts.Count; $i++) { $placeOfLeft[$lefts[$i]['Id']] = $i }
    if ($Rule['Choice'] -ceq 'nearest') { $taken = Find-PairedRecord -Seeds $lefts -Candidates $rights -Rule $nearest -SeedSide 'left' @pairing }

    # The first record after the earlier of the two, by that one's Id: also one
    # that is in no row, or that no rule takes.
    $nextOf = $null
    $earlier = 'Record'
    if ($Rule['First'] -cne '') {
        $askers = $rights
        if ($Rule['Order'] -ceq 'left first') { $askers = $lefts; $earlier = 'Left' }
        $candidates = [System.Collections.Generic.List[object]]::new()
        foreach ($kind in $Rule['FirstOf']) { if ($Given['RecordsByKind'].ContainsKey($kind)) { $candidates.AddRange($Given['RecordsByKind'][$kind]) } }
        $next = Find-NextRecord -Records $askers -Candidates $candidates -Rule $nearest @pairing
        $nextOf = [System.Collections.Generic.Dictionary[int, object]]::new()
        for ($i = 0; $i -lt $askers.Count; $i++) { $nextOf[$askers[$i]['Id']] = $next[$i] }
    }

    for ($i = 0; $i -lt $rights.Count; $i++) {
        if ($takers['Undetermined'][$i]) { $answer['NotSettled'].Add($rights[$i]); continue }
        if ($null -eq $takers['Partners'][$i]) { continue }
        $pair = @{ Rule = $Rule; Left = $takers['Partners'][$i][0]; Record = $rights[$i]; Distance = $takers['Distances'][$i] }
        $pair['Row'] = $ofRight['RowOf'][$pair['Record']['Id']]
        $pair['Taker'] = $ofLeft['RowOf'][$pair['Left']['Id']]
        if ($null -ne $taken) {
            $at = $placeOfLeft[$pair['Left']['Id']]
            if ($taken['Undetermined'][$at]) { $answer['NotSettled'].Add($rights[$i]); continue }
            if ($null -eq $taken['Partners'][$at] -or $taken['Partners'][$at][0]['Id'] -ne $pair['Record']['Id']) { continue }
        }
        if ($null -ne $nextOf) {
            $later = 'Left'
            if ($earlier -ceq 'Left') { $later = 'Record' }
            $first = $nextOf[$pair[$earlier]['Id']]
            if ($null -eq $first -or $first['Id'] -ne $pair[$later]['Id']) { continue }
        }
        $answer['Pairs'].Add($pair)
    }
    return $answer
}

function Select-TakenInPair {
    # Of the pairs of all rules the one of each record: a Dictionary, the Id of
    # the record taken in to its pair. The nearest taker's; a record that two
    # rows are as near to has none, nor one where the clock was set back over
    # any of the records and so which is the nearer cannot be told, nor one of
    # -NotSettled. Pure.
    param($Pairs, $NotSettled, [hashtable]$HostClock)
    $pairOf = [System.Collections.Generic.Dictionary[int, object]]::new()
    $inDoubt = [System.Collections.Generic.HashSet[int]]::new()
    foreach ($record in $NotSettled) { $null = $inDoubt.Add($record['Id']) }
    $asNear = [System.Collections.Generic.HashSet[int]]::new()
    foreach ($pair in $Pairs) {
        $id = $pair['Record']['Id']
        if (-not $pairOf.ContainsKey($id)) { $pairOf[$id] = $pair; continue }
        $other = $pairOf[$id]
        if ($pair['Taker'] -ne $other['Taker']) {
            foreach ($one in @($pair, 'Record', 'RightTime'), @($pair, 'Left', 'LeftTime'), @($other, 'Left', 'LeftTime')) {
                if (Test-SeveralPlace -Record $one[0][$one[1]] -Field $one[0]['Rule'][$one[2]] -HostClock $HostClock) { $null = $inDoubt.Add($id) }
            }
            if ($pair['Distance'] -eq $other['Distance']) { $null = $asNear.Add($id) }
        }
        if ($pair['Distance'] -lt $other['Distance']) { $pairOf[$id] = $pair; $null = $asNear.Remove($id) }
    }
    $inDoubt.UnionWith($asNear)
    foreach ($id in $inDoubt) { $null = $pairOf.Remove($id) }
    return ,$pairOf
}

function Add-ProcessExitPair {
    # Adds to -PairOf (Select-TakenInPair's) the records of each process's exit
    # whose start has a row that shows it, by -ProcessExits (Get-ProcessExitPair's).
    # The records of one row are one exit, so that one of them tied is enough for
    # the others that show it; none is added where they name two starts, or one
    # that has no such row.
    param($Rows, $PairOf, $ProcessExits)
    if ($ProcessExits.Count -eq 0) { return }
    $startOf = [System.Collections.Generic.Dictionary[int, object]]::new() # an exit's Id to its start
    foreach ($pair in $ProcessExits) { $startOf[$pair['Exit']['Id']] = $pair['Start'] }
    $startActions = Get-ActionAndNarrower -Action 'process created' -BroaderActions $BroaderActions
    $rowOfStart = [System.Collections.Generic.Dictionary[int, int]]::new() # a start's Id to its row's place
    for ($i = 0; $i -lt $Rows.Count; $i++) {
        # Not a logon's row, to which a 4688 can add.
        if (-not $startActions.Overlaps([string[]]$Rows[$i]['Actions'])) { continue }
        foreach ($record in $Rows[$i]['Records']) { $rowOfStart[$record['Id']] = $i }
    }
    for ($i = 0; $i -lt $Rows.Count; $i++) {
        $row = $Rows[$i]
        if ($row['Actions'] -cnotcontains 'process exited') { continue }
        $start = $null
        $takers = [System.Collections.Generic.HashSet[int]]::new() # -1 for a start with no row
        foreach ($record in $row['Records']) {
            if (-not $startOf.ContainsKey($record['Id'])) { continue }
            $start = $startOf[$record['Id']]
            $taker = -1
            if ($rowOfStart.ContainsKey($start['Id'])) { $taker = $rowOfStart[$start['Id']] }
            $null = $takers.Add($taker)
        }
        if ($takers.Count -ne 1 -or $takers.Contains(-1)) { continue }
        for ($n = 0; $n -lt $row['Records'].Count; $n++) {
            if ($row['Traces'][$n]['Part'] -cne 'foundational') { continue }
            $rule = @{ Name = $ProcessExit['Name']; Via = $ProcessExit['Via']; RightKind = $row['Traces'][$n]['RecordKind']; Brings = $ProcessExit['Brings'] }
            $PairOf[$row['Records'][$n]['Id']] = @{ Rule = $rule; Row = $i; Record = $row['Records'][$n]; Taker = $rowOfStart[$start['Id']]; Left = $start }
        }
    }
}

function Add-TimerWakePair {
    # Adds to -PairOf (Select-TakenInPair's) the records of each timer's wake of
    # -Wakes (Get-TimerWake) after which the host went into hibernation, taken
    # in by the row of that entry: one act, the host passing from sleep into
    # hibernation. The wake's times of $TimerWake.Times go to that row's
    # OtherTimes, so that Details give them as times: a cross-reference brings a
    # value as its text. No sleep time the report does not give is brought.
    param($Rows, $PairOf, $Wakes)
    $placeOf = [System.Collections.Generic.Dictionary[int, int]]::new() # a record's Id to its row's place
    for ($i = 0; $i -lt $Rows.Count; $i++) { foreach ($record in $Rows[$i]['Records']) { $placeOf[$record['Id']] = $i } }
    foreach ($wake in $Wakes) {
        if ($null -eq $wake['Again'] -or $wake['Again']['Action'] -cne $TimerWake['TakenInBy']) { continue }
        $entry = $wake['Again']['Record']
        if (-not $placeOf.ContainsKey($entry['Id']) -or $Rows[$placeOf[$entry['Id']]]['Actions'] -cnotcontains $TimerWake['TakenInBy']) { continue }
        $taker = $placeOf[$entry['Id']]
        $leftOut = $NoStrings
        foreach ($record in $wake['Records']) {
            if ($record['Kinds'] -ccontains $TimerWake['ReportKind'] -and (Test-SleepNotTimed -Record $record)) { $leftOut = $TimerWake['NoSleepFields'] }
        }
        $brings = [string[]]@($TimerWake['Brings'] | Where-Object { $leftOut -cnotcontains $_ })
        $labels = @(foreach ($field in $TimerWake['Times']) { if ($leftOut -cnotcontains $field) { 'EvtxECmd Payload ' + $field } })
        $place = $placeOf[$wake['Records'][0]['Id']]
        $row = $Rows[$place]
        $times = @(@{ Time = $row['Time']; KnownUtc = $row['TimeKnownUtc']; Label = $row['TimeLabel'] }) + @($row['OtherTimes'])
        $Rows[$taker]['OtherTimes'] = [object[]]($Rows[$taker]['OtherTimes'] + @($times | Where-Object { $labels -ccontains $_['Label'] }))
        for ($n = 0; $n -lt $row['Records'].Count; $n++) {
            if ($row['Traces'][$n]['Part'] -cne 'foundational') { continue }
            $rule = @{ Name = $TimerWake['Name']; Via = $TimerWake['Via']; RightKind = $row['Traces'][$n]['RecordKind']; Brings = $brings }
            $PairOf[$row['Records'][$n]['Id']] = @{ Rule = $rule; Row = $place; Record = $row['Records'][$n]; Taker = $taker; Left = $entry }
        }
    }
}

function Add-TaskUpdatePair {
    # Adds to -PairOf (Select-TakenInPair's) the 140 of each update that is part
    # of its task's creation (Find-CreationOfUpdate), where a row shows that
    # creation. None of a task one of whose changes has no time that can be
    # read: a deletion may lie between. Nor where the clock was set back over
    # the update, or over a creation or deletion of the task: how far apart
    # they are, or their order, is then open. A 4702 of the update is not added, so
    # that its row, which names who updated, stays whole. -Changes:
    # Get-TaskChangeList's.
    param($Rows, $PairOf, [hashtable]$Changes, [int]$BesideSeconds)
    $rowOfCreation = [System.Collections.Generic.Dictionary[int, int]]::new() # a creation's record's Id to its row's place
    $rowOfUpdate = [System.Collections.Generic.Dictionary[int, int]]::new() # an update's 140's Id to its row's place
    for ($i = 0; $i -lt $Rows.Count; $i++) {
        $row = $Rows[$i]
        if ($row['Actions'] -ccontains 'scheduled task created') {
            foreach ($record in $row['Records']) { $rowOfCreation[$record['Id']] = $i }
        }
        if ($row['Actions'] -cnotcontains 'scheduled task updated') { continue }
        for ($n = 0; $n -lt $row['Records'].Count; $n++) {
            if ($row['Traces'][$n]['RecordKind'] -ceq $TaskUpdate['RecordKind']) { $rowOfUpdate[$row['Records'][$n]['Id']] = $i }
        }
    }
    if ($rowOfCreation.Count -eq 0 -or $rowOfUpdate.Count -eq 0) { return }
    $rule = @{ Name = $TaskUpdate['Name']; Via = $TaskUpdate['Via']; RightKind = $TaskUpdate['RecordKind']; Brings = $TaskUpdate['Brings'] }
    foreach ($task in $Changes['ByTask'].Keys) {
        if ($Changes['NotPlaced'].Contains($task)) { continue }
        # All that the test reads: a task is updated far more often than made.
        $bounds = @(foreach ($change in $Changes['ByTask'][$task]) { if ($change['Created'] -or $change['Deleted']) { $change } })
        if ($bounds.Count -eq 0 -or @($bounds | Where-Object { $_['First'] -ne $_['Last'] }).Count -gt 0) { continue }
        foreach ($update in $Changes['ByTask'][$task]) {
            if (-not $update['Updated'] -or $update['First'] -ne $update['Last']) { continue }
            $creation = Find-CreationOfUpdate -Changes $bounds -Update $update -BesideSeconds $BesideSeconds
            if ($null -eq $creation -or -not $rowOfCreation.ContainsKey($creation['Record']['Id'])) { continue }
            foreach ($record in $update['Records']) {
                if (-not $rowOfUpdate.ContainsKey($record['Id'])) { continue }
                $PairOf[$record['Id']] = @{ Rule = $rule; Row = $rowOfUpdate[$record['Id']]; Record = $record; Taker = $rowOfCreation[$creation['Record']['Id']]; Left = $creation['Record'] }
            }
        }
    }
}

function Get-EngineErrorRow {
    # The rows of errors logged in one PowerShell engine by that engine: a List
    # of @{ Engine; Errors }, Engine the place of the row of its start, -1 where
    # no 400 is tied to it, which are then those of one runspace; Errors the
    # places of its errors' rows, in their order. Left out is an error whose
    # time cannot be read, and with no engine tied, one that names no runspace.
    # -Reference: the row of $CrossReferences that ties the two. Pure.
    param($Rows, [hashtable]$Reference, $IdentifierValues, [hashtable]$HostClock)
    $rowOfEngine = [System.Collections.Generic.Dictionary[int, int]]::new() # a 400's Id to its row's place
    $engines = [System.Collections.Generic.List[object]]::new()
    $errors = [System.Collections.Generic.List[object]]::new()
    $rowOfError = [System.Collections.Generic.List[int]]::new()
    for ($i = 0; $i -lt $Rows.Count; $i++) {
        $record = $Rows[$i]['Records'][0]
        if ($Rows[$i]['Actions'] -ccontains $EngineError['EngineAction']) { $rowOfEngine[$record['Id']] = $i; $engines.Add($record) }
        elseif ($Rows[$i]['Actions'] -ccontains $EngineError['Action'] -and $null -ne $Rows[$i]['Time']) { $errors.Add($record); $rowOfError.Add($i) }
    }
    $groups = [System.Collections.Generic.List[object]]::new()
    if ($errors.Count -eq 0) { return ,$groups }
    $tied = Find-PairedRecord -Seeds $errors -Candidates $engines -Rule $Reference -SeedSide 'left' -IdentifierValues $IdentifierValues -HostClock $HostClock
    $groupOf = [System.Collections.Generic.Dictionary[string, object]]::new([System.StringComparer]::OrdinalIgnoreCase)
    foreach ($place in (0..($errors.Count - 1) | Sort-Object -Property { $Rows[$rowOfError[$_]]['OrderTicks'] }, { $errors[$_]['RecordNumber'] })) {
        $engine = -1
        $key = [string]$errors[$place]['Fields'][$Reference['LeftField']]
        if ($null -ne $tied['Partners'][$place]) { $engine = $rowOfEngine[$tied['Partners'][$place][0]['Id']]; $key = "row $engine" }
        if ($key -ceq '') { continue }
        if (-not $groupOf.ContainsKey($key)) {
            $groupOf[$key] = @{ Engine = $engine; Errors = [System.Collections.Generic.List[int]]::new() }
            $groups.Add($groupOf[$key])
        }
        $groupOf[$key]['Errors'].Add($rowOfError[$place])
    }
    return ,$groups
}

function Add-EngineErrorPair {
    # Adds to -PairOf (Select-TakenInPair's) the record of each error of -Groups
    # (Get-EngineErrorRow's), taken in by the row of its engine's start, or with
    # none by that of the engine's first error; a script that an antivirus
    # blocked is an act of its own and stays. The row that takes them has them
    # all counted in EngineErrors (src\Row.cs), those blocked among them, and
    # cites each of these; blocked ones alone, with no engine tied, have no count.
    param($Rows, $PairOf, $Groups)
    foreach ($group in $Groups) {
        $blocked = [System.Collections.Generic.HashSet[int]]::new()
        foreach ($place in $group['Errors']) {
            $errorId = $Rows[$place]['Records'][0]['Fields'][$EngineError['ErrorField']]
            if ($errorId -is [string] -and $errorId.StartsWith($EngineError['Blocked'], [StringComparison]::Ordinal)) { $null = $blocked.Add($place) }
        }
        $first = $Rows[$group['Errors'][0]]
        $last = $Rows[$group['Errors'][$group['Errors'].Count - 1]]
        $taker = $group['Engine']
        if ($taker -lt 0) {
            if ($blocked.Count -eq $group['Errors'].Count) { continue }
            $taker = @($group['Errors'] | Where-Object { -not $blocked.Contains($_) })[0]
        }
        $Rows[$taker]['EngineErrors'] = @{
            RecordKind = $EngineError['RecordKind']; Count = $group['Errors'].Count; Blocked = $blocked.Count
            First = @{ Time = $first['Time']; KnownUtc = $first['TimeKnownUtc'] }; Last = @{ Time = $last['Time']; KnownUtc = $last['TimeKnownUtc'] }
            FirstRecord = $(if ($group['Engine'] -ge 0) { $first['Records'][0] } else { $null })
        }
        $rule = @{ Name = $EngineError['Name']; Via = $EngineError['Via']; RightKind = $EngineError['RecordKind']; Brings = $NoStrings }
        foreach ($place in $group['Errors']) {
            if ($place -eq $taker) { continue }
            $record = $Rows[$place]['Records'][0]
            if ($blocked.Contains($place)) {
                Add-RowCrossReference -Row $Rows[$taker] -Entry @{ Record = $record; RecordKind = $EngineError['RecordKind']; Via = $EngineError['Via']; Brings = $NoStrings }
                continue
            }
            $PairOf[$record['Id']] = @{ Rule = $rule; Row = $place; Record = $record; Taker = $taker; Left = $Rows[$taker]['Records'][0] }
        }
    }
}

function Get-LastTaker {
    # The place of the row that a row's records end up on: its own where it
    # stays, which is where one of its records that show its action is no part
    # of another act, or they go to two rows or back to it; else its taker's, or
    # that one's own. -PairOf: Select-TakenInPair's. -LastOf: int[], the answers
    # by place, -1 for one not asked yet, filled here.
    param([int]$Place, $Rows, $PairOf, [int[]]$LastOf)
    if ($LastOf[$Place] -ge 0) { return $LastOf[$Place] }
    $LastOf[$Place] = $Place
    $row = $Rows[$Place]
    $last = $Place
    for ($i = 0; $i -lt $row['Records'].Count; $i++) {
        if ($row['Traces'][$i]['Part'] -cne 'foundational') { continue }
        $id = $row['Records'][$i]['Id']
        if (-not $PairOf.ContainsKey($id)) { return $Place }
        $of = Get-LastTaker -Place $PairOf[$id]['Taker'] -Rows $Rows -PairOf $PairOf -LastOf $LastOf
        if ($of -eq $Place -or ($last -ne $Place -and $of -ne $last)) { return $Place }
        $last = $of
    }
    $LastOf[$Place] = $last
    return $last
}

function Join-TakenInRow {
    # Folds each row whose every record that shows its action is a part of one
    # other row's act (Get-LastTaker) into that row: all its records become
    # entries of that one's CrossReferences with TakenIn, and its caveats on a
    # record go with them, not those on its time or host. Any other row stays
    # whole. @{ Rows; Counts }: a List of the rows left, in their order, and the
    # rows folded, by the name of the rule that ties the first such record of each.
    # Of a row's entries whose rule brings TimeCreated, the latest of each Via
    # alone has Label and Time, as Get-CrossReference gives them; no connection's
    # end that was not written after the row's own time, and no logon session's end
    # that came with a logon taken in. A network logon that keeps
    # its row is no connection: its logoff there is its own session's end
    # ($NetworkLogonEndedVia), with AtMostTicks, the longest it can have lasted,
    # where the host's clock tells both places. Of a process's exit one entry has
    # them, the Security log's before Sysmon's. -PairOf: Select-TakenInPair's,
    # with Add-ProcessExitPair's, Add-TaskUpdatePair's and Add-EngineErrorPair's.
    # Changes the rows it is given alone.
    param($Rows, $PairOf, [string[]]$RuleNames, $UtcFields, [hashtable]$HostClock)
    $counts = [ordered]@{}
    foreach ($name in $RuleNames) { $counts[$name] = 0 }
    $lastOf = [int[]]::new($Rows.Count)
    for ($i = 0; $i -lt $lastOf.Length; $i++) { $lastOf[$i] = -1 }
    $entriesOf = [System.Collections.Generic.Dictionary[int, System.Collections.Generic.List[object]]]::new()
    $going = [System.Collections.Generic.HashSet[int]]::new()
    foreach ($pair in $PairOf.Values) {
        if ((Get-LastTaker -Place $pair['Row'] -Rows $Rows -PairOf $PairOf -LastOf $lastOf) -ne $pair['Row']) { $null = $going.Add($pair['Row']) }
    }
    # In the order of their acts, which the rows of several kinds are not in.
    foreach ($place in ($going | Sort-Object -Property { $Rows[$_]['OrderTicks'] }, { $_ })) {
        $row = $Rows[$place]
        $taker = $lastOf[$place]
        if (-not $entriesOf.ContainsKey($taker)) { $entriesOf[$taker] = [System.Collections.Generic.List[object]]::new() }
        $firstRule = $null
        for ($i = 0; $null -eq $firstRule; $i++) { if ($row['Traces'][$i]['Part'] -ceq 'foundational') { $firstRule = $PairOf[$row['Records'][$i]['Id']]['Rule'] } }
        $counts[$firstRule['Name']]++
        for ($i = 0; $i -lt $row['Records'].Count; $i++) {
            $record = $row['Records'][$i]
            $entry = @{ Record = $record; RecordKind = $row['Traces'][$i]['RecordKind']; Via = $firstRule['Via']; Brings = $NoStrings; TakenIn = $true }
            if ($row['Traces'][$i]['Part'] -ceq 'foundational') {
                $rule = $PairOf[$record['Id']]['Rule']
                $entry['RecordKind'] = $rule['RightKind']
                $entry['Via'] = $rule['Via']
                if ($rule['Via'] -ceq $ConnectionEndedVia -and $PairOf[$record['Id']]['Taker'] -eq $taker) { $entry['Via'] = $NetworkLogonEndedVia }
                $entry['Brings'] = [string[]]$rule['Brings']
            }
            $entriesOf[$taker].Add($entry)
        }
        foreach ($caveat in $row['Caveats']) {
            if ($caveat.StartsWith('record: ', [StringComparison]::Ordinal)) { Add-RowCaveat -Row $Rows[$taker] -Caveat $caveat }
        }
    }
    if ($entriesOf.Count -gt 0) {
        $timePlaces = $CompiledHelperTypes['TimePlaces']::new($HostClock, $SameActSeconds)
        $timeFieldOf = Get-ProcessTimeField -ActionTraces $ActionTraces
    }
    foreach ($taker in $entriesOf.Keys) {
        $exited = $null
        foreach ($kind in $ProcessExit['Kinds']) {
            foreach ($entry in $entriesOf[$taker]) {
                if ($null -ne $exited -or $entry['Via'] -cne $ProcessExit['Via'] -or $entry['RecordKind'] -cne $kind) { continue }
                $time = Get-ProcessTime -Record $entry['Record'] -TimeFieldOf $timeFieldOf -UtcFields $UtcFields
                if ($null -eq $time['Time']) { continue }
                $exited = $entry
                $exited['Label'] = $ProcessExit['Label']
                $exited['Time'] = $time
            }
        }
        $latestOf = @{}
        foreach ($entry in $entriesOf[$taker]) {
            if ($entry['Brings'] -cnotcontains 'TimeCreated') { continue }
            if ($entry['Via'] -ceq $ConnectionEndedVia -and $entry['Record']['OrderTicks'] -le $Rows[$taker]['OrderTicks']) { continue }
            # The end of the session of a logon that the row took in, not of the row's own.
            if ($entry['Via'] -ceq $LogonSessionEndedVia -and $PairOf[$entry['Record']['Id']]['Taker'] -ne $taker) { continue }
            $latest = $latestOf[$entry['Via']]
            if ($null -eq $latest -or $entry['Record']['OrderTicks'] -gt $latest['Record']['OrderTicks']) { $latestOf[$entry['Via']] = $entry }
        }
        foreach ($latest in $latestOf.Values) {
            $latest['Label'] = $latest['Via'].Substring(0, 1).ToUpperInvariant() + $latest['Via'].Substring(1)
            $latest['Time'] = Get-RecordTime -Record $latest['Record'] -RecordKind $latest['RecordKind'] -Field 'TimeCreated' -UtcFields $UtcFields
            if ($latest['Via'] -cne $NetworkLogonEndedVia) { continue }
            $pair = $PairOf[$latest['Record']['Id']]
            $from = $timePlaces.Of($pair['Left'], $pair['Rule']['LeftTime'])
            $to = $timePlaces.Of($latest['Record'], $pair['Rule']['RightTime'])
            if ($from.Length -eq 1 -and $to.Length -eq 1) { $latest['AtMostTicks'] = [long]($to[0] - $from[0]) }
        }
        $Rows[$taker]['CrossReferences'] = [object[]]($Rows[$taker]['CrossReferences'] + $entriesOf[$taker].ToArray())
    }

    $left = [System.Collections.Generic.List[object]]::new($Rows.Count)
    for ($i = 0; $i -lt $Rows.Count; $i++) { if (-not $going.Contains($i)) { $left.Add($Rows[$i]) } }
    return @{ Rows = $left; Counts = $counts }
}

function Get-RecordWithTakenIn {
    # A row's own records and, after them, those taken in from rows that folded
    # into it: object[]. Pure.
    param($Row)
    $records = @($Row['Records']; foreach ($reference in $Row['CrossReferences']) { if ($reference['TakenIn']) { $reference['Record'] } })
    return ,$records
}

function Set-ActionOfSeveralRecords {
    # Gives a row of a broader action the narrower one of $ActionsOfSeveralRecords
    # that its records show together, those taken in among them.
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '',
        Justification = 'Changes objects in memory; nothing outside them.')]
    param($Rows, $RecordsByKind)
    foreach ($told in $ActionsOfSeveralRecords) {
        # Most runs hold no record of such a kind: their rows need not be read.
        if (@($told['RecordKinds'] | Where-Object { -not $RecordsByKind.ContainsKey($_) }).Count -gt 0) { continue }
        foreach ($row in $Rows) {
            if ($row['Actions'] -cnotcontains $told['Under']) { continue }
            $kinds = @(foreach ($record in (Get-RecordWithTakenIn -Row $row)) { $record['Kinds'] })
            if (@($told['RecordKinds'] | Where-Object { $kinds -cnotcontains $_ }).Count -gt 0) { continue }
            $row['Actions'] = [string[]]@(foreach ($action in $row['Actions']) { if ($action -ceq $told['Under']) { $told['Action'] } else { $action } })
        }
    }
}

function Invoke-TakenInRow {
    # The step 'taking in records': the rows of $Run.Rows that $TakenInRules fold
    # into another, those rules that hold on the host's release and role alone,
    # those of a process's exit, those of a task's update written with its
    # creation, those of a timer's wake, which it keeps in $Run.TimerWakes, and
    # those of an error in a PowerShell engine; then the actions that several
    # records of a row show together.
    # $Run.TakenIn: each rule's name, and those four, to the rows folded, 0 too.
    param([hashtable]$Run)
    $rows = $Run['Rows']
    $facts = $Run.HostFacts
    $release = [string]$facts['Release']
    # A client release tells the role as well (Get-HeldTrace).
    $hostRoles = $facts['Roles']
    if (Test-ClientRelease -Release $release) { $hostRoles = @('workstation') }
    $whyNot = @{} # a rule's name to why it does not hold on the host
    foreach ($rule in $TakenInRules) {
        if (-not (Test-RoleApplies -Roles $rule['Roles'] -HostRoles $hostRoles)) {
            $whyNot[$rule['Name']] = 'the host''s role: ' + $facts['RoleText']
        } elseif ($rule['Releases'].Count -gt 0 -and -not (Test-HeldOnRelease -Releases $rule['Releases'] -Release $release -ReadableReleases $ReadableReleases)) {
            $whyNot[$rule['Name']] = 'the host''s release: ' + $(if ($release -ceq '') { 'not determined' } else { $release })
        }
    }

    $pairs = [System.Collections.Generic.List[object]]::new()
    $notSettled = [System.Collections.Generic.List[object]]::new()
    $notSettledOf = @{}
    # With no clock no step has read a record.
    if ($null -ne $rows -and $rows.Count -gt 0 -and $null -ne $Run.HostClock) {
        $given = @{
            Shown = [System.Collections.Generic.Dictionary[string, System.Collections.Generic.List[object]]]::new(); RecordsByKind = $Run.RecordsByKind; HostClock = $Run.HostClock
            BroaderActions = Group-TableRow -Rows $BroaderActions -Field 'Narrower'; IdentifierValues = Group-TableRow -Rows $IdentifierValues -Field 'Identifier'
            SpecialValues = Group-TableRow -Rows $SpecialValues -Field 'RecordKind'; FieldRoles = Group-TableRow -Rows $FieldRoles -Field 'RecordKind'; HostName = $facts['Name']
            WindowsPlaces = @{
                current  = Get-WindowsPlace -RecordsByKind $Run.RecordsByKind -Installation 'current' -WindowsFolder $facts['SystemRoot']
                previous = Get-WindowsPlace -RecordsByKind $Run.RecordsByKind -Installation 'previous' `
                    -WindowsFolder (Get-PreviousSystemRoot -Readings $Run['HiveReadings'] -Records $Run['HiveRecords'])
            }
        }
        foreach ($rule in $TakenInRules) {
            foreach ($kind in @($rule['LeftKind'], $rule['RightKind']) + $rule['Between']) { if (-not $given['Shown'].ContainsKey($kind)) { $given['Shown'][$kind] = [System.Collections.Generic.List[object]]::new() } }
        }
        for ($i = 0; $i -lt $rows.Count; $i++) {
            $row = $rows[$i]
            for ($n = 0; $n -lt $row['Records'].Count; $n++) {
                if ($row['Traces'][$n]['Part'] -cne 'foundational') { continue }
                foreach ($kind in $row['Records'][$n]['Kinds']) {
                    if ($given['Shown'].ContainsKey($kind)) { $given['Shown'][$kind].Add(@{ Row = $i; Actions = $row['Actions']; Record = $row['Records'][$n] }) }
                }
            }
        }
        foreach ($rule in $TakenInRules) {
            if ($whyNot.ContainsKey($rule['Name'])) { continue }
            $found = Get-TakenInPair -Rule $rule -Given $given
            $pairs.AddRange($found['Pairs'])
            $notSettled.AddRange($found['NotSettled'])
            $notSettledOf[$rule['Name']] = $found['NotSettled'].Count
        }
    }
    $pairOf = Select-TakenInPair -Pairs $pairs -NotSettled $notSettled -HostClock $Run.HostClock
    if ($null -ne $rows -and $rows.Count -gt 0 -and $null -ne $Run.HostClock) {
        if ($null -eq $Run.ProcessExits) { $Run.ProcessExits = Get-ProcessExitPair -RecordsByKind $Run.RecordsByKind }
        Add-ProcessExitPair -Rows $rows -PairOf $pairOf -ProcessExits $Run.ProcessExits
        $Run.TimerWakes = Get-TimerWake -Rows $rows -RecordsByKind $Run.RecordsByKind -UtcFields $Run.HostClock['UtcFields']
        Add-TimerWakePair -Rows $rows -PairOf $pairOf -Wakes $Run.TimerWakes
        if ($null -ne $Run['SpanOccurrences']) {
            $changes = Get-TaskChangeList -Occurrences $Run['SpanOccurrences'] -HostClock $Run.HostClock
            Add-TaskUpdatePair -Rows $rows -PairOf $pairOf -Changes $changes -BesideSeconds (Get-TaskBesideSeconds -JoinRules $JoinRules)
        }
        $reference = @($CrossReferences | Where-Object { $_['LeftKind'] -ceq $EngineError['RecordKind'] })[0]
        Add-EngineErrorPair -Rows $rows -PairOf $pairOf -Groups (Get-EngineErrorRow -Rows $rows -Reference $reference -IdentifierValues $given['IdentifierValues'] -HostClock $Run.HostClock)
    }
    $utcFields = $null
    if ($null -ne $Run.HostClock) { $utcFields = $Run.HostClock['UtcFields'] }
    $folded = Join-TakenInRow -Rows $rows -PairOf $pairOf -RuleNames @(foreach ($rule in $TakenInRules) { $rule['Name'] }; $TaskUpdate['Name']; $TimerWake['Name']; $ProcessExit['Name']; $EngineError['Name']) -UtcFields $utcFields -HostClock $Run.HostClock
    $Run.Rows = $folded['Rows']
    if ($null -ne $Run.RecordsByKind) { Set-ActionOfSeveralRecords -Rows $Run.Rows -RecordsByKind $Run.RecordsByKind }
    $Run.TakenIn = $folded['Counts']
    Write-RunLogField 'Taken in' (@(foreach ($name in $Run.TakenIn.Keys) {
                if ($whyNot.ContainsKey($name)) { '{0}, not applied, {1}' -f $name, $whyNot[$name] }
                else { Get-CrossReferenceLogLine -Name $name -RowCount $Run.TakenIn[$name] -NotSettledCount ([int]$notSettledOf[$name]) }
            }) -join "`n")
}
