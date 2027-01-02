# SPDX-License-Identifier: 0BSD
# Copyright (C) 2026 by outis
#
# Functions of noctuary, read by noctuary.ps1; not a script to run.

# USB disks connected and removed: by the log Partition/Diagnostic, whose 1006
# Windows writes when a disk comes, goes or changes, and by the registry, which
# keeps of each device when it was first installed, last connected and last
# removed. A connection and its removal are one act, a row at each end. What is
# said here of Windows is the knowledge base's, inferred unless another certainty
# is given.
#
# A disk is told by the ID of its USB device (the 1006's ParentId, the key's path
# below Enum), one disk an installation: another installation has keys and a log
# of its own. A disk's keys are found in three steps, device, disk and volume:
# Enum\USB, Enum\USBSTOR or Enum\SCSI, Enum\STORAGE\Volume.
#
# That the registry alone shows a connection or a removal is the project's own
# reading: the knowledge base at this release's commit does not hold it (ADR 0012).

# The facts of RECmd's batch file that are read here.
$UsbDiskFacts = @('USB devices', 'USB disks', 'SCSI devices', 'storage volumes', 'device times', 'disk IDs', 'MountedDevices', 'portable devices', 'EMDMgmt', 'MountPoints2')

# What a 1006 says of its disk, by the number in IoctlSupport: the first two of
# Windows 10 1709, the others of every later release. A safe removal on 1709
# reads as 'there'. Of Windows 10 1703, which has the event, no range is known.
$UsbDiskStates = @(
    @{ From = 0; To = 16383; State = 'gone' }
    @{ From = 16384; To = 32767; State = 'there' }
    @{ From = 49152; To = 65535; State = 'there' }
    @{ From = 65536; To = 81919; State = 'gone' }
    @{ From = 81920; To = 98303; State = 'safe removal' }
)
$UsbStatesNotKnownOn = 'Windows 10 1703'

# The properties of a device's key that hold its times, each with the field that
# a record of it has the time in.
$UsbDeviceTimes = @{ '0065' = 'FirstInstalled'; '0066' = 'LastConnected'; '0067' = 'LastRemoved' }

# Up to how many seconds after a start of Windows a disk was in already.
$UsbStartSeconds = 30
# How far apart the times of one coming, or going, can lie in a disk's own keys;
# and, our own choice, the records of its first installation after its coming.
$UsbKeySeconds = 60
# Where a time in the registry stands to the 1006 of the same act, in seconds from
# it to the event: by the key's step, and for a going by what the 1006 says.
$UsbTimeBounds = @{
    'there'        = @{ volume = @(-1, 1); disk = @(-1, 30); device = @(-1, 30) }
    'gone'         = @{ volume = @(-1, 1); disk = @(-1, 1); device = @(-1, 1) }
    'safe removal' = @{ volume = @(-2, 1); disk = @(-2, 1); device = @(-2, 1) }
}
# Up to how many seconds after the 10000 of a volume its 20001 and 20003 stand.
$UsbDriverSeconds = 5

# The container IDs that stand for no device of their own: none, and the computer.
$UsbNoContainers = @('{00000000-0000-0000-0000-000000000000}', '{00000000-0000-0000-FFFF-FFFFFFFFFFFF}')

# Where a boot sector has its file system's name and the volume's serial number,
# four bytes, the lowest first.
$UsbBootSectors = @(
    @{ NameAt = 3; Name = 'NTFS'; SerialAt = 72 }
    @{ NameAt = 82; Name = 'FAT32'; SerialAt = 67 }
    @{ NameAt = 3; Name = 'EXFAT'; SerialAt = 100 }
)

$UsbRegistryAloneCaveat = 'record: by the registry alone, which keeps a device''s first and last connection and its last removal: any between them are not recorded'
$UsbDeviceAloneCaveat = 'record: the device''s own key alone has this time, none of its disk'

function Format-DiskSize {
    # A number of bytes in the largest binary unit it holds one of, '14.91 GiB'.
    # Pure.
    param([long]$Bytes)
    $units = 'bytes', 'KiB', 'MiB', 'GiB', 'TiB'
    $size = [double]$Bytes
    $unit = 0
    while ($size -ge 1024 -and $unit -lt $units.Count - 1) { $size /= 1024; $unit++ }
    if ($unit -eq 0) { return '{0} bytes' -f (Format-Count $Bytes) }
    return $size.ToString('0.00', [Globalization.CultureInfo]::InvariantCulture) + ' ' + $units[$unit]
}

function Get-UsbDiskState {
    # What a 1006 says of its disk, of $UsbDiskStates; '' where its number is of
    # none of them, or on a release whose numbers are not known. Pure.
    param([string]$IoctlSupport, [string]$Release)
    $number = [long]0
    if ($Release -ceq $UsbStatesNotKnownOn -or -not [long]::TryParse($IoctlSupport, [ref]$number)) { return '' }
    foreach ($range in $UsbDiskStates) { if ($number -ge $range['From'] -and $number -le $range['To']) { return $range['State'] } }
    return ''
}

function Get-VolumeSerial {
    # The serial number of a volume, as eight hexadecimal digits, from its boot
    # sector as the 1006 has it, bytes joined by hyphens; '' for any other text.
    # Pure.
    param([string]$BootSector)
    $bytes = ConvertFrom-HexText $BootSector
    if ($null -eq $bytes -or $bytes.Length -lt 104) { return '' }
    foreach ($form in $UsbBootSectors) {
        if ([System.Text.Encoding]::ASCII.GetString($bytes, $form['NameAt'], $form['Name'].Length) -cne $form['Name']) { continue }
        return [BitConverter]::ToUInt32($bytes, $form['SerialAt']).ToString('X8', [Globalization.CultureInfo]::InvariantCulture)
    }
    return ''
}

