# SPDX-License-Identifier: 0BSD
# Copyright (C) 2026 by outis
#
# Functions of noctuary, read by noctuary.ps1; not a script to run.

# The ShellBags of the user hives, NTUSER.DAT and UsrClass.dat, read with
# SBECmd: one process a profile folder, whose hives it finds itself, and one
# more over copies of hive files alone. What is said of SBECmd here is the
# knowledge base's, of 2026.11.0's .NET 10 build, with its grade.
#
# A dirty hive is read twice, as by RECmd (Hives.ps1). SBECmd applies its logs
# without --nl, and none with it (inferred); without it, it refuses a dirty
# hive with no log, reads the others and exits with code 1 (run). So a hive
# with no log is read by the last process alone, given --nl.
#
# A hive's reading is that of HiveParsers.ps1, with these besides:
#   HivePath    - the path SBECmd was to give the hive
#   Blocks      - how many times its console names the hive
#   Console     - what the lines from its 'Processing' line on show
#   RunProblems - what is wrong with the process as a whole
#   OutputPath  - the JSON file the console names for it, $null for none
#   BinsEnd     - Read-HiveBinsEnd's, where a line on the hive's length asks it
#   Lines       - the output's lines, @{ Line; Values; Problem } each
#   Output      - what was read of it: its record in $Run.ToolOutputs

# The rows of $ToolConsoleLines that lines outside a hive's own can match.
$ShellBagRunLines = @('nothing on a hive', 'complete', 'processed', 'bags found', 'not processed')

# What makes an entry the same in both readings of its hive: all its columns
# but SourceFile, the hive's path, and three that another entry's change moves,
# as it does the last write of their key: LastWriteTime, MRUPosition and
# ChildBags. BagPath and Slot say where an entry lies, and no two of one hive
# had the same in SBECmd's output of ten collections, where AbsolutePath
# repeats; but a slot can hold another item once the logs are applied. An entry
# whose item or own time differs is another state of it, and both are kept.
$ShellBagJoinBy = @('BagPath', 'Slot', 'Value', 'ShellType', 'AbsolutePath', 'NodeSlot', 'CreatedOn', 'ModifiedOn', 'AccessedOn',
    'FirstInteracted', 'LastInteracted', 'HasExplored', 'MFTEntry', 'MFTSequenceNumber', 'ExtensionBlockCount', 'Miscellaneous')

# The keys of a line that hold a time, UTC: CreatedOn, ModifiedOn and
# AccessedOn are the folder's own, LastWriteTime its key's, the same in every
# entry of one list, FirstInteracted and LastInteracted those of an opening.
$ShellBagTimeKeys = @('CreatedOn', 'ModifiedOn', 'AccessedOn', 'LastWriteTime', 'FirstInteracted', 'LastInteracted')

function Get-ShellBagArgument {
    # SBECmd's arguments for one folder and those below it; -Alone: no log is
    # applied. The folder as \\?\, since a name that ends in a dot or a space is
    # read only so (run); --co false: no console log file (ADR 0009). Never
    # --dedupe, which drops entries with no word (inferred). Pure.
    param([string]$Folder, [string]$OutputFolder, [bool]$Alone)
    '-d', (ConvertTo-ExtendedLengthPath $Folder)
    if ($Alone) { '--nl' }
    '--json', $OutputFolder, '--co', 'false'
}

