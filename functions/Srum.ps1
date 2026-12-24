# SPDX-License-Identifier: 0BSD
# Copyright (C) 2026 by outis
#
# Functions of noctuary, read by noctuary.ps1; not a script to run.

# Change t-srum: the SRUM databases read with SrumECmd, one process a database.
# It works on a copy of the database, into which it replays the transaction
# logs beside it. Its application timeline alone is read ($SrumTables): what
# tells the account a program ran as.

function Get-SrumArgument {
    # SrumECmd's arguments for one database: its CSVs into a folder of its
    # own, its working copy into the run's working folder, every time in full,
    # no console log. No SOFTWARE hive (-r): it would add the name of a
    # profile's folder, which noctuary has from the SID, and one that cannot be
    # read turns the exit code to 1. No option leaves a table out. Pure.
    param([string]$DatabasePath, [string]$OutputFolder, [string]$TemporaryFolder)
    return @('-f', $DatabasePath, '--csv', $OutputFolder, '--temp', $TemporaryFolder, '--dt', 'yyyy-MM-ddTHH:mm:ss.fffffff', '--co', 'false')
}

function Add-SrumLoss {
    # Adds the rows and tables SrumECmd's console says it lost to its
    # judgement, each line once, though it prints it twice: a problem where it
    # is of a table read, or of the map every table has its accounts and
    # programs from; else for run.log alone; and one of no table known a
    # problem.
    param([hashtable]$Judgement, [object[]]$Tables, [hashtable]$Console)
    $lines = @($Console.Groups['loss'] | ForEach-Object { $_['line'].Trim() } | Select-Object -Unique)
    foreach ($line in $lines) {
        $quoted = ConvertTo-QuotedConsoleLine -Line $line
        $table = @($Tables | Where-Object { $line.StartsWith($_['Id'], [StringComparison]::Ordinal) }) | Select-Object -First 1
        if ($null -eq $table) { $Judgement.Problems.Add(('SrumECmd lost something it names no known table for: {0}' -f $quoted)) }
        elseif ($table['Read'] -or $null -eq $table['CountLine']) { $Judgement.Problems.Add(('SrumECmd lost rows of a table noctuary reads: {0}' -f $quoted)) }
        else { $Judgement.Logged.Add(('SrumECmd lost rows of a table noctuary does not read: {0}' -f $quoted)) }
    }
    if ($lines.Count -eq 0 -and $Console.Shown['number of problems'] -gt 0) {
        $Judgement.Problems.Add(('SrumECmd counts {0} problems and names none' -f (Format-Count $Console.Groups['number of problems'][0]['problems'])))
    }
}

function Get-SrumTableProblem {
    # What is wrong with the CSV of one table read, a line each: it is not
    # there; it is not of the form tested; or its rows are not as many as
    # SrumECmd's console counts. -Read: Read-ToolCsv's result, $null for no CSV.
    # Pure.
    param([hashtable]$Table, [hashtable]$Read, [hashtable]$Console)
    if ($null -eq $Read) { return ('SrumECmd wrote no CSV of {0}' -f $Table['Name']) }
    if ($Read.Problems.Count -gt 0) {
        foreach ($problem in $Read.Problems) { '{0}: {1}' -f $Table['Name'], $problem }
        return
    }
    $counts = @($Console.Groups['count'] | Where-Object { $_['label'] -ceq $Table['CountLine'] })
    if ($counts.Count -eq 0) { return ('SrumECmd gave no count for {0}' -f $Table['Name']) }
    $counted = [long]$counts[0]['rows']
    if ($Read.Rows.Count -ne $counted) {
        '{0}: {1} rows, not the {2} SrumECmd counted' -f $Table['Name'], (Format-Count $Read.Rows.Count), (Format-Count $counted)
    }
}

function Get-SrumJudgement {
    # SrumECmd's judgement of one database, from its process, its console and
    # its CSVs. The exit code tells little: it is 0 for a database that could
    # not be opened and for one read in part (the knowledge base at c8e0cc4f,
    # inferred). Nothing in a database gives the number of its rows, so a PASS
    # says that SrumECmd reported none lost of the table noctuary reads, not
    # that the database is whole.
    # -Tables: $SrumTables' rows; -Csv: Read-ToolCsvFolder's result; -Console:
    # ConvertFrom-ToolConsole's. Pure.
    param([object[]]$Tables, [hashtable]$Csv, [hashtable]$Console, [hashtable]$ToolRun)
    $judgement = New-ToolJudgement -Tool 'SrumECmd'
    foreach ($problem in @(Get-ToolRunProblem -ToolRun $ToolRun)) { $judgement.Problems.Add($problem) }
    if ($ToolRun.Outcome -eq 'not started') { return $judgement }
    Add-ConsoleJudgement -Judgement $judgement -Console $Console -Patterns @(Get-ToolConsolePattern -Tool 'SrumECmd') -UnknownIsProblem $true

    $finished = $Console.Shown['complete'] -gt 0 -and $Console.Shown['error'] -eq 0
    if (-not $finished) { $judgement.Problems.Add('SrumECmd did not finish reading it') }
    Add-SrumLoss -Judgement $judgement -Tables $Tables -Console $Console
    $tablesRead = @($Tables | Where-Object { $_['Read'] })
    foreach ($table in $tablesRead) {
        if (@($Console.Groups['export error'] | Where-Object { $_['name'] -ceq $table['Name'] }).Count -gt 0) {
            $judgement.Problems.Add(('SrumECmd could not write its CSV of {0}' -f $table['Name']))
        }
    }
    if ($finished) {
        foreach ($table in $tablesRead) {
            foreach ($problem in @(Get-SrumTableProblem -Table $table -Read $Csv[$table['Name']] -Console $Console)) { $judgement.Problems.Add($problem) }
        }
    }
    if ($judgement.Problems.Count + $judgement.PartsRead.Count + $judgement.FileParts.Count -eq 0) { $judgement.Pass = 'SrumECmd reported no row lost of the table noctuary reads' }
    return $judgement
}

