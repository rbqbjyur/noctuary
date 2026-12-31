# SPDX-License-Identifier: 0BSD
# Copyright (C) 2026 by outis
#
# Functions of noctuary, read by noctuary.ps1; not a script to run.

# The Jump Lists read with JLECmd, one process a folder of lists. It writes one
# JSON file a list, named by the list's own name alone, so two lists of one
# name in one process write over each other with no line of it (run). Each
# profile has folders of its own, none below another's, so each has processes
# and output folders of its own. What is said of JLECmd here is the knowledge
# base's, of 2026.11.0, with its grade.
#
# A list as read (ConvertFrom-JumpListText):
#   SourceFile   - the list's path as JLECmd gives it; $null where it gives none
#   Form         - 'automatic' or 'custom', by the JSON's keys: JLECmd goes by
#                  the file's content, not by its name (inferred); $null where
#                  they tell neither
#   Shortcuts    - what is handed on, one an entry of an automatic list and one
#                  a shortcut of a custom one: its values, flat, a hashtable
#   Problems     - what is not of the form tested, each with its place
#   Errors       - what JLECmd names as wrong in it, each with its place
#   Miscounts    - where JLECmd counts other entries than it wrote out
#   NotWhole     - what shows that an automatic list was not read whole though
#                  JLECmd names nothing wrong in it
#   DataAfterEnd - how many of its shortcuts have data after their end

# The texts that stand for no time: a time field of 0 (inferred), and the time
# of an object ID that holds none (inferred). Never a time, and no fault.
$JumpListNoTimes = @('1601-01-01T00:00:00.0000000Z', '1582-10-15T00:00:00.0000000Z')

function Get-JumpListArgument {
    # The arguments of one JLECmd process: every list in the folder and in the
    # folders below it (inferred), as JSON; -q: no list's content on the
    # console; --co false: no console log file (ADR 0009). Never --withDir: with
    # it one list ended the export of all after it (run). Pure.
    param([string]$Folder, [string]$OutputFolder)
    @('-d', $Folder, '--json', $OutputFolder, '-q', '--co', 'false')
}

function New-JumpListReader {
    # What ConvertFrom-JumpListText reads each list with, one for a run: the
    # parser, and by the name of each object of the JSON its keys as tested,
    # from JLECmd's rows of $ToolOutputKeys.
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '',
        Justification = 'Makes a hashtable in memory; changes nothing outside it.')]
    param()
    $forms = @{}
    foreach ($row in (Get-ToolOutputForm -Tool 'JLECmd' -Keys $ToolOutputKeys).Values) {
        $objectName, $key = $row['Key'].Split('.')
        if (-not $forms.ContainsKey($objectName)) {
            $forms[$objectName] = @{
                TypeByKey   = [System.Collections.Generic.Dictionary[string, string]]::new([System.StringComparer]::Ordinal)
                AlwaysThere = [System.Collections.Generic.List[string]]::new()
            }
        }
        $forms[$objectName].TypeByKey[$key] = $row['Type']
        if ($row['Always']) { $forms[$objectName].AlwaysThere.Add($key) }
    }
    $serializer = New-PayloadSerializer
    $serializer.MaxJsonLength = [int]::MaxValue
    return @{ Serializer = $serializer; Forms = $forms }
}

function Test-JumpListValue {
    # Whether a value of JLECmd's JSON is of a type of $ToolOutputKeys. Pure.
    param($Value, [string]$Type)
    if ($Type -ceq 'text') { return ($Value -is [string]) }
    if ($Type -ceq 'number') { return ($Value -is [int] -or $Value -is [long]) }
    if ($Type -ceq 'fraction') { return ($Value -is [int] -or $Value -is [long] -or $Value -is [decimal] -or $Value -is [double]) }
    if ($Type -ceq 'true-or-false') { return ($Value -is [bool]) }
    if ($Type -ceq 'time') { return ($Value -is [string] -and $Value.Length -gt 0 -and $null -eq (Get-ToolTime -Text $Value -Form 'json' -NoTime $JumpListNoTimes).Problem) }
    if ($Type -ceq 'object') { return ($Value -is [System.Collections.Generic.Dictionary[string, object]]) }
    if ($Type -ceq 'list') { return ($Value -is [System.Collections.IList]) }
    if ($Type -ceq 'list-of-text') {
        if ($Value -isnot [System.Collections.IList]) { return $false }
        foreach ($item in $Value) { if ($item -isnot [string]) { return $false } }
        return $true
    }
    throw ('$ToolOutputKeys names a type it does not define: ''{0}''' -f $Type)
}

