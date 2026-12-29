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
    # header is line 1. 'cross-referenced' where the row only takes values from
    # it. Pure.
    param($Record, [bool]$CrossReferenced)
    $locator = [ordered]@{ file = $Record['OutputFile']; line = $Record['Line'] }
    if ($CrossReferenced) { $locator['cross-referenced'] = $true }
    return $locator
}

# Stage 3: 5-jsonlines

function New-PayloadSerializer {
    # What parses the text of a payload, one for a run: an object's members as
    # a Dictionary[string, object], an array as an object[] or an ArrayList.
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '',
        Justification = 'Makes an object in memory; changes nothing outside it.')]
    param()
    Add-Type -AssemblyName System.Web.Extensions
    return New-Object System.Web.Script.Serialization.JavaScriptSerializer
}
