# SPDX-License-Identifier: 0BSD
# Copyright (C) 2026 by outis
#
# Functions of noctuary, read by noctuary.ps1; not a script to run.

# The launches users asked for in the shell: the values of UserAssist and the
# entries of RecentApps, which RECmd gives with the others of a user's
# NTUSER.DAT. Each names what was launched and when it was last asked for; not
# that the program started. What is said of them here is the knowledge base's,
# inferred.

# The GUIDs that stand for a folder in front of a path. Of: whose path the
# folder's is, a Name of Get-KnownFolder; Below: the rest of it. That of a
# user's pinned items is not here: no value of the host's gives its path.
$KnownFolderGuids = @{
    '{1AC14E77-02E7-4E5D-B744-2EB1AE5198B7}' = @{ Of = 'Windows'; Below = '\System32' }
    '{D65231B0-B2F1-4857-A4CE-A8E7C6EA7D27}' = @{ Of = 'Windows'; Below = '\SysWOW64' }
    '{F38BF404-1D43-42F2-9305-67DE0B28FC23}' = @{ Of = 'Windows'; Below = '' }
    '{6D809377-6AF0-444B-8957-A3773F02200E}' = @{ Of = 'ProgramFilesDir'; Below = '' }
    '{7C5A40EF-A0FB-4BFC-874A-C0F2E0B9FA8E}' = @{ Of = 'ProgramFilesDir (x86)'; Below = '' }
    '{0139D44E-6AFE-49F2-8690-3DAFCAE6FFB8}' = @{ Of = 'Common Programs'; Below = '' }
    '{A77F5D77-2E2B-44C3-A6A2-ABA601054A51}' = @{ Of = 'Programs'; Below = '' }
}

# The apps whose launch a new profile can hold though nobody need have asked for
# one, and how long after the profile's own time: clean installs of Windows 10
# 1803 and 1809 hold Microsoft Edge's, of Windows 11 21H2 and 22H2 Teams', 114
# to 203 seconds after it. Nothing in the value tells it from a person's.
$UnaskedLaunches = @{
    Names = @('Microsoft.MicrosoftEdge_8wekyb3d8bbwe!MicrosoftEdge', 'MicrosoftTeams_8wekyb3d8bbwe!MicrosoftTeams')
    WithinSeconds = 240
    Caveat = 'launch: within 4 minutes of the profile''s creation, where clean installs hold one that nobody need have asked for'
}

