# SPDX-License-Identifier: 0BSD
# Copyright (C) 2026 by outis
#
# Functions of noctuary, read by noctuary.ps1; not a script to run.

# The signs of a process's creation that its command line, alone or with the
# new process's path, can meet, put to the HostApplication of a Windows
# PowerShell 400: the command line of the process the engine started in (ADR
# 0008; the knowledge base, inferred). It can lack the double
# quotes the line had, and the path is only what its first word says. A sign is
# a match there only where neither leaves it open.

function Select-LineTest {
    # The clauses of a way with the tests of the command line and the new
    # process's path alone: a List of such clauses, any one enough. None where a
    # clause has no such test: a record without the other values can never meet
    # it. Where the path alone could meet them all, each has one clause that the
    # line has to: what a line begins with is what the starter wrote, not the
    # path of the program's file. Pure.
    param([object[]]$Clauses)
    $ways = [System.Collections.Generic.List[object]]::new()
    $selected = [System.Collections.Generic.List[object]]::new()
    $needsLine = $false
    foreach ($clause in $Clauses) {
        $tests = [object[]]@(foreach ($test in $clause) { if ($test['Field'] -cin 'CommandLine', 'Image') { $test } })
        if ($tests.Count -eq 0) { return ,$ways }
        if (@(foreach ($test in $tests) { if ($test['Field'] -ceq 'Image') { $test } }).Count -eq 0) { $needsLine = $true }
        $selected.Add($tests)
    }
    if ($needsLine) { $ways.Add($selected.ToArray()); return ,$ways }
    for ($i = 0; $i -lt $selected.Count; $i++) {
        $ofLine = [object[]]@(foreach ($test in $selected[$i]) { if ($test['Field'] -ceq 'CommandLine') { $test } })
        if ($ofLine.Count -eq 0) { continue }
        $way = $selected.ToArray()
        $way[$i] = $ofLine
        $ways.Add($way)
    }
    return ,$ways
}

function ConvertTo-UnquotedTest {
    # A test of a command line as one of a line that may have lost its double
    # quotes: as it is, but one that a value naming a quote excludes, which is
    # put to the line and the value without them, \" in a value taken off whole
    # or its " alone. Nothing for a pattern so excluded: it cannot be told. Pure.
    param([hashtable]$Test)
    if (-not $Test['Test'].StartsWith('not-', [StringComparison]::Ordinal) -or -not ($Test['Values'] -join '').Contains('"')) { return $Test }
    if ($Test['Test'] -ceq 'not-matches') { return }
    $converted = $Test.Clone()
    $converted['Field'] = 'CommandLine without quotes'
    $converted['Values'] = [string[]]@(foreach ($value in $Test['Values']) { $value.Replace('\"', '').Replace('"', ''); $value.Replace('"', '') })
    return $converted
}

