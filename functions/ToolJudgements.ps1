# SPDX-License-Identifier: 0BSD
# Copyright (C) 2026 by outis
#
# Functions of noctuary, read by noctuary.ps1; not a script to run.

# Change t-judging: what one tool shows of one file (a tool judgement), how
# the judgements of a file's tools make its one outcome, and what a tool
# process's end and console show. The outcomes themselves, and the judging of
# event logs and hives: Processing.ps1.

function New-ToolJudgement {
    # What one tool shows of one file, or of a dirty hive's two readings
    # together, before anything is found. Pure.
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '',
        Justification = 'Makes a hashtable in memory; changes nothing outside it.')]
    param([string]$Tool)
    return @{
        Tool      = $Tool   # the tool's name, as $ToolTable gives it
        Problems  = New-Object 'System.Collections.Generic.List[string]' # any is a FAIL
        PartsRead = New-Object 'System.Collections.Generic.List[string]' # what the tool read in part, or not at all, where that is a WARN
        FileParts = New-Object 'System.Collections.Generic.List[string]' # the same, where it is the file's own and each of its tools would say it
        Notes     = New-Object 'System.Collections.Generic.List[string]' # for the Warnings and run.log, never graded
        Logged    = New-Object 'System.Collections.Generic.List[string]' # for run.log alone, never graded
        Pass      = $null   # the words a PASS of this tool rests on; $null where it has none
        NotRead   = $false  # whether the file holds nothing the tool could read, which is no fault: a Prefetch file of zeros alone
    }
}

function Add-JudgementText {
    # Adds a judgement's texts to its file's outcome. Each names the tool where
    # more than one is meant to read the file, one the run went on without
    # among them; a part read that is the file's own names none, and is there
    # once.
    param([hashtable]$Outcome, [hashtable]$Judgement)
    foreach ($list in @('Problems', 'PartsRead', 'Notes', 'Logged')) {
        foreach ($found in $Judgement[$list]) {
            $text = $found
            if (@($Outcome.File.Tools).Count -gt 1 -and -not $found.StartsWith($Judgement.Tool, [StringComparison]::Ordinal)) { $text = '{0}: {1}' -f $Judgement.Tool, $found }
            $Outcome[$list].Add($text)
        }
    }
    foreach ($part in $Judgement.FileParts) { if (-not $Outcome.PartsRead.Contains($part)) { $Outcome.PartsRead.Add($part) } }
}

function Add-ToolJudgement {
    # Adds one tool's judgement of a file, its texts with it, to the file's
    # outcome.
    param([hashtable]$Outcome, [hashtable]$Judgement)
    Add-JudgementText -Outcome $Outcome -Judgement $Judgement
    $Outcome.Judgements.Add($Judgement)
    $Outcome.JudgedBy.Add($Judgement.Tool)
}

function Test-FileOfNothing {
    # Whether a tool's judgement says that the file holds nothing it could
    # read (NotRead), whatever else was found of the file. Pure.
    param([hashtable]$Outcome)
    foreach ($judgement in $Outcome['Judgements']) { if ($judgement['NotRead']) { return $true } }
    return $false
}

function Complete-FileOutcome {
    # Ends a file's outcome once every judgement is in: a tool that never
    # judged a file it was to read is a problem, one the run went on without a
    # part read, and the status follows from what is there: 'not read' for one
    # with nothing against it that holds nothing to read (NotRead).
    param([hashtable]$Outcome)
    $file = $Outcome.File
    if ($null -ne $file.ReadPath) {
        foreach ($tool in $file.Tools) {
            if ($Outcome.JudgedBy -notcontains $tool -and $file.ToolsGoneWithout -notcontains $tool) { $Outcome.Problems.Add(('{0} was not run on it' -f $tool)) }
        }
    }
    # A file not needed has its own part read (Add-StagingOutcome).
    if ($file.How -ne 'not needed') {
        foreach ($tool in $file.ToolsGoneWithout) { $Outcome.PartsRead.Add((Get-GoneWithoutText -Tool $tool)) }
    }
    $Outcome.Status = Get-ProcessingStatus -Problems $Outcome.Problems.Count -PartsRead $Outcome.PartsRead.Count
    if ($Outcome.Status -ceq 'PASS' -and (Test-FileOfNothing -Outcome $Outcome)) { $Outcome.Status = 'not read' }
}

function Get-ToolRunProblem {
    # What is wrong with how a tool process ended, a line each. Exit code 0
    # says nothing of what the tool read. EvtxECmd's and RECmd's have their own
    # (Get-EvtxECmdRunProblem, Get-HiveReadingProblem). Pure.
    param([hashtable]$ToolRun)
    if ($ToolRun.Outcome -eq 'not started') { return ('{0} was not started: {1}' -f $ToolRun.Tool, $ToolRun.Error) }
    if ($ToolRun.Outcome -ne 'exited') { '{0} did not end by itself: {1}' -f $ToolRun.Tool, $ToolRun.Outcome }
    if ($null -ne $ToolRun.ExitCode -and $ToolRun.ExitCode -ne 0) { '{0} exited with code {1}' -f $ToolRun.Tool, $ToolRun.ExitCode }
    if ($ToolRun.ConsoleComplete -ne $true) { '{0}''s console was not copied whole' -f $ToolRun.Tool }
}

function Get-ToolConsolePattern {
    # The rows of $ToolConsoleLines for one tool, in the table's order. Pure.
    param([string]$Tool)
    foreach ($row in $ToolConsoleLines) { if ($row['Tool'] -ceq $Tool) { $row } }
}

