# SPDX-License-Identifier: 0BSD
# Copyright (C) 2026 by outis
#
# Functions of noctuary, read by noctuary.ps1; not a script to run.

# What Amcache, the ShimCache and MUICache hold of a program's file, put on
# the rows of its starts, of its running and of its launches. Each shows that
# a file of that path was there, not that it ran, nor that it is the file that
# ran: it is looked up by path alone, and Details says so. What is said of
# them here is the knowledge base's, inferred.

function Get-InstallationBound {
    # Up to when the installation of Windows.old and from when the current one
    # is known to have run: @{ HasPrevious; LastPrevious; FirstCurrent }, the
    # last time of the event logs of the one and the first of the other's, UTC,
    # by EvtxECmd's console, so whatever events are read; $null where no log
    # gives one. HasPrevious: whether the input holds a file of Windows.old's
    # (-Files: $Run.FilesToRead). Pure.
    param([object[]]$Files, $EventLogOutputs)
    $bound = @{ HasPrevious = @($Files | Where-Object { $_['Installation'] -ceq 'previous' }).Count -gt 0; LastPrevious = $null; FirstCurrent = $null }
    foreach ($output in $EventLogOutputs) {
        foreach ($fileOutput in $output['FileOutputs']) {
            if ($fileOutput['File']['Installation'] -ceq 'previous') {
                $last = ConvertFrom-ToolTimeText -Text $fileOutput['LastTimeText']
                if ($null -ne $last -and ($null -eq $bound['LastPrevious'] -or $last -gt $bound['LastPrevious'])) { $bound['LastPrevious'] = $last }
            } else {
                $first = ConvertFrom-ToolTimeText -Text $fileOutput['FirstTimeText']
                if ($null -ne $first -and ($null -eq $bound['FirstCurrent'] -or $first -lt $bound['FirstCurrent'])) { $bound['FirstCurrent'] = $first }
            }
        }
    }
    return $bound
}

function Get-RunningInstallation {
    # The installation that ran at a row's time, 'current' or 'previous'; ''
    # where -Bound (Get-InstallationBound) does not tell: between the two, where
    # they overlap, or of a time not known to be UTC. With nothing of
    # Windows.old in the input it is the current one. Pure.
    param([hashtable]$Row, [hashtable]$Bound)
    if (-not $Bound['HasPrevious']) { return 'current' }
    if ($null -eq $Row['Time'] -or -not $Row['TimeKnownUtc']) { return '' }
    $isPrevious = $null -ne $Bound['LastPrevious'] -and $Row['Time'] -le $Bound['LastPrevious']
    $isCurrent = $null -ne $Bound['FirstCurrent'] -and $Row['Time'] -ge $Bound['FirstCurrent']
    if ($isPrevious -eq $isCurrent) { return '' }
    if ($isPrevious) { return 'previous' }
    return 'current'
}

function Get-RowProgramPath {
    # The path of the program a row is of, as the first of its records with one
    # writes it ($ProgramPathFields); '' for none. Of a Prefetch run only one
    # the file's hash proves. Pure.
    param([hashtable]$Row)
    foreach ($record in $Row['Records']) {
        foreach ($kind in $record['Kinds']) {
            $path = $null
            if (-not $ProgramPathFields.ContainsKey($kind)) { continue }
            foreach ($field in $ProgramPathFields[$kind]) { if ($record['Fields'].TryGetValue($field, [ref]$path)) { break } }
            if ($path -isnot [string] -or $path.Length -eq 0) { continue }
            if ($kind -ceq 'Prefetch run' -and -not [string]::Equals($record['Fields']['PathValidated'], 'True', [StringComparison]::Ordinal)) { continue }
            return $path
        }
    }
    return ''
}