function Get-JumpListFormProblem {
    # Why an object of JLECmd's JSON is not of the form tested, the first
    # reason; nothing where it is. It names a key, never a value: a value is
    # evidence. Pure.
    param($Value, [string]$ObjectName, [hashtable]$Reader)
    if (-not (Test-JumpListValue -Value $Value -Type 'object')) { return ('{0} is not an object' -f $ObjectName) }
    $form = $Reader.Forms[$ObjectName]
    foreach ($pair in $Value.GetEnumerator()) {
        if (-not $form.TypeByKey.ContainsKey($pair.Key)) { return ('{0} has a key of no tested form: ''{1}''' -f $ObjectName, $pair.Key) }
        $type = $form.TypeByKey[$pair.Key]
        if ($type -ceq 'text' -and $pair.Value -is [string]) { continue }   # most of them: no call for each
        if (-not (Test-JumpListValue -Value $pair.Value -Type $type)) { return ('the key {0} of {1} is not {2}' -f $pair.Key, $ObjectName, $type) }
    }
    foreach ($key in $form.AlwaysThere) {
        if (-not $Value.ContainsKey($key)) { return ('the key {0} of {1} is missing' -f $key, $ObjectName) }
    }
}

function Add-JumpListValue {
    # Adds the values of an object's -Keys to -Values, each under its own name.
    # One the object leaves out is left out, and so is a time that is none:
    # an entry with no TargetCreationDate is one that holds no created time.
    param([hashtable]$Values, $From, [string]$ObjectName, [string[]]$Keys, [hashtable]$Reader)
    foreach ($key in $Keys) {
        if (-not $From.ContainsKey($key)) { continue }
        if ($Reader.Forms[$ObjectName].TypeByKey[$key] -ceq 'time' -and [Array]::IndexOf($JumpListNoTimes, $From[$key]) -ge 0) { continue }
        $Values[$key] = $From[$key]
    }
}

