# SPDX-License-Identifier: 0BSD
# Copyright (C) 2026 by outis
#
# Functions of noctuary, read by noctuary.ps1; not a script to run.

# The date window on rows (ADR 0004, 0012): made as if no window were given,
# those outside it are then taken out. The window itself, and where a time
# falls against it: modules\Common\DateWindow.ps1.

function Get-RecordPeriod {
    # The time in which what a record of a period shows can lie, for the date
    # window: @{ Start; End; Recorded; KnownUtc; Use }, Recorded the last time the
    # record itself gives and Use as Get-RowPeriod has it. A use in SRUM can lie up
    # to a minute after its last writing, and one whose beginning nothing held
    # bounds is taken to have begun as long before its first as a period lasts
    # ($SrumPeriodUse). -Record: one with a PeriodEnd. Pure.
    param($Record)
    $period = @{ Start = $Record['PeriodStart']; End = $Record['PeriodEnd']; Recorded = $Record['PeriodEnd']; KnownUtc = $Record['PeriodKnownUtc']; Use = '' }
    foreach ($kind in $SrumPeriodUse['Kinds']) {
        if ($Record['Kinds'] -cnotcontains $kind['Name']) { continue }
        $period['Use'] = 'after'
        if ($kind['GivesStart']) { $period['Use'] = 'from' }
        elseif (-not $Record['Fields'].ContainsKey('InUseAfter')) { $period['Start'] = $period['Start'].AddSeconds(-$kind['OldestPeriodSeconds']) }
        # Up to the last tick before the next minute.
        if ($kind['UseAfterSeconds'] -gt 0) { $period['End'] = $period['End'].AddSeconds($kind['UseAfterSeconds']).AddTicks(-1) }
    }
    return $period
}

function Get-RowPeriod {
    # The time a row's action went on for, @{ Start; End; KnownUtc; Use; Ended }, or
    # $null for an action that is a moment, one whose end no record of the row
    # gives among them; where the action has no EndKinds, the end is that of its
    # connection, of the network logon or of the process, which a record taken in
    # brings. Use: ''
    # where a record shows the start and another the end, or the first and the
    # last of several refused logons or of several actions alike; 'ended by' where End is only a time by which
    # a network logon or a connection had ended; of a program's use in SRUM 'from'
    # where the record gives its start, 'after' where Start is only a time it came
    # after; 'from' too of a PowerShell engine with errors, which ran until the
    # last of them at least, and from the first where its start is not known: a
    # script blocked before the error whose row it is; of any other record that
    # gives a period, ''. Ended: of a period that a record of the row, or one
    # taken in, ends, that time as the record gives it, which End is not where the
    # clock was set back in between: @{ Time; KnownUtc; Label; Record }; of several
    # the last one's, and of a use that SRUM recorded more than once
    # its last writing, with IsPeriodEnd, since that time is not its record's own.
    # Recorded, of a record that gives a period: Get-RecordPeriod's.
    # -EndKindsOf: Get-EndKind's. Pure.
    param($Row, [hashtable]$EndKindsOf, $UtcFields)
    $several = $CompiledHelperTypes['AttemptRunRow']::RunOf($Row)
    if ($null -ne $several) {
        $lastRow = $several['Rows'][$several['Rows'].Count - 1]
        return @{ Start = $Row['Time']; End = $several['Last']['Time']; KnownUtc = ($Row['TimeKnownUtc'] -and $several['Last']['KnownUtc']); Use = ''
            Ended = @{ Time = $several['Last']['Time']; KnownUtc = $several['Last']['KnownUtc']; Label = $lastRow['TimeLabel']; Record = $lastRow['Records'][0] } }
    }
    $errors = $Row['EngineErrors']
    if ($null -ne $errors) {
        $start = @{ Time = $Row['Time']; KnownUtc = $Row['TimeKnownUtc'] }
        if ($null -eq $errors['FirstRecord']) { $start = $errors['First'] }
        return @{ Start = $start['Time']; End = $errors['Last']['Time']; KnownUtc = ($start['KnownUtc'] -and $errors['Last']['KnownUtc']); Use = 'from' }
    }
    $first = $Row['Records'][0]
    if ($null -ne $first['PeriodEnd']) {
        $period = Get-RecordPeriod -Record $first
        if ($period['Use'] -cne '' -and $first['Fields'].ContainsKey('TimesRecorded')) {
            $period['Ended'] = @{ Time = $first['PeriodEnd']; KnownUtc = $first['PeriodKnownUtc']; Label = $Row['TimeLabel']; Record = $first; IsPeriodEnd = $true }
        }
        return $period
    }
    if ($null -eq $Row['Time']) { return $null }
    $ended = $null
    $endRecord = $null
    $use = ''
    foreach ($action in $Row['Actions']) {
        if (-not $EndKindsOf.ContainsKey($action)) { continue }
        if ($EndKindsOf[$action].Count -eq 0) {
            foreach ($entry in $Row['CrossReferences']) {
                if (-not $entry['TakenIn'] -or $null -eq $entry['Time']) { continue }
                if ($entry['Via'] -cin $ConnectionEndedVia, $NetworkLogonEndedVia) { $use = 'ended by' } elseif ($entry['Via'] -cne $ProcessExit['Via']) { continue }
                $ended = $entry['Time']
                $endRecord = $entry['Record']
            }
            continue
        }
        foreach ($record in $Row['Records']) {
            $endKind = @($record['Kinds'] | Where-Object { $EndKindsOf[$action] -ccontains $_ })
            if ($endKind.Count -eq 0) { continue }
            $time = Get-RecordTime -Record $record -RecordKind $endKind[0] -Field $record['TimeField'] -UtcFields $UtcFields
            if ($null -ne $time['Time'] -and ($null -eq $ended -or $time['Time'] -gt $ended['Time'])) { $ended = $time; $endRecord = $record }
        }
    }
    if ($null -eq $ended) { return $null }
    $period = @{ Start = $Row['Time']; End = $ended['Time']; KnownUtc = ($Row['TimeKnownUtc'] -and $ended['KnownUtc']); Use = $use
        Ended = @{ Time = $ended['Time']; KnownUtc = $ended['KnownUtc']; Label = $ended['Label']; Record = $endRecord } }
    # The host's clock was set back in it: from the lower time to the higher.
    if ($period['End'] -lt $period['Start']) { $period['Start'], $period['End'] = $period['End'], $period['Start'] }
    return $period
}