function ConvertFrom-ShellBagConsole {
    # What the console lines of one SBECmd process show: @{ Run; Blocks }. Run:
    # the lines outside any hive's own (ConvertFrom-ToolConsole); Blocks: for
    # each 'Processing' line @{ Path; Console }, that line and those after it
    # to the rule that ends a hive's lines, or to the refusal of a dirty hive
    # with no log, which no rule follows (run). The numbers by type, whose names
    # are SBECmd's, are known as such only between their heading and
    # 'Finished processing'. Pure.
    param([string[]]$Lines, [object[]]$Patterns)
    $patternOf = @{}
    foreach ($pattern in $Patterns) { $patternOf[$pattern['Shows']] = $pattern['Pattern'] }
    $outside = New-Object 'System.Collections.Generic.List[string]'
    $blocks = New-Object 'System.Collections.Generic.List[object]'
    $block = $null
    $inTypes = $false
    foreach ($line in $Lines) {
        if ($line -cmatch $patternOf['processing']) {
            $block = @{ Path = $Matches['path']; Lines = New-Object 'System.Collections.Generic.List[string]' }
            $blocks.Add($block)
            $inTypes = $false
        } elseif ($line -cmatch $patternOf['complete']) {
            $block = $null
        }
        if ($null -eq $block) { $outside.Add($line); continue }
        if ($line -cmatch $patternOf['finished']) { $inTypes = $false }
        if ($inTypes -and $line -cmatch '^.+: [0-9,]+$') { continue }
        $block.Lines.Add($line)
        if ($line -cmatch $patternOf['types follow']) { $inTypes = $true }
        elseif ($line -cmatch '^-{69}$' -or $line -cmatch $patternOf['no logs']) { $block = $null }
    }
    return @{
        Run    = ConvertFrom-ToolConsole -Lines $outside.ToArray() -Patterns @($Patterns | Where-Object { $ShellBagRunLines -ccontains $_['Shows'] })
        Blocks = @(foreach ($block in $blocks) { @{ Path = $block.Path; Console = ConvertFrom-ToolConsole -Lines $block.Lines.ToArray() -Patterns $Patterns } })
    }
}

function Test-ShellBagExitExplained {
    # Whether exit code 1 is of hives SBECmd says it could not process, each of
    # which a hive's own lines show: the walk went on to its end, and what is
    # wrong is said of those hives. Any other cause of it (a folder not read, an
    # output not written: inferred) stays a problem of the process. Pure.
    param([hashtable]$ToolRun, [hashtable]$Console, [int]$Refused)
    if ($ToolRun.ExitCode -ne 1 -or $Console.Shown['complete'] -ne 1 -or $Console.Shown['not processed'] -ne 1) { return $false }
    return [long]$Console.Groups['not processed'][0]['hives'] -le $Refused
}

function Get-ShellBagRunProblem {
    # What is wrong with an SBECmd process that is no one hive's, a text each:
    # -Console and -Blocks as ConvertFrom-ShellBagConsole gives them,
    # -ConsoleProblem why the console could not be read, -NoHive the paths it
    # names that are no hive's of the input, -NoOutput the files in its output
    # folder that it names for no hive. Pure.
    param([hashtable]$ToolRun, [string]$ConsoleProblem, [hashtable]$Console, [object[]]$Blocks, [string[]]$NoHive = @(), [string[]]$NoOutput = @())
    $refused = @($Blocks | Where-Object { $_.Console.Shown['no logs'] + $_.Console.Shown['an error'] -gt 0 }).Count
    $ended = $ToolRun.Clone()
    if (Test-ShellBagExitExplained -ToolRun $ToolRun -Console $Console -Refused $refused) { $ended.ExitCode = 0 }
    Get-ToolRunProblem -ToolRun $ended
    if ($ToolRun.Outcome -eq 'not started') { return }
    if (-not [string]::IsNullOrEmpty($ConsoleProblem)) { $ConsoleProblem }
    if ($Console.NotKnown.Count -gt 0) {
        'SBECmd''s console lines on no hive that noctuary does not know: {0}, the first: {1}' -f
            (Format-Count $Console.NotKnown.Count), (ConvertTo-QuotedConsoleLine -Line $Console.NotKnown[0])
    }
    if ($Console.Shown['complete'] -ne 1) { 'SBECmd''s console does not show that it read its folder to the end' }
    foreach ($count in $Console.Groups['not processed']) {
        if ([long]$count['hives'] -gt $refused) { 'SBECmd counts {0} hives it could not process, its lines show {1}' -f $count['hives'], $refused }
    }
    foreach ($count in $Console.Groups['processed']) {
        if ([long]$count['hives'] -gt $Blocks.Count) { 'SBECmd counts {0} hives, its lines name {1}' -f $count['hives'], $Blocks.Count }
    }
    if ($NoHive.Count -gt 0) {
        'SBECmd names hives that noctuary cannot tell: {0}, the first: {1}' -f (Format-Count $NoHive.Count), (ConvertTo-QuotedConsoleLine -Line $NoHive[0])
    }
    if ($NoOutput.Count -gt 0) {
        'SBECmd wrote files that its console names for no hive: {0}, the first: {1}' -f (Format-Count $NoOutput.Count), (ConvertTo-QuotedConsoleLine -Line $NoOutput[0])
    }
}

