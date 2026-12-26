# SPDX-License-Identifier: 0BSD
# Copyright (C) 2026 by outis
#
# Functions of noctuary, read by noctuary.ps1; not a script to run.

# Change d-frame: the display itself ("The display"). A run makes a module of
# this file's text in memory, in a runspace of its own (Start-Display), so that
# it redraws whatever the run's own thread is busy with. It reads
# $Run.Progress and changes nothing there, and calls no function of another
# file: none is at hand in its runspace.

function Show-Display {
    # Draws -Progress on the console's alternate screen until -Stopping is set:
    # at once, then once a second and whenever -Changed is set. -Console: the
    # ConsoleWindow helper's type. Leaves the screen and the cursor as they
    # were, whatever ends it.
    param([hashtable]$Progress, [type]$Console, [bool]$Coloured, [System.Threading.ManualResetEvent]$Stopping, [System.Threading.AutoResetEvent]$Changed)
    Set-StrictMode -Version 2.0
    $ErrorActionPreference = 'Stop'
    $escape = [string][char]27
    # The alternate screen; no cursor; a line too long for the window is cut,
    # not wrapped (a character two cells wide is counted as one).
    $Console::WriteText($escape + '[?1049h' + $escape + '[?25l' + $escape + '[?7l')
    try {
        do {
            $lines = @(Get-FrameLine -Progress $Progress -Width ([Console]::WindowWidth) -Height ([Console]::WindowHeight) -NowUtc ([DateTime]::UtcNow))
            $Console::WriteText((Format-Frame -Lines $lines -Coloured $Coloured))
        } until ([System.Threading.WaitHandle]::WaitAny(@($Stopping, $Changed), 1000) -eq 0)
    } finally {
        $Console::WriteText($escape + '[?7h' + $escape + '[?25h' + $escape + '[?1049l')
    }
}

function Format-Frame {
    # A frame's lines as the text that draws them over the frame before: each
    # line, then the rest of it and of the screen cleared, so that nothing
    # blinks. Colour on the status words alone. The cursor is shown where a
    # line has a Caret and hidden in any other frame: the terminal keeps the
    # place as it writes (ESC 7) and goes back to it (ESC 8), since only it
    # knows which characters are two cells wide. Pure.
    param([hashtable[]]$Lines, [bool]$Coloured)
    $escape = [string][char]27
    $cursor = $escape + '[?25l'
    $colours = @{ PASS = '32'; WARN = '33'; FAIL = '31'; STOPPED = '31' }   # as $StatusColours has them
    $texts = foreach ($line in $Lines) {
        $text = $line['Text']
        if ($Coloured -and $line['Word'] -ne '' -and $text.Length -ge $line['At'] + $line['Word'].Length) {
            $text = $text.Insert($line['At'] + $line['Word'].Length, $escape + '[0m').Insert($line['At'], $escape + '[' + $colours[$line['Word']] + 'm')
        }
        if ($line.ContainsKey('Caret')) {
            $text = $text.Insert($line['Caret'], $escape + '7')
            $cursor = $escape + '8' + $escape + '[?25h'
        }
        $text + $escape + '[K'
    }
    return $escape + '[H' + ($texts -join "`r`n") + $escape + '[J' + $cursor
}