function Get-PeriodCaveat {
    # The caveats of a row whose period (Get-RowPeriod's) reaches past a bound
    # of the date window, in $PeriodCaveats' words: string[]. Pure.
    param($Row, [hashtable]$Period, [hashtable]$DateWindow)
    $bound = Get-WindowBound -KnownUtc $Period['KnownUtc'] -DateWindow $DateWindow
    $isBefore = { param($Time) $null -ne $bound['From'] -and $Time -lt $bound['From'] }
    $isAfter = { param($Time) $null -ne $bound['To'] -and $Time -gt $bound['To'] }
    $caveats = [System.Collections.Generic.List[string]]::new()
    if ($Period['Use'] -ceq 'after') {
        # The row's time is when the use was first recorded.
        if (& $isAfter $Row['Time']) { return ,[string[]]@($PeriodCaveats['first recorded after']) }
        if (& $isBefore $Row['Time']) { $caveats.Add($PeriodCaveats['first recorded before']) }
        elseif (& $isBefore $Period['Start']) { $caveats.Add($PeriodCaveats['may have begun before']) }
    } elseif (& $isBefore $Period['Start']) {
        $caveats.Add($PeriodCaveats['began before'])
    }
    if (& $isAfter $Period['End']) {
        # Of a use recorded to the end of the window alone, what lies past it is only possible.
        $isRecordedIn = $null -ne $Period['Recorded'] -and -not (& $isAfter $Period['Recorded'])
        switch ($Period['Use']) {
            ''         { $caveats.Add($PeriodCaveats['ended after']) }
            'ended by' { $caveats.Add($PeriodCaveats['may have ended after']) }
            default    { if ($isRecordedIn) { $caveats.Add($PeriodCaveats['may have ended after']) } else { $caveats.Add($PeriodCaveats['last recorded after']) } }
        }
    }
    return ,$caveats.ToArray()
}

