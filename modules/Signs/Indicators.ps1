# SPDX-License-Identifier: 0BSD
# Copyright (C) 2026 by outis
#
# Functions of noctuary, read by noctuary.ps1; not a script to run.

# Stage 3: 3-indicators/match
# The indicators of bad behaviour (ADR 0008): each row is tested on its own
# records, against those its kinds of record have. One that cannot be told is
# never shown as no match: the row has a caveat, and $Run and run.log name it.
# What a row's records give is src\RowIndicators.cs's, with a program's name
# (ProgramNames.cs) and the ways asked again (IndicatorWays.cs); what each row
# gets of it is src\IndicatorTester.cs's.

# Stage 3: 3-indicators/match
# What stands after a program's name in a field of $ProgramFields that holds a
# path and host: the computer's name, in brackets.
$HostAfterProgram = ' \([^\\()]+\)\z'

# A text that ends in a character no file name can hold.
$NotInFileName = '[<>:"/|?*\x00-\x1F]\z'

# Stage 3: 3-indicators/case-and-order
# The copy of -IndicatorPath's file in the run folder.
$CaseIndicatorCopyName = 'case-indicators.txt'

function Get-IndicatorWay {
    # $IndicatorTests as New-ClauseStore takes them: a List[object] of
    # @{ Owner; Kinds; Clauses; LeftOut }, Owner the indicator's key; none for
    # an indicator of -LeftOutNames. -Indicators: by Indicator. Pure.
    param([object[]]$Tests, $Indicators, [System.Collections.Generic.HashSet[string]]$LeftOutNames)
    $ways = [System.Collections.Generic.List[object]]::new()
    foreach ($test in $Tests) {
        $key = $test['Indicator']
        if ($LeftOutNames.Contains($key)) { continue }
        $ways.Add(@{ Owner = $key; Kinds = $test['Kinds']; Clauses = $test['Clauses']; LeftOut = $Indicators[$key][0]['LeftOut'] })
    }
    return ,$ways
}

function Get-OtherHostTest {
    # The tests that say a field names another host than the one that wrote the
    # record, for src\IndicatorTester.cs: object[] of @{ Owner; Kinds; Field }.
    # -Ways: Get-IndicatorWay's. Pure.
    param($Ways)
    return ,[object[]]@(foreach ($way in $Ways) {
            foreach ($clause in $way['Clauses']) {
                if ($clause.Count -ne 1 -or $clause[0]['Test'] -cne 'not-equals-field' -or $clause[0]['Values'][0] -cne 'Header/Computer') { continue }
                @{ Owner = $way['Owner']; Kinds = $way['Kinds']; Field = $clause[0]['Field'] }
            }
        })
}

function Get-UntestedCaveat {
    # The caveat of a row on which -Count indicators were not tested for one
    # field. -Why: an UndecidedReason's (src\IndicatorWays.cs). -FieldWords:
    # $FieldWords by Field. -LackingKind: the kind of the record that lacks a
    # field another record of the row holds, else ''. Pure.
    param([string]$Field, [int]$Count, $FieldWords, [string]$Why = 'left out', [string]$LackingKind = '')
    return $CompiledHelperTypes['IndicatorCaveats']::new($FieldWords).OfUntested($Field, $Count, $Why, $LackingKind)
}

function Add-MeetingOfRow {
    # Keeps on the rows of several attempts which of them meet each of their
    # matches (Add-MeetingAttempt). -Meetings: of MeetingAttempts
    # (src\RowIndicators.cs).
    param([System.Collections.Generic.List[object]]$Meetings)
    foreach ($meeting in $Meetings) { Add-MeetingAttempt -Attempts $meeting.Attempts -Match $meeting.Match -Places $meeting.Places }
}

function Test-ResultWithoutFolder {
    # Whether a row's IndicatorResult (src\RowIndicators.cs) has an indicator
    # not tested for want of a folder of the host. Pure.
    param($Result)
    foreach ($entry in $Result.Undecided) { if ($entry.Why -ceq $FolderNotKnownReason) { return $true } }
    return $false
}

function Add-SignOfUse {
    # Puts on -Row, a task's run, what -Use, the row of a use it took, got of
    # the indicators: each match of an indicator it has none of, its fields not
    # tested and its caveats.
    param([hashtable]$Row, [hashtable]$Use)
    $held = @(foreach ($match in $Row['Matches']) { $match['Indicator'] })
    $new = @(foreach ($match in $Use['Matches']) { if ($held -cnotcontains $match['Indicator']) { $match } })
    if ($new.Count -gt 0) { $Row['Matches'] = [object[]]($Row['Matches'] + $new) }
    $sets = @(foreach ($field in $Row['Untested']) { $field['Set'] })
    $new = @(foreach ($field in $Use['Untested']) { if ($sets -cnotcontains $field['Set']) { $field } })
    if ($new.Count -gt 0) { $Row['Untested'] = [object[]]($Row['Untested'] + $new) }
    foreach ($caveat in $Use['Caveats']) { Add-RowCaveat -Row $Row -Caveat $caveat }
}

