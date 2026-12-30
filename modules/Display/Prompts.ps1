# SPDX-License-Identifier: 0BSD
# Copyright (C) 2026 by outis
#
# Functions of noctuary, read by noctuary.ps1; not a script to run.

# Change 1-prompts: a prompted run's questions ("Command line and removed
# behaviours", Q4). A Ctrl+C at a question stops the run as one
# during the work does: PowerShell stops the script, and MAIN's finally ends
# it (STOPPED, exit 3).

# Change 1-prompts.
# The choices of a prompted run's two later questions, numbered from 1 in
# this order. A blank answer is 'stop' in both.
#   Answer - what the choice means to the code that asked
#   Text   - the choice as the console shows it
$MissingToolChoices = @(
    @{ Answer = 'folder'; Text = 'Give a folder to look in' }
    @{ Answer = 'stop'; Text = 'Stop the run' }
    @{ Answer = 'continue'; Text = 'Go on without: their files are not read, processing is WARN' }
)
$FreeSpaceChoices = @(
    @{ Answer = 'continue'; Text = 'Go on; a volume that fills up stops the run' }
    @{ Answer = 'stop'; Text = 'Stop the run' }
)

function Read-PromptedRunInput {
    # A prompted run's questions up front: the input, kept in
    # $Run.InputFullPath, and the date window, kept in $Run.DateWindow, each
    # shown as the run took it; QuickEdit is cleared after the last. Refuses
    # a run with nobody to answer.
    param([hashtable]$Run)
    $nobodyBecause = Get-NobodyToAnswerCause -InputRedirected ([Console]::IsInputRedirected) `
        -OutputRedirected ([Console]::IsOutputRedirected) -ProcessArguments ([System.Environment]::GetCommandLineArgs()) -ScriptPath $Run.ScriptPath
    if ($null -ne $nobodyBecause) {
        throw ("{0}-InputPath is needed:`nnobody can be asked for the input, since`n{1}" -f $RefusalPrefix, $nobodyBecause)
    }
    Set-DisplayChoice -Run $Run
    if ($null -eq $Run.LineModeCause) { Start-Display -Run $Run }
    Write-ConsoleSection -Title 'Input'
    $Run.InputFullPath = Read-AcceptedAnswer -Run $Run -Subject 'Input' -Question @(
        'The path of the input, with no default: a collection''s zip, the folder of a'
        '  split zip''s parts, an extracted collection''s folder, or a loose file'
    ) -OneText -Expected @('the path of a file or folder that is there and can be reached') `
        -GetMeaning { param($Text) ConvertFrom-InputAnswer -Text $Text }
    Write-ConsoleField 'Input' $Run.InputFullPath
    if (Test-DisplayShown) { Update-DisplayText -Run $Run }
    Write-ConsoleSection -Title 'Date window'
    $Run.DateWindow = Read-DateWindowAnswer -Run $Run
    $Run.DateWindowAnswered = $true
    if (Test-DisplayShown) { Update-DisplayText -Run $Run }
    Disable-QuickEdit -Run $Run
    Write-ConsoleField 'Date window' (Format-DateWindow -DateWindow $Run.DateWindow)
}

function Get-NobodyToAnswerCause {
    # Why nobody can answer a question, or $null where somebody can. A shell
    # started -NonInteractive shows it on its command line alone. Pure.
    param([bool]$InputRedirected, [bool]$OutputRedirected, [string[]]$ProcessArguments, [string]$ScriptPath)
    if ($InputRedirected) { return 'its input is redirected' }
    if ($OutputRedirected) { return 'its output is redirected' }
    if (Test-ShellStartedWith -ProcessArguments $ProcessArguments -ScriptPath $ScriptPath -SwitchName '-NonInteractive' -ShortestForm '-noni') {
        return 'its shell was started with -NonInteractive'
    }
    return $null
}

