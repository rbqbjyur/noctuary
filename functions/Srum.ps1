# SPDX-License-Identifier: 0BSD
# Copyright (C) 2026 by outis
#
# Functions of noctuary, read by noctuary.ps1; not a script to run.

# Change t-srum: the SRUM databases read with SrumECmd, one process a database.
# It works on a copy of the database, into which it replays the transaction
# logs beside it. Three of its tables are read ($SrumTables): the application
# timeline, which tells the account a program ran as, and application resource
# use and network use, which show that a program was used (ProgramUses.ps1).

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
    # says that SrumECmd reported none lost of the tables noctuary reads, not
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
    if ($judgement.Problems.Count + $judgement.PartsRead.Count + $judgement.FileParts.Count -eq 0) { $judgement.Pass = 'SrumECmd reported no row lost of the tables noctuary reads' }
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
    # $Run.ToolOutputs, $Run.ToolRecords and $Run.ToolJudgements, the rows of use
    # as read into $Run.SrumUseTables. What fails is in its judgement and the
    # others still run. The date window leaves no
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
            if ($table['Name'] -cne 'AppTimelineProvider') {
                $Run.SrumUseTables += @{ File = $database; Table = $table['Name']; OutputFile = $output.OutputFile; Read = $read }
            } else {
                foreach ($row in $read.Rows) {
                    $records.Add((New-ToolRecord -Tool 'SrumECmd' -File $database -OutputFile $output.OutputFile -Line $row.Line -Values $row.Values `
                        -TimeKey 'EndTime' -Times $read.Times))
                }
            }
            $lines += '{0}: {1} rows read, {2} problems' -f $output.OutputFile, (Format-Count $output.Kept), (Format-Count $read.Problems.Count)
        }
        $lines += 'read in {0} s' -f $elapsed.Elapsed.TotalSeconds.ToString('0.0', [Globalization.CultureInfo]::InvariantCulture)
        Write-RunLogField 'SRUM database' ($lines -join "`n")
    }
    $Run.ToolRecords['SrumECmd'] = $records.ToArray()
}

# Change r2-srum: the account a program ran as, from SRUM's application
# timeline, on a start whose own records do not say. The rule is the knowledge
# base's (at 2473a56c, inferred; Windows 10 1709 to Windows 11).

function Get-StartFileName {
    # The file name of the program a Prefetch run is of, from its record's
    # fields; '' where the file does not settle it. Prefetch keeps 29
    # characters of a name, so one that long may be cut, and is taken from the
    # path instead, where the file's hash proves that. Pure.
    param([System.Collections.Generic.Dictionary[string, object]]$Fields)
    $name = ''
    $path = ''
    $null = $Fields.TryGetValue('ExecutableName', [ref]$name)
    if (-not $Fields.ContainsKey('NameAtLimit')) { return [string]$name }
    if (-not $Fields.TryGetValue('FullPath', [ref]$path) -or $Fields['PathValidated'] -cne 'True') { return '' }
    return $path.Substring($path.LastIndexOf('\') + 1)
}

function Get-SrumUseByProgram {
    # The application timeline's rows of each program of -Names, any letter
    # case: a Dictionary of its name to @{ Sid; Several; Uses }. Uses holds
    # each row (New-ToolRecord) that names an account, in the table's order;
    # Sid is the first one's, and Several says that another has another. A row
    # names its program by its file name alone or, an app package's, in six
    # parts, the third being the file's name; the services svchost.exe runs can
    # follow it, each in square brackets. One with no SID is left out. Pure.
    param([object[]]$Records, [System.Collections.Generic.HashSet[string]]$Names)
    $useOf = [System.Collections.Generic.Dictionary[string, object]]::new([StringComparer]::OrdinalIgnoreCase)
    # No call a row: a table holds twenty thousand.
    foreach ($record in $Records) {
        $values = $record['Values']
        $name = $values['ExeInfo'] # Get-TimelineFileName, without a call
        if ($name.IndexOf('!') -ge 0) {
            $parts = $name.Split('!')
            if ($parts.Length -eq 6) { $name = $parts[2] }
        } elseif ($name.EndsWith(']', [StringComparison]::Ordinal)) {
            $end = $name.IndexOf('.exe [', [StringComparison]::OrdinalIgnoreCase)
            if ($end -gt 0) { $name = $name.Substring(0, $end + 4) }
        }
        if ($values['Sid'].Length -eq 0 -or -not $Names.Contains($name)) { continue }
        if (-not $useOf.ContainsKey($name)) {
            $useOf[$name] = @{ Sid = $values['Sid']; Several = $false; Uses = [System.Collections.Generic.List[object]]::new() }
        }
        $use = $useOf[$name]
        $use['Uses'].Add($record)
        if (-not [string]::Equals($use['Sid'], $values['Sid'], [StringComparison]::OrdinalIgnoreCase)) { $use['Several'] = $true }
    }
    return ,$useOf
}

function Find-SrumUseAt {
    # The first of -Uses (Get-SrumUseByProgram) whose period, DurationMs before
    # its EndTime to its EndTime, holds -Time; $null for none. A row whose end
    # or duration cannot be read holds no time. Pure.
    param($Uses, [DateTime]$Time)
    foreach ($use in $Uses) {
        $duration = [long]0
        if ($null -eq $use['TimeUtc'] -or $use['TimeUtc'] -lt $Time) { continue }
        if (-not [long]::TryParse($use['Values']['DurationMs'], [Globalization.NumberStyles]::None, [Globalization.CultureInfo]::InvariantCulture, [ref]$duration)) { continue }
        if (($use['TimeUtc'] - $Time).TotalMilliseconds -le $duration) { return $use }
    }
    return $null
}

function Invoke-SrumAccount {
    # The step 'taking accounts from SRUM': on each row of a process's start
    # that no event or BAM value is part of, so that nothing says what account
    # the program ran as, the SID SRUM's application timeline gives, as a
    # cross-reference to the row of SRUM's it is from. Only where one row's
    # period holds the start and every row of that program, in every database
    # of the input, is of that one account: SRUM names a program by its file
    # name alone, and the period by itself gave wrong accounts. So a database
    # that did not pass ends the step: a row it lost could be another account's.
    # It is never the account the row is put down to. What was given, and why
    # not, is in the run log.
    param([hashtable]$Run)
    $databases = @($Run.FilesToRead | Where-Object { $_.Role -ceq 'SRUM database' })
    if ($databases.Count -eq 0) { return }
    $notPassed = @($databases | Where-Object {
            $database = $_
            @($Run.FileOutcomes | Where-Object { [object]::ReferenceEquals($_.File, $database) -and $_.Status -ceq 'PASS' }).Count -eq 0
        })
    if ($notPassed.Count -gt 0) {
        Write-RunLogField 'SRUM accounts' (@("none taken: a row SrumECmd lost could be another account's",
                ('databases not passed: {0} of {1}' -f (Format-Count $notPassed.Count), (Format-Count $databases.Count))) -join "`n")
        return
    }

    $starts = [System.Collections.Generic.List[object]]::new() # each @{ Row; Name }
    $names = [System.Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
    $counts = [ordered]@{
        'given one, by its file name alone' = 0
        'not given, its file name or its time in UTC not known' = 0
        'not given, no row of it in SRUM names an account' = 0
        'not given, its rows in SRUM are of several accounts' = 0
        'not given, its rows in SRUM are of an OpenSSH connection''s own account' = 0
        'not given, no row''s period holds the start' = 0
    }
    foreach ($row in $Run['Rows']) {
        if ($row['Actions'] -cnotcontains 'process created') { continue }
        $prefetchRun = $null
        $isSaid = $false
        foreach ($record in $row['Records']) {
            if ($record['EventId'] -ge 0 -or $record['Kinds'] -ccontains 'BAM value') { $isSaid = $true }
            elseif ($null -eq $prefetchRun -and $record['Kinds'] -ccontains 'Prefetch run') { $prefetchRun = $record }
        }
        if ($isSaid -or $null -eq $prefetchRun) { continue }
        $name = Get-StartFileName -Fields $prefetchRun['Fields']
        if ($name.Length -eq 0 -or $null -eq $row['Time'] -or -not $row['TimeKnownUtc']) { $name = '' } else { $null = $names.Add($name) }
        $starts.Add(@{ Row = $row; Name = $name })
    }

    $useOf = Get-SrumUseByProgram -Records $Run.ToolRecords['SrumECmd'] -Names $names
    foreach ($start in $starts) {
        if ($start['Name'].Length -eq 0) { $counts['not given, its file name or its time in UTC not known']++; continue }
        if (-not $useOf.ContainsKey($start['Name'])) { $counts['not given, no row of it in SRUM names an account']++; continue }
        $program = $useOf[$start['Name']]
        if ($program['Several']) { $counts['not given, its rows in SRUM are of several accounts']++; continue }
        if ($program['Sid'].StartsWith($SrumUse['ConnectionSid'], [StringComparison]::OrdinalIgnoreCase)) {
            $counts['not given, its rows in SRUM are of an OpenSSH connection''s own account']++
            continue
        }
        $use = Find-SrumUseAt -Uses $program['Uses'] -Time $start['Row']['Time']
        if ($null -eq $use) { $counts['not given, no row''s period holds the start']++; continue }
        $fields = [System.Collections.Generic.Dictionary[string, object]]::new()
        $fields[$SrumUse['SidField']] = $use['Values']['Sid']
        # No record of $Run.Records, so it has no place there.
        $record = New-KeptRecord -Id -1 -Kinds $SrumUse['RecordKind'] -Fields $fields -File $use['File'] -OutputFile $use['OutputFile'] -Line $use['Line']
        Add-RowCrossReference -Row $start['Row'] -Entry @{
            Record = $record; RecordKind = $SrumUse['RecordKind']; Via = $SrumUse['Via']; Brings = [string[]]@($SrumUse['SidField'])
        }
        $counts['given one, by its file name alone']++
    }

    $Run.SrumAccounts = $counts['given one, by its file name alone']
    $lines = @('starts whose records give no account they ran as: {0}' -f (Format-Count $starts.Count))
    foreach ($count in $counts.GetEnumerator()) { if ($count.Value -gt 0) { $lines += '{0}: {1}' -f $count.Key, (Format-Count $count.Value) } }
    Write-RunLogField 'SRUM accounts' ($lines -join "`n")
}
