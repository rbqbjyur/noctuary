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
        $marks = $line['Marks']
        if ($Coloured) {
            # From the last one back, so that the places before it stay right.
            for ($i = $marks.Count - 1; $i -ge 0; $i--) {
                $at = $marks[$i]['At']
                $word = $marks[$i]['Word']
                $text = $text.Insert($at + $word.Length, $escape + '[0m').Insert($at, $escape + '[' + $colours[$word] + 'm')
            }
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
    # window's last row is left free, so that nothing scrolls. From -Progress's
    # PanesWidth on, the examined host stands left of the run's rows, else above
    # them. In a window too small for every part, the rows of the run, its first
    # setting and the failures keep their place, and the rest is left out from
    # the end of the list below ("The display", A10). Pure.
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
    $inPanes = $Width -ge $Progress['PanesWidth']
    $labelWidth = 0
    $contentFields = $shown['Contents']
    if ($inPanes) {
        $contentFields = @(Get-FieldNotInRows -Fields $contentFields)
        # The three stand under the panes with nothing between them.
        $labelWidth = Get-LabelWidth -Fields ($shown['Settings'] + $contentFields + $shown['Counts'])
        $settings = @(Format-FrameField -Fields $shown['Settings'] -Width $Width -LabelWidth $labelWidth)
    }
    $contents = @(Format-FrameField -Fields $contentFields -Width $Width -LabelWidth $labelWidth)
    $counts = @(Format-FrameField -Fields $shown['Counts'] -Width $Width -LabelWidth $labelWidth)
    $failures = @(Format-FrameEntry -Texts $shown['Failures'] -Width $Width)
    $warnings = @(Format-FrameEntry -Texts $shown['Warnings'] -Width $Width)
    if ($inPanes) {
        # The left pane has 50 columns, and a third of what the window has more.
        $leftWidth = 50 + [int][Math]::Floor(($Width - $Progress['PanesWidth']) / 3)
        $rows = @(Get-RowPaneLine -Progress $Progress -Width ($Width - $leftWidth - 3) -NowUtc $NowUtc)
        $hostLines = @(Get-HostPaneLine -HostShown $shown['Host'] -Width ($leftWidth + 1))
        $logonLines = @()             # they stand in the host's pane
        $paneRules = 2                # one above the panes and one below
        $hostFirst = 0                # the host has the lines beside the rows
        $hostRest = $hostLines.Count - $rows.Count
        $ruleLines = 1                # before the Failures
        $blankLines = 0
    } else {
        $rows = @(foreach ($row in $Progress['Rows']) { Format-ProgressRow -Row $row -Step $Progress['Step'] -Width $Width -NowUtc $NowUtc })
        $hostLines = @(Get-HostPaneLine -HostShown $shown['Host'] -Width $Width -OneColumn)
        $logonLines = @(Get-LogonDayPaneLine -LogonDays $shown['Host']['LogonDays'] -Width $Width)
        $paneRules = 0
        $hostFirst = 1                # its name, or what is said instead
        $hostRest = $hostLines.Count - 1
        $ruleLines = 0
        $blankLines = 5
    }

    # What is always there: the title, the first setting, the rows, the
    # failures' heading, the last line. Then who gets the lines left, in order.
    $take = Get-LineShare -Lines ($Height - 1 - (4 + $rows.Count)) -Claims @(
        @{ Part = 'WarningsHeading'; Lines = 1 }
        @{ Part = 'Failures'; Lines = [Math]::Min(3, $failures.Count) }
        @{ Part = 'PaneRules'; Lines = $paneRules; Whole = $true }
        @{ Part = 'Host'; Lines = $hostFirst }
        @{ Part = 'Counts'; Lines = $counts.Count }
        @{ Part = 'Settings'; Lines = $settings.Count - 1 }
        @{ Part = 'Host'; Lines = $hostRest }
        @{ Part = 'Days'; Lines = $logonLines.Count; Whole = $true }
        @{ Part = 'Contents'; Lines = $contents.Count }
        @{ Part = 'Rule'; Lines = $ruleLines }
        @{ Part = 'Warnings'; Lines = [Math]::Min(3, $warnings.Count) }
        @{ Part = 'Blank'; Lines = $blankLines }
        @{ Part = 'Failures'; Lines = $failures.Count - 3 }
        @{ Part = 'Warnings'; Lines = $warnings.Count - 3 }
    )
    $take['Settings']++

    New-FrameLine -Text $title -Width $Width
    if ($inPanes) {
        $hostLines = @(Get-FittingLine -Lines $hostLines -Room ($rows.Count + $take['Host']) -Width ($leftWidth + 1))
        if ($take['PaneRules'] -gt 0) { New-PaneRule -LeftWidth $leftWidth -Width $Width }
        Join-PaneLine -Left $hostLines -Right $rows -LeftWidth $leftWidth
        if ($take['PaneRules'] -gt 0) { New-PaneRule -LeftWidth $leftWidth -Width $Width }
        Get-FirstLine -Lines $settings -Count $take['Settings']
        Get-FirstLine -Lines $contents -Count $take['Contents']
        Get-FirstLine -Lines $counts -Count $take['Counts']
        if ($take['Rule'] -gt 0) { New-FrameLine -Text ('-' * ($Width - 1)) -Width $Width }
    } else {
        $blank = New-FrameLine -Text '' -Width $Width
        Get-FirstLine -Lines $settings -Count $take['Settings']
        if ($take['Blank'] -ge 1) { $blank }
        if ($take['Host'] -gt 0) {
            Get-FirstLine -Lines $hostLines -Count $take['Host']
            Get-FirstLine -Lines $logonLines -Count $take['Days']
            if ($take['Blank'] -ge 2) { $blank }
        }
        $rows
        if ($take['Contents'] -gt 0) {
            if ($take['Blank'] -ge 3) { $blank }
            Get-FirstLine -Lines $contents -Count $take['Contents']
        }
        if ($take['Counts'] -gt 0) {
            if ($take['Blank'] -ge 4) { $blank }
            Get-FirstLine -Lines $counts -Count $take['Counts']
        }
        if ($take['Blank'] -ge 5) { $blank }
    }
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
    # are lines left, a list not whole saying so. From -Progress's PanesWidth on
    # there are two panes, the result block at the right: beside the counts and
    # the lists, under the host and the run's rows, in a window that has the room
    # (Get-LastPanesLine); else beside the host. Pure.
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
    $inPanes = $Width -ge $Progress['PanesWidth']
    $blockWidth = $Width
    if ($inPanes) { $blockWidth = 80 }   # its rules have 79 columns
    $leftWidth = $Width - $blockWidth - 3
    for ($mostRows = $Height; $mostRows -ge 1; $mostRows--) {
        $block = @(Format-EndLine -Lines $Ended['Block'] -Width $blockWidth -MostRows $mostRows)
        $folder = @(Format-EndLine -Lines $Ended['Folder'] -Width $Width -MostRows $mostRows)
        if ($block.Count + $folder.Count -le $room) { break }
    }
    $block = @(Get-FittingLine -Lines $block -Room ($room - $folder.Count) -Width $blockWidth)
    $left -= $block.Count + $folder.Count
    $stop = @(Get-FittingLine -Lines $stop -Room $left -Width $Width)
    $left -= $stop.Count

    $shown = $Progress['Shown']
    $title = New-FrameLine -Text ('{0}   started {1}, finished {2}' -f $Progress['Title'], $Progress['StartedText'], $Ended['FinishedText']) -Width $Width
    $closing = New-FrameLine -Text 'The run is over. Press q or Ctrl+C to leave.' -Width $Width
    $ruleLines = 0
    if ($inPanes) {
        $hostLines = @(Get-HostPaneLine -HostShown $shown['Host'] -Width ($leftWidth + 1))
        $rowPane = @(Get-RowPaneLine -Progress $Progress -Width $blockWidth -NowUtc ([DateTime]::MinValue))
        # Two rules, and the longer of the two panes.
        $panes = 2 + [Math]::Max($hostLines.Count, $rowPane.Count)
        if ($leftWidth -ge 60 -and $left -ge $panes) {
            $title
            New-PaneRule -LeftWidth $leftWidth -Width $Width
            Join-PaneLine -Left $hostLines -Right $rowPane -LeftWidth $leftWidth
            New-PaneRule -LeftWidth $leftWidth -Width $Width
            Get-LastPanesLine -Ended $Ended -Shown $shown -Stop $stop -Block $block -LeftWidth $leftWidth -Width $Width -Room ($left - $panes) -InRunLog $inRunLog
            $folder
            $closing
            return
        }
        # Beside the block, and past it as far as leaves the lists their headings
        # and the counts, with the rule above them, their lines.
        if ($shown['Host']['Fields'].Count -gt 0 -or $shown['Host']['LogonDays']['Counted']) {
            $past = [Math]::Max(0, $left - 2 - @(Format-EndLine -Lines $Ended['Counts'] -Width $Width).Count - 1)
            $hostLines = @(Get-FittingLine -Lines $hostLines -Room ($block.Count + $past) -Width ($leftWidth + 1))
            $left -= [Math]::Max(0, $hostLines.Count - $block.Count)
            $block = @(Join-PaneLine -Left $hostLines -Right $block -LeftWidth $leftWidth)
            $ruleLines = 1   # above the two
        }
        $hostLines = @()
        $logonLines = @()
    } else {
        $hostLines = @(Get-HostPaneLine -HostShown $shown['Host'] -Width $Width -OneColumn)
        $logonLines = @(Get-LogonDayPaneLine -LogonDays $shown['Host']['LogonDays'] -Width $Width)
    }
    $labelWidth = 0
    if ($inPanes) { $labelWidth = Get-LabelWidth -Fields ($shown['Settings'] + $shown['Contents']) }   # the two stand together
    $lists = @{
        Settings = @(Format-FrameField -Fields $shown['Settings'] -Width $Width -LabelWidth $labelWidth)
        Host     = $hostLines
        Days     = $logonLines
        Rows     = @(foreach ($row in $Progress['Rows']) { Format-ProgressRow -Row $row -Step '' -Width $Width -NowUtc ([DateTime]::MinValue) })
        Contents = @(Format-FrameField -Fields $shown['Contents'] -Width $Width -LabelWidth $labelWidth)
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
    $take = Get-LineShare -Lines $left -Claims @(
        @{ Part = 'FailuresHeading'; Lines = 1; Whole = $true }
        @{ Part = 'Failures'; Lines = $failuresFirst; Whole = $false }
        @{ Part = 'WarningsHeading'; Lines = 1; Whole = $true }
        @{ Part = 'Counts'; Lines = $lists['Counts'].Count; Whole = $true }
        @{ Part = 'Rule'; Lines = $ruleLines; Whole = $true }
        @{ Part = 'Warnings'; Lines = [Math]::Min(3, $lists['Warnings'].Count); Whole = $false }
        @{ Part = 'Settings'; Lines = $lists['Settings'].Count; Whole = $false }
        @{ Part = 'Failures'; Lines = $lists['Failures'].Count - $failuresFirst; Whole = $false }
        @{ Part = 'Warnings'; Lines = $lists['Warnings'].Count - 3; Whole = $false }
        @{ Part = 'Host'; Lines = $lists['Host'].Count; Whole = $true }
        @{ Part = 'Days'; Lines = $lists['Days'].Count; Whole = $true }
        @{ Part = 'Rows'; Lines = $lists['Rows'].Count; Whole = $true }
        @{ Part = 'Contents'; Lines = $lists['Contents'].Count; Whole = $false }
        @{ Part = 'Blank'; Lines = 7; Whole = $true }
    )

    $blank = @()
    if ($take['Blank'] -gt 0) { $blank = @(New-FrameLine -Text '' -Width $Width) }
    $title
    foreach ($part in 'Settings', 'Host', 'Days', 'Rows', 'Contents') {
        Get-FirstLine -Lines $lists[$part] -Count $take[$part]
        if ($take[$part] -gt 0) { $blank }
    }
    Get-ListLine -Lists $lists -Take $take -Entries $entries -Width $Width -InRunLog $inRunLog
    if ($take['Counts'] -gt 0) { $blank }
    Get-FirstLine -Lines $lists['Counts'] -Count $take['Counts']
    if ($stop.Count -gt 0) { $blank }
    $stop
    if ($take['Rule'] -gt 0) { New-PaneRule -LeftWidth $leftWidth -Width $Width }
    $block
    $folder
    $closing
}

function Get-LastPanesLine {
    # What a last frame in panes has under them, in the lines of -Stop and
    # -Block and at most -Room more: the settings and the collection's contents,
    # then the counts, the Failures and the Warnings left of the result block. Pure.
    param([hashtable]$Ended, [hashtable]$Shown, [hashtable[]]$Stop, [hashtable[]]$Block, [int]$LeftWidth, [int]$Width, [int]$Room, [string]$InRunLog)
    $above = @(Format-FrameField -Fields ($Shown['Settings'] + @(Get-FieldNotInRows -Fields $Shown['Contents'])) -Width $Width)
    $take = Get-LineShare -Lines $Room -Claims @(
        @{ Part = 'Above'; Lines = $above.Count }
        @{ Part = 'Rule'; Lines = 1 }
        @{ Part = 'Beside'; Lines = $Room }   # past the block's end
    )
    Get-FirstLine -Lines $above -Count $take['Above']
    if ($take['Above'] -gt 0 -and $take['Rule'] -gt 0) { New-FrameLine -Text ('-' * ($Width - 1)) -Width $Width }
    $Stop
    $lists = @{
        Counts   = @(Format-EndLine -Lines $Ended['Counts'] -Width ($LeftWidth + 1))
        Failures = @(Format-FrameEntry -Texts $Shown['Failures'] -Width ($LeftWidth + 1))
        Warnings = @(Format-FrameEntry -Texts $Shown['Warnings'] -Width ($LeftWidth + 1))
    }
    $entries = @{ Failures = $lists['Failures'].Count; Warnings = $lists['Warnings'].Count }
    $lines = $Block.Count + $take['Beside']
    # The failures whole where all of them have room beside the counts and the two headings.
    $wholeFailures = @(Format-FrameEntry -Texts $Shown['Failures'] -Width ($LeftWidth + 1) -Whole)
    if ($wholeFailures.Count -le $lines - 2 - $lists['Counts'].Count) { $lists['Failures'] = $wholeFailures }
    $take = Get-LineShare -Lines $lines -Claims @(
        @{ Part = 'FailuresHeading'; Lines = 1 }
        @{ Part = 'WarningsHeading'; Lines = 1 }
        @{ Part = 'Counts'; Lines = $lists['Counts'].Count; Whole = $true }
        @{ Part = 'Failures'; Lines = $lists['Failures'].Count }
        @{ Part = 'Warnings'; Lines = $lists['Warnings'].Count }
    )
    $left = @(
        Get-FirstLine -Lines $lists['Counts'] -Count $take['Counts']
        Get-ListLine -Lists $lists -Take $take -Entries $entries -Width ($LeftWidth + 1) -InRunLog $InRunLog
    )
    Join-PaneLine -Left $left -Right $Block -LeftWidth $LeftWidth
}

function Get-ListLine {
    # The Failures, then the Warnings, each under its heading, as many lines of
    # each as -Take gives it. -Entries: how many entries each list has. Pure.
    param([hashtable]$Lists, [hashtable]$Take, [hashtable]$Entries, [int]$Width, [string]$InRunLog)
    foreach ($part in 'Failures', 'Warnings') {
        if ($Take[$part + 'Heading'] -eq 0) { continue }
        $entriesShown = $Take[$part]   # a list not whole has a line an entry
        if ($entriesShown -eq $Lists[$part].Count) { $entriesShown = $Entries[$part] }
        New-FrameLine -Text (Format-ListHeading -Name $part -Count $Entries[$part] -CountShown $entriesShown -Elsewhere $InRunLog) -Width $Width
        Get-FirstLine -Lines $Lists[$part] -Count $Take[$part]
    }
}

function Get-LineShare {
    # How many of -Lines each part gets, by its name: the claims take theirs in
    # order, @{ Part; Lines } each, a part more than once where it has several;
    # one that is Whole gets all it asks for or none. Pure.
    param([int]$Lines, [hashtable[]]$Claims)
    $share = @{}
    foreach ($claim in $Claims) {
        $given = [Math]::Max(0, [Math]::Min($Lines, $claim['Lines']))
        if ($claim['Whole'] -and $given -lt $claim['Lines']) { $given = 0 }
        $share[$claim['Part']] = $given + $share[$claim['Part']]
        $Lines -= $given
    }
    return $share
}

function Get-HostPaneLine {
    # The examined host's facts under their heading, a long one broken; or what
    # is said instead of them; then, a line apart, the days with a logon.
    # -OneColumn: the name, or what is said instead, beside the heading, and
    # no days with a logon. Pure.
    param([hashtable]$HostShown, [int]$Width, [switch]$OneColumn)
    $fields = $HostShown['Fields']
    if ($fields.Count -eq 0) {
        if ($OneColumn) { return (New-FrameLine -Text ('Host  ' + $HostShown['Instead']) -Width $Width) }
        New-FrameLine -Text 'Host' -Width $Width
        New-FrameLine -Text ('  ' + $HostShown['Instead']) -Width $Width
    } elseif (-not $OneColumn) { New-FrameLine -Text 'Host' -Width $Width }
    $labelWidth = 4 + (Get-LabelWidth -Fields $fields)   # two columns before a label, two after
    for ($i = 0; $i -lt $fields.Count; $i++) {
        $before = '  ' + $fields[$i]['Label']
        if ($OneColumn -and $i -eq 0) { $before = 'Host' }
        foreach ($part in (Split-PanelText -Text $fields[$i]['Value'] -Width ($Width - $labelWidth) -Indent 1)) {
            New-FrameLine -Text ($before.PadRight($labelWidth) + $part) -Width $Width
            $before = ''
        }
    }
    if ($OneColumn) { return }
    New-FrameLine -Text '' -Width $Width
    Get-LogonDayPaneLine -LogonDays $HostShown['LogonDays'] -Width $Width
}

function Get-LogonDayPaneLine {
    # The days with a logon under their heading. A name too long to stand beside
    # its days goes on a line of its own, broken only where that is too short. Pure.
    param([hashtable]$LogonDays, [int]$Width)
    foreach ($part in (Split-PanelText -Text $LogonDays['Heading'] -Width $Width -Indent 2)) { New-FrameLine -Text $part -Width $Width }
    foreach ($line in $LogonDays['Lines']) {
        $before = $line['Before']
        if ($before.Trim() -ne '' -and $before.Length + $line['Text'].Length -ge $Width) {
            New-FrameLine -Text $before.TrimEnd() -Width $Width
            $before = '    '
        }
        foreach ($part in (Split-PanelText -Text $line['Text'] -Width ($Width - $before.Length) -Indent 1)) {
            New-FrameLine -Text ($before + $part) -Width $Width
            $before = ' ' * $before.Length
        }
    }
}

function Get-RowPaneLine {
    # The run's rows under their heading. Pure.
    param([hashtable]$Progress, [int]$Width, [DateTime]$NowUtc)
    New-FrameLine -Text 'Progress' -Width $Width
    foreach ($row in $Progress['Rows']) { Format-ProgressRow -Row $row -Step $Progress['Step'] -Width $Width -NowUtc $NowUtc }
}

function Join-PaneLine {
    # Two panes side by side, -LeftWidth columns for the left one, a line
    # between them down to the end of the longer. Pure.
    param([hashtable[]]$Left, [hashtable[]]$Right, [int]$LeftWidth)
    for ($i = 0; $i -lt [Math]::Max($Left.Count, $Right.Count); $i++) {
        $text = ''
        $marks = @()
        if ($i -lt $Left.Count) {
            $text = $Left[$i]['Text']
            $marks += $Left[$i]['Marks']
        }
        $text = $text.PadRight($LeftWidth) + ' |'
        if ($i -lt $Right.Count -and $Right[$i]['Text'] -ne '') {
            $text += ' ' + $Right[$i]['Text']
            foreach ($mark in $Right[$i]['Marks']) { $marks += @{ Word = $mark['Word']; At = $LeftWidth + 3 + $mark['At'] } }
        }
        @{ Text = $text; Marks = $marks }
    }
}

function New-PaneRule {
    # The rule above or below two panes, over the window's width. Pure.
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '',
        Justification = 'Makes a hashtable in memory; changes nothing outside it.')]
    param([int]$LeftWidth, [int]$Width)
    return (New-FrameLine -Text ('-' * $LeftWidth + '-+-' + '-' * ($Width - $LeftWidth - 4)) -Width $Width)
}

