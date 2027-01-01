# SPDX-License-Identifier: 0BSD
# Copyright (C) 2026 by outis
#
# Functions of noctuary, read by noctuary.ps1; not a script to run.

# The pages of Settings, Control Panel items, web and app addresses opened: the
# Recent shortcuts and the entries of automatic Jump Lists whose item is one
# (Read-OpenedItem). Such a record shows that Windows was asked to open it, never
# that something was changed there, nor that a web page was reached. What is said
# of them here is the knowledge base's, inferred.

# What an address is, as the names of its records' kinds have it, the first row
# whose Form fits: the last is of any other. The address that hands a snip back
# to its app is told, since the snip's own row takes it in.
$AddressForms = @(
    @{ Of = 'Settings page'; Form = '\Ams-settings:' }
    @{ Of = 'web address'; Form = '\A(?:https?|microsoft-edge):' }
    @{ Of = 'snip handed back'; Form = '\Ams-screensketch://edit/\?(?:.*&)?source=screenclip(?:&|\z)' }
    @{ Of = 'app address'; Form = '' }
)

# The address that takes a snip, and at most how long before the one that hands
# it back.
$SnipForm = '\Ams-screenclip:'
$SnipSeconds = 15

# The addresses that most likely nobody asked for: Edge's first page in a new
# profile, and one that hands a snip back whose snip is not among the records.
$EdgeFirstPage = '\Amicrosoft-edge:https?://www\.msn\.com/spartan/dhpwinfre'
$EdgeFirstPageCaveat = 'account: most likely nobody asked for it: Edge opens this page itself in a new profile'
$SnipAloneCaveat = 'account: most likely nobody asked for it: Windows hands a snip back to its app by this address'

$FirstOpeningCaveat = 'record: a shortcut goes by its name alone, so the first opening can have been of another item of that name'

function Get-AddressForm {
    # What an address or a Control Panel item (Read-OpenedItem's) is, by
    # $AddressForms' Of. Pure.
    param([hashtable]$Item)
    if ($Item['Class'] -ceq 'Control Panel item') { return $Item['Class'] }
    foreach ($row in $AddressForms) { if ($Item['Path'] -match $row['Form']) { return $row['Of'] } }
}

function Get-StartSearch {
    # The words of a Bing search that was most likely typed in Start, by the
    # address Edge was opened with: the page's own, or one that holds it as its
    # url. '' for any other address. Pure.
    param([string]$Address)
    if ($Address -notmatch '\Amicrosoft-edge:(?<page>.+)\z') { return '' }
    $page = $Matches['page']
    if ($page -match '\A\?(?:.*&)?url=(?<url>[^&]+)') { $page = [Uri]::UnescapeDataString($Matches['url']) }
    if ($page -notmatch '\Ahttps?://www\.bing\.com/search\?(?<query>.+)\z') { return '' }
    $values = @{}
    foreach ($part in $Matches['query'].Split('&')) { $name, $value = $part.Split([char[]]'=', 2); $values[$name] = $value }
    if ($values['form'] -cne 'WNSGPH') { return '' }
    return [Uri]::UnescapeDataString(([string]$values['q']).Replace('+', ' '))
}

function Join-SnipAct {
    # Gives the openings of an act that hands a snip back the Act of the snip: of
    # the same user's the nearest before it. Of a shortcut's two openings the first
    # is its handing back, never both. -Items: New-AddressOpening's.
    param([object[]]$Items)
    $snips = @($Items | Where-Object { $_['Path'] -match $SnipForm })
    $snipOf = @{}
    foreach ($item in $Items) {
        if ($snips.Count -eq 0 -or (Get-AddressForm -Item $item) -cne 'snip handed back') { continue }
        $least = $SnipSeconds
        foreach ($snip in $snips) {
            $after = ($item['Time'] - $snip['Time']).TotalSeconds
            if ($snip['User']['Folder'] -eq $item['User']['Folder'] -and $after -ge 0 -and $after -le $least) { $snipOf[$item['Act']] = $snip['Act']; $least = $after }
        }
    }
    foreach ($item in $Items) {
        if ($item['IsFirst'] -and $snipOf.ContainsKey($item['Act']) -and $snipOf[$item['Act']] -ceq $snipOf[$item['ActOfLast']]) { $snipOf.Remove($item['ActOfLast']) }
    }
    foreach ($item in $Items) { if ($snipOf.ContainsKey($item['Act'])) { $item['Act'] = $snipOf[$item['Act']] } }
}

