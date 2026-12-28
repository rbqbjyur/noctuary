# SPDX-License-Identifier: 0BSD
# Copyright (C) 2026 by outis
#
# Functions of noctuary, read by noctuary.ps1; not a script to run.

# The programs that no other row names, from Amcache, the ShimCache, MUICache
# and RecentFileCache. Each shows that a file of that path was there, or that
# Windows looked at one, and none that it ran, when, or as whom (the knowledge
# base, inferred). An Amcache entry has a time, its key's last
# write, and makes a row; the others have none that is the entry's own, so
# their programs are lines of an output of their own ('programs').

# A program's path inside a longer text: what names its volume, as
# $ProgramPathForm has it, or a share's two backslashes, then all that a path
# can hold, so that an argument after it is still in it.
$NamedPathForm = [regex]::new('(?:(?<windows>%SystemRoot%|%windir%)|(?<![A-Z0-9])(?<drive>[A-Z]:)|(?<shadow>\\Device\\HarddiskVolumeShadowCopy[0-9]+)|' +
        '(?<device>\\Device\\HarddiskVolume[0-9]+)|(?<id>\\VOLUME\{[^\\{}]+\})|(?<system>SYSVOL)|(?<share>\\(?=\\[^\\?.\s])))(?<path>\\[^"<>|*?:/\r\n\t]*)',
    [System.Text.RegularExpressions.RegexOptions]'IgnoreCase, CultureInvariant')
# What can stand after a path in such a text and also in a file's name.
$NamedPathEnds = [char[]]" ',;)]}&=!%``"