function Measure-IndicatorResult {
    # The rows of each result added up: @{ Fields; Indicators; Patterns;
    # Kinds; NotRecorded; Named }. Fields: $Run.UntestedFields; Indicators
    # and Patterns: its UntestedIndicators and PatternsTimedOut; Kinds: how
    # many kinds of record were tested; NotRecorded: the rows with a field
    # left out or written empty; Named: those with a program's name that is
    # no match.
    # -Results: the rows' different IndicatorResults (src\RowIndicators.cs).
    # Pure.
    param($Results)
    $rowsOfKind = [System.Collections.Generic.Dictionary[string, int]]::new()
    $fields = [System.Collections.Specialized.OrderedDictionary]::new([System.StringComparer]::Ordinal)
    $indicatorRows = [System.Collections.Generic.Dictionary[string, int]]::new()
    $values = [System.Collections.Generic.Dictionary[string, System.Collections.Generic.HashSet[string]]]::new()
    $notRecorded = 0
    $named = 0
    foreach ($result in $Results) {
        $rows = $result.Rows
        foreach ($kind in $result.Kinds) {
            if ($rowsOfKind.ContainsKey($kind)) { $rowsOfKind[$kind] += $rows } else { $rowsOfKind[$kind] = $rows }
        }
        $untested = [System.Collections.Generic.HashSet[string]]::new()
        $forField = $false
        foreach ($entry in $result.Undecided) {
            $untested.UnionWith([string[]]$entry.Indicators)
            if ($entry.Why -ceq 'left out' -or $entry.Why -ceq 'written empty') { $forField = $true }
            $of = $entry.RecordKind, $entry.Field, $entry.Why, $entry.HeldByAnother -join "`n"
            if (-not $fields.Contains($of)) {
                $fields[$of] = @{ RecordKind = $entry.RecordKind; Field = $entry.Field; Why = $entry.Why; HeldByAnother = $entry.HeldByAnother; Rows = 0; Of = 0
                    Indicators = [System.Collections.Generic.HashSet[string]]::new() }
            }
            $fields[$of]['Rows'] += $rows
            $fields[$of]['Indicators'].UnionWith([string[]]$entry.Indicators)
        }
        if ($forField) { $notRecorded += $rows }
        if ($result.MayName.Count -gt 0) { $named += $rows }
        foreach ($entry in $result.MayName) { $null = $untested.Add($entry.Indicator) }
        foreach ($entry in $result.TimedOut) {
            $name = $entry.Indicator
            $null = $untested.Add($name)
            if (-not $values.ContainsKey($name)) { $values[$name] = [System.Collections.Generic.HashSet[string]]::new() }
            $null = $values[$name].Add($entry.Field + "`n" + $entry.Value)
        }
        foreach ($name in $untested) {
            if ($indicatorRows.ContainsKey($name)) { $indicatorRows[$name] += $rows } else { $indicatorRows[$name] = $rows }
        }
    }
    $fieldList = [System.Collections.Generic.List[object]]::new()
    foreach ($field in $fields.Values) { $field['Of'] = $rowsOfKind[$field['RecordKind']]; $field['Indicators'] = $field['Indicators'].Count; $fieldList.Add($field) }
    $patterns = [System.Collections.Generic.Dictionary[string, int]]::new()
    foreach ($name in $values.Keys) { $patterns[$name] = $values[$name].Count }
    return @{ Fields = $fieldList; Indicators = $indicatorRows; Patterns = $patterns; Kinds = $rowsOfKind.Count; NotRecorded = $notRecorded; Named = $named }
}

function Format-KindList {
    # Kinds of record in words, those of one provider together, by event ID:
    # 'Security 4688, 4697; Sysmon 1, 11'. Pure.
    param([string[]]$Kinds)
    $idsOf = [System.Collections.Generic.SortedDictionary[string, object]]::new([System.StringComparer]::Ordinal)
    foreach ($kind in $Kinds) {
        $provider = $kind; $id = -1
        if ($kind -cmatch '\A(.+) ([0-9]{1,9})\z') { $provider = $Matches[1]; $id = [int]$Matches[2] }
        if (-not $idsOf.ContainsKey($provider)) { $idsOf[$provider] = [System.Collections.Generic.SortedSet[int]]::new() }
        $null = $idsOf[$provider].Add($id)
    }
    return @(foreach ($pair in $idsOf.GetEnumerator()) { ($pair.Key + ' ' + ($pair.Value -join ', ')).Replace(' -1', '') }) -join '; '
}

