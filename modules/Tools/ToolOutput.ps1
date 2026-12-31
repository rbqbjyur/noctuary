# SPDX-License-Identifier: 0BSD
# Copyright (C) 2026 by outis
#
# Functions of noctuary, read by noctuary.ps1; not a script to run.

# Change 1-tool-output: one line of a tool's JSON read against the form
# tested ($ToolOutputKeys), and the two records the readers hand on: what was
# read of each file (New-ToolOutput), and each record kept (New-ToolRecord).
# With them, what the readers of files by folder share: the files as one
# process each reads them, a JSON file line by line, and the files not chosen.

function Get-ToolOutputForm {
    # The keys tested of one tool's lines, by name, letter case included. Pure.
    param([string]$Tool, [object[]]$Keys)
    $form = New-Object 'System.Collections.Generic.Dictionary[string,object]' -ArgumentList ([System.StringComparer]::Ordinal)
    foreach ($key in $Keys) { if ($key['Tool'] -eq $Tool) { $form.Add($key['Key'], $key) } }
    if ($form.Count -eq 0) { throw ('no output form is known for {0}' -f $Tool) }
    return $form
}

function New-ToolLineReader {
    # What ConvertFrom-ToolOutputLine reads each line of one tool's JSON with,
    # one for a run's reading of that tool. Its serializer is the parser
    # ConvertFrom-Json itself uses, without the object ConvertFrom-Json makes
    # of each line: a run reads hundreds of thousands.
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '',
        Justification = 'Makes a hashtable in memory; changes nothing outside it.')]
    param([string]$Tool, [object[]]$Keys)
    $form = Get-ToolOutputForm -Tool $Tool -Keys $Keys
    $typeByKey = [System.Collections.Generic.Dictionary[string, string]]::new([System.StringComparer]::Ordinal)
    $alwaysThere = [System.Collections.Generic.List[string]]::new()
    foreach ($key in $form.Values) {
        $typeByKey[$key['Key']] = $key['Type']
        if ($key['Always']) { $alwaysThere.Add($key['Key']) }
    }
    $serializer = New-PayloadSerializer
    $serializer.MaxJsonLength = [int]::MaxValue
    return @{
        Serializer  = $serializer  # parses a line of any length
        TypeByKey   = $typeByKey   # each key tested to its type, by name, letter case included
        AlwaysThere = $alwaysThere # the keys every line has
    }
}

function ConvertFrom-ToolOutputLine {
    # One line of a tool's JSON as @{ Values; Problem }: its keys to their
    # values, or $null and why the line is not of the form tested. EvtxECmd's
    # lines come here only where src\PlainLineReader.cs leaves one. A problem
    # names a key, never a value: a value is evidence. -LineReader:
    # New-ToolLineReader's. The types are tested here, not in a function: a
    # line has up to 29 keys, and a function call for each is slow. Pure.
    param([string]$Line, [hashtable]$LineReader)
    try {
        $parsed = $LineReader.Serializer.DeserializeObject($Line)
    } catch {
        return @{ Values = $null; Problem = 'not a line of JSON' }
    }
    if ($parsed -isnot [System.Collections.Generic.Dictionary[string, object]]) { return @{ Values = $null; Problem = 'not a JSON object' } }
    $typeByKey = $LineReader.TypeByKey
    $type = $null
    $values = @{}
    foreach ($pair in $parsed.GetEnumerator()) {
        $value = $pair.Value
        if (-not $typeByKey.TryGetValue($pair.Key, [ref]$type)) {
            return @{ Values = $null; Problem = ('a key of no tested form: ''{0}''' -f $pair.Key) }
        }
        if ($type -ceq 'text') { $isOfType = $value -is [string] }
        elseif ($type -ceq 'number') { $isOfType = $value -is [int] -or $value -is [long] }
        elseif ($type -ceq 'number-or-null') { $isOfType = $null -eq $value -or $value -is [int] -or $value -is [long] }
        elseif ($type -ceq 'true-or-false') { $isOfType = $value -is [bool] }
        elseif ($type -ceq 'text-or-null') { $isOfType = $null -eq $value -or $value -is [string] }
        elseif ($type -ceq 'list-of-text') { $isOfType = Test-StringList -Value $value }
        else { throw ('$ToolOutputKeys names a type it does not define: ''{0}''' -f $type) }
        if (-not $isOfType) { return @{ Values = $null; Problem = ('the key {0} is not {1}' -f $pair.Key, $type) } }
        $values[$pair.Key] = $value
    }
    foreach ($key in $LineReader.AlwaysThere) {
        if (-not $values.ContainsKey($key)) { return @{ Values = $null; Problem = ('the key {0} is missing' -f $key) } }
    }
    return @{ Values = $values; Problem = $null }
}

