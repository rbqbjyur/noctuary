# SPDX-License-Identifier: 0BSD
# Copyright (C) 2026 by outis
#
# Functions of noctuary, read by noctuary.ps1; not a script to run.

# Stage 3: 3-indicators/match
# The indicators of bad behaviour (ADR 0008): each row is tested on its own
# records, against those its kinds of record have. One that cannot be told is
# never shown as no match: the row has a caveat, and $Run and run.log name it.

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

function New-ProgramNameSet {
    # The programs' names of $ProgramNames, once a run, for Find-ProgramName:
    # @{ Keys; Pattern }. Keys: a name in any case to its indicators' keys,
    # none of -LeftOutNames; Pattern: any of the names standing by itself in a
    # text, never as part of a longer name; $null with no name. Pure.
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '',
        Justification = 'Makes a hashtable in memory; changes nothing outside it.')]
    param([object[]]$ProgramNames, [System.Collections.Generic.HashSet[string]]$LeftOutNames)
    $keys = [System.Collections.Generic.Dictionary[string, string[]]]::new([System.StringComparer]::OrdinalIgnoreCase)
    foreach ($row in $ProgramNames) {
        if ($LeftOutNames.Contains($row['Indicator'])) { continue }
        foreach ($name in $row['Programs']) {
            $before = $NoStrings
            if ($keys.ContainsKey($name)) { $before = $keys[$name] }
            $keys[$name] = [string[]]($before + $row['Indicator'])
        }
    }
    $pattern = $null
    if ($keys.Count -gt 0) {
        $names = @(foreach ($name in $keys.Keys) { [regex]::Escape($name) }) -join '|'
        # A full stop after the name ends a sentence, or begins an extension.
        $pattern = [regex]::new('(?<![A-Za-z0-9_.-])(?:' + $names + ')(?![A-Za-z0-9_-]|\.[A-Za-z0-9])',
            [System.Text.RegularExpressions.RegexOptions]'IgnoreCase, CultureInvariant', [TimeSpan]::FromMilliseconds($PatternTimeLimit))
    }
    return @{ Keys = $keys; Pattern = $pattern }
}

