# SPDX-License-Identifier: 0BSD
# Copyright (C) 2026 by outis
#
# Functions of noctuary, read by noctuary.ps1; not a script to run.

# Change 1-date-window: the date window (ADR 0004). The analyst gives each
# bound, both optional, as text; New-DateWindow checks them once, at the
# run's start, and the window it makes is $Run.DateWindow from then on. Each
# record is placed against it as it is read (Get-DateWindowPlacement), and
# all are kept: rows are made whole, of all their records, and those outside
# the window then taken out (Invoke-RowDateWindow; ADR 0004, 0012). A tool's
# own date filter, where one is used, is given Start and End, or MarginStart
# and MarginEnd where the time it compares is not known to be UTC (ADR 0004).

# One bound as given: the date, then optionally a time to the minute, the
# second or up to seven digits of a second, after a space or a T, then
# optionally Z or +00:00 after a time. [0-9], not \d, which takes any
# Unicode digit; \z, not $, which also matches before a final line feed;
# matched case-sensitively ([regex]::Match), so a lower-case t or z is
# refused.
$DateWindowBoundPattern = '^([0-9]{4})-([0-9]{2})-([0-9]{2})(?:[ T]([0-9]{2}):([0-9]{2})(?::([0-9]{2})(?:\.([0-9]{1,7}))?)?(?:Z|\+00:00)?)?\z'

function ConvertFrom-DateWindowBoundText {
    # The first and last instant, in UTC, of what one bound's text names: a
    # day, a minute, a second, or a part of a second as fine as its digits
    # (ADR 0004: an end given as a day, minute or second covers all of it).
    # Returns @{ First; Last }, each a [DateTime] of kind Utc. Throws a
    # refusal naming -ParameterName where the text is not in an accepted
    # form or names no date and time that exists. Pure.
    param([string]$Text, [string]$ParameterName)
    $parts = [regex]::Match($Text, $DateWindowBoundPattern)
    if (-not $parts.Success) {
        throw ((@("{0}-{1} '{2}'`nis not in an accepted form:" -f $RefusalPrefix, $ParameterName, $Text) + $DateWindowBoundForms) -join "`n")
    }
    $hour = '00'; $minute = '00'; $second = '00'
    $unitTicks = [TimeSpan]::TicksPerDay
    if ($parts.Groups[4].Success) {
        $hour = $parts.Groups[4].Value; $minute = $parts.Groups[5].Value
        $unitTicks = [TimeSpan]::TicksPerMinute
    }
    if ($parts.Groups[6].Success) {
        $second = $parts.Groups[6].Value
        $unitTicks = [TimeSpan]::TicksPerSecond
    }
    $fractionTicks = [long]0
    if ($parts.Groups[7].Success) {
        $digits = $parts.Groups[7].Value
        $fractionTicks = [long]::Parse($digits.PadRight(7, '0'), [Globalization.CultureInfo]::InvariantCulture)
        $unitTicks = [long][Math]::Pow(10, 7 - $digits.Length)
    }
    # The invariant culture's Gregorian calendar, never the machine's; a
    # month 13, a 30 February, an hour 24 or a second 60 does not parse.
    $wholeSecondText = '{0}-{1}-{2} {3}:{4}:{5}' -f $parts.Groups[1].Value, $parts.Groups[2].Value,
        $parts.Groups[3].Value, $hour, $minute, $second
    $wholeSecond = [DateTime]::MinValue
    $styles = [Globalization.DateTimeStyles]::AssumeUniversal -bor [Globalization.DateTimeStyles]::AdjustToUniversal
    if (-not [DateTime]::TryParseExact($wholeSecondText, 'yyyy-MM-dd HH:mm:ss',
            [Globalization.CultureInfo]::InvariantCulture, $styles, [ref]$wholeSecond)) {
        throw ("{0}-{1} '{2}'`nnames no date and time that exists" -f $RefusalPrefix, $ParameterName, $Text)
    }
    $first = $wholeSecond.AddTicks($fractionTicks)
    # A unit starts on a multiple of its own length, so its last tick is at
    # most DateTime.MaxValue: 9999-12-31 as an end is the last tick there is.
    return @{ First = $first; Last = $first.AddTicks($unitTicks - 1) }
}