function Get-IndicatorLogText {
    # run.log's account of the indicators, a line each: how many were tested
    # and what came of it, the fields that programs' names were looked for in,
    # each indicator left out and why, and each field for want of which some
    # were not tested, their titles in the overview's JSON Lines alone.
    # -Counts: Measure-IndicatorResult's; -PathSigns: Get-PathSignLogText's;
    # -CommandLineSigns: Get-CommandLineSignLogText's; -RunBoxSigns:
    # Get-RunBoxSignLogText's; -ClearedSigns: $Run's;
    # -Indicators: by Indicator; -ProgramFields: by RecordKind; -LeftOut:
    # $IndicatorsLeftOut; -RecordKinds: those the run read; -NarrowerKinds: of
    # them, those that are another's too ($RecordKindTests). Pure.
    param([hashtable]$Counts, [int]$RowsWithMatch, $Indicators, [object[]]$LeftOut, $ProgramFields, [string[]]$RecordKinds, [string[]]$NarrowerKinds, [string[]]$PathSigns = @(), [string[]]$CommandLineSigns = @(), [string[]]$RunBoxSigns = @(), $ClearedSigns = @())
    $lines = [System.Collections.Generic.List[string]]::new()
    $tested = '{0} of {1} tested' -f (Format-Count ($Indicators.Count - $LeftOut.Count)), (Format-Count $Indicators.Count)
    if ($LeftOut.Count -gt 0) { $tested += '; {0} left out, each named below' -f $LeftOut.Count }
    $lines.Add($tested)
    $lines.Add('kinds of record tested: ' + $Counts['Kinds'])
    $lines.Add('rows with a match: ' + (Format-Count $RowsWithMatch))
    $lines.Add('rows with a field not recorded: ' + (Format-Count $Counts['NotRecorded']))
    $timedOut = 0
    foreach ($name in $Counts['Patterns'].Keys) { $timedOut += $Counts['Patterns'][$name] }
    $lines.Add('patterns not tested to their end: ' + (Format-Count $timedOut))
    # A name in a field not listed here was not looked for: no row can say so.
    [Array]::Sort($RecordKinds, [System.StringComparer]::Ordinal)
    $withNone = [System.Collections.Generic.List[string]]::new()
    foreach ($kind in $RecordKinds) {
        if (-not $ProgramFields.ContainsKey($kind)) {
            if ($NarrowerKinds -cnotcontains $kind) { $withNone.Add($kind) }
            continue
        }
        $lines.Add(('programs'' names: looked for in {0}: {1}' -f $kind, (@(foreach ($row in $ProgramFields[$kind]) { $row['Field'] }) -join ', ')))
    }
    $rest = 'programs'' names: looked for in no other field'
    if ($withNone.Count -gt 0) { $rest += '; kinds of record with no such field: ' + $withNone.Count }
    $lines.Add($rest)
    if ($withNone.Count -gt 0) {
        # As wide as 79 columns leave: run.log indents a further line by 18.
        $indent = ' ' * 18
        foreach ($line in (Split-ConsoleText -First ($indent + '  ') -Next ($indent + '  ') -Text (Format-KindList -Kinds $withNone))) { $lines.Add($line.Substring($indent.Length)) }
    }
    $lines.Add('rows with such a name that is no match: ' + (Format-Count $Counts['Named']))
    foreach ($line in $PathSigns) { $lines.Add($line) }
    foreach ($line in $CommandLineSigns) { $lines.Add($line) }
    foreach ($line in $RunBoxSigns) { $lines.Add($line) }
    foreach ($cleared in $ClearedSigns) {
        $lines.Add(('known ordinary form, no match there: {0}: {1}: {2}' -f $Indicators[$cleared['Indicator']][0]['Title'], $cleared['Form'], (Format-RowCount $cleared['Rows'])))
    }
    foreach ($row in $LeftOut) { $lines.Add(('left out: {0}: {1}' -f $Indicators[$row['Indicator']][0]['Title'], $row['Why'])) }

    foreach ($field in $Counts['Fields']) {
        $number = '1 indicator'
        if ($field['Indicators'] -ne 1) { $number = (Format-Count $field['Indicators']) + ' indicators' }
        $why = $field['Why']
        if ($field['HeldByAnother']) { $why += ' but held by another record of the row' }
        $lines.Add(('not tested, {0} {1} {2}: {3}, on {4} of {5} rows with such a record' -f $field['RecordKind'], $field['Field'], $why, $number,
                (Format-Count $field['Rows']), (Format-Count $field['Of'])))
    }
    return $lines -join "`n"
}