function Select-RowInWindow {
    # The rows against the date window: @{ Rows; Outside; ForPeriod; PastBounds;
    # Waiting; WaitingRepeats }, Rows those kept and Outside those taken out, each a List in their
    # order. A row is kept where its own time is in the window or any part of its
    # period is; one whose time cannot be read is kept, not placed. No other time
    # of its records counts. ForPeriod: how many are kept for their period alone;
    # PastBounds: how many reach past a bound. Sets Placement and the caveats of
    # the rows given. -EndKindsOf: Get-RowPeriod's; -Counts: the rows done and
    # their number; -Stop: a CancellationToken.
    # Refused logons are one action only once they are folded, so they are asked
    # twice: before, a row whose first record is of -NotYetFolded's kinds is kept
    # though it is outside, and counted in Waiting; after, only the rows of the
    # kind -OnlyOf are looked at, and every other is kept as it is. So are the
    # rows of -RepeatFolders (Get-RepeatFolder's), which wait in WaitingRepeats for
    # Invoke-RepeatFold.
    param($Rows, [hashtable]$EndKindsOf, $UtcFields, [hashtable]$DateWindow, [long[]]$Counts, [System.Threading.CancellationToken]$Stop,
        [string[]]$NotYetFolded = @(), [string]$OnlyOf = '', $RepeatFolders = @())
    $kept = [System.Collections.Generic.List[object]]::new()
    $outside = [System.Collections.Generic.List[object]]::new()
    $forPeriod = 0
    $pastBounds = 0
    $waiting = 0
    $waitingRepeats = 0
    # Nearly every row is a moment, held against these without a call.
    $utcBound = Get-WindowBound -KnownUtc $true -DateWindow $DateWindow
    $marginBound = Get-WindowBound -KnownUtc $false -DateWindow $DateWindow
    $Counts[1] += $Rows.Count
    $done = 0
    foreach ($row in $Rows) {
        if ($done % 1000 -eq 0) { $Stop.ThrowIfCancellationRequested() }
        $done++
        $Counts[0]++
        if ($OnlyOf -cne '' -and $row['Records'][0]['Kinds'] -cnotcontains $OnlyOf) { $kept.Add($row); continue }
        $time = $row['Time']
        if ($null -eq $time) { $kept.Add($row); continue }
        $bound = $marginBound
        if ($row['TimeKnownUtc']) { $bound = $utcBound }
        $placement = $bound['Kept']
        if (($null -ne $bound['From'] -and $time -lt $bound['From']) -or ($null -ne $bound['To'] -and $time -gt $bound['To'])) { $placement = 'Outside' }

        $hasPeriod = $null -ne $row['Attempts'] -or $null -ne $row['Repeats'] -or $null -ne $row['EngineErrors'] -or $null -ne $row['Records'][0]['PeriodEnd']
        foreach ($action in $row['Actions']) { if ($EndKindsOf.ContainsKey($action)) { $hasPeriod = $true } }
        $period = $null
        if ($hasPeriod) { $period = Get-RowPeriod -Row $row -EndKindsOf $EndKindsOf -UtcFields $UtcFields }
        if ($null -ne $period) {
            if ($placement -ceq 'Outside') {
                $placement = Get-PeriodPlacement -Start $period['Start'] -End $period['End'] -KnownUtc $period['KnownUtc'] -DateWindow $DateWindow
                if ($placement -cne 'Outside') { $forPeriod++ }
            }
            if ($placement -cne 'Outside') {
                $caveats = Get-PeriodCaveat -Row $row -Period $period -DateWindow $DateWindow
                foreach ($caveat in $caveats) { Add-RowCaveat -Row $row -Caveat $caveat }
                if ($caveats.Count -gt 0) { $pastBounds++ }
            }
        }
        $row['Placement'] = $placement
        if ($placement -ceq 'Outside') {
            $isWaiting = $false
            foreach ($kind in $NotYetFolded) { if ($row['Records'][0]['Kinds'] -ccontains $kind) { $isWaiting = $true } }
            $isRepeat = $false
            foreach ($folder in $RepeatFolders) { if ($folder.IsOfKind($row)) { $isRepeat = $true } }
            if ($isWaiting) { $waiting++ } elseif ($isRepeat) { $waitingRepeats++ }
            if ($isWaiting -or $isRepeat) { $kept.Add($row) } else { $outside.Add($row) }
            continue
        }
        if ($placement -ceq 'KeptOnMargin') { Add-RowCaveat -Row $row -Caveat ('time: kept on the date window''s margin (' + $row['TimeLabel'] + ')') }
        $kept.Add($row)
    }
    return @{ Rows = $kept; Outside = $outside; ForPeriod = $forPeriod; PastBounds = $pastBounds; Waiting = $waiting; WaitingRepeats = $waitingRepeats }
}

