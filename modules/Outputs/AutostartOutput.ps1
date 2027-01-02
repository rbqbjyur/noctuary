# SPDX-License-Identifier: 0BSD
# Copyright (C) 2026 by outis
#
# Functions of noctuary, read by noctuary.ps1; not a script to run.

# The columns of the autostart entries output and of its noise file (ADR 0011).
$AutostartColumns = @('Name', 'Command', 'Criticality', 'Indicator match', 'Techniques', 'Host', 'Account', 'Place', 'Starts at', 'Switched off', 'Key last written (UTC)', 'File created (UTC)', 'Caveats', 'Source')
$AutostartNoiseColumns = $AutostartColumns[0..($AutostartColumns.Count - 2)] + @('Noise rule', 'Source')

function Get-AutostartTechnique {
    # What an entry would be if its program is hostile, '<ID> <name>': its place's
    # technique, where an indicator of medium or higher matches it; '' else. A case
    # indicator says nothing of that. Pure.
    param([hashtable]$Entry)
    $id = $Entry['Place']['Technique']
    if ($id -ceq '' -or @($Entry['Matches'] | Where-Object { $_['Indicator'] -cne '' -and $_['Criticality'] -cin '1 critical', '2 high', '3 medium' }).Count -eq 0) { return '' }
    return $id + ' ' + @($AutostartTechniques | Where-Object { $_['Technique'] -ceq $id })[0]['Name']
}

function Get-AutostartPart {
    # One autostart entry (New-AutostartEntry's) as Write-RowOutput takes it:
    # @{ Cells; Exact }, as Get-FilePart gives them. Its account is the one whose
    # registry or folder holds it, which is not said to have set it. -NameOfSid:
    # $Run.NameOfSid; -RowSources: src\RowSources.cs's. Pure.
    param([hashtable]$Entry, [string]$HostName, $NameOfSid, $RowSources)
    $user = $Entry['User']
    $account = 'not determined (the machine''s, for no one user)'
    if ($null -ne $user) {
        $account = $user['Folder']
        if ($account -eq 'Default') { $account = 'Default profile' }
        elseif ([string]::Equals($account, $Entry['File']['InputPath'], [StringComparison]::Ordinal)) { $account = 'not determined (a loose file shows no user)' }
        elseif ($null -ne $NameOfSid -and $user['Sid'].Length -gt 0) {
            # The last name it had: an entry says how things were at the end.
            $name = $NameOfSid.Find($user['Sid'], -1)
            if ($null -ne $name) { $account = $name }
        }
    }
    $level = '6 not stated'
    if ($Entry['Matches'].Count -gt 0) { $level = $Entry['Matches'][0]['Criticality'] }
    $records = @(
        # A file that no tool read is its own source.
        if ($Entry['Place']['Hive'] -ceq 'folder' -and @($Entry['Records'] | Where-Object { [object]::ReferenceEquals($_['File'], $Entry['File']) }).Count -eq 0) { New-KeptRecord -Id -1 -Kinds $NoStrings -File $Entry['File'] }
        foreach ($record in $Entry['Records']) {
            $sourceKey = ''
            if ($record['Tool'] -ceq 'RECmd') { $sourceKey = $record['Values']['Category'] }
            New-KeptRecord -Id -1 -Kinds $NoStrings -File $record['File'] -SourceKey $sourceKey -OutputFile $record['OutputFile'] -Line $record['Line']
        })
    $matched = [string[]]@(foreach ($one in $Entry['Matches']) { $one['Name'] })
    $technique = Get-AutostartTechnique -Entry $Entry
    $techniques = [string[]]@(if ($technique -cne '') { $technique })
    $sources = $RowSources.EntriesOf((New-Row -Actions $NoStrings -Records $records -Traces $NoObjects))
    $given = @($Entry['Name'], $Entry['Command'], $level, $matched, $techniques, [string[]]@($HostName), [string[]]@($account), $Entry['PlaceText'], $Entry['StartsAt'], $Entry['SwitchedOff'],
        $Entry['KeyWritten'], $Entry['FileCreated'], $Entry['Caveats'].ToArray(), $sources)
    $cells = [string[]]::new($given.Count)
    $exact = [System.Collections.Specialized.OrderedDictionary]::new([System.StringComparer]::Ordinal)
    for ($i = 0; $i -lt $cells.Length; $i++) {
        $exact[$AutostartColumns[$i]] = $given[$i]
        $cells[$i] = ConvertTo-CellText -Text ($given[$i] -join '; ') -KeepLineBreaks $false
    }
    $exact['Records'] = [object[]]@(foreach ($record in $records) { if ($record['OutputFile'] -cne '') { Get-RecordLocator -Record $record -CrossReferenced $false } })
    return @{ Cells = $cells; Exact = $exact }
}