function Add-JumpListShortcut {
    # Adds to -Values what is handed on of one shortcut, and gives why it is
    # not of the form tested, if it is not. TargetIDAbsolutePath is made here,
    # the parts of its item list joined by '\', as JLECmd's CSV has it (the
    # same in each of 501 shortcuts of ten runs). The item list's other keys
    # differ by the kind of item, and so do the extra blocks' by the kind of
    # block: neither is read or judged, bar two blocks. Those are told by their
    # keys: the kind itself (KindInJson) is not read.
    param([hashtable]$Values, $Shortcut, [hashtable]$Reader)
    $problem = Get-JumpListFormProblem -Value $Shortcut -ObjectName 'Shortcut' -Reader $Reader
    if ($null -ne $problem) { return $problem }
    Add-JumpListValue -Values $Values -From $Shortcut -ObjectName 'Shortcut' -Reader $Reader `
        -Keys 'Name', 'Arguments', 'LocalPath', 'CommonPath', 'RelativePath', 'WorkingDirectory', 'IconLocation'
    $keysOfPart = [ordered]@{
        Header           = 'FileAttributes', 'TargetCreationDate', 'TargetModificationDate', 'TargetLastAccessedDate', 'FileSize'
        VolumeInfo       = 'DriveType', 'VolumeSerialNumber', 'VolumeLabel'
        NetworkShareInfo = 'NetworkShareName', 'DeviceName', 'NetworkProviderType'
    }
    foreach ($partName in $keysOfPart.Keys) {
        if (-not $Shortcut.ContainsKey($partName)) { continue }
        $problem = Get-JumpListFormProblem -Value $Shortcut[$partName] -ObjectName $partName -Reader $Reader
        if ($null -ne $problem) { return $problem }
        Add-JumpListValue -Values $Values -From $Shortcut[$partName] -ObjectName $partName -Keys $keysOfPart[$partName] -Reader $Reader
    }
    $parts = New-Object 'System.Collections.Generic.List[string]'
    foreach ($item in $Shortcut['TargetIDs']) {
        if (-not (Test-JumpListValue -Value $item -Type 'object')) { return 'an item of TargetIDs is not an object' }
        if (-not $item.ContainsKey('Value') -or $item['Value'] -isnot [string]) { return 'the key Value of an item of TargetIDs is missing or not text' }
        $parts.Add($item['Value'])
    }
    if ($parts.Count -gt 0) { $Values['TargetIDAbsolutePath'] = $parts -join '\' }
    foreach ($block in $Shortcut['ExtraBlocks']) {
        if (-not (Test-JumpListValue -Value $block -Type 'object')) { return 'an item of ExtraBlocks is not an object' }
        $blockName = $null
        if ($block.ContainsKey('MachineId')) { $blockName = 'TrackerBlock'; $keys = 'MachineId' }
        elseif ($block.ContainsKey('EnvironmentVariablesUnicode')) { $blockName = 'EnvironmentBlock'; $keys = 'EnvironmentVariablesUnicode' }
        if ($null -eq $blockName) { continue }
        $problem = Get-JumpListFormProblem -Value $block -ObjectName $blockName -Reader $Reader
        if ($null -ne $problem) { return $problem }
        Add-JumpListValue -Values $Values -From $block -ObjectName $blockName -Keys $keys -Reader $Reader
    }
}

function Add-JumpListError {
    # Adds what JLECmd names as wrong in a part of a list (-Found, a
    # ParseErrors) to the list's errors. Data after a shortcut's end is counted
    # alone in an automatic list: 21 of 417 shortcuts of lists not known to be
    # damaged have some, 1 of them zeros alone. None of 154 in custom lists has
    # any, so there it is an error (inferred).
    param([hashtable]$List, [string]$Place, $Found)
    foreach ($text in $Found) {
        if ($List.Form -ceq 'automatic' -and $text -cmatch '^[0-9,]+ bytes of data follow the ExtraData terminal block \(offset [0-9,]+\)$') { $List.DataAfterEnd++; continue }
        $List.Errors.Add(('{0}: {1}' -f $Place, (ConvertTo-QuotedConsoleLine -Line $text)))
    }
}

function Add-JumpListEntry {
    # Adds one shortcut, with the values of the entry or the category it is in
    # (-Values) and its place in the JSON, to the list's entries, or why it is
    # not of the form tested to its problems.
    param([hashtable]$List, [string]$Place, [hashtable]$Values, $Shortcut, [hashtable]$Reader)
    $Values['PlaceInJson'] = $Place
    $problem = Add-JumpListShortcut -Values $Values -Shortcut $Shortcut -Reader $Reader
    if ($null -ne $problem) { $List.Problems.Add(('{0}: {1}' -f $Place, $problem)); return }
    Add-JumpListError -List $List -Place $Place -Found $Shortcut['ParseErrors']
    $List.Shortcuts.Add($Values)
}

function Add-JumpListDirectory {
    # Judges the Directory of an automatic list, an item for each stream of its
    # file, and adds what it shows to the list. Each entry has a numbered
    # stream, its name in hexadecimal digits; the others are 'Root Entry',
    # 'DestList' and 'DestListPropertyStore'. In damaged lists JLECmd can lose
    # entries with no word of it, and then the two numbers can differ; in each
    # of 130 lists not known to be damaged they are the same (inferred).
    param([hashtable]$List, $Directory, [int]$EntryCount)
    $numbered = 0
    $index = -1
    foreach ($item in $Directory) {
        $index++
        $place = 'Directory[{0}]' -f $index
        if (-not (Test-JumpListValue -Value $item -Type 'object') -or -not (Test-JumpListValue -Value $item['DirectoryName'] -Type 'text') -or
            -not (Test-JumpListValue -Value $item['ParseErrors'] -Type 'list-of-text')) {
            $List.Problems.Add(('{0}: its DirectoryName or its ParseErrors is missing or of another type' -f $place))
            continue
        }
        Add-JumpListError -List $List -Place $place -Found $item['ParseErrors']
        if ($item['DirectoryName'] -cmatch '^[0-9A-Fa-f]+$') { $numbered++ }
    }
    if ($numbered -ne $EntryCount) { $List.NotWhole.Add(('numbered streams: {0}, entries: {1}' -f (Format-Count $numbered), (Format-Count $EntryCount))) }
}

function ConvertFrom-JumpListText {
    # The text of one JSON file JLECmd wrote as a list as read (this file's
    # head). An entry not of the form tested gives no values, and the others
    # still do. Pure.
    param([string]$Text, [hashtable]$Reader)
    $list = @{
        SourceFile = $null; Form = $null; DataAfterEnd = 0
        Shortcuts  = New-Object 'System.Collections.Generic.List[object]'
        Problems   = New-Object 'System.Collections.Generic.List[string]'
        Errors     = New-Object 'System.Collections.Generic.List[string]'
        Miscounts  = New-Object 'System.Collections.Generic.List[string]'
        NotWhole   = New-Object 'System.Collections.Generic.List[string]'
    }
    # JLECmd names the kind of an item or a block in __type. The parser takes a
    # member of that name for an order to make a .NET type, and throws (run), so
    # it is given another. No value can hold what is replaced: in one, a
    # quotation mark has a backslash before it.
    try { $parsed = $Reader.Serializer.DeserializeObject($Text.Replace('"__type":', '"KindInJson":')) } catch { $list.Problems.Add('not JSON'); return $list }
    if (-not (Test-JumpListValue -Value $parsed -Type 'object')) { $list.Problems.Add('not a JSON object'); return $list }
    if ($parsed.ContainsKey('SourceFile') -and $parsed['SourceFile'] -is [string]) { $list.SourceFile = $parsed['SourceFile'] }
    if ($parsed.ContainsKey('DestListEntries')) { $list.Form = 'automatic'; $listName = 'AutomaticList' }
    elseif ($parsed.ContainsKey('Entries')) { $list.Form = 'custom'; $listName = 'CustomList' }
    else { $list.Problems.Add('it has the entries of neither form of list'); return $list }
    $problem = Get-JumpListFormProblem -Value $parsed -ObjectName $listName -Reader $Reader
    if ($null -eq $problem) { $problem = Get-JumpListFormProblem -Value $parsed['AppId'] -ObjectName 'AppId' -Reader $Reader }
    if ($null -ne $problem) { $list.Problems.Add($problem); return $list }
    Add-JumpListError -List $list -Place 'the list' -Found $parsed['ParseErrors']
    $ofList = @{ ListForm = $list.Form; AppId = $parsed['AppId']['AppId']; AppIdDescription = $parsed['AppId']['Description'] }

    if ($list.Form -ceq 'automatic') {
        $ofList['DestListVersion'] = $parsed['DestListVersion']
        $index = -1
        foreach ($entry in $parsed['DestListEntries']) {
            $index++
            $place = 'DestListEntries[{0}]' -f $index
            $problem = Get-JumpListFormProblem -Value $entry -ObjectName 'DestListEntry' -Reader $Reader
            if ($null -ne $problem) { $list.Problems.Add(('{0}: {1}' -f $place, $problem)); continue }
            # Zeros written over a part of the list leave NULs in a path (run);
            # none of 413 entries of ten collections has one.
            if ($entry['Path'].Length -eq 0) { $list.NotWhole.Add(('{0} has no path' -f $place)) }
            elseif ($entry['Path'].IndexOf([char]0) -ge 0) { $list.NotWhole.Add(('{0} has zeros in its path' -f $place)) }
            $values = $ofList.Clone()
            Add-JumpListValue -Values $values -From $entry -ObjectName 'DestListEntry' -Reader $Reader `
                -Keys 'Path', 'LastModified', 'CreatedOn', 'InteractionCount', 'EntryNumber', 'MRUPosition', 'Pinned', 'Hostname', 'MacAddress',
                    'VolumeDroid', 'VolumeBirthDroid', 'FileDroid', 'FileBirthDroid'
            Add-JumpListEntry -List $list -Place $place -Values $values -Shortcut $entry['Lnk'] -Reader $Reader
        }
        $written = $index + 1
        if ($parsed['DestListCount'] -ne $written) { $list.Miscounts.Add(('entries it counts: {0}, written out: {1}' -f (Format-Count $parsed['DestListCount']), (Format-Count $written))) }
        Add-JumpListDirectory -List $list -Directory $parsed['Directory'] -EntryCount $written
        return $list
    }
    # NumberOfCategories is not compared with the categories written out: in 9
    # of the 28 custom lists of ten runs, none with an error, one is not.
    $categoryIndex = -1
    foreach ($category in $parsed['Entries']) {
        $categoryIndex++
        $categoryPlace = 'Entries[{0}]' -f $categoryIndex
        $problem = Get-JumpListFormProblem -Value $category -ObjectName 'Category' -Reader $Reader
        if ($null -ne $problem) { $list.Problems.Add(('{0}: {1}' -f $categoryPlace, $problem)); continue }
        Add-JumpListError -List $list -Place $categoryPlace -Found $category['ParseErrors']
        $index = -1
        foreach ($shortcut in $category['LnkFiles']) {
            $index++
            $values = $ofList.Clone()
            $values['CategoryName'] = $category['Name']
            $values['CategoryType'] = $category['CategoryType']
            $values['KnownCategoryId'] = $category['KnownCategoryId']
            Add-JumpListEntry -List $list -Place ('{0}.LnkFiles[{1}]' -f $categoryPlace, $index) -Values $values -Shortcut $shortcut -Reader $Reader
        }
        $written = $index + 1
        if ($category['NumberOfEntries'] -ne $written) {
            $list.Miscounts.Add(('entries it counts in {0}: {1}, written out: {2}' -f $categoryPlace, (Format-Count $category['NumberOfEntries']), (Format-Count $written)))
        }
    }
    return $list
}

