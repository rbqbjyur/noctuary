# SPDX-License-Identifier: 0BSD
# Copyright (C) 2026 by outis
#
# Functions of noctuary, read by noctuary.ps1; not a script to run.

# The Recycle Bin $I files read with RBCmd, one process a folder, from the
# copies staging made of them alone: RBCmd lists each file below a deleted
# folder ($R...) that lies beside its $I file as a row of that $I file's own (a
# run). What is said of RBCmd here is the knowledge base's, of 2026.11.0's .NET
# 10 build, with its grade.

function Get-RecycleBinArgument {
    # The arguments of one RBCmd process: every file in the folder and in those
    # below it whose name begins $I (inferred), as CSV, its only form. \\?\: a
    # name that ends in a dot or a space is read only so (run); -q: no block of
    # lines for each file (inferred), which would hold names out of the evidence;
    # --co false: no console log file (ADR 0009). Pure.
    param([string]$Folder, [string]$OutputFolder)
    @('-d', (ConvertTo-ExtendedLengthPath $Folder), '--csv', $OutputFolder, '--dt', 'yyyy-MM-ddTHH:mm:ss.fffffff', '-q', '--co', 'false')
}

function Read-RecycleBinCsv {
    # What one process wrote: Read-ToolCsvFolder's result for its one table,
    # $null where it wrote no CSV. A CSV that could not be read has no rows and
    # says why; nothing is thrown.
    param([string]$Folder)
    try {
        $csv = Read-ToolCsvFolder -Folder $Folder -Forms @($ToolCsvForms | Where-Object { $_['Tool'] -ceq 'RBCmd' })
        return $csv['deleted items']
    } catch {
        return @{ Rows = @(); Problems = @('it could not be read: {0}' -f (Get-ErrorMessage $_.Exception)); Form = $null; Times = @{}; Path = $null }
    }
}

function Get-RecycleBinConsoleFinding {
    # What RBCmd's console says of the files: @{ Failed; Reasons; Problems }.
    #   Failed   - each path under 'Failed files' to whether RBCmd read it in
    #              part, and so wrote a row for it all the same (run)
    #   Reasons  - each path another line names to the first such line's reason
    #   Problems - what does not account for the files given (-Paths): a count
    #              that is another, a line that names none of them, a line on a
    #              file of no known form with none failed for it
    # RBCmd counts as processed what it found less what it lists as failed
    # (inferred), a file read in part among the failed. Its line on a file of no
    # known form names no file (run): where there are as many as files failed for
    # no other reason, it is their reason. Pure.
    param([hashtable]$Console, [string[]]$Paths)
    $ordinal = [System.StringComparer]::Ordinal
    $failed = New-Object 'System.Collections.Generic.Dictionary[string,bool]' -ArgumentList $ordinal
    $reasons = New-Object 'System.Collections.Generic.Dictionary[string,string]' -ArgumentList $ordinal
    $given = New-Object 'System.Collections.Generic.HashSet[string]' -ArgumentList $ordinal
    foreach ($path in $Paths) { $null = $given.Add($path) }
    $pathOf = Get-ConsolePathMap -Console $Console -Shows @('a failed file', 'a problem in a file', 'a file not opened', 'a file not processed', 'an empty file') -Paths $Paths
    foreach ($entry in $Console.Groups['a failed file']) { $failed[$pathOf[$entry['path']]] = $entry.ContainsKey('partly') }
    foreach ($shows in @('a problem in a file', 'a file not opened', 'a file not processed')) {
        foreach ($named in $Console.Groups[$shows]) { if (-not $reasons.ContainsKey($pathOf[$named['path']])) { $reasons[$pathOf[$named['path']]] = $named['reason'] } }
    }
    foreach ($named in $Console.Groups['an empty file']) { $reasons[$pathOf[$named['path']]] = 'it is empty' }
    $problems = @()
    $noReason = @($failed.Keys | Where-Object { -not $reasons.ContainsKey($_) })
    if ($Console.Shown['no known form'] -gt $noReason.Count) { $problems += 'RBCmd met a file of no known form and lists none as failed for it' }
    if ($Console.Shown['no known form'] -eq $noReason.Count) { foreach ($path in $noReason) { $reasons[$path] = 'it does not begin as a Recycle Bin file' } }

    $found = @($Console.Groups['found'])
    if ($found.Count -ne 1) { $problems += 'RBCmd does not say once how many files it found' }
    elseif ([long]$found[0]['found'] -ne $Paths.Count) {
        $problems += 'RBCmd found {0} files where it was given {1}' -f (Format-Count $found[0]['found']), (Format-Count $Paths.Count)
    }
    $processed = @($Console.Groups['processed'])
    if ($processed.Count -ne 1) { $problems += 'RBCmd does not say once how many files it processed' }
    elseif ([long]$processed[0]['of'] -ne $Paths.Count -or [long]$processed[0]['read'] -ne $Paths.Count - $failed.Count) {
        $problems += 'RBCmd says it processed {0} of {1} files and lists {2} as failed, of {3} it was given' -f
            (Format-Count $processed[0]['read']), (Format-Count $processed[0]['of']), (Format-Count $failed.Count), (Format-Count $Paths.Count)
    }
    $ofNoFile = @(@($failed.Keys) + @($reasons.Keys) | Where-Object { -not $given.Contains($_) } | Select-Object -Unique)
    if ($ofNoFile.Count -gt 0) {
        $problems += 'files RBCmd''s console names that it was not given: {0}, the first: {1}' -f (Format-Count $ofNoFile.Count), (ConvertTo-QuotedConsoleLine -Line $ofNoFile[0])
    }
    return @{ Failed = $failed; Reasons = $reasons; Problems = $problems }
}

