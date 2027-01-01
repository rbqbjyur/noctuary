# SPDX-License-Identifier: 0BSD
# Copyright (C) 2026 by outis
#
# Functions of noctuary, read by noctuary.ps1; not a script to run.

# Change t-shimcache, for t-amcache too: what AppCompatCacheParser and
# AmcacheParser share. Each reads one hive a process and writes CSV files. A
# dirty hive is read twice, as by RECmd (Hives.ps1), but the way there is
# another: given --nl true neither replays a log, and without it neither reads
# a dirty hive that has none (the knowledge base). What the console
# then shows differs between an elevated run and one that is not, so whether a
# hive has a log is told from what was staged, not from the console: one with
# none is read once, as it is, given --nl true. Any other is read without it
# first, and that run's console says whether there is a second. SBECmd, which
# reads a folder's hives in one process and writes JSON (ShellBags.ps1), uses
# the parts here that take one reading or one hive.
#
# A reading: @{ Alone; Reading; Csv; CsvProblem; Console; ToolRun }
#   Alone      - whether the process was given --nl true: the second reading of
#                a replayed hive, or the only one of a hive with no log
#   Reading    - how the hive was read (Get-ParserHiveState)
#   Csv        - the CSV files it wrote (Read-ToolCsvFolder)
#   CsvProblem - why they could not be read, and Csv is then empty; $null where
#                they could
#   Console    - what its console shows (Read-ToolConsole)
#   ToolRun    - the process: its record in $Run.ToolRuns

# What a parser's second reading of a replayed hive is where it does not show a
# dirty hive. The text names the reading itself.
$ReadAloneNotDirty = 'read alone, the hive is not shown to be dirty, but its logs were applied before'

function Get-ParserHiveState {
    # How a parser read its hive, by the lines of its console that say so
    # ($ParserHiveLines): 'replayed', 'unreplayed', 'clean' or 'not
    # determined'. None of those lines is 'clean' only where no line can be of
    # a dirty hive. An empty console is 'clean' too: that nothing was written
    # is the judgement's to say. Pure.
    param([hashtable]$Console)
    $states = @($ParserHiveLines | Where-Object { $null -ne $_['Reading'] -and $Console.Shown[$_['Shows']] -gt 0 } |
        ForEach-Object { $_['Reading'] } | Select-Object -Unique)
    if ($states.Count -eq 1) { return $states[0] }
    if ($states.Count -gt 1 -or $Console.NotKnown.Count -gt 0 -or $Console.Shown['sequence numbers differ'] -gt 0) { return 'not determined' }
    return 'clean'
}

