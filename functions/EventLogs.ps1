# SPDX-License-Identifier: 0BSD
# Copyright (C) 2026 by outis
#
# Functions of noctuary, read by noctuary.ps1; not a script to run.

# Change 1-evtx-run: the event logs read with EvtxECmd: its plain JSON, with
# the records it recovers (ADR 0010), each line counted for its file. What
# is said of EvtxECmd here is the knowledge base's at 1c513dcc, with its
# grade: its options, filters and exit codes of 2026.10.2 or 2026.11.0,
# carried to 2026.12.0 (extrapolated); the form of its JSON (keys, types,
# times, line breaks) of 2026.11.0, for 2026.12.0 as $ToolOutputKeys says.

function Invoke-EventLogReading {
    # The step 'reading the event logs': runs EvtxECmd over the event logs
    # that have a ReadPath and reads what it wrote. A process or an output
    # that fails is recorded (New-EventLogOutput) and the others still run.
    param([hashtable]$Run)
    $Run.EventRecords = New-Object 'System.Collections.Generic.List[object]'
    $files = @($Run.FilesToRead | Where-Object { $_.Role -eq 'event log' -and $null -ne $_.ReadPath })
    if ($files.Count -eq 0) {
        Write-RunLogField 'Event logs' 'none to read'
        return
    }
    if (-not $Run.Tools.ContainsKey('EvtxECmd')) {
        Write-RunLogField 'Event logs' ('files: {0}, not read: the run goes on without EvtxECmd' -f (Format-Count $files.Count))
        return
    }
    $eventsById = Get-EventToReadById -Events $EventsToRead
    $form = Get-ToolOutputForm -Tool 'EvtxECmd' -Keys $ToolOutputKeys
    $programPath = $Run.Tools['EvtxECmd'].Path
    $mapsFolder = [System.IO.Path]::Combine([System.IO.Path]::GetDirectoryName($programPath), 'Maps')
    $outputFolder = [System.IO.Path]::Combine($Run.Folder, 'native\EvtxECmd')
    $null = [System.IO.Directory]::CreateDirectory((ConvertTo-ExtendedLengthPath $outputFolder))
    if ($null -eq $Run.WorkingFolder) {
        $Run.WorkingFolder = New-WorkingFolder -TempFolder ([System.IO.Path]::GetTempPath()) -StartUtc $Run.StartUtc -InputPath $Run.Intake.InputPath
        Write-RunLogField 'Working folder' $Run.WorkingFolder
    }
    $batches = @(Split-EventLogByFolder -Files $files)
    Write-RunLogField 'Event logs' ("files: {0}, EvtxECmd processes: {1}`nevents read: {2}, filtered by noctuary" -f
        (Format-Count $files.Count), (Format-Count $batches.Count), (Format-EventIdList -EventsById $eventsById))
    Write-RunLogField 'EvtxECmd maps' (Get-MapFolderDescription -MapsFolder $mapsFolder)

    # The console's files: a name of this run's own, so that none is there yet.
    $consoleName = 'EvtxECmd-{0}' -f [Guid]::NewGuid().ToString('N').Substring(0, 8)
    $number = 0
    foreach ($batch in $batches) {
        $number++
        $outputName = 'event-logs-{0}.json' -f $number
        $outputPath = [System.IO.Path]::Combine($outputFolder, $outputName)
        $output = New-EventLogOutput -Files $batch.Files -OutputFile (Get-PathInRunFolder -RunFolder $Run.Folder -Path $outputPath)
        $Run.EventLogOutputs += $output
        $Run.ToolOutputs += $output.FileOutputs
        $arguments = Get-EvtxECmdArgument -Batch $batch -OutputFolder $outputFolder -OutputName $outputName -MapsFolder $mapsFolder
        $consolePath = [System.IO.Path]::Combine($Run.WorkingFolder, ('{0}-{1}' -f $consoleName, $number))
        $toolRun = Invoke-ToolProcess -Run $Run -ToolName 'EvtxECmd' -ProgramPath $programPath -Arguments $arguments `
            -WorkingFolder $Run.WorkingFolder -StandardOutputPath ($consolePath + '-output.txt') -StandardErrorPath ($consolePath + '-error.txt')
        $output.ToolRun = $toolRun
        foreach ($fileOutput in $output.FileOutputs) { $fileOutput.ToolRun = $toolRun }
        $runProblem = Get-EvtxECmdRunProblem -ToolRun $toolRun
        if ($null -ne $runProblem) { $output.Problems.Add($runProblem) }
        # Read whatever the process's end was (ADR 0009): what it wrote counts.
        try {
            Read-EventLogOutput -Run $Run -Path $outputPath -Output $output -Form $form -EventsById $eventsById
        } catch {
            $output.Problems.Add(('not read past line {0}: {1}' -f (Format-Count $output.Lines), (Get-ErrorMessage $_.Exception)))
        }
        Write-RunLogField 'Tool output' ((Format-EventLogOutput -Output $output -ProblemsShown $EventLogProblemsShown) -join "`n")
    }
}

