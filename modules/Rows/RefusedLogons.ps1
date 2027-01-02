# SPDX-License-Identifier: 0BSD
# Copyright (C) 2026 by outis
#
# Functions of noctuary, read by noctuary.ps1; not a script to run.

# Stage 3: 3-refused-logons
# A run of attempts ($AttemptRuns) told as one row: what an analyst asks of
# them is how many there were, from where, for whom and until when.

# Refused logons so far apart, or farther, are two rows: the attempts after such
# a pause are an action of their own. noctuary's own choice.
$RefusedLogonGap = [TimeSpan]::FromHours(1)

# A password spray, one row whatever the accounts: refused logons of one type
# from one address, each no longer after the one before than $SprayPause, for at
# least $SprayLeastAccounts accounts, none of them tried as often as there are
# accounts. Our own choice, inside what one staged spray allows: of 18 accounts,
# 21 to 42 s apart, it is found whole with a pause of 1 to 10 minutes and a least
# number of 3 to 18. The knowledge base holds neither number as settled.
$SprayPause = [TimeSpan]::FromMinutes(5)
$SprayLeastAccounts = 5

function Add-MeetingAttempt {
    # Keeps on a row of several attempts which of them meet what gives it a
    # match: MetBy, a match's Indicator, of a condition over several actions
    # its Behaviour, or of a case indicator its Name, to @{ Places; First;
    # Last }, their places in its Attempts.Rows, which are in the clock's
    # order. -Places: some of them, the lowest first.
    param([hashtable]$Attempts, [string]$Match, [int[]]$Places)
    $met = $null
    if (-not $Attempts['MetBy'].TryGetValue($Match, [ref]$met)) {
        $met = @{ Places = [System.Collections.Generic.HashSet[int]]::new(); First = $Places[0]; Last = $Places[$Places.Length - 1] }
        $Attempts['MetBy'][$Match] = $met
    }
    $met['Places'].UnionWith($Places)
    if ($Places[0] -lt $met['First']) { $met['First'] = $Places[0] }
    if ($Places[$Places.Length - 1] -gt $met['Last']) { $met['Last'] = $Places[$Places.Length - 1] }
}

function Get-ShownRow {
    # The row as its Descriptor and Details speak of it: itself, or of several
    # attempts, or of several actions alike in everything but the time, one whose
    # only record is what all of them hold, so that no one's own value is given for
    # every one; of several files recorded in
    # Amcache together one whose only record tells of them all; and without a
    # sleep time that a report of a wake does not give (Get-RowWithoutSleepTime).
    # Pure.
    param([hashtable]$Row)
    if ($null -ne $Row['Attempts'] -or $null -ne $Row['Repeats']) { return $CompiledHelperTypes['AttemptRunRow']::Shown($Row) }
    if ($null -eq $Row['FilesTogether']) { return Get-RowWithoutSleepTime -Row $Row }
    $shown = $Row.Clone()
    $shown['Records'] = [object[]]@($Row['FilesTogether'])
    $shown['Traces'] = [object[]]@($Row['Traces'][0])
    return $shown
}

function Invoke-RefusedLogonRun {
    # The step 'folding the refused logons' (src\AttemptRunFolder.cs): of the
    # rows of each of $AttemptRuns, every run of several attempts is one row, so
    # is every password spray, and a logon that got in after refused ones gets
    # their number. With a date window it then takes out the rows no part of
    # which is in it, as the step 'applying the date window' did of every other.
    # run.log says how many attempts are on how many rows.
    param([hashtable]$Run)
    $stop = [System.Threading.CancellationToken]::None
    if ($null -ne $Run.Progress.Stop) { $stop = $Run.Progress.Stop.Token }
    $counts = $Run.Progress.Counts
    if ($null -eq $counts) { $counts = [long[]]@(0, 0) }
    $rolesByKind = Group-TableRow -Rows $FieldRoles -Field 'RecordKind'
    $specialByKind = Group-TableRow -Rows $SpecialValues -Field 'RecordKind'
    $broaderByNarrower = Group-TableRow -Rows $BroaderActions -Field 'Narrower'
    foreach ($kindOfRun in $AttemptRuns) {
        $folder = $CompiledHelperTypes['AttemptRunFolder']::new($kindOfRun, $rolesByKind, $specialByKind, $broaderByNarrower, $Run['HostFacts'], $RefusedLogonGap, $SprayPause, $SprayLeastAccounts)
        $rows = $folder.Fold($Run['Rows'], $Run['RecordsByKind'], $Run['RunningPeriods'], $counts, $stop)
        if ($folder.Seen -eq 0) { continue }
        if ($null -ne $rows) { $Run['Rows'] = $rows }
        $attempts = $folder.Seen
        $rowCount = $folder.Seen - $folder.Folded + $folder.Several
        $several = $folder.Several
        $ofWindow = @()
        if ($null -ne $Run['DateWindow']) {
            $selected = Get-RowInWindow -Run $Run -Choice @{ OnlyOf = $kindOfRun['RecordKind'] }
            $Run['Rows'] = $selected['Rows']
            $Run['RowsOutside'] = [object[]]@($Run['RowsOutside']; $selected['Outside'])
            $attemptsOut = 0
            foreach ($row in $selected['Outside']) {
                $rowCount--
                if ($null -eq $row['Attempts']) { $attemptsOut++ } else { $attemptsOut += $row['Attempts']['Count']; $several-- }
            }
            $attempts -= $attemptsOut
            $ofWindow = @(
                'attempts taken out, outside the date window: {0}' -f (Format-Count $attemptsOut)
                'kept for a period: {0}' -f (Format-Count $selected['ForPeriod'])
                'reaching past a bound: {0}' -f (Format-Count $selected['PastBounds'])
            )
        }
        Add-RunLogField -Run $Run -Label 'Refused logons' -Value (@(
                'attempts: {0}' -f (Format-Count $attempts)
                'rows: {0}' -f (Format-Count $rowCount)
                'rows of several attempts: {0}' -f (Format-Count $several)
                $ofWindow
            ) -join "`n")
    }
}
