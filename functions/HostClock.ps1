# SPDX-License-Identifier: 0BSD
# Copyright (C) 2026 by outis
#
# Functions of noctuary, read by noctuary.ps1; not a script to run.

# Stage 2: 2-joins/clock
# Every order and distance between two times is taken on one line: a time's
# place, its ticks less the clock's steps before it. How the steps are read
# is the knowledge base's rule (it grades no such rule); that TimeCreated is
# the clock's own reading, and that OldTime and NewTime are the times a step
# went from and to, is inferred.

function New-ClockMap {
    # The stretches between the clock's steps, a List[object] of
    # @{ From; To; Shift } in ticks: the first ends at the first step's Old,
    # each later one runs from a step's New to the next one's Old, the last
    # has no end. Shift: the sum of New less Old so far. -Steps:
    # @{ Old; New } in ticks, in record-number order. Pure.
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '',
        Justification = 'Makes a list in memory; changes nothing outside it.')]
    param($Steps)
    $map = [System.Collections.Generic.List[object]]::new()
    $from = [long]0
    $shift = [long]0
    foreach ($step in $Steps) {
        $map.Add(@{ From = $from; To = [long]$step['Old']; Shift = $shift })
        $from = [long]$step['New']
        $shift += $step['New'] - $step['Old']
    }
    $map.Add(@{ From = $from; To = [DateTime]::MaxValue.Ticks; Shift = $shift })
    return ,$map
}

function Get-OrderTicks {
    # Every place of a time on the host's clock, long[], ascending, each
    # once: one, or several where the clock was set back over it. A time in
    # no stretch (a record written at a step can stand about a hundredth of
    # a second past it) has the nearest bound's place, the earlier bound's
    # where two are equally near. Pure.
    param($ClockMap, [long]$Ticks)
    $places = [System.Collections.Generic.SortedSet[long]]::new()
    $nearestDistance = [long]::MaxValue
    $nearestBound = [long]0
    $nearestPlace = [long]0
    foreach ($stretch in $ClockMap) {
        if ($Ticks -ge $stretch['From'] -and $Ticks -le $stretch['To']) { $null = $places.Add($Ticks - $stretch['Shift']) }
        foreach ($bound in @($stretch['From'], $stretch['To'])) {
            $distance = [Math]::Abs($Ticks - $bound)
            if ($distance -lt $nearestDistance -or ($distance -eq $nearestDistance -and $bound -lt $nearestBound)) {
                $nearestDistance = $distance
                $nearestBound = $bound
                $nearestPlace = $bound - $stretch['Shift']
            }
        }
    }
    if ($places.Count -eq 0) { $null = $places.Add($nearestPlace) }
    return ,[long[]]@($places)
}

function Get-WrittenPlace {
    # The places of many records' TimeCreated in one call, as Get-OrderTicks
    # gives them: @{ Smallest; Several }. Smallest: long[], an entry a
    # record, -1 for one with no time. Several: a record's Id to all its
    # places, for those with more than one. A log can hold thousands of
    # steps, so the few times in no stretch or in several alone are looked
    # up stretch by stretch. Pure.
    param($ClockMap, $Records)
    # Where a stretch begins (its number from 1), and the tick after its end
    # (the same less than 0), in order.
    $begins = [System.Collections.Generic.List[long]]::new()
    $numbers = [System.Collections.Generic.List[long]]::new()
    for ($i = 0; $i -lt $ClockMap.Count; $i++) {
        # Two steps can leave a stretch no time at all.
        if ($ClockMap[$i]['From'] -gt $ClockMap[$i]['To']) { continue }
        $begins.Add($ClockMap[$i]['From']); $numbers.Add($i + 1)
        $begins.Add($ClockMap[$i]['To'] + 1); $numbers.Add(-($i + 1))
    }
    $edges = $begins.ToArray()
    $changes = $numbers.ToArray()
    [Array]::Sort($edges, $changes)
    # From each edge to the next, the one stretch that holds every tick, or
    # -1 for none or several: with one open, the sum of the open ones'
    # numbers is its own.
    $partStarts = [System.Collections.Generic.List[long]]::new()
    $partStretches = [System.Collections.Generic.List[long]]::new()
    $open = 0
    $sum = [long]0
    for ($i = 0; $i -lt $edges.Count; $i++) {
        $open += [Math]::Sign($changes[$i])
        $sum += $changes[$i]
        if ($i + 1 -lt $edges.Count -and $edges[$i + 1] -eq $edges[$i]) { continue }
        $partStarts.Add($edges[$i])
        if ($open -eq 1) { $partStretches.Add($sum - 1) } else { $partStretches.Add(-1) }
    }

    $smallest = [long[]]::new($Records.Count)
    $several = [System.Collections.Generic.Dictionary[int, long[]]]::new()
    $position = -1
    foreach ($record in $Records) {
        $position++
        if ($null -eq $record['Time']) { $smallest[$position] = -1; continue }
        $ticks = $record['Time'].Ticks
        $part = $partStarts.BinarySearch($ticks)
        # Not found: the complement of the next larger one's index.
        if ($part -lt 0) { $part = (-bnot $part) - 1 }
        $stretch = $partStretches[$part]
        if ($stretch -ge 0) { $smallest[$position] = $ticks - $ClockMap[$stretch]['Shift']; continue }
        $places = Get-OrderTicks -ClockMap $ClockMap -Ticks $ticks
        $smallest[$position] = $places[0]
        if ($places.Count -gt 1) { $several[$record['Id']] = $places }
    }
    return @{ Smallest = $smallest; Several = $several }
}

