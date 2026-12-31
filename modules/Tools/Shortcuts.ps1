# SPDX-License-Identifier: 0BSD
# Copyright (C) 2026 by outis
#
# Functions of noctuary, read by noctuary.ps1; not a script to run.

# The shortcut files read with LECmd, one process for a user profile's and one
# for the Start menu's, and what each file's PASS rests on: a line of its own
# in LECmd's JSON, and no problem that LECmd reports in it. What is said of
# LECmd here is the knowledge base's, of 2026.11.0's .NET 10 build, with its
# grade.

function Get-ShortcutArgument {
    # The arguments of one LECmd process: every *.lnk of more than 0 bytes in
    # the folder and at any depth below it (inferred), as JSON; -q: a line a
    # file on the console, not its details, and the same output (run, of its
    # CSV; inferred); --co false: no console log file (ADR 0009). -Folder in
    # the \\?\ form: without it a shortcut in a folder whose name ends in a dot
    # is not read (run). Pure.
    param([string]$Folder, [string]$OutputFolder)
    @('-d', $Folder, '--json', $OutputFolder, '-q', '--co', 'false')
}

function Split-ShortcutByPlace {
    # The shortcut files as one LECmd process each reads them: @{ Folder;
    # Prefix; Files }. Those of a user's profile, or of the machine's Start
    # menu, lie in many folders: one process reads the deepest folder that
    # holds them all, so what a run did not choose there is read too. Of a
    # profile some files can be read in place and others from a copy: then each
    # has a process, since the place is taken from the path a file is read at.
    # A loose file's place is its folder. Pure.
    param([object[]]$Files)
    $places = New-Object 'System.Collections.Generic.Dictionary[string,object]' -ArgumentList ([System.StringComparer]::Ordinal)
    foreach ($file in $Files) {
        $partsBelow = 1   # the parts of its path below the place, its name among them
        if ([string]$file['HostPath'] -match '^[a-z]:\\(?:Windows\.old\\)?(?:Users\\[^\\]+|ProgramData\\Microsoft\\Windows\\Start Menu)\\(?<below>.+)$') {
            $partsBelow = $Matches['below'].Split('\').Length
        }
        $parts = $file.ReadPath.Split('\')
        $place = [string]::Join('\', $parts, 0, $parts.Length - $partsBelow)
        if (-not $places.ContainsKey($place)) {
            $places[$place] = @{ Folder = $parts; Depth = $parts.Length - 1; Files = New-Object 'System.Collections.Generic.List[object]' }
        }
        $held = $places[$place]
        $held.Files.Add($file)
        $depth = 0
        while ($depth -lt $held.Depth -and $depth -lt $parts.Length - 1 -and [string]::Equals($held.Folder[$depth], $parts[$depth])) { $depth++ }
        $held.Depth = $depth
    }
    # A place stands as one file in its folder: a folder below another's gets no process.
    $standIns = @(foreach ($held in $places.Values) { @{ ReadPath = [string]::Join('\', $held.Folder, 0, $held.Depth) + '\*'; Files = $held.Files } })
    foreach ($batch in @(Split-FileByFolder -Files $standIns)) {
        @{ Folder = $batch.Folder; Prefix = $batch.Prefix; Files = @(foreach ($standIn in $batch.Files) { $standIn.Files }) }
    }
}

function Get-ShortcutPathInOutput {
    # A path as LECmd gives it in SourceFile and under 'Failed files': without
    # \\?\ (run, of a path on a drive), taken out wherever it stands
    # (inferred). Pure.
    param([string]$Path)
    return $Path.Replace('\\?\', '')
}

function Get-ShortcutReportedProblem {
    # The problems LECmd reports in a shortcut it read, by its Anomalies, in
    # which they stand first, joined by ' | '. The two others that it puts there,
    # on long arguments and on white space in them, are a sign on the shortcut
    # and no fault of its reading (inferred; no run has written the key). Pure.
    param([string]$Anomalies)
    if ($Anomalies.Length -eq 0) { return }
    foreach ($found in ($Anomalies -split ' \| ')) {
        if ($found -cnotmatch '^Arguments (are [0-9,]+ characters long \(the shortcut properties dialog shows 260\)|contain [0-9,]+ consecutive whitespace characters)$') { $found }
    }
}

function Get-ShortcutCountProblem {
    # What in LECmd's own counts does not agree, a line each: with the files it
    # names as failed, and with the -LineCount lines of its output. It counts a
    # file it could not read out of those processed (run). Pure.
    param([hashtable]$Console, [int]$LineCount)
    $found = $Console.Groups['found']
    $processed = $Console.Groups['processed']
    if ($found.Count -ne 1 -or $processed.Count -ne 1) { return 'LECmd''s console does not give its counts once' }
    $read = [long]$processed[0]['read']
    $failed = $Console.Groups['a file not read'].Count
    if ([long]$found[0]['found'] -ne $read + $failed) {
        'files it found: {0}, read by its count: {1}, named as failed: {2}' -f (Format-Count ([long]$found[0]['found'])), (Format-Count $read), (Format-Count $failed)
    }
    if ($read -ne $LineCount) { 'files it counts as read: {0}, lines of its output: {1}' -f (Format-Count $read), (Format-Count $LineCount) }
}

function Get-ShortcutJudgement {
    # Each file's judgement from what one LECmd process wrote: @{ Judgements;
    # RunProblems }, Judgements @{ File; Judgement } in the order of -Files,
    # RunProblems what is wrong and can be put to no one file: with any, each
    # file that has no problem of its own has that as one.
    #   -Files      - records with a ReadPath; a line is a file's where its
    #                 SourceFile is that path as LECmd gives it
    #   -Lines      - @{ Line; Values; Problem } a line of LECmd's JSON
    #   -Console    - what Read-ToolConsole gives. A line of no known form is a
    #                 problem of the run. Exit code 0 covers a shortcut LECmd
    #                 could not parse (run), and 1 a file it could not open (run)
    #   -EmptyFiles - the ReadPaths of the files of 0 bytes, which LECmd passes
    #                 over and names nowhere (inferred): a part read, since what
    #                 emptied one is not known
    #   -NotGiven   - the paths, as LECmd gives them, of the files of the input
    #                 that the process was not given and read all the same; their
    #                 lines are passed over
    # Pure.
    param([object[]]$Files, [object[]]$Lines, [hashtable]$Console, [hashtable]$ToolRun, [string[]]$EmptyFiles = @(), [string[]]$NotGiven = @())
    $judgements = New-Object 'System.Collections.Generic.List[object]'
    $ofRun = New-ToolJudgement -Tool 'LECmd'
    foreach ($problem in @(Get-ToolRunProblem -ToolRun $ToolRun)) { $ofRun.Problems.Add($problem) }
    if ($ToolRun.Outcome -eq 'not started') {
        return @{ Judgements = @(New-NotStartedJudgement -Tool 'LECmd' -Files $Files -Problem $ofRun.Problems[0]); RunProblems = @() }
    }
    Add-ConsoleJudgement -Judgement $ofRun -Console $Console -Patterns @(Get-ToolConsolePattern -Tool 'LECmd') -UnknownIsProblem $true
    if ($ToolRun.Outcome -eq 'exited') { foreach ($problem in @(Get-ShortcutCountProblem -Console $Console -LineCount $Lines.Count)) { $ofRun.Problems.Add($problem) } }

    $grouped = Group-ToolLine -Tool 'LECmd' -Lines $Lines -PathKey 'SourceFile' -PassedOver $NotGiven `
        -Paths @($Files | ForEach-Object { Get-ShortcutPathInOutput -Path $_.ReadPath })
    $linesByPath = $grouped.ByPath
    $runProblems = @(foreach ($problem in $ofRun.Problems) { Add-ToolName -Tool 'LECmd' -Problem $problem }) + $grouped.Problems

    # What the console names of a file: the entry under 'Failed files', the
    # 'Error opening' line where there is none, and the line on problems.
    $pathOf = Get-ConsolePathMap -Console $Console -Shows @('a file not opened', 'a file not read', 'problems in a file') -Paths (@($Files | ForEach-Object { $_.ReadPath }) + $NotGiven)
    $reasonByPath = New-Object 'System.Collections.Generic.Dictionary[string,string]' -ArgumentList ([System.StringComparer]::Ordinal)
    foreach ($shows in @('a file not opened', 'a file not read')) {
        foreach ($named in $Console.Groups[$shows]) { $reasonByPath[(Get-ShortcutPathInOutput -Path $pathOf[$named['path']])] = $named['reason'] }
    }
    $reportedByPath = New-Object 'System.Collections.Generic.Dictionary[string,string]' -ArgumentList ([System.StringComparer]::Ordinal)
    foreach ($named in $Console.Groups['problems in a file']) { $reportedByPath[(Get-ShortcutPathInOutput -Path $pathOf[$named['path']])] = $named['problems'] }

    $ofNoFile = 'the LECmd process that read it has a problem that names no file'
    foreach ($file in $Files) {
        $judgement = New-ToolJudgement -Tool 'LECmd'
        $judgements.Add(@{ File = $file; Judgement = $judgement })
        $path = Get-ShortcutPathInOutput -Path $file.ReadPath
        $ofFile = $linesByPath[$path]
        if ($ofFile.Count -eq 0 -and [Array]::IndexOf($EmptyFiles, $file.ReadPath) -ge 0) {
            $judgement.PartsRead.Add('it is 0 bytes long, and LECmd passes such a file over')
            $judgement.NotRead = $true
            if ($runProblems.Count -gt 0) { $judgement.Problems.Add($ofNoFile) }
            continue
        }
        $said = @()
        if ($ofFile.Count -eq 0) { $said += 'LECmd wrote no line for it' }
        elseif ($ofFile.Count -gt 1) { $said += 'LECmd wrote {0} lines for it' -f (Format-Count $ofFile.Count) }
        if ($reasonByPath.ContainsKey($path)) {
            if ($said.Count -eq 0) { $said += 'LECmd names it as failed, and wrote a line for it' }
            # Its own path in the reason is 'it', so that one reason is one kind.
            $said[0] += ': ' + (ConvertTo-QuotedConsoleLine -Line (Get-ShortcutPathInOutput -Path $reasonByPath[$path]).Replace($path, 'it'))
        }
        if ($ofFile.Count -eq 1) {
            $values = $ofFile[0].Values
            $reported = @(Get-ShortcutReportedProblem -Anomalies $values['Anomalies'])
            if ($reported.Count -eq 0 -and $reportedByPath.ContainsKey($path)) { $reported = @($reportedByPath[$path]) }
            if ($reported.Count -gt 0) { $said += 'LECmd reports problems in it: ' + (ConvertTo-QuotedConsoleLine -Line ($reported -join ' | ')) }
            foreach ($key in @('TargetCreated', 'TargetModified', 'TargetAccessed', 'TrackerCreatedOn')) {
                if ($null -ne $values[$key] -and $null -eq (ConvertFrom-ToolTimeText -Text $values[$key])) { $said += 'its {0} is not of the form tested' -f $key }
            }
        }
        if ($said.Count -eq 0 -and $runProblems.Count -gt 0) { $said += $ofNoFile }
        foreach ($problem in $said) { $judgement.Problems.Add($problem) }
        if ($said.Count -eq 0) { $judgement.Pass = 'LECmd wrote it out and reported no problem in it' }
    }
    return @{ Judgements = $judgements.ToArray(); RunProblems = $runProblems }
}

function Format-ShortcutOutput {
    # The run log's lines on one LECmd process's output: its files, how many
    # lines they hold, the files it was not given and read all the same
    # (-NotGiven, their paths in the input), and LECmd's own counts. Pure.
    param([string[]]$OutputFiles, [int]$FileCount, [int]$LineCount, [hashtable]$Console, [string[]]$NotGiven = @())
    if ($OutputFiles.Count -eq 0) { 'no JSON file, of {0} shortcut files' -f (Format-Count $FileCount) }
    foreach ($outputFile in $OutputFiles) { '{0}, of {1} shortcut files' -f $outputFile, (Format-Count $FileCount) }
    'lines: {0}' -f (Format-Count $LineCount)
    if ($NotGiven.Count -gt 0) {
        'left out, files LECmd read in its folder and was not given: {0}' -f (Format-Count $NotGiven.Count)
        $NotGiven
    }
    foreach ($found in $Console.Groups['found']) { 'LECmd''s own count, found: {0}' -f (Format-Count $found['found']) }
    foreach ($processed in $Console.Groups['processed']) { 'LECmd''s own count, processed: {0} of {1}' -f (Format-Count $processed['read']), (Format-Count $processed['of']) }
}

function New-ShortcutRecord {
    # The record of one shortcut LECmd read, all of its values but three:
    # SourceCreated, SourceModified and SourceAccessed are the times of the copy
    # LECmd read (inferred). The shortcut's own times are the collector's, in
    # its File, and so are its path on the host, with the profile it is of, and
    # its installation: none of them known of a loose file, whose record is then
    # tied to no profile. A key that LECmd left out has no value (inferred, 410
    # shortcuts); of TargetCreated that says something of the shortcut, as far
    # as the run shows that LECmd gives it at all ($Run.ShortcutCreatedTimes).
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '',
        Justification = 'Makes an object in memory; changes nothing outside it.')]
    param([hashtable]$File, [string]$OutputFile, [hashtable]$Line)
    foreach ($key in @('SourceCreated', 'SourceModified', 'SourceAccessed')) { $Line.Values.Remove($key) }
    return (New-ToolRecord -Tool 'LECmd' -File $File -OutputFile $OutputFile -Line $Line.Line -Values $Line.Values -TimeKey $null)
}

function Invoke-ShortcutReading {
    # The step 'reading the shortcut files': LECmd over the shortcut files
    # that have a ReadPath, a process after another (Split-ShortcutByPlace).
    # Keeps each line that names one of them in $Run.ToolRecords['LECmd'],
    # whatever its time and whether or not its file passes, and judges each
    # file. A process that fails is judged with its files, and the others still
    # run. $Run.ShortcutCreatedTimes: @{ Shortcuts; Given }, how many LECmd
    # wrote out, and how many of those with a TargetCreated. With none given,
    # a TargetCreated left out may be a key LECmd no longer writes, and no
    # shortcut's own.
    param([hashtable]$Run)
    if (-not $Run.Tools.ContainsKey('LECmd')) { return }
    $files = @($Run.FilesToRead | Where-Object { $_.Role -ceq 'shortcut file' -and $null -ne $_.ReadPath })
    if ($files.Count -eq 0) { return }
    Initialize-ParserFolder -Run $Run -ToolName 'LECmd'
    $batches = @(Split-ShortcutByPlace -Files $files)
    Write-RunLogField 'Shortcut files' ('files: {0}, LECmd processes: {1}' -f (Format-Count $files.Count), (Format-Count $batches.Count))
    $lineReader = New-ToolLineReader -Tool 'LECmd' -Keys $ToolOutputKeys
    $patterns = @(Get-ToolConsolePattern -Tool 'LECmd')
    $records = New-Object 'System.Collections.Generic.List[object]'
    $number = 0
    foreach ($batch in $batches) {
        $number++
        $name = '{0}-shortcuts' -f $number
        $outputFolder = '{0}\native\LECmd\{1}' -f $Run.Folder, $name
        $extendedFolder = ConvertTo-ExtendedLengthPath $outputFolder
        $null = [System.IO.Directory]::CreateDirectory($extendedFolder)
        $consolePath = '{0}\LECmd-console\{1}' -f $Run.WorkingFolder, $name
        $toolRun = Invoke-ToolProcess -Run $Run -ToolName 'LECmd' -ProgramPath $Run.Tools['LECmd'].Path `
            -Arguments (Get-ShortcutArgument -Folder $batch.Folder -OutputFolder $outputFolder) `
            -WorkingFolder $Run.WorkingFolder -StandardOutputPath ($consolePath + '.out') -StandardErrorPath ($consolePath + '.err')
        $console = Read-ToolConsole -ToolRun $toolRun -Patterns $patterns

        $fileByPath = New-Object 'System.Collections.Generic.Dictionary[string,object]' -ArgumentList ([System.StringComparer]::Ordinal)
        foreach ($file in $batch.Files) { $fileByPath[(Get-ShortcutPathInOutput -Path $file.ReadPath)] = $file }
        $lines = New-Object 'System.Collections.Generic.List[object]'
        $outputFiles = @()
        $withLine = New-Object 'System.Collections.Generic.HashSet[object]'
        $notGiven = $null       # looked for once a line names no file given
        $notGivenRead = @{}     # the path LECmd gives of each file not given that it read, to its path in the input
        # Read whatever the process's end was (ADR 0009): what it wrote counts.
        # One JSON file, where it read a shortcut at all (inferred).
        foreach ($path in @([System.IO.Directory]::GetFiles($extendedFolder, '*.json'))) {
            $output = New-ToolOutput -File $null -Reading 'shortcut file' -ToolRun $toolRun `
                -OutputFile (Get-PathInRunFolder -RunFolder $Run.Folder -Path ('{0}\{1}' -f $outputFolder, [System.IO.Path]::GetFileName($path)))
            $Run.ToolOutputs += $output
            $outputFiles += $output.OutputFile
            foreach ($line in (Read-ToolJsonLine -Path $path -LineReader $lineReader)) {
                $lines.Add($line)
                $output.Lines++
                if ($null -eq $line.Values) { $output.Problems += '{0}: {1}' -f $line.Line, $line.Problem; continue }
                $sourcePath = $line.Values['SourceFile']
                if (-not $fileByPath.ContainsKey($sourcePath)) {
                    if ($null -eq $notGiven) {
                        # A file read from a copy can lie in the folder too, and is not given there.
                        $notGiven = @{}
                        $inPlace = @($batch.Files | Where-Object { $_.How -ceq 'in place' })
                        foreach ($found in (Get-NotChosenPath -Intake $Run.Intake -FilesToRead $inPlace).GetEnumerator()) { $notGiven[(Get-ShortcutPathInOutput -Path $found.Key)] = $found.Value }
                    }
                    if ($notGiven.ContainsKey($sourcePath)) { $notGivenRead[$sourcePath] = $notGiven[$sourcePath] }
                    else { $output.Problems += '{0}: it names no file LECmd was given' -f $line.Line }
                    continue
                }
                $output.Kept++
                $null = $withLine.Add($fileByPath[$sourcePath])
                $records.Add((New-ShortcutRecord -File $fileByPath[$sourcePath] -OutputFile $output.OutputFile -Line $line))
            }
        }
        $emptyFiles = @(foreach ($file in $batch.Files) {
            if ($withLine.Contains($file)) { continue }
            # One whose length cannot be read is not shown to be empty: it fails.
            try { if ((New-Object System.IO.FileInfo -ArgumentList $file.ReadPath).Length -eq 0) { $file.ReadPath } }
            catch { Write-RunLogField 'Not looked at' ("{0}`nits length: {1}" -f $file.InputPath, (Get-ErrorMessage $_.Exception)) }
        })
        Write-RunLogField 'Tool output' (@(Format-ShortcutOutput -OutputFiles $outputFiles -FileCount $batch.Files.Count -LineCount $lines.Count -Console $console `
            -NotGiven @($notGivenRead.Values | Sort-Object)) -join "`n")
        $judged = Get-ShortcutJudgement -Files $batch.Files -Lines $lines.ToArray() -Console $console -ToolRun $toolRun -EmptyFiles $emptyFiles `
            -NotGiven @($notGivenRead.Keys)
        $Run.ToolJudgements += $judged.Judgements
        $Run.ToolProblems += $judged.RunProblems
    }
    $Run.ToolRecords['LECmd'] = $records.ToArray()
    $Run.ShortcutCreatedTimes = @{ Shortcuts = $records.Count; Given = @($records | Where-Object { $_['Values'].ContainsKey('TargetCreated') }).Count }
    Write-RunLogField 'Shortcut files' ('written out: {0}, of them with a TargetCreated: {1}' -f (Format-Count $records.Count), (Format-Count $Run.ShortcutCreatedTimes.Given))
}
