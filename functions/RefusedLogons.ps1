# SPDX-License-Identifier: 0BSD
# Copyright (C) 2026 by outis
#
# Functions of noctuary, read by noctuary.ps1; not a script to run.

# Stage 3: 3-refused-logons
# A run of attempts ($AttemptRuns) told as one row: what an analyst asks of
# them is how many there were, from where, for whom and until when.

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
    # attempts one whose only record is what all of them hold, so that no
    # attempt's own value is given for every one. Pure.
    param([hashtable]$Row)
    if ($null -eq $Row['Attempts']) { return $Row }
    return $CompiledHelperTypes['AttemptRunRow']::Shown($Row)
}

function Invoke-RefusedLogonRun {
    # The step 'folding the refused logons' (src\AttemptRunFolder.cs): of the
    # rows of each of $AttemptRuns, every run of several attempts is one row, and
    # a logon that got in directly after refused ones gets their number; run.log
    # says how many attempts are on how many rows.
    param([hashtable]$Run)
    $hostClock = $Run['HostClock']
    if ($null -eq $hostClock) { $hostClock = New-EmptyHostClock }
    $stop = [System.Threading.CancellationToken]::None
    if ($null -ne $Run.Progress.Stop) { $stop = $Run.Progress.Stop.Token }
    $counts = $Run.Progress.Counts
    if ($null -eq $counts) { $counts = [long[]]@(0, 0) }
    $rolesByKind = Group-TableRow -Rows $FieldRoles -Field 'RecordKind'
    $specialByKind = Group-TableRow -Rows $SpecialValues -Field 'RecordKind'
    $broaderByNarrower = Group-TableRow -Rows $BroaderActions -Field 'Narrower'
    foreach ($kindOfRun in $AttemptRuns) {
        $folder = $CompiledHelperTypes['AttemptRunFolder']::new($kindOfRun, $rolesByKind, $specialByKind, $broaderByNarrower, $Run['HostFacts'], $RefusedLogonGap)
        $rows = $folder.Fold($Run['Rows'], $Run['RecordsByKind'], $Run['RunningPeriods'], $hostClock['WrittenKnownUtc'], $counts, $stop)
        if ($folder.Seen -eq 0) { continue }
        if ($null -ne $rows) { $Run['Rows'] = $rows }
        Add-RunLogField -Run $Run -Label 'Refused logons' -Value ("attempts: {0}`nrows: {1}`nrows of several attempts: {2}" -f
            (Format-Count $folder.Seen), (Format-Count ($folder.Seen - $folder.Folded + $folder.Several)), (Format-Count $folder.Several))
    }
}
