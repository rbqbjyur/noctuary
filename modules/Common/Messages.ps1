# SPDX-License-Identifier: 0BSD
# Copyright (C) 2026 by outis
#
# Functions of noctuary, read by noctuary.ps1; not a script to run.

# Every line the script prints or writes to run.log goes through these, the
# text first. The console and the run log differ: run.log is the record,
# the console the run's own lines (the frame is change 1-verdict's). While the
# display is shown it stands in for the console's lines, and none is written.

# The display on its own thread, or $null where none runs. Start-Display makes
# it: @{ Shell; Runspace; Stopping, set to end it; Changed, set to have it draw
# at once; Ended, its thread's handle; KeysTyped, the keys read and not yet
# taken by a question (Read-PanelLine); UpdateText and SetLastFrame, the module
# Display's Update-DisplayText and Set-LastFrame, which this module, loaded
# before it, does not see; Ending, once the last frame is shown, what line
# mode's ending is printed from should the display end by itself (Set-LastFrame) }.
$DisplayShown = $null

function Test-DisplayShown {
    # Whether the display has the console. One that ended by itself, by an
    # error, no longer has it. Written to run in any language mode, where there
    # is no display.
    return ($null -ne $script:DisplayShown -and -not $script:DisplayShown.Ended.IsCompleted)
}

function Set-DisplayShown {
    # Keeps the display Start-Display made, for every module.
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '',
        Justification = 'Sets a value of the run''s in memory; changes nothing outside it.')]
    param([hashtable]$Display)
    $script:DisplayShown = $Display
}

function Stop-Display {
    # Ends the display and gives the console back to the run's lines: once the
    # user has left the last frame (Wait-LastFrame), or where the display cannot
    # go on. An error that ended it before goes to run.log and changes no
    # outcome. It is forgotten last, so that where an interruption cuts this
    # short, the ending that follows it ends the display.
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '',
        Justification = 'Ends the run''s own display; there is nothing to confirm.')]
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSAvoidUsingEmptyCatchBlock', '',
        Justification = 'A run log that cannot be written is told of as its ending is written.')]
    param([hashtable]$Run)
    $display = $script:DisplayShown
    $null = $display.Stopping.Set()
    # In slices: a stop of the script is acted on between two calls only.
    while (-not $display.Ended.AsyncWaitHandle.WaitOne(100)) { }
    try {
        $null = $display.Shell.EndInvoke($display.Ended)
    } catch {
        try { Add-RunLogField -Run $Run -Label 'Display' -Value ("ended by an error, line mode in its place:`n{0}" -f (Get-ErrorMessage $_.Exception.GetBaseException())) } catch { }
    }
    $display.Shell.Dispose()
    $display.Runspace.Dispose()
    $script:DisplayShown = $null
}

function Write-ConsoleLine {
    # One line on the console (the host), never on the pipeline.
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSAvoidUsingWriteHost', '',
        Justification = 'The console lines are the host''s by design, never the pipeline''s.')]
    param([string]$Text = '')
    if (Test-DisplayShown) { return }
    Write-Host $Text
}

function Write-ConsoleStatusLine {
    # One line on the console, the status it starts with in its colour
    # ($StatusColours): the verdict's, a check's row, a Warnings entry's.
    # Plain where NO_COLOR is set, and where the output is redirected, since
    # Write-Host's colour is the console's own and never text. Plain too where
    # the table gives no colour Write-Host takes: a run's end is printed here.
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSAvoidUsingWriteHost', '',
        Justification = 'The console lines are the host''s by design, never the pipeline''s.')]
    param([string]$Text)
    if (Test-DisplayShown) { return }
    if ($env:NO_COLOR -or $Text -cnotmatch $StatusLinePattern) {
        Write-ConsoleLine $Text
        return
    }
    $parts = $Matches
    Write-Host $parts['before'] -NoNewline
    try {
        Write-Host $parts['status'] -NoNewline -ForegroundColor $StatusColours[$parts['status']]
    } catch {
        Write-Host $parts['status'] -NoNewline
    }
    Write-Host $parts['after']
}

