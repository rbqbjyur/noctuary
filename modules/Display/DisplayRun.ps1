# SPDX-License-Identifier: 0BSD
# Copyright (C) 2026 by outis
#
# Functions of noctuary, read by noctuary.ps1; not a script to run.

# Change d-frame: what the run's own thread does for the display: starts it,
# gives it its text in $Run.Progress, the one thing the two threads share, and
# reads the answers typed in it (change d-questions). This thread alone changes
# it. Stop-Display and the wait on the last frame are in the module Common, with
# the run's ending.

# Change d-frame: the part file the display's own thread loads; it calls no other.
$DisplayFile = 'Display.ps1'

# How many of the host's IP addresses, and of its MAC addresses, it shows.
$DisplayAddresses = 3

# Change d-panes: the host facts the display shows, in its order, each to its label there.
$DisplayHostLabels = [ordered]@{
    'Host name' = 'Name'; 'Host release' = 'Release'; 'Host role' = 'Role'; 'Host zone' = 'Time zone'; 'Host domain' = 'Domain'
    'Host Entra ID' = 'Entra ID'; 'Host MDM' = 'MDM'; 'Host addresses' = 'Addresses'; 'Host MAC addresses' = 'MAC'
}

function Start-Display {
    # Shows the run as the display from here to Stop-Display, and takes the
    # frame's opening off the screen the user comes back to: $DisplayFile,
    # loaded by its path in a runspace of its own. A display that cannot be started
    # leaves the run in line mode, the reason in $Run.LineModeCause and
    # run.log.
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '',
        Justification = 'Shows the run on its own console; there is nothing to confirm.')]
    param([hashtable]$Run)
    $progress = $Run.Progress
    $progress.Title = 'noctuary {0}' -f $NoctuaryVersion
    $progress.StartUtc = $Run.StartUtc
    $progress.StartedText = Format-UtcTime $Run.StartUtc
    $openingRows = 0
    foreach ($line in (Get-ConsoleOpeningLine)) { $openingRows += [int][Math]::Ceiling($line.Length / [Console]::BufferWidth) }
    $progress.OpeningRows = $openingRows
    $runspace = $null
    try {
        Set-DisplayText -Run $Run
        $runspace = [System.Management.Automation.Runspaces.RunspaceFactory]::CreateRunspace([System.Management.Automation.Runspaces.InitialSessionState]::CreateDefault2())
        $runspace.Open()
        $shell = [System.Management.Automation.PowerShell]::Create()
        $shell.Runspace = $runspace
        $null = $shell.AddScript('param($Path, $Progress, $Console, $Coloured, $Stopping, $Changed)
            . $Path
            Show-Display -Progress $Progress -Console $Console -Coloured $Coloured -Stopping $Stopping -Changed $Changed')
        $stopping = [System.Threading.ManualResetEvent]::new($false)
        $changed = [System.Threading.AutoResetEvent]::new($false)
        foreach ($argument in (Join-Path $PSScriptRoot $DisplayFile), $progress, (Get-CompiledHelperType -Name 'ConsoleWindow'), (-not $env:NO_COLOR), $stopping, $changed) { $null = $shell.AddArgument($argument) }
        Set-DisplayShown -Display @{
            Shell = $shell; Runspace = $runspace; Stopping = $stopping; Changed = $changed; UpdateText = ${function:Update-DisplayText}
            SetLastFrame = ${function:Set-LastFrame}; Ending = $null
            KeysTyped = [System.Collections.Generic.Queue[ConsoleKeyInfo]]::new(); Ended = $shell.BeginInvoke()
        }
    } catch {
        $Run.LineModeCause = "the display could not be started:`n{0}" -f (Get-ErrorMessage $_.Exception)
        Add-RunLogField -Run $Run -Label 'Shown as' -Value ('line mode: ' + $Run.LineModeCause)
        if ($null -ne $runspace) { $runspace.Dispose() }
    }
}

function Update-DisplayText {
    # The display's text as the run now stands. Never throws: a display whose
    # text cannot be made is ended, and the run goes on in line mode.
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '',
        Justification = 'Sets a field of the run''s state in memory; changes nothing outside it.')]
    param([hashtable]$Run)
    try {
        Set-DisplayText -Run $Run
    } catch {
        $problem = Get-ErrorMessage $_.Exception
        Stop-Display -Run $Run
        Add-RunLogField -Run $Run -Label 'Display' -Value ("ended, its text could not be made:`n{0}" -f $problem)
    }
}

