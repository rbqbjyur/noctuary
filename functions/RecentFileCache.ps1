# SPDX-License-Identifier: 0BSD
# Copyright (C) 2026 by outis
#
# Functions of noctuary, read by noctuary.ps1; not a script to run.

# Change t-recentfilecache: each RecentFileCache.bcf read with
# RecentFileCacheParser, one process a file, and judged by the one JSON object
# it writes. What is said of the tool and the file here is the knowledge
# base's at c8e0cc4f, for 2026.11.0, with its grade.

function Get-RecentFileCacheArgument {
    # RecentFileCacheParser's arguments for one file. JSON, since the CSV shows
    # neither a wrong checksum nor an entry that could not be read (inferred);
    # --co false: no console log file (ADR 0009). Pure.
    param([string]$Path, [string]$OutputFolder)
    return @('-f', $Path, '--json', $OutputFolder, '--co', 'false')
}

function Read-RecentFileCacheOutput {
    # The lines of one JSON file RecentFileCacheParser wrote, each as
    # @{ Line; Values; Problem }: its number from 1, then what
    # ConvertFrom-ToolOutputLine gives. A file that cannot be read gives one
    # line that says why; nothing is thrown.
    param([string]$Path)
    try {
        $lines = [System.IO.File]::ReadAllLines((ConvertTo-ExtendedLengthPath $Path), [System.Text.Encoding]::UTF8)
    } catch {
        return @{ Line = 1; Values = $null; Problem = ('it could not be read: {0}' -f (Get-ErrorMessage $_.Exception)) }
    }
    $lineReader = New-ToolLineReader -Tool 'RecentFileCacheParser' -Keys $ToolOutputKeys
    $number = 0
    foreach ($line in $lines) {
        $number++
        $read = ConvertFrom-ToolOutputLine -Line $line -LineReader $lineReader
        @{ Line = $number; Values = $read.Values; Problem = $read.Problem }
    }
}

function Get-RecentFileCacheJudgement {
    # The judgement of one file from what its process wrote: -Lines, as
    # Read-RecentFileCacheOutput gives them; -Console, by the tool's rows of
    # $ToolConsoleLines; -ToolRun, how the process ended. A PASS rests on the
    # checksum, which covers every other byte of the file (inferred), and on
    # the tool naming no entry it could not read; exit code 0 also stands for a
    # file refused or read in part (inferred). The console's other lines are
    # not judged: the names out of the file are among them. Pure.
    param([object[]]$Lines, [hashtable]$Console, [hashtable]$ToolRun)
    $judgement = New-ToolJudgement -Tool 'RecentFileCacheParser'
    foreach ($runProblem in @(Get-ToolRunProblem -ToolRun $ToolRun)) { $judgement.Problems.Add($runProblem) }
    if ($ToolRun.Outcome -eq 'not started') { return $judgement }
    Add-ConsoleJudgement -Judgement $judgement -Console $Console -Patterns @(Get-ToolConsolePattern -Tool 'RecentFileCacheParser') -UnknownIsProblem $false

    if ($Lines.Count -eq 0) {
        $problem = 'RecentFileCacheParser wrote nothing for it'
        $refusals = $Console.Groups['a file not read']
        if ($refusals.Count -gt 0) { $problem += ': {0}' -f $refusals[0]['reason'] }
        $judgement.Problems.Add($problem)
    } elseif ($Lines.Count -gt 1) {
        $judgement.Problems.Add(('RecentFileCacheParser wrote {0} lines for it' -f (Format-Count $Lines.Count)))
    } elseif ($null -ne $Lines[0].Problem) {
        $judgement.Problems.Add(('its output is not of the form tested: {0}' -f $Lines[0].Problem))
    } else {
        $values = $Lines[0].Values
        $parseErrors = @($values['ParseErrors'])
        if ($values['ParsingError'] -or -not $values['ChecksumValid'] -or $parseErrors.Count -gt 0) {
            if ($parseErrors.Count -gt 0) {
                $problem = 'RecentFileCacheParser reports: {0}' -f $parseErrors[0]
                if ($parseErrors.Count -gt 1) { $problem += '; and {0} more' -f (Format-Count ($parseErrors.Count - 1)) }
            } elseif (-not $values['ChecksumValid']) {
                $problem = 'its checksum is not right'
            } else {
                $problem = 'RecentFileCacheParser reports a parsing error and names none'
            }
            $judgement.Problems.Add($problem)
        }
    }
    if ($judgement.Problems.Count -eq 0) { $judgement.Pass = 'its checksum is right and RecentFileCacheParser read each entry' }
    return $judgement
}

