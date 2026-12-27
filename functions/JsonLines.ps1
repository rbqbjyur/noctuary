# SPDX-License-Identifier: 0BSD
# Copyright (C) 2026 by outis
#
# Functions of noctuary, read by noctuary.ps1; not a script to run.

# Stage 3: 5-csv/one-walk

function ConvertTo-JsonText {
    # A string, a boolean, a whole number, or an array or an ordered
    # dictionary of these and of each other, as JSON text with no space in
    # it; a dictionary's value can be $null too; anything else throws. Pure.
    param($Value)
    $jsonText = $CompiledHelperTypes['JsonText']
    if ($null -eq $jsonText) { $jsonText = Get-CompiledHelperType -Name 'JsonText' }
    return $jsonText::Of($Value)
}

function ConvertTo-CellObject {
    # A row as JSON Lines holds it: -Columns in their order, each with -Exact's
    # value of that name, else its cell's text; then -Exact's other keys, in
    # its order. -Exact $null: the cells alone. Pure.
    param([string[]]$Columns, [string[]]$Cells, [System.Collections.Specialized.OrderedDictionary]$Exact)
    $object = [System.Collections.Specialized.OrderedDictionary]::new([System.StringComparer]::Ordinal)
    for ($i = 0; $i -lt $Columns.Length; $i++) {
        $column = $Columns[$i]
        if ($null -ne $Exact -and $Exact.Contains($column)) { $object[$column] = $Exact[$column] } else { $object[$column] = $Cells[$i] }
    }
    if ($null -ne $Exact) {
        foreach ($key in $Exact.Keys) { if (-not $object.Contains($key)) { $object[$key] = $Exact[$key] } }
    }
    return $object
}

function Get-RecordLocator {
    # Where a record stands in the tool output, for Records: its file, from
    # the run folder, and its line, from 1, of JSON Lines as of a CSV, whose
    # header is line 1. 'taken in' where it stood on a row that folded into this
    # one, else 'cross-referenced' where the row only takes values from it. Pure.
    param($Record, [bool]$CrossReferenced, [bool]$TakenIn = $false)
    $locator = [ordered]@{ file = $Record['OutputFile']; line = $Record['Line'] }
    if ($TakenIn) { $locator['taken in'] = $true } elseif ($CrossReferenced) { $locator['cross-referenced'] = $true }
    return $locator
}

# Stage 3: 5-jsonlines

function Get-RowSourceEntry {
    # The entries the Source cell joins, apart, in its order: -Source as it
    # stands where it holds no separator, else asked of Get-RowSource record by
    # record, and place by place of one that several files hold (HeldAt), since
    # a file's path may hold one too. Pure.
    param([hashtable]$Row, [string]$Source, $FileNames)
    if (-not $Source.Contains('; ')) { return ,[string[]]@($Source) }
    $entries = [System.Collections.Generic.List[string]]::new()
    foreach ($record in @($Row['Records']; foreach ($reference in $Row['CrossReferences']) { $reference['Record'] })) {
        $places = $record
        if ($null -ne $record['HeldAt']) { $places = $record['HeldAt'] }
        foreach ($place in $places) {
            $entry = Get-RowSource -Row @{ Records = @($place); CrossReferences = $NoObjects } -FileNames $FileNames
            if (-not $entries.Contains($entry)) { $entries.Add($entry) }
        }
    }
    return ,$entries.ToArray()
}