function Write-ConsoleField {
    # A "label : value" line on the console; a value's further lines
    # indented under it.
    param([string]$Label, [string]$Value, [int]$LabelWidth = $FieldLabelWidth)
    foreach ($line in (Format-FieldLine -Label $Label -Value $Value -LabelWidth $LabelWidth)) { Write-ConsoleLine $line }
}

function Write-EndingField {
    # A console field of something that went wrong as the run ends and is no
    # entry of the Warnings. Where the display is shown it is kept for the
    # last frame, or for line mode's ending in its place (Write-ConsoleEnd).
    param([hashtable]$Run, [string]$Label, [string]$Value)
    if (Test-DisplayShown) { $Run.EndingLines += @(Format-FieldLine -Label $Label -Value $Value) }
    else { Write-ConsoleField $Label $Value }
}

function Write-RunLogLine {
    # One line appended to run.log, UTF-8 without BOM, CRLF. Reads
    # $script:RunLogPath, which Open-RunLog sets; a failure is thrown.
    param([string]$Text = '')
    if ($null -eq $script:RunLogPath) { throw 'the run log is not open' }
    $utf8WithoutBom = New-Object System.Text.UTF8Encoding -ArgumentList $false
    [System.IO.File]::AppendAllText($script:RunLogPath, $Text + "`r`n", $utf8WithoutBom)
}

function Write-RunLogField {
    # A "label : value" line in run.log; a value's further lines indented
    # under it.
    param([string]$Label, [string]$Value)
    foreach ($line in (Format-FieldLine -Label $Label -Value $Value)) { Write-RunLogLine $line }
}

function Format-FieldLine {
    # The lines of "label : value": the label padded to -LabelWidth, each
    # further line of the value one column right of where it starts.
    param([string]$Label, [string]$Value, [int]$LabelWidth = $FieldLabelWidth)
    $valueLines = @($Value -split "`n")
    $lines = @($Label.PadRight($LabelWidth) + ' : ' + $valueLines[0])
    foreach ($valueLine in ($valueLines | Select-Object -Skip 1)) {
        $lines += (' ' * ($LabelWidth + 4)) + $valueLine
    }
    return $lines
}

function Get-ErrorMessage {
    # An error's own message on one line: without the wrapper PowerShell puts
    # round a .NET call's ('Exception calling "X" with "1" argument(s): ...'),
    # and without the line breaks (CR LF) Windows and .NET put in theirs. A
    # line feed alone is this script's own layout of a cause, and stays.
    # -Exception is untyped, and its type looked at only where it wraps
    # another, so that the exit path can call this in any language mode. Pure.
    # -AsWritten: every line break left in.
    param($Exception, [switch]$AsWritten)
    while ($null -ne $Exception.InnerException -and $Exception -is [System.Management.Automation.ExtendedTypeSystemException]) {
        $Exception = $Exception.InnerException
    }
    if ($AsWritten) { return $Exception.Message.Trim() }
    return ($Exception.Message -replace '\s*\r\s*', ' ').Trim()
}

function Get-EvidenceErrorMessage {
    # Get-ErrorMessage for an error that can quote the collection's own text:
    # one line whatever that text holds, each control character bar a tab
    # written as its control picture (U+2400 plus its code), as in the
    # timeline's cells (ADR 0011). A line break of Windows' own is written so
    # too, since the two cannot be told apart. Pure.
    param($Exception)
    return (ConvertTo-OneLineText -Text (Get-ErrorMessage $Exception -AsWritten))
}

function ConvertTo-OneLineText {
    # Text from evidence on one line: each control character bar a tab
    # written as its control picture (U+2400 plus its code). Pure.
    param([string]$Text)
    $characters = foreach ($character in $Text.ToCharArray()) {
        if ([int]$character -lt 0x20 -and [int]$character -ne 9) { [char](0x2400 + [int]$character) } else { $character }
    }
    return (-join $characters)
}

function ConvertTo-UnbrokenText {
    # A text of this script's own without the line breaks it is laid out
    # with, for a place that wraps it itself. Pure.
    param([string]$Text)
    return ($Text -replace ' *\n *', ' ')
}