function Complete-RecentFileCacheReading {
    # Takes in what one process wrote into its output folder: a record of
    # $Run.ToolOutputs a JSON file, a record of $Run.ToolRecords a JSON object,
    # all its names in it, and the file's judgement. The JSON's name begins
    # with the tool's own time stamp, so the folder is listed. A record is kept
    # where the file fails, too.
    param([hashtable]$Run, [hashtable]$File, [hashtable]$ToolRun, [string]$OutputFolder)
    $paths = [string[]]@([System.IO.Directory]::GetFiles((ConvertTo-ExtendedLengthPath $OutputFolder), '*.json') | ForEach-Object {
        [System.IO.Path]::Combine($OutputFolder, [System.IO.Path]::GetFileName($_))
    })
    [Array]::Sort($paths, [System.StringComparer]::Ordinal)
    $lines = @()
    $said = @($File.InputPath)
    foreach ($path in $paths) {
        $output = New-ToolOutput -File $File -Reading $File.Role -ToolRun $ToolRun -OutputFile (Get-PathInRunFolder -RunFolder $Run.Folder -Path $path)
        $Run.ToolOutputs += $output
        $names = 0
        foreach ($line in @(Read-RecentFileCacheOutput -Path $path)) {
            $lines += $line
            $output.Lines++
            if ($null -ne $line.Problem) { $output.Problems += '{0}: {1}' -f $line.Line, $line.Problem; continue }
            # No time is known in the file itself (inferred), and the JSON's
            # three are those of the copy the tool read.
            $record = New-ToolRecord -Tool 'RecentFileCacheParser' -File $File -OutputFile $output.OutputFile -Line $line.Line -Values $line.Values -TimeKey $null
            if ($null -ne $Run.DateWindow) { $record.WindowPlacement = 'NoTime' }
            $output.Kept++
            $names += @($line.Values['FileNames']).Count
            $Run.ToolRecords['RecentFileCacheParser'] += @($record)
        }
        $said += '{0}: {1} lines, {2} kept, {3} not read; names of programs: {4}' -f $output.OutputFile, (Format-Count $output.Lines),
            (Format-Count $output.Kept), (Format-Count $output.Problems.Count), (Format-Count $names)
    }
    if ($paths.Count -eq 0) { $said += 'no output' }
    Write-RunLogField 'Tool output' ($said -join "`n")
    $console = Read-ToolConsole -ToolRun $ToolRun -Patterns @(Get-ToolConsolePattern -Tool 'RecentFileCacheParser')
    $Run.ToolJudgements += @{ File = $File; Judgement = (Get-RecentFileCacheJudgement -Lines $lines -Console $console -ToolRun $ToolRun) }
}

function Invoke-RecentFileCacheReading {
    # The step 'reading the RecentFileCache files': RecentFileCacheParser over
    # each such file that has a ReadPath, one after another: a host has one,
    # and one more below Windows.old. A process that fails is judged with its
    # file, and the others still run.
    param([hashtable]$Run)
    if (-not $Run.Tools.ContainsKey('RecentFileCacheParser')) { return }
    $files = @($Run.FilesToRead | Where-Object { $null -ne $_.ReadPath -and $_.Tools -ccontains 'RecentFileCacheParser' })
    if ($files.Count -eq 0) { return }
    if ($null -eq $Run.WorkingFolder) {
        $Run.WorkingFolder = New-WorkingFolder -TempFolder ([System.IO.Path]::GetTempPath()) -StartUtc $Run.StartUtc -InputPath $Run.Intake.InputPath
        Write-RunLogField 'Working folder' $Run.WorkingFolder
    }
    $consoleFolder = '{0}\RecentFileCacheParser-console' -f $Run.WorkingFolder
    $null = [System.IO.Directory]::CreateDirectory($consoleFolder)
    $Run.ToolRecords['RecentFileCacheParser'] = @()
    $number = 0
    foreach ($file in $files) {
        $number++
        $name = '{0}-{1}' -f $number, $file.ReadPath.Substring($file.ReadPath.LastIndexOf('\') + 1)
        $outputFolder = '{0}\native\RecentFileCacheParser\{1}' -f $Run.Folder, $name
        $null = [System.IO.Directory]::CreateDirectory((ConvertTo-ExtendedLengthPath $outputFolder))
        $toolRun = Invoke-ToolProcess -Run $Run -ToolName 'RecentFileCacheParser' -ProgramPath $Run.Tools['RecentFileCacheParser'].Path `
            -Arguments (Get-RecentFileCacheArgument -Path $file.ReadPath -OutputFolder $outputFolder) -WorkingFolder $Run.WorkingFolder `
            -StandardOutputPath ('{0}\{1}.out' -f $consoleFolder, $name) -StandardErrorPath ('{0}\{1}.err' -f $consoleFolder, $name)
        Complete-RecentFileCacheReading -Run $Run -File $file -ToolRun $toolRun -OutputFolder $outputFolder
    }
}
