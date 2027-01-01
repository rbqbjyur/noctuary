# SPDX-License-Identifier: 0BSD
# Copyright (C) 2026 by outis
#
# Functions of noctuary, read by noctuary.ps1; not a script to run.

# What the records of files and folders opened, browsed and deleted share: whose
# a record is, what it names and by which path, on which volume or other host
# that lies, and which records are of one act. LECmd's, JLECmd's, SBECmd's and
# RBCmd's are read once (Read-OpenedItem); the parts that make kept records of
# them each take the classes that are theirs, and what none takes is counted
# (Add-UntakenCount).

# The folders whose shortcuts Windows or Office makes as an item is opened, by
# the end of their path in a user's profile. A shortcut elsewhere was put there.
# Office's folder is most likely named in its own language: any one directly
# below Microsoft\Office is taken for it.
$OpenedShortcutFolders = @(
    @{ Kind = 'Recent shortcut'; Form = '\\AppData\\Roaming\\Microsoft\\Windows\\Recent\z' }
    @{ Kind = 'Office shortcut'; Form = '\\AppData\\Roaming\\Microsoft\\Office\\[^\\]+\z' }
)

# The class of a shortcut or a list's entry by the form of what it names, the
# first row that fits; the attributes are asked only where none does, since an
# address and a Control Panel item have those of a file, or none.
#   Of - which value: Listed the entry's own path, Shell the item's place in
#        Windows' shell (TargetIDAbsolutePath), Local its path on a drive
$OpenedForms = @(
    @{ Class = 'address of 16 hexadecimal digits'; Of = 'Listed'; Form = '\A[0-9A-Fa-f]{16}\z' }
    @{ Class = 'folder'; Of = 'Listed'; Form = '\A(?:knownfolder|ftp):' }
    @{ Class = 'no act'; Of = 'Local'; Form = '\.library-ms\z' }
    @{ Class = 'no act'; Of = 'Shell'; Form = '\A(?:This PC|Internet Folder|All Tasks|ControlPanelHome(?:\\[^\\]+)?)\z' }
    @{ Class = 'Control Panel item'; Of = 'Shell'; Form = '\A(?:ControlPanelHome\\[^\\]+|All Tasks)\\.' }
    @{ Class = 'address'; Of = 'Shell'; Form = '\AInternet Folder\\[A-Za-z][A-Za-z0-9+.-]+:' }
    @{ Class = 'folder'; Of = 'Shell'; Form = '\AInternet Folder\\.' }
)

# Windows Explorer's own list, in which a new profile has its known folders.
$ExplorerListId = 'f01b4d95cf55d32a'

# The drive types that LECmd and JLECmd write, as a row says them. A disk on USB
# can be given as fixed.
$DriveTypeWords = @{
    'Fixed storage media (Hard drive)' = 'fixed disk'; 'DriveFixed' = 'fixed disk'
    'Removable storage media (Floppy, USB)' = 'removable drive'; 'DriveRemovable' = 'removable drive'
    'Optical disc (CD-ROM, DVD, BD)' = 'disc or image'; 'DriveCdrom' = 'disc or image'
}

# The places of Windows' shell that lie on no other disk or host, by their first
# name, the user's own folders among them.
$ShellPlaces = '\A(?:This PC\\)?(?:This PC|Quick Access|Recent Places|Recycle Bin|ControlPanelHome|All Tasks|UsersLibraries|CLSID_SearchFolder|' +
    'Internet Folder|Computers and Devices|OneDrive|Shared Documents Folder \(Users Files\)|Desktop|Documents|Downloads|Music|Pictures|Videos)(?:\\|\z)'

# At most how far apart a Recent shortcut and an automatic list's entry of one
# item, or two such entries, are of one act (the knowledge base's, inferred).
$OneActSeconds = 1

