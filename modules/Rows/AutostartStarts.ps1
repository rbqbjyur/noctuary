# SPDX-License-Identifier: 0BSD
# Copyright (C) 2026 by outis
#
# Functions of noctuary, read by noctuary.ps1; not a script to run.

# The starts that autostart entries cause, by the log Shell-Core/Operational:
# Windows' shell writes a 9707 when it begins to start an entry of a logon and a
# 9708 once it has, with the process ID, 0 where the program did not run; a 9705
# and a 9706 around the entries of one key, a 9703 and a 9704 around RunOnce's.
# Neither record names the entry. What is said here of Windows is the knowledge
# base's, inferred; the entry a start is of is so always the most likely one.

# How long after a 9707 its 9708 can stand, and how long a pause is that ends a
# row of starts or readings, in seconds.
$EntryStartSeconds = 60
# The release whose records have an entry's whole command; those of the others read
# have what follows its last backslash.
$WholeCommandReleases = @('Windows Server 2012 R2')
# The places of $AutostartPlaces by whose hive, or which copy, a reading is of.
$EntryHives = [ordered]@{
    'the machine''s' = @{ Places = @('Run', 'RunOnce', 'Policies Run'); Root = 'HKLM\SOFTWARE\' }
    '32-bit'         = @{ Places = @('Run, 32-bit', 'RunOnce, 32-bit'); Root = 'HKLM\SOFTWARE\WOW6432Node\' }
    'the user''s'    = @{ Places = @('a user''s Run', 'a user''s RunOnce'); Root = 'HKCU\Software\' }
}
$EntryRunKey = 'Software\Microsoft\Windows\CurrentVersion\Run'
$EntryRunOnceKey = 'Software\Microsoft\Windows\CurrentVersion\RunOnce'

function Test-SameText {
    # Whether two texts of records are one, letter case apart and no other. Pure.
    param([string]$One, [string]$Other)
    return [string]::Equals($One, $Other, [StringComparison]::OrdinalIgnoreCase)
}

function Get-CommandTail {
    # What follows a command's last backslash, its quotes and arguments with it: the
    # part the log keeps. Pure.
    param([string]$Command)
    return $Command.Substring($Command.LastIndexOf('\') + 1)
}

function Get-EntryProgram {
    # The program an entry's command begins with: @{ Name; Drive; Path }, or $null
    # where the text does not tell it: no .exe, a path with a space and no quotes, a
    # short name. Drive: 'C:', that of the Windows folder for a path by Windows' own
    # variables, '' where the text does not tell it. Path: a pattern of the path after
    # the drive, or of as much of its end as the text tells. The 32-bit system folder
    # is the other too, which Windows can put in its place. -Place: Get-WindowsPlace's,
    # or $null. Pure.
    param([string]$Command, [hashtable]$Place)
    $word = [regex]::Match($Command, '\A\s*(?:"([^"]+)"|(\S+))')
    $program = $word.Groups[1].Value + $word.Groups[2].Value # one of them is empty
    if (-not $program.EndsWith('.exe', [StringComparison]::OrdinalIgnoreCase) -or $program.Contains('~') -or $program.Contains('/')) { return $null }
    $split = $null
    if ($null -ne $Place) {
        $path = [regex]::Replace($program, '\A%SystemDrive%(?=\\)', $Place['Drive'], 'IgnoreCase, CultureInvariant')
        $path = [regex]::Replace($path, '\A%ProgramFiles%(?=\\)', $Place['Drive'] + '\Program Files', 'IgnoreCase, CultureInvariant')
        $split = Split-ProgramPath -Value $path -WindowsFolder ($Place['Drive'] + $Place['Folder'])
    } elseif (-not $program.StartsWith('%', [StringComparison]::Ordinal)) { $split = Split-ProgramPath -Value $program -WindowsFolder '' }
    $drive = ''
    if ($null -ne $split -and $split['Form'] -ceq 'drive') {
        $drive = $split['Volume']
        $pattern = '\A' + [regex]::Escape($split['Path'])
    } else {
        $from = $program.IndexOf('\')
        if ($from -le 0) { $from = $program.LastIndexOf('\') } # a name alone, or a share's path, which a record can write otherwise
        $pattern = [regex]::Escape('\' + $program.Substring($from + 1))
    }
    return @{
        Name = $program.Substring($program.LastIndexOf('\') + 1); Drive = $drive
        Path = [regex]::Replace($pattern, '\\\\(?:System32|SysWOW64)\\\\', '\\(?:System32|SysWOW64)\\', 'IgnoreCase, CultureInvariant') + '\z'
    }
}

function Test-VolumeDrive {
    # Whether the volume in front of a path that -Record gives had the letter -Drive
    # then: $null where nothing tells. -Split: Split-ProgramPath's of the path; -Place:
    # Get-WindowsPlace's of the record's installation, or $null. Pure.
    param($Record, [hashtable]$Split, [string]$Drive, [hashtable]$Place)
    if ($Split['Form'] -ceq 'drive') { return Test-SameText -One $Split['Volume'] -Other $Drive }
    if ($null -eq $Place) { return $null }
    if ($null -ne $Place['Letters']) {
        $told = $null
        if ($Split['Form'] -ceq 'device') { $told = $Place['Letters'].HadLetter($Record, $Split['Volume'], $Drive) }
        elseif ($Split['Form'] -ceq 'id') { $told = $Place['Letters'].HadLetterByHash($Record, $Split['Path'], $Drive) }
        if ($null -ne $told) { return $told }
    }
    $ofWindows = Test-SameText -One $Place['Drive'] -Other $Drive
    $onWindows = Test-WindowsVolume -Record $Record -Split $Split -Place $Place
    if ($onWindows) { return $ofWindows }
    # Another than Windows' is told by the name of that one in the same form.
    if ($null -eq $onWindows -or -not $ofWindows) { return $null }
    if ($Place['OtherIds'].Contains($Split['Volume'])) { return $false }
    foreach ($name in $Place['Volumes']) { if ((Split-ProgramPath -Value ($name + '\x') -WindowsFolder '')['Form'] -ceq $Split['Form']) { return $false } }
    return $null
}

function Test-EntryProgram {
    # Whether the program at -Path, as -Record gives it, is the one that an entry's
    # command begins with: $null where the path or the drive of either is not known.
    # A command of several words with no quotes that ends in .exe can be one path as a
    # whole, or not: that alone says the same, or $null.
    # -Path: '\<name>' where the record proves no path. -Place: Test-VolumeDrive's. Pure.
    param([string]$Command, [string]$Path, $Record, [hashtable]$Place)
    $whole = $Command.Trim()
    if ($whole -match '\A[^"\s]+\s[^"]*\.exe\z') {
        foreach ($read in ($whole -split '\s')[0], $whole) { if (Test-EntryProgram -Command ('"' + $read + '"') -Path $Path -Record $Record -Place $Place) { return $true } }
        return $null
    }
    $program = Get-EntryProgram -Command $Command -Place $Place
    if ($null -eq $program -or $Path.Length -eq 0) { return $null }
    if (-not $Path.EndsWith('\' + $program['Name'], [StringComparison]::OrdinalIgnoreCase)) { return $false }
    $folder = ''
    if ($null -ne $Place) { $folder = $Place['Drive'] + $Place['Folder'] }
    $split = Split-ProgramPath -Value $Path -WindowsFolder $folder
    if ($null -eq $split) { return $null }
    if (-not [regex]::IsMatch($split['Path'], $program['Path'], 'IgnoreCase, CultureInvariant')) { return $false }
    if ($program['Drive'].Length -eq 0) { return $null }
    return Test-VolumeDrive -Record $Record -Split $split -Drive $program['Drive'] -Place $Place
}

function Test-NumbersHeld {
    # Whether a log holds each record number from -First to -Last. -Held:
    # NumbersHeld of its output (New-ToolOutput), $null where the numbers are not
    # the log's own. Pure.
    param($Held, [long]$First, [long]$Last)
    foreach ($range in $Held) { if ($First -ge $range['First'] -and $Last -lt $range['End']) { return $true } }
    return $false
}

function Read-ShellCoreLog {
    # The log of autostart entries as its records tell it, one for each file, whatever its name:
    #   File          the file's record in $Run.FilesToRead
    #   Records       its records, by record number: @{ Record; Id; Number; Who; Sid; Text }, Who the
    #                 process and thread that wrote it, '' where not told; Text its KeyName or Command
    #   Installation  'current' or 'previous'
    #   Held          which numbers it holds, $null where a record's own number in its
    #                 event is another: a log exported from another, whose gaps its
    #                 numbers do not show
    #   IsWhole       whether its starts have the entry's whole command
    # -EventLogOutputs, -Release: $Run's.
    param($RecordsByKind, $EventLogOutputs, [string]$Release)
    $logs = [ordered]@{}
    $kinds = foreach ($id in 9703, 9704, 9705, 9706, 9707, 9708, 62408, 62409) { 'Shell-Core {0}' -f $id }
    foreach ($kind in $kinds) {
        if (-not $RecordsByKind.ContainsKey($kind)) { continue }
        foreach ($record in $RecordsByKind[$kind]) {
            $path = [string]$record['File']['InputPath']
            if (-not $logs.Contains($path)) { $logs[$path] = @{ File = $record['File']; Records = [System.Collections.Generic.List[object]]::new(); Installation = $record['Installation']; Held = $null; IsWhole = $false; IsOwn = $true } }
            $log = $logs[$path]
            $process = Get-OneFieldText -Record $record -Field 'Header/ProcessId'
            $thread = Get-OneFieldText -Record $record -Field 'Header/ThreadId'
            $who = ''
            if ($process.Length -gt 0 -and $thread.Length -gt 0 -and -not (Test-SameText -One $thread -Other '0')) { $who = $process + ' ' + $thread }
            if (-not (Test-SameText -One (Get-OneFieldText -Record $record -Field 'Header/EventRecordId') -Other ([string]$record['RecordNumber'])) -or $record['Recovered'] -cne '') { $log['IsOwn'] = $false }
            $text = Get-OneFieldText -Record $record -Field 'Command'
            if ($record['EventId'] -cin 9707, 9708 -and $text.Contains('\')) { $log['IsWhole'] = $true }
            if ($record['EventId'] -cin 9705, 9706) { $text = Get-OneFieldText -Record $record -Field 'KeyName' }
            $log['Records'].Add(@{ Record = $record; Id = $record['EventId']; Number = $record['RecordNumber']; Who = $who; Sid = (Get-OneFieldText -Record $record -Field 'Header/UserId'); Text = $text })
        }
    }
    foreach ($path in $logs.Keys) {
        $log = $logs[$path]
        $log['Records'] = [object[]]@($log['Records'] | Sort-Object { $_['Number'] })
        if ($log['Installation'] -cne 'previous' -and $WholeCommandReleases -ccontains $Release) { $log['IsWhole'] = $true }
        if (-not $log['IsOwn']) { continue }
        foreach ($output in $EventLogOutputs) {
            foreach ($fileOutput in $output['FileOutputs']) { if ([string]$fileOutput['File']['InputPath'] -ceq $path) { $log['Held'] = $fileOutput['NumbersHeld'] } }
        }
    }
    return [object[]]@($logs.Values)
}

function Test-LogGoesOn {
    # Whether a log holds every record from one more than a minute before -From, or
    # after it with -After, up to it. Pure.
    param([hashtable]$Log, [hashtable]$From, [switch]$After)
    if ($null -eq $Log['Held'] -or $null -eq $From['Record']['Time']) { return $false }
    $nearest = $null
    foreach ($one in $Log['Records']) {
        if ($null -eq $one['Record']['Time']) { continue }
        $seconds = ($one['Record']['Time'] - $From['Record']['Time']).TotalSeconds
        if ($After) { if ($one['Number'] -gt $From['Number'] -and $seconds -gt $EntryStartSeconds) { $nearest = $one; break } }
        elseif ($one['Number'] -lt $From['Number'] -and $seconds -lt -$EntryStartSeconds) { $nearest = $one }
    }
    if ($null -eq $nearest) { return $false }
    return Test-NumbersHeld -Held $Log['Held'] -First ([Math]::Min($nearest['Number'], $From['Number'])) -Last ([Math]::Max($nearest['Number'], $From['Number']))
}

function Test-SoonAfter {
    # Whether -Later's time is at most a minute after -One's. Pure.
    param([hashtable]$One, [hashtable]$Later)
    if ($null -eq $One['Record']['Time'] -or $null -eq $Later['Record']['Time']) { return $false }
    return ($Later['Record']['Time'] - $One['Record']['Time']).TotalSeconds -le $EntryStartSeconds
}

function Get-KeyReading {
    # Each reading of a key in a log, in its order: @{ KeyName; Who; Sid; First; Last;
    # Hive }, the 9705 and the next 9706 of its process and thread that name one key.
    # Hive: which copy of the key it read, by the order Windows reads them in, a key
    # of $EntryHives; '' where the log does not tell. Pure.
    param([hashtable]$Log, [string]$Release)
    $readings = [System.Collections.Generic.List[object]]::new()
    $open = @{}
    $onces = [System.Collections.Generic.List[object]]::new() # @{ First; Last }, each 9703 and the 9704 of its process and thread
    $openOnces = @{}
    foreach ($one in $Log['Records']) {
        if ($one['Who'] -ceq '') { continue }
        switch ($one['Id']) {
            9703 { $openOnces[$one['Who']] = $one }
            9704 { if ($openOnces.ContainsKey($one['Who'])) { $onces.Add(@{ First = $openOnces[$one['Who']]; Last = $one }); $openOnces.Remove($one['Who']) } }
            9705 { $open[$one['Who']] = @{ KeyName = $one['Text']; Who = $one['Who']; Sid = $one['Sid']; First = $one; Last = $null; Hive = '' } }
            9706 {
                $reading = $open[$one['Who']]
                $open.Remove($one['Who'])
                if ($null -ne $reading -and (Test-SameText -One $reading['KeyName'] -Other $one['Text'])) { $reading['Last'] = $one; $readings.Add($reading) }
            }
        }
    }
    $readings = [object[]]@($readings | Sort-Object { $_['First']['Number'] })

    # Run: two in a row by one process and thread are the machine's, then the user's;
    # one alone by another process soon after them, the 32-bit copy's.
    for ($i = 0; $i -lt $readings.Count; $i++) {
        $first = $readings[$i]
        if (-not (Test-SameText -One $first['KeyName'] -Other $EntryRunKey) -or $first['Hive'] -cne '') { continue }
        $second = $null
        for ($j = $i + 1; $j -lt $readings.Count -and $null -eq $second; $j++) { if ($readings[$j]['Who'] -ceq $first['Who']) { $second = $readings[$j] } }
        if ($null -eq $second -or -not (Test-SameText -One $second['KeyName'] -Other $EntryRunKey) -or -not (Test-SoonAfter -One $first['Last'] -Later $second['First'])) { continue }
        $process = $first['Who'].Split(' ')[0]
        $third = @($readings | Where-Object {
                (Test-SameText -One $_['KeyName'] -Other $EntryRunKey) -and (Test-SameText -One $_['Sid'] -Other $first['Sid']) -and $_['Who'].Split(' ')[0] -cne $process -and $_['First']['Number'] -gt $second['Last']['Number'] -and (Test-SoonAfter -One $second['Last'] -Later $_['First'])
            })
        $last = $second
        if ($third.Count -eq 1) { $last = $third[0] }
        if (-not (Test-LogGoesOn -Log $Log -From $first['First']) -or -not (Test-LogGoesOn -Log $Log -From $last['Last'] -After) -or
            -not (Test-NumbersHeld -Held $Log['Held'] -First $first['First']['Number'] -Last $last['Last']['Number'])) { continue }
        $first['Hive'] = 'the machine''s'
        $second['Hive'] = 'the user''s'
        if ($third.Count -eq 1) { $third[0]['Hive'] = '32-bit' }
    }

    # RunOnce: between a 9703 and its 9704, the machine's, by their process, or the
    # 32-bit copy's, by another; as the next reading of what read Run, the user's.
    for ($i = 0; $i -lt $readings.Count; $i++) {
        $reading = $readings[$i]
        if (-not (Test-SameText -One $reading['KeyName'] -Other $EntryRunOnceKey)) { continue }
        foreach ($once in $onces) {
            if (-not (Test-SameText -One $once['First']['Sid'] -Other $reading['Sid']) -or $once['First']['Number'] -gt $reading['First']['Number'] -or $once['Last']['Number'] -lt $reading['Last']['Number'] -or
                -not (Test-NumbersHeld -Held $Log['Held'] -First $once['First']['Number'] -Last $once['Last']['Number'])) { continue }
            if ($once['First']['Who'].Split(' ')[0] -ceq $reading['Who'].Split(' ')[0]) { $reading['Hive'] = 'the machine''s' }
            elseif ($WholeCommandReleases -cnotcontains $Release) { $reading['Hive'] = '32-bit' }
        }
        if ($reading['Hive'] -cne '') { continue }
        for ($j = $i - 1; $j -ge 0; $j--) {
            $before = $readings[$j]
            if ($before['Who'] -cne $reading['Who']) { continue }
            if ((Test-SameText -One $before['KeyName'] -Other $EntryRunKey) -and (Test-SoonAfter -One $before['Last'] -Later $reading['First']) -and
                (Test-NumbersHeld -Held $Log['Held'] -First $before['Last']['Number'] -Last $reading['First']['Number'])) { $reading['Hive'] = 'the user''s' }
            break
        }
    }
    return $readings
}

function Find-StartKey {
    # Which key the start that -Of records is of, by the records of its process and
    # thread around it: @{ Key; IsTold; Hive }. Key: the KeyName; 'none' where no key
    # was read, so that the start is most likely Active Setup's; '' where the log
    # does not tell. IsTold: false where a missing record could tell another.
    # Hive: Get-KeyReading's. -Readings: that function's. Pure.
    param([hashtable]$Log, [object[]]$Readings, [hashtable]$Of)
    $notTold = @{ Key = ''; IsTold = $false; Hive = '' }
    if ($Of['Who'] -ceq '') { return $notTold }
    $own = [object[]]@($Log['Records'] | Where-Object { $_['Who'] -ceq $Of['Who'] -and $_['Id'] -cin 9705, 9706, 9707, 9708 })
    $at = [Array]::IndexOf($own, $Of)
    $before = $null
    $after = $null
    for ($i = $at - 1; $i -ge 0 -and $null -eq $before; $i--) { if ($own[$i]['Id'] -cin 9705, 9706) { $before = $own[$i] } }
    for ($i = $at + 1; $i -lt $own.Count -and $null -eq $after; $i++) { if ($own[$i]['Id'] -cin 9705, 9706) { $after = $own[$i] } }
    $opens = $null -ne $before -and $before['Id'] -eq 9705
    $closes = $null -ne $after -and $after['Id'] -eq 9706
    if ($opens -or $closes) {
        if ($opens -and $closes -and -not (Test-SameText -One $before['Text'] -Other $after['Text'])) { return $notTold }
        $isTold = ($opens -and (Test-NumbersHeld -Held $Log['Held'] -First $before['Number'] -Last $Of['Number'])) -or
        ($closes -and (Test-NumbersHeld -Held $Log['Held'] -First $Of['Number'] -Last $after['Number']))
        $key = @{ Key = ''; IsTold = $isTold; Hive = '' }
        if ($opens) { $key['Key'] = $before['Text'] } else { $key['Key'] = $after['Text'] }
        foreach ($reading in $Readings) { if ($opens -and $closes -and [object]::ReferenceEquals($reading['First'], $before)) { $key['Hive'] = $reading['Hive'] } }
        return $key
    }
    # Neither: the starts in a row with it, and whether the log is whole from before
    # the first of them, or to after the last.
    $first = $at
    while ($first -gt 0 -and $own[$first - 1]['Id'] -cin 9707, 9708 -and ($own[$first]['Id'] -eq 9708 -or (Test-SoonAfter -One $own[$first - 1] -Later $own[$first]))) { $first-- }
    $last = $at
    while ($last -lt $own.Count - 1 -and $own[$last + 1]['Id'] -cin 9707, 9708 -and ($own[$last + 1]['Id'] -eq 9708 -or (Test-SoonAfter -One $own[$last] -Later $own[$last + 1]))) { $last++ }
    $isWhole = ($own[$first]['Id'] -eq 9707 -and (Test-LogGoesOn -Log $Log -From $own[$first]) -and (Test-NumbersHeld -Held $Log['Held'] -First $own[$first]['Number'] -Last $Of['Number'])) -or
    ($own[$last]['Id'] -eq 9708 -and (Test-LogGoesOn -Log $Log -From $own[$last] -After) -and (Test-NumbersHeld -Held $Log['Held'] -First $Of['Number'] -Last $own[$last]['Number']))
    if ($isWhole) { return @{ Key = 'none'; IsTold = $true; Hive = '' } }
    return $notTold
}

function Find-StartEntry {
    # The entries (New-AutostartEntry's) that a start can be of: those of its key
    # (-Key: Find-StartKey's), or with none told of every place the log covers, the
    # machine's and those of the user who signed in, whose command, or its end, is
    # the logged one, character by character. A user's are told by the SID, whichever
    # installation the log and the hive are of; the machine's are those of the log's
    # own. Of several, those alone of the copy that the order of the readings tells,
    # where it has one. Pure.
    param($Entries, [hashtable]$Key, [string]$Command, [string]$Sid, [hashtable]$Log)
    $found = [object[]]@(foreach ($entry in $Entries) {
            $place = $entry['Place']
            if ($place['KeyRead'] -ceq '' -or ($Key['Key'].Length -gt 0 -and -not (Test-SameText -One $place['KeyRead'] -Other $Key['Key']))) { continue }
            if ($null -eq $entry['User']) { if (($entry['File']['Installation'] -ceq 'previous') -ne ($Log['Installation'] -ceq 'previous')) { continue } }
            elseif ($Sid.Length -eq 0 -or -not (Test-SameText -One $entry['User']['Sid'] -Other $Sid)) { continue }
            $text = $entry['Command']
            if (-not $Log['IsWhole']) { $text = Get-CommandTail -Command $text }
            if ([string]::Equals($text, $Command, [StringComparison]::Ordinal)) { $entry }
        })
    if ($found.Count -lt 2 -or $Key['Hive'] -ceq '') { return ,$found }
    $ofHive = [object[]]@($found | Where-Object { $EntryHives[$Key['Hive']]['Places'] -ccontains $_['Place']['Place'] })
    if ($ofHive.Count -gt 0) { return ,$ofHive }
    return ,$found
}

function Get-StartEntryText {
    # What a start's row says of its entry. -Entries: Find-StartEntry's; -Key:
    # Find-StartKey's. Pure.
    param([object[]]$Entries, [hashtable]$Key)
    $named = [string[]]@(foreach ($entry in ($Entries | Sort-Object { [Array]::IndexOf($AutostartPlaces, $_['Place']) })) {
            $place = $entry['PlaceText']
            if ($place.EndsWith('\' + $entry['Name'], [StringComparison]::OrdinalIgnoreCase)) { $place = $place.Substring(0, $place.Length - $entry['Name'].Length - 1) }
            '{0}, in {1}: {2}' -f $entry['Name'], $place, $entry['Command']
        })
    if ($named.Count -eq 1) { return 'most likely ' + $named[0] }
    if ($named.Count -gt 1) { return 'either ' + ($named -join '; or ') }
    if ($Key['Key'].Length -eq 0) { return 'not known: the log does not tell the key, and no entry read has this command' }
    if (Test-SameText -One $Key['Key'] -Other 'none') { return 'not known by name: most likely of Active Setup; no entry read has this command' }
    $of = $Key['Key'] + ', the machine''s or the user''s'
    if ($Key['Hive'] -cne '') { $of = $EntryHives[$Key['Hive']]['Root'] + $Key['Key'].Substring('Software\'.Length) }
    $likely = ''
    if (-not $Key['IsTold']) { $likely = 'most likely ' }
    $text = 'not known by name: {0}a value of {1}; no entry read has this command' -f $likely, $of
    if (Test-SameText -One $Key['Key'] -Other $EntryRunOnceKey) { $text += '; one is gone once it has run' }
    return $text
}

function Add-AutostartStartRecord {
    # Makes one act of the records of each start of an autostart entry, a 9707 with
    # its 9708, and of an app from a package a 62408 with its 62409: the same process,
    # thread and command, the next within a minute. Finds the entries it can be of,
    # and keeps the files of the log in $Run.AutostartLogFiles, and each start in
    # $Run.AutostartStarts and in Starts of each such entry:
    #   First, Done   the two records, $null for one the log does not have
    #   Entries       Find-StartEntry's
    #   Whose         'user' where the entry is told to be one of the user's own, else ''
    #   IsKeyTold     whether the log shows that the user's own key was read
    #   IsRunLikely   whether its program's run is most likely the one it is joined
    #                 to (Invoke-AutostartStart)
    #   Ran           false where the 9708 has the process ID 0
    #   MarkedRecords a List of the records that have OrdinaryEntry
    #   StartRecord   the record of the program's start that the process ID ties, $null
    #                 until Invoke-AutostartStart finds one
    # The first record has in its Fields AutostartEntry; EntrySetBy, of a user's own
    # entry; OrdinaryEntry, where a clean install has each entry it can be. Those
    # of a program that did not run have ProgramRan and the kinds of that action.
    # The other parameters: Add-OtherRecord's.
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSReviewUnusedParameter', '',
        Justification = 'Given to every part that adds records (Invoke-RecordKind).')]
    param([hashtable]$Run, $Records, $RecordsByKind, $TimesNotRead, $TracesByKind)
    $release = [string]$Run.HostFacts['Release']
    $starts = [System.Collections.Generic.List[object]]::new()
    $logs = @(Read-ShellCoreLog -RecordsByKind $RecordsByKind -EventLogOutputs $Run.EventLogOutputs -Release $release)
    $Run.AutostartLogFiles = [object[]]@(foreach ($log in $logs) { $log['File'] })
    foreach ($log in $logs) {
        $readings = [object[]]@(Get-KeyReading -Log $log -Release $release)
        $waiting = [System.Collections.Generic.List[object]]::new() # the beginnings with no end yet
        foreach ($one in $log['Records']) {
            if ($one['Id'] -cnotin 9707, 9708, 62408, 62409) { continue }
            if ($one['Id'] -cin 9707, 62408) {
                $start = @{ First = $one; Done = $null; Log = $log; Readings = $readings }
                $starts.Add($start)
                $waiting.Add($start)
                continue
            }
            $of = $null
            foreach ($start in $waiting) {
                if ($null -eq $of -and $start['First']['Id'] -eq $one['Id'] - 1 -and $start['First']['Who'] -ceq $one['Who'] -and
                    [string]::Equals($start['First']['Text'], $one['Text'], [StringComparison]::Ordinal) -and (Test-SoonAfter -One $start['First'] -Later $one)) { $of = $start }
            }
            if ($null -eq $of) { $starts.Add(@{ First = $null; Done = $one; Log = $log; Readings = $readings }); continue }
            $of['Done'] = $one
            $null = $waiting.Remove($of)
        }
    }
    $Run.AutostartStarts = [object[]]@(foreach ($start in $starts) {
            $shown = $start['First']
            if ($null -eq $shown) { $shown = $start['Done'] }
            $fields = $shown['Record']['Fields']
            $entries = [object[]]@()
            $whose = ''
            $isKeyTold = $false
            if ($shown['Id'] -cin 62408, 62409) {
                $fields['AutostartEntry'] = 'not known: an app from a package, whose entry the log does not name'
            } else {
                $key = Find-StartKey -Log $start['Log'] -Readings $start['Readings'] -Of $shown
                $entries = Find-StartEntry -Entries $Run.AutostartEntries -Key $key -Command $shown['Text'] -Sid $shown['Sid'] -Log $start['Log']
                $fields['AutostartEntry'] = Get-StartEntryText -Entries $entries -Key $key
                $isKeyTold = $key['Hive'] -ceq 'the user''s'
                $ofUser = @($entries | Where-Object { $null -ne $_['User'] }).Count
                if (($entries.Count -gt 0 -and $ofUser -eq $entries.Count) -or ($entries.Count -eq 0 -and $isKeyTold)) {
                    $whose = 'user'
                    $fields['EntrySetBy'] = 'not recorded'
                }
                if ($entries.Count -gt 0 -and @($entries | Where-Object { $_['Ordinary'] -ceq '' }).Count -eq 0) { $fields['OrdinaryEntry'] = 'yes' }
            }
            $Run.LastAct++
            $made = @{ First = $null; Done = $null; Entries = $entries; Whose = $whose; IsKeyTold = $isKeyTold; IsRunLikely = $false; Ran = $true; IsWhole = $start['Log']['IsWhole']; StartRecord = $null; MarkedRecords = [System.Collections.Generic.List[object]]::new() }
            if ($fields.ContainsKey('OrdinaryEntry')) { $made['MarkedRecords'].Add($shown['Record']) }
            foreach ($part in 'First', 'Done') {
                if ($null -eq $start[$part]) { continue }
                $made[$part] = $start[$part]['Record']
                $made[$part]['Fields']['Act'] = 'act {0}' -f $Run.LastAct
            }
            if ($null -ne $made['Done'] -and $made['Done']['EventId'] -eq 9708 -and $CompiledHelperTypes['LogonIdNumber']::Of((Get-OneFieldText -Record $made['Done'] -Field 'PID')) -ceq '0') {
                $made['Ran'] = $false
                foreach ($part in 'First', 'Done') {
                    if ($null -eq $made[$part]) { continue }
                    $made[$part]['Fields']['ProgramRan'] = 'no'
                    Move-RecordKind -Record $made[$part] -Kinds @('Shell-Core {0} where the program did not run' -f $made[$part]['EventId']) -RecordsByKind $RecordsByKind
                }
            }
            foreach ($entry in $entries) { $entry['Starts'].Add($made) }
            $made
        })
}

function Find-StartByProcessId {
    # The start of a program that an entry's start has the process ID of, in one boot
    # of one installation: the last of that ID before the 9708, where it is not
    # before the 9707 too, which then is another program's. $null for none.
    # -ByProcess: Get-ProgramStart's by installation, boot and process ID. Pure.
    param([hashtable]$Start, $ByProcess, [hashtable]$HostClock)
    if ($null -eq $Start['First'] -or $null -eq $Start['Done'] -or -not $Start['Ran'] -or $Start['Done']['OrderTicks'] -lt 0 -or $Start['Done']['BootSpan'] -lt 0) { return $null }
    $done = $Start['Done']
    $key = $done['Installation'], $done['BootSpan'], $CompiledHelperTypes['LogonIdNumber']::Of((Get-OneFieldText -Record $done -Field 'PID')) -join "`n"
    if (-not $ByProcess.ContainsKey($key)) { return $null }
    $found = Find-LatestBefore -Candidates $ByProcess[$key] -Placed (New-PlacedRecord -Record $done -HostClock $HostClock)
    if ($null -eq $found -or (Test-RecordEarlier -One $found -Other (New-PlacedRecord -Record $Start['First'] -HostClock $HostClock))) { return $null }
    return $found
}

function Get-RunPath {
    # The path of a run in Prefetch, '' where its file does not prove it. Pure.
    param([hashtable]$Record)
    if (-not (Test-ProvedPath -Record $Record)) { return '' }
    return Get-OneFieldText -Record $Record -Field 'FullPath'
}

function Find-PrefetchStart {
    # The runs in Prefetch that an entry's start can be: of the .exe its command
    # begins with, between its two records, in one installation; none of another
    # program than its entries name, nor one whose start another record gives, which
    # has a process ID of its own. Where nothing tells that one of those left is the
    # entry's, the others count too: the entry can have changed since. -RunsByName: the
    # runs by installation and name; -RowOf: a record's Id to its row; -Places:
    # Get-WindowsPlaceByInstallation's. Pure.
    param([hashtable]$Start, $RunsByName, $RowOf, [hashtable]$Places)
    $first = $Start['First']
    $done = $Start['Done']
    if ($null -eq $first -or $null -eq $done -or -not $Start['Ran'] -or $first['EventId'] -ne 9707 -or $first['OrderTicks'] -lt 0 -or $done['OrderTicks'] -lt 0) { return }
    $place = $Places[$first['Installation']]
    $command = Get-OneFieldText -Record $first -Field 'Command'
    $name = ''
    if ($Start['IsWhole']) {
        $program = Get-EntryProgram -Command $command -Place $place
        if ($null -ne $program) { $name = $program['Name'] }
    } else { $name = [regex]::Match($command, '\A[^"/]+?\.exe(?=["\s]|\z)', 'IgnoreCase, CultureInvariant').Value }
    $name = $name.ToUpperInvariant()
    if ($name.Length -eq 0) { return }
    $key = $first['Installation'] + "`n" + $name.Substring(0, [Math]::Min($name.Length, 29))
    if (-not $RunsByName.ContainsKey($key)) { return }
    $all = [System.Collections.Generic.List[object]]::new()
    $left = [System.Collections.Generic.List[object]]::new()
    $isTold = $false
    foreach ($record in $RunsByName[$key]) {
        if ($record['OrderTicks'] -lt $first['OrderTicks'] -or $record['OrderTicks'] -gt $done['OrderTicks'] -or -not $RowOf.ContainsKey($record['Id'])) { continue }
        $hasOwnId = @($RowOf[$record['Id']]['Records'] | Where-Object { $_['Kinds'] -ccontains 'Security 4688' -or $_['Kinds'] -ccontains 'Sysmon 1' }).Count -gt 0
        $path = Get-RunPath -Record $record
        if ($path.Length -eq 0) { $path = '\' + $name }
        $fits = $Start['Entries'].Count -eq 0
        foreach ($entry in $Start['Entries']) {
            $isSame = Test-EntryProgram -Command $entry['Command'] -Path $path -Record $record -Place $place
            if ($isSame -ne $false) { $fits = $true }
            if ($isSame -and -not $hasOwnId) { $isTold = $true }
        }
        if ($hasOwnId) { continue }
        $all.Add($record)
        if ($fits) { $left.Add($record) }
    }
    if ($left.Count -gt 0 -and -not $isTold) { return $all }
    return $left
}

function Join-AutostartStart {
    # Folds an entry's start into the row of its program's start: its records
    # become entries of that row's CrossReferences with TakenIn, and its caveats on
    # a record go with them. -ProgramPath: of the program that ran, by -ProgramRecord;
    # -Place: Get-WindowsPlace's of its installation, or $null. Changes the row it is given.
    param([hashtable]$Start, [hashtable]$OwnRow, [hashtable]$Row, [bool]$IsByProcessId, [string]$ProgramPath, $ProgramRecord, [hashtable]$Place)
    $references = @(
        $brings = @('Command', 'Header/UserId', 'AutostartEntry', 'EntryTie', 'EntrySetBy')
        @{ Record = $Start['First']; RecordKind = $Start['First']['Kinds'][0]; Via = $Start['First']['Kinds'][0]; Brings = [string[]]$brings; TakenIn = $true }
        $brings = @('PID')
        if ($IsByProcessId) { $brings = @() }
        @{ Record = $Start['Done']; RecordKind = $Start['Done']['Kinds'][0]; Via = $Start['Done']['Kinds'][0]; Brings = [string[]]$brings; TakenIn = $true }
    )
    $Row['CrossReferences'] = [object[]]($Row['CrossReferences'] + $references)
    foreach ($caveat in $OwnRow['Caveats']) {
        if ($caveat.StartsWith('record: ', [StringComparison]::Ordinal)) { Add-RowCaveat -Row $Row -Caveat $caveat }
    }
    # For the noise rule, where the program that ran is known to be the one the entries name.
    if (-not $Start['First']['Fields'].ContainsKey('OrdinaryEntry')) { return }
    foreach ($entry in $Start['Entries']) { if (-not (Test-EntryProgram -Command $entry['Command'] -Path $ProgramPath -Record $ProgramRecord -Place $Place)) { return } }
    foreach ($record in $Row['Records']) {
        if ($record['Kinds'] -cnotcontains 'Security 4688' -and $record['Kinds'] -cnotcontains 'Sysmon 1' -and $record['Kinds'] -cnotcontains 'Prefetch run') { continue }
        $record['Fields']['OrdinaryEntry'] = 'yes'
        $Start['MarkedRecords'].Add($record)
    }
}

function Invoke-AutostartStart {
    # The step 'tying the autostart entries to the starts': folds the row of each
    # start of an autostart entry into that of its program's start, by the process
    # ID, or else, as most likely, into that of the one run of the program that
    # Prefetch has between the start's two records. Any other keeps its own row,
    # which says which runs it can be where there are several. What became of each
    # is in the run log.
    param([hashtable]$Run)
    $starts = [object[]]@($Run.AutostartStarts)
    if ($starts.Count -eq 0 -or $null -eq $Run.HostClock -or $null -eq $Run['SpanOccurrences']) { return }
    $clock = $Run.HostClock
    $places = Get-WindowsPlaceByInstallation -Run $Run
    $rowOf = [System.Collections.Generic.Dictionary[int, object]]::new()
    foreach ($row in $Run.Rows) {
        foreach ($reference in $row['CrossReferences']) { if ($reference['TakenIn']) { $rowOf[$reference['Record']['Id']] = $row } }
        foreach ($record in $row['Records']) { $rowOf[$record['Id']] = $row }
    }
    $byProcess = [System.Collections.Generic.Dictionary[string, System.Collections.Generic.List[object]]]::new()
    foreach ($program in (Get-ProgramStart -Occurrences $Run['SpanOccurrences'] -HostClock $clock)) {
        if ($program['ProcessId'].Length -eq 0 -or $program['First'] -lt 0 -or $program['Record']['BootSpan'] -lt 0) { continue }
        $key = $program['Record']['Installation'], $program['Record']['BootSpan'], $program['ProcessId'] -join "`n"
        if (-not $byProcess.ContainsKey($key)) { $byProcess[$key] = [System.Collections.Generic.List[object]]::new() }
        $byProcess[$key].Add($program)
    }
    $runsByName = [System.Collections.Generic.Dictionary[string, System.Collections.Generic.List[object]]]::new()
    if ($Run.RecordsByKind.ContainsKey('Prefetch run')) {
        foreach ($record in $Run.RecordsByKind['Prefetch run']) {
            $key = $record['Installation'] + "`n" + (Get-OneFieldText -Record $record -Field 'ExecutableName').ToUpperInvariant()
            if (-not $runsByName.ContainsKey($key)) { $runsByName[$key] = [System.Collections.Generic.List[object]]::new() }
            $runsByName[$key].Add($record)
        }
    }

    $counts = [ordered]@{
        'joined by the process ID, with the record of the start' = 0
        'joined as most likely, with the one run of the program in Prefetch' = 0
        'with several such runs, or one that another entry''s start can be too' = 0
        'with no other record of the start' = 0
        'tried, the program did not run' = 0
    }
    $names = [string[]]@($counts.Keys)
    $runsOf = @{} # a start's place to the runs in Prefetch it can be
    $timesMeant = @{} # a run's Id to how many starts it can be
    for ($i = 0; $i -lt $starts.Count; $i++) {
        $found = Find-StartByProcessId -Start $starts[$i] -ByProcess $byProcess -HostClock $clock
        if ($null -ne $found) { $starts[$i]['StartRecord'] = $found['Record']; $starts[$i]['ProgramPath'] = $found['Program']; continue }
        $runsOf[$i] = [object[]]@(Find-PrefetchStart -Start $starts[$i] -RunsByName $runsByName -RowOf $rowOf -Places $places)
        foreach ($record in $runsOf[$i]) { $timesMeant[$record['Id']] = 1 + $timesMeant[$record['Id']] }
    }
    $folded = [System.Collections.Generic.HashSet[object]]::new()
    for ($i = 0; $i -lt $starts.Count; $i++) {
        $start = $starts[$i]
        $shown = $start['First']
        if ($null -eq $shown) { $shown = $start['Done'] }
        if (-not $rowOf.ContainsKey($shown['Id'])) { continue }
        $ownRow = $rowOf[$shown['Id']]
        if (-not $start['Ran']) { $counts[$names[4]]++; continue }
        $taker = $null
        if ($null -ne $start['StartRecord']) {
            if ($rowOf.ContainsKey($start['StartRecord']['Id'])) { $taker = $rowOf[$start['StartRecord']['Id']] }
            $ran = $start['StartRecord']
            $path = $start['ProgramPath']
        } elseif ($runsOf[$i].Count -eq 1 -and $timesMeant[$runsOf[$i][0]['Id']] -eq 1) {
            $ran = $runsOf[$i][0]
            $taker = $rowOf[$ran['Id']]
            $path = Get-RunPath -Record $ran
            $start['IsRunLikely'] = $true
            $shown['Fields']['EntryTie'] = 'most likely this start: the only run of the program between the entry''s two records'
        } elseif ($runsOf[$i].Count -gt 0) {
            $times = [string[]]@(foreach ($record in ($runsOf[$i] | Sort-Object { $_['OrderTicks'] })) { $record['TimeText'] })
            $shown['Fields']['EntryTie'] = 'one of these runs in Prefetch: ' + ($times -join ', ')
            if ($times.Count -eq 1) { $shown['Fields']['EntryTie'] = 'this run in Prefetch, or another entry''s start is: ' + $times[0] }
            $counts[$names[2]]++
            continue
        }
        if ($null -eq $taker) { $counts[$names[3]]++; continue }
        Join-AutostartStart -Start $start -OwnRow $ownRow -Row $taker -IsByProcessId ($null -ne $start['StartRecord']) -ProgramPath $path -ProgramRecord $ran -Place $places[$ran['Installation']]
        $null = $folded.Add($ownRow)
        if ($null -ne $start['StartRecord']) { $counts[$names[0]]++ } else { $counts[$names[1]]++ }
    }
    if ($folded.Count -gt 0) {
        $left = [System.Collections.Generic.List[object]]::new()
        foreach ($row in $Run.Rows) { if (-not $folded.Contains($row)) { $left.Add($row) } }
        $Run.Rows = $left
    }
    $ofEntries = @{ 0 = 0; 1 = 0; 2 = 0 }
    foreach ($start in $starts) { $ofEntries[[Math]::Min($start['Entries'].Count, 2)]++ }
    Write-RunLogField 'Autostart starts' (@(
            'starts in the log of autostart entries: {0}' -f (Format-Count $starts.Count)
            foreach ($name in $names) { '  {0}: {1}' -f $name, (Format-Count $counts[$name]) }
            'their entry: most likely one: {0}; one of several: {1}; not known by name: {2}' -f (Format-Count $ofEntries[1]), (Format-Count $ofEntries[2]), (Format-Count $ofEntries[0])
        ) -join "`n")
}

function New-AutostartOrigin {
    # What a start by an autostart entry is put down by, one of $Run.AutostartStarts:
    # of a user's own entry the account that signed in, which its record names, with
    # Likely, why ($LikelyAutostartNotes), where that is most likely alone; of any
    # other, one that can be either's among them, nobody. Pure.
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '',
        Justification = 'Makes a hashtable in memory; changes nothing outside it.')]
    param([hashtable]$Start)
    if ($Start['Whose'] -cne 'user') { return New-StartOrigin -Via $AutostartVia }
    $record = $Start['First']
    if ($null -eq $record) { $record = $Start['Done'] }
    $origin = New-StartOrigin -Record $record -RecordKind $record['Kinds'][0] -Field 'Header/UserId' -CitedAs $StartOrigin['StartVia']
    $notes = [string[]]@(
        if ($Start['IsRunLikely']) { $LikelyAutostartNotes['Run'] }
        if (-not $Start['IsKeyTold']) { $LikelyAutostartNotes['Key'] }
    )
    $origin['Likely'] = $notes -join '; '
    return $origin
}

function Set-AutostartOrigin {
    # Gives each of -Starts that an autostart entry made, by the process ID
    # (Invoke-AutostartStart), and no task or service, its Origin.
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '',
        Justification = 'Writes to hashtables in memory; changes nothing outside them.')]
    param($Starts, $AutostartStarts)
    $madeBy = [System.Collections.Generic.Dictionary[int, hashtable]]::new() # a start's record's Id to the entry's start
    foreach ($autostart in $AutostartStarts) { if ($null -ne $autostart['StartRecord']) { $madeBy[$autostart['StartRecord']['Id']] = $autostart } }
    if ($madeBy.Count -eq 0) { return }
    foreach ($start in $Starts) {
        if ($null -eq $start['Origin'] -and $madeBy.ContainsKey($start['Record']['Id'])) { $start['Origin'] = New-AutostartOrigin -Start $madeBy[$start['Record']['Id']] }
    }
}
