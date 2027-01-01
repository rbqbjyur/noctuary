# SPDX-License-Identifier: 0BSD
# Copyright (C) 2026 by outis
#
# Functions of noctuary, read by noctuary.ps1; not a script to run.

# What a user's registry lists of files and folders: those chosen in programs'
# Open and Save dialogs (OpenSavePidlMRU, with LastVisitedPidlMRU for the
# program), the paths entered in File Explorer's address bar (TypedPaths), the
# terms searched for there (WordWheelQuery), and the items of the Recent folder
# (RecentDocs). Each key lists what it holds in the order of use, and its last
# write dates the first of them alone: every other was there at or before then,
# at a time not recorded. What is said of them here is the knowledge base's,
# inferred unless another certainty is given.

# At most how far apart the choice of a file in a dialog is written under every
# ending (*) and under its own, and with the program of that dialog.
$OneChoiceSeconds = 0.05

# The place where a shell item's long name begins in its extension block, by the
# block's version: a block of another version is not read.
$LongNamePlaces = @{ 8 = 42; 9 = 46 }

# The names in RecentDocs that stand for no act, whether their shortcut is there
# or not: an address's own folder, and the Game Bar's check of its list of games.
$NoActNames = @('The Internet', 'kglcheck/')

# The reason the overview counts each value by that is in no row and on no line.
$RegistryListReasons = @{
    OfShortcut = 'of RecentDocs, a value of a shortcut''s row'
    Order      = 'of RecentDocs, a key''s list of the order of its values'
    NoAct      = 'of RecentDocs, a value that is no act: a library, The Internet or the Game Bar''s own address'
    IdAlone    = 'of RecentDocs, a value that names its item by an ID alone'
    NotRead    = 'of RecentDocs, a value in a form that is not read'
    Recovered  = 'of a user''s lists of files and folders, a deleted value'
    NoItem     = 'of OpenSavePidlMRU, a value that names no item'
    Program    = 'of LastVisitedPidlMRU, a program and a folder with no file chosen at that time'
    Earlier    = 'of LastVisitedPidlMRU, an earlier program and folder, with no time'
    Further    = 'of {0}, a further value of a key'
    Repeated   = 'of {0}, the same key held again'
    Undated    = 'of {0}, a key whose last write dates no entry'
}

function Get-RegistryListValue {
    # RECmd's records of one of the lists, -Fact, each of a value: a key with none
    # gives a record too, with no name. A value RECmd recovered as deleted has no
    # place in its list any more and is counted alone.
    param([hashtable]$Run, [string]$Fact)
    foreach ($record in $Run.HiveRecords) {
        if ($null -eq $record -or $record['Values']['Category'] -cne $Fact -or [string]$record['Values']['ValueName'] -ceq '') { continue }
        if ($record['Values']['Deleted']) { Add-OpenedCount -Run $Run -Reason $RegistryListReasons['Recovered'] -Records $record; continue }
        $record
    }
}

function Read-ZeroEndedText {
    # The UTF-16 text in -Bytes from -Start to the first zero character, or to
    # their end. Pure.
    param([byte[]]$Bytes, [int]$Start)
    $end = $Start
    while ($end + 1 -lt $Bytes.Length -and ($Bytes[$end] -ne 0 -or $Bytes[$end + 1] -ne 0)) { $end += 2 }
    return [System.Text.Encoding]::Unicode.GetString($Bytes, $Start, $end - $Start)
}

function Read-ListOrder {
    # The names of a key's values in the order of its MRUListEx, the last used
    # first: numbers of four bytes, ended by FF FF FF FF. Pure.
    param([string]$Text)
    $bytes = ConvertFrom-HexText $Text
    if ($null -eq $bytes) { return }
    for ($at = 0; $at + 4 -le $bytes.Length; $at += 4) {
        $number = [BitConverter]::ToUInt32($bytes, $at)
        if ($number -eq [uint32]::MaxValue) { return }
        $number.ToString([Globalization.CultureInfo]::InvariantCulture)
    }
}

