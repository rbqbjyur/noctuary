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
    # The frame for a window of -Width by -Height, a New-FrameLine a line, as
    # many as the window has rows. Get-DisplayPlace alone says how many lines
    # each part has, and the parts stand in one order, so that none moves while
    # the run goes on: a part with nothing to show yet leaves its lines empty.
    # From -Progress's PanesWidth on there are two panes, the examined host at the
    # left and the run's rows at the right. Pure.
    param([hashtable]$Progress, [int]$Width, [int]$Height, [DateTime]$NowUtc)
    $ended = $Progress['Ended']
    $question = $Progress['Question']   # read once: the run's thread replaces it
    if ($null -ne $ended) { $question = $null }
    if ($Width -lt $Progress['LeastWidth'] -or $Height -lt $Progress['LeastHeight']) {
        return (Get-TooSmallLine -Progress $Progress -Width $Width -Height $Height)
    }
    $shown = $Progress['Shown']         # and this one, as a step ends
    $place = Get-DisplayPlace -Width $Width -Height $Height -RowCount $Progress['Rows'].Count -PanesWidth $Progress['PanesWidth']
    $fields = Get-FieldText -Shown $shown
    $result = @()
    if ($null -ne $ended) { $result = @(Get-ResultPlaceLine -Ended $ended -Fields $fields -Place $place -Width $Width) }

    $title = '{0}   started {1}, ' -f $Progress['Title'], $Progress['StartedText']
    if ($null -ne $ended) { $title += 'finished ' + $ended['FinishedText'] } else { $title += (Format-Elapsed -Elapsed ($NowUtc - $Progress['StartUtc'])) + ' ago' }
    # On the last frame the result names the host.
    if (-not $place['InPanes'] -and $place['Host'] -eq 0 -and $fields['Host'] -ne '' -and $null -eq $ended) { $title += '   ' + $fields['Host'] }
    if ($null -ne $ended) { $last = 'The run is over. Press q or Ctrl+C to leave.' }
    elseif ($null -ne $question) { $last = 'Enter answers, Esc clears, Ctrl+C stops the run' }
    else { $last = 'Ctrl+C stops the run' }

    New-FrameLine -Text $title -Width $Width
    if ($place['InPanes']) {
        Get-PanesBodyLine -Progress $Progress -Shown $shown -Place $place -Fields $fields -Question $question -Result $result -Width $Width -NowUtc $NowUtc
    } else {
        $body = @(Get-ColumnBodyLine -Progress $Progress -Shown $shown -Place $place -Fields $fields -Result $result -Width $Width -NowUtc $NowUtc)
        if ($null -ne $question) { $body = @(Set-QuestionOver -Body $body -Question $question -Width $Width) }
        $body
    }
    New-FrameLine -Text $last -Width $Width
}

