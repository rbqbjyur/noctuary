# SPDX-License-Identifier: 0BSD
# Copyright (C) 2026 by outis
#
# Functions of noctuary, read by noctuary.ps1; not a script to run.

# The run's own console window: QuickEdit kept off while the run works, and
# the closing prompt ("The display", Q12).

function Test-ShellStartedWith {
    # Whether a powershell.exe was started with a switch of its own
    # (-SwitchName), whole or cut short to -ShortestForm at the least. The
    # shell's own arguments end at the first -File or -Command, short forms
    # included, or at a command given bare; what follows is the script's, or
    # its caller's. They go on after -EncodedCommand and its value, and a
    # slash stands for the dash (seen on 5.1). An argument with neither is
    # the value of the switch before it, as $ShellStartArguments lists it,
    # whole or cut short; one after a form that is neither is a value unless it
    # names the script.
    # Pure, with no .NET call, so that the exit path can call it in any
    # language mode.
    param([string[]]$ProcessArguments, [string]$ScriptPath, [string]$SwitchName, [string]$ShortestForm)
    $scriptFileName = @($ScriptPath -split '[\\/]')[-1]
    $valuesToCome = 0   # of the switch before; $null where it is not listed
    foreach ($argument in ($ProcessArguments | Select-Object -Skip 1)) {
        if ($valuesToCome -gt 0) { $valuesToCome--; continue }
        $argument = $argument -replace '^/', '-'
        if ($argument -notlike '-*') {
            if ($null -ne $valuesToCome -or $argument.IndexOf($scriptFileName, [StringComparison]::OrdinalIgnoreCase) -ge 0) { return $false }
            $valuesToCome = 0
            continue
        }
        if ($argument -eq '-ec' -or ($argument.Length -ge 2 -and '-EncodedCommand'.StartsWith($argument, [StringComparison]::OrdinalIgnoreCase))) {
            $valuesToCome = 1
            continue
        }
        foreach ($name in @('-File', '-Command')) {
            if ($argument.Length -ge 2 -and $name.StartsWith($argument, [StringComparison]::OrdinalIgnoreCase)) { return $false }
        }
        if ($argument.Length -ge $ShortestForm.Length -and $SwitchName.StartsWith($argument, [StringComparison]::OrdinalIgnoreCase)) { return $true }
        $valuesToCome = $ShellStartArguments[$argument]
        if ($null -eq $valuesToCome) {
            $counts = @($ShellStartArguments.Keys | Where-Object { $_.StartsWith($argument, [StringComparison]::OrdinalIgnoreCase) } |
                ForEach-Object { $ShellStartArguments[$_] } | Select-Object -Unique)
            if ($counts.Count -eq 1) { $valuesToCome = $counts[0] }
        }
    }
    return $false
}

function Initialize-ConsoleWindowHelper {
    # Compiles the ConsoleWindow helper by itself, where it is not loaded, and
    # returns its record (Initialize-CompiledHelper).
    return ,(Initialize-CompiledHelper -Helpers @($CompiledHelpers | Where-Object { $_['Name'] -eq 'ConsoleWindow' }))
}

function Test-RunOwnsConsole {
    # Whether the run reads and writes powershell.exe's own console: neither
    # redirected, and not another host's (the ISE, a runspace).
    return ($Host.Name -eq 'ConsoleHost' -and -not [Console]::IsInputRedirected -and -not [Console]::IsOutputRedirected)
}

function Get-QuickEditClearedMode {
    # A console input mode with QuickEdit cleared and nothing else changed;
    # $null where there is nothing to clear: QuickEdit is off, or the mode
    # does not tell. Pure.
    param([int]$Mode)
    if (($Mode -band $ConsoleModeExtendedFlags) -eq 0 -or ($Mode -band $ConsoleModeQuickEdit) -eq 0) { return $null }
    return ($Mode -band (-bnot $ConsoleModeQuickEdit))
}

