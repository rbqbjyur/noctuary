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
# base's at dd92e963, inferred.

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