function Read-JumpListOutput {
    # The JSON files one JLECmd process wrote into its folder, in the order of
    # their names: @{ OutputFile; List }, the file from the run folder and the
    # list as read. One that cannot be read is a list whose one problem says
    # why; nothing is thrown for it.
    param([string]$RunFolder, [string]$Folder, [hashtable]$Reader)
    $names = [string[]]@([System.IO.Directory]::GetFiles((ConvertTo-ExtendedLengthPath $Folder), '*.json') | ForEach-Object { [System.IO.Path]::GetFileName($_) })
    [Array]::Sort($names, [System.StringComparer]::Ordinal)
    foreach ($name in $names) {
        $path = [System.IO.Path]::Combine($Folder, $name)
        try {
            $list = ConvertFrom-JumpListText -Text ([System.IO.File]::ReadAllText((ConvertTo-ExtendedLengthPath $path), [System.Text.Encoding]::UTF8)) -Reader $Reader
        } catch {
            $list = ConvertFrom-JumpListText -Text '' -Reader $Reader
            $list.Problems.Clear()
            $list.Problems.Add(('not read: {0}' -f (Get-ErrorMessage $_.Exception)))
        }
        @{ OutputFile = (Get-PathInRunFolder -RunFolder $RunFolder -Path $path); List = $list }
    }
}