function ConvertFrom-ToolConsole {
    # What a tool's console lines show, by the rows of $ToolConsoleLines given
    # (-Patterns): @{ Shown; Lines; Groups; NotKnown; Problem }. The first
    # three have a key for each row's Shows: how many lines show it, those
    # lines, and each one's match, a hashtable of the pattern's named groups to
    # their text (a number without its commas) and LineIndex, the line's place
    # in -Lines, from 0. A line counts for every row it matches. NotKnown: the
    # lines no row matches, bar blank ones. Pure.
    param([string[]]$Lines, [object[]]$Patterns)
    $shown = @{}
    $linesOf = @{}
    $groupsOf = @{}
    foreach ($pattern in $Patterns) {
        $shown[$pattern['Shows']] = 0
        $linesOf[$pattern['Shows']] = New-Object 'System.Collections.Generic.List[string]'
        $groupsOf[$pattern['Shows']] = New-Object 'System.Collections.Generic.List[object]'
    }
    $notKnown = New-Object 'System.Collections.Generic.List[string]'
    $lineIndex = -1
    foreach ($line in $Lines) {
        $lineIndex++
        $known = [string]::IsNullOrWhiteSpace($line)
        foreach ($pattern in $Patterns) {
            if ($line -cmatch $pattern['Pattern']) {
                $known = $true
                $match = @{ LineIndex = $lineIndex }
                foreach ($group in $Matches.GetEnumerator()) {
                    if ($group.Key -isnot [string]) { continue }   # by number: the whole match, or a group with no name
                    $match[$group.Key] = $group.Value
                    if ([regex]::IsMatch($group.Value, '^[0-9]{1,3}(,[0-9]{3})+$')) { $match[$group.Key] = $group.Value.Replace(',', '') }
                }
                $shown[$pattern['Shows']]++
                $linesOf[$pattern['Shows']].Add($line)
                $groupsOf[$pattern['Shows']].Add($match)
            }
        }
        if (-not $known) { $notKnown.Add($line) }
    }
    $console = @{ Shown = $shown; Lines = @{}; Groups = @{}; NotKnown = $notKnown.ToArray(); Problem = $null }
    foreach ($shows in $linesOf.Keys) {
        $console.Lines[$shows] = $linesOf[$shows].ToArray()
        $console.Groups[$shows] = $groupsOf[$shows].ToArray()
    }
    return $console
}

function Read-ToolConsole {
    # What a tool process's kept console shows (ConvertFrom-ToolConsole):
    # standard output's lines, then standard error's. Problem says why one of
    # the two could not be read; nothing is thrown.
    param([hashtable]$ToolRun, [object[]]$Patterns)
    $lines = New-Object 'System.Collections.Generic.List[string]'
    $problem = $null
    if ($ToolRun.Outcome -ne 'not started') {
        try {
            # The code page of noctuary's own console, which the tool's hidden
            # one has too unless a user changed the first (Find-ConsolePath).
            foreach ($path in @($ToolRun.StandardOutputPath, $ToolRun.StandardErrorPath)) { $lines.AddRange([System.IO.File]::ReadAllLines($path, [Console]::OutputEncoding)) }
        } catch {
            $problem = '{0}''s console could not be read: {1}' -f $ToolRun.Tool, (Get-ErrorMessage $_.Exception)
        }
    }
    $console = ConvertFrom-ToolConsole -Lines $lines.ToArray() -Patterns $Patterns
    $console.Problem = $problem
    return $console
}

function ConvertTo-QuotedConsoleLine {
    # A console line as a text quotes it: inert, and cut, since the console is
    # not kept. Pure.
    param([string]$Line)
    $quoted = $Line -replace '[\x00-\x1f\x7f-\x9f]', '?'
    if ($quoted.Length -gt 200) { $quoted = $quoted.Substring(0, 200) + '...' }
    return $quoted
}

function Add-ConsoleJudgement {
    # Adds what a tool's console shows (Read-ToolConsole) to its judgement: why
    # it could not be read, the lines no row knows where that is a problem, then
    # each row shown, in the list its Grade names, one text a row however many
    # its lines.
    param([hashtable]$Judgement, [hashtable]$Console, [object[]]$Patterns, [bool]$UnknownIsProblem)
    if ($null -ne $Console.Problem) { $Judgement.Problems.Add($Console.Problem) }
    if ($UnknownIsProblem -and $Console.NotKnown.Count -gt 0) {
        $Judgement.Problems.Add(('console lines noctuary does not know: {0}, the first: {1}' -f
            (Format-Count $Console.NotKnown.Count), (ConvertTo-QuotedConsoleLine -Line $Console.NotKnown[0])))
    }
    $listOfGrade = @{ logged = 'Logged'; note = 'Notes'; part = 'PartsRead'; problem = 'Problems' }
    foreach ($pattern in $Patterns) {
        $lines = $Console.Lines[$pattern['Shows']]
        if ($pattern['Grade'] -ceq 'none' -or $lines.Count -eq 0) { continue }
        $text = $pattern['Text']
        if ($null -eq $text) {
            $text = ConvertTo-QuotedConsoleLine -Line $lines[0].Trim()
            if ($lines.Count -gt 1) { $text += ' (and {0} more)' -f (Format-Count ($lines.Count - 1)) }
        }
        $Judgement[$listOfGrade[$pattern['Grade']]].Add($text)
    }
}