function Get-EndKind {
    # $ActionPeriods as a hashtable, each action, and every narrower one, to its
    # EndKinds. Pure.
    param([object[]]$ActionPeriods, [object[]]$BroaderActions)
    $broaderOf = Group-TableRow -Rows $BroaderActions -Field 'Narrower'
    $endKindsOf = @{}
    foreach ($row in $ActionPeriods) { $endKindsOf[$row['Action']] = $row['EndKinds'] }
    foreach ($narrower in $broaderOf.Keys) {
        foreach ($action in (Get-ActionAndBroader -Action $narrower -BroaderActions $broaderOf)) {
            if (-not $endKindsOf.ContainsKey($narrower) -and $endKindsOf.ContainsKey($action)) { $endKindsOf[$narrower] = $endKindsOf[$action] }
        }
    }
    return $endKindsOf
}

function Get-RowInWindow {
    # Select-RowInWindow's answer for $Run.Rows, with the run's own tables,
    # counts and stop. -Choice: its -NotYetFolded, with -RepeatFolders, or -OnlyOf.
    # -Rows: some of them, where not all are asked.
    param([hashtable]$Run, [hashtable]$Choice = @{}, $Rows = $Run.Rows)
    $endKindsOf = Get-EndKind -ActionPeriods $ActionPeriods -BroaderActions $BroaderActions
    $counts = $Run.Progress.Counts
    if ($null -eq $counts) { $counts = [long[]]@(0, 0) }
    $stop = [System.Threading.CancellationToken]::None
    if ($null -ne $Run.Progress.Stop) { $stop = $Run.Progress.Stop.Token }
    return Select-RowInWindow -Rows $Rows -EndKindsOf $endKindsOf -UtcFields $Run['UtcFields'] -DateWindow $Run.DateWindow -Counts $counts -Stop $stop @Choice
}

function Invoke-RowDateWindow {
    # The step 'applying the date window': takes the rows outside it out of
    # $Run.Rows, into $Run.RowsOutside, once every row is made and whole, but for
    # refused logons and the actions of $FoldedKinds, which Invoke-RefusedLogonRun
    # and Invoke-RepeatFold take out once they have folded them. With no date
    # window it changes nothing. What it did is in the run log.
    param([hashtable]$Run)
    if ($null -eq $Run.DateWindow -or $null -eq $Run['Rows']) { return }
    $selected = Get-RowInWindow -Run $Run -Choice @{ NotYetFolded = [string[]]@(foreach ($kindOfRun in $AttemptRuns) { $kindOfRun['RecordKind'] }); RepeatFolders = (Get-RepeatFolder -Run $Run) }
    $Run.Rows = $selected['Rows']
    $Run.RowsOutside = $selected['Outside']
    $lines = @(
        'rows taken out: {0}' -f (Format-Count $selected['Outside'].Count)
        'kept for a period: {0}' -f (Format-Count $selected['ForPeriod'])
        'reaching past a bound: {0}' -f (Format-Count $selected['PastBounds'])
    )
    if ($selected['Waiting'] -gt 0) { $lines += 'refused logons outside it, told once they are folded: {0}' -f (Format-Count $selected['Waiting']) }
    if ($selected['WaitingRepeats'] -gt 0) { $lines += 'repeated actions outside it, told once they are folded: {0}' -f (Format-Count $selected['WaitingRepeats']) }
    Write-RunLogField 'Outside window' ($lines -join "`n")
}