function Set-DisplayText {
    # $Run.Progress.Shown, whole and at once, and what stands beside each row.
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '',
        Justification = 'Sets a field of the run''s state in memory; changes nothing outside it.')]
    param([hashtable]$Run)
    # Before a check has run there is no grade, and nothing to say of it.
    $intakeGrade = New-CheckGrade -Status 'NOT RUN' -Covers '' -Detail ''
    $processingGrade = $intakeGrade
    if ($null -ne $Run.IntakeCheck) { $intakeGrade = Get-RunIntakeGrade -Run $Run }
    if ($null -ne $Run.ProcessingStatus) { $processingGrade = Get-RunProcessingGrade -Run $Run }
    $warnings = $Run.Warnings
    if ($null -eq $Run.IntakeGrade) { $warnings = @(Get-RunWarning -Run $Run -IntakeGrade $intakeGrade -ProcessingGrade $processingGrade) }
    $texts = @(foreach ($entry in $warnings) {
        $count = ''
        if ($null -ne $entry.Count) { $count = ' ({0})' -f (Format-Count $entry.Count) }
        '{0}{1}: {2}' -f $entry.Item, $count, $entry.Value
    })
    $Run.Progress.Shown = @{
        Host     = Get-DisplayHost -Run $Run
        Settings = @(Get-DisplaySetting -Run $Run)
        Contents = @(Get-DisplayContent -Run $Run)
        Counts   = @(Get-DisplayCount -Counts $Run.RowCounts)
        Failures = @($texts -clike 'FAIL: *')
        Warnings = @($texts -cnotlike 'FAIL: *')
    }
    Set-RowVerdict -Run $Run -IntakeGrade $intakeGrade -ProcessingGrade $processingGrade
}

function Set-LastFrame {
    # The run's end as the display's last frame, in the lines line mode ends
    # with. From here a Ctrl+C is read as a key, and what was typed while the
    # run worked is dropped, before the user can see that it is over. Never
    # throws: a display whose last frame cannot be made is ended, and line
    # mode's ending is printed.
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '',
        Justification = 'Sets a field of the run''s state in memory; changes nothing outside it.')]
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSAvoidUsingEmptyCatchBlock', '',
        Justification = 'A run log that cannot be written is told of as its ending is written.')]
    param([hashtable]$Run, [hashtable]$Outcome, [DateTime]$Finished, [bool]$RunLogEnded)
    $treatedAsInputBefore = $false
    try {
        $treatedAsInputBefore = [Console]::TreatControlCAsInput
        Set-DisplayText -Run $Run
        # A label whose value the run never came to says so.
        foreach ($field in @($Run.Progress.Shown.Settings) + @($Run.Progress.Shown.Contents) + @($Run.Progress.Shown.Counts)) {
            if ($field['Value'] -eq '') { $field['Value'] = 'not reached' }
        }
        $ended = @{
            Outcome      = $Outcome.Outcome
            ExitCode     = $Outcome.ExitCode
            FinishedText = Format-UtcTime $Finished
            InRunLog     = $RunLogEnded   # whether run.log holds the end, all Warnings with it
            Result       = @(Get-EndPart -Run $Run -Outcome $Outcome -Finished $Finished)
            After        = @(foreach ($line in $Run.EndingLines) { New-EndPart -Text $line })
        }
        $script:DisplayShown.Ending = @{ Run = $Run; Outcome = $Outcome; Finished = $Finished; TreatedAsInputBefore = $treatedAsInputBefore }
        [Console]::TreatControlCAsInput = $true
        (Get-CompiledHelperType -Name 'ConsoleWindow')::DropKeys()
        $Run.Progress.Ended = $ended
        $null = $script:DisplayShown.Changed.Set()
    } catch {
        $problem = Get-ErrorMessage $_.Exception
        [Console]::TreatControlCAsInput = $treatedAsInputBefore
        Stop-Display -Run $Run
        try { Add-RunLogField -Run $Run -Label 'Display' -Value ("ended, its last frame could not be made:`n{0}" -f $problem) } catch { }
    }
}