function Read-AcceptedAnswer {
    # Asks a question until its answer is accepted, and returns what the
    # answer means. -Question and -Expected: the lines of the question and of
    # what follows "Invalid input: ". -GetMeaning: a script block that is
    # given the text typed and returns @{ Accepted; Value }, Value a text or
    # $null for none. The question goes to the run log once, and every answer
    # under -Subject, as typed and as taken. For the display's panel alone:
    # -PanelTitle; -OneText, the lines of the question are one text, which the
    # panel breaks for its own width; and -Invalid, what was wrong with the
    # answers before, which line mode has printed already.
    param([hashtable]$Run, [string]$Subject, [string[]]$Question, [string[]]$Expected, [scriptblock]$GetMeaning,
        [string]$PanelTitle = $Subject, [switch]$OneText, [string[]]$Invalid = @())
    $panelQuestion = $Question
    if ($OneText) { $panelQuestion = @(foreach ($line in $Question) { $line.Trim() }) -join ' ' }
    Add-RunLogField -Run $Run -Label 'Question' -Value ($Question -join "`n")
    while ($true) {
        $typed = $null
        if (Test-DisplayShown) { $typed = Read-PanelLine -Run $Run -Title $PanelTitle -Question $panelQuestion -Invalid $Invalid }
        # In lines: line mode, or a display that ended while the question waited.
        if ($null -eq $typed) {
            foreach ($line in $Question) { Write-ConsoleLine $line }
            $typed = Read-PromptLine
        }
        $meaning = & $GetMeaning $typed
        if ($meaning.Accepted) {
            if ($null -eq $meaning.Value) { $taken = 'none' } else { $taken = $meaning.Value }
            Add-RunLogField -Run $Run -Label 'Answer' -Value ("{0}: '{1}'`ntaken as: {2}" -f $Subject, $typed, $taken)
            return $meaning.Value
        }
        Add-RunLogField -Run $Run -Label 'Answer' -Value ("{0}: '{1}'`nnot accepted, asked again" -f $Subject, $typed)
        $Invalid = @('Invalid input: ' + ($Expected -join ' '))
        foreach ($line in (('Invalid input: ' + ($Expected -join "`n  ")) -split "`n")) { Write-ConsoleLine $line }
    }
}

function Read-PromptLine {
    # One line typed at "> ". Throws where the console's input has ended. A
    # question left open (a Ctrl+C at it) has its line ended, so that the
    # run's ending starts on one of its own. The terminal's answer to
    # Test-CursorPositionAnswered's query, where it came after the limit, is
    # read here as if typed, and is taken out.
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSAvoidUsingWriteHost', '',
        Justification = 'The console lines are the host''s by design, never the pipeline''s.')]
    param()
    Write-Host '> ' -NoNewline
    $lineEnded = $false
    try {
        $typed = Read-Host
        $lineEnded = $true
    } finally {
        if (-not $lineEnded) { Write-ConsoleLine }
    }
    if ($null -eq $typed) { throw 'a question was not answered: the console''s input has ended' }
    return ($typed -replace $CursorPositionAnswerPattern, '')
}

function ConvertFrom-InputAnswer {
    # What an answer to the input's question means: the input's full path,
    # accepted where something is there. Any refusal of the text is an answer
    # not accepted.
    param([string]$Text)
    try {
        return @{ Accepted = $true; Value = (Resolve-InputPath -Text (Get-UnquotedPath -Text $Text)) }
    } catch {
        return @{ Accepted = $false; Value = $null }
    }
}

function Get-UnquotedPath {
    # A path typed, or pasted by Explorer's "Copy as path", without the pair
    # of double quotes around it, which no path holds; else the text as it
    # is. Pure.
    param([string]$Text)
    if ($Text -match '^\s*"([^"]*)"\s*$') { return $Matches[1] }
    return $Text
}

