# SPDX-License-Identifier: 0BSD
# Copyright (C) 2026 by outis
#
# Functions of noctuary, read by noctuary.ps1; not a script to run.

function Get-RunOutcome {
    # The run's outcome and exit code, derived from its result alone:
    # STOPPED where the run stopped; otherwise the worse of its two checks.
    # Each is asked for by name, and any status but PASS and WARN counts as
    # FAIL, one that is missing or NOT RUN included: a verdict nothing
    # supports is never a PASS (fail closed). Pure.
    param([bool]$Stopped, [string]$IntakeStatus, [string]$ProcessingStatus)
    $outcome = 'PASS'
    foreach ($status in @($IntakeStatus, $ProcessingStatus)) {
        $counted = 'FAIL'
        if ($status -cin @('PASS', 'WARN')) { $counted = $status }
        if ($ExitCodes[$counted] -gt $ExitCodes[$outcome]) { $outcome = $counted }
    }
    if ($Stopped) { $outcome = 'STOPPED' }
    return @{ Outcome = $outcome; ExitCode = $ExitCodes[$outcome] }
}

function Write-RunLogEnd {
    # The end of run.log: where a stopped run stopped, the names of the loose
    # files that the Warnings only count, those of the event logs with no
    # event noctuary reads (no Warnings entry: nearly every log of a host is
    # one), then the console's own Warnings and result block.
    param([hashtable]$Run, [hashtable]$Outcome, [DateTime]$Finished)
    if ($null -ne $Run.StopCause) {
        $stoppedAt = $Run.StopStep
        if ($Run.StopLine -gt 0 -and $Run.StopFile) { $stoppedAt += ' (line {0} of {1})' -f $Run.StopLine, $Run.StopFile }
        elseif ($Run.StopLine -gt 0) { $stoppedAt += ' (script line {0})' -f $Run.StopLine }
        Write-RunLogField 'Stopped at' $stoppedAt
        Write-RunLogField 'Cause' $Run.StopCause
    }
    $names = @(Get-LooseFileRead -FilesToRead $Run.FilesToRead | ForEach-Object { $_.InputPath })
    if ($names.Count -gt 0) { Write-RunLogField 'Read beside' ((@('from beside the collection, not part of it:') + $names) -join "`n") }
    $names = @(Get-EventLogWithNoEvent -Outputs $Run.EventLogOutputs -FileOutcomes $Run.FileOutcomes)
    if ($names.Count -gt 0) { Write-RunLogField 'No event read' ((@('no record of an event noctuary reads:') + $names) -join "`n") }
    $lines = @('', 'Warnings') + @(Get-ConsoleWarningLine -Warnings $Run.Warnings) + '' +
        @(Get-ResultBlockLine -Run $Run -Outcome $Outcome -Finished $Finished)
    Write-RunLogLine ($lines -join "`r`n")
}

function Get-StopCauseLine {
    # The lines of a stopped run's end that say why it stopped. Pure.
    param([hashtable]$Run)
    $first = 'Cause'.PadRight($FieldLabelWidth) + ' : '
    foreach ($causeLine in ($Run.StopCause -split "`n")) {
        Split-ConsoleText -First $first -Next (' ' * ($FieldLabelWidth + 4)) -Text $causeLine -Whole (Get-PathLine $causeLine)
        $first = ' ' * ($FieldLabelWidth + 4)
    }
}

function Write-ConsoleEnd {
    # The console's end: where a stopped run stopped, the Warnings, the
    # result block and the run folder. Written to run in any language mode,
    # for a run stopped by it, as all it calls is.
    param([hashtable]$Run, [hashtable]$Outcome, [DateTime]$Finished)
    foreach ($line in $Run.EndingLines) { Write-ConsoleLine $line }
    if ($null -ne $Run.StopCause) {
        Write-ConsoleSection -Title 'Stopped'
        Write-ConsoleField 'Stopped at' $Run.StopStep
        foreach ($line in (Get-StopCauseLine -Run $Run)) { Write-ConsoleLine $line }
    }
    Write-ConsoleSection -Title 'Warnings'
    foreach ($line in (Get-ConsoleWarningLine -Warnings $Run.Warnings)) { Write-ConsoleStatusLine $line }
    # The run's counts, just before the result block, where the run did not
    # stop (ADR 0003), their blank line with them.
    if ($null -eq $Run.StopCause) { Write-ConsoleCount -Run $Run }
    Write-ConsoleLine
    foreach ($line in (Get-ResultBlockLine -Run $Run -Outcome $Outcome -Finished $Finished)) { Write-ConsoleStatusLine $line }
    if ($null -ne $Run.Folder) { Write-ConsoleLine ('Run folder: {0}' -f $Run.Folder) }
}