function Add-RunLogField {
    # A run-log field that may come before run.log is open: written at once
    # where it is, else kept in $Run.FieldsBeforeRunLog, which
    # Write-RunRecord writes.
    param([hashtable]$Run, [string]$Label, [string]$Value)
    if ($null -ne $script:RunLogPath) {
        Write-RunLogField $Label $Value
    } else {
        $Run.FieldsBeforeRunLog += @{ Label = $Label; Value = $Value }
    }
}

function Write-ConsoleSection {
    # A section's opening on the console: a blank line, a rule, the title.
    param([string]$Title)
    Write-ConsoleLine
    Write-ConsoleLine ('-' * 79)
    Write-ConsoleLine $Title
}

function Format-UtcTime {
    # A UTC time as the run log writes it: yyyy-MM-ddTHH:mm:ssZ.
    param([DateTime]$Utc)
    if ($Utc.Kind -ne [DateTimeKind]::Utc) { throw 'the run log''s times must be UTC' }
    return $Utc.ToString("yyyy-MM-dd'T'HH:mm:ss'Z'", [Globalization.CultureInfo]::InvariantCulture)
}

function Format-Count {
    # A count as the run log writes it: digits grouped by commas.
    param([long]$Count)
    return $Count.ToString('#,0', [Globalization.CultureInfo]::InvariantCulture)
}

function Format-RowCount {
    # A number of rows with its noun: '1 row', '2,275 rows'. Pure.
    param([long]$Count)
    if ($Count -eq 1) { return '1 row' }
    return (Format-Count $Count) + ' rows'
}

function Format-ActionCount {
    # A number of actions and that of the rows they are on: '1 action in 2 rows',
    # '2,275 actions in 2,300 rows'. Pure.
    param([long]$Actions, [long]$Rows)
    $noun = ' actions in '
    if ($Actions -eq 1) { $noun = ' action in ' }
    return (Format-Count $Actions) + $noun + (Format-RowCount $Rows)
}

function Format-DateWindow {
    # The date window as the run log states it: to the tick, in UTC (ADR
    # 0004), then the bounds as given, a line each, since the two pass the
    # console's width; 'none' where no window is given.
    param([hashtable]$DateWindow)
    if ($null -eq $DateWindow) { return 'none' }
    if ($null -eq $DateWindow.Start) { $from = 'no start' } else { $from = Format-DateWindowTime $DateWindow.Start }
    if ($null -eq $DateWindow.End) { $to = 'no end' } else { $to = Format-DateWindowTime $DateWindow.End }
    $given = @()
    if ($null -ne $DateWindow.StartText) { $given += ('-StartUtc ''{0}''' -f $DateWindow.StartText) }
    if ($null -ne $DateWindow.EndText) { $given += ('-EndUtc ''{0}''' -f $DateWindow.EndText) }
    return ('{0} to {1}' -f $from, $to) + "`n" + ('as given: {0}' -f ($given -join (",`n" + ' ' * 'as given: '.Length)))
}

function Format-DateWindowTime {
    # A bound to the tick: yyyy-MM-ddTHH:mm:ss.fffffffZ.
    param([DateTime]$Utc)
    if ($Utc.Kind -ne [DateTimeKind]::Utc) { throw 'a date window''s bound must be UTC' }
    return $Utc.ToString("yyyy-MM-dd'T'HH:mm:ss.fffffff'Z'", [Globalization.CultureInfo]::InvariantCulture)
}

function Format-Day {
    # A day as the outputs write a date. Pure.
    param([DateTime]$Day)
    return $Day.ToString('yyyy-MM-dd', [System.Globalization.CultureInfo]::InvariantCulture)
}

function Open-RunLog {
    # Points the run-log helpers at run.log and creates it, empty. Pointed
    # first, so that a run interrupted here still writes its ending there; a
    # file that cannot be created is not the run's log.
    param([string]$Path)
    $script:RunLogPath = $Path
    $stream = $null
    try {
        $stream = [System.IO.File]::Open($Path, [System.IO.FileMode]::CreateNew, [System.IO.FileAccess]::Write)
    } catch {
        $script:RunLogPath = $null
        throw
    } finally {
        # In the finally, which an interruption runs: left open, the file
        # would be locked against the ending.
        if ($null -ne $stream) { $stream.Dispose() }
    }
}
