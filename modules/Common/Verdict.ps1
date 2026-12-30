# SPDX-License-Identifier: 0BSD
# Copyright (C) 2026 by outis
#
# Functions of noctuary, read by noctuary.ps1; not a script to run.

# Change 1-verdict. First "The grading": the run's two checks, each with a
# status of its own (ADR 0003), and the one list of Warnings. Then "The
# frame": the console's opening, the Warnings section and the result block,
# which ends run.log too. All that the end of a run calls is written to run
# in any language mode, for a run stopped by it.

# The grading.

function New-CheckGrade {
    # What a check came to. Status: PASS, WARN, FAIL or NOT RUN. Covers: its
    # words on the verdict line. Detail: its row in the result block. Judged:
    # $false where a FAIL is that of a check with no result.
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '',
        Justification = 'Makes a hashtable in memory; changes nothing outside it.')]
    param([string]$Status, [string]$Covers, [string]$Detail, [bool]$Judged = $true)
    return @{ Status = $Status; Covers = $Covers; Detail = $Detail; Judged = $Judged }
}

function Get-IntakeGrade {
    # Intake's grade from its check (Get-IntakeCheck): only 'verified' is a
    # PASS, and no result, or one not known, a FAIL. The zip's hash covers
    # the zip alone: with loose files read from beside it (-LooseFilesRead)
    # the input as read is not verified, a WARN (ADR 0002, 0003). Pure.
    param([hashtable]$IntakeCheck, [int]$ZipParts = 1, [int]$LooseFilesRead = 0)
    [string]$result = ''   # as text: a list that holds 'verified' is no result known
    $reason = ''
    if ($null -ne $IntakeCheck) {
        $result = $IntakeCheck['Result']
        $reason = ConvertTo-UnbrokenText $IntakeCheck['Reason']
    }
    if ($result -ceq 'verified') {
        $status = 'PASS'
        $covers = 'zip verified'
        if ($ZipParts -gt 1) { $covers = 'split zip verified' }
        if ($LooseFilesRead -gt 0) {
            $status = 'WARN'
            $covers += ', loose files beside it not'
            $reason += '; loose files read from beside it, not verified: {0}' -f (Format-Count $LooseFilesRead)
        }
        return (New-CheckGrade -Status $status -Covers $covers -Detail $reason)
    }
    if ($result -ceq 'no reference hash') { return (New-CheckGrade -Status 'WARN' -Covers 'input not verified' -Detail $reason) }
    if ($result -ceq 'not checked') {
        return (New-CheckGrade -Status 'WARN' -Covers 'intake not checked, at the analyst''s request' -Detail $reason)
    }
    if ($result -ceq 'mismatch') {
        return (New-CheckGrade -Status 'FAIL' -Covers 'the input does not match its reference hash, nothing analysed' `
            -Detail ($reason + '; both hashes are listed above'))
    }
    return (New-CheckGrade -Status 'FAIL' -Covers 'intake not judged' -Detail 'not judged: the intake check gave no result known' -Judged $false)
}

function Test-FileJudged {
    # Whether anything was found of a file's soundness: something against it,
    # or a tool's words that a PASS rests on. A file with neither, where
    # Processing is no FAIL, was not read: a Prefetch file of zeros alone. A
    # tool with a problem put to no one file has no words for its other files
    # either, and makes Processing a FAIL. Pure.
    param([hashtable]$Outcome)
    if ($Outcome.Problems.Count + $Outcome.PartsRead.Count -gt 0) { return $true }
    return (@($Outcome.Judgements | Where-Object { $null -ne $_.Pass }).Count -gt 0)
}

function Format-StatusCount {
    # '<status>: <count>' for each status a file's outcome can have, a text
    # each; 'not read' only where there is such a file. Pure.
    param([hashtable]$Counts)
    foreach ($name in @('PASS', 'not read', 'WARN', 'FAIL')) {
        if ($name -ceq 'not read' -and $Counts[$name] -eq 0) { continue }
        '{0}: {1}' -f $name, (Format-Count $Counts[$name])
    }
}

function Get-ProcessingGrade {
    # Processing's grade from what Invoke-ProcessingCheck found, no file
    # judged again: at least WARN where the run went on without a tool the
    # input needed, or where a long value's file is not as written
    # (-ValueFilesGone), and FAIL with no result. A PASS says what this build
    # checked and no more, by tool ($ToolTable's PassCounted) for the files
    # whose PASS rests on that tool's words, and nothing of what the input
    # lacks. A file not judged (Test-FileJudged) is counted apart, and with no
    # other file there is no PASS. -RecordsAccounted:
    # the records found in a row or left out for a known reason, -1
    # where they were not counted.
    # -NotRunCause: why it was not run, where it was not. Pure.
    param([string]$ProcessingStatus, [object[]]$FileOutcomes = @(), [int]$ProblemsOfNoFile = 0, [string[]]$ToolsGoneWithout = @(), [string]$NotRunCause = '',
        [int]$RecordsAccounted = -1, [int]$ValueFilesGone = 0)
    if ($NotRunCause -ne '') { return (New-CheckGrade -Status 'NOT RUN' -Covers 'processing not run' -Detail $NotRunCause) }
    $judged = @($FileOutcomes | Where-Object { Test-FileJudged -Outcome $_ }).Count
    $notRead = $FileOutcomes.Count - $judged
    $notReadText = 'Prefetch files of zeros alone, not read: {0}' -f (Format-Count $notRead)
    # A PASS that no file supports is no result either.
    if ($ProcessingStatus -cnotin @('PASS', 'WARN', 'FAIL') -or ($ProcessingStatus -ceq 'PASS' -and $judged -eq 0)) {
        $detail = 'not judged: the files read have no result'
        if ($judged -eq 0 -and $notRead -gt 0) { $detail = 'not judged: no file was read; ' + $notReadText }
        return (New-CheckGrade -Status 'FAIL' -Covers 'processing not judged' -Detail $detail -Judged $false)
    }
    $status = $ProcessingStatus
    if ($status -ceq 'PASS' -and ($ToolsGoneWithout.Count -gt 0 -or $ValueFilesGone -gt 0)) { $status = 'WARN' }
    if ($status -ceq 'PASS') {
        $judgementsPassed = @($FileOutcomes | ForEach-Object { $_.Judgements } | Where-Object { $null -ne $_.Pass })
        $details = @(foreach ($tool in $ToolTable) {
            $ofTool = @($judgementsPassed | Where-Object { $_.Tool -ceq $tool['Name'] }).Count
            if ($ofTool -gt 0) { $tool['PassCounted'] -f (Format-Count $ofTool) }
        })
        if ($RecordsAccounted -ge 0) { $details += 'records read: {0}, each in a row or left out for a known reason' -f (Format-Count $RecordsAccounted) }
        if ($notRead -gt 0) { $details += $notReadText }
        return (New-CheckGrade -Status 'PASS' -Covers ('each file the run read ({0}) went through its tool, none found short or damaged' -f (Format-Count $judged)) -Detail ($details -join '; '))
    }
    $counts = @{ 'PASS' = 0; 'not read' = 0; 'WARN' = 0; 'FAIL' = 0 }
    foreach ($outcome in $FileOutcomes) { $counts[$outcome.Status]++ }
    $total = Format-Count $FileOutcomes.Count
    $detail = 'files: {0}, of them {1}' -f $total, (@(Format-StatusCount -Counts $counts) -join ', ')
    if ($ProblemsOfNoFile -gt 0) { $detail += '; problems put to no one file: {0}' -f (Format-Count $ProblemsOfNoFile) }
    if ($ToolsGoneWithout.Count -gt 0) { $detail += '; gone on without {0}, at the analyst''s request' -f ($ToolsGoneWithout -join ', ') }
    if ($ValueFilesGone -gt 0) { $detail += '; files of long values not as written: {0}' -f (Format-Count $ValueFilesGone) }
    if ($status -ceq 'WARN') {
        $covers = '{0} of {1} files read in part or not at all' -f (Format-Count $counts['WARN']), $total
        if ($counts['WARN'] -eq 0 -and $ToolsGoneWithout.Count -gt 0) { $covers = 'gone on without {0}' -f ($ToolsGoneWithout -join ', ') }
        elseif ($counts['WARN'] -eq 0) {
            $covers = '{0} files of long values not as written' -f (Format-Count $ValueFilesGone)
            if ($ValueFilesGone -eq 1) { $covers = '1 file of long values not as written' }
        }
    } else {
        $covers = 'processing failed on {0} of {1} files' -f (Format-Count $counts['FAIL']), $total
        if ($counts['FAIL'] -eq 0) { $covers = 'processing failed' }
    }
    return (New-CheckGrade -Status $status -Covers $covers -Detail ($detail + '; see Warnings'))
}

function Get-RunIntakeGrade {
    # Intake's grade from what the run holds of its check, once that has run. Pure.
    param([hashtable]$Run)
    $zipParts = 0
    if ($null -ne $Run.Intake) { $zipParts = @($Run.Intake.ZipParts).Count }
    $looseFilesRead = @(Get-LooseFileRead -FilesToRead $Run.FilesToRead)
    return (Get-IntakeGrade -IntakeCheck $Run.IntakeCheck -ZipParts $zipParts -LooseFilesRead $looseFilesRead.Count)
}

function Get-RunProcessingGrade {
    # Processing's grade from what the run holds of it by now; -NotRunCause as
    # Get-ProcessingGrade's. Pure.
    param([hashtable]$Run, [string]$NotRunCause = '')
    $recordsAccounted = -1
    if ($null -ne $Run['RecordCounts']) { $recordsAccounted = $Run.RecordCounts['HandedOn'] }
    return (Get-ProcessingGrade -ProcessingStatus $Run.ProcessingStatus -FileOutcomes $Run.FileOutcomes -RecordsAccounted $recordsAccounted `
        -ProblemsOfNoFile $Run.ProcessingProblems.Count -ToolsGoneWithout $Run.ToolsGoneWithout -NotRunCause $NotRunCause `
        -ValueFilesGone $Run.ValueFilesGone.Count)
}

function Get-RunWarning {
    # The Warnings as the run stands: stage 1's entries by these grades, then
    # those later steps have added. None twice, where an interruption came
    # after stage 1's were kept and before the grades. Pure.
    param([hashtable]$Run, [hashtable]$IntakeGrade, [hashtable]$ProcessingGrade)
    $entries = @(Get-StageWarning -Run $Run -IntakeGrade $IntakeGrade -ProcessingGrade $ProcessingGrade)
    $held = @($entries | ForEach-Object { '{0}|{1}' -f $_.Item, $_.Value })
    $entries
    $Run.Warnings | Where-Object { $held -cnotcontains ('{0}|{1}' -f $_.Item, $_.Value) }
}

function Invoke-CheckGrading {
    # The step 'grading the checks', before the outputs that give the grades:
    # both checks graded into $Run.IntakeGrade and $Run.ProcessingGrade, and
    # stage 1's entries put first in $Run.Warnings. The run's end calls it
    # too (Complete-Run): where the step did not run, and where the run
    # stopped after it. In a stopped run Processing is not run, whatever was
    # judged by then, since it covers the run to its end; Intake keeps its
    # own result where it has one. It writes nothing, so that a full disk
    # cannot fail it, and sets the grades last, so that an interruption
    # leaves none without its Warnings.
    param([hashtable]$Run)
    $stopped = $null -ne $Run.StopCause
    $notRunCause = "$($Run.LaterStepsNotRunCause)"
    if ($stopped) { $notRunCause = 'the run stopped before its end' }
    if ($stopped -and $null -eq $Run.IntakeCheck) {
        $detail = 'the run stopped before it'
        if ($Run.StopStep -ceq 'checking the input') { $detail = 'not finished: the run stopped during it' }
        $intakeGrade = New-CheckGrade -Status 'NOT RUN' -Covers 'intake not run' -Detail $detail
    } else {
        $intakeGrade = Get-RunIntakeGrade -Run $Run
    }
    $processingGrade = Get-RunProcessingGrade -Run $Run -NotRunCause $notRunCause
    if ($null -eq $Run.IntakeGrade) { $Run.Warnings = @(Get-RunWarning -Run $Run -IntakeGrade $intakeGrade -ProcessingGrade $processingGrade) }
    $Run.ProcessingGrade = $processingGrade
    $Run.IntakeGrade = $intakeGrade
}

function ConvertTo-WarningEntry {
    # An entry of $Run.Warnings. Item: what it is on, starting 'FAIL: ' or
    # 'WARN: ' where it says why a check has that status, which is how the
    # result block counts the failures. Value: what there is to say, on one
    # line, inert. Count: the files, or whatever it counts; $null for none.
    # RestsOn: where the run's records hold it. Whole: the paths in Value,
    # which the console keeps unbroken; an entry may have none. An entry
    # changes no grade. Pure.
    param([string]$Item, [string]$Value, $Count = $null, [string]$RestsOn = 'run.log', [string[]]$Whole = @())
    return @{ Item = $Item; Value = (ConvertTo-OneLineText $Value); Count = $Count; RestsOn = $RestsOn; Whole = $Whole }
}

function Get-CalledPattern {
    # A regular expression's alternatives: the short word (Called) of each
    # role of $FileRoles that is a side file's, or a main file's. Pure.
    param([bool]$SideFiles)
    return (@($FileRoles | Where-Object { ($null -ne $_['Main']) -eq $SideFiles } | ForEach-Object { [regex]::Escape($_['Called']) } | Select-Object -Unique) -join '|')
}

function Get-ReasonKind {
    # A reason without what differs from file to file: its paths, its numbers
    # and a line it quotes last. A path that can hold spaces is found by the
    # script's own words before it, or by the quotes Windows puts round it.
    # The number in ' .LOG1' and ' .LOG2' stays: it says which log. Pure.
    param([string]$Reason)
    $sideFile = '^its ({0}) .*?: ' -f (Get-CalledPattern -SideFiles $true)
    $kind = $Reason -replace '(?s)[,;] the first: .*$' -replace '(?s)(may be in it|does not know): .*$', '$1: *' -replace $sideFile, 'its $1 *: '
    return $kind -replace "'(?:[A-Za-z]:|\\\\)[^']*'", '*' -replace '\S*[\\/]\S*', '*' -replace '(?<! \.LOG)[0-9][0-9,]*', '#'
}

function Group-FileReason {
    # Entries of $Run.Warnings from -Rows, @{ Item; File; Path; Reason } each,
    # a file's together: one entry an Item and kind of reason, however many
    # files, with their number and the first one's own reason. The kinds that
    # one file alone has are one entry, its path once, each with how many
    # more reasons of it the file has. File: the file's record, so that one
    # with two such reasons counts once; $null counts each row. -NamedIn: the
    # record that names the others. Pure.
    param([object[]]$Rows, [string]$NamedIn)
    $groups = [ordered]@{}
    foreach ($row in $Rows) {
        $key = '{0}|{1}' -f $row.Item, (Get-ReasonKind -Reason $row.Reason)
        if (-not $groups.Contains($key)) { $groups[$key] = @{ First = $row; LastFile = $row.File; Count = 1; Rows = 1 }; continue }
        $groups[$key].Rows++
        if ($null -eq $row.File -or -not [object]::ReferenceEquals($row.File, $groups[$key].LastFile)) { $groups[$key].Count++ }
        $groups[$key].LastFile = $row.File
    }
    $ofOneFile = @{}   # by Item, then by file: its group, which takes its further ones' reasons
    $entries = @(foreach ($group in $groups.Values) {
        $group.Reasons = @($group.First.Reason)
        if ($group.Count -eq 1 -and $null -ne $group.First.File) {
            if ($group.Rows -gt 1) { $group.Reasons = @('{0} (and {1} more of this kind)' -f $group.First.Reason, (Format-Count ($group.Rows - 1))) }
            if (-not $ofOneFile.ContainsKey($group.First.Item)) { $ofOneFile[$group.First.Item] = @{} }
            $byFile = $ofOneFile[$group.First.Item]
            if ($byFile.ContainsKey($group.First.File)) { $byFile[$group.First.File].Reasons += $group.Reasons; continue }
            $byFile[$group.First.File] = $group
        }
        $group
    })
    foreach ($group in $entries) {
        $value = $group.Reasons -join '; '
        if ("$($group.First.Path)" -ne '') { $value = '{0}: {1}' -f $group.First.Path, $value }
        if ($group.Count -gt 1) { $value += '; and {0} more of this kind, in {1}' -f (Format-Count ($group.Count - 1)), $NamedIn }
        ConvertTo-WarningEntry -Item $group.First.Item -Value $value -Count $group.Count -RestsOn $NamedIn -Whole $group.First.Path
    }
}

function Get-LooseFileRead {
    # The loose files read from beside a collection: their records. Pure.
    param([object[]]$FilesToRead)
    $FilesToRead | Where-Object { $_.Beside -and $null -ne $_.ReadPath }
}

function Get-GoneWithoutText {
    # The part read of a file whose other tools read it: that this one is not
    # run. The Warnings leave it out by these very words, since the tool's own
    # entry names the file. Pure.
    param([string]$Tool)
    return ('{0} was not found and is not run, at the analyst''s request' -f $Tool)
}

function Get-ProcessingFailureRow {
    # What fails Processing, as Group-FileReason takes it. One cause is one
    # failure: what only follows from it is left out here, and is in run.log.
    # EvtxECmd not started: its event logs have that cause, a row each, and
    # not that nothing was written out or counted. A main file not staged:
    # not that its side files were not either. A text not known here is kept.
    # Pure.
    param([hashtable]$Run)
    $follows = '^(?:not read past line 0: |the output file is missing$|console lines that give the number of event logs EvtxECmd read: 0,|' +
        'EvtxECmd''s console does not give its counts )'
    $followsMainFile = '(?s)\Aits (?:{0}) .*: not read: its (?:{1}) was not staged\z' -f (Get-CalledPattern -SideFiles $true), (Get-CalledPattern -SideFiles $false)
    $notStarted = @(foreach ($output in $Run.EventLogOutputs) {
        if ($null -eq $output['ToolRun'] -or $output.ToolRun.Outcome -ne 'not started') { continue }
        @{ Files = @($output.FileOutputs | ForEach-Object { $_.File }); Prefix = '{0}: ' -f $output.OutputFile; Cause = Get-EvtxECmdRunProblem -ToolRun $output.ToolRun }
    })
    foreach ($problem in $Run.ProcessingProblems) {
        $told = @($notStarted | Where-Object {
            $problem.StartsWith($_.Prefix, [StringComparison]::Ordinal) -and ($problem -ceq ($_.Prefix + $_.Cause) -or $problem.Substring($_.Prefix.Length) -cmatch $follows)
        })
        if ($told.Count -eq 0) { @{ Item = 'FAIL: processing'; File = $null; Path = ''; Reason = $problem } }
    }
    foreach ($outcome in $Run.FileOutcomes) {
        $causes = @($notStarted | Where-Object { $_.Files -contains $outcome.File } | ForEach-Object { $_.Cause })
        $left = @($outcome.Problems | Where-Object {
            -not ($causes.Count -gt 0 -and ($causes -ccontains $_ -or $_ -cmatch $follows)) -and
            -not ($null -eq $outcome.File.ReadPath -and $_ -cmatch $followsMainFile)
        })
        foreach ($reason in ($causes + $left)) { @{ Item = 'FAIL: {0}' -f $outcome.File.Role; File = $outcome.File; Path = $outcome.File.InputPath; Reason = $reason } }
    }
}

function Test-PartRead {
    # Whether a file read is a part read by its lengths: Processing WARN. -Decision: Get-UploadDecision's form. Pure.
    param([hashtable]$Decision)
    return ($Decision['Cut'] -or $Decision['Padded'] -or $Decision['WholeNotKnown'])
}

function Get-FilesNotInInput {
    # The files a tool reads that the input has none of, in $ToolTable's words;
    # those of LastBuild only where the examined host's release is known to
    # have them. Pure.
    param([hashtable]$Run)
    $toolsOfInput = @($Run.FilesToRead | ForEach-Object { $_.Tools })
    foreach ($tool in $ToolTable) {
        if ($toolsOfInput -contains $tool['Name']) { continue }
        if ($null -ne $tool['LastBuild']) {
            $release = $null   # the examined host's, where known
            if ($null -ne $Run['HostFacts']) { $release = $Run['HostFacts']['Facts']['Host release'].Data }
            if ($null -eq $release -or $release.Build -gt $tool['LastBuild']) { continue }
        }
        $tool['Reads']
    }
}

function Get-StageWarning {
    # Stage 1's entries of $Run.Warnings, from what the steps kept in $Run,
    # as far as the run got (ADR 0002, 0003, 0009): why each check is no PASS,
    # Intake first; what was read with something to know of it; what was not
    # in the input or not read; then the run's own surroundings.
    param([hashtable]$Run, [hashtable]$IntakeGrade, [hashtable]$ProcessingGrade)
    $check = $Run.IntakeCheck
    [string]$result = ''
    if ($null -ne $check) { $result = $check['Result'] }
    if ($IntakeGrade.Status -in @('WARN', 'FAIL') -and $result -cne 'verified') {
        $value = $IntakeGrade.Detail
        $paths = @()
        if ($null -ne $check) { $paths = @(Get-PathLine $check['Reason']) + $check['ReferencePath'] }
        if ($result -ceq 'mismatch') {
            $value = '{0}; the log''s: {1} ({2}); the zip''s: {3}' -f (ConvertTo-UnbrokenText $check['Reason']), $check['Expected'], $check['ReferencePath'], $check['Actual']
            $differing = @($check['PartHashes'] | Where-Object { $null -ne $_ -and $_.Actual -cne $_.Expected })
            if ($differing.Count -gt 0) {
                $value = '{0} ({1}); {2}' -f (ConvertTo-UnbrokenText $check['Reason']), $check['ReferencePath'],
                    (@($differing | ForEach-Object { '{0}: the log''s {1}, its own {2}' -f $_.Name, $_.Expected, $_.Actual }) -join '; ')
            }
        }
        ConvertTo-WarningEntry -Item ('{0}: intake' -f $IntakeGrade.Status) -Value $value -Whole $paths
    }
    if ($IntakeGrade.Status -ceq 'WARN' -and $result -ceq 'verified') {
        Group-FileReason -NamedIn 'run.log' -Rows @(Get-LooseFileRead -FilesToRead $Run.FilesToRead | ForEach-Object {
            @{ Item = 'WARN: intake'; File = $_; Path = $_.InputPath; Reason = 'read from beside the zip, whose reference hash does not cover it' }
        })
    }
    if (-not $ProcessingGrade.Judged) { ConvertTo-WarningEntry -Item 'FAIL: processing' -Value $ProcessingGrade.Detail }
    Group-FileReason -NamedIn 'run.log' -Rows @(Get-ProcessingFailureRow -Run $Run)
    # After a mismatch no file is read, whatever tools there are.
    $toolsGoneWithout = @()
    if ($null -eq $Run.LaterStepsNotRunCause) { $toolsGoneWithout = @($Run.ToolsGoneWithout) }
    foreach ($toolName in $toolsGoneWithout) {
        # A side file is not counted, as in the result block. The files no
        # tool is left for are told by their tools, not by How, which is not
        # set yet in a run that stopped before staging.
        $files = @($Run.FilesToRead | Where-Object { $null -eq $_.Main -and $_.Tools -contains $toolName })
        $notRead = @($files | Where-Object { @($_.Tools | Where-Object { $Run.ToolsGoneWithout -notcontains $_ }).Count -eq 0 })
        $readByOthers = @($files | Where-Object { $null -ne $_.ReadPath -and $_.ToolsGoneWithout -contains $toolName })
        if ($notRead.Count -gt 0 -or $readByOthers.Count -eq 0) {
            $value = 'not found: its files are not read, at the analyst''s request'
            if ($notRead.Count -gt 0) { $value += ': {0}' -f $notRead[0].InputPath }
            if ($notRead.Count -gt 1) { $value += '; and {0} more, in {1}' -f (Format-Count ($notRead.Count - 1)), $NotReadFileName }
            ConvertTo-WarningEntry -Item ('WARN: {0}' -f $toolName) -Value $value -Count $notRead.Count -RestsOn $NotReadFileName -Whole @($notRead | Select-Object -First 1 | ForEach-Object { $_.InputPath })
        }
        if ($readByOthers.Count -gt 0) {
            $first = $readByOthers[0]
            $toolsLeft = @($first.Tools | Where-Object { $first.ToolsGoneWithout -notcontains $_ })
            $value = 'not found: not run, at the analyst''s request; read by {0} alone: {1}' -f ($toolsLeft -join ' and '), $first.InputPath
            if ($readByOthers.Count -gt 1) { $value += '; and {0} more, in run.log' -f (Format-Count ($readByOthers.Count - 1)) }
            ConvertTo-WarningEntry -Item ('WARN: {0}' -f $toolName) -Value $value -Count $readByOthers.Count -Whole $first.InputPath
        }
    }
    if ($Run.ValueFilesGone.Count -gt 0) {
        $value = $Run.ValueFilesGone[0]
        if ($Run.ValueFilesGone.Count -gt 1) { $value += '; and {0} more, in run.log' -f (Format-Count ($Run.ValueFilesGone.Count - 1)) }
        ConvertTo-WarningEntry -Item 'WARN: long values' -Value ($value + '; the tool output in native\ holds each value') -Count $Run.ValueFilesGone.Count
    }
    Group-FileReason -NamedIn 'run.log' -Rows @(
        foreach ($outcome in $Run.FileOutcomes) {
            if ($outcome.File.How -eq 'not needed') { continue }   # its tool's entry names it
            $toldByTool = @($outcome.File.ToolsGoneWithout | ForEach-Object { Get-GoneWithoutText -Tool $_ })
            foreach ($part in @($outcome.PartsRead | Where-Object { $toldByTool -cnotcontains $_ })) { @{ Item = 'WARN: {0}' -f $outcome.File.Role; File = $outcome.File; Path = $outcome.File.InputPath; Reason = $part } }
        }
        foreach ($outcome in $Run.FileOutcomes) {
            foreach ($note in $outcome.Notes) { @{ Item = 'note, {0}' -f $outcome.File.Role; File = $outcome.File; Path = $outcome.File.InputPath; Reason = $note } }
        }
        foreach ($file in $Run.FilesToRead) {
            if ($null -eq $file.ReadPath -or $null -eq $file.Reason -or (Test-PartRead -Decision $file.Decision)) { continue }
            @{ Item = 'read, {0}' -f $file.Role; File = $file; Path = $file.InputPath; Reason = $file.Reason }
        }
    )
    if ($Run.CollectorRecordProblems.Count -gt 0) {
        $value = $Run.CollectorRecordProblems[0]
        if ($Run.CollectorRecordProblems.Count -gt 1) {
            $value += '; and {0} more, in run.log' -f (Format-Count ($Run.CollectorRecordProblems.Count - 1))
            # Write-StagingRecord writes no more than these.
            if ($Run.CollectorRecordProblems.Count -gt $CollectorRecordProblemsShown) { $value += ', which gives only the first {0} of all' -f $CollectorRecordProblemsShown }
        }
        ConvertTo-WarningEntry -Item 'the collector''s records' -Value $value -Count $Run.CollectorRecordProblems.Count
    }
    if ($null -ne $Run.ProcessingStatus) {
        foreach ($files in (Get-FilesNotInInput -Run $Run)) { ConvertTo-WarningEntry -Item 'not in the input' -Value $files }
    }
    if ($null -ne $Run.Intake) {
        if ($Run.Intake.RootMembersAbsent.Count -gt 0) {
            ConvertTo-WarningEntry -Item 'no collection recognised' -Value ('it holds part of a Velociraptor collection''s root; not there: {0}' -f ($Run.Intake.RootMembersAbsent -join '; '))
        }
        # A folder that could not be listed is among Processing's problems.
        Group-FileReason -NamedIn $NotReadFileName -Rows @($Run.Intake.NotRead | Where-Object { [Array]::IndexOf([string[]]$Run.Intake.Unlisted, $_.Path) -lt 0 } | ForEach-Object {
            @{ Item = 'not read'; File = $null; Path = $_.Path; Reason = $_.Reason }
        })
    }
    Group-FileReason -NamedIn $NotReadFileName -Rows @($Run.FilesPassedOver | Where-Object { @($ShadowCopyReason, $NoDrivePathReason, $VirtualDiskReason) -ccontains $_.Reason } | ForEach-Object {
        @{ Item = 'not read'; File = $null; Path = $_.Path; Reason = $_.Reason }
    })
    Group-FileReason -NamedIn $NotReadFileName -Rows @($Run['UncollectedFiles'] | Where-Object { $null -ne $_ } | ForEach-Object {
        @{ Item = $_.Item; File = $null; Path = $_.Shown; Reason = $_.Reason }
    })
    if ($null -ne $Run['HostFacts']) { foreach ($text in $Run['HostFacts']['Warnings']) { ConvertTo-WarningEntry -Item 'host' -Value $text } }
    foreach ($text in $Run.ToolWarnings) { ConvertTo-WarningEntry -Item 'tool signature' -Value $text -Whole @($Run.Tools.Values | ForEach-Object { $_.Files } | ForEach-Object { $_['Path'] }) }
    # The path is in the first line.
    foreach ($text in $Run.OutputParentsSkipped) { ConvertTo-WarningEntry -Item 'output parent skipped' -Value (ConvertTo-UnbrokenText $text) -Whole ($text -split "`n")[0] }
    foreach ($text in $Run.FreeSpaceWarnings) { ConvertTo-WarningEntry -Item 'free space' -Value $text }
}

function Get-EventLogWithNoEvent {
    # The event logs read, their InputPath each, that gave no record of an
    # event noctuary reads, inside the date window or out of it. Only one
    # judged a PASS or a WARN: what a log that failed holds is not known, nor
    # what one not judged does, in a run that stopped before. Pure.
    param([object[]]$Outputs, [object[]]$FileOutcomes)
    $judged = @($FileOutcomes | Where-Object { $_.Status -eq 'PASS' -or $_.Status -eq 'WARN' } | ForEach-Object { $_.File })
    foreach ($output in $Outputs) {
        foreach ($fileOutput in $output.FileOutputs) {
            if ($fileOutput.Kept + $fileOutput.LeftOutByWindow -eq 0 -and $judged -contains $fileOutput.File) { $fileOutput.File.InputPath }
        }
    }
}

function Add-EndingWarning {
    # What only the run's end can tell, added to $Run.Warnings once, however
    # often the run is ended.
    param([hashtable]$Run, [string]$Item, [string]$Value)
    $entry = ConvertTo-WarningEntry -Item $Item -Value $Value
    if (@($Run.Warnings | Where-Object { $_.Item -ceq $entry.Item -and [string]::Equals($_.Value, $entry.Value, [StringComparison]::Ordinal) }).Count -eq 0) { $Run.Warnings += $entry }
}

# The frame.

function Split-ConsoleText {
    # -Text in lines of at most 79 columns, broken at a space: -First starts
    # the first one, -Next each further one. A word too long for a line (a
    # path, a hash) runs past 79, on a line of its own. -Last: words kept
    # together at the end. -Whole: texts in -Text (paths) never broken at
    # their own spaces. Pure.
    param([string]$First, [string]$Next, [string]$Text, [string]$Last = '', [string[]]$Whole = @())
    # Inert on a console that takes escape sequences: a host's name and an
    # evidence path end up here.
    $control = '[\t\x7f-\x9f]'
    $inert = (ConvertTo-OneLineText $Text) -replace $control, '?'
    $keptSpace = [string][char]1   # stands for a space not broken at: in no text by now
    foreach ($value in $Whole) {
        $value = (ConvertTo-OneLineText $value) -replace $control, '?'
        if ($value.Contains(' ')) { $inert = $inert.Replace($value, $value.Replace(' ', $keptSpace)) }
    }
    $words = @($inert -split ' ')
    if ($Last -ne '') { $words += $Last }
    $line = $First + $words[0]
    foreach ($word in ($words | Select-Object -Skip 1)) {
        if ($line.Length + 1 + $word.Length -gt 79) {
            $line.Replace($keptSpace, ' ')
            $line = $Next + $word
        } else {
            $line += ' ' + $word
        }
    }
    $line.Replace($keptSpace, ' ')
}

function Get-PathLine {
    # The lines of a text of this script's own that are a path, which the
    # console keeps unbroken. Pure.
    param([string]$Text)
    return @(($Text -split "`n") -match '^(?:[A-Za-z]:|\\\\)')
}

function Get-ConsoleWarningLine {
    # The Warnings section's lines: 'none', or each entry's item, count and
    # value. Pure.
    param([object[]]$Warnings)
    if ($null -eq $Warnings -or $Warnings.Count -eq 0) { return '  none' }
    foreach ($entry in $Warnings) {
        $count = ''
        if ($null -ne $entry.Count) { $count = ' ({0})' -f (Format-Count $entry.Count) }
        Split-ConsoleText -First '  ' -Next '    ' -Text ('{0}{1}: {2}' -f $entry.Item, $count, $entry.Value) -Whole $entry['Whole']
    }
}

function Get-ExaminedHostText {
    # The examined host's name and what it is from, or why there is none. Pure.
    param([hashtable]$Run)
    $hostFacts = $Run['HostFacts']
    if ($null -eq $hostFacts) { $text = 'not determined: no host facts were read' }
    elseif ($null -eq $hostFacts['Name']) { $text = 'not determined: {0}' -f $hostFacts['NameReason'] }
    else { $text = '{0}, from {1}' -f $hostFacts['Name'], $hostFacts['Basis'] }
    if ($null -ne $Run.Intake -and -not $Run.Intake.Recognised) { $text += '; one host assumed, not checked (the loose fallback)' }
    return $text
}

function Get-UsableFailText {
    # What the result block and the overview say of a FAIL whose outputs can
    # be used, what is missing being in files that Warnings names or counts; ''
    # where that is not true or not known: it takes a run not stopped, Intake
    # no FAIL, Processing a judged FAIL, a file that failed and no problem put
    # to no one file. Pure.
    param([hashtable]$Run)
    if ($null -ne $Run.StopCause -or $null -eq $Run.IntakeGrade -or $null -eq $Run.ProcessingGrade) { return '' }
    if ($Run.IntakeGrade.Status -cnotin @('PASS', 'WARN') -or $Run.ProcessingGrade.Status -cne 'FAIL' -or -not $Run.ProcessingGrade.Judged) { return '' }
    if ($Run.ProcessingProblems.Count -gt 0 -or @($Run.FileOutcomes | Where-Object { $_.Status -ceq 'FAIL' }).Count -eq 0) { return '' }
    return 'The outputs are written and can be used; what is missing is limited to the files that Warnings names or counts.'
}

function Get-ResultBlockPart {
    # What the result block says, a part each: the verdict and what it covers, a
    # row a check, the host, of some FAILs that the outputs can be used
    # (Get-UsableFailText), the number of entries in the Warnings and the
    # finish. @{ Name; First; Next; Text; Last; Whole }: First stands before the
    # Text, Next before each further line of it; the rest as Split-ConsoleText
    # takes them. Pure.
    param([hashtable]$Run, [hashtable]$Outcome, [DateTime]$Finished)
    $stopped = $null -ne $Run.StopCause
    $hostFacts = $Run['HostFacts']
    $hostName = 'host not determined'
    if ($null -ne $hostFacts -and $null -ne $hostFacts['Name']) { $hostName = $hostFacts['Name'] }
    if (-not $stopped) {
        $covers = '{0}: {1}, {2}' -f $hostName, $Run.IntakeGrade.Covers, $Run.ProcessingGrade.Covers
        if ($null -ne $Run.DateWindow) { $covers += ', date window {0}' -f ((Format-DateWindow -DateWindow $Run.DateWindow) -split "`n")[0] }
    } elseif ($null -eq $Run.Folder -and $Run.StopCause.StartsWith($RefusalPrefix)) {
        $covers = 'refused before any analysis, no run folder made'
    } else {
        $covers = 'stopped while {0}' -f $Run.StopStep
        if ($null -eq $Run.Folder) { $covers += ', no run folder made' } else { $covers += ', the run folder is not a whole run''s' }
    }
    $paths = @()
    if ($null -ne $Run.IntakeCheck) { $paths = @(Get-PathLine $Run.IntakeCheck['Reason']) }
    $rows = @(
        @{ Name = 'Intake'; Status = $Run.IntakeGrade.Status; Detail = $Run.IntakeGrade.Detail }
        @{ Name = 'Processing'; Status = $Run.ProcessingGrade.Status; Detail = $Run.ProcessingGrade.Detail }
    )
    if (-not $stopped) {
        $rows += @{ Name = 'Host'; Status = 'INFO'; Detail = (Get-ExaminedHostText -Run $Run) }
    }
    $failures = @($Run.Warnings | Where-Object { $_.Item -clike 'FAIL: *' }).Count
    $entries = @(foreach ($number in @((@($Run.Warnings).Count - $failures), $failures)) { if ($number -eq 0) { 'none' } else { Format-Count $number } })
    $duration = ''
    if ($null -ne $Run.StartUtc) {
        $elapsed = $Finished - $Run.StartUtc
        $duration = ', after {0}:{1:00}:{2:00}' -f ($elapsed.Days * 24 + $elapsed.Hours), $elapsed.Minutes, $elapsed.Seconds
    }

    @{ Name = 'Verdict'; First = '  '; Next = '    '; Text = ('RESULT: {0} - {1}' -f $Outcome.Outcome, $covers); Last = ('(exit code {0})' -f $Outcome.ExitCode); Whole = @() }
    foreach ($row in $rows) {
        @{ Name = $row.Name; First = ('    |-{0} : ' -f $row.Name.PadRight(10)); Next = ('    |' + ' ' * 16); Text = ('{0}: {1}' -f $row.Status, $row.Detail); Last = ''; Whole = $paths }
    }
    $usable = Get-UsableFailText -Run $Run
    if ($usable -ne '') { @{ Name = 'Usable'; First = '  '; Next = '    '; Text = $usable; Last = ''; Whole = @() } }
    @{ Name = 'Entries'; First = '  '; Next = '    '; Text = ('Warnings: {0}, Failures: {1}' -f $entries[0], $entries[1]); Last = ''; Whole = @() }
    @{ Name = 'Finished'; First = '  '; Next = '    '; Text = ('Finished: {0}{1}' -f (Format-UtcTime $Finished), $duration); Last = ''; Whole = @() }
}

function Get-ResultBlockLine {
    # The result block's lines, 79 columns wide, between its two rules. Pure.
    param([hashtable]$Run, [hashtable]$Outcome, [DateTime]$Finished)
    '=' * 79
    foreach ($part in (Get-ResultBlockPart -Run $Run -Outcome $Outcome -Finished $Finished)) {
        Split-ConsoleText -First $part['First'] -Next $part['Next'] -Text $part['Text'] -Last $part['Last'] -Whole $part['Whole']
    }
    '=' * 79
}

function Get-ConsoleOpeningLine {
    # The lines of the frame's opening: what runs, between two rules. Pure.
    '=' * 79
    'noctuary {0}: read one host''s triage collection with the EZ tools' -f $NoctuaryVersion
    '=' * 79
}

function Write-ConsoleOpening {
    # The frame's opening, before it is known how the run is shown: the display
    # takes it off again (Start-Display).
    foreach ($line in (Get-ConsoleOpeningLine)) { Write-ConsoleLine $line }
}

function Write-ConsoleHeader {
    # The header's fields, once run.log is open: the run, as run.log records
    # it, and each choice of the analyst's that the verdict will carry.
    param([hashtable]$Run, [string]$OperatingSystem, [string]$Account, [string]$Mode)
    $fields = [ordered]@{
        'Started'     = Format-UtcTime $Run.StartUtc
        'Host'        = [System.Environment]::MachineName   # the analysis machine (GLOSSARY.md, "Flagged ambiguities")
        'OS'          = $OperatingSystem
        'Account'     = $Account
        'Mode'        = $Mode
        'Script'      = $Run.ScriptPath
        'SHA-256'     = $Run.ScriptSha256
        'Log'         = $script:RunLogPath
        'Input'       = $Run.InputFullPath
        'Date window' = Format-DateWindow -DateWindow $Run.DateWindow
    }
    if ($Run.Arguments.ContainsKey('SkipIntakeCheck')) { $fields['Intake'] = "not checked, at the analyst's request: not verified" }
    if ($Run.ToolsNamedToGoWithout.Count -gt 0) { $fields['Without'] = "{0}: gone without where not found,`nat the analyst's request" -f ($Run.ToolsNamedToGoWithout -join ', ') }
    $fields['Warnings'] = 'at the end of the run, before its result'
    # The longest label's width: a wider one takes the SHA-256 past 79 columns.
    foreach ($label in $fields.Keys) { Write-ConsoleField $label $fields[$label] -LabelWidth 11 }
}

function Get-RunAccount {
    # The account the run runs as, and whether it is elevated.
    $identity = [System.Security.Principal.WindowsIdentity]::GetCurrent()
    $principal = New-Object System.Security.Principal.WindowsPrincipal -ArgumentList $identity
    if ($principal.IsInRole([System.Security.Principal.WindowsBuiltInRole]::Administrator)) { return '{0} (elevated)' -f $identity.Name }
    return $identity.Name
}

function Get-EvtxECmdRunProblem {
    # What is wrong with how a process ended, or $null for exit code 0,
    # which says nothing of damage in a log: EvtxECmd exits 0 over damaged
    # ones (run). Exit code 1 (documented, and run for some of its causes):
    # an argument, a map, an input or an output failed it, for one file or
    # for the whole run. Pure.
    param([hashtable]$ToolRun)
    if ($ToolRun.Outcome -eq 'not started') { return ('EvtxECmd was not started: {0}' -f $ToolRun.Error) }
    if ($ToolRun.Outcome -ne 'exited') { return ('EvtxECmd did not end by itself: {0}' -f $ToolRun.Outcome) }
    if ($ToolRun.ExitCode -eq 0) { return $null }
    if ($ToolRun.ExitCode -eq 1) { return 'EvtxECmd exited with code 1: an argument, a map, an input or an output failed' }
    return ('EvtxECmd exited with code {0}, which noctuary has no reading for' -f $ToolRun.ExitCode)
}
