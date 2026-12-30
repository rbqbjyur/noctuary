# SPDX-License-Identifier: 0BSD
# Copyright (C) 2026 by outis
#
# Functions of noctuary, read by noctuary.ps1; not a script to run.

# Change d-detect: whether a run can be shown as the display, or goes in line
# mode ("The display", A1 and A6). The display waits for a person on its last
# frame, so a run nobody watches is in line mode.

# Change d-detect: the flag of a console's output mode that has it act on VT
# sequences (ENABLE_VIRTUAL_TERMINAL_PROCESSING), and how long the answer to a
# VT query is waited for: 30 to 47 ms where one came (workshop display-1).
$ConsoleModeVirtualTerminal = 0x4
$CursorPositionLimitMilliseconds = 1000

# A terminal's answer to that query, ESC[<row>;<column>R, and the beginning of one.
$CursorPositionAnswerPattern = '\x1B\[\d+;\d+R'
$CursorPositionAnswerBegun = '\x1B(\[[\d;]*)?$'

function Set-DisplayChoice {
    # Asks the console whether it can show the display, and keeps why not in
    # $Run.LineModeCause ($null: it can) and the run log. A console that cannot
    # be asked is one that cannot show it, and never stops the run.
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '',
        Justification = 'Sets a field of the run''s state and writes to its log; changes nothing else.')]
    param([hashtable]$Run)
    try {
        $Run.LineModeCause = Get-LineModeCause -Run $Run
    } catch {
        $Run.LineModeCause = "the console could not be asked what it can show:`n{0}" -f (Get-ErrorMessage $_.Exception)
    }
    if ($null -ne $Run.LineModeCause) {
        $shownAs = 'line mode: ' + $Run.LineModeCause
    } else {
        $shownAs = 'the display'
    }
    Add-RunLogField -Run $Run -Label 'Shown as' -Value $shownAs
}

function Get-LineModeCause {
    # Why the run goes in line mode, or $null where the display can run. In
    # this order, since each question needs the ones before it answered: only a
    # console that takes VT sequences is sent one.
    param([hashtable]$Run)
    if ($Run.Arguments.ContainsKey('LineMode')) { return '-LineMode was given' }
    if ($Host.Name -ne 'ConsoleHost') { return 'PowerShell''s host is no console: {0}' -f $Host.Name }
    $nobodyBecause = Get-NobodyToAnswerCause -InputRedirected ([Console]::IsInputRedirected) `
        -OutputRedirected ([Console]::IsOutputRedirected) -ProcessArguments ([System.Environment]::GetCommandLineArgs()) -ScriptPath $Run.ScriptPath
    if ($null -ne $nobodyBecause) { return $nobodyBecause }
    if (-not (Test-ConsoleWindowShown)) { return 'its console has no window anyone can see' }
    if (-not (Test-ConsoleTakesVT)) { return 'the console takes no VT sequences' }
    if (-not (Test-CursorPositionAnswered -LimitMilliseconds $CursorPositionLimitMilliseconds)) {
        return 'the console did not answer a VT query within {0} ms' -f $CursorPositionLimitMilliseconds
    }
    return $null
}

function Test-ConsoleWindowShown {
    # Whether someone can see the console's window. A console with none, such as
    # a scheduled task's, answers a VT query all the same.
    return ([System.Environment]::UserInteractive -and (Get-CompiledHelperType -Name 'ConsoleWindow')::IsVisible())
}

function Test-ConsoleTakesVT {
    # Whether the console acts on VT sequences. Windows PowerShell turns that on
    # as it starts, wherever the console can, so it is not turned on here.
    $outputMode = (Get-CompiledHelperType -Name 'ConsoleWindow')::GetOutputMode()
    return (($outputMode -band $ConsoleModeVirtualTerminal) -ne 0)
}

function Test-CursorPositionAnswered {
    # Whether the terminal answers a query for the cursor's position (DSR,
    # ESC[6n) in time. The answer comes as keys typed; keys the user typed
    # before it are read with it and lost. One that has begun as the limit ends
    # is read to its end, for as long again at most; one that comes later is
    # taken out of the line typed at a question (Read-PromptLine).
    param([int]$LimitMilliseconds)
    $console = Get-CompiledHelperType -Name 'ConsoleWindow'
    $typed = ''
    $sinceAsked = [System.Diagnostics.Stopwatch]::StartNew()
    [Console]::Out.Write([string][char]27 + '[6n')
    while ($sinceAsked.ElapsedMilliseconds -lt $LimitMilliseconds -or
        ($typed -match $CursorPositionAnswerBegun -and $sinceAsked.ElapsedMilliseconds -lt 2 * $LimitMilliseconds)) {
        foreach ($key in $console::ReadKeys(10)) { $typed += $key.KeyChar }
        if ($typed -match $CursorPositionAnswerPattern) { return $true }
    }
    return $false
}
