# SPDX-License-Identifier: 0BSD
# Copyright (C) 2026 by outis
#
# Functions of noctuary, read by noctuary.ps1; not a script to run.

# The files and folders opened, from the shortcuts in the users' Recent folders
# and the entries of their automatic Jump Lists. A shortcut's own file has two
# times: when an item of its name was first noted there, and when it last was.
# An entry has the time of its last use in that list alone. Neither tells an
# opening from a saving, a closing, a creation or a restoring. What is said of
# them here is the knowledge base's, inferred unless another certainty is given.

# Windows Explorer's own lists, which hold what other programs opened too: an
# entry in one tells no new file.
$ExplorerListIds = @('f01b4d95cf55d32a', '1b4dd67f29cb1962')

# The Quick Access list, whose entry of a path counts how often it was noted.
$QuickAccessListId = '5f7b5f1e01b83767'

# The programs of lists whose ID no name read on the host gives.
$JumpListPrograms = @{
    '12dc1ea8e34b5a6' = 'Paint'; '16f2f0042ddbe0e8' = 'Windows Terminal'; '1bc392b8e104a00e' = 'Remote Desktop Connection'; '1c7a9be1b15a03ba' = 'Snip & Sketch'
    '28c8b86deab549a1' = 'Internet Explorer'; '3353b940c074fd0c' = 'Snipping Tool'; '469e4a7982cea4d4' = 'WordPad'; '47bb2136fda3f1ed' = 'Microsoft Word'
    '4cc9bcff1a772a63' = 'Microsoft PowerPoint'; '573770283dc3d854' = 'Windows Security'; '590aee7bdd69b59b' = 'Windows PowerShell'; '5afe4de1b92fc382' = 'Getting Started (Windows 7)'
    '5d696d521de238c3' = 'Google Chrome'; '6824f4a902c78fbd' = 'Mozilla Firefox'; '69bacc0499d41c4' = 'Microsoft Excel'; '6dc04f5ccc522861' = 'ShellExperienceHost.exe'
    '766c6474ef2adc83' = 'Registry Editor'; '7e4dca80246863e3' = 'Control Panel'; '930a4f63df9b4dae' = 'Windows Disc Image Burner'; '9501e18d7c2ab92e' = 'Google Chrome, Profile 2'
    '9a165f62edbfa161' = 'Microsoft Store'; '9b9cdc69c1c24e2b' = 'Notepad'; '9d1f905ce5044aee' = 'Microsoft Edge (before Chromium)'; 'a52b0784bd667468' = 'Photos'
    'a61657a5e5dfbdc' = 'Notepad (the app of Windows 11)'; 'b8ab77100df80ab2' = 'Microsoft Excel'; 'ccba5a5986c77e43' = 'Microsoft Edge'; 'cf02284227526d80' = 'Windows PowerShell ISE'
    'd00655d2aa12ff6d' = 'Microsoft PowerPoint'; 'd06c94537ecaee12' = 'OpenWith.exe'; 'dd7c3b1adb1c168b' = 'Xbox Game Bar'; 'f18460fded109990' = 'Settings'
    'fb3b0dbfee58fac8' = 'Microsoft Word'
}

# The settings that explain why a profile holds fewer of these records than were
# made, by the value and its data. Hive: whose it is, a user's own or SOFTWARE's,
# where it is every user's. NotBeside: the value that, at 1, takes its place.
$RecentItemSettings = @(
    @{ Value = 'Start_TrackDocs'; Data = '0'; Hive = 'user'; NotBeside = ''; Says = 'recent items are off: no new shortcut, Jump List entry or RecentDocs value is kept, and those from before it was set are most likely gone too, but for pinned Jump List entries' }
    @{ Value = 'Start_TrackDocs'; Data = '1'; Hive = 'user'; NotBeside = ''; Says = 'recent items are on and were most likely switched before: shortcuts, Jump List entries and RecentDocs values can be missing' }
    @{ Value = 'NoRemoteDestinations'; Data = '1'; Hive = 'user'; NotBeside = ''; Says = 'a policy keeps no Jump List entry of a file on another host' }
    @{ Value = 'NoRecentDocsHistory'; Data = '1'; Hive = 'user'; NotBeside = ''; Says = 'by a policy Windows and its programs most likely make no Recent shortcut' }
    @{ Value = 'NoRecentDocsHistory'; Data = '1'; Hive = 'SOFTWARE'; NotBeside = ''; Says = 'by a policy Windows and its programs most likely make no Recent shortcut' }
    @{ Value = 'ClearRecentDocsOnExit'; Data = '1'; Hive = 'user'; NotBeside = 'NoRecentDocsHistory'; Says = 'by a policy the shortcuts and Jump List entries from before the last sign-out are most likely gone' }
    @{ Value = 'DisableSearchBoxSuggestions'; Data = '1'; Hive = 'user'; NotBeside = ''; Says = 'by a policy search terms are most likely not kept' }
)