function Limit-WrittenPlace {
    # Which places of a time the clock was set back over are left by the order
    # its own log was written in: a Dictionary[int, long[]], the Id of each
    # record of -Several to those places. A record's time is no more than
    # -ToleranceSeconds behind that of any numbered before it in its file, but
    # for the kinds of -NumberedBeforeOlder. A record that breaks that order
    # and is stamped less than -StampSeconds before the time a step went on
    # from is after that step. Where the numbers show a time gone back that no step
    # states, the order starts anew there;
    # where the two directions leave a record no place, it keeps them all. A
    # recovered record's number says nothing, and a record with no number has no
    # order. -Smallest and -Several as Get-WrittenPlace gives them for -Records. Pure.
    param($Records, [long[]]$Smallest, $Several, $ClockMap, [int]$ToleranceSeconds, [int]$StampSeconds, [string[]]$NumberedBeforeOlder)
    $tolerance = $ToleranceSeconds * [TimeSpan]::TicksPerSecond
    $limited = [System.Collections.Generic.Dictionary[int, long[]]]::new()
    foreach ($entry in $Several.GetEnumerator()) { $limited[$entry.Key] = $entry.Value }
    if ($limited.Count -eq 0) { return ,$limited }

    # Only the logs with such a record: a server's others can hold most of it.
    $byFile = [System.Collections.Generic.Dictionary[object, System.Collections.Generic.List[int]]]::new()
    foreach ($record in $Records) {
        if ($limited.ContainsKey($record['Id']) -and -not $byFile.ContainsKey($record['File'])) { $byFile[$record['File']] = [System.Collections.Generic.List[int]]::new() }
    }
    for ($i = 0; $i -lt $Records.Count; $i++) {
        $record = $Records[$i]
        if ($Smallest[$i] -ge 0 -and $record['RecordNumber'] -ge 0 -and $record['Recovered'] -ceq '' -and $byFile.ContainsKey($record['File'])) { $byFile[$record['File']].Add($i) }
    }

    foreach ($positions in $byFile.Values) {
        $inOrder = $positions.ToArray()
        $numbers = [long[]]::new($inOrder.Length)
        for ($i = 0; $i -lt $inOrder.Length; $i++) { $numbers[$i] = $Records[$inOrder[$i]]['RecordNumber'] }
        [Array]::Sort($numbers, $inOrder)

        # Forwards, the first place each can have; backwards, the last.
        $lows = [long[]]::new($inOrder.Length)
        $bound = [long]0
        for ($i = 0; $i -lt $inOrder.Length; $i++) {
            $place = $Smallest[$inOrder[$i]]
            $id = $Records[$inOrder[$i]]['Id']
            if ($limited.ContainsKey($id)) { $place = $limited[$id][0] }
            if ($place + $tolerance -lt $bound) {
                $first = $place
                $place = [long]-1
                if ($limited.ContainsKey($id)) {
                    foreach ($other in $limited[$id]) { if ($other + $tolerance -ge $bound) { $place = $other; break } }
                }
                if ($place -lt 0) {
                    $ticks = $Records[$inOrder[$i]]['Time'].Ticks
                    foreach ($stretch in $ClockMap) {
                        $early = $stretch['From'] - $ticks
                        if ($early -le 0 -or $early -ge $StampSeconds * [TimeSpan]::TicksPerSecond -or $ticks - $stretch['Shift'] + $tolerance -lt $bound) { continue }
                        $place = $ticks - $stretch['Shift']
                        $limited[$id] = [long[]]@($place)
                        break
                    }
                }
                if ($place -lt 0) { $place = $first; $bound = [long]0 }
            }
            $lows[$i] = $place
            if ($place -gt $bound -and $NumberedBeforeOlder -cnotcontains $Records[$inOrder[$i]]['Kinds'][0]) { $bound = $place }
        }
        $bound = [long]::MaxValue
        for ($i = $inOrder.Length - 1; $i -ge 0; $i--) {
            $place = $Smallest[$inOrder[$i]]
            $id = $Records[$inOrder[$i]]['Id']
            if ($limited.ContainsKey($id)) { $place = $limited[$id][0] }
            $beforeOlder = $NumberedBeforeOlder -ccontains $Records[$inOrder[$i]]['Kinds'][0]
            if ($place - $tolerance -gt $bound -and -not $beforeOlder) { $bound = [long]::MaxValue }
            if ($limited.ContainsKey($id)) {
                foreach ($other in $limited[$id]) { if ($beforeOlder -or $other - $tolerance -le $bound) { $place = $other } }
                $left = [long[]]@(foreach ($other in $limited[$id]) { if ($other -ge $lows[$i] -and $other -le $place) { $other } })
                if ($left.Length -gt 0) { $limited[$id] = $left }
            }
            if ($place -lt $bound -and -not $beforeOlder) { $bound = $place }
        }

        $hostStarts = [long[]]@(foreach ($i in $inOrder) {
            if ($Records[$i]['Kinds'][0] -cne 'Kernel-General 12') { continue }
            if (-not $limited.ContainsKey($Records[$i]['Id'])) { $Smallest[$i] } elseif ($limited[$Records[$i]['Id']].Length -eq 1) { $limited[$Records[$i]['Id']][0] }
        })
        foreach ($i in $inOrder) {
            $id = $Records[$i]['Id']
            if ($NumberedBeforeOlder -cnotcontains $Records[$i]['Kinds'][0] -or -not $limited.ContainsKey($id)) { continue }
            $near = [long[]]@(foreach ($place in $limited[$id]) { if (@($hostStarts -le $place -ge ($place - $tolerance)).Length -gt 0) { $place } })
            if ($near.Length -eq 1) { $limited[$id] = $near }
        }
    }
    return ,$limited
}