function Get-RecycleBinRowProblem {
    # What is wrong with one file's rows (-Rows, one at least, in the CSV's
    # order), a text each. The first is the file's own; any other is of a file
    # below the deleted folder beside it, with that folder's path before its own
    # and the same deletion time (a run). Pure.
    param([object[]]$Rows)
    $own = $Rows[0].Values
    # The first bytes decide (inferred): the older INFO2 form has rows of its own.
    if ($own['FileType'] -cne '$I') { return 'RBCmd read it as another file than a $I file' }
    $below = $own['FileName'] + '\'
    $ofNothing = @($Rows | Select-Object -Skip 1 | Where-Object {
        $_.Values['FileType'] -cne '$I' -or $_.Values['DeletedOn'] -cne $own['DeletedOn'] -or -not $_.Values['FileName'].StartsWith($below, [StringComparison]::Ordinal)
    })
    if ($ofNothing.Count -gt 0) { 'RBCmd wrote more than one row for it, and not of a deleted folder''s files: {0}' -f (Format-Count $Rows.Count) }
}

function Get-RecycleBinSilentProblem {
    # What shows that a file RBCmd reports nothing on was not read whole, by its
    # own row's FileName and its size: RBCmd passes zeros in it in silence
    # (run). A file of Windows 10 and later has 28 bytes, then its path in two
    # bytes a character with a NUL after it, and ends there: so in each of 24,
    # none known to be damaged (inferred). One of an earlier Windows has 544
    # bytes whatever its path (inferred), so there only a path that is missing
    # shows. Pure.
    param([string]$FileName, [long]$Length)
    if ($FileName.Length -eq 0) { return 'it is not shown to be read whole: it has no path' }
    $wholeLength = 28 + 2 * ($FileName.Length + 1)
    if ($Length -ne 544 -and $Length -ne $wholeLength) {
        'it is not shown to be read whole: it has {0} bytes, and a path of {1} characters makes {2}' -f (Format-Count $Length), (Format-Count $FileName.Length), (Format-Count $wholeLength)
    }
}