# The caveat of a row whose record does not say what its item is.
$UntoldItemCaveat = 'record: whether this is a file or a folder is not told'

function Get-JumpListId {
    # The ID that Windows gives the Jump List of a program's or an app's name:
    # a CRC-64 of the name in upper case, as hexadecimal digits with no zeros in
    # front, as the list's file is named. Pure.
    param([string]$Name, [uint64[]]$Table)
    $crc = [uint64]::MaxValue
    foreach ($byte in [System.Text.Encoding]::Unicode.GetBytes($Name.ToUpperInvariant())) {
        $crc = ($crc -shr 8) -bxor $Table[[int](($crc -band [uint64]255) -bxor [uint64]$byte)]
    }
    return $crc.ToString('x', [Globalization.CultureInfo]::InvariantCulture)
}

function New-JumpListIdTable {
    # What each value of a byte does to that CRC-64: 256 numbers. Pure.
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '',
        Justification = 'Makes numbers in memory; changes nothing outside it.')]
    param()
    $polynomial = [Convert]::ToUInt64('92C64265D32139A4', 16)
    $table = [uint64[]]::new(256)
    for ($value = 0; $value -lt 256; $value++) {
        $crc = [uint64]$value
        for ($bit = 0; $bit -lt 8; $bit++) {
            if (($crc -band [uint64]1) -eq 1) { $crc = ($crc -shr 1) -bxor $polynomial } else { $crc = $crc -shr 1 }
        }
        $table[$value] = $crc
    }
    return ,$table
}

function Get-JumpListName {
    # The names that UserAssist and RecentApps hold of what a user launched, by
    # the ID each gives a Jump List: ID to a List of @{ Name; In; Folder }, In
    # the key's name, Folder the user's (Get-HiveUser). A known folder's GUID in
    # front of a path is resolved after the ID is made of it.
    param([object[]]$HiveRecords, [string]$WindowsFolder)
    $namesOf = @{}
    $idOf = [System.Collections.Generic.Dictionary[string, string]]::new([StringComparer]::OrdinalIgnoreCase)
    $folderOf = @{}
    $table = New-JumpListIdTable
    $folders = Get-KnownFolder -HiveRecords $HiveRecords -WindowsFolder $WindowsFolder
    foreach ($record in $HiveRecords) {
        $values = $record['Values']
        $key = [string]$values['Category']
        if ($key -ceq 'UserAssist' -and [string]$values['ValueName'] -cne '') {
            $name = (Get-UserAssistLaunch -Values $values)['Name']
        } elseif ($key -ceq 'RecentApps' -and [string]$values['ValueName'] -ceq 'AppId') {
            $name = [string]$values['ValueData']
        } else {
            continue
        }
        if ($name -eq '' -or $name.StartsWith('UEME_', [StringComparison]::Ordinal)) { continue }
        if (-not $idOf.ContainsKey($name)) { $idOf[$name] = Get-JumpListId -Name $name -Table $table }
        $file = $record['File']['InputPath']
        if (-not $folderOf.ContainsKey($file)) { $folderOf[$file] = (Get-HiveUser -File $record['File'] -HiveRecords $HiveRecords)['Folder'] }
        if (-not $namesOf.ContainsKey($idOf[$name])) { $namesOf[$idOf[$name]] = [System.Collections.Generic.List[object]]::new() }
        $namesOf[$idOf[$name]].Add(@{ Name = (Resolve-KnownFolder -Path $name -Folders $folders); In = $key; Folder = $folderOf[$file] })
    }
    return $namesOf
}

function Get-JumpListProgram {
    # Which program's a Jump List is, in words, with what tells it: a name of
    # the same profile that gives the list's ID, else one of another profile,
    # else the knowledge base's for the ID, most likely all three; else that it
    # is not known, with JLECmd's own description of the ID without the version
    # it guesses. '' for Windows Explorer's lists, which are of no program that
    # opened a file. -Names: Get-JumpListName's. Pure.
    param([hashtable]$Item, [hashtable]$Names)
    $id = ([string]$Item['Record']['Values']['AppId']).ToLowerInvariant().TrimStart('0')
    if ($id -ceq $QuickAccessListId -or $ExplorerListIds -ccontains $id) { return '' }
    $found = @($Names[$id] | Where-Object { $null -ne $_ })
    $own = @($found | Where-Object { $_['Folder'] -eq $Item['User']['Folder'] })
    if ($own.Count -gt 0) { return '{0} (most likely, by its name in {1}; list ID {2})' -f $own[0]['Name'], $own[0]['In'], $id }
    if ($found.Count -gt 0) { return '{0} (most likely, by its name in {1} of the profile {2}; list ID {3})' -f $found[0]['Name'], $found[0]['In'], $found[0]['Folder'], $id }
    if ($JumpListPrograms.ContainsKey($id)) { return '{0} (most likely; list ID {1})' -f $JumpListPrograms[$id], $id }
    $said = [string]$Item['Record']['Values']['AppIdDescription'] -creplace ' v?[0-9]+(?:\.[0-9]+)+.*\z', ''
    if ($said -in '', 'Unknown AppId') { return 'program not known (list ID {0})' -f $id }
    return 'program not known (list ID {0}; JLECmd calls it {1})' -f $id, $said
}