function Test-PlacedByOwnTime {
    # Whether a record's own time has a place on the host's clock. An event's
    # TimeCreated always has, whatever its zone: every event of one host is
    # written in one. The time of a record that is no event's (a Prefetch run, a
    # BAM value) has one only where it and TimeCreated are both held in UTC:
    # else it can be hours from the events', and neither ties to one nor
    # says who was active then. Pure.
    param([hashtable]$Record, [hashtable]$HostClock)
    if ($Record['TimeField'] -ceq 'TimeCreated') { return $true }
    return $HostClock['WrittenKnownUtc'] -and $HostClock['UtcFields'].Contains($Record['Kinds'][0] + '|' + $Record['TimeField'])
}

function Get-WrittenPlaceOf {
    # Every place one record was written at, long[], ascending, empty where it
    # has no time or no place by it (Test-PlacedByOwnTime): those its log's
    # order leaves (Limit-WrittenPlace). Pure.
    param([hashtable]$Record, [hashtable]$HostClock)
    if ($null -eq $Record['Time'] -or -not (Test-PlacedByOwnTime -Record $Record -HostClock $HostClock)) { return ,[long[]]@() }
    if ($HostClock['Settled'].ContainsKey($Record['Id'])) { return ,[long[]]@($HostClock['Settled'][$Record['Id']]) }
    if ($HostClock['Several'].ContainsKey($Record['Id'])) { return ,$HostClock['Several'][$Record['Id']] }
    return ,(Get-OrderTicks -ClockMap $HostClock['Map'] -Ticks $Record['Time'].Ticks)
}

