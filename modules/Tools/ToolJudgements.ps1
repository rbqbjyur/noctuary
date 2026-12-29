# SPDX-License-Identifier: 0BSD
# Copyright (C) 2026 by outis
#
# Functions of noctuary, read by noctuary.ps1; not a script to run.

# Change t-judging: what one tool shows of one file (a tool judgement), how
# the judgements of a file's tools make its one outcome, and what a tool
# process's end and console show. The outcomes themselves, and the judging of
# event logs and hives: Processing.ps1.

# Change t-judging.
# The console lines a file is judged by, of each tool but RECmd
# ($HiveConsoleLines) and EvtxECmd ($EventLogConsoleLines). One row a kind of
# line; a line counts for every row it matches:
#   Tool    - the tool's name, as $ToolTable gives it
#   Shows   - what the line shows, the row's name: once a tool
#   Pattern - the line, matched with regard to case
#   Grade   - what it is to the file: 'none', nothing by itself; 'logged',
#             for run.log alone; 'note', for the Warnings too; 'part', a part
#             read; 'problem', a FAIL
#   Text    - the words for it, however many its lines; $null: its first line
# PECmd's three are graded nothing by themselves: a file it did not read has no
# line in its JSON, and is judged by that; the first gives the reason.
# RecentFileCacheParser's: the knowledge base, 2026.11.0, inferred;
# the line of a file of zeros run.
# SrumECmd's (the knowledge base: its code, 2026.11.0, inferred;
# most of them seen in runs): the lines that 'complete', 'count', 'loss',
# 'number of problems', 'error' and 'export error' show are judged by
# Get-SrumJudgement. That it has no administrator rights is no sign of a failed
# read, nor of a whole one.
$ToolConsoleLines = @(
    @{ Tool = 'PECmd'; Shows = 'a file not read'; Pattern = '^  (?<path>.+) ==> \((?<reason>.*)\)$'; Grade = 'none'; Text = $null }
    @{ Tool = 'PECmd'; Shows = 'found'; Pattern = '^Found (?<found>[0-9,]+) Prefetch files$'; Grade = 'none'; Text = $null }
    @{ Tool = 'PECmd'; Shows = 'processed'; Pattern = '^Processed (?<read>[0-9,]+) out of (?<of>[0-9,]+) files in '; Grade = 'none'; Text = $null }
    @{ Tool = 'RecentFileCacheParser'; Shows = 'a file not read'; Pattern = '^Error processing file (?<path>.+?): (?<reason>[^\\]+)$'; Grade = 'none'; Text = $null }
    foreach ($parserName in @('AppCompatCacheParser', 'AmcacheParser')) {
        foreach ($hiveLine in $ParserHiveLines) {
            @{ Tool = $parserName; Shows = $hiveLine['Shows']; Pattern = $hiveLine['Pattern']; Grade = 'none'; Text = $null }
        }
    }
    # AppCompatCacheParser's others: the knowledge base, 2026.11.0,
    # of runs or read from its code.
    @{ Tool = 'AppCompatCacheParser'; Shows = 'nothing on the hive'; Pattern = '^(AppCompatCache Parser version |Author: |https://|Command line: |Console log: |\*\*\*The following ControlSet00x keys will be exported: )'; Grade = 'none'; Text = $null }
    @{ Tool = 'AppCompatCacheParser'; Shows = 'processing'; Pattern = '^Processing hive '''; Grade = 'none'; Text = $null }
    @{ Tool = 'AppCompatCacheParser'; Shows = 'not an administrator'; Pattern = '^Warning: Administrator privileges not found!$'; Grade = 'none'; Text = $null }
    @{ Tool = 'AppCompatCacheParser'; Shows = 'entries found'; Pattern = '^Found (?<entries>[0-9,]+) cache entries for (?<form>\S+) in ControlSet(?<set>[0-9]+)$'; Grade = 'none'; Text = $null }
    @{ Tool = 'AppCompatCacheParser'; Shows = 'entries from slack'; Pattern = '^Recovered (?<entries>[0-9,]+) entries that are no longer in the cache from its value''s slack in ControlSet(?<set>[0-9]+)$'; Grade = 'none'; Text = $null }
    @{ Tool = 'AppCompatCacheParser'; Shows = 'no caches'; Pattern = '^No caches were found!$'; Grade = 'none'; Text = $null }
    @{ Tool = 'AppCompatCacheParser'; Shows = 'cache not known'; Pattern = '^Unable to determine operating system! '; Grade = 'none'; Text = $null }
    @{ Tool = 'AppCompatCacheParser'; Shows = 'output written'; Pattern = '^Results saved to '''; Grade = 'none'; Text = $null }
    @{ Tool = 'AppCompatCacheParser'; Shows = 'cut hive'; Pattern = '^The hive is truncated: '; Grade = 'problem'; Text = $null }
    @{ Tool = 'AppCompatCacheParser'; Shows = 'entry not parsed'; Pattern = 'Error parsing cache entry'; Grade = 'problem'; Text = $null }
    @{ Tool = 'AppCompatCacheParser'; Shows = 'past the end'; Pattern = 'past the end of the data'; Grade = 'problem'; Text = $null }
    @{ Tool = 'AppCompatCacheParser'; Shows = 'no value'; Pattern = '^''AppCompatCache'' value not found for '; Grade = 'problem'; Text = $null }
    @{ Tool = 'AppCompatCacheParser'; Shows = 'an error'; Pattern = '^There was an error: '; Grade = 'problem'; Text = $null }
    @{ Tool = 'SrumECmd'; Shows = 'complete'; Pattern = '^Processing complete!$'; Grade = 'none'; Text = $null }
    @{ Tool = 'SrumECmd'; Shows = 'count'; Pattern = '^(?<label>[A-Za-z ]+ count): +(?<rows>[0-9,]+)$'; Grade = 'none'; Text = $null }
    @{ Tool = 'SrumECmd'; Shows = 'loss'; Pattern = '^\t?(?<line>(?<table>SruDbIdMapTable|\{[0-9A-F]{8}(-[0-9A-F]{4}){3}-[0-9A-F]{12}\}(LT)?)[: ].*)$'; Grade = 'none'; Text = $null }
    @{ Tool = 'SrumECmd'; Shows = 'number of problems'; Pattern = '^(?<problems>[0-9,]+) problem\(s\) found while reading the database '; Grade = 'none'; Text = $null }
    @{ Tool = 'SrumECmd'; Shows = 'error'; Pattern = '^Error processing file! Message:'; Grade = 'none'; Text = $null }
    @{ Tool = 'SrumECmd'; Shows = 'export error'; Pattern = '^Error exporting ''(?<name>[^'']+)'' data!'; Grade = 'none'; Text = $null }
    @{ Tool = 'SrumECmd'; Shows = 'not in the map'; Pattern = 'are not in SruDbIdMapTable'; Grade = 'logged'; Text = $null }
    @{ Tool = 'SrumECmd'; Shows = 'not replayed'; Pattern = 'could not be replayed'; Grade = 'part'; Text = 'read without its transaction logs' }
    @{ Tool = 'SrumECmd'; Shows = 'id in use'; Pattern = '^Id [0-9,]+ in use from LT table\. Incrementing by [0-9,]+$'; Grade = 'none'; Text = $null }
    @{ Tool = 'SrumECmd'; Shows = 'repaired'; Pattern = 'a copy was repaired with esentutl /p'; Grade = 'part'; Text = 'read from a copy SrumECmd repaired without its logs' }
    @{ Tool = 'SrumECmd'; Shows = 'not an administrator'; Pattern = '^Warning: Administrator privileges not found!$'; Grade = 'none'; Text = $null }
    @{ Tool = 'SrumECmd'; Shows = 'not there'; Pattern = '^File ''.*'' not found\. Exiting$'; Grade = 'none'; Text = $null }
    @{ Tool = 'SrumECmd'; Shows = 'nothing on the database'; Grade = 'none'; Text = $null
        Pattern = '^(SrumECmd version |Author: |https://|Command line: |Console log: |Processing ''.*''\.\.\.$|CSV output will be saved to |Processing completed in )' }
    # AmcacheParser's, 2026.11.0 (the knowledge base, run or
    # inferred from its code; 'is in old format', a hive with the older keys
    # alone, from the consoles of runs). What it says of a device, a driver or
    # a program is for run.log: no file entry is lost by it.
    @{ Tool = 'AmcacheParser'; Shows = 'nothing on the hive'; Pattern = '^(AmcacheParser version |Author: |https://|Command line: |Console log: |Results saved to: |Total parsing time: |Total [A-Za-z ]+ found: [0-9,]+$)| (is in new format \(registry hive, Root\\Inventory\* keys\)|is in old format \(registry hive, Root\\File and Root\\Programs keys\)|also has old format entries \(Root\\File and Root\\Programs keys\), as hives upgraded from Windows 8 can)$'; Grade = 'none'; Text = $null }
    @{ Tool = 'AmcacheParser'; Shows = 'data found'; Pattern = '^Amcache data found: '; Grade = 'none'; Text = $null }
    @{ Tool = 'AmcacheParser'; Shows = 'not an administrator'; Pattern = '^Warning: Administrator privileges not found!$'; Grade = 'none'; Text = $null }
    @{ Tool = 'AmcacheParser'; Shows = 'files counted'; Pattern = '^Found (?<unassociated>[0-9,]+) unassociated file entry and (?<program>[0-9,]+) program file entries \(across '; Grade = 'none'; Text = $null }
    @{ Tool = 'AmcacheParser'; Shows = 'older files counted'; Pattern = '^Found (?<unassociated>[0-9,]+) unassociated file entries and (?<program>[0-9,]+) program file entries \(across '; Grade = 'none'; Text = $null }
    @{ Tool = 'AmcacheParser'; Shows = 'databases begin'; Pattern = '^Processing the Amcache databases in '; Grade = 'none'; Text = $null }
    @{ Tool = 'AmcacheParser'; Shows = 'on the databases'; Pattern = '^\S+: [0-9,]+ rows$| has the new format SQLite databases \(Inventory\*\.db\)$'; Grade = 'none'; Text = $null }
    @{ Tool = 'AmcacheParser'; Shows = 'rest of an error'; Pattern = '^(System\.\S+: |   at |Please send the following text to |Key data: |Row data: )'; Grade = 'none'; Text = $null }
    @{ Tool = 'AmcacheParser'; Shows = 'unknown value name'; Pattern = '^Unknown value name (in InventoryApplication|when processing \S+) at path '; Grade = 'logged'; Text = $null }
    @{ Tool = 'AmcacheParser'; Shows = 'dates left empty'; Pattern = '^Dates that are not valid were left empty: '; Grade = 'logged'; Text = $null }
    @{ Tool = 'AmcacheParser'; Shows = 'other kind not parsed'; Pattern = '^Error parsing (?!FileEntry )\S+ at '; Grade = 'logged'; Text = $null }
    @{ Tool = 'AmcacheParser'; Shows = 'other rows not parsed'; Pattern = '^[0-9,]+ (?!FileEntry )\S+ rows could not be parsed '; Grade = 'logged'; Text = $null }
    @{ Tool = 'AmcacheParser'; Shows = 'no programs'; Pattern = '^Hive does not contain a Root\\InventoryApplication key'; Grade = 'logged'; Text = $null }
    @{ Tool = 'AmcacheParser'; Shows = 'no files'; Pattern = '^Hive does not contain a Root\\InventoryApplicationFile key'; Grade = 'note'; Text = $null }
    @{ Tool = 'AmcacheParser'; Shows = 'file entry not parsed'; Pattern = '^Error parsing FileEntry at '; Grade = 'problem'; Text = $null }
    @{ Tool = 'AmcacheParser'; Shows = 'file rows not parsed'; Pattern = '^[0-9,]+ FileEntry rows could not be parsed '; Grade = 'problem'; Text = $null }
    @{ Tool = 'AmcacheParser'; Shows = 'value not read'; Pattern = '^Error getting ValueData for '; Grade = 'problem'; Text = $null }
    @{ Tool = 'AmcacheParser'; Shows = 'not read'; Pattern = 'could not be read'; Grade = 'problem'; Text = $null }
    @{ Tool = 'AmcacheParser'; Shows = 'damaged'; Pattern = 'is damaged \('; Grade = 'problem'; Text = $null }
    @{ Tool = 'AmcacheParser'; Shows = 'stopped'; Pattern = ' stopped after '; Grade = 'problem'; Text = $null }
    @{ Tool = 'AmcacheParser'; Shows = 'cut hive'; Pattern = '^The hive is truncated: '; Grade = 'problem'; Text = $null }
    @{ Tool = 'AmcacheParser'; Shows = 'an error'; Pattern = 'There was an error'; Grade = 'problem'; Text = $null }
)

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