function New-DateWindow {
    # The run's date window from the two bounds' texts, as -StartUtc and
    # -EndUtc gave them ($null where a bound was not given; untyped, so
    # that $null is not turned into an empty text, which is refused):
    # $null where neither was given; otherwise a hashtable holding
    #   StartText, EndText     - the bounds as given, or $null
    #   Start, End             - the first instant of the start's unit and
    #                            the last of the end's, in UTC; both
    #                            inclusive; $null for a bound not given
    #   MarginStart, MarginEnd - Start and End widened by the margin for a
    #                            time not known to be UTC
    # Throws a refusal for a bound not accepted or an end before the start.
    # Pure but for the CONFIG values it reads.
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '',
        Justification = 'Makes a hashtable in memory; changes nothing outside it.')]
    param($StartText, $EndText)
    if ($null -eq $StartText -and $null -eq $EndText) { return $null }
    $window = @{
        StartText = $StartText; EndText = $EndText
        Start = $null; End = $null; MarginStart = $null; MarginEnd = $null
    }
    if ($null -ne $StartText) {
        $window.Start = (ConvertFrom-DateWindowBoundText -Text $StartText -ParameterName 'StartUtc').First
        $window.MarginStart = Get-ShiftedTimeWithinRange -Utc $window.Start -Hours $DateWindowMarginEarliestOffsetHours
    }
    if ($null -ne $EndText) {
        $window.End = (ConvertFrom-DateWindowBoundText -Text $EndText -ParameterName 'EndUtc').Last
        $window.MarginEnd = Get-ShiftedTimeWithinRange -Utc $window.End -Hours $DateWindowMarginLatestOffsetHours
    }
    if ($null -ne $window.Start -and $null -ne $window.End -and $window.End -lt $window.Start) {
        throw ("{0}-EndUtc '{1}'`nends before -StartUtc '{2}' starts" -f $RefusalPrefix, $EndText, $StartText)
    }
    return $window
}

function Get-ShiftedTimeWithinRange {
    # A UTC time moved by a number of hours, held to DateTime's range, so
    # that a bound in the first or last hours there is widened as far as
    # times go. Pure.
    param([DateTime]$Utc, [int]$Hours)
    $ticks = $Utc.Ticks + [long]$Hours * [TimeSpan]::TicksPerHour
    $ticks = [Math]::Max([DateTime]::MinValue.Ticks, [Math]::Min([DateTime]::MaxValue.Ticks, $ticks))
    return New-Object DateTime -ArgumentList ([long]$ticks), ([DateTimeKind]::Utc)
}

function Get-DateWindowPlacement {
    # Where one time, a record's or a row's, falls against the date window
    # (ADR 0004):
    #   'Inside'       - a time known to be UTC, between the bounds
    #   'KeptOnMargin' - a time not known to be UTC (of unknown zone, or a
    #                    local time not converted) that, read in some zone
    #                    of the margin, falls between the bounds: kept, its
    #                    row's caveat and the Warnings count the caller's
    #   'Outside'      - any other
    # Both bounds inclusive; a bound not given limits nothing. -Time is the
    # time as the record gives it, of kind Utc where -TimeKnownUtc; a time
    # UTC by noctuary's own test not yet reviewed, or a local time already
    # converted, is known to be UTC here (ADR 0001, 0004). A record
    # whose time could not be read is not this function's to place. The
    # caller calls it only where $Run.DateWindow is not $null. Pure.
    param(
        [DateTime]$Time,
        [bool]$TimeKnownUtc,
        [ValidateNotNull()][hashtable]$DateWindow
    )
    if ($TimeKnownUtc -and $Time.Kind -ne [DateTimeKind]::Utc) { throw 'a time known to be UTC must be of kind Utc' }
    return Get-PeriodPlacement -Start $Time -End $Time -KnownUtc $TimeKnownUtc -DateWindow $DateWindow
}

