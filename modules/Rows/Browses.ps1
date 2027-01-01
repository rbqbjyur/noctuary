# SPDX-License-Identifier: 0BSD
# Copyright (C) 2026 by outis
#
# Functions of noctuary, read by noctuary.ps1; not a script to run.

# The records of the folders browsed, from the ShellBags of a user's two hives.
# An entry of UsrClass.dat gives the first opening of a place that lists no
# other (FirstInteracted) and, where it stands first in its list, when the
# place, one below it or the one it lies in was last opened or left
# (LastInteracted). An entry of NTUSER.DAT was opened no later than its
# FirstInteracted. What these times are of is inferred by the knowledge base.

# At most how far apart, in seconds, the times that one act writes to the entries
# on the way to its place lie (the knowledge base, inferred).
$BagActSeconds = 0.05
# The longest pause within a browse, in seconds: noctuary's own choice.
$BrowsePauseSeconds = 300
# At most how far apart, in seconds, two records of one folder have its created
# time: a file system can keep it to 2 s.
$FolderCreatedSeconds = 2
# The types that SBECmd gives a folder on a disk.
$FolderShellTypes = @('Directory', 'Users Files Folder')

function Get-UpgradeSpan {
    # When an upgrade put the running Windows over an older one, @{ Known; From;
    # To }: from the last write of the newest key SYSTEM\Setup\Source OS, which it
    # makes, to SOFTWARE's InstallDate. From is $null on a host never upgraded.
    # Known: whether the hives tell. Pure.
    param([object[]]$HiveRecords)
    $span = @{ Known = $false; From = $null; To = $null }
    $isSystemRead = $false
    foreach ($record in $HiveRecords) {
        $values = $record['Values']
        if ($values['Deleted'] -or $record['File']['Installation'] -ceq 'previous') { continue }
        if ($values['Category'] -ceq $HiveReadFact -and $values['HiveType'] -eq 'System') { $isSystemRead = $true }
        if ($values['Category'] -cne 'upgrade') { continue }
        if ($values['ValueName'] -eq 'InstallDate') {
            $seconds = 0L
            if ([long]::TryParse([string]$values['ValueData'], [ref]$seconds)) { $span['To'] = [DateTime]::new(1970, 1, 1, 0, 0, 0, [DateTimeKind]::Utc).AddSeconds($seconds) }
        } elseif ($null -ne $record['TimeUtc'] -and ($null -eq $span['From'] -or $record['TimeUtc'] -gt $span['From'])) { $span['From'] = $record['TimeUtc'] }
    }
    $span['Known'] = $isSystemRead -and $null -ne $span['To']
    return $span
}

function Get-BagEntry {
    # An item of class 'ShellBags entry' (Read-OpenedItem) with its times read:
    # @{ Item; Key; OfUserHive; Lists; First; Last; HasTime }. Key: its path, for
    # two to compare; OfUserHive: whether NTUSER.DAT holds it; Lists: how many
    # places it lists; First, Last: its times, $null for none and for one within
    # -Upgrade (Get-UpgradeSpan). Pure.
    param([hashtable]$Item, [hashtable]$Upgrade)
    $values = $Item['Record']['Values']
    $entry = @{ Item = $Item; Key = $Item['Names'][0]; OfUserHive = $Item['Record']['File']['InputPath'] -match 'NTUSER\.DAT\z'; Lists = $values['ChildBags']; HasTime = $false }
    foreach ($name in 'First', 'Last') {
        $time = ConvertFrom-ToolTimeText -Text ([string]$values[$name + 'Interacted'])
        if ($null -ne $time) { $entry['HasTime'] = $true }
        if ($null -ne $time -and $Upgrade['Known'] -and $null -ne $Upgrade['From'] -and $time -ge $Upgrade['From'] -and $time -le $Upgrade['To']) { $time = $null }
        $entry[$name] = $time
    }
    return $entry
}