function Invoke-AutostartOutput {
    # The step 'writing the autostart entries output': the entries that no clean
    # install has, those with a match first, by their level, then by place, account
    # and name, to <host>_autostart in the run folder, and the others to
    # <host>_autostart-noise, in each form asked for. What came of every value and
    # file read is in the run log; any that does not add up fails Processing.
    param([hashtable]$Run)
    $files = Get-RowOutputFile -Run $Run -Output 'autostart' -NoiseOutput 'autostart-noise' -Columns $AutostartColumns -NoiseColumns $AutostartNoiseColumns -Forms 'csv', 'ods-part', 'jsonl'
    $examined = [string]$Run.HostFacts['Name']
    if ($examined -ceq '') { $examined = 'not determined (' + $Run.HostFacts['NameReason'] + ')' }
    # Not @($Run.FilesToRead): that fails on a list made by New-Object.
    $allFiles = @(foreach ($file in $Run.FilesToRead) { $file }) + @(foreach ($file in $Run.StartupFiles) { $file })
    $rowSources = $CompiledHelperTypes['RowSources']::new((Get-FileNameCount -Files $allFiles))
    $lines = [object[]]@($Run.AutostartEntries)
    $keys = [string[]]@(foreach ($entry in $lines) {
            $level = '9'
            if ($entry['Matches'].Count -gt 0) { $level = $entry['Matches'][0]['Criticality'] }
            $folder = ''
            if ($null -ne $entry['User']) { $folder = $entry['User']['Folder'].ToUpperInvariant() }
            $level, ([Array]::IndexOf($AutostartPlaces, $entry['Place'])).ToString('d3', [cultureinfo]::InvariantCulture), $entry['File']['Installation'], $folder, $entry['Name'].ToUpperInvariant(), $entry['PlaceText'], $entry['Command'] -join [char]0
        })
    [Array]::Sort([Array]$keys, [Array]$lines, [System.Collections.IComparer][System.StringComparer]::Ordinal)
    Write-RowOutput -Rows $lines -Files $files -ToParts {
        param($row)
        Get-AutostartPart -Entry $row -HostName $examined -NameOfSid $Run.NameOfSid -RowSources $rowSources
    }

    $counts = $Run.AutostartCounts
    $ofFiles = @($lines | Where-Object { $_['Place']['Hive'] -ceq 'folder' }).Count
    $ofValues = $lines.Count - $ofFiles
    $kept = @($lines | Where-Object { $_['DroppedBy'] -ceq '' })
    $said = @(foreach ($file in $files) { $file['Name'] })
    $said += 'entries: {0}, with a match: {1}, in the noise file: {2}' -f (Format-Count $kept.Count), (Format-Count @($kept | Where-Object { $_['Matches'].Count -gt 0 }).Count), (Format-Count ($lines.Count - $kept.Count))
    $said += 'values read: {0}' -f (Format-Count $counts['Read'])
    if ($ofValues -gt 0) { $said += '  on a line: {0}' -f (Format-Count $ofValues) }
    if ($counts['State'] -gt 0) { $said += '  a switch, a version or the like of an entry: {0}' -f (Format-Count $counts['State']) }
    if ($counts['NoCommand'] -gt 0) { $said += '  with no command: {0}' -f (Format-Count $counts['NoCommand']) }
    if ($counts['Idle'] -gt 0) { $said += '  of RegBack or a service account, whose entries start nothing: {0}' -f (Format-Count $counts['Idle']) }
    $said += 'files of Startup folders: {0}' -f (Format-Count $counts['FilesRead'])
    if ($counts['FilesIdle'] -gt 0) { $said += '  of a service account: {0}' -f (Format-Count $counts['FilesIdle']) }
    $problems = @(
        $accounted = $ofValues + $counts['State'] + $counts['NoCommand'] + $counts['Idle']
        if ($accounted -ne $counts['Read']) {
            'values read for the autostart entries output: {0}, on a line of it or left out for a known reason: {1}' -f (Format-Count $counts['Read']), (Format-Count $accounted)
        }
        $accounted = $ofFiles + $counts['FilesIdle']
        if ($accounted -ne $counts['FilesRead']) {
            'files of Startup folders: {0}, on a line of the autostart entries output or left out for a known reason: {1}' -f (Format-Count $counts['FilesRead']), (Format-Count $accounted)
        }
    )
    foreach ($problem in $problems) {
        $said += 'FAIL: ' + $problem
        $Run.ProcessingProblems = @($Run.ProcessingProblems) + $problem
        $Run.ProcessingStatus = 'FAIL'
    }
    Add-RunLogField -Run $Run -Label 'Autostart entries output' -Value ($said -join "`n")
}
