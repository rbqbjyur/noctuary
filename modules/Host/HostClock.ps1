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

# Stage 2: 2-joins/clock
# How far behind any record numbered before it in its log a record's time can
# be with no step of the clock between them. In the System log up to 202
# seconds, at a server's start after a crash, in ten collections (noctuary's
# finding, not yet decided by the knowledge base).
$SystemLogOrderToleranceSeconds = 300

# The same in any other log: up to 5 seconds in those collections (noctuary's
# finding, as above). More than 60 is seen in the System log alone (the
# knowledge base, inferred).
$LogOrderToleranceSeconds = 10

# How far SRUM's TimeStamp, a whole minute, is taken to lie from its writing:
# one was read up to a minute after a clean stop of Windows (the knowledge
# base); the second minute is room.
$SrumTimeRoomSeconds = 120

# The kinds of record other than an event's whose time no clean stop of Windows
# holds (the knowledge base), with how many seconds after the stop one can still
# lie. Any other can lie anywhere in a stop, as a registry key's last write or a
# file's time does, or is not known not to.
$AfterStopSeconds = @{ 'Prefetch run' = $LogOrderToleranceSeconds; 'BAM value' = $LogOrderToleranceSeconds; 'SRUM use in a period' = $SrumTimeRoomSeconds }

# The record the event log writes as it starts can be numbered before those of
# the stop it follows, hours earlier where the host was off (the knowledge
# base, inferred): nothing after it is held to its time, and its
# place is by the start of the host, at most $SystemLogOrderToleranceSeconds
# before it (up to 297 seconds: noctuary's finding, as above).
$NumberedBeforeOlder = @('EventLog 6005')

# A record written after a step of the clock can be stamped less than this
# before the time the clock went on from: up to 0.014 seconds in ten
# collections (as above).
$StepStampSeconds = 1

# How many records just before a step's own can bear the new time already,
# stamped after the step and numbered ahead of its record (the knowledge base,
# inferred, of the System log).
$StampedAheadOfStep = 3

# The records of a boot that tell of an unclean stop before it.
$UncleanStopKinds = @('EventLog 6008', 'Kernel-Power 41')

# How far apart a step over a stop of Windows puts its two sides: how long the
# host was off is not known, so what is before it and what is after it are in
# order and at no distance. More than any join's time limit (a day at most).
$OverStopDays = 30

# The Reason of a Kernel-General 1 whose time was taken from the hardware clock,
# as at a return from sleep (the knowledge base).
$HardwareClockReason = '2'

function New-ClockMap {
    # The stretches between the clock's steps, a List[object] of
    # @{ From; To; Shift; OverStop; HardwareClock }, all but the last two in ticks: the first ends
    # at the first step's Old, each later one runs from a step's New to the next
    # one's Old, the last has no end. Shift: the sum of New less Old so far.
    # OverStop: whether the step it begins with was made over a stop of Windows
    # (Get-StepOverStop); its shift is then $OverStopDays less. HardwareClock: whether that step took the
    # time from the hardware clock. -Steps: @{ Old; New; OverStop; HardwareClock }, the first two in
    # ticks, in record-number order. -LastAsRead: the last stretch has no shift
    # and the ones before it have the difference, so that the map runs on into
    # another that begins after it. Pure.
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '',
        Justification = 'Makes a list in memory; changes nothing outside it.')]
    param($Steps, [switch]$LastAsRead)
    $map = [System.Collections.Generic.List[object]]::new()
    $from = [long]0
    $shift = [long]0
    $overStop = $false
    $hardwareClock = $false
    foreach ($step in $Steps) {
        $map.Add(@{ From = $from; To = [long]$step['Old']; Shift = $shift; OverStop = $overStop; HardwareClock = $hardwareClock })
        $from = [long]$step['New']
        $shift += $step['New'] - $step['Old']
        $overStop = [bool]$step['OverStop']
        $hardwareClock = [bool]$step['HardwareClock']
        if ($overStop) { $shift -= $OverStopDays * [TimeSpan]::TicksPerDay }
    }
    $map.Add(@{ From = $from; To = [DateTime]::MaxValue.Ticks; Shift = $shift; OverStop = $overStop; HardwareClock = $hardwareClock })
    if ($LastAsRead) { foreach ($stretch in $map) { $stretch['Shift'] -= $shift } }
    return ,$map
}

function Get-StopBeforeStart {
    # Each start of Windows (Kernel-General 12) with the clean stop
    # (Kernel-General 13) numbered just ahead of it, as @{ Stop; Start;
    # BootMissing }, EventLog's own records left out: one of those ahead of a
    # start and dated after it is ordinary (the knowledge base, inferred).
    # BootMissing: whether a record of the boot it begins tells of an unclean
    # stop: a boot that left no record in this log can then lie between the two
    # (the knowledge base, of starts it read so). -LogRecords: one System log's
    # that have a number, none recovered, in its order. Pure.
    param($LogRecords)
    $ahead = $null
    $pair = $null # of the boot the record is in, $null where no clean stop is just ahead of its start
    foreach ($record in $LogRecords) {
        $kind = $record['Kinds'][0]
        if ($null -ne $pair -and $UncleanStopKinds -ccontains $kind) { $pair['BootMissing'] = $true }
        if ($kind -clike 'EventLog *') { continue }
        if ($kind -ceq 'Kernel-General 12') {
            if ($null -ne $pair) { $pair }
            $pair = $null
            if ($null -ne $ahead -and $ahead['Kinds'][0] -ceq 'Kernel-General 13') { $pair = @{ Stop = $ahead; Start = $record; BootMissing = $false } }
        }
        $ahead = $record
    }
    if ($null -ne $pair) { $pair }
}

