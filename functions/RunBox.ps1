# SPDX-License-Identifier: 0BSD
# Copyright (C) 2026 by outis
#
# Functions of noctuary, read by noctuary.ps1; not a script to run.

# The commands users opened from the Run box: the values of RunMRU, which RECmd
# gives with the others of a user's NTUSER.DAT. Each value but one holds a
# command as it was typed, under a letter, with \1 after it; MRUList holds the
# letters, the command opened last first. The key's last write dates that one
# command. Every other was opened at or before then, at a time not recorded.
# None shows that a program started. What is said of them here is the knowledge
# base's, inferred. So is how the signs are read on a command (ADR 0008): those
# of such a command on the value itself, and those of a process's creation that
# test its command line, the new process's path or both on the text as typed.
# The start's own line can hold what that text lacks, so a sign is met there or
# not known, never told to be absent.

function Get-RunBoxState {
    # The states of users' keys that -Lines hold, RECmd's of RunMRU with a
    # value's name: a list of @{ OutputFile; Own; Lines; Deleted; HasDeleted }.
    # Lines: every value of the key in that state. Own: those counted with it;
    # a value that is the same in both readings of a hive, with its transaction
    # logs and without, the key's last write too, is counted with the first
    # alone. So the second reading gives a state only where the key differs in
    # it. Deleted: whether these are
    # the values RECmd recovered, apart from the key's own; HasDeleted: whether
    # the key in this state has such values beside it. Pure.
    param([object[]]$Lines)
    $states = [ordered]@{}
    foreach ($line in $Lines) {
        $place = $line['OutputFile'] + "`n" + $line['Values']['KeyPath'] + "`n"
        $key = $place + [bool]$line['Values']['Deleted']
        if (-not $states.Contains($key)) {
            $states[$key] = @{
                OutputFile = $line['OutputFile']; Place = $place; Deleted = [bool]$line['Values']['Deleted']; HasDeleted = $false
                Own = [System.Collections.Generic.List[object]]::new(); Lines = [System.Collections.Generic.List[object]]::new()
            }
        }
        $states[$key]['Own'].Add($line)
        $states[$key]['Lines'].Add($line)
    }
    foreach ($line in $Lines) {
        if ($null -eq $line['AlsoAt']) { continue }
        $key = $line['AlsoAt']['OutputFile'] + "`n" + $line['Values']['KeyPath'] + "`n" + [bool]$line['Values']['Deleted']
        if ($states.Contains($key)) { $states[$key]['Lines'].Add($line) }
    }
    foreach ($state in $states.Values) {
        $state['HasDeleted'] = -not $state['Deleted'] -and $states.Contains($state['Place'] + $true)
        $state
    }
}

function Get-RunBoxOrder {
    # The commands of one state of a key (Get-RunBoxState's) in their order:
    # @{ Ordered; NotOrdered; Undated }. Ordered: the lines of the commands
    # MRUList names, the one opened last first; NotOrdered: those of the others.
    # Undated: why the key's last write dates no command, '' where it dates the
    # first of Ordered. It does only while MRUList and the values name each
    # other one for one: else something other than the Run box changed the key.
    # Pure.
    param([hashtable]$State)
    $letters = ''
    $lineOf = [System.Collections.Generic.SortedDictionary[string, object]]::new([StringComparer]::OrdinalIgnoreCase)
    $ordered = [System.Collections.Generic.List[object]]::new()
    $notOrdered = [System.Collections.Generic.List[object]]::new()
    foreach ($line in $State['Lines']) {
        $name = [string]$line['Values']['ValueName']
        if ($name -eq 'MRUList') {
            $letters = [string]$line['Values']['ValueData']
        } elseif ($lineOf.ContainsKey($name)) {
            $notOrdered.Add($line) # of one name, among values that were deleted
        } else {
            $lineOf[$name] = $line
        }
    }
    $reasons = @()
    if ($letters.Length -eq 0) { $reasons += 'it has no MRUList' }
    $isLetterAlone = $false
    foreach ($letter in $letters.ToCharArray()) {
        $name = [string]$letter
        if ($lineOf.ContainsKey($name)) {
            $ordered.Add($lineOf[$name])
            $null = $lineOf.Remove($name)
        } else {
            $isLetterAlone = $true
        }
    }
    $notOrdered.AddRange([object[]]@($lineOf.Values))
    if ($isLetterAlone) { $reasons += 'MRUList names a value it does not have' }
    if ($letters.Length -gt 0 -and $notOrdered.Count -gt 0) { $reasons += 'it has a value MRUList does not name' }
    if ($State['HasDeleted']) { $reasons += 'a value was deleted from it' }
    return @{ Ordered = $ordered; NotOrdered = $notOrdered; Undated = ($reasons -join ', and ') }
}

