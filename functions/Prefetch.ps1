# SPDX-License-Identifier: 0BSD
# Copyright (C) 2026 by outis
#
# Functions of noctuary, read by noctuary.ps1; not a script to run.

# Change t-pecmd: the Prefetch files read with PECmd, one process a folder, and
# what each file's PASS rests on: a line of its own in PECmd's JSON, and an end
# that is there. What is said of PECmd here is the knowledge base's at
# c8e0cc4f, of 2026.11.0's .NET 10 build, with its grade.

function Get-PrefetchArgument {
    # The arguments of one PECmd process: every *.pf in the folder and in the
    # folders below it (inferred), as JSON; --co false: no console log file
    # (ADR 0009). Pure.
    param([string]$Folder, [string]$OutputFolder)
    @('-d', $Folder, '--json', $OutputFolder, '--co', 'false')
}

function Split-PrefetchFileByFolder {
    # The files as one process each reads them: @{ Folder; Prefix; Files }, by
    # the folder of their ReadPath. A folder below another of them gets no
    # process of its own: PECmd reads its files with the upper one's. Pure.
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

function Test-ZeroFile {
    # Whether a file holds at least one byte and every byte is 0. Reads to the
    # first that is not, a piece of $CopyPieceBytes at a time.
    param([string]$Path)
    $stream = [System.IO.File]::Open($Path, [System.IO.FileMode]::Open, [System.IO.FileAccess]::Read, [System.IO.FileShare]::Read)
    try {
        if ($stream.Length -eq 0) { return $false }
        $piece = New-Object byte[] $CopyPieceBytes
        while (($bytesRead = $stream.Read($piece, 0, $piece.Length)) -gt 0) {
            # As text of one character a byte, whose trimming is far quicker
            # than a loop here over the bytes.
            $text = [System.Text.Encoding]::GetEncoding(28591).GetString($piece, 0, $bytesRead)
            if ($text.TrimStart([char]0).Length -gt 0) { return $false }
        }
        return $true
    } finally {
        $stream.Dispose()
    }
}

function Measure-PrefetchEnd {
    # What a Prefetch file's first 4 and last 40 bytes show: @{ Compressed;
    # ZerosAtEnd; Problem }: whether it is compressed (it begins with MAM), and
    # how many zeros end it, 40 at most. Where it cannot be read, Problem says
    # why and the other two are $null; nothing is thrown.
    param([string]$Path)
    try {
        $stream = [System.IO.File]::Open($Path, [System.IO.FileMode]::Open, [System.IO.FileAccess]::Read, [System.IO.FileShare]::Read)
        try {
            $start = New-Object byte[] 4
            Read-LogBlock -Stream $stream -Offset 0 -Block $start
            $end = New-Object byte[] ([Math]::Min(40, $stream.Length))
            Read-LogBlock -Stream $stream -Offset ($stream.Length - $end.Length) -Block $end
        } finally {
            $stream.Dispose()
        }
    } catch {
        return @{ Compressed = $null; ZerosAtEnd = $null; Problem = ('its end could not be read: {0}' -f (Get-ErrorMessage $_.Exception)) }
    }
    $zeros = 0
    while ($zeros -lt $end.Length -and $end[$end.Length - 1 - $zeros] -eq 0) { $zeros++ }
    return @{ Compressed = ([System.Text.Encoding]::ASCII.GetString($start, 0, 3) -ceq 'MAM'); ZerosAtEnd = $zeros; Problem = $null }
}

function Get-PrefetchEndProblem {
    # What shows that a Prefetch file's end is lost where PECmd says nothing
    # of it, a text each: -End, what Measure-PrefetchEnd gives, $null where the
    # end was not read; -Values, PECmd's line. PECmd reads such a file with
    # exit code 0 and no error, the values from the lost part empty or 0. No
    # sound file of 4,527 ended in more zeros than are let pass here; of the
    # form of Windows 8 and 8.1 (version 26, not compressed) none was among
    # them (both inferred, from runs). An empty Directories alone is no sign:
    # sound files have one. Pure.
    param($End, [hashtable]$Values)
    if ($null -eq $End) {
        'its end was not read'
    } elseif ($null -ne $End.Problem) {
        $End.Problem
    } else {
        $zerosOfWholeFile = 39
        if ($End.Compressed) { $zerosOfWholeFile = 5 }
        if ($End.ZerosAtEnd -gt $zerosOfWholeFile) { 'it ends in zeros where a whole file holds data' }
    }
    # A key PECmd left out, or wrote as null, is empty.
    $lastRun = [string]$Values['LastRun']
    $folders = [string]$Values['Directories']
    $signs = @(
        if ($Values['RunCount'] -ceq '0') { 'run count 0' }
        if ($lastRun.StartsWith('1601-', [StringComparison]::Ordinal)) { 'last run in 1601' }
        if ([string]::IsNullOrEmpty($Values['Volume0Name'])) { 'no volume name' }
        if ($Values['Volume0Serial'] -ceq '0') { 'volume serial 0' }
        if ([string]::IsNullOrEmpty($Values['FilesLoaded'])) { 'no files loaded' }
        if ($folders.StartsWith(', ', [StringComparison]::Ordinal) -or $folders.EndsWith(', ', [StringComparison]::Ordinal) -or $folders.Contains(', , ')) {
            'an empty folder name'
        }
    )
    if ($signs.Count -gt 0) { 'PECmd''s line is that of a file whose end is lost: {0}' -f ($signs -join ', ') }
}

function Get-PrefetchJudgement {
    # Each file's judgement from what one PECmd process wrote: @{ Judgements;
    # RunProblems }, Judgements @{ File; Judgement } in the order of -Files,
    # RunProblems what is wrong and can be put to no one file: with any, no
    # file of the process has a Pass.
    #   -Files     - records with a ReadPath; a line is a file's where its
    #                SourceFilename is that very path
    #   -Lines     - @{ Line; Values; Problem } a line of PECmd's JSON
    #   -Console   - what Read-ToolConsole gives; no row of PECmd's is graded,
    #                and its counts are not compared: it counts a file it read
    #                in part as not processed (inferred)
    #   -ZeroFiles - the ReadPaths of the files of zeros alone: noted, not
    #                graded (ADR 0003)
    #   -Ends      - a ReadPath to what Measure-PrefetchEnd gives of it
    #   -NotChosen - the paths of the files of the input that the run did not
    #                choose and PECmd read all the same; their lines are passed
    #                over
    # Pure.
    param([object[]]$Files, [object[]]$Lines, [hashtable]$Console, [hashtable]$ToolRun, [string[]]$ZeroFiles, [hashtable]$Ends, [string[]]$NotChosen = @())
    $judgements = New-Object 'System.Collections.Generic.List[object]'
    $runProblems = New-Object 'System.Collections.Generic.List[string]'
    foreach ($problem in @(Get-ToolRunProblem -ToolRun $ToolRun) + $Console.Problem) {
        if ($null -eq $problem) { continue }
        if (-not $problem.StartsWith('PECmd', [StringComparison]::Ordinal)) { $problem = 'PECmd: ' + $problem }
        $runProblems.Add($problem)
    }
    if ($ToolRun.Outcome -eq 'not started') {
        foreach ($file in $Files) {
            $judgement = New-ToolJudgement -Tool 'PECmd'
            $judgement.Problems.Add($runProblems[0])
            $judgements.Add(@{ File = $file; Judgement = $judgement })
        }
        return @{ Judgements = $judgements.ToArray(); RunProblems = @() }
    }

    $linesByPath = New-Object 'System.Collections.Generic.Dictionary[string,object]' -ArgumentList ([System.StringComparer]::Ordinal)
    foreach ($file in $Files) { $linesByPath[$file.ReadPath] = New-Object 'System.Collections.Generic.List[object]' }
    $ofNoForm = New-Object 'System.Collections.Generic.List[object]'
    $ofNoFile = New-Object 'System.Collections.Generic.List[object]'
    foreach ($line in $Lines) {
        if ($null -eq $line.Values) { $ofNoForm.Add($line) }
        elseif ($linesByPath.ContainsKey($line.Values['SourceFilename'])) { $linesByPath[$line.Values['SourceFilename']].Add($line) }
        elseif ($NotChosen -cnotcontains $line.Values['SourceFilename']) { $ofNoFile.Add($line) }
    }
    if ($ofNoForm.Count -gt 0) {
        $runProblems.Add(('PECmd: lines of its output not of the form tested: {0}, the first: line {1}: {2}' -f
            (Format-Count $ofNoForm.Count), (Format-Count $ofNoForm[0].Line), $ofNoForm[0].Problem))
    }
    if ($ofNoFile.Count -gt 0) {
        $runProblems.Add(('PECmd: lines of its output that name no file it was given: {0}, the first: line {1}' -f
            (Format-Count $ofNoFile.Count), (Format-Count $ofNoFile[0].Line)))
    }
    $reasonByPath = New-Object 'System.Collections.Generic.Dictionary[string,string]' -ArgumentList ([System.StringComparer]::Ordinal)
    foreach ($named in $Console.Groups['a file not read']) { $reasonByPath[$named['path']] = $named['reason'] }
    $zeroPaths = New-Object 'System.Collections.Generic.HashSet[string]' -ArgumentList ([System.StringComparer]::Ordinal)
    foreach ($path in $ZeroFiles) { $null = $zeroPaths.Add($path) }

    foreach ($file in $Files) {
        $judgement = New-ToolJudgement -Tool 'PECmd'
        $judgements.Add(@{ File = $file; Judgement = $judgement })
        if ($zeroPaths.Contains($file.ReadPath)) { $judgement.Notes.Add('it holds zeros alone'); $judgement.NotRead = $true; continue }
        $ofFile = $linesByPath[$file.ReadPath]
        if ($ofFile.Count -eq 0) {
            $problem = 'PECmd wrote no line for it'
            if ($reasonByPath.ContainsKey($file.ReadPath)) { $problem += ': ' + (ConvertTo-QuotedConsoleLine -Line $reasonByPath[$file.ReadPath]) }
            $judgement.Problems.Add($problem)
            continue
        }
        if ($ofFile.Count -gt 1) { $judgement.Problems.Add(('PECmd wrote {0} lines for it' -f (Format-Count $ofFile.Count))); continue }
        $values = $ofFile[0].Values
        if ($values['ParsingError']) {
            $judgement.Problems.Add('PECmd could not read all of it')
        } else {
            foreach ($problem in @(Get-PrefetchEndProblem -End $Ends[$file.ReadPath] -Values $values)) { $judgement.Problems.Add($problem) }
        }
        if (([string]$values['Note']).Contains('File contains > 2 volumes!')) { $judgement.Logged.Add('it lists more than two volumes, and PECmd writes out two') }
        if ($judgement.Problems.Count -eq 0 -and $runProblems.Count -eq 0) {
            $judgement.Pass = 'PECmd wrote it out and reported no error in it, and its end is there'
        }
    }
    return @{ Judgements = $judgements.ToArray(); RunProblems = $runProblems.ToArray() }
}

function Read-PrefetchOutput {
    # Each line of one JSON file of PECmd's as @{ Line; Values; Problem }
    # (ConvertFrom-ToolOutputLine). Where the file cannot be read to its end,
    # a last line without Values says so, so that no file of the process
    # passes on what was read before.
    param([string]$Path, [System.Collections.Generic.Dictionary[string, object]]$Form)
    $number = 0
    try {
        $reader = New-Object System.IO.StreamReader -ArgumentList $Path, ([System.Text.Encoding]::UTF8)
        try {
            while ($null -ne ($text = $reader.ReadLine())) {
                $number++
                $read = ConvertFrom-ToolOutputLine -Line $text -Form $Form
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

function Format-PrefetchOutput {
    # The run log's lines on one PECmd process's output: its files, how many
    # lines they hold, the files not chosen that it read too (-NotChosen, their
    # paths in the input), and PECmd's own counts, which nothing is judged by.
    # Pure.
    param([string[]]$OutputFiles, [int]$FileCount, [int]$LineCount, [hashtable]$Console, [string[]]$NotChosen = @())
    if ($OutputFiles.Count -eq 0) { 'no JSON file, of {0} Prefetch files' -f (Format-Count $FileCount) }
    foreach ($outputFile in $OutputFiles) { '{0}, of {1} Prefetch files' -f $outputFile, (Format-Count $FileCount) }
    'lines: {0}' -f (Format-Count $LineCount)
    if ($NotChosen.Count -gt 0) {
        'left out, files PECmd read in a folder below, not chosen to be read: {0}' -f (Format-Count $NotChosen.Count)
        $NotChosen
    }
    foreach ($found in $Console.Groups['found']) { 'PECmd''s own count, found: {0}' -f (Format-Count $found['found']) }
    foreach ($processed in $Console.Groups['processed']) { 'PECmd''s own count, processed: {0} of {1}' -f (Format-Count $processed['read']), (Format-Count $processed['of']) }
}

function Invoke-PrefetchReading {
    # The step 'reading the Prefetch files': runs PECmd over each folder that
    # holds Prefetch files to read, one after another, keeps each line that
    # names one of them in $Run.ToolRecords['PECmd'], whatever its time and
    # whether or not its file passes, and judges each file. PECmd reads the
    # folders below too: a file there that the run did not choose (Prefetch
    # keeps its files in the folder itself) is named in the run log, and
    # nothing more is made of it.
    param([hashtable]$Run)
    if (-not $Run.Tools.ContainsKey('PECmd')) { return }
    $files = @($Run.FilesToRead | Where-Object { $_.Role -ceq 'Prefetch file' -and $null -ne $_.ReadPath })
    if ($files.Count -eq 0) { return }
    if ($null -eq $Run.WorkingFolder) {
        $Run.WorkingFolder = New-WorkingFolder -TempFolder ([System.IO.Path]::GetTempPath()) -StartUtc $Run.StartUtc -InputPath $Run.Intake.InputPath
        Write-RunLogField 'Working folder' $Run.WorkingFolder
    }
    $batches = @(Split-PrefetchFileByFolder -Files $files)
    Write-RunLogField 'Prefetch files' ('files: {0}, PECmd processes: {1}' -f (Format-Count $files.Count), (Format-Count $batches.Count))
    $form = Get-ToolOutputForm -Tool 'PECmd' -Keys $ToolOutputKeys
    $patterns = @(Get-ToolConsolePattern -Tool 'PECmd')
    $records = New-Object 'System.Collections.Generic.List[object]'
    # The console's files: a name of this run's own, so that none is there yet.
    $consoleName = 'PECmd-{0}' -f [Guid]::NewGuid().ToString('N').Substring(0, 8)
    $notChosen = $null   # looked for once a line names no file given
    $number = 0
    foreach ($batch in $batches) {
        $number++
        $outputFolder = [System.IO.Path]::Combine($Run.Folder, ('native\PECmd\{0}-Prefetch' -f $number))
        $extendedFolder = ConvertTo-ExtendedLengthPath $outputFolder
        $null = [System.IO.Directory]::CreateDirectory($extendedFolder)
        $consolePath = [System.IO.Path]::Combine($Run.WorkingFolder, ('{0}-{1}' -f $consoleName, $number))
        $toolRun = Invoke-ToolProcess -Run $Run -ToolName 'PECmd' -ProgramPath $Run.Tools['PECmd'].Path `
            -Arguments (Get-PrefetchArgument -Folder $batch.Folder -OutputFolder $outputFolder) `
            -WorkingFolder $Run.WorkingFolder -StandardOutputPath ($consolePath + '-output.txt') -StandardErrorPath ($consolePath + '-error.txt')
        $console = Read-ToolConsole -ToolRun $toolRun -Patterns $patterns

        $fileByPath = New-Object 'System.Collections.Generic.Dictionary[string,object]' -ArgumentList ([System.StringComparer]::Ordinal)
        foreach ($file in $batch.Files) { $fileByPath[$file.ReadPath] = $file }
        $ends = New-Object System.Collections.Hashtable -ArgumentList ([System.StringComparer]::Ordinal)
        $lines = New-Object 'System.Collections.Generic.List[object]'
        $outputFiles = @()
        $notChosenRead = @{}   # the path PECmd gives of each file not chosen that it read, to its path in the input
        # Read whatever the process's end was (ADR 0009): what it wrote counts.
        # Its folder holds this process's output alone, one JSON file where it
        # read a file at all (inferred).
        foreach ($path in @([System.IO.Directory]::GetFiles($extendedFolder, '*.json'))) {
            $output = New-ToolOutput -File $null -Reading 'Prefetch file' -ToolRun $toolRun `
                -OutputFile (Get-PathInRunFolder -RunFolder $Run.Folder -Path ([System.IO.Path]::Combine($outputFolder, [System.IO.Path]::GetFileName($path))))
            $Run.ToolOutputs += $output
            $outputFiles += $output.OutputFile
            foreach ($line in (Read-PrefetchOutput -Path $path -Form $form)) {
                $lines.Add($line)
                $output.Lines++
                if ($null -eq $line.Values) { $output.Problems += '{0}: {1}' -f $line.Line, $line.Problem; continue }
                $sourcePath = $line.Values['SourceFilename']
                if (-not $fileByPath.ContainsKey($sourcePath)) {
                    if ($null -eq $notChosen) { $notChosen = Get-NotChosenPath -Intake $Run.Intake -FilesToRead $Run.FilesToRead }
                    if ($notChosen.ContainsKey($sourcePath)) { $notChosenRead[$sourcePath] = $notChosen[$sourcePath] }
                    else { $output.Problems += '{0}: it names no file PECmd was given' -f $line.Line }
                    continue
                }
                $output.Kept++
                $records.Add((New-ToolRecord -Tool 'PECmd' -File $fileByPath[$sourcePath] -OutputFile $output.OutputFile -Line $line.Line -Values $line.Values -TimeKey 'LastRun'))
                if (-not $ends.ContainsKey($sourcePath)) { $ends[$sourcePath] = Measure-PrefetchEnd -Path $sourcePath }
            }
        }
        $zeroFiles = @(foreach ($file in $batch.Files) {
            if ($ends.ContainsKey($file.ReadPath)) { continue }
            # One that cannot be read is not shown to be of zeros: it fails.
            try { if (Test-ZeroFile -Path $file.ReadPath) { $file.ReadPath } }
            catch { Write-RunLogField 'Not looked at' ("{0}`nwhether it holds zeros alone: {1}" -f $file.InputPath, (Get-ErrorMessage $_.Exception)) }
        })
        Write-RunLogField 'Tool output' (@(Format-PrefetchOutput -OutputFiles $outputFiles -FileCount $batch.Files.Count -LineCount $lines.Count -Console $console `
            -NotChosen @($notChosenRead.Values | Sort-Object)) -join "`n")
        $judged = Get-PrefetchJudgement -Files $batch.Files.ToArray() -Lines $lines.ToArray() -Console $console -ToolRun $toolRun -ZeroFiles $zeroFiles -Ends $ends `
            -NotChosen @($notChosenRead.Keys)
        $Run.ToolJudgements += $judged.Judgements
        $Run.ToolProblems += $judged.RunProblems
    }
    $Run.ToolRecords['PECmd'] = $records.ToArray()
}

# r1-prefetch: the runs of a Prefetch file as records of the starts of its
# program. What is said of PECmd's values here is the knowledge base's at
# 16129dc3, of 2026.11.0, read from its code (inferred).

function Split-CandidatePath {
    # The paths in PECmd's FullPath where the file does not prove one
    # (PathValidated False): each path the file lists of a file of the
    # program's name, once, joined there by ', '. A path can hold a ', ' too, so
    # a text is split only where a volume follows. Empty for no path. Pure.
    param([string]$FullPath)
    $paths = [System.Collections.Generic.List[string]]::new()
    foreach ($path in ($FullPath -split ', (?=\\(?:VOLUME\{|DEVICE\\))')) {
        if ($path -cne '' -and -not $paths.Contains($path)) { $paths.Add($path) }
    }
    return ,$paths.ToArray()
}

function Get-PrefetchRun {
    # The runs in one line of PECmd's, a file: @{ Fields; Time; TimeText;
    # TimeLabel; Caveat } each, in PECmd's order; none where it gives no time.
    # A time it holds more than once is one run with a caveat: one start or
    # several is not known. One that cannot be read is a run with no time.
    # Fields, a Dictionary a run:
    #   ExecutableName  the program's name as the file holds it, which cuts it
    #                   to 29 characters
    #   NameAtLimit     'True' on a name of that length, which may be cut
    #   FullPath        the program's path, where PECmd gives one alone
    #   PathValidated   'False' where the file's hash does not prove it, else 'True'
    #   CandidatePath   string[]: the paths, where PECmd gives several; no
    #                   join reads them
    #   RunCount        on the latest run alone, whose number it is, and only
    #                   where it was read: 0 with a parsing error is no count
    # -Values: the line's. Pure.
    param([hashtable]$Values)
    $runs = [System.Collections.Generic.List[object]]::new()
    $runOfText = [System.Collections.Generic.Dictionary[string, object]]::new()
    foreach ($column in 'LastRun', 'PreviousRun0', 'PreviousRun1', 'PreviousRun2', 'PreviousRun3', 'PreviousRun4', 'PreviousRun5', 'PreviousRun6') {
        $text = [string]$Values[$column]
        # A stored 0 is no time: a file of Windows 7 and before that holds none.
        if ($text -ceq '' -or $text -ceq '1601-01-01T00:00:00.0000000Z') { continue }
        if ($runOfText.ContainsKey($text)) { $runOfText[$text]['Held']++; continue }
        $run = @{ Fields = $null; Time = (ConvertFrom-ToolTimeText -Text $text); TimeText = $text; TimeLabel = 'PECmd ' + $column; Caveat = ''; Held = 1 }
        $runOfText[$text] = $run
        $runs.Add($run)
    }

    $name = [string]$Values['ExecutableName']
    $proved = [bool]$Values['PathValidated']
    $count = [string]$Values['RunCount']
    $countRead = $count -cne '' -and -not ($count -ceq '0' -and $Values['ParsingError'])
    $paths = [string[]]@()
    if ($proved) { $paths = [string[]]@([string]$Values['FullPath']) } else { $paths = Split-CandidatePath -FullPath ([string]$Values['FullPath']) }
    # Not always PECmd's first: the file's order is not always the times'.
    $latest = $null
    foreach ($run in $runs) {
        if ($null -ne $run['Time'] -and ($null -eq $latest -or $run['Time'] -gt $latest['Time'])) { $latest = $run }
    }
    foreach ($run in $runs) {
        $fields = [System.Collections.Generic.Dictionary[string, object]]::new()
        $fields['ExecutableName'] = $name
        if ($name.Length -ge 29) { $fields['NameAtLimit'] = 'True' }
        if ($paths.Length -eq 1) {
            $fields['FullPath'] = $paths[0]
            $fields['PathValidated'] = [string]$proved
        } elseif ($paths.Length -gt 1) {
            $fields['CandidatePath'] = $paths
        }
        if ([object]::ReferenceEquals($run, $latest) -and $countRead) { $fields['RunCount'] = $count }
        $run['Fields'] = $fields
        if ($run['Held'] -gt 1) {
            $run['Caveat'] = 'record: its Prefetch file holds this run time {0} times; one start or several is not known' -f $run['Held']
        }
    }
    return ,$runs
}

function Add-PrefetchRecord {
    # Adds a record (New-KeptRecord) for each run of each line PECmd wrote
    # ($Run.ToolRecords['PECmd']) to -Records and -RecordsByKind, whether or not
    # its file passed. The runs of a file that is no program's, by the tests of
    # the kind in $RecordKindTests, are counted in $Run.NoProgramRuns and left
    # out. A time that cannot be read is counted in -TimesNotRead. What was read
    # is in the run log. -TracesByKind: the held traces by RecordKind.
    param([hashtable]$Run, $Records, $RecordsByKind, $TimesNotRead, $TracesByKind)
    $Run.NoProgramRuns = 0
    $lines = @($Run.ToolRecords['PECmd'] | Where-Object { $null -ne $_ })
    if ($lines.Count -eq 0) { return }
    $kind = @($OtherRecordKinds | Where-Object { $_['Tool'] -ceq 'PECmd' })[0]['Name']
    $tests = @($RecordKindTests | Where-Object { $_['RecordKind'] -ceq $kind })
    $kept = 0
    $heldAgain = 0
    $noTime = 0
    foreach ($line in $lines) {
        $runs = Get-PrefetchRun -Values $line['Values']
        if ($runs.Count -eq 0) { $noTime++; continue }
        $ofProgram = $true
        foreach ($test in $tests) {
            if (-not (Test-FieldCondition -Fields $runs[0]['Fields'] -Field $test['Field'] -Test $test['Test'] -Values $test['Values'] -AnyCase $test['AnyCase'])) { $ofProgram = $false }
        }
        if (-not $ofProgram) { $Run.NoProgramRuns += $runs.Count; continue }
        foreach ($start in $runs) {
            $record = New-KeptRecord -Id $Records.Count -Kinds $kind -Fields $start['Fields'] -Time $start['Time'] -TimeText $start['TimeText'] `
                -TimeField 'RunTime' -TimeLabel $start['TimeLabel'] -File $line['File'] -OutputFile $line['OutputFile'] -Line $line['Line'] -Caveat $start['Caveat']
            if ($null -ne $Run.DateWindow) {
                $record['Placement'] = Get-RecordPlacement -Record $record -Traces $TracesByKind -UtcFields $Run.UtcFields -DateWindow $Run.DateWindow
            }
            $Records.Add($record)
            if (-not $RecordsByKind.ContainsKey($kind)) { $RecordsByKind[$kind] = [System.Collections.Generic.List[object]]::new() }
            $RecordsByKind[$kind].Add($record)
            $kept++
            if ($start['Held'] -gt 1) { $heldAgain++ }
            if ($null -eq $start['Time']) {
                $counted = $kind + ' RunTime'
                if ($TimesNotRead.ContainsKey($counted)) { $TimesNotRead[$counted]++ } else { $TimesNotRead[$counted] = 1 }
            }
        }
    }
    $said = @('{0}, of {1} files PECmd wrote out' -f (Format-Count $kept), (Format-Count $lines.Count))
    if ($heldAgain -gt 0) { $said += 'of them held more than once by their file: {0}' -f (Format-Count $heldAgain) }
    if ($Run.NoProgramRuns -gt 0) { $said += 'left out, of files that are no program''s: {0}' -f (Format-Count $Run.NoProgramRuns) }
    if ($noTime -gt 0) { $said += 'files with no run time: {0}' -f (Format-Count $noTime) }
    Write-RunLogField 'Prefetch runs' ($said -join "`n")
}