function Invoke-IndicatorTest {
    # The step 'testing the indicators': each row's Matches, Untested and
    # caveats, of the indicators, those a program's path alone can meet among
    # them (Get-RowPathSign), bar the signs a known ordinary form takes off
    # (Get-ClearedSign), then of those that the command line of a PowerShell
    # engine's start meets (Get-RowCommandLineSign), of those that a command
    # typed in the Run box meets (Add-RunBoxMatch), and of the case indicators; the run's CaseIndicatorRows, CaseIndicatorAttempts,
    # ClearedSigns, EngineSignRows, UntestedSets, UntestedFields, FolderNotKnown,
    # UntestedIndicators and PatternsTimedOut; and run.log's account of them.
    # With no row, the case indicators' rows and attempts alone, each 0.
    param([hashtable]$Run)
    $caseIndicators = $null
    if ($null -ne $Run.CaseIndicators) {
        $caseIndicators = New-CaseIndicatorSet -Values $Run.CaseIndicators
        $Run.CaseIndicatorRows = $caseIndicators['Rows']
        $Run.CaseIndicatorAttempts = $caseIndicators['Attempts']
    }
    if ($Run.Rows.Count -eq 0) { return }

    $byKey = Group-TableRow -Rows $Indicators -Field 'Indicator'
    $programFieldsByKind = Group-TableRow -Rows $ProgramFields -Field 'RecordKind'
    $leftOutNames = [System.Collections.Generic.HashSet[string]]::new()
    foreach ($row in $IndicatorsLeftOut) { $null = $leftOutNames.Add($row['Indicator']) }
    # A known normal case that does not clear its sign gives the row a caveat.
    $casesByKey = Group-TableRow -Rows @(foreach ($case in $KnownNormalCases) { if (-not $case['Clears']) { $case } }) -Field 'Indicator'
    # The signs on a parent leave these values out themselves, and so say nothing of it.
    $noParent = $NoStrings
    if ($Run.RecordsByKind.ContainsKey('Sysmon 1')) {
        $noParent = [string[]]@(foreach ($value in $SpecialValues) {
            if ($value['RecordKind'] -ceq 'Sysmon 1' -and $value['Field'] -ceq 'ParentImage' -and $value['Means'] -ceq 'no value') { $value['Value'] }
        })
    }
    $reading = New-RunFieldReading -HostFacts $Run.HostFacts
    $ways = Get-IndicatorWay -Tests $IndicatorTests -Indicators $byKey -LeftOutNames $leftOutNames
    # Bar a Run box key, whose commands are each put to the signs below.
    $kindsTested = [string[]]@(foreach ($kind in $Run.RecordsByKind.Keys) { if ($kind -cne 'RunMRU key') { $kind } })
    $store = New-ClauseStore -Ways $ways -RecordKinds ([System.Collections.Generic.HashSet[string]]::new($kindsTested)) -Reading $reading
    $pathSigns = New-PathSignSet -Ways $ways -Reading $reading
    $lineSigns = $null
    if ($Run.RecordsByKind.ContainsKey('Windows PowerShell 400')) { $lineSigns = New-CommandLineSignSet -Ways $ways -Reading $reading }
    $runBoxSigns = $null
    if ($Run.RecordsByKind.ContainsKey('RunMRU key')) { $runBoxSigns = New-RunBoxSignSet -Ways $ways -Reading $reading }
    $ordinaryForms = New-OrdinaryFormSet -Cases $KnownNormalCases -Places (Get-WindowsPlaceByInstallation -Run $Run) -Reading $reading
    $clearedSigns = [System.Collections.Generic.List[object]]::new()
    $pathCounts = @{ Rows = 0; RowsNotSettled = 0; NameAlone = 0; NotSettled = [System.Collections.Generic.HashSet[string]]::new() }
    $lineCounts = @{ Rows = 0; RowsNotSettled = 0; NotSettled = [System.Collections.Generic.HashSet[string]]::new() }
    $engineSignRows = 0
    $folderCounts = @{ Rows = 0; Indicators = [System.Collections.Generic.HashSet[string]]::new() } # Run.ps1's FolderNotKnown

    $programs = $CompiledHelperTypes['ProgramNames']::new($ProgramNames, $leftOutNames, $programFieldsByKind, $reading['Evaluator'], $PatternTimeLimit, $HostAfterProgram, $NotInFileName)
    $rowIndicators = $CompiledHelperTypes['RowIndicators']::new($byKey, $store,
        $CompiledHelperTypes['IndicatorWays']::new($reading['Evaluator'], $ways), $programs)
    $tester = $CompiledHelperTypes['IndicatorTester']::new($rowIndicators, $CompiledHelperTypes['IndicatorCaveats']::new((Group-TableRow -Rows $FieldWords -Field 'Field')),
        (Get-OtherHostTest -Ways $ways), $CompiledHelperTypes['HostValues']::new((Group-TableRow -Rows $SpecialValues -Field 'RecordKind'),
            (Group-TableRow -Rows $FieldRoles -Field 'RecordKind'), $Run.HostFacts['Name']),
        [string[]]@(foreach ($case in $KnownNormalCases) { $case['Indicator'] }))
    $stop = [System.Threading.CancellationToken]::None
    if ($null -ne $Run.Progress.Stop) { $stop = $Run.Progress.Stop.Token }
    $progressCounts = $Run.Progress.Counts
    if ($null -eq $progressCounts) { $progressCounts = [long[]]@(0, 0) }

    # A use that a task's run took is tested as the row it would have been, so
    # that its signs and their known ordinary forms read it as on any use's
    # row; the run's row then gets what that one got (ADR 0008).
    $taken = [System.Collections.Generic.List[object]]::new() # each @{ Row; Use }
    # What such a row is counted for already, so that a count of rows below
    # counts it once, whatever it took.
    $countedOf = [System.Collections.Generic.Dictionary[object, object]]::new() # the row, and each use, to the row's HashSet[string]
    foreach ($row in $Run.Rows) {
        foreach ($reference in $row['CrossReferences']) {
            if ($null -eq $reference['AsOwnRow']) { continue }
            $taken.Add(@{ Row = $row; Use = $reference['AsOwnRow'] })
            if (-not $countedOf.ContainsKey($row)) { $countedOf[$row] = [System.Collections.Generic.HashSet[string]]::new() }
            $countedOf[$reference['AsOwnRow']] = $countedOf[$row]
        }
    }

    $meetings = [System.Collections.Generic.List[object]]::new()
    $rowsToAsk = $tester.TestAll($Run.Rows, $meetings, $progressCounts, $stop)
    # Apart, so that the step's count of rows is the rows'.
    if ($taken.Count -gt 0) { $rowsToAsk.AddRange($tester.TestAll([object[]]@(foreach ($one in $taken) { $one['Use'] }), $meetings, [long[]]@(0, 0), $stop)) }
    # A row whose own result is without a folder is counted with it, below.
    foreach ($one in $taken) {
        foreach ($field in $one['Row']['Untested']) {
            if ($tester.UntestedSets[[int]$field['Set'].Substring(1) - 1]['Why'] -ceq $FolderNotKnownReason) { $null = $countedOf[$one['Row']].Add('folder') }
        }
    }
    Add-MeetingOfRow -Meetings $meetings
    $matchOfPath = [System.Collections.Generic.Dictionary[string, object]]::new()
    foreach ($asked in $rowsToAsk) {
        $row = $asked.Row
        $counted = $null # $null but for a row that took a use, and the use
        $null = $countedOf.TryGetValue($row, [ref]$counted)
        $noFolder = [System.Collections.Generic.HashSet[string]]::new()
        $ofPath = $null
        if ($asked.AsksPath) { $ofPath = Get-RowPathSign -Row $row -Set $pathSigns }
        if ($null -ne $ofPath) {
            if ($null -eq $counted -or $counted.Add('path')) { $pathCounts['Rows']++ }
            if ($ofPath['NotSettled'].Count -gt 0) {
                if ($null -eq $counted -or $counted.Add('not settled')) { $pathCounts['RowsNotSettled']++ }
                $pathCounts['NotSettled'].UnionWith($ofPath['NotSettled'])
            }
            if ($ofPath['NameAlone'] -and ($null -eq $counted -or $counted.Add('name alone'))) { $pathCounts['NameAlone']++ }
            $noFolder.UnionWith([string[]]$ofPath['NoFolder'])
            $new = @(foreach ($name in $ofPath['Matched']) {
                if ($asked.Result.Matched -ccontains $name) { continue }
                $of = $name + "`n" + $ofPath['OfLaunch']
                if (-not $matchOfPath.ContainsKey($of)) {
                    $indicator = $byKey[$name][0]
                    $title = $indicator['Title']
                    if ($ofPath['OfLaunch']) { $title += ' (if it started)' }
                    $matchOfPath[$of] = New-Match -Name $title -Indicator $name -Behaviour $indicator['Behaviour'] -Criticality $indicator['Criticality'] -OfLaunch $ofPath['OfLaunch']
                }
                $matchOfPath[$of]
            })
            if ($new.Count -gt 0) { $row['Matches'] = [object[]]($row['Matches'] + $new) }
        }
        foreach ($name in $asked.Result.Matched) {
            if (-not $casesByKey.ContainsKey($name)) { continue }
            foreach ($case in $casesByKey[$name]) {
                if (-not (Test-KnownCase -Row $row -Case $case -Reading $reading)) { continue }
                Add-RowCaveat -Row $row -Caveat $case['Caveat']
                $row['NormalCases'] = [string[]]($row['NormalCases'] + ($case['Indicator'] + "`n" + $case['Form']))
            }
        }
        if ($ordinaryForms['BySign'].Count -gt 0 -and $row['Matches'].Count -gt 0) {
            $cleared = Get-ClearedSign -Row $row -Set $ordinaryForms -Reading $reading -OfPath ($null -ne $ofPath)
            if ($cleared.Count -gt 0) {
                $names = @(foreach ($case in $cleared) { $case['Indicator'] })
                $row['Matches'] = [object[]]@(foreach ($match in $row['Matches']) { if ($names -cnotcontains $match['Indicator']) { $match } })
                $row['NormalCases'] = [string[]]($row['NormalCases'] + @(foreach ($case in $cleared) { $case['Indicator'] + "`n" + $case['Form'] }))
                Add-ClearedSign -ClearedSigns $clearedSigns -Cases @(foreach ($case in $cleared) {
                        if ($null -eq $counted -or $counted.Add($case['Indicator'] + "`n" + $case['Form'])) { $case }
                    })
            }
        }
        # After the known normal cases: none is read for these, and none takes one off.
        $ofLine = $null
        if ($asked.AsksLine) { $ofLine = Get-RowCommandLineSign -Row $row -Set $lineSigns }
        if ($null -ne $ofLine) {
            $lineCounts['Rows']++
            if ($ofLine['NotSettled'].Count -gt 0) { $lineCounts['RowsNotSettled']++; $lineCounts['NotSettled'].UnionWith($ofLine['NotSettled']) }
            $noFolder.UnionWith([string[]]$ofLine['NoFolder'])
            $held = @(foreach ($match in $row['Matches']) { $match['Indicator'] })
            $new = @(foreach ($name in $ofLine['Matched']) { if ($held -cnotcontains $name) { $tester.MatchOf($name) } })
            if ($new.Count -gt 0) { $row['Matches'] = [object[]]($row['Matches'] + $new); $engineSignRows++ }
        }
        # Such a key is the one record of its row.
        if ($asked.AsksPath -and $row['Records'][0]['Kinds'] -ccontains 'RunMRU key') {
            $noFolder.UnionWith((Add-RunBoxMatch -Row $row -Record $row['Records'][0] -Set $runBoxSigns -Indicators $byKey))
        }
        if ($noFolder.Count -gt 0) {
            $folderCounts['Indicators'].UnionWith($noFolder)
            # Else counted with its result, below.
            if (-not (Test-ResultWithoutFolder -Result $asked.Result) -and ($null -eq $counted -or $counted.Add('folder'))) { $folderCounts['Rows']++ }
        }
    }
    foreach ($one in $taken) { Add-SignOfUse -Row $one['Row'] -Use $one['Use'] }
    if ($noParent.Count -gt 0) { $CompiledHelperTypes['IndicatorTester']::AddUnnamedParents($Run.Rows, $noParent, $stop) }
    $caseTester = $null
    if ($null -ne $caseIndicators) {
        $caseTester = $CompiledHelperTypes['CaseIndicators']::new($caseIndicators, (Group-TableRow -Rows $FieldRoles -Field 'RecordKind'), $PatternTimeLimit)
        foreach ($row in $OwnHostNameFields) { $caseTester.ReadHostName($row['RecordKind'], $row['Field']) }
        if ($null -ne $Run.NameOfSid) {
            $loneSidFields = Get-LoneSidField -FieldRoles $FieldRoles -OtherRecordKinds $OtherRecordKinds
            $null = $loneSidFields.Add($SrumUse['RecordKind'] + "`n" + $SrumUse['SidField'])
            $caseTester.TestNamesOfSids($Run.NameOfSid, $loneSidFields)
        }
        $caseTester.TestDnsNames($Run.AccountDomains)
        $meetings.Clear()
        $caseTester.GiveToAll($Run.Rows, $meetings, $stop)
        Add-MeetingOfRow -Meetings $meetings
    }
    $rowsWithMatch = $CompiledHelperTypes['IndicatorTester']::CountWithMatch($Run.Rows)
    # A logon's row, or that of an engine's start, that the date window took out is in
    # no output and no count; a match keeps it from the noise rules, and so what goes with it.
    foreach ($row in @(foreach ($session in $Run['LogonSessions']) { $session['LogonRow'] }) + $Run['RowsOutside']) {
        if ($null -eq $row -or $row['Placement'] -cne 'Outside') { continue }
        $meetings.Clear()
        $tester.GiveMatches($row, $meetings)
        if ($null -ne $caseTester) { $null = $caseTester.GiveTo($row, $meetings) }
        Add-MeetingOfRow -Meetings $meetings
    }

    foreach ($result in $tester.Results) {
        if (-not (Test-ResultWithoutFolder -Result $result)) { continue }
        $folderCounts['Rows'] += $result.Rows
        foreach ($entry in $result.Undecided) { if ($entry.Why -ceq $FolderNotKnownReason) { $folderCounts['Indicators'].UnionWith([string[]]$entry.Indicators) } }
    }
    $Run.FolderNotKnown = @{ Rows = $folderCounts['Rows']; Indicators = $folderCounts['Indicators'].Count }
    $counts = Measure-IndicatorResult -Results $tester.Results
    $Run.ClearedSigns = $clearedSigns
    $Run.EngineSignRows = $engineSignRows
    $Run.UntestedSets = $tester.UntestedSets
    $Run.UntestedFields = $counts['Fields']
    $Run.UntestedIndicators = $counts['Indicators']
    $Run.PatternsTimedOut = $counts['Patterns']
    Write-RunLogField 'Indicators' (Get-IndicatorLogText -Counts $counts -RowsWithMatch $rowsWithMatch -Indicators $byKey `
            -LeftOut $IndicatorsLeftOut -ProgramFields $programFieldsByKind -RecordKinds @($Run.RecordsByKind.Keys) `
            -NarrowerKinds @(foreach ($test in $RecordKindTests) { $test['RecordKind'] }) -PathSigns @(Get-PathSignLogText -Counts $pathCounts -Set $pathSigns) `
            -CommandLineSigns @(Get-CommandLineSignLogText -Counts $lineCounts -Set $lineSigns) -RunBoxSigns @(Get-RunBoxSignLogText -Set $runBoxSigns) -ClearedSigns $clearedSigns)
}

# Stage 3: 3-indicators/case-and-order
# The case indicators (ADR 0008), which src\CaseIndicators.cs puts to the rows,
# and the order in which a row's matches speak.

function New-CaseIndicatorSet {
    # The case indicators of a run, once: @{ List; Places; Matches; Rows;
    # Attempts }. -Values: the file's, in its order. List: each value once, of
    # two that differ only by letter case the first; Places: a value in any
    # case to its place in List; Matches: in List's order, the one match each
    # value gives a row; Rows, Attempts: an ordered dictionary each, every
    # value of List to 0, where src\CaseIndicators.cs counts the rows it is on
    # and the attempts they stand for. Pure.
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '',
        Justification = 'Makes a hashtable in memory; changes nothing outside it.')]
    param([string[]]$Values)
    $list = [System.Collections.Generic.List[string]]::new()
    $places = [System.Collections.Generic.Dictionary[string, int]]::new([StringComparer]::OrdinalIgnoreCase)
    $given = [System.Collections.Generic.List[object]]::new()
    $rows = [System.Collections.Specialized.OrderedDictionary]::new([System.StringComparer]::OrdinalIgnoreCase)
    $attempts = [System.Collections.Specialized.OrderedDictionary]::new([System.StringComparer]::OrdinalIgnoreCase)
    foreach ($value in $Values) {
        if ($places.ContainsKey($value)) { continue }
        $places[$value] = $list.Count
        $list.Add($value)
        # No Indicator and no Behaviour: what Get-OrderedMatch knows it by.
        $given.Add((New-Match -Name ('case indicator: ' + $value) -Indicator '' -Behaviour '' -Criticality '1 critical'))
        $rows[$value] = 0
        $attempts[$value] = 0
    }
    return @{ List = $list.ToArray(); Places = $places; Matches = $given.ToArray(); Rows = $rows; Attempts = $attempts }
}

function Copy-CaseIndicatorFile {
    # The step 'copying the case indicator file': the bytes read from
    # -IndicatorPath's file, as case-indicators.txt in the run folder, so that
    # the run shows what was matched; nothing with no -IndicatorPath. The file
    # is not read again. A file already there is never written over, and one
    # not written to its end is removed.
    param([hashtable]$Run)
    $bytes = $Run.CaseIndicatorBytes
    if ($null -eq $bytes) { return }
    $path = Join-Path $Run.Folder $CaseIndicatorCopyName
    $stream = [System.IO.File]::Open($path, [System.IO.FileMode]::CreateNew, [System.IO.FileAccess]::Write)
    $whole = $false
    try {
        $stream.Write($bytes, 0, $bytes.Length)
        $stream.Flush()
        $whole = $true
    } finally {
        try { $stream.Dispose() } finally { if (-not $whole) { [System.IO.File]::Delete($path) } }
    }
}

function Get-OrderedMatch {
    # A row's matches in the order they speak: the case indicators first, then
    # by the criticality cell, then by title, each as text by its UTF-16
    # units, two of one title by their indicator's key. The first is a copy
    # whose Addition says what the row's Descriptor gets: what it is a sign
    # of, or its title where nothing states that or it is over
    # $DescriptorSignLength characters, or the case indicator, and how many
    # other titles there are; of a launch asked for, only if the program
    # started. The matches given are not changed. object[]. Pure.
    param([Alias('Matches')][object[]]$Found)
    if ($null -eq $Found -or $Found.Count -eq 0) { return ,$NoObjects }
    $ordered = [object[]]::new($Found.Count)
    $keys = [string[]]::new($Found.Count)
    for ($i = 0; $i -lt $Found.Count; $i++) {
        $match = $Found[$i]
        $rank = '1'
        if ($match['Indicator'] -ceq '' -and $match['Behaviour'] -ceq '') { $rank = '0' } # a case indicator
        $ordered[$i] = $match
        $keys[$i] = $rank, $match['Criticality'], $match['Name'], $match['Indicator'] -join "`0"
    }
    # Cast, or PowerShell takes an overload that sorts a copy of the matches.
    [Array]::Sort([Array]$keys, [Array]$ordered, [System.Collections.IComparer][System.StringComparer]::Ordinal)

    $first = $ordered[0]
    $titles = [System.Collections.Generic.HashSet[string]]::new()
    foreach ($match in $ordered) { $null = $titles.Add($match['Name']) }
    $more = ''
    if ($titles.Count -gt 1) { $more = '; and {0} more' -f ($titles.Count - 1) }
    if ($first['Behaviour'].Length -gt $DescriptorSignLength) {
        $said = 'matches: ' + $first['Name']
        # The title of a launch's ends so: said once, in front as below.
        if ($first['OfLaunch']) { $said = 'if it started, ' + $said.Replace(' (if it started)', '') }
    }
    elseif ($first['Behaviour'] -cne '') { $said = 'sign of: ' + $first['Behaviour']; if ($first['OfLaunch']) { $said = 'if it started, ' + $said } }
    elseif ($first['Indicator'] -ceq '') { $said = $first['Name'] } # 'case indicator: <value>'
    else { $said = 'matches: ' + $first['Name'] }
    $spoken = $first.Clone()
    $spoken['Addition'] = ' (' + $said + $more + ')'
    $ordered[0] = $spoken
    return ,$ordered
}