function Read-DateWindowAnswer {
    # The date window from a prompted run's two answers (New-DateWindow), or
    # $null for none. An end before the start asks for both again.
    param([hashtable]$Run)
    $invalid = @()
    while ($true) {
        $startText = Read-AcceptedAnswer -Run $Run -Subject 'Date window, start' -OneText -Expected $DateWindowBoundForms -Invalid $invalid `
            -Question (@('The first time to keep (default: none):') + @($DateWindowBoundForms | ForEach-Object { '  ' + $_ })) `
            -GetMeaning { param($Text) ConvertFrom-DateWindowBoundAnswer -Text $Text -ParameterName 'StartUtc' }
        if ($null -eq $startText) { $startShown = 'none' } else { $startShown = $startText }
        $endText = Read-AcceptedAnswer -Run $Run -Subject 'Date window, end' -OneText -Expected $DateWindowBoundForms `
            -PanelTitle ('Date window, end (start: {0})' -f $startShown) `
            -Question @('The last time to keep, in the same forms (default: none); a day, minute or', '  second is kept whole') `
            -GetMeaning { param($Text) ConvertFrom-DateWindowBoundAnswer -Text $Text -ParameterName 'EndUtc' }
        try {
            return New-DateWindow -StartText $startText -EndText $endText
        } catch {
            # Each bound was accepted by itself: what is left is their order.
            Add-RunLogField -Run $Run -Label 'Answer' -Value "Date window: its end is before its start`nnot accepted, both asked again"
            $invalid = @('Invalid input: an end that is not before the start; both are asked again')
            Write-ConsoleLine $invalid[0]
        }
    }
}

function ConvertFrom-DateWindowBoundAnswer {
    # What an answer to a date window question means: $null (no bound) for a
    # blank one, else the text, accepted where it is a bound. Pure.
    param([string]$Text, [string]$ParameterName)
    $boundText = $Text.Trim()
    if ($boundText -eq '') { return @{ Accepted = $true; Value = $null } }
    try {
        $null = ConvertFrom-DateWindowBoundText -Text $boundText -ParameterName $ParameterName
        return @{ Accepted = $true; Value = $boundText }
    } catch {
        return @{ Accepted = $false; Value = $null }
    }
}

function Read-Choice {
    # A question answered by a number: returns the Answer of the row of
    # -Choices (@{ Answer; Text }) chosen, -DefaultAnswer for a blank answer.
    param([hashtable]$Run, [string]$Subject, [string[]]$Question, [hashtable[]]$Choices, [string]$DefaultAnswer)
    $numbers = @(1..$Choices.Count)
    $choiceLines = @(foreach ($number in $numbers) {
        $choice = $Choices[$number - 1]
        if ($choice['Answer'] -eq $DefaultAnswer) { $mark = ' (default)' } else { $mark = '' }
        '  {0}. {1}{2}' -f $number, $choice['Text'], $mark
    })
    return (Read-AcceptedAnswer -Run $Run -Subject $Subject -Question ($Question + $choiceLines) `
        -Expected @('enter one of ' + ($numbers -join ' ')) `
        -GetMeaning { param($Text) ConvertFrom-ChoiceAnswer -Text $Text -Choices $Choices -DefaultAnswer $DefaultAnswer })
}

function ConvertFrom-ChoiceAnswer {
    # What an answer to a numbered question means: the Answer of the choice
    # of that number, or -DefaultAnswer for a blank one. Pure.
    param([string]$Text, [hashtable[]]$Choices, [string]$DefaultAnswer)
    $numberText = $Text.Trim()
    if ($numberText -eq '') { return @{ Accepted = $true; Value = $DefaultAnswer } }
    foreach ($number in 1..$Choices.Count) {
        if ($numberText -ceq [string]$number) { return @{ Accepted = $true; Value = $Choices[$number - 1]['Answer'] } }
    }
    return @{ Accepted = $false; Value = $null }
}