function Get-StepOverStop {
    # The steps of the clock made while Windows was not running, which no
    # Kernel-General 1 states, each as New-HostClock's Steps have it: a start of
    # Windows dated before the stop numbered just ahead of it. The step is from
    # the one's time to the other's: how long the host was off is not known, so
    # it was of that size or more. A clock set forward over a stop looks like
    # time spent off. -Stops: Get-StopBeforeStart's. Pure.
    param($Stops, $UtcFields)
    foreach ($pair in $Stops) {
        $stop = $pair['Stop']
        $start = $pair['Start']
        if ($stop['Time'] -le $start['Time']) { continue }
        # Each states a time of its own, a little before its writing at a start.
        $old = $stop['Time'].Ticks
        $stopTime = Get-RecordTime -Record $stop -RecordKind 'Kernel-General 13' -Field 'StopTime' -UtcFields $UtcFields
        if ($stopTime['KnownUtc'] -and [Math]::Abs($stopTime['Time'].Ticks - $old) -le $SameActSeconds * [TimeSpan]::TicksPerSecond) { $old = [Math]::Max($old, $stopTime['Time'].Ticks) }
        $new = $start['Time'].Ticks
        $startTime = Get-RecordTime -Record $start -RecordKind 'Kernel-General 12' -Field 'StartTime' -UtcFields $UtcFields
        if ($startTime['KnownUtc'] -and [Math]::Abs($startTime['Time'].Ticks - $new) -le $SameActSeconds * [TimeSpan]::TicksPerSecond) { $new = [Math]::Min($new, $startTime['Time'].Ticks) }
        @{ Old = $old; New = $new; Number = $start['RecordNumber']; OverStop = $true; HardwareClock = $false }
    }
}

function Limit-PlaceToRunning {
    # Takes out of -Several (HostClockPlaces.cs) the places at which Windows was
    # not running, of the records whose time is then the one by another stretch
    # of the clock: an event's, and those of the kinds of -AfterStopSeconds. No
    # record of an event log was read more than a second after a clean stop that
    # the clock went through once; that it holds for a time with two places is
    # inferred (the knowledge base). A log's order cannot show it: both places
    # fit it. Such a place lies between a clean stop and the start after it, no
    # boot missing between them (Get-StopBeforeStart), more than
    # -ToleranceSeconds from either, or from the stop the seconds of the
    # record's kind; after an unclean stop it is not known when Windows stopped.
    # A time with no other place keeps those it has. -Records: those of
    # -Several, among others. -Stops as there; -Places: Get-PlaceByNumber's.
    param($Several, $Records, $Stops, $Places, [int]$ToleranceSeconds, [hashtable]$AfterStopSeconds)
    $tolerance = $ToleranceSeconds * [TimeSpan]::TicksPerSecond
    $ends = [System.Collections.Generic.SortedDictionary[long, long]]::new() # each stop's place to the last one that its start leaves in it
    foreach ($pair in $Stops) {
        if ($pair['BootMissing'] -or -not $Places.ContainsKey($pair['Stop']['Id']) -or -not $Places.ContainsKey($pair['Start']['Id'])) { continue }
        $from = $Places[$pair['Stop']['Id']]
        $to = $Places[$pair['Start']['Id']] - $tolerance
        if ($from -lt $to) { $ends[$from] = $to }
    }
    if ($ends.Count -eq 0) { return }
    $froms = [long[]]@($ends.Keys)
    $tos = [long[]]@($ends.Values)
    foreach ($record in $Records) {
        $id = $record['Id']
        if (-not $Several.ContainsKey($id)) { continue }
        $places = $Several[$id]
        if ($places.Length -lt 2) { continue }
        $after = $tolerance
        if ($record['EventId'] -lt 0) {
            $kind = $record['Kinds'][0]
            if (-not $AfterStopSeconds.ContainsKey($kind)) { continue }
            $after = $AfterStopSeconds[$kind] * [TimeSpan]::TicksPerSecond
        }
        $running = [long[]]@(foreach ($place in $places) {
            $at = [Array]::BinarySearch($froms, $place)
            # Not found: the complement of the next larger one's index.
            if ($at -lt 0) { $at = (-bnot $at) - 1 }
            if ($at -lt 0 -or $place -le $froms[$at] + $after -or $place -ge $tos[$at]) { $place }
        })
        if ($running.Length -gt 0 -and $running.Length -lt $places.Length) { $Several[$id] = $running }
    }
}

