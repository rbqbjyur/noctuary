# SPDX-License-Identifier: 0BSD
# Copyright (C) 2026 by outis
#
# Functions of noctuary, read by noctuary.ps1; not a script to run.

# The files of one installation folder that Windows recorded in Amcache in one
# pass, told as one row: their entries' times are tied to no run (Programs.ps1,
# Set-CrowdedEntry), so a row each says no more and hides the rows among them.

# The folders whose files are told so, each with those below the next folder in
# it.
#   HostFact - the host fact that holds the folder
#   Usual    - its path after the drive where that fact is not known, on any
#              drive, as the indicators take it (src\ClauseEvaluator.cs)
#   Not      - the next folder whose files each keep a row, '' for none: the
#              Windows folder's Temp is no installation folder
$InstallationFolders = @(
    @{ HostFact = 'SystemRoot'; Usual = '\Windows'; Not = 'Temp' }
    @{ HostFact = 'ProgramFiles'; Usual = '\Program Files'; Not = '' }
    @{ HostFact = 'ProgramFilesX86'; Usual = '\Program Files (x86)'; Not = '' }
)

function Get-InstallationFolder {
    # The folder of -Path that is next below one of $InstallationFolders,
    # 'c:\program files\contoso', as the path writes it; '' for a path in none,
    # for a file straight in one of them and for one below its Not. Pure.
    param([string]$Path, [hashtable]$HostFacts)
    foreach ($folder in $InstallationFolders) {
        $start = [string]$HostFacts[$folder['HostFact']]
        if ($start -ceq '' -and $Path -match '\A[A-Z]:\\') { $start = $Path.Substring(0, 2) + $folder['Usual'] }
        if ($start -ceq '' -or -not $Path.StartsWith($start + '\', [StringComparison]::OrdinalIgnoreCase)) { continue }
        $end = $Path.IndexOf('\', $start.Length + 1)
        if ($end -lt 0) { continue }
        $next = $Path.Substring($start.Length + 1, $end - $start.Length - 1)
        if (-not [string]::Equals($next, $folder['Not'], [StringComparison]::OrdinalIgnoreCase)) { return $Path.Substring(0, $end) }
    }
    return ''
}

function New-RecordedFileRow {
    # The one row of several entries of one pass and -Folder: the first's, with
    # every one's record and caveats. What its Descriptor and Details say is of
    # them all: FilesTogether, a record that holds the folder, the number of
    # files and their paths (Get-ShownRow), a file with two entries once.
    # -Entries: in the order of their times. Their own rows are left as they are.
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '',
        Justification = 'Makes an object in memory; changes nothing outside it.')]
    param([object[]]$Entries, [string]$Folder)
    $row = $Entries[0]['Row'].Clone()
    $row['Records'] = [object[]]@(foreach ($entry in $Entries) { $entry['Row']['Records'][0] })
    $row['Traces'] = [object[]]@(foreach ($entry in $Entries) { $entry['Row']['Traces'][0] })

    $met = [System.Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
    $paths = @(foreach ($entry in $Entries) { if ($met.Add($entry['Text'])) { $entry['Text'] } })
    $fields = [System.Collections.Generic.Dictionary[string, object]]::new()
    $fields['Folder'] = $Folder
    $fields['Files'] = Format-Count $paths.Count
    $fields['FilePaths'] = $paths -join "`r`n"
    $first = $row['Records'][0]
    $row['FilesTogether'] = New-KeptRecord -Id -1 -Kinds $first['Kinds'] -Fields $fields -Time $first['Time'] -TimeText $first['TimeText'] -TimeField $first['TimeField'] `
        -TimeLabel $first['TimeLabel'] -File $first['File'] -SourceKey $first['SourceKey'] -OutputFile $first['OutputFile'] -Line $first['Line']

    # What a caveat says of one file is said of them all; the text in brackets
    # is left out where the overview counts it (Get-RowCount).
    $last = $Entries[$Entries.Count - 1]['Row']
    $namedAlone = @($Entries | Where-Object { $_['NamedAlone'] } | ForEach-Object { Get-ProgramFileName -Text $_['Text'] } | Select-Object -Unique) -join ', '
    $ofOneFile = @{
        ([string]$first['Caveat']) = 'no run shown: each file was there at some time up to the last entry''s (' + (ConvertTo-TimeText -Time $last['Time'] -KnownUtc $last['TimeKnownUtc']) + ')'
        $NamedAloneCaveat = 'another record gives a program of this file name with no folder: it can be the one on this row (' + $namedAlone + ')'
    }
    $row['Caveats'] = [string[]]@()
    foreach ($entry in $Entries) {
        foreach ($caveat in $entry['Row']['Caveats']) {
            if ($ofOneFile.ContainsKey($caveat)) { $caveat = $ofOneFile[$caveat] }
            Add-RowCaveat -Row $row -Caveat $caveat
        }
    }
    return $row
}

function Invoke-RecordedFileFold {
    # The step 'folding the files recorded in Amcache', once every row has its
    # matches, its noise rule and its caveats: the rows of one pass
    # (Set-CrowdedEntry) and one installation folder are one row, at the place of
    # the first of them in $Run.Rows. A row with a match, one a noise rule
    # dropped, one outside the date window, one of a file elsewhere and those of
    # one file alone stay as they are. The run log says how many entries are on
    # how many rows.
    param([hashtable]$Run)
    $groups = [System.Collections.Specialized.OrderedDictionary]::new([System.StringComparer]::OrdinalIgnoreCase)
    foreach ($entry in $Run.ProgramEntries) {
        $row = $entry['Row']
        if ($null -eq $row -or $entry['Pass'] -eq 0 -or $row['Placement'] -ceq 'Outside' -or $row['Matches'].Count -gt 0 -or $row['DroppedBy'] -cne '') { continue }
        $folder = Get-InstallationFolder -Path $entry['Text'] -HostFacts $Run.HostFacts
        if ($folder -ceq '') { continue }
        $key = '{0}|{1}' -f $entry['Pass'], $folder
        if (-not $groups.Contains($key)) { $groups[$key] = [System.Collections.Generic.List[object]]::new() }
        $groups[$key].Add($entry)
    }

    $newRowOf = [System.Collections.Generic.Dictionary[object, object]]::new()   # an entry's row to the one of them all, $null of any but the first
    $rowCount = 0
    foreach ($group in $groups.Values) {
        if (@($group | ForEach-Object { $_['Text'].ToUpperInvariant() } | Select-Object -Unique).Count -eq 1) { continue }
        $rowCount++
        $entries = $group.ToArray()
        $keys = [string[]]@(for ($i = 0; $i -lt $entries.Length; $i++) { '{0:D19}{1:D10}' -f $entries[$i]['Time'].Ticks, $i })
        [Array]::Sort([Array]$keys, [Array]$entries, [System.Collections.IComparer][System.StringComparer]::Ordinal)
        foreach ($entry in $entries) { $newRowOf[$entry['Row']] = $null }
        $newRowOf[$entries[0]['Row']] = New-RecordedFileRow -Entries $entries -Folder (Get-InstallationFolder -Path $entries[0]['Text'] -HostFacts $Run.HostFacts)
    }
    if ($rowCount -eq 0) { return }
    $rows = [System.Collections.Generic.List[object]]::new()
    foreach ($row in $Run.Rows) {
        $new = $row
        if ($newRowOf.ContainsKey($row)) { $new = $newRowOf[$row] }
        if ($null -ne $new) { $rows.Add($new) }
    }
    $Run.Rows = $rows
    Add-RunLogField -Run $Run -Label 'Amcache folders' -Value ("entries of one pass, told by their folder: {0}`nrows: {1}" -f (Format-Count $newRowOf.Count), (Format-Count $rowCount))
}