function Open-QuestionInRun {
    # What comes before a question asked while the run works: the console as it
    # was found, and the section's opening. On the display what was typed until
    # now is dropped: an Enter pressed while a tool ran would take the default.
    param([hashtable]$Run, [string]$Title)
    Restore-QuickEdit -Run $Run
    if (Test-DisplayShown) {
        (Get-CompiledHelperType -Name 'ConsoleWindow')::DropKeys()
        $script:DisplayShown.KeysTyped.Clear()
    }
    Write-ConsoleSection -Title $Title
}

function Read-MissingToolChoice {
    # A prompted run's question for the tools still missing (ADR 0009): give
    # a folder, stop, or go on without them. Returns @{ Choice = 'folder',
    # 'stop' or 'continue'; Folder = the folder given, else $null }.
    param([hashtable]$Run, [string[]]$MissingNames, [string]$PlaceLookedIn)
    Open-QuestionInRun -Run $Run -Title 'Tools'
    $folder = $null
    do {
        $choice = Read-Choice -Run $Run -Subject 'Missing tools' -Choices $MissingToolChoices -DefaultAnswer 'stop' -Question @(
            'The input needs tools that were not found: {0}' -f ($MissingNames -join ', ')
            '  looked in {0}' -f $PlaceLookedIn
            'What next?')
        if ($choice -eq 'folder') {
            $folder = Read-AcceptedAnswer -Run $Run -Subject 'Tools folder' `
                -Question @('The path of the folder holding the tools (blank: back to the choices)') `
                -Expected @('the path of a folder that is there and can be listed') `
                -GetMeaning { param($Text) ConvertFrom-ToolsFolderAnswer -Text $Text }
        }
    } while ($choice -eq 'folder' -and $null -eq $folder)
    if ($choice -eq 'folder') {
        Write-ConsoleField 'Tools folder' $folder
        Add-DisplayAnswer -Run $Run -Label 'Tools folder' -Value $folder
    }
    if ($choice -eq 'continue') {
        Write-ConsoleField 'Going without' ($MissingNames -join ', ')
        Add-DisplayAnswer -Run $Run -Label 'Going without' -Value ($MissingNames -join ', ')
    }
    Disable-QuickEdit -Run $Run
    return @{ Choice = $choice; Folder = $folder }
}

function ConvertFrom-ToolsFolderAnswer {
    # What an answer to the tools folder's question means: $null for a blank
    # one, else the folder's full path, accepted where it can be listed. Any
    # refusal of the text is an answer not accepted.
    param([string]$Text)
    if ($Text.Trim() -eq '') { return @{ Accepted = $true; Value = $null } }
    try {
        $folder = Resolve-GivenPath -ParameterName 'ToolsFolder' -Text (Get-UnquotedPath -Text $Text)
        $null = [System.IO.Directory]::GetFileSystemEntries($folder)
        return @{ Accepted = $true; Value = $folder }
    } catch {
        return @{ Accepted = $false; Value = $null }
    }
}

function Confirm-LittleFreeSpace {
    # A prompted run's question whether to go on with little free space.
    # -Places: those short of it, rows as Get-FreeSpaceWarning's. Throws
    # where the answer is to stop.
    param([hashtable]$Run, [object[]]$Places)
    Open-QuestionInRun -Run $Run -Title 'Free space'
    $question = @('Less than {0} bytes free for:' -f (Format-Count $FreeSpaceLeastBytes))
    foreach ($place in $Places) {
        $question += '  {0}: {1} bytes' -f $place.Name, (Format-Count $place.FreeBytes)
        $question += '    {0}' -f $place.Path
    }
    $choice = Read-Choice -Run $Run -Subject 'Free space' -Question ($question + 'What next?') -Choices $FreeSpaceChoices -DefaultAnswer 'stop'
    if ($choice -eq 'stop') { throw "stopped at the question whether to go on`nwith little free space" }
    Add-DisplayAnswer -Run $Run -Label 'Free space' -Value 'little, going on'
    Disable-QuickEdit -Run $Run
}