function Get-PlaceByNumber {
    # The places of one System log's records by their numbers beside
    # those of the steps' own records, a Dictionary[int, long], a record's Id to
    # its place: a record numbered before a step's was written before it and one
    # numbered after it after, whatever their times say (the knowledge base,
    # inferred). Two are not where their number says: one of the last
    # $StampedAheadOfStep before a step that bears the new time already is
    # after it, and one whose time is not in the stretch its number gives,
    # within $StepStampSeconds, has no place here, as a driver's record taken
    # in long after its time. Nor have the kinds of $NumberedBeforeOlder.
    # A record that Windows takes in late can also stand after a set-back with
    # a time from before it that fits both; none was seen in ten collections.
    # -LogRecords as Get-StopBeforeStart's; -Steps Get-LogStep's, by Number;
    # -ClockMap: the stretches they make. Pure.
    param($LogRecords, $Steps, $ClockMap)
    $places = [System.Collections.Generic.Dictionary[int, long]]::new()
    $stamp = $StepStampSeconds * [TimeSpan]::TicksPerSecond
    $stepCount = $Steps.Count
    $next = 0 # the first step numbered after the record: the record's own stretch has the same place in the map
    foreach ($record in $LogRecords) {
        $number = $record['RecordNumber']
        while ($next -lt $stepCount -and $Steps[$next]['Number'] -le $number) { $next++ }
        if ($NumberedBeforeOlder -ccontains $record['Kinds'][0]) { continue }
        $ticks = $record['Time'].Ticks
        $stretch = $ClockMap[$next]
        $fits = $ticks -gt $stretch['From'] - $stamp -and $ticks -lt $stretch['To'] + $stamp
        if ($next -lt $stepCount -and $Steps[$next]['Number'] - $number -le $StampedAheadOfStep) {
            $after = $ClockMap[$next + 1]
            if ([Math]::Abs($ticks - $after['From']) -lt $stamp -and (-not $fits -or $stretch['To'] - $after['From'] -ge $stamp)) {
                $places[$record['Id']] = $ticks - $after['Shift']
                continue
            }
        }
        if ($fits) { $places[$record['Id']] = $ticks - $stretch['Shift'] }
    }
    return ,$places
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

function Limit-WrittenPlace {
    # Which places of a time the clock was set back over are left by the order
    # its own log was written in: a Dictionary[int, long[]], the Id of each
    # record of -Several to those places; one that has a single place there
    # keeps it. A record's time is no more than -ToleranceSeconds, in
    # -SystemLog -SystemLogToleranceSeconds, behind that of any numbered before
    # it in its file, but for the kinds of -NumberedBeforeOlder. A record that
    # breaks that order and is stamped less than -StampSeconds before the time
    # a step went on from is after that step. Where the numbers show a time
    # gone back that no step states, the order starts anew there; where the two
    # directions leave a record no place, it keeps them all. A recovered
    # record's number says nothing, and a record with no number has no order.
    # -Smallest and -Several as HostClockPlaces.cs gives them for -Records.
    # Pure.
    param($Records, [long[]]$Smallest, $Several, $ClockMap, [int]$ToleranceSeconds, [int]$StampSeconds, [string[]]$NumberedBeforeOlder,
        [hashtable]$SystemLog = $null, [int]$SystemLogToleranceSeconds = $ToleranceSeconds)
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

    foreach ($file in $byFile.Keys) {
        $inOrder = $byFile[$file].ToArray()
        $tolerance = $ToleranceSeconds * [TimeSpan]::TicksPerSecond
        if ([object]::ReferenceEquals($file, $SystemLog)) { $tolerance = $SystemLogToleranceSeconds * [TimeSpan]::TicksPerSecond }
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
                if ($place -lt 0 -and -not ($Several.ContainsKey($id) -and $Several[$id].Length -eq 1)) {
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

        # Each start of the host, by number, with its place, -1 where several are left.
        $hostStarts = @(foreach ($i in $inOrder) {
            if ($Records[$i]['Kinds'][0] -cne 'Kernel-General 12') { continue }
            $place = $Smallest[$i]
            if ($limited.ContainsKey($Records[$i]['Id'])) { $place = $(if ($limited[$Records[$i]['Id']].Length -eq 1) { $limited[$Records[$i]['Id']][0] } else { [long]-1 }) }
            @{ Number = $Records[$i]['RecordNumber']; Place = $place }
        })
        foreach ($i in $inOrder) {
            $id = $Records[$i]['Id']
            if ($NumberedBeforeOlder -cnotcontains $Records[$i]['Kinds'][0] -or -not $limited.ContainsKey($id)) { continue }
            # It belongs to the start numbered nearest to it, and is from before the one after that.
            $own = -1
            for ($s = 0; $s -lt $hostStarts.Length; $s++) {
                if ($own -lt 0 -or [Math]::Abs($hostStarts[$s]['Number'] - $Records[$i]['RecordNumber']) -le [Math]::Abs($hostStarts[$own]['Number'] - $Records[$i]['RecordNumber'])) { $own = $s }
            }
            if ($own -lt 0 -or $hostStarts[$own]['Place'] -lt 0) { continue }
            $from = $hostStarts[$own]['Place']
            $before = [long]::MaxValue
            if ($own + 1 -lt $hostStarts.Length -and $hostStarts[$own + 1]['Place'] -ge 0) { $before = $hostStarts[$own + 1]['Place'] }
            $near = [long[]]@(foreach ($place in $limited[$id]) { if ($place -ge $from -and $place -le $from + $tolerance -and $place -lt $before) { $place } })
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

function Test-OfPreviousClock {
    # Whether a time of a record was read off the clock as the installation in
    # Windows.old had it, by that installation's System log: any time of its own
    # records, and, of a record that is no event's (a use in SRUM, a value of a
    # user's hive), one up to that log's last record, since an upgrade in place
    # carries such records over. An event of the current installation is
    # always of its own clock. src\HostClockPlaces.cs has the same rule. Pure.
    param([hashtable]$Record, [long]$Ticks, [hashtable]$HostClock)
    $previous = $HostClock['Previous']
    if ($null -eq $previous) { return $false }
    return $Record['Installation'] -ceq 'previous' -or ($Record['EventId'] -lt 0 -and $Ticks -le $previous['LogEnd'])
}

function Test-InOtherInstallation {
    # Whether an event's place is in the time of the other installation: one of
    # the current installation up to the last record of the System log in
    # Windows.old, one of the earlier after it. Each ran in its own time alone,
    # so such a place is of a clock no log shows being set, and what is known
    # of that time is not the event's. A record that is no event's says nothing of who
    # wrote it, so never one. -Previous: the clock's. Pure.
    param([hashtable]$Record, [long]$Place, [hashtable]$Previous)
    if ($null -eq $Previous -or $Record['EventId'] -lt 0) { return $false }
    return ($Record['Installation'] -ceq 'previous') -ne ($Place -le $Previous['LogEnd'])
}

function Get-RecordTicksPlace {
    # Every place of a time of a record, long[], ascending, by its value alone
    # (Get-OrderTicks), on the clock it was read off (Test-OfPreviousClock). Pure.
    param([hashtable]$Record, [long]$Ticks, [hashtable]$HostClock)
    $map = $HostClock['Map']
    if (Test-OfPreviousClock -Record $Record -Ticks $Ticks -HostClock $HostClock) { $map = $HostClock['Previous']['Map'] }
    return ,(Get-OrderTicks -ClockMap $map -Ticks $Ticks)
}

function Test-ClockSet {
    # Whether the host's clock was set, by either installation's System log:
    # where never, every time has one place. Pure.
    param([hashtable]$HostClock)
    return $HostClock['Map'].Count -gt 1 -or ($null -ne $HostClock['Previous'] -and $HostClock['Previous']['Map'].Count -gt 1)
}

function Get-WrittenPlaceOf {
    # Every place one record was written at, long[], ascending, empty where it
    # has no time or no place by it (Test-PlacedByOwnTime): those its log's
    # order leaves (Limit-WrittenPlace). Pure.
    param([hashtable]$Record, [hashtable]$HostClock)
    if ($null -eq $Record['Time'] -or -not (Test-PlacedByOwnTime -Record $Record -HostClock $HostClock)) { return ,[long[]]@() }
    if ($HostClock['Settled'].ContainsKey($Record['Id'])) { return ,[long[]]@($HostClock['Settled'][$Record['Id']]) }
    if ($HostClock['Several'].ContainsKey($Record['Id'])) { return ,$HostClock['Several'][$Record['Id']] }
    return ,(Get-RecordTicksPlace -Record $Record -Ticks $Record['Time'].Ticks -HostClock $HostClock)
}

function Get-RecordPlace {
    # Every place of one time of a record, long[], ascending, empty for none:
    # the one way any piece takes the place of a time. A record's own time has
    # one as Test-PlacedByOwnTime says; another field only where it and
    # TimeCreated are both held in UTC. Of several places of such a field, the
    # one within $SameActSeconds of the record's writing is taken: both were
    # read off the clock in one act (inferred). -RecordKind: the event's own
    # kind. src\TimePlaces.cs has the same rule for the compiled steps. Pure.
    param([hashtable]$Record, [string]$RecordKind, [string]$Field, [hashtable]$HostClock)
    if ($Field -ceq $Record['TimeField']) {
        if ($HostClock['Several'].ContainsKey($Record['Id'])) { return ,$HostClock['Several'][$Record['Id']] }
        if ($Record['OrderTicks'] -lt 0) { return ,[long[]]@() }
        return ,[long[]]@($Record['OrderTicks'])
    }
    if (-not $HostClock['WrittenKnownUtc'] -or -not $HostClock['UtcFields'].Contains($RecordKind + '|' + $Field)) { return ,[long[]]@() }
    $time = Get-RecordTime -Record $Record -RecordKind $RecordKind -Field $Field -UtcFields $HostClock['UtcFields']
    if ($null -eq $time['Time']) { return ,[long[]]@() }
    $places = Get-RecordTicksPlace -Record $Record -Ticks $time['Time'].Ticks -HostClock $HostClock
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
    # any other: an archived one, since whether record numbers run on from one
    # log into another is not held, or a loose one. -Installation: whose, the
    # 'current' one's or the 'previous' one's below Windows.old. Pure.
    param([hashtable]$File, [string]$Installation = 'current')
    $path = $File['HostPath']
    $usual = '?:\Windows\System32\winevt\logs\System.evtx'
    if ($Installation -ceq 'previous') { $usual = '?:\Windows.old\Windows\System32\winevt\logs\System.evtx' }
    if ($path -notlike $usual) { return '' }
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
    # (Select-FurthestLog), by -LogReach, $Run's, asked for there alone.
    # -Installation as there. Pure.
    param($RecordsByKind, $LogReach, [string]$Installation = 'current')
    $met = [System.Collections.Generic.HashSet[object]]::new()
    foreach ($records in $RecordsByKind.Values) { foreach ($record in $records) { $null = $met.Add($record['File']) } }
    $byDrive = [System.Collections.Generic.Dictionary[string, object]]::new()
    foreach ($file in $met) {
        $drive = Get-SystemLogDrive -File $file -Installation $Installation
        if ($drive.Length -eq 0) { continue }
        if ($byDrive.ContainsKey($drive)) { $file = Select-FurthestLog -Files $byDrive[$drive], $file -LogReach $LogReach }
        $byDrive[$drive] = $file
    }
    $files = [System.Collections.Generic.List[object]]::new()
    foreach ($file in $byDrive.Values) { $files.Add($file) }
    return ,$files
}

function Select-SystemLogRecord {
    # Those of -Records, a List[object], that are from -File, a System log;
    # none where it is $null. Pure.
    param($Records, [hashtable]$File)
    $selected = [System.Collections.Generic.List[object]]::new()
    if ($null -eq $File) { return ,$selected }
    foreach ($record in $Records) {
        if ([object]::ReferenceEquals($record['File'], $File)) { $selected.Add($record) }
    }
    return ,$selected
}

function Get-WindowsStartTrace {
    # The kinds of record that show a start of Windows, a fast one too, each with
    # its RecordKind and TimeField. -Traces: the held rows of $ActionTraces. Pure.
    param($Traces)
    @{ RecordKind = 'Kernel-General 12'; TimeField = 'StartTime' }
    foreach ($trace in $Traces) {
        if ($trace['Action'] -ceq 'host started from fast startup' -and $trace['Part'] -ceq 'foundational') { $trace }
    }
}

function Read-SystemLog {
    # What the clock takes from one System log: @{ File; First; Last; Records }.
    # Records, a List[object]: its own that have a time, none recovered; First
    # and Last by number, since its times need not be in that order (inferred),
    # $null where it has none. A recovered record is from before the first, and
    # what was written between the two is gone. -File: $null for no log. Pure.
    param($RecordsByKind, [hashtable]$File)
    $log = @{ File = $File; First = $null; Last = $null; Records = [System.Collections.Generic.List[object]]::new() }
    foreach ($kind in $RecordsByKind.Keys) {
        foreach ($record in (Select-SystemLogRecord -Records $RecordsByKind[$kind] -File $File)) {
            if ($record['Recovered'] -cne '' -or $null -eq $record['Time']) { continue }
            $log['Records'].Add($record)
            if ($null -eq $log['First'] -or $record['RecordNumber'] -lt $log['First']['RecordNumber']) { $log['First'] = $record }
            if ($null -eq $log['Last'] -or $record['RecordNumber'] -gt $log['Last']['RecordNumber']) { $log['Last'] = $record }
        }
    }
    return $log
}

function Get-LogStep {
    # The steps of the clock that one System log shows: @{ Steps; OverStops;
    # NotRead; InOrder; Stops }. Steps, a List[object] of @{ Old; New; Number; OverStop; HardwareClock },
    # by number: a Kernel-General 1 states one, and one over a stop shows in the
    # records' order (Get-StepOverStop). OverStops: how many of those. NotRead:
    # how many of the stated lack a time and are passed over. InOrder: the log's
    # records that have a number, by it. Stops: Get-StopBeforeStart's, a
    # List[object]. -Log: Read-SystemLog's. -StatedKnownUtc:
    # whether OldTime and NewTime are held in UTC on the host's release: else no
    # stated one is read. A step is taken out of TimeCreated, which must be. Pure.
    param($RecordsByKind, [hashtable]$Log, $UtcFields, [bool]$StatedKnownUtc)
    $steps = [System.Collections.Generic.List[object]]::new()
    $notRead = 0
    if ($StatedKnownUtc -and $RecordsByKind.ContainsKey('Kernel-General 1')) {
        $stepRecords = Select-SystemLogRecord -Records $RecordsByKind['Kernel-General 1'] -File $Log['File']
        foreach ($record in ($stepRecords | Sort-Object -Property { $_['RecordNumber'] })) {
            if ($record['Recovered'] -cne '') { continue }
            $old = Get-RecordTime -Record $record -RecordKind 'Kernel-General 1' -Field 'OldTime' -UtcFields $UtcFields
            $new = Get-RecordTime -Record $record -RecordKind 'Kernel-General 1' -Field 'NewTime' -UtcFields $UtcFields
            if ($null -eq $old['Time'] -or $null -eq $new['Time']) { $notRead++; continue }
            $steps.Add(@{ Old = $old['Time'].Ticks; New = $new['Time'].Ticks; Number = $record['RecordNumber']; OverStop = $false
                    HardwareClock = [string]::Equals($record['Fields']['Reason'], $HardwareClockReason, [StringComparison]::Ordinal) })
        }
    }
    # Sorted by their positions: PowerShell hands Sort a copy of an object[].
    $logRecords = $Log['Records']
    $numbered = [int[]]@(for ($i = 0; $i -lt $logRecords.Count; $i++) { if ($logRecords[$i]['RecordNumber'] -ge 0) { $i } })
    $numbers = [long[]]::new($numbered.Length)
    for ($i = 0; $i -lt $numbered.Length; $i++) { $numbers[$i] = $logRecords[$numbered[$i]]['RecordNumber'] }
    [Array]::Sort($numbers, $numbered)
    $inOrder = @(foreach ($i in $numbered) { $logRecords[$i] })
    $stops = [System.Collections.Generic.List[object]]::new()
    foreach ($pair in (Get-StopBeforeStart -LogRecords $inOrder)) { $stops.Add($pair) }
    $overStops = @(Get-StepOverStop -Stops $stops -UtcFields $UtcFields)
    if ($overStops.Count -gt 0) {
        foreach ($step in $overStops) { $steps.Add($step) }
        $steps = [System.Collections.Generic.List[object]]@($steps | Sort-Object -Property { $_['Number'] })
    }
    return @{ Steps = $steps; OverStops = $overStops.Count; NotRead = $notRead; InOrder = $inOrder; Stops = $stops }
}

function Add-SettledPlace {
    # Puts into the clock's Several and Settled the places of the records of one
    # installation's clock whose time alone has more than one, as far as the
    # stops of Windows and their logs' order leave them. -Records: those that are of it; -Log:
    # Read-SystemLog's; -LogSteps: Get-LogStep's; -Map: the map they make.
    param([hashtable]$HostClock, $ClockPlaces, $Records, [hashtable]$Log, [hashtable]$LogSteps, $Map, [System.Threading.CancellationToken]$Stop)
    $written = $ClockPlaces.WrittenPlacesOf($Records, $Stop)
    # The System log's own order settles its records: its times alone put one
    # stamped a hair past the time a set-back went from hours late.
    $byNumber = Get-PlaceByNumber -LogRecords $LogSteps['InOrder'] -Steps $LogSteps['Steps'] -ClockMap $Map
    for ($i = 0; $i -lt $Records.Count; $i++) {
        $id = $Records[$i]['Id']
        if (-not $byNumber.ContainsKey($id) -or ($written.Smallest[$i] -eq $byNumber[$id] -and -not $written.Several.ContainsKey($id))) { continue }
        $written.Several[$id] = [long[]]@($byNumber[$id])
    }
    Limit-PlaceToRunning -Several $written.Several -Records $Records -Stops $LogSteps['Stops'] -Places $byNumber `
        -ToleranceSeconds $LogOrderToleranceSeconds -AfterStopSeconds $AfterStopSeconds
    $limited = Limit-WrittenPlace -Records $Records -Smallest $written.Smallest -Several $written.Several `
        -ClockMap $Map -ToleranceSeconds $LogOrderToleranceSeconds -StampSeconds $StepStampSeconds `
        -NumberedBeforeOlder $NumberedBeforeOlder -SystemLog $Log['File'] -SystemLogToleranceSeconds $SystemLogOrderToleranceSeconds
    foreach ($entry in $limited.GetEnumerator()) {
        if ($entry.Value.Length -eq 1) { $HostClock['Settled'][$entry.Key] = $entry.Value[0] } else { $HostClock['Several'][$entry.Key] = $entry.Value }
    }
}

function Get-LogStart {
    # The place one System log begins at: its first record's (of several the
    # last), or the smallest a later one has: where the clock was set back after
    # the first, those after it are dated before it. No further before it than a
    # wrong time zone can set a clock back (-MostSetBackHours): a record under a
    # dead clock's far-off date would give what is older than the log a boot.
    # -Log: Read-SystemLog's, with a First. Pure.
    param([hashtable]$HostClock, $ClockPlaces, [hashtable]$Log, [int]$MostSetBackHours, [System.Threading.CancellationToken]$Stop)
    $logStart = (Get-ShownPlace -Record $Log['First'] -TimeField 'TimeCreated' -HostClock $HostClock)[-1]
    $earliest = $logStart - $MostSetBackHours * [TimeSpan]::TicksPerHour
    $isClockSet = Test-ClockSet -HostClock $HostClock
    $places = $ClockPlaces.WrittenPlacesOf($Log['Records'], $Stop).Smallest
    for ($i = 0; $i -lt $places.Length; $i++) {
        $place = $places[$i]
        if ($place -ge $logStart -or $place -lt $earliest) { continue }
        # Of several, the first its log's order leaves.
        if ($isClockSet) { $place = (Get-WrittenPlaceOf -Record $Log['Records'][$i] -HostClock $HostClock)[0] }
        if ($place -lt $logStart) { $logStart = $place }
    }
    return $logStart
}

function Get-SpanStart {
    # The places the boot spans of one System log begin at, long[], ascending. A
    # logon ID names one logon session within one boot (research); across a fast
    # startup, which writes no Kernel-General 12, that is not held. So each
    # start begins a span, at every place it can have been at. -Traces:
    # $Run.HeldTraces. Pure.
    param($RecordsByKind, $Traces, [hashtable]$File, [hashtable]$HostClock)
    $spanStarts = [System.Collections.Generic.SortedSet[long]]::new()
    foreach ($start in @(Get-WindowsStartTrace -Traces $Traces)) {
        if (-not $RecordsByKind.ContainsKey($start['RecordKind'])) { continue }
        foreach ($record in (Select-SystemLogRecord -Records $RecordsByKind[$start['RecordKind']] -File $File)) {
            foreach ($place in (Get-ShownPlace -Record $record -TimeField $start['TimeField'] -HostClock $HostClock)) { $null = $spanStarts.Add($place) }
        }
    }
    return ,[long[]]@($spanStarts)
}

function Get-NotReadStepText {
    # What the statement adds on steps that could not be read, '' for none. Pure.
    param([int]$Count)
    if ($Count -eq 0) { return '' }
    $verb = 'are'
    if ($Count -eq 1) { $verb = 'is' }
    return '; {0} of its clock steps could not be read and {1} not taken out' -f (Format-Count $Count), $verb
}

function New-HostClock {
    # The host's clock (New-EmptyHostClock's form) from its records: its
    # steps, the places its boots begin at, and those of the actions that cut
    # a tie. The installation in Windows.old has a clock of its own, from its
    # own System log, for its own records (Test-OfPreviousClock): that log ends
    # where the upgrade began, so its last time runs on into the current clock.
    # Where it does not end before the current one begins, the two cannot be put
    # on one line, and it is left out. -RecordsByKind as in $Run; -Traces the
    # held rows of $ActionTraces; -Rules $JoinRules; -WrittenAt $WrittenAt;
    # -UtcFields Get-UtcField's, by the current release for both installations;
    # -MostSetBackHours: how far before a System log's first record a later one's
    # time can place that log's beginning; -LooseSystemLog: $Run's, $null in a
    # collection; -LogReach: $Run's; -Stop: $Run.Progress.Stop's token. Pure: the
    # records' own OrderTicks are neither read nor written.
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '',
        Justification = 'Makes a hashtable in memory; changes nothing outside it.')]
    param([System.Collections.Generic.Dictionary[string, System.Collections.Generic.List[object]]]$RecordsByKind,
        $Traces, [object[]]$Rules, [object[]]$WrittenAt, [System.Collections.Generic.HashSet[string]]$UtcFields, [int]$MostSetBackHours,
        [hashtable]$LooseSystemLog = $null, $LogReach = $null, [System.Threading.CancellationToken]$Stop = [System.Threading.CancellationToken]::None)
    $clock = New-EmptyHostClock
    $clock['UtcFields'] = $UtcFields
    $clock['WrittenKnownUtc'] = $UtcFields.Contains('|TimeCreated')
    # OldTime is held in UTC on some releases only (inferred).
    $statedKnownUtc = $UtcFields.Contains('Kernel-General 1|OldTime') -and $UtcFields.Contains('Kernel-General 1|NewTime')

    # The host's own System log is one file. With one on each of two drives
    # nothing here says which is the examined host's, so neither is read.
    $systemLogs = Get-SystemLogFile -RecordsByKind $RecordsByKind -LogReach $LogReach
    $systemLog = $LooseSystemLog
    if ($systemLogs.Count -eq 1) { $systemLog = $systemLogs[0] }
    $log = Read-SystemLog -RecordsByKind $RecordsByKind -File $systemLog

    # The same of the earlier installation's. Its last record is after its last
    # step, so its time is its place.
    $previousLog = $null
    $previousNote = ''
    $previousLogs = Get-SystemLogFile -RecordsByKind $RecordsByKind -LogReach $LogReach -Installation 'previous'
    if ($previousLogs.Count -gt 1) { $previousNote = '; a System log in Windows.old on more than one drive, none of them used'
    } elseif ($previousLogs.Count -eq 1) {
        $previousLog = Read-SystemLog -RecordsByKind $RecordsByKind -File $previousLogs[0]
        if ($null -eq $previousLog['First']) { $previousLog = $null
        } elseif ($null -ne $log['First'] -and $previousLog['Last']['Time'] -ge $log['First']['Time']) {
            $previousLog = $null
            $previousNote = '; the System log in Windows.old not used: its last record is not before the first of the host''s'
        }
    }

    $logSteps = $null
    if ($systemLogs.Count -gt 1) {
        $clock['Statement'] = 'no clock step taken out: a System log on more than one drive'
    } elseif ($null -eq $log['First']) {
        # One may be in the input: a loose file beside a collection, an
        # archived one, or one whose records noctuary did not read or date.
        $clock['Statement'] = 'no clock step taken out: no first record of the host''s own System log was found'
    } elseif (-not $clock['WrittenKnownUtc']) {
        $clock['Statement'] = 'no clock step taken out: the zone of its times is not known on this release'
    } else {
        $logSteps = Get-LogStep -RecordsByKind $RecordsByKind -Log $log -UtcFields $UtcFields -StatedKnownUtc $statedKnownUtc
        $clock['Map'] = New-ClockMap -Steps $logSteps['Steps']
        $clock['StepsRead'] = $statedKnownUtc -or $logSteps['OverStops'] -gt 0
        $from = 'taken out from the System log''s first record on, written {0}' -f (Format-UtcTime $log['First']['Time'])
        if ($statedKnownUtc) { $clock['Statement'] = 'clock steps ' + $from
        } elseif ($logSteps['OverStops'] -gt 0) { $clock['Statement'] = 'clock steps over a stop of Windows ' + $from + '; no other: the zone of their times is not known on this release'
        } else { $clock['Statement'] = 'no clock step taken out: the zone of its times is not known on this release' }
        $clock['Statement'] += Get-NotReadStepText -Count $logSteps['NotRead']
    }
    $previousSteps = $null
    if ($null -ne $previousLog) {
        $previous = @{
            Map = (New-EmptyHostClock)['Map']; SpanStarts = [long[]]@(); FirstSpan = 0
            LogStart = $previousLog['First']['Time'].Ticks; LogEnd = $previousLog['Last']['Time'].Ticks
        }
        $what = 'boots'
        $notRead = ''
        if ($clock['WrittenKnownUtc']) {
            $previousSteps = Get-LogStep -RecordsByKind $RecordsByKind -Log $previousLog -UtcFields $UtcFields -StatedKnownUtc $statedKnownUtc
            $previous['Map'] = New-ClockMap -Steps $previousSteps['Steps'] -LastAsRead
            if ($statedKnownUtc -or $previousSteps['OverStops'] -gt 0) { $clock['StepsRead'] = $true; $what = 'boots and clock steps' }
            $notRead = Get-NotReadStepText -Count $previousSteps['NotRead']
        }
        $clock['Previous'] = $previous
        $previousNote = '; {0} before the upgrade by the System log in Windows.old, its first record written {1}, its last {2}{3}' -f $what,
            (Format-UtcTime $previousLog['First']['Time']), (Format-UtcTime $previousLog['Last']['Time']), $notRead
    }
    $clock['Statement'] += $previousNote

    $clockPlaces = $CompiledHelperTypes['HostClockPlaces']::new($clock)
    if (Test-ClockSet -HostClock $clock) {
        $all = $clockPlaces.RecordsWithPlace($RecordsByKind, $Stop)
        $ofHost = $all
        if ($null -ne $previousLog) { $ofHost = $clockPlaces.OfClock($all, $false, $Stop) }
        if ($clock['Map'].Count -gt 1) {
            Add-SettledPlace -HostClock $clock -ClockPlaces $clockPlaces -Records $ofHost -Log $log -LogSteps $logSteps -Map $clock['Map'] -Stop $Stop
        }
        if ($null -ne $previousLog -and $clock['Previous']['Map'].Count -gt 1) {
            Add-SettledPlace -HostClock $clock -ClockPlaces $clockPlaces -Records ($clockPlaces.OfClock($all, $true, $Stop)) -Log $previousLog `
                -LogSteps $previousSteps -Map $clock['Previous']['Map'] -Stop $Stop
        }
    }
    if ($null -ne $log['First']) { $clock['LogStart'] = Get-LogStart -HostClock $clock -ClockPlaces $clockPlaces -Log $log -MostSetBackHours $MostSetBackHours -Stop $Stop }
    $clock['SpanStarts'] = Get-SpanStart -RecordsByKind $RecordsByKind -Traces $Traces -File $systemLog -HostClock $clock
    if ($null -ne $previousLog) {
        $previous['LogStart'] = Get-LogStart -HostClock $clock -ClockPlaces $clockPlaces -Log $previousLog -MostSetBackHours $MostSetBackHours -Stop $Stop
        $previous['SpanStarts'] = Get-SpanStart -RecordsByKind $RecordsByKind -Traces $Traces -File $previousLog['File'] -HostClock $clock
        $previous['FirstSpan'] = $clock['SpanStarts'].Count + 1
    }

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
    # it, so 0 for the boot already running where the System log begins; of a
    # place before that, the same by the System log in Windows.old, from its
    # first record to its last, on from FirstSpan, so that no two boots share a
    # number. -1, not established, for no place, and for one that neither log
    # reaches. Pure.
    param([hashtable]$HostClock, [long]$OrderTicks)
    if ($OrderTicks -lt 0) { return -1 }
    $spanStarts = $HostClock['SpanStarts']
    $firstSpan = 0
    if ($HostClock['LogStart'] -lt 0 -or $OrderTicks -lt $HostClock['LogStart']) {
        $previous = $HostClock['Previous']
        if ($null -eq $previous -or $OrderTicks -lt $previous['LogStart'] -or $OrderTicks -gt $previous['LogEnd']) { return -1 }
        $spanStarts = $previous['SpanStarts']
        $firstSpan = $previous['FirstSpan']
    }
    $found = [Array]::BinarySearch($spanStarts, $OrderTicks)
    # Not found: the complement of the next larger one's index.
    if ($found -lt 0) { return $firstSpan + (-bnot $found) }
    return $firstSpan + $found + 1
}

function Invoke-HostClock {
    # Reads the host's clock from the records, gives each its place and its
    # boot span, and puts each kind's records in the clock's order: by place,
    # then file, in the order the files were read, then record number. Each
    # installation's boots are those of its own System log and none reaches over
    # an upgrade: a record below Windows.old is in none of the current one's,
    # whatever its time. What is done with every record is
    # src\HostClockPlaces.cs's.
    param([hashtable]$Run)
    $stop = [System.Threading.CancellationToken]::None
    if ($null -ne $Run.Progress.Stop) { $stop = $Run.Progress.Stop.Token }
    $counts = $Run.Progress.Counts
    if ($null -eq $counts) { $counts = [long[]]@(0, 0) }
    $byKind = $Run['RecordsByKind']
    if ($null -eq $byKind) { $byKind = New-Object 'System.Collections.Generic.Dictionary[string, System.Collections.Generic.List[object]]' }
    $utcFields = $Run['UtcFields']
    if ($null -eq $utcFields) { $utcFields = New-Object 'System.Collections.Generic.HashSet[string]' }
    # The most a wrong time zone can be out: from the one end of the offsets to the other.
    $mostSetBackHours = $DateWindowMarginLatestOffsetHours - $DateWindowMarginEarliestOffsetHours
    $clock = New-HostClock -RecordsByKind $byKind -Traces $Run['HeldTraces'] -Rules $JoinRules -WrittenAt $WrittenAt -UtcFields $utcFields `
        -MostSetBackHours $mostSetBackHours -LooseSystemLog $Run['LooseSystemLog'] -LogReach $Run['LogReach'] -Stop $stop
    $Run['HostClock'] = $clock

    Write-RunLogField 'Host clock' $clock['Statement']
    $maps = @(, $clock['Map'])
    if ($null -ne $clock['Previous']) { $maps += , $clock['Previous']['Map'] }
    if ($clock['StepsRead']) {
        $stepRecords = 0
        if ($byKind.ContainsKey('Kernel-General 1')) { $stepRecords = $byKind['Kernel-General 1'].Count }
        $steps = '{0} taken out; {1} Kernel-General 1 records read' -f (Format-Count (($maps | ForEach-Object { $_.Count - 1 } | Measure-Object -Sum).Sum)), (Format-Count $stepRecords)
        $overStops = @($maps | ForEach-Object { $_ } | Where-Object { $_['OverStop'] }).Count
        if ($overStops -gt 0) { $steps += '; {0} over a stop of Windows, by a start dated before the stop' -f (Format-Count $overStops) }
        Write-RunLogField 'Clock steps' $steps
    }
    $spans = @(
        if ($clock['LogStart'] -ge 0) { '{0}, by the starts in the System log' -f (Format-Count $clock['SpanStarts'].Count) }
        if ($null -ne $clock['Previous']) { '{0} before the upgrade, by those in the System log in Windows.old' -f (Format-Count $clock['Previous']['SpanStarts'].Count) }
    )
    if ($spans.Count -gt 0) { Write-RunLogField 'Boot spans' ($spans -join '; ') }

    $records = $Run['Records']
    $clockPlaces = $CompiledHelperTypes['HostClockPlaces']::new($clock)
    $clockPlaces.PutInOrder($records, $byKind, $clock['Several'], $clock['Settled'], $clock['SpanStarts'], $clock['LogStart'], $counts, $stop)
    # A record with several places is in a span only where all are in it.
    foreach ($several in $clock['Several'].GetEnumerator()) {
        $record = $records[$several.Key]
        foreach ($place in $several.Value) {
            if ((Get-BootSpan -HostClock $clock -OrderTicks $place) -ne $record['BootSpan']) { $record['BootSpan'] = -1; break }
        }
    }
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
    $map.Add(@{ From = [long]0; To = [DateTime]::MaxValue.Ticks; Shift = [long]0; OverStop = $false; HardwareClock = $false })
    return @{
        Map             = $map              # List[object] of @{ From; To; Shift; OverStop; HardwareClock } (New-ClockMap): each stretch between two steps in record
                                            # order, both ends in, in the clock's own ticks; a time's place is its ticks less Shift
        SpanStarts      = [long[]]@()       # long[]: the places boot spans 1, 2, ... begin at, ascending
        LogStart        = [long]-1          # long: the smallest place the System log reaches (New-HostClock), -1 with no System log
        Previous        = $null             # the clock of the installation in Windows.old, by its own System log: @{ Map; SpanStarts; LogStart;
                                            # LogEnd; FirstSpan }, the first three as above, Map's last stretch with no shift; LogEnd: the place of
                                            # that log's last record; FirstSpan: the number its boot spans begin at. $null for none used
        Several         = New-Object 'System.Collections.Generic.Dictionary[int, long[]]' # a record's Id to every place of its
                                            # TimeCreated, ascending, where the clock was set back over it; no key for one place
        Settled         = New-Object 'System.Collections.Generic.Dictionary[int, long]' # a record's Id to the one place its
                                            # log's order leaves it, where its time alone has several (Limit-WrittenPlace)
        Splits          = New-Object 'System.Collections.Generic.Dictionary[string, long[]]' # each kind of action a rule's
                                            # NotAcross names to the places it was shown at, ascending; empty where at none
        UtcFields       = New-Object 'System.Collections.Generic.HashSet[string]' # Get-UtcField's, which it was made with
        WrittenKnownUtc = $false            # bool: whether TimeCreated is held in UTC on the host's release
        StepsRead       = $false            # bool: whether the clock's steps were taken out, or those over a stop alone (Statement says)
        Statement       = ''                # string: the overview's line on that; never '' from New-HostClock
    }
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
        # Where Windows' file times begin is no time: Defender writes it for a
        # detection it gives no time of (the knowledge base, inferred).
        if ($text -is [string] -and -not [string]::Equals($text, '1601-01-01T00:00:00.000Z', [StringComparison]::Ordinal) -and [DateTime]::TryParseExact($text, $forms, [System.Globalization.CultureInfo]::InvariantCulture,
                [System.Globalization.DateTimeStyles]::None, [ref]$parsed)) { $time = $parsed }
    }
    $knownUtc = $null -ne $time -and $UtcFields.Contains($key)
    if ($null -ne $time) {
        if ($knownUtc) { $time = [DateTime]::SpecifyKind($time, [DateTimeKind]::Utc) }
        else { $time = [DateTime]::SpecifyKind($time, [DateTimeKind]::Unspecified) }
    }
    return @{ Time = $time; KnownUtc = $knownUtc; Label = $label }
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