function Get-WindowBound {
    # The bounds a time is held against, @{ From; To; Kept }: the window's own
    # where it is known to be UTC, else the margin's; From and To $null for a
    # bound not given; Kept, the placement of a time between them. Pure.
    param([bool]$KnownUtc, [ValidateNotNull()][hashtable]$DateWindow)
    if ($KnownUtc) { return @{ From = $DateWindow.Start; To = $DateWindow.End; Kept = 'Inside' } }
    return @{ From = $DateWindow.MarginStart; To = $DateWindow.MarginEnd; Kept = 'KeptOnMargin' }
}

function Get-PeriodPlacement {
    # Where a period falls against the date window, in Get-DateWindowPlacement's
    # words: in it where any part of the period is, both ends and both bounds
    # included. -Start, -End: its times, in UTC where -KnownUtc. Pure.
    param([DateTime]$Start, [DateTime]$End, [bool]$KnownUtc, [ValidateNotNull()][hashtable]$DateWindow)
    $bound = Get-WindowBound -KnownUtc $KnownUtc -DateWindow $DateWindow
    # DateTime compares ticks alone, whatever the kind.
    if (($null -ne $bound['From'] -and $End -lt $bound['From']) -or ($null -ne $bound['To'] -and $Start -gt $bound['To'])) { return 'Outside' }
    return $bound['Kept']
}

function Get-RowPeriod {
    # The time a row's action went on for, @{ Start; End; KnownUtc; Use }, or
    # $null for an action that is a moment, one whose end no record of the row
    # gives among them; where the action has no EndKinds, the end is that of its
    # connection, which a record taken in brings. Use: '' where a record shows
    # the start and another the end, or the first and the last of several refused logons; of a
    # program's use in SRUM 'from' where the record gives its start, 'after'
    # where Start is only a time it came after. -EndKindsOf: $ActionPeriods, an
    # action to its EndKinds. Pure.
    param($Row, [hashtable]$EndKindsOf, $UtcFields)
    $attempts = $Row['Attempts']
    if ($null -ne $attempts) {
        return @{ Start = $Row['Time']; End = $attempts['Last']['Time']; KnownUtc = ($Row['TimeKnownUtc'] -and $attempts['Last']['KnownUtc']); Use = '' }
    }
    $first = $Row['Records'][0]
    if ($null -ne $first['PeriodEnd']) {
        $use = 'after'
        foreach ($kind in $SrumPeriodUse['Kinds']) { if ($kind['GivesStart'] -and $first['Kinds'] -ccontains $kind['Name']) { $use = 'from' } }
        return @{ Start = $first['PeriodStart']; End = $first['PeriodEnd']; KnownUtc = $first['PeriodKnownUtc']; Use = $use }
    }
    if ($null -eq $Row['Time']) { return $null }
    $ended = $null
    foreach ($action in $Row['Actions']) {
        if (-not $EndKindsOf.ContainsKey($action)) { continue }
        if ($EndKindsOf[$action].Count -eq 0) {
            foreach ($entry in $Row['CrossReferences']) { if ($entry['TakenIn'] -and $entry['Via'] -ceq $ConnectionEndedVia -and $null -ne $entry['Time']) { $ended = $entry['Time'] } }
            continue
        }
        foreach ($record in $Row['Records']) {
            $endKind = @($record['Kinds'] | Where-Object { $EndKindsOf[$action] -ccontains $_ })
            if ($endKind.Count -eq 0) { continue }
            $time = Get-RecordTime -Record $record -RecordKind $endKind[0] -Field $record['TimeField'] -UtcFields $UtcFields
            if ($null -ne $time['Time'] -and ($null -eq $ended -or $time['Time'] -gt $ended['Time'])) { $ended = $time }
        }
    }
    if ($null -eq $ended) { return $null }
    $period = @{ Start = $Row['Time']; End = $ended['Time']; KnownUtc = ($Row['TimeKnownUtc'] -and $ended['KnownUtc']); Use = '' }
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
        if ($Period['Use'] -ceq '') { $caveats.Add($PeriodCaveats['ended after']) } else { $caveats.Add($PeriodCaveats['last recorded after']) }
    }
    return ,$caveats.ToArray()
}