function New-ParserReadingJudgement {
    # The judgement of one reading, begun: what its process's end and its
    # console show. Of a process not started there is nothing more to say.
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '',
        Justification = 'Makes a hashtable in memory; changes nothing outside it.')]
    param([hashtable]$Reading)
    $judgement = New-ToolJudgement -Tool $Reading.ToolRun.Tool
    foreach ($problem in (Get-ToolRunProblem -ToolRun $Reading.ToolRun)) { $judgement.Problems.Add($problem) }
    if ($Reading.ToolRun.Outcome -ne 'not started') {
        Add-ConsoleJudgement -Judgement $judgement -Console $Reading.Console -UnknownIsProblem $true `
            -Patterns @(Get-ToolConsolePattern -Tool $Reading.ToolRun.Tool)
        if ($null -ne $Reading['CsvProblem']) { $judgement.Problems.Add($Reading['CsvProblem']) }
    }
    return $judgement
}

function Add-ParserHiveState {
    # Adds to a reading's judgement what the way its hive was read means for
    # it. -Second: whether it is the second reading of a replayed hive. The
    # only reading of a hive with no log is given --nl true, with which no log
    # is applied: a console that shows one applied does not say how it was read.
    param([hashtable]$Judgement, [hashtable]$Reading, [bool]$Second)
    if ($Second) {
        if ($Reading.Reading -cne 'unreplayed') { $Judgement.Problems.Add($ReadAloneNotDirty) }
    } elseif ($Reading.Reading -ceq 'not determined' -or ($Reading.Alone -and $Reading.Reading -ceq 'replayed')) {
        $Judgement.Problems.Add(('{0}''s lines do not show how the hive was read' -f $Judgement.Tool))
    } elseif ($Reading.Reading -ceq 'unreplayed') {
        if ($Reading.Alone) { $Judgement.PartsRead.Add('read from a dirty hive with no transaction log to apply') }
        else { $Judgement.PartsRead.Add('read from a hive none of whose transaction logs could be applied') }
    }
}

function Add-ParserReadingJudgement {
    # Adds a reading's judgement (-OfReading) to its hive's. A second
    # reading's texts say that they are of the hive file alone; a note, or a
    # text for run.log, that the first reading gave too is there once.
    param([hashtable]$Judgement, [hashtable]$OfReading, [bool]$Second)
    foreach ($list in @('Problems', 'PartsRead', 'Notes', 'Logged')) {
        foreach ($found in $OfReading[$list]) {
            $text = $found
            if ($Second -and $found -cne $ReadAloneNotDirty) { $text = 'the hive file alone: {0}' -f $found }
            if ($Second -and $list -cin @('Notes', 'Logged') -and $Judgement[$list].Contains($found)) { continue }
            $Judgement[$list].Add($text)
        }
    }
}

function Get-ParserLogPart {
    # What the logs of a hive show that a parser did not apply
    # (Get-HiveLogPart), by its first reading: -Logs as Read-HiveLog gives
    # them. Nothing for one made with --nl: the hive has no log that holds
    # anything, which its state's own text says where it is dirty. Pure.
    param([hashtable]$Reading, [object[]]$Logs)
    if ($Reading.Alone) { return }
    $sequence = $null   # after the first replay: a console can show more than one
    $applied = @($Reading.Console.Groups['logs applied'])
    if ($applied.Count -gt 0) { $sequence = [Convert]::ToInt64($applied[0]['sequence'], 16) }
    $first = $null   # the lowest: each log applied has a line of its own
    foreach ($log in $Reading.Console.Groups['one log']) {
        if ($log.ContainsKey('first') -and ($null -eq $first -or [long]$log['first'] -lt $first)) { $first = [long]$log['first'] }
    }
    Get-HiveLogPart -Reading $Reading.Reading -Shown $Reading.Console.Shown -Sequence $sequence -First $first -Logs $Logs
}

function Initialize-ParserFolder {
    # Makes the folder a parser's console files go to, and the working folder
    # where the run has none yet.
    param([hashtable]$Run, [string]$ToolName)
    if ($null -eq $Run.WorkingFolder) {
        $Run.WorkingFolder = New-WorkingFolder -TempFolder ([System.IO.Path]::GetTempPath()) -StartUtc $Run.StartUtc -InputPath $Run.Intake.InputPath
        Write-RunLogField 'Working folder' $Run.WorkingFolder
    }
    $null = [System.IO.Directory]::CreateDirectory(('{0}\{1}-console' -f $Run.WorkingFolder, $ToolName))
}

function Invoke-ParserProcess {
    # Runs a parser once over a hive and returns the reading. -Name: that of
    # its output folder below native\<tool>, which holds nothing else.
    # -Arguments: a script block that gives the arguments from the hive's
    # path, the output folder and -Alone, in that order.
    param([hashtable]$Run, [string]$ToolName, [string]$HivePath, [string]$Name, [bool]$Alone, [scriptblock]$Arguments)
    $outputFolder = '{0}\native\{1}\{2}' -f $Run.Folder, $ToolName, $Name
    $null = [System.IO.Directory]::CreateDirectory((ConvertTo-ExtendedLengthPath $outputFolder))
    $consolePath = '{0}\{1}-console\{2}' -f $Run.WorkingFolder, $ToolName, $Name
    $toolRun = Invoke-ToolProcess -Run $Run -ToolName $ToolName -ProgramPath $Run.Tools[$ToolName].Path `
        -Arguments (& $Arguments $HivePath $outputFolder $Alone) -WorkingFolder $Run.WorkingFolder `
        -StandardOutputPath ($consolePath + '.out') -StandardErrorPath ($consolePath + '.err')
    $console = Read-ToolConsole -ToolRun $toolRun -Patterns @(Get-ToolConsolePattern -Tool $ToolName)
    # A file another program holds fails this hive, not the run.
    $csv = @{}
    $csvProblem = $null
    try {
        $csv = Read-ToolCsvFolder -Folder $outputFolder -Forms @($ToolCsvForms | Where-Object { $_['Tool'] -ceq $ToolName })
    } catch {
        $csvProblem = 'its CSV files could not be read: {0}' -f (Get-ErrorMessage $_.Exception)
    }
    return @{
        Alone      = $Alone
        Reading    = Get-ParserHiveState -Console $console
        Csv        = $csv
        CsvProblem = $csvProblem
        Console    = $console
        ToolRun    = $toolRun
    }
}

function Get-HiveLogFile {
    # A hive's transaction logs, their records in $Run.FilesToRead: a side file
    # found by the hive's name is a log of it.
    param([hashtable]$Run, [hashtable]$Hive)
    $Run.FilesToRead | Where-Object { [object]::ReferenceEquals($_.Main, $Hive) -and (Get-FileRole -Name $_.Role)['BesideBy'] -ceq 'name' }
}

function Test-HiveLogStaged {
    # Whether one of a hive's logs (-Files, their records in $Run.FilesToRead)
    # was staged and holds more than 0 bytes: the parsers pass over one of
    # none. Of a log not staged, staging has said why. Throws where a length
    # cannot be read: get_Length() does, the property gives $null.
    param([object[]]$Files)
    foreach ($file in $Files) {
        if ($null -ne $file.ReadPath -and (New-Object System.IO.FileInfo -ArgumentList $file.ReadPath).get_Length() -gt 0) { return $true }
    }
    return $false
}

function Copy-ParserHive {
    # Copies a hive file alone into a folder of its own for a tool to read:
    # @{ Path; ToolRun }, ToolRun $null, or where it could not be copied that of
    # a process not started, with why. No process was tried, so no record of one
    # is in $Run.ToolRuns. A full volume stops the run.
    param([hashtable]$Run, [string]$ToolName, [hashtable]$File, [string]$Folder)
    try {
        return @{ Path = (Copy-HiveAlone -HivePath $File.ReadPath -Folder $Folder); ToolRun = $null }
    } catch {
        if (Test-DiskFull -Exception $_.Exception) {
            throw ("no space left in the working folder`n{0}`nfor {1}:`n{2}" -f $Run.WorkingFolder, $File.InputPath, (Get-ErrorMessage $_.Exception))
        }
        return @{ Path = $null; ToolRun = @{ Tool = $ToolName; Outcome = 'not started'; Error = 'the hive file could not be copied: {0}' -f (Get-ErrorMessage $_.Exception) } }
    }
}