function New-CommandLineSignSet {
    # The signs of -Ways (Get-IndicatorWay's) as Find-CommandLineSign puts them
    # to a line: @{ Store; Remembered; Signs; NotLookedAt; InPart; NamesQuote }.
    # Store: their ways by what the line's first word gives, 'path' or 'name';
    # Signs: how many are asked; NotLookedAt: how many that test a command line
    # are not, as they test other values too; InPart: how many of those asked
    # have a way of the line, or a test in one, that is not; NamesQuote: how
    # many of them name a double quote in a way that is asked.
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '',
        Justification = 'Makes objects in memory; changes nothing outside them.')]
    param($Ways, [hashtable]$Reading)
    $selected = [System.Collections.Generic.List[object]]::new()
    $asked = [System.Collections.Generic.HashSet[string]]::new()
    $inPart = [System.Collections.Generic.HashSet[string]]::new() # with a way or a test left out
    $ofLine = [System.Collections.Generic.HashSet[string]]::new()
    $namesQuote = [System.Collections.Generic.HashSet[string]]::new()
    foreach ($way in $Ways) {
        if ($way['Kinds'] -cnotcontains 'Sysmon 1' -and $way['Kinds'] -cnotcontains 'Security 4688') { continue }
        $testsLine = $false
        $testsOther = $false
        $quoted = $false
        foreach ($clause in $way['Clauses']) {
            foreach ($test in $clause) {
                if ($test['Field'] -ceq 'CommandLine') {
                    $testsLine = $true
                    if (($test['Values'] -join '').Contains('"')) { $quoted = $true }
                } elseif ($test['Field'] -cne 'Image') { $testsOther = $true }
            }
        }
        if (-not $testsLine) { continue }
        $null = $ofLine.Add($way['Owner'])
        if ($testsOther) { $null = $inPart.Add($way['Owner']) }
        foreach ($whole in (Select-LineTest -Clauses $way['Clauses'])) {
            $null = $asked.Add($way['Owner'])
            if ($quoted) { $null = $namesQuote.Add($way['Owner']) }
            foreach ($kind in 'path', 'name') {
                $clauses = [System.Collections.Generic.List[object]]::new()
                foreach ($clause in $whole) {
                    $tests = [object[]]@(foreach ($test in $clause) {
                        if ($test['Field'] -ceq 'CommandLine') { ConvertTo-UnquotedTest -Test $test }
                        elseif ($kind -ceq 'name') { ConvertTo-NameTest -Test $test }
                        else { $test }
                    })
                    if ($tests.Count -gt 0) { $clauses.Add($tests) }
                }
                # A clause with no test left can never be met.
                if ($clauses.Count -eq $whole.Count) { $selected.Add(@{ Owner = $way['Owner']; Kinds = @($kind); Clauses = $clauses.ToArray(); LeftOut = 'unknown' }) }
            }
        }
    }
    $inPart.IntersectWith($asked)
    return @{
        Store       = New-ClauseStore -Ways $selected -RecordKinds ([System.Collections.Generic.HashSet[string]]::new([string[]]@('path', 'name'))) -Reading $Reading
        Remembered  = [System.Collections.Generic.Dictionary[string, object]]::new() # Find-CommandLineSign's results by line
        Signs       = $asked.Count
        NotLookedAt = $ofLine.Count - $asked.Count
        InPart      = $inPart.Count
        NamesQuote  = $namesQuote.Count
    }
}

function Get-LineProgram {
    # The program a command line starts, by its first word, .exe added where it
    # has no ending: its path where that has a drive letter, else '\' and its
    # name, the folder open; '' for a line with no word. A path without quotes
    # round it that ends neither in .exe nor in \powershell may go on after a
    # space, and is read to the first .exe that a space or the end follows.
    # Pure.
    param([string]$Line)
    $Line = $Line.TrimStart()
    $word = [regex]::Match($Line, '\A(?:"([^"]+)"|\S+)')
    if (-not $word.Success) { return '' }
    $program = $word.Value
    if ($word.Groups[1].Success) { $program = $word.Groups[1].Value }
    elseif ($program -cmatch '\A[A-Za-z]:\\' -and $program -notmatch '(?:\.exe|\\powershell)\z') {
        $spaced = [regex]::Match($Line, '\A.+?\.exe(?=\s|\z)', [System.Text.RegularExpressions.RegexOptions]'IgnoreCase, CultureInvariant, Singleline')
        if ($spaced.Success) { $program = $spaced.Value }
    }
    if ($program -cnotmatch '\.[A-Za-z0-9]{1,4}\z') { $program += '.exe' }
    $path = $program -creplace '\A(?:\\\?\?\\|\\\\\?\\)', ''
    if ($path -cmatch '\A[A-Za-z]:\\') { return $path }
    return '\' + $program.Substring($program.LastIndexOf('\') + 1)
}