function Get-FrameLine {
    # The frame for a window of -Width by -Height, a New-FrameLine a line; the
    # window's last row is left free, so that nothing scrolls. In a window too
    # small for every part, the rows of the run, its first setting and the
    # failures keep their place, and the rest is left out from the end of the
    # list below ("The display", A10). Pure.
    param([hashtable]$Progress, [int]$Width, [int]$Height, [DateTime]$NowUtc)
    $question = $Progress['Question']   # read once: the run's thread replaces it
    if ($Width -lt $Progress['LeastWidth'] -or $Height -lt $Progress['LeastHeight']) {
        if ($null -eq $question) { $meanwhile = 'the run goes on' } else { $meanwhile = 'a question waits' }
        return (New-FrameLine -Text ('The window is {0} x {1}; the display needs {2} x {3} ({4}).' -f $Width, $Height, $Progress['LeastWidth'], $Progress['LeastHeight'], $meanwhile) -Width $Width)
    }
    $title = '{0}   started {1}, {2} ago' -f $Progress['Title'], $Progress['StartedText'], (Format-Elapsed -Elapsed ($NowUtc - $Progress['StartUtc']))
    $shown = $Progress['Shown']
    $settings = @(Format-FrameField -Fields $shown['Settings'] -Width $Width)
    if ($null -ne $question) {
        New-FrameLine -Text $title -Width $Width
        Get-QuestionFrameLine -Question $question -Settings $settings -Progress $Progress -Width $Width -LinesLeft ($Height - 3) -NowUtc $NowUtc
        New-FrameLine -Text 'Enter answers, Esc clears, Ctrl+C stops the run' -Width $Width
        return
    }
    $contents = @(Format-FrameField -Fields $shown['Contents'] -Width $Width)
    $counts = @(Format-FrameField -Fields $shown['Counts'] -Width $Width)
    $failures = @(foreach ($text in $shown['Failures']) { New-FrameLine -Text ('  ' + $text) -Width $Width -Word 'FAIL' -At 2 })
    $warnings = @(foreach ($text in $shown['Warnings']) {
        $word = ''
        if ($text -clike 'WARN: *') { $word = 'WARN' }
        New-FrameLine -Text ('  ' + $text) -Width $Width -Word $word -At 2
    })

    # What is always there: the title, the first setting, the rows, the
    # failures' heading, the last line. Then who gets the lines left, in order.
    $left = $Height - 1 - (4 + $Progress['Rows'].Count)
    $take = @{ Settings = 1; Contents = 0; Counts = 0; Failures = 0; Warnings = 0; WarningsHeading = 0; Blank = 0 }
    $claims = @(
        @{ Part = 'Failures'; Lines = [Math]::Min(3, $failures.Count) }
        @{ Part = 'WarningsHeading'; Lines = 1 }
        @{ Part = 'Counts'; Lines = $counts.Count }
        @{ Part = 'Settings'; Lines = $settings.Count - 1 }
        @{ Part = 'Contents'; Lines = $contents.Count }
        @{ Part = 'Warnings'; Lines = [Math]::Min(3, $warnings.Count) }
        @{ Part = 'Blank'; Lines = 4 }
        @{ Part = 'Failures'; Lines = [Math]::Max(0, $failures.Count - 3) }
        @{ Part = 'Warnings'; Lines = [Math]::Max(0, $warnings.Count - 3) }
    )
    foreach ($claim in $claims) {
        $given = [Math]::Max(0, [Math]::Min($left, $claim['Lines']))
        $take[$claim['Part']] += $given
        $left -= $given
    }

    $blank = New-FrameLine -Text '' -Width $Width
    New-FrameLine -Text $title -Width $Width
    Get-FirstLine -Lines $settings -Count $take['Settings']
    if ($take['Blank'] -ge 1) { $blank }
    foreach ($row in $Progress['Rows']) { Format-ProgressRow -Row $row -Step $Progress['Step'] -Width $Width -NowUtc $NowUtc }
    if ($take['Contents'] -gt 0) {
        if ($take['Blank'] -ge 2) { $blank }
        Get-FirstLine -Lines $contents -Count $take['Contents']
    }
    if ($take['Counts'] -gt 0) {
        if ($take['Blank'] -ge 3) { $blank }
        Get-FirstLine -Lines $counts -Count $take['Counts']
    }
    if ($take['Blank'] -ge 4) { $blank }
    New-FrameLine -Text (Format-ListHeading -Name 'Failures' -Count $failures.Count -CountShown $take['Failures']) -Width $Width
    Get-FirstLine -Lines $failures -Count $take['Failures']
    if ($take['WarningsHeading'] -gt 0) {
        New-FrameLine -Text (Format-ListHeading -Name 'Warnings' -Count $warnings.Count -CountShown $take['Warnings']) -Width $Width
        Get-FirstLine -Lines $warnings -Count $take['Warnings']
    }
    New-FrameLine -Text 'Ctrl+C stops the run' -Width $Width
}

