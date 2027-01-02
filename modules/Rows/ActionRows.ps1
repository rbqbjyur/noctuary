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

function Get-RecordCount {
    # Each record the reader handed on, counted once (ADR 0003): @{ HandedOn;
    # InRows; NotInRows; Dropped }, NotInRows each of its reasons to its count,
    # Dropped 0: of InRows, those whose every row a noise rule then drops. A record
    # another act's row took in is in that row. A record
    # in no row takes the first reason that fits. The first two, for one that
    # only adds to an action, part by whether a join rule of the action's group
    # names one of its kinds. A record in no row that shows an action alone and
    # fits none is counted nowhere, so that the counts do not add up and the
    # run's reconciliation fails. -Traces: held traces by RecordKind;
    # -JoinRules: the table; -BroaderActions: table by Narrower;
    # -NoKindRecords, -RepeatedEventRecords, -NoProgramRuns,
    # -NoProgramBamValues, -RepeatedBamValues, -NoLaunches, -RepeatedLaunches,
    # -RunBoxCounts, -UseRowCounts, -OpenedCounts: $Run's, records counted and
    # not kept, the last by its own reasons;
    # -UsesOfRun: $Run's; -RowsOutside: the rows the date window took out. Pure.
    param($Records, $Rows, $RowsOutside = @(), $Traces, $JoinRules, $BroaderActions, $PairsLeftApart, [int]$NoKindRecords, [int]$RepeatedEventRecords = 0, [int]$NoProgramRuns = 0,
        [int]$NoProgramBamValues = 0, [int]$RepeatedBamValues = 0,
        [int]$NoLaunches = 0, [int]$RepeatedLaunches = 0, [hashtable]$UseRowCounts = $null, $UsesOfRun = $null, [hashtable]$RunBoxCounts = $null, [hashtable]$OpenedCounts = @{})
    $inRows = New-Object 'System.Collections.Generic.HashSet[int]'
    $inRowsOutside = New-Object 'System.Collections.Generic.HashSet[int]'
    foreach ($of in @(@{ Rows = $Rows; Ids = $inRows }, @{ Rows = $RowsOutside; Ids = $inRowsOutside })) {
        foreach ($row in $of['Rows']) {
            foreach ($record in $row['Records']) { $null = $of['Ids'].Add($record['Id']) }
            foreach ($reference in $row['CrossReferences']) { if ($reference['TakenIn']) { $null = $of['Ids'].Add($reference['Record']['Id']) } }
        }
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
        'of an action outside the date window'                    = 0
        'of no kind this release reads'                           = $NoKindRecords
        'the same event record held again'                        = $RepeatedEventRecords
        'of a Prefetch file that is no program''s'                = $NoProgramRuns
        'a value under BAM''s keys that is no program''s'          = $NoProgramBamValues
        'the same BAM value held again'                           = $RepeatedBamValues
        'of UserAssist or RecentApps, with no launch''s time'      = $NoLaunches
        'the same launch asked for held again'                    = $RepeatedLaunches
        'of RunMRU, a further value of a key'                     = 0
        'of RunMRU, the same key held again'                      = 0
        'of RunMRU, a key with no command'                        = 0
        'of SRUM, a use of a program shown with a run of it'      = 0
        'of SRUM, a further row of a use'                         = 0
        'of SRUM, of nothing that is a program or an app'         = 0
        'of SRUM, with no time'                                   = 0
        'of SRUM, network use tied to no such use'                = 0
    }
    $runBoxValues = 0
    if ($null -ne $RunBoxCounts) {
        $notInRows['of RunMRU, a further value of a key'] = $RunBoxCounts['Further']
        $notInRows['of RunMRU, the same key held again'] = $RunBoxCounts['Repeated']
        $notInRows['of RunMRU, a key with no command'] = $RunBoxCounts['NoCommand']
        foreach ($count in $RunBoxCounts.Values) { $runBoxValues += $count }
    }
    $useRows = 0
    if ($null -ne $UseRowCounts) {
        $notInRows['of SRUM, a further row of a use'] = $UseRowCounts['Further']
        $notInRows['of SRUM, of nothing that is a program or an app'] = $UseRowCounts['NoProgram']
        $notInRows['of SRUM, with no time'] = $UseRowCounts['NoTime']
        $notInRows['of SRUM, network use tied to no such use'] = $UseRowCounts['NetworkAlone']
        foreach ($count in $UseRowCounts.Values) { $useRows += $count }
    }
    $opened = 0
    foreach ($reason in @($OpenedCounts.Keys | Sort-Object)) {
        $notInRows[$reason] = $OpenedCounts[$reason]
        $opened += $OpenedCounts[$reason]
    }
    # The uses whose run is in a row, which cites them.
    $withRun = New-Object 'System.Collections.Generic.HashSet[int]'
    if ($null -ne $UsesOfRun) {
        foreach ($pair in $UsesOfRun.GetEnumerator()) {
            foreach ($use in $pair.Value) {
                if ($inRows.Contains($pair.Key)) { $null = $withRun.Add($use['Id']) } elseif ($inRowsOutside.Contains($pair.Key)) { $null = $inRowsOutside.Add($use['Id']) }
            }
        }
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
        if ($inRowsOutside.Contains($record['Id'])) {
            $notInRows['of an action outside the date window']++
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
            $reason = 'not held to show an action on this release'
            if ($record['Kinds'][0] -ceq 'Partition 1006') { $reason = 'of the log of disks, of no USB disk connected or removed' }
            if ($record['Kinds'][0] -cin 'Shell-Core 9703', 'Shell-Core 9704', 'Shell-Core 9705', 'Shell-Core 9706') { $reason = 'of the log of autostart entries, where a key''s reading began or ended' }
            $notInRows[$reason]++
        } elseif ($apart.Contains($record['Id'])) {
            $notInRows['left apart from another record, with no row of its own']++
        } elseif ($addsOnly -and $tieHeld) {
            $notInRows['only adds to an action not found']++
        } elseif ($addsOnly) {
            $notInRows['no tie to its action is held']++
        }
    }
    $handedOn = $Records.Count + $NoKindRecords + $RepeatedEventRecords + $NoProgramRuns + $NoProgramBamValues + $RepeatedBamValues + $NoLaunches + $RepeatedLaunches + $runBoxValues + $useRows + $opened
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
    # The step 'accounting for the records', once no later step takes a row out
    # or folds one: counts every record once into $Run.RecordCounts, and lets
    # go of the rows the date window took out, bar those the noise rules ask for.
    param([hashtable]$Run)
    Add-UntakenCount -Run $Run
    $Run.RecordCounts = Get-RecordCount -Records $Run.Records -Rows $Run.Rows -RowsOutside $Run.RowsOutside -JoinRules $JoinRules `
        -Traces (Group-TableRow -Rows $Run.HeldTraces -Field 'RecordKind') -BroaderActions (Group-TableRow -Rows $BroaderActions -Field 'Narrower') `
        -PairsLeftApart $Run.PairsLeftApart -NoKindRecords $Run.NoKindRecords `
        -RepeatedEventRecords $Run.RepeatedEventRecords -NoProgramRuns $Run.NoProgramRuns -NoProgramBamValues $Run.NoProgramBamValues -RepeatedBamValues $Run.RepeatedBamValues `
        -NoLaunches $Run.NoLaunches -RepeatedLaunches $Run.RepeatedLaunches -UseRowCounts $Run['UseRowCounts'] -UsesOfRun $Run['UsesOfRun'] `
        -RunBoxCounts $Run['RunBoxCounts'] -OpenedCounts $Run.OpenedCounts
    $Run.RowsOutside = $CompiledHelperTypes['DroppedEngineStart']::StartsAmong($Run.RowsOutside)
    Write-RecordAccount -Run $Run
}

function Write-RecordAccount {
    # The counts of the records in the run log, and Processing failed where they
    # do not add up (ADR 0003).
    param([hashtable]$Run)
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

function New-RowTimeReader {
    # What tells when a row's action was (src\RowTimes.cs), from the tables and
    # the run's clock.
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '',
        Justification = 'Makes an object in memory; changes nothing outside it.')]
    param([hashtable]$Run)
    $utcFields = $Run['UtcFields']
    if ($null -eq $utcFields) { $utcFields = New-Object 'System.Collections.Generic.HashSet[string]' }
    $hostClock = $Run['HostClock']
    if ($null -eq $hostClock) { $hostClock = New-EmptyHostClock }
    return $CompiledHelperTypes['RowTimes']::new((Group-TableRow -Rows $Run.HeldTraces -Field 'Action'), (Group-TableRow -Rows $BroaderActions -Field 'Narrower'),
        (Group-TableRow -Rows $TimeFields -Field 'RecordKind'), $utcFields, $hostClock, $SameActSeconds)
}

function Select-PairWithRow {
    # The pairs left apart whose other record can have a row to look for: not one
    # of an event whose every held trace is complementary.
    param($Pairs, $JoinRules, $Traces)
    $showing = @($Traces | Where-Object { $_['Part'] -ceq 'foundational' } | ForEach-Object { $_['RecordKind'] } | Select-Object -Unique)
    foreach ($pair in $Pairs) {
        $rule = @($JoinRules | Where-Object { $_['Name'] -ceq $pair['Rule'] })[0]
        $others = @($rule['LeftKind'], $rule['RightKind'] | Where-Object { $pair['Record']['Kinds'] -cnotcontains $_ })
        if ($others.Count -eq 0 -or @($showing | Where-Object { ($_ + ' ').StartsWith($others[0] + ' ', 'Ordinal') -or ($others[0] + ' ').StartsWith($_ + ' ', 'Ordinal') }).Count) { $pair }
    }
}

function Invoke-ActionRow {
    # Makes $Run.Rows from the occurrences, each with its time. The rows are
    # src\RowMaker.cs's.
    param([hashtable]$Run)
    $stop = [System.Threading.CancellationToken]::None
    if ($null -ne $Run.Progress.Stop) { $stop = $Run.Progress.Stop.Token }
    $counts = $Run.Progress.Counts
    if ($null -eq $counts) { $counts = [long[]]@(0, 0) }
    $broaderByNarrower = Group-TableRow -Rows $BroaderActions -Field 'Narrower'
    $rowMaker = $CompiledHelperTypes['RowMaker']::new((Group-TableRow -Rows $ActionKinds -Field 'Name'), $broaderByNarrower,
        (Get-ActionGroup -BroaderActions $broaderByNarrower), @(Select-PairWithRow -Pairs $Run.PairsLeftApart -JoinRules $JoinRules -Traces $Run.HeldTraces))
    $Run.Rows = $rowMaker.Make($Run.Occurrences, (Group-TableRow -Rows $Run.HeldTraces -Field 'Action'), $JoinRules, (New-RowTimeReader -Run $Run), $counts, $stop)
}