function Get-PlaceWording {
    # Where a file lies, as the text after its name in a row's Descriptor; ''
    # for the user's own on the Windows volume, and where it is not known. -Place:
    # New-OpenedPlace's. Pure.
    param([hashtable]$Place)
    $drive = $Place['Letter']
    if ($Place['Label'] -ne '') { $drive += ' ({0})' -f $Place['Label'] }
    if ($Place['Place'] -cin 'another volume', 'another drive') {
        if ($Place['DriveType'] -ceq 'removable drive') { return ' on removable drive ' + $drive }
        if ($Place['DriveType'] -ceq 'disc or image') { return ' on disc or image ' + $drive }
        if ($Place['Place'] -ceq 'another volume') { return ' on drive {0}, another volume than Windows''' -f $drive }
        return ' on drive {0}, another volume or a share' -f $drive
    }
    if ($Place['Place'] -ceq 'share') { return ' on ' + $Place['Share'] }
    if ($Place['Place'] -ceq 'profile of another user') { return ' in the profile of ' + $Place['Name'] }
    if ($Place['Place'] -ceq 'FTP site') { return ' on the FTP site ' + $Place['Name'] }
    return ''
}

function Get-VolumeText {
    # A volume other than Windows' as the records describe it, for Details; ''
    # where they give no more than its letter. -Place: New-OpenedPlace's. Pure.
    param([hashtable]$Place)
    if ($Place['Place'] -cnotin 'another volume', 'another drive' -or $Place['Label'] + $Place['Serial'] + $Place['DriveType'] -eq '') { return '' }
    $parts = @($Place['Letter'])
    if ($Place['Label'] -ne '') { $parts[0] += ' ({0})' -f $Place['Label'] }
    if ($Place['Serial'] -ne '') { $parts += 'serial number ' + $Place['Serial'] }
    if ($Place['DriveType'] -ne '') { $parts += $Place['DriveType'] }
    return $parts -join ', '
}

function Test-NewFileItem {
    # Whether a record shows, most likely, that its file was saved as a new one:
    # it holds no time at which the file was created. Of an entry only where it
    # was used once at most, in no list of Windows Explorer's; of a shortcut
    # only where LECmd gives that time at all (-ShortcutTimesGiven). Pure.
    param([hashtable]$Item, [bool]$ShortcutTimesGiven)
    if ($Item['Class'] -cne 'file') { return $false }
    $values = $Item['Record']['Values']
    if ($Item['Record']['Tool'] -ceq 'LECmd') { return $ShortcutTimesGiven -and [string]$values['TargetCreated'] -eq '' }
    return [string]$values['TargetCreationDate'] -eq '' -and [long]$values['InteractionCount'] -le 1 -and
        $ExplorerListIds -cnotcontains ([string]$values['AppId']).ToLowerInvariant().TrimStart('0')
}

function Get-FirstTimeCaveat {
    # The caveat of the row at which a shortcut's name was first noted, and
    # whether it was shown to be of another item than the one the shortcut names
    # now: @{ Caveat; IsAnother }. -QuickAccessCount: how often the Quick Access
    # list has the item, 0 where it has it not. Pure.
    param([hashtable]$Item, [long]$QuickAccessCount)
    $what = Get-ItemNoun -Class $Item['Class']
    $created = $null
    $text = [string]$Item['Record']['Values']['TargetCreated']
    if ($text -ne '') { $created = ConvertFrom-ToolTimeText -Text $text }
    if ($null -ne $created -and ($created - $Item['Record']['File']['HostTimes']['Created']).TotalSeconds -gt $OneActSeconds) {
        return @{ IsAnother = $true; Caveat = 'record: of another {0} of that name, or of one replaced since: the {0} its shortcut names now was created later' -f $what }
    }
    if ($what -ceq 'file' -and $QuickAccessCount -eq 1) {
        return @{ IsAnother = $true; Caveat = 'record: most likely of another file of that name: the one its shortcut names now was noted once, later' }
    }
    return @{ IsAnother = $false; Caveat = 'record: a shortcut goes by the {0}''s name alone, so this can have been another {0} of that name' -f $what }
}

