# SPDX-License-Identifier: 0BSD
# Copyright (C) 2026 by outis
#
# Functions of noctuary, read by noctuary.ps1; not a script to run.

# Two items of one user and one folder are sent to the Recycle Bin in one go
# where the later is at most this many seconds after the one before it: our own
# rule. In one go, times at most 0.1 s apart have been seen, and none between
# that and 1 s.
$OneGoSeconds = 1

function Get-RecycledItemText {
    # An item's name for the Descriptor, and where it lay where that is not on
    # Windows' volume in the user's own profile: a letter alone does not tell
    # whether a volume or a share was behind it. Pure.
    param([hashtable]$Item)
    $name = $Item['Path'].Substring($Item['Path'].LastIndexOf('\') + 1)
    $place = $Item['Place']
    if ($place['Place'] -ceq 'another drive') { return '{0} on drive {1}' -f $name, $place['Letter'] }
    if ($place['Place'] -ceq 'profile of another user') { return '{0} in the profile of {1}' -f $name, $place['Name'] }
    return $name
}

function Get-RecycledFolder {
    # The folder an item was sent from, 'E:\' for the root of a drive. Pure.
    param([string]$Path)
    $folder = $Path.Substring(0, [Math]::Max(0, $Path.LastIndexOf('\')))
    if ($folder.EndsWith(':', [StringComparison]::Ordinal)) { return $folder + '\' }
    return $folder
}

function Get-RecycledItemLine {
    # An item as Details give it: its path as the $I file holds it, its size
    # (a folder's is that of all files below it, inferred) and its time where
    # that is not -GoTime, the first one's of its go. -KnownUtc: whether that
    # time is known to be UTC on the host's release. Pure.
    param([hashtable]$Item, [DateTime]$GoTime, [bool]$KnownUtc)
    $line = $Item['Path']
    $size = [string]$Item['Record']['Values']['FileSize']
    if ($size -eq '1') { $line += ' (1 byte)' } elseif ($size -ne '') { $line += ' ({0} bytes)' -f (Format-Count $size) }
    if ($Item['Time'] -ne $GoTime) { $line += ', sent ' + (ConvertTo-TimeText -Time $Item['Time'] -KnownUtc $KnownUtc) }
    return $line
}

function Add-RecycledItemRecord {
    # Adds a record (New-KeptRecord) for each item sent to the Recycle Bin, by
    # its $I file ($Run.OpenedItems), to -Records and -RecordsByKind. Those of
    # one user and one folder, each at most $OneGoSeconds after the one before,
    # were sent in one go and are one act: each has the time of the first, at
    # which their row stands, and its own in ItemLine. One that gives no time is
    # counted. What was read is in the run log. Fields:
    #   NameAndPlace   of an item sent alone, for the Descriptor
    #   ItemCount, Folder   of the first of several sent in one go, the same
    #   OriginalPath   the path alone, which case indicators are tested on
    #   ItemLine       what Details give of the item (Get-RecycledItemLine)
    #   SID            that names the $I file's folder; left out where not known
    #   Act            the same for the items of one go
    # The other parameters: Add-OtherRecord's.
    param([hashtable]$Run, $Records, $RecordsByKind, $TimesNotRead, $TracesByKind)
    $sent = @($Run.OpenedItems | Where-Object { $null -ne $_ -and $_['Kind'] -ceq 'Recycle Bin record' })
    if ($sent.Count -eq 0) { return }
    Add-OpenedCount -Run $Run -Reason 'a Recycle Bin record with no time' -Records @($sent | Where-Object { $null -eq $_['Time'] } | ForEach-Object { $_['Record'] })
    $dated = @($sent | Where-Object { $null -ne $_['Time'] })
    $places = @(for ($place = 0; $place -lt $dated.Count; $place++) { $place })
    $inOrder = @($places | Sort-Object -Property { $dated[$_]['Time'] }, { $_ } | ForEach-Object { $dated[$_] })
    $toGroup = @(foreach ($item in $inOrder) {
            # By the account's own SID: two profiles can have folders of one name. A loose file's Folder is its own path.
            $user = $item['User']
            if ($user['Sid'] -ne '') { $user = @{ Folder = $user['Sid'] } }
            @{ User = $user; Names = [string[]]@((Get-RecycledFolder -Path $item['Path']).ToUpperInvariant()); Time = $item['Time']; Leads = $false; Act = ''; Item = $item }
        })
    if ($toGroup.Count -gt 0) { Group-ActRecord -Run $Run -Items $toGroup -Seconds $OneGoSeconds }
    $goes = [System.Collections.Specialized.OrderedDictionary]::new([StringComparer]::Ordinal)
    foreach ($grouped in $toGroup) {
        if (-not $goes.Contains($grouped['Act'])) { $goes[$grouped['Act']] = [System.Collections.Generic.List[object]]::new() }
        $goes[$grouped['Act']].Add($grouped['Item'])
    }
    $isKnownUtc = $Run.UtcFields.Contains('Recycle Bin $I file|DeletedOn')
    foreach ($act in $goes.Keys) {
        $go = $goes[$act]
        $first = $go[0]
        foreach ($item in $go) {
            $fields = [System.Collections.Generic.Dictionary[string, object]]::new()
            if ($go.Count -eq 1) {
                $fields['NameAndPlace'] = Get-RecycledItemText -Item $item
            } elseif ([object]::ReferenceEquals($item, $first)) {
                $fields['ItemCount'] = Format-Count $go.Count
                $fields['Folder'] = Get-RecycledFolder -Path $item['Path']
            }
            $fields['OriginalPath'] = $item['Path']
            $fields['ItemLine'] = Get-RecycledItemLine -Item $item -GoTime $first['Time'] -KnownUtc $isKnownUtc
            if ($item['User']['Sid'] -ne '') { $fields['SID'] = $item['User']['Sid'] }
            $fields['Act'] = $act
            $read = $item['Record']
            $record = New-KeptRecord -Id $Records.Count -Kinds 'Recycle Bin $I file' -Fields $fields -Time $first['Time'] -TimeText $first['Record']['TimeText'] `
                -TimeField 'DeletedOn' -TimeLabel 'RBCmd DeletedOn' -File $read['File'] -OutputFile $read['OutputFile'] -Line $read['Line']
            Add-OtherRecord -Record $record -Run $Run -Records $Records -RecordsByKind $RecordsByKind -TimesNotRead $TimesNotRead -TracesByKind $TracesByKind
            $null = $Run.OpenedTaken.Add($read)
        }
    }
    $noun = 'items'
    if ($dated.Count -eq 1) { $noun = 'item' }
    Write-RunLogField 'Recycle Bin' ('{0} {1} sent, {2}' -f (Format-Count $dated.Count), $noun, (Format-RowCount $goes.Count))
}
