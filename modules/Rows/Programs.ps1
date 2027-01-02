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

# How the ShimCache names a packaged app: the folder of its package, whose name
# ends in the 13 characters of its publisher's ID, and \Application, which is no
# file (the knowledge base, inferred).
$PackagedAppForm = [regex]::new('_[0-9a-z]{13}\\Application\z', [System.Text.RegularExpressions.RegexOptions]'IgnoreCase, CultureInvariant')

# How many other entries of its hive, within 1 s, make an Amcache entry's time
# one that is tied to no run (the knowledge base, inferred).
$AmcacheWrittenTogether = 20

# PsExec's service file on a share, as the ShimCache names it. Its modified time
# is most likely that of a use of PsExec against the host in the path, by that
# host's clock (the knowledge base, inferred).
$PsExecServiceOnShare = [regex]::new('\A\\\\(?<host>[^\\?]+)\\.+\\PSEXESVC\.exe\z', [System.Text.RegularExpressions.RegexOptions]'IgnoreCase, CultureInvariant')

# On a row or a line of a program whose file name another record gives with no folder.
$NamedAloneCaveat = 'another record gives a program of this file name with no folder: it can be this one'

function Get-ProgramIdentity {
    # What tells one program from another in these sources: @{ Key; Volume }.
    # Key: the path after its volume, in upper case; of a share, the whole
    # path; of a text that is no path (a medium's file, a name alone), the
    # text. Volume: '<form>|<name>', '' without one. $null for a text that
    # names no file: none, a packaged app's (with tabs, $PackagedAppForm's, or that
    # of ImmersiveControlPanel in the Windows folder), a registry path. Pure.
    param([string]$Text, [string]$WindowsFolder)
    if ($Text.Length -eq 0 -or $Text.IndexOf("`t") -ge 0 -or $Text.StartsWith('\REGISTRY\', [StringComparison]::OrdinalIgnoreCase)) { return $null }
    if ($PackagedAppForm.IsMatch($Text)) { return $null }
    if ($WindowsFolder -cne '' -and [string]::Equals($Text, $WindowsFolder.TrimEnd('\') + '\ImmersiveControlPanel\Application', [StringComparison]::OrdinalIgnoreCase)) { return $null }
    if ($Text.StartsWith('\\?\UNC\', [StringComparison]::OrdinalIgnoreCase)) { $Text = '\' + $Text.Substring(7) }
    $split = Split-ProgramPath -Value $Text -WindowsFolder $WindowsFolder
    if ($null -eq $split) { return @{ Key = $Text.ToUpperInvariant(); Volume = '' } }
    return @{ Key = $split['Path'].ToUpperInvariant(); Volume = $split['Form'] + '|' + $split['Volume'].ToUpperInvariant() }
}

function Get-ProgramFileName {
    # The file's name in such a text: what follows its last backslash; of a
    # ShimCache entry SIGN.MEDIA=<number> <file>, which can have none, what
    # follows the number (the knowledge base); of a packaged app's folder
    # ($PackagedAppForm) that folder's name, which names the app. Pure.
    param([string]$Text)
    if ($PackagedAppForm.IsMatch($Text)) { $Text = $Text.Substring(0, $Text.LastIndexOf('\')) }
    $start = $Text.LastIndexOf('\') + 1
    if ($start -eq 0 -and $Text.StartsWith('SIGN.MEDIA=', [StringComparison]::OrdinalIgnoreCase)) { $start = $Text.IndexOf(' ') + 1 }
    return $Text.Substring($start)
}

function Test-PackagedAppFolder {
    # Whether an entry (New-ProgramEntry) names a packaged app by its folder, with
    # \Application after it: such a text names no file (Get-ProgramIdentity). Pure.
    param([hashtable]$Entry)
    return $null -eq $Entry['Identity'] -and $Entry['Text'].EndsWith('\Application', [StringComparison]::OrdinalIgnoreCase)
}

function New-ProgramEntry {
    # One thing a source names: @{ Source; Text; Identity; Installation;
    # Record; Time; TimeLabel; Fields; Hash; WholeHash; Size; Original; Modified;
    # FolderModified; By; User; Crowded; Pass; Row; NamedAlone; Why }.
    # Source: a Name of $ProgramSources; Record: its place, as New-KeptRecord's;
    # Time: an Amcache entry's key's last write, else $null; Fields: of an
    # Amcache entry, those of its row; Hash: Amcache's SHA-1; Modified: the
    # file's time in the ShimCache; FolderModified: that time where the entry
    # names a packaged app by its folder, whose time it is; By: the time by
    # which the file was there, $null where not known; User: a MUICache value's
    # (Get-HiveUser); Pass: of a crowded entry the number of its pass, else 0
    # (Set-CrowdedEntry); Row: its row, $null without one; NamedAlone: another
    # record gives its file's name with no folder; Why: what came of it, a Fate of $ProgramEntryFates, '' until that
    # is settled.
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '',
        Justification = 'Makes a hashtable in memory; changes nothing outside it.')]
    param([hashtable]$Source, [string]$Text, [hashtable]$ToolRecord, [string]$WindowsFolder)
    $record = New-KeptRecord -Id -1 -Kinds $Source['RecordKind'] -File $ToolRecord['File'] -SourceKey $Source['SourceKey'] -OutputFile $ToolRecord['OutputFile'] -Line $ToolRecord['Line']
    return @{
        Source = $Source['Name']; Text = $Text; Identity = (Get-ProgramIdentity -Text $Text -WindowsFolder $WindowsFolder); Installation = $record['Installation']; Record = $record
        Time = $null; TimeLabel = ''; Fields = $null; Hash = ''; WholeHash = $true; Size = ''; Original = ''; Modified = $null; FolderModified = $null; By = $null; User = $null
        Crowded = $false; Pass = 0; Row = $null; NamedAlone = $false; Why = ''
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
    # inferred). Those that follow one another within 1 s are one pass, numbered
    # from 1 over all hives.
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
    $pass = 0
    foreach ($entriesOfHive in $ofHive.Values) {
        $ordered = $entriesOfHive.ToArray()
        $ticks = [long[]]@(foreach ($entry in $ordered) { $entry['Time'].Ticks })
        [Array]::Sort([Array]$ticks, [Array]$ordered)
        $first = 0; $after = 0; $lastCrowded = -1
        for ($i = 0; $i -lt $ticks.Length; $i++) {
            while ($ticks[$i] - $ticks[$first] -gt [TimeSpan]::TicksPerSecond) { $first++ }
            while ($after -lt $ticks.Length -and $ticks[$after] - $ticks[$i] -le [TimeSpan]::TicksPerSecond) { $after++ }
            $ordered[$i]['Crowded'] = $after - $first - 1 -ge $AmcacheWrittenTogether
            if (-not $ordered[$i]['Crowded']) { continue }
            if ($lastCrowded -lt 0 -or $ticks[$i] - $ticks[$lastCrowded] -gt [TimeSpan]::TicksPerSecond) { $pass++ }
            $ordered[$i]['Pass'] = $pass
            $lastCrowded = $i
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
        if (Test-PackagedAppFolder -Entry $entry) { $entry['FolderModified'] = $record['TimeUtc'] } else { $entry['Modified'] = $record['TimeUtc'] }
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
    # (-Bound: Get-InstallationBound's): a log can go on over an upgrade. A row
    # of one of $ActionsNamingNoProgram is passed over, and so is the entry that a
    # start by an autostart entry is most likely of: no record of the start names it,
    # and the row has nothing of what Amcache holds of its file. Pure.
    param($Rows, [hashtable]$Bound)
    $texts = @{ current = [System.Collections.Generic.HashSet[string]]::new(); previous = [System.Collections.Generic.HashSet[string]]::new() }
    foreach ($row in $Rows) {
        if ($ActionsNamingNoProgram -ccontains $row['Actions'][0]) { continue }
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
                    if ($pair.Key -ceq 'AutostartEntry') { continue }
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
        $at = Get-RecordTicksPlace -Record $record -Ticks $Entry['Time'].Ticks -HostClock $Run.HostClock
        if ($at.Length -gt 0 -and (Test-PlacedByOwnTime -Record $record -HostClock $Run.HostClock)) {
            $record['OrderTicks'] = $at[0]
            $spans = @($at | ForEach-Object { Get-BootSpan -HostClock $Run.HostClock -OrderTicks $_ } | Select-Object -Unique)
            # One of Windows.old is in its own installation's boots alone.
            $isOwn = $record['Installation'] -ceq 'current'
            if ($record['Installation'] -ceq 'previous') { $isOwn = $null -ne $Run.HostClock['Previous'] -and $spans[0] -ge $Run.HostClock['Previous']['FirstSpan'] }
            if ($spans.Count -eq 1 -and $isOwn) { $record['BootSpan'] = $spans[0] }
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
    $Entry['Row'] = $row
}

function Invoke-UnnamedProgram {
    # The step 'finding the programs no row names', after every other row is
    # made and before the date window is applied to them: reads the entries of
    # the four sources into $Run.ProgramEntries, each with what came of it (Why,
    # $ProgramEntryFates), makes a row of each Amcache entry of a program that no
    # other row names, at its time, and puts the programs left in
    # $Run.ProgramLines, each @{ Entries; Matches; Note }, with what the rows have
    # of a file that can be its own (Set-RunElsewhere, Set-ShortPathNamed,
    # Set-MediumPath). A row of any time names its programs: one that the date
    # window then takes out does too.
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
    Set-RunElsewhere -Lines $Run.ProgramLines -Rows $Run.Rows -Bound $bound -WindowsFolder $windowsFolder
    Set-ShortPathNamed -Lines $Run.ProgramLines -Texts $texts -WindowsFolder $windowsFolder
    Set-MediumPath -Lines $Run.ProgramLines -Entries $entries -Texts $texts -WindowsFolder $windowsFolder
}

function Test-SameVolume {
    # Whether two entries whose paths are alike after the volume can be of one
    # volume: Test-VolumeAgree's rule; a path with no volume can be on any. Pure.
    param([hashtable]$One, [hashtable]$Other, [string]$WindowsFolder)
    if ($One['Identity']['Volume'] -ceq '' -or $Other['Identity']['Volume'] -ceq '') { return $true }
    return Test-VolumeAgree -One $One['Text'] -Other $Other['Text'] -WindowsFolder $WindowsFolder
}

function Set-RunElsewhere {
    # Puts on a line (-Lines: $Run.ProgramLines) RunsElsewhere, a List of @{ Row;
    # Installation }: each row that shows a run, a use or a launch of a file at the
    # line's path in another installation than its own, and that one, '' where it
    # is not known which ran. All of them, since where each is left is not known
    # yet (Get-RunElsewhereText). A row with no time is passed over. With nothing
    # of Windows.old in the input there is no other installation. -Bound:
    # Get-InstallationBound's.
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '',
        Justification = 'Changes hashtables in memory; changes nothing outside them.')]
    param($Lines, $Rows, [hashtable]$Bound, [string]$WindowsFolder)
    if (-not $Bound['HasPrevious']) { return }
    $linesOf = [System.Collections.Generic.Dictionary[string, System.Collections.Generic.List[object]]]::new()
    foreach ($line in $Lines) {
        $key = $line['Entries'][0]['Identity']['Key']
        if (-not $linesOf.ContainsKey($key)) { $linesOf[$key] = [System.Collections.Generic.List[object]]::new() }
        $linesOf[$key].Add($line)
    }
    $programOf = [System.Collections.Generic.Dictionary[string, object]]::new() # many rows are of one program
    foreach ($row in $Rows) {
        $path = Get-RowProgramPath -Row $row
        if ($path.Length -eq 0 -or $null -eq $row['Time']) { continue }
        if (-not $programOf.ContainsKey($path)) { $programOf[$path] = @{ Text = $path; Identity = (Get-ProgramIdentity -Text $path -WindowsFolder $WindowsFolder) } }
        $program = $programOf[$path]
        if ($null -eq $program['Identity'] -or -not $linesOf.ContainsKey($program['Identity']['Key'])) { continue }
        $installation = Get-RunningInstallation -Row $row -Bound $Bound
        foreach ($line in $linesOf[$program['Identity']['Key']]) {
            $entry = $line['Entries'][0]
            if ($installation -ceq $entry['Installation'] -or -not (Test-SameVolume -One $program -Other $entry -WindowsFolder $WindowsFolder)) { continue }
            if ($null -eq $line['RunsElsewhere']) { $line['RunsElsewhere'] = [System.Collections.Generic.List[object]]::new() }
            $line['RunsElsewhere'].Add(@{ Row = $row; Installation = $installation })
        }
    }
}

function Get-RunElsewhereText {
    # The caveat of a line with such rows (-Runs: Set-RunElsewhere's), once each is
    # on the timeline, in the noise file or outside the date window: it tells the
    # first by its time on the timeline, else in the noise file, else outside the
    # window. A launch that was asked for and a use that SRUM counts are no run
    # (ADR 0012). Pure.
    param($Runs)
    $wordsOfPlace = 'the timeline has {0} ({1})', 'the noise file has {0} ({1})', '{0} lies outside the date window ({1})'
    $told = $null
    $toldPlace = $wordsOfPlace.Length
    foreach ($found in $Runs) {
        $place = 0
        if ($found['Row']['Placement'] -ceq 'Outside') { $place = 2 } elseif ($found['Row']['DroppedBy'] -cne '') { $place = 1 }
        if ($place -gt $toldPlace -or ($place -eq $toldPlace -and $found['Row']['Time'] -ge $told['Row']['Time'])) { continue }
        $told = $found
        $toldPlace = $place
    }
    $action = $told['Row']['Actions'][0]
    $shown = 'a run'
    if ($action -ceq 'program launch asked for') { $shown = 'a launch' } elseif ($action -ceq $SrumPeriodUse['Action']) { $shown = 'a use' }
    $shown += ' of a file at this path'
    if ($told['Installation'] -ceq 'previous') { $shown += ' in the installation in Windows.old' } elseif ($told['Installation'] -ceq 'current') { $shown += ' in the current installation' }
    return $wordsOfPlace[$toldPlace] -f $shown, (ConvertTo-TimeText -Time $told['Row']['Time'] -KnownUtc $told['Row']['TimeKnownUtc'])
}

function Test-ShortPathOf {
    # Whether -Short, a path with a short (8.3) name in it, can be the file of
    # -Long: as many folders, and each name the same or, of a short one, what
    # stands before its ~ the start of the long one, blanks and dots left out. It
    # can be another file's too, so it ties nothing. Pure.
    param([string]$Short, [string]$Long)
    $shortNames = $Short.Split('\')
    $longNames = $Long.Split('\')
    if ($shortNames.Length -ne $longNames.Length) { return $false }
    for ($i = 0; $i -lt $shortNames.Length; $i++) {
        if ([string]::Equals($shortNames[$i], $longNames[$i], [StringComparison]::OrdinalIgnoreCase)) { continue }
        if ($shortNames[$i] -notmatch '\A(?<start>.+)~[0-9]+(?:\.[^.]*)?\z') { return $false }
        if (-not $longNames[$i].Replace(' ', '').Replace('.', '').StartsWith($Matches['start'], [StringComparison]::OrdinalIgnoreCase)) { return $false }
    }
    return $true
}

function Find-ShortPath {
    # The paths with a short (8.3) name in them that -Texts name, whole or with
    # other words around, each once: a List of @{ Text; Identity }. One is taken to
    # each character that can follow a path (Find-NamedProgram). One that names no
    # file (Get-ProgramIdentity) is left out. Pure.
    param($Texts, [string]$WindowsFolder)
    $found = [System.Collections.Generic.List[object]]::new()
    $met = [System.Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
    foreach ($text in $Texts) {
        if ($null -eq $text -or $text.IndexOf('~') -lt 0) { continue }
        foreach ($match in $NamedPathForm.Matches($text)) {
            $end = $match.Value.IndexOf('~')
            while ($end -ge 0) {
                $end = $match.Value.IndexOfAny($NamedPathEnds, $end + 1)
                $path = $match.Value
                if ($end -ge 0) { $path = $path.Substring(0, $end) }
                if ($path -notmatch '~[0-9]' -or -not $met.Add($path)) { continue }
                $identity = Get-ProgramIdentity -Text $path -WindowsFolder $WindowsFolder
                if ($null -ne $identity) { $found.Add(@{ Text = $path; Identity = $identity }) }
            }
        }
    }
    return ,$found
}

function Set-ShortPathNamed {
    # Puts ShortPathNamed on a line (-Lines: $Run.ProgramLines) with a long name
    # where a row of its installation names a short path that can be its file.
    # -Texts: Get-NamedText's.
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '',
        Justification = 'Changes hashtables in memory; changes nothing outside them.')]
    param($Lines, [hashtable]$Texts, [string]$WindowsFolder)
    foreach ($installation in 'current', 'previous') {
        $shortPaths = Find-ShortPath -Texts $Texts[$installation] -WindowsFolder $WindowsFolder
        if ($shortPaths.Count -eq 0) { continue }
        foreach ($line in $Lines) {
            $entry = $line['Entries'][0]
            if ($entry['Installation'] -cne $installation -or $entry['Text'] -match '~[0-9]') { continue }
            foreach ($short in $shortPaths) {
                if (-not (Test-ShortPathOf -Short $short['Identity']['Key'] -Long $entry['Identity']['Key'])) { continue }
                if (Test-SameVolume -One $short -Other $entry -WindowsFolder $WindowsFolder) { $line['ShortPathNamed'] = $true; break }
            }
        }
    }
}

function Set-MediumPath {
    # Puts MediumPaths on a line (-Lines: $Run.ProgramLines) of a ShimCache entry
    # SIGN.MEDIA=<number> <file>: each path of a drive letter, :\ and that file that
    # a row or an entry of its installation names, by letter: @{ Path; By }[], By 'a
    # row' where one does, else the entries' sources. Such a path can be the file of
    # the line, and of entries with other numbers too (the knowledge base, inferred).
    # None on the drive of the Windows folder, which no such entry is of. -Entries:
    # $Run.ProgramEntries, what came of each settled; -Texts: Get-NamedText's.
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '',
        Justification = 'Changes hashtables in memory; changes nothing outside them.')]
    param($Lines, $Entries, [hashtable]$Texts, [string]$WindowsFolder)
    foreach ($installation in 'current', 'previous') {
        $keys = [System.Collections.Generic.HashSet[string]]::new()
        $media = @(foreach ($line in $Lines) {
                $entry = $line['Entries'][0]
                if ($entry['Installation'] -cne $installation -or $entry['Text'] -notmatch '\ASIGN\.MEDIA=[0-9A-F]+ (?<file>.+)\z') { continue }
                $key = '\' + $Matches['file'].ToUpperInvariant()
                $null = $keys.Add($key)
                @{ Line = $line; File = $Matches['file']; Key = $key }
            })
        if ($media.Count -eq 0) { continue }
        $namedBy = @{}   # by key, each volume with what names the path on it
        foreach ($key in $keys) { $namedBy[$key] = [System.Collections.Generic.SortedDictionary[string, string]]::new([StringComparer]::Ordinal) }
        foreach ($entry in $Entries) {
            if ($entry['Installation'] -cne $installation -or $null -eq $entry['Identity'] -or -not $keys.Contains($entry['Identity']['Key'])) { continue }
            $by = $namedBy[$entry['Identity']['Key']]
            $volume = $entry['Identity']['Volume']
            if ($entry['Why'] -ceq 'row') { $by[$volume] = 'a row' }
            elseif (-not $by.ContainsKey($volume)) { $by[$volume] = $entry['Source'] }
            elseif ($by[$volume] -cne 'a row' -and ($by[$volume] -csplit ' and ') -cnotcontains $entry['Source']) { $by[$volume] += ' and ' + $entry['Source'] }
        }
        $named = Find-NamedProgram -Texts $Texts[$installation] -Keys $keys -WindowsFolder $WindowsFolder
        foreach ($key in $named.Keys) { foreach ($volume in $named[$key]) { $namedBy[$key][$volume] = 'a row' } }
        foreach ($medium in $media) {
            $by = $namedBy[$medium['Key']]
            $medium['Line']['MediumPaths'] = @(foreach ($volume in $by.Keys) {
                    if (-not $volume.StartsWith('drive|', [StringComparison]::Ordinal)) { continue }
                    $drive = $volume.Substring('drive|'.Length)
                    if ($WindowsFolder.StartsWith($drive, [StringComparison]::OrdinalIgnoreCase)) { continue }
                    @{ Path = $drive + '\' + $medium['File']; By = $by[$volume] }
                })
        }
    }
}

function Get-ProgramCaveat {
    # What one line of the programs output leaves open: string[]. First, that it
    # shows no run, and by when the file was there: of each source that tells it
    # the earliest such time. Of a ShimCache entry SIGN.MEDIA=<number> <file>, the
    # drives it can be of and what the number is (the knowledge base's, inferred).
    # Then what the rows have of a file that can be this one, and what the time of
    # PsExec's service file on a share most likely is. -KnownUtc: whether Amcache's
    # times are known to be UTC. Pure.
    param([hashtable]$Line, [bool]$KnownUtc)
    $caveats = [System.Collections.Generic.List[string]]::new()
    $entries = $Line['Entries']
    if ($entries[0]['Text'].Length -eq 0) { $caveats.Add('no run shown: a file of this SHA-1 was there, no path recorded') }
    elseif ($entries[0]['Text'].StartsWith('SIGN.MEDIA=', [StringComparison]::OrdinalIgnoreCase)) {
        $caveats.Add('no run shown: a file on a removable, optical or mapped network drive (which of them, and its letter, not recorded)')
        $caveats.Add('the number after SIGN.MEDIA= is made of file sizes: no serial number or ID of the medium')
        foreach ($medium in $Line['MediumPaths']) { $caveats.Add(('{0} can be this file (named by {1})' -f $medium['Path'], $medium['By'])) }
    } elseif (Test-PackagedAppFolder -Entry $entries[0]) {
        $caveats.Add('no run shown: the entry names a packaged app')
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
    if ($null -ne $Line['RunsElsewhere']) { $caveats.Add((Get-RunElsewhereText -Runs $Line['RunsElsewhere'])) }
    if ($Line['ShortPathNamed']) { $caveats.Add('a row names a short (8.3) path that can be this file') }
    foreach ($entry in $entries) {
        $more = @(
            if ($null -ne $entry['FolderModified']) { 'the app''s folder was last modified ' + (ConvertTo-TimeText -Time $entry['FolderModified'] -KnownUtc $true) }
            if ($null -ne $entry['Modified'] -and $PsExecServiceOnShare.IsMatch($entry['Text'])) {
                'file modified {0}: most likely when PsExec was used against {1}, by that host''s clock; from which host is not recorded' -f `
                (ConvertTo-TimeText -Time $entry['Modified'] -KnownUtc $true), $PsExecServiceOnShare.Match($entry['Text']).Groups['host'].Value
            }
            if ($entry['NamedAlone']) { $NamedAloneCaveat }
            if ($entry['Text'] -match '~[0-9]') { 'a short (8.3) name: a row can name the same file by its long one' }
            if ($entry['Hash'].Length -gt 0 -and -not $entry['WholeHash']) { 'SHA-1 of its first {0} bytes: {1}' -f (Format-Count $AmcacheHashedBytes), $entry['Hash'] }
            if ($entry['Original'].Length -gt 0) { 'original file name: ' + $entry['Original'] }
        )
        foreach ($text in $more) { if (-not $caveats.Contains($text)) { $caveats.Add($text) } }
    }
    return ,$caveats.ToArray()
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

function New-VolumeLetterTable {
    # What tells the drive letter of a device number at the time of a record
    # (src\VolumeLetters.cs), of one installation: from the starts of Windows and
    # the records Ntfs 98 of its own System log, the one New-HostClock takes, those
    # recovered left out, since starts between them can be gone. $null where that
    # log holds not both, or a System log is on more than one drive. Before the
    # host's clock is read ($Run.HostClock $null) by the times as written.
    # -RecordsByKind: $Run's. Pure.
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '',
        Justification = 'Makes an object in memory; changes nothing outside it.')]
    param($Run, $RecordsByKind, [string]$Installation)
    # By the files read, since one of two logs can hold neither kind.
    $logDrives = [System.Collections.Generic.HashSet[string]]::new()
    foreach ($file in $Run['FilesToRead']) {
        $drive = Get-SystemLogDrive -File $file -Installation $Installation
        if ($drive.Length -gt 0) { $null = $logDrives.Add($drive) }
    }
    if ($logDrives.Count -gt 1) { return $null }
    $ofKind = @{}
    foreach ($kind in 'Kernel-General 12', 'Ntfs 98') {
        if (-not $RecordsByKind.ContainsKey($kind)) { return $null }
        $ofKind[$kind] = @($RecordsByKind[$kind] | Where-Object { $_['Installation'] -ceq $Installation -and $_['Recovered'] -ceq '' })
    }
    $logs = Get-SystemLogFile -RecordsByKind $ofKind -LogReach $Run['LogReach'] -Installation $Installation
    $log = $null
    if ($logs.Count -eq 1) { $log = $logs[0] } elseif ($Installation -ceq 'current') { $log = $Run['LooseSystemLog'] }
    foreach ($kind in @($ofKind.Keys)) {
        $ofKind[$kind] = @($ofKind[$kind] | Where-Object { [object]::ReferenceEquals($_['File'], $log) })
        if ($ofKind[$kind].Count -eq 0) { return $null }
    }
    $clockPlaces = $null
    if ($null -ne $Run['HostClock']) { $clockPlaces = $CompiledHelperTypes['HostClockPlaces']::new($Run['HostClock']) }
    return $CompiledHelperTypes['VolumeLetters']::new($ofKind['Kernel-General 12'], $ofKind['Ntfs 98'], $clockPlaces)
}

function Get-WindowsPlace {
    # Where the Windows folder of one installation is, as its records of
    # Prefetch, BAM and SRUM name it, for Test-WindowsVolume: @{ Drive; Folder;
    # Letters; Volumes; OtherIds; UnknownForms }: 'C:'; the path after it,
    # '\Windows'; -Letters, New-VolumeLetterTable's, or $null; Get-WindowsVolume's,
    # and the two it fills. $null where -WindowsFolder is no folder on a drive.
    # -RecordsByKind: $Run's; those of -Installation alone tell. Pure.
    param($RecordsByKind, [string]$Installation, [string]$WindowsFolder, $Letters = $null)
    $split = Split-ProgramPath -Value $WindowsFolder.TrimEnd('\') -WindowsFolder ''
    if ($null -eq $split -or $split['Form'] -cne 'drive') { return $null }
    $ofOne = [System.Collections.Generic.Dictionary[string, object]]::new()
    foreach ($kind in 'Prefetch run', 'BAM value', 'SRUM use in a period') {
        if ($RecordsByKind.ContainsKey($kind)) { $ofOne[$kind] = @($RecordsByKind[$kind] | Where-Object { $_['Installation'] -ceq $Installation }) }
    }
    $place = @{
        Drive = $split['Volume']; Folder = $split['Path']; Letters = $Letters; Volumes = $null
        OtherIds = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::OrdinalIgnoreCase); UnknownForms = [System.Collections.Generic.List[string]]::new()
    }
    $place['Volumes'] = Get-WindowsVolume -RecordsByKind $ofOne -WindowsFolder $WindowsFolder -Letters $Letters -OtherIds $place['OtherIds'] -UnknownForms $place['UnknownForms']
    return $place
}

function Test-WindowsVolume {
    # Whether the volume in front of a record's path is Windows' own: $true,
    # $false, or $null where two volumes could be it (src\WindowsPlace.cs, the one
    # test of it). -Split: Split-ProgramPath's of the path; -Place: Get-WindowsPlace's
    # of the record's installation. Pure.
    param([hashtable]$Record, [hashtable]$Split, [hashtable]$Place)
    return $CompiledHelperTypes['WindowsPlace']::HasVolume($Record, $Split['Form'], $Split['Volume'], $Place)
}

function Test-WindowsProgram {
    # Whether a path that -Record gives is one of -Programs (paths below the
    # Windows folder) in the folder -Place gives (Get-WindowsPlace), on its
    # volume. No where the place, or its volume, is not known
    # (src\WindowsPlace.cs). Pure.
    param([hashtable]$Record, [string]$Path, $Programs, [hashtable]$Place)
    return $CompiledHelperTypes['WindowsPlace']::Holds($Record, $Path, $Programs, $Place)
}

function Test-PathInPlace {
    # Whether a program's path as -Record gives it matches -Pattern, of the path
    # below the drive, {Windows} the Windows folder, letter case aside, and is on
    # that folder's volume. -Place: Get-WindowsPlace's; no where it is $null or
    # the volume is not known. Pure.
    param([hashtable]$Record, [string]$Path, [string]$Pattern, [hashtable]$Place)
    if ($null -eq $Place) { return $false }
    $split = Split-ProgramPath -Value $Path -WindowsFolder ($Place['Drive'] + $Place['Folder'])
    if ($null -eq $split -or -not (Test-WindowsVolume -Record $Record -Split $split -Place $Place)) { return $false }
    $resolved = $Pattern.Replace('{Windows}', [regex]::Escape($Place['Folder']))
    return [regex]::IsMatch($split['Path'], $resolved, 'IgnoreCase, CultureInvariant')
}

function Get-WindowsPlaceByInstallation {
    # Get-WindowsPlace's of each installation, by its name; none where -Run
    # holds no host facts, or there are no records by kind. -RecordsByKind: $Run's,
    # given where $Run does not hold them yet. Pure.
    param($Run, $RecordsByKind = $Run['RecordsByKind'])
    $places = @{}
    if ($null -eq $RecordsByKind -or $null -eq $Run['HostFacts']) { return $places }
    $folderOf = @{
        current  = [string]$Run['HostFacts']['SystemRoot']
        previous = [string](Get-PreviousSystemRoot -Readings $Run['HiveReadings'] -Records $Run['HiveRecords'])
    }
    foreach ($installation in $folderOf.Keys) {
        $places[$installation] = $null
        if ($folderOf[$installation] -ceq '') { continue }
        $letters = New-VolumeLetterTable -Run $Run -RecordsByKind $RecordsByKind -Installation $installation
        $places[$installation] = Get-WindowsPlace -RecordsByKind $RecordsByKind -Installation $installation -WindowsFolder $folderOf[$installation] -Letters $letters
    }
    return $places
}

function Get-UnknownVolumeCount {
    # How many records of each source name a program below the Windows folder of
    # -Installation on a volume that two could be (Test-WindowsVolume): an ordered
    # dictionary of 'Prefetch', 'BAM' and 'SRUM', without those of none.
    # -RecordsByKind: $Run's; -Place: Get-WindowsPlace's, or $null. Pure.
    param($RecordsByKind, [string]$Installation, [hashtable]$Place)
    $counts = [ordered]@{}
    if ($null -eq $Place -or $Place['UnknownForms'].Count -eq 0) { return $counts }
    foreach ($kind in 'Prefetch run', 'BAM value', 'SRUM use in a period') {
        if (-not $RecordsByKind.ContainsKey($kind)) { continue }
        $count = 0
        foreach ($record in $RecordsByKind[$kind]) {
            if ($record['Installation'] -cne $Installation) { continue }
            $split = Split-ProgramPath -Value (Get-RecordProgram -Record $record) -WindowsFolder ($Place['Drive'] + $Place['Folder'])
            if ($null -eq $split -or -not $split['Path'].StartsWith($Place['Folder'] + '\', [StringComparison]::OrdinalIgnoreCase)) { continue }
            if ($null -eq (Test-WindowsVolume -Record $record -Split $split -Place $Place)) { $count++ }
        }
        if ($count -gt 0) { $counts[$kind.Substring(0, $kind.IndexOf(' '))] = $count }
    }
    return $counts
}

function Test-ProvedPath {
    # Whether the path a record gives (Get-RecordProgram) is the program's: a
    # Prefetch file's only where the file's hash proves it. Pure.
    param([hashtable]$Record)
    if ($Record['Kinds'] -cnotcontains 'Prefetch run') { return $true }
    return [string]::Equals($Record['Fields']['PathValidated'], 'True', [StringComparison]::Ordinal)
}

function Get-WindowsVolume {
    # What the records of one installation call the volume of its Windows folder,
    # for a record whose own time does not tell (Test-WindowsVolume): a
    # HashSet[string] of a device's name and of IDs.
    # An ID is a volume's until it is formatted: Windows' are those that a file of
    # Prefetch ties to the folder's letter, by its hash and the time of a run
    # (VolumeLetters.cs), and then no other. With none so tied, and of a device's
    # name always, it is the one that programs in that folder are on, those left
    # out that -Letters shows on another letter. Of SRUM, which names a volume by
    # its device alone, only the uses of $WindowsVolumeUse tell. Where, by either
    # form, such programs are on two volumes, none of the two forms is known, bar
    # the IDs so tied; nor is the device where -Letters ever gives its number
    # another letter, or its letter another number. Never by which has more.
    # A path not proved (Test-ProvedPath) shows no volume, and nothing does with no
    # Windows folder known.
    # -RecordsByKind: by kind, as $Run's. -Letters: New-VolumeLetterTable's, or
    # $null. -OtherIds: takes the IDs shown to be another letter's; -UnknownForms:
    # 'device' and 'id', each that two volumes leave unknown.
    param($RecordsByKind, [string]$WindowsFolder, $Letters = $null,
        [System.Collections.Generic.HashSet[string]]$OtherIds = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::OrdinalIgnoreCase),
        [System.Collections.Generic.List[string]]$UnknownForms = [System.Collections.Generic.List[string]]::new())
    $volumes = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::OrdinalIgnoreCase)
    if ($WindowsFolder -ceq '') { return ,$volumes }
    $letter = $WindowsFolder.Substring(0, 2)
    $folder = $WindowsFolder.Substring(2).TrimEnd('\') + '\'
    $programsOfUses = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::OrdinalIgnoreCase)
    foreach ($program in $WindowsVolumeUse['Programs']) { $null = $programsOfUses.Add($folder.TrimEnd('\') + $program) }
    $tiedIds = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::OrdinalIgnoreCase)
    $found = @{
        device = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::OrdinalIgnoreCase)
        id     = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::OrdinalIgnoreCase)
    }
    foreach ($kind in 'Prefetch run', 'BAM value', 'SRUM use in a period') {
        if (-not $RecordsByKind.ContainsKey($kind)) { continue }
        $isUse = $kind -ceq $WindowsVolumeUse['RecordKind']
        foreach ($record in $RecordsByKind[$kind]) {
            if ($isUse -and -not [string]::Equals($record['Fields']['Sid'], $WindowsVolumeUse['Sid'], [StringComparison]::Ordinal)) { continue }
            if (-not (Test-ProvedPath -Record $record)) { continue }
            $split = Split-ProgramPath -Value (Get-RecordProgram -Record $record) -WindowsFolder $WindowsFolder
            if ($null -eq $split -or -not $found.ContainsKey($split['Form'])) { continue }
            if ($null -ne $Letters -and $split['Form'] -ceq 'id' -and -not $tiedIds.Contains($split['Volume'])) {
                $told = $Letters.HadLetterByHash($record, $split['Path'], $letter)
                if ($told) { $null = $tiedIds.Add($split['Volume']) } elseif ($null -ne $told) { $null = $OtherIds.Add($split['Volume']) }
            }
            if ($isUse) { $tells = $programsOfUses.Contains($split['Path']) }
            else { $tells = $split['Path'].StartsWith($folder, [StringComparison]::OrdinalIgnoreCase) }
            if (-not $tells) { continue }
            if ($null -ne $Letters -and $split['Form'] -ceq 'device' -and $Letters.HadLetter($record, $split['Volume'], $letter) -eq $false) { continue }
            $null = $found[$split['Form']].Add($split['Volume'])
        }
    }
    $OtherIds.ExceptWith($tiedIds)
    $ids = $found['id']
    $ids.ExceptWith($OtherIds)
    if ($tiedIds.Count -gt 0) { $ids = $tiedIds }
    $devices = $found['device']
    $onTwo = $devices.Count -gt 1 -or ($tiedIds.Count -eq 0 -and $ids.Count -gt 1)
    $isDeviceKnown = -not $onTwo
    if ($null -ne $Letters) { foreach ($device in $devices) { if ($Letters.IsPairedOtherwise($device, $letter)) { $isDeviceKnown = $false } } }
    if ($isDeviceKnown) { $volumes.UnionWith($devices) } else { $UnknownForms.Add('device') }
    if ($tiedIds.Count -gt 0 -or -not $onTwo) { $volumes.UnionWith($ids) } else { $UnknownForms.Add('id') }
    return ,$volumes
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