function Get-EndPart {
    # What the display's result says, a New-EndPart each: where a stopped run
    # stopped and why, the parts of the result block, and each output that goes on
    # in further sheets. The number of Warnings and Failures is left out: their
    # heading beside it has it. Pure.
    param([hashtable]$Run, [hashtable]$Outcome, [DateTime]$Finished)
    if ($null -ne $Run.StopCause) {
        New-EndPart -First 'Stopped at : ' -Text $Run.StopStep
        New-EndPart -First 'Cause      : ' -Text (ConvertTo-OneLineText (ConvertTo-UnbrokenText $Run.StopCause))
    }
    foreach ($part in (Get-ResultBlockPart -Run $Run -Outcome $Outcome -Finished $Finished)) {
        if ($part['Name'] -ceq 'Entries') { continue }
        # The block's own two columns on the left are the console's.
        New-EndPart -First $part['First'].Substring(2) -Next $part['Next'].Substring(2) -Text (ConvertTo-OneLineText (ConvertTo-UnbrokenText $part['Text'])) -Last $part['Last'] -Shortens ($part['Name'] -ceq 'Processing')
    }
    if ($null -eq $Run.StopCause -and $null -ne $Run.RowCounts) {
        foreach ($split in $Run.OutputsSplitOverSheets) { New-EndPart -Next '  ' -Text ('INFO: ' + (ConvertTo-OneLineText $split)) }
    }
}

function New-EndPart {
    # A text of the run's end as the display takes it: First stands before it,
    # Next before each further line (as wide as First where not given), Last is
    # kept together at its end; Word and At: the status word that has a colour,
    # and where it stands in the first line; BreakAfter: what its lines break
    # after. Shortens: cut before any other. Pure.
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '',
        Justification = 'Makes a hashtable in memory; changes nothing outside it.')]
    param([string]$First = '', [string]$Next = (' ' * $First.Length), [string]$Text, [string]$Last = '', [bool]$Shortens = $false)
    $part = @{ First = $First; Next = $Next; Text = $Text; BreakAfter = ' '; Last = $Last; Word = ''; At = 0; Shortens = $Shortens }
    if (('  ' + $First + $Text) -cmatch $StatusLinePattern) {   # the console's lines begin two columns in
        $part['Word'] = $Matches['status']
        $part['At'] = $Matches['before'].Length - 2
    }
    return $part
}

function Read-PanelLine {
    # The text typed in the display's panel for a question, up to Enter; $null
    # where the display ended while it waited. The keys are read on this
    # thread, so that a Ctrl+C stops the run here as anywhere, and none is read
    # in a window too small to show the question.
    param([hashtable]$Run, [string]$Title, [string[]]$Question, [string[]]$Invalid)
    $console = Get-CompiledHelperType -Name 'ConsoleWindow'
    $progress = $Run.Progress
    $keys = $script:DisplayShown.KeysTyped
    $line = @{ Typed = ''; Caret = 0; Entered = $false }
    try {
        while (-not $line['Entered']) {
            $progress.Question = @{ Title = $Title; Lines = $Question; Invalid = $Invalid; Typed = $line['Typed']; Caret = $line['Caret'] }
            $null = $script:DisplayShown.Changed.Set()
            while ($keys.Count -eq 0) {
                if (-not (Test-DisplayShown)) { return $null }
                if (-not (Test-WindowShowsQuestion -Progress $progress)) {
                    [System.Threading.Thread]::Sleep(100)
                    continue
                }
                foreach ($key in $console::ReadKeys(100)) { $keys.Enqueue($key) }
            }
            while ($keys.Count -gt 0 -and -not $line['Entered']) { $line = Edit-TypedLine -Line $line -Key $keys.Dequeue() }
        }
    } finally {
        $progress.Question = $null
        $null = $script:DisplayShown.Changed.Set()
    }
    return $line['Typed']
}

function Test-WindowShowsQuestion {
    # Whether the window is large enough now for a frame with a question.
    param([hashtable]$Progress)
    return ([Console]::WindowWidth -ge $Progress.LeastWidth -and [Console]::WindowHeight -ge $Progress.LeastHeight)
}

function Edit-TypedLine {
    # A line being typed, @{ Typed; Caret; Entered }, after one more key: a
    # character goes in at the caret, Esc clears the line, Enter ends it. A key
    # with no meaning here changes nothing. Pure.
    param([hashtable]$Line, [ConsoleKeyInfo]$Key)
    $typed = $Line['Typed']
    $caret = $Line['Caret']
    $entered = $false
    switch ($Key.Key) {
        'Enter' { $entered = $true }
        'Escape' { $typed = ''; $caret = 0 }
        'Backspace' { if ($caret -gt 0) { $caret--; $typed = $typed.Remove($caret, 1) } }
        'Delete' { if ($caret -lt $typed.Length) { $typed = $typed.Remove($caret, 1) } }
        'LeftArrow' { $caret = [Math]::Max(0, $caret - 1) }
        'RightArrow' { $caret = [Math]::Min($typed.Length, $caret + 1) }
        'Home' { $caret = 0 }
        'End' { $caret = $typed.Length }
        default {
            if (-not [char]::IsControl($Key.KeyChar)) {
                $typed = $typed.Insert($caret, [string]$Key.KeyChar)
                $caret++
            }
        }
    }
    return @{ Typed = $typed; Caret = $caret; Entered = $entered }
}

