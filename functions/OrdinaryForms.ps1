# SPDX-License-Identifier: 0BSD
# Copyright (C) 2026 by outis
#
# Functions of noctuary, read by noctuary.ps1; not a script to run.

# The known normal cases of a sign ($KnownNormalCases): one that Clears is a
# known ordinary form, and takes the sign it names off a row that holds it
# (ADR 0008): a program by its whole path, or an act by its record's own
# values. Every other match of the row stands. What cannot be told takes
# nothing off.

function Test-ProvedPath {
    # Whether the path a record gives (Get-RecordProgram) is the program's: a
    # Prefetch file's only where the file's hash proves it. Pure.
    param([hashtable]$Record)
    if ($Record['Kinds'] -cnotcontains 'Prefetch run') { return $true }
    return [string]::Equals($Record['Fields']['PathValidated'], 'True', [StringComparison]::Ordinal)
}

function Get-WindowsVolume {
    # What the records of Prefetch and BAM call the volume of the Windows
    # folder: a HashSet[string] of at most one name of each form, a device's
    # and an ID, that a program in that folder is on. None at all where, by
    # either form, programs in a folder of that path are on two volumes, or with
    # no Windows folder known. A path not proved (Test-ProvedPath) shows no
    # volume.
    # -RecordsByKind: $Run's.
    param($RecordsByKind, [string]$WindowsFolder)
    $volumes = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::OrdinalIgnoreCase)
    if ($WindowsFolder -ceq '') { return ,$volumes }
    $folder = $WindowsFolder.Substring(2).TrimEnd('\') + '\' # after the drive letter
    foreach ($form in 'device', 'id') {
        $found = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::OrdinalIgnoreCase)
        foreach ($kind in 'Prefetch run', 'BAM value') {
            if (-not $RecordsByKind.ContainsKey($kind)) { continue }
            foreach ($record in $RecordsByKind[$kind]) {
                if (-not (Test-ProvedPath -Record $record)) { continue }
                $split = Split-ProgramPath -Value (Get-RecordProgram -Record $record) -WindowsFolder $WindowsFolder
                if ($null -eq $split -or $split['Form'] -cne $form) { continue }
                if ($split['Path'].StartsWith($folder, [StringComparison]::OrdinalIgnoreCase)) { $null = $found.Add($split['Volume']) }
            }
        }
        if ($found.Count -gt 1) { $volumes.Clear(); break }
        $volumes.UnionWith($found)
    }
    return ,$volumes
}

function New-OrdinaryFormSet {
    # The rows of -Cases that clear, ready for Get-ClearedSign: @{ BySign;
    # Paths; Drive; Volumes }. BySign: them by Indicator; Paths: those of the
    # path of a process's start alone, as Find-PathSign puts them to a value,
    # each under 'Indicator<line feed>Form'; Drive: the Windows folder's drive
    # ('C:'), '' where not known; Volumes: Get-WindowsVolume's.
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '',
        Justification = 'Makes objects in memory; changes nothing outside them.')]
    param([object[]]$Cases, $RecordsByKind, [hashtable]$Reading)
    $clearing = [object[]]@(foreach ($case in $Cases) { if ($case['Clears']) { $case } })
    $set = @{ BySign = Group-TableRow -Rows $clearing -Field 'Indicator'; Paths = $null; Drive = ''; Volumes = $null }
    if ($clearing.Count -eq 0) { return $set }
    $ways = [System.Collections.Generic.List[object]]::new()
    foreach ($case in $clearing) {
        $ofPath = $case['Clauses'].Count -gt 0
        foreach ($clause in $case['Clauses']) { foreach ($test in $clause) { if ($test['Field'] -cne 'Image') { $ofPath = $false } } }
        if ($ofPath) { $ways.Add(@{ Owner = $case['Indicator'] + "`n" + $case['Form']; Kinds = $case['Kinds']; Clauses = $case['Clauses'] }) }
    }
    $set['Paths'] = New-PathSignSet -Ways $ways -Reading $Reading
    $windowsFolder = [string]$Reading['SystemRoot']
    if ($windowsFolder -cne '') { $set['Drive'] = $windowsFolder.Substring(0, 2) }
    $set['Volumes'] = Get-WindowsVolume -RecordsByKind $RecordsByKind -WindowsFolder $windowsFolder
    return $set
}

