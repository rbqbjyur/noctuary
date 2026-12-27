# SPDX-License-Identifier: 0BSD
# Copyright (C) 2026 by outis
#
# Functions of noctuary, read by noctuary.ps1; not a script to run.

# The signs of a process's creation that the new process's path alone can meet,
# put to the path a Prefetch run, a BAM value, a UserAssist value or a
# RecentApps entry gives (ADR 0008; the knowledge base at c9a9dd6f, inferred).
# Such a record often names the volume by a number or an ID, or the program by
# its name alone. A sign is then a match only where every path the value can
# stand for meets it, and the volume as written is never tested: it would pass
# every test that a path is not below C:\Windows.

function Select-PathTest {
    # The clauses of a way with the tests of the new process's path alone, or
    # $null where a clause has none: a record without the other values can
    # never meet it. Pure.
    param([object[]]$Clauses)
    $selected = [System.Collections.Generic.List[object]]::new()
    foreach ($clause in $Clauses) {
        $tests = [object[]]@(foreach ($test in $clause) { if ($test['Field'] -ceq 'Image') { $test } })
        if ($tests.Count -eq 0) { return $null }
        $selected.Add($tests)
    }
    if ($selected.Count -eq 0) { return $null }
    return ,$selected.ToArray()
}

function ConvertTo-NameTest {
    # A test of a path as one of '\' and the program's name, which holds only
    # where the test holds whatever folder the name is in; nothing where none
    # can say so. -Cut: the name is of 29 characters, where Prefetch cuts one,
    # so it may be the start of a longer one. Pure.
    param([hashtable]$Test, [switch]$Cut)
    if ($Test['Test'] -ceq 'contains' -or $Test['Test'] -ceq 'contains-all') { return $Test }
    if ($Test['Test'] -ceq 'ends-with') { if ($Cut) { return } else { return $Test } }
    if ($Test['Test'] -cne 'not-ends-with' -and $Test['Test'] -cne 'not-equals') { return }
    # Not that path where the name is another than the path's last part.
    $values = [System.Collections.Generic.List[string]]::new()
    foreach ($value in $Test['Values']) {
        $from = $value.LastIndexOf('\')
        if ($from -lt 0) {
            if ($Cut) { return }
            $values.Add($value)
            continue
        }
        $name = $value.Substring($from + 1)
        if (-not $Cut) { $values.Add('\' + $name) }
        elseif ($name.Length -ge 29) { $values.Add('\' + $name.Substring(0, 29)) }
    }
    $converted = $Test.Clone()
    $converted['Test'] = 'not-ends-with'
    $converted['Values'] = $values.ToArray()
    return $converted
}

function New-PathSignSet {
    # The signs of -Ways (Get-IndicatorWay's) as Find-PathSign puts them to a
    # value: @{ Store; Letters; WindowsFolder; Remembered; Signs; NotLookedAt;
    # InPart }.
    # Store: their ways by what the value gives, 'path', 'name' or 'cut name';
    # Letters: the drive letters that an open one is tried as, those the tests
    # or the Windows folder name and one that none does, since all others give
    # what that one gives; Signs: how many are asked; NotLookedAt: how many of
    # a process's creation are not, as they test other values too; InPart: how
    # many of those asked have a way or a test that is not.
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '',
        Justification = 'Makes objects in memory; changes nothing outside them.')]
    param($Ways, [hashtable]$Reading)
    $selected = [System.Collections.Generic.List[object]]::new()
    $asked = [System.Collections.Generic.HashSet[string]]::new()
    $inPart = [System.Collections.Generic.HashSet[string]]::new() # with a way or a test left out
    $ofCreation = [System.Collections.Generic.HashSet[string]]::new()
    $named = [System.Collections.Generic.SortedSet[char]]::new()
    if ($Reading['SystemRoot']) { $null = $named.Add([char]::ToUpperInvariant($Reading['SystemRoot'][0])) }
    foreach ($way in $Ways) {
        if ($way['Kinds'] -cnotcontains 'Sysmon 1' -and $way['Kinds'] -cnotcontains 'Security 4688') { continue }
        $null = $ofCreation.Add($way['Owner'])
        $clauses = Select-PathTest -Clauses $way['Clauses']
        $isWhole = $null -ne $clauses
        for ($i = 0; $isWhole -and $i -lt $clauses.Count; $i++) { $isWhole = @($clauses[$i]).Count -eq @($way['Clauses'][$i]).Count }
        if (-not $isWhole) { $null = $inPart.Add($way['Owner']) }
        if ($null -eq $clauses) { continue }
        $null = $asked.Add($way['Owner'])
        $selected.Add(@{ Owner = $way['Owner']; Kinds = @('path'); Clauses = $clauses; LeftOut = 'unknown' })
        foreach ($clause in $clauses) {
            foreach ($test in $clause) {
                foreach ($letter in [regex]::Matches(($test['Values'] -join "`n"), '[A-Za-z](?=:)')) { $null = $named.Add([char]::ToUpperInvariant($letter.Value[0])) }
            }
        }
        foreach ($kind in 'name', 'cut name') {
            $converted = [System.Collections.Generic.List[object]]::new()
            foreach ($clause in $clauses) {
                $tests = [object[]]@(foreach ($test in $clause) { ConvertTo-NameTest -Test $test -Cut:($kind -ceq 'cut name') })
                if ($tests.Count -gt 0) { $converted.Add($tests) }
            }
            if ($converted.Count -eq $clauses.Count) { $selected.Add(@{ Owner = $way['Owner']; Kinds = @($kind); Clauses = $converted.ToArray(); LeftOut = 'unknown' }) }
        }
    }
    $inPart.IntersectWith($asked)
    foreach ($letter in [char[]]'QRSTUVWXYZABCDEFGHIJKLMNOP') { if ($named.Add($letter)) { break } }
    return @{
        Store         = New-ClauseStore -Ways $selected -RecordKinds ([System.Collections.Generic.HashSet[string]]::new([string[]]@('path', 'name', 'cut name'))) -Reading $Reading
        Letters       = [char[]]@($named)
        WindowsFolder = [string]$Reading['SystemRoot']
        Remembered    = [System.Collections.Generic.Dictionary[string, object]]::new() # Find-PathSign's results by value
        Signs         = $asked.Count
        NotLookedAt   = $ofCreation.Count - $asked.Count
        InPart        = $inPart.Count
    }
}

function Get-RecordProgram {
    # The program a record of one of the five kinds names, as text: its path as
    # the record writes it, or, of a Prefetch file with no one path, its name;
    # '' where it names none, as an app's ID or an app package. Pure.
    param([hashtable]$Record)
    foreach ($kind in 'Prefetch run', 'BAM value', 'UserAssist value', 'RecentApps entry', 'SRUM use in a period') {
        if ($Record['Kinds'] -cnotcontains $kind) { continue }
        $program = ''
        foreach ($field in $ProgramPathFields[$kind]) {
            if ($Record['Fields'].ContainsKey($field)) { $program = [string]$Record['Fields'][$field]; break }
        }
        if ($kind -ceq 'Prefetch run') {
            if ($program.Length -eq 0) { $program = [string]$Record['Fields']['ExecutableName'] }
            return $program
        }
        if (-not $program.Contains('\')) { return '' }
        if ($kind -cne 'BAM value' -and $kind -cne 'SRUM use in a period' -and -not (Test-ProgramName -Name $program)) { return '' }
        return $program
    }
    return ''
}

function Find-PathSign {
    # The signs that a program (Get-RecordProgram's, not '') meets: @{ Matched;
    # NotSettled; NameAlone }. Matched: string[], the indicators' keys.
    # NotSettled: string[], those that some of the paths it can stand for
    # would meet, or that need the Windows folder, which is not known; none
    # for a name alone, of which NameAlone says so. A path with none of the
    # volumes of Split-ProgramPath in front, as on a share, gives its name
    # alone. -Set: New-PathSignSet's. Never change what it gives.
    param([string]$Program, [hashtable]$Set)
    if ($Set['Remembered'].ContainsKey($Program)) { return $Set['Remembered'][$Program] }
    $kind = 'path'
    $split = Split-ProgramPath -Value $Program -WindowsFolder $Set['WindowsFolder']
    if ($null -eq $split) {
        # Of the five, Prefetch alone gives a name with no backslash.
        $name = $Program.Substring($Program.LastIndexOf('\') + 1)
        $kind = 'name'
        if ($name.Length -ge 29 -and $name.Length -eq $Program.Length) { $kind = 'cut name' }
        $values = @('\' + $name)
    } elseif ($split['Form'] -ceq 'drive') {
        $values = @($split['Volume'] + $split['Path'])
    } else {
        $values = @(foreach ($letter in $Set['Letters']) { [string]$letter + ':' + $split['Path'] })
    }

    $matched = $null
    $some = [System.Collections.Generic.HashSet[string]]::new()
    foreach ($value in $values) {
        $fields = [System.Collections.Generic.Dictionary[string, object]]::new()
        $fields['Image'] = $value
        $found = Find-ClauseMatch -Store $Set['Store'] -RecordKind $kind -Fields $fields
        $some.UnionWith([string[]]@($found['Matched']))
        foreach ($entry in $found['Undecided']) { $null = $some.Add($entry['Owner']) }
        if ($null -eq $matched) { $matched = [string[]]@($found['Matched']) }
        else { $matched = [string[]]@(foreach ($name in $matched) { if ([Array]::IndexOf($found['Matched'], $name) -ge 0) { $name } }) }
    }
    $some.ExceptWith($matched)
    $result = @{ Matched = $matched; NotSettled = [string[]]@($some); NameAlone = $kind -cne 'path' }
    $Set['Remembered'][$Program] = $result
    return $result
}

function Get-RowPathSign {
    # What the records of a row of the five kinds give of the signs, or $null
    # where it has none or holds an event of the start, whose path answers:
    # @{ Matched; NotSettled; NameAlone; OfLaunch }. Matched: string[], each
    # once, met by any of them; NotSettled: those none of them meets and one
    # leaves open; NameAlone: none gives a folder; OfLaunch: the row has
    # launches asked for alone, so nothing shows that the program started.
    param([hashtable]$Row, [hashtable]$Set)
    $results = [System.Collections.Generic.List[object]]::new()
    $ofLaunch = $true
    foreach ($record in $Row['Records']) {
        $kinds = $record['Kinds']
        if ($kinds -ccontains 'Sysmon 1' -or $kinds -ccontains 'Security 4688') { return $null }
        if ($record['EventId'] -ne -1) { continue }
        if ($kinds -ccontains 'Prefetch run' -or $kinds -ccontains 'BAM value' -or $kinds -ccontains 'SRUM use in a period') { $ofLaunch = $false }
        $program = Get-RecordProgram -Record $record
        if ($program.Length -gt 0) { $results.Add((Find-PathSign -Program $program -Set $Set)) }
    }
    if ($results.Count -eq 0) { return $null }
    $matched = [System.Collections.Generic.List[string]]::new()
    $notSettled = [System.Collections.Generic.HashSet[string]]::new()
    $nameAlone = $true
    foreach ($result in $results) {
        foreach ($name in $result['Matched']) { if (-not $matched.Contains($name)) { $matched.Add($name) } }
        $notSettled.UnionWith([string[]]$result['NotSettled'])
        if (-not $result['NameAlone']) { $nameAlone = $false }
    }
    $notSettled.ExceptWith($matched)
    return @{ Matched = $matched.ToArray(); NotSettled = $notSettled; NameAlone = $nameAlone; OfLaunch = $ofLaunch }
}

function Get-PathSignLogText {
    # run.log's lines on these signs, @() where no row was put to them: said
    # once a run, since what is not settled is mostly Windows' own programs.
    # -Counts: @{ Rows; RowsNotSettled; NameAlone; NotSettled }. Pure.
    param([hashtable]$Counts, [hashtable]$Set)
    if ($Counts['Rows'] -eq 0) { return }
    'signs of a start''s path alone: {0}, put to Prefetch, BAM, SRUM uses and launches on {1}' -f (Format-Count $Set['Signs']), (Format-RowCount $Counts['Rows'])
    'not settled there, drive letter or Windows folder not known: {0}, on {1}' -f (Format-Count $Counts['NotSettled'].Count), (Format-RowCount $Counts['RowsNotSettled'])
    if ($Counts['NameAlone'] -gt 0) { 'rows with a name and no folder, no sign of a folder told: {0}' -f (Format-Count $Counts['NameAlone']) }
    'not looked at there, other values tested too: {0}, and {1} in part' -f (Format-Count $Set['NotLookedAt']), (Format-Count $Set['InPart'])
}