function Get-JumpListRunProblem {
    # What is wrong with one JLECmd process and can be put to no one list, a
    # line each: how it ended, a console line of no row or of an error, and
    # counts that do not agree. Each list it finds has one line that says what
    # became of it, and the closing line counts those not opened as not
    # processed (run). Pure.
    param([hashtable]$ToolRun, [hashtable]$Console)
    $process = New-ToolJudgement -Tool 'JLECmd'
    foreach ($problem in @(Get-ToolRunProblem -ToolRun $ToolRun)) { $process.Problems.Add($problem) }
    if ($ToolRun.Outcome -ne 'not started') {
        Add-ConsoleJudgement -Judgement $process -Console $Console -Patterns @(Get-ToolConsolePattern -Tool 'JLECmd') -UnknownIsProblem $true
        if ($null -eq $Console.Problem) {
            $found = @($Console.Groups['found'])
            $closing = @($Console.Groups['processed'])
            if ($found.Count -ne 1 -or $closing.Count -ne 1) {
                $process.Problems.Add('its console does not say once how many lists it found and how many it processed')
            } else {
                $notOpened = $Console.Shown['a list not read']
                $named = $Console.Shown['a list processed'] + $Console.Shown['an empty custom list'] + $notOpened
                $foundCount = [long]$found[0]['found']
                if ($named -ne $foundCount -or [long]$closing[0]['of'] -ne $foundCount -or [long]$closing[0]['read'] -ne $foundCount - $notOpened) {
                    $process.Problems.Add(('lists it says it found: {0}, processed: {1} of {2}; lists its console names: {3}, of them not opened: {4}' -f
                        (Format-Count $foundCount), (Format-Count ([long]$closing[0]['read'])), (Format-Count ([long]$closing[0]['of'])), (Format-Count $named), (Format-Count $notOpened)))
                }
            }
        }
    }
    foreach ($problem in $process.Problems) { Add-ToolName -Tool 'JLECmd' -Problem $problem }
}