function Invoke-ParserReading {
    # Reads one hive with a parser and returns its one or two readings. A hive
    # with no log (-HasLog, Test-HiveLogStaged's) is read once, where it is,
    # with --nl true. A replayed one is read again as the hive file alone, from
    # a copy without its logs. -Number: the hive's, counted from 1 for each
    # tool. -Arguments: as Invoke-ParserProcess's.
    param([hashtable]$Run, [string]$ToolName, [hashtable]$File, [bool]$HasLog, [int]$Number, [scriptblock]$Arguments)
    $name = '{0}-{1}' -f $Number, $File.ReadPath.Substring($File.ReadPath.LastIndexOf('\') + 1)
    $nameAlone = $name + '-alone'
    $first = Invoke-ParserProcess -Run $Run -ToolName $ToolName -HivePath $File.ReadPath -Name $name -Alone (-not $HasLog) -Arguments $Arguments
    $first
    if (-not $HasLog -or $first.Reading -cne 'replayed') { return }
    $copy = Copy-ParserHive -Run $Run -ToolName $ToolName -File $File -Folder ('{0}\{1}\{2}' -f (ConvertTo-ExtendedLengthPath $Run.WorkingFolder), $ToolName, $nameAlone)
    if ($null -ne $copy.ToolRun) {
        return @{
            Alone = $true; Reading = 'not determined'; Csv = @{}; CsvProblem = $null
            Console = ConvertFrom-ToolConsole -Lines @() -Patterns @(Get-ToolConsolePattern -Tool $ToolName)
            ToolRun = $copy.ToolRun
        }
    }
    Invoke-ParserProcess -Run $Run -ToolName $ToolName -HivePath $copy.Path -Name $nameAlone -Alone $true -Arguments $Arguments
}

function Read-ParserTable {
    # One table of one reading as records, and what was read of its CSV into
    # $Run.ToolOutputs; none where the reading has no such CSV. The record's
    # own time is the form's one time column. No record is left out by the
    # date window.
    param([hashtable]$Run, [hashtable]$File, [hashtable]$Reading, [string]$Table)
    if (-not $Reading.Csv.ContainsKey($Table)) { return }
    $csv = $Reading.Csv[$Table]
    $output = New-ToolOutput -File $File -Reading $Reading.Reading -ToolRun $Reading.ToolRun -OutputFile (Get-PathInRunFolder -RunFolder $Run.Folder -Path $csv.Path)
    $output.Kept = $csv.Rows.Count
    $output.Problems = $csv.Problems
    $output.Lines = $csv.Rows.Count + $csv.Problems.Count
    $Run.ToolOutputs += $output
    if ($null -eq $csv.Form) { return }
    $timeColumn = @($csv.Form['Times'].Keys)[0]
    foreach ($row in $csv.Rows) {
        $record = New-ToolRecord -Tool $Reading.ToolRun.Tool -File $File -OutputFile $output.OutputFile -Line $row.Line -Values $row.Values `
            -TimeKey $timeColumn -Times $csv.Times
        Set-RecordWindowPlacement -Record $record -DateWindow $Run.DateWindow
        $record
    }
}

function Get-ParserRecord {
    # One table's records from a hive's readings (Invoke-ParserReading's), two
    # readings made one by the columns the table's form names (JoinBy), each
    # record with its ValueSource. -Problems: those of the hive's judgement,
    # with any of which where a record came from is not determined. A table
    # whose form names no such column is not the hive's own, but a database's
    # beside it.
    param([hashtable]$Run, [hashtable]$File, [object[]]$Readings, [string]$Table, [object[]]$Problems)
    $tool = $Readings[0].ToolRun.Tool
    $keyColumns = @($ToolCsvForms | Where-Object { $_['Tool'] -ceq $tool -and $_['Table'] -ceq $Table })[0]['JoinBy']
    $read = @(foreach ($reading in $Readings) {
        @{ Problems = @($Problems); Output = @{ Reading = $reading.Reading }; Records = @(Read-ParserTable -Run $Run -File $File -Reading $reading -Table $Table) }
    })
    if ($keyColumns.Count -eq 0) {
        foreach ($record in @($read | ForEach-Object { $_.Records })) { $record.ValueSource = $HiveValueSources['Database']; $record }
        return
    }
    $second = $null
    if ($read.Count -gt 1) { $second = $read[1] }
    Get-HiveRecord -Reading $read[0] -SecondReading $second -Sources $HiveValueSources -KeyColumns $keyColumns
}

function Write-ParserHiveRecord {
    # The run log's lines for one hive read by a parser, or by SBECmd: of each
    # reading, the CSV files read of it, or its JSON file (Output), and how the
    # hive was read; then the records kept,
    # by where they came from. What is wrong with it is in the file's own
    # lines ('File').
    param([hashtable]$Run, [hashtable]$File, [string]$ToolName, [object[]]$Readings, [object[]]$Records)
    $lines = @('{0}, by {1}' -f $File.InputPath, $ToolName)
    for ($i = 0; $i -lt $Readings.Count; $i++) {
        $reading = $Readings[$i]
        foreach ($table in @($reading.Csv.Keys | Sort-Object)) {
            $csv = $reading.Csv[$table]
            $lines += '{0}: {1}, {2} rows' -f (Get-PathInRunFolder -RunFolder $Run.Folder -Path $csv.Path), $table, (Format-Count $csv.Rows.Count)
        }
        if ($null -ne $reading['Output']) {
            $lines += '{0}: {1} lines, {2} kept, {3} not read' -f $reading.Output.OutputFile, (Format-Count $reading.Output.Lines),
                (Format-Count $reading.Output.Kept), (Format-Count $reading.Output.Problems.Count)
        }
        $how = 'read: {0}' -f $reading.Reading
        if ($i -gt 0) { $how = 'read, the hive file alone: {0}' -f $reading.Reading }
        elseif ($reading.Reading -ceq 'clean') { $how = 'read: not dirty' }
        if ($reading.ToolRun.Outcome -eq 'not started') { $how = '{0} was not started' -f $ToolName }
        $applied = @($reading.Console.Groups['logs applied'])
        if ($applied.Count -gt 0) { $how += '; logs {0} says it applied: {1}' -f $ToolName, $applied[0]['logs'] }
        $lines += $how
    }
    $lines += 'records kept: {0}' -f (Format-Count $Records.Count)
    $lines += @($Records | Group-Object { $_.ValueSource } | Sort-Object Name | ForEach-Object { '{0}: {1}' -f $_.Name, (Format-Count $_.Count) })
    Write-RunLogField 'Hive' ($lines -join "`n")
}

function Invoke-ParserStep {
    # The step of one parser: each hive it is to read, one after another,
    # into $Run.ToolRecords and $Run.ToolJudgements. -Arguments: as
    # Invoke-ParserProcess's. -Judge: a script block that gives the judgement
    # from the hive's record in $Run.FilesToRead, its readings and its logs
    # (Read-HiveLog), in that order. Both blocks find $Run in this scope.
    param([hashtable]$Run, [string]$ToolName, [scriptblock]$Arguments, [scriptblock]$Judge)
    if (-not $Run.Tools.ContainsKey($ToolName)) { return }
    $hives = @($Run.FilesToRead | Where-Object { $null -ne $_.ReadPath -and $null -eq $_.Main -and $_.Tools -ccontains $ToolName })
    if ($hives.Count -eq 0) { return }
    Initialize-ParserFolder -Run $Run -ToolName $ToolName
    $tables = @($ToolCsvForms | Where-Object { $_['Tool'] -ceq $ToolName } | ForEach-Object { $_['Table'] } | Select-Object -Unique)
    $allRecords = New-Object 'System.Collections.Generic.List[object]'
    $number = 0
    foreach ($hive in $hives) {
        $number++
        $logFiles = @(Get-HiveLogFile -Run $Run -Hive $hive)
        $hasLog = $false
        $logProblem = $null
        try { $hasLog = Test-HiveLogStaged -Files $logFiles } catch { $logProblem = 'its transaction logs could not be read: {0}' -f (Get-ErrorMessage $_.Exception) }
        $readings = @(Invoke-ParserReading -Run $Run -ToolName $ToolName -File $hive -HasLog $hasLog -Number $number -Arguments $Arguments)
        # The logs of a hive not dirty are not opened: nothing is said of them.
        $logs = @()
        if ($hasLog -and $readings[0].Reading -cin @('replayed', 'unreplayed')) {
            try {
                $logs = @(Read-HiveLog -Files $logFiles -Hive $hive)
            } catch {
                $logProblem = 'its transaction logs could not be read: {0}' -f (Get-ErrorMessage $_.Exception)
            }
        }
        $judgement = & $Judge $hive $readings $logs
        if ($null -ne $logProblem) {
            $judgement.Problems.Add($logProblem)
            $judgement.Pass = $null
        }
        $Run.ToolJudgements += @{ File = $hive; Judgement = $judgement }
        $records = @(foreach ($table in $tables) { Get-ParserRecord -Run $Run -File $hive -Readings $readings -Table $table -Problems $judgement.Problems.ToArray() })
        $allRecords.AddRange([object[]]$records)
        Write-ParserHiveRecord -Run $Run -File $hive -ToolName $ToolName -Readings $readings -Records $records
    }
    $Run.ToolRecords[$ToolName] = $allRecords.ToArray()
}