function New-EventLogOutput {
    # A record of $Run.EventLogOutputs: one EvtxECmd process's output file.
    # A file's lines are all in its own record (New-ToolOutput); what can be
    # put to no one file is here, and is never a pass for the files read.
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '',
        Justification = 'Makes hashtables in memory; changes nothing outside them.')]
    param([object[]]$Files, [string]$OutputFile)
    $fileOutputs = @(foreach ($file in $Files) {
        $fileOutput = New-ToolOutput -File $file -Reading 'event log' -OutputFile $OutputFile -ToolRun $null
        $fileOutput.Problems = New-Object 'System.Collections.Generic.List[string]'
        # For Processing: its lines that are neither recovered nor of a hidden
        # record, and the RecordNumber of each.
        $fileOutput['LiveLines'] = [long]0
        $fileOutput['LiveNumbers'] = New-Object 'System.Collections.Generic.HashSet[long]'
        # The earliest and latest TimeCreated of those lines, kept or left out,
        # as written; $null where none has one of the form tested.
        $fileOutput['FirstTimeText'] = $null
        $fileOutput['LastTimeText'] = $null
        # The RecordNumber of the line that set FirstTimeText, and the time it
        # replaced, for Remove-CutRecord.
        $fileOutput['FirstTimeNumber'] = $null
        $fileOutput['FirstTimeBefore'] = $null
        # Of a loose log, one with no path on the host in an input with no
        # collection, what those lines tell Find-LooseSystemLog: whether one
        # names another channel than System, and the highest EventRecordID of
        # those that name System, $null where none does.
        $fileOutput['IsLoose'] = $null -eq $file['HostPath'] -and -not $file['Beside']
        $fileOutput['HoldsOtherChannel'] = $false
        $fileOutput['HighestSystemRecordId'] = $null
        # Which of the live lines, from 1, first named another channel, for
        # Remove-CutRecord.
        $fileOutput['OtherChannelLiveLine'] = $null
        $fileOutput
    })
    return @{
        OutputFile   = $OutputFile  # the output file, from the run folder
        ToolRun      = $null        # the process: its record in $Run.ToolRuns
        FileOutputs  = $fileOutputs # the records in $Run.ToolOutputs of the files it was given
        Lines        = [long]0      # the lines read; the last one's number
        Unplaced     = New-Object 'System.Collections.Generic.List[string]' # lines put to no file given, '<line>: <why>'
        TimesNotRead = [long]0      # records kept whose TimeCreated is not in the form tested: they have no TimeUtc
        NotParsed    = [long]0      # the lines left out as of a form already parsed, not parsed themselves
        Problems     = New-Object 'System.Collections.Generic.List[string]' # of the process and the file as a whole
    }
}