function New-OpenedPlace {
    # Where an item lies. Place: 'Windows volume'; 'another volume'; 'another
    # drive', a letter that is not Windows' and nothing that says what is behind
    # it, a volume or a share; 'share', of another host or this one; 'FTP site';
    # 'internet site'; 'phone or camera'; 'profile of another user'; 'not known';
    # '' for what lies nowhere, as an address. Key: the same for two items at
    # one place. -Set: more of its values. Pure.
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '',
        Justification = 'Makes a hashtable in memory; changes nothing outside it.')]
    param([string]$Place, [string]$At = '', [hashtable]$Set = @{})
    $made = @{
        Place     = $Place
        Key       = ($Place + '|' + $At).ToUpperInvariant()
        Letter    = ''              # of a drive, 'E:'
        Label     = ''              # its volume's label, serial number and type ($DriveTypeWords), as far as the record has them
        Serial    = ''
        DriveType = ''
        Share     = ''              # '\\host\share', also of a folder that this host shares itself
        Name      = ''              # the host, the site, the device, or the profile's folder name
        OwnHost   = $false          # of a share: whether the host is the examined one
    }
    foreach ($key in $Set.Keys) { $made[$key] = $Set[$key] }
    return $made
}

function Get-WindowsSerial {
    # The serial number of the volume Windows' own programs are on, by the
    # Prefetch files PECmd read, as the shortcuts have it: 8 hexadecimal digits.
    # '' where none tells, or two differ. -Places: Get-WindowsPlaceByInstallation's.
    # Pure.
    param([object[]]$PrefetchLines, [hashtable]$Places)
    $serials = [System.Collections.Generic.HashSet[string]]::new()
    foreach ($line in $PrefetchLines) {
        if ($null -eq $line) { continue }
        $record = New-KeptRecord -Kinds 'Prefetch run' -Time $line['TimeUtc'] -File $line['File']
        $place = $Places[$record['Installation']]
        if ($null -eq $place) { continue }
        $split = Split-ProgramPath -Value ([string]$line['Values']['Volume0Name'] + $place['Folder']) -WindowsFolder ''
        if ($null -eq $split -or -not (Test-WindowsVolume -Record $record -Split $split -Place $place)) { continue }
        $serial = [string]$line['Values']['Volume0Serial']
        if ($serial -notin '', '0') { $null = $serials.Add($serial.PadLeft(8, '0').ToUpperInvariant()) }
    }
    if ($serials.Count -ne 1) { return '' }
    return @($serials)[0]
}

