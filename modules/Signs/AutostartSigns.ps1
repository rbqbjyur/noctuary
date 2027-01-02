# SPDX-License-Identifier: 0BSD
# Copyright (C) 2026 by outis
#
# Functions of noctuary, read by noctuary.ps1; not a script to run.

# The signs put to an autostart entry of the registry that no clean install has
# (ADR 0008; the knowledge base, inferred): those of a process's creation that
# its command line and path can meet, and those of a registry value set that say
# something of its data. A match says what Windows is set to start, not that it
# started. One that the place alone could meet is never read: every entry of the
# place would match.

function Select-ValueTest {
    # The ways, each object[] of clauses, in which a value's path (TargetObject) and
    # data (Details) alone can meet -Clauses, with a test that says what is in the
    # data: none where a clause needs another field, or no clause says that. Where
    # each clause that does can be met by the path too, a way for each, asked for its
    # data. Pure.
    param([object[]]$Clauses)
    $selected = [System.Collections.Generic.List[object]]::new()
    $saying = [System.Collections.Generic.List[object]]::new() # of each clause, its tests that say what is in the data
    $needsData = $false
    foreach ($clause in $Clauses) {
        $tests = [object[]]@(foreach ($test in $clause) { if ($test['Field'] -cin 'TargetObject', 'Details') { $test } })
        if ($tests.Count -eq 0) { return }
        $ofData = [object[]]@(foreach ($test in $tests) {
                if ($test['Field'] -ceq 'Details' -and $test['Test'] -cne 'exists' -and -not $test['Test'].StartsWith('not-', [StringComparison]::Ordinal)) { $test }
            })
        if ($ofData.Count -eq $tests.Count) { $needsData = $true }
        $selected.Add($tests)
        $saying.Add($ofData)
    }
    if ($needsData) { return ,$selected.ToArray() }
    for ($i = 0; $i -lt $selected.Count; $i++) {
        if ($saying[$i].Count -eq 0) { continue }
        $way = $selected.ToArray()
        $way[$i] = $saying[$i]
        ,$way
    }
}