function New-AddressOpening {
    # One opening of a dated item (Read-OpenedItem's), with the item's own keys:
    # its last, or -First, a shortcut's first at the time its file was created. A
    # first one is of one act with an entry at most $OneActSeconds from it that
    # names the same (-EntriesByKey: Get-ActKey's to a List of them), else of one
    # of its own.
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '',
        Justification = 'Makes a hashtable in memory; changes nothing outside it.')]
    param([hashtable]$Run, [hashtable]$Item, [switch]$First, [hashtable]$EntriesByKey)
    $opening = $Item.Clone()
    $opening['IsFirst'] = [bool]$First
    if (-not $First) { return $opening }
    $opening['Time'] = $Item['Record']['File']['HostTimes']['Created']
    $opening['ActOfLast'] = $Item['Act']
    $opening['Act'] = Find-ActBeside -Item $opening -ByKey $EntriesByKey -Seconds $OneActSeconds
    # An entry between the two times is the last one's: they are never one act.
    if ($opening['Act'] -cin '', $Item['Act']) { $Run.LastAct++; $opening['Act'] = 'act {0}' -f $Run.LastAct }
    return $opening
}

function New-AddressField {
    # The Fields of a record of an address or a Control Panel item:
    #   Address           the address, or the item's whole place
    #   Item              a Control Panel item's name, without its category
    #   AppId, InteractionCount   of a list's entry, as JLECmd has them; a count
    #                     of 0 is left out
    #   SearchedFor       Get-StartSearch's
    #   RecentDocs        the values of RecentDocs that are of the shortcut
    #                     (Add-RecentDocsValue), of its last opening
    #   SID               the user's whose profile holds it; left out where not known
    #   UserFolder        what tells one user's records from another's
    #   Act               what the records of one act have in common
    # Pure.
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '',
        Justification = 'Makes a dictionary in memory; changes nothing outside it.')]
    param([hashtable]$Item)
    $values = $Item['Record']['Values']
    $fields = [System.Collections.Generic.Dictionary[string, object]]::new()
    $fields['Address'] = $Item['Path']
    if ($Item['Class'] -ceq 'Control Panel item') { $fields['Item'] = $Item['Path'] -replace '\AControlPanelHome\\[^\\]+\\', '' }
    if ($Item['Kind'] -ceq 'automatic list entry') {
        $fields['AppId'] = [string]$values['AppId']
        if ($values['InteractionCount'] -gt 0) { $fields['InteractionCount'] = [string]$values['InteractionCount'] }
    }
    $words = Get-StartSearch -Address $Item['Path']
    if ($words -ne '') { $fields['SearchedFor'] = $words }
    if (-not $Item['IsFirst'] -and [string]$Item['RecentDocs'] -ne '') { $fields['RecentDocs'] = $Item['RecentDocs'] }
    if ($Item['User']['Sid'] -ne '') { $fields['SID'] = $Item['User']['Sid'] }
    $fields['UserFolder'] = $Item['User']['Folder']
    $fields['Act'] = $Item['Act']
    return $fields
}