function Get-RecordPlace {
    # Every place of one time of a record, long[], ascending, empty for none:
    # the one way any piece takes the place of a time. A record's own time has
    # one as Test-PlacedByOwnTime says; another field only where it and
    # TimeCreated are both held in UTC. Of several places of such a field, the
    # one within $SameActSeconds of the record's writing is taken: both were
    # read off the clock in one act (inferred). -RecordKind: the event's own
    # kind. Pure.
    param([hashtable]$Record, [string]$RecordKind, [string]$Field, [hashtable]$HostClock)
    if ($Field -ceq $Record['TimeField']) {
        if ($HostClock['Several'].ContainsKey($Record['Id'])) { return ,$HostClock['Several'][$Record['Id']] }
        if ($Record['OrderTicks'] -lt 0) { return ,[long[]]@() }
        return ,[long[]]@($Record['OrderTicks'])
    }
    if (-not $HostClock['WrittenKnownUtc'] -or -not $HostClock['UtcFields'].Contains($RecordKind + '|' + $Field)) { return ,[long[]]@() }
    $time = Get-RecordTime -Record $Record -RecordKind $RecordKind -Field $Field -UtcFields $HostClock['UtcFields']
    if ($null -eq $time['Time']) { return ,[long[]]@() }
    $places = Get-OrderTicks -ClockMap $HostClock['Map'] -Ticks $time['Time'].Ticks
    if ($places.Length -eq 1) { return ,$places }
    $written = Get-WrittenPlaceOf -Record $Record -HostClock $HostClock
    if ($written.Length -ne 1) { return ,$places }
    $near = [long[]]@(foreach ($place in $places) { if ([Math]::Abs($place - $written[0]) -le $SameActSeconds * [TimeSpan]::TicksPerSecond) { $place } })
    if ($near.Length -eq 1) { return ,$near }
    return ,$places
}

function Get-ShownPlace {
    # Every place of what a record shows alone: by the field that dates it,
    # else, where that has no place, by when it was written. For
    # New-HostClock, before the records have their OrderTicks. Pure.
    param([hashtable]$Record, [string]$TimeField, [hashtable]$HostClock)
    if ($TimeField -cne '' -and $TimeField -cne $Record['TimeField']) {
        $places = Get-RecordPlace -Record $Record -RecordKind $Record['Kinds'][0] -Field $TimeField -HostClock $HostClock
        if ($places.Count -gt 0) { return ,$places }
    }
    return ,(Get-WrittenPlaceOf -Record $Record -HostClock $HostClock)
}

function Get-SystemLogDrive {
    # The drive letter, in upper case, of a file that is a System log at its
    # usual place on the host (inferred: every channel's log is there), '' for
    # any other: one kept from an earlier installation (Windows.old), an
    # archived one, since whether record numbers run on from one log into
    # another is not held, or a loose one. Pure.
    param([hashtable]$File)
    $path = $File['HostPath']
    if ($path -notlike '?:\Windows\System32\winevt\logs\System.evtx') { return '' }
    return [string][char]::ToUpperInvariant($path[0])
}

function Test-SystemLogTwice {
    # Whether -Files ($Run.FilesToRead) hold two System logs of one usual
    # place, one log taken twice. Pure.
    param([object[]]$Files)
    $seen = [System.Collections.Generic.HashSet[string]]::new()
    foreach ($file in $Files) {
        $drive = Get-SystemLogDrive -File $file
        if ($drive.Length -gt 0 -and -not $seen.Add($drive)) { return $true }
    }
    return $false
}