function Get-EventToReadById {
    # -Events ($EventsToRead) by event ID, a [long], to WindowOnTimeCreated;
    # an ID listed twice is refused. Pure.
    param([object[]]$Events)
    $eventsById = @{}
    foreach ($row in $Events) {
        if ($eventsById.ContainsKey([long]$row['EventId'])) { throw ('$EventsToRead lists event {0} twice' -f $row['EventId']) }
        $eventsById[[long]$row['EventId']] = $row['WindowOnTimeCreated']
    }
    if ($eventsById.Count -eq 0) { throw '$EventsToRead lists no event' }
    return $eventsById
}

function Format-EventIdList {
    # The event IDs in ascending order, joined by commas. Pure.
    param([hashtable]$EventsById)
    return (@($EventsById.Keys | Sort-Object) -join ',')
}

function Split-EventLogByFolder {
    # The files as one process each reads them: @{ Folder; Files }, Folder
    # $null for a file read alone. A folder is read whole (-d) where every
    # .evtx file below it is one of the files, at its ReadPath, a folder of
    # one file too; -d and -f both read a \\?\ path (run; -f inferred from
    # runs, 2026.11.0). What -d takes (inferred): every file below the folder
    # named *.evtx, letter case aside, bar junctions and links and what is
    # below them, which Get-FolderListing leaves out of Files too.
    param([object[]]$Files)
    $remaining = New-Object 'System.Collections.Generic.Dictionary[string,object]' -ArgumentList ([System.StringComparer]::Ordinal)
    $folders = New-Object 'System.Collections.Generic.HashSet[string]' -ArgumentList ([System.StringComparer]::Ordinal)
    foreach ($file in $Files) {
        $remaining.Add($file.ReadPath, $file)
        $folder = $file.ReadPath.Substring(0, $file.ReadPath.LastIndexOf('\'))
        if ($folder.EndsWith(':')) { $folder += '\' }
        $null = $folders.Add($folder)
    }
    # The shortest first: a folder comes before the folders inside it.
    foreach ($folder in @($folders | Sort-Object -Property { $_.Length })) {
        $prefix = $folder.TrimEnd('\') + '\'
        # None left: a folder read whole already holds it.
        if (@($remaining.Keys | Where-Object { $_.StartsWith($prefix, [StringComparison]::Ordinal) }).Count -eq 0) { continue }
        $listing = Get-FolderListing -Folder $folder
        if ($listing.Unlisted.Count -gt 0) { continue }
        $found = @($listing.Files | Where-Object { $_.Path.EndsWith('.evtx', [StringComparison]::OrdinalIgnoreCase) } | ForEach-Object { $prefix + $_.Path })
        if ($found.Count -eq 0 -or @($found | Where-Object { -not $remaining.ContainsKey($_) }).Count -gt 0) { continue }
        @{ Folder = $folder; Files = @(foreach ($path in $found) { $remaining[$path] }) }
        foreach ($path in $found) { $null = $remaining.Remove($path) }
    }
    foreach ($file in $Files) {
        if ($remaining.ContainsKey($file.ReadPath)) { @{ Folder = $null; Files = @($file) } }
    }
}

function Get-EvtxECmdArgument {
    # The arguments of one EvtxECmd process. Pure.
    # - --dedupe false: by default a file whose content a file before it had
    #   is skipped under -d, with no line that says so (inferred; run for
    #   two identical logs).
    # - --rr: the records it recovers too (ADR 0010); --co false: no console
    #   log file (ADR 0009).
    # - --maps: the folder whose digest run.log holds, not a default.
    # - No filter of EvtxECmd's, by event or by time: noctuary leaves out what
    #   is not read, which costs no more (ADR 0004), and every record written
    #   out is what a log's records are counted against (ADR 0009) and what
    #   the time span the overview gives it rests on.
    param([hashtable]$Batch, [string]$OutputFolder, [string]$OutputName, [string]$MapsFolder)
    if ($null -ne $Batch.Folder) { @('-d', $Batch.Folder, '--dedupe', 'false') } else { @('-f', $Batch.Files[0].ReadPath) }
    @('--json', $OutputFolder, '--jsonf', $OutputName, '--rr', '--co', 'false', '--maps', $MapsFolder)
}

function Read-EventLogOutput {
    # Reads one output file line by line into $Run.EventRecords, and counts
    # each line in -Output: for the file its SourceFile names, as kept, left
    # out or a problem; in Unplaced where it can be put to none of them.
    # SourceFile is the path EvtxECmd was given or found, \\?\ kept (under
    # -d run, under -f inferred from runs, 2026.11.0), so it is compared with
    # ReadPath exactly. Each line holds one JSON object, with no line break
    # inside it (inferred, 2026.11.0; 2026.12.0 as $ToolOutputKeys says); a
    # run that keeps no record writes the byte order mark alone (run).
    # Parsing every line took 100 s of a 122 s run on one collection's 55,851
    # lines, so a line of an event not read is left out unparsed where its
    # text has the shape of one parsed whole and found of the form tested
    # (ADR 0007). The shape is the line with each value replaced by a mark
    # and its type, so it holds every key, and whatever is no value of a type
    # tested: a new key, a value of another type or a cut makes another
    # shape, and that line is parsed. A shape is taken only with a mark for
    # every value parsed, so none in it is nested or given twice.
    param([hashtable]$Run, [string]$Path, [hashtable]$Output, [System.Collections.Generic.Dictionary[string, object]]$Form, [hashtable]$EventsById)
    $extendedPath = ConvertTo-ExtendedLengthPath $Path
    if (-not [System.IO.File]::Exists($extendedPath)) { $Output.Problems.Add('the output file is missing'); return }
    if ((New-Object System.IO.FileInfo -ArgumentList $extendedPath).Length -eq 0) {
        $Output.Problems.Add('the output file is empty, without the byte order mark a finished run writes')
        return
    }
    $outputByPath = New-Object 'System.Collections.Generic.Dictionary[string,object]' -ArgumentList ([System.StringComparer]::Ordinal)
    foreach ($fileOutput in $Output.FileOutputs) { $outputByPath.Add($fileOutput.File.ReadPath, $fileOutput) }
    $eventPattern = New-Object regex -ArgumentList '"EventId":([0-9]{1,9})[,}]', 'Compiled'
    $sourcePattern = New-Object regex -ArgumentList '"SourceFile":"(?:[^"\\]|\\.)*"', 'Compiled'
    $valuePattern = New-Object regex -ArgumentList (':(?:(")(?>(?:[^"\\\x00-\x1f]+|\\(?:["\\/bfnrt]|u[0-9a-fA-F]{4}))*)"|' +
        '-?(?:0|[1-9][0-9]{0,17})|(true|false))(?=[,}])'), 'Compiled'
    $mark = [char]1   # in no line of JSON as it stands: a control character is escaped there
    # Each shape, and whether its lines are live: the Recovered key and
    # HiddenRecord's true are part of it.
    $shapes = New-Object 'System.Collections.Generic.Dictionary[string,bool]' -ArgumentList ([System.StringComparer]::Ordinal)
    $numberPattern = New-Object regex -ArgumentList '"RecordNumber":([0-9]{1,18})[,}]', 'Compiled'
    # The form ConvertFrom-ToolTimeText takes: of one length, so its texts stand
    # in the order of their times.
    $timePattern = New-Object regex -ArgumentList '"TimeCreated":"([0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}\.[0-9]{7}Z)"', 'Compiled'
    $channelPattern = New-Object regex -ArgumentList '"Channel":"((?:[^"\\]|\\.)*)"', 'Compiled'
    $recordIdPattern = New-Object regex -ArgumentList '"EventRecordId":"([0-9]{1,18})"', 'Compiled'
    $isLive = $false
    # By SourceFile, as the text has it: the file a line parsed was put to.
    $outputBySource = New-Object 'System.Collections.Generic.Dictionary[string,object]' -ArgumentList ([System.StringComparer]::Ordinal)
    $reader = New-Object System.IO.StreamReader -ArgumentList $extendedPath, ([System.Text.Encoding]::UTF8)
    try {
        while ($null -ne ($line = $reader.ReadLine())) {
            $Output.Lines++
            $shape = $null
            $eventMatch = $eventPattern.Match($line)
            if ($eventMatch.Success -and -not $EventsById.ContainsKey([long]$eventMatch.Groups[1].Value) -and $line.IndexOf($mark) -lt 0) {
                $shape = $valuePattern.Replace($line, (':{0}$1$2' -f $mark))
                $source = $sourcePattern.Match($line).Value
                $fileOutput = $null
                if ($shapes.TryGetValue($shape, [ref]$isLive) -and $outputBySource.TryGetValue($source, [ref]$fileOutput)) {
                    $fileOutput.Lines++
                    $fileOutput.LeftOutByEvent++
                    if ($isLive) {
                        $fileOutput.LiveLines++
                        $null = $fileOutput.LiveNumbers.Add([long]$numberPattern.Match($line).Groups[1].Value)
                        $time = $timePattern.Match($line).Groups[1].Value
                        if ($time -cne '') {
                            if ($null -eq $fileOutput.FirstTimeText -or [string]::CompareOrdinal($time, $fileOutput.FirstTimeText) -lt 0) {
                                $fileOutput.FirstTimeBefore = $fileOutput.FirstTimeText
                                $fileOutput.FirstTimeText = $time
                                $fileOutput.FirstTimeNumber = [long]$numberPattern.Match($line).Groups[1].Value
                            }
                            if ([string]::CompareOrdinal($time, $fileOutput.LastTimeText) -gt 0) { $fileOutput.LastTimeText = $time }
                        }
                        if ($fileOutput.IsLoose) {
                            Add-LooseLogRecord -FileOutput $fileOutput -Channel $channelPattern.Match($line).Groups[1].Value -EventRecordId $recordIdPattern.Match($line).Groups[1].Value
                        }
                    }
                    $Output.NotParsed++
                    continue
                }
            }
            $read = ConvertFrom-ToolOutputLine -Line $line -Form $Form
            if ($null -ne $read.Values) { $sourceFile = $read.Values['SourceFile'] } else { $sourceFile = Get-LineSourceFile -Line $line }
            if ($null -eq $sourceFile -and $Output.FileOutputs.Count -eq 1) { $sourceFile = $Output.FileOutputs[0].File.ReadPath }
            if ($null -eq $sourceFile -or -not $outputByPath.ContainsKey($sourceFile)) {
                if ($null -ne $read.Problem) { $why = $read.Problem } else { $why = 'its SourceFile is no file EvtxECmd was given' }
                $Output.Unplaced.Add(('{0}: {1}' -f $Output.Lines, $why))
                continue
            }
            $fileOutput = $outputByPath[$sourceFile]
            $fileOutput.Lines++
            if ($null -eq $read.Values) {
                $fileOutput.Problems.Add(('{0}: {1}' -f $Output.Lines, $read.Problem))
                continue
            }
            $isLive = -not $read.Values.ContainsKey('Recovered') -and -not $read.Values['HiddenRecord']
            if ($isLive) {
                $fileOutput.LiveLines++
                $null = $fileOutput.LiveNumbers.Add([long]$read.Values['RecordNumber'])
                $time = $read.Values['TimeCreated']
                if ($null -ne $time -and $null -ne (ConvertFrom-ToolTimeText -Text $time)) {
                    if ($null -eq $fileOutput.FirstTimeText -or [string]::CompareOrdinal($time, $fileOutput.FirstTimeText) -lt 0) {
                        $fileOutput.FirstTimeBefore = $fileOutput.FirstTimeText
                        $fileOutput.FirstTimeText = $time
                        $fileOutput.FirstTimeNumber = [long]$read.Values['RecordNumber']
                    }
                    if ([string]::CompareOrdinal($time, $fileOutput.LastTimeText) -gt 0) { $fileOutput.LastTimeText = $time }
                }
                if ($fileOutput.IsLoose) { Add-LooseLogRecord -FileOutput $fileOutput -Channel $read.Values['Channel'] -EventRecordId $read.Values['EventRecordId'] }
            }
            $eventId = [long]$read.Values['EventId']
            if (-not $EventsById.ContainsKey($eventId)) {
                $fileOutput.LeftOutByEvent++
                if ($null -ne $shape -and ($shape.Split($mark).Count - 1) -eq $read.Values.Count) {
                    $shapes[$shape] = $isLive
                    $outputBySource[$source] = $fileOutput
                }
                continue
            }
            $record = New-ToolRecord -Tool 'EvtxECmd' -File $fileOutput.File -OutputFile $Output.OutputFile -Line $Output.Lines `
                -Values $read.Values -TimeKey 'TimeCreated'
            if ($null -ne $Run.DateWindow) {
                if ($null -eq $record.TimeUtc) {
                    $record.WindowPlacement = 'NoTime'
                } else {
                    $record.WindowPlacement = Get-DateWindowPlacement -Time $record.TimeUtc -TimeKnownUtc $true -DateWindow $Run.DateWindow
                }
                if ($record.WindowPlacement -eq 'Outside' -and $EventsById[$eventId]) { $fileOutput.LeftOutByWindow++; continue }
            }
            if ($null -ne $record.TimeText -and $null -eq $record.TimeUtc) { $Output.TimesNotRead++ }
            $fileOutput.Kept++
            $Run.EventRecords.Add($record)
        }
    } finally {
        $reader.Dispose()
    }
}

function Add-LooseLogRecord {
    # Keeps in a loose log's -FileOutput what one of its records tells
    # Find-LooseSystemLog (New-EventLogOutput), whether noctuary reads its
    # event or not and whatever the date window. A record that names no
    # channel tells nothing. LiveLines counts this record already.
    param([hashtable]$FileOutput, [string]$Channel, [string]$EventRecordId)
    if ($Channel -eq '') { return }
    if ($Channel -ne 'System') {
        if (-not $FileOutput.HoldsOtherChannel) {
            $FileOutput.OtherChannelLiveLine = $FileOutput.LiveLines
            $FileOutput.HoldsOtherChannel = $true
        }
        return
    }
    $number = [long]0   # what a text that is no number leaves it
    $null = [long]::TryParse($EventRecordId, [Globalization.NumberStyles]::None, [Globalization.CultureInfo]::InvariantCulture, [ref]$number)
    if ($null -eq $FileOutput.HighestSystemRecordId -or $number -gt $FileOutput.HighestSystemRecordId) { $FileOutput.HighestSystemRecordId = $number }
}

function Get-LineSourceFile {
    # The SourceFile of a line that is not of the form tested, so that its
    # problem is put to its file; $null where the line gives none. Pure.
    param([string]$Line)
    try { $parsed = ConvertFrom-Json -InputObject $Line -ErrorAction Stop } catch { return $null }
    if ($parsed -isnot [System.Management.Automation.PSCustomObject]) { return $null }
    $property = $parsed.PSObject.Properties['SourceFile']
    if ($null -eq $property -or $property.Value -isnot [string]) { return $null }
    return $property.Value
}

function Get-MapFolderDescription {
    # What run.log records of the maps EvtxECmd reads (ADR 0009): their
    # number and one SHA-256 over them all. It reads the *.map files at the
    # top of the folder (inferred); a missing folder only warns, and a map
    # that is not valid ends its run with exit code 1 (inferred; run for one
    # such map). noctuary reads no key a map fills, so maps that cannot be
    # read here stop nothing.
    param([string]$MapsFolder)
    try {
        if (-not [System.IO.Directory]::Exists($MapsFolder)) { return ('{0}: no such folder; no map read' -f $MapsFolder) }
        # EndsWith, since Windows also matches *.map to longer extensions.
        [string[]]$names = @([System.IO.Directory]::GetFiles($MapsFolder) | Where-Object { $_.EndsWith('.map', [StringComparison]::OrdinalIgnoreCase) } |
            ForEach-Object { [System.IO.Path]::GetFileName($_) })
        [Array]::Sort($names, [System.StringComparer]::Ordinal)
        $lines = foreach ($name in $names) { "{0}  {1}`n" -f (Get-FileSha256 -Path ([System.IO.Path]::Combine($MapsFolder, $name))), $name }
        $sha256 = [System.Security.Cryptography.SHA256]::Create()
        try { $hash = $sha256.ComputeHash([System.Text.Encoding]::UTF8.GetBytes((@($lines) -join ''))) } finally { $sha256.Dispose() }
        $digest = [BitConverter]::ToString($hash).Replace('-', '').ToLowerInvariant()
        return ("{0}: {1} map files`nSHA-256 over '<SHA-256>  <name>', a line each, by name:`n{2}" -f
            $MapsFolder, (Format-Count $names.Count), $digest)
    } catch {
        return ('{0}: not recorded: {1}' -f $MapsFolder, (Get-ErrorMessage $_.Exception))
    }
}

function Get-EventLogOutputProblem {
    # Every problem of one output, a line each: of the process and the file,
    # then the lines put to no file, then each file's own. Pure.
    param([hashtable]$Output)
    foreach ($problem in $Output.Problems) { $problem }
    foreach ($unplaced in $Output.Unplaced) { 'line {0}; put to no file' -f $unplaced }
    foreach ($fileOutput in $Output.FileOutputs) {
        foreach ($problem in $fileOutput.Problems) { 'line {0}; from {1}' -f $problem, $fileOutput.File.InputPath }
    }
}

function Format-EventLogOutput {
    # The run log's lines on one output: its counts, then its problems, the
    # first -ProblemsShown of them. Names files and keys, never a value of a
    # record. Pure.
    param([hashtable]$Output, [int]$ProblemsShown)
    $totals = @{ Kept = [long]0; LeftOutByEvent = [long]0; LeftOutByWindow = [long]0; Problems = [long]0 }
    foreach ($fileOutput in $Output.FileOutputs) {
        foreach ($count in @('Kept', 'LeftOutByEvent', 'LeftOutByWindow')) { $totals[$count] += $fileOutput[$count] }
        $totals.Problems += $fileOutput.Problems.Count
    }
    '{0}, of {1} event logs' -f $Output.OutputFile, (Format-Count $Output.FileOutputs.Count)
    'lines: {0}' -f (Format-Count $Output.Lines)
    'kept: {0}' -f (Format-Count $totals.Kept)
    'left out by noctuary, not an event it reads: {0}' -f (Format-Count $totals.LeftOutByEvent)
    if ($Output.NotParsed -gt 0) { 'of these, not parsed, of the form of a line parsed: {0}' -f (Format-Count $Output.NotParsed) }
    'left out by noctuary, outside the date window: {0}' -f (Format-Count $totals.LeftOutByWindow)
    'not of the form tested, or of no file given: {0}' -f (Format-Count ($totals.Problems + $Output.Unplaced.Count))
    if ($Output.TimesNotRead -gt 0) { 'kept, their time not in the form tested: {0}' -f (Format-Count $Output.TimesNotRead) }
    $problemCount = $totals.Problems + $Output.Unplaced.Count + $Output.Problems.Count
    Get-EventLogOutputProblem -Output $Output | Select-Object -First $ProblemsShown | ForEach-Object { 'problem: {0}' -f $_ }
    if ($problemCount -gt $ProblemsShown) { 'and {0} more' -f (Format-Count ($problemCount - $ProblemsShown)) }
}
