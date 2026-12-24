# SPDX-License-Identifier: 0BSD
# Copyright (C) 2026 by outis
#
# Functions of noctuary, read by noctuary.ps1; not a script to run.

# The launches users asked for in the shell: the values of UserAssist and the
# entries of RecentApps, which RECmd gives with the others of a user's
# NTUSER.DAT. Each names what was launched and when it was last asked for; not
# that the program started. What is said of them here is the knowledge base's
# at e3cb202b, inferred.

# The GUIDs that stand for a folder in front of a program's path. Of: whose
# path the folder's is, a Name of Get-KnownFolder; Below: the rest of it.
$ProgramFolderGuids = @{
    '{1AC14E77-02E7-4E5D-B744-2EB1AE5198B7}' = @{ Of = 'Windows'; Below = '\System32' }
    '{D65231B0-B2F1-4857-A4CE-A8E7C6EA7D27}' = @{ Of = 'Windows'; Below = '\SysWOW64' }
    '{F38BF404-1D43-42F2-9305-67DE0B28FC23}' = @{ Of = 'Windows'; Below = '' }
    '{6D809377-6AF0-444B-8957-A3773F02200E}' = @{ Of = 'ProgramFilesDir'; Below = '' }
    '{7C5A40EF-A0FB-4BFC-874A-C0F2E0B9FA8E}' = @{ Of = 'ProgramFilesDir (x86)'; Below = '' }
}