function Get-SystemLogFile {
    # The files of -RecordsByKind (as in $Run) that are a System log at its
    # usual place (Get-SystemLogDrive), a List[object], one a drive letter. Of
    # one log taken twice, the file that reaches furthest
    # (Select-FurthestLog), by -LogReach, $Run's, asked for there alone. Pure.
    param($RecordsByKind, $LogReach)
    $met = [System.Collections.Generic.HashSet[object]]::new()
    foreach ($records in $RecordsByKind.Values) { foreach ($record in $records) { $null = $met.Add($record['File']) } }
    $byDrive = [System.Collections.Generic.Dictionary[string, object]]::new()
    foreach ($file in $met) {
        $drive = Get-SystemLogDrive -File $file
        if ($drive.Length -eq 0) { continue }
        if ($byDrive.ContainsKey($drive)) { $file = Select-FurthestLog -Files $byDrive[$drive], $file -LogReach $LogReach }
        $byDrive[$drive] = $file
    }
    $files = [System.Collections.Generic.List[object]]::new()
    foreach ($file in $byDrive.Values) { $files.Add($file) }
    return ,$files
}

function Select-SystemLogRecord {
    # Those of -Records, a List[object], that are from -File, the host's own
    # System log; none where it is $null. Pure.
    param($Records, [hashtable]$File)
    $selected = [System.Collections.Generic.List[object]]::new()
    if ($null -eq $File) { return ,$selected }
    foreach ($record in $Records) {
        if ([object]::ReferenceEquals($record['File'], $File)) { $selected.Add($record) }
    }
    return ,$selected
}