function Add-DisplayAnswer {
    # Puts the answer to a question asked while the run works among the
    # display's settings, in place of an earlier one to the same question.
    param([hashtable]$Run, [string]$Label, [string]$Value)
    $Run.Progress.Answers = @($Run.Progress.Answers | Where-Object { $_['Label'] -cne $Label }) + @{ Label = $Label; Value = $Value }
    if (Test-DisplayShown) { Update-DisplayText -Run $Run }
}

function Get-DisplaySetting {
    # The run's settings as given and in force, @{ Label; Value } each, all of
    # them from the first frame on: a Value is '' until it is known. Options: what
    # only some runs have, in one text, the answers to questions asked while the
    # run works among them. Pure.
    param([hashtable]$Run)
    $inputText = 'not given yet'
    if ($null -ne $Run.InputFullPath) { $inputText = $Run.InputFullPath }
    @{ Label = 'Input'; Value = $inputText }
    @{ Label = 'Run folder'; Value = [string]$Run.Folder }
    $windowText = ''
    if ($Run.DateWindowAnswered -or -not $Run.Prompted) { $windowText = ((Format-DateWindow -DateWindow $Run.DateWindow) -split "`n")[0] }
    @{ Label = 'Date window'; Value = $windowText }
    $options = @(
        if ($Run.Arguments.ContainsKey('SkipIntakeCheck')) { 'intake not checked, at the analyst''s request: not verified' }
        if ($Run.ToolsNamedToGoWithout.Count -gt 0) { 'gone without where not found, at the analyst''s request: ' + ($Run.ToolsNamedToGoWithout -join ', ') }
        if ($null -ne $Run.ToolsFolder) { 'tools folder: ' + $Run.ToolsFolder }
        foreach ($answer in $Run.Progress.Answers) { '{0}: {1}' -f $answer['Label'].ToLowerInvariant(), $answer['Value'] }
    )
    if ($options.Count -eq 0) { $options = @('none') }
    @{ Label = 'Options'; Value = $options -join '; ' }
}

function Get-DisplayHost {
    # The examined host, as @{ Fields; Instead }: its facts in short, @{ Label;
    # Value } each, the name first, a further address, or another fact's further
    # line, under the one before with no label; or none, and what is said instead: after which row they come,
    # or that they were not read or not determined, once for all of them.
    # LogonDays: Get-DisplayLogonDay's. Pure.
    param([hashtable]$Run)
    $logonDays = Get-DisplayLogonDay -Run $Run
    if ($null -eq $Run['HostFacts']) {
        return @{ Fields = @(); Instead = (Get-AfterRowText -Run $Run -Step 'stating the host facts' -NotDone 'not read'); LogonDays = $logonDays }
    }
    $facts = $Run['HostFacts']['Facts']
    $determined = $false
    $fields = @(foreach ($label in $DisplayHostLabels.Keys) {
        $lines = @($facts[$label].Short -split "`n")
        if ($lines[0] -cne $HostFactNotDetermined) { $determined = $true }
        $more = $lines.Count - $DisplayAddresses
        if ($more -gt 0) { $lines = @($lines[0..($DisplayAddresses - 1)]) + ('and {0} more' -f (Format-Count $more)) }
        @{ Label = $DisplayHostLabels[$label]; Value = $lines[0] }
        for ($i = 1; $i -lt $lines.Count; $i++) { @{ Label = ''; Value = $lines[$i] } }
    })
    if (-not $determined) { return @{ Fields = @(); Instead = $HostFactNotDetermined; LogonDays = $logonDays } }
    return @{ Fields = $fields; Instead = ''; LogonDays = $logonDays }
}