function New-ShellBagReading {
    # A reading of one hive with nothing found yet (above).
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '',
        Justification = 'Makes a hashtable in memory; changes nothing outside it.')]
    param([string]$HivePath, [bool]$Alone, [hashtable]$ToolRun, [string[]]$RunProblems = @())
    return @{
        Alone       = $Alone
        Reading     = 'not determined'
        Csv         = @{}     # none: its output is JSON
        Console     = ConvertFrom-ToolConsole -Lines @() -Patterns @(Get-ToolConsolePattern -Tool 'SBECmd')
        ToolRun     = $ToolRun
        HivePath    = $HivePath
        Blocks      = 0
        RunProblems = $RunProblems
        OutputPath  = $null
        BinsEnd     = $null
        Lines       = @()
        Output      = $null
    }
}

function Get-ShellBagReading {
    # The readings one SBECmd process made: @{ Readings; PassedOver }, a
    # reading for each path of -Paths, in their order, and the paths of
    # -OtherPaths whose hives it read too: they are not judged by it.
    #   -Paths       - where SBECmd was to find each hive it is judged by
    #   -OtherPaths  - where it can find others: hives read alone, files of the
    #                  input not chosen
    #   -OutputPaths - the JSON files in its output folder
    # Pure.
    param([string[]]$Paths, [string[]]$OtherPaths = @(), [string[]]$OutputPaths = @(), [string[]]$Lines = @(), [string]$ConsoleProblem, [hashtable]$ToolRun, [bool]$Alone)
    $console = ConvertFrom-ShellBagConsole -Lines $Lines -Patterns @(Get-ToolConsolePattern -Tool 'SBECmd')
    $hiveOf = Resolve-ConsolePath -Shown @($console.Blocks | ForEach-Object { $_.Path }) -Paths ($Paths + $OtherPaths)
    $written = @(for ($i = 0; $i -lt $console.Blocks.Count; $i++) {
        foreach ($match in $console.Blocks[$i].Console.Groups['output written']) { @{ Block = $i; Shown = $match['path'] } }
    })
    $fileOf = Resolve-ConsolePath -Shown @($written | ForEach-Object { $_.Shown }) -Paths $OutputPaths
    $noHive = @(for ($i = 0; $i -lt $console.Blocks.Count; $i++) { if ($null -eq $hiveOf[$i]) { $console.Blocks[$i].Path } })
    $noOutput = @($OutputPaths | Where-Object { [Array]::IndexOf($fileOf, $_) -lt 0 })
    $runProblems = @(Get-ShellBagRunProblem -ToolRun $ToolRun -ConsoleProblem $ConsoleProblem -Console $console.Run -Blocks $console.Blocks -NoHive $noHive -NoOutput $noOutput)
    $readings = @(foreach ($path in $Paths) {
        $reading = New-ShellBagReading -HivePath $path -Alone $Alone -ToolRun $ToolRun -RunProblems $runProblems
        for ($i = 0; $i -lt $console.Blocks.Count; $i++) {
            if (-not [string]::Equals($hiveOf[$i], $path, [StringComparison]::Ordinal)) { continue }
            $reading.Blocks++
            $reading.Console = $console.Blocks[$i].Console
            $reading.Reading = Get-ParserHiveState -Console $reading.Console
            for ($j = 0; $j -lt $written.Count; $j++) { if ($written[$j].Block -eq $i) { $reading.OutputPath = $fileOf[$j] } }
        }
        $reading
    })
    return @{
        Readings   = $readings
        PassedOver = @($hiveOf | Where-Object { $null -ne $_ -and [Array]::IndexOf($Paths, $_) -lt 0 } | Select-Object -Unique)
    }
}