function Get-QuestionFrameLine {
    # What a frame has between its title and its last line while a question
    # waits, in no more than -LinesLeft lines: the settings, the question's
    # panel, and as many of the rows as then have room, those left out counted.
    # The rest of the frame comes back with the answer. A question's line wider
    # than the window is broken, or cut where the panel had no room then. Pure.
    param([hashtable]$Question, [hashtable[]]$Settings, [hashtable]$Progress, [int]$Width, [int]$LinesLeft, [DateTime]$NowUtc)
    $texts = @(foreach ($text in $Question['Lines']) { Split-PanelText -Text $text -Width $Width })
    if ($texts.Count + $Question['Invalid'].Count + 3 -gt $LinesLeft) { $texts = $Question['Lines'] }
    $panel = @(
        New-FrameLine -Text ('-' * ($Width - 1)) -Width $Width
        New-FrameLine -Text $Question['Title'] -Width $Width
        foreach ($text in $texts) { New-FrameLine -Text $text -Width $Width }
        foreach ($text in $Question['Invalid']) { New-FrameLine -Text $text -Width $Width }
        Format-TypedLine -Typed $Question['Typed'] -Caret $Question['Caret'] -Width $Width
    )
    $settingsShown = [Math]::Min($Settings.Count, $LinesLeft - $panel.Count)
    Get-FirstLine -Lines $Settings -Count $settingsShown
    $panel
    $rows = $Progress['Rows']
    $left = $LinesLeft - $settingsShown - $panel.Count - 1   # a blank line before the rows
    $rowsShown = $rows.Count
    if ($left -lt $rowsShown) { $rowsShown = $left - 1 }   # a line for how many are left out
    if ($rowsShown -lt 1) { return }
    New-FrameLine -Text '' -Width $Width
    for ($i = 0; $i -lt $rowsShown; $i++) { Format-ProgressRow -Row $rows[$i] -Step $Progress['Step'] -Width $Width -NowUtc $NowUtc }
    if ($rowsShown -lt $rows.Count) { New-FrameLine -Text ('  {0} more, not shown while the question waits' -f ($rows.Count - $rowsShown)) -Width $Width }
}

function Split-PanelText {
    # -Text in parts that fit the window, each but the first four columns in:
    # broken at a space, a longer word (a path) where the window ends. Pure.
    param([string]$Text, [int]$Width)
    $room = $Width - 1
    while ($Text.Length -gt $room) {
        $at = $Text.LastIndexOf(' ', $room)
        if ($at -lt 4) { $at = $room }
        $Text.Substring(0, $at)
        $Text = '    ' + $Text.Substring($at).TrimStart(' ')
    }
    $Text
}

function Format-TypedLine {
    # The line an answer is typed on, '> ' before it, with where the cursor
    # stands: of a text wider than the window the part up to the caret. Pure.
    param([string]$Typed, [int]$Caret, [int]$Width)
    $room = $Width - 4   # the '> ', the cursor after the last character, and the column left free
    $first = [Math]::Max(0, $Caret - $room)
    $line = New-FrameLine -Text ('> ' + $Typed.Substring($first, [Math]::Min($room, $Typed.Length - $first))) -Width $Width
    $line['Caret'] = 2 + $Caret - $first
    return $line
}

function Get-FirstLine {
    # The first -Count of -Lines. Not Select-Object, whose module the display's
    # runspace would have to load. Pure.
    param([hashtable[]]$Lines, [int]$Count)
    for ($i = 0; $i -lt $Count; $i++) { $Lines[$i] }
}

function New-FrameLine {
    # A line of a frame: its text, inert (a path or a host's name of the
    # collection's own can hold control characters) and cut to one column less
    # than -Width; and the status word in it that has a colour, with where it
    # stands. Pure.
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '',
        Justification = 'Makes a hashtable in memory; changes nothing outside it.')]
    param([string]$Text, [int]$Width, [string]$Word = '', [int]$At = 0)
    $inert = $Text -replace '[\x00-\x1f\x7f-\x9f]', '?'
    if ($inert.Length -gt $Width - 1) { $inert = $inert.Substring(0, [Math]::Max(0, $Width - 4)) + '...' }
    return @{ Text = $inert; Word = $Word; At = $At }
}