function Get-AfterRowText {
    # What stands in place of what -Step gives before it has run: after which
    # row it comes, or -NotDone where the run ended before it. Pure.
    param([hashtable]$Run, [string]$Step, [string]$NotDone)
    $row = @($Run.Progress.Rows | Where-Object { $_['Steps'].ContainsKey($Step) })[0]
    if ($row['Status'] -cin 'STOPPED', 'NOT RUN') { return $NotDone }
    return 'after the {0}{1}' -f $row['Name'].Substring(0, 1).ToLowerInvariant(), $row['Name'].Substring(1)
}

function Get-DisplayContent {
    # What of the collection this release does not read, @{ Label; Value }, ''
    # until the files to read are chosen. The files it reads, and that a tool has
    # none, stand beside the tools' rows. Pure.
    param([hashtable]$Run)
    $text = ''
    if ($Run.FilesToRead.Count -gt 0) {
        $text = 'none of the kinds noctuary knows of'
        $notRead = @(foreach ($kind in $Run.KindsNotRead) { '{0} {1}' -f $kind['Kind'], (Format-Count $kind['Count']) })
        if ($notRead.Count -gt 0) { $text = 'by this release: ' + ($notRead -join ', ') }
    }
    @{ Label = 'Not read'; Value = $text }
}

function Get-DisplayCount {
    # The run's counts, @{ Label; Value } each, the noise file's actions with the
    # timeline's; '' before the rows are counted. Pure.
    param([hashtable]$Counts)
    $rows = ''
    $levels = ''
    if ($null -ne $Counts) {
        # Shorter than the console's: it stands on one line of an 80-column window.
        $rows = '{0}; with a match: {1}; noise file: {2}' -f (Format-ActionCount -Actions $Counts['Rows'] -Rows $Counts['TimelineRows']), (Format-Count $Counts['WithMatch']),
            (Format-Count $Counts['Dropped'])
        $levels = @(Get-LevelCountText -Counts $Counts) -join ', '
    }
    @{ Label = 'Timeline'; Value = $rows }
    @{ Label = 'Criticality'; Value = $levels }
}

function Set-RowVerdict {
    # Each row's Verdict and Note, as far as its work is judged: the intake
    # check and the processing check by their grades, a tool's row by its files.
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '',
        Justification = 'Sets fields of the run''s state in memory; changes nothing outside it.')]
    param([hashtable]$Run, [hashtable]$IntakeGrade, [hashtable]$ProcessingGrade)
    $filesOfTool = @{}   # side files left out: they are counted with their main file
    foreach ($file in $Run.FilesToRead) {
        if ($null -eq $file.Main) { foreach ($tool in $file.Tools) { $filesOfTool[$tool] = 1 + $filesOfTool[$tool] } }
    }
    foreach ($row in $Run.Progress.Rows) {
        if ($row['Name'] -ceq 'Intake check' -and $null -ne $Run.IntakeCheck) { $row['Verdict'] = $IntakeGrade.Status }
        if ($row['Name'] -ceq 'Processing check' -and $null -ne $Run.ProcessingStatus) {
            # What later steps find can still lower a PASS (records not
            # accounted for, a long value's file gone): none before the grade.
            $row['Verdict'] = $ProcessingGrade.Status
            $row['Note'] = ''
            if ($ProcessingGrade.Status -ceq 'PASS' -and $null -eq $Run.ProcessingGrade) {
                $row['Verdict'] = $null
                $row['Note'] = 'no problem found so far; graded as the run ends'
            }
        }
        if ($null -eq $row['Tool'] -or $Run.FilesToRead.Count -eq 0) { continue }
        if ($Run.ToolsGoneWithout -ccontains $row['Tool']) {
            $row['Note'] = 'gone on without {0}' -f $row['Tool']
            $row['Verdict'] = 'NOT RUN'
        } elseif (-not $filesOfTool.ContainsKey($row['Tool'])) {
            $row['Note'] = 'no file to read'
        } else {
            $row['Note'] = 'files: {0}' -f (Format-Count $filesOfTool[$row['Tool']])
            if ($null -ne $Run.ProcessingStatus) {
                $notRead = 0
                foreach ($outcome in $Run.FileOutcomes) { if ((Get-ToolWord -Tool $row['Tool'] -Outcome $outcome) -ceq 'not read') { $notRead++ } }
                if ($notRead -gt 0) { $row['Note'] += ', not read: {0}' -f (Format-Count $notRead) }
                $row['Verdict'] = Get-ToolVerdict -Tool $row['Tool'] -FileOutcomes $Run.FileOutcomes -ProblemsOfNoFile $Run.ProcessingProblems.Count
            }
        }
    }
}