function Get-ShellBagLineProblem {
    # What is wrong with a line of SBECmd's JSON whose form is right; $null for
    # nothing. Its SourceFile is the path of the hive SBECmd read (inferred from
    # runs), so it has to be that of the hive the console names for the file; a
    # time has to be of the form tested, and none is no fault. Pure.
    param([hashtable]$Values, [string]$HivePath)
    if (-not [string]::Equals((ConvertTo-ExtendedLengthPath $Values['SourceFile']), (ConvertTo-ExtendedLengthPath $HivePath), [StringComparison]::Ordinal)) {
        return 'its SourceFile is not the hive its file is of'
    }
    foreach ($key in $ShellBagTimeKeys) {
        $problem = (Get-ToolTime -Text $Values[$key] -Form 'json' -NoTime @()).Problem
        if ($null -ne $problem) { return ('its {0} is {1}' -f $key, $problem) }
    }
    return $null
}

function Get-ShellBagReadingJudgement {
    # The judgement of one reading: how the process ended and what the console
    # shows of the hive. A PASS rests on one line in the output for each ShellBag
    # SBECmd counts, or on the key that would hold them not being there: a cut
    # hive is said to have no such key too (run), so that counts only with no
    # line on damage beside it. How the hive was read is Add-ParserHiveState's.
    # Pure.
    param([hashtable]$Reading)
    $judgement = New-ToolJudgement -Tool 'SBECmd'
    foreach ($problem in $Reading.RunProblems) { $judgement.Problems.Add($problem) }
    if ($Reading.ToolRun.Outcome -eq 'not started') { return $judgement }
    # Exit code 0 also stands for a file SBECmd took for no hive, of which it
    # prints no line (inferred).
    if ($Reading.Blocks -eq 0) { $judgement.Problems.Add('SBECmd did not read it'); return $judgement }
    if ($Reading.Blocks -gt 1) { $judgement.Problems.Add(('SBECmd names it {0} times' -f $Reading.Blocks)); return $judgement }
    $console = $Reading.Console
    Add-ConsoleJudgement -Judgement $judgement -Console $console -Patterns @(Get-ToolConsolePattern -Tool 'SBECmd') -UnknownIsProblem $true
    # A hive refused, or that ended in an error: its lines say that already.
    if ($console.Shown['no logs'] + $console.Shown['an error'] -gt 0) { return $judgement }

    $dataAfter = $console.Shown['data after the length in the header'] + $console.Shown['bytes read not the length']
    if ($console.Shown['no ShellBags key'] -gt 0) {
        if ($dataAfter -gt 0) { $judgement.Problems.Add('SBECmd found no ShellBags key, and its lines on the hive''s length say that part of it may not be read') }
        if ($console.Shown['bags found'] + $console.Shown['output written'] -gt 0) { $judgement.Problems.Add('SBECmd says that the hive has no ShellBags key, and that it read some') }
        return $judgement
    }
    $length = @{ Shown = $console.Shown; StopsAt = $null; BytesRead = $null }
    foreach ($match in $console.Groups['data after the length in the header']) { if ($null -ne $match['stop']) { $length.StopsAt = [Convert]::ToInt64($match['stop'], 16) } }
    foreach ($match in $console.Groups['bytes read not the length']) { $length.BytesRead = [Convert]::ToInt64($match['read'], 16) }
    if ($null -ne (Get-HiveLengthProblem -Console $length -BinsEnd $Reading.BinsEnd -Patterns $ParserHiveLines)) {
        $judgement.Problems.Add('the bytes SBECmd read are not the length in the hive''s header, so part of the hive may not be read')
    }
    if ($console.Shown['bags found'] -ne 1 -or $console.Shown['finished'] -ne 1) { $judgement.Problems.Add('SBECmd does not say how many ShellBags it found'); return $judgement }
    if ($console.Shown['output written'] -ne 1) { $judgement.Problems.Add('SBECmd does not say that it wrote its output'); return $judgement }
    if ($null -eq $Reading.OutputPath) { $judgement.Problems.Add('the file SBECmd says it wrote is not in its output folder'); return $judgement }
    $counted = [long]$console.Groups['bags found'][0]['bags']
    if ($counted -ne $Reading.Lines.Count) {
        $judgement.Problems.Add(('ShellBags SBECmd counts: {0}, lines in its output: {1}' -f (Format-Count $counted), (Format-Count $Reading.Lines.Count)))
    }
    $notRead = @($Reading.Lines | Where-Object { $null -ne $_.Problem })
    if ($notRead.Count -gt 0) {
        $judgement.Problems.Add(('lines of its output not read: {0}, the first: line {1}: {2}' -f (Format-Count $notRead.Count), (Format-Count $notRead[0].Line), $notRead[0].Problem))
    }
    return $judgement
}