function Complete-Run {
    # The one exit path: removes the working folder, stops watching for a
    # Ctrl+C, restores the console's QuickEdit, removes a stopped run's
    # outputs, grades the checks where no step has, or the run has stopped,
    # derives the outcome, ends the run log once it is open, sets the last row
    # of the progress, ends the console, or has the display show its last frame
    # (Wait-ClosingPrompt then waits on it), and returns the exit code for
    # MAIN's exit. A run log that cannot be ended stops the run (a failed write).
    param([hashtable]$Run)
    Remove-WorkingFolder -Run $Run
    Disable-ControlCCancelling -Run $Run
    Restore-QuickEdit -Run $Run
    # ADR 0011: the analyser's outputs are those of a run that reached its end.
    $removed = 0
    if ($null -ne $Run.StopCause) { $removed = Remove-RunOutput -Run $Run }
    $removedText = '{0} removed; the run stopped before its end'
    $finished = [DateTime]::UtcNow
    $outcome = Get-GradedOutcome -Run $Run
    $runLogEnded = $false
    if ($null -ne $Run.WorkingFolderNotRemoved) { Add-EndingWarning -Run $Run -Item 'working folder' -Value $Run.WorkingFolderNotRemoved }
    if ($null -ne $script:RunLogPath) {
        try {
            if ($removed -gt 0) { Write-RunLogField 'Outputs' ($removedText -f $removed) }
            Write-RunLogEnd -Run $Run -Outcome $outcome -Finished $finished
            $runLogEnded = $true
        } catch {
            Add-EndingWarning -Run $Run -Item 'run.log' -Value ('could not be ended: {0}' -f (Get-ErrorMessage $_.Exception))
            if ($null -eq $Run.StopCause) {
                $Run.Step = 'ending the run log'
                Set-RunStopped -Run $Run -Cause (Get-ErrorMessage $_.Exception) -ScriptLine $_.InvocationInfo.ScriptLineNumber -ScriptName $_.InvocationInfo.ScriptName
                $outcome = Get-GradedOutcome -Run $Run
                $removed = Remove-RunOutput -Run $Run
            }
            # run.log did not take it.
            if ($removed -gt 0) { Write-EndingField -Run $Run -Label 'Outputs' -Value ($removedText -f $removed) }
        }
    }
    # A stopped run's rows are Set-RunStopped's.
    if ($null -eq $Run.StopCause) { Set-ProgressEnded -Run $Run }
    if (Test-DisplayShown) { & $script:DisplayShown.SetLastFrame -Run $Run -Outcome $outcome -Finished $finished -RunLogEnded $runLogEnded }
    if (-not (Test-DisplayShown)) {
        # Line mode, or a display that ended by itself.
        if ($null -ne $script:DisplayShown) { Stop-Display -Run $Run }
        Write-ConsoleEnd -Run $Run -Outcome $outcome -Finished $finished
    }
    return $outcome.ExitCode
}

function Get-GradedOutcome {
    # The outcome of the run as it stands at its end, its checks graded where
    # they are not, or where the run has stopped since. In a stopped run a
    # grading that fails must not hide why the run stopped: it is an entry
    # of the Warnings.
    param([hashtable]$Run)
    $stopped = $null -ne $Run.StopCause
    if ($stopped -or $null -eq $Run.IntakeGrade -or $null -eq $Run.ProcessingGrade) {
        try {
            Invoke-CheckGrading -Run $Run
        } catch {
            if (-not $stopped) { throw }
            $notGraded = New-CheckGrade -Status 'NOT RUN' -Covers 'not graded' -Detail 'not graded: see Warnings'
            $Run.IntakeGrade = $notGraded
            $Run.ProcessingGrade = $notGraded
            Add-EndingWarning -Run $Run -Item 'Warnings' -Value ('not whole, the checks could not be graded: {0}' -f (Get-ErrorMessage $_.Exception))
        }
    }
    return (Get-RunOutcome -Stopped $stopped -IntakeStatus $Run.IntakeGrade.Status -ProcessingStatus $Run.ProcessingGrade.Status)
}

function Complete-UnendedRun {
    # Ends a run that Complete-Run has not ended: one interrupted at any
    # point (no error stopped it, so this names the interruption), or one
    # whose ending failed. Always STOPPED's exit code. Where run.log already
    # holds an ending, this one follows it and is the one that holds.
    param([hashtable]$Run)
    if ($null -eq $Run.StopCause) {
        Set-RunStopped -Run $Run -Cause 'the run was interrupted (Ctrl+C, or its host stopping it)'
    }
    try {
        $null = Complete-Run -Run $Run
    } catch {
        if ($null -ne $script:DisplayShown) { Stop-Display -Run $Run }
        Write-ConsoleField 'Ending' ("the run could not be ended:`n{0}" -f (Get-ErrorMessage $_.Exception))
        Write-ConsoleStatusLine ('  RESULT: STOPPED - the run could not be ended (exit code {0})' -f $ExitCodes['STOPPED'])
    }
    return $ExitCodes['STOPPED']
}

function Get-TimelineCountText {
    # How many actions the timeline has, on how many rows, and how many with a
    # match, from $Run.RowCounts. Pure.
    param([hashtable]$Counts)
    return (Format-ActionCount -Actions $Counts['Rows'] -Rows $Counts['TimelineRows']) + '; with an indicator match: ' + (Format-Count $Counts['WithMatch'])
}