function Find-CommandLineSign {
    # The signs that a HostApplication, not '', meets: @{ Matched; NotSettled;
    # NoFolder }, string[] each, the indicators' keys. NotSettled: those of a
    # pattern not tested to its end, or that need a folder of the host that is
    # not known, NoFolder these alone. -Set: New-CommandLineSignSet's. Never
    # change what it gives.
    param([string]$Line, [hashtable]$Set)
    if ($Set['Remembered'].ContainsKey($Line)) { return $Set['Remembered'][$Line] }
    $fields = [System.Collections.Generic.Dictionary[string, object]]::new()
    $fields['CommandLine'] = $Line
    $fields['CommandLine without quotes'] = $Line.Replace('"', '')
    $fields['Image'] = Get-LineProgram -Line $Line
    $kind = 'path'
    if ($fields['Image'].StartsWith('\', [StringComparison]::Ordinal)) { $kind = 'name' }
    $found = Find-ClauseMatch -Store $Set['Store'] -RecordKind $kind -Fields $fields
    $result = @{ Matched = [string[]]@($found['Matched']); NotSettled = [string[]]@(foreach ($entry in $found['Undecided']) { $entry['Owner'] })
        NoFolder = Get-SignWithoutFolder -Undecided $found['Undecided'] }
    $Set['Remembered'][$Line] = $result
    return $result
}

function Get-RowCommandLineSign {
    # What the engines' starts of a row give of the signs, as
    # Find-CommandLineSign does, each sign once; $null where the row has none
    # with a HostApplication, or holds the start of the process with its
    # command line, which answers.
    param([hashtable]$Row, [hashtable]$Set)
    $lines = [System.Collections.Generic.List[string]]::new()
    foreach ($record in $Row['Records']) {
        $kinds = $record['Kinds']
        if ($kinds -ccontains 'Sysmon 1' -or $kinds -ccontains 'Security 4688') {
            if (([string]$record['Fields']['CommandLine']).Length -gt 0) { return $null }
        } elseif ($kinds -ccontains 'Windows PowerShell 400') {
            $line = [string]$record['Fields']['HostApplication']
            if ($line.Length -gt 0) { $lines.Add($line) }
        }
    }
    if ($lines.Count -eq 0) { return $null }
    $matched = [System.Collections.Generic.List[string]]::new()
    $notSettled = [System.Collections.Generic.HashSet[string]]::new()
    $noFolder = [System.Collections.Generic.HashSet[string]]::new()
    foreach ($line in $lines) {
        $result = Find-CommandLineSign -Line $line -Set $Set
        foreach ($name in $result['Matched']) { if (-not $matched.Contains($name)) { $matched.Add($name) } }
        $notSettled.UnionWith([string[]]$result['NotSettled'])
        $noFolder.UnionWith([string[]]$result['NoFolder'])
    }
    $notSettled.ExceptWith($matched)
    $noFolder.ExceptWith($matched)
    return @{ Matched = $matched.ToArray(); NotSettled = [string[]]@($notSettled); NoFolder = [string[]]@($noFolder) }
}

function Get-CommandLineSignLogText {
    # run.log's lines on these signs, nothing where no row was put to them: said
    # once a run, since some sign is open on every line for want of a quote.
    # -Counts: @{ Rows; RowsNotSettled; NotSettled }. Pure.
    param([hashtable]$Counts, [hashtable]$Set)
    if ($Counts['Rows'] -eq 0) { return }
    'signs of a start''s command line: {0}, put to HostApplication on {1} of a PowerShell engine''s start' -f (Format-Count $Set['Signs']), (Format-RowCount $Counts['Rows'])
    'of them, naming a double quote, so not told where HostApplication lacks it: {0}' -f (Format-Count $Set['NamesQuote'])
    'not looked at on an engine''s start, other values tested too: {0}, and {1} in part' -f (Format-Count $Set['NotLookedAt']), (Format-Count $Set['InPart'])
    if ($Counts['RowsNotSettled'] -gt 0) {
        'not settled there, a pattern not tested to its end or a folder of the host not known: {0}, on {1}' -f (Format-Count $Counts['NotSettled'].Count), (Format-RowCount $Counts['RowsNotSettled'])
    }
}

function New-RunBoxSignSet {
    # The signs of -Ways (Get-IndicatorWay's) as Add-RunBoxMatch puts them to a
    # command: @{ Store; OfCommand; Matches; Signs; OfStart; NotLookedAt;
    # Commands; Rows; NotSettled }. Store: their ways by the command's Form.
    # A way of a process's creation that needs another value too is not asked,
    # nor one that needs a text not to be there, bar in a whole path.
    # OfCommand: the keys of the signs of such a command; Matches: the matches
    # made; Signs, OfStart: how many of the two kinds are asked; NotLookedAt:
    # how many of a process's creation are not. The last three count what was
    # put to them; NotSettled: the signs not told on some command, a pattern not
    # tested to its end or a folder of the host not known.
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '',
        Justification = 'Makes objects in memory; changes nothing outside them.')]
    param($Ways, [hashtable]$Reading)
    $forms = [string[]]@('path', 'name', 'none')
    $selected = [System.Collections.Generic.List[object]]::new()
    $ofCommand = [System.Collections.Generic.HashSet[string]]::new()
    $ofStart = [System.Collections.Generic.HashSet[string]]::new()
    $ofCreation = [System.Collections.Generic.HashSet[string]]::new()
    foreach ($way in $Ways) {
        if ($way['Kinds'] -ccontains 'RunMRU key') {
            $null = $ofCommand.Add($way['Owner'])
            $selected.Add(@{ Owner = $way['Owner']; Kinds = $forms; Clauses = $way['Clauses']; LeftOut = 'unknown' })
            continue
        }
        if ($way['Kinds'] -cnotcontains 'Sysmon 1' -and $way['Kinds'] -cnotcontains 'Security 4688') { continue }
        $null = $ofCreation.Add($way['Owner'])
        foreach ($form in $forms) {
            $clauses = [System.Collections.Generic.List[object]]::new()
            foreach ($clause in $way['Clauses']) {
                $tests = [object[]]@(foreach ($test in $clause) {
                    $isNot = $test['Test'].StartsWith('not-', [StringComparison]::Ordinal)
                    if ($test['Field'] -ceq 'CommandLine') { if (-not $isNot) { $test } }
                    elseif ($test['Field'] -cne 'Image' -or $form -ceq 'none') { continue }
                    elseif ($form -ceq 'path') { $test }
                    elseif (-not $isNot) { ConvertTo-NameTest -Test $test }
                })
                if ($tests.Count -eq 0) { break } # it can never be met
                $clauses.Add($tests)
            }
            if ($clauses.Count -lt $way['Clauses'].Count) { continue }
            $null = $ofStart.Add($way['Owner'])
            $selected.Add(@{ Owner = $way['Owner']; Kinds = @($form); Clauses = $clauses.ToArray(); LeftOut = 'unknown' })
        }
    }
    return @{
        Store       = New-ClauseStore -Ways $selected -RecordKinds ([System.Collections.Generic.HashSet[string]]::new($forms)) -Reading $Reading
        OfCommand   = $ofCommand
        Matches     = [System.Collections.Generic.Dictionary[string, object]]::new() # by the sign, and whether another command than the dated one meets it
        Signs       = $ofCommand.Count
        OfStart     = $ofStart.Count
        NotLookedAt = $ofCreation.Count - $ofStart.Count
        Commands    = 0
        Rows        = 0
        NotSettled  = [System.Collections.Generic.HashSet[string]]::new()
    }
}