function Get-ItemNoun {
    # What a caveat calls an item of a Class: 'file', 'folder', or 'item' where the
    # record does not tell which, as of one inside a zip file. Pure.
    param([string]$Class)
    if ($Class -ceq 'not known') { return 'item' }
    return $Class
}

function New-OpenedNote {
    # One time at which a record notes its item: a shortcut's last or first, or an
    # entry's last. -Names: by which acts compare (Group-ActRecord), none of an
    # item whose path is not known. -Act: '' where it is not told yet.
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '',
        Justification = 'Makes a hashtable in memory; changes nothing outside it.')]
    param([hashtable]$Item, $Time, [bool]$IsFirst, [string[]]$Names, [string]$Act)
    $of = $Item['Class']
    $caveats = [string[]]@()
    if ($of -ceq 'not known') { $of = 'file'; $caveats = [string[]]@($UntoldItemCaveat) }
    return @{
        Item = $Item; Time = $Time; IsFirst = $IsFirst; Names = $Names; Act = $Act
        User = $Item['User']; Leads = $false # as Group-ActRecord reads an item
        IsAnother = $false     # whether it was shown to be of another item than the one now named
        Caveats = $caveats     # of its row (Get-FirstTimeCaveat, Set-DeletedBeforeCaveat)
        Last = $null           # a first time's: the note of the same shortcut's last, never of one act with it
        Of = $of               # 'file', 'new file', 'folder' or 'folder of a file', which says its kind of record; an item not told is with the files
        NotedAtLeast = [long]0 # how often the entries of its act say that it was noted, 0 where none does
    }
}

function Get-OpenedNote {
    # The notes (New-OpenedNote) of the files and folders of -Items, shortcuts'
    # and entries' with their acts: each item's last time, and a shortcut's first
    # where that is more than a second earlier. The first is of one act with an
    # entry of the same path at that time.
    param([hashtable]$Run, [object[]]$Items)
    $quickAccessCounts = @{}
    foreach ($item in $Items) {
        $values = $item['Record']['Values']
        if ($item['Kind'] -cne 'automatic list entry' -or $values['AppId'] -ne $QuickAccessListId) { continue }
        foreach ($key in (Get-ActKey -Item $item)) { $quickAccessCounts[$key] = [long]$values['InteractionCount'] }
    }
    $notes = [System.Collections.Generic.List[object]]::new()
    $firsts = [System.Collections.Generic.List[object]]::new()
    foreach ($item in $Items) {
        $notes.Add((New-OpenedNote -Item $item -Time $item['Time'] -IsFirst $false -Names $item['Names'] -Act $item['Act']))
        if ($item['Kind'] -cne 'Recent shortcut') { continue }
        $created = $item['Record']['File']['HostTimes']['Created']
        if ($null -eq $created -or ($item['Time'] - $created).TotalSeconds -le $OneActSeconds) { continue }
        $count = [long]0
        foreach ($key in (Get-ActKey -Item $item)) { if ($quickAccessCounts.ContainsKey($key)) { $count = $quickAccessCounts[$key] } }
        $told = Get-FirstTimeCaveat -Item $item -QuickAccessCount $count
        $names = $item['Names']
        if ($told['IsAnother']) { $names = [string[]]@() }
        $first = New-OpenedNote -Item $item -Time $created -IsFirst $true -Names $names -Act ''
        $first['IsAnother'] = $told['IsAnother']
        $first['Caveats'] = [string[]](@($told['Caveat']) + $first['Caveats'])
        $first['Last'] = $notes[$notes.Count - 1]
        $firsts.Add($first)
    }
    if ($firsts.Count -gt 0) { Group-ActRecord -Run $Run -Items ($notes.ToArray() + $firsts.ToArray()) -Seconds $OneActSeconds }
    # An entry between the two times is the last one's.
    foreach ($first in $firsts) { if ($first['Act'] -ceq $first['Last']['Act']) { $Run.LastAct++; $first['Act'] = 'act {0}' -f $Run.LastAct } }
    $notes.AddRange($firsts)
    return ,$notes
}