function Get-JumpListProblem {
    # What is wrong with one list by its JSON (ConvertFrom-JumpListText) and,
    # for an automatic one, its file's size, a line for each kind of thing. An
    # automatic list is a compound file, whose size is a multiple of 512 in each
    # of 130 not known to be damaged (inferred). What shows a list not read
    # whole tells no reason: it can be damaged, or of a form not met. Pure.
    param([hashtable]$List, [long]$Length)
    $notWhole = @()
    if ($List.Form -ceq 'automatic' -and $Length % 512 -ne 0) { $notWhole += 'its size, {0} bytes, is no multiple of 512' -f (Format-Count $Length) }
    $notWhole += $List.NotWhole
    foreach ($kind in @(
        @{ Found = $List.Problems; Text = 'its output is not of the form tested: {0}' }
        @{ Found = $List.Errors; Text = 'JLECmd reports: {0}' }
        @{ Found = $List.Miscounts; Text = 'JLECmd did not write out what it counts: {0}' }
        @{ Found = $notWhole; Text = 'JLECmd reports no error in it, but it is not shown to be read whole: {0}' }
    )) {
        if ($kind.Found.Count -eq 0) { continue }
        $problem = $kind.Text -f $kind.Found[0]
        if ($kind.Found.Count -gt 1) { $problem += '; and {0} more' -f (Format-Count ($kind.Found.Count - 1)) }
        $problem
    }
}