function New-OpenedContext {
    # What the reading of every item asks of the run: @{ Letter; Serial;
    # Profiles; HostName; Addresses; FtpSites; HiveRecords; Users }. Letter and
    # Serial: of the Windows volume, '' where not known. Profiles: the folder of
    # each profile in the host's list, below Users. FtpSites: the internet sites
    # that a list's address or a ShellBags type calls FTP. Users: Get-OpenedUser's.
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '',
        Justification = 'Makes a hashtable in memory; changes nothing outside it.')]
    param([hashtable]$Run, $RecordsByKind)
    $windowsFolder = [string]$Run.HostFacts['SystemRoot']
    $context = @{
        Letter      = ''
        Serial      = Get-WindowsSerial -PrefetchLines $Run.ToolRecords['PECmd'] -Places (Get-WindowsPlaceByInstallation -Run $Run -RecordsByKind $RecordsByKind)
        Profiles    = [System.Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
        HostName    = [string]$Run.HostFacts['Name']
        Addresses   = [string[]]@($Run.HostFacts['Addresses'])
        FtpSites    = [System.Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
        HiveRecords = @($Run.HiveRecords | Where-Object { $null -ne $_ })
        Users       = @{}
    }
    if ($windowsFolder -match '\A(?<letter>[A-Za-z]:)') { $context['Letter'] = $Matches['letter'].ToUpperInvariant() }
    foreach ($record in $context['HiveRecords']) {
        if ($record['Values']['Category'] -cne 'profiles') { continue }
        if ([string]$record['Values']['ValueData'] -match '\A(?:[A-Za-z]:|%SystemDrive%)\\Users\\(?<name>[^\\]+)\\?\z') { $null = $context['Profiles'].Add($Matches['name']) }
    }
    foreach ($record in $Run.ToolRecords['JLECmd']) {
        if ($null -ne $record -and [string]$record['Values']['Path'] -match '\Aftp://(?:[^/@]*@)?(?<site>[^/]+)') { $null = $context['FtpSites'].Add($Matches['site']) }
    }
    foreach ($record in $Run.ToolRecords['SBECmd']) {
        if ($null -ne $record -and [string]$record['Values']['ShellType'] -match '\bFTP\b' -and [string]$record['Values']['AbsolutePath'] -match '\\Internet Folder\\(?<site>[^\\]+)') {
            $null = $context['FtpSites'].Add($Matches['site'])
        }
    }
    return $context
}

function Get-OpenedUser {
    # Whose a record's file is: Get-HiveUser's, %SystemDrive% in its ProfilePath
    # the Windows volume's letter. Asked once a folder of files, but for a file
    # that no profile holds, whose Folder is its own path. Of a $I file it is
    # the SID that names its folder in the Recycle Bin; Folder is then that
    # profile's, else the SID.
    param([hashtable]$Context, [hashtable]$File)
    $hostPath = [string]$File['HostPath']
    $asked = $File['InputPath']
    if ($hostPath -ne '') { $asked = '{0}|{1}' -f $File['Installation'], $hostPath.Substring(0, $hostPath.LastIndexOf('\')) }
    if ($Context['Users'].ContainsKey($asked)) { return $Context['Users'][$asked] }
    if ($hostPath -match '\A[A-Za-z]:\\\$Recycle\.Bin\\(?<sid>S-1-[0-9-]+)\\') {
        $user = @{ Folder = $Matches['sid']; Sid = $Matches['sid']; ProfilePath = '' }
        foreach ($record in $Context['HiveRecords']) {
            $values = $record['Values']
            if ($values['Category'] -cne 'profiles' -or $values['Deleted'] -or -not ([string]$values['KeyPath']).EndsWith('\' + $user['Sid'], [StringComparison]::OrdinalIgnoreCase)) { continue }
            $user['ProfilePath'] = ([string]$values['ValueData']).TrimEnd('\')
            $user['Folder'] = $user['ProfilePath'].Substring($user['ProfilePath'].LastIndexOf('\') + 1)
        }
    } else {
        $user = Get-HiveUser -File $File -HiveRecords $Context['HiveRecords']
    }
    if ($Context['Letter'] -cne '') { $user['ProfilePath'] = $user['ProfilePath'] -replace '\A%SystemDrive%', $Context['Letter'] }
    if ($user['Folder'] -cne $File['InputPath']) { $Context['Users'][$asked] = $user }
    return $user
}

function Get-OpenedTarget {
    # What a record of LECmd, JLECmd or RBCmd says of the item it names, under
    # one name for the tools' several: @{ Listed; Shell; Local; Share; Below;
    # IsFolder; Serial; Label; DriveType }. Listed, Shell, Local: $OpenedForms';
    # Share: '\\host\share'; Below: the rest of a path that Local or Share
    # begins. A value the record lacks is ''. Pure.
    param($Record)
    $values = $Record['Values']
    $target = @{ Listed = [string]$values['Path']; Shell = [string]$values['TargetIDAbsolutePath']; Local = [string]$values['LocalPath']; Below = [string]$values['CommonPath'] }
    $target['Share'] = [string]$values['NetworkPath'] + [string]$values['NetworkShareName']
    $target['Serial'] = [string]$values['VolumeSerialNumber']
    $target['Label'] = [string]$values['VolumeLabel']
    $target['DriveType'] = [string]$DriveTypeWords[[string]$values['DriveType']]
    $target['IsFolder'] = $false
    if ($Record['Tool'] -ceq 'LECmd') { $target['IsFolder'] = [string]$values['FileAttributes'] -cmatch '\bFileAttributeDirectory\b' }
    if ($Record['Tool'] -ceq 'JLECmd') { $target['IsFolder'] = ([long]$values['FileAttributes'] -band 0x10) -ne 0 }
    if ($Record['Tool'] -ceq 'RBCmd') { $target['Local'] = [string]$values['FileName'] }
    return $target
}

function Get-OpenedKind {
    # What a record is: 'Recent shortcut', 'Office shortcut', 'other shortcut',
    # 'loose shortcut' (where it lay is not known), 'automatic list entry',
    # 'custom list entry', 'ShellBags entry' or 'Recycle Bin record'. Pure.
    param($Record)
    if ($Record['Tool'] -ceq 'SBECmd') { return 'ShellBags entry' }
    if ($Record['Tool'] -ceq 'RBCmd') { return 'Recycle Bin record' }
    if ($Record['Tool'] -ceq 'JLECmd') { return [string]$Record['Values']['ListForm'] + ' list entry' }
    $path = [string]$Record['File']['HostPath']
    if ($path -eq '') { return 'loose shortcut' }
    $folder = $path.Substring(0, $path.LastIndexOf('\'))
    foreach ($row in $OpenedShortcutFolders) { if ($folder -match $row['Form']) { return $row['Kind'] } }
    return 'other shortcut'
}

function Get-OpenedClass {
    # What a record's item is, for the parts to take: 'file', 'folder',
    # 'address', 'Control Panel item', 'address of 16 hexadecimal digits',
    # 'no act' (a library, This PC, The Internet, a category of the Control
    # Panel, All Tasks) or 'not known'; of a record that is of one kind of act
    # whatever it names: 'created shortcut', 'Office''s own Recent',
    # 'ShellBags entry' or 'Recycle Bin record'. An entry is told to be a 'known
    # folder of a new profile' beside its list's others (Set-NewProfileClass).
    # -Kind: Get-OpenedKind's; -Target: Get-OpenedTarget's. Pure.
    param([string]$Kind, [hashtable]$Target)
    if ($Kind -cin 'ShellBags entry', 'Recycle Bin record') { return $Kind }
    if ($Kind -ceq 'other shortcut') { return 'created shortcut' }
    if ($Kind -ceq 'Office shortcut') { return 'Office''s own Recent' }
    foreach ($row in $OpenedForms) { if ($Target[$row['Of']] -match $row['Form']) { return $row['Class'] } }
    if ($Target['IsFolder']) { return 'folder' }
    if ($Target['Local'] -ne '' -or $Target['Share'] -ne '') { return 'file' }
    return 'not known'
}

function Resolve-ShellPath {
    # A path in Windows' shell as what it is: @{ Of; Path; Name }. Of: 'drive',
    # Path with its letter; 'share', Path '\\host\share\...' or '\\host', Name
    # the host; 'site', an internet site's, by Name; 'device', a phone's or
    # camera's, by Name; 'shell', a place of $ShellPlaces; 'not known'. The
    # user's desktop and own folder are those in -ProfilePath, '' where that is
    # not known. -ShellType: SBECmd's, '' for another tool's path. Pure.
    param([string]$ShellPath, [string]$ShellType = '', [string]$ProfilePath = '')
    if ($ShellPath -match '\A(?:This PC\\)?(?<letter>[A-Za-z]:)\\*(?<rest>.*)\z') { return @{ Of = 'drive'; Path = $Matches['letter'].ToUpperInvariant() + '\' + $Matches['rest']; Name = '' } }
    # SBECmd names the host twice.
    if ($ShellPath -match '\AComputers and Devices\\(?<host>[^\\]+)(?:\\\k<host>(?<rest>\\.*)?)?\z') { return @{ Of = 'share'; Path = '\\' + $Matches['host'] + $Matches['rest']; Name = $Matches['host'] } }
    if ($ShellPath -match '\AInternet Folder\\(?<path>(?<site>[^\\]+).*)\z') { return @{ Of = 'site'; Path = $Matches['path']; Name = $Matches['site'] } }
    if ($ShellType.StartsWith('MTP ', [StringComparison]::Ordinal) -and $ShellPath -match '\AThis PC\\(?<device>[^\\]+)') { return @{ Of = 'device'; Path = $ShellPath; Name = $Matches['device'] } }
    if ($ProfilePath -match '\A[A-Za-z]:\\') {
        if ($ShellPath -match '\A(?:This PC\\)?(?<rest>Desktop(?:\\.*)?)\z') { return @{ Of = 'drive'; Path = $ProfilePath + '\' + $Matches['rest']; Name = '' } }
        # Of type Variable the name is the shell's for a known folder, as Personal, and none on the disk.
        if ($ShellType -cne 'Variable' -and $ShellPath -match '\AShared Documents Folder \(Users Files\)(?<rest>\\.*)?\z') { return @{ Of = 'drive'; Path = $ProfilePath + $Matches['rest']; Name = '' } }
        if ($ShellType -ceq 'Directory' -and $ShellPath -notmatch '\\') { return @{ Of = 'drive'; Path = $ProfilePath + '\Desktop\' + $ShellPath; Name = '' } }
    }
    $of = 'not known'
    if ($ShellPath -match $ShellPlaces) { $of = 'shell' }
    return @{ Of = $of; Path = $ShellPath; Name = '' }
}

function Get-OpenedPath {
    # The path of a record's item: @{ Path; Names; Shell }. Path: as a row gives
    # it, on its drive, else on its share, else the address or the place. Names:
    # each form of it that another record of the same item can have, by which two
    # compare: a share stands by its own name in one and by a drive's letter in
    # another. Of a known folder's entry its GUID alone, since no record ties it
    # to a path. Shell: Resolve-ShellPath's. Pure.
    param([hashtable]$Target, [string]$Class, [string]$ProfilePath)
    $shell = Resolve-ShellPath -ShellPath $Target['Shell'] -ProfilePath $ProfilePath
    $listed = $Target['Listed']
    if ($Class -ceq 'address') {
        $names = @($Target['Shell'] -replace '\AInternet Folder\\', '')
        if ($listed -ne '') { $names = @($listed) + $names }
        return @{ Path = $names[0]; Names = [string[]]@($names | Select-Object -Unique); Shell = $shell }
    }
    if ($listed -match '\Aftp://(?:[^/@]*@)?(?<path>.+)\z') { $shell = Resolve-ShellPath -ShellPath ('Internet Folder\' + $Matches['path'].Trim('/').Replace('/', '\')) }
    $forms = @(
        if ($Target['Local'] -ne '') { $Target['Local'] + $Target['Below'] }
        if ($Target['Share'] -ne '') { $Target['Share'].TrimEnd('\') + '\' + $Target['Below'] }
        if ($listed -match '\A(?:[A-Za-z]:|\\)\\') { $listed }
        if ($shell['Of'] -cin 'drive', 'site') { $shell['Path'] }
        if ($Target['Shell'] -ne '') { $Target['Shell'] }
        $listed
    )
    if ($Class -ceq 'Control Panel item') { $forms = @($Target['Shell'], $listed) }
    $names = $forms
    # One item can stand under a category and under All Control Panel Items.
    if ($Class -ceq 'Control Panel item') { $names += 'Control Panel item: ' + ($Target['Shell'] -replace '\A.*\\', '') }
    if ($listed -match '\A(?<guid>knownfolder:\{[0-9A-Fa-f-]{36}\})') { $names = @($Matches['guid']) }
    return @{ Path = $forms[0]; Names = [string[]]@($names | Where-Object { $_ -ne '' } | ForEach-Object { $_.TrimEnd('\').ToUpperInvariant() } | Select-Object -Unique); Shell = $shell }
}

function Get-DrivePlace {
    # The place of a path on a drive (New-OpenedPlace). Its volume is Windows'
    # by its serial number, where the record and a Prefetch file give one, else
    # by the letter of the Windows folder; with neither, no drive's place is
    # known, whatever its type. -Target: Get-OpenedTarget's; -User:
    # Get-OpenedUser's. Pure.
    param([string]$Path, [hashtable]$Target, [hashtable]$User, [hashtable]$Context)
    $letter = $Path.Substring(0, 2).ToUpperInvariant()
    $set = @{ Letter = $letter; Serial = $Target['Serial']; Label = $Target['Label']; DriveType = $Target['DriveType'] }
    $onWindows = $letter -ceq $Context['Letter']
    if ($set['Serial'] -ne '' -and $Context['Serial'] -ne '') { $onWindows = $set['Serial'].PadLeft(8, '0') -eq $Context['Serial'] }
    if (-not $onWindows) {
        $canTell = $Context['Letter'] -ne '' -or ($set['Serial'] -ne '' -and $Context['Serial'] -ne '')
        if (-not $canTell) { return New-OpenedPlace -Place 'not known' -At $letter -Set $set }
        if ($set['Serial'] -ne '') { return New-OpenedPlace -Place 'another volume' -At ($letter + $set['Serial']) -Set $set }
        return New-OpenedPlace -Place 'another drive' -At $letter -Set $set
    }
    if ($Path -match '\A[A-Za-z]:\\Users\\(?<name>[^\\]+)' -and $Context['Profiles'].Contains($Matches['name']) -and $Matches['name'] -ne $User['Folder']) {
        $set['Name'] = $Matches['name']
        # Whose a loose file is, is not known, so nor whether this is their own.
        if ($User['ProfilePath'] -eq '') { return New-OpenedPlace -Place 'not known' -At $set['Name'] -Set $set }
        return New-OpenedPlace -Place 'profile of another user' -At $set['Name'] -Set $set
    }
    return New-OpenedPlace -Place 'Windows volume' -Set $set
}

function Get-OpenedPlace {
    # Where the item of -Path (Get-OpenedPath's) lies (New-OpenedPlace).
    # -Class: Get-OpenedClass's; the others: Get-DrivePlace's. Pure.
    param([hashtable]$Path, [string]$Class, [hashtable]$Target, [hashtable]$User, [hashtable]$Context)
    if ($Class -cin 'address', 'Control Panel item', 'address of 16 hexadecimal digits', 'no act') { return New-OpenedPlace -Place '' }
    $shell = $Path['Shell']
    if ($Target['Local'] -match '\A[A-Za-z]:') {
        $place = Get-DrivePlace -Path $Path['Path'] -Target $Target -User $User -Context $Context
        $place['Share'] = $Target['Share']
        return $place
    }
    $share = $Target['Share']
    if ($share -eq '' -and $shell['Of'] -ceq 'share') { $share = $shell['Path'] }
    if ($share -match '\A\\\\(?<host>[^\\]+)(?:\\[^\\]+)?') {
        $of = @{ Share = $Matches[0]; Name = $Matches['host'] }
        $of['OwnHost'] = $Context['Addresses'] -ccontains $of['Name'] -or ($Context['HostName'] -ne '' -and ($of['Name'] -split '\.')[0] -eq $Context['HostName'])
        if ($shell['Of'] -ceq 'drive') { $of['Letter'] = $shell['Path'].Substring(0, 2) }
        return New-OpenedPlace -Place 'share' -At $of['Name'] -Set $of
    }
    switch -CaseSensitive ($shell['Of']) {
        'drive' { return Get-DrivePlace -Path $shell['Path'] -Target $Target -User $User -Context $Context }
        'site' {
            $place = 'internet site'
            if ($Context['FtpSites'].Contains($shell['Name'])) { $place = 'FTP site' }
            return New-OpenedPlace -Place $place -At $shell['Name'] -Set @{ Name = $shell['Name'] }
        }
        'device' { return New-OpenedPlace -Place 'phone or camera' -At $shell['Name'] -Set @{ Name = $shell['Name'] } }
        'shell' { return New-OpenedPlace -Place 'Windows volume' }
    }
    # By its first name: two such places are not known to be one.
    return New-OpenedPlace -Place 'not known' -At ($shell['Path'].TrimStart('\') -split '\\')[0]
}

function New-OpenedItem {
    # One record of the four tools as the parts read it (Read-OpenedItem).
    # -Context: New-OpenedContext's.
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '',
        Justification = 'Makes a hashtable in memory; changes nothing outside it.')]
    param($Record, [hashtable]$Context)
    $kind = Get-OpenedKind -Record $Record
    $target = Get-OpenedTarget -Record $Record
    $class = Get-OpenedClass -Kind $kind -Target $target
    $user = Get-OpenedUser -Context $Context -File $Record['File']
    if ($kind -ceq 'ShellBags entry') {
        # Every path of SBECmd's begins at the desktop, the root of the shell.
        $shell = Resolve-ShellPath -ShellPath ([string]$Record['Values']['AbsolutePath'] -replace '\ADesktop\\', '') -ShellType ([string]$Record['Values']['ShellType']) -ProfilePath $user['ProfilePath']
        $path = @{ Path = $shell['Path']; Names = [string[]]@($shell['Path'].TrimEnd('\').ToUpperInvariant()); Shell = $shell }
    } else {
        $path = Get-OpenedPath -Target $target -Class $class -ProfilePath $user['ProfilePath']
    }
    $time = $Record['TimeUtc']
    if ($Record['Tool'] -ceq 'LECmd' -and $null -ne $Record['File']['HostTimes']) { $time = $Record['File']['HostTimes']['Modified'] }
    return @{
        Record   = $Record              # the tool's (New-ToolRecord)
        Kind     = $kind                # Get-OpenedKind's
        Class    = $class               # Get-OpenedClass's
        IsFolder = $target['IsFolder']  # by the attributes, whatever the class
        User     = $user                # Get-OpenedUser's
        Path     = $path['Path']        # Get-OpenedPath's
        Names    = $path['Names']
        Place    = Get-OpenedPlace -Path $path -Class $class -Target $target -User $user -Context $Context
        Time     = $time                # of its latest act, or $null: a shortcut's own modified time, an entry's last use, when an item was sent to the bin
        Leads    = $kind -ceq 'Recent shortcut' # whether an act stands at its time (Group-ActRecord)
        Act      = ''                   # what the records of one act have in common (Group-ActRecord), '' where it is not told
    }
}

function Set-NewProfileClass {
    # Gives the entries that a new profile has of its own, which nobody made,
    # the class 'known folder of a new profile': of a known folder or of the
    # desktop, in Windows Explorer's list, with a count of 3, last used at most a second from
    # another of them in that list, or from when the list's file was made. Each
    # test tells some that the other does not.
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '',
        Justification = 'Changes hashtables in memory, and nothing outside them.')]
    param([object[]]$Items)
    $ofLists = @{}
    foreach ($item in $Items) {
        $values = $item['Record']['Values']
        if ($item['Kind'] -cne 'automatic list entry' -or $null -eq $item['Time'] -or $values['AppId'] -ne $ExplorerListId -or $values['InteractionCount'] -ne 3) { continue }
        # Of the desktop the list has the path.
        $isDesktop = $item['User']['ProfilePath'] -ne '' -and $item['Names'] -ccontains ($item['User']['ProfilePath'] + '\Desktop').ToUpperInvariant()
        if ([string]$values['Path'] -notlike 'knownfolder:*' -and -not $isDesktop) { continue }
        $list = $item['Record']['File']['InputPath']
        if (-not $ofLists.ContainsKey($list)) { $ofLists[$list] = [System.Collections.Generic.List[object]]::new() }
        $ofLists[$list].Add($item)
    }
    foreach ($entries in $ofLists.Values) {
        $hostTimes = $entries[0]['Record']['File']['HostTimes']
        foreach ($item in $entries) {
            $times = @(foreach ($other in $entries) { if (-not [object]::ReferenceEquals($other, $item)) { $other['Time'] } })
            if ($null -ne $hostTimes -and $null -ne $hostTimes['Created']) { $times += $hostTimes['Created'] }
            foreach ($time in $times) {
                if ([Math]::Abs(($time - $item['Time']).TotalSeconds) -le 1) { $item['Class'] = 'known folder of a new profile' }
            }
        }
    }
}

function Get-ActKey {
    # What an item is looked up by among those of one act: its user with each
    # of its Names. Pure.
    param([hashtable]$Item)
    foreach ($name in $Item['Names']) { $Item['User']['Folder'].ToUpperInvariant() + "`n" + $name }
}

function Find-ActBeside {
    # The Act of the item nearest in time to -Item, at most -Seconds from it,
    # among those of -ByKey (Get-ActKey's to a List of items); '' for none. Pure.
    param([hashtable]$Item, [hashtable]$ByKey, [double]$Seconds)
    $nearest = $null
    foreach ($key in (Get-ActKey -Item $Item)) {
        if (-not $ByKey.ContainsKey($key)) { continue }
        foreach ($other in $ByKey[$key]) {
            $apart = [Math]::Abs(($other['Time'] - $Item['Time']).TotalSeconds)
            if ($apart -le $Seconds -and ($null -eq $nearest -or $apart -lt $nearest['Apart'])) { $nearest = @{ Apart = $apart; Act = $other['Act'] } }
        }
    }
    if ($null -eq $nearest) { return '' }
    return $nearest['Act']
}

function Group-ActRecord {
    # Gives the items of one act the same Act, unique in the run, and each other
    # item with a time one of its own. Two are of one act where they are of one
    # user, have one of their Names in common and lie at most -Seconds apart,
    # never by the time alone. An item goes to the nearest that Leads or has an
    # Act already, one that Leads to such a one before it; of those with none so
    # near, each is of one act with the one before it. -Items: Read-OpenedItem's, or
    # hashtables with their User, Names, Time, Leads and Act; as Names does
    # whatever belongs together, a folder's path or a place's Key.
    param([hashtable]$Run, [object[]]$Items, [double]$Seconds)
    $withTime = @($Items | Where-Object { $null -ne $_['Time'] })
    # Of two at one time the one read first: Windows PowerShell 5.1's Sort-Object keeps no order of equals.
    $places = @(for ($place = 0; $place -lt $withTime.Count; $place++) { $place })
    $dated = @($places | Sort-Object -Property { $withTime[$_]['Time'] }, { $_ } | ForEach-Object { $withTime[$_] })
    # By letter case too: an address keeps it, and a path's Names have none.
    $leading = [hashtable]::new([StringComparer]::Ordinal)
    $ofAnAct = @($dated | Where-Object { $_['Act'] -ne '' })
    foreach ($item in ($ofAnAct + @($dated | Where-Object { $_['Act'] -eq '' -and $_['Leads'] }))) {
        if ($item['Act'] -eq '') { $item['Act'] = Find-ActBeside -Item $item -ByKey $leading -Seconds $Seconds }
        if ($item['Act'] -eq '') { $Run.LastAct++; $item['Act'] = 'act {0}' -f $Run.LastAct }
        foreach ($key in (Get-ActKey -Item $item)) {
            if (-not $leading.ContainsKey($key)) { $leading[$key] = [System.Collections.Generic.List[object]]::new() }
            $leading[$key].Add($item)
        }
    }
    $before = [hashtable]::new([StringComparer]::Ordinal)
    foreach ($item in $dated) {
        if ($item['Act'] -ne '') { continue }
        $item['Act'] = Find-ActBeside -Item $item -ByKey $leading -Seconds $Seconds
        if ($item['Act'] -ne '') { continue }
        $item['Act'] = Find-ActBeside -Item $item -ByKey $before -Seconds $Seconds
        if ($item['Act'] -eq '') { $Run.LastAct++; $item['Act'] = 'act {0}' -f $Run.LastAct }
        foreach ($key in (Get-ActKey -Item $item)) { $before[$key] = @(, $item) }
    }
}

function Read-OpenedItem {
    # What LECmd, JLECmd, SBECmd and RBCmd read ($Run.ToolRecords), each record
    # an item (New-OpenedItem) in $Run.OpenedItems, for the parts that make kept
    # records of them. The Recent shortcuts and the automatic lists' entries of
    # one act have one Act; the other kinds are for their parts to put
    # together. What was read is in the run log. -RecordsByKind: $Run's.
    param([hashtable]$Run, $RecordsByKind)
    $items = [System.Collections.Generic.List[object]]::new()
    $Run.OpenedItems = $items
    $read = @(foreach ($tool in 'LECmd', 'JLECmd', 'SBECmd', 'RBCmd') { $Run.ToolRecords[$tool] })
    if (@($read | Where-Object { $null -ne $_ }).Count -eq 0) { return }
    $context = New-OpenedContext -Run $Run -RecordsByKind $RecordsByKind
    foreach ($record in $read) { if ($null -ne $record) { $items.Add((New-OpenedItem -Record $record -Context $context)) } }
    Set-NewProfileClass -Items $items.ToArray()
    Group-ActRecord -Run $Run -Seconds $OneActSeconds -Items @($items | Where-Object {
            $_['Kind'] -cin 'Recent shortcut', 'automatic list entry' -and $_['Class'] -cin 'file', 'folder', 'address', 'Control Panel item' })
    $said = @($items | Group-Object -Property { '{0}, {1}' -f $_['Kind'], $_['Class'] } | Sort-Object -Property Name | ForEach-Object { '{0}: {1}' -f $_.Name, (Format-Count $_.Count) })
    Write-RunLogField 'Files and folders' ($said -join "`n")
}

function Add-OpenedCount {
    # Counts records of the tools' (New-ToolRecord) that no kept record is made
    # of into $Run.OpenedCounts under -Reason, as the overview words it, and
    # marks them as taken; one taken already is not counted again.
    param([hashtable]$Run, [string]$Reason, [object[]]$Records)
    foreach ($record in $Records) { if ($null -ne $record -and $Run.OpenedTaken.Add($record)) { $Run.OpenedCounts[$Reason] += 1 } }
}

function Add-UntakenCount {
    # Counts each record of LECmd, JLECmd, SBECmd and RBCmd that no reader has
    # taken ($Run.OpenedTaken) as in no row.
    param([hashtable]$Run)
    foreach ($tool in 'LECmd', 'JLECmd', 'SBECmd', 'RBCmd') { Add-OpenedCount -Run $Run -Reason 'not made into rows by this build' -Records $Run.ToolRecords[$tool] }
}
