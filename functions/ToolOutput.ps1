# SPDX-License-Identifier: 0BSD
# Copyright (C) 2026 by outis
#
# Functions of noctuary, read by noctuary.ps1; not a script to run.

# Change 1-tool-output: one line of a tool's JSON read against the form
# tested ($ToolOutputKeys), and the two records the readers hand on: what was
# read of each file (New-ToolOutput), and each record kept (New-ToolRecord).

function Get-ToolOutputForm {
    # The keys tested of one tool's lines, by name, letter case included. Pure.
    param([string]$Tool, [object[]]$Keys)
    $form = New-Object 'System.Collections.Generic.Dictionary[string,object]' -ArgumentList ([System.StringComparer]::Ordinal)
    foreach ($key in $Keys) { if ($key['Tool'] -eq $Tool) { $form.Add($key['Key'], $key) } }
    if ($form.Count -eq 0) { throw ('no output form is known for {0}' -f $Tool) }
    return $form
}

function ConvertFrom-ToolOutputLine {
    # One line of a tool's JSON as @{ Values; Problem }: its keys to their
    # values, or $null and why the line is not of the form tested. A problem
    # names a key, never a value: a value is evidence. Pure.
    param([string]$Line, [System.Collections.Generic.Dictionary[string, object]]$Form)
    try {
        $parsed = ConvertFrom-Json -InputObject $Line -ErrorAction Stop
    } catch {
        return @{ Values = $null; Problem = 'not a line of JSON' }
    }
    if ($parsed -isnot [System.Management.Automation.PSCustomObject]) { return @{ Values = $null; Problem = 'not a JSON object' } }
    $values = @{}
    foreach ($property in $parsed.PSObject.Properties) {
        if (-not $Form.ContainsKey($property.Name)) {
            return @{ Values = $null; Problem = ('a key of no tested form: ''{0}''' -f $property.Name) }
        }
        $type = $Form[$property.Name]['Type']
        if (-not (Test-ToolOutputValue -Value $property.Value -Type $type)) {
            return @{ Values = $null; Problem = ('the key {0} is not {1}' -f $property.Name, $type) }
        }
        $values[$property.Name] = $property.Value
    }
    foreach ($key in $Form.Values) {
        if ($key['Always'] -and -not $values.ContainsKey($key['Key'])) {
            return @{ Values = $null; Problem = ('the key {0} is missing' -f $key['Key']) }
        }
    }
    return @{ Values = $values; Problem = $null }
}

function Test-ToolOutputValue {
    # Whether a value read from JSON is of a type of $ToolOutputKeys. Pure.
    param($Value, [string]$Type)
    if ($Type -eq 'text') { return ($Value -is [string]) }
    if ($Type -eq 'text-or-null') { return ($null -eq $Value -or $Value -is [string]) }
    if ($Type -eq 'number') { return ($Value -is [int] -or $Value -is [long]) }
    if ($Type -eq 'true-or-false') { return ($Value -is [bool]) }
    throw ('$ToolOutputKeys names a type it does not define: ''{0}''' -f $Type)
}

function ConvertFrom-ToolTimeText {
    # The time a tool's JSON gives as yyyy-MM-ddTHH:mm:ss.fffffffZ, to the
    # tick and of kind Utc; $null for any other text, never a guess. Pure.
    param([string]$Text)
    $time = [DateTime]::MinValue
    $styles = [System.Globalization.DateTimeStyles]::AssumeUniversal -bor [System.Globalization.DateTimeStyles]::AdjustToUniversal
    if ([DateTime]::TryParseExact($Text, "yyyy-MM-dd'T'HH:mm:ss.fffffff'Z'", [System.Globalization.CultureInfo]::InvariantCulture, $styles, [ref]$time)) {
        return $time
    }
    return $null
}

function Get-PathInRunFolder {
    # A path below the run folder, from the run folder: how the outputs name
    # a tool's output file (ADR 0011, Records). Pure.
    param([string]$RunFolder, [string]$Path)
    $prefix = $RunFolder.TrimEnd('\') + '\'
    if (-not $Path.StartsWith($prefix, [StringComparison]::OrdinalIgnoreCase)) { throw ('{0} is not in the run folder' -f $Path) }
    return $Path.Substring($prefix.Length)
}

function New-ToolOutput {
    # A record of $Run.ToolOutputs: what was read of one file in one reading.
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '',
        Justification = 'Makes a hashtable in memory; changes nothing outside it.')]
    param([hashtable]$File, [string]$Reading, [string]$OutputFile, [hashtable]$ToolRun)
    return @{
        File            = $File       # the file read: its record in $Run.FilesToRead
        Reading         = $Reading    # 'event log', 'replayed', 'unreplayed' or 'clean'
        OutputFile      = $OutputFile # the tool's output file, from the run folder; several files can share one
        ToolRun         = $ToolRun    # the process that wrote it: its record in $Run.ToolRuns
        Lines           = 0           # this file's lines in it
        Kept            = 0           # of those: kept as records
        LeftOutByEvent  = 0           # of those: left out by noctuary, not an event it reads
        LeftOutByWindow = 0           # of those: left out by noctuary, outside the date window
        Problems        = @()         # of those: not of the form tested, '<line>: <why>'
    }
}

function New-ToolRecord {
    # One record a tool wrote, as every later step reads it.
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '',
        Justification = 'Makes a hashtable in memory; changes nothing outside it.')]
    param([string]$Tool, [hashtable]$File, [string]$OutputFile, [long]$Line, [hashtable]$Values, [string]$TimeKey)
    $timeText = $Values[$TimeKey]
    return @{
        Tool            = $Tool       # the tool that wrote it
        File            = $File       # the file it is from: its record in $Run.FilesToRead
        OutputFile      = $OutputFile # its place in the tool output: the file, from the run folder,
        Line            = $Line       # and the line, from 1
        AlsoAt          = $null       # its place in the other reading of a dirty hive, @{ OutputFile; Line }, where that holds it too
        ValueSource     = $null       # a registry value's: which reading of its hive holds it (change 1-recmd); $null for an event record
        Values          = $Values     # the tool's keys to their values, as written; a key the tool left out is not in it
        TimeText        = $timeText   # the record's own time as the tool wrote it, or $null
        TimeUtc         = $(if ($null -ne $timeText) { ConvertFrom-ToolTimeText -Text $timeText }) # the same as a DateTime; $null where none was written, or not in the form tested
        WindowPlacement = $null       # 'Inside' or 'Outside' the date window by that time, 'NoTime' where it has none; $null with no date window
    }
}