function Get-ProgramIdentity {
    # What tells one program from another in these sources: @{ Key; Volume }.
    # Key: the path after its volume, in upper case; of a share, the whole
    # path; of a text that is no path (a medium's file, a name alone), the
    # text. Volume: '<form>|<name>', '' without one. $null for a text that
    # names no file: none, a packaged app's (with tabs), a registry path. Pure.
    param([string]$Text, [string]$WindowsFolder)
    if ($Text.Length -eq 0 -or $Text.IndexOf("`t") -ge 0 -or $Text.StartsWith('\REGISTRY\', [StringComparison]::OrdinalIgnoreCase)) { return $null }
    if ($Text.StartsWith('\\?\UNC\', [StringComparison]::OrdinalIgnoreCase)) { $Text = '\' + $Text.Substring(7) }
    $split = Split-ProgramPath -Value $Text -WindowsFolder $WindowsFolder
    if ($null -eq $split) { return @{ Key = $Text.ToUpperInvariant(); Volume = '' } }
    return @{ Key = $split['Path'].ToUpperInvariant(); Volume = $split['Form'] + '|' + $split['Volume'].ToUpperInvariant() }
}

function Get-ProgramFileName {
    # The file's name in such a text: what follows its last backslash; of a
    # ShimCache entry SIGN.MEDIA=<number> <file>, which can have none, what
    # follows the number (the knowledge base). Pure.
    param([string]$Text)
    $start = $Text.LastIndexOf('\') + 1
    if ($start -eq 0 -and $Text.StartsWith('SIGN.MEDIA=', [StringComparison]::OrdinalIgnoreCase)) { $start = $Text.IndexOf(' ') + 1 }
    return $Text.Substring($start)
}

function New-ProgramEntry {
    # One thing a source names: @{ Source; Text; Identity; Installation;
    # Record; Time; TimeLabel; Fields; Hash; WholeHash; Size; Original; Modified;
    # By; User; Crowded; NamedAlone; Why }.
    # Source: a Name of $ProgramSources; Record: its place, as New-KeptRecord's;
    # Time: an Amcache entry's key's last write, else $null; Fields: of an
    # Amcache entry, those of its row; Hash: Amcache's SHA-1; By: the time by
    # which the file was there, $null where not known; User: a MUICache value's
    # (Get-HiveUser); NamedAlone: another record gives its file's name with no
    # folder; Why: what came of it, a Fate of $ProgramEntryFates, '' until that
    # is settled.
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '',
        Justification = 'Makes a hashtable in memory; changes nothing outside it.')]
    param([hashtable]$Source, [string]$Text, [hashtable]$ToolRecord, [string]$WindowsFolder)
    $record = New-KeptRecord -Id -1 -Kinds $Source['RecordKind'] -File $ToolRecord['File'] -SourceKey $Source['SourceKey'] -OutputFile $ToolRecord['OutputFile'] -Line $ToolRecord['Line']
    return @{
        Source = $Source['Name']; Text = $Text; Identity = (Get-ProgramIdentity -Text $Text -WindowsFolder $WindowsFolder); Installation = $record['Installation']; Record = $record
        Time = $null; TimeLabel = ''; Fields = $null; Hash = ''; WholeHash = $true; Size = ''; Original = ''; Modified = $null; By = $null; User = $null
        Crowded = $false; NamedAlone = $false; Why = ''
    }
}

function Get-AmcacheProgram {
    # One file entry of Amcache's (New-ProgramEntry). Fields holds SHA1 of a file
    # hashed whole alone, else the hash under a name that says what it is of. Pure.
    param([hashtable]$Source, [hashtable]$ToolRecord, [string]$WindowsFolder)
    $values = $ToolRecord['Values']
    $given = Get-AmcacheFileValue -Values $values
    $entry = New-ProgramEntry -Source $Source -Text $given['Path'] -ToolRecord $ToolRecord -WindowsFolder $WindowsFolder
    $older = $values.ContainsKey('FileIDLastWriteTimestamp')
    $names = @{ Size = 'Size'; Publisher = 'Publisher'; Version = 'Version'; Time = 'FileKeyLastWriteTimestamp' }
    if ($older) { $names = @{ Size = 'FileSize'; Publisher = 'CompanyName'; Version = 'FileVersionString'; Time = 'FileIDLastWriteTimestamp' } }
    $entry['Time'] = $ToolRecord['TimeUtc']
    $entry['By'] = $entry['Time']
    $entry['TimeLabel'] = 'AmcacheParser ' + $names['Time']
    $entry['Hash'] = [string]$values['SHA1']
    $entry['WholeHash'] = $given['NoHash'] -ceq ''
    $size = [string]$values[$names['Size']]
    if ($size -cne '0') { $entry['Size'] = $size }   # can stand for one not read
    if ($given['Fields'].ContainsKey('OriginalFileName')) { $entry['Original'] = $given['Fields']['OriginalFileName'] }
    $fields = [System.Collections.Generic.Dictionary[string, object]]::new()
    $hashName = 'SHA1'
    if (-not $entry['WholeHash']) { $hashName = 'SHA1OfFirstBytes' }
    foreach ($pair in @('FullPath', $entry['Text']), @($hashName, $entry['Hash']), @('OriginalFileName', $entry['Original']), @('Size', $entry['Size']),
        @('ProductName', [string]$values['ProductName']), @('Publisher', [string]$values[$names['Publisher']]), @('Version', [string]$values[$names['Version']])) {
        if ($pair[1].Length -gt 0) { $fields[$pair[0]] = $pair[1] }
    }
    $entry['Fields'] = $fields
    return $entry
}

function Set-CrowdedEntry {
    # Marks each of -Entries, of Amcache with a time, that was written with
    # $AmcacheWrittenTogether or more others of its hive within 1 s, whatever
    # their paths: such a time is tied to no run (the knowledge base,
    # inferred).
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '',
        Justification = 'Changes hashtables in memory; changes nothing outside them.')]
    param($Entries)
    $ofHive = [System.Collections.Generic.Dictionary[string, System.Collections.Generic.List[object]]]::new()
    foreach ($entry in $Entries) {
        if ($null -eq $entry['Time']) { continue }
        # A database beside the hive is one of its own.
        $hive = [string]($entry['Record']['OutputFile'] -match '_Databases_') + '|' + $entry['Record']['File']['InputPath']
        if (-not $ofHive.ContainsKey($hive)) { $ofHive[$hive] = [System.Collections.Generic.List[object]]::new() }
        $ofHive[$hive].Add($entry)
    }
    foreach ($entriesOfHive in $ofHive.Values) {
        $ordered = $entriesOfHive.ToArray()
        $ticks = [long[]]@(foreach ($entry in $ordered) { $entry['Time'].Ticks })
        [Array]::Sort([Array]$ticks, [Array]$ordered)
        $first = 0; $after = 0
        for ($i = 0; $i -lt $ticks.Length; $i++) {
            while ($ticks[$i] - $ticks[$first] -gt [TimeSpan]::TicksPerSecond) { $first++ }
            while ($after -lt $ticks.Length -and $ticks[$after] - $ticks[$i] -le [TimeSpan]::TicksPerSecond) { $after++ }
            $ordered[$i]['Crowded'] = $after - $first - 1 -ge $AmcacheWrittenTogether
        }
    }
}

function Get-CacheKeyTime {
    # When the key of each ShimCache was last written, by RECmd:
    # '<the hive's path in the input>|<number of its control set>' to a time. Pure.
    param([object[]]$HiveRecords)
    $times = [System.Collections.Generic.Dictionary[string, DateTime]]::new()
    foreach ($record in $HiveRecords) {
        if ($null -eq $record -or $record['Values']['Category'] -cne 'ShimCache' -or $null -eq $record['TimeUtc']) { continue }
        if ([string]$record['Values']['KeyPath'] -notmatch '\\ControlSet0*(?<number>[0-9]+)\\') { continue }
        $key = $record['File']['InputPath'] + '|' + $Matches['number']
        if (-not $times.ContainsKey($key) -or $record['TimeUtc'] -gt $times[$key]) { $times[$key] = $record['TimeUtc'] }
    }
    return $times
}

function Read-ProgramEntry {
    # Every entry of the four sources, a List of New-ProgramEntry's, in the
    # order of $ProgramSources and then as read; the names in one RecentFileCache
    # each one.
    param([hashtable]$Run, [string]$WindowsFolder)
    $entries = [System.Collections.Generic.List[object]]::new()
    $sourceOf = @{}
    foreach ($source in $ProgramSources) { $sourceOf[$source['Name']] = $source }
    foreach ($record in $Run.ToolRecords['AmcacheParser']) {
        if ($null -ne $record) { $entries.Add((Get-AmcacheProgram -Source $sourceOf['Amcache'] -ToolRecord $record -WindowsFolder $WindowsFolder)) }
    }
    $keyTimes = Get-CacheKeyTime -HiveRecords $Run.HiveRecords
    foreach ($record in $Run.ToolRecords['AppCompatCacheParser']) {
        if ($null -eq $record) { continue }
        $entry = New-ProgramEntry -Source $sourceOf['ShimCache'] -Text ([string]$record['Values']['Path']) -ToolRecord $record -WindowsFolder $WindowsFolder
        $entry['Modified'] = $record['TimeUtc']
        $key = $record['File']['InputPath'] + '|' + $record['Values']['ControlSet']
        if ($keyTimes.ContainsKey($key)) { $entry['By'] = $keyTimes[$key] }
        $entries.Add($entry)
    }
    $userOf = [System.Collections.Generic.Dictionary[string, object]]::new()
    foreach ($record in $Run.HiveRecords) {
        if ($null -eq $record -or $record['Values']['Category'] -cne 'MUICache') { continue }
        $text = (Get-MuiCacheFileValue -Values $record['Values'])['Path']
        # Neither the key's language nor a reference to a text of a file's is a program.
        if ($text.StartsWith('@', [StringComparison]::Ordinal) -or [string]::Equals($text, 'LangID', [StringComparison]::OrdinalIgnoreCase)) { $text = '' }
        $entry = New-ProgramEntry -Source $sourceOf['MUICache'] -Text $text -ToolRecord $record -WindowsFolder $WindowsFolder
        $entry['By'] = $record['TimeUtc']
        $hive = $record['File']['InputPath']
        if (-not $userOf.ContainsKey($hive)) { $userOf[$hive] = Get-HiveUser -File $record['File'] -HiveRecords $Run.HiveRecords }
        $entry['User'] = $userOf[$hive]
        $entries.Add($entry)
    }
    foreach ($record in $Run.ToolRecords['RecentFileCacheParser']) {
        if ($null -eq $record) { continue }
        foreach ($name in $record['Values']['FileNames']) {
            $entries.Add((New-ProgramEntry -Source $sourceOf['RecentFileCache'] -Text ([string]$name) -ToolRecord $record -WindowsFolder $WindowsFolder))
        }
    }
    return ,$entries
}

function Get-NamedText {
    # The different texts in the records that rows are made of, those another
    # act's row took in among them, by the installation they can be of:
    # @{ current; previous }, a HashSet each. The installation is the record's
    # and, with one in Windows.old, the one that ran at the row's time, or both
    # (-Bound: Get-InstallationBound's): a log can go on over an upgrade. Pure.
    param($Rows, [hashtable]$Bound)
    $texts = @{ current = [System.Collections.Generic.HashSet[string]]::new(); previous = [System.Collections.Generic.HashSet[string]]::new() }
    foreach ($row in $Rows) {
        $ran = 'current'
        if ($Bound['HasPrevious']) { $ran = Get-RunningInstallation -Row $row -Bound $Bound }
        $records = $row['Records']
        if ($row['CrossReferences'].Count -gt 0) { $records = @($records; foreach ($reference in $row['CrossReferences']) { if ($reference['TakenIn']) { $reference['Record'] } }) }
        foreach ($record in $records) {
            $installations = @($record['Installation'])
            if ($Bound['HasPrevious'] -and $ran -cne $record['Installation']) { $installations = @('current', 'previous') }
            foreach ($installation in $installations) {
                $place = $texts[$installation]
                # No call a value: a run can have millions. Never .Values, which
                # gives a field of that name where there is one.
                foreach ($pair in $record['Fields'].GetEnumerator()) {
                    $value = $pair.Value
                    if ($value -is [string]) { $null = $place.Add($value) }
                    else { foreach ($part in $value) { $null = $place.Add($part) } }
                }
            }
        }
    }
    return $texts
}

function Find-NamedProgram {
    # Which programs of -Keys (Get-ProgramIdentity's Key) -Texts name, whole or
    # with other words around: a Dictionary of the key to a HashSet of the
    # volumes it is named on. A path in a text ends where the text does, or at a
    # character that no file name holds or that can follow one. Pure.
    param($Texts, [System.Collections.Generic.HashSet[string]]$Keys, [string]$WindowsFolder)
    $named = [System.Collections.Generic.Dictionary[string, System.Collections.Generic.HashSet[string]]]::new()
    $longest = 0
    foreach ($key in $Keys) { if ($key.Length -gt $longest) { $longest = $key.Length } }
    $windows = Split-ProgramPath -Value '%SystemRoot%\x' -WindowsFolder $WindowsFolder
    $tried = [System.Collections.Generic.HashSet[string]]::new()
    foreach ($text in $Texts) {
        if ($null -eq $text -or $text.Length -eq 0) { continue }
        if ($text.Length -le $longest) {
            $whole = $text.ToUpperInvariant()
            if ($Keys.Contains($whole)) {
                if (-not $named.ContainsKey($whole)) { $named[$whole] = [System.Collections.Generic.HashSet[string]]::new() }
                $null = $named[$whole].Add('')
            }
        }
        if ($text.IndexOf('\') -lt 0) { continue }
        foreach ($match in $NamedPathForm.Matches($text)) {
            if (-not $tried.Add($match.Value)) { continue }
            $path = $match.Groups['path'].Value.ToUpperInvariant()
            $volume = ''
            foreach ($form in 'drive', 'device', 'shadow', 'id', 'system') {
                if ($match.Groups[$form].Success) { $volume = $form + '|' + $match.Groups[$form].Value.ToUpperInvariant(); break }
            }
            if ($match.Groups['share'].Success) { $path = '\' + $path }
            elseif ($match.Groups['windows'].Success) {
                $volume = $windows['Form'] + '|' + $windows['Volume'].ToUpperInvariant()
                $path = $windows['Path'].Substring(0, $windows['Path'].Length - 2).ToUpperInvariant() + $path
            }
            $end = $path.Length
            $next = 0
            do {
                if ($end -le $longest) {
                    $found = $path.Substring(0, $end)
                    if ($Keys.Contains($found)) {
                        if (-not $named.ContainsKey($found)) { $named[$found] = [System.Collections.Generic.HashSet[string]]::new() }
                        $null = $named[$found].Add($volume)
                    }
                }
                $next = $path.IndexOfAny($NamedPathEnds, $next + 1)
                $end = $next
            } while ($next -gt 0 -and $next -le $longest)
        }
    }
    return $named
}

function Test-ProgramNamed {
    # Whether -Named (Find-NamedProgram's) holds the program of -Identity on a
    # volume that can be its own: two names of one form have to be the same, of
    # two forms nothing says they differ, bar a shadow copy (Test-VolumeAgree's
    # rule). Pure.
    param([hashtable]$Identity, $Named)
    $volumes = $null
    if (-not $Named.TryGetValue($Identity['Key'], [ref]$volumes)) { return $false }
    if ($Identity['Volume'] -ceq '' -or $volumes.Contains($Identity['Volume']) -or $volumes.Contains('')) { return $true }
    $form = $Identity['Volume'].Substring(0, $Identity['Volume'].IndexOf('|') + 1)
    foreach ($volume in $volumes) {
        if ($form -cne 'shadow|' -and -not $volume.StartsWith('shadow|', [StringComparison]::Ordinal) -and -not $volume.StartsWith($form, [StringComparison]::Ordinal)) { return $true }
    }
    return $false
}

function Get-NameWithNoFolder {
    # The names of programs that records give with no folder, of a kind that has
    # one name alone: a HashSet, letter case apart. Pure.
    param($RecordsByKind)
    $names = [System.Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
    foreach ($of in @('SRUM use by file name', 'ExeInfo'), @('Prefetch run', 'ExecutableName')) {
        if ($null -eq $RecordsByKind -or -not $RecordsByKind.ContainsKey($of[0])) { continue }
        foreach ($record in $RecordsByKind[$of[0]]) {
            if ($record['Fields'].ContainsKey('FullPath') -or $record['Fields'].ContainsKey('CandidatePath')) { continue }
            if ($record['Fields'].ContainsKey($of[1])) { $null = $names.Add([string]$record['Fields'][$of[1]]) }
        }
    }
    return ,$names
}

function Add-AmcacheRow {
    # Makes the row of an Amcache entry: its record in $Run.Records, placed on
    # the host's clock as Invoke-HostClock places one, and its row, dated by it
    # alone, in $Run.Rows. -Given: @{ Source; KnownUtc; TracesByKind; RowTimes },
    # the same for every entry (Invoke-UnnamedProgram).
    param([hashtable]$Run, [hashtable]$Entry, [hashtable]$Given)
    $source = $Given['Source']
    $record = New-KeptRecord -Id $Run.Records.Count -Kinds $source['RecordKind'] -Fields $Entry['Fields'] -Time $Entry['Time'] `
        -TimeText (ConvertTo-TimeText -Time $Entry['Time'] -KnownUtc $Given['KnownUtc']) -TimeField $source['TimeField'] -TimeLabel $Entry['TimeLabel'] `
        -File $Entry['Record']['File'] -OutputFile $Entry['Record']['OutputFile'] -Line $Entry['Record']['Line'] -Caveat $source['Caveat']
    if ($null -ne $Run.HostClock) {
        $at = Get-OrderTicks -ClockMap $Run.HostClock['Map'] -Ticks $Entry['Time'].Ticks
        if ($at.Length -gt 0 -and (Test-PlacedByOwnTime -Record $record -HostClock $Run.HostClock)) {
            $record['OrderTicks'] = $at[0]
            $spans = @($at | ForEach-Object { Get-BootSpan -HostClock $Run.HostClock -OrderTicks $_ } | Select-Object -Unique)
            if ($spans.Count -eq 1 -and $record['Installation'] -ceq 'current') { $record['BootSpan'] = $spans[0] }
        }
    }
    Add-OtherRecord -Record $record -Run $Run -Records $Run.Records -RecordsByKind $Run.RecordsByKind -TimesNotRead $Run.TimesNotRead -TracesByKind $Given['TracesByKind']

    $row = New-Row -Actions $source['Action'] -Records @($record) -Traces @($Given['TracesByKind'][$source['RecordKind']][0])
    $time = $Given['RowTimes'].Of($row, $null)
    $row['Time'] = $time['Time']
    $row['TimeKnownUtc'] = $time['KnownUtc']
    $row['TimeLabel'] = $time['Label']
    $row['OrderTicks'] = $time['OrderTicks']
    Add-RowCaveat -Row $row -Caveat $source['Caveat']
    if ($Entry['Crowded']) { Add-RowCaveat -Row $row -Caveat ('time: that of {0} or more other entries too, within 1 s, so tied to no run' -f $AmcacheWrittenTogether) }
    if (-not $time['KnownUtc']) { Add-RowCaveat -Row $row -Caveat ('time: of unknown zone (' + $time['Label'] + ')') }
    if ($Entry['NamedAlone']) { Add-RowCaveat -Row $row -Caveat $NamedAloneCaveat }
    $Run.Rows.Add($row)
}

function Invoke-UnnamedProgram {
    # The step 'finding the programs no row names', after every other row is
    # made and before the date window is applied to them: reads the entries of
    # the four sources into $Run.ProgramEntries, each with what came of it (Why,
    # $ProgramEntryFates), makes a row of each Amcache entry of a program that no
    # other row names, at its time, and puts the programs left in
    # $Run.ProgramLines, each @{ Entries; Matches; Note }. A row of any time names
    # its programs: one that the date window then takes out does too.
    param([hashtable]$Run)
    $Run.ProgramLines = [System.Collections.Generic.List[object]]::new()
    $Run.ProgramEntries = [System.Collections.Generic.List[object]]::new()
    if ($null -eq $Run.RecordsByKind) { return }
    $windowsFolder = [string]$Run.HostFacts['SystemRoot']
    $entries = Read-ProgramEntry -Run $Run -WindowsFolder $windowsFolder
    $Run.ProgramEntries = $entries
    if ($entries.Count -eq 0) { return }
    $source = @($ProgramSources | Where-Object { $_['Name'] -ceq 'Amcache' })[0]
    $given = @{
        Source = $source; KnownUtc = $Run.UtcFields.Contains($source['RecordKind'] + '|' + $source['TimeField'])
        TracesByKind = (Group-TableRow -Rows $Run.HeldTraces -Field 'RecordKind'); RowTimes = (New-RowTimeReader -Run $Run)
    }

    # A hive and its databases, and two control sets, can hold one entry twice.
    $met = [System.Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
    $amcacheEntries = [System.Collections.Generic.List[object]]::new()
    $keys = [System.Collections.Generic.HashSet[string]]::new()
    foreach ($entry in $entries) {
        $isNew = $true
        if ($entry['Source'] -cne 'MUICache') {
            $ticks = ''; if ($null -ne $entry['Time']) { $ticks = $entry['Time'].Ticks } elseif ($null -ne $entry['Modified']) { $ticks = $entry['Modified'].Ticks }
            $isNew = $met.Add($entry['Source'] + "`n" + $entry['Installation'] + "`n" + $entry['Text'] + "`n" + $ticks + "`n" + $entry['Hash'])
        }
        if ($entry['Source'] -ceq 'Amcache' -and $isNew) { $amcacheEntries.Add($entry) }
        if ($null -eq $entry['Identity']) { $entry['Why'] = 'no file'; continue }
        if (-not $isNew) { $entry['Why'] = 'repeated'; continue }
        if ($entry['Text'] -match '\.(?:dll|sys)[. ]*\z') { $entry['Why'] = 'library'; continue }
        $null = $keys.Add($entry['Identity']['Key'])
    }
    Set-CrowdedEntry -Entries $amcacheEntries

    $bound = Get-InstallationBound -Files $Run.FilesToRead -EventLogOutputs $Run.EventLogOutputs
    $texts = Get-NamedText -Rows $Run.Rows -Bound $bound
    $named = @{}
    foreach ($installation in 'current', 'previous') {
        $named[$installation] = Find-NamedProgram -Texts $texts[$installation] -Keys $keys -WindowsFolder $windowsFolder
    }
    $namesAlone = Get-NameWithNoFolder -RecordsByKind $Run.RecordsByKind

    $groups = [System.Collections.Specialized.OrderedDictionary]::new([System.StringComparer]::Ordinal)
    foreach ($entry in $entries) {
        if ($entry['Why'] -cne '') { continue }
        $installation = $entry['Installation']
        if (Test-ProgramNamed -Identity $entry['Identity'] -Named $named[$installation]) { $entry['Why'] = 'named'; continue }
        $entry['NamedAlone'] = $namesAlone.Contains((Get-ProgramFileName -Text $entry['Text']))
        $key = $installation + '|' + $entry['Identity']['Volume'] + '|' + $entry['Identity']['Key']
        if (-not $groups.Contains($key)) { $groups[$key] = [System.Collections.Generic.List[object]]::new() }
        $groups[$key].Add($entry)
    }
    # Every row first: two sources can write one program's volume in two forms.
    $rowOf = @{ current = [System.Collections.Generic.Dictionary[string, System.Collections.Generic.HashSet[string]]]::new()
        previous = [System.Collections.Generic.Dictionary[string, System.Collections.Generic.HashSet[string]]]::new() }
    foreach ($group in $groups.Values) {
        foreach ($entry in $group) {
            if ($null -eq $entry['Time']) { continue }
            Add-AmcacheRow -Run $Run -Entry $entry -Given $given
            $entry['Why'] = 'row'
            $volumesOf = $rowOf[$entry['Installation']]
            $key = $entry['Identity']['Key']
            if (-not $volumesOf.ContainsKey($key)) { $volumesOf[$key] = [System.Collections.Generic.HashSet[string]]::new() }
            $null = $volumesOf[$key].Add($entry['Identity']['Volume'])
        }
    }
    foreach ($group in $groups.Values) {
        $rest = @($group | Where-Object { $_['Why'] -ceq '' })
        if ($rest.Count -eq 0) { continue }
        $why = 'line'
        if (Test-ProgramNamed -Identity $rest[0]['Identity'] -Named $rowOf[$rest[0]['Installation']]) { $why = 'named' }
        foreach ($entry in $rest) { $entry['Why'] = $why }
        if ($why -ceq 'line') { $Run.ProgramLines.Add(@{ Entries = $rest; Matches = $NoObjects; Note = ''; DroppedBy = '' }) }
    }
}

function Test-SameVolume {
    # Whether two entries whose paths are alike after the volume can be of one
    # volume: Test-VolumeAgree's rule; a path with no volume can be on any. Pure.
    param([hashtable]$One, [hashtable]$Other, [string]$WindowsFolder)
    if ($One['Identity']['Volume'] -ceq '' -or $Other['Identity']['Volume'] -ceq '') { return $true }
    return Test-VolumeAgree -One $One['Text'] -Other $Other['Text'] -WindowsFolder $WindowsFolder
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

function Get-ProgramCaveat {
    # What one line of the programs output leaves open: string[]. First, that it
    # shows no run, and by when the file was there: of each source that tells it
    # the earliest such time. Of a ShimCache entry SIGN.MEDIA=<number> <file>, the
    # drives it can be of and what the number is (the knowledge base's, inferred).
    # -KnownUtc: whether Amcache's times are known to be UTC. Pure.
    param([hashtable]$Line, [bool]$KnownUtc)
    $caveats = [System.Collections.Generic.List[string]]::new()
    $entries = $Line['Entries']
    if ($entries[0]['Text'].Length -eq 0) { $caveats.Add('no run shown: a file of this SHA-1 was there, no path recorded') }
    elseif ($entries[0]['Text'].StartsWith('SIGN.MEDIA=', [StringComparison]::OrdinalIgnoreCase)) {
        $caveats.Add('no run shown: a file on a removable, optical or mapped network drive (which of them, and its letter, not recorded)')
        $caveats.Add('the number after SIGN.MEDIA= is made of file sizes: no serial number or ID of the medium')
    } elseif ($null -eq $entries[0]['Identity'] -or ($entries[0]['Identity']['Volume'] -ceq '' -and -not $entries[0]['Text'].StartsWith('\\', [StringComparison]::Ordinal))) {
        $caveats.Add('no run shown, and no path recorded')
    } else {
        $said = [System.Collections.Generic.List[string]]::new()
        foreach ($source in $ProgramSources) {
            $by = $null
            foreach ($entry in $entries) {
                if ($entry['Source'] -ceq $source['Name'] -and $null -ne $entry['By'] -and ($null -eq $by -or $entry['By'] -lt $by)) { $by = $entry['By'] }
            }
            if ($null -eq $by) { continue }
            $said.Add(('{0} {1} ({2})' -f $source['ByWords'], (ConvertTo-TimeText -Time $by -KnownUtc ($KnownUtc -or $source['Name'] -cne 'Amcache')), $source['Name']))
        }
        if ($said.Count -gt 0) { $caveats.Add('no run shown: the file was there at some time ' + ($said -join ', ')) }
        else { $caveats.Add('no run shown: the file was there at some time, by when is not recorded') }
    }
    if ($Line['Note'] -cne '') { $caveats.Add($Line['Note']) }
    if ($entries[0]['Installation'] -ceq 'previous') { $caveats.Add('of the installation in Windows.old') }
    foreach ($entry in $entries) {
        $more = @(
            if ($entry['NamedAlone']) { $NamedAloneCaveat }
            if ($entry['Text'] -match '~[0-9]') { 'a short (8.3) name: a row can name the same file by its long one' }
            if ($entry['Hash'].Length -gt 0 -and -not $entry['WholeHash']) { 'SHA-1 of its first {0} bytes: {1}' -f (Format-Count $AmcacheHashedBytes), $entry['Hash'] }
            if ($entry['Original'].Length -gt 0) { 'original file name: ' + $entry['Original'] }
        )
        foreach ($text in $more) { if (-not $caveats.Contains($text)) { $caveats.Add($text) } }
    }
    return ,$caveats.ToArray()
}

function Get-ProgramPart {
    # One line of the programs output as Write-RowOutput takes it: @{ Cells;
    # Exact }, a cell each of $ProgramsColumns; in JSON Lines a cell of several
    # values is an array, and Records says where each entry stands in the tool
    # output. The path is written as the ShimCache or MUICache has it, where one
    # does: Amcache's and RecentFileCache's are in lower case. -NameOfSid:
    # $Run.NameOfSid; -RowSources: src\RowSources.cs's. Pure.
    param([hashtable]$Line, [string]$HostName, $NameOfSid, [bool]$KnownUtc, $RowSources)
    $entries = $Line['Entries']
    $program = ''
    foreach ($name in 'ShimCache', 'MUICache', 'Amcache', 'RecentFileCache') {
        foreach ($entry in $entries) { if ($program.Length -eq 0 -and $entry['Source'] -ceq $name) { $program = $entry['Text'] } }
    }
    if ($program.Length -eq 0) { $program = 'not determined (Amcache gives no path)' }
    $lists = @{}
    foreach ($name in 'Users', 'Hashes', 'Sizes', 'Times') { $lists[$name] = [System.Collections.Generic.List[string]]::new() }
    foreach ($entry in $entries) {
        $user = ''; $hash = ''; $time = ''
        if ($null -ne $entry['User']) {
            $user = $entry['User']['Folder']
            if ($null -ne $NameOfSid -and $entry['User']['Sid'].Length -gt 0) {
                # The last name it had: a line has no time.
                $name = $NameOfSid.Find($entry['User']['Sid'], -1)
                if ($null -ne $name) { $user = $name }
            }
        }
        if ($entry['WholeHash']) { $hash = $entry['Hash'] }
        if ($null -ne $entry['Modified']) { $time = ConvertTo-TimeText -Time $entry['Modified'] -KnownUtc $true }
        foreach ($pair in @('Users', $user), @('Hashes', $hash), @('Sizes', $entry['Size']), @('Times', $time)) {
            if ($pair[1].Length -gt 0 -and -not $lists[$pair[0]].Contains($pair[1])) { $lists[$pair[0]].Add($pair[1]) }
        }
    }
    $level = '6 not stated'
    $matched = [string[]]@()
    if ($Line['Matches'].Count -gt 0) { $level = $Line['Matches'][0]['Criticality']; $matched = [string[]]@(foreach ($one in $Line['Matches']) { $one['Name'] }) }
    $row = New-Row -Actions $NoStrings -Records @(foreach ($entry in $entries) { $entry['Record'] }) -Traces $NoObjects
    $names = @(foreach ($entry in $entries) { $entry['Source'] })
    $namedBy = [string[]]@(foreach ($source in $ProgramSources) { if ($names -ccontains $source['Name']) { $source['Name'] } })
    $given = @(
        $program, $level, $matched, [string[]]@($HostName), $lists['Users'].ToArray(), $namedBy, $lists['Hashes'].ToArray(), $lists['Sizes'].ToArray(), $lists['Times'].ToArray()
        (Get-ProgramCaveat -Line $Line -KnownUtc $KnownUtc), $RowSources.EntriesOf($row)
    )
    $cells = [string[]]::new($given.Count)
    $exact = [System.Collections.Specialized.OrderedDictionary]::new([System.StringComparer]::Ordinal)
    for ($i = 0; $i -lt $cells.Length; $i++) {
        $exact[$ProgramsColumns[$i]] = $given[$i]
        $cells[$i] = ConvertTo-CellText -Text ($given[$i] -join '; ') -KeepLineBreaks $false
    }
    $exact['Records'] = [object[]]@(foreach ($entry in $entries) { Get-RecordLocator -Record $entry['Record'] -CrossReferenced $false })
    return @{ Cells = $cells; Exact = $exact }
}

function Get-ProgramCount {
    # What came of the entries: by the Name of $ProgramSources an ordered
    # dictionary of each Fate of $ProgramEntryFates to its number. Pure.
    param($Entries)
    $counts = [ordered]@{}
    foreach ($source in $ProgramSources) {
        $counts[$source['Name']] = [ordered]@{}
        foreach ($fate in $ProgramEntryFates) { $counts[$source['Name']][$fate['Fate']] = 0 }
    }
    foreach ($entry in $Entries) { if ($entry['Why'] -cne '') { $counts[$entry['Source']][$entry['Why']]++ } }
    return $counts
}

function Invoke-ProgramsOutput {
    # The step 'writing the programs output': the lines, those with a match
    # first, then by path, to <host>_programs in the run folder, in each form
    # asked for. What came of every entry read is in the run log; entries that
    # do not add up fail Processing.
    param([hashtable]$Run)
    $files = @(foreach ($form in (Get-AskedForm -Arguments $Run.Arguments)) {
            New-RunOutputFile -Run $Run -HostName $Run.HostFacts['Name'] -Output 'programs' -Form $form -Noise $false -Columns $ProgramsColumns
        })
    # Each before it is opened, so that a run that stops finds it.
    $Run.Outputs += $files
    $examined = [string]$Run.HostFacts['Name']
    if ($examined -ceq '') { $examined = 'not determined (' + $Run.HostFacts['NameReason'] + ')' }
    $source = @($ProgramSources | Where-Object { $_['Name'] -ceq 'Amcache' })[0]
    $amcacheUtc = $null -ne $Run.UtcFields -and $Run.UtcFields.Contains($source['RecordKind'] + '|' + $source['TimeField'])
    $rowSources = $CompiledHelperTypes['RowSources']::new((Get-FileNameCount -Files $Run.FilesToRead))
    $lines = [object[]]@($Run.ProgramLines)
    $keys = [string[]]@(foreach ($line in $lines) {
            [string][int]($line['Matches'].Count -eq 0) + $line['Entries'][0]['Text'].ToUpperInvariant() + [char]0 + $line['Entries'][0]['Installation'] + [char]0 + $line['Note']
        })
    [Array]::Sort([Array]$keys, [Array]$lines, [System.Collections.IComparer][System.StringComparer]::Ordinal)
    Write-RowOutput -Rows $lines -Files $files -ToParts {
        param($row)
        Get-ProgramPart -Line $row -HostName $examined -NameOfSid $Run.NameOfSid -KnownUtc $amcacheUtc -RowSources $rowSources
    }

    $said = @(foreach ($file in $files) { $file['Name'] })
    $said += 'programs: {0}, with a case indicator: {1}' -f (Format-Count $lines.Count), (Format-Count @($lines | Where-Object { $_['Matches'].Count -gt 0 }).Count)
    $read = @{ Amcache = 0; ShimCache = 0; MUICache = 0; RecentFileCache = 0 }
    if ($null -ne $Run.RecordsByKind) {
        $read['Amcache'] = @($Run.ToolRecords['AmcacheParser'] | Where-Object { $null -ne $_ }).Count
        $read['ShimCache'] = @($Run.ToolRecords['AppCompatCacheParser'] | Where-Object { $null -ne $_ }).Count
        $read['MUICache'] = @($Run.HiveRecords | Where-Object { $null -ne $_ -and $_['Values']['Category'] -ceq 'MUICache' }).Count
        foreach ($record in $Run.ToolRecords['RecentFileCacheParser']) { if ($null -ne $record) { $read['RecentFileCache'] += @($record['Values']['FileNames']).Count } }
    }
    $counts = Get-ProgramCount -Entries $Run.ProgramEntries
    foreach ($source in $ProgramSources) {
        $name = $source['Name']
        if ($read[$name] -eq 0) { continue }
        $said += '{0}, entries read: {1}' -f $name, (Format-Count $read[$name])
        $accounted = 0
        foreach ($fate in $ProgramEntryFates) {
            $number = $counts[$name][$fate['Fate']]
            $accounted += $number
            if ($number -gt 0) { $said += '  {0}: {1}' -f $fate['Words'], (Format-Count $number) }
        }
        if ($accounted -eq $read[$name]) { continue }
        $problem = '{0}''s entries read: {1}, in a row, in the programs output or left out for a known reason: {2}' -f $name, (Format-Count $read[$name]), (Format-Count $accounted)
        $said += 'FAIL: ' + $problem
        $Run.ProcessingProblems = @($Run.ProcessingProblems) + $problem
        $Run.ProcessingStatus = 'FAIL'
    }
    Add-RunLogField -Run $Run -Label 'Programs' -Value ($said -join "`n")
}

function Get-ProgramsLine {
    # The overview's section Programs: the lines of the programs output and
    # those with a match, and the rows of a file recorded in Amcache.
    # -HasDateWindow: whether the run has one, which limits the rows alone. Pure.
    param($Lines, $Rows, [bool]$HasDateWindow = $false)
    $found = [System.Collections.Generic.List[object]]::new()
    $action = @($ProgramSources | Where-Object { $_['Name'] -ceq 'Amcache' })[0]['Action']
    $made = 0
    foreach ($row in $Rows) { if ($row['Actions'] -ccontains $action -and $row['DroppedBy'] -ceq '') { $made++ } }
    $shown = 'in the programs output: a file was there, no run of it is shown'
    if ($HasDateWindow) { $shown += '; not limited by the date window' }
    $found.Add((New-OverviewLine -Section 'Programs' -Item 'programs that no row names' -Value $shown -Count @($Lines).Count))
    $matched = @($Lines | Where-Object { $_['Matches'].Count -gt 0 }).Count
    if ($matched -gt 0) { $found.Add((New-OverviewLine -Section 'Programs' -Item 'of them with a case indicator' -Value '1 critical' -Count $matched -RestsOn 'case-indicators.txt')) }
    $found.Add((New-OverviewLine -Section 'Programs' -Item 'rows of a program''s file recorded in Amcache' -Value 'on the timeline: no other row names the program' -Count $made))
    return ,$found
}