function Get-FieldNotInRows {
    # Of -Fields, those that the run's rows, which stand above them in a frame
    # with panes, do not have. Pure.
    param([object[]]$Fields)
    foreach ($field in $Fields) { if (-not $field['InRows']) { $field } }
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
    New-FrameLine -Text ('  {0} more lines in a taller window' -f ($Lines.Count - $Room + 1)) -Width $Width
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
    # -Text in parts that fit the window, each but the first -Indent columns in
    # (fewer in a very narrow window): broken after a space, a longer word (a
    # path) where the window ends; not at the spaces, or the tree's line, that a
    # text begins with. No character is lost, each space of a path included. Pure.
    param([string]$Text, [int]$Width, [int]$Indent = 4)
    $room = [Math]::Max(1, $Width - 1)
    $indentText = ' ' * [Math]::Min($Indent, [Math]::Floor($room / 4))
    while ($Text.Length -gt $room) {
        $at = $Text.LastIndexOf(' ', $room - 1) + 1
        if ($at -le $indentText.Length -or $Text.Substring(0, $at).Trim(' |') -eq '') { $at = $room }
        $Text.Substring(0, $at)
        $Text = $indentText + $Text.Substring($at)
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
    # than -Width; and its Marks, @{ Word; At } for the status word in it that
    # has a colour, none where it has none or the cut took it. Pure.
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '',
        Justification = 'Makes a hashtable in memory; changes nothing outside it.')]
    param([string]$Text, [int]$Width, [string]$Word = '', [int]$At = 0)
    $inert = $Text -replace '[\x00-\x1f\x7f-\x9f]', '?'
    $room = [Math]::Max(0, $Width - 1)
    if ($inert.Length -gt $room) {
        if ($room -ge 3) { $inert = $inert.Substring(0, $room - 3) + '...' } else { $inert = $inert.Substring(0, $room) }
    }
    $marks = @()
    if ($Word -ne '' -and $inert.Length -ge $At + $Word.Length) { $marks = @(@{ Word = $Word; At = $At }) }
    return @{ Text = $inert; Marks = $marks }
}