function Add-OpenedAddressRecord {
    # Adds a record (New-KeptRecord) for each address and Control Panel item of
    # a Recent shortcut or an automatic list's entry ($Run.OpenedItems) to
    # -Records and -RecordsByKind; for a shortcut made over a second before it
    # was last modified, one of the first opening too. The others are counted
    # (Add-OpenedCount), a shortcut whose own times are not known as a line of
    # the files output. The other parameters: Add-OtherRecord's.
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseLiteralInitializerForHashtable', '',
        Justification = 'Keys are told apart by letter case: an ordinal comparer, which @{} has not.')]
    param([hashtable]$Run, $Records, $RecordsByKind, $TimesNotRead, $TracesByKind)
    $add = @{ Run = $Run; Records = $Records; RecordsByKind = $RecordsByKind; TimesNotRead = $TimesNotRead; TracesByKind = $TracesByKind }
    $dated = [System.Collections.Generic.List[object]]::new()
    foreach ($item in $Run.OpenedItems) {
        $record = $item['Record']
        if ($item['Kind'] -cnotin 'Recent shortcut', 'loose shortcut', 'automatic list entry') { continue }
        if ($item['Class'] -ceq 'address of 16 hexadecimal digits') { Add-OpenedCount -Run $Run -Reason 'an address with no name (16 hexadecimal digits)' -Records $record; continue }
        if ($item['Class'] -cnotin 'address', 'Control Panel item') { continue }
        if ($null -ne $item['Time']) { $dated.Add($item); continue }
        if ($record['Tool'] -ceq 'JLECmd') { Add-OpenedCount -Run $Run -Reason 'a Jump List entry with no time' -Records $record; continue }
        $Run.FileLines.Add(@{ Text = $item['Path']; Kind = 'address'; User = $item['User']; ListedBy = $item['Kind']; Said = 'opened'; Latest = $null; Record = $record })
        Add-OpenedCount -Run $Run -Reason 'with no time of its own, for the files output: a line there, unless a row names the item' -Records $record
    }
    if ($dated.Count -eq 0) { return }
    $entriesByKey = [hashtable]::new([StringComparer]::Ordinal)
    foreach ($item in $dated) {
        if ($item['Kind'] -cne 'automatic list entry') { continue }
        foreach ($key in (Get-ActKey -Item $item)) {
            if (-not $entriesByKey.ContainsKey($key)) { $entriesByKey[$key] = [System.Collections.Generic.List[object]]::new() }
            $entriesByKey[$key].Add($item)
        }
    }
    $twice = 0
    $openings = @(foreach ($item in $dated) {
            $null = $Run.OpenedTaken.Add($item['Record'])
            $item['IsTwice'] = $false
            if ($item['Kind'] -cne 'automatic list entry') {
                $created = $item['Record']['File']['HostTimes']['Created']
                $item['IsTwice'] = $null -ne $created -and ($item['Time'] - $created).TotalSeconds -gt $OneActSeconds
            }
            New-AddressOpening -Run $Run -Item $item
            if ($item['IsTwice']) { $twice++; New-AddressOpening -Run $Run -Item $item -First -EntriesByKey $entriesByKey }
        })
    Join-SnipAct -Items $openings
    $snipActs = @(foreach ($opening in $openings) { if ($opening['Path'] -match $SnipForm) { $opening['Act'] } })
    foreach ($opening in $openings) {
        $record = $opening['Record']
        $of = Get-AddressForm -Item $opening
        $caveats = @(
            if ($opening['Path'] -match $EdgeFirstPage) { $EdgeFirstPageCaveat }
            if ($of -ceq 'snip handed back' -and $snipActs -cnotcontains $opening['Act']) { $SnipAloneCaveat }
        )
        $keep = @{ File = $record['File']; OutputFile = $record['OutputFile']; Line = $record['Line']; Unasked = $caveats.Count -gt 0 }
        $fields = New-AddressField -Item $opening
        if ($record['Tool'] -ceq 'JLECmd') {
            $kept = New-KeptRecord @keep -Id $Records.Count -Kinds ('Jump List entry, ' + $of) -Fields $fields -Time $opening['Time'] `
                -TimeText $record['TimeText'] -TimeField 'LastModified' -TimeLabel 'JLECmd LastModified' -Caveat ($caveats -join '; ')
            Add-OtherRecord -Record $kept @add
            continue
        }
        $kind = 'Recent shortcut, ' + $of
        $timeField = 'Modified'
        if ($opening['IsFirst']) {
            $kind = 'Recent shortcut, first time, ' + $of
            $timeField = 'Created'
            $caveats += $FirstOpeningCaveat
        }
        $times = $record['File']['HostTimes']
        $knownUtc = $Run.UtcFields.Contains($kind + '|' + $timeField)
        if ($opening['IsTwice']) {
            $fields['FirstOpened'] = ConvertTo-TimeText -Time $times['Created'] -KnownUtc $knownUtc
            $fields['LastOpened'] = ConvertTo-TimeText -Time $times['Modified'] -KnownUtc $knownUtc
        }
        $kept = New-KeptRecord @keep -Id $Records.Count -Kinds $kind -Fields $fields -Time $opening['Time'] -TimeText (ConvertTo-TimeText -Time $opening['Time'] -KnownUtc $knownUtc) `
            -TimeField $timeField -TimeLabel ('{0}, the file''s {1} time' -f $times['From'], $timeField.ToLowerInvariant()) -Caveat ($caveats -join '; ')
        Add-OtherRecord -Record $kept @add
    }
    Write-RunLogField 'Addresses' ('records of addresses and Control Panel items: {0}; shortcuts with a first opening of their own: {1}' -f (Format-Count $dated.Count), (Format-Count $twice))
}