function Get-KnownFolder {
    # The examined host's folders that $KnownFolderGuids needs, by name; one
    # the input does not give is left out. -WindowsFolder: the host facts', ''
    # for none; the others are the current installation's. The Start menu's of
    # all users is as the host writes it, with a variable in front. Pure.
    param([object[]]$HiveRecords, [string]$WindowsFolder)
    $folders = @{}
    if ($WindowsFolder -cne '') { $folders['Windows'] = $WindowsFolder.TrimEnd('\') }
    foreach ($record in $HiveRecords) {
        $values = $record['Values']
        if ($values['Category'] -cne 'program folders' -or $values['Deleted'] -or $record['File']['Installation'] -ceq 'previous') { continue }
        $path = [string]$values['ValueData']
        if ($path -match '\A[A-Za-z]:\\' -and -not $folders.ContainsKey([string]$values['ValueName'])) { $folders[[string]$values['ValueName']] = $path.TrimEnd('\') }
    }
    foreach ($record in $HiveRecords) {
        $values = $record['Values']
        if ($values['Category'] -cne 'shortcut folders' -or $values['ValueName'] -cne 'Common Programs' -or $values['Deleted'] -or $record['File']['Installation'] -ceq 'previous') { continue }
        if (([string]$values['ValueData']).Length -gt 0) { $folders['Common Programs'] = ([string]$values['ValueData']).TrimEnd('\') }
    }
    return $folders
}

function Add-UserKnownFolder {
    # A copy of -Folders with the user's own Start menu, as the hive -File
    # gives it, the variable for the user's profile replaced by -ProfilePath
    # (Get-HiveUser's), whose %SystemDrive% is the drive of the host's Windows
    # folder. The variable stays where either is not known: the hive's own place
    # has the drive the collection was taken from, not the host's. Pure.
    param([hashtable]$Folders, [hashtable]$File, [object[]]$HiveRecords, [string]$ProfilePath)
    $own = $Folders.Clone()
    if ([string]$Folders['Windows'] -match '\A(?<drive>[A-Za-z]:)\\') { $ProfilePath = $ProfilePath -replace '\A%SystemDrive%', $Matches['drive'] }
    foreach ($record in $HiveRecords) {
        $values = $record['Values']
        if ($values['Category'] -cne 'shortcut folders' -or $values['ValueName'] -cne 'Programs' -or $values['Deleted'] -or $record['File']['InputPath'] -cne $File['InputPath']) { continue }
        $path = ([string]$values['ValueData']).TrimEnd('\')
        if ($path.StartsWith('%USERPROFILE%', [StringComparison]::OrdinalIgnoreCase) -and $ProfilePath -match '\A[A-Za-z]:\\') {
            $path = $ProfilePath + $path.Substring('%USERPROFILE%'.Length)
        }
        if ($path.Length -gt 0) { $own['Programs'] = $path }
    }
    return $own
}

function Resolve-KnownFolder {
    # A path with the GUID in front replaced by the folder it stands
    # for (-Folders, Get-KnownFolder's). As it is where the GUID is none of
    # those or its folder is not known: such a path has no volume in front, so
    # no join compares it (Split-ProgramPath). Pure.
    param([string]$Path, [hashtable]$Folders)
    if ($Path -notmatch '\A(?<guid>\{[0-9A-Fa-f-]{36}\})(?<rest>\\.*)\z') { return $Path }
    $folder = $KnownFolderGuids[$Matches['guid']]
    if ($null -eq $folder -or -not $Folders.ContainsKey($folder['Of'])) { return $Path }
    return $Folders[$folder['Of']] + $folder['Below'] + $Matches['rest']
}

function Get-HiveUser {
    # Whose hive a file is: @{ Folder; Sid; ProfilePath }. Folder: the profile's
    # folder name on the host, the same below Windows.old, so that two copies of
    # one user's hive have one; of a loose file its path in the input. Sid: the
    # one SID whose profile that folder is by the profile list of the same
    # installation, '' where the input does not show one alone. ProfilePath: the
    # folder's path as that list writes it, '' in the same way. Of a packaged
    # program's hive in ProgramData, whose folder has its user's SID for a name (the
    # knowledge base, inferred), Sid is that one, and Folder the SID too where the
    # list does not give it one folder of Users. Pure.
    param([hashtable]$File, [object[]]$HiveRecords)
    $ofSid = ''
    $profilePath = ''
    if ([string]$File['HostPath'] -match '\A[A-Za-z]:(?:\\Windows\.old)?(?<profile>\\Users\\(?<name>[^\\]+))\\') {
        $user = @{ Folder = $Matches['name']; Sid = ''; ProfilePath = '' }
        $profilePath = $Matches['profile']
    } elseif ([string]$File['HostPath'] -match '\A[A-Za-z]:(?:\\Windows\.old)?\\ProgramData\\Packages\\[^\\]+\\(?<sid>S-1-[0-9-]+)\\') {
        $ofSid = $Matches['sid']
        $user = @{ Folder = $ofSid; Sid = $ofSid; ProfilePath = '' }
    } else {
        return @{ Folder = $File['InputPath']; Sid = ''; ProfilePath = '' }
    }
    $sids = [System.Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
    $paths = [System.Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
    foreach ($record in $HiveRecords) {
        $values = $record['Values']
        if ($values['Category'] -cne 'profiles' -or $values['Deleted']) { continue }
        if (($record['File']['Installation'] -ceq 'previous') -ne ($File['Installation'] -ceq 'previous')) { continue }
        # The drive is a letter or Windows' variable for the system's.
        if ([string]$values['ValueData'] -notmatch '\A(?<drive>[A-Za-z]:|%SystemDrive%)(?<listed>\\.*?)\\?\z') { continue }
        if ($ofSid -ceq '' -and -not [string]::Equals($Matches['listed'], $profilePath, [StringComparison]::OrdinalIgnoreCase)) { continue }
        $path = $Matches['drive'] + $Matches['listed']
        if ([string]$values['KeyPath'] -notmatch '\\(?<sid>S-1-[0-9-]+)\z') { continue }
        if ($ofSid -cne '' -and $Matches['sid'] -ne $ofSid) { continue }
        $null = $sids.Add($Matches['sid']); $null = $paths.Add($path)
    }
    if ($sids.Count -eq 1) { $user['Sid'] = @($sids)[0] }
    if ($paths.Count -eq 1) { $user['ProfilePath'] = @($paths)[0] }
    if ($ofSid -cne '' -and $user['ProfilePath'] -match '\\Users\\(?<name>[^\\]+)\z') { $user['Folder'] = $Matches['name'] }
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
    # What one value of UserAssist holds: @{ Name; Time; Count; FinerTime }.
    # Name: the value's, decoded from ROT13. Time: when the launch was last asked for,
    # $null where the value holds no launch's time, which is one in whole
    # milliseconds, or is a count of Windows' own (UEME_). Count: how often one
    # was. FinerTime: a time that is no launch's, as a FILETIME, else 0. Of the
    # 72 bytes, the count is a number of 32 bits from byte 4, the time a
    # FILETIME from byte 60. -Values: the line's of RECmd's. Pure.
    param([hashtable]$Values)
    $name = -join @(foreach ($character in ([string]$Values['ValueName']).ToCharArray()) {
        $code = [int]$character
        if ($code -ge 65 -and $code -le 90) { [char](65 + ($code - 65 + 13) % 26) }
        elseif ($code -ge 97 -and $code -le 122) { [char](97 + ($code - 97 + 13) % 26) }
        else { $character }
    })
    $launch = @{ Name = $name; Time = $null; Count = [long]0; FinerTime = [long]0 }
    $bytes = ConvertFrom-HexText ([string]$Values['ValueData'])
    if ([string]$Values['ValueType'] -cne 'RegBinary' -or $null -eq $bytes -or $bytes.Length -ne 72) { return $launch }
    $launch['Count'] = [long][BitConverter]::ToUInt32($bytes, 4)
    $fileTime = [BitConverter]::ToInt64($bytes, 60)
    if ($name.StartsWith('UEME_', [StringComparison]::Ordinal)) { return $launch }
    if ($fileTime % 10000 -eq 0) { $launch['Time'] = ConvertFrom-FileTimeNumber -Number $fileTime } else { $launch['FinerTime'] = $fileTime }
    return $launch
}

function Get-NewProfileTime {
    # When each user's profile was made, by the user's folder (Get-HiveUser):
    # the FILETIMEs, List[long], that the values written with the profile share,
    # those finer than a millisecond that two names or more hold, in any copy
    # of the user's hive. A user whose hives show none has no key. -Found:
    # every value of UserAssist as @{ Launch; Line }, Launch
    # Get-UserAssistLaunch's. -UserOfFile: Get-HiveUser's by the hive's path in
    # the input. Pure.
    param([object[]]$Found, [hashtable]$UserOfFile)
    $nameAt = @{} # by hive and time, the first name that holds it, '' once a second one does
    $times = @{}
    foreach ($one in $Found) {
        $time = $one['Launch']['FinerTime']
        if ($time -eq 0) { continue }
        $user = $UserOfFile[$one['Line']['File']['InputPath']]['Folder']
        $key = $user + "`n" + $time
        if (-not $nameAt.ContainsKey($key)) { $nameAt[$key] = $one['Launch']['Name']; continue }
        if ($nameAt[$key] -ceq '' -or [string]::Equals($nameAt[$key], $one['Launch']['Name'], [StringComparison]::OrdinalIgnoreCase)) { continue }
        $nameAt[$key] = ''
        if (-not $times.ContainsKey($user)) { $times[$user] = [System.Collections.Generic.List[long]]::new() }
        $times[$user].Add($time)
    }
    return $times
}

function Test-UnaskedLaunch {
    # Whether a launch is one that a new profile can hold though nobody need
    # have asked for it ($UnaskedLaunches). -ProfileTimes: Get-NewProfileTime's
    # of its user, empty or $null for none. Pure.
    param([hashtable]$Launch, [long[]]$ProfileTimes)
    if ($UnaskedLaunches['Names'] -notcontains $Launch['Name']) { return $false }
    foreach ($made in $ProfileTimes) {
        $after = $Launch['Time'].ToFileTimeUtc() - $made
        if ($after -ge 0 -and $after -le $UnaskedLaunches['WithinSeconds'] * [TimeSpan]::TicksPerSecond) { return $true }
    }
    return $false
}

function Get-RecentAppsLaunch {
    # What the values of one entry of RecentApps hold, in
    # Get-UserAssistLaunch's form, with AppPath. Name: the AppId. AppPath: the
    # program's path where the AppId is none, '' where that is none either.
    # -Entry: the entry's values, name to data as RECmd writes it. Pure.
    param([hashtable]$Entry)
    $launch = @{ Name = [string]$Entry['AppId']; AppPath = ''; Time = $null; Count = [long]0 }
    if (-not (Test-ProgramName -Name $launch['Name']) -and (Test-ProgramName -Name ([string]$Entry['AppPath']))) { $launch['AppPath'] = [string]$Entry['AppPath'] }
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

function New-LaunchField {
    # The Fields of a launch's record (Add-LaunchRecord) but the user's.
    # -Launch: Get-UserAssistLaunch's or Get-RecentAppsLaunch's; -NameField:
    # which field its name goes in; -Folders: Get-KnownFolder's. Pure.
    param([hashtable]$Launch, [string]$NameField, [hashtable]$Folders)
    $fields = [System.Collections.Generic.Dictionary[string, object]]::new()
    if ($Launch['Name'].Length -gt 0) { $fields[$NameField] = Resolve-KnownFolder -Path $Launch['Name'] -Folders $Folders }
    if (([string]$Launch['AppPath']).Length -gt 0) { $fields['AppPath'] = Resolve-KnownFolder -Path $Launch['AppPath'] -Folders $Folders }
    if ($Launch['Count'] -gt 0) { $fields['LaunchCount'] = [string]$Launch['Count'] }
    return ,$fields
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
    # Adds a record (New-KeptRecord) for each launch that the users' hives hold
    # ($Run.HiveRecords) to -Records and -RecordsByKind: a UserAssist value of
    # a shortcut is of a kind of its own. Its Fields, a known folder's GUID
    # in front of a path resolved, one of the first three:
    #   Program      the program's path, one that ends in .exe
    #   Shortcut     the path of the shortcut a launch went through, .lnk
    #   Launched     what else was launched: an app's ID, or the path of a file
    #                that another program opens
    #   AppPath      the program's path beside a RecentApps entry's Launched
    #   LaunchCount  how often a launch was asked for; left out where 0, which
    #                does not say that none was
    #   SID          the user's whose hive holds it; left out where not known
    #   UserFolder   what tells one user's hives from another's (Get-HiveUser)
    # One launch is one record of a kind, whether two copies of the user's hive
    # hold it or two readings of one: the first read stands, one RECmd recovered
    # only where no other is there. Counted and left out: further ones in
    # $Run.RepeatedLaunches, what holds no launch's time in $Run.NoLaunches.
    # One that nobody need have asked for (Test-UnaskedLaunch) is marked Unasked.
    # What was read is in the run log. The other parameters: Add-OtherRecord's.
    param([hashtable]$Run, $Records, $RecordsByKind, $TimesNotRead, $TracesByKind)
    $Run.RepeatedLaunches = 0
    $Run.NoLaunches = 0
    $hiveRecords = @($Run.HiveRecords | Where-Object { $null -ne $_ })
    $folders = Get-KnownFolder -HiveRecords $hiveRecords -WindowsFolder ([string]$Run.HostFacts['SystemRoot'])
    $userOfFile = @{} # by the hive's path in the input, as is the next
    $foldersOfFile = @{}
    $profileTimes = @{} # by the user's folder
    foreach ($table in @('UserAssist', 'RecentApps')) {
        # A key with no value gives a line too, with no name.
        $lines = @($hiveRecords | Where-Object { $_['Values']['Category'] -ceq $table -and ([string]$_['Values']['ValueName']).Length -gt 0 })
        if ($lines.Count -eq 0) { continue }
        foreach ($line in $lines) {
            $path = $line['File']['InputPath']
            if ($userOfFile.ContainsKey($path)) { continue }
            $userOfFile[$path] = Get-HiveUser -File $line['File'] -HiveRecords $hiveRecords
            $foldersOfFile[$path] = Add-UserKnownFolder -Folders $folders -File $line['File'] -HiveRecords $hiveRecords -ProfilePath $userOfFile[$path]['ProfilePath']
        }
        if ($table -ceq 'UserAssist') {
            $kind = 'UserAssist value'
            $timeField = 'LastRunTime'
            $found = @(foreach ($line in $lines) { @{ Launch = (Get-UserAssistLaunch -Values $line['Values']); Line = $line } })
            $profileTimes = Get-NewProfileTime -Found $found -UserOfFile $userOfFile
        } else {
            $kind = 'RecentApps entry'
            $timeField = 'LastAccessedTime'
            $found = @(foreach ($entry in (Get-RecentAppsEntry -Lines $lines)) { @{ Launch = (Get-RecentAppsLaunch -Entry $entry['Entry']); Line = $entry['Line'] } })
        }
        $seen = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::OrdinalIgnoreCase)
        $counts = @{ Kept = 0; Recovered = 0; Repeated = 0; NoLaunch = 0; Shortcuts = 0; NoProgram = 0; Unasked = 0 }
        foreach ($one in @(@($found | Where-Object { -not $_['Line']['Values']['Deleted'] }) + @($found | Where-Object { $_['Line']['Values']['Deleted'] }))) {
            $launch = $one['Launch']
            $line = $one['Line']
            if ($null -eq $launch['Time']) { $counts['NoLaunch']++; continue }
            $path = $line['File']['InputPath']
            $user = $userOfFile[$path]
            if (-not $seen.Add(@($user['Folder'], $launch['Time'].Ticks, $launch['Name']) -join "`n")) { $counts['Repeated']++; continue }
            $kindOfOne = $kind
            $nameField = 'Launched'
            if (Test-ProgramName -Name $launch['Name']) {
                $nameField = 'Program'
            } elseif ($table -ceq 'UserAssist' -and $launch['Name'].EndsWith('.lnk', [StringComparison]::OrdinalIgnoreCase)) {
                $kindOfOne = 'UserAssist shortcut'
                $nameField = 'Shortcut'
                $counts['Shortcuts']++
            } else {
                $counts['NoProgram']++
            }
            $fields = New-LaunchField -Launch $launch -NameField $nameField -Folders $foldersOfFile[$path]
            if ($user['Sid'].Length -gt 0) { $fields['SID'] = $user['Sid'] }
            $fields['UserFolder'] = $user['Folder']
            $how = ''
            if ($line['Values']['Deleted']) { $how = 'RECmd Deleted'; $counts['Recovered']++ }
            $caveat = ''
            $unasked = Test-UnaskedLaunch -Launch $launch -ProfileTimes $profileTimes[$user['Folder']]
            if ($unasked) { $caveat = $UnaskedLaunches['Caveat']; $counts['Unasked']++ }
            $record = New-KeptRecord -Id $Records.Count -Kinds $kindOfOne -Fields $fields -Time $launch['Time'] -TimeText ([string]$line['Values']['ValueData']) `
                -TimeField $timeField -TimeLabel 'RECmd ValueData' -File $line['File'] -SourceKey $table -OutputFile $line['OutputFile'] `
                -Line $line['Line'] -Recovered $how -Caveat $caveat -Unasked $unasked
            Add-OtherRecord -Record $record -Run $Run -Records $Records -RecordsByKind $RecordsByKind -TimesNotRead $TimesNotRead -TracesByKind $TracesByKind
            $counts['Kept']++
        }
        $Run.RepeatedLaunches += $counts['Repeated']
        $Run.NoLaunches += $counts['NoLaunch']
        $said = @('{0}, of {1} {2}' -f (Format-Count $counts['Kept']), (Format-Count $found.Count), $(if ($table -ceq 'UserAssist') { 'values' } else { 'entries' }))
        if ($counts['Shortcuts'] -gt 0) { $said += 'of them of a shortcut: {0}' -f (Format-Count $counts['Shortcuts']) }
        if ($counts['NoProgram'] -gt 0) { $said += 'of them of an app''s ID or a file that is no program: {0}' -f (Format-Count $counts['NoProgram']) }
        if ($counts['Unasked'] -gt 0) { $said += 'of them on a new profile, which nobody need have asked for: {0}' -f (Format-Count $counts['Unasked']) }
        if ($counts['Recovered'] -gt 0) { $said += 'of them deleted from their key, recovered by RECmd: {0}' -f (Format-Count $counts['Recovered']) }
        if ($counts['Repeated'] -gt 0) { $said += 'left out, held again by another reading or copy of the user''s hive: {0}' -f (Format-Count $counts['Repeated']) }
        if ($counts['NoLaunch'] -gt 0) { $said += 'left out, no launch''s time: {0}' -f (Format-Count $counts['NoLaunch']) }
        Write-RunLogField ('{0} launches' -f $table) ($said -join "`n")
    }
}