function Get-RunBoxCommand {
    # The command a line of RunMRU holds, as it was typed. Pure.
    param($Line)
    $text = [string]$Line['Values']['ValueData']
    if ($text.EndsWith('\1', [StringComparison]::Ordinal)) { return $text.Substring(0, $text.Length - 2) }
    return $text
}

function Add-RunBoxRecord {
    # Adds a record (New-KeptRecord) for each state of a user's Run box key that
    # the users' hives hold ($Run.HiveRecords) to -Records and -RecordsByKind,
    # at the key's last write. Here alone is it chosen that a key is one record
    # and not each command. Its Fields:
    #   Command           the command the key's last write dates, opened last;
    #                     left out where it dates none, which the caveat says
    #   OtherCommands     the others, in MRUList's order, the last opened first
    #   CommandsNotOrdered   those MRUList does not name
    #   SID               the user's whose hive holds the key; left out where not known
    #   UserFolder        what tells one user's hives from another's (Get-HiveUser)
    # A state that a second copy of the user's hive holds too is one record. The
    # values that are no record of their own are counted in $Run.RunBoxCounts,
    # by why. What was read is in the run log. The other parameters: Add-OtherRecord's.
    param([hashtable]$Run, $Records, $RecordsByKind, $TimesNotRead, $TracesByKind)
    $counts = @{ Further = 0; Repeated = 0; NoCommand = 0 }
    $Run.RunBoxCounts = $counts
    $hiveRecords = @($Run.HiveRecords | Where-Object { $null -ne $_ })
    # A key with no value gives a line too, with no name.
    $lines = @($hiveRecords | Where-Object { $_['Values']['Category'] -ceq 'RunMRU' -and ([string]$_['Values']['ValueName']).Length -gt 0 })
    if ($lines.Count -eq 0) { return }
    $states = @(Get-RunBoxState -Lines $lines)
    $seen = [System.Collections.Generic.HashSet[string]]::new([StringComparer]::Ordinal)
    $kept = 0
    $undated = 0
    $recovered = 0
    foreach ($state in @(@($states | Where-Object { -not $_['Deleted'] }) + @($states | Where-Object { $_['Deleted'] }))) {
        $first = $state['Own'][0]
        $order = Get-RunBoxOrder -State $state
        $commands = [string[]]@(foreach ($line in $order['Ordered']) { Get-RunBoxCommand -Line $line })
        $notOrdered = [string[]]@(foreach ($line in $order['NotOrdered']) { Get-RunBoxCommand -Line $line })
        if ($commands.Length + $notOrdered.Length -eq 0) { $counts['NoCommand'] += $state['Own'].Count; continue }
        $user = Get-HiveUser -File $first['File'] -HiveRecords $hiveRecords
        if (-not $seen.Add((@($user['Folder'].ToUpperInvariant(), $first['TimeText'], $order['Undated']) + $commands + '' + $notOrdered) -join "`n")) {
            $counts['Repeated'] += $state['Own'].Count
            continue
        }

        $fields = [System.Collections.Generic.Dictionary[string, object]]::new()
        $cited = $first
        $caveat = ''
        if ($order['Undated'].Length -eq 0) {
            $cited = $order['Ordered'][0]
            $fields['Command'] = $commands[0]
            $commands = [string[]]@($commands | Select-Object -Skip 1)
        } else {
            $caveat = 'time: the last write of the Run box''s key, which dates none of its commands: ' + $order['Undated']
            $undated++
        }
        if ($commands.Length -gt 0) { $fields['OtherCommands'] = $commands }
        if ($notOrdered.Length -gt 0) { $fields['CommandsNotOrdered'] = $notOrdered }
        if ($user['Sid'].Length -gt 0) { $fields['SID'] = $user['Sid'] }
        $fields['UserFolder'] = $user['Folder']
        # Where the state's own reading has the line cited.
        $at = $cited
        if ($cited['OutputFile'] -cne $state['OutputFile']) { $at = $cited['AlsoAt'] }
        $how = ''
        if ($state['Deleted']) { $how = 'RECmd Deleted'; $recovered++ }
        $record = New-KeptRecord -Id $Records.Count -Kinds 'RunMRU key' -Fields $fields -Time $first['TimeUtc'] -TimeText $first['TimeText'] `
            -TimeField 'LastWriteTimestamp' -TimeLabel 'RECmd LastWriteTimestamp' -File $first['File'] -SourceKey 'RunMRU' -OutputFile $at['OutputFile'] `
            -Line $at['Line'] -Recovered $how -Caveat $caveat
        Add-OtherRecord -Record $record -Run $Run -Records $Records -RecordsByKind $RecordsByKind -TimesNotRead $TimesNotRead -TracesByKind $TracesByKind
        $kept++
        $counts['Further'] += $state['Own'].Count - 1
    }
    $said = @('{0}, of {1} values' -f (Format-Count $kept), (Format-Count $lines.Count))
    if ($undated -gt 0) { $said += 'of them with no command dated by the key''s last write: {0}' -f (Format-Count $undated) }
    if ($recovered -gt 0) { $said += 'of them deleted, recovered by RECmd: {0}' -f (Format-Count $recovered) }
    if ($counts['Repeated'] -gt 0) { $said += 'left out, a key held again by another copy of the user''s hive, values: {0}' -f (Format-Count $counts['Repeated']) }
    if ($counts['NoCommand'] -gt 0) { $said += 'left out, a key with no command, values: {0}' -f (Format-Count $counts['NoCommand']) }
    Write-RunLogField 'Run box keys' ($said -join "`n")
}