function Get-KnownFolder {
    # The examined host's folders that $ProgramFolderGuids needs, by name; one
    # the input does not give is left out. -WindowsFolder: the host facts', ''
    # for none; the others are the current installation's. Pure.
    param([object[]]$HiveRecords, [string]$WindowsFolder)
    $folders = @{}
    if ($WindowsFolder -cne '') { $folders['Windows'] = $WindowsFolder.TrimEnd('\') }
    foreach ($record in $HiveRecords) {
        $values = $record['Values']
        if ($values['Category'] -cne 'program folders' -or $values['Deleted'] -or $record['File']['Installation'] -ceq 'previous') { continue }
        $path = [string]$values['ValueData']
        if ($path -match '\A[A-Za-z]:\\' -and -not $folders.ContainsKey([string]$values['ValueName'])) { $folders[[string]$values['ValueName']] = $path.TrimEnd('\') }
    }
    return $folders
}

function Resolve-ProgramFolder {
    # A program's path with the GUID in front replaced by the folder it stands
    # for (-Folders, Get-KnownFolder's). As it is where the GUID is none of
    # those or its folder is not known: such a path has no volume in front, so
    # no join compares it (Split-ProgramPath). Pure.
    param([string]$Path, [hashtable]$Folders)
    if ($Path -notmatch '\A(?<guid>\{[0-9A-Fa-f-]{36}\})(?<rest>\\.*)\z') { return $Path }
    $folder = $ProgramFolderGuids[$Matches['guid']]
    if ($null -eq $folder -or -not $Folders.ContainsKey($folder['Of'])) { return $Path }
    return $Folders[$folder['Of']] + $folder['Below'] + $Matches['rest']
}

function Get-HiveUser {
    # Whose hive a file is: @{ Folder; Sid }. Folder: the profile's folder name
    # on the host, the same below Windows.old, so that two copies of one user's
    # hive have one; of a loose file its path in the input. Sid: the one SID
    # whose profile that folder is by the profile list of the same
    # installation, '' where the input does not show one alone. Pure.
    param([hashtable]$File, [object[]]$HiveRecords)
    if ([string]$File['HostPath'] -notmatch '\A[A-Za-z]:(?:\\Windows\.old)?(?<profile>\\Users\\(?<name>[^\\]+))\\') { return @{ Folder = $File['InputPath']; Sid = '' } }
    $user = @{ Folder = $Matches['name']; Sid = '' }
    $profilePath = $Matches['profile']
    $sids = [System.Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
    foreach ($record in $HiveRecords) {
        $values = $record['Values']
        if ($values['Category'] -cne 'profiles' -or $values['Deleted']) { continue }
        if (($record['File']['Installation'] -ceq 'previous') -ne ($File['Installation'] -ceq 'previous')) { continue }
        # The drive is a letter or Windows' variable for the system's.
        if ([string]$values['ValueData'] -notmatch '\A(?:[A-Za-z]:|%SystemDrive%)(?<listed>\\.*?)\\?\z') { continue }
        if (-not [string]::Equals($Matches['listed'], $profilePath, [StringComparison]::OrdinalIgnoreCase)) { continue }
        if ([string]$values['KeyPath'] -match '\\(?<sid>S-1-[0-9-]+)\z') { $null = $sids.Add($Matches['sid']) }
    }
    if ($sids.Count -eq 1) { $user['Sid'] = @($sids)[0] }
    return $user
}

function ConvertFrom-FileTimeNumber {
    # The time a FILETIME stands for, in UTC, or $null for 0 and for a number
    # no DateTime can hold. Pure.
    param([long]$Number)
    if ($Number -le 0 -or $Number -gt [DateTime]::MaxValue.ToFileTimeUtc()) { return $null }
    return [DateTime]::FromFileTimeUtc($Number)
}

function Get-UserAssistLaunch {
    # What one value of UserAssist holds: @{ Name; Time; Count }. Name: the
    # value's, decoded from ROT13. Time: when the launch was last asked for,
    # $null where the value holds no launch's time, which is one in whole
    # milliseconds. Count: how often one was. Of the 72 bytes, the count is a
    # number of 32 bits from byte 4, the time a FILETIME from byte 60.
    # -Values: the line's of RECmd's. Pure.
    param([hashtable]$Values)
    $name = -join @(foreach ($character in ([string]$Values['ValueName']).ToCharArray()) {
        $code = [int]$character
        if ($code -ge 65 -and $code -le 90) { [char](65 + ($code - 65 + 13) % 26) }
        elseif ($code -ge 97 -and $code -le 122) { [char](97 + ($code - 97 + 13) % 26) }
        else { $character }
    })
    $launch = @{ Name = $name; Time = $null; Count = [long]0 }
    $bytes = ConvertFrom-HexText ([string]$Values['ValueData'])
    if ([string]$Values['ValueType'] -cne 'RegBinary' -or $null -eq $bytes -or $bytes.Length -ne 72) { return $launch }
    $launch['Count'] = [long][BitConverter]::ToUInt32($bytes, 4)
    $fileTime = [BitConverter]::ToInt64($bytes, 60)
    if ($fileTime % 10000 -eq 0) { $launch['Time'] = ConvertFrom-FileTimeNumber -Number $fileTime }
    return $launch
}

function Get-RecentAppsLaunch {
    # What the values of one entry of RecentApps hold, in
    # Get-UserAssistLaunch's form. Name: the AppId where it is a program's
    # path, else the AppPath where that is, else the AppId. -Entry: the
    # entry's values, name to data as RECmd writes it. Pure.
    param([hashtable]$Entry)
    $name = [string]$Entry['AppId']
    if (-not (Test-ProgramName -Name $name) -and (Test-ProgramName -Name ([string]$Entry['AppPath']))) { $name = [string]$Entry['AppPath'] }
    $launch = @{ Name = $name; Time = $null; Count = [long]0 }
    $number = [long]0
    if ([long]::TryParse([string]$Entry['LastAccessedTime'], [ref]$number)) { $launch['Time'] = ConvertFrom-FileTimeNumber -Number $number }
    if ([long]::TryParse([string]$Entry['LaunchCount'], [ref]$number)) { $launch['Count'] = $number }
    return $launch
}

function Test-ProgramName {
    # Whether what was launched is named as a program's file: it ends in .exe. Pure.
    param([string]$Name)
    return $Name.EndsWith('.exe', [StringComparison]::OrdinalIgnoreCase)
}

function Get-LaunchType {
    # What a launch that names no .exe is of, for the run log. Pure.
    param([string]$Name)
    if ($Name -match '\.(lnk|msc|bat|cmd)\z') { return 'a ' + $Matches[0].ToLowerInvariant() + ' file' }
    return 'an app ID or another name'
}

function Join-ReadingValue {
    # One reading's lines of an entry by value name (-Of), with those that only
    # the other reading has. Pure.
    param([hashtable]$Of, [hashtable]$Other)
    $joined = $Other.Clone()
    foreach ($name in $Of.Keys) { $joined[$name] = $Of[$name] }
    return $joined
}

function Get-RecentAppsEntry {
    # The entries of RecentApps in RECmd's lines of it: each @{ Entry; Line },
    # Entry its values by name, Line the one that gives its time, or its first.
    # What lies below an entry is not of the launch. An entry whose time the
    # hive's two readings give two of is two, as in each: either time is a
    # launch's. Pure.
    param([object[]]$Lines)
    $entries = [ordered]@{}
    foreach ($line in $Lines) {
        $values = $line['Values']
        if ([string]$values['KeyPath'] -notmatch '\\RecentApps\\[^\\]+\z') { continue }
        $key = @($line['File']['InputPath'], $values['KeyPath'], [bool]$values['Deleted']) -join "`n"
        # Each reading's lines by value name: a replayed hive's come first.
        if (-not $entries.Contains($key)) { $entries[$key] = @{ First = @{}; Second = @{} } }
        $reading = 'First'
        if ($line['ValueSource'] -ceq $HiveValueSources['BeforeLogs'] -or $entries[$key]['First'].ContainsKey([string]$values['ValueName'])) { $reading = 'Second' }
        $entries[$key][$reading][[string]$values['ValueName']] = $line
    }
    foreach ($entry in $entries.Values) {
        # What one reading lacks is the other's: a name the logs took out is still the launch's.
        $versions = @(Join-ReadingValue -Of $entry['First'] -Other $entry['Second'])
        if ($entry['First'].ContainsKey('LastAccessedTime') -and $entry['Second'].ContainsKey('LastAccessedTime')) {
            $versions += Join-ReadingValue -Of $entry['Second'] -Other $entry['First']
        }
        foreach ($version in $versions) {
            $data = @{}
            foreach ($name in $version.Keys) { $data[$name] = $version[$name]['Values']['ValueData'] }
            $timeLine = $version['LastAccessedTime']
            if ($null -eq $timeLine) { $timeLine = @($version.Values)[0] }
            @{ Entry = $data; Line = $timeLine }
        }
    }
}

function Add-LaunchRecord {
    # Adds a record (New-KeptRecord) for each launch of an .exe that the users'
    # hives hold ($Run.HiveRecords) to -Records and -RecordsByKind. Its Fields:
    #   Program      the program's path, a known folder's GUID resolved
    #   LaunchCount  how often a launch was asked for; left out where 0, which
    #                does not say that none was
    #   SID          the user's whose hive holds it; left out where not known
    #   UserFolder   what tells one user's hives from another's (Get-HiveUser)
    # One launch is one record of a kind, whether two copies of the user's hive
    # hold it or two readings of one: the first read stands, one RECmd recovered
    # only where no other is there. Counted and left out: further ones in
    # $Run.RepeatedLaunches, what holds no launch's time in $Run.NoLaunches, and
    # launches of anything but an .exe in $Run.OtherLaunches, which the
    # knowledge base does not yet say what they are a trace of. What was read
    # is in the run log. The other parameters: Add-OtherRecord's.
    param([hashtable]$Run, $Records, $RecordsByKind, $TimesNotRead, $TracesByKind)
    $Run.RepeatedLaunches = 0
    $Run.NoLaunches = 0
    $Run.OtherLaunches = 0
    $hiveRecords = @($Run.HiveRecords | Where-Object { $null -ne $_ })
    $folders = Get-KnownFolder -HiveRecords $hiveRecords -WindowsFolder ([string]$Run.HostFacts['SystemRoot'])
    $userOfFile = @{} # by the hive's path in the input
    foreach ($table in @('UserAssist', 'RecentApps')) {
        $kind = @($OtherRecordKinds | Where-Object { $_['Tool'] -ceq 'RECmd' -and $_['Table'] -ceq $table })[0]
        # A key with no value gives a line too, with no name.
        $lines = @($hiveRecords | Where-Object { $_['Values']['Category'] -ceq $table -and ([string]$_['Values']['ValueName']).Length -gt 0 })
        if ($lines.Count -eq 0) { continue }
        if ($table -ceq 'UserAssist') {
            $timeField = 'LastRunTime'
            $found = @(foreach ($line in $lines) { @{ Launch = (Get-UserAssistLaunch -Values $line['Values']); Line = $line } })
        } else {
            $timeField = 'LastAccessedTime'
            $found = @(foreach ($entry in (Get-RecentAppsEntry -Lines $lines)) { @{ Launch = (Get-RecentAppsLaunch -Entry $entry['Entry']); Line = $entry['Line'] } })
        }
        $seen = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::OrdinalIgnoreCase)
        $counts = @{ Kept = 0; Recovered = 0; Repeated = 0; NoLaunch = 0 }
        $others = [ordered]@{} # what the launches of no .exe are of, to how many
        foreach ($one in @(@($found | Where-Object { -not $_['Line']['Values']['Deleted'] }) + @($found | Where-Object { $_['Line']['Values']['Deleted'] }))) {
            $launch = $one['Launch']
            $line = $one['Line']
            if ($null -eq $launch['Time']) { $counts['NoLaunch']++; continue }
            if (-not (Test-ProgramName -Name $launch['Name'])) { $others[(Get-LaunchType -Name $launch['Name'])]++; $Run.OtherLaunches++; continue }
            $path = $line['File']['InputPath']
            if (-not $userOfFile.ContainsKey($path)) { $userOfFile[$path] = Get-HiveUser -File $line['File'] -HiveRecords $hiveRecords }
            $user = $userOfFile[$path]
            if (-not $seen.Add(@($user['Folder'], $launch['Time'].Ticks, $launch['Name']) -join "`n")) { $counts['Repeated']++; continue }
            $fields = [System.Collections.Generic.Dictionary[string, object]]::new()
            $fields['Program'] = Resolve-ProgramFolder -Path $launch['Name'] -Folders $folders
            if ($launch['Count'] -gt 0) { $fields['LaunchCount'] = [string]$launch['Count'] }
            if ($user['Sid'].Length -gt 0) { $fields['SID'] = $user['Sid'] }
            $fields['UserFolder'] = $user['Folder']
            $how = ''
            if ($line['Values']['Deleted']) { $how = 'RECmd Deleted'; $counts['Recovered']++ }
            $record = New-KeptRecord -Id $Records.Count -Kinds $kind['Name'] -Fields $fields -Time $launch['Time'] -TimeText ([string]$line['Values']['ValueData']) `
                -TimeField $timeField -TimeLabel 'RECmd ValueData' -File $line['File'] -SourceKey $table -OutputFile $line['OutputFile'] `
                -Line $line['Line'] -Recovered $how
            Add-OtherRecord -Record $record -Run $Run -Records $Records -RecordsByKind $RecordsByKind -TimesNotRead $TimesNotRead -TracesByKind $TracesByKind
            $counts['Kept']++
        }
        $Run.RepeatedLaunches += $counts['Repeated']
        $Run.NoLaunches += $counts['NoLaunch']
        $said = @('{0}, of {1} {2}' -f (Format-Count $counts['Kept']), (Format-Count $found.Count), $(if ($table -ceq 'UserAssist') { 'values' } else { 'entries' }))
        if ($counts['Recovered'] -gt 0) { $said += 'of them deleted from their key, recovered by RECmd: {0}' -f (Format-Count $counts['Recovered']) }
        if ($counts['Repeated'] -gt 0) { $said += 'left out, held again by another reading or copy of the user''s hive: {0}' -f (Format-Count $counts['Repeated']) }
        if ($counts['NoLaunch'] -gt 0) { $said += 'left out, no launch''s time: {0}' -f (Format-Count $counts['NoLaunch']) }
        foreach ($type in $others.Keys) { $said += 'left out, a launch of {0}: {1}' -f $type, (Format-Count $others[$type]) }
        Write-RunLogField ('{0} launches' -f $table) ($said -join "`n")
    }
}