function Get-RecycleBinJudgement {
    # Each file's judgement from what one RBCmd process wrote: @{ Judgements;
    # RunProblems }, Judgements @{ File; Judgement } in the order of -Files,
    # RunProblems what is wrong and can be put to no one file: with any, no file
    # of the process has a Pass, and one with nothing else against it says so.
    #   -Files   - records with a ReadPath and a Length; a row is a file's where its
    #              SourceName is that very path (RBCmd keeps \\?\: run)
    #   -Csv     - what Read-RecycleBinCsv gives
    #   -Console - what Read-ToolConsole gives
    # A PASS rests on RBCmd listing the file as no failed one and on its row. It
    # exits 0 with a file cut short, whose row it writes out with the path cut,
    # and with one it does not know (both run), and passes one with zeros in it in
    # silence. Pure.
    param([object[]]$Files, [hashtable]$Csv, [hashtable]$Console, [hashtable]$ToolRun)
    $judgements = New-Object 'System.Collections.Generic.List[object]'
    $runProblems = New-Object 'System.Collections.Generic.List[string]'
    foreach ($problem in @(Get-ToolRunProblem -ToolRun $ToolRun)) { $runProblems.Add($problem) }
    if ($ToolRun.Outcome -eq 'not started') {
        return @{ Judgements = @(New-NotStartedJudgement -Tool 'RBCmd' -Files $Files -Problem $runProblems[0]); RunProblems = @() }
    }

    $ofConsole = New-ToolJudgement -Tool 'RBCmd'
    Add-ConsoleJudgement -Judgement $ofConsole -Console $Console -Patterns @(Get-ToolConsolePattern -Tool 'RBCmd') -UnknownIsProblem $true
    $finding = Get-RecycleBinConsoleFinding -Console $Console -Paths @($Files | ForEach-Object { $_.ReadPath })
    foreach ($problem in $ofConsole.Problems.ToArray() + $finding.Problems) {
        $runProblems.Add((Add-ToolName -Tool 'RBCmd' -Problem $problem))
    }
    $rowsByPath = New-Object 'System.Collections.Generic.Dictionary[string,object]' -ArgumentList ([System.StringComparer]::Ordinal)
    foreach ($file in $Files) { $rowsByPath[$file.ReadPath] = New-Object 'System.Collections.Generic.List[object]' }
    if ($null -ne $Csv) {
        if ($Csv.Problems.Count -gt 0) {
            $runProblems.Add(('RBCmd: its CSV is not of the form tested: problems: {0}, the first: {1}' -f (Format-Count $Csv.Problems.Count), $Csv.Problems[0]))
        }
        $ofNoFile = New-Object 'System.Collections.Generic.List[object]'
        foreach ($row in $Csv.Rows) {
            if ($rowsByPath.ContainsKey($row.Values['SourceName'])) { $rowsByPath[$row.Values['SourceName']].Add($row) } else { $ofNoFile.Add($row) }
        }
        if ($ofNoFile.Count -gt 0) {
            $runProblems.Add(('RBCmd: rows of its CSV that name no file it was given: {0}, the first: line {1}' -f (Format-Count $ofNoFile.Count), (Format-Count $ofNoFile[0].Line)))
        }
    }

    foreach ($file in $Files) {
        $judgement = New-ToolJudgement -Tool 'RBCmd'
        $judgements.Add(@{ File = $file; Judgement = $judgement })
        $path = $file.ReadPath
        $rows = $rowsByPath[$path]
        $reason = ''
        if ($finding.Reasons.ContainsKey($path)) { $reason = ': ' + (ConvertTo-QuotedConsoleLine -Line $finding.Reasons[$path]) }
        $isRefused = $false
        if ($finding.Failed.ContainsKey($path)) {
            $isRefused = -not $finding.Failed[$path]
            if ($isRefused) { $judgement.Problems.Add('RBCmd did not read it' + $reason) } else { $judgement.Problems.Add('RBCmd could not read all of it' + $reason) }
        } elseif ($reason -ne '') {
            $judgement.Problems.Add('RBCmd reports a problem in it' + $reason)
        }
        if ($rows.Count -eq 0) {
            if (-not $isRefused) { $judgement.Problems.Add('RBCmd wrote no row for it') }
        } else {
            foreach ($problem in @(Get-RecycleBinRowProblem -Rows $rows.ToArray())) { $judgement.Problems.Add($problem) }
            if ($judgement.Problems.Count -eq 0) {
                foreach ($problem in @(Get-RecycleBinSilentProblem -FileName $rows[0].Values['FileName'] -Length $file.Length)) { $judgement.Problems.Add('RBCmd reports no error in it, but ' + $problem) }
            }
            if ($rows.Count -gt 1 -and $judgement.Problems.Count -eq 0) {
                $judgement.Logged.Add(('files RBCmd lists below the deleted folder beside it: {0}' -f (Format-Count ($rows.Count - 1))))
            }
        }
        if ($judgement.Problems.Count -gt 0) { continue }
        if ($runProblems.Count -eq 0) { $judgement.Pass = 'RBCmd wrote it out and reported no error in it' }
        else { $judgement.Problems.Add('whether it was read whole is not known: the RBCmd process that read it has a problem put to no one file') }
    }
    return @{ Judgements = $judgements.ToArray(); RunProblems = $runProblems.ToArray() }
}