function Format-FrameField {
    # A line for each of -Fields, @{ Label; Value }, their labels padded to the
    # longest, and to -LabelWidth at least. Pure.
    param([object[]]$Fields, [int]$Width, [int]$LabelWidth = 0)
    $LabelWidth = [Math]::Max($LabelWidth, (Get-LabelWidth -Fields $Fields))
    foreach ($field in $Fields) { New-FrameLine -Text ($field['Label'].PadRight($LabelWidth) + ' : ' + $field['Value']) -Width $Width }
}

function Get-LabelWidth {
    # The length of the longest label of -Fields. Pure.
    param([object[]]$Fields)
    $longest = 0
    foreach ($field in $Fields) { $longest = [Math]::Max($longest, $field['Label'].Length) }
    return $longest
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
    # share done, the step's name, left out where a share is known and the name
    # has no room whole; then, each only where there is room for it whole, the
    # time left, the count, which gives way to the bar where they have not both
    # room, and a bar over the rest. The time left is given for bytes alone,
    # whose pace is even enough to tell it by, from the third second on. Pure.
    param([TimeSpan]$Elapsed, [string]$Step, [long]$Done, [long]$Total, [string]$Unit, [int]$Room)
    $text = Format-Elapsed -Elapsed $Elapsed
    if ($Total -gt 0) { $text += '  ' + (Format-Share -Done $Done -Total $Total) }
    if ($Step -cne '' -and ($Total -le 0 -or $text.Length + 2 + $Step.Length -le $Room)) { $text += '  ' + $Step }
    if ($Unit -ceq 'bytes' -and $Done -gt 0 -and $Done -lt $Total -and $Elapsed.TotalSeconds -ge 3) {
        $timeLeft = '  {0} left' -f (Format-Elapsed -Elapsed ([TimeSpan]::FromSeconds($Elapsed.TotalSeconds * ($Total - $Done) / $Done)))
        if ($text.Length + $timeLeft.Length -le $Room) { $text += $timeLeft }
    }
    $leastBar = 14   # ten cells in their brackets, two columns after the text
    $hasBar = $Total -gt 0 -and $text.Length + $leastBar -le $Room
    if ($Total -gt 0 -or $Done -gt 0) {
        $count = '  ' + (Format-StepCount -Done $Done -Total $Total -Unit $Unit)
        $needed = $text.Length + $count.Length
        if ($hasBar) { $needed += $leastBar }
        if ($needed -le $Room) { $text += $count }
    }
    if (-not $hasBar) { return $text }
    $cells = $Room - $text.Length - 4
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