function Get-ShellBagJudgement {
    # What SBECmd shows of a hive, from its one or two readings. -Logs: the
    # hive's logs, as Read-HiveLog gives them. Pure.
    param([object[]]$Readings, [object[]]$Logs)
    $judgement = New-ToolJudgement -Tool 'SBECmd'
    $noKey = 0   # the readings with no key that would hold ShellBags
    for ($i = 0; $i -lt $Readings.Count; $i++) {
        $reading = $Readings[$i]
        $ofReading = Get-ShellBagReadingJudgement -Reading $reading
        if ($reading.ToolRun.Outcome -ne 'not started' -and $reading.Blocks -eq 1) { Add-ParserHiveState -Judgement $ofReading -Reading $reading -Second ($i -gt 0) }
        if ($reading.Console.Shown['no ShellBags key'] -gt 0) { $noKey++ }
        Add-ParserReadingJudgement -Judgement $judgement -OfReading $ofReading -Second ($i -gt 0)
    }
    foreach ($part in (Get-ParserLogPart -Reading $Readings[0] -Logs $Logs)) { $judgement.FileParts.Add($part) }
    if ($judgement.Problems.Count + $judgement.PartsRead.Count + $judgement.FileParts.Count -eq 0) {
        $judgement.Pass = 'each ShellBag SBECmd counted was written out, and it reported no damage'
        if ($noKey -eq $Readings.Count) { $judgement.Pass = 'SBECmd found no key in it that would hold ShellBags, and reported no damage' }
    }
    return $judgement
}

function Read-ShellBagOutput {
    # Reads a reading's JSON file: its Lines, each that is wrong with its
    # Problem, and its Output. A file the console names for no hive is not read.
    param([hashtable]$Run, [hashtable]$File, [hashtable]$Reading, [hashtable]$LineReader)
    if ($null -eq $Reading.OutputPath) { return }
    $output = New-ToolOutput -File $File -Reading $Reading.Reading -ToolRun $Reading.ToolRun -OutputFile (Get-PathInRunFolder -RunFolder $Run.Folder -Path $Reading.OutputPath)
    $Reading.Lines = @(foreach ($line in (Read-ToolJsonLine -Path (ConvertTo-ExtendedLengthPath $Reading.OutputPath) -LineReader $LineReader)) {
        if ($null -eq $line.Problem) { $line.Problem = Get-ShellBagLineProblem -Values $line.Values -HivePath $Reading.HivePath }
        $line
    })
    $output.Lines = $Reading.Lines.Count
    $output.Problems = @(foreach ($line in $Reading.Lines) { if ($null -ne $line.Problem) { '{0}: {1}' -f $line.Line, $line.Problem } })
    $output.Kept = $output.Lines - $output.Problems.Count
    $Reading.Output = $output
    $Run.ToolOutputs += $output
}

function Get-ShellBagRecord {
    # A hive's records from its readings, two made one ($ShellBagJoinBy), each
    # with its ValueSource and its File. None has a time as its own: an entry's
    # times are of two openings, the folder and a key ($ShellBagTimeKeys).
    # -Problems: those of the hive's judgement (Get-ParserRecord).
    param([hashtable]$Run, [hashtable]$File, [object[]]$Readings, [object[]]$Problems)
    $read = @(foreach ($reading in $Readings) {
        $records = @(foreach ($line in $reading.Lines) {
            if ($null -ne $line.Problem) { continue }
            $record = New-ToolRecord -Tool 'SBECmd' -File $File -OutputFile $reading.Output.OutputFile -Line $line.Line -Values $line.Values -TimeKey $null
            if ($null -ne $Run.DateWindow) { $record.WindowPlacement = 'NoTime' }
            $record
        })
        @{ Problems = @($Problems); Output = @{ Reading = $reading.Reading }; Records = $records }
    })
    $second = $null
    if ($read.Count -gt 1) { $second = $read[1] }
    Get-HiveRecord -Reading $read[0] -SecondReading $second -Sources $HiveValueSources -KeyColumns $ShellBagJoinBy
}