function New-HostClock {
    # The host's clock (New-EmptyHostClock's form) from its records: its
    # steps, the places its boots begin at, and those of the actions that cut
    # a tie. -RecordsByKind as in $Run; -Traces the held rows of
    # $ActionTraces; -Rules $JoinRules; -WrittenAt $WrittenAt; -UtcFields
    # Get-UtcField's; -MostSetBackHours: how far before the System log's first
    # record a later one's time can place that log's beginning;
    # -LooseSystemLog: $Run's, $null in a collection; -LogReach: $Run's. Pure:
    # the records' own OrderTicks are neither read nor written.
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '',
        Justification = 'Makes a hashtable in memory; changes nothing outside it.')]
    param([System.Collections.Generic.Dictionary[string, System.Collections.Generic.List[object]]]$RecordsByKind,
        $Traces, [object[]]$Rules, [object[]]$WrittenAt, [System.Collections.Generic.HashSet[string]]$UtcFields, [int]$MostSetBackHours,
        [hashtable]$LooseSystemLog = $null, $LogReach = $null)
    $clock = New-EmptyHostClock
    $clock['UtcFields'] = $UtcFields
    $clock['WrittenKnownUtc'] = $UtcFields.Contains('|TimeCreated')

    # The host's own System log is one file. With one on each of two drives
    # nothing here says which is the examined host's, so neither is read.
    $systemLogs = Get-SystemLogFile -RecordsByKind $RecordsByKind -LogReach $LogReach
    $systemLog = $LooseSystemLog
    if ($systemLogs.Count -eq 1) { $systemLog = $systemLogs[0] }

    # The System log's first record, by number: its times need not be in that
    # order (inferred). A recovered record is from before it, and what was
    # written between the two is gone.
    $firstRecord = $null
    $logRecords = [System.Collections.Generic.List[object]]::new()
    foreach ($kind in $RecordsByKind.Keys) {
        foreach ($record in (Select-SystemLogRecord -Records $RecordsByKind[$kind] -File $systemLog)) {
            if ($record['Recovered'] -cne '' -or $null -eq $record['Time']) { continue }
            $logRecords.Add($record)
            if ($null -eq $firstRecord -or $record['RecordNumber'] -lt $firstRecord['RecordNumber']) { $firstRecord = $record }
        }
    }

    # A Kernel-General 1 states one step. OldTime is held in UTC on some
    # releases only (inferred), and a step is taken out of TimeCreated, so
    # all three must be. One that lacks a time is passed over, and the
    # statement says how many were.
    if ($systemLogs.Count -gt 1) {
        $clock['Statement'] = 'no clock step taken out: a System log on more than one drive'
    } elseif ($null -eq $firstRecord) {
        # One may be in the input: a loose file beside a collection, an
        # archived one, or one whose records noctuary did not read or date.
        $clock['Statement'] = 'no clock step taken out: no first record of the host''s own System log was found'
    } elseif (-not ($clock['WrittenKnownUtc'] -and $UtcFields.Contains('Kernel-General 1|OldTime') -and $UtcFields.Contains('Kernel-General 1|NewTime'))) {
        $clock['Statement'] = 'no clock step taken out: the zone of its times is not known on this release'
    } else {
        $steps = [System.Collections.Generic.List[object]]::new()
        $notRead = 0
        if ($RecordsByKind.ContainsKey('Kernel-General 1')) {
            $stepRecords = Select-SystemLogRecord -Records $RecordsByKind['Kernel-General 1'] -File $systemLog
            foreach ($record in ($stepRecords | Sort-Object -Property { $_['RecordNumber'] })) {
                if ($record['Recovered'] -cne '') { continue }
                $old = Get-RecordTime -Record $record -RecordKind 'Kernel-General 1' -Field 'OldTime' -UtcFields $UtcFields
                $new = Get-RecordTime -Record $record -RecordKind 'Kernel-General 1' -Field 'NewTime' -UtcFields $UtcFields
                if ($null -eq $old['Time'] -or $null -eq $new['Time']) { $notRead++; continue }
                $steps.Add(@{ Old = $old['Time'].Ticks; New = $new['Time'].Ticks; Record = $record })
            }
        }
        $clock['Map'] = New-ClockMap -Steps $steps
        $clock['StepsRead'] = $true
        $clock['Statement'] = 'clock steps taken out from the System log''s first record on, written {0}' -f (Format-UtcTime $firstRecord['Time'])
        if ($notRead -gt 0) {
            $verb = 'are'
            if ($notRead -eq 1) { $verb = 'is' }
            $clock['Statement'] += '; {0} of its clock steps could not be read and {1} not taken out' -f (Format-Count $notRead), $verb
        }
    }

    if ($clock['Map'].Count -gt 1) {
        # Each record once, whatever kinds it has.
        $seen = [System.Collections.Generic.HashSet[int]]::new()
        $all = [System.Collections.Generic.List[object]]::new()
        foreach ($records in $RecordsByKind.Values) {
            foreach ($record in $records) { if ($seen.Add($record['Id']) -and (Test-PlacedByOwnTime -Record $record -HostClock $clock)) { $all.Add($record) } }
        }
        $written = Get-WrittenPlace -ClockMap $clock['Map'] -Records $all
        # A step's own record is after the step, whatever its own time alone
        # says; not one dated outside the stretch that step begins.
        $stepPlaces = [System.Collections.Generic.Dictionary[int, long]]::new()
        for ($i = 0; $i -lt $steps.Count; $i++) {
            $time = $steps[$i]['Record']['Time']
            $after = $clock['Map'][$i + 1]
            if ($null -eq $time -or $after['From'] - $time.Ticks -ge $StepStampSeconds * [TimeSpan]::TicksPerSecond -or $time.Ticks -gt $after['To']) { continue }
            $stepPlaces[$steps[$i]['Record']['Id']] = $time.Ticks - $after['Shift']
        }
        for ($i = 0; $i -lt $all.Count; $i++) {
            $id = $all[$i]['Id']
            if (-not $stepPlaces.ContainsKey($id) -or ($written['Smallest'][$i] -eq $stepPlaces[$id] -and -not $written['Several'].ContainsKey($id))) { continue }
            $written['Several'][$id] = [long[]]@($stepPlaces[$id])
        }
        $limited = Limit-WrittenPlace -Records $all -Smallest $written['Smallest'] -Several $written['Several'] `
            -ClockMap $clock['Map'] -ToleranceSeconds $LogOrderToleranceSeconds -StampSeconds $StepStampSeconds `
            -NumberedBeforeOlder $NumberedBeforeOlder
        foreach ($entry in $limited.GetEnumerator()) {
            if ($entry.Value.Length -eq 1) { $clock['Settled'][$entry.Key] = $entry.Value[0] } else { $clock['Several'][$entry.Key] = $entry.Value }
        }
    }
    # The log begins at its first record's place (of several the last), or at
    # the smallest a later one has: where the clock was set back after the
    # first, those after it are dated before it. No further before it than a
    # wrong time zone can set a clock back: a record under a dead clock's
    # far-off date would give what is older than the log a boot.
    if ($null -ne $firstRecord) {
        $logStart = (Get-ShownPlace -Record $firstRecord -TimeField 'TimeCreated' -HostClock $clock)[-1]
        $earliest = $logStart - $MostSetBackHours * [TimeSpan]::TicksPerHour
        $places = (Get-WrittenPlace -ClockMap $clock['Map'] -Records $logRecords)['Smallest']
        for ($i = 0; $i -lt $places.Length; $i++) {
            $place = $places[$i]
            if ($place -ge $logStart -or $place -lt $earliest) { continue }
            # Of several, the first its log's order leaves.
            if ($clock['Map'].Count -gt 1) { $place = (Get-WrittenPlaceOf -Record $logRecords[$i] -HostClock $clock)[0] }
            if ($place -lt $logStart) { $logStart = $place }
        }
        $clock['LogStart'] = $logStart
    }

    # A logon ID names one logon session within one boot (research); across a
    # fast startup, which writes no Kernel-General 12, that is not held. So
    # each start begins a span, at every place it can have been at.
    $starts = @(@{ RecordKind = 'Kernel-General 12'; TimeField = 'StartTime' })
    $starts += @(foreach ($trace in $Traces) {
        if ($trace['Action'] -ceq 'host started from fast startup' -and $trace['Part'] -ceq 'foundational') { $trace }
    })
    $spanStarts = [System.Collections.Generic.SortedSet[long]]::new()
    foreach ($start in $starts) {
        if (-not $RecordsByKind.ContainsKey($start['RecordKind'])) { continue }
        foreach ($record in (Select-SystemLogRecord -Records $RecordsByKind[$start['RecordKind']] -File $systemLog)) {
            foreach ($place in (Get-ShownPlace -Record $record -TimeField $start['TimeField'] -HostClock $clock)) { $null = $spanStarts.Add($place) }
        }
    }
    $clock['SpanStarts'] = [long[]]@($spanStarts)

    # An action cuts a tie where a record shows it alone, bar one written
    # only at a later action.
    $writtenLater = [System.Collections.Generic.HashSet[string]]::new()
    foreach ($row in $WrittenAt) { $null = $writtenLater.Add($row['Action'] + '|' + $row['RecordKind']) }
    foreach ($rule in $Rules) {
        $action = $rule['NotAcross']
        if ($action -ceq '' -or $clock['Splits'].ContainsKey($action)) { continue }
        $splits = [System.Collections.Generic.SortedSet[long]]::new()
        foreach ($trace in $Traces) {
            if ($trace['Action'] -cne $action -or $trace['Part'] -cne 'foundational') { continue }
            if ($writtenLater.Contains($action + '|' + $trace['RecordKind']) -or -not $RecordsByKind.ContainsKey($trace['RecordKind'])) { continue }
            foreach ($record in $RecordsByKind[$trace['RecordKind']]) {
                foreach ($place in (Get-ShownPlace -Record $record -TimeField $trace['TimeField'] -HostClock $clock)) { $null = $splits.Add($place) }
            }
        }
        $clock['Splits'][$action] = [long[]]@($splits)
    }
    return $clock
}