function Get-ToolVerdict {
    # What the files a tool is to read were judged, the worst of them: by what
    # the tool shows of each and what no tool's judgement holds, which is the
    # file's own (it or a side file not staged, or read in part). What another
    # tool shows of a file is left to that tool's row. $null where no PASS can
    # be said: a file has not the tool's words for one, or a problem put to no
    # one file may be this tool's. A file not read is left out, as Processing's
    # grade leaves it out, and gives no PASS. Pure.
    param([string]$Tool, [object[]]$FileOutcomes, [int]$ProblemsOfNoFile)
    $passed = 0
    $withoutPass = $ProblemsOfNoFile
    $partRead = $false
    foreach ($outcome in $FileOutcomes) {
        if ($outcome.File.Tools -cnotcontains $Tool) { continue }
        # Each text of a judgement is in the outcome once more (Add-JudgementText).
        $problems = $outcome.Problems.Count
        $parts = $outcome.PartsRead.Count
        foreach ($judgement in $outcome.Judgements) {
            if ($judgement.Tool -ceq $Tool) { continue }
            $problems -= $judgement.Problems.Count
            $parts -= $judgement.PartsRead.Count
        }
        # Nor is it this row's that the run went on without another tool.
        if ($outcome.File.How -ne 'not needed') { $parts -= @($outcome.File.ToolsGoneWithout).Count }
        if ($problems -gt 0) { return 'FAIL' }
        if ($parts -gt 0) { $partRead = $true }
        else {
            switch (Get-ToolWord -Tool $Tool -Outcome $outcome) {
                'passed' { $passed++ }
                'none' { $withoutPass++ }
            }
        }
    }
    if ($partRead) { return 'WARN' }
    if ($passed -gt 0 -and $withoutPass -eq 0) { return 'PASS' }
    return $null
}

function Get-ToolWord {
    # What the tool's judgement has for a file against which nothing is held:
    # 'passed', 'not read' where the file holds nothing the tool could read,
    # else 'none'. Pure.
    param([string]$Tool, [hashtable]$Outcome)
    foreach ($judgement in $Outcome.Judgements) {
        if ($judgement.Tool -cne $Tool) { continue }
        if ($judgement.NotRead) { return 'not read' }
        if ($null -ne $judgement.Pass) { return 'passed' }
    }
    return 'none'
}

function Get-DisplayLogonDay {
    # The days with a logon as the display shows them, @{ Heading; Lines;
    # Counted }, a line @{ Before; Text }: where the Security log begins later
    # than the days counted, the $LogonAccountsShown accounts with most days, and
    # how many more there are; or, in one line, after which row they come, or
    # why there are none. Pure.
    param([hashtable]$Run)
    $shown = @{ Heading = 'Days with a logon'; Lines = @(); Counted = $false }
    if (-not $Run.LogonDaysMade) {
        $shown['Lines'] = @(@{ Before = '  '; Text = Get-AfterRowText -Run $Run -Step 'counting the days with a logon' -NotDone 'not counted' })
        return $shown
    }
    $counted = $Run.LogonDays
    if ($null -eq $counted) {
        $shown['Lines'] = @(@{ Before = '  '; Text = $HostFactNotDetermined + ': no Security log read' })
        return $shown
    }
    $shown['Counted'] = $true
    $shown['Heading'] = 'Days with a logon, of the last {0}' -f $LogonDaysCounted
    $shown['Lines'] = @(
        # First: a window too small for every line cuts the last ones.
        if ($null -ne $counted['LogFrom']) { @{ Before = '  '; Text = 'Security log from {0} only' -f (Format-Day $counted['LogFrom']) } }
        for ($i = 0; $i -lt [Math]::Min($LogonAccountsShown, $counted['Accounts'].Count); $i++) {
            $account = $counted['Accounts'][$i]
            @{ Before = '  {0,2}, last {1}  ' -f $account['Days'], (Format-Day $account['Last']); Text = $account['Name'] }
        }
        if ($counted['Accounts'].Count -eq 0) {
            $none = 'none'
            if ($counted['Setup'].Count -gt 0) { $none = 'none but by the account of Windows'' setup' }
            @{ Before = '  '; Text = $none }
        }
        $more = $counted['Accounts'].Count - $LogonAccountsShown
        if ($more -gt 0) { @{ Before = '  '; Text = 'and {0} more' -f (Format-Count $more) } }
    )
    return $shown
}