function Get-DisplayPlace {
    # How many lines each part of the display has in a window of that size, for a
    # run of -RowCount rows, by the part's name: from these alone, never from what
    # a part holds. What a window has no room for has 0 lines in every frame. The
    # parts come to -Height less the title and the last line.
    #   InPanes   - two panes, else one column
    #   LeftWidth - the columns of the left pane, before the divider
    #   HostMore  - the host's facts but its name, and the days with a logon, in one
    #               column
    #   Pane      - the lines of the panes, or of the run's rows in one column
    #   Lists     - those under the heading of the Failures and the Warnings
    #   Result    - those of the result block, where it has a place of its own;
    #               else it takes the Pane's on the last frame
    #   Lower     - those left of the result block, in panes
    # Pure.
    param([int]$Width, [int]$Height, [int]$RowCount, [int]$PanesWidth)
    $leastResult = 16     # the lines a result block is given a place of its own for
    $mostPane = 21        # the host's facts, a line apart, and the days with a logon
    $inPanes = $Width -ge $PanesWidth
    # The left pane has 50 columns, and a third of what the window has more.
    $leftWidth = 0
    if ($inPanes) { $leftWidth = 50 + [int][Math]::Floor(($Width - $PanesWidth) / 3) }
    $levelLines = 1       # the levels of criticality with their numbers
    if ($Width -lt 100) { $levelLines = 2 }
    # Always there: the title, the last line, the rows, and the heading of the
    # lists with one entry. Then who gets the lines left, in order.
    $left = $Height - 2 - $RowCount - 2
    if ($inPanes) {
        $claims = @(
            @{ Part = 'Input'; Lines = 1 }
            @{ Part = 'TopRule'; Lines = 1 }
            @{ Part = 'MiddleRule'; Lines = 1 }
            @{ Part = 'Run folder'; Lines = 1 }
            @{ Part = 'Timeline'; Lines = 1 }
            @{ Part = 'Criticality'; Lines = $levelLines; Whole = $true }
            @{ Part = 'Lists'; Lines = 1 }
            @{ Part = 'Date window'; Lines = 1 }
            @{ Part = 'Not read'; Lines = 1 }
            @{ Part = 'Options'; Lines = 1 }
        )
    } else {
        $claims = @(
            @{ Part = 'Input'; Lines = 1 }
            @{ Part = 'Run folder'; Lines = 1 }
            @{ Part = 'Host'; Lines = 1 }
            @{ Part = 'Timeline'; Lines = 1 }
            @{ Part = 'Criticality'; Lines = $levelLines; Whole = $true }
            @{ Part = 'Lists'; Lines = 1 }
            @{ Part = 'Date window'; Lines = 1 }
            @{ Part = 'Not read'; Lines = 1 }
            @{ Part = 'Options'; Lines = 1 }
            @{ Part = 'Lists'; Lines = 1 }
            @{ Part = 'Blank'; Lines = 3; Whole = $true }   # above and under the rows, and above the counts
            @{ Part = 'HostMore'; Lines = 19; Whole = $true }
            @{ Part = 'Result'; Lines = $leastResult + 1; Whole = $true }
        )
    }
    $place = @{ Input = 0; TopRule = 0; MiddleRule = 0; 'Run folder' = 0; Host = 0; Timeline = 0; Criticality = 0; Lists = 0; 'Date window' = 0; 'Not read' = 0; Options = 0; Blank = 0; HostMore = 0; Result = 0 }
    $share = Get-LineShare -Lines $left -Claims $claims
    foreach ($part in $share.Keys) {
        $place[$part] = $share[$part]
        $left -= $share[$part]
    }
    if (-not $inPanes -and $place['HostMore'] -eq 0) {   # the host's facts come before a place for the result
        $left += $place['Result']
        $place['Result'] = 0
    }
    $place['InPanes'] = $inPanes
    $place['LeftWidth'] = $leftWidth
    $place['Pane'] = $RowCount
    $place['Lists']++     # the entry always there
    $place['Lower'] = 0
    if ($inPanes) {
        # Beside the counts and the lists, under a rule, where that is enough lines.
        $lower = $place['Timeline'] + $place['Criticality'] + 1 + $place['Lists'] + $left - 1
        if ($lower -ge $leastResult) {
            if ($lower -gt $leastResult) { $place['Options']++; $lower--; $left-- }   # several given at once
            $left--       # the rule
            if ($leftWidth -lt 100) { $place['Criticality']++; $left-- }
            $morePane = [Math]::Max(0, [Math]::Min($mostPane - $RowCount, $lower - $leastResult))
            $place['Result'] = $lower - $morePane
            $place['Lower'] = $lower - $morePane
        } else {
            $moreEntries = [Math]::Min(1, $left)
            $place['Lists'] += $moreEntries
            $left -= $moreEntries
            $morePane = [Math]::Max(0, [Math]::Min($mostPane - $RowCount, $left))
        }
        $place['Pane'] += $morePane
        $left -= $morePane
    }
    $place['Lists'] += $left
    return $place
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

function Get-FieldText {
    # The values that stand beside a label, by that label: '' for one not known
    # yet, whose label is there all the same. Pure.
    param([hashtable]$Shown)
    $texts = @{ Input = ''; 'Run folder' = ''; 'Date window' = ''; 'Not read' = ''; Options = ''; Timeline = ''; Criticality = ''; Host = '' }
    foreach ($field in @($Shown['Settings']) + @($Shown['Contents']) + @($Shown['Counts'])) { if ($null -ne $field) { $texts[$field['Label']] = $field['Value'] } }
    $hostFields = $Shown['Host']['Fields']
    if ($hostFields.Count -gt 0) { $texts['Host'] = $hostFields[0]['Value'] }
    return $texts
}

function Get-PanesBodyLine {
    # The frame between its title and its last line, in two panes. The examined
    # host, or the question that waits, stands left of the run's rows; the result
    # block at the lower right, or in the rows' place where it has none of its
    # own. Pure.
    param([hashtable]$Progress, [hashtable]$Shown, [hashtable]$Place, [hashtable]$Fields, [hashtable]$Question, [hashtable[]]$Result, [int]$Width, [DateTime]$NowUtc)
    $leftWidth = $Place['LeftWidth']
    $rightWidth = $Width - $leftWidth - 3
    $leftHeading = 'Host'
    $rightHeading = 'Progress'
    if ($null -ne $Question) {
        $leftHeading = $Question['Title']
        $left = @(Get-QuestionLine -Question $Question -Width ($leftWidth + 1) -Room $Place['Pane'] -TitleFirst ($Place['TopRule'] -eq 0))
    } else {
        $left = @(Get-HostPaneLine -HostShown $Shown['Host'] -Width ($leftWidth + 1) -Room $Place['Pane'])
    }
    $resultInRowsPlace = $Result.Count -gt 0 -and $Place['Result'] -eq 0
    if ($resultInRowsPlace) {
        $rightHeading = 'Result'
        $right = $Result
    } else {
        $right = @(foreach ($row in $Progress['Rows']) { Format-ProgressRow -Row $row -Step $Progress['Step'] -Width $rightWidth -NowUtc $NowUtc })
    }
    if ($Place['TopRule'] -gt 0) { New-PaneRule -LeftWidth $leftWidth -Width $Width -LeftHeading $leftHeading -RightHeading $rightHeading }
    Join-PaneLine -Left $left -Right $right -LeftWidth $leftWidth -Count $Place['Pane']
    if ($Place['MiddleRule'] -gt 0) { New-PaneRule -LeftWidth $leftWidth -Width $Width }
    foreach ($label in 'Input', 'Run folder', 'Date window', 'Not read', 'Options') { Format-PlacedField -Label $label -Text $Fields[$label] -Lines $Place[$label] -Width $Width }
    if ($Place['Lower'] -eq 0) {
        Get-CountAndListLine -Progress $Progress -Shown $Shown -Place $Place -Fields $Fields -Width $Width
        return
    }
    if ($Result.Count -eq 0) { $Result = @(New-FrameLine -Text '  as the run ends' -Width $rightWidth) }
    New-PaneRule -LeftWidth $leftWidth -Width $Width -RightHeading 'Result'
    Join-PaneLine -Left @(Get-CountAndListLine -Progress $Progress -Shown $Shown -Place $Place -Fields $Fields -Width ($leftWidth + 1)) -Right $Result -LeftWidth $leftWidth -Count $Place['Lower']
}

function Get-ColumnBodyLine {
    # The frame between its title and its last line, in one column: the settings,
    # the run's rows, the examined host, the counts and the lists. The result
    # block comes last, or in the rows' place where it has none of its own. Pure.
    param([hashtable]$Progress, [hashtable]$Shown, [hashtable]$Place, [hashtable]$Fields, [hashtable[]]$Result, [int]$Width, [DateTime]$NowUtc)
    $blank = @()
    if ($Place['Blank'] -gt 0) { $blank = @(New-FrameLine -Text '' -Width $Width) }
    foreach ($label in 'Input', 'Run folder', 'Date window', 'Not read', 'Options') { Format-PlacedField -Label $label -Text $Fields[$label] -Lines $Place[$label] -Width $Width }
    $blank
    if ($Result.Count -gt 0 -and $Place['Result'] -eq 0) { Get-PlacedLine -Lines $Result -Count $Place['Pane'] }
    else { foreach ($row in $Progress['Rows']) { Format-ProgressRow -Row $row -Step $Progress['Step'] -Width $Width -NowUtc $NowUtc } }
    $blank
    $hostShown = $Shown['Host']
    $hostName = $Fields['Host']
    if ($hostName -eq '') { $hostName = $hostShown['Instead'] }
    Format-PlacedField -Label 'Host' -Text $hostName -Lines $Place['Host'] -Width $Width
    if ($Place['HostMore'] -gt 0) {
        $facts = @(for ($i = 1; $i -lt $hostShown['Fields'].Count; $i++) { $hostShown['Fields'][$i] })
        Get-HostPaneLine -HostShown @{ Fields = $facts; Instead = ''; LogonDays = $hostShown['LogonDays'] } -Width $Width -Room $Place['HostMore']
    }
    $blank
    Get-CountAndListLine -Progress $Progress -Shown $Shown -Place $Place -Fields $Fields -Width $Width
    if ($Place['Result'] -gt 0) {
        if ($Result.Count -eq 0) { $Result = @(New-FrameLine -Text '  as the run ends' -Width $Width) }
        New-FrameLine -Text ('Result '.PadRight($Width - 1, '-')) -Width $Width
        Get-PlacedLine -Lines $Result -Count ($Place['Result'] - 1)
    }
}

function Get-CountAndListLine {
    # The run's counts, then the Failures and the Warnings under one heading. Pure.
    param([hashtable]$Progress, [hashtable]$Shown, [hashtable]$Place, [hashtable]$Fields, [int]$Width)
    foreach ($label in 'Timeline', 'Criticality') { Format-PlacedField -Label $label -Text $Fields[$label] -Lines $Place[$label] -Width $Width }
    $elsewhere = ''
    if ($null -ne $Progress['Ended'] -and $Progress['Ended']['InRunLog']) { $elsewhere = '; all in run.log' }
    Get-ListLine -Failures $Shown['Failures'] -Warnings $Shown['Warnings'] -Lines $Place['Lists'] -Width $Width -Elsewhere $elsewhere
}

function Get-ListLine {
    # The heading of the Failures and the Warnings, then -Lines lines: the
    # failures, whole where all of them have room, then the warnings, a line
    # each. A list not whole says so in the heading, and -Elsewhere where all of
    # it is. Pure.
    param([string[]]$Failures, [string[]]$Warnings, [int]$Lines, [int]$Width, [string]$Elsewhere = '')
    $entries = @(Format-FrameEntry -Texts $Failures -Width $Width)
    $count = $Failures.Count + $Warnings.Count
    $wholeFailures = @(Format-FrameEntry -Texts $Failures -Width $Width -Whole)
    $moreLines = 0
    if ($wholeFailures.Count + [Math]::Min(1, $Warnings.Count) -le $Lines) {
        $moreLines = $wholeFailures.Count - $entries.Count
        $entries = $wholeFailures
    }
    $entries = @($entries) + @(Format-FrameEntry -Texts $Warnings -Width $Width)
    $heading = 'Failures: {0}   Warnings: {1}' -f (Format-EntryCount $Failures.Count), (Format-EntryCount $Warnings.Count)
    if ($count -gt $Lines - $moreLines) { $heading += '   (the first {0}{1})' -f (Format-DisplayCount ($Lines - $moreLines)), $Elsewhere }
    New-FrameLine -Text $heading -Width $Width
    Get-PlacedLine -Lines $entries -Count $Lines
}

function Format-EntryCount {
    # A list's number of entries: 'none' for 0. Pure.
    param([int]$Count)
    if ($Count -eq 0) { return 'none' }
    return (Format-DisplayCount $Count)
}

function Get-PlacedLine {
    # Exactly -Count lines: the first of -Lines, then empty ones. Pure.
    param([hashtable[]]$Lines, [int]$Count)
    for ($i = 0; $i -lt $Count; $i++) {
        if ($i -lt $Lines.Count) { $Lines[$i] } else { New-FrameLine -Text '' -Width 1 }
    }
}

function Format-PlacedField {
    # A label and its value in exactly -Lines lines, the value cut where it has
    # no room. Pure.
    param([string]$Label, [string]$Text, [int]$Lines, [int]$Width)
    if ($Lines -lt 1) { return }
    $before = $Label.PadRight(11) + ' : '   # as wide as the longest, 'Date window'
    $parts = @($Text)
    if ($Lines -gt 1) { $parts = @(Split-PanelText -Text $Text -Width ($Width - $before.Length) -Indent 0 -BreakAfter ', ') }
    if ($parts.Count -gt $Lines) { $parts[$Lines - 1] += '...' }
    $placed = @(foreach ($part in $parts) {
        New-FrameLine -Text ($before + $part) -Width $Width
        $before = ' ' * $before.Length
    })
    Get-PlacedLine -Lines $placed -Count $Lines
}

function Test-FieldWhole {
    # Whether a field's place shows all of its value. Pure.
    param([string]$Text, [int]$Lines, [int]$Width)
    if ($Lines -lt 1) { return $false }
    if ($Lines -eq 1) { return ($Text.Length + 14 -lt $Width) }
    return (@(Split-PanelText -Text $Text -Width ($Width - 14) -Indent 0 -BreakAfter ', ').Count -le $Lines)
}

function Get-ResultPlaceLine {
    # The run's end, in the lines the result has: where a stopped run stopped and
    # why, the result block, then the run folder and the counts where their own
    # places have not all of them, and what went wrong as the run ended. Where that
    # is too long, a part that Shortens (the files of the processing check) is cut
    # first, then the longest, each saying so; what went wrong as it ended is left
    # out last, counted. Pure.
    param([hashtable]$Ended, [hashtable]$Fields, [hashtable]$Place, [int]$Width)
    $resultWidth = $Width
    $lowerWidth = $Width
    if ($Place['InPanes']) { $resultWidth = $Width - $Place['LeftWidth'] - 3 }
    $room = $Place['Pane']
    if ($Place['Result'] -gt 0) {
        $room = $Place['Result']
        if ($Place['InPanes']) { $lowerWidth = $Place['LeftWidth'] + 1 } else { $room-- }   # its heading
    }
    $parts = @($Ended['Result'])
    foreach ($label in 'Run folder', 'Timeline', 'Criticality') {
        $fieldWidth = $lowerWidth
        $breakAfter = ', '
        if ($label -ceq 'Run folder') { $fieldWidth = $Width; $breakAfter = ' ' }
        if ($Fields[$label] -ne '' -and -not (Test-FieldWhole -Text $Fields[$label] -Lines $Place[$label] -Width $fieldWidth)) {
            $parts += @{ First = $label.PadRight(11) + ' : '; Next = ' ' * 14; Text = $Fields[$label]; BreakAfter = $breakAfter; Last = ''; Word = ''; At = 0; Shortens = $false }
        }
    }
    $groups = [System.Collections.ArrayList]::new()
    $shortens = -1
    $verdict = -1
    for ($i = 0; $i -lt $parts.Count; $i++) {
        $null = $groups.Add(@(Format-ResultPart -Part $parts[$i] -Width $resultWidth))
        if ($parts[$i]['Shortens']) { $shortens = $i }
        if ($parts[$i]['Last'] -ne '') { $verdict = $i }   # the exit code ends it
    }
    $after = @(foreach ($part in $Ended['After']) { Format-ResultPart -Part $part -Width $resultWidth })
    $marker = '...'
    if ($Ended['InRunLog']) { $marker = '... the rest in run.log' }
    # The result comes before what went wrong as the run ended, bar a line that counts it.
    $least = $parts.Count
    if ($verdict -ge 0) { $least += $groups[$verdict].Count - 1 }
    $most = $room - [Math]::Min(1, $after.Count)
    $shown = @(Get-KeptLine -Groups $groups -Room ([Math]::Min($most, [Math]::Max($room - $after.Count, $least))) -Shortens $shortens -Whole $verdict -Marker $marker -Width $resultWidth)
    $shown
    Get-FittingLine -Lines $after -Room ($room - $shown.Count) -Width $resultWidth
}

function Get-KeptLine {
    # The lines of -Groups, each the lines of one text, in -Room lines where they
    # can be: the text at -Shortens (-1: none) is cut first, to three lines, then
    # the longest again and again, to one line each, bar the one at -Whole; a text
    # cut ends in -Marker.
    # Texts more than the room are left out from the end. Pure.
    param([System.Collections.ArrayList]$Groups, [int]$Room, [int]$Shortens = -1, [int]$Whole = -1, [string]$Marker, [int]$Width)
    $kept = @(foreach ($lines in $Groups) { $lines.Count })
    $over = -$Room
    foreach ($count in $kept) { $over += $count }
    while ($over -gt 0 -and $Shortens -ge 0 -and $kept[$Shortens] -gt 3) { $kept[$Shortens]--; $over-- }
    while ($over -gt 0) {
        $longest = -1
        for ($i = 0; $i -lt $kept.Count; $i++) { if ($i -ne $Whole -and $kept[$i] -gt 1 -and ($longest -lt 0 -or $kept[$i] -gt $kept[$longest])) { $longest = $i } }
        if ($longest -lt 0) { break }
        $kept[$longest]--
        $over--
    }
    $shown = @(for ($i = 0; $i -lt $kept.Count; $i++) {
        $lines = $Groups[$i]
        for ($line = 0; $line -lt $kept[$i]; $line++) {
            if ($line -eq $kept[$i] - 1 -and $kept[$i] -lt $lines.Count) { Add-LineEnd -Line $lines[$line] -End $Marker -Width $Width } else { $lines[$line] }
        }
    })
    Get-FirstLine -Lines $shown -Count ([Math]::Min($Room, $shown.Count))
}

function Format-ResultPart {
    # A part of the run's end, a New-EndPart, in lines for a pane of -Width: First
    # before the text, Next before each further line; Last kept together at the
    # end. Pure.
    param([hashtable]$Part, [int]$Width)
    $texts = @(Split-PanelText -Text $Part['Text'] -Width ($Width - [Math]::Max($Part['First'].Length, $Part['Next'].Length)) -Indent 0 -BreakAfter $Part['BreakAfter'])
    if ($Part['Last'] -ne '') {
        $before = $Part['Next']
        if ($texts.Count -eq 1) { $before = $Part['First'] }
        if ($before.Length + $texts[-1].TrimEnd().Length + 1 + $Part['Last'].Length -lt $Width) { $texts[-1] = $texts[-1].TrimEnd() + ' ' + $Part['Last'] } else { $texts += $Part['Last'] }
    }
    $before = $Part['First']
    $word = $Part['Word']
    foreach ($text in $texts) {
        New-FrameLine -Text ($before + $text) -Width $Width -Word $word -At $Part['At']
        $before = $Part['Next']
        $word = ''   # it stands in the first line alone
    }
}

function Add-LineEnd {
    # -Line with -End after it, cut before that where the two have no room. Pure.
    param([hashtable]$Line, [string]$End, [int]$Width)
    $text = $Line['Text'].TrimEnd()
    $room = [Math]::Max(0, $Width - 1 - $End.Length)
    if ($text.Length -gt $room) { $text = $text.Substring(0, $room) }
    return @{ Text = $text + $End; Marks = $Line['Marks'] }
}

function Get-TooSmallLine {
    # What a window too small for the display has: that the run goes on, or that a
    # question waits, or the outcome and how to leave. Pure.
    param([hashtable]$Progress, [int]$Width, [int]$Height)
    $needs = 'needs {0} x {1}' -f $Progress['LeastWidth'], $Progress['LeastHeight']
    $ended = $Progress['Ended']
    if ($null -eq $ended) {
        if ($null -eq $Progress['Question']) { $meanwhile = 'the run goes on' } else { $meanwhile = 'a question waits' }
        return (New-FrameLine -Text ('The window is {0} x {1}; the display {2} ({3}).' -f $Width, $Height, $needs, $meanwhile) -Width $Width)
    }
    $notice = @(foreach ($text in (
                'q or Ctrl+C leaves.',
                ('The run is over: {0} (exit code {1}).' -f $ended['Outcome'], $ended['ExitCode']),
                ('The window is {0} x {1}; the last frame {2}.' -f $Width, $Height, $needs))) {
            foreach ($part in (Split-PanelText -Text $text -Width $Width)) { New-FrameLine -Text $part -Width $Width }
        })
    Get-FirstLine -Lines $notice -Count ([Math]::Min($notice.Count, [Math]::Max(1, $Height - 1)))
}

function Get-HostPaneLine {
    # The examined host's facts, or what is said instead of them, and at the
    # pane's end the days with a logon, in -Room lines: neither's place hangs on
    # what the other holds. Pure.
    param([hashtable]$HostShown, [int]$Width, [int]$Room)
    $daysRoom = 6      # the heading, where the log begins, the accounts and how many more
    $factsRoom = $Room - $daysRoom
    if ($factsRoom -ge 13) { $factsRoom-- }   # a line between the two
    if ($HostShown['Fields'].Count -eq 0) { $facts = @(New-FrameLine -Text ('  ' + $HostShown['Instead']) -Width $Width) }
    else { $facts = @(Get-HostFactLine -Fields $HostShown['Fields'] -Width $Width) }
    Get-PlacedLine -Lines @(Get-FittingLine -Lines $facts -Room $factsRoom -Width $Width) -Count ($Room - $daysRoom)
    Get-PlacedLine -Lines @(Get-FittingLine -Lines @(Get-LogonDayPaneLine -LogonDays $HostShown['LogonDays'] -Width $Width) -Room $daysRoom -Width $Width) -Count $daysRoom
}

function Get-HostFactLine {
    # The host's facts, @{ Label; Value } each, a long one broken. Pure.
    param([object[]]$Fields, [int]$Width)
    $labelWidth = 0
    foreach ($field in $Fields) { $labelWidth = [Math]::Max($labelWidth, $field['Label'].Length) }
    $labelWidth += 4   # two columns before a label, two after
    foreach ($field in $Fields) {
        $before = ('  ' + $field['Label']).PadRight($labelWidth)
        foreach ($part in (Split-PanelText -Text $field['Value'] -Width ($Width - $labelWidth) -Indent 1)) {
            New-FrameLine -Text ($before + $part) -Width $Width
            $before = ' ' * $labelWidth
        }
    }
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

function Join-PaneLine {
    # Two panes side by side in exactly -Count lines, -LeftWidth columns for the
    # left one, a line between them. Pure.
    param([hashtable[]]$Left, [hashtable[]]$Right, [int]$LeftWidth, [int]$Count)
    for ($i = 0; $i -lt $Count; $i++) {
        $line = @{ Text = ''; Marks = @() }
        if ($i -lt $Left.Count) {
            $line['Text'] = $Left[$i]['Text']
            $line['Marks'] = @($Left[$i]['Marks'])
            if ($Left[$i].ContainsKey('Caret')) { $line['Caret'] = $Left[$i]['Caret'] }
        }
        $line['Text'] = $line['Text'].PadRight($LeftWidth) + ' |'
        if ($i -lt $Right.Count -and $Right[$i]['Text'] -ne '') {
            $line['Text'] += ' ' + $Right[$i]['Text']
            foreach ($mark in $Right[$i]['Marks']) { $line['Marks'] += @{ Word = $mark['Word']; At = $LeftWidth + 3 + $mark['At'] } }
        }
        $line
    }
}

function New-PaneRule {
    # A rule over the window's width where two panes begin or end, the headings of
    # those under it in it. Pure.
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '',
        Justification = 'Makes a hashtable in memory; changes nothing outside it.')]
    param([int]$LeftWidth, [int]$Width, [string]$LeftHeading = '', [string]$RightHeading = '')
    $left = ''
    $right = ''
    if ($LeftHeading -ne '') { $left = (New-FrameLine -Text $LeftHeading -Width $LeftWidth)['Text'] + ' ' }
    if ($RightHeading -ne '') { $right = ' ' + $RightHeading + ' ' }
    return (New-FrameLine -Text ($left.PadRight($LeftWidth, '-') + '-+-' + $right.PadRight($Width - $LeftWidth - 4, '-')) -Width $Width)
}