function Get-LevelCountText {
    # '<level> <actions>' for each level of criticality, 0 too, a text each. Pure.
    param([hashtable]$Counts)
    foreach ($level in $CriticalityLevels) { $level.Substring(2) + ' ' + (Format-Count ([int]$Counts['ByCriticality'][$level])) }
}

function Get-CountLine {
    # The lines of the run's counts, all six levels always. For a run that did
    # not stop; none where its later steps did not run (RowCounts $null). Pure.
    param([hashtable]$Run)
    $counts = $Run.RowCounts
    if ($null -eq $counts) { return }
    $levels = @(Get-LevelCountText -Counts $counts)
    'Timeline'.PadRight(15) + (Get-TimelineCountText -Counts $counts)
    Split-ConsoleText -First 'Criticality'.PadRight(15) -Next (' ' * 15) -Text ($levels -join ', ') -Whole $levels
    'Noise file'.PadRight(15) + (Format-ActionCount -Actions $counts['Dropped'] -Rows $counts['NoiseRows'])
}

function Get-SheetSplitLine {
    # The lines on each output that goes on in further sheets of its workbook;
    # none where the rows were not counted, as Get-CountLine. Pure.
    param([hashtable]$Run)
    if ($null -eq $Run.RowCounts) { return }
    foreach ($split in $Run.OutputsSplitOverSheets) { Split-ConsoleText -First '  ' -Next '    ' -Text ('INFO: ' + $split) }
}

function Write-ConsoleCount {
    # The run's counts on the console, just before the result block, in every
    # mode (ADR 0003). Called where the run did not stop.
    param([hashtable]$Run)
    foreach ($line in (Get-CountLine -Run $Run)) { Write-ConsoleLine $line }
    foreach ($line in (Get-SheetSplitLine -Run $Run)) { Write-ConsoleStatusLine $line }
}

function Remove-WorkingFolder {
    # Removes the run's working folder, where it made one: called by
    # Complete-Run, which every ending goes through, and not a step, since no
    # step runs after a stop. Never throws: a failure is kept in
    # $Run.WorkingFolderNotRemoved, for the Warnings, and in run.log. The
    # folder is forgotten last, so that where an interruption cuts this
    # short, the ending that follows it removes what is left.
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '',
        Justification = 'The run''s own temporary folder; noctuary declares no -WhatIf (no ShouldProcess support).')]
    param([hashtable]$Run)
    if ($null -eq $Run.WorkingFolder) { return }
    $folder = $Run.WorkingFolder
    $extendedPath = ConvertTo-ExtendedLengthPath $folder
    try {
        if ([System.IO.Directory]::Exists($extendedPath)) { [System.IO.Directory]::Delete($extendedPath, $true) }
        $outcome = '{0}: removed' -f $folder
    } catch {
        $outcome = '{0}: could not be removed, and may hold copies of evidence: {1}' -f $folder, (Get-ErrorMessage $_.Exception)
        $Run.WorkingFolderNotRemoved = $outcome
    }
    try {
        Write-RunLogField 'Working folder' $outcome
    } catch {
        if ($null -ne $Run.WorkingFolderNotRemoved) { $Run.WorkingFolderNotRemoved = '{0} (run.log: {1})' -f $outcome, (Get-ErrorMessage $_.Exception) }
    }
    $Run.WorkingFolder = $null
}

function Remove-RunOutput {
    # Removes each of the analyser's output files of $Run.Outputs that is
    # there, and the folder of long values with all in it, counted as one: a
    # run that stops leaves none (ADR 0011). The tool output and
    # run.log are not in that list. Never throws: a file that cannot be
    # removed is named on the console and, where it takes it, in run.log.
    # Returns the number of files removed, those a failed walk removed itself
    # (marked Removed) among them, each counted once.
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '',
        Justification = 'The run''s own outputs; noctuary declares no -WhatIf (no ShouldProcess support).')]
    param([hashtable]$Run)
    $removed = 0
    foreach ($file in $Run.Outputs) {
        try {
            if ($file['Removed']) {
                $file['Removed'] = $false
                $removed++
                continue
            }
            if ($file['Form'] -ceq 'folder') {
                $extendedPath = ConvertTo-ExtendedLengthPath $file['Path']
                if (-not [System.IO.Directory]::Exists($extendedPath)) { continue }
                [System.IO.Directory]::Delete($extendedPath, $true)
                $removed++
                continue
            }
            if (-not [System.IO.File]::Exists($file['Path'])) { continue }
            [System.IO.File]::Delete($file['Path'])
            $removed++
        } catch {
            $problem = "{0}: could not be removed,`nand is no output of a whole run:`n{1}" -f $file['Path'], (Get-ErrorMessage $_.Exception)
            Write-EndingField -Run $Run -Label 'Output' -Value $problem
            try { Write-RunLogField 'Output' $problem } catch { $null = $_ }
        }
    }
    return $removed
}
