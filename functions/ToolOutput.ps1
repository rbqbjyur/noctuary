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
    if ($Type -eq 'list-of-text') { return (Test-StringList -Value $Value) }
    throw ('$ToolOutputKeys names a type it does not define: ''{0}''' -f $Type)
}

# The forms in which the tools write a time, all UTC: a name to .NET's format.
#   json     - in their JSON
#   csv      - in their CSV, where --dt gives them this form
#   srum-exe - SrumECmd's ExeTimestamp, whatever --dt says (the knowledge base
#              at c8e0cc4f: run, 2026.11.0)
$ToolTimeForms = @{
    'json'     = "yyyy-MM-dd'T'HH:mm:ss.fffffff'Z'"
    'csv'      = "yyyy-MM-dd'T'HH:mm:ss.fffffff"
    'srum-exe' = "MM/dd/yyyy HH:mm:ss '+00:00'"
}

function ConvertFrom-ToolTimeText {
    # The time a tool wrote in a form of $ToolTimeForms, that of its JSON where
    # none is named, to the tick and of kind Utc; $null for any other text,
    # never a guess. Pure.
    param([string]$Text, [string]$Form = 'json')
    if (-not $ToolTimeForms.ContainsKey($Form)) { throw ("no form of a time is named '{0}'" -f $Form) }
    $time = [DateTime]::MinValue
    $styles = [System.Globalization.DateTimeStyles]::AssumeUniversal -bor [System.Globalization.DateTimeStyles]::AdjustToUniversal
    if ([DateTime]::TryParseExact($Text, $ToolTimeForms[$Form], [System.Globalization.CultureInfo]::InvariantCulture, $styles, [ref]$time)) {
        return $time
    }
    return $null
}

function Get-ToolTime {
    # A time as a tool wrote it, as @{ Utc; Problem }. Neither for an empty text
    # and for one of -NoTime, the texts that stand for no time, compared
    # exactly. A text of another form is a problem, and so is a year before
    # 1601, where Windows' file times begin, that -NoTime does not name. By
    # its length: a NUL alone equals '' for -ceq. Pure.
    param([string]$Text, [string]$Form, [string[]]$NoTime)
    if ($Text.Length -eq 0 -or [Array]::IndexOf($NoTime, $Text) -ge 0) { return @{ Utc = $null; Problem = $null } }
    $utc = ConvertFrom-ToolTimeText -Text $Text -Form $Form
    if ($null -eq $utc -or $utc.Year -lt 1601) { return @{ Utc = $null; Problem = 'not of the form tested' } }
    return @{ Utc = $utc; Problem = $null }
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
        File            = $File       # the file read: its record in $Run.FilesToRead; $null where the output is of a folder's
        Reading         = $Reading    # 'event log'; of a hive, 'replayed', 'unreplayed' or 'clean'; of any other file, its role
        OutputFile      = $OutputFile # the tool's output file, from the run folder; several files can share one
        ToolRun         = $ToolRun    # the process that wrote it: its record in $Run.ToolRuns
        Lines           = 0           # this file's lines in it
        Kept            = 0           # of those: kept as records
        LeftOutByWindow = 0           # of those: left out by noctuary, outside the date window
        Problems        = @()         # of those: not of the form tested, '<line>: <why>'
        LeftOutByEvent  = 0           # its records the tool itself left out, of no event noctuary reads: no line
    }
}

function New-ToolRecord {
    # One record a tool wrote, as every later step reads it. Its own time is
    # in the form of the tools' JSON, or in -TimeForm, with -NoTime the texts
    # that stand for none (Get-ToolTime); there an empty text is no time text.
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '',
        Justification = 'Makes a hashtable in memory; changes nothing outside it.')]
    param([string]$Tool, [hashtable]$File, [string]$OutputFile, [long]$Line, [hashtable]$Values, [string]$TimeKey,
        [string]$TimeForm, [string[]]$NoTime = @())
    $timeText = $Values[$TimeKey]
    $timeUtc = $null
    if ($TimeForm -cne '') {
        $timeUtc = (Get-ToolTime -Text $timeText -Form $TimeForm -NoTime $NoTime).Utc
        if ([string]::IsNullOrEmpty($timeText)) { $timeText = $null }
    } elseif ($null -ne $timeText) {
        $timeUtc = ConvertFrom-ToolTimeText -Text $timeText
    }
    return @{
        Tool            = $Tool       # the tool that wrote it
        File            = $File       # the file it is from: its record in $Run.FilesToRead
        OutputFile      = $OutputFile # its place in the tool output: the file, from the run folder,
        Line            = $Line       # and the line, from 1
        AlsoAt          = $null       # its place in the other reading of a dirty hive, @{ OutputFile; Line }, where that holds it too
        ValueSource     = $null       # a registry value's: which reading of its hive holds it (change 1-recmd); $null for an event record
        Values          = $Values     # the tool's keys to their values, as written; a key the tool left out is not in it
        TimeText        = $timeText   # the record's own time as the tool wrote it, or $null
        TimeUtc         = $timeUtc    # the same as a DateTime; $null where none was written, or not in the form tested
        WindowPlacement = $null       # 'Inside' or 'Outside' the date window by that time, 'NoTime' where it has none; $null with no date window, and for PECmd's
    }
}