function Test-KnownCase {
    # Whether the row holds the case, a row of $KnownNormalCases, on its
    # events: it has a record of one of the case's Kinds and every such record
    # passes its Clauses. A test that cannot be told, as on a command line not
    # recorded, is not passed. Pure.
    param([hashtable]$Row, [hashtable]$Case, [hashtable]$Reading)
    foreach ($kind in $Case['Kinds']) {
        $clauses = [object[]]@(foreach ($clause in $Case['Clauses']) {
            , [object[]]@(foreach ($test in $clause) { New-ReadyTest -Test $test -RecordKind $kind -Reading $Reading })
        })
        $results = @(foreach ($record in $Row['Records']) {
            if ($record['Kinds'] -ccontains $kind) { (Get-ClauseResult -Clauses $clauses -Fields $record['Fields'] -LeftOut 'unknown')['Result'] }
        })
        if ($results.Count -gt 0 -and @($results -ne 1).Count -eq 0) { return $true }
    }
    return $false
}

function Test-PathCase {
    # Whether every record of the row that names a program by Prefetch, BAM or
    # a launch holds the case on its path, and there is one. A volume that is
    # the Windows folder's is read as its drive, any other has no letter. A
    # path not proved (Test-ProvedPath) holds none. -Set: New-OrdinaryFormSet's.
    param([hashtable]$Row, [hashtable]$Case, [hashtable]$Set)
    $held = $false
    foreach ($record in $Row['Records']) {
        if ($record['EventId'] -ne -1) { continue }
        $program = Get-RecordProgram -Record $record
        if ($program -ceq '') { continue }
        if (-not (Test-ProvedPath -Record $record)) { return $false }
        $split = Split-ProgramPath -Value $program -WindowsFolder $Set['Paths']['WindowsFolder']
        if ($null -ne $split -and $Set['Volumes'].Contains($split['Volume'])) { $program = $Set['Drive'] + $split['Path'] }
        if ((Find-PathSign -Program $program -Set $Set['Paths'])['Matched'] -cnotcontains ($Case['Indicator'] + "`n" + $Case['Form'])) { return $false }
        $held = $true
    }
    return $held
}

function Get-ClearedSign {
    # Those of the row's matches that a known ordinary form takes off it:
    # object[] of the cases, one a sign, the first that holds. -OfPath: the
    # matches are of the path Prefetch, BAM or a launch gives
    # (Get-RowPathSign), not of events. -Set: New-OrdinaryFormSet's.
    param([hashtable]$Row, [hashtable]$Set, [hashtable]$Reading, [bool]$OfPath)
    return ,[object[]]@(foreach ($name in @(foreach ($match in $Row['Matches']) { $match['Indicator'] })) {
            if (-not $Set['BySign'].ContainsKey($name)) { continue }
            foreach ($case in $Set['BySign'][$name]) {
                if ($OfPath) { $holds = Test-PathCase -Row $Row -Case $case -Set $Set }
                else { $holds = Test-KnownCase -Row $Row -Case $case -Reading $Reading }
                if ($holds) { $case; break }
            }
        })
}

function Add-ClearedSign {
    # Counts a row for each of -Cases in -ClearedSigns ($Run's).
    param([System.Collections.Generic.List[object]]$ClearedSigns, [object[]]$Cases)
    foreach ($case in $Cases) {
        $entry = $null
        foreach ($counted in $ClearedSigns) {
            if ($counted['Indicator'] -ceq $case['Indicator'] -and $counted['Form'] -ceq $case['Form']) { $entry = $counted }
        }
        if ($null -eq $entry) {
            $entry = @{ Indicator = $case['Indicator']; Form = $case['Form']; Grade = $case['Grade']; RestsOn = $case['RestsOn']; Rows = 0 }
            $ClearedSigns.Add($entry)
        }
        $entry['Rows']++
    }
}