function Get-BootSpan {
    # The number of the boot span a place is in: how many begin at or before
    # it, so 0 for the boot already running where the System log begins. -1,
    # not established, for no place, before that log, and without it. Pure.
    param([hashtable]$HostClock, [long]$OrderTicks)
    if ($OrderTicks -lt 0 -or $HostClock['LogStart'] -lt 0 -or $OrderTicks -lt $HostClock['LogStart']) { return -1 }
    $found = [Array]::BinarySearch($HostClock['SpanStarts'], $OrderTicks)
    # Not found: the complement of the next larger one's index.
    if ($found -lt 0) { return -bnot $found }
    return $found + 1
}

function Invoke-HostClock {
    # Reads the host's clock from the records, gives each its place and its
    # boot span, and puts each kind's records in the clock's order: by place,
    # then file, in the order the files were read, then record number. The boots
    # are those of the current System log and none reaches back over an upgrade:
    # a record below Windows.old is in no span, whatever its time.
    param([hashtable]$Run)
    $byKind = $Run['RecordsByKind']
    if ($null -eq $byKind) { $byKind = New-Object 'System.Collections.Generic.Dictionary[string, System.Collections.Generic.List[object]]' }
    $utcFields = $Run['UtcFields']
    if ($null -eq $utcFields) { $utcFields = New-Object 'System.Collections.Generic.HashSet[string]' }
    # The most a wrong time zone can be out: from the one end of the offsets to the other.
    $mostSetBackHours = $DateWindowMarginLatestOffsetHours - $DateWindowMarginEarliestOffsetHours
    $clock = New-HostClock -RecordsByKind $byKind -Traces $Run['HeldTraces'] -Rules $JoinRules -WrittenAt $WrittenAt -UtcFields $utcFields `
        -MostSetBackHours $mostSetBackHours -LooseSystemLog $Run['LooseSystemLog'] -LogReach $Run['LogReach']
    $Run['HostClock'] = $clock

    Write-RunLogField 'Host clock' $clock['Statement']
    if ($clock['StepsRead']) {
        $stepRecords = 0
        if ($byKind.ContainsKey('Kernel-General 1')) { $stepRecords = $byKind['Kernel-General 1'].Count }
        Write-RunLogField 'Clock steps' ('{0} taken out; {1} Kernel-General 1 records read' -f (Format-Count ($clock['Map'].Count - 1)), (Format-Count $stepRecords))
    }
    if ($clock['LogStart'] -ge 0) { Write-RunLogField 'Boot spans' ('{0}, by the starts in the System log' -f (Format-Count $clock['SpanStarts'].Count)) }

    # One sort of tuples, which compare part by part, orders every list.
    $records = $Run['Records']
    $places = (Get-WrittenPlace -ClockMap $clock['Map'] -Records $records)['Smallest']
    foreach ($several in $clock['Several'].GetEnumerator()) { $places[$several.Key] = $several.Value[0] }
    foreach ($settled in $clock['Settled'].GetEnumerator()) { $places[$settled.Key] = $settled.Value }
    for ($i = 0; $i -lt $records.Count; $i++) {
        if (-not (Test-PlacedByOwnTime -Record $records[$i] -HostClock $clock)) { $places[$i] = -1 }
    }
    $fileNumbers = [System.Collections.Generic.Dictionary[object, int]]::new()
    $order = [System.Collections.Generic.List[Tuple[long, int, long, int]]]::new()
    for ($i = 0; $i -lt $records.Count; $i++) {
        $file = $records[$i]['File']
        if (-not $fileNumbers.ContainsKey($file)) { $fileNumbers[$file] = $fileNumbers.Count }
        $order.Add([Tuple[long, int, long, int]]::new($places[$i], $fileNumbers[$file], $records[$i]['RecordNumber'], $i))
    }
    $order.Sort()
    foreach ($list in $byKind.Values) { $list.Clear() }
    $span = -1
    $spanUntil = [long]::MinValue   # the first place the span in hand no longer holds
    foreach ($entry in $order) {
        $record = $records[$entry.Item4]
        $place = $entry.Item1
        if ($place -ge $spanUntil) {
            $span = Get-BootSpan -HostClock $clock -OrderTicks $place
            $spanUntil = [long]::MaxValue
            if ($span -lt 0 -and $clock['LogStart'] -gt $place) { $spanUntil = $clock['LogStart'] }
            if ($span -ge 0 -and $span -lt $clock['SpanStarts'].Count) { $spanUntil = $clock['SpanStarts'][$span] }
        }
        $record['OrderTicks'] = $place
        $record['BootSpan'] = $span
        if ($record['Installation'] -ceq 'previous') { $record['BootSpan'] = -1 }
        foreach ($kind in $record['Kinds']) { $byKind[$kind].Add($record) }
    }
    # A record with several places is in a span only where all are in it.
    foreach ($several in $clock['Several'].GetEnumerator()) {
        $record = $records[$several.Key]
        foreach ($place in $several.Value) {
            if ((Get-BootSpan -HostClock $clock -OrderTicks $place) -ne $record['BootSpan']) { $record['BootSpan'] = -1; break }
        }
    }
}