function Join-FolderNote {
    # Gives each note of a folder the Act of a file that lies directly in that
    # folder and was noted at most a second away: the folder was then noted with
    # the file. The two paths are compared, never the times alone. Of a file
    # between a shortcut's two times the last is. -Notes: Get-OpenedNote's, a first after its last.
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseLiteralInitializerForHashtable', '',
        Justification = 'Keys are told apart by letter case: an ordinal comparer, which @{} has not.')]
    param([object[]]$Notes)
    $filesIn = [hashtable]::new([StringComparer]::Ordinal)
    foreach ($note in $Notes) {
        if ($note['Item']['Class'] -cne 'file') { continue }
        $parents = [string[]]@(foreach ($name in $note['Names']) { if ($name.Contains('\')) { $name.Substring(0, $name.LastIndexOf('\')) } })
        foreach ($key in (Get-ActKey -Item @{ User = $note['User']; Names = $parents })) {
            if (-not $filesIn.ContainsKey($key)) { $filesIn[$key] = [System.Collections.Generic.List[object]]::new() }
            $filesIn[$key].Add($note)
        }
    }
    foreach ($note in $Notes) {
        if ($note['Item']['Class'] -cne 'folder') { continue }
        $act = Find-ActBeside -Item $note -ByKey $filesIn -Seconds $OneActSeconds
        if ($act -eq '' -or ($note['IsFirst'] -and $act -ceq $note['Last']['Act'])) { continue }
        $note['Act'] = $act
        $note['Of'] = 'folder of a file'
        $note['Caveats'] = [string[]]@() # the row is the file's: whether its folder can be another of the name changes nothing there
    }
}

function Set-DeletedBeforeCaveat {
    # Gives a note its caveat where an item of the same path was sent to the
    # Recycle Bin before it, by any user: the note can then be of the restoring,
    # or of another item of that path. -BinItems: the Recycle Bin's of
    # $Run.OpenedItems. A deletion after it says nothing of it.
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '',
        Justification = 'Changes hashtables in memory, and nothing outside them.')]
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseLiteralInitializerForHashtable', '',
        Justification = 'Keys are told apart by letter case: an ordinal comparer, which @{} has not.')]
    param([object[]]$Notes, [object[]]$BinItems)
    $sentAt = [hashtable]::new([StringComparer]::Ordinal)
    foreach ($item in $BinItems) {
        if ($null -eq $item -or $null -eq $item['Time']) { continue }
        foreach ($name in $item['Names']) { $sentAt[$name] = @($sentAt[$name] | Where-Object { $null -ne $_ }) + $item['Time'] }
    }
    foreach ($note in $Notes) {
        if ($note['Of'] -ceq 'folder of a file') { continue }
        $before = @(foreach ($name in $note['Names']) { foreach ($time in $sentAt[$name]) { if ($null -ne $time -and $time -lt $note['Time']) { $time } } }) | Sort-Object
        if (@($before).Count -eq 0) { continue }
        $note['Caveats'] += 'record: a {0} of this path was sent to the Recycle Bin before this ({1})' -f (Get-ItemNoun -Class $note['Item']['Class']), (ConvertTo-TimeText -Time @($before)[-1] -KnownUtc $true)
    }
}

function Get-ItemFactField {
    # What a record holds of its file as it was at that time: a table of the
    # fields ItemCreated, ItemModified, ItemSize and ItemMftEntry, each left out
    # where the record has none. The times are the file's own, none of an
    # opening. Pure.
    param($Record)
    $values = $Record['Values']
    $createdKey = 'TargetCreationDate' # JLECmd's names
    $modifiedKey = 'TargetModificationDate'
    if ($Record['Tool'] -ceq 'LECmd') { $createdKey = 'TargetCreated'; $modifiedKey = 'TargetModified' }
    $facts = [ordered]@{ ItemCreated = [string]$values[$createdKey]; ItemModified = [string]$values[$modifiedKey]; ItemSize = ''; ItemMftEntry = '' }
    if ($facts['ItemCreated'] + $facts['ItemModified'] -ne '') { $facts['ItemSize'] = (Format-Count ([long]$values['FileSize'])) + ' bytes' }
    if ([string]$values['TargetMFTEntryNumber'] -match '\A0x[0-9A-Fa-f]+\z' -and [string]$values['TargetMFTSequenceNumber'] -match '\A0x[0-9A-Fa-f]+\z') {
        $facts['ItemMftEntry'] = '{0}-{1}' -f [Convert]::ToInt64($values['TargetMFTEntryNumber'], 16), [Convert]::ToInt64($values['TargetMFTSequenceNumber'], 16)
    }
    foreach ($name in @($facts.Keys)) { if ($facts[$name] -eq '') { $facts.Remove($name) } }
    return $facts
}