function Invoke-MatchOrder {
    # The step 'putting the matches in order': each row's Matches as
    # Get-OrderedMatch gives them, one array for the rows with the same
    # matches.
    param([hashtable]$Run)
    $numberOf = [System.Collections.Generic.Dictionary[object, int]]::new() # a match, by reference, to its number
    $orderedOf = [System.Collections.Generic.Dictionary[string, object]]::new() # the numbers of a row's to the array
    foreach ($row in $Run.Rows) {
        $given = $row['Matches']
        if ($given.Count -eq 0) { continue }
        $numbers = [int[]]::new($given.Count)
        for ($i = 0; $i -lt $given.Count; $i++) {
            $match = $given[$i]
            if (-not $numberOf.ContainsKey($match)) { $numberOf[$match] = $numberOf.Count }
            $numbers[$i] = $numberOf[$match]
        }
        [Array]::Sort($numbers)
        $key = $numbers -join ' '
        if (-not $orderedOf.ContainsKey($key)) { $orderedOf[$key] = Get-OrderedMatch -Matches $given }
        $row['Matches'] = $orderedOf[$key]
    }
}

function Invoke-ProgramIndicator {
    # The step 'testing the case indicators on the programs': each line against
    # the case indicators, by its paths, its files' names, SHA-1s and original
    # names, and each entry that has no line. Such an entry that matches is a
    # line after all, whose Note says why it had none. An entry that made a row,
    # or of a program that a row names, does so only by a value that no row has
    # once the date window is applied, and all such entries of one program are
    # one line. Counted in $Run.CaseIndicatorLines.
    param([hashtable]$Run)
    if ($null -eq $Run.CaseIndicators -or $null -eq $Run.CaseIndicatorRows -or $Run.ProgramEntries.Count -eq 0) { return }
    $set = New-CaseIndicatorSet -Values $Run.CaseIndicators
    $Run.CaseIndicatorLines = $set['Rows']
    $caseTester = $CompiledHelperTypes['CaseIndicators']::new($set, (Group-TableRow -Rows $FieldRoles -Field 'RecordKind'), $PatternTimeLimit)
    $met = {
        param($Tested)
        $caseTester.ValuesMetBy([string[]]@(foreach ($one in $Tested) { $one['Text']; (Get-ProgramFileName -Text $one['Text']); $one['Hash']; $one['Original'] }))
    }
    # The values no row has.
    $noRow = [System.Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
    foreach ($pair in $Run.CaseIndicatorRows.GetEnumerator()) { if ($pair.Value -eq 0) { $null = $noRow.Add([string]$pair.Key) } }

    $ofRows = [System.Collections.Specialized.OrderedDictionary]::new([System.StringComparer]::Ordinal)
    $others = [System.Collections.Specialized.OrderedDictionary]::new([System.StringComparer]::Ordinal)
    foreach ($entry in $Run.ProgramEntries) {
        if ($entry['Why'] -cin 'line', 'repeated') { continue }
        $ofRow = $entry['Why'] -cin 'row', 'named'
        $values = @(& $met @($entry))
        if ($ofRow) { $values = @($values | Where-Object { $noRow.Contains($_) }) }
        if ($values.Count -eq 0) { continue }
        if (-not $ofRow) {
            $key = $entry['Why'] + '|' + $entry['Installation'] + '|' + $entry['Text'].ToUpperInvariant()
            if (-not $others.Contains($key)) { $others[$key] = [System.Collections.Generic.List[object]]::new() }
            $others[$key].Add($entry)
            continue
        }
        # Two sources can write one program's volume in two forms.
        $key = $entry['Installation'] + '|' + $entry['Identity']['Key']
        if (-not $ofRows.Contains($key)) { $ofRows[$key] = [System.Collections.Generic.List[object]]::new() }
        $own = $null
        foreach ($group in $ofRows[$key]) {
            $apart = @($group | Where-Object { -not (Test-SameVolume -One $_ -Other $entry -WindowsFolder ([string]$Run.HostFacts['SystemRoot'])) })
            if ($apart.Count -eq 0) { $own = $group; break }
        }
        if ($null -eq $own) { $own = [System.Collections.Generic.List[object]]::new(); $ofRows[$key].Add($own) }
        $own.Add($entry)
    }
    foreach ($group in @($ofRows.Values | ForEach-Object { $_ }) + @($others.Values)) {
        $fate = @($ProgramEntryFates | Where-Object { $_['Fate'] -ceq $group[0]['Why'] })[0]
        $Run.ProgramLines.Add(@{ Entries = $group.ToArray(); Matches = $NoObjects; Note = $fate['Note']; DroppedBy = '' })
        foreach ($entry in $group) { $entry['Why'] = 'line' }
    }
    foreach ($line in $Run.ProgramLines) {
        $values = @(& $met $line['Entries'])
        if ($values.Count -eq 0) { continue }
        $line['Matches'] = @(foreach ($value in $values) { $set['Matches'][$set['Places'][$value]] })
        foreach ($value in $values) { $Run.CaseIndicatorLines[$value]++ }
    }
}

function Invoke-ProgramSign {
    # The step 'testing the indicators on the programs': each line against the
    # indicators that a record of a program's file meets by its path, which say
    # that the file was there, not that it ran. Its Matches are then in the order
    # they speak (Get-OrderedMatch): a case indicator first. A text with no folder
    # is tested as a file of that name in one.
    param([hashtable]$Run)
    if ($null -eq $Run.ProgramLines -or $Run.ProgramLines.Count -eq 0) { return }
    $kinds = [System.Collections.Generic.HashSet[string]]::new([string[]]@(foreach ($source in $ProgramSources) { $source['RecordKind'] }))
    $tests = [object[]]@(foreach ($test in $IndicatorTests) { if ($kinds.Overlaps([string[]]$test['Kinds'])) { $test } })
    $leftOutNames = [System.Collections.Generic.HashSet[string]]::new([string[]]@(foreach ($row in $IndicatorsLeftOut) { $row['Indicator'] }))
    $byKey = Group-TableRow -Rows $Indicators -Field 'Indicator'
    $ways = Get-IndicatorWay -Tests $tests -Indicators $byKey -LeftOutNames $leftOutNames
    $store = New-ClauseStore -Ways $ways -RecordKinds $kinds -Reading (New-RunFieldReading -HostFacts $Run.HostFacts)
    foreach ($line in $Run.ProgramLines) {
        $names = [System.Collections.Generic.List[string]]::new()
        foreach ($entry in $line['Entries']) {
            $path = $entry['Text']
            if ($path.Length -eq 0) { continue }
            if ($path.IndexOf('\') -lt 0) { $path = '\' + (Get-ProgramFileName -Text $path) }
            $found = Find-ClauseMatch -Store $store -RecordKind $entry['Record']['Kinds'][0] -Fields @{ FullPath = $path }
            foreach ($name in $found['Matched']) { if (-not $names.Contains($name)) { $names.Add($name) } }
            foreach ($undecided in $found['Undecided']) {
                if ($undecided['TimedOut']) { $Run.PatternsTimedOut[$undecided['Owner']] = 1 + $Run.PatternsTimedOut[$undecided['Owner']] }
            }
        }
        if ($names.Count -eq 0) { continue }
        $signs = @(foreach ($name in $names) {
                New-Match -Name $byKey[$name][0]['Title'] -Indicator $name -Behaviour $byKey[$name][0]['Behaviour'] -Criticality $byKey[$name][0]['Criticality']
            })
        $line['Matches'] = Get-OrderedMatch -Matches ([object[]](@($line['Matches']) + $signs))
    }
}

function Invoke-FileIndicator {
    # The step 'testing the case indicators on the files': each line of the
    # files output against the case indicators, by its path or address and its
    # file's name, never by the program that lists it. An item that a row names is
    # a line after all where a value it matches is on no row left once the date
    # window is applied, and its Note says so. Counted in
    # $Run.CaseIndicatorFileLines.
    param([hashtable]$Run)
    if ($null -eq $Run.CaseIndicators -or $null -eq $Run.CaseIndicatorRows -or $Run.UntimedFiles.Count -eq 0) { return }
    $set = New-CaseIndicatorSet -Values $Run.CaseIndicators
    $Run.CaseIndicatorFileLines = $set['Rows']
    $caseTester = $CompiledHelperTypes['CaseIndicators']::new($set, (Group-TableRow -Rows $FieldRoles -Field 'RecordKind'), $PatternTimeLimit)
    foreach ($line in $Run.UntimedFiles) {
        $values = @($caseTester.ValuesMetBy([string[]]@($line['Items'][0]['Text'])))
        if ($line['NamedByRow']) {
            if (@($values | Where-Object { $Run.CaseIndicatorRows[[string]$_] -eq 0 }).Count -eq 0) { continue }
            $line['NamedByRow'] = $false
            $line['Note'] = 'here for its match alone: a row names it, but no row matched'
        }
        $line['Matches'] = @(foreach ($value in $values) { $set['Matches'][$set['Places'][$value]] })
        foreach ($value in $values) { $Run.CaseIndicatorFileLines[$value]++ }
    }
}