function Find-ProgramName {
    # The indicators that are a program's name, on one kind of a record:
    # @{ Matched; Undecided }. Matched: string[], the keys of those a field
    # names whose row of -ProgramFields ($ProgramFields by RecordKind) shows a
    # match. Undecided: object[] of @{ Field; Indicator; Holds }, for a field
    # that names one and cannot show it, or whose Where cannot be told; those
    # of a text last, since another field says more. A field left out names
    # nothing. Of a path and host, the computer's name in brackets is taken off
    # first; a program's name that is then not the file's, but has other text
    # beside it, is one in a text, and shows no match. -Programs:
    # New-ProgramNameSet's. Pure.
    param([string]$RecordKind, $Fields, $ProgramFields, [hashtable]$Programs, [hashtable]$Reading)
    $matched = $NoStrings
    $byField = $NoObjects
    $inText = $NoObjects
    foreach ($row in $ProgramFields[$RecordKind]) {
        $field = $row['Field']
        if (-not $Fields.ContainsKey($field)) { continue }
        $named = [System.Collections.Generic.List[object]]::new()
        foreach ($value in $Fields[$field]) {
            $holds = $row['Holds']
            $shows = $row['Shows']
            $text = $value
            if ($holds -ceq 'path and host') { $text = $value -creplace $HostAfterProgram, '' }
            if ($holds -cne 'text') {
                $name = $text
                if ($holds -cne 'name') { $name = $text.Substring($text.LastIndexOf('\') + 1) }
                if ($Programs['Keys'].ContainsKey($name)) { $named.Add(@{ Name = $name; Holds = $holds; Shows = $shows }); continue }
                if ($holds -cne 'path and host') { continue }
                $holds = 'text'
                $shows = 'unknown'
            }
            if ($null -eq $Programs['Pattern']) { continue }
            foreach ($found in $Programs['Pattern'].Matches($text)) {
                if ($row['Holds'] -ceq 'path and host') {
                    # A folder's name, or the end of a longer file name.
                    $after = $text.Substring($found.Index + $found.Length)
                    if ($after -cmatch '\A\\' -or ($after.Length -eq 0 -and $text.Substring(0, $found.Index) -cnotmatch $NotInFileName)) { continue }
                }
                $named.Add(@{ Name = $found.Value; Holds = $holds; Shows = $shows })
            }
        }
        if ($named.Count -eq 0) { continue }

        $result = 1
        if ($row['Where'].Count -gt 0) {
            $clauses = [System.Collections.Generic.List[object]]::new()
            foreach ($clause in $row['Where']) {
                $clauses.Add([object[]]@(foreach ($test in $clause) { New-ReadyTest -Test $test -RecordKind $RecordKind -Reading $Reading }))
            }
            $result = (Get-ClauseResult -Clauses $clauses.ToArray() -Fields $Fields -LeftOut 'unknown')['Result']
        }
        if ($result -eq 0) { continue }
        foreach ($found in $named) {
            foreach ($key in $Programs['Keys'][$found['Name']]) {
                if ($result -eq 1 -and $found['Shows'] -ceq 'match') { $matched += $key; continue }
                $entry = @{ Field = $field; Indicator = $key; Holds = $found['Holds'] }
                if ($found['Holds'] -ceq 'text') { $inText += $entry } else { $byField += $entry }
            }
        }
    }
    return @{ Matched = [string[]]$matched; Undecided = [object[]]($byField + $inText) }
}

function Test-UnreadyTest {
    # Whether one of an indicator's tests of a kind of record may not be told
    # whatever the record holds: a value of the table that cannot be read, or
    # one that needs the Windows folder, which is not known. -Ways: the
    # indicator's. Pure.
    param([object[]]$Ways, [string]$RecordKind, [hashtable]$Reading)
    foreach ($way in $Ways) {
        if ($way['Kinds'] -cnotcontains $RecordKind) { continue }
        foreach ($clause in $way['Clauses']) {
            foreach ($test in $clause) {
                if (-not $Reading['SystemRoot'] -and ($test['Values'] -join "`n").Contains('{SystemRoot}')) { return $true }
                if ((New-ReadyTest -Test $test -RecordKind $RecordKind -Reading $Reading).HasUnreadableValue) { return $true }
            }
        }
    }
    return $false
}

function Get-OtherHostTest {
    # The tests that say a field names another host than the one that wrote the
    # record, for Test-OtherHostNamed: object[] of @{ Owner; Kinds; Field }.
    # -Ways: Get-IndicatorWay's. Pure.
    param($Ways)
    return ,[object[]]@(foreach ($way in $Ways) {
            foreach ($clause in $way['Clauses']) {
                if ($clause.Count -ne 1 -or $clause[0]['Test'] -cne 'not-equals-field' -or $clause[0]['Values'][0] -cne 'Header/Computer') { continue }
                @{ Owner = $way['Owner']; Kinds = $way['Kinds']; Field = $clause[0]['Field'] }
            }
        })
}

function Test-OtherHostNamed {
    # Whether a record of the row names, in the field of -Test (one of
    # Get-OtherHostTest's), a host that is not the examined one by the host
    # facts' name either: its Computer is often its full name, and the field
    # can hold the short one, or its computer account's. -SpecialValues:
    # $SpecialValues by RecordKind. Pure.
    param([hashtable]$Row, [hashtable]$Test, $SpecialValues, $HostName)
    foreach ($record in $Row['Records']) {
        foreach ($kind in $record['Kinds']) {
            if ($Test['Kinds'] -cnotcontains $kind) { continue }
            if (Test-FieldNamesOtherHost -Record $record -Field $Test['Field'] -SpecialValues $SpecialValues -HostName $HostName) { return $true }
        }
    }
    return $false
}

function Get-UndecidedTest {
    # Why an indicator is undecided on a record for another reason than a
    # field left out: object[] of @{ Field; Why }, a line each test that the
    # record's value could not be put to. Why: 'pattern not tested to its
    # end', 'value of the test not readable' or 'Windows folder not known'.
    # -Ways: the indicator's. Pure.
    param([object[]]$Ways, [string]$RecordKind, $Fields, [hashtable]$Reading)
    $reasons = [System.Collections.Generic.List[object]]::new()
    foreach ($way in $Ways) {
        if ($way['Kinds'] -cnotcontains $RecordKind) { continue }
        $clauses = [System.Collections.Generic.List[object]]::new()
        foreach ($clause in $way['Clauses']) {
            $clauses.Add([object[]]@(foreach ($test in $clause) { New-ReadyTest -Test $test -RecordKind $RecordKind -Reading $Reading }))
        }
        if ((Get-ClauseResult -Clauses $clauses.ToArray() -Fields $Fields -LeftOut $way['LeftOut'])['Result'] -ne -1) { continue }
        foreach ($clause in $clauses) {
            if ((Get-ClauseResult -Clauses @(, $clause) -Fields $Fields -LeftOut $way['LeftOut'])['Result'] -ne -1) { continue }
            foreach ($ready in $clause) {
                $answer = Get-ClauseResult -Clauses @(, @($ready)) -Fields $Fields -LeftOut $way['LeftOut']
                if ($answer['Result'] -ne -1 -or $answer['LeftOut'].Count -gt 0) { continue }
                if ($answer['TimedOut']) { $why = 'pattern not tested to its end' }
                elseif ($ready.HasUnreadableValue) { $why = 'value of the test not readable' }
                else { $why = 'Windows folder not known' }
                $reasons.Add(@{ Field = $ready.Field; Why = $why })
            }
        }
    }
    return ,$reasons.ToArray()
}

function Get-FieldsOnLines {
    # A record's fields with each comma and space in a text read as the line
    # break it may have been, or $null where no text has one. EvtxECmd writes a
    # run of line breaks and tabs in a value that is one text so (the knowledge
    # base at 2473a56c, runs of 2026.12.0). Data is left as it is: its texts
    # keep their line breaks, and are joined by a comma and a space. Pure.
    param($Fields)
    $onLines = [System.Collections.Generic.Dictionary[string, object]]::new([System.StringComparer]::Ordinal)
    $isOther = $false
    foreach ($name in $Fields.Keys) {
        $value = $Fields[$name]
        if ($name -cne 'Data' -and ($value -is [string] -or $value -is [string[]])) {
            if (([string[]]$value -join '').Contains(', ')) {
                $isOther = $true
                if ($value -is [string]) { $value = $value.Replace(', ', "`n") }
                else { $value = [string[]]@(foreach ($text in $value) { $text.Replace(', ', "`n") }) }
            }
        }
        $onLines[$name] = $value
    }
    if (-not $isOther) { return $null }
    return $onLines
}

function Test-MatchWithinLines {
    # Whether an indicator that matches a record does so with no pattern
    # reading across a line break: whether one of its ways still holds where
    # its patterns are put to -OnLines (Get-FieldsOnLines) and its other tests
    # to -Fields. An exclusion (not-matches) is not looked at: it is put to
    # -Fields too. -Ways: the indicator's. Pure.
    param([object[]]$Ways, [string]$RecordKind, $Fields, $OnLines, [hashtable]$Reading)
    foreach ($way in $Ways) {
        if ($way['Kinds'] -cnotcontains $RecordKind) { continue }
        $holds = $true
        foreach ($clause in $way['Clauses']) {
            $isMet = $false
            foreach ($test in $clause) {
                $readFields = $Fields
                if ($test['Test'] -ceq 'matches') { $readFields = $OnLines }
                $ready = New-ReadyTest -Test $test -RecordKind $RecordKind -Reading $Reading
                if ((Test-ReadyTest -Ready $ready -Fields $readFields -LeftOut $way['LeftOut']) -eq 1) { $isMet = $true; break }
            }
            if (-not $isMet) { $holds = $false; break }
        }
        if ($holds) { return $true }
    }
    return $false
}

function Select-SignOnTakenIn {
    # What counts of -Found (Find-ClauseMatch's or Find-ProgramName's), of a
    # record taken in from a row that folded into this one: @{ Matched;
    # Undecided; ByAction }, the entries of those indicators alone that are a
    # sign of a record ($Indicators' Of), or whose AlsoOn names a kind of the
    # row's -Actions; ByAction: the latter's keys. A sign of an action tells of
    # the row's own act, which such a record does not show. -Indicators: by
    # Indicator. Pure.
    param([hashtable]$Found, $Indicators, [string[]]$Actions)
    $byAction = [System.Collections.Generic.List[string]]::new()
    $counts = [System.Collections.Generic.HashSet[string]]::new()
    $names = @($Found['Matched']; foreach ($entry in $Found['Undecided']) { if ($entry.ContainsKey('Owner')) { $entry['Owner'] } else { $entry['Indicator'] } })
    foreach ($name in $names) {
        if ($counts.Contains($name)) { continue }
        $indicator = $Indicators[$name][0]
        if ($indicator['Of'] -ceq 'record') { $null = $counts.Add($name); continue }
        foreach ($action in $indicator['AlsoOn']) { if ($Actions -ccontains $action) { $null = $counts.Add($name); $byAction.Add($name); break } }
    }
    return @{
        Matched = [string[]]@(foreach ($name in $Found['Matched']) { if ($counts.Contains($name)) { $name } })
        Undecided = [object[]]@(foreach ($entry in $Found['Undecided']) {
                $name = $entry['Indicator']
                if ($entry.ContainsKey('Owner')) { $name = $entry['Owner'] }
                if ($counts.Contains($name)) { $entry }
            })
        ByAction = $byAction.ToArray()
    }
}

function Get-RowIndicator {
    # What a row's own records give of the indicators, and those taken in from
    # rows that folded into it (Select-SignOnTakenIn), each once:
    #   Matched    string[]: the keys of those matched, whatever another
    #              record of the row leaves undecided
    #   Undecided  object[] of @{ RecordKind; Field; Why; Indicators }: those
    #              undecided for a field, by their keys, in order as text. Why:
    #              'left out', 'written empty', or two of Get-UndecidedTest's
    #   MayName    object[] of @{ Field; Indicator; Holds }: a program's name
    #              that is no match (Find-ProgramName), the first field alone
    #   TimedOut   object[] of @{ Field; Indicator; Value }: a pattern not
    #              tested to its end, on that value
    #   AcrossLines  string[]: the keys of those matched that no record matches
    #              but by a pattern that may have read across a line break
    #   Kinds      string[]: the kinds of its records that were tested
    # A further part of an event written in parts is not tested: the first
    # holds the text whole. Rows whose records give the same share one object,
    # kept in -Remembered, @{ Numbers; Results; Unready }, dictionaries that
    # are empty at first: never change one. A row of several attempts is given
    # which of them meet each matched (Add-MeetingAttempt). -Store: of the ways
    # of -Ways, which are those by Owner. -Indicators: by Indicator, needed for
    # a row with a record taken in.
    param([hashtable]$Row, $Store, $Ways, $ProgramFields, [hashtable]$Programs, [hashtable]$Reading, [hashtable]$Remembered, $Indicators = $null)
    # Records that give the same, as those of many attempts do, are one part.
    $parts = [System.Collections.Generic.List[object]]::new()
    $partOfKey = [System.Collections.Generic.Dictionary[string, object]]::new()
    $isOfAttempts = $null -ne $Row['Attempts']
    $key = ''
    $own = $Row['Records']
    $takenIn = $NoObjects
    if ($Row['CrossReferences'].Count -gt 0) { $takenIn = [object[]]@(foreach ($reference in $Row['CrossReferences']) { if ($reference['TakenIn']) { $reference } }) }
    for ($i = 0; $i -lt $own.Count + $takenIn.Count; $i++) {
        $isTakenIn = $i -ge $own.Count
        if ($isTakenIn) {
            $record = $takenIn[$i - $own.Count]['Record']
            $place = $takenIn[$i - $own.Count]['Attempt']
        } else {
            $record = $own[$i]
            $place = $i
        }
        if ($record['PartOf'] -ne -1) { continue }
        $fields = $record['Fields']
        foreach ($kind in $record['Kinds']) {
            $partKey = ''
            $part = @{ RecordKind = $kind; Fields = $fields; IsEvent = $record['EventId'] -ne -1; Found = $null; Names = $null; Places = $null }
            if ($Store.Kinds.ContainsKey($kind)) {
                # One object for the kind's records of the same values, so its
                # number stands for them.
                $part['Found'] = Find-ClauseMatch -Store $Store -RecordKind $kind -Fields $fields
                if (-not $Remembered['Numbers'].ContainsKey($part['Found'])) { $Remembered['Numbers'][$part['Found']] = $Remembered['Numbers'].Count }
                $partKey += [string]$Remembered['Numbers'][$part['Found']]
                if ($isTakenIn) {
                    # The number is that of what the record gives any row.
                    $part['Found'] = Select-SignOnTakenIn -Found $part['Found'] -Indicators $Indicators -Actions $Row['Actions']
                    $partKey += "`ttaken in`t" + ($part['Found']['ByAction'] -join "`t")
                }
            }
            if ($ProgramFields.ContainsKey($kind)) {
                $part['Names'] = Find-ProgramName -RecordKind $kind -Fields $fields -ProgramFields $ProgramFields -Programs $Programs -Reading $Reading
                if ($isTakenIn) { $part['Names'] = Select-SignOnTakenIn -Found $part['Names'] -Indicators $Indicators -Actions $Row['Actions'] }
                foreach ($name in $part['Names']['Matched']) { $partKey += "`t+" + $name }
                foreach ($entry in $part['Names']['Undecided']) { $partKey += "`t?" + $entry['Field'] + "`t" + $entry['Indicator'] }
            }
            if ($null -eq $part['Found'] -and $null -eq $part['Names']) { continue }
            $partKey += "`n" + $kind + "`n"
            if ($partOfKey.ContainsKey($partKey)) {
                if ($isOfAttempts) { $partOfKey[$partKey]['Places'].Add($place) }
                continue
            }
            if ($isOfAttempts) { $part['Places'] = [System.Collections.Generic.List[int]]::new(); $part['Places'].Add($place) }
            $partOfKey[$partKey] = $part
            $key += $partKey
            $parts.Add($part)
        }
    }
    if ($isOfAttempts) {
        # An attempt has one record of its own: the two are in one order. One it
        # took in says which attempt it is of.
        foreach ($part in $parts) {
            foreach ($from in 'Found', 'Names') {
                if ($null -eq $part[$from]) { continue }
                foreach ($name in $part[$from]['Matched']) { Add-MeetingAttempt -Attempts $Row['Attempts'] -Match $name -Places $part['Places'] }
            }
        }
    }
    if ($Remembered['Results'].ContainsKey($key)) { return $Remembered['Results'][$key] }

    $matched = [System.Collections.Generic.List[string]]::new()
    $isMatched = [System.Collections.Generic.HashSet[string]]::new()
    $kinds = [System.Collections.Generic.List[string]]::new()
    foreach ($part in $parts) {
        if (-not $kinds.Contains($part['RecordKind'])) { $kinds.Add($part['RecordKind']) }
        foreach ($from in 'Found', 'Names') {
            if ($null -eq $part[$from]) { continue }
            foreach ($name in $part[$from]['Matched']) { if ($isMatched.Add($name)) { $matched.Add($name) } }
        }
    }
    $withinLines = [System.Collections.Generic.HashSet[string]]::new()
    foreach ($part in $parts) {
        if ($null -ne $part['Names']) { $withinLines.UnionWith([string[]]$part['Names']['Matched']) }
        if ($null -eq $part['Found'] -or $part['Found']['Matched'].Count -eq 0) { continue }
        $onLines = $null
        if ($part['IsEvent']) { $onLines = Get-FieldsOnLines -Fields $part['Fields'] }
        foreach ($name in $part['Found']['Matched']) {
            if ($null -eq $onLines -or (Test-MatchWithinLines -Ways $Ways[$name] -RecordKind $part['RecordKind'] -Fields $part['Fields'] -OnLines $onLines -Reading $Reading)) {
                $null = $withinLines.Add($name)
            }
        }
    }
    $acrossLines = [string[]]@(foreach ($name in $matched) { if (-not $withinLines.Contains($name)) { $name } })
    $undecided = [System.Collections.Specialized.OrderedDictionary]::new([System.StringComparer]::Ordinal)
    $timedOut = [System.Collections.Generic.List[object]]::new()
    $mayName = [System.Collections.Generic.List[object]]::new()
    $isNamed = [System.Collections.Generic.HashSet[string]]::new()
    foreach ($part in $parts) {
        $kind = $part['RecordKind']
        $entries = $NoObjects
        if ($null -ne $part['Found']) { $entries = $part['Found']['Undecided'] }
        foreach ($entry in $entries) {
            $name = $entry['Owner']
            if ($isMatched.Contains($name)) { continue }
            $reasons = [System.Collections.Generic.List[object]]::new()
            foreach ($field in $entry['Fields']) {
                $why = 'left out'
                if ($part['Fields'].ContainsKey($field)) { $why = 'written empty' }
                $reasons.Add(@{ Field = $field; Why = $why })
            }
            $of = $kind + "`n" + $name
            if (-not $Remembered['Unready'].ContainsKey($of)) { $Remembered['Unready'][$of] = Test-UnreadyTest -Ways $Ways[$name] -RecordKind $kind -Reading $Reading }
            if ($entry['TimedOut'] -or $reasons.Count -eq 0 -or $Remembered['Unready'][$of]) {
                foreach ($reason in (Get-UndecidedTest -Ways $Ways[$name] -RecordKind $kind -Fields $part['Fields'] -Reading $Reading)) { $reasons.Add($reason) }
            }
            foreach ($reason in $reasons) {
                if ($reason['Why'] -ceq 'pattern not tested to its end') {
                    $timedOut.Add(@{ Field = $reason['Field']; Indicator = $name; Value = $part['Fields'][$reason['Field']] -join "`n" })
                    continue
                }
                $of = $kind, $reason['Field'], $reason['Why'] -join "`n"
                if (-not $undecided.Contains($of)) {
                    $undecided[$of] = @{ RecordKind = $kind; Field = $reason['Field']; Why = $reason['Why']; Indicators = [System.Collections.Generic.HashSet[string]]::new() }
                }
                $null = $undecided[$of]['Indicators'].Add($name)
            }
        }
        if ($null -eq $part['Names']) { continue }
        foreach ($entry in $part['Names']['Undecided']) {
            if (-not $isMatched.Contains($entry['Indicator']) -and $isNamed.Add($entry['Indicator'])) { $mayName.Add($entry) }
        }
    }
    foreach ($entry in $undecided.Values) {
        $names = [string[]]@($entry['Indicators'])
        [Array]::Sort($names, [System.StringComparer]::Ordinal)
        $entry['Indicators'] = $names
    }
    $result = @{
        Matched = $matched.ToArray(); Undecided = [object[]]@($undecided.Values); MayName = $mayName.ToArray()
        TimedOut = $timedOut.ToArray(); AcrossLines = $acrossLines; Kinds = $kinds.ToArray()
    }
    $Remembered['Results'][$key] = $result
    return $result
}

function Get-UntestedSet {
    # The name of the set of exactly these indicators, not tested for that
    # field of that kind of record and for that reason: one of -Sets
    # ($Run.UntestedSets), or a new one added to it, with no row yet. Its
    # members are given in order as text.
    param([System.Collections.Generic.List[object]]$Sets, [string]$RecordKind, [string]$Field, [string]$Why, [string[]]$Indicators)
    $members = $Indicators -join "`n"
    foreach ($set in $Sets) {
        if ($set['RecordKind'] -ceq $RecordKind -and $set['Field'] -ceq $Field -and $set['Why'] -ceq $Why -and
            $set['Indicators'].Count -eq $Indicators.Count -and ($set['Indicators'] -join "`n") -ceq $members) { return $set['Name'] }
    }
    $name = 'U' + ($Sets.Count + 1)
    $Sets.Add(@{ Name = $name; RecordKind = $RecordKind; Field = $Field; Why = $Why; Indicators = $Indicators; Rows = 0 })
    return $name
}

function Get-UntestedCaveat {
    # The caveat of a row on which -Count indicators were not tested for one
    # field. -Why: Get-RowIndicator's. -FieldWords: $FieldWords by Field. Pure.
    param([string]$Field, [int]$Count, $FieldWords, [string]$Why = 'left out')
    $words = $Field
    if ($FieldWords.ContainsKey($Field)) { $words = $FieldWords[$Field][0]['Words'] }
    if ($Why -ceq 'Windows folder not known') { return '{0}: the Windows folder is not known, indicators not tested ({1})' -f $words, $Count }
    if ($Why -ceq 'value of the test not readable') { return '{0}: a value it is tested for cannot be read, indicators not tested ({1})' -f $words, $Count }
    return '{0} not recorded: indicators not tested ({1})' -f $words, $Count
}

function Get-IndicatorCaveat {
    # The caveats of a row for a result of Get-RowIndicator: string[], one for
    # each field's words, whatever kinds of record hold it, with how many
    # different indicators it leaves untested; then one for each field with a
    # program's name that is no match, or a pattern not tested to its end,
    # with the titles; and one, whatever their number, for the matches that may
    # rest on a pattern read across lines, with theirs.
    # -Indicators: by Indicator. Pure.
    param([hashtable]$Result, $Indicators, $FieldWords)
    $caveats = [System.Collections.Generic.List[string]]::new()
    $untested = [System.Collections.Specialized.OrderedDictionary]::new([System.StringComparer]::Ordinal)
    foreach ($entry in $Result['Undecided']) {
        # Told apart by the caveat's own words, its number aside.
        $said = Get-UntestedCaveat -Field $entry['Field'] -Count 0 -FieldWords $FieldWords -Why $entry['Why']
        if (-not $untested.Contains($said)) { $untested[$said] = @{ Field = $entry['Field']; Why = $entry['Why']; Indicators = [System.Collections.Generic.HashSet[string]]::new() } }
        $untested[$said]['Indicators'].UnionWith([string[]]$entry['Indicators'])
    }
    foreach ($entry in $untested.Values) {
        $caveats.Add((Get-UntestedCaveat -Field $entry['Field'] -Count $entry['Indicators'].Count -FieldWords $FieldWords -Why $entry['Why']))
    }
    $titlesOf = [System.Collections.Specialized.OrderedDictionary]::new([System.StringComparer]::Ordinal)
    foreach ($entry in ($Result['MayName'] + $Result['TimedOut'])) {
        $words = $entry['Field']
        if ($FieldWords.ContainsKey($words)) { $words = $FieldWords[$words][0]['Words'] }
        if (-not $entry.ContainsKey('Holds')) { $said = $words + ': a pattern was not tested to its end' }
        elseif ($entry['Holds'] -ceq 'text') { $said = $words + ': a program''s name stands in its text, indicators not tested' }
        else { $said = $words + ': may name the program that acted, indicators not tested' }
        if (-not $titlesOf.Contains($said)) { $titlesOf[$said] = [System.Collections.Generic.SortedSet[string]]::new([System.StringComparer]::Ordinal) }
        $null = $titlesOf[$said].Add($Indicators[$entry['Indicator']][0]['Title'])
    }
    foreach ($pair in $titlesOf.GetEnumerator()) { $caveats.Add($pair.Key + ' (' + ($pair.Value -join ', ') + ')') }
    if ($Result['AcrossLines'].Count -gt 0) {
        $titles = [System.Collections.Generic.SortedSet[string]]::new([System.StringComparer]::Ordinal)
        foreach ($name in $Result['AcrossLines']) { $null = $titles.Add($Indicators[$name][0]['Title']) }
        $caveats.Add('a pattern may have read across lines: EvtxECmd writes a line break as ", " (' + ($titles -join ', ') + ')')
    }
    return ,$caveats.ToArray()
}

function Test-UnnamedParent {
    # Whether a row's process start has a parent that was not recorded: a
    # Sysmon 1 whose ParentImage is one of -NoParent, the values that name none,
    # and no 4688 beside it that names one. Pure.
    param([hashtable]$Row, [string[]]$NoParent)
    $isUnnamed = $false
    foreach ($record in $Row['Records']) {
        if ($record['Kinds'] -ccontains 'Sysmon 1') {
            $parentImage = $record['Fields']['ParentImage']
            if ($parentImage -is [string] -and [Array]::IndexOf($NoParent, $parentImage) -ge 0) { $isUnnamed = $true }
        }
        elseif (([string]$record['Fields']['ParentProcessName']).Length -gt 0) { return $false }
    }
    return $isUnnamed
}

function Measure-IndicatorResult {
    # The rows of each result added up: @{ Fields; Indicators; Patterns;
    # Kinds; NotRecorded; Named }. Fields: $Run.UntestedFields; Indicators
    # and Patterns: its UntestedIndicators and PatternsTimedOut; Kinds: how
    # many kinds of record were tested; NotRecorded: the rows with a field
    # left out or written empty; Named: those with a program's name that is
    # no match.
    # -Given: each result to what its rows were given, their number in Rows.
    # Pure.
    param($Given)
    $rowsOfKind = [System.Collections.Generic.Dictionary[string, int]]::new()
    $fields = [System.Collections.Specialized.OrderedDictionary]::new([System.StringComparer]::Ordinal)
    $indicatorRows = [System.Collections.Generic.Dictionary[string, int]]::new()
    $values = [System.Collections.Generic.Dictionary[string, System.Collections.Generic.HashSet[string]]]::new()
    $notRecorded = 0
    $named = 0
    foreach ($pair in $Given.GetEnumerator()) {
        $result = $pair.Key
        $rows = $pair.Value['Rows']
        foreach ($kind in $result['Kinds']) {
            if ($rowsOfKind.ContainsKey($kind)) { $rowsOfKind[$kind] += $rows } else { $rowsOfKind[$kind] = $rows }
        }
        $untested = [System.Collections.Generic.HashSet[string]]::new()
        $forField = $false
        foreach ($entry in $result['Undecided']) {
            $untested.UnionWith([string[]]$entry['Indicators'])
            if ($entry['Why'] -ceq 'left out' -or $entry['Why'] -ceq 'written empty') { $forField = $true }
            $of = $entry['RecordKind'], $entry['Field'], $entry['Why'] -join "`n"
            if (-not $fields.Contains($of)) { $fields[$of] = @{ RecordKind = $entry['RecordKind']; Field = $entry['Field']; Why = $entry['Why']; Rows = 0; Of = 0; Indicators = [System.Collections.Generic.HashSet[string]]::new() } }
            $fields[$of]['Rows'] += $rows
            $fields[$of]['Indicators'].UnionWith([string[]]$entry['Indicators'])
        }
        if ($forField) { $notRecorded += $rows }
        if ($result['MayName'].Count -gt 0) { $named += $rows }
        foreach ($entry in $result['MayName']) { $null = $untested.Add($entry['Indicator']) }
        foreach ($entry in $result['TimedOut']) {
            $name = $entry['Indicator']
            $null = $untested.Add($name)
            if (-not $values.ContainsKey($name)) { $values[$name] = [System.Collections.Generic.HashSet[string]]::new() }
            $null = $values[$name].Add($entry['Field'] + "`n" + $entry['Value'])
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
    # -CommandLineSigns: Get-CommandLineSignLogText's; -ClearedSigns: $Run's;
    # -Indicators: by Indicator; -ProgramFields: by RecordKind; -LeftOut:
    # $IndicatorsLeftOut; -RecordKinds: those the run read; -NarrowerKinds: of
    # them, those that are another's too ($RecordKindTests). Pure.
    param([hashtable]$Counts, [int]$RowsWithMatch, $Indicators, [object[]]$LeftOut, $ProgramFields, [string[]]$RecordKinds, [string[]]$NarrowerKinds, [string[]]$PathSigns = @(), [string[]]$CommandLineSigns = @(), $ClearedSigns = @())
    $lines = [System.Collections.Generic.List[string]]::new()
    $tested = '{0} of {1} tested' -f (Format-Count ($Indicators.Count - $LeftOut.Count)), (Format-Count $Indicators.Count)
    if ($LeftOut.Count -gt 0) { $tested += '; {0} left out until the knowledge base answers' -f $LeftOut.Count }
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
    foreach ($cleared in $ClearedSigns) {
        $lines.Add(('known ordinary form, no match there: {0}: {1}: {2}' -f $Indicators[$cleared['Indicator']][0]['Title'], $cleared['Form'], (Format-RowCount $cleared['Rows'])))
    }
    foreach ($row in $LeftOut) { $lines.Add(('left out: {0}: {1}' -f $Indicators[$row['Indicator']][0]['Title'], $row['Why'])) }

    foreach ($field in $Counts['Fields']) {
        $number = '1 indicator'
        if ($field['Indicators'] -ne 1) { $number = (Format-Count $field['Indicators']) + ' indicators' }
        $lines.Add(('not tested, {0} {1} {2}: {3}, on {4} of {5} rows with such a record' -f $field['RecordKind'], $field['Field'], $field['Why'], $number,
                (Format-Count $field['Rows']), (Format-Count $field['Of'])))
    }
    return $lines -join "`n"
}

function Invoke-IndicatorTest {
    # The step 'testing the indicators': each row's Matches, Untested and
    # caveats, of the indicators, those a program's path alone can meet among
    # them (Get-RowPathSign), bar the signs a known ordinary form takes off
    # (Get-ClearedSign), then of those that the command line of a PowerShell
    # engine's start meets (Get-RowCommandLineSign), and of the case
    # indicators; the run's CaseIndicatorRows, CaseIndicatorAttempts,
    # ClearedSigns, EngineSignRows, UntestedSets, UntestedFields,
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
    $wordsByField = Group-TableRow -Rows $FieldWords -Field 'Field'
    $programFieldsByKind = Group-TableRow -Rows $ProgramFields -Field 'RecordKind'
    $rolesByKind = Group-TableRow -Rows $FieldRoles -Field 'RecordKind'
    $leftOutNames = [System.Collections.Generic.HashSet[string]]::new()
    foreach ($row in $IndicatorsLeftOut) { $null = $leftOutNames.Add($row['Indicator']) }
    $programs = New-ProgramNameSet -ProgramNames $ProgramNames -LeftOutNames $leftOutNames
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
    $store = New-ClauseStore -Ways $ways -RecordKinds ([System.Collections.Generic.HashSet[string]]::new([string[]]@($Run.RecordsByKind.Keys))) -Reading $reading
    $waysByKey = Group-TableRow -Rows $ways -Field 'Owner'
    $otherHostTests = Group-TableRow -Rows (Get-OtherHostTest -Ways $ways) -Field 'Owner'
    $specialValuesByKind = Group-TableRow -Rows $SpecialValues -Field 'RecordKind'
    $pathSigns = New-PathSignSet -Ways $ways -Reading $reading
    $lineSigns = $null
    if ($Run.RecordsByKind.ContainsKey('Windows PowerShell 400')) { $lineSigns = New-CommandLineSignSet -Ways $ways -Reading $reading }
    $ordinaryForms = New-OrdinaryFormSet -Cases $KnownNormalCases -RecordsByKind $Run.RecordsByKind -Reading $reading
    $clearedSigns = [System.Collections.Generic.List[object]]::new()
    $pathCounts = @{ Rows = 0; RowsNotSettled = 0; NameAlone = 0; NotSettled = [System.Collections.Generic.HashSet[string]]::new() }
    $lineCounts = @{ Rows = 0; RowsNotSettled = 0; NotSettled = [System.Collections.Generic.HashSet[string]]::new() }
    $engineSignRows = 0
    $remembered = @{
        Numbers = [System.Collections.Generic.Dictionary[object, int]]::new()
        Results = [System.Collections.Generic.Dictionary[string, object]]::new()
        Unready = [System.Collections.Generic.Dictionary[string, bool]]::new()
    }

    # Each result to what it gives every row that has it, and its rows.
    $given = [System.Collections.Generic.Dictionary[object, object]]::new()
    $matchOf = [System.Collections.Generic.Dictionary[string, object]]::new()
    $sets = [System.Collections.Generic.List[object]]::new()
    $rowsWithMatch = 0
    foreach ($row in $Run.Rows) {
        $result = Get-RowIndicator -Row $row -Store $store -Ways $waysByKey -ProgramFields $programFieldsByKind -Programs $programs -Reading $reading -Remembered $remembered -Indicators $byKey
        if (-not $given.ContainsKey($result)) {
            $found = [object[]]@(foreach ($name in $result['Matched']) {
                if (-not $matchOf.ContainsKey($name)) {
                    $indicator = $byKey[$name][0]
                    $matchOf[$name] = New-Match -Name $indicator['Title'] -Indicator $name -Behaviour $indicator['Behaviour'] -Criticality $indicator['Criticality']
                }
                $matchOf[$name]
            })
            $untested = [object[]]@(foreach ($entry in $result['Undecided']) {
                $name = Get-UntestedSet -Sets $sets -RecordKind $entry['RecordKind'] -Field $entry['Field'] -Why $entry['Why'] -Indicators $entry['Indicators']
                @{ RecordKind = $entry['RecordKind']; Field = $entry['Field']; Count = $entry['Indicators'].Count; Set = $name }
            })
            $given[$result] = @{ Matches = $found; Untested = $untested; Caveats = (Get-IndicatorCaveat -Result $result -Indicators $byKey -FieldWords $wordsByField); Rows = 0
                Cases = [object[]]@(foreach ($name in $result['Matched']) { if ($casesByKey.ContainsKey($name)) { $casesByKey[$name] } })
                OtherHost = [object[]]@(foreach ($name in $result['Matched']) { if ($otherHostTests.ContainsKey($name)) { $otherHostTests[$name] } }) }
        }
        $gives = $given[$result]
        $gives['Rows']++
        if ($gives['Matches'].Count -gt 0) { $row['Matches'] = $gives['Matches'] }
        foreach ($test in $gives['OtherHost']) {
            if (Test-OtherHostNamed -Row $row -Test $test -SpecialValues $specialValuesByKind -HostName $Run.HostFacts['Name']) { continue }
            $row['Matches'] = [object[]]@(foreach ($match in $row['Matches']) { if ($match['Indicator'] -cne $test['Owner']) { $match } })
        }
        # Most rows have neither a record that is no event nor a 400: the calls are spared them.
        $asksPath = $false
        $asksLine = $false
        foreach ($record in $row['Records']) {
            if ($record['EventId'] -eq -1) { $asksPath = $true } elseif ($record['EventId'] -eq 400) { $asksLine = $true }
        }
        $ofPath = $null
        if ($asksPath) { $ofPath = Get-RowPathSign -Row $row -Set $pathSigns }
        if ($null -ne $ofPath) {
            $pathCounts['Rows']++
            if ($ofPath['NotSettled'].Count -gt 0) { $pathCounts['RowsNotSettled']++; $pathCounts['NotSettled'].UnionWith($ofPath['NotSettled']) }
            if ($ofPath['NameAlone']) { $pathCounts['NameAlone']++ }
            $new = @(foreach ($name in $ofPath['Matched']) {
                if ($result['Matched'] -ccontains $name) { continue }
                $of = $name + "`n" + $ofPath['OfLaunch']
                if (-not $matchOf.ContainsKey($of)) {
                    $indicator = $byKey[$name][0]
                    $title = $indicator['Title']
                    if ($ofPath['OfLaunch']) { $title += ' (if it started)' }
                    $matchOf[$of] = New-Match -Name $title -Indicator $name -Behaviour $indicator['Behaviour'] -Criticality $indicator['Criticality'] -OfLaunch $ofPath['OfLaunch']
                }
                $matchOf[$of]
            })
            if ($new.Count -gt 0) { $row['Matches'] = [object[]]($row['Matches'] + $new) }
        }
        if ($gives['Untested'].Count -gt 0) { $row['Untested'] = $gives['Untested'] }
        foreach ($caveat in $gives['Caveats']) { Add-RowCaveat -Row $row -Caveat $caveat }
        # The row's own: its result is shared with rows of other values.
        if ($gives['Cases'].Count -gt 0) {
            foreach ($case in $gives['Cases']) { if (Test-KnownCase -Row $row -Case $case -Reading $reading) { Add-RowCaveat -Row $row -Caveat $case['Caveat'] } }
        }
        if ($ordinaryForms['BySign'].Count -gt 0 -and $row['Matches'].Count -gt 0) {
            $cleared = Get-ClearedSign -Row $row -Set $ordinaryForms -Reading $reading -OfPath ($null -ne $ofPath)
            if ($cleared.Count -gt 0) {
                $names = @(foreach ($case in $cleared) { $case['Indicator'] })
                $row['Matches'] = [object[]]@(foreach ($match in $row['Matches']) { if ($names -cnotcontains $match['Indicator']) { $match } })
                Add-ClearedSign -ClearedSigns $clearedSigns -Cases $cleared
            }
        }
        # After the known normal cases: none is read for these, and none takes one off.
        $ofLine = $null
        if ($asksLine) { $ofLine = Get-RowCommandLineSign -Row $row -Set $lineSigns }
        if ($null -ne $ofLine) {
            $lineCounts['Rows']++
            if ($ofLine['NotSettled'].Count -gt 0) { $lineCounts['RowsNotSettled']++; $lineCounts['NotSettled'].UnionWith($ofLine['NotSettled']) }
            $held = @(foreach ($match in $row['Matches']) { $match['Indicator'] })
            $new = @(foreach ($name in $ofLine['Matched']) {
                if ($held -ccontains $name) { continue }
                if (-not $matchOf.ContainsKey($name)) {
                    $indicator = $byKey[$name][0]
                    $matchOf[$name] = New-Match -Name $indicator['Title'] -Indicator $name -Behaviour $indicator['Behaviour'] -Criticality $indicator['Criticality']
                }
                $matchOf[$name]
            })
            if ($new.Count -gt 0) { $row['Matches'] = [object[]]($row['Matches'] + $new); $engineSignRows++ }
        }
        if ($noParent.Count -gt 0 -and (Test-UnnamedParent -Row $row -NoParent $noParent)) { Add-RowCaveat -Row $row -Caveat 'parent name not recorded' }
        if ($null -ne $caseIndicators) {
            $met = Find-CaseIndicator -Row $row -Values $caseIndicators['Places'] -List $caseIndicators['List'] -RolesByKind $rolesByKind
            if ($met.Count -gt 0) {
                $row['Matches'] = [object[]]($row['Matches'] + @(foreach ($value in $met) { $caseIndicators['Matches'][$caseIndicators['Places'][$value]] }))
                foreach ($value in $met) {
                    $caseIndicators['Rows'][$value]++
                    $number = 1
                    if ($null -ne $row['Attempts']) { $number = $row['Attempts']['MetBy']['case indicator: ' + $value]['Places'].Count }
                    $caseIndicators['Attempts'][$value] += $number
                }
            }
        }
        if ($row['Matches'].Count -gt 0) { $rowsWithMatch++ }
    }
    # The row of a logon outside the date window is in no output and no count;
    # a match keeps it from the noise rules, and so what goes with it.
    foreach ($session in $Run['LogonSessions']) {
        $row = $session['LogonRow']
        if ($null -eq $row -or $session['Logon']['Placement'] -cne 'Outside') { continue }
        $result = Get-RowIndicator -Row $row -Store $store -Ways $waysByKey -ProgramFields $programFieldsByKind -Programs $programs -Reading $reading -Remembered $remembered -Indicators $byKey
        $found = @(foreach ($name in $result['Matched']) {
            $indicator = $byKey[$name][0]
            New-Match -Name $indicator['Title'] -Indicator $name -Behaviour $indicator['Behaviour'] -Criticality $indicator['Criticality']
        })
        if ($null -ne $caseIndicators) {
            $met = Find-CaseIndicator -Row $row -Values $caseIndicators['Places'] -List $caseIndicators['List'] -RolesByKind $rolesByKind
            $found += @(foreach ($value in $met) { $caseIndicators['Matches'][$caseIndicators['Places'][$value]] })
        }
        $row['Matches'] = [object[]]$found
    }

    # A row is in a set once: a result names each field of a kind once a reason.
    $setsByName = Group-TableRow -Rows $sets -Field 'Name'
    foreach ($gives in $given.Values) {
        foreach ($entry in $gives['Untested']) { $setsByName[$entry['Set']][0]['Rows'] += $gives['Rows'] }
    }
    $counts = Measure-IndicatorResult -Given $given
    $Run.ClearedSigns = $clearedSigns
    $Run.EngineSignRows = $engineSignRows
    $Run.UntestedSets = $sets
    $Run.UntestedFields = $counts['Fields']
    $Run.UntestedIndicators = $counts['Indicators']
    $Run.PatternsTimedOut = $counts['Patterns']
    Write-RunLogField 'Indicators' (Get-IndicatorLogText -Counts $counts -RowsWithMatch $rowsWithMatch -Indicators $byKey `
            -LeftOut $IndicatorsLeftOut -ProgramFields $programFieldsByKind -RecordKinds @($Run.RecordsByKind.Keys) `
            -NarrowerKinds @(foreach ($test in $RecordKindTests) { $test['RecordKind'] }) -PathSigns @(Get-PathSignLogText -Counts $pathCounts -Set $pathSigns) `
            -CommandLineSigns @(Get-CommandLineSignLogText -Counts $lineCounts -Set $lineSigns) -ClearedSigns $clearedSigns)
}

# Stage 3: 3-indicators/case-and-order
# The case indicators (ADR 0008), and the order in which a row's matches
# speak.

function New-CaseIndicatorSet {
    # The case indicators of a run, once, for Find-CaseIndicator and the step
    # that calls it: @{ List; Places; Matches; Rows; Attempts }. -Values: the file's, in
    # its order. List: each value once, of two that differ only by letter case
    # the first; Places: a value in any case to its place in List; Matches: in
    # List's order, the one match each value gives a row; Rows, Attempts: an
    # ordered dictionary each, every value of List to 0, for the rows it is on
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

function Find-CaseIndicator {
    # The case indicators a row meets: string[], as the file writes them, each
    # once, in its order. A value is met where it equals, in any case, a value
    # of one of the row's records, of one taken in from a row that folded into
    # it, or one a cross-reference brings, the part of
    # such a value after its last \ or /, the address of one of a field that
    # holds an address and a port (-RolesByKind: $FieldRoles by RecordKind),
    # or an account a definitive attribution gives the row, or its last part.
    # On a row of several attempts, keeps which of them meet each under the
    # name of its match (Add-MeetingAttempt): all, for what is not of one
    # attempt's record, its own or taken in. -Values, -List: Places and List of
    # New-CaseIndicatorSet.
    param([hashtable]$Row, [System.Collections.Generic.Dictionary[string, int]]$Values, [string[]]$List, $RolesByKind)
    $separators = [char[]]@('\', '/')
    $textsOf = [System.Collections.Generic.List[object]]::new() # every value the row is tested by, a list a source, its records first
    $sources = [System.Collections.Generic.List[object]]::new()
    foreach ($record in $Row['Records']) { $sources.Add(@{ Record = $record; Brings = $null }) }
    $attemptOf = [System.Collections.Generic.Dictionary[int, int]]::new() # the place of a source after the row's own records to its attempt, where it is of one
    foreach ($reference in $Row['CrossReferences']) {
        $brings = $reference['Brings']
        if ($reference['TakenIn']) {
            $brings = $null
            if ($null -ne $Row['Attempts']) { $attemptOf[$sources.Count] = $reference['Attempt'] }
        }
        $sources.Add(@{ Record = $reference['Record']; Brings = $brings })
    }
    foreach ($source in $sources) {
        $fields = $source['Record']['Fields']
        $brings = $source['Brings']
        $texts = [System.Collections.Generic.List[string]]::new()
        $textsOf.Add($texts)
        if ($null -eq $brings) {
            # The host that wrote the record is no value of the action's.
            foreach ($pair in $fields.GetEnumerator()) {
                if ($pair.Key -ceq 'Header/Computer') { continue }
                $value = $pair.Value
                if ($value -is [string]) { $texts.Add($value) } else { $texts.AddRange([string[]]$value) }
            }
        } else {
            foreach ($field in $brings) {
                if ($fields.ContainsKey($field)) { $texts.AddRange([string[]]@($fields[$field])) }
            }
        }
        foreach ($kind in $source['Record']['Kinds']) {
            if (-not $RolesByKind.ContainsKey($kind)) { continue }
            foreach ($role in $RolesByKind[$kind]) {
                $field = $role['Field']
                if ($role['Form'] -cne 'address and port' -or -not $fields.ContainsKey($field)) { continue }
                if ($null -ne $brings -and $brings -cnotcontains $field) { continue }
                foreach ($value in $fields[$field]) {
                    # <IPv4>:<port>, the one form src\HostNaming.cs reads too.
                    $found = [regex]::Match($value, '^([0-9]{1,3}(?:\.[0-9]{1,3}){3}):[0-9]+\z',
                        [System.Text.RegularExpressions.RegexOptions]::CultureInvariant, [TimeSpan]::FromMilliseconds($PatternTimeLimit))
                    if ($found.Success) { $texts.Add($found.Groups[1].Value) }
                }
            }
        }
    }
    if ($Row['AttributionBasis'] -ceq 'definitive') { $textsOf.Add([string[]]$Row['Accounts']) }

    # A value's place in -List to the sources that meet it, in their order.
    $places = [System.Collections.Generic.SortedDictionary[int, System.Collections.Generic.SortedSet[int]]]::new()
    $found = [System.Collections.Generic.List[int]]::new()
    for ($i = 0; $i -lt $textsOf.Count; $i++) {
        $found.Clear()
        foreach ($text in $textsOf[$i]) {
            if ($Values.ContainsKey($text)) { $found.Add($Values[$text]) }
            $cut = $text.LastIndexOfAny($separators)
            if ($cut -lt 0) { continue }
            $last = $text.Substring($cut + 1)
            if ($Values.ContainsKey($last)) { $found.Add($Values[$last]) }
        }
        foreach ($place in $found) {
            if (-not $places.ContainsKey($place)) { $places[$place] = [System.Collections.Generic.SortedSet[int]]::new() }
            $null = $places[$place].Add($i)
        }
    }
    if ($null -ne $Row['Attempts']) {
        foreach ($pair in $places.GetEnumerator()) {
            $attempts = [int[]]@($pair.Value)
            if ($pair.Value.Max -ge $Row['Records'].Count) {
                $ofAttempts = [System.Collections.Generic.SortedSet[int]]::new()
                foreach ($i in $attempts) {
                    if ($i -lt $Row['Records'].Count) { $null = $ofAttempts.Add($i) }
                    elseif ($attemptOf.ContainsKey($i)) { $null = $ofAttempts.Add($attemptOf[$i]) }
                    else { $ofAttempts.UnionWith([int[]](0..($Row['Records'].Count - 1))); break }
                }
                $attempts = [int[]]@($ofAttempts)
            }
            Add-MeetingAttempt -Attempts $Row['Attempts'] -Match ('case indicator: ' + $List[$pair.Key]) -Places $attempts
        }
    }
    $met = [string[]]@(foreach ($place in $places.Keys) { $List[$place] })
    return ,$met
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