function Disable-QuickEdit {
    # Clears QuickEdit in the run's own console, so that a click there opens
    # no selection, which would block the run's next line until it is closed.
    # Only that console's input mode is set. The mode found is kept in
    # $Run.ConsoleModeFound before it is changed, for Restore-QuickEdit. A
    # mode that cannot be read or set is recorded and never stops the run.
    param([hashtable]$Run)
    if (-not (Test-RunOwnsConsole)) {
        $outcome = 'left alone: no console of the run''s own'
    } else {
        try {
            $console = Get-CompiledHelperType -Name 'ConsoleWindow'
            $modeFound = $console::GetInputMode()
            $modeCleared = Get-QuickEditClearedMode -Mode $modeFound
            if ($null -eq $modeCleared) {
                $outcome = 'left alone: off, or its state not told (input mode 0x{0:X4})' -f $modeFound
            } else {
                $Run.ConsoleModeFound = $modeFound
                $console::SetInputMode($modeCleared)
                $outcome = 'cleared in this console (input mode 0x{0:X4} to 0x{1:X4})' -f $modeFound, $modeCleared
            }
        } catch {
            $outcome = "could not be cleared, so a click in the window can pause the run:`n{0}" -f (Get-ErrorMessage $_.Exception)
        }
    }
    Add-RunLogField -Run $Run -Label 'QuickEdit' -Value $outcome
}

function Restore-QuickEdit {
    # Gives the console back the input mode Disable-QuickEdit found: before a
    # question, and as the run ends (Complete-Run, which every ending goes
    # through). Never throws. The mode is forgotten last, so that where an
    # interruption cuts this short, the ending that follows it restores it.
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSAvoidUsingEmptyCatchBlock', '',
        Justification = 'A run log that cannot be written is told of as its ending is written.')]
    param([hashtable]$Run)
    if ($null -eq $Run.ConsoleModeFound) { return }
    try {
        (Get-CompiledHelperType -Name 'ConsoleWindow')::SetInputMode($Run.ConsoleModeFound)
        $outcome = 'restored (input mode 0x{0:X4})' -f $Run.ConsoleModeFound
    } catch {
        $outcome = "could not be restored in this console:`n{0}" -f (Get-ErrorMessage $_.Exception)
        Write-EndingField -Run $Run -Label 'QuickEdit' -Value $outcome
    }
    # A run log that cannot be written is told of as its ending is written.
    try { Add-RunLogField -Run $Run -Label 'QuickEdit' -Value $outcome } catch { }
    $Run.ConsoleModeFound = $null
}

function Enable-ControlCCancelling {
    # Makes $Run.Progress.Stop, which a Ctrl+C cancels from here on. PowerShell
    # acts on one only between two calls; a .NET call that is given the
    # source's token ends by itself, with an OperationCanceledException.
    param([hashtable]$Run)
    $Run.Progress.Stop = [System.Threading.CancellationTokenSource]::new()
    (Get-CompiledHelperType -Name 'ConsoleWindow')::CancelOnControlC($Run.Progress.Stop)
}

function Disable-ControlCCancelling {
    # Takes Enable-ControlCCancelling's handler off this process, whose shell
    # can outlive the run. The source is kept: it tells whether it was cancelled.
    param([hashtable]$Run)
    if ($null -eq $Run.Progress.Stop) { return }
    (Get-CompiledHelperType -Name 'ConsoleWindow')::LeaveControlC()
}

function Wait-LastFrame {
    # Waits on the display's last frame until the user leaves it, by q or
    # Ctrl+C (every other key is read and ignored), then gives the terminal
    # back as it was. Returns whether the user left it: where the display ended
    # by itself, line mode's ending is printed instead. Ctrl+C is a key here
    # since Set-LastFrame, so that the exit code stays the run's own.
    $ending = $script:DisplayShown.Ending
    $console = Get-CompiledHelperType -Name 'ConsoleWindow'
    $left = $false
    try {
        while (-not $left -and (Test-DisplayShown)) {
            foreach ($key in $console::ReadKeys(100)) {
                if ($key.KeyChar -eq 'q' -or $key.KeyChar -eq [char]3) { $left = $true }   # -eq: Q too
            }
        }
    } finally {
        [Console]::TreatControlCAsInput = $ending.TreatedAsInputBefore
        Stop-Display -Run $ending.Run
    }
    if (-not $left) { Write-ConsoleEnd -Run $ending.Run -Outcome $ending.Outcome -Finished $ending.Finished }
    return $left
}