function Invoke-ShellBagProcess {
    # Runs SBECmd once over a folder and returns a reading for each hive.
    # -Name: that of its output folder below native\SBECmd, which holds nothing
    # else; -Hives: @{ Path; File } each, where SBECmd finds it and its record;
    # -OtherHives: a path to the input's, of the others it can find there.
    param([hashtable]$Run, [string]$Folder, [string]$Name, [object[]]$Hives, $OtherHives, [bool]$Alone, [hashtable]$LineReader)
    $outputFolder = '{0}\native\SBECmd\{1}' -f $Run.Folder, $Name
    $extendedFolder = ConvertTo-ExtendedLengthPath $outputFolder
    $null = [System.IO.Directory]::CreateDirectory($extendedFolder)
    $consolePath = '{0}\SBECmd-console\{1}' -f $Run.WorkingFolder, $Name
    $toolRun = Invoke-ToolProcess -Run $Run -ToolName 'SBECmd' -ProgramPath $Run.Tools['SBECmd'].Path `
        -Arguments (Get-ShellBagArgument -Folder $Folder -OutputFolder $outputFolder -Alone $Alone) -WorkingFolder $Run.WorkingFolder `
        -StandardOutputPath ($consolePath + '.out') -StandardErrorPath ($consolePath + '.err')
    # By no row at all, so that NotKnown holds each line that is not blank.
    $console = Read-ToolConsole -ToolRun $toolRun -Patterns @()
    # The files as SBECmd names them: in the folder it was given.
    $outputPaths = @([System.IO.Directory]::GetFiles($extendedFolder) | ForEach-Object { '{0}\{1}' -f $outputFolder, [System.IO.Path]::GetFileName($_) })
    $made = Get-ShellBagReading -Paths @($Hives | ForEach-Object { $_.Path }) -OtherPaths @($OtherHives.Keys) -OutputPaths $outputPaths `
        -Lines $console.NotKnown -ConsoleProblem $console.Problem -ToolRun $toolRun -Alone $Alone
    for ($i = 0; $i -lt $Hives.Count; $i++) {
        $reading = $made.Readings[$i]
        Read-ShellBagOutput -Run $Run -File $Hives[$i].File -Reading $reading -LineReader $LineReader
        if ($reading.Console.Shown['bytes read not the length'] -gt 0) { $reading.BinsEnd = Read-HiveBinsEnd -HivePath $reading.HivePath }
    }
    $lines = @('native\SBECmd\{0}: {1} files, of {2} user hives' -f $Name, (Format-Count $outputPaths.Count), (Format-Count $Hives.Count))
    if ($made.PassedOver.Count -gt 0) {
        $lines += 'left out, hives SBECmd found in the folder too, read alone or not chosen to be read: {0}' -f (Format-Count $made.PassedOver.Count)
        $lines += @($made.PassedOver | ForEach-Object { $OtherHives[$_] } | Sort-Object)
    }
    Write-RunLogField 'Tool output' ($lines -join "`n")
    return $made.Readings
}