function Format-FrameEntry {
    # A line for each text of the Failures or the Warnings, FAIL or WARN in its
    # colour where it starts with it; -Whole: as many lines as it needs. Pure.
    param([string[]]$Texts, [int]$Width, [switch]$Whole)
    foreach ($text in $Texts) {
        $word = ''
        if ($text -clike 'FAIL: *' -or $text -clike 'WARN: *') { $word = $text.Substring(0, 4) }
        $parts = @('  ' + $text)
        if ($Whole) { $parts = @(Split-PanelText -Text $parts[0] -Width $Width) }
        foreach ($part in $parts) {
            New-FrameLine -Text $part -Width $Width -Word $word -At 2
            $word = ''   # it stands in the first line alone
        }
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

function Get-QuestionLine {
    # A question that waits, in at most -Room lines: its title where no rule has
    # it, its lines, what was wrong with the answer before, and the line typed,
    # which always shows; a long line is broken, and cut only where the room is
    # too little. Pure.
    param([hashtable]$Question, [int]$Width, [int]$Room, [bool]$TitleFirst)
    if ($TitleFirst) {
        New-FrameLine -Text $Question['Title'] -Width $Width
        $Room--
    }
    $groups = [System.Collections.ArrayList]::new()
    foreach ($text in @($Question['Lines']) + @($Question['Invalid'])) {
        if ($null -eq $text) { continue }
        $null = $groups.Add(@(foreach ($part in (Split-PanelText -Text $text -Width $Width)) { New-FrameLine -Text $part -Width $Width }))
    }
    $typed = @(Format-TypedLine -Typed $Question['Typed'] -Caret $Question['Caret'] -Width $Width -MostLines ([Math]::Max(1, [Math]::Min(4, $Room - $groups.Count))))
    Get-KeptLine -Groups $groups -Room ($Room - $typed.Count) -Marker '...' -Width $Width
    $typed
}

function Set-QuestionOver {
    # A one-column frame's -Body with the question over its last lines, so that
    # the line typed keeps its place, and no line of the body moves: over the
    # lists, and in a low window over as many of the lowest rows as it needs. Pure.
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '',
        Justification = 'Makes the lines of a frame in memory; changes nothing outside it.')]
    param([hashtable[]]$Body, [hashtable]$Question, [int]$Width)
    $panel = @(
        New-FrameLine -Text (($Question['Title'] + ' ').PadRight($Width - 1, '-')) -Width $Width
        # The body's first line, the input, stays.
        Get-QuestionLine -Question $Question -Width $Width -Room ($Body.Count - 2) -TitleFirst $false
    )
    Get-FirstLine -Lines $Body -Count ($Body.Count - $panel.Count)
    $panel
}

