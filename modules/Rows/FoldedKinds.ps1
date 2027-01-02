# SPDX-License-Identifier: 0BSD
# Copyright (C) 2026 by outis
#
# Functions of noctuary, read by noctuary.ps1; not a script to run.

# The actions alike in everything but the time, told as one row ($FoldedKinds):
# what an analyst asks of a routine act is how often it was, from when to when,
# and whether one of them was unlike the rest.

function Get-RepeatFolder {
    # What folds the rows of each of $FoldedKinds (src\RepeatFolder.cs), and tells
    # which rows are of it: an array, empty in a run that read no event record,
    # which has no such row.
    param([hashtable]$Run)
    if ($null -eq $Run.ComputerAccountSids -and $null -eq $Run['RecordsByKind']) { return ,[object[]]@() }
    if ($null -eq $Run.ComputerAccountSids) { $Run.ComputerAccountSids = Get-ComputerAccountSid -RecordsByKind $Run['RecordsByKind'] }
    $rolesByKind = Group-TableRow -Rows $FieldRoles -Field 'RecordKind'
    $specialByKind = Group-TableRow -Rows $SpecialValues -Field 'RecordKind'
    return ,[object[]]@(foreach ($kind in $FoldedKinds) {
            $CompiledHelperTypes['RepeatFolder']::new($kind, $rolesByKind, $specialByKind, [string]$Run.HostFacts['Name'], $Run.ComputerAccountSids)
        })
}

function Set-RepeatInWindow {
    # How many of the actions a row stands for are in the date window, or on its
    # margin, each by its own time alone: InWindow of its Repeats.
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '',
        Justification = 'Changes a row in memory; nothing outside it.')]
    param([hashtable]$Row, [hashtable]$DateWindow)
    $inWindow = 0
    foreach ($one in $Row['Repeats']['Rows']) {
        if ((Get-DateWindowPlacement -Time $one['Time'] -TimeKnownUtc $one['TimeKnownUtc'] -DateWindow $DateWindow) -cne 'Outside') { $inWindow++ }
    }
    $Row['Repeats']['InWindow'] = $inWindow
}

function Update-CaseIndicatorCount {
    # Takes rows that are gone off the numbers of each case indicator they
    # matched: -Rows of them, and -Actions, the actions they stood for.
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '',
        Justification = 'Changes counts in memory; nothing outside them.')]
    param([hashtable]$Run, [hashtable]$Row, [int]$Rows, [int]$Actions)
    foreach ($match in $Row['Matches']) {
        # Neither an indicator nor a condition.
        if ($match['Indicator'] -cne '' -or $match['Behaviour'] -cne '') { continue }
        $value = $match['Name'].Substring('case indicator: '.Length)
        $Run.CaseIndicatorRows[$value] -= $Rows
        $Run.CaseIndicatorAttempts[$value] -= $Actions
    }
}

function Move-RecordOutOfRow {
    # Counts the records of rows that the date window has just taken out as of no
    # row, by Get-RecordCount's reasons, and returns how many. No other row has one
    # of them: each is the row's own, or was taken in by it alone.
    param([hashtable]$Run, $Rows)
    $moved = 0
    foreach ($row in $Rows) {
        foreach ($record in (Get-RecordWithTakenIn -Row $row)) {
            $reason = 'of an action outside the date window'
            if ($record['Placement'] -ceq 'Outside') { $reason = 'outside the date window' }
            $Run.RecordCounts['InRows']--
            $Run.RecordCounts['NotInRows'][$reason]++
            $moved++
        }
    }
    return $moved
}

function Invoke-RepeatFold {
    # The step 'folding the repeated actions', once every row has its matches,
    # its level, its noise rule and every caveat: of the rows of each of
    # $FoldedKinds those alike in everything but the time are one row. With a
    # date window it then takes out the rows no part of which is in it, as the
    # step 'applying the date window' did of every other. run.log says how many
    # actions are on how many rows, where it folded or took out any.
    param([hashtable]$Run)
    $stop = [System.Threading.CancellationToken]::None
    if ($null -ne $Run.Progress.Stop) { $stop = $Run.Progress.Stop.Token }
    $counts = $Run.Progress.Counts
    if ($null -eq $counts) { $counts = [long[]]@(0, 0) }
    $folders = Get-RepeatFolder -Run $Run
    $rowsBefore = $Run['Rows'].Count
    $counts[1] += $rowsBefore
    for ($i = 0; $i -lt $folders.Length; $i++) {
        $folder = $folders[$i]
        $words = $FoldedKinds[$i]['Several']
        $rows = $folder.Fold($Run['Rows'], $Run['RunningPeriods'], [string[]]@($PeriodCaveats.Values), $stop)
        if ($null -eq $rows -and $null -eq $Run['DateWindow']) { continue }
        if ($null -eq $rows) { $rows = $Run['Rows'] }

        foreach ($row in $folder.OfKind) {
            if ($null -eq $row['Repeats']) { continue }
            Update-CaseIndicatorCount -Run $Run -Row $row -Rows ($row['Repeats']['Count'] - 1) -Actions 0
            if ($null -ne $Run['DateWindow']) { Set-RepeatInWindow -Row $row -DateWindow $Run['DateWindow'] }
        }
        $gone = [System.Collections.Generic.HashSet[object]]::new()
        $ofWindow = @()
        if ($null -ne $Run['DateWindow']) {
            # One alone was asked with every other row, and is out where it was outside.
            $asked = @($folder.OfKind | Where-Object { $null -ne $_['Repeats'] -or $_['Placement'] -ceq 'Outside' })
            $selected = Get-RowInWindow -Run $Run -Rows $asked
            $actionsOut = 0
            foreach ($row in $selected['Outside']) {
                $null = $gone.Add($row)
                $number = 1
                if ($null -ne $row['Repeats']) { $number = $row['Repeats']['Count'] }
                $actionsOut += $number
                Update-CaseIndicatorCount -Run $Run -Row $row -Rows 1 -Actions $number
            }
            if ($gone.Count -gt 0) {
                $kept = [System.Collections.Generic.List[object]]::new($rows.Count)
                foreach ($row in $rows) { if (-not $gone.Contains($row)) { $kept.Add($row) } }
                $rows = $kept
            }
            $ofWindow = @(
                '{0} taken out, outside the date window: {1}' -f $words, (Format-Count $actionsOut)
                'their records, counted in rows before: {0}' -f (Format-Count (Move-RecordOutOfRow -Run $Run -Rows $selected['Outside']))
                'kept for a period: {0}' -f (Format-Count $selected['ForPeriod'])
                'reaching past a bound: {0}' -f (Format-Count $selected['PastBounds'])
            )
        }
        $Run['Rows'] = $rows
        if ($folder.Several -eq 0 -and $gone.Count -eq 0) { continue }
        $actions = 0; $rowCount = 0; $several = 0
        foreach ($row in $folder.OfKind) {
            if ($gone.Contains($row)) { continue }
            $rowCount++
            if ($null -eq $row['Repeats']) { $actions++ } else { $actions += $row['Repeats']['Count']; $several++ }
        }
        Add-RunLogField -Run $Run -Label 'Repeats' -Value (@(
                '{0}: {1}' -f $words, (Format-Count $actions)
                'rows: {0}' -f (Format-Count $rowCount)
                'rows of several {0}: {1}' -f $words, (Format-Count $several)
                $ofWindow
            ) -join "`n")
    }
    $counts[0] += $rowsBefore
}