function Get-JumpListJudgement {
    # Each list's judgement from what one JLECmd process wrote: @{ Judgements;
    # RunProblems }, Judgements @{ File; Judgement } in the order of -Files,
    # RunProblems what can be put to no one list: with any, no list of the
    # process has a Pass, and one with no problem of its own says so.
    #   -Files     - records with a ReadPath; a JSON is a list's where its
    #                SourceFile is that very path, \\?\ or not
    #   -Outputs   - what Read-JumpListOutput gives
    #   -Console   - what Read-ToolConsole gives
    #   -NotChosen - the paths of the files of the input that the run did not
    #                choose and JLECmd read all the same: passed over
    # Exit code 0 also stands for a list refused or cut (run). Pure.
    param([object[]]$Files, [object[]]$Outputs, [hashtable]$Console, [hashtable]$ToolRun, [string[]]$NotChosen = @())
    $runProblems = New-Object 'System.Collections.Generic.List[string]'
    foreach ($problem in (Get-JumpListRunProblem -ToolRun $ToolRun -Console $Console)) { $runProblems.Add($problem) }
    $listsByPath = New-Object 'System.Collections.Generic.Dictionary[string,object]' -ArgumentList ([System.StringComparer]::Ordinal)
    foreach ($file in $Files) { $listsByPath[(ConvertTo-ExtendedLengthPath $file.ReadPath)] = New-Object 'System.Collections.Generic.List[object]' }
    foreach ($output in $Outputs) {
        $path = $output.List.SourceFile
        if ($null -ne $path) {
            $path = ConvertTo-ExtendedLengthPath $path
            if ($listsByPath.ContainsKey($path)) { $listsByPath[$path].Add($output.List); continue }
            if ([Array]::IndexOf($NotChosen, $path) -ge 0) { continue }
        }
        $problem = 'JLECmd: {0} names no file it was given' -f $output.OutputFile
        if ($output.List.Problems.Count -gt 0) { $problem += ': {0}' -f $output.List.Problems[0] }
        $runProblems.Add($problem)
    }
    $pathOf = Get-ConsolePathMap -Console $Console -Shows @('an empty custom list', 'a list not read') -Paths (@($Files | ForEach-Object { $_.ReadPath }) + $NotChosen)
    $emptyPaths = New-Object 'System.Collections.Generic.HashSet[string]' -ArgumentList ([System.StringComparer]::Ordinal)
    foreach ($named in $Console.Groups['an empty custom list']) { $null = $emptyPaths.Add((ConvertTo-ExtendedLengthPath $pathOf[$named['path']])) }
    $reasonByPath = New-Object 'System.Collections.Generic.Dictionary[string,string]' -ArgumentList ([System.StringComparer]::Ordinal)
    foreach ($named in $Console.Groups['a list not read']) { $reasonByPath[(ConvertTo-ExtendedLengthPath $pathOf[$named['path']])] = $named['reason'] }

    $judgements = @(foreach ($file in $Files) {
        $judgement = New-ToolJudgement -Tool 'JLECmd'
        @{ File = $file; Judgement = $judgement }
        if ($ToolRun.Outcome -eq 'not started') { $judgement.Problems.Add($runProblems[0]); continue }
        $path = ConvertTo-ExtendedLengthPath $file.ReadPath
        $ofFile = $listsByPath[$path]
        $pass = 'JLECmd reported no error in it, and each entry it counts is written out'
        if ($ofFile.Count -gt 1) {
            $judgement.Problems.Add(('JLECmd wrote {0} files for it' -f (Format-Count $ofFile.Count)))
        } elseif ($ofFile.Count -eq 1) {
            foreach ($problem in (Get-JumpListProblem -List $ofFile[0] -Length $file.Length)) { $judgement.Problems.Add($problem) }
            if ($ofFile[0].DataAfterEnd -gt 0) { $judgement.Logged.Add(('shortcuts in it with data after their end, not read: {0}' -f (Format-Count $ofFile[0].DataAfterEnd))) }
        } elseif (-not $emptyPaths.Contains($path)) {
            $problem = 'JLECmd wrote nothing for it'
            if ($reasonByPath.ContainsKey($path)) {
                $problem += ': ' + (ConvertTo-QuotedConsoleLine -Line $reasonByPath[$path])
            } elseif (@($Files | Where-Object { $_.ReadPath.EndsWith($path.Substring($path.LastIndexOf('\')), [StringComparison]::OrdinalIgnoreCase) }).Count -gt 1) {
                $problem += ': another list of its name lies in a folder below or above it, and JLECmd keeps the output of one of them'
            }
            $judgement.Problems.Add($problem)
        } elseif ($file.Length -ne 24) {
            # JLECmd says the same of any file of 1 to 24 bytes (inferred). The
            # 40 of ten collections it said it of had 24 each (inferred).
            $judgement.Problems.Add(('JLECmd takes it for an empty custom list, which has 24 bytes: it has {0}' -f (Format-Count $file.Length)))
        } else {
            $pass = 'it is an empty custom list, which holds no entry'
        }
        if ($judgement.Problems.Count -gt 0) { continue }
        if ($runProblems.Count -gt 0) { $judgement.Problems.Add('the JLECmd process that read it has a problem of its own') } else { $judgement.Pass = $pass }
    })
    if ($ToolRun.Outcome -eq 'not started') { $runProblems.Clear() }
    return @{ Judgements = $judgements; RunProblems = $runProblems.ToArray() }
}

function New-JumpListRecord {
    # One entry of a list as a record. Its own time is LastModified, the last
    # use of the item in that list, UTC (inferred); a shortcut of a custom list
    # has none. JLECmd's JSON is one line (run), so the line is 1, and the
    # entry's place in it is PlaceInJson.
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '',
        Justification = 'Makes an object in memory; changes nothing outside it.')]
    param([hashtable]$File, [string]$OutputFile, [hashtable]$Values, [hashtable]$DateWindow)
    $record = New-ToolRecord -Tool 'JLECmd' -File $File -OutputFile $OutputFile -Line 1 -Values $Values -TimeKey 'LastModified'
    Set-RecordWindowPlacement -Record $record -DateWindow $DateWindow
    return $record
}

function Format-JumpListOutput {
    # The run log's lines on one JLECmd process's output: its folder, the JSON
    # files in it and the entries they gave, the lists it calls empty, and the
    # files not chosen that it read too (-NotChosen, their paths in the input).
    # Pure.
    param([string]$OutputFolder, [int]$FileCount, [object[]]$Outputs, [hashtable]$Console, [string[]]$NotChosen = @())
    '{0}: {1} JSON files, of {2} Jump Lists' -f $OutputFolder, (Format-Count $Outputs.Count), (Format-Count $FileCount)
    $entryCount = 0
    foreach ($output in $Outputs) { $entryCount += $output.List.Shortcuts.Count }
    'entries: {0}' -f (Format-Count $entryCount)
    'empty custom lists: {0}' -f (Format-Count $Console.Shown['an empty custom list'])
    if ($NotChosen.Count -gt 0) {
        'left out, files JLECmd read in the folder or below it, not chosen to be read: {0}' -f (Format-Count $NotChosen.Count)
        $NotChosen
    }
}

function Invoke-JumpListReading {
    # The step 'reading the Jump Lists': JLECmd over each folder that holds
    # Jump Lists to read, one process after another, each with an output folder
    # of its own; every entry of a list goes into $Run.ToolRecords['JLECmd'],
    # whatever its time and whether or not its list passes, and each list is
    # judged. A process that fails is judged with its lists, and the next still
    # runs. JLECmd reads the folders below too: where one holds a list of the
    # same name, one of the two has no output of its own and fails.
    param([hashtable]$Run)
    if (-not $Run.Tools.ContainsKey('JLECmd')) { return }
    $files = @($Run.FilesToRead | Where-Object { $_.Role -ceq 'Jump List' -and $null -ne $_.ReadPath })
    if ($files.Count -eq 0) { return }
    Initialize-ParserFolder -Run $Run -ToolName 'JLECmd'
    $batches = @(Split-FileByFolder -Files $files)
    Write-RunLogField 'Jump Lists' ('files: {0}, JLECmd processes: {1}' -f (Format-Count $files.Count), (Format-Count $batches.Count))
    $reader = New-JumpListReader
    $patterns = @(Get-ToolConsolePattern -Tool 'JLECmd')
    $records = New-Object 'System.Collections.Generic.List[object]'
    $notChosen = $null   # looked for once a JSON names no file given
    $number = 0
    foreach ($batch in $batches) {
        $number++
        $name = '{0}-JumpLists' -f $number
        $outputFolder = '{0}\native\JLECmd\{1}' -f $Run.Folder, $name
        $null = [System.IO.Directory]::CreateDirectory((ConvertTo-ExtendedLengthPath $outputFolder))
        $consolePath = '{0}\JLECmd-console\{1}' -f $Run.WorkingFolder, $name
        $toolRun = Invoke-ToolProcess -Run $Run -ToolName 'JLECmd' -ProgramPath $Run.Tools['JLECmd'].Path `
            -Arguments (Get-JumpListArgument -Folder (ConvertTo-ExtendedLengthPath $batch.Folder) -OutputFolder $outputFolder) -WorkingFolder $Run.WorkingFolder `
            -StandardOutputPath ($consolePath + '.out') -StandardErrorPath ($consolePath + '.err')
        $console = Read-ToolConsole -ToolRun $toolRun -Patterns $patterns

        $fileByPath = New-Object 'System.Collections.Generic.Dictionary[string,object]' -ArgumentList ([System.StringComparer]::Ordinal)
        foreach ($file in $batch.Files) { $fileByPath[(ConvertTo-ExtendedLengthPath $file.ReadPath)] = $file }
        $notChosenRead = @{}   # the path of each file not chosen that JLECmd read, to its path in the input
        # Read whatever the process's end was (ADR 0009): what it wrote counts.
        $outputs = @(Read-JumpListOutput -RunFolder $Run.Folder -Folder $outputFolder -Reader $reader)
        foreach ($output in $outputs) {
            $list = $output.List
            $file = $null
            if ($null -ne $list.SourceFile) {
                $path = ConvertTo-ExtendedLengthPath $list.SourceFile
                if ($fileByPath.ContainsKey($path)) {
                    $file = $fileByPath[$path]
                } else {
                    if ($null -eq $notChosen) { $notChosen = Get-NotChosenPath -Intake $Run.Intake -FilesToRead $Run.FilesToRead }
                    if ($notChosen.ContainsKey($path)) { $notChosenRead[$path] = $notChosen[$path] }
                }
            }
            # The JSON is one line: its entries are counted for its lines.
            $toolOutput = New-ToolOutput -File $file -Reading 'Jump List' -ToolRun $toolRun -OutputFile $output.OutputFile
            $toolOutput.Problems = $list.Problems.ToArray()
            $toolOutput.Lines = $list.Shortcuts.Count + $list.Problems.Count
            if ($null -ne $file) {
                $toolOutput.Kept = $list.Shortcuts.Count
                foreach ($values in $list.Shortcuts) { $records.Add((New-JumpListRecord -File $file -OutputFile $output.OutputFile -Values $values -DateWindow $Run.DateWindow)) }
            }
            $Run.ToolOutputs += $toolOutput
        }
        Write-RunLogField 'Tool output' (@(Format-JumpListOutput -OutputFolder (Get-PathInRunFolder -RunFolder $Run.Folder -Path $outputFolder) -FileCount $batch.Files.Count `
            -Outputs $outputs -Console $console -NotChosen @($notChosenRead.Values | Sort-Object)) -join "`n")
        $judged = Get-JumpListJudgement -Files $batch.Files.ToArray() -Outputs $outputs -Console $console -ToolRun $toolRun -NotChosen @($notChosenRead.Keys)
        $Run.ToolJudgements += $judged.Judgements
        $Run.ToolProblems += $judged.RunProblems
    }
    $Run.ToolRecords['JLECmd'] = $records.ToArray()
}