function Get-AmcacheFileValue {
    # What one file entry of Amcache's gives: @{ Path; Fields; NoHash }.
    # Fields: SHA1, only of a file whose recorded size shows that it was hashed
    # whole ($AmcacheHashedBytes); OriginalFileName, only where it is another
    # name than the file's, with or without its extension. NoHash: why a SHA-1
    # it holds is not given, 'larger' or 'size', else ''. -Values: a row of
    # AmcacheParser's, whose older tables call the size FileSize and have no
    # original name. Pure.
    param([hashtable]$Values)
    $path = [string]$Values['FullPath']
    $fields = [System.Collections.Generic.Dictionary[string, object]]::new()
    $noHash = ''
    if (([string]$Values['SHA1']).Length -gt 0) {
        $sizeText = [string]$Values['Size']
        if ($Values.ContainsKey('FileSize')) { $sizeText = [string]$Values['FileSize'] }
        $size = [long]0
        # A size of 0 can stand for one that was not read.
        if (-not [long]::TryParse($sizeText, [Globalization.NumberStyles]::None, [Globalization.CultureInfo]::InvariantCulture, [ref]$size) -or $size -eq 0) { $noHash = 'size' }
        elseif ($size -gt $AmcacheHashedBytes) { $noHash = 'larger' }
        else { $fields['SHA1'] = [string]$Values['SHA1'] }
    }
    $original = [string]$Values['OriginalFileName']
    $name = $path.Substring($path.LastIndexOf('\') + 1)
    $stem = $name
    if ($name.LastIndexOf('.') -gt 0) { $stem = $name.Substring(0, $name.LastIndexOf('.')) }
    if ($original.Length -gt 0 -and -not [string]::Equals($original, $name, [StringComparison]::OrdinalIgnoreCase) -and
        -not [string]::Equals($original, $stem, [StringComparison]::OrdinalIgnoreCase)) { $fields['OriginalFileName'] = $original }
    return @{ Path = $path; Fields = $fields; NoHash = $noHash }
}

function Get-ShimCacheFileValue {
    # What one entry of the ShimCache gives, in Get-AmcacheFileValue's form:
    # the time the file was last modified, where the entry has one. -Record:
    # New-ToolRecord's of a row of AppCompatCacheParser's. Pure.
    param([hashtable]$Record)
    $fields = [System.Collections.Generic.Dictionary[string, object]]::new()
    if ($null -ne $Record['TimeUtc']) { $fields['LastModifiedTimeUTC'] = ConvertTo-TimeText -Time $Record['TimeUtc'] -KnownUtc $true }
    return @{ Path = [string]$Record['Values']['Path']; Fields = $fields; NoHash = '' }
}

function Get-MuiCacheFileValue {
    # What one value of MUICache's gives, in Get-AmcacheFileValue's form: the
    # program's friendly name or its company, by what its name ends in; on
    # Windows 7 the name is the path alone, and the data a friendly name. Pure.
    param([hashtable]$Values)
    $path = [string]$Values['ValueName']
    $field = 'FriendlyAppName'
    foreach ($ending in 'FriendlyAppName', 'ApplicationCompany') {
        if ($path.EndsWith('.' + $ending, [StringComparison]::OrdinalIgnoreCase)) { $field = $ending; $path = $path.Substring(0, $path.Length - $ending.Length - 1); break }
    }
    $fields = [System.Collections.Generic.Dictionary[string, object]]::new()
    $data = [string]$Values['ValueData']
    if ($data.Length -gt 0) { $fields[$field] = $data }
    return @{ Path = $path; Fields = $fields; NoHash = '' }
}

function Add-FileValue {
    # Puts what one record gives of a file (-Value: Get-AmcacheFileValue's
    # form) into -Index under its installation and its path after the volume,
    # where a row asks for that path (-Wanted): @{ Path; NoHash; Record }, the
    # record as New-KeptRecord's. One without a value goes in too: it shows that
    # the source has the file. -Source: a row of $FileValueSources.
    param($Index, [System.Collections.Generic.HashSet[string]]$Wanted, [hashtable]$Value, [hashtable]$ToolRecord, [hashtable]$Source, [string]$WindowsFolder)
    $compared = ConvertTo-ComparedValue -Value $Value['Path'] -Compare 'program path' -WindowsFolder $WindowsFolder
    if ($null -eq $compared -or -not $Wanted.Contains($compared)) { return }
    # No record of $Run.Records, so it has no place there.
    $record = New-KeptRecord -Id -1 -Kinds $Source['RecordKind'] -Fields $Value['Fields'] -File $ToolRecord['File'] -SourceKey $Source['SourceKey'] `
        -OutputFile $ToolRecord['OutputFile'] -Line $ToolRecord['Line']
    $key = $record['Installation'] + "`n" + $compared
    if (-not $Index.ContainsKey($key)) { $Index[$key] = [System.Collections.Generic.List[object]]::new() }
    $Index[$key].Add(@{ Path = $Value['Path']; NoHash = $Value['NoHash']; Record = $record })
}

function Get-FileValueIndex {
    # What the three sources hold of the files at the paths of -Wanted
    # (ConvertTo-ComparedValue's), by the Name of $FileValueSources: each a
    # Dictionary (Add-FileValue).
    param([hashtable]$Run, [System.Collections.Generic.HashSet[string]]$Wanted, [string]$WindowsFolder)
    $indexes = @{}
    $sourceOf = @{}
    foreach ($source in $FileValueSources) {
        $indexes[$source['Name']] = [System.Collections.Generic.Dictionary[string, object]]::new()
        $sourceOf[$source['Name']] = $source
    }
    foreach ($record in $Run.ToolRecords['AmcacheParser']) {
        Add-FileValue -Index $indexes['Amcache'] -Wanted $Wanted -Value (Get-AmcacheFileValue -Values $record['Values']) -ToolRecord $record `
            -Source $sourceOf['Amcache'] -WindowsFolder $WindowsFolder
    }
    foreach ($record in $Run.ToolRecords['AppCompatCacheParser']) {
        Add-FileValue -Index $indexes['ShimCache'] -Wanted $Wanted -Value (Get-ShimCacheFileValue -Record $record) -ToolRecord $record `
            -Source $sourceOf['ShimCache'] -WindowsFolder $WindowsFolder
    }
    foreach ($record in $Run.HiveRecords) {
        if ($null -eq $record -or $record['Values']['Category'] -cne 'MUICache') { continue }
        Add-FileValue -Index $indexes['MUICache'] -Wanted $Wanted -Value (Get-MuiCacheFileValue -Values $record['Values']) -ToolRecord $record `
            -Source $sourceOf['MUICache'] -WindowsFolder $WindowsFolder
    }
    return $indexes
}

function Get-FileValueEntry {
    # What a row of the program at -Path takes: @{ Entries; From; NoHash }.
    # Entries: CrossReferences' entries, one a record that brings a value no
    # earlier one of its source brought, so that each value stands once, however
    # many control sets, readings or users' hives hold it. From: the sources
    # that brought one. NoHash: why no SHA-1 is given, '' where one is or Amcache
    # holds none. -Indexes: Get-FileValueIndex's. Pure.
    param([string]$Path, [string]$Installation, [string]$Compared, [hashtable]$Indexes, [string]$WindowsFolder)
    $entries = [System.Collections.Generic.List[object]]::new()
    $from = [System.Collections.Generic.List[string]]::new()
    $noHash = ''
    $hasHash = $false
    $inAmcache = $false
    foreach ($source in $FileValueSources) {
        # Only where Amcache has no entry of the file.
        if ($source['Name'] -ceq 'MUICache' -and $inAmcache) { continue }
        $found = $null
        if (-not $Indexes[$source['Name']].TryGetValue($Installation + "`n" + $Compared, [ref]$found)) { continue }
        $given = [System.Collections.Generic.HashSet[string]]::new([StringComparer]::Ordinal)
        foreach ($one in $found) {
            if (-not (Test-VolumeAgree -One $Path -Other $one['Path'] -WindowsFolder $WindowsFolder)) { continue }
            if ($source['Name'] -ceq 'Amcache') { $inAmcache = $true }
            if ($one['NoHash'] -cne '') { $noHash = $one['NoHash'] }
            $fields = $one['Record']['Fields']
            if ($fields.ContainsKey('SHA1')) { $hasHash = $true }
            $brings = [string[]]@(foreach ($field in $source['Fields']) { if ($fields.ContainsKey($field) -and $given.Add($field + "`n" + $fields[$field])) { $field } })
            if ($brings.Count -eq 0) { continue }
            $entries.Add(@{ Record = $one['Record']; RecordKind = $source['RecordKind']; Via = $source['Via']; Brings = $brings })
            if (-not $from.Contains($source['Name'])) { $from.Add($source['Name']) }
        }
    }
    if ($hasHash) { $noHash = '' }
    return @{ Entries = $entries.ToArray(); From = $from.ToArray(); NoHash = $noHash }
}

function Invoke-FileValue {
    # The step 'taking values of the programs'' files': on each row of a
    # process's start, a program that was running or used or a launch asked for,
    # and of a task's run that took a use (Add-UseCrossReference), what
    # Amcache, the ShimCache and MUICache hold of the file at the program's
    # path, as cross-references. They hold it of an installation, with no time
    # of it, so a row takes the values of the one that ran at its time, and none
    # where that is not known. A file read in part gives what was read of it: a
    # value that is missing says nothing. How many rows took values, and why
    # not, is in the run log and $Run.FileValues.
    param([hashtable]$Run)
    $isRead = $Run.ToolRecords.ContainsKey('AmcacheParser') -or $Run.ToolRecords.ContainsKey('AppCompatCacheParser') -or
        @($Run.HiveRecords | Where-Object { $null -ne $_ -and $_['Values']['Category'] -ceq 'MUICache' }).Count -gt 0
    if (-not $isRead) { return }
    $windowsFolder = [string]$Run.HostFacts['SystemRoot']
    $bound = Get-InstallationBound -Files $Run.FilesToRead -EventLogOutputs $Run.EventLogOutputs
    $counts = [ordered]@{ 'given none, its program''s path not known' = 0; 'given none, which installation ran at its time not known' = 0; 'given none, nothing held of its path' = 0 }
    $hashCounts = [ordered]@{ larger = 0; size = 0 }
    foreach ($source in $FileValueSources) { $Run.FileValues[$source['Name']] = 0 }

    # Many rows are of one program: a path is taken apart once.
    $comparedOf = [System.Collections.Generic.Dictionary[string, string]]::new()
    $wanted = [System.Collections.Generic.HashSet[string]]::new()
    $programs = [System.Collections.Generic.List[object]]::new() # each @{ Row; Path; Installation }
    $rowCount = 0
    $startActions = Get-ActionAndNarrower -Action 'process created' -BroaderActions $BroaderActions
    foreach ($row in $Run['Rows']) {
        # The row whose records give the path: this one, or the use's that a task's run took.
        $ofPath = $row
        if (-not $startActions.Overlaps([string[]]$row['Actions']) -and $row['Actions'] -cnotcontains 'program running' -and
            $row['Actions'] -cnotcontains $SrumPeriodUse['Action'] -and $row['Actions'] -cnotcontains 'program launch asked for') {
            $ofPath = $null
            foreach ($reference in $row['CrossReferences']) { if ($null -ne $reference['AsOwnRow']) { $ofPath = $reference['AsOwnRow'] } }
            if ($null -eq $ofPath) { continue }
        }
        $rowCount++
        $path = Get-RowProgramPath -Row $ofPath
        if (-not $comparedOf.ContainsKey($path)) { $comparedOf[$path] = [string](ConvertTo-ComparedValue -Value $path -Compare 'program path' -WindowsFolder $windowsFolder) }
        if ($comparedOf[$path].Length -eq 0) { $counts['given none, its program''s path not known']++; continue }
        $installation = Get-RunningInstallation -Row $row -Bound $bound
        if ($installation -ceq '') { $counts['given none, which installation ran at its time not known']++; continue }
        $null = $wanted.Add($comparedOf[$path])
        $programs.Add(@{ Row = $row; Path = $path; Installation = $installation })
    }

    $indexes = Get-FileValueIndex -Run $Run -Wanted $wanted -WindowsFolder $windowsFolder
    $takenOf = [System.Collections.Generic.Dictionary[string, object]]::new()
    foreach ($program in $programs) {
        $key = $program['Installation'] + "`n" + $program['Path']
        if (-not $takenOf.ContainsKey($key)) {
            $takenOf[$key] = Get-FileValueEntry -Path $program['Path'] -Installation $program['Installation'] -Compared $comparedOf[$program['Path']] `
                -Indexes $indexes -WindowsFolder $windowsFolder
        }
        $taken = $takenOf[$key]
        if ($taken['NoHash'] -cne '') { $hashCounts[$taken['NoHash']]++ }
        if ($taken['Entries'].Count -eq 0) { $counts['given none, nothing held of its path']++; continue }
        foreach ($entry in $taken['Entries']) { Add-RowCrossReference -Row $program['Row'] -Entry $entry }
        foreach ($name in $taken['From']) { $Run.FileValues[$name]++ }
    }

    $lines = @('rows of a start, a running program or a launch: {0}' -f (Format-Count $rowCount))
    foreach ($source in $FileValueSources) { $lines += 'given values from {0}, by path only: {1}' -f $source['Name'], (Format-Count $Run.FileValues[$source['Name']]) }
    foreach ($count in $counts.GetEnumerator()) { if ($count.Value -gt 0) { $lines += '{0}: {1}' -f $count.Key, (Format-Count $count.Value) } }
    if ($hashCounts['larger'] -gt 0) {
        $lines += 'Amcache''s SHA-1 left out, of the first {0} bytes of a larger file: {1}' -f (Format-Count $AmcacheHashedBytes), (Format-Count $hashCounts['larger'])
    }
    if ($hashCounts['size'] -gt 0) { $lines += 'Amcache''s SHA-1 left out, the file''s size not recorded: {0}' -f (Format-Count $hashCounts['size']) }
    Write-RunLogField 'File values' ($lines -join "`n")
}