function Read-RecentDocsValue {
    # What a value of RecentDocs holds: @{ Name; Shortcut }, the item's own name
    # and the file name of its shortcut in the Recent folder; $null for data of
    # another form. The name stands first, up to a zero character, then the shell
    # item of the shortcut, whose extension block has its long name. Pure.
    param([string]$Text)
    $bytes = ConvertFrom-HexText $Text
    if ($null -eq $bytes) { return $null }
    $name = Read-ZeroEndedText -Bytes $bytes -Start 0
    $item = 2 * $name.Length + 2
    if ($name -ceq '' -or $item + 14 -gt $bytes.Length -or $bytes[$item + 2] -ne 0x32) { return $null }
    $end = [Math]::Min($bytes.Length, $item + [BitConverter]::ToUInt16($bytes, $item))
    for ($block = $item + 14; $block + 8 -le $end; $block++) {
        if ([BitConverter]::ToUInt32($bytes, $block + 4) -ne 0xBEEF0004L) { continue }
        $place = $LongNamePlaces[[int][BitConverter]::ToUInt16($bytes, $block + 2)]
        if ($null -eq $place -or $block + $place -ge $end) { return $null }
        $shortcut = Read-ZeroEndedText -Bytes $bytes -Start ($block + $place)
        if ($shortcut -ceq '') { return $null }
        return @{ Name = $name; Shortcut = $shortcut }
    }
    return $null
}