# The forms in which the tools write a time, all UTC: a name to .NET's format.
#   json     - in their JSON
#   csv      - in their CSV, where --dt gives them this form
#   srum-exe - SrumECmd's ExeTimestamp, whatever --dt says (the knowledge base:
#              run, 2026.11.0)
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
    # One record a tool wrote, as every later step reads it (src\ToolRecord.cs).
    # Its own time is in the form of the tools' JSON; a CSV's was worked out as
    # the file was read, and is taken from -Times (Read-ToolCsv's), where an
    # empty text is no time text.
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '',
        Justification = 'Makes an object in memory; changes nothing outside it.')]
    param([string]$Tool, [hashtable]$File, [string]$OutputFile, [long]$Line, [hashtable]$Values, [string]$TimeKey, [hashtable]$Times = $null)
    $timeText = $Values[$TimeKey]
    $timeUtc = $null
    if ($null -ne $Times) {
        $timeUtc = $Times[$TimeKey][$timeText].Utc
        if ([string]::IsNullOrEmpty($timeText)) { $timeText = $null }
    } elseif ($null -ne $timeText) {
        $timeUtc = ConvertFrom-ToolTimeText -Text $timeText
    }
    $record = $CompiledHelperTypes['ToolRecord']::new()
    $record['Tool'] = $Tool
    $record['File'] = $File
    $record['OutputFile'] = $OutputFile
    $record['Line'] = $Line
    $record['Values'] = $Values
    $record['TimeText'] = $timeText
    $record['TimeUtc'] = $timeUtc
    return $record
}

function Set-RecordWindowPlacement {
    # Says where a tool's record falls against the date window, by its own time,
    # which is UTC; a run with no window leaves it unsaid.
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '',
        Justification = 'Changes an object in memory, and nothing outside it.')]
    param($Record, [hashtable]$DateWindow)
    if ($null -eq $DateWindow) { return }
    if ($null -eq $Record.TimeUtc) { $Record.WindowPlacement = 'NoTime' }
    else { $Record.WindowPlacement = Get-DateWindowPlacement -Time $Record.TimeUtc -TimeKnownUtc $true -DateWindow $DateWindow }
}

function Split-FileByFolder {
    # The files as one process each reads them: @{ Folder; Prefix; Files }, by
    # the folder of their ReadPath, for a tool that reads a folder and those
    # below it. A folder below another of them gets no process of its own: the
    # tool reads its files with the upper one's. Pure.
    param([object[]]$Files)
    $filesByFolder = New-Object 'System.Collections.Generic.Dictionary[string,object]' -ArgumentList ([System.StringComparer]::Ordinal)
    foreach ($file in $Files) {
        $folder = $file.ReadPath.Substring(0, $file.ReadPath.LastIndexOf('\'))
        if ($folder.EndsWith(':')) { $folder += '\' }
        if (-not $filesByFolder.ContainsKey($folder)) { $filesByFolder[$folder] = New-Object 'System.Collections.Generic.List[object]' }
        $filesByFolder[$folder].Add($file)
    }
    $batches = New-Object 'System.Collections.Generic.List[object]'
    # The shortest first: a folder comes before the folders inside it.
    foreach ($folder in @($filesByFolder.Keys | Sort-Object -Property { $_.Length }, { $_ })) {
        $prefix = $folder.TrimEnd('\') + '\'
        $batch = $null
        foreach ($upper in $batches) { if ($prefix.StartsWith($upper.Prefix, [StringComparison]::Ordinal)) { $batch = $upper; break } }
        if ($null -eq $batch) {
            $batch = @{ Folder = $folder; Prefix = $prefix; Files = New-Object 'System.Collections.Generic.List[object]' }
            $batches.Add($batch)
        }
        $batch.Files.AddRange($filesByFolder[$folder])
    }
    return $batches.ToArray()
}

function Read-ToolJsonLine {
    # Each line of a JSON file a tool wrote as @{ Line; Values; Problem }
    # (ConvertFrom-ToolOutputLine). Where the file cannot be read to its end,
    # a last line without Values says so, so that no file of the process
    # passes on what was read before.
    param([string]$Path, [hashtable]$LineReader)
    $number = 0
    try {
        $reader = New-Object System.IO.StreamReader -ArgumentList $Path, ([System.Text.Encoding]::UTF8)
        try {
            while ($null -ne ($text = $reader.ReadLine())) {
                $number++
                $read = ConvertFrom-ToolOutputLine -Line $text -LineReader $LineReader
                @{ Line = $number; Values = $read.Values; Problem = $read.Problem }
            }
        } finally {
            $reader.Dispose()
        }
    } catch {
        @{ Line = $number + 1; Values = $null; Problem = ('not read: {0}' -f (Get-ErrorMessage $_.Exception)) }
    }
}

function Get-NotChosenPath {
    # The files of the input on disk that the run did not choose to read:
    # where a tool given their folder finds each (Get-InputFilePath), to its
    # path in the input. Pure.
    param([hashtable]$Intake, [object[]]$FilesToRead)
    $chosen = New-Object 'System.Collections.Generic.HashSet[string]' -ArgumentList ([System.StringComparer]::Ordinal)
    foreach ($file in $FilesToRead) { $null = $chosen.Add($file.InputPath) }
    $notChosen = New-Object 'System.Collections.Generic.Dictionary[string,string]' -ArgumentList ([System.StringComparer]::Ordinal)
    foreach ($file in $Intake.Files) {
        if ($chosen.Contains($file.Path) -or (Test-InZip -Intake $Intake -Beside $file.ContainsKey('Beside'))) { continue }
        $notChosen[(Get-InputFilePath -Intake $Intake -InputPath $file.Path)] = $file.Path
    }
    return $notChosen
}