function Split-PanelText {
    # -Text in parts that fit the window, each but the first -Indent columns in
    # (fewer in a very narrow window): broken after a space, or another
    # -BreakAfter, a longer word (a path) where the window ends; not at the
    # spaces, or the tree's line, that a text begins with. No character is lost,
    # each space of a path included. Pure.
    param([string]$Text, [int]$Width, [int]$Indent = 4, [string]$BreakAfter = ' ')
    $room = [Math]::Max(1, $Width - 1)
    $indentText = ' ' * [Math]::Min($Indent, [Math]::Floor($room / 4))
    while ($Text.Length -gt $room) {
        $at = $Text.LastIndexOf($BreakAfter, $room - 1, [StringComparison]::Ordinal)
        if ($at -ge 0) { $at += $BreakAfter.Length }
        if ($at -le $indentText.Length -or $Text.Substring(0, $at).Trim(' |') -eq '') { $at = $room }
        $Text.Substring(0, $at)
        $Text = $indentText + $Text.Substring($at)
    }
    $Text
}

function Format-TypedLine {
    # What is typed as an answer, '> ' before it, in as many lines as it takes and
    # at most -MostLines, those the caret is in or before it; the caret's line has
    # where the cursor stands. Pure.
    param([string]$Typed, [int]$Caret, [int]$Width, [int]$MostLines = 1)
    $room = $Width - 4   # the '> ', the cursor after the last character, and the column left free
    $count = [Math]::Max(1, [int][Math]::Ceiling($Typed.Length / $room))
    $caretLine = [Math]::Min($count - 1, [int][Math]::Floor($Caret / $room))
    $first = [Math]::Max(0, $caretLine - $MostLines + 1)
    for ($i = $first; $i -lt [Math]::Min($count, $first + $MostLines); $i++) {
        $before = '  '
        if ($i -eq 0) { $before = '> ' }
        $line = New-FrameLine -Text ($before + $Typed.Substring($i * $room, [Math]::Min($room, $Typed.Length - $i * $room))) -Width $Width
        if ($i -eq $caretLine) { $line['Caret'] = 2 + $Caret - $i * $room }
        $line
    }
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
    # How far a running step is, in -Room columns: the row's time so far; where the
    # total is known the share done and a bar, each at a place and of a length that
    # -Room alone decides; then the count, the time left and the step's name, each
    # only where there is room for it whole. The time left is given for bytes
    # alone, whose pace is even enough to tell it by, from the third second on. Pure.
    param([TimeSpan]$Elapsed, [string]$Step, [long]$Done, [long]$Total, [string]$Unit, [int]$Room)
    $text = Format-Elapsed -Elapsed $Elapsed
    if ($Total -le 0) {
        if ($Done -gt 0) { $text += '  ' + (Format-StepCount -Done $Done -Total $Total -Unit $Unit) }
        if ($Step -cne '') { $text += '  ' + $Step }
        return $text
    }
    $text = $text.PadRight(9) + (Format-Share -Done $Done -Total $Total) + '  '
    $barLength = $Room - $text.Length
    if ($barLength -ge 60) { $barLength = 30 } elseif ($barLength -ge 28) { $barLength = 12 }
    $cells = $barLength - 2   # in its brackets
    $filled = [int][Math]::Floor($cells * [Math]::Min(1.0, $Done / $Total))
    $text += '[' + ('#' * $filled) + ('-' * ($cells - $filled)) + ']'
    $beside = @(Format-StepCount -Done $Done -Total $Total -Unit $Unit)
    if ($Unit -ceq 'bytes' -and $Done -gt 0 -and $Done -lt $Total -and $Elapsed.TotalSeconds -ge 3) {
        $beside += '{0} left' -f (Format-Elapsed -Elapsed ([TimeSpan]::FromSeconds($Elapsed.TotalSeconds * ($Total - $Done) / $Done)))
    }
    if ($Step -cne '') { $beside += $Step }
    foreach ($part in $beside) { if ($text.Length + 2 + $part.Length -le $Room) { $text += '  ' + $part } }
    return $text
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