function Get-RunBoxProgram {
    # The program a command names, by its first word or what stands in quotes
    # there: its path where that has a drive letter and ends in .exe; '\' and
    # its name, the folder open, for another path to an .exe or a name alone,
    # .exe added to one with no ending; '' where it names none: a folder, an
    # address, a file of another kind, or a path with a space and no quotes,
    # whose end the text does not tell. Pure.
    param([string]$Command)
    $word = [regex]::Match($Command, '\A\s*(?:"([^"]+)"|(\S+))')
    if (-not $word.Success) { return '' }
    $program = $word.Groups[1].Value + $word.Groups[2].Value # one of them is empty
    $hasLetter = $program -cmatch '\A[A-Za-z]:\\'
    $name = $program.Substring($program.LastIndexOf('\') + 1)
    if ($name.Length -eq 0 -or $name -cmatch '[/%]' -or ($program.Contains(':') -and -not $hasLetter)) { return '' }
    if ($name -cnotmatch '\.[A-Za-z0-9]{1,4}\z') {
        if ($program.Contains('\')) { return '' }
        $name += '.exe'
    }
    if (-not $name.EndsWith('.exe', [StringComparison]::OrdinalIgnoreCase)) { return '' }
    if ($hasLetter) { return $program }
    return '\' + $name
}

function Get-RunBoxReading {
    # Each command of a record of a Run box key (Add-RunBoxRecord's) as the
    # signs read it, the dated one first: @{ Command; IsDated; Form; Fields }.
    # IsDated: whether the key's last write is its time. Form: what it gives of
    # its program, 'path', 'name' or 'none'. Fields: Command, the value as the
    # hive holds it, with \1 at its end; CommandLine, the text; Image, the
    # program, left out where it names none. Pure.
    param([hashtable]$Record)
    foreach ($field in 'Command', 'OtherCommands', 'CommandsNotOrdered') {
        if (-not $Record['Fields'].ContainsKey($field)) { continue }
        foreach ($command in $Record['Fields'][$field]) {
            $fields = [System.Collections.Generic.Dictionary[string, object]]::new()
            $fields['Command'] = $command + '\1'
            $fields['CommandLine'] = $command
            $program = Get-RunBoxProgram -Command $command
            $form = 'none'
            if ($program.Length -gt 0) {
                $fields['Image'] = $program
                $form = 'path'
                if ($program.StartsWith('\', [StringComparison]::Ordinal)) { $form = 'name' }
            }
            @{ Command = $command; IsDated = $field -ceq 'Command'; Form = $form; Fields = $fields }
        }
    }
}

function New-RunBoxSignSet {
    # The signs of -Ways (Get-IndicatorWay's) as Add-RunBoxMatch puts them to a
    # command: @{ Store; OfCommand; Matches; Signs; OfStart; NotLookedAt;
    # Commands; Rows; NotSettled }. Store: their ways by the command's Form.
    # A way of a process's creation that needs another value too is not asked,
    # nor one that needs a text not to be there, bar in a whole path.
    # OfCommand: the keys of the signs of such a command; Matches: the matches
    # made; Signs, OfStart: how many of the two kinds are asked; NotLookedAt:
    # how many of a process's creation are not. The last three count what was
    # put to them; NotSettled: the signs not told on some command, a pattern not
    # tested to its end or the Windows folder not known.
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '',
        Justification = 'Makes objects in memory; changes nothing outside them.')]
    param($Ways, [hashtable]$Reading)
    $forms = [string[]]@('path', 'name', 'none')
    $selected = [System.Collections.Generic.List[object]]::new()
    $ofCommand = [System.Collections.Generic.HashSet[string]]::new()
    $ofStart = [System.Collections.Generic.HashSet[string]]::new()
    $ofCreation = [System.Collections.Generic.HashSet[string]]::new()
    foreach ($way in $Ways) {
        if ($way['Kinds'] -ccontains 'RunMRU key') {
            $null = $ofCommand.Add($way['Owner'])
            $selected.Add(@{ Owner = $way['Owner']; Kinds = $forms; Clauses = $way['Clauses']; LeftOut = 'unknown' })
            continue
        }
        if ($way['Kinds'] -cnotcontains 'Sysmon 1' -and $way['Kinds'] -cnotcontains 'Security 4688') { continue }
        $null = $ofCreation.Add($way['Owner'])
        foreach ($form in $forms) {
            $clauses = [System.Collections.Generic.List[object]]::new()
            foreach ($clause in $way['Clauses']) {
                $tests = [object[]]@(foreach ($test in $clause) {
                    $isNot = $test['Test'].StartsWith('not-', [StringComparison]::Ordinal)
                    if ($test['Field'] -ceq 'CommandLine') { if (-not $isNot) { $test } }
                    elseif ($test['Field'] -cne 'Image' -or $form -ceq 'none') { continue }
                    elseif ($form -ceq 'path') { $test }
                    elseif (-not $isNot) { ConvertTo-NameTest -Test $test }
                })
                if ($tests.Count -eq 0) { break } # it can never be met
                $clauses.Add($tests)
            }
            if ($clauses.Count -lt $way['Clauses'].Count) { continue }
            $null = $ofStart.Add($way['Owner'])
            $selected.Add(@{ Owner = $way['Owner']; Kinds = @($form); Clauses = $clauses.ToArray(); LeftOut = 'unknown' })
        }
    }
    return @{
        Store       = New-ClauseStore -Ways $selected -RecordKinds ([System.Collections.Generic.HashSet[string]]::new($forms)) -Reading $Reading
        OfCommand   = $ofCommand
        Matches     = [System.Collections.Generic.Dictionary[string, object]]::new() # by the sign, and whether another command than the dated one meets it
        Signs       = $ofCommand.Count
        OfStart     = $ofStart.Count
        NotLookedAt = $ofCreation.Count - $ofStart.Count
        Commands    = 0
        Rows        = 0
        NotSettled  = [System.Collections.Generic.HashSet[string]]::new()
    }
}

function Add-RunBoxMatch {
    # Gives the row of a Run box key (-Record) the signs its commands meet, each
    # once, that of the command its time is of before that of another, whose
    # match says so; and a caveat for each other command that meets one, naming
    # it. A sign of a process's creation says 'if it started', as on a launch
    # asked for: the value shows no start. -Indicators: by Indicator.
    param([hashtable]$Row, [hashtable]$Record, [hashtable]$Set, $Indicators)
    $Set['Rows']++
    $new = [System.Collections.Specialized.OrderedDictionary]::new([System.StringComparer]::Ordinal) # the matches by indicator
    foreach ($reading in (Get-RunBoxReading -Record $Record)) {
        $Set['Commands']++
        $found = Find-ClauseMatch -Store $Set['Store'] -RecordKind $reading['Form'] -Fields $reading['Fields']
        foreach ($entry in $found['Undecided']) { $null = $Set['NotSettled'].Add($entry['Owner']) }
        if ($found['Matched'].Count -eq 0) { continue }
        if (-not $reading['IsDated']) { Add-RowCaveat -Row $Row -Caveat ($RunBoxSignCaveat + ': ' + $reading['Command']) }
        # On a key that dates none, the descriptor names no command to tell it from.
        $ofAnother = ''
        if (-not $reading['IsDated'] -and $Record['Fields'].ContainsKey('Command')) { $ofAnother = ' (by another command)' }
        foreach ($name in $found['Matched']) {
            if ($new.Contains($name)) { continue }
            if (-not $Set['Matches'].ContainsKey($name + $ofAnother)) {
                $indicator = $Indicators[$name][0]
                $isOfStart = -not $Set['OfCommand'].Contains($name)
                $title = $indicator['Title'] + $ofAnother
                if ($isOfStart) { $title += ' (if it started)' }
                $behaviour = $indicator['Behaviour']
                if ($behaviour -cne '') { $behaviour += $ofAnother }
                $Set['Matches'][$name + $ofAnother] = New-Match -Name $title -Indicator $name -Behaviour $behaviour -Criticality $indicator['Criticality'] -OfLaunch $isOfStart
            }
            $new[$name] = $Set['Matches'][$name + $ofAnother]
        }
    }
    if ($new.Count -gt 0) { $Row['Matches'] = [object[]]($Row['Matches'] + @($new.Values)) }
}

function Get-RunBoxSignLogText {
    # run.log's lines on these signs, nothing where no command was put to them
    # (-Set: New-RunBoxSignSet's, or $null): what a command does not meet is not
    # known, and is no warning. Pure.
    param([hashtable]$Set)
    if ($null -eq $Set -or $Set['Commands'] -eq 0) { return }
    'signs of a command typed in the Run box: {0}, and of a start''s command line or path: {1}; commands put to them: {2}, on {3}' -f (Format-Count $Set['Signs']),
        (Format-Count $Set['OfStart']), (Format-Count $Set['Commands']), (Format-RowCount $Set['Rows'])
    'not looked at on such a command, other values or that a text is not there tested too: {0}' -f (Format-Count $Set['NotLookedAt'])
    if ($Set['NotSettled'].Count -gt 0) {
        'not settled there, a pattern not tested to its end or the Windows folder not known: {0}' -f (Format-Count $Set['NotSettled'].Count)
    }
}