function Get-RowExact {
    # What JSON Lines holds of a row otherwise than the CSV's cell (ADR 0011):
    # by column, the exact value, no control picture in it, several values as
    # an array, of one or none too; then 'Indicators not tested', on a row
    # that has one alone, its set's titles being in the overview; then
    # 'Attempts', on a row of several alone, or 'Refused before', on a logon
    # that got in directly after refused ones alone; then Records, each place
    # in the tool output once, the row's own first, and of a record that
    # several files hold (HeldAt) every one of its places.
    # -Details: Get-RowDetail's list, given in the cell's order
    # (Format-DetailsCell), a long value's entry with its file and its length
    # (Move-LongValue); -Source: Get-RowSourceEntry's. Pure.
    param([hashtable]$Row, [string]$Descriptor, $Details, [string[]]$Source, $HostFacts)
    # The sides, as Get-TimelineCell writes them.
    $name = $HostFacts['Name']
    if ($Row['ExaminedSide'] -ceq '') {
        if ($null -eq $name) { $name = 'not determined (' + $HostFacts['NameReason'] + ')' }
        $sides = [string[]]@($name)
    } else {
        if ($null -eq $name) { $name = '?' }
        if ($Row['ExaminedSide'] -ceq 'source') { $sides = [string[]]@($name, $Row['OtherSide']) }
        else { $sides = [string[]]@($Row['OtherSide'], $name) }
    }

    $ordered = [System.Collections.Generic.List[object]]::new()
    $short = [System.Collections.Generic.List[object]]::new() # under five lines
    $long = [System.Collections.Generic.List[object]]::new()
    foreach ($detail in $Details) {
        $value = $detail['Value']
        $entry = [ordered]@{ label = $detail['Label']; value = $value; record = $detail['RecordKind']; field = $detail['Field'] }
        if ($detail.ContainsKey('File')) { $entry['file'] = $detail['File']; $entry['length'] = $detail['Length'] }
        if (-not $value.Contains("`n")) { $ordered.Add($entry); continue }
        # The line breaks that end a value add no line.
        $lineCount = ($value -creplace '(\r?\n)+\z', '').Split("`n").Length
        if ($lineCount -eq 1) { $ordered.Add($entry) }
        elseif ($lineCount -lt 5) { $short.Add($entry) }
        else { $long.Add($entry) }
    }
    $ordered.AddRange($short)
    $ordered.AddRange($long)

    $indicators = [System.Collections.Generic.List[string]]::new() # a title once, as in the cell
    foreach ($found in $Row['Matches']) { if (-not $indicators.Contains($found['Name'])) { $indicators.Add($found['Name']) } }

    $exact = [ordered]@{
        'Host' = $sides; 'Account' = $Row['Accounts']; 'Tactics' = $Row['Tactics']; 'Descriptor' = $Descriptor; 'Details' = $ordered
        'Techniques' = $Row['Techniques']; 'Indicator match' = $indicators; 'Caveats' = $Row['Caveats']; 'Source' = $Source
    }
    if ($Row['Untested'].Count -gt 0) {
        $exact['Indicators not tested'] = [object[]]@(foreach ($untested in $Row['Untested']) {
                [ordered]@{ record = $untested['RecordKind']; field = $untested['Field']; count = $untested['Count']; set = $untested['Set'] }
            })
    }
    if ($null -ne $Row['Attempts']) {
        $last = $Row['Attempts']['Last']
        $exact['Attempts'] = [ordered]@{
            count = $Row['Attempts']['Count']; first = ConvertTo-TimeText -Time $Row['Time'] -KnownUtc $Row['TimeKnownUtc']
            last = ConvertTo-TimeText -Time $last['Time'] -KnownUtc $last['KnownUtc']
        }
    }
    $before = $Row['RefusedBefore']
    if ($null -ne $before) {
        $exact['Refused before'] = [ordered]@{
            count = $before['Count']; first = ConvertTo-TimeText -Time $before['First']['Time'] -KnownUtc $before['First']['KnownUtc']
            last = ConvertTo-TimeText -Time $before['Last']['Time'] -KnownUtc $before['Last']['KnownUtc']
        }
    }
    $places = [System.Collections.Generic.HashSet[string]]::new()
    $locators = [System.Collections.Generic.List[object]]::new()
    foreach ($record in $Row['Records']) {
        $heldAt = $record
        if ($null -ne $record['HeldAt']) { $heldAt = $record['HeldAt'] }
        foreach ($place in $heldAt) {
            if ($places.Add([string]$place['Line'] + ' ' + $place['OutputFile'])) { $locators.Add((Get-RecordLocator -Record $place -CrossReferenced $false)) }
        }
    }
    foreach ($reference in $Row['CrossReferences']) {
        $heldAt = $reference['Record']
        if ($null -ne $heldAt['HeldAt']) { $heldAt = $heldAt['HeldAt'] }
        foreach ($place in $heldAt) {
            if ($places.Add([string]$place['Line'] + ' ' + $place['OutputFile'])) { $locators.Add((Get-RecordLocator -Record $place -CrossReferenced $true -TakenIn ([bool]$reference['TakenIn']))) }
        }
    }
    $exact['Records'] = $locators
    return $exact
}
