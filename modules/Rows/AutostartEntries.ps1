# SPDX-License-Identifier: 0BSD
# Copyright (C) 2026 by outis
#
# Functions of noctuary, read by noctuary.ps1; not a script to run.

# The noise rules of the autostart entries output, as its noise file names them.
$OrdinaryEntryRule = 'as on a clean install'
$DesktopIniRule = 'desktop.ini, which Windows puts in each Startup folder'

# What a mark in $OrdinaryAutostartEntries stands for; <user> is the profile's own.
$OrdinaryMarks = @{ '<version>' = '[0-9]+(?:\.[0-9]+){3}(?:_[0-9])?'; '<32 hex digits>' = '[0-9a-f]{32}' }

# The hives, by their path, whose entries start nothing: Windows' own copies, and
# a service account's, which logs on to no desktop.
$IdleHiveForm = '\\RegBack\\|\\ServiceProfiles\\|\\config\\systemprofile\\'

function Get-AutostartFact {
    # The batch file's entries that autostart entries are read from, string[]: a
    # folder's '' is none. Pure.
    return [string[]]@('StartupApproved'; foreach ($place in $AutostartPlaces) { if ($place['Fact'] -cne '') { $place['Fact'] } })
}

function Get-AutostartPlace {
    # The place ($AutostartPlaces) that a value's key is of, and the key below it:
    # @{ Place; Below }; $null where none is. -Key: below the hive's root. Pure.
    param([string]$Hive, [string]$Fact, [string]$Key, [string]$ValueName)
    $ofKey = $null
    foreach ($place in $AutostartPlaces) {
        if ($place['Hive'] -cne $Hive -or $place['Fact'] -cne $Fact) { continue }
        $below = ''
        if (-not [string]::Equals($Key, $place['Key'], [StringComparison]::OrdinalIgnoreCase)) {
            if ($place['Below'] -ceq 'none' -or -not $Key.StartsWith($place['Key'] + '\', [StringComparison]::OrdinalIgnoreCase)) { continue }
            $below = $Key.Substring($place['Key'].Length + 1)
            if ($place['Below'] -ceq 'one key' -and $below.Contains('\')) { continue }
        }
        $found = @{ Place = $place; Below = $below }
        if ($place['ValueNamed'] -ceq '' -or [string]::Equals($ValueName, $place['ValueNamed'], [StringComparison]::OrdinalIgnoreCase)) { return $found }
        $ofKey = $found
    }
    return $ofKey
}

function Get-SwitchedOffText {
    # What a value of StartupApproved says of its entry, '' where it is on (the
    # knowledge base, inferred): a first byte of 01 or 03 is off, since the time in
    # the last 8 bytes; another odd one most likely off, its time not known. -Data:
    # RECmd's, hex pairs joined by hyphens. Pure.
    param([string]$Data)
    if ($Data -cnotmatch '\A[0-9A-F]{2}(?:-[0-9A-F]{2})*\z') { return 'not known: its value in StartupApproved is in no form known' }
    $bytes = [byte[]]@(foreach ($pair in $Data.Split('-')) { [Convert]::ToByte($pair, 16) })
    if (($bytes[0] -band 1) -eq 0) { return '' }
    if ($bytes[0] -ne 1 -and $bytes[0] -ne 3) { return 'most likely; since when is not known' }
    $ticks = [long]0
    if ($bytes.Length -ge 12) { $ticks = [BitConverter]::ToInt64($bytes, $bytes.Length - 8) }
    if ($ticks -le 0 -or $ticks -gt [DateTime]::MaxValue.ToFileTimeUtc()) { return 'since when is not known' }
    return 'since ' + (ConvertTo-TimeText -Time ([DateTime]::FromFileTimeUtc($ticks)) -KnownUtc $true)
}

function Get-SwitchKey {
    # The key a value of StartupApproved and its entry share: the installation, the
    # user ('' for the machine), the list and the entry's name. Pure.
    param([hashtable]$File, $User, [string]$List, [string]$Name)
    $folder = ''
    if ($null -ne $User) { $folder = $User['Folder'] }
    return ($File['Installation'], $folder, $List, $Name -join "`n").ToUpperInvariant()
}

function Test-PastValue {
    # Whether a value of the registry (New-ToolRecord's) is none the key has now:
    # deleted, or there only before the hive's transaction logs. Pure.
    param([hashtable]$Record)
    return [bool]$Record['Values']['Deleted'] -or $Record['ValueSource'] -ceq $HiveValueSources['BeforeLogs']
}

function New-AutostartEntry {
    # One autostart entry, for the output and for what later rests on it:
    #   Place, PlaceText   its row of $AutostartPlaces, and where it is in words
    #   Name, Command      a file's command its path, a shortcut's its target and arguments
    #   Texts              what the case indicators are put to
    #   StartsAt           what starts it
    #   User               Get-HiveUser's, $null where the place is the machine's
    #   File, Records      the hive or file it is of, and its records (New-ToolRecord)
    #   KeyWritten         when its key was last written, '' for a file
    #   FileCreated        when its file was created, '' for a registry value
    #   SwitchedOff        Get-SwitchedOffText's, for a file 'most likely' before it
    #   Caveats            a List
    #   IsPast             whether its value is Test-PastValue's: what other values say now is then not of it
    #   Ordinary           the noise rule it falls under, '' for none
    #   DroppedBy, Matches as a row's, Invoke-AutostartSign's
    #   Starts             a List of the starts it can have caused (Add-AutostartStartRecord)
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '',
        Justification = 'Makes a hashtable in memory; changes nothing outside it.')]
    param([hashtable]$Place, [string]$PlaceText, [string]$Name, [string]$Command, [hashtable]$File, $User, [object[]]$Records)
    $startsAt = $Place['StartsAt']
    if ($null -ne $User -and $User['Folder'] -eq 'Default') { $startsAt = 'nothing here: each new user''s profile takes it over' }
    if ($File['Installation'] -ceq 'previous') { $startsAt = 'nothing: of the installation before (Windows.old)' }
    $entry = @{ Place = $Place; PlaceText = $PlaceText; Name = $Name; Command = $Command; Texts = [string[]]@($Name, $Command); StartsAt = $startsAt; User = $User; File = $File
        Records = [System.Collections.Generic.List[object]]::new($Records); KeyWritten = ''; FileCreated = ''; SwitchedOff = ''; Caveats = [System.Collections.Generic.List[string]]::new()
        IsPast = $false; Ordinary = ''; DroppedBy = ''; Matches = $NoObjects; Starts = [System.Collections.Generic.List[object]]::new() }
    if ($Place['Caveat'] -cne '') { $entry['Caveats'].Add($Place['Caveat']) }
    return $entry
}

function Read-AutostartValue {
    # The entries of the registry, from -HiveRecords, added to -Entries, each value
    # counted in -Counts by what became of it; StartupApproved's are kept in
    # -Switches by Get-SwitchKey, one of now before one of the past.
    param([object[]]$HiveRecords, $Entries, [hashtable]$Counts, $Switches)
    $facts = [System.Collections.Generic.HashSet[string]]::new([string[]]@(Get-AutostartFact))
    $users = @{}
    $ofKey = [System.Collections.Generic.Dictionary[string, object]]::new([StringComparer]::Ordinal) # the other values of an entry's key, kept as -Switches
    $withOthers = [System.Collections.Generic.List[object]]::new()
    foreach ($record in $HiveRecords) {
        $values = $record['Values']
        $fact = [string]$values['Category']
        $name = [string]$values['ValueName']
        if (-not $facts.Contains($fact) -or $name.Length -eq 0) { continue }
        $Counts['Read']++
        $file = $record['File']
        $path = [string]$file['HostPath']
        if ($path -eq '') { $path = '\' + ([string]$file['StoredName']).Replace('/', '\') }
        if ($path -match $IdleHiveForm) { $Counts['Idle']++; continue }
        $hive = [string]$values['HiveType']
        $user = $null
        if ($hive -ceq 'NtUser') {
            if (-not $users.ContainsKey($file['InputPath'])) { $users[$file['InputPath']] = Get-HiveUser -File $file -HiveRecords $HiveRecords }
            $user = $users[$file['InputPath']]
        }
        $key = [string]$values['KeyPath']
        $key = $key.Substring($key.IndexOf('\') + 1)
        $isPast = Test-PastValue -Record $record
        $data = [string]$values['ValueData']
        if ($fact -ceq 'StartupApproved') {
            $Counts['State']++
            $switchKey = Get-SwitchKey -File $file -User $user -List $key.Substring($key.LastIndexOf('\') + 1) -Name $name
            if (-not $isPast -or -not $Switches.ContainsKey($switchKey)) { $Switches[$switchKey] = $record }
            continue
        }
        $found = Get-AutostartPlace -Hive $hive -Fact $fact -Key $key -ValueName $name
        if ($null -eq $found) { continue } # on no line, which the output's count shows
        $place = $found['Place']
        if ($place['ValueNamed'] -cne '' -and -not [string]::Equals($name, $place['ValueNamed'], [StringComparison]::OrdinalIgnoreCase)) {
            $Counts['State']++
            $otherKey = ($file['InputPath'], $key, $name -join "`n").ToUpperInvariant()
            if (-not $isPast -or -not $ofKey.ContainsKey($otherKey)) { $ofKey[$otherKey] = $record }
            continue
        }
        if ($data.Trim().Length -eq 0) { $Counts['NoCommand']++; continue }
        $Counts['OnLine']++
        $root = 'HKLM\SOFTWARE\'
        if ($hive -ceq 'NtUser') { $root = 'HKCU\' }
        $called = $name
        if ($place['Below'] -ceq 'one key' -or $place['ValueNamed'] -ceq 'Script') { $called = $found['Below'] }
        $entry = New-AutostartEntry -Place $place -PlaceText ($root + $key) -Name $called -Command $data -File $file -User $user -Records @($record)
        $entry['KeyWritten'] = [string]$record['TimeText']
        $entry['Key'] = $key
        $entry['ValueName'] = $name
        $entry['IsPast'] = $isPast
        if ($values['Deleted']) { $entry['Caveats'].Add('deleted from the key, recovered by RECmd') }
        elseif ($record['ValueSource'] -ceq $HiveValueSources['BeforeLogs']) { $entry['Caveats'].Add('gone or changed once the hive''s transaction logs are applied') }
        elseif ($record['ValueSource'] -ceq $HiveValueSources['WithoutLogs']) { $entry['Caveats'].Add('the hive was read without its transaction logs: a later change can be missing') }
        elseif ($record['ValueSource'] -ceq $HiveValueSources['NotDetermined']) { $entry['Caveats'].Add('whether the hive''s transaction logs change it is not known') }
        $Entries.Add($entry)
        if ($place['Below'] -cne 'none' -and $place['ValueNamed'] -cne '') { $withOthers.Add($entry) }
    }
    # What the other values of its key say of an entry, once all are read.
    foreach ($entry in $withOthers) {
        $above = $entry['File']['InputPath'], $entry['Key'] -join "`n"
        if ($entry['Place']['ValueNamed'] -ceq 'StubPath') {
            $installed = $null
            if (-not $ofKey.TryGetValue(($above + "`nIsInstalled").ToUpperInvariant(), [ref]$installed)) { continue }
            if ($entry['IsPast']) { $entry['Caveats'].Add('whether its IsInstalled was 0 then is not known') }
            elseif (-not (Test-PastValue -Record $installed) -and [string]$installed['Values']['ValueData'] -ceq '0') {
                $entry['Caveats'].Add('most likely not started: its IsInstalled is 0')
                $entry['Records'].Add($installed)
            }
            continue
        }
        $parameters = $null
        $hasParameters = $ofKey.TryGetValue(($above + "`nParameters").ToUpperInvariant(), [ref]$parameters)
        if ($hasParameters -and $entry['IsPast']) { $entry['Caveats'].Add('its parameters then are not known') }
        elseif ($hasParameters -and -not (Test-PastValue -Record $parameters) -and [string]$parameters['Values']['ValueData'] -ne '') {
            $entry['Command'] += ' ' + $parameters['Values']['ValueData']
            $entry['Texts'] = [string[]]@($entry['Name'], $entry['Command'])
            $entry['Records'].Add($parameters)
        }
        foreach ($start in $PolicyScriptStarts) {
            if (-not $entry['Name'].StartsWith($start['Key'] + '\', [StringComparison]::OrdinalIgnoreCase) -or $entry['StartsAt'] -cne $entry['Place']['StartsAt']) { continue }
            $entry['StartsAt'] = $start['StartsAt']
            if ($null -ne $entry['User']) { $entry['StartsAt'] = $start['OfUser'] }
        }
    }
}

function New-StartupFileEntry {
    # The entry of a file in a Startup folder; $null for one of a service account.
    # -Item: a shortcut's, of $Run.OpenedItems, with its record, $null where LECmd
    # gave nothing of it, and for any other file.
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '',
        Justification = 'Makes a hashtable in memory; changes nothing outside it.')]
    param([hashtable]$File, $Item, [object[]]$HiveRecords)
    $path = [string]$File['HostPath']
    if ($path -eq '') { $path = $File['InputPath'] }
    if ($path -match $IdleHiveForm) { return $null }
    $folder = $path.Substring(0, $path.LastIndexOf('\'))
    $name = $path.Substring($folder.Length + 1)
    $ofUser = $folder -match '\\Users\\[^\\]+\\'
    $place = @($AutostartPlaces | Where-Object { $_['Hive'] -ceq 'folder' -and $_['Key'].StartsWith('AppData', [StringComparison]::Ordinal) -eq $ofUser })[0]
    $user = $null
    if ($ofUser) { $user = Get-HiveUser -File $File -HiveRecords $HiveRecords }
    $command = $path
    $texts = [string[]]@($name, $path)
    $records = $NoObjects
    if ($null -ne $Item) {
        $records = [object[]]@($Item['Record'])
        $target = Get-ShortcutTarget -Values $Item['Record']['Values']
        $arguments = [string]$Item['Record']['Values']['Arguments']
        $command = ($target + ' ' + $arguments).Trim()
        $texts = [string[]]@(@($name, $path, $target, $arguments, $command) | Where-Object { $_ -ne '' })
        if ($command -eq '') { $command = 'not known: LECmd gives the shortcut no target' }
    } elseif ($File['Role'] -ceq 'shortcut file') {
        $command = 'not known: LECmd gave nothing of the shortcut'
    }
    $entry = New-AutostartEntry -Place $place -PlaceText $folder -Name $name -Command $command -File $File -User $user -Records $records
    $entry['Texts'] = $texts
    if ($null -ne $File['HostTimes'] -and $null -ne $File['HostTimes']['Created']) { $entry['FileCreated'] = ConvertTo-TimeText -Time $File['HostTimes']['Created'] -KnownUtc $true }
    if ($name -eq 'desktop.ini') {
        $entry['Ordinary'] = $DesktopIniRule
        $entry['Caveats'].Add('most likely starts nothing; whether it has its attributes Hidden and System is not read')
    }
    return $entry
}

function Get-OrdinaryForm {
    # A name or a command of $OrdinaryAutostartEntries as the pattern of a whole
    # text. -UserFolder: the folder name of the profile, for <user>. Pure.
    param([string]$Text, [string]$UserFolder)
    $pieces = foreach ($piece in [regex]::Split($Text, '(<[^>]+>)')) {
        if ($piece -ceq '<user>') { [regex]::Escape($UserFolder) }
        elseif ($OrdinaryMarks.ContainsKey($piece)) { $OrdinaryMarks[$piece] }
        else { [regex]::Escape($piece) }
    }
    return '\A' + (-join $pieces) + '\z'
}

function Test-OrdinaryAutostartEntry {
    # Whether a clean install of the host's release has the entry: its place, name
    # and whole command, in any letter case. On a release whose clean install was
    # not read, or not known, one that any release has is ordinary too, but a user's
    # own, of Windows clients alone, only where the host is known to be one.
    # -Release: $Run.HostFacts['Release']; -IsClient: whether it is known to be one. Pure.
    param([hashtable]$Entry, [string]$Release, [bool]$IsClient)
    $user = ''
    if ($null -ne $Entry['User']) { $user = $Entry['User']['Folder'] }
    $options = [System.Text.RegularExpressions.RegexOptions]'IgnoreCase, CultureInvariant'
    # Which release Windows.old is of is not read.
    $isRead = $Entry['File']['Installation'] -cne 'previous' -and $AutostartReleasesRead -ccontains $Release
    foreach ($row in $OrdinaryAutostartEntries) {
        if ($row['Place'] -cne $Entry['Place']['Place'] -or -not [regex]::IsMatch($Entry['Name'], (Get-OrdinaryForm -Text $row['Name'] -UserFolder $user), $options)) { continue }
        if ($isRead -and $row['Releases'] -cnotcontains $Release) { continue }
        if (-not $isRead -and $null -ne $Entry['User'] -and -not $IsClient) { continue }
        if ([regex]::IsMatch($Entry['Command'], (Get-OrdinaryForm -Text $row['Command'] -UserFolder $user), $options)) { return $true }
    }
    return $false
}

function Add-AutostartEntryRecord {
    # Gathers the autostart entries, $Run.AutostartEntries (New-AutostartEntry's),
    # from the registry's values and the files in the Startup folders, and counts
    # the values by what became of them, $Run.AutostartCounts. This build adds no
    # record of one to -Records or -RecordsByKind.
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSReviewUnusedParameter', '',
        Justification = 'Given to every part that adds records (Invoke-RecordKind).')]
    param([hashtable]$Run, $Records, $RecordsByKind, $TimesNotRead, $TracesByKind)
    $entries = [System.Collections.Generic.List[object]]::new()
    $counts = @{ Read = 0; OnLine = 0; State = 0; NoCommand = 0; Idle = 0; FilesRead = 0; FilesOnLine = 0; FilesIdle = 0 }
    $switches = [System.Collections.Generic.Dictionary[string, object]]::new([StringComparer]::Ordinal)
    Read-AutostartValue -HiveRecords $Run.HiveRecords -Entries $entries -Counts $counts -Switches $switches
    # Of each shortcut chosen, whatever LECmd made of it; one it wrote twice, which
    # fails Processing, by the first.
    $itemOf = [System.Collections.Generic.Dictionary[object, object]]::new()
    foreach ($item in $Run.OpenedItems) { if (-not $itemOf.ContainsKey($item['Record']['File'])) { $itemOf[$item['Record']['File']] = $item } }
    $files = @(foreach ($file in $Run.FilesToRead) {
            $path = [string]$file['HostPath']
            if ($file['Role'] -ceq 'shortcut file' -and $path -ne '' -and $path.Substring(0, $path.LastIndexOf('\')) -match $StartupFolderForm) { $file }
        }) + @($Run.StartupFiles)
    $counts['FilesRead'] = $files.Count
    foreach ($file in $files) {
        $item = $null
        $null = $itemOf.TryGetValue($file, [ref]$item)
        $entry = New-StartupFileEntry -File $file -Item $item -HiveRecords $Run.HiveRecords
        if ($null -eq $entry) { $counts['FilesIdle']++; continue }
        $counts['FilesOnLine']++
        $entries.Add($entry)
    }
    $release = [string]$Run.HostFacts['Release']
    # A build between two releases has neither's name, and is of their line.
    $line = @(@($release) + @($Run.HostFacts['Between']) | Where-Object { $_ })
    $isClient = $line.Count -gt 0 -and (Test-ClientRelease -Release $line[0])
    foreach ($entry in $entries) {
        if ($entry['Place']['Approved'] -cne '') {
            $switch = $null
            if ($switches.TryGetValue((Get-SwitchKey -File $entry['File'] -User $entry['User'] -List $entry['Place']['Approved'] -Name $entry['Name']), [ref]$switch)) {
                if ($entry['IsPast']) { $entry['Caveats'].Add('whether it was switched off then is not known') }
                if ($entry['IsPast'] -or (Test-PastValue -Record $switch)) { $switch = $null }
            }
            if ($null -ne $switch) {
                $said = Get-SwitchedOffText -Data ([string]$switch['Values']['ValueData'])
                # That the list works so on a Startup folder's file was not run.
                if ($entry['Place']['Hive'] -ceq 'folder' -and $said.StartsWith('since', [StringComparison]::Ordinal)) { $said = 'most likely, ' + $said }
                $entry['SwitchedOff'] = $said
                if ($said -cne '') { $entry['Records'].Add($switch) }
            }
        }
        if ($entry['Ordinary'] -ceq '' -and (Test-OrdinaryAutostartEntry -Entry $entry -Release $release -IsClient $isClient)) { $entry['Ordinary'] = $OrdinaryEntryRule }
    }
    $Run.AutostartEntries = $entries
    $Run.AutostartCounts = $counts
    $facts = @(Get-AutostartFact)
    $reason = 'of autostart entries, which have an output of their own'
    Add-OpenedCount -Run $Run -Reason $reason -Records @($Run.HiveRecords | Where-Object { $facts -ccontains $_['Values']['Category'] -and ([string]$_['Values']['ValueName']).Length -gt 0 })
    if ($Run.StartupFiles.Count -gt 0) { $Run.OpenedCounts[$reason] += $Run.StartupFiles.Count }
}