function Read-UsbRegistry {
    # What the hives say of USB storage, by installation ('current', 'previous'):
    #   Keys       each device's, disk's and volume's key below Enum, in capitals,
    #              to its values by name; Written, to itself as it is written
    #   Times      @{ Key; Field; Time; Record } for each time of one; the same
    #              time of a key in another control set or reading once
    #   DiskIds    a disk's key to its ID
    #   Mounted    MountedDevices, @{ Name; Data }
    #   Names      a volume's key to the name Windows Portable Devices has of it
    #   Cached     the names of EMDMgmt's keys
    #   UserKeys   each user's keys of volumes, @{ Volume; Time; Record }
    # A deleted value is counted and not used.
    param([hashtable]$Run)
    $registry = @{}
    foreach ($installation in 'current', 'previous') {
        $registry[$installation] = @{
            Keys = @{}; Written = @{}; DiskIds = @{}; Names = @{}; Mounted = [System.Collections.Generic.List[object]]::new(); Cached = [System.Collections.Generic.List[string]]::new()
            Times = [System.Collections.Generic.List[object]]::new(); UserKeys = [System.Collections.Generic.List[object]]::new()
        }
    }
    $seen = [System.Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
    foreach ($record in $Run.HiveRecords) {
        if ($null -eq $record -or $UsbDiskFacts -cnotcontains $record['Values']['Category']) { continue }
        $values = $record['Values']
        if ($values['Deleted']) { Add-OpenedCount -Run $Run -Reason 'of USB storage, a deleted value' -Records $record; continue }
        $installation = 'current'
        if ($record['File']['Installation'] -ceq 'previous') { $installation = 'previous' }
        $of = $registry[$installation]
        $written = [string]$values['KeyPath'] -replace '\AROOT\\(?:ControlSet\d+\\)?', ''
        $key = $written.ToUpperInvariant()
        $data = [string]$values['ValueData']
        switch -CaseSensitive ($values['Category']) {
            'device times' {
                if ($key -notmatch '\A(?<key>.+)\\PROPERTIES\\[^\\]+\\(?<property>[0-9A-F]{4})\z' -or -not $UsbDeviceTimes.ContainsKey($Matches['property'])) { break }
                $field = $UsbDeviceTimes[$Matches['property']]
                # RECmd writes a value of bytes as a time with a space for the T.
                $time = ConvertFrom-ToolTimeText -Text $data.Replace(' ', 'T') -Form 'csv'
                if ($null -ne $time -and $seen.Add(@($installation, $Matches['key'], $field, $time.Ticks) -join "`n")) {
                    $of['Times'].Add(@{ Key = $Matches['key']; Field = $field; Time = $time; Record = $record })
                }
                break
            }
            'disk IDs' { $of['DiskIds'][($key -replace '\\DEVICE PARAMETERS\\PARTMGR\z', '')] = $data.Trim('{', '}').ToUpperInvariant(); break }
            'MountedDevices' { $of['Mounted'].Add(@{ Name = [string]$values['ValueName']; Data = $data }); break }
            'portable devices' {
                if ($values['ValueName'] -eq 'FriendlyName' -and $key -match '\\SWD#WPDBUSENUM#(?<volume>.+)\z') { $of['Names'][$Matches['volume']] = $data }
                break
            }
            'EMDMgmt' { $of['Cached'].Add($key.Substring($key.LastIndexOf('\') + 1)); break }
            'MountPoints2' {
                $volume = [Guid]::Empty
                if ([Guid]::TryParse($key.Substring($key.LastIndexOf('\') + 1), [ref]$volume) -and $null -ne $record['TimeUtc'] -and
                    $seen.Add(@($record['File']['InputPath'], $key, $record['TimeUtc'].Ticks) -join "`n")) {
                    $of['UserKeys'].Add(@{ Volume = $volume; Time = $record['TimeUtc']; Record = $record })
                }
                break
            }
            default {
                if (-not $of['Keys'].ContainsKey($key)) { $of['Keys'][$key] = @{}; $of['Written'][$key] = $written }
                if ([string]$values['ValueName'] -ne '') { $of['Keys'][$key][[string]$values['ValueName']] = $data }
            }
        }
    }
    return $registry
}

function Test-DiskKeyOfDevice {
    # Whether a disk's key is of the USB device -DeviceId (USB\<product>\<ID>): a
    # key below Enum\USBSTOR has the device's ID in its own, or the prefix that
    # Windows gives a device's children where it made that ID; one below
    # Enum\SCSI, of a disk on USB Attached SCSI, names nothing of it, and is its by
    # the disk's ID in a 1006, else by the container both are in. The container is
    # our own finding, not reviewed: ADR 0012. Pure.
    param([string]$DiskKey, [string]$DeviceId, [hashtable]$Registry, [string[]]$RegistryIds)
    if ($Registry['DiskIds'].ContainsKey($DiskKey) -and $RegistryIds -ccontains $Registry['DiskIds'][$DiskKey]) { return $true }
    $deviceKey = 'ENUM\' + $DeviceId
    if (-not $Registry['Keys'].ContainsKey($deviceKey)) { return $false }
    $device = $Registry['Keys'][$deviceKey]
    if ($DiskKey.StartsWith('ENUM\USBSTOR\', [StringComparison]::Ordinal)) {
        $own = $DiskKey.Substring($DiskKey.LastIndexOf('\') + 1)
        $prefix = [string]$device['ParentIdPrefix']
        return $own.StartsWith($DeviceId.Substring($DeviceId.LastIndexOf('\') + 1) + '&', [StringComparison]::Ordinal) -or
            ($prefix -ne '' -and $own.StartsWith($prefix, [StringComparison]::OrdinalIgnoreCase))
    }
    $container = [string]$Registry['Keys'][$DiskKey]['ContainerID']
    return [string]$device['Service'] -eq 'UASPSTOR' -and $container -ne '' -and $UsbNoContainers -notcontains $container -and $container -eq [string]$device['ContainerID']
}

function Find-UsbDisk {
    # The USB disks of one installation, in the order of their IDs: @{ DeviceId;
    # Installation; DeviceKey; DiskKeys; VolumeKeys; VolumeNames; KeyAsWritten; Ids; Events; Times; Acts }. DeviceId:
    # USB\<product>\<ID> in capitals, or the disk's own key where no key of its
    # device is there; DeviceKey '' in that case, or where a 1006 alone names it;
    # Events: -Events of it (@{ Record; State }), in the order they were written;
    # Times: Read-UsbRegistry's of its keys, each with its Step, device, disk or
    # volume; Ids: the RegistryId of each of its 1006; VolumeNames: how the names of
    # its volumes' keys begin. A USB storage device with no key of a disk and no
    # 1006 is among them, with no DiskKeys. Pure.
    param([string]$Installation, [hashtable]$Registry, [object[]]$Events)
    $eventsOf = @{}
    foreach ($logged in $Events) {
        $id = ([string]$logged['Record']['Fields']['ParentId']).ToUpperInvariant()
        if (-not $eventsOf.ContainsKey($id)) { $eventsOf[$id] = [System.Collections.Generic.List[object]]::new() }
        $eventsOf[$id].Add($logged)
    }
    $keys = $Registry['Keys']
    $deviceKeys = @($keys.Keys | Where-Object { $_ -match '\AENUM\\USB\\[^\\]+\\[^\\]+\z' -and $keys[$_]['Service'] -in 'USBSTOR', 'UASPSTOR' })
    $ids = @(@($eventsOf.Keys) + @($deviceKeys | ForEach-Object { $_.Substring(5) }) | Sort-Object -Unique)
    $diskKeys = @($keys.Keys | Where-Object { $_ -match '\AENUM\\(?:USBSTOR|SCSI)\\DISK&[^\\]+\\[^\\]+\z' } | Sort-Object)
    $volumeKeys = @($keys.Keys | Where-Object { $_ -match '\AENUM\\STORAGE\\VOLUME\\[^\\]+\z' } | Sort-Object)
    $taken = [System.Collections.Generic.HashSet[string]]::new()
    $disks = [System.Collections.Generic.List[object]]::new()
    foreach ($id in $ids) {
        $disk = @{ DeviceId = $id; Installation = $Installation; DeviceKey = ''; DiskKeys = @(); VolumeKeys = @(); Events = @(); Times = @(); Acts = [System.Collections.Generic.List[object]]::new() }
        if ($keys.ContainsKey('ENUM\' + $id)) { $disk['DeviceKey'] = 'ENUM\' + $id }
        if ($eventsOf.ContainsKey($id)) { $disk['Events'] = @($eventsOf[$id] | Sort-Object -Property { $_['Record']['RecordNumber'] }) }
        $registryIds = [string[]]@($disk['Events'] | ForEach-Object { ([string]$_['Record']['Fields']['RegistryId']).ToUpperInvariant() } | Where-Object { $_ -ne '' } | Sort-Object -Unique)
        $disk['DiskKeys'] = @($diskKeys | Where-Object { Test-DiskKeyOfDevice -DiskKey $_ -DeviceId $id -Registry $Registry -RegistryIds $registryIds })
        foreach ($key in $disk['DiskKeys']) { $null = $taken.Add($key) }
        $disk['Ids'] = $registryIds
        $disks.Add($disk)
    }
    foreach ($key in $diskKeys) {
        if ($taken.Contains($key) -or -not $key.StartsWith('ENUM\USBSTOR\', [StringComparison]::Ordinal)) { continue }
        $disks.Add(@{ DeviceId = $key.Substring(5); Installation = $Installation; DeviceKey = ''; DiskKeys = @($key); VolumeKeys = @(); Events = @(); Times = @(); Ids = @(); Acts = [System.Collections.Generic.List[object]]::new() })
    }
    foreach ($disk in $disks) {
        # A volume's key has the disk's ID, or the disk's own key with # for \.
        $disk['KeyAsWritten'] = ''
        if ($disk['DiskKeys'].Count -gt 0) { $disk['KeyAsWritten'] = $Registry['Written'][$disk['DiskKeys'][0]] }
        $disk['VolumeNames'] = @(
            foreach ($id in $disk['Ids'] + @($disk['DiskKeys'] | Where-Object { $Registry['DiskIds'].ContainsKey($_) } | ForEach-Object { $Registry['DiskIds'][$_] })) { '{' + $id + '}#' }
            foreach ($key in $disk['DiskKeys']) { '_??_' + $key.Substring(5).Replace('\', '#') + '#' }
        )
        $disk['VolumeKeys'] = @($volumeKeys | Where-Object { Test-VolumeName -Name $_.Substring(20) -Disk $disk })
        $disk['Times'] = @(foreach ($time in $Registry['Times']) {
                $step = ''
                if ($time['Key'] -ceq $disk['DeviceKey']) { $step = 'device' } elseif ($disk['DiskKeys'] -ccontains $time['Key']) { $step = 'disk' } elseif ($disk['VolumeKeys'] -ccontains $time['Key']) { $step = 'volume' }
                if ($step -cne '') { @{ Step = $step; Key = $time['Key']; Field = $time['Field']; Time = $time['Time']; Record = $time['Record'] } }
            })
    }
    return ,$disks
}

function Test-VolumeName {
    # Whether the name of a volume's key, in capitals, is of a disk's. Pure.
    param([string]$Name, [hashtable]$Disk)
    foreach ($begins in $Disk['VolumeNames']) { if ($Name.StartsWith($begins, [StringComparison]::Ordinal)) { return $true } }
    return $false
}

function Test-AfterStart {
    # Whether Windows started at most $UsbStartSeconds before a time. Pure.
    param([DateTime]$Time, [DateTime[]]$Starts)
    foreach ($start in $Starts) { if ($start -le $Time -and ($Time - $start).TotalSeconds -le $UsbStartSeconds) { return $true } }
    return $false
}

function Test-StartBetween {
    # Whether Windows started after the one time and up to the other. Pure.
    param([DateTime]$After, [DateTime]$To, [DateTime[]]$Starts)
    foreach ($start in $Starts) { if ($start -gt $After -and $start -le $To) { return $true } }
    return $false
}

function Group-UsbTime {
    # Times of a disk's keys, -Times, as the comings or goings they tell: each a
    # list of those at most $UsbKeySeconds after its first. Pure.
    param([object[]]$Times)
    $group = $null
    foreach ($time in @($Times | Sort-Object -Property { $_['Time'] })) {
        if ($null -ne $group -and ($time['Time'] - $group[0]['Time']).TotalSeconds -le $UsbKeySeconds) { $group.Add($time); continue }
        if ($null -ne $group) { ,$group }
        $group = [System.Collections.Generic.List[object]]::new()
        $group.Add($time)
    }
    if ($null -ne $group) { ,$group }
}

function Find-EntryOfTime {
    # The entry (Get-UsbDiskEntry) of a 1006 that a time of the registry lies
    # beside, by $UsbTimeBounds; $null for none. Pure.
    param([hashtable]$Time, $Entries, [string[]]$States)
    foreach ($entry in $Entries) {
        if ($null -eq $entry['Record'] -or $States -cnotcontains $entry['State']) { continue }
        $bounds = $UsbTimeBounds[$entry['State']][$Time['Step']]
        $seconds = ($entry['Time'] - $Time['Time']).TotalSeconds
        if ($seconds -ge $bounds[0] -and $seconds -le $bounds[1]) { return $entry }
    }
    return $null
}

function Get-UsbDiskEntry {
    # What the log and the registry say of one disk's comings and goings, in their
    # order: a List of @{ State; Time; AtStart; Record; Times }. State: there,
    # gone, or safe removal; Record the 1006, $null where the registry alone says
    # it; Times the registry's beside it or that say it. The 1006 stand in the
    # order they were written, whatever their times, and what the registry alone
    # tells before the first of a later time. What Windows says at its start of a
    # safe removal is that the disk is there. -KnownBefore: whether an earlier
    # installation had the disk, whose first installation here is then the
    # upgrade's. Pure.
    param([hashtable]$Disk, [DateTime[]]$Starts, [bool]$KnownBefore)
    $entries = [System.Collections.Generic.List[object]]::new()
    foreach ($logged in $Disk['Events']) {
        if ($logged['State'] -ceq '') { continue }
        $time = $logged['Record']['Time']
        $entry = @{ State = $logged['State']; Time = $time; AtStart = (Test-AfterStart -Time $time -Starts $Starts); Record = $logged['Record']; Times = [System.Collections.Generic.List[object]]::new() }
        if ($entry['AtStart'] -and $entry['State'] -ceq 'safe removal') { $entry['State'] = 'there' }
        $entries.Add($entry)
    }
    $alone = [System.Collections.Generic.List[object]]::new()
    foreach ($kind in @{ Field = 'LastConnected'; States = @('there') }, @{ Field = 'LastRemoved'; States = @('gone', 'safe removal') }) {
        # Each time by itself: one that lies beside no 1006 is of another act.
        $left = @(foreach ($time in $Disk['Times']) {
                if ($time['Field'] -cne $kind['Field']) { continue }
                $entry = Find-EntryOfTime -Time $time -Entries $entries -States $kind['States']
                if ($null -eq $entry) { $time } else { $entry['Times'].Add($time) }
            })
        foreach ($group in @(Group-UsbTime -Times $left)) {
            # The device's own time stands for the others.
            $first = @($group | Sort-Object -Property { [Array]::IndexOf(@('device', 'disk', 'volume'), $_['Step']) }, { $_['Time'] })[0]
            $entry = @{ State = $kind['States'][0]; Time = $first['Time']; AtStart = (Test-AfterStart -Time $first['Time'] -Starts $Starts); Record = $null; Times = [System.Collections.Generic.List[object]]::new() }
            $entry['Times'].AddRange($group)
            $alone.Add($entry)
        }
    }
    # The first installation, by the device's key, else its disk's: beside a 1006,
    # or a last connection that the registry alone tells, else a coming of its own.
    $installed = @($Disk['Times'] | Where-Object { $_['Field'] -ceq 'FirstInstalled' -and $_['Step'] -cne 'volume' } | Sort-Object -Property { [Array]::IndexOf(@('device', 'disk'), $_['Step']) }, { $_['Time'] })
    if ($installed.Count -gt 0 -and -not $KnownBefore) {
        $first = $installed[0]
        $entry = Find-EntryOfTime -Time $first -Entries $entries -States 'there'
        foreach ($one in $alone) { if ($null -eq $entry -and $one['State'] -ceq 'there' -and [Math]::Abs(($one['Time'] - $first['Time']).TotalSeconds) -le $UsbStartSeconds) { $entry = $one } }
        if ($null -eq $entry) {
            $entry = @{ State = 'there'; Time = $first['Time']; AtStart = (Test-AfterStart -Time $first['Time'] -Starts $Starts); Record = $null; Times = [System.Collections.Generic.List[object]]::new() }
            $alone.Add($entry)
        }
        $entry['Times'].Add($first)
    }
    foreach ($entry in @($alone | Sort-Object -Property { $_['Time'] })) {
        $place = 0
        for ($i = 0; $i -lt $entries.Count; $i++) { if ($entries[$i]['Time'] -le $entry['Time']) { $place = $i + 1 } }
        # Windows empties a key's last removal when its device comes again, so one
        # that is there is of the last coming, whatever its time.
        if ($entry['State'] -ceq 'gone') {
            for ($i = $place; $i -lt $entries.Count; $i++) { if (@($entries[$i]['Times'] | Where-Object { $_['Field'] -ceq 'LastConnected' -and $_['Key'] -ceq $entry['Times'][0]['Key'] }).Count -gt 0) { $place = $i + 1 } }
        }
        $entries.Insert($place, $entry)
    }
    return ,$entries
}

function Get-UsbDiskAct {
    # A disk's connections, from Get-UsbDiskEntry's: a List of @{ AtStart; Coming;
    # Going; Still; Drivers; Users }. Coming: the entry that begins it, $null where
    # a removal alone is recorded; AtStart: the disk was in already when Windows
    # started; Going: the entry that ends it, $null where none is recorded;
    # Still: the others, of a disk that stayed in, or went already. A disk that is
    # said to be there once more was connected anew only where Windows started
    # since and the disk did not come with that start, or where the connection before
    # is the registry's alone. Pure.
    param($Entries, [DateTime[]]$Starts)
    $acts = [System.Collections.Generic.List[object]]::new()
    $open = $null
    $previous = $null
    foreach ($entry in $Entries) {
        $startBetween = $null -ne $previous -and (Test-StartBetween -After $previous['Time'] -To $entry['Time'] -Starts $Starts)
        # A gap between two records of the log tells nothing of one that it lacks.
        $bothInLog = $null -ne $previous -and $null -ne $previous['Record'] -and $null -ne $entry['Record']
        $previous = $entry
        $last = $null
        if ($acts.Count -gt 0) { $last = $acts[$acts.Count - 1] }
        if ($entry['State'] -ceq 'there') {
            if ($null -ne $open -and ($entry['AtStart'] -or ($bothInLog -and -not $startBetween))) { $open['Still'].Add($entry); continue }
            $open = New-UsbDiskAct -Coming $entry
            $acts.Add($open)
        } elseif ($null -ne $open) {
            $open['Going'] = $entry
            $open = $null
        } elseif ($null -ne $last -and -not $startBetween -and $null -ne $entry['Record'] -and
            ($last['Going']['State'] -ceq 'safe removal' -or ($entry['Time'] - $last['Going']['Time']).TotalSeconds -le $UsbKeySeconds)) {
            # Taken out after its safe removal, or another disk of a card reader.
            $last['Still'].Add($entry)
        } else {
            $alone = New-UsbDiskAct -Coming $null
            $alone['Going'] = $entry
            $acts.Add($alone)
        }
    }
    return ,$acts
}

function New-UsbDiskAct {
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '',
        Justification = 'Makes a hashtable in memory; changes nothing outside it.')]
    param($Coming)
    return @{ AtStart = ($null -ne $Coming -and $Coming['AtStart']); Coming = $Coming; Going = $null; Still = [System.Collections.Generic.List[object]]::new()
        Drivers = [System.Collections.Generic.List[object]]::new(); Users = [System.Collections.Generic.List[object]]::new() }
}

function Find-ActAt {
    # The connection of a disk that a time lies in, a second before it among them;
    # $null for none. One with no recorded end goes on to the next; one whose end
    # has the earlier time, the clock set back in it, has no bound after it. Pure.
    param([hashtable]$Disk, [DateTime]$Time)
    $found = $null
    foreach ($act in $Disk['Acts']) {
        if ($null -eq $act['Coming'] -or $act['Coming']['Time'] -gt $Time.AddSeconds(1)) { continue }
        $found = $act
        if ($null -ne $act['Going'] -and $act['Going']['Time'] -ge $act['Coming']['Time'] -and $act['Going']['Time'].AddSeconds(1) -lt $Time) { $found = $null }
    }
    return $found
}

function Add-UsbDriverRecord {
    # Ties the records of a volume's first installation to the connection of its
    # disk: a 10000 whose device ID names a volume of a USB disk, with the 20003,
    # and on some releases the 20001, of the same ID that follow it. Each leaves the
    # kinds it had for the one that only adds to that connection. One that lies in
    # no connection stays as it is.
    param($RecordsByKind, [object[]]$Disks)
    $fieldOf = @{ 'DriverFrameworks-UserMode 10000' = 'UMDFDeviceInstallBegin/DeviceId'; 'UserPnp 20003' = 'AddServiceID/DeviceInstanceID'; 'UserPnp 20001' = 'InstallDeviceID/DeviceInstanceID' }
    if (-not $RecordsByKind.ContainsKey('DriverFrameworks-UserMode 10000') -or -not $RecordsByKind.ContainsKey('UserPnp 20003')) { return }
    $form = '\ASWD\\WPDBUSENUM\\(?<volume>.+)\z'
    $tied = [System.Collections.Generic.List[object]]::new()
    foreach ($first in $RecordsByKind['DriverFrameworks-UserMode 10000']) {
        $id = Get-OneFieldText -Record $first -Field $fieldOf['DriverFrameworks-UserMode 10000']
        if ($null -eq $first['Time'] -or $id -notmatch $form) { continue }
        $volume = $Matches['volume'].ToUpperInvariant()
        $act = $null
        foreach ($disk in $Disks) {
            if ($disk['Installation'] -cne $first['Installation']) { continue }
            if (Test-VolumeName -Name $volume -Disk $disk) { $act = Find-ActAt -Disk $disk -Time $first['Time'] }
        }
        if ($null -eq $act) { continue }
        $with = @(foreach ($kind in 'UserPnp 20003', 'UserPnp 20001') {
                if (-not $RecordsByKind.ContainsKey($kind)) { continue }
                foreach ($record in $RecordsByKind[$kind]) {
                    if ($null -eq $record['Time'] -or $record['Installation'] -cne $first['Installation'] -or $id -ne (Get-OneFieldText -Record $record -Field $fieldOf[$kind])) { continue }
                    $seconds = ($record['Time'] - $first['Time']).TotalSeconds
                    if ($seconds -ge 0 -and $seconds -le $UsbDriverSeconds) { @{ Kind = $kind; Record = $record } }
                }
            })
        if (@($with | Where-Object { $_['Kind'] -ceq 'UserPnp 20003' }).Count -eq 0) { continue }
        $tied.Add(@{ Act = $act; Kind = 'DriverFrameworks-UserMode 10000'; Record = $first })
        foreach ($one in $with) { $tied.Add(@{ Act = $act; Kind = $one['Kind']; Record = $one['Record'] }) }
    }
    foreach ($one in $tied) {
        $one['Record']['Fields']['UsbDiskSays'] = 'volume installed'
        Move-RecordKind -Record $one['Record'] -Kinds ($one['Kind'] + ' where it is a USB disk''s volume') -RecordsByKind $RecordsByKind
        $one['Act']['Drivers'].Add($one['Record'])
    }
}

function Move-RecordKind {
    # Gives a record other kinds, in -RecordsByKind too.
    param([hashtable]$Record, [string[]]$Kinds, $RecordsByKind)
    foreach ($kind in $Record['Kinds']) { if ($Kinds -cnotcontains $kind -and $RecordsByKind.ContainsKey($kind)) { $null = $RecordsByKind[$kind].Remove($Record) } }
    foreach ($kind in $Kinds) {
        if ($Record['Kinds'] -ccontains $kind) { continue }
        if (-not $RecordsByKind.ContainsKey($kind)) { $RecordsByKind[$kind] = [System.Collections.Generic.List[object]]::new() }
        $RecordsByKind[$kind].Add($Record)
    }
    $Record['Kinds'] = $Kinds
}

function Test-MountedData {
    # Whether the data that MountedDevices has of a volume, bytes joined by
    # hyphens, is of a disk: the signature of its master boot record and a place on
    # it, the ID of a partition of its table, or a text with the disk's own key.
    # Pure.
    param([string]$Data, [hashtable]$Marks)
    if ($Data.Length -eq 35) { return $Marks['Signatures'] -ccontains $Data.Substring(0, 11) }
    if ($Data.Length -eq 71 -and $Data.StartsWith('44-4D-49-4F-3A-49-44-3A-', [StringComparison]::Ordinal)) { return Test-PartitionId -IdBytes $Data.Substring(24) -Marks $Marks }
    $bytes = ConvertFrom-HexText $Data
    if ($null -eq $bytes) { return $false }
    $text = (Read-ZeroEndedText -Bytes $bytes -Start 0).ToUpperInvariant()
    foreach ($name in $Marks['DiskNames']) { if ($text.Contains($name)) { return $true } }
    return $false
}

function Test-PartitionId {
    # Whether a partition's ID, its bytes joined by hyphens, is in a partition
    # table of the disk. Pure.
    param([string]$IdBytes, [hashtable]$Marks)
    foreach ($table in $Marks['PartitionTables']) { if ($table.Contains($IdBytes)) { return $true } }
    return $false
}

function Get-UsbDiskMark {
    # What tells that a volume is of a disk, in the forms MountedDevices and a
    # user's keys have it: @{ Signatures; PartitionTables; DiskNames }, the first two
    # bytes joined by hyphens, from its 1006, the last its keys below Enum\USBSTOR
    # with # for \. Pure.
    param([hashtable]$Disk)
    $signatures = @(); $tables = @()
    foreach ($logged in $Disk['Events']) {
        # Four bytes at 440 of the master boot record.
        $record = [string]$logged['Record']['Fields']['Mbr']
        if ($record.Length -ge 1331 -and $record.Substring(1320, 11) -cne '00-00-00-00') { $signatures += $record.Substring(1320, 11) }
        $table = [string]$logged['Record']['Fields']['PartitionTable']
        if ($table -ne '') { $tables += $table }
    }
    return @{ Signatures = @($signatures | Sort-Object -Unique); PartitionTables = @($tables | Sort-Object -Unique)
        DiskNames = @($Disk['DiskKeys'] | Where-Object { $_.StartsWith('ENUM\USBSTOR\', [StringComparison]::Ordinal) } | ForEach-Object { $_.Substring(5).Replace('\', '#') + '#' }) }
}

function Test-VolumeOfDisk {
    # Whether a volume's ID is of a disk: with a master boot record the ID is made
    # of the disk's signature, zeros and the volume's place; with a partition table
    # by IDs it is the partition's; else MountedDevices can have it. Pure.
    param([Guid]$Volume, [hashtable]$Marks, [hashtable]$Registry)
    $bytes = [BitConverter]::ToString($Volume.ToByteArray())
    if ($bytes.Substring(12, 11) -ceq '00-00-00-00' -and $Marks['Signatures'] -ccontains $bytes.Substring(0, 11)) { return $true }
    if (Test-PartitionId -IdBytes $bytes -Marks $Marks) { return $true }
    $name = '\??\Volume' + $Volume.ToString('B')
    foreach ($mounted in $Registry['Mounted']) { if ($mounted['Name'] -eq $name -and (Test-MountedData -Data $mounted['Data'] -Marks $Marks)) { return $true } }
    return $false
}

function Get-UsbDiskName {
    # What a disk calls itself, @{ Maker; Model; Name }: by its last 1006, else by
    # the name of its key, else its device's product. Name: maker and model, the
    # maker once. Pure.
    param([hashtable]$Disk)
    $maker = ''; $model = ''
    foreach ($logged in $Disk['Events']) {
        # The event has NULL for what the disk does not give.
        $given = ([string]$logged['Record']['Fields']['Model'] -creplace '\A\s*NULL\s*\z', '').Trim()
        if ($given -ne '') { $model = $given; $maker = ([string]$logged['Record']['Fields']['Manufacturer'] -creplace '\A\s*NULL\s*\z', '').Trim() }
    }
    if ($model -eq '' -and $Disk['DiskKeys'].Count -gt 0 -and $Disk['KeyAsWritten'] -match '\\Disk&Ven_(?<maker>[^&\\]*)&Prod_(?<model>[^&\\]*)') {
        $maker = $Matches['maker'].Replace('_', ' ').Trim(); $model = $Matches['model'].Replace('_', ' ').Trim()
    }
    $name = $model
    if ($maker -ne '' -and -not $model.StartsWith($maker, [StringComparison]::OrdinalIgnoreCase)) { $name = ($maker + ' ' + $model).Trim() }
    if ($name -eq '') { $name = $Disk['DeviceId'].Split('\')[1] }
    return @{ Maker = $maker; Model = $model; Name = $name }
}

function Get-UsbDiskValue {
    # What a row says of its disk, by field, each left out where nothing is known:
    #   DiskName, DiskMaker, DiskModel   Get-UsbDiskName's
    #   DeviceId         the ID of the disk's USB device
    #   DiskSerial       the serial number in that ID
    #   IdMadeByWindows  the same where Windows made it, for a device that gives
    #                    none: it goes with the port, not the device
    #   DiskSize         Format-DiskSize's, or that there was no medium in it
    #   VolumeName, VolumeSerial, DriveLetter   string[], a volume each; the letter
    #                    is the last that the registry has for it, with no time
    # Name, letter and, where the act's own 1006 have none, size and serial number
    # are the disk's at another time than the act's. -Act: one of its acts. Pure.
    param([hashtable]$Disk, [hashtable]$Registry, [hashtable]$Act, [hashtable]$Marks)
    $said = Get-UsbDiskName -Disk $Disk
    $value = [ordered]@{ DiskName = $said['Name']; DiskMaker = $said['Maker']; DiskModel = $said['Model']; DeviceId = $Disk['DeviceId'] }
    $id = $Disk['DeviceId'].Substring($Disk['DeviceId'].LastIndexOf('\') + 1)
    if ($id.Length -gt 1 -and $id[1] -eq '&') { $value['IdMadeByWindows'] = $id + ' (of the USB port, not of the disk, which gives no serial number)' }
    elseif ($Disk['DeviceId'].StartsWith('USB\', [StringComparison]::Ordinal)) { $value['DiskSerial'] = $id }
    else { $value['DiskSerial'] = $id -replace '&\d+\z', '' }

    $ofAct = @(foreach ($entry in @($Act['Coming']; $Act['Still']; $Act['Going'])) { if ($null -ne $entry -and $null -ne $entry['Record']) { $entry['Record'] } })
    $ofDisk = @($Disk['Events'] | ForEach-Object { $_['Record'] })
    $size = [long]0
    $serials = @()
    foreach ($records in $ofAct, $ofDisk) {
        if ($size -eq 0) {
            foreach ($record in $records) { $bytes = [long]0; if ([long]::TryParse([string]$record['Fields']['Capacity'], [ref]$bytes) -and $bytes -gt 0) { $size = $bytes } }
        }
        if ($serials.Count -gt 0) { continue }
        $read = @(foreach ($record in $records) { foreach ($field in 'Vbr0', 'Vbr1', 'Vbr2', 'Vbr3') { Get-VolumeSerial -BootSector ([string]$record['Fields'][$field]) } })
        $serials = @($read | Where-Object { $_ -ne '' } | Sort-Object -Unique)
    }
    if ($size -gt 0) { $value['DiskSize'] = Format-DiskSize -Bytes $size } elseif ($ofDisk.Count -gt 0) { $value['DiskSize'] = 'no medium in it' }
    if ($serials.Count -eq 0) {
        $serials = @(foreach ($cached in $Registry['Cached']) {
                $number = [uint32]0
                if (-not [uint32]::TryParse($cached.Substring($cached.LastIndexOf('_') + 1), [ref]$number)) { continue }
                foreach ($name in $Marks['DiskNames']) { if ($cached.Contains($name)) { $number.ToString('X8', [Globalization.CultureInfo]::InvariantCulture) } }
            })
    }
    # A volume with no name has a drive's root for one.
    $names = @($Registry['Names'].Keys | Sort-Object | Where-Object { Test-VolumeName -Name $_ -Disk $Disk } | ForEach-Object { $Registry['Names'][$_].Trim() })
    $value['VolumeName'] = [string[]]@($names | Where-Object { $_ -notmatch '\A(?:[A-Z]:\\?)?\z' } | Select-Object -Unique)
    $value['VolumeSerial'] = [string[]]@($serials | Select-Object -Unique)
    $letters = @($Registry['Mounted'] | Where-Object { $_['Name'] -match '\A\\DosDevices\\[A-Z]:\z' -and (Test-MountedData -Data $_['Data'] -Marks $Marks) })
    $value['DriveLetter'] = [string[]]@($letters | ForEach-Object { $_['Name'].Substring(12) } | Sort-Object -Unique)
    return $value
}

function New-UsbTimeRecord {
    # A record (New-KeptRecord) of one of the registry's times of a disk, -Time of
    # Find-UsbDisk's Times, of the kind -Kind: put with the others and returned.
    # -Add: Add-UsbDiskRecord's parameters.
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '',
        Justification = 'Makes an object in memory; changes nothing outside it.')]
    param([hashtable]$Time, [string]$Kind, [string]$Act, [hashtable]$Add, [string]$Caveat = '')
    $line = $Time['Record']
    $fields = [System.Collections.Generic.Dictionary[string, object]]::new()
    $fields['Act'] = $Act
    $knownUtc = $Add['Run']['UtcFields'].Contains($Kind + '|' + $Time['Field'])
    $record = New-KeptRecord -Id $Add['Records'].Count -Kinds $Kind -Fields $fields -Time $Time['Time'] -TimeText (ConvertTo-TimeText -Time $Time['Time'] -KnownUtc $knownUtc) `
        -TimeField $Time['Field'] -TimeLabel ('RECmd ' + $Time['Field']) -File $line['File'] -SourceKey ($Time['Key'] -replace '\AENUM\\([^\\]+).*\z', 'Enum\$1') `
        -OutputFile $line['OutputFile'] -Line $line['Line'] -Caveat $Caveat
    Add-OtherRecord -Record $record @Add
    return $record
}

function Add-UsbEntryRecord {
    # Gives the records of an entry (Get-UsbDiskEntry's) that begins or ends a
    # connection their kinds and -Act: the 1006, of the kind that -Says names in
    # $RecordKindTests, with the registry's times beside it, else the time that
    # alone tells it, of -RegistryKind. The one that tells it is returned.
    param([hashtable]$Entry, [string]$Says, [string]$RegistryKind, [string]$Act, [hashtable]$Add)
    $beside = @{ FirstInstalled = 'USB disk first installed, by the registry beside an event'; LastConnected = 'USB disk last connected, by the registry beside an event'
        LastRemoved = 'USB disk last removed, by the registry beside an event' }
    $order = @('device', 'disk', 'volume')
    $times = @($Entry['Times'] | Sort-Object -Property { $_['Field'] }, { [Array]::IndexOf($order, $_['Step']) }, { $_['Time'] })
    $telling = $Entry['Record']
    $own = $null
    if ($null -ne $telling) { Set-UsbEventKind -Record $telling -Says $Says -Act $Act -RecordsByKind $Add['RecordsByKind'] }
    else {
        $own = @($times | Where-Object { $_['Time'] -eq $Entry['Time'] })[0]
        $caveats = @($UsbRegistryAloneCaveat)
        if ($own['Field'] -cne 'FirstInstalled' -and @($times | Where-Object { $_['Step'] -cne 'device' }).Count -eq 0) { $caveats += $UsbDeviceAloneCaveat }
        $kind = $RegistryKind
        if ($own['Field'] -ceq 'FirstInstalled' -and -not $Entry['AtStart']) { $kind = 'USB disk first installed, by the registry' }
        $telling = New-UsbTimeRecord -Time $own -Kind $kind -Act $Act -Add $Add -Caveat ($caveats -join '; ')
    }
    # Of each property one time: the device's, where its key has it.
    $done = @()
    if ($null -ne $own) { $done += $own['Field'] }
    foreach ($time in $times) {
        if ($done -ccontains $time['Field']) { continue }
        $done += $time['Field']
        $null = New-UsbTimeRecord -Time $time -Kind $beside[$time['Field']] -Act $Act -Add $Add
    }
    return $telling
}

function Set-UsbEventKind {
    # Puts a 1006 under the kind that -Says names, beside its event's own, and in
    # an act.
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '',
        Justification = 'Changes an object in memory; changes nothing outside it.')]
    param([hashtable]$Record, [string]$Says, [string]$Act, $RecordsByKind)
    $kindOf = @{
        'connected' = 'Partition 1006 where a USB disk was connected'; 'there at a start of Windows' = 'Partition 1006 where a USB disk was there at a start of Windows'
        'removed' = 'Partition 1006 where a USB disk was removed'; 'removed, there at a start of Windows' = 'Partition 1006 where a USB disk there at a start of Windows was removed'
        'neither' = 'Partition 1006 where a USB disk was neither connected nor removed'
    }
    $Record['Fields']['UsbDiskSays'] = $Says
    $Record['Fields']['Act'] = $Act
    Move-RecordKind -Record $Record -Kinds @('Partition 1006', $kindOf[$Says]) -RecordsByKind $RecordsByKind
}

function Test-UsbTimeUtc {
    # Whether a time is known to be UTC on the host's release: one of the
    # registry's times of a device, by its field, an event's (TimeCreated) or the
    # last write of a key (LastWriteTimestamp). Pure.
    param([hashtable]$Run, [string]$Field)
    if ($Field -ceq 'TimeCreated') { return $Run.UtcFields.Contains('|TimeCreated') }
    # Any key's, as the key of the Run box has it.
    if ($Field -ceq 'LastWriteTimestamp') { return $Run.UtcFields.Contains('RunMRU key|LastWriteTimestamp') }
    $kindOf = @{ FirstInstalled = 'USB disk first installed, by the registry'; LastConnected = 'USB disk last connected, by the registry'; LastRemoved = 'USB disk last removed, by the registry' }
    return $Run.UtcFields.Contains($kindOf[$Field] + '|' + $Field)
}

function Read-UsbDiskEvent {
    # The 1006 of USB disks, by installation: each a List of @{ Record; State },
    # Get-UsbDiskState's. Those of other disks, and those that do not tell, are
    # counted in -Counted.
    param([hashtable]$Run, $RecordsByKind, [hashtable]$Counted)
    $events = @{ current = [System.Collections.Generic.List[object]]::new(); previous = [System.Collections.Generic.List[object]]::new() }
    if (-not $RecordsByKind.ContainsKey('Partition 1006')) { return $events }
    foreach ($record in $RecordsByKind['Partition 1006']) {
        if ((Get-OneFieldText -Record $record -Field 'BusType') -cne '7') { $Counted['Others']++; continue }
        $Counted['OfUsb']++
        # The release of the installation in Windows.old is not read.
        $release = ''
        if ($record['Installation'] -cne 'previous') { $release = [string]$Run.HostFacts['Release'] }
        $state = Get-UsbDiskState -IoctlSupport (Get-OneFieldText -Record $record -Field 'IoctlSupport') -Release $release
        $isOfDevice = $null -ne $record['Time'] -and (Get-OneFieldText -Record $record -Field 'ParentId') -ne ''
        if (-not $isOfDevice -or $state -ceq '') { $Counted['NotTold']++ }
        if ($isOfDevice) { $events[$record['Installation']].Add(@{ Record = $record; State = $state }) }
    }
    return $events
}

function Add-UsbUserKey {
    # Puts each user's key of a volume of the disk, last written while it was
    # there, with the connection it lies in. -Users: a hive's path in the input to
    # Get-HiveUser's, kept from one disk to the next.
    param([hashtable]$Run, [hashtable]$Disk, [hashtable]$Registry, [hashtable]$Marks, [hashtable]$Users, [hashtable]$Counted)
    foreach ($key in $Registry['UserKeys']) {
        if (-not (Test-VolumeOfDisk -Volume $key['Volume'] -Marks $Marks -Registry $Registry)) { continue }
        $act = Find-ActAt -Disk $Disk -Time $key['Time']
        if ($null -eq $act) { continue }
        $file = $key['Record']['File']
        if (-not $Users.ContainsKey($file['InputPath'])) { $Users[$file['InputPath']] = Get-HiveUser -File $file -HiveRecords $Run.HiveRecords }
        $act['Users'].Add(('{0} ({1})' -f $Users[$file['InputPath']]['Folder'], (ConvertTo-TimeText -Time $key['Time'] -KnownUtc (Test-UsbTimeUtc -Run $Run -Field 'LastWriteTimestamp'))))
        $Counted['UserKeys']++
    }
}

function Get-FirstUsbTime {
    # When a disk was first connected, on record: @{ Time; KnownUtc; IsInstallation }
    # of its first connection, or of its first installation where that came before;
    # IsInstallation: whether that connection has a record of the first
    # installation. $null where no connection is recorded. Pure.
    param([hashtable]$Run, [hashtable]$Disk)
    $act = @($Disk['Acts'] | Where-Object { $null -ne $_['Coming'] })[0]
    if ($null -eq $act) { return $null }
    $coming = $act['Coming']
    $field = 'TimeCreated'
    if ($null -eq $coming['Record']) { $field = $coming['Times'][0]['Field'] }
    $first = @{ Time = $coming['Time']; KnownUtc = (Test-UsbTimeUtc -Run $Run -Field $field); IsInstallation = $false }
    # A volume made on a known disk leaves these records too, but later on.
    foreach ($record in $act['Drivers']) { if (($record['Time'] - $coming['Time']).TotalSeconds -le $UsbKeySeconds) { $first['IsInstallation'] = $true } }
    foreach ($entry in @($coming; $act['Still'])) { foreach ($time in $entry['Times']) { if ($time['Field'] -ceq 'FirstInstalled') { $first['IsInstallation'] = $true } } }
    if ($first['IsInstallation'] -or $Disk['KnownBefore']) { return $first }
    foreach ($time in $Disk['Times']) {
        if ($time['Field'] -cne 'FirstInstalled' -or $time['Step'] -ceq 'volume' -or $time['Time'] -ge $first['Time']) { continue }
        $first['Time'] = $time['Time']
        $first['KnownUtc'] = Test-UsbTimeUtc -Run $Run -Field 'FirstInstalled'
    }
    return $first
}

function Add-UsbActRecord {
    # Gives the records of one connection, -Act (Get-UsbDiskAct's), their kinds and
    # their act, and puts -Value, what a row says of the disk, on its first record
    # with what it says of this connection:
    #   RemovalNotRecorded  where no removal is recorded
    #   StillThere          of such a one, the last time the disk is recorded as there
    #   SignedIn            string[], each user signed in while it was there, by
    #                       the user's own key of its volume, and when that was last
    #                       written
    param([hashtable]$Act, $Value, [hashtable]$Add, [hashtable]$Counted)
    $run = $Add['Run']
    $run.LastAct++
    $name = 'act {0}' -f $run.LastAct
    $words = @{ Coming = 'connected'; Going = 'removed'; ComingKind = 'USB disk last connected, by the registry'; GoingKind = 'USB disk last removed, by the registry' }
    if ($Act['AtStart']) {
        $words = @{ Coming = 'there at a start of Windows'; ComingKind = 'USB disk there at a start of Windows, by the registry'
            Going = 'removed, there at a start of Windows'; GoingKind = 'USB disk last removed that was there at a start of Windows, by the registry' }
    }
    $first = $null
    if ($null -ne $Act['Coming']) {
        $first = Add-UsbEntryRecord -Entry $Act['Coming'] -Says $words['Coming'] -RegistryKind $words['ComingKind'] -Act $name -Add $Add
        if ($Act['AtStart']) { $Counted['AtStart']++ } else { $Counted['Comings']++ }
    }
    foreach ($entry in $Act['Still']) { if ($null -ne $entry['Record']) { Set-UsbEventKind -Record $entry['Record'] -Says 'neither' -Act $name -RecordsByKind $Add['RecordsByKind'] } }
    foreach ($record in $Act['Drivers']) { $record['Fields']['Act'] = $name }
    if ($null -ne $Act['Going']) {
        $last = Add-UsbEntryRecord -Entry $Act['Going'] -Says $words['Going'] -RegistryKind $words['GoingKind'] -Act $name -Add $Add
        if ($null -eq $first) { $first = $last }
        $Counted['Removals']++
    } else {
        $Value['RemovalNotRecorded'] = 'yes'
        if ($Act['Still'].Count -gt 0) {
            $still = $Act['Still'][$Act['Still'].Count - 1]
            $field = 'TimeCreated'
            if ($null -eq $still['Record']) {
                $field = 'LastConnected'
                $null = Add-UsbEntryRecord -Entry $still -RegistryKind 'USB disk last connected, by the registry beside an event' -Act $name -Add $Add
            }
            $Value['StillThere'] = ConvertTo-TimeText -Time $still['Time'] -KnownUtc (Test-UsbTimeUtc -Run $run -Field $field)
            if ($still['AtStart']) { $Value['StillThere'] += ' (a start of Windows)' }
        }
    }
    foreach ($entry in $Act['Coming'], $Act['Going']) { if ($null -ne $entry -and $null -eq $entry['Record']) { $Counted['ByRegistry']++ } }
    $Value['SignedIn'] = [string[]]@($Act['Users'] | Sort-Object -Unique)
    foreach ($field in $Value.Keys) {
        if (@($Value[$field] | Where-Object { $_ -ne '' }).Count -gt 0) { $first['Fields'][$field] = $Value[$field] }
    }
}

function Add-UsbDiskWithNoRow {
    # Keeps for the overview a USB disk whose coming and going nothing tells, or a
    # USB storage device for which Windows recorded no disk, that one with its times.
    param([hashtable]$Run, [hashtable]$Disk)
    $said = (Get-UsbDiskName -Disk $Disk)['Name'] + ', ' + $Disk['DeviceId']
    if ($Disk['DiskKeys'].Count -gt 0 -or $Disk['Events'].Count -gt 0) {
        $Run.UsbDisksWithNoRow += @{ Item = 'USB disk with no connection or removal on record'; Value = $said }
        return
    }
    $words = [ordered]@{ FirstInstalled = 'first installed'; LastConnected = 'last connected'; LastRemoved = 'last removed' }
    foreach ($field in $words.Keys) {
        $knownUtc = Test-UsbTimeUtc -Run $Run -Field $field
        foreach ($time in $Disk['Times']) { if ($time['Field'] -ceq $field) { $said += '; {0} {1}' -f $words[$field], (ConvertTo-TimeText -Time $time['Time'] -KnownUtc $knownUtc) } }
    }
    $Run.UsbDisksWithNoRow += @{ Item = 'USB storage device with no disk on record'; Value = $said }
}

function Add-UsbDiskRecord {
    # Adds the records (New-KeptRecord) of USB disks connected and removed: gives
    # the 1006 of each, and the driver records of its volumes, the kinds of the
    # connection they are of, and makes a record of each time in the registry that
    # tells one alone or stands beside a 1006, all to -Records and -RecordsByKind.
    # The first record of each connection has in its Fields Get-UsbDiskValue's,
    # Add-UsbActRecord's, and:
    #   FirstOnRecord   where the records show its first installation too, and no
    #                   earlier connection of it, in Windows.old neither
    #   FirstConnected  when the disk was first connected, on record, where that is
    #                   another connection
    # A disk or device that makes no row is kept for the overview; what was read is
    # in the run log. The other parameters: Add-OtherRecord's.
    param([hashtable]$Run, $Records, $RecordsByKind, $TimesNotRead, $TracesByKind)
    $add = @{ Run = $Run; Records = $Records; RecordsByKind = $RecordsByKind; TimesNotRead = $TimesNotRead; TracesByKind = $TracesByKind }
    $counted = @{ OfUsb = 0; Others = 0; NotTold = 0; Comings = 0; AtStart = 0; Removals = 0; ByRegistry = 0; UserKeys = 0 }
    $registry = Read-UsbRegistry -Run $Run
    $events = Read-UsbDiskEvent -Run $Run -RecordsByKind $RecordsByKind -Counted $counted
    $starts = @{ current = @(); previous = @() }
    if ($RecordsByKind.ContainsKey('Kernel-General 12')) {
        foreach ($record in $RecordsByKind['Kernel-General 12']) { if ($null -ne $record['Time']) { $starts[$record['Installation']] += $record['Time'] } }
    }

    # The older installation first: what it has of a disk came before.
    $disks = [System.Collections.Generic.List[object]]::new()
    $known = [System.Collections.Generic.HashSet[string]]::new()
    foreach ($installation in 'previous', 'current') {
        $found = Find-UsbDisk -Installation $installation -Registry $registry[$installation] -Events $events[$installation].ToArray()
        foreach ($disk in $found) {
            $disk['KnownBefore'] = $known.Contains($disk['DeviceId'])
            $disks.Add($disk)
            if ($disk['DiskKeys'].Count -eq 0 -and $disk['Events'].Count -eq 0) { continue }
            $entries = Get-UsbDiskEntry -Disk $disk -Starts $starts[$installation] -KnownBefore $disk['KnownBefore']
            $disk['Acts'] = Get-UsbDiskAct -Entries $entries -Starts $starts[$installation]
        }
        foreach ($disk in $found) { $null = $known.Add($disk['DeviceId']) }
    }
    Add-UsbDriverRecord -RecordsByKind $RecordsByKind -Disks $disks.ToArray()

    $firstOf = @{} # a device's ID to Get-FirstUsbTime's
    $users = @{}
    foreach ($disk in $disks) {
        if ($disk['Acts'].Count -eq 0) { continue }
        $id = $disk['DeviceId']
        $marks = Get-UsbDiskMark -Disk $disk
        Add-UsbUserKey -Run $Run -Disk $disk -Registry $registry[$disk['Installation']] -Marks $marks -Users $users -Counted $counted
        if ($null -eq $firstOf[$id]) { $firstOf[$id] = Get-FirstUsbTime -Run $Run -Disk $disk }
        foreach ($act in $disk['Acts']) {
            $value = Get-UsbDiskValue -Disk $disk -Registry $registry[$disk['Installation']] -Act $act -Marks $marks
            if ($null -ne $act['Coming']) {
                $first = $firstOf[$id]
                if ($first['Time'] -ne $act['Coming']['Time']) { $value['FirstConnected'] = ConvertTo-TimeText -Time $first['Time'] -KnownUtc $first['KnownUtc'] }
                elseif ($first['IsInstallation'] -and -not $disk['KnownBefore']) { $value['FirstOnRecord'] = 'yes' }
            }
            Add-UsbActRecord -Act $act -Value $value -Add $add -Counted $counted
        }
    }

    $named = [System.Collections.Generic.HashSet[string]]::new([string[]]@($disks | Where-Object { $_['Acts'].Count -gt 0 } | ForEach-Object { $_['DeviceId'] }))
    foreach ($disk in $disks) { if ($named.Add($disk['DeviceId'])) { Add-UsbDiskWithNoRow -Run $Run -Disk $disk } }
    if ($counted['OfUsb'] + $disks.Count -eq 0) { return }
    Write-RunLogField 'USB disks' (@(
            'Partition 1006 of a USB disk: {0}; of other disks: {1}; that do not tell whether the disk came or went: {2}' -f
            (Format-Count $counted['OfUsb']), (Format-Count $counted['Others']), (Format-Count $counted['NotTold'])
            'connected: {0}; already connected at a start of Windows: {1}; removed: {2}; of these by the registry alone: {3}' -f
            (Format-Count $counted['Comings']), (Format-Count $counted['AtStart']), (Format-Count $counted['Removals']), (Format-Count $counted['ByRegistry'])
            'users'' keys of their volumes: {0}' -f (Format-Count $counted['UserKeys'])
            foreach ($one in $Run.UsbDisksWithNoRow) { 'no row: ' + $one['Item'] + ': ' + $one['Value'] }
        ) -join "`n")
}

function Select-ConsoleWindow {
    # The active windows of accounts that were at the host's own screen and
    # keyboard: those of a logon at the console, an unlock there among them, up to
    # when its session went to Remote Desktop, and of any session that came from
    # there to the console. One of no known logon is not among them. Pure.
    param($ActiveWindows)
    $atConsole = [System.Collections.Generic.List[object]]::new()
    $stateOf = [System.Collections.Generic.Dictionary[object, bool]]::new()
    foreach ($window in @($ActiveWindows | Sort-Object -Property { $_['StartTicks'] })) {
        $session = $window['Session']
        if ($null -eq $session -or (Get-WindowShownBy -Window $window) -cne 'another logon') { continue }
        if (-not $stateOf.ContainsKey($session)) {
            $type = [string]$session['LogonType']
            # 2, 11, 13: at the console. 7, an unlock, can be a Remote Desktop's too.
            $stateOf[$session] = $type -cin '2', '11', '13' -or ($type -ceq '7' -and ([string]$session['SourceHost']).Length -eq 0)
        }
        if ($window['StartBecause'] -ceq 'reconnect') { $stateOf[$session] = $false }
        if ($window['StartBecause'] -ceq 'switch back') { $stateOf[$session] = $true }
        if ($stateOf[$session]) { $atConsole.Add($window) }
    }
    return ,$atConsole
}

function Invoke-UsbDiskAttribution {
    # The step 'attributing the USB disks', once the rows have their last ones: a
    # disk is connected and removed by hand, so a row of it is put down to whoever
    # had an active window of a logon at the console at its own time, the last row
    # at the removal's; to nobody where the screen was locked or only others were
    # active. The rows are asked as any other by active window.
    param([hashtable]$Run)
    $rows = [System.Collections.Generic.List[object]]::new()
    foreach ($row in $Run.Rows) {
        if ($row['Actions'][0] -cnotin 'USB disk connected', 'USB disk there at a start of Windows') { continue }
        $rows.Add($row)
        $last = $row['OtherRow']
        if ($null -eq $last) { continue }
        foreach ($record in $row['Records']) { if ($null -ne $record['Time'] -and $record['Time'] -eq $last['Time']) { $last['OrderTicks'] = $record['OrderTicks'] } }
        $rows.Add($last)
    }
    if ($rows.Count -eq 0) { return }
    foreach ($row in $rows) {
        $row['AttributionBasis'] = ''
        # A record has one text, which can hold two caveats: each stands once on the row.
        $row['Caveats'] = [string[]]@($row['Caveats'] -split '; (?=record: )' | Select-Object -Unique)
    }
    $hostClock = $Run['HostClock']
    if ($null -eq $hostClock) { $hostClock = New-EmptyHostClock }
    # As Invoke-WindowAttribution: each kind's records are in the clock's order.
    $logonRecordsFrom = [long]-1
    foreach ($kind in 'Security 4624', 'Security 4634', 'Security 4647') {
        if (-not $Run.RecordsByKind.ContainsKey($kind)) { continue }
        foreach ($record in $Run.RecordsByKind[$kind]) {
            if ($record['OrderTicks'] -lt 0) { continue }
            if ($logonRecordsFrom -lt 0 -or $record['OrderTicks'] -lt $logonRecordsFrom) { $logonRecordsFrom = $record['OrderTicks'] }
            break
        }
    }
    $answers = Get-WindowAttribution -Rows $rows -ActiveWindows (Select-ConsoleWindow -ActiveWindows $Run['ActiveWindows']) -WrittenKnownUtc $hostClock['WrittenKnownUtc'] `
        -HostEdges ([System.Collections.Generic.HashSet[string]]::new()) -LogonRecordsFrom $logonRecordsFrom -HostClock $hostClock -Untied @($Run['UntiedDisconnects'])
    $named = 0
    for ($i = 0; $i -lt $rows.Count; $i++) {
        $row = $rows[$i]
        $row['Accounts'] = $answers[$i]['Accounts']
        $row['AttributionBasis'] = $answers[$i]['Basis']
        $row['AttributionNote'] = $answers[$i]['Note']
        if ($row['AttributionNote'] -ceq 'no active window contains its time') { $row['AttributionNote'] = 'no active window of a logon at the console contains its time' }
        $row['ActiveWindows'] = $answers[$i]['ActiveWindows']
        foreach ($caveat in $answers[$i]['Caveats']) { Add-RowCaveat -Row $row -Caveat $caveat }
        if ($row['Accounts'].Count -gt 0) { $named++ }
    }
    Add-RunLogField -Run $Run -Label 'USB disks, attribution' -Value ('rows put down to who was active at the console: {0} of {1}' -f (Format-Count $named), (Format-Count $rows.Count))
}