function Invoke-ShellBagReading {
    # The step 'reading the ShellBags': SBECmd over each profile folder with a
    # user hive that has a log, one after another, then once, with --nl, over
    # copies of the hives with none and of those whose logs it applied. Each
    # hive's entries go into $Run.ToolRecords['SBECmd'], whatever their times and
    # whether or not it passes, and its judgement into $Run.ToolJudgements.
    param([hashtable]$Run)
    if (-not $Run.Tools.ContainsKey('SBECmd')) { return }
    $hives = @(foreach ($file in $Run.FilesToRead) {
        if ($null -eq $file.ReadPath -or $null -ne $file.Main -or $file.Tools -cnotcontains 'SBECmd') { continue }
        @{ File = $file; Path = $file.ReadPath; HasLog = $false; LogFiles = @(Get-HiveLogFile -Run $Run -Hive $file); LogProblem = $null; Readings = @() }
    })
    if ($hives.Count -eq 0) { return }
    Initialize-ParserFolder -Run $Run -ToolName 'SBECmd'
    foreach ($hive in $hives) {
        try { $hive.HasLog = Test-HiveLogStaged -Files $hive.LogFiles } catch { $hive.LogProblem = 'its transaction logs could not be read: {0}' -f (Get-ErrorMessage $_.Exception) }
    }
    $lineReader = New-ToolLineReader -Tool 'SBECmd' -Keys $ToolOutputKeys
    # What a walk can find and is not judged by: the hives with no log, and files
    # not chosen: each file it takes for a hive has a name that ends in .dat
    # (inferred).
    $notChosen = Get-NotChosenPath -Intake $Run.Intake -FilesToRead $Run.FilesToRead
    $others = New-Object 'System.Collections.Generic.Dictionary[string,string]' -ArgumentList ([System.StringComparer]::Ordinal)
    foreach ($path in $notChosen.Keys) { if ($path.EndsWith('.dat', [StringComparison]::OrdinalIgnoreCase)) { $others[$path] = $notChosen[$path] } }
    foreach ($hive in $hives) { if (-not $hive.HasLog) { $others[$hive.Path] = $hive.File.InputPath } }
    $number = 0
    foreach ($batch in @(Split-FileByFolder -Files @($hives | Where-Object { $_.HasLog } | ForEach-Object { $_.File }))) {
        $number++
        $ofBatch = @($hives | Where-Object { $batch.Files.Contains($_.File) })
        $readings = @(Invoke-ShellBagProcess -Run $Run -Folder $batch.Folder -Name ('{0}-user-hives' -f $number) -Hives $ofBatch -OtherHives $others -Alone $false -LineReader $lineReader)
        for ($i = 0; $i -lt $ofBatch.Count; $i++) { $ofBatch[$i].Readings = @($readings[$i]) }
    }

    $copyFolder = '{0}\SBECmd' -f (ConvertTo-ExtendedLengthPath $Run.WorkingFolder)
    $copied = @()
    for ($i = 0; $i -lt $hives.Count; $i++) {
        $hive = $hives[$i]
        if ($hive.HasLog -and $hive.Readings[0].Reading -cne 'replayed') { continue }
        $name = '{0}-{1}' -f ($i + 1), $hive.Path.Substring($hive.Path.LastIndexOf('\') + 1)
        $copy = Copy-ParserHive -Run $Run -ToolName 'SBECmd' -File $hive.File -Folder ('{0}\{1}' -f $copyFolder, $name)
        if ($null -eq $copy.ToolRun) { $copied += @{ File = $hive.File; Path = $copy.Path; Hive = $hive }; continue }
        $hive.Readings += New-ShellBagReading -HivePath $hive.Path -Alone $true -ToolRun $copy.ToolRun -RunProblems @(Get-ToolRunProblem -ToolRun $copy.ToolRun)
    }
    if ($copied.Count -gt 0) {
        $readings = @(Invoke-ShellBagProcess -Run $Run -Folder $copyFolder -Name ('{0}-user-hives-alone' -f ($number + 1)) -Hives $copied -OtherHives @{} -Alone $true -LineReader $lineReader)
        for ($i = 0; $i -lt $copied.Count; $i++) { $copied[$i].Hive.Readings += $readings[$i] }
    }

    $records = New-Object 'System.Collections.Generic.List[object]'
    foreach ($hive in $hives) {
        # The logs of a hive not dirty are not opened: nothing is said of them.
        $logs = @()
        if ($hive.HasLog -and $hive.Readings[0].Reading -cin @('replayed', 'unreplayed')) {
            try { $logs = @(Read-HiveLog -Files $hive.LogFiles -Hive $hive.File) } catch { $hive.LogProblem = 'its transaction logs could not be read: {0}' -f (Get-ErrorMessage $_.Exception) }
        }
        $judgement = Get-ShellBagJudgement -Readings $hive.Readings -Logs $logs
        if ($null -ne $hive.LogProblem) {
            $judgement.Problems.Add($hive.LogProblem)
            $judgement.Pass = $null
        }
        $Run.ToolJudgements += @{ File = $hive.File; Judgement = $judgement }
        $ofHive = @(Get-ShellBagRecord -Run $Run -File $hive.File -Readings $hive.Readings -Problems $judgement.Problems.ToArray())
        $records.AddRange([object[]]$ofHive)
        Write-ParserHiveRecord -Run $Run -File $hive.File -ToolName 'SBECmd' -Readings $hive.Readings -Records $ofHive
    }
    $Run.ToolRecords['SBECmd'] = $records.ToArray()
}