function Add-RunBoxMatch {
    # Gives the row of a Run box key (-Record) the signs its commands meet, each
    # once, that of the command its time is of before that of another, whose
    # match says so; and a caveat for each other command that meets one, naming
    # it. A sign of a process's creation says 'if it started', as on a launch
    # asked for: the value shows no start. -Indicators: by Indicator. Gives the
    # signs that no command meets and a folder of the host not known leaves open.
    param([hashtable]$Row, [hashtable]$Record, [hashtable]$Set, $Indicators)
    $Set['Rows']++
    $new = [System.Collections.Specialized.OrderedDictionary]::new([System.StringComparer]::Ordinal) # the matches by indicator
    $noFolder = [System.Collections.Generic.HashSet[string]]::new()
    foreach ($reading in (Get-RunBoxReading -Record $Record)) {
        $Set['Commands']++
        $found = Find-ClauseMatch -Store $Set['Store'] -RecordKind $reading['Form'] -Fields $reading['Fields']
        foreach ($entry in $found['Undecided']) { $null = $Set['NotSettled'].Add($entry['Owner']) }
        $noFolder.UnionWith((Get-SignWithoutFolder -Undecided $found['Undecided']))
        if ($found['Matched'].Count -eq 0) { continue }
        if (-not $reading['IsDated']) { Add-RowCaveat -Row $Row -Caveat ($RunBoxSignCaveat + ': ' + $reading['Command']) }
        # On a key that dates none, the descriptor names no command to tell it from.
        $ofAnother = ''
        if (-not $reading['IsDated'] -and $Record['Fields'].ContainsKey('Command')) { $ofAnother = ' (by another command)' }
        foreach ($name in $found['Matched']) {
            if ($new.Contains($name)) { continue }
            if (-not $Set['Matches'].ContainsKey($name + $ofAnother)) {
                $indicator = $Indicators[$name][0]
                $isOfStart = -not $Set['OfCommand'].Contains($name)
                $title = $indicator['Title'] + $ofAnother
                if ($isOfStart) { $title += ' (if it started)' }
                $behaviour = $indicator['Behaviour']
                if ($behaviour -cne '') { $behaviour += $ofAnother }
                $Set['Matches'][$name + $ofAnother] = New-Match -Name $title -Indicator $name -Behaviour $behaviour -Criticality $indicator['Criticality'] -OfLaunch $isOfStart
            }
            $new[$name] = $Set['Matches'][$name + $ofAnother]
        }
    }
    if ($new.Count -gt 0) { $Row['Matches'] = [object[]]($Row['Matches'] + @($new.Values)) }
    $noFolder.ExceptWith([string[]]@($new.Keys))
    return ,[string[]]@($noFolder)
}