function ConvertTo-HostCommand {
    # A command as a process's creation would have it: the host's Windows folder for
    # the %windir% or %SystemRoot% it begins with, behind a quote or not; unchanged
    # where the folder is not known. Pure.
    param([string]$Command, [string]$SystemRoot)
    if ($SystemRoot -eq '') { return $Command }
    $variable = [regex]::Match($Command, '\A\s*"?(%(?:windir|SystemRoot)%)', [System.Text.RegularExpressions.RegexOptions]'IgnoreCase, CultureInvariant')
    if (-not $variable.Success) { return $Command }
    $at = $variable.Groups[1].Index
    return $Command.Substring(0, $at) + $SystemRoot.TrimEnd('\') + $Command.Substring($at + $variable.Groups[1].Length)
}

function Invoke-AutostartSign {
    # The step 'testing the indicators on the autostart entries': gives each entry
    # its Matches, in the order they speak, and its DroppedBy. Signs are read on an
    # entry of the registry that is not ordinary, as its place says; case indicators
    # on every one, by its name, command, path and target, counted in
    # $Run.CaseIndicatorEntryLines, and one that matches is in no noise file.
    param([hashtable]$Run)
    if ($null -eq $Run.AutostartEntries -or $Run.AutostartEntries.Count -eq 0) { return }
    $leftOutNames = [System.Collections.Generic.HashSet[string]]::new([string[]]@(foreach ($row in $IndicatorsLeftOut) { $row['Indicator'] }))
    $byKey = Group-TableRow -Rows $Indicators -Field 'Indicator'
    $tests = [object[]]@(foreach ($test in $IndicatorTests) { if (@($test['Kinds'] | Where-Object { $_ -cin 'Sysmon 1', 'Security 4688', 'Sysmon 13' }).Count -gt 0) { $test } })
    $ways = Get-IndicatorWay -Tests $tests -Indicators $byKey -LeftOutNames $leftOutNames
    $reading = New-RunFieldReading -HostFacts $Run.HostFacts
    # A command typed in the Run box is read by the same steps.
    $ofStart = New-RunBoxSignSet -Ways @($ways | Where-Object { $_['Kinds'] -cnotcontains 'RunMRU key' }) -Reading $reading
    $valueWays = [System.Collections.Generic.List[object]]::new()
    foreach ($way in $ways) {
        if ($way['Kinds'] -cnotcontains 'Sysmon 13') { continue }
        foreach ($clauses in @(Select-ValueTest -Clauses $way['Clauses'])) { $valueWays.Add(@{ Owner = $way['Owner']; Kinds = @('value'); Clauses = $clauses; LeftOut = 'unknown' }) }
    }
    $ofValue = New-ClauseStore -Ways $valueWays -RecordKinds ([System.Collections.Generic.HashSet[string]]::new([string[]]@('value'))) -Reading $reading
    $caseTester = $null
    if ($null -ne $Run.CaseIndicators -and $null -ne $Run.CaseIndicatorRows) {
        $set = New-CaseIndicatorSet -Values $Run.CaseIndicators
        $Run.CaseIndicatorEntryLines = $set['Rows']
        $caseTester = $CompiledHelperTypes['CaseIndicators']::new($set, (Group-TableRow -Rows $FieldRoles -Field 'RecordKind'), $PatternTimeLimit)
    }
    foreach ($entry in $Run.AutostartEntries) {
        $found = [System.Collections.Generic.List[object]]::new()
        if ($null -ne $caseTester) {
            foreach ($value in @($caseTester.ValuesMetBy($entry['Texts']))) {
                $found.Add($set['Matches'][$set['Places'][$value]])
                $Run.CaseIndicatorEntryLines[$value]++
            }
        }
        if ($found.Count -eq 0) { $entry['DroppedBy'] = $entry['Ordinary'] }
        else {
            # A start of an entry that a case indicator keeps out of the noise file stays too.
            foreach ($start in $entry['Starts']) { foreach ($record in $start['MarkedRecords']) { $null = $record['Fields'].Remove('OrdinaryEntry') } }
        }
        if ($entry['Ordinary'] -ceq '' -and $entry['Place']['ReadsSigns']) {
            $root = 'HKLM\SOFTWARE\'
            if ($null -ne $entry['User']) { $root = 'HKU\' + $entry['User']['Sid'] + '\' }
            $command = ConvertTo-HostCommand -Command $entry['Command'] -SystemRoot ([string]$Run.HostFacts['SystemRoot'])
            $fields = [System.Collections.Generic.Dictionary[string, object]]::new()
            $fields['CommandLine'] = $command
            $program = Get-RunBoxProgram -Command $command
            $form = 'path'
            if ($program -ceq '') { $form = 'none' } else { $fields['Image'] = $program }
            if ($program.StartsWith('\', [StringComparison]::Ordinal)) { $form = 'name' }
            $ofLine = Find-ClauseMatch -Store $ofStart['Store'] -RecordKind $form -Fields $fields
            $fields = [System.Collections.Generic.Dictionary[string, object]]::new()
            $fields['TargetObject'] = $root + $entry['Key'] + '\' + $entry['ValueName']
            $fields['Details'] = $entry['Command']
            $ofData = Find-ClauseMatch -Store $ofValue -RecordKind 'value' -Fields $fields
            $named = [System.Collections.Generic.HashSet[string]]::new([string[]]$entry['Place']['SignsLeftOut'])
            foreach ($result in $ofLine, $ofData) {
                foreach ($name in $result['Matched']) {
                    if (-not $named.Add($name)) { continue }
                    $title = $byKey[$name][0]['Title']
                    $isOfStart = [object]::ReferenceEquals($result, $ofLine)
                    if ($isOfStart) { $title += ' (if it started)' }
                    $found.Add((New-Match -Name $title -Indicator $name -Behaviour $byKey[$name][0]['Behaviour'] -Criticality $byKey[$name][0]['Criticality'] -OfLaunch $isOfStart))
                }
                foreach ($undecided in $result['Undecided']) {
                    if ($undecided['TimedOut']) { $Run.PatternsTimedOut[$undecided['Owner']] = 1 + $Run.PatternsTimedOut[$undecided['Owner']] }
                }
            }
        }
        if ($found.Count -gt 0) { $entry['Matches'] = Get-OrderedMatch -Matches $found.ToArray() }
    }
}
