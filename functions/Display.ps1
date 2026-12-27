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
    # at once, then once a second and whenever -Changed is set; the last frame
    # once for each size of the window, since a frame written over it would take
    # away what the user has selected there. -Console: the ConsoleWindow
    # helper's type. Leaves the screen and the cursor as they were, but for the
    # opening the run printed, whatever ends it.
    param([hashtable]$Progress, [type]$Console, [bool]$Coloured, [System.Threading.ManualResetEvent]$Stopping, [System.Threading.AutoResetEvent]$Changed)
    Set-StrictMode -Version 2.0
    $ErrorActionPreference = 'Stop'
    $escape = [string][char]27
    # The opening's rows, the last lines on the screen, are cleared first.
    $opening = ''
    if ($Progress['OpeningRows'] -gt 0) { $opening = $escape + '[' + $Progress['OpeningRows'] + 'A' + $escape + '[J' }
    # The alternate screen; no cursor; a line too long for the window is cut,
    # not wrapped (a character two cells wide is counted as one).
    $Console::WriteText($opening + $escape + '[?1049h' + $escape + '[?25l' + $escape + '[?7l')
    try {
        $lastFrameDrawnAt = ''   # the window's size the last frame was drawn for
        do {
            $width = [Console]::WindowWidth
            $height = [Console]::WindowHeight
            $size = '{0} x {1}' -f $width, $height
            $ended = $null -ne $Progress['Ended']   # read before the frame is made: one made as it is set is made again
            if (-not $ended -or $size -cne $lastFrameDrawnAt) {
                $lines = @(Get-FrameLine -Progress $Progress -Width $width -Height $height -NowUtc ([DateTime]::UtcNow))
                $Console::WriteText((Format-Frame -Lines $lines -Coloured $Coloured))
                if ($ended) { $lastFrameDrawnAt = $size }
            }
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
    $colours = @{ PASS = '32'; WARN = '33'; FAIL = '31'; STOPPED = '31'; INFO = '36' }   # as $StatusColours has them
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
    if ($null -ne $Progress['Ended']) { return (Get-LastFrameLine -Ended $Progress['Ended'] -Progress $Progress -Width $Width -Height $Height) }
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
    $failures = @(Format-FrameEntry -Texts $shown['Failures'] -Width $Width)
    $warnings = @(Format-FrameEntry -Texts $shown['Warnings'] -Width $Width)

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

function Get-LastFrameLine {
    # The frame of a run that is over: where it stopped, the result block, the
    # run folder and how to leave are always there, their long lines broken, and
    # cut where the window has no room for all of them; the rest as far as there
    # are lines left, a list not whole saying so. Pure.
    param([hashtable]$Ended, [hashtable]$Progress, [int]$Width, [int]$Height)
    if ($Width -lt $Progress['LeastWidth'] -or $Height -lt $Progress['LeastHeight']) {
        $notice = @(foreach ($text in (
                    'q or Ctrl+C leaves.',
                    ('The run is over: {0} (exit code {1}).' -f $Ended['Outcome'], $Ended['ExitCode']),
                    ('The window is {0} x {1}; the last frame needs {2} x {3}.' -f $Width, $Height, $Progress['LeastWidth'], $Progress['LeastHeight']))) {
                Format-EndLine -Lines @{ Text = $text; Word = ''; At = 0 } -Width $Width
            })
        return (Get-FirstLine -Lines $notice -Count ([Math]::Min($notice.Count, [Math]::Max(1, $Height - 1))))
    }
    $inRunLog = ''
    if ($Ended['InRunLog']) { $inRunLog = '; all in run.log' }
    # The block and the folder leave the stop three lines: where it stopped,
    # how the cause begins, how much is left out. A long line of theirs has as
    # many rows as let every line of theirs stand.
    $stop = @(Format-EndLine -Lines $Ended['Stop'] -Width $Width)
    $left = $Height - 1 - 2   # the title and the closing line
    $room = $left - [Math]::Min(3, $stop.Count)
    for ($mostRows = $Height; $mostRows -ge 1; $mostRows--) {
        $block = @(Format-EndLine -Lines $Ended['Block'] -Width $Width -MostRows $mostRows)
        $folder = @(Format-EndLine -Lines $Ended['Folder'] -Width $Width -MostRows $mostRows)
        if ($block.Count + $folder.Count -le $room) { break }
    }
    $block = @(Get-FittingLine -Lines $block -Room ($room - $folder.Count) -Width $Width)
    $left -= $block.Count + $folder.Count
    $stop = @(Get-FittingLine -Lines $stop -Room $left -Width $Width)
    $left -= $stop.Count

    $shown = $Progress['Shown']
    $rows = @(foreach ($row in $Progress['Rows']) { Format-ProgressRow -Row $row -Step '' -Width $Width -NowUtc ([DateTime]::MinValue) })
    $lists = @{
        Settings = @(Format-FrameField -Fields $shown['Settings'] -Width $Width)
        Rows     = $rows
        Contents = @(Format-FrameField -Fields $shown['Contents'] -Width $Width)
        Counts   = @(Format-EndLine -Lines $Ended['Counts'] -Width $Width)
        Failures = @(Format-FrameEntry -Texts $shown['Failures'] -Width $Width)
        Warnings = @(Format-FrameEntry -Texts $shown['Warnings'] -Width $Width)
    }
    $entries = @{ Failures = $lists['Failures'].Count; Warnings = $lists['Warnings'].Count }
    $failuresFirst = [Math]::Min(3, $entries['Failures'])
    # The failures whole, their long lines broken, where all of them have room
    # beside the two headings.
    $wholeFailures = @(Format-FrameEntry -Texts $shown['Failures'] -Width $Width -Whole)
    if ($wholeFailures.Count -le $left - 2) {
        $lists['Failures'] = $wholeFailures
        $failuresFirst = $wholeFailures.Count
    }
    # Who gets the lines left, in order. Whole: all of it or none.
    $take = @{ Settings = 0; Rows = 0; Contents = 0; Counts = 0; Failures = 0; Warnings = 0; FailuresHeading = 0; WarningsHeading = 0; Blank = 0 }
    $claims = @(
        @{ Part = 'FailuresHeading'; Lines = 1; Whole = $true }
        @{ Part = 'Failures'; Lines = $failuresFirst; Whole = $false }
        @{ Part = 'WarningsHeading'; Lines = 1; Whole = $true }
        @{ Part = 'Counts'; Lines = $lists['Counts'].Count; Whole = $true }
        @{ Part = 'Warnings'; Lines = [Math]::Min(3, $lists['Warnings'].Count); Whole = $false }
        @{ Part = 'Settings'; Lines = $lists['Settings'].Count; Whole = $false }
        @{ Part = 'Failures'; Lines = $lists['Failures'].Count - $failuresFirst; Whole = $false }
        @{ Part = 'Warnings'; Lines = [Math]::Max(0, $lists['Warnings'].Count - 3); Whole = $false }
        @{ Part = 'Rows'; Lines = $lists['Rows'].Count; Whole = $true }
        @{ Part = 'Contents'; Lines = $lists['Contents'].Count; Whole = $false }
        @{ Part = 'Blank'; Lines = 5; Whole = $true }
    )
    foreach ($claim in $claims) {
        $given = [Math]::Min($left, $claim['Lines'])
        if ($claim['Whole'] -and $given -lt $claim['Lines']) { $given = 0 }
        $take[$claim['Part']] += $given
        $left -= $given
    }

    $blank = @()
    if ($take['Blank'] -gt 0) { $blank = @(New-FrameLine -Text '' -Width $Width) }
    New-FrameLine -Text ('{0}   started {1}, finished {2}' -f $Progress['Title'], $Progress['StartedText'], $Ended['FinishedText']) -Width $Width
    foreach ($part in 'Settings', 'Rows', 'Contents') {
        Get-FirstLine -Lines $lists[$part] -Count $take[$part]
        if ($take[$part] -gt 0) { $blank }
    }
    foreach ($part in 'Failures', 'Warnings') {
        if ($take[$part + 'Heading'] -eq 0) { continue }
        $entriesShown = $take[$part]   # a list not whole has a line an entry
        if ($entriesShown -eq $lists[$part].Count) { $entriesShown = $entries[$part] }
        New-FrameLine -Text (Format-ListHeading -Name $part -Count $entries[$part] -CountShown $entriesShown -Elsewhere $inRunLog) -Width $Width
        Get-FirstLine -Lines $lists[$part] -Count $take[$part]
    }
    if ($take['Counts'] -gt 0) { $blank }
    Get-FirstLine -Lines $lists['Counts'] -Count $take['Counts']
    if ($stop.Count -gt 0) { $blank }
    $stop
    $block
    $folder
    New-FrameLine -Text 'The run is over. Press q or Ctrl+C to leave.' -Width $Width
}

function Format-EndLine {
    # Lines of the run's end, @{ Text; Word; At } each, for a window of -Width:
    # one wider than it (a path) is broken, and cut only where it needs more
    # than -MostRows. Pure.
    param([hashtable[]]$Lines, [int]$Width, [int]$MostRows = [int]::MaxValue)
    foreach ($line in $Lines) {
        $word = $line['Word']
        $texts = @(Split-PanelText -Text $line['Text'] -Width $Width)
        if ($texts.Count -gt $MostRows) {
            $texts = @($texts[0..($MostRows - 1)])
            $texts[-1] += '...'
        }
        foreach ($text in $texts) {
            New-FrameLine -Text $text -Width $Width -Word $word -At $line['At']
            $word = ''   # it stands in the first part alone
        }
    }
}

function Format-FrameEntry {
    # A line for each text of the Failures or the Warnings, FAIL or WARN in its
    # colour where it starts with it; -Whole: as many lines as it needs. Pure.
    param([string[]]$Texts, [int]$Width, [switch]$Whole)
    foreach ($text in $Texts) {
        $word = ''
        if ($text -clike 'FAIL: *' -or $text -clike 'WARN: *') { $word = $text.Substring(0, 4) }
        if ($Whole) { Format-EndLine -Lines @{ Text = '  ' + $text; Word = $word; At = 2 } -Width $Width }
        else { New-FrameLine -Text ('  ' + $text) -Width $Width -Word $word -At 2 }
    }
}

function Get-FittingLine {
    # -Lines where there is -Room for them, else as many as leave a line to say
    # how many more there are. Pure.
    param([hashtable[]]$Lines, [int]$Room, [int]$Width)
    if ($Lines.Count -le $Room) { return $Lines }
    if ($Room -lt 1) { return }
    Get-FirstLine -Lines $Lines -Count ($Room - 1)
    New-FrameLine -Text ('  {0} more lines, shown in a taller window' -f ($Lines.Count - $Room + 1)) -Width $Width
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
    $left = $LinesLeft - $settingsShown - $panel.Count
    if ($left -lt 1) { return }
    if ($left -gt 1) {
        New-FrameLine -Text '' -Width $Width
        $left--
    }
    $rowsShown = $rows.Count
    if ($left -lt $rowsShown) { $rowsShown = $left - 1 }   # a line for how many are left out
    for ($i = 0; $i -lt $rowsShown; $i++) { Format-ProgressRow -Row $rows[$i] -Step $Progress['Step'] -Width $Width -NowUtc $NowUtc }
    if ($rowsShown -lt $rows.Count) { New-FrameLine -Text ('  {0} more, not shown while the question waits' -f ($rows.Count - $rowsShown)) -Width $Width }
}

function Split-PanelText {
    # -Text in parts that fit the window, each but the first four columns in
    # (fewer in a very narrow window): broken after a space, a longer word (a
    # path) where the window ends; not at the spaces, or the tree's line, that a
    # text begins with. No character is lost, each space of a path included. Pure.
    param([string]$Text, [int]$Width)
    $room = [Math]::Max(1, $Width - 1)
    $indent = ' ' * [Math]::Min(4, [Math]::Floor($room / 4))
    while ($Text.Length -gt $room) {
        $at = $Text.LastIndexOf(' ', $room - 1) + 1
        if ($at -le $indent.Length -or $Text.Substring(0, $at).Trim(' |') -eq '') { $at = $room }
        $Text.Substring(0, $at)
        $Text = $indent + $Text.Substring($at)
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
    # none of them is there. -Elsewhere: where all of them are, said of a list
    # not whole. Pure.
    param([string]$Name, [int]$Count, [int]$CountShown, [string]$Elsewhere = '')
    if ($Count -eq 0) { return $Name + ': none' }
    if ($CountShown -eq $Count) { return '{0}: {1}' -f $Name, $Count }
    if ($CountShown -eq 0) { return '{0}: {1} (not shown: the window is too small{2})' -f $Name, $Count, $Elsewhere }
    return '{0}: {1} (the first {2}{3})' -f $Name, $Count, $CountShown, $Elsewhere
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
        # With one step the row's own name says it.
        if ($Row['Steps'].Count -le 1) { $Step = '' }
        # 34 columns before what stands beside the status, one left free.
        $beside = Format-StepProgress -Elapsed ($NowUtc - $Row['Since']) -Step $Step -Done $Row['Counts'][0] -Total $Row['Counts'][1] `
            -Unit $Row['Unit'] -Room ($Width - 1 - 34)
    }
    $word = ''
    if ($status -cin 'PASS', 'WARN', 'FAIL', 'STOPPED') { $word = $status }
    New-FrameLine -Text ('  {0}{1}{2}' -f $Row['Name'].PadRight(23), $status.PadRight(9), $beside).TrimEnd() -Width $Width -Word $word -At 25
}

function Format-StepProgress {
    # How far a running step is, in -Room columns: the row's time so far, the
    # share done, the step's name; then, each only where there is room for it
    # whole, the time left, the count and a bar over the rest. The time left is
    # given for bytes alone, whose pace is even enough to tell it by, from the
    # third second on. Pure.
    param([TimeSpan]$Elapsed, [string]$Step, [long]$Done, [long]$Total, [string]$Unit, [int]$Room)
    $text = Format-Elapsed -Elapsed $Elapsed
    if ($Total -gt 0) { $text += '  ' + (Format-Share -Done $Done -Total $Total) }
    if ($Step -cne '') { $text += '  ' + $Step }
    $further = @()
    if ($Unit -ceq 'bytes' -and $Done -gt 0 -and $Done -lt $Total -and $Elapsed.TotalSeconds -ge 3) {
        $further += (Format-Elapsed -Elapsed ([TimeSpan]::FromSeconds($Elapsed.TotalSeconds * ($Total - $Done) / $Done))) + ' left'
    }
    if ($Total -gt 0 -or $Done -gt 0) { $further += Format-StepCount -Done $Done -Total $Total -Unit $Unit }
    foreach ($part in $further) {
        if ($text.Length + 2 + $part.Length -gt $Room) { return $text }
        $text += '  ' + $part
    }
    # A bar of ten at least, in its brackets, two columns after the text.
    $cells = $Room - $text.Length - 4
    if ($Total -le 0 -or $cells -lt 10) { return $text }
    $filled = [int][Math]::Floor($cells * [Math]::Min(1.0, $Done / $Total))
    return $text + '  [' + ('#' * $filled) + ('-' * ($cells - $filled)) + ']'
}

function Format-Share {
    # ' 45 %', never 100 % before all is done. Pure.
    param([long]$Done, [long]$Total)
    return '{0,3} %' -f [int][Math]::Floor(100 * [Math]::Min(1.0, $Done / $Total))
}

function Format-StepCount {
    # '  9 of 342 files', '1.60 of 5.00 GiB', or '1,204 records' where the
    # total is not known. What is done is as wide as the total, so that what
    # stands after it keeps its place. Pure.
    param([long]$Done, [long]$Total, [string]$Unit)
    if ($Total -le 0) { return '{0} {1}' -f (Format-DisplayCount $Done), $Unit }
    $doneText = Format-DisplayCount $Done
    $totalText = Format-DisplayCount $Total
    $counted = $Unit
    if ($Unit -ceq 'bytes') {
        $size = [long]1024
        $counted = 'KiB'
        foreach ($larger in 'MiB', 'GiB', 'TiB') {
            if ($Total -ge $size * 1024) { $size *= 1024; $counted = $larger }
        }
        $doneText = Format-DisplaySize -Bytes $Done -Size $size
        $totalText = Format-DisplaySize -Bytes $Total -Size $size
    }
    return '{0} of {1} {2}' -f $doneText.PadLeft($totalText.Length), $totalText, $counted
}

function Format-DisplaySize {
    # -Bytes in units of -Size bytes, to two decimals. Pure.
    param([long]$Bytes, [long]$Size)
    return ($Bytes / $Size).ToString('#,0.00', [Globalization.CultureInfo]::InvariantCulture)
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