function Read-SrumCsv {
    # What SrumECmd wrote into -Folder of the tables read (Read-ToolCsvFolder).
    # A folder or a file in it that cannot be read is a problem of each of
    # them; nothing is thrown.
    param([string]$Folder)
    try {
        return (Read-ToolCsvFolder -Folder $Folder -Forms @($ToolCsvForms | Where-Object { $_['Tool'] -ceq 'SrumECmd' }))
    } catch {
        $problem = 'it could not be read: {0}' -f (Get-ErrorMessage $_.Exception)
        $csv = @{}
        foreach ($table in $SrumTables) { if ($table['Read']) { $csv[$table['Name']] = @{ Rows = @(); Problems = @($problem); Form = $null; Path = $Folder } } }
        return $csv
    }
}

function Invoke-SrumReading {
    # The step 'reading the SRUM databases': each database staged, a previous
    # installation's among them, through a SrumECmd process of its own into
    # $Run.ToolOutputs, $Run.ToolRecords and $Run.ToolJudgements. What fails is
    # in its judgement and the others still run. The date window leaves no
    # record out and is not looked at: whether a program's runs are one
    # account's takes every row of the table.
    param([hashtable]$Run)
    if (-not $Run.Tools.ContainsKey('SrumECmd')) { return }
    $databases = @($Run.FilesToRead | Where-Object { $_.Role -ceq 'SRUM database' -and $null -ne $_.ReadPath })
    if ($databases.Count -eq 0) { return }
    if ($null -eq $Run.WorkingFolder) {
        $Run.WorkingFolder = New-WorkingFolder -TempFolder ([System.IO.Path]::GetTempPath()) -StartUtc $Run.StartUtc -InputPath $Run.Intake.InputPath
        Write-RunLogField 'Working folder' $Run.WorkingFolder
    }
    $patterns = @(Get-ToolConsolePattern -Tool 'SrumECmd')
    $records = New-Object 'System.Collections.Generic.List[object]'
    $number = 0
    foreach ($database in $databases) {
        $number++
        $name = '{0}-{1}' -f $number, $database.ReadPath.Substring($database.ReadPath.LastIndexOf('\') + 1)
        $outputFolder = '{0}\native\SrumECmd\{1}' -f $Run.Folder, $name
        $null = [System.IO.Directory]::CreateDirectory((ConvertTo-ExtendedLengthPath $outputFolder))
        $consolePath = '{0}\SrumECmd-{1}' -f $Run.WorkingFolder, $name
        $toolRun = Invoke-ToolProcess -Run $Run -ToolName 'SrumECmd' -ProgramPath $Run.Tools['SrumECmd'].Path `
            -Arguments (Get-SrumArgument -DatabasePath $database.ReadPath -OutputFolder $outputFolder -TemporaryFolder $Run.WorkingFolder) `
            -WorkingFolder $Run.WorkingFolder -StandardOutputPath ($consolePath + '.out') -StandardErrorPath ($consolePath + '.err')

        $elapsed = [System.Diagnostics.Stopwatch]::StartNew()
        $csv = Read-SrumCsv -Folder $outputFolder
        $judgement = Get-SrumJudgement -Tables $SrumTables -Csv $csv -Console (Read-ToolConsole -ToolRun $toolRun -Patterns $patterns) -ToolRun $toolRun
        $Run.ToolJudgements += @{ File = $database; Judgement = $judgement }
        $lines = @($database.InputPath)
        foreach ($table in $SrumTables) {
            if (-not $table['Read'] -or -not $csv.ContainsKey($table['Name'])) { continue }
            $read = $csv[$table['Name']]
            $output = New-ToolOutput -File $database -Reading $database.Role -ToolRun $toolRun -OutputFile (Get-PathInRunFolder -RunFolder $Run.Folder -Path $read.Path)
            $output.Lines = $read.Rows.Count + $read.Problems.Count
            $output.Kept = $read.Rows.Count
            $output.Problems = $read.Problems
            $Run.ToolOutputs += $output
            foreach ($row in $read.Rows) {
                $records.Add((New-ToolRecord -Tool 'SrumECmd' -File $database -OutputFile $output.OutputFile -Line $row.Line -Values $row.Values `
                    -TimeKey 'EndTime' -TimeForm $read.Form['Times']['EndTime'] -NoTime $read.Form['NoTime']))
            }
            $lines += '{0}: {1} rows read, {2} problems' -f $output.OutputFile, (Format-Count $output.Kept), (Format-Count $read.Problems.Count)
        }
        $lines += 'read in {0} s' -f $elapsed.Elapsed.TotalSeconds.ToString('0.0', [Globalization.CultureInfo]::InvariantCulture)
        Write-RunLogField 'SRUM database' ($lines -join "`n")
    }
    $Run.ToolRecords['SrumECmd'] = $records.ToArray()
}