function Test-RecentDocsName {
    # Whether an item's own name in RecentDocs is that of the item a shortcut
    # names now: the last part of its path, a drive's letter, or the end of its
    # address. A shortcut goes by the name alone, so the two can differ. Pure.
    param([string]$Name, [hashtable]$Item)
    if ($Item['Class'] -ceq 'address') {
        $address = $Item['Path']
        return $address.EndsWith($Name, [StringComparison]::OrdinalIgnoreCase) -or [Uri]::UnescapeDataString($address).EndsWith($Name, [StringComparison]::OrdinalIgnoreCase)
    }
    $last = $Name.TrimEnd('/', '\').ToUpperInvariant()
    # A drive stands by its label and its letter: 'Data (D:)'.
    if ($last -match '\((?<letter>[A-Z]:)\)') { $last = $Matches['letter'] }
    foreach ($known in $Item['Names']) { if ($known.Substring($known.LastIndexOf('\') + 1) -ceq $last) { return $true } }
    return $false
}

function Add-RecentDocsValue {
    # Gives each Recent shortcut of $Run.OpenedItems the values of RecentDocs
    # that are of it, before the shortcuts' records are made: its RecentDocs, a
    # text with each value's key and name ('value 3', '.pdf value 0'). A value is
    # of the shortcut it names in the same profile, where the item's own name is
    # that of the shortcut's item too (Test-RecentDocsName). Any other, and one
    # of a shortcut with no time of its own, is handed to the files output
    # ($Run.FileLines), the first value of a key with the key's last write as its
    # latest time. What was read is in the run log. The parameters:
    # Add-OtherRecord's.
    param([hashtable]$Run, $Records, $RecordsByKind, $TimesNotRead, $TracesByKind)
    $lines = @(Get-RegistryListValue -Run $Run -Fact 'RecentDocs')
    if ($lines.Count -eq 0) { return }
    $shortcutsOf = [System.Collections.Generic.Dictionary[string, object]]::new([StringComparer]::OrdinalIgnoreCase)
    foreach ($item in $Run.OpenedItems) {
        if ($item['Kind'] -cne 'Recent shortcut') { continue }
        $path = [string]$item['Record']['File']['HostPath']
        $key = $item['User']['Folder'] + "`n" + $path.Substring($path.LastIndexOf('\') + 1)
        if (-not $shortcutsOf.ContainsKey($key)) { $shortcutsOf[$key] = [System.Collections.Generic.List[object]]::new() }
        $shortcutsOf[$key].Add($item)
    }
    $firstOf = [System.Collections.Generic.HashSet[string]]::new([StringComparer]::Ordinal)
    $userOf = @{}
    $values = @(foreach ($line in $lines) {
            $hive = $line['File']['InputPath']
            if (-not $userOf.ContainsKey($hive)) { $userOf[$hive] = Get-HiveUser -File $line['File'] -HiveRecords $Run.HiveRecords }
            $key = [string]$line['Values']['KeyPath']
            $state = $hive + "`n" + $key + "`n" + $line['TimeText'] + "`n"
            if ($line['Values']['ValueName'] -eq 'MRUListEx') {
                $null = $firstOf.Add($state + @(Read-ListOrder -Text $line['Values']['ValueData'])[0])
                Add-OpenedCount -Run $Run -Reason $RegistryListReasons['Order'] -Records $line
                continue
            }
            $read = Read-RecentDocsValue -Text $line['Values']['ValueData']
            if ($null -eq $read) { Add-OpenedCount -Run $Run -Reason $RegistryListReasons['NotRead'] -Records $line; continue }
            $under = $key -replace '\A.*\\RecentDocs\\?', ''
            @{ Line = $line; Name = $read['Name']; State = $state; Under = $under; Place = ('{0} value {1}' -f $under, $line['Values']['ValueName']).Trim()
                User = $userOf[$hive]; Shortcut = $read['Shortcut'] }
        })
    # The subkey Folder holds the folders alone; the key itself has them among the others.
    $folders = [System.Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
    foreach ($value in $values) { if ($value['Under'] -ceq 'Folder') { $null = $folders.Add($value['User']['Folder'] + "`n" + $value['Name']) } }
    $placesOf = [System.Collections.Generic.Dictionary[object, object]]::new()
    $onLines = 0
    foreach ($value in $values) {
        $line = $value['Line']
        $key = $value['User']['Folder'] + "`n" + $value['Shortcut']
        $beside = @(if ($shortcutsOf.ContainsKey($key)) { $shortcutsOf[$key] })
        $item = $null
        $isNoAct = $value['Name'] -cin $NoActNames
        foreach ($one in $beside) {
            if ($null -eq $item -and (Test-RecentDocsName -Name $value['Name'] -Item $one)) { $item = $one }
            if ($one['Class'] -ceq 'no act' -and $value['Shortcut'] -eq $value['Name'] + '.lnk') { $isNoAct = $true }
        }
        if ($isNoAct) { Add-OpenedCount -Run $Run -Reason $RegistryListReasons['NoAct'] -Records $line; continue }
        if ($value['Name'] -match '\A(?:::)?\{[0-9A-Fa-f-]{36}\}') { Add-OpenedCount -Run $Run -Reason $RegistryListReasons['IdAlone'] -Records $line; continue }
        if ($null -ne $item -and $null -ne $item['Time']) {
            if (-not $placesOf.ContainsKey($item)) { $placesOf[$item] = [System.Collections.Generic.List[string]]::new() }
            if (-not $placesOf[$item].Contains($value['Place'])) { $placesOf[$item].Add($value['Place']) }
            Add-OpenedCount -Run $Run -Reason $RegistryListReasons['OfShortcut'] -Records $line
            continue
        }
        $entry = @{ Text = $value['Name']; Kind = 'file'; User = $value['User']; ListedBy = 'RecentDocs'; Said = 'opened, saved, closed, created or restored from the Recycle Bin'
            Latest = $null; Record = $line; Caveat = '' }
        if ($firstOf.Contains($value['State'] + $line['Values']['ValueName'])) { $entry['Latest'] = $line['TimeUtc'] }
        if ($null -ne $item) {
            $entry['Text'] = $item['Path']
            $entry['Kind'] = $item['Class']
            if ($item['Class'] -ceq 'address') { $entry['Said'] = 'opened' }
        } elseif ($folders.Contains($value['User']['Folder'] + "`n" + $value['Name'])) {
            $entry['Kind'] = 'folder'
        } else {
            $entry['Caveat'] = 'a file or the end of an address'
        }
        $Run.FileLines.Add($entry)
        $onLines++
    }
    foreach ($item in $placesOf.Keys) { $item['RecentDocs'] = $placesOf[$item] -join ', ' }
    Write-RunLogField 'RecentDocs' (@(
            'values read: {0}, of {1} shortcuts: {2}' -f (Format-Count $values.Count), (Format-Count $placesOf.Count), (Format-Count ([long]$Run.OpenedCounts[$RegistryListReasons['OfShortcut']]))
            'handed to the files output: {0}' -f (Format-Count $onLines)
        ) -join "`n")
}

function Resolve-DialogPath {
    # The item of an OpenSavePidlMRU value: @{ Path; Names; Shell }, as
    # Get-OpenedPath gives another record's. The value has its place in Windows'
    # shell. Of one in a library that has the file's name without its ending, and
    # the plugin's Details the whole path. Path: on its drive where the value
    # tells that, else as the shell has it. Pure.
    param([hashtable]$Values, [string]$ProfilePath)
    $given = [string]$Values['AbsolutePath']
    $path = $given
    if ($given.StartsWith('UsersLibraries\', [StringComparison]::Ordinal)) {
        foreach ($match in [regex]::Matches([string]$Values['Details'], 'Value: (?<path>[A-Za-z]:\\.+?); Guid: ')) { $path = $match.Groups['path'].Value }
    }
    $type = ''
    # Below a user's own folder a known folder has the shell's name, as Personal, which is none on the disk.
    if ($given.StartsWith('Shared Documents Folder (Users Files)\', [StringComparison]::Ordinal)) { $type = 'Variable' }
    $shell = Resolve-ShellPath -ShellPath $path -ShellType $type -ProfilePath $ProfilePath
    $names = [string[]]@($shell['Path'], $given | ForEach-Object { $_.TrimEnd('\').ToUpperInvariant() } | Select-Object -Unique)
    return @{ Path = $shell['Path']; Names = $names; Shell = $shell }
}

function New-DialogItem {
    # A value of OpenSavePidlMRU in the form of $Run.OpenedItems, so that the
    # same functions put its act together (Group-ActRecord), with more:
    #   IsFirst   whether the key's last write is its time
    #   IsNew     whether it names, most likely, a file that was not there yet:
    #             the plugin's Details give its last part no modified time and
    #             the MFT entry 0
    #   InWords   what the Descriptor says of it: its name and where it lies
    # Where the value gives no path on a drive, and a shortcut or a list's entry
    # with the same place in the shell does, Path is that one's: -PathOf, by
    # Get-ActKey's. -Context: New-OpenedContext's. Pure.
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '',
        Justification = 'Makes a hashtable in memory; changes nothing outside it.')]
    param($Record, [hashtable]$Context, $PathOf)
    $values = $Record['Values']
    $user = Get-OpenedUser -Context $Context -File $Record['File']
    $path = Resolve-DialogPath -Values $values -ProfilePath $user['ProfilePath']
    if ($path['Shell']['Of'] -cne 'drive') {
        foreach ($key in (Get-ActKey -Item @{ User = $user; Names = $path['Names'] })) {
            if ($PathOf.ContainsKey($key)) { $path['Path'] = $PathOf[$key]; $path['Shell'] = Resolve-ShellPath -ShellPath $PathOf[$key] }
        }
    }
    $details = [string]$values['Details']
    # Of the last part of the path alone: each part before it has the same lines.
    $ofItem = $details.Substring([Math]::Max(0, $details.LastIndexOf('Short name: ', [StringComparison]::Ordinal)))
    $types = [regex]::Matches($details, 'Shell Type: (?<type>[^\r\n]*)')
    $isFolder = $types.Count -gt 0 -and $types[$types.Count - 1].Groups['type'].Value -match 'Root folder|Drive letter|Directory'
    $target = @{ Local = ''; Share = ''; Serial = ''; Label = ''; DriveType = '' }
    if ($path['Shell']['Of'] -ceq 'drive') { $target['Local'] = $path['Path'] }
    $place = Get-OpenedPlace -Path $path -Class 'file' -Target $target -User $user -Context $Context
    $name = $path['Path'].TrimEnd('\')
    return @{
        Record = $Record; User = $user; Path = $path['Path']; Names = $path['Names']; Time = $Record['TimeUtc']; Leads = $false; Act = ''
        IsFirst = $values['MruPosition'] -eq 0 -and $null -ne $Record['TimeUtc']; IsFolder = $isFolder
        IsNew = $ofItem -match '(?m)^Shell Type: File\r?$' -and $ofItem -match '(?m)^MFT Entry Number: 0\r?$' -and $ofItem -notmatch '(?m)^(?:Last )?Modified On: '
        InWords = $name.Substring($name.LastIndexOf('\') + 1) + (Get-PlaceWording -Place $place)
    }
}

function Set-DialogAct {
    # Gives the choices that stand first in their key, -Choices, their Act: that
    # of the Recent shortcut of the same path at most a second away, as its kept
    # record has it (-Records); else one of their own, the same for the two
    # values of one choice. Two whole paths are compared, never the times alone.
    # IsBeside: whether it has a shortcut's. TellsNew: whether a choice alone tells that the
    # file of that row was a new one.
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '',
        Justification = 'Changes hashtables in memory, and nothing outside them.')]
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseLiteralInitializerForHashtable', '',
        Justification = 'Keys are told apart by letter case: an ordinal comparer, which @{} has not.')]
    param([hashtable]$Run, [object[]]$Choices, $Records)
    $itemAt = @{}
    foreach ($item in $Run.OpenedItems) { if ($item['Kind'] -ceq 'Recent shortcut') { $itemAt[$item['Record']['OutputFile'] + "`n" + $item['Record']['Line']] = $item } }
    $shortcuts = [hashtable]::new([StringComparer]::Ordinal)
    $newActs = [System.Collections.Generic.HashSet[string]]::new([StringComparer]::Ordinal)
    foreach ($record in $Records) {
        # One with no path was shown to be of another item than the shortcut names now.
        if ($record.Kinds[0] -notlike 'Recent shortcut*' -or -not $record['Fields'].ContainsKey('ItemPath')) { continue }
        $item = $itemAt[$record['OutputFile'] + "`n" + $record['Line']]
        if ($record.Kinds[0] -clike '*, new file') { $null = $newActs.Add($record['Fields']['Act']) }
        $lead = @{ User = $item['User']; Names = $item['Names']; Time = $record['Time']; Act = $record['Fields']['Act'] }
        foreach ($key in (Get-ActKey -Item $lead)) {
            if (-not $shortcuts.ContainsKey($key)) { $shortcuts[$key] = [System.Collections.Generic.List[object]]::new() }
            $shortcuts[$key].Add($lead)
        }
    }
    foreach ($choice in $Choices) {
        $choice['Act'] = Find-ActBeside -Item $choice -ByKey $shortcuts -Seconds $OneActSeconds
        $choice['IsBeside'] = $choice['Act'] -ne ''
        $choice['TellsNew'] = $choice['IsNew'] -and $choice['IsBeside'] -and -not $newActs.Contains($choice['Act'])
    }
    Group-ActRecord -Run $Run -Items $Choices -Seconds $OneChoiceSeconds
}

function Get-DialogProgram {
    # The value of LastVisitedPidlMRU that stands first in its key and was written
    # with a choice, at most $OneChoiceSeconds away in the same hive; $null for
    # none. -Programs: RECmd's records of such values. Pure.
    param([hashtable]$Choice, [object[]]$Programs)
    $nearest = $null
    $least = $OneChoiceSeconds
    foreach ($program in $Programs) {
        if ($program['File']['InputPath'] -cne $Choice['Record']['File']['InputPath']) { continue }
        $apart = [Math]::Abs(($program['TimeUtc'] - $Choice['Time']).TotalSeconds)
        if ($apart -le $least) { $nearest = $program; $least = $apart }
    }
    return $nearest
}

function Get-DialogCaveat {
    # The caveat of each row that choices make of their own, by its Act: that an
    # item of the path was sent to the Recycle Bin before it
    # (Set-DeletedBeforeCaveat). A shortcut's row has its own. Pure.
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseLiteralInitializerForHashtable', '',
        Justification = 'Keys are told apart by letter case: an ordinal comparer, which @{} has not.')]
    param([hashtable]$Run, [object[]]$Choices)
    $caveatOf = [hashtable]::new([StringComparer]::Ordinal)
    foreach ($choice in $Choices) { if ($choice['IsBeside']) { $caveatOf[$choice['Act']] = '' } }
    $notes = @(foreach ($choice in $Choices) {
            if ($caveatOf.ContainsKey($choice['Act'])) { continue }
            $caveatOf[$choice['Act']] = ''
            $class = 'file'
            if ($choice['IsFolder']) { $class = 'folder' }
            $names = @($choice['Names'] + $choice['Path'].TrimEnd('\').ToUpperInvariant() | Select-Object -Unique)
            @{ Of = 'choice'; Act = $choice['Act']; Item = @{ Class = $class }; Names = $names; Time = $choice['Time']; Caveats = [string[]]@() }
        })
    if ($notes.Count -gt 0) { Set-DeletedBeforeCaveat -Notes $notes -BinItems @($Run.OpenedItems | Where-Object { $_['Kind'] -ceq 'Recycle Bin record' }) }
    foreach ($note in $notes) { $caveatOf[$note['Act']] = $note['Caveats'] -join '; ' }
    return $caveatOf
}

function New-RegistryListField {
    # The Fields of a record of one of the lists: those of -Set that hold
    # something, with whose profile's hive it is: SID, or UnknownProfile where
    # that is not known, and UserFolder, which tells one user's records from
    # another's. Pure.
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '',
        Justification = 'Makes a dictionary in memory; changes nothing outside it.')]
    param([hashtable]$User, [System.Collections.Specialized.OrderedDictionary]$Set)
    $fields = [System.Collections.Generic.Dictionary[string, object]]::new()
    foreach ($name in $Set.Keys) { if (@($Set[$name]).Count -gt 0 -and [string]@($Set[$name])[0] -cne '') { $fields[$name] = $Set[$name] } }
    if ($User['Sid'] -ne '') { $fields['SID'] = $User['Sid'] } else { $fields['UnknownProfile'] = $User['Folder'] }
    $fields['UserFolder'] = $User['Folder']
    return ,$fields
}

function Add-DialogRecord {
    # Adds a record (New-KeptRecord) for each file or folder that stands first in
    # a key of OpenSavePidlMRU, at the key's last write, and one for the program
    # of its dialog, of the same Act. Those beside a Recent shortcut's record of
    # the same path go into that one's row (Set-DialogAct). Its Fields:
    #   ItemInWords   what the Descriptor says of it
    #   ItemPath      its path
    #   DialogOf      the program of the dialog, in words, and that the file was named
    #                 as a new one where the row it goes into does not say it
    #   Package       the packaged program's whose own hive holds it
    #   Act, and New-RegistryListField's
    # Every other is handed to the files output ($Run.FileLines), since its time
    # is not recorded. What was read is in the run log. -Add: what
    # Add-OtherRecord is given besides the record.
    param([hashtable]$Run, [hashtable]$Context, [hashtable]$Add)
    $programs = @(Get-RegistryListValue -Run $Run -Fact 'LastVisitedPidlMRU')
    $firstPrograms = @($programs | Where-Object { $_['Values']['MruPosition'] -eq 0 -and $null -ne $_['TimeUtc'] })
    Add-OpenedCount -Run $Run -Reason $RegistryListReasons['Earlier'] -Records @($programs | Where-Object { $_['Values']['MruPosition'] -ne 0 -or $null -eq $_['TimeUtc'] })
    $pathOf = [System.Collections.Generic.Dictionary[string, string]]::new([StringComparer]::Ordinal)
    foreach ($item in $Run.OpenedItems) {
        if ($item['Path'] -notmatch '\A[A-Za-z]:\\') { continue }
        foreach ($key in (Get-ActKey -Item $item)) { if (-not $pathOf.ContainsKey($key)) { $pathOf[$key] = $item['Path'] } }
    }
    $items = @(foreach ($record in (Get-RegistryListValue -Run $Run -Fact 'OpenSavePidlMRU')) {
            if ([string]$record['Values']['AbsolutePath'] -ceq '') { Add-OpenedCount -Run $Run -Reason $RegistryListReasons['NoItem'] -Records $record; continue }
            New-DialogItem -Record $record -Context $Context -PathOf $pathOf
        })
    $choices = @($items | Where-Object { $_['IsFirst'] })
    Set-DialogAct -Run $Run -Choices $choices -Records $Add['Records']
    $caveatOf = Get-DialogCaveat -Run $Run -Choices $choices
    $seen = [System.Collections.Generic.HashSet[string]]::new([StringComparer]::Ordinal)
    $kept = 0
    foreach ($choice in $choices) {
        $record = $choice['Record']
        $program = Get-DialogProgram -Choice $choice -Programs $firstPrograms
        $name = ''
        $of = 'program not known'
        if ($null -ne $program) {
            $name = [string]$program['Values']['Executable']
            $of = $name
            # A program can give its dialog an ID of its own, which names it nowhere else.
            if ($name.StartsWith('{', [StringComparison]::Ordinal)) { $of = 'program not known (the ID it gave its dialog: {0})' -f $name; $name = '' }
        }
        if ($choice['TellsNew']) { $of += ', named there as a new file (most likely)' }
        $package = ''
        if ([string]$record['File']['HostPath'] -match '\\AppData\\Local\\Packages\\(?<package>[^\\]+)\\') { $package = $Matches['package'] }
        $kind = 'OpenSavePidlMRU entry'
        if ($choice['IsNew']) { $kind = 'OpenSavePidlMRU entry, new file' }
        $ofChoice = @(
            @{ Kind = $kind; Record = $record; Set = [ordered]@{ Act = $choice['Act']; ItemInWords = $choice['InWords']; ItemPath = $choice['Path']; DialogOf = $of; Package = $package } }
            if ($null -ne $program) { @{ Kind = 'LastVisitedPidlMRU entry'; Record = $program; Set = [ordered]@{ Act = $choice['Act']; Program = $name } } }
        )
        foreach ($one in $ofChoice) {
            $from = $one['Record']
            if (-not $seen.Add(($choice['Act'], $from['OutputFile'], $from['Line']) -join "`n")) { continue }
            # Said once of an act.
            $caveat = [string]$caveatOf[$choice['Act']]
            $caveatOf[$choice['Act']] = ''
            $made = New-KeptRecord -Id $Add['Records'].Count -Kinds $one['Kind'] -Fields (New-RegistryListField -User $choice['User'] -Set $one['Set']) -Time $from['TimeUtc'] `
                -TimeText $from['TimeText'] -TimeField 'OpenedOn' -TimeLabel 'RECmd OpenedOn' -File $from['File'] -SourceKey ($one['Kind'] -replace ' .*\z', '') `
                -OutputFile $from['OutputFile'] -Line $from['Line'] -Caveat $caveat
            Add-OtherRecord -Record $made -Run $Run @Add
            $null = $Run.OpenedTaken.Add($from)
            $kept++
        }
    }
    foreach ($item in $items) {
        if ($item['IsFirst']) { continue }
        $kind = 'file'
        if ($item['IsFolder']) { $kind = 'folder' }
        $Run.FileLines.Add(@{ Text = $item['Path']; Kind = $kind; User = $item['User']; ListedBy = 'OpenSavePidlMRU'; Said = 'chosen in a program''s Open or Save dialog'; Latest = $null; Record = $item['Record'] })
    }
    Add-OpenedCount -Run $Run -Reason $RegistryListReasons['Program'] -Records $firstPrograms
    if ($items.Count + $programs.Count -eq 0) { return }
    Write-RunLogField 'Dialogs' (@(
            'files and folders chosen, values: {0}, of them dated by their key''s last write: {1}' -f (Format-Count $items.Count), (Format-Count $choices.Count)
            'records made of them and of the dialogs'' programs: {0}' -f (Format-Count $kept)
        ) -join "`n")
}

function Get-ExplorerEntry {
    # What the values of one state of a key hold (Get-RunBoxState's), the one its
    # last write dates first: @{ Line; Text } each. Of TypedPaths url1, url2 and
    # so on; of WordWheelQuery in the order of MRUListEx, with a term that it does
    # not name after the others. Nothing where the first is not there. Pure.
    param([string]$Fact, [hashtable]$State)
    $lineOf = @{}
    foreach ($line in $State['Lines']) { $lineOf[[string]$line['Values']['ValueName']] = $line }
    if ($Fact -ceq 'TypedPaths') {
        $order = @(for ($number = 1; $number -le $lineOf.Count; $number++) { 'url{0}' -f $number })
    } else {
        if (-not $lineOf.ContainsKey('MRUListEx')) { return }
        $order = @(Read-ListOrder -Text $lineOf['MRUListEx']['Values']['ValueData'])
        $lineOf.Remove('MRUListEx')
    }
    if ($order.Count -eq 0 -or -not $lineOf.ContainsKey($order[0])) { return }
    foreach ($name in @($order) + @($lineOf.Keys | Where-Object { $order -notcontains $_ } | Sort-Object)) {
        if (-not $lineOf.ContainsKey($name)) { continue }
        $text = [string]$lineOf[$name]['Values']['ValueData']
        $bytes = ConvertFrom-HexText $text
        if ($Fact -ceq 'WordWheelQuery' -and $null -ne $bytes) { $text = Read-ZeroEndedText -Bytes $bytes -Start 0 }
        @{ Line = $lineOf[$name]; Text = $text }
    }
}

function Add-ExplorerRecord {
    # Adds a record (New-KeptRecord) for each state of a key of -Fact, TypedPaths
    # or WordWheelQuery, at the key's last write, which dates the first entry
    # alone. Its Fields: -Named, that entry; -Before, the older ones, the last
    # used first; StartMenu, on Windows 7 the other place a term of
    # WordWheelQuery can have been entered in; New-RegistryListField's. A state
    # that a second copy of the user's hive holds too is one record. -Add: as
    # Add-DialogRecord's.
    param([hashtable]$Run, [hashtable]$Context, [hashtable]$Add, [string]$Fact, [string]$Named, [string]$Before)
    $lines = @(Get-RegistryListValue -Run $Run -Fact $Fact)
    if ($lines.Count -eq 0) { return }
    $seen = [System.Collections.Generic.HashSet[string]]::new([StringComparer]::Ordinal)
    $kept = 0
    foreach ($state in @(Get-RunBoxState -Lines $lines)) {
        $entries = @(Get-ExplorerEntry -Fact $Fact -State $state)
        if ($entries.Count -eq 0) { Add-OpenedCount -Run $Run -Reason ($RegistryListReasons['Undated'] -f $Fact) -Records $state['Own'].ToArray(); continue }
        $first = $state['Own'][0]
        $user = Get-OpenedUser -Context $Context -File $first['File']
        $texts = [string[]]@(foreach ($entry in $entries) { $entry['Text'] })
        if (-not $seen.Add((@($user['Folder'].ToUpperInvariant(), $first['Values']['KeyPath'], $first['TimeText']) + $texts) -join "`n")) {
            Add-OpenedCount -Run $Run -Reason ($RegistryListReasons['Repeated'] -f $Fact) -Records $state['Own'].ToArray()
            continue
        }
        $set = [ordered]@{ $Named = $texts[0]; $Before = [string[]]@($texts | Select-Object -Skip 1); StartMenu = '' }
        if ($Fact -ceq 'WordWheelQuery' -and [string]$Run.HostFacts['Release'] -match '\AWindows 7\b') { $set['StartMenu'] = 'the Start menu' }
        $cited = $entries[0]['Line']
        # Where the state's own reading has the line cited.
        $at = $cited
        if ($cited['OutputFile'] -cne $state['OutputFile']) { $at = $cited['AlsoAt'] }
        $made = New-KeptRecord -Id $Add['Records'].Count -Kinds ($Fact + ' key') -Fields (New-RegistryListField -User $user -Set $set) -Time $first['TimeUtc'] -TimeText $first['TimeText'] `
            -TimeField 'LastWriteTimestamp' -TimeLabel 'RECmd LastWriteTimestamp' -File $first['File'] -SourceKey $Fact -OutputFile $at['OutputFile'] -Line $at['Line']
        Add-OtherRecord -Record $made -Run $Run @Add
        $kept++
        # One of the state's own values is counted as the record, whichever reading it was first met in.
        $ofRecord = $cited
        if (-not $state['Own'].Contains($cited)) { $ofRecord = $first }
        $null = $Run.OpenedTaken.Add($ofRecord)
        Add-OpenedCount -Run $Run -Reason ($RegistryListReasons['Further'] -f $Fact) -Records $state['Own'].ToArray()
    }
    Write-RunLogField $Fact ('keys'' last writes that date an entry: {0}, of {1} values' -f (Format-Count $kept), (Format-Count $lines.Count))
}

function Add-RegistryListRecord {
    # Adds the records of the files chosen in a dialog, and the paths entered
    # and terms searched for in File Explorer to -Records and -RecordsByKind.
    # The other parameters: Add-OtherRecord's.
    param([hashtable]$Run, $Records, $RecordsByKind, $TimesNotRead, $TracesByKind)
    $facts = 'OpenSavePidlMRU', 'LastVisitedPidlMRU', 'TypedPaths', 'WordWheelQuery'
    if (@($Run.HiveRecords | Where-Object { $null -ne $_ -and $facts -ccontains $_['Values']['Category'] }).Count -eq 0) { return }
    $add = @{ Records = $Records; RecordsByKind = $RecordsByKind; TimesNotRead = $TimesNotRead; TracesByKind = $TracesByKind }
    $context = New-OpenedContext -Run $Run -RecordsByKind $RecordsByKind
    Add-DialogRecord -Run $Run -Context $context -Add $add
    Add-ExplorerRecord -Run $Run -Context $context -Add $add -Fact 'TypedPaths' -Named 'EnteredPath' -Before 'EnteredBefore'
    Add-ExplorerRecord -Run $Run -Context $context -Add $add -Fact 'WordWheelQuery' -Named 'SearchTerm' -Before 'SearchedBefore'
}