function Get-RecycleBinRecord {
    # One process's rows as records, each of the file its SourceName is the path
    # of, whether or not that file passes; a row that names none is left out. No
    # record is left out by the date window. DeletedOn, the record's time, is when
    # the item was deleted, in UTC (inferred). The file's own row is its first; a
    # record says nothing of a SID, which only the folder the file lay in tells
    # (HostPath of its File).
    param([object[]]$Files, [hashtable]$Csv, [string]$OutputFile, $DateWindow)
    $fileByPath = New-Object 'System.Collections.Generic.Dictionary[string,object]' -ArgumentList ([System.StringComparer]::Ordinal)
    foreach ($file in $Files) { $fileByPath[$file.ReadPath] = $file }
    foreach ($row in $Csv.Rows) {
        if (-not $fileByPath.ContainsKey($row.Values['SourceName'])) { continue }
        $record = New-ToolRecord -Tool 'RBCmd' -File $fileByPath[$row.Values['SourceName']] -OutputFile $OutputFile -Line $row.Line -Values $row.Values -TimeKey 'DeletedOn' -Times $Csv.Times
        Set-RecordWindowPlacement -Record $record -DateWindow $DateWindow
        $record
    }
}

function Invoke-RecycleBinReading {
    # The step 'reading the Recycle Bin files': RBCmd over each folder that holds
    # $I files with a ReadPath, one after another, each row a record of
    # $Run.ToolRecords['RBCmd'] and each file judged. A volume's folder of one
    # account is a folder of its own in the working folder, so two files of one
    # name stay apart. A process that fails is judged with its files, and the
    # others still run.
    param([hashtable]$Run)
    if (-not $Run.Tools.ContainsKey('RBCmd')) { return }
    $files = @($Run.FilesToRead | Where-Object { $_.Role -ceq 'Recycle Bin $I file' -and $null -ne $_.ReadPath })
    if ($files.Count -eq 0) { return }
    Initialize-ParserFolder -Run $Run -ToolName 'RBCmd'
    $batches = @(Split-FileByFolder -Files $files)
    Write-RunLogField 'Recycle Bin' ('$I files: {0}, RBCmd processes: {1}' -f (Format-Count $files.Count), (Format-Count $batches.Count))
    $patterns = @(Get-ToolConsolePattern -Tool 'RBCmd')
    $records = New-Object 'System.Collections.Generic.List[object]'
    $number = 0
    foreach ($batch in $batches) {
        $number++
        $name = '{0}-RecycleBin' -f $number
        $outputFolder = '{0}\native\RBCmd\{1}' -f $Run.Folder, $name
        $null = [System.IO.Directory]::CreateDirectory((ConvertTo-ExtendedLengthPath $outputFolder))
        $consolePath = '{0}\RBCmd-console\{1}' -f $Run.WorkingFolder, $name
        $toolRun = Invoke-ToolProcess -Run $Run -ToolName 'RBCmd' -ProgramPath $Run.Tools['RBCmd'].Path `
            -Arguments (Get-RecycleBinArgument -Folder $batch.Folder -OutputFolder $outputFolder) -WorkingFolder $Run.WorkingFolder `
            -StandardOutputPath ($consolePath + '.out') -StandardErrorPath ($consolePath + '.err')
        $console = Read-ToolConsole -ToolRun $toolRun -Patterns $patterns
        # Read whatever the process's end was (ADR 0009): what it wrote counts.
        $csv = Read-RecycleBinCsv -Folder $outputFolder
        $said = 'no CSV file, of {0} $I files' -f (Format-Count $batch.Files.Count)
        if ($null -ne $csv) {
            $outputFile = 'native\RBCmd\{0}' -f $name
            if ($null -ne $csv.Path) { $outputFile = Get-PathInRunFolder -RunFolder $Run.Folder -Path $csv.Path }
            $ofProcess = @(Get-RecycleBinRecord -Files $batch.Files.ToArray() -Csv $csv -OutputFile $outputFile -DateWindow $Run.DateWindow)
            $output = New-ToolOutput -File $null -Reading 'Recycle Bin $I file' -ToolRun $toolRun -OutputFile $outputFile
            $output.Lines = $csv.Rows.Count + $csv.Problems.Count
            $output.Kept = $ofProcess.Count
            $output.Problems = $csv.Problems
            $Run.ToolOutputs += $output
            $records.AddRange([object[]]$ofProcess)
            $said = "{0}, of {1} `$I files`nrows: {2}, kept: {3}" -f $outputFile, (Format-Count $batch.Files.Count), (Format-Count $csv.Rows.Count), (Format-Count $ofProcess.Count)
        }
        Write-RunLogField 'Tool output' $said
        $judged = Get-RecycleBinJudgement -Files $batch.Files.ToArray() -Csv $csv -Console $console -ToolRun $toolRun
        $Run.ToolJudgements += $judged.Judgements
        $Run.ToolProblems += $judged.RunProblems
    }
    $Run.ToolRecords['RBCmd'] = $records.ToArray()
}