function New-BagAct {
    # One act at an entry's place, as Group-ActRecord reads it: the places of one
    # drive, host, site, device or profile have one Key. Says: which of its
    # entry's times it is of, 'first', 'last' or 'at or before'. Pure.
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '',
        Justification = 'Makes a hashtable in memory; changes nothing outside it.')]
    param([hashtable]$Entry, [string]$Says, [DateTime]$Time)
    return @{ Entry = $Entry; Says = $Says; User = $Entry['Item']['User']; Names = [string[]]@($Entry['Item']['Place']['Key']); Time = $Time; Leads = $false; Act = '' }
}

function Get-PlaceOfAct {
    # Of last times of one moment, the deepest entry of each place (-DeepestOf, by
    # the place's Key), those that are no way: one on the Windows volume only where
    # it stands alone. Pure.
    param($DeepestOf)
    foreach ($act in $DeepestOf.Values) { if ($DeepestOf.Count -eq 1 -or $act['Entry']['Item']['Place']['Place'] -cne 'Windows volume') { $act } }
}

function Get-BagAct {
    # The acts (New-BagAct) that the entries of one user's UsrClass.dat show, each
    # place once a time. A last time at most $BagActSeconds from a first one is
    # the way to that place, which the act wrote too; of those left, as near to the
    # one before, the deepest is the place and the others its way. The way runs over
    # that place's own drive, host or site and over the Windows volume, where the
    # shell's own places are: an entry at any other place is an act beside it. Pure.
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseLiteralInitializerForHashtable', '',
        Justification = 'Keys are told apart by letter case: an ordinal comparer, which @{} has not.')]
    param([object[]]$Entries)
    $seen = [System.Collections.Generic.HashSet[string]]::new([StringComparer]::Ordinal)
    $acts = @(foreach ($entry in $Entries) {
            if ($null -ne $entry['First'] -and $seen.Add(('{0}|{1}' -f $entry['First'].Ticks, $entry['Key']))) { New-BagAct -Entry $entry -Says 'first' -Time $entry['First'] }
        })
    $acts
    # The first times by their place's Key, and all of them under ''.
    $firstsOf = [hashtable]::new([StringComparer]::Ordinal)
    foreach ($group in @($acts | Group-Object -Property { $_['Names'][0] })) { $firstsOf[$group.Name] = [long[]]@(foreach ($act in $group.Group) { $act['Time'].Ticks }) }
    $firstsOf[''] = [long[]]@(foreach ($act in $acts) { $act['Time'].Ticks })
    foreach ($firsts in $firstsOf.Values) { [Array]::Sort($firsts) }
    $last = @(foreach ($entry in $Entries) {
            if ($null -eq $entry['Last'] -or -not $seen.Add(('{0}|{1}' -f $entry['Last'].Ticks, $entry['Key']))) { continue }
            $place = $entry['Item']['Place']
            $firsts = $firstsOf['']
            if ($place['Place'] -cne 'Windows volume') { $firsts = $firstsOf[$place['Key']] }
            if ($null -eq $firsts) { $firsts = [long[]]@() }
            # Where it would stand among them: the nearest is there or just before.
            $ticks = $entry['Last'].Ticks
            $at = [Array]::BinarySearch($firsts, $ticks)
            if ($at -lt 0) { $at = -bnot $at }
            $apart = [long]::MaxValue
            foreach ($near in ($at - 1), $at) { if ($near -ge 0 -and $near -lt $firsts.Length) { $apart = [Math]::Min($apart, [Math]::Abs($firsts[$near] - $ticks)) } }
            if ($apart -gt $BagActSeconds * [TimeSpan]::TicksPerSecond) { New-BagAct -Entry $entry -Says 'last' -Time $entry['Last'] }
        })
    $deepestOf = [ordered]@{}
    $before = $null
    foreach ($act in @($last | Sort-Object -Property { $_['Time'] }, { $_['Entry']['Key'] }, { $_['Entry']['Item']['Record']['Line'] })) {
        if ($null -ne $before -and ($act['Time'] - $before).TotalSeconds -gt $BagActSeconds) { Get-PlaceOfAct -DeepestOf $deepestOf; $deepestOf = [ordered]@{} }
        $before = $act['Time']
        $of = $act['Names'][0]
        if (-not $deepestOf.Contains($of) -or $act['Entry']['Key'].Split('\').Length -gt $deepestOf[$of]['Entry']['Key'].Split('\').Length) { $deepestOf[$of] = $act }
    }
    Get-PlaceOfAct -DeepestOf $deepestOf
}

function Get-FolderVolume {
    # What a shortcut or a Jump List's entry of the same user says of the volume
    # or the share that a folder on a drive lies on, in words, '' where none has
    # the folder's path and its created time. -Named: those by Get-ActKey. Pure.
    param([hashtable]$Item, [hashtable]$Named)
    $created = ConvertFrom-ToolTimeText -Text ([string]$Item['Record']['Values']['CreatedOn'])
    if ($null -eq $created) { return '' }
    foreach ($other in $Named[(Get-ActKey -Item $Item)]) {
        if ($null -eq $other) { continue }
        $values = $other['Record']['Values']
        $made = ConvertFrom-ToolTimeText -Text ([string]$values['TargetCreated'] + [string]$values['TargetCreationDate'])
        if ($null -eq $made -or [Math]::Abs(($made - $created).TotalSeconds) -gt $FolderCreatedSeconds) { continue }
        $place = $other['Place']
        $said = @(
            if ($place['Share'] -ne '') { 'share ' + $place['Share'] }
            if ($place['DriveType'] -ne '') { $place['DriveType'] }
            if ($place['Label'] -ne '') { 'volume label ' + $place['Label'] }
            if ($place['Serial'] -ne '') { 'serial number ' + $place['Serial'] }
        )
        if ($said.Count -gt 0) { return $said -join ', ' }
    }
    return ''
}

function Get-BrowsePlace {
    # Where the folders of a browse lie, in words, where their paths do not say
    # it; '' where they do. -Acts: the browse's; -Named: Get-FolderVolume's. Pure.
    param([object[]]$Acts, [hashtable]$Named)
    $place = $Acts[0]['Entry']['Item']['Place']
    switch -CaseSensitive ($place['Place']) {
        'another drive' {
            $volumes = @(foreach ($act in $Acts) { Get-FolderVolume -Item $act['Entry']['Item'] -Named $Named }) | Where-Object { $_ -ne '' } | Select-Object -Unique
            if (@($volumes).Count -eq 0) { $volumes = 'which disk or share is not told' }
            return 'drive {0}, {1}' -f $place['Letter'], (@($volumes) -join '; ')
        }
        'share' { if ($place['OwnHost']) { return 'share of the examined host itself' } }
        'phone or camera' { return 'phone or camera ' + $place['Name'] }
        'profile of another user' { return 'profile of another user, ' + $place['Name'] }
        'not known' { return 'not known' }
    }
    return ''
}

function Get-BrowsedPath {
    # An act's path as a row shows it: an internet site's with what it is. Pure.
    param([hashtable]$Act)
    $item = $Act['Entry']['Item']
    switch -CaseSensitive ($item['Place']['Place']) {
        'FTP site' { return 'FTP site ' + $item['Path'] }
        'internet site' { return 'Internet site ' + $item['Path'] }
    }
    return $item['Path']
}

function Get-FolderInCommon {
    # The folder that several paths have in common, one of them where the others
    # lie below it, '' for none. Pure.
    param([string[]]$Paths)
    $common = $Paths[0].TrimEnd('\').Split('\')
    foreach ($path in $Paths) {
        $parts = $path.TrimEnd('\').Split('\')
        $length = 0
        while ($length -lt $common.Length -and $length -lt $parts.Length -and $common[$length] -eq $parts[$length]) { $length++ }
        if ($length -eq 0) { return '' }
        $common = $common[0..($length - 1)]
    }
    $folder = $common -join '\'
    if ($folder.EndsWith(':')) { $folder += '\' }
    return $folder
}

function Get-WayToFolder {
    # Every folder a path lies in, the nearest first. Pure.
    param([string]$Path)
    $way = $Path.TrimEnd('\')
    while (($cut = $way.LastIndexOf('\')) -gt 1) {
        $way = $way.Substring(0, $cut)
        if ($way.EndsWith(':')) { $way + '\' } else { $way }
    }
}

function Get-BrowseField {
    # The Fields that say what a browse was, for its first record: Add-BrowseRecord
    # has them. -Acts: the browse's, by time; -Named: Get-FolderVolume's. Pure.
    param([object[]]$Acts, [hashtable]$Named, [bool]$KnownUtc)
    $fields = @{}
    $first = $Acts[0]
    $values = $first['Entry']['Item']['Record']['Values']
    $keys = @($Acts | ForEach-Object { $_['Entry']['Key'] } | Select-Object -Unique)
    $end = $Acts[-1]['Time']
    if ($keys.Count -gt 1) {
        $fields['FolderCount'] = Format-Count $keys.Count
        $common = Get-FolderInCommon -Paths @($Acts | ForEach-Object { Get-BrowsedPath -Act $_ })
        if ($common -ne '') { $fields['InCommon'] = $common }
        if (($end - $first['Time']).TotalSeconds -ge 1) {
            $fields['Until'] = $end.ToString("yyyy-MM-dd'T'HH:mm:ss", [Globalization.CultureInfo]::InvariantCulture)
            if ($KnownUtc) { $fields['Until'] += 'Z' }
        }
    } else {
        # What the first act says is said of the place, whatever comes after it.
        $fields[@{ 'first' = 'FirstOpened'; 'last' = 'LastOpenedOrLeft'; 'at or before' = 'OpenedOrLeftBy' }[$first['Says']]] = Get-BrowsedPath -Act $first
        if ($FolderShellTypes -cnotcontains $values['ShellType']) { $fields['ShellType'] = [string]$values['ShellType'] }
        if ($first['Entry']['Item']['Place']['Letter'] -ne '' -and $values['MFTSequenceNumber'] -gt 0) {
            foreach ($name in 'MFTEntry', 'MFTSequenceNumber') { $fields[$name] = [string]$values[$name] }
        }
    }
    foreach ($act in $Acts) {
        # A folder's entry number with no sequence number is of no $MFT.
        $item = $act['Entry']['Item']
        if ($item['Place']['Letter'] -ne '' -and $item['Record']['Values']['MFTEntry'] -gt 0 -and -not $item['Record']['Values']['MFTSequenceNumber']) { $fields['FileSystem'] = 'not NTFS, such as FAT or exFAT' }
    }
    if ($Acts.Count -gt 1) {
        $noun = 'folders'
        if ($keys.Count -eq 1) { $noun = 'folder' }
        $fields['Browsed'] = '{0} to {1}, {2} {3}' -f (ConvertTo-TimeText -Time $first['Time'] -KnownUtc $KnownUtc), (ConvertTo-TimeText -Time $end -KnownUtc $KnownUtc), (Format-Count $keys.Count), $noun
        $fields['Folders'] = @(foreach ($act in $Acts) {
                $line = '{0}  {1}' -f (ConvertTo-TimeText -Time $act['Time'] -KnownUtc $KnownUtc), (Get-BrowsedPath -Act $act)
                if ($act['Says'] -ceq 'first') { $line += ' (first time)' }
                if ($act['Says'] -ceq 'at or before') { $line += ' (at or before)' }
                $line
            }) -join "`n"
    }
    $where = Get-BrowsePlace -Acts $Acts -Named $Named
    if ($where -ne '') { $fields['Where'] = $where }
    $user = $first['User']
    $hostPath = [string]$first['Entry']['Item']['Record']['File']['HostPath']
    if ($user['ProfilePath'] -ne '') { $fields['Profile'] = $user['ProfilePath'] }
    elseif ($hostPath -match '\A(?<profile>[A-Za-z]:\\Users\\[^\\]+)\\') { $fields['Profile'] = $Matches['profile'] }
    else { $fields['Profile'] = 'not known' }
    return $fields
}

function Add-BrowseRecord {
    # Adds the records of the folders browsed, by ShellBags ($Run.OpenedItems), to
    # -Records and -RecordsByKind: one for each act at a place, those of one user
    # at one drive, host, site, device or profile with no pause over
    # $BrowsePauseSeconds between two of one browse. All of a browse have its
    # start as their time and its span as their period, so that it is on the
    # timeline as one and lists no time twice: an act's own is in Folders. Fields
    # of each:
    #   Path, Way    the place, and the folders it lies in, each a value alone
    #   PlaceKind    where it lies (New-OpenedPlace's Place)
    #   SID, UserFolder   as of a Run box key (Add-RunBoxRecord)
    #   Act          the same for the records of a browse
    # and of a browse's first, as far as they are known:
    #   FolderCount, InCommon, Until   of several places: their number, the folder
    #                they have in common, the last time to the second
    #   FirstOpened, LastOpenedOrLeft, OpenedOrLeftBy   of one place its path, in
    #                the one its first time is of
    #   ShellType, MFTEntry, MFTSequenceNumber   of one place: what it is, where
    #                it is no folder, and its record in the volume's $MFT
    #   FileSystem   that a folder's item is of a volume other than NTFS (the
    #                knowledge base, inferred)
    #   Browsed      of several acts: the first and the last time, and the number
    #   Folders      each act's time and path, a line each
    #   Where        the place in words, where the paths do not say it
    #   Profile      the user's; that it is not known, of a loose hive
    # An entry that no record is made of is counted, by why (Add-OpenedCount).
    # What was read is in the run log. The other parameters: Add-OtherRecord's.
    param([hashtable]$Run, $Records, $RecordsByKind, $TimesNotRead, $TracesByKind)
    $items = @($Run.OpenedItems | Where-Object { $_['Class'] -ceq 'ShellBags entry' })
    if ($items.Count -eq 0) { return }
    $upgrade = Get-UpgradeSpan -HiveRecords @($Run.HiveRecords | Where-Object { $null -ne $_ })
    $entries = @(foreach ($item in $items) { Get-BagEntry -Item $item -Upgrade $upgrade })
    $inUserClasses = [System.Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
    foreach ($entry in $entries) { if (-not $entry['OfUserHive']) { $null = $inUserClasses.Add($entry['Item']['User']['Folder'] + "`n" + $entry['Key']) } }

    $byWhy = @{}
    $ofUsers = [ordered]@{}
    $inUserHives = [System.Collections.Generic.HashSet[string]]::new([StringComparer]::Ordinal)
    $acts = @(foreach ($entry in $entries) {
            $user = $entry['Item']['User']['Folder']
            $why = ''
            if ($entry['OfUserHive']) {
                if ($inUserClasses.Contains($user + "`n" + $entry['Key'])) { $why = 'a ShellBags line of NTUSER.DAT also in UsrClass.dat' }
                elseif ($entry['Lists'] -gt 0) { $why = 'a ShellBags line of NTUSER.DAT that lists others' }
            }
            if ($why -eq '' -and -not $entry['HasTime']) { $why = 'a place with no time' }
            if ($why -eq '' -and $null -eq $entry['First'] -and $null -eq $entry['Last']) { $why = 'a ShellBags time of an upgrade of Windows' }
            if ($why -ne '') { $byWhy[$why] = @($byWhy[$why]) + $entry; continue }
            if ($entry['OfUserHive']) {
                # Each time once, whatever number of readings has it.
                if ($null -ne $entry['First'] -and $inUserHives.Add(('{0}|{1}|{2}' -f $user, $entry['First'].Ticks, $entry['Key']))) { New-BagAct -Entry $entry -Says 'at or before' -Time $entry['First'] }
                continue
            }
            if (-not $ofUsers.Contains($user)) { $ofUsers[$user] = [System.Collections.Generic.List[object]]::new() }
            $ofUsers[$user].Add($entry)
        })
    foreach ($ofUser in $ofUsers.Values) { $acts += @(Get-BagAct -Entries $ofUser.ToArray()) }
    Group-ActRecord -Run $Run -Items $acts -Seconds $BrowsePauseSeconds

    # Windows PowerShell's hashtables compare without letter case, as paths do.
    $named = @{}
    foreach ($item in $Run.OpenedItems) {
        if ($item['Kind'] -ceq 'ShellBags entry') { continue }
        foreach ($key in (Get-ActKey -Item $item)) {
            if (-not $named.ContainsKey($key)) { $named[$key] = [System.Collections.Generic.List[object]]::new() }
            $named[$key].Add($item)
        }
    }
    $knownUtc = $Run.UtcFields.Contains('ShellBags act|ActTime')
    $browses = [ordered]@{}
    foreach ($act in $acts) {
        if (-not $browses.Contains($act['Act'])) { $browses[$act['Act']] = [System.Collections.Generic.List[object]]::new() }
        $browses[$act['Act']].Add($act)
    }
    foreach ($browse in $browses.Values) {
        # Of two at one time the shorter path first; the line tells two of one path apart.
        $ofBrowse = @($browse | Sort-Object -Property { $_['Time'] }, { $_['Entry']['Key'] }, { $_['Says'] }, { $_['Entry']['Item']['Record']['Line'] })
        $start = $ofBrowse[0]['Time']
        $label = @{ 'first' = 'SBECmd FirstInteracted'; 'last' = 'SBECmd LastInteracted'; 'at or before' = 'SBECmd FirstInteracted' }[$ofBrowse[0]['Says']]
        $said = Get-BrowseField -Acts $ofBrowse -Named $named -KnownUtc $knownUtc
        foreach ($act in $ofBrowse) {
            $item = $act['Entry']['Item']
            $fields = [System.Collections.Generic.Dictionary[string, object]]::new()
            foreach ($name in $said.Keys) { $fields[$name] = $said[$name] }
            $said = @{}
            $fields['Path'] = $item['Path']
            $way = [string[]]@(Get-WayToFolder -Path $item['Path'])
            if ($way.Length -gt 0) { $fields['Way'] = $way }
            $fields['PlaceKind'] = $item['Place']['Place']
            if ($item['User']['Sid'].Length -gt 0) { $fields['SID'] = $item['User']['Sid'] }
            $fields['UserFolder'] = $item['User']['Folder']
            $fields['Act'] = $act['Act']
            $line = $item['Record']
            $record = New-KeptRecord -Id $Records.Count -Kinds 'ShellBags act' -Fields $fields -Time $start -TimeText (ConvertTo-TimeText -Time $start -KnownUtc $knownUtc) `
                -TimeField 'ActTime' -TimeLabel $label -File $line['File'] -SourceKey 'ShellBags' -OutputFile $line['OutputFile'] -Line $line['Line']
            $record['PeriodStart'] = $start
            $record['PeriodEnd'] = $ofBrowse[-1]['Time']
            $record['PeriodKnownUtc'] = $knownUtc
            Add-OtherRecord -Record $record -Run $Run -Records $Records -RecordsByKind $RecordsByKind -TimesNotRead $TimesNotRead -TracesByKind $TracesByKind
            $null = $Run.OpenedTaken.Add($line)
        }
    }

    foreach ($why in $byWhy.Keys) { Add-OpenedCount -Run $Run -Reason $why -Records @($byWhy[$why] | Where-Object { $null -ne $_ } | ForEach-Object { $_['Item']['Record'] }) }
    $timesOfActs = [System.Collections.Generic.HashSet[string]]::new([StringComparer]::Ordinal)
    foreach ($act in $acts) { $null = $timesOfActs.Add(('{0}|{1}' -f $act['Time'].Ticks, $act['Entry']['Key'])) }
    foreach ($entry in $entries) {
        $why = 'a ShellBags entry of the way to a place'
        foreach ($time in $entry['First'], $entry['Last']) {
            if ($null -ne $time -and $timesOfActs.Contains(('{0}|{1}' -f $time.Ticks, $entry['Key']))) { $why = 'a further reading of a changed ShellBags entry' }
        }
        Add-OpenedCount -Run $Run -Reason $why -Records @($entry['Item']['Record'])
    }
    if ($acts.Count -gt 0 -and -not $upgrade['Known']) {
        $Run.Warnings += ConvertTo-WarningEntry -Item 'folders browsed: an upgrade of Windows not told' -Value ('the input lacks when Windows was installed, or its SYSTEM hive; ' +
            'an upgrade writes times of its own to ShellBags, so rows of folders browsed can be the upgrade''s')
    }
    Write-RunLogField 'Folders browsed' ('{0}, of {1} acts by {2} ShellBags entries' -f (Format-Count $browses.Count), (Format-Count $acts.Count), (Format-Count $entries.Count))
}