function New-OpenedField {
    # The Fields of a note's record; one with no value is left out:
    #   ItemInWords     what the Descriptor says of the item: a file's name and
    #                   where it lies, a folder's path
    #   ItemPath        its path; no field of an item shown to be another of the
    #                   name tells more than the name
    #   ItemVolume, VolumeLabel, VolumeSerialNumber   a volume other than Windows', in
    #                   words and as the record has it
    #   ItemShare, ShareLetter   the share a path on a drive lies in, and the
    #                   letter by which a share was reached
    #   UnknownProfile  the profile's folder where its user's SID is not known
    #   FirstNoted, LastNoted   a shortcut's two times, where they are two
    #   NotedAtLeast    how often the act's entries say the file was noted
    #   ListProgram, AppId   the program of an entry's list, and the list's ID
    #   ItemCreated, ItemModified, ItemSize, ItemMftEntry   Get-ItemFactField's
    #   ItemArguments   what stands after the path
    #   RecentDocs      the values of RecentDocs that are of the shortcut
    #                   (Add-RecentDocsValue), of its last time
    #   HostInRecord    the name the record gives the host, where not the
    #                   examined host's: most likely its name at the time
    #   ShortcutName    the shortcut's own file name, by which RecentDocs has it
    #   Act             what the records of one act have in common
    #   SID, UserFolder   the user's whose profile holds the record; no SID where
    #                   it is not known
    # -IsFirstOfAct: whether the file's own values are taken of this one, each
    # act giving them once. -Names: Get-JumpListName's. Pure.
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '',
        Justification = 'Makes a hashtable in memory; changes nothing outside it.')]
    param([hashtable]$Note, [bool]$IsFirstOfAct, [hashtable]$Names, [string]$HostName)
    $item = $Note['Item']
    $values = $item['Record']['Values']
    $isShortcut = $item['Record']['Tool'] -ceq 'LECmd'
    $isFolder = $item['Class'] -ceq 'folder'
    $path = $item['Path']
    $name = $path.TrimEnd('\')
    $name = $name.Substring($name.LastIndexOf('\') + 1)
    $set = [ordered]@{ Act = $Note['Act']; SID = $item['User']['Sid']; UserFolder = $item['User']['Folder'] }
    if ($item['User']['Sid'] -eq '') { $set['UnknownProfile'] = $item['User']['Folder'] }
    if ($isShortcut) {
        $hostPath = [string]$item['Record']['File']['HostPath']
        $set['ShortcutName'] = $hostPath.Substring($hostPath.LastIndexOf('\') + 1)
        $hostTimes = $item['Record']['File']['HostTimes']
        if ($null -ne $hostTimes['Created'] -and ($item['Time'] - $hostTimes['Created']).TotalSeconds -gt $OneActSeconds) {
            $set['FirstNoted'] = ConvertTo-TimeText -Time $hostTimes['Created'] -KnownUtc $true
            $set['LastNoted'] = ConvertTo-TimeText -Time $item['Time'] -KnownUtc $true
        }
    } else {
        $set['AppId'] = [string]$values['AppId']
        $set['ListProgram'] = Get-JumpListProgram -Item $item -Names $Names
    }
    if ($Note['IsAnother']) {
        $set['ItemInWords'] = $name
    } else {
        $place = $item['Place']
        $set['ItemInWords'] = $name + (Get-PlaceWording -Place $place)
        if ($isFolder) {
            $set['ItemInWords'] = $path
            if ($place['Place'] -ceq 'FTP site') { $set['ItemInWords'] = '{0} on an FTP site' -f $path }
        }
        $set['ItemPath'] = $path
        $set['ItemVolume'] = Get-VolumeText -Place $place
        $set['VolumeLabel'] = $place['Label']
        $set['VolumeSerialNumber'] = $place['Serial']
        if ($place['Share'] -ne '' -and -not $path.StartsWith('\\', [StringComparison]::Ordinal)) { $set['ItemShare'] = $place['Share'] }
        if ($place['Place'] -ceq 'share') { $set['ShareLetter'] = $place['Letter'] }
        $set['ItemArguments'] = [string]$values['Arguments']
        if (-not $Note['IsFirst']) { $set['RecentDocs'] = [string]$item['RecentDocs'] }
        if ($Note['NotedAtLeast'] -gt 1) { $set['NotedAtLeast'] = '{0} times' -f (Format-Count $Note['NotedAtLeast']) }
        if ($IsFirstOfAct -and -not $isFolder -and -not $Note['IsFirst']) {
            $facts = Get-ItemFactField -Record $item['Record']
            foreach ($fact in $facts.Keys) { $set[$fact] = $facts[$fact] }
        }
        $machineKey = 'MachineId'
        if ($isShortcut) { $machineKey = 'MachineID' }
        $recorded = [string]$values[$machineKey]
        if ($recorded -eq '') { $recorded = [string]$values['Hostname'] }
        $known = $HostName.Substring(0, [Math]::Min(15, $HostName.Length)) # a name there is cut to 15 characters
        if ($recorded -ne '' -and $known -ne '' -and $recorded -ne $known) { $set['HostInRecord'] = $recorded }
    }
    $fields = [System.Collections.Generic.Dictionary[string, object]]::new()
    foreach ($field in $set.Keys) { if ([string]$set[$field] -ne '') { $fields[$field] = $set[$field] } }
    return ,$fields
}

function Get-RecentItemWarning {
    # The entries of $Run.Warnings on the settings by which a profile holds fewer
    # records of what was opened than were made ($RecentItemSettings), one for
    # each user or for every user, by the values that RECmd read of them. No
    # value, no explanation: a missing record then stays unexplained.
    param([object[]]$HiveRecords)
    $dataOf = [ordered]@{} # by whose, each value's data
    foreach ($record in $HiveRecords) {
        $values = $record['Values']
        if ($values['Category'] -cne 'recent items' -or $values['Deleted'] -or [string]$values['ValueName'] -eq '') { continue }
        $whose = 'SOFTWARE'
        if ([string]$record['File']['HostPath'] -notlike '*\config\SOFTWARE') { $whose = (Get-HiveUser -File $record['File'] -HiveRecords $HiveRecords)['Folder'] }
        if (-not $dataOf.Contains($whose)) { $dataOf[$whose] = @{} }
        if (-not $dataOf[$whose].ContainsKey([string]$values['ValueName'])) { $dataOf[$whose][[string]$values['ValueName']] = [string]$values['ValueData'] }
    }
    foreach ($whose in $dataOf.Keys) {
        $data = $dataOf[$whose]
        $said = @(foreach ($setting in $RecentItemSettings) {
                if (($setting['Hive'] -ceq 'SOFTWARE') -ne ($whose -ceq 'SOFTWARE')) { continue }
                if (-not [string]::Equals($data[$setting['Value']], $setting['Data'], [StringComparison]::Ordinal)) { continue }
                if ($setting['NotBeside'] -cne '' -and $data[$setting['NotBeside']] -ceq '1') { continue }
                '{0} ({1} is {2})' -f $setting['Says'], $setting['Value'], $setting['Data']
            })
        if ($said.Count -eq 0) { continue }
        $of = 'of the profile ' + $whose
        if ($whose -ceq 'SOFTWARE') { $of = 'of every user' }
        ConvertTo-WarningEntry -Item ('recent items ' + $of) -Value ($said -join '; ') -RestsOn 'the registry'
    }
}

function Add-FileLineOfShortcut {
    # Hands the shortcuts whose own times are not known on to the files output
    # ($Run.FileLines), each as a record of LECmd's that is in no row, and says
    # so once in the Warnings.
    param([hashtable]$Run, [object[]]$Items)
    if ($Items.Count -eq 0) { return }
    foreach ($item in $Items) {
        $Run.FileLines.Add(@{ Text = $item['Path']; Kind = $item['Class']; User = $item['User']; ListedBy = 'shortcut'
                Said = 'opened, saved, closed, created or restored from the Recycle Bin'; Latest = $null; Record = $item['Record'] })
        Add-OpenedCount -Run $Run -Reason 'with no time of its own, for the files output: a line there, unless a row names the item' -Records $item['Record']
    }
    $Run.Warnings += ConvertTo-WarningEntry -Item 'shortcuts with no time' -Count $Items.Count -RestsOn 'the files output' `
        -Value 'when they were made and last written no collector recorded, so what they name has no row; the times of the files in the input are those of the copies'
}

function Add-OpenedFileRecord {
    # Adds a record (New-KeptRecord) for each file or folder that a shortcut of a
    # user's Recent folder or an entry of an automatic Jump List names
    # ($Run.OpenedItems) to -Records and -RecordsByKind, at its last time, and a
    # second one for a shortcut at its first. Those of one act have one Act, by
    # which a later part can tie its own records to them, a RecentDocs value by
    # ShortcutName, UserFolder and the time. The Fields: New-OpenedField's. An
    # entry that a new profile has of its own, one with no time and a library or
    # a place of the shell are counted and left out. What was made is in the run
    # log. The other parameters: Add-OtherRecord's.
    param([hashtable]$Run, $Records, $RecordsByKind, $TimesNotRead, $TracesByKind)
    $hiveRecords = @($Run.HiveRecords | Where-Object { $null -ne $_ })
    $Run.Warnings = @($Run.Warnings) + @(Get-RecentItemWarning -HiveRecords $hiveRecords)
    $items = @($Run.OpenedItems | Where-Object { $null -ne $_ -and $_['Kind'] -cin 'Recent shortcut', 'automatic list entry', 'loose shortcut' })
    Add-OpenedCount -Run $Run -Reason 'an entry of a new profile' -Records @($items | Where-Object { $_['Class'] -ceq 'known folder of a new profile' } | ForEach-Object { $_['Record'] })
    Add-OpenedCount -Run $Run -Reason 'a known folder, library or category that is no act' -Records @($items | Where-Object { $_['Class'] -ceq 'no act' } | ForEach-Object { $_['Record'] })
    $opened = @($items | Where-Object { $_['Class'] -cin 'file', 'folder' -or ($_['Class'] -ceq 'not known' -and $_['Path'] -ne '') })
    $noTime = @($opened | Where-Object { $null -eq $_['Time'] })
    Add-OpenedCount -Run $Run -Reason 'a Jump List entry with no time' -Records @($noTime | Where-Object { $_['Kind'] -ceq 'automatic list entry' } | ForEach-Object { $_['Record'] })
    Add-FileLineOfShortcut -Run $Run -Items @($noTime | Where-Object { $_['Kind'] -cne 'automatic list entry' })
    $opened = @($opened | Where-Object { $null -ne $_['Time'] })
    if ($opened.Count -eq 0) { return }

    $notes = Get-OpenedNote -Run $Run -Items $opened
    Join-FolderNote -Notes $notes.ToArray()
    Set-DeletedBeforeCaveat -Notes $notes.ToArray() -BinItems @($Run.OpenedItems | Where-Object { $_['Kind'] -ceq 'Recycle Bin record' })
    $names = @{}
    if (@($opened | Where-Object { $_['Kind'] -ceq 'automatic list entry' }).Count -gt 0) {
        $names = Get-JumpListName -HiveRecords $hiveRecords -WindowsFolder ([string]$Run.HostFacts['SystemRoot'])
    }
    $given = $null -ne $Run.ShortcutCreatedTimes -and $Run.ShortcutCreatedTimes['Given'] -gt 0
    $newActs = [System.Collections.Generic.HashSet[string]]::new()
    $countOf = @{} # by act, the highest count of its entries of files
    foreach ($note in $notes) {
        if ($note['IsFirst'] -or $note['Item']['Class'] -cne 'file') { continue }
        if (Test-NewFileItem -Item $note['Item'] -ShortcutTimesGiven $given) { $null = $newActs.Add($note['Act']) }
        if ($note['Item']['Kind'] -ceq 'automatic list entry') { $countOf[$note['Act']] = [Math]::Max([long]$countOf[$note['Act']], [long]$note['Item']['Record']['Values']['InteractionCount']) }
    }
    $seen = [System.Collections.Generic.HashSet[string]]::new()
    $caveatsOfActs = [System.Collections.Generic.HashSet[string]]::new([StringComparer]::Ordinal)
    $kinds = @{}
    foreach ($note in $notes) {
        $item = $note['Item']
        if ($note['Of'] -ceq 'file') {
            $note['NotedAtLeast'] = [Math]::Max([long]$countOf[$note['Act']], [long]$countOf[$item['Act']])
            if ($newActs.Contains($note['Act']) -and -not $note['IsFirst']) { $note['Of'] = 'new file' }
        }
        $kind = 'automatic Jump List entry'
        $timeField = 'LastModified'
        $timeLabel = 'JLECmd LastModified'
        if ($item['Kind'] -ceq 'Recent shortcut') {
            $kind = 'Recent shortcut'
            $timeField = 'Modified'
            if ($note['IsFirst']) { $timeField = 'Created' }
            $timeLabel = '{0} {1}' -f $item['Record']['File']['HostTimes']['From'], $timeField
        }
        if ($note['Of'] -cne 'file') { $kind += ', ' + $note['Of'] }
        if ($note['IsFirst']) { $kind += ', first time' }
        $fields = New-OpenedField -Note $note -IsFirstOfAct ($note['Of'] -cne 'folder of a file' -and $seen.Add($note['Act'])) -Names $names -HostName ([string]$Run.HostFacts['Name'])
        # Each once a row, whichever of its records it is of.
        $caveat = @(foreach ($one in $note['Caveats']) { if ($caveatsOfActs.Add($note['Act'] + "`n" + $one)) { $one } }) -join '; '
        $record = New-KeptRecord -Id $Records.Count -Kinds $kind -Fields $fields -Time $note['Time'] -TimeText (ConvertTo-TimeText -Time $note['Time'] -KnownUtc $true) -TimeField $timeField `
            -TimeLabel $timeLabel -File $item['Record']['File'] -OutputFile $item['Record']['OutputFile'] -Line $item['Record']['Line'] -Caveat $caveat
        Add-OtherRecord -Record $record -Run $Run -Records $Records -RecordsByKind $RecordsByKind -TimesNotRead $TimesNotRead -TracesByKind $TracesByKind
        $null = $Run.OpenedTaken.Add($item['Record'])
        $kinds[$kind] += 1
    }
    $said = @('{0}, of {1} shortcuts and Jump List entries' -f (Format-Count $notes.Count), (Format-Count $opened.Count))
    $said += @($kinds.Keys | Sort-Object | ForEach-Object { '{0}: {1}' -f $_, (Format-Count $kinds[$_]) })
    Write-RunLogField 'Files and folders opened' ($said -join "`n")
}
