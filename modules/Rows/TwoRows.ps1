# SPDX-License-Identifier: 0BSD
# Copyright (C) 2026 by outis
#
# Functions of noctuary, read by noctuary.ps1; not a script to run.

# The two rows of an action with two ends (ADR 0011, 0012). $Run.Rows holds
# one row an action, which every step reads; the row of its end hangs on that
# one, as its OtherRow, and is met only where rows are written and where those
# written are counted.

function Invoke-RowPair {
    # The step 'pairing the first and last rows', once every row is whole: gives
    # each row of an action with two ends (TwoRows in $ActionPeriods), and of
    # several refused logons or actions alike, its last row, a copy of it at the time of the end,
    # and its Part; a use that SRUM recorded once stays one row. With a date
    # window one of the two outside it is marked so; where both are, the
    # period spans it, and the first is to stand for the action. An action of
    # which the records show its end alone has one row, that of its Part 'end'.
    param([hashtable]$Run)
    $endKindsOf = Get-EndKind -ActionPeriods $ActionPeriods -BroaderActions $BroaderActions
    $withTwoRows = Get-EndKind -ActionPeriods @($ActionPeriods | Where-Object { $_['TwoRows'] }) -BroaderActions $BroaderActions
    $stop = [System.Threading.CancellationToken]::None
    if ($null -ne $Run.Progress.Stop) { $stop = $Run.Progress.Stop.Token }
    $counts = $Run.Progress.Counts
    if ($null -eq $counts) { $counts = [long[]]@(0, 0) }
    $counts[1] = $Run.Rows.Count
    $timePlaces = $null
    foreach ($row in $Run.Rows) {
        if ($counts[0] % 1000 -eq 0) { $stop.ThrowIfCancellationRequested() }
        $counts[0]++
        $action = $row['Actions'][0]
        $isRun = $null -ne $row['Attempts'] -or $null -ne $row['Repeats']
        if (-not $isRun -and -not $withTwoRows.ContainsKey($action)) { continue }
        $ends = @()
        if (-not $isRun -and $endKindsOf[$action].Count -gt 0) {
            $ends = @($row['Records'] | Where-Object { @($_['Kinds'] | Where-Object { $endKindsOf[$action] -ccontains $_ }).Count -gt 0 })
            if ($ends.Count -eq $row['Records'].Count) { $row['Part'] = 'end'; continue }
        }
        $period = Get-RowPeriod -Row $row -EndKindsOf $endKindsOf -UtcFields $Run['UtcFields']
        if ($null -eq $period) {
            # A row with no time has no period, whether its end is recorded or not.
            if ($null -ne $row['Time'] -or $ends.Count -eq 0) { $row['Part'] = 'only' }
            continue
        }
        $ended = $period['Ended']
        if ($null -eq $ended) { continue }
        # How long: told of no run of repeats, and only where the changes to the clock
        # are known, each end has one place on it and those between tell it.
        if (-not $isRun -and $Run.HostClock['StepsRead']) {
            if ($null -eq $timePlaces) { $timePlaces = $CompiledHelperTypes['TimePlaces']::new($Run.HostClock, $SameActSeconds) }
            $from = Get-RowPlace -Row $row -HostClock $Run.HostClock
            if ($ended['IsPeriodEnd']) { $to = Get-RecordTicksPlace -Record $ended['Record'] -Ticks $ended['Time'].Ticks -HostClock $Run.HostClock }
            else { $to = $timePlaces.Of($ended['Record'], $ended['Record']['TimeField']) }
            if ($from.Length -eq 1 -and $to.Length -eq 1) { $row['LastedTicks'] = $timePlaces.TimePassed($from[0], $to[0]) }
        }
        $row['Part'] = 'first'
        $last = $row.Clone()
        $last['Part'] = 'last'
        $kind = [DateTimeKind]::Unspecified
        if ($ended['KnownUtc']) { $kind = [DateTimeKind]::Utc }
        $last['Time'] = [DateTime]::SpecifyKind($ended['Time'], $kind)
        $last['TimeKnownUtc'] = $ended['KnownUtc']
        $last['TimeLabel'] = $ended['Label']
        $last['OtherRow'] = $row
        $row['OtherRow'] = $last
        if ($null -eq $Run.DateWindow) { continue }
        foreach ($one in $row, $last) {
            $one['OutsideWindow'] = (Get-DateWindowPlacement -Time $one['Time'] -TimeKnownUtc $one['TimeKnownUtc'] -DateWindow $Run.DateWindow) -ceq 'Outside'
        }
        if ($last['OutsideWindow']) { $row['OutsideWindow'] = $false }
    }
}

function Get-WrittenRow {
    # The rows that the outputs write of -Rows, one an action: for each
    # its own and then its last row, but for the one of the two that the date
    # window leaves out. A List. Pure.
    param($Rows)
    $written = [System.Collections.Generic.List[object]]::new($Rows.Count)
    foreach ($row in $Rows) {
        if (-not $row['OutsideWindow']) { $written.Add($row) }
        if ($null -ne $row['OtherRow'] -and -not $row['OtherRow']['OutsideWindow']) { $written.Add($row['OtherRow']) }
    }
    return ,$written
}