function Select-RowInWindow {
    # The rows against the date window: @{ Rows; Outside; ForPeriod; PastBounds;
    # Waiting }, Rows those kept and Outside those taken out, each a List in their
    # order. A row is kept where its own time is in the window or any part of its
    # period is; one whose time cannot be read is kept, not placed. No other time
    # of its records counts. ForPeriod: how many are kept for their period alone;
    # PastBounds: how many reach past a bound. Sets Placement and the caveats of
    # the rows given. -EndKindsOf: Get-RowPeriod's; -Counts: the rows done and
    # their number; -Stop: a CancellationToken.
    # Refused logons are one action only once they are folded, so they are asked
    # twice: before, a row whose first record is of -NotYetFolded's kinds is kept
    # though it is outside, and counted in Waiting; after, only the rows of the
    # kind -OnlyOf are looked at, and every other is kept as it is.
    param($Rows, [hashtable]$EndKindsOf, $UtcFields, [hashtable]$DateWindow, [long[]]$Counts, [System.Threading.CancellationToken]$Stop,
        [string[]]$NotYetFolded = @(), [string]$OnlyOf = '')
    $kept = [System.Collections.Generic.List[object]]::new()
    $outside = [System.Collections.Generic.List[object]]::new()
    $forPeriod = 0
    $pastBounds = 0
    $waiting = 0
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

        $hasPeriod = $null -ne $row['Attempts'] -or $null -ne $row['Records'][0]['PeriodEnd']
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
            if ($isWaiting) { $waiting++; $kept.Add($row) } else { $outside.Add($row) }
            continue
        }
        if ($placement -ceq 'KeptOnMargin') { Add-RowCaveat -Row $row -Caveat ('time: kept on the date window''s margin (' + $row['TimeLabel'] + ')') }
        $kept.Add($row)
    }
    return @{ Rows = $kept; Outside = $outside; ForPeriod = $forPeriod; PastBounds = $pastBounds; Waiting = $waiting }
}

function Get-RowInWindow {
    # Select-RowInWindow's answer for $Run.Rows, with the run's own tables,
    # counts and stop. -Choice: its -NotYetFolded or -OnlyOf.
    param([hashtable]$Run, [hashtable]$Choice)
    $endKindsOf = @{}
    foreach ($row in $ActionPeriods) { $endKindsOf[$row['Action']] = $row['EndKinds'] }
    $counts = $Run.Progress.Counts
    if ($null -eq $counts) { $counts = [long[]]@(0, 0) }
    $stop = [System.Threading.CancellationToken]::None
    if ($null -ne $Run.Progress.Stop) { $stop = $Run.Progress.Stop.Token }
    return Select-RowInWindow -Rows $Run.Rows -EndKindsOf $endKindsOf -UtcFields $Run['UtcFields'] -DateWindow $Run.DateWindow -Counts $counts -Stop $stop @Choice
}

function Invoke-RowDateWindow {
    # The step 'applying the date window': takes the rows outside it out of
    # $Run.Rows, into $Run.RowsOutside, once every row is made and whole, but for
    # refused logons, which Invoke-RefusedLogonRun takes out once it has folded
    # them. With no date window it changes nothing. What it did is in the run log.
    param([hashtable]$Run)
    if ($null -eq $Run.DateWindow -or $null -eq $Run['Rows']) { return }
    $selected = Get-RowInWindow -Run $Run -Choice @{ NotYetFolded = [string[]]@(foreach ($kindOfRun in $AttemptRuns) { $kindOfRun['RecordKind'] }) }
    $Run.Rows = $selected['Rows']
    $Run.RowsOutside = $selected['Outside']
    $lines = @(
        'rows taken out: {0}' -f (Format-Count $selected['Outside'].Count)
        'kept for a period: {0}' -f (Format-Count $selected['ForPeriod'])
        'reaching past a bound: {0}' -f (Format-Count $selected['PastBounds'])
    )
    if ($selected['Waiting'] -gt 0) { $lines += 'refused logons outside it, told once they are folded: {0}' -f (Format-Count $selected['Waiting']) }
    Write-RunLogField 'Outside window' ($lines -join "`n")
}