function Format-FrameField {
    # A line for each of -Fields, @{ Label; Value }, their labels padded to the
    # longest. Pure.
    param([object[]]$Fields, [int]$Width)
    $labelWidth = 0
    foreach ($field in $Fields) { $labelWidth = [Math]::Max($labelWidth, $field['Label'].Length) }
    foreach ($field in $Fields) { New-FrameLine -Text ($field['Label'].PadRight($labelWidth) + ' : ' + $field['Value']) -Width $Width }
}

function Format-ListHeading {
    # 'Failures: none', 'Warnings: 5', 'Warnings: 5 (the first 3)', or why
    # none of them is there. Pure.
    param([string]$Name, [int]$Count, [int]$CountShown)
    if ($Count -eq 0) { return $Name + ': none' }
    if ($CountShown -eq $Count) { return '{0}: {1}' -f $Name, $Count }
    if ($CountShown -eq 0) { return '{0}: {1} (not shown: the window is too small)' -f $Name, $Count }
    return '{0}: {1} (the first {2})' -f $Name, $Count, $CountShown
}

function Format-ProgressRow {
    # A row of $Run.Progress: its name, its status, and beside it how far the
    # step in hand is where the row is running, else the row's note. The
    # verdict, once there is one, stands in for 'done' alone. Pure.
    param([hashtable]$Row, [string]$Step, [int]$Width, [DateTime]$NowUtc)
    $status = $Row['Status']
    if ($status -ceq 'done' -and $null -ne $Row['Verdict']) { $status = $Row['Verdict'] }
    $beside = $Row['Note']
    if ($status -ceq 'running') {
        $beside = Format-Elapsed -Elapsed ($NowUtc - $Row['Since'])
        # With one step the row's own name says it.
        if ($Row['Steps'].Count -gt 1) { $beside += '  ' + $Step }
        $done = $Row['Counts'][0]
        $total = $Row['Counts'][1]
        if ($total -gt 0) {
            $beside += '  {0} of {1} {2}' -f (Format-DisplayCount $done), (Format-DisplayCount $total), $Row['Unit']
            # 34 columns before what stands beside the status, 2 between it and the bar.
            $beside += '  ' + (Format-Bar -Done $done -Total $total -Width ($Width - 1 - 34 - $beside.Length - 2))
        } elseif ($done -gt 0) {
            $beside += '  {0} {1}' -f (Format-DisplayCount $done), $Row['Unit']
        }
    }
    $word = ''
    if ($status -cin 'PASS', 'WARN', 'FAIL', 'STOPPED') { $word = $status }
    New-FrameLine -Text ('  {0}{1}{2}' -f $Row['Name'].PadRight(23), $status.PadRight(9), $beside).TrimEnd() -Width $Width -Word $word -At 25
}

function Format-Bar {
    # '[####----]  45 %' in -Width columns, '45 %' alone where there is no room
    # for a bar of ten. Never 100 % before all is done. Pure.
    param([long]$Done, [long]$Total, [int]$Width)
    $share = [Math]::Min(1.0, $Done / $Total)
    $percent = '{0,3} %' -f [int][Math]::Floor(100 * $share)
    $cells = $Width - $percent.Length - 4
    if ($cells -lt 10) { return $percent.Trim() }
    $filled = [int][Math]::Floor($cells * $share)
    return '[' + ('#' * $filled) + ('-' * ($cells - $filled)) + ']  ' + $percent
}

function Format-DisplayCount {
    # Digits grouped by commas, as Format-Count writes them. Pure.
    param([long]$Count)
    return $Count.ToString('#,0', [Globalization.CultureInfo]::InvariantCulture)
}

function Format-Elapsed {
    # A duration as <h>:<mm>:<ss>; 0:00:00 where the clock was set back. Pure.
    param([TimeSpan]$Elapsed)
    if ($Elapsed.Ticks -lt 0) { $Elapsed = [TimeSpan]::Zero }
    return '{0}:{1:00}:{2:00}' -f [Math]::Floor($Elapsed.TotalHours), $Elapsed.Minutes, $Elapsed.Seconds
}
