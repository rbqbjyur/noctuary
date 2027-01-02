# SPDX-License-Identifier: 0BSD
# Copyright (C) 2026 by outis
#
# Functions of noctuary, read by noctuary.ps1; not a script to run.

# Stage 2: 2-cross-references
function Get-CrossReference {
    # One cross-reference's entry for each row, $null where it has none: the
    # record of another action, -Reference's RightKind, that the row's first
    # record of its LeftKind leads to. The record stays no record of the row;
    # the row takes the fields Brings names, and cites it; a time is no field
    # of the record, so it is given as an exit's is, under Via. Paired by
    # Find-PairedRecord, in one call for all rows: what ties nothing there,
    # and a pair whose order cannot be told, give no entry. Records outside
    # the date window count. -NotSettled, a List where given, takes each
    # record of the LeftKind whose pair cannot be told. Else pure.
    param($Rows, [hashtable]$Reference, $RecordsByKind, $IdentifierValues, [hashtable]$HostClock, $NotSettled = $null)
    $entries = [System.Collections.Generic.List[object]]::new()
    $seeds = [System.Collections.Generic.List[object]]::new()
    $seedRows = [System.Collections.Generic.List[int]]::new()
    foreach ($row in $Rows) {
        foreach ($record in $row['Records']) {
            if ($record['Kinds'] -ccontains $Reference['LeftKind']) {
                $seeds.Add($record)
                $seedRows.Add($entries.Count)
                break
            }
        }
        $entries.Add($null)
    }
    if ($seeds.Count -eq 0) { return ,$entries }

    $candidates = [System.Collections.Generic.List[object]]::new()
    if ($RecordsByKind.ContainsKey($Reference['RightKind'])) { $candidates = $RecordsByKind[$Reference['RightKind']] }
    $paired = Find-PairedRecord -Seeds $seeds -Candidates $candidates -Rule $Reference -SeedSide 'left' `
        -IdentifierValues $IdentifierValues -HostClock $HostClock
    for ($i = 0; $i -lt $seeds.Count; $i++) {
        $partners = $paired['Partners'][$i]
        if ($null -eq $partners) {
            if ($null -ne $NotSettled -and $paired['Undetermined'][$i]) { $NotSettled.Add($seeds[$i]) }
            continue
        }
        # The nearest first, where the pairing gives more than one.
        $entries[$seedRows[$i]] = @{
            Record = $partners[0]; RecordKind = $Reference['RightKind']
            Via = $Reference['Via']; Brings = [string[]]$Reference['Brings']
        }
        if ($Reference['Brings'] -ccontains 'TimeCreated' -and $null -ne $partners[0]['Time']) {
            $entries[$seedRows[$i]]['Label'] = $Reference['Via'].Substring(0, 1).ToUpperInvariant() + $Reference['Via'].Substring(1)
            $entries[$seedRows[$i]]['Time'] = Get-RecordTime -Record $partners[0] -RecordKind $Reference['RightKind'] -Field 'TimeCreated' -UtcFields $HostClock['UtcFields']
        }
    }
    return ,$entries
}

function Test-RecordEarlier {
    # Whether one record is before another: every place the first's time can
    # have is at or before every place of the second's, and where one place is
    # both, the two are of one log and the record numbers say so. -One and
    # -Other: @{ Record; First; Last }, the record and its first and last
    # place. Pure.
    param([hashtable]$One, [hashtable]$Other)
    if ($One['Last'] -lt $Other['First']) { return $true }
    if ($One['Last'] -gt $Other['First']) { return $false }
    return [object]::ReferenceEquals($One['Record']['File'], $Other['Record']['File']) -and
        $One['Record']['RecordNumber'] -ge 0 -and $One['Record']['RecordNumber'] -lt $Other['Record']['RecordNumber']
}

function New-PlacedRecord {
    # A record with its first and last place on the host's clock, as
    # Test-RecordEarlier takes it. Pure.
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '',
        Justification = 'Makes a hashtable in memory; changes nothing outside it.')]
    param([hashtable]$Record, [hashtable]$HostClock)
    $placed = @{ Record = $Record; First = [long]$Record['OrderTicks']; Last = [long]$Record['OrderTicks'] }
    if ($HostClock['Several'].ContainsKey($Record['Id'])) {
        $places = $HostClock['Several'][$Record['Id']]
        $placed['First'] = $places[0]
        $placed['Last'] = $places[$places.Length - 1]
    }
    return $placed
}

function Find-LatestBefore {
    # Of -Candidates the latest before -Placed, all as New-PlacedRecord gives
    # them; $null where there is none, and where it cannot be told which it
    # is, or whether one of them is before it: -NotSettled, a List where
    # given, then takes -Placed's record. Else pure.
    param($Candidates, [hashtable]$Placed, $NotSettled = $null)
    $latest = $null
    $unsure = [System.Collections.Generic.List[object]]::new()
    foreach ($candidate in $Candidates) {
        if ([object]::ReferenceEquals($candidate, $Placed)) { continue }
        # What the places alone settle is settled here: a task changed and run
        # a thousand times is a million pairs.
        if ($candidate['First'] -gt $Placed['Last']) { continue }
        if ($candidate['Last'] -ge $Placed['First'] -and -not (Test-RecordEarlier -One $candidate -Other $Placed)) {
            if (Test-RecordEarlier -One $Placed -Other $candidate) { continue }
            if ($null -ne $NotSettled) { $NotSettled.Add($Placed['Record']) }
            return $null
        }
        if ($null -eq $latest -or $latest['Last'] -lt $candidate['First']) { $latest = $candidate; continue }
        if ($candidate['Last'] -lt $latest['First']) { continue }
        if (Test-RecordEarlier -One $latest -Other $candidate) { $latest = $candidate }
        elseif (-not (Test-RecordEarlier -One $candidate -Other $latest)) { $unsure.Add($candidate) }
    }
    foreach ($candidate in $unsure) {
        if (Test-RecordEarlier -One $candidate -Other $latest) { continue }
        if ($null -ne $NotSettled) { $NotSettled.Add($Placed['Record']) }
        return $null
    }
    return $latest
}

function Find-CreatorStart {
    # For each process start (a 4688), its creator's own start record: the
    # nearest earlier 4688 of its boot span whose NewProcessId is the start's
    # ProcessId, where its NewProcessName is the start's ParentProcessName, both
    # as written. $null where there is none, where that one names another image
    # (a process ID is one process's at a time, so an older one had ended) or no
    # one image, and where it cannot be told which is the nearest earlier one. A
    # field left out, empty or repeated (a string[]) is no value: a start's
    # finds no creator, and a record whose NewProcessId is none is nobody's
    # creator. The knowledge base holds this record only in words, as a condition
    # of the role of a 4688's Subject, never as a tie (inferred: two lab runs on
    # Windows 11 25H2). A record with no time is neither a start to look for nor
    # a creator. A List[object], an entry for each of -Starts in their order.
    # -NotSettled as Find-LatestBefore has it. -OtherCase, a Dictionary, takes by
    # the start's Id the record that would be its creator's but for the letter
    # case of the two paths. Else pure.
    param($Starts, [hashtable]$HostClock, $NotSettled = $null, $OtherCase = $null)

    # Each record with its places, and under its span and process ID the
    # records of a process that can be some start's creator.
    $placed = [System.Collections.Generic.List[object]]::new()
    $startsByProcess = [System.Collections.Generic.Dictionary[string, System.Collections.Generic.List[object]]]::new()
    foreach ($record in $Starts) {
        $entry = New-PlacedRecord -Record $record -HostClock $HostClock
        $placed.Add($entry)
        $fields = $record['Fields']
        if ($record['BootSpan'] -lt 0 -or $entry['First'] -lt 0) { continue }
        if ($fields['NewProcessId'] -isnot [string] -or $fields['NewProcessId'].Length -eq 0) { continue }
        $key = $record['BootSpan'], $fields['NewProcessId'] -join "`n"
        if (-not $startsByProcess.ContainsKey($key)) { $startsByProcess[$key] = [System.Collections.Generic.List[object]]::new() }
        $startsByProcess[$key].Add($entry)
    }

    $creators = [System.Collections.Generic.List[object]]::new()
    foreach ($start in $placed) {
        $creator = $null
        $record = $start['Record']
        $fields = $record['Fields']
        $key = $record['BootSpan'], $fields['ProcessId'] -join "`n"
        $creatorImage = $fields['ParentProcessName']
        if ($fields['ProcessId'] -is [string] -and $creatorImage -is [string] -and $creatorImage.Length -gt 0 -and
            $start['First'] -ge 0 -and $startsByProcess.ContainsKey($key)) {
            $nearest = Find-LatestBefore -Candidates $startsByProcess[$key] -Placed $start -NotSettled $NotSettled
            if ($null -ne $nearest) {
                $image = $nearest['Record']['Fields']['NewProcessName']
                if ($image -is [string] -and [string]::Equals($image, $creatorImage, [StringComparison]::Ordinal)) { $creator = $nearest['Record'] }
                elseif ($null -ne $OtherCase -and $image -is [string] -and [string]::Equals($image, $creatorImage, [StringComparison]::OrdinalIgnoreCase)) { $OtherCase[$record['Id']] = $nearest['Record'] }
            }
        }
        $creators.Add($creator)
    }
    return ,$creators
}

function Find-ProcessExit {
    # Each process start's own exit: a Dictionary[int, object], the Id of a
    # record of -Starts to its record of -Exits; no key for a start with none.
    # The two hold one value, -StartField's and -ExitField's, as written, and
    # are of one log, whose record numbers say which is first, never the times:
    # the first exit after the start and before another start of that value, a
    # process ID being one process's at a time (inferred, the knowledge base;
    # usually, never always). -SameBoot: only where both are known to be of one
    # boot span. A value left out, empty or repeated (a string[]) ties nothing,
    # nor does a record with no number or a recovered one, whose number says
    # nothing. Records outside the date window count. Pure.
    param($Starts, [string]$StartField, $Exits, [string]$ExitField, [switch]$SameBoot)
    $exitOf = [System.Collections.Generic.Dictionary[int, object]]::new()

    # Every record by its position, the starts' before the exits', under its file.
    $records = [System.Collections.Generic.List[object]]::new()
    $records.AddRange($Starts)
    $records.AddRange($Exits)
    $byFile = [System.Collections.Generic.Dictionary[object, System.Collections.Generic.List[int]]]::new()
    for ($i = 0; $i -lt $records.Count; $i++) {
        $record = $records[$i]
        if ($record['RecordNumber'] -lt 0 -or $record['Recovered'] -cne '') { continue }
        if (-not $byFile.ContainsKey($record['File'])) { $byFile[$record['File']] = [System.Collections.Generic.List[int]]::new() }
        $byFile[$record['File']].Add($i)
    }

    foreach ($positions in $byFile.Values) {
        $inOrder = $positions.ToArray()
        $numbers = [long[]]::new($inOrder.Length)
        for ($i = 0; $i -lt $inOrder.Length; $i++) { $numbers[$i] = $records[$inOrder[$i]]['RecordNumber'] }
        [Array]::Sort($numbers, $inOrder)

        $lastStart = [System.Collections.Generic.Dictionary[string, object]]::new() # a value to its last start, until an exit of it
        foreach ($position in $inOrder) {
            $record = $records[$position]
            $isStart = $position -lt $Starts.Count
            $field = $ExitField
            if ($isStart) { $field = $StartField }
            $value = $record['Fields'][$field]
            if ($value -isnot [string] -or $value.Length -eq 0) { continue }
            if ($isStart) { $lastStart[$value] = $record; continue }
            if (-not $lastStart.ContainsKey($value)) { continue }
            $start = $lastStart[$value]
            $null = $lastStart.Remove($value)
            if ($SameBoot -and ($start['BootSpan'] -lt 0 -or $start['BootSpan'] -ne $record['BootSpan'])) { continue }
            $exitOf[$start['Id']] = $record
        }
    }
    return ,$exitOf
}

function Get-ProcessExitPair {
    # Each process's start and its own exit (Find-ProcessExit), of the Security
    # log and of Sysmon's: a List of @{ Start; Exit }. Pure.
    param($RecordsByKind)
    $pairs = [System.Collections.Generic.List[object]]::new()
    foreach ($of in @{ Start = 'Security 4688'; StartField = 'NewProcessId'; Exit = 'Security 4689'; ExitField = 'ProcessId'; SameBoot = $true },
        @{ Start = 'Sysmon 1'; StartField = 'ProcessGuid'; Exit = 'Sysmon 5'; ExitField = 'ProcessGuid'; SameBoot = $false }) {
        if (-not $RecordsByKind.ContainsKey($of.Start) -or -not $RecordsByKind.ContainsKey($of.Exit)) { continue }
        $exits = Find-ProcessExit -Starts $RecordsByKind[$of.Start] -StartField $of.StartField -Exits $RecordsByKind[$of.Exit] -ExitField $of.ExitField -SameBoot:$of.SameBoot
        foreach ($start in $RecordsByKind[$of.Start]) { if ($exits.ContainsKey($start['Id'])) { $pairs.Add(@{ Start = $start; Exit = $exits[$start['Id']] }) } }
    }
    return ,$pairs
}

function Get-ProcessTimeField {
    # Each kind of record that shows a process's start or exit to the time field
    # that dates a row of it alone: a hashtable. Pure.
    param([object[]]$ActionTraces)
    $timeFieldOf = @{}
    foreach ($trace in $ActionTraces) { if ($trace['Action'] -cin 'process created', 'process exited') { $timeFieldOf[$trace['RecordKind']] = $trace['TimeField'] } }
    return $timeFieldOf
}

function Get-ProcessTime {
    # When a record says a process started or exited, as Get-RecordTime gives it:
    # by its kind's field (-TimeFieldOf: Get-ProcessTimeField's), else its own. Pure.
    param([hashtable]$Record, [hashtable]$TimeFieldOf, $UtcFields)
    $kind = $Record['Kinds'][0]
    $time = Get-RecordTime -Record $Record -RecordKind $kind -Field $TimeFieldOf[$kind] -UtcFields $UtcFields
    if ($null -eq $time['Time']) { $time = Get-RecordTime -Record $Record -RecordKind $kind -Field $Record['TimeField'] -UtcFields $UtcFields }
    return $time
}

function Get-TaskChangeList {
    # Each task's creations, changes and deletions, from -Occurrences, over all
    # records, by action: @{ ByTask; NotPlaced }. ByTask: a task, by its
    # installation and its TaskName as written, to a List of entries, each
    # New-PlacedRecord's of the first of the act's records to be written, with
    # Records, Naming (its 4698 or 4702 of that installation), Created,
    # Updated and Deleted. NotPlaced: the tasks with a change of no known
    # time. Pure.
    param($Occurrences, [hashtable]$HostClock)
    $byTask = [System.Collections.Generic.Dictionary[string, System.Collections.Generic.List[object]]]::new()
    $notPlaced = [System.Collections.Generic.HashSet[string]]::new() # the tasks with a change of no known time
    foreach ($action in 'scheduled task created', 'scheduled task updated', 'scheduled task deleted') {
        if (-not $Occurrences.ContainsKey($action)) { continue }
        foreach ($occurrence in $Occurrences[$action]) {
            # The act came by the first of its records to be written.
            $first = $null
            $naming = $null
            foreach ($record in $occurrence['Records']) {
                if ($record['OrderTicks'] -ge 0 -and ($null -eq $first -or $record['OrderTicks'] -lt $first['OrderTicks'])) { $first = $record }
            }
            $dated = $null -ne $first
            if (-not $dated) { $first = $occurrence['Records'][0] }
            foreach ($record in $occurrence['Records']) {
                if ($null -eq $naming -and $record['Installation'] -ceq $first['Installation'] -and
                    ($record['Kinds'] -ccontains 'Security 4698' -or $record['Kinds'] -ccontains 'Security 4702')) { $naming = $record }
            }
            $task = $first['Fields']['TaskName']
            if ($task -isnot [string] -or $task.Length -eq 0) { continue }
            $task = $first['Installation'] + "`n" + $task
            if (-not $dated) { $null = $notPlaced.Add($task); continue }
            $entry = New-PlacedRecord -Record $first -HostClock $HostClock
            $entry['Records'] = $occurrence['Records']
            $entry['Naming'] = $naming
            $entry['Deleted'] = $action -ceq 'scheduled task deleted'
            $entry['Created'] = $action -ceq 'scheduled task created'
            $entry['Updated'] = $action -ceq 'scheduled task updated'
            if (-not $byTask.ContainsKey($task)) { $byTask[$task] = [System.Collections.Generic.List[object]]::new() }
            $byTask[$task].Add($entry)
        }
    }
    return @{ ByTask = $byTask; NotPlaced = $notPlaced }
}

function Get-TaskBesideSeconds {
    # As far apart as the records of one act on a task are tied: the widest
    # window of the join rules of its creation and change. Pure.
    param($JoinRules)
    $besideSeconds = 0
    foreach ($rule in $JoinRules) {
        if ($rule['Action'] -cin 'scheduled task created', 'scheduled task updated') { $besideSeconds = [Math]::Max($besideSeconds, $rule['WindowSeconds']) }
    }
    return $besideSeconds
}

function Find-CreationOfUpdate {
    # The creation that a task's update is part of, one registration writing
    # both: the latest of the task's creations in -Changes at or before
    # -Update, at most -BesideSeconds before it and with no deletion since;
    # $null where there is none. Both as Get-TaskChangeList's entries. The one
    # test for whose a run is (Find-TaskChange) and for the update's own row
    # (Add-TaskUpdatePair). Pure.
    param($Changes, [hashtable]$Update, [int]$BesideSeconds)
    $creation = $null
    $deleted = [long]-1
    foreach ($other in $Changes) {
        if ($other['First'] -gt $Update['First']) { continue }
        if ($other['Created'] -and ($null -eq $creation -or $other['First'] -gt $creation['First'])) { $creation = $other }
        if ($other['Deleted']) { $deleted = [Math]::Max($deleted, $other['First']) }
    }
    if ($null -eq $creation -or $deleted -ge $creation['First'] -or
        $Update['First'] - $creation['First'] -gt $BesideSeconds * [TimeSpan]::TicksPerSecond) { return $null }
    return $creation
}

function Find-NextRun {
    # The first of a task's runs after -Update; $null where there is none and where
    # which it is cannot be told. -Runs and -Update as New-PlacedRecord gives them. Pure.
    param($Runs, [hashtable]$Update)
    $next = $null
    foreach ($run in $Runs) {
        if ($run['First'] -lt 0) { return $null } # of no known time
        if (Test-RecordEarlier -One $run -Other $Update) { continue }
        if (-not (Test-RecordEarlier -One $Update -Other $run)) { return $null }
        if ($null -eq $next -or (Test-RecordEarlier -One $run -Other $next)) { $next = $run }
    }
    foreach ($run in $Runs) {
        if ($null -eq $next -or [object]::ReferenceEquals($run['Record'], $next['Record']) -or (Test-RecordEarlier -One $run -Other $Update)) { continue }
        if (-not (Test-RecordEarlier -One $next -Other $run)) { return $null }
    }
    return $next
}

function Find-LikelyChange {
    # The updates whose 140 most likely names who made them (the knowledge base,
    # inferred): it names a user's account, written with its domain, and the task's
    # next 100 another one, with no creation, change or deletion of the task that may
    # lie between. Not one that is part of a creation (Find-CreationOfUpdate), nor one
    # with a 4702, its own or another at most -BesideSeconds away, which can name who made
    # it (Find-TaskChange). Two accounts of one name in two domains
    # count as one, since one domain can be written in two ways. -Changes:
    # Get-TaskChangeList's; -Occurrences: over all records, by action. A HashSet, the
    # Ids of the 140s. Pure.
    param([hashtable]$Changes, $Occurrences, [int]$BesideSeconds, [hashtable]$HostClock)
    $likely = [System.Collections.Generic.HashSet[int]]::new()
    $ownNames = @($WindowsOwnSids | ForEach-Object { $_['Name'] })
    $runsOf = $null # a task, as in ByTask, to its 100s; made where one is asked for
    foreach ($task in $Changes['ByTask'].Keys) {
        if ($Changes['NotPlaced'].Contains($task)) { continue }
        foreach ($update in $Changes['ByTask'][$task]) {
            $record = $update['Record']
            if ($null -ne $update['Naming'] -or $record['Kinds'] -cnotcontains 'TaskScheduler 140') { continue }
            $given = Get-OneFieldText -Record $record -Field 'UserName'
            $name = $given.Substring($given.LastIndexOf('\') + 1)
            if ($name.Length -eq $given.Length -or $name.EndsWith('$', [StringComparison]::Ordinal) -or $ownNames -contains $name) { continue }
            if ($null -ne (Find-CreationOfUpdate -Changes $Changes['ByTask'][$task] -Update $update -BesideSeconds $BesideSeconds)) { continue }

            if ($null -eq $runsOf) {
                $runsOf = [System.Collections.Generic.Dictionary[string, System.Collections.Generic.List[object]]]::new()
                if ($Occurrences.ContainsKey('scheduled task ran')) {
                    foreach ($occurrence in $Occurrences['scheduled task ran']) {
                        foreach ($started in $occurrence['Records']) {
                            if ($started['Kinds'] -ccontains 'TaskScheduler 100') {
                                Add-ToNameList -Lists $runsOf -Record $started -Name $started['Fields']['TaskName'] -Item (New-PlacedRecord -Record $started -HostClock $HostClock)
                            }
                        }
                    }
                }
            }
            if (-not $runsOf.ContainsKey($task)) { continue }
            $next = Find-NextRun -Runs $runsOf[$task] -Update $update
            if ($null -eq $next) { continue }
            $ranAs = Get-OneFieldText -Record $next['Record'] -Field 'UserContext'
            if ($ranAs.IndexOf('\') -lt 0 -or [string]::Equals($ranAs.Substring($ranAs.LastIndexOf('\') + 1), $name, [StringComparison]::OrdinalIgnoreCase)) { continue }
            $isLikely = $true
            foreach ($other in $Changes['ByTask'][$task]) {
                if ([object]::ReferenceEquals($other, $update)) { continue }
                $mayLieBetween = -not (Test-RecordEarlier -One $other -Other $update) -and -not (Test-RecordEarlier -One $next -Other $other)
                $namesWho = $null -ne $other['Naming'] -and [Math]::Abs($other['First'] - $update['First']) -le $BesideSeconds * [TimeSpan]::TicksPerSecond
                if ($mayLieBetween -or $namesWho) { $isLikely = $false; break }
            }
            if ($isLikely) { $null = $likely.Add($record['Id']) }
        }
    }
    return ,$likely
}

function Find-TaskChange {
    # For each row of a task's run, or of a task that did not start, the entry
    # of CrossReferences that says whose the version that ran is (ADR 0011), or
    # that was to run: of the task's creation or last
    # change before the run began, the record that names who made it, bringing
    # its Subject, else the record that dates it, bringing nothing. The task
    # is the one of the same TaskName, as written, with no deletion of that name
    # since, both records from below Windows.old or neither: a name alone does
    # not show that an upgrade carried the task over (inferred, the knowledge
    # base; who acted is a 4698's or 4702's Subject, never the account a 106 or
    # 140 names, bar an update's of Find-LikelyChange: the entry then has NamedBy,
    # the row's, and brings nothing). A change that only a 106 or 140 shows takes the 4698 or 4702
    # of its task at most -BesideSeconds away, before the run and with no
    # deletion between: one registration can write a 106 and a 140, or a record
    # too far for its join rule. $null for a run with no such change.
    # @{ OrderNotTold = $true } alone where the
    # input holds a change or deletion of the task that may have come before
    # the run and which was the last cannot be told: one of them has no time
    # that can be read, or the run's start, its TaskScheduler 100, has none or
    # is not there; a 203 or 101 stands for the start that was not. ChangedBy, on the entry: the
    # record that dates the change, its first, where Record says who made it.
    # UpdateAlone: whether the change is an update that is part of no creation
    # (Find-CreationOfUpdate).
    # -Occurrences: over all records, by action. A List[object], an entry a
    # row. Pure.
    param($Rows, $Occurrences, [int]$BesideSeconds, [hashtable]$HostClock)
    $changes = Get-TaskChangeList -Occurrences $Occurrences -HostClock $HostClock
    $byTask = $changes['ByTask']
    $notPlaced = $changes['NotPlaced']
    $likely = Find-LikelyChange -Changes $changes -Occurrences $Occurrences -BesideSeconds $BesideSeconds -HostClock $HostClock

    $entries = [System.Collections.Generic.List[object]]::new()
    foreach ($row in $Rows) {
        $entries.Add($null)
        if ($byTask.Count -eq 0 -and $notPlaced.Count -eq 0) { continue }
        # The run's start, else the first of its other records, which the run
        # began before.
        $start = $null
        $runRecord = $null
        foreach ($record in $row['Records']) {
            if ($null -eq $start -and $record['Kinds'][0] -cin 'TaskScheduler 100', 'TaskScheduler 101', 'TaskScheduler 203') { $start = $record }
            if ($null -eq $runRecord -and $record['Kinds'][0] -clike 'TaskScheduler *') { $runRecord = $record }
        }
        $startShown = $null -ne $start
        if (-not $startShown) { $start = $runRecord }
        if ($null -eq $start) { continue }
        $task = $start['Fields']['TaskName']
        if ($task -isnot [string]) { continue }
        $task = $start['Installation'] + "`n" + $task
        if (-not ($byTask.ContainsKey($task) -or $notPlaced.Contains($task))) { continue }
        if ($start['OrderTicks'] -lt 0 -or $notPlaced.Contains($task)) { $entries[$entries.Count - 1] = @{ OrderNotTold = $true }; continue }
        $began = New-PlacedRecord -Record $start -HostClock $HostClock
        $change = $null
        if ($startShown) { $change = Find-LatestBefore -Candidates $byTask[$task] -Placed $began }
        if ($null -eq $change) {
            foreach ($candidate in $byTask[$task]) {
                if (-not (Test-RecordEarlier -One $began -Other $candidate)) { $entries[$entries.Count - 1] = @{ OrderNotTold = $true }; break }
            }
            continue
        }
        if ($change['Deleted']) { continue }

        $naming = $change['Naming']
        if ($null -eq $naming) {
            $nearest = $BesideSeconds * [TimeSpan]::TicksPerSecond + 1
            foreach ($other in $byTask[$task]) {
                $apart = [Math]::Abs($other['First'] - $change['First'])
                if ($null -eq $other['Naming'] -or $apart -ge $nearest -or -not (Test-RecordEarlier -One $other -Other $began)) { continue }
                $from = [Math]::Min($other['First'], $change['First'])
                $deletedBetween = $false
                foreach ($gone in $byTask[$task]) {
                    if ($gone['Deleted'] -and $gone['First'] -ge $from -and $gone['First'] -le $from + $apart) { $deletedBetween = $true }
                }
                if ($deletedBetween) { continue }
                $nearest = $apart
                $naming = $other['Naming']
            }
        }
        $updateAlone = $change['Updated'] -and
            $null -eq (Find-CreationOfUpdate -Changes $byTask[$task] -Update $change -BesideSeconds $BesideSeconds)
        $entry = @{
            Record = $change['Record']; RecordKind = $change['Record']['Kinds'][0]; Via = $TaskChangeVia; Brings = $NoStrings
            ChangedBy = $change['Record']; UpdateAlone = $updateAlone
        }
        if ($null -ne $naming) {
            $entry['Record'] = $naming
            $entry['RecordKind'] = $naming['Kinds'][0]
            $entry['Brings'] = [string[]]@('SubjectUserSid', 'SubjectUserName', 'SubjectDomainName', 'SubjectLogonId')
        } elseif ($likely.Contains($change['Record']['Id'])) {
            $changedAt = ConvertTo-TimeText -Time $change['Record']['Time'] -KnownUtc $HostClock['WrittenKnownUtc']
            $entry['NamedBy'] = @{ Record = $change['Record']; Field = 'UserName'; Likely = $LikelyChangeNotes['Run'].Replace('{}', $changedAt) }
        }
        $entries[$entries.Count - 1] = $entry
    }
    return ,$entries
}

function Get-ServiceInstall {
    # Each installation of a service in -Occurrences, those of 'service installed'
    # and of every narrower kind: its 7045 as New-PlacedRecord gives it, with
    # Name, that record's ServiceName, Keys, the key names a 7036 gives for it
    # (Add-ServiceKeyName), here still none, and Naming and Brings, the record
    # that says who installed, the 4697 where one is joined, else the 7045, and
    # the fields that say it. The tie begins at the 7045 and takes its name from
    # it alone: the two are joined by the service's file and are not known to
    # write ServiceName alike, so a 4697 with no 7045 is no installation here.
    # One with no time that can be read has First -1.
    # A List[object]. Pure.
    param($Occurrences, [object[]]$BroaderActions, [hashtable]$HostClock)
    $broader = Group-TableRow -Rows $BroaderActions -Field 'Narrower'
    $serviceInstalls = [System.Collections.Generic.List[object]]::new()
    foreach ($action in $Occurrences.Keys) {
        if ((Get-ActionAndBroader -Action $action -BroaderActions $broader) -cnotcontains 'service installed') { continue }
        foreach ($occurrence in $Occurrences[$action]) {
            $header = $null
            foreach ($record in $occurrence['Records']) {
                if ($record['Kinds'] -ccontains 'System 7045') { $header = $record; break }
            }
            if ($null -eq $header) { continue }
            $name = $header['Fields']['ServiceName']
            if ($name -isnot [string] -or $name.Length -eq 0) { continue }
            $serviceInstall = New-PlacedRecord -Record $header -HostClock $HostClock
            $serviceInstall['Name'] = $name
            $serviceInstall['Keys'] = [System.Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
            $serviceInstall['Naming'] = $header
            $serviceInstall['Brings'] = [string[]]@('Header/UserId')
            foreach ($record in $occurrence['Records']) {
                if ($record['Kinds'] -ccontains 'Security 4697' -and $record['Installation'] -ceq $header['Installation']) {
                    $serviceInstall['Naming'] = $record
                    $serviceInstall['Brings'] = [string[]]@('SubjectUserSid', 'SubjectUserName', 'SubjectDomainName', 'SubjectLogonId')
                }
            }
            $serviceInstalls.Add($serviceInstall)
        }
    }
    return ,$serviceInstalls
}

function Add-ToNameList {
    # Puts -Item on the list of -Name, of the installation of Windows that
    # -Record is of: one below Windows.old never answers for the current one by
    # a name, nor the other way. -Lists: a Dictionary that New-NameDictionary
    # gave. No name, no list.
    param($Lists, [hashtable]$Record, $Name, $Item)
    if ($Name -isnot [string] -or $Name.Length -eq 0) { return }
    $of = $Record['Installation'] + "`n" + $Name
    if (-not $Lists.ContainsKey($of)) { $Lists[$of] = [System.Collections.Generic.List[object]]::new() }
    $Lists[$of].Add($Item)
}

function New-NameDictionary {
    # A service's names are told apart without regard to case. Pure.
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '',
        Justification = 'Makes a dictionary in memory; changes nothing outside it.')]
    param()
    return ,[System.Collections.Generic.Dictionary[string, System.Collections.Generic.List[object]]]::new([StringComparer]::OrdinalIgnoreCase)
}

function New-PlacedOrder {
    # -Candidates, as New-PlacedRecord gives them, in the order of their first
    # place (Items, Firsts), with the latest place among each and those before
    # it (LatestSoFar), for Select-PlacedNear. Pure.
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '',
        Justification = 'Makes a hashtable in memory; changes nothing outside it.')]
    param($Candidates)
    $items = [object[]]@($Candidates)
    $firsts = [long[]]@(foreach ($item in $items) { $item['First'] })
    [Array]::Sort($firsts, $items)
    $latestSoFar = [long[]]::new($items.Length)
    $latest = [long]-1
    for ($i = 0; $i -lt $items.Length; $i++) {
        $latest = [Math]::Max($latest, $items[$i]['Last'])
        $latestSoFar[$i] = $latest
    }
    return @{ Items = $items; Firsts = $firsts; LatestSoFar = $latestSoFar }
}

function Select-PlacedNear {
    # Of -Order those Find-LatestBefore must see for -Placed: none that begins
    # after it, and back only to where every earlier one is before one that is
    # itself before -Placed. So a service installed a thousand times and started
    # a thousand times is not a million pairs. A List[object]. Pure.
    param([hashtable]$Order, [hashtable]$Placed)
    $firsts = $Order['Firsts']
    $low = 0
    $high = $firsts.Length
    while ($low -lt $high) {
        $middle = ($low + $high) -shr 1
        if ($firsts[$middle] -le $Placed['Last']) { $low = $middle + 1 } else { $high = $middle }
    }
    $near = [System.Collections.Generic.List[object]]::new()
    $floor = [long]-1
    for ($i = $low - 1; $i -ge 0 -and $Order['LatestSoFar'][$i] -ge $floor; $i--) {
        $item = $Order['Items'][$i]
        $near.Add($item)
        if ($floor -lt 0 -and (Test-RecordEarlier -One $item -Other $Placed)) { $floor = $item['First'] }
    }
    return ,$near
}

function Add-ServiceKeyName {
    # The first step of the tie, on the installations of -ByName: a 7036 after
    # one, and before the next of its ServiceName, whose param1 or key name is
    # that ServiceName gives its key name, in Keys and in -ByKey.
    param($States, $ByName, $ByKey, $KeyOfBinary, [hashtable]$HostClock)
    $orders = [System.Collections.Generic.Dictionary[string, hashtable]]::new([StringComparer]::OrdinalIgnoreCase)
    foreach ($state in $States) {
        $binary = $state['Fields']['Binary']
        if ($binary -isnot [string]) { continue }
        if (-not $KeyOfBinary.ContainsKey($binary)) { $KeyOfBinary[$binary] = $CompiledHelperTypes['ServiceFile']::NameIn($binary) }
        $key = $KeyOfBinary[$binary]
        if ($key.Length -eq 0) { continue }
        foreach ($name in $state['Fields']['param1'], $key) {
            if ($name -isnot [string]) { continue }
            $of = $state['Installation'] + "`n" + $name
            if (-not $ByName.ContainsKey($of)) { continue }
            if (-not $orders.ContainsKey($of)) { $orders[$of] = New-PlacedOrder -Candidates $ByName[$of] }
            $placed = New-PlacedRecord -Record $state -HostClock $HostClock
            $serviceInstall = Find-LatestBefore -Candidates (Select-PlacedNear -Order $orders[$of] -Placed $placed) -Placed $placed
            if ($null -ne $serviceInstall -and $serviceInstall['Keys'].Add($key)) { Add-ToNameList -Lists $ByKey -Record $state -Name $key -Item $serviceInstall }
        }
    }
}

function Find-ServiceInstallOfName {
    # What the names of a start find: every installation under its name or its
    # key name, or under a ServiceName that has that key name. Names, those
    # looked under; Order, the installations as New-PlacedOrder gives them,
    # $null for none; IsUndated, whether one of them has no time. -Of: the
    # installation of Windows, with its separator. Pure.
    param([string]$Of, [string]$Name, [string]$Key, $ByName, $ByKey, $Undated)
    $names = [System.Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
    $null = $names.Add($Name)
    if ($Key.Length -gt 0) {
        $null = $names.Add($Key)
        if ($ByKey.ContainsKey($Of + $Key)) {
            foreach ($serviceInstall in $ByKey[$Of + $Key]) { $null = $names.Add($serviceInstall['Name']) }
        }
    }
    $candidates = [System.Collections.Generic.HashSet[object]]::new()
    $isUndated = $false
    foreach ($one in $names) {
        if ($Undated.Contains($Of + $one)) { $isUndated = $true }
        if ($ByName.ContainsKey($Of + $one)) { $candidates.UnionWith([object[]]@($ByName[$Of + $one])) }
    }
    $order = $null
    if ($candidates.Count -gt 0) { $order = New-PlacedOrder -Candidates $candidates }
    return @{ Names = [string[]]@($names); Order = $order; IsUndated = $isUndated }
}

function Get-ServiceInstallIndex {
    # What Find-ServiceInstall and Find-StartOrigin look a service's installation
    # up in, over all records: All, the installations (Get-ServiceInstall); ByName
    # and ByKey, those with a known time by ServiceName and by key name
    # (Add-ServiceKeyName); Undated, the names with one of no known time; Changes,
    # the 7040s, as New-PlacedRecord gives them, by the names each gives. Pure.
    param($Occurrences, $RecordsByKind, [object[]]$BroaderActions, [hashtable]$HostClock)
    $all = Get-ServiceInstall -Occurrences $Occurrences -BroaderActions $BroaderActions -HostClock $HostClock
    $byName = New-NameDictionary # to its installations
    $undated = [System.Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
    foreach ($serviceInstall in $all) {
        if ($serviceInstall['First'] -lt 0) { $null = $undated.Add($serviceInstall['Record']['Installation'] + "`n" + $serviceInstall['Name']) }
        else { Add-ToNameList -Lists $byName -Record $serviceInstall['Record'] -Name $serviceInstall['Name'] -Item $serviceInstall }
    }
    $byKey = New-NameDictionary # to the installations that have that key name
    $keyOfBinary = [System.Collections.Generic.Dictionary[string, string]]::new([StringComparer]::Ordinal)
    if ($byName.Count -gt 0 -and $RecordsByKind.ContainsKey('System 7036')) {
        Add-ServiceKeyName -States $RecordsByKind['System 7036'] -ByName $byName -ByKey $byKey -KeyOfBinary $keyOfBinary -HostClock $HostClock
    }

    $changes = New-NameDictionary
    if ($byName.Count -gt 0 -and $RecordsByKind.ContainsKey('System 7040')) {
        foreach ($change in $RecordsByKind['System 7040']) {
            $placed = New-PlacedRecord -Record $change -HostClock $HostClock
            foreach ($name in $change['Fields']['param1'], $change['Fields']['param4']) { # display name or key name; key name
                Add-ToNameList -Lists $changes -Record $change -Name $name -Item $placed
            }
        }
    }
    return @{ All = $all; ByName = $byName; ByKey = $byKey; Undated = $undated; Changes = $changes }
}

function Get-ServiceInstallEntry {
    # Who installed the service that started, of its installations -Near: the
    # latest before the start, -Began (New-PlacedRecord's). An installation given
    # two different key names has none that is known, and ties nothing, nor does
    # one whose key name is not -Key, where the start gives one. A 7040 of the
    # service in between leaves the start untied: the record does not say whether
    # a person made the change. A 7040 that gives a key name (param4) is of that
    # key alone, else it goes by param1; a start that gives no key name goes by
    # either of a 7040's names. -Names: those the service is known by; -Of: the
    # installation of Windows, with its separator; -Changes:
    # Get-ServiceInstallIndex's. A cross-reference to the record that says who
    # installed (Get-ServiceInstall), else @{ NotTied = why; OrderNotTold =
    # whether that is why }. Pure.
    param($Near, [hashtable]$Began, [string]$Of, [string]$Key, [string[]]$Names, $Changes, [hashtable]$HostClock)
    $notTold = @{ NotTied = $ServiceNotTied['OrderNotTold']; OrderNotTold = $true }
    $notInstalled = @{ NotTied = $ServiceNotTied['NotInstalled']; OrderNotTold = $false }
    $serviceInstall = Find-LatestBefore -Candidates $Near -Placed $Began
    if ($null -eq $serviceInstall) {
        foreach ($candidate in $Near) { if (-not (Test-RecordEarlier -One $Began -Other $candidate)) { return $notTold } }
        return $notInstalled
    }
    if ($serviceInstall['Keys'].Count -gt 1 -or ($Key.Length -gt 0 -and -not $serviceInstall['Keys'].Contains($Key))) { return $notInstalled }

    $everyName = [System.Collections.Generic.HashSet[string]]::new($Names, [StringComparer]::OrdinalIgnoreCase)
    $null = $everyName.Add($serviceInstall['Name'])
    $everyName.UnionWith([string[]]@($serviceInstall['Keys']))
    $itsChanges = [System.Collections.Generic.HashSet[object]]::new() # once each, though two names find it
    $isChangeNotTold = $false
    foreach ($one in $everyName) {
        if (-not $Changes.ContainsKey($Of + $one)) { continue }
        foreach ($change in $Changes[$Of + $one]) {
            $itsKey = $change['Record']['Fields']['param4']
            if ($Key.Length -gt 0 -and $itsKey -is [string] -and $itsKey.Length -gt 0 -and -not [string]::Equals($itsKey, $Key, [StringComparison]::OrdinalIgnoreCase)) { continue }
            if ($change['First'] -lt 0) { $isChangeNotTold = $true }
            elseif (-not (Test-RecordEarlier -One $change -Other $serviceInstall)) { $null = $itsChanges.Add($change) }
        }
    }
    # The last change before the start of those not surely before the
    # installation. Where which it is, or whether it is after the
    # installation, cannot be told, no time is given.
    $unsure = [System.Collections.Generic.List[object]]::new()
    $lastChange = Find-LatestBefore -Candidates $itsChanges -Placed $Began -NotSettled $unsure
    if ($unsure.Count -gt 0 -or ($null -ne $lastChange -and -not (Test-RecordEarlier -One $serviceInstall -Other $lastChange))) { $isChangeNotTold = $true }
    if ($isChangeNotTold) { return $notTold }
    if ($null -ne $lastChange) {
        $time = Get-RecordTime -Record $lastChange['Record'] -RecordKind 'System 7040' -Field 'TimeCreated' -UtcFields $HostClock['UtcFields']
        $changedAt = ConvertTo-TimeText -Time $time['Time'] -KnownUtc $time['KnownUtc']
        return @{ NotTied = $ServiceNotTied['StartTypeChanged'].Replace('{}', $changedAt); OrderNotTold = $false }
    }
    $naming = $serviceInstall['Naming']
    return @{ Record = $naming; RecordKind = $naming['Kinds'][0]; Via = $ServiceInstallVia; Brings = $serviceInstall['Brings'] }
}

function Find-ServiceInstall {
    # For each row of a service's start, or of a start that timed out, the entry
    # that says who installed the service (ADR 0011; Get-ServiceInstallEntry). The
    # records have no identifier in common, so the tie is by names:
    # Add-ServiceKeyName gives an installation its key name, and every later 7036
    # 'running' of that key name is a start of it, until the next installation of
    # its ServiceName. A 7009 names the service by its display name alone, and is
    # of the latest installation of that ServiceName before it. $null for a row of
    # another action, and for one whose record does not give its names.
    # -Occurrences and -RecordsByKind: over all records. -Index:
    # Get-ServiceInstallIndex's, made here where not given. A List[object], an
    # entry a row. Pure.
    param($Rows, $Occurrences, $RecordsByKind, [object[]]$BroaderActions, [hashtable]$HostClock, [hashtable]$Index = $null)
    if ($null -eq $Index) { $Index = Get-ServiceInstallIndex -Occurrences $Occurrences -RecordsByKind $RecordsByKind -BroaderActions $BroaderActions -HostClock $HostClock }

    # What a start's names find, once for each installation of Windows, name and
    # key name (Find-ServiceInstallOfName).
    $found = [System.Collections.Generic.Dictionary[string, hashtable]]::new([StringComparer]::OrdinalIgnoreCase)
    $entries = [System.Collections.Generic.List[object]]::new()
    foreach ($row in $Rows) {
        $entries.Add($null)
        $start = $null
        foreach ($record in $row['Records']) {
            if ($record['Kinds'] -ccontains 'System 7036 where param2 is running' -or $record['Kinds'] -ccontains 'System 7009') { $start = $record; break }
        }
        if ($null -eq $start) { continue }
        $key = ''
        if ($start['Kinds'] -ccontains 'System 7009') {
            $name = $start['Fields']['param2']
        } else {
            $name = $start['Fields']['param1']
            $binary = $start['Fields']['Binary']
            if ($binary -is [string]) { $key = $CompiledHelperTypes['ServiceFile']::NameIn($binary) }
            if ($key.Length -eq 0) { continue }
        }
        if ($name -isnot [string] -or $name.Length -eq 0) { continue }

        $of = $start['Installation'] + "`n"
        $asked = $of + $name + "`n" + $key
        if (-not $found.ContainsKey($asked)) {
            $found[$asked] = Find-ServiceInstallOfName -Of $of -Name $name -Key $key -ByName $Index['ByName'] -ByKey $Index['ByKey'] -Undated $Index['Undated']
        }
        $ofName = $found[$asked]
        if ($null -eq $ofName['Order'] -and -not $ofName['IsUndated']) {
            $entries[$entries.Count - 1] = @{ NotTied = $ServiceNotTied['NotInstalled']; OrderNotTold = $false }
        } elseif ($ofName['IsUndated'] -or $start['OrderTicks'] -lt 0) {
            $entries[$entries.Count - 1] = @{ NotTied = $ServiceNotTied['OrderNotTold']; OrderNotTold = $true }
        } else {
            $began = New-PlacedRecord -Record $start -HostClock $HostClock
            $entries[$entries.Count - 1] = Get-ServiceInstallEntry -Near (Select-PlacedNear -Order $ofName['Order'] -Placed $began) -Began $began -Of $of -Key $key `
                -Names $ofName['Names'] -Changes $Index['Changes'] -HostClock $HostClock
        }
    }
    return ,$entries
}

function Set-ServiceStartNotDetermined {
    # After the attribution by the accounts the records name (Invoke-RowAccount):
    # a service's start that no installation is tied to has the reason
    # Find-ServiceInstall gave, in place of the note of $NotDeterminedActions.
    param([hashtable]$Run)
    $reasons = $Run['ServiceStartNotTied']
    if ($null -eq $reasons) { return }
    foreach ($row in $Run['Rows']) {
        $id = $row['Records'][0]['Id']
        if ($row['AttributionBasis'] -ceq 'not determined' -and $reasons.ContainsKey($id)) { $row['AttributionNote'] = $reasons[$id] }
    }
}

function Add-ServiceStart {
    # Puts on the row of a service's stop (System 7036) the start that the stop
    # ended, as src\ServiceStates.cs finds it in the same log, and returns the
    # number of rows that took one. Where the log does not show it, or a start
    # of Windows lies between, the row says nothing of it.
    param($Rows, $RecordsByKind, [hashtable]$HostClock)
    $states = $CompiledHelperTypes['ServiceStates']::new($RecordsByKind, [System.Threading.CancellationToken]::None)
    $stateKind = $CompiledHelperTypes['ServiceStates']::StateKind
    $rowCount = 0
    foreach ($row in $Rows) {
        foreach ($record in $row['Records']) {
            if ($record['Kinds'] -cnotcontains $stateKind) { continue }
            $start = $states.StartOf($record)
            if ($null -eq $start -or $null -eq $start['Time']) { continue }
            Add-RowCrossReference -Row $row -Entry @{
                Record = $start; RecordKind = $stateKind; Via = $ServiceStartOfStop['Via']; Brings = $NoStrings; Label = $ServiceStartOfStop['Label']
                Time = Get-RecordTime -Record $start -RecordKind $stateKind -Field 'TimeCreated' -UtcFields $HostClock['UtcFields']
            }
            $rowCount++
            break
        }
    }
    return $rowCount
}

function Add-RowCrossReference {
    # Puts one entry of CrossReferences on a row, with its caveat where the
    # record it cites is outside the date window.
    param([hashtable]$Row, [hashtable]$Entry)
    $Row['CrossReferences'] = [object[]]($Row['CrossReferences'] + $Entry)
    if ($Entry['Record']['Placement'] -ceq 'Outside') {
        Add-RowCaveat -Row $Row -Caveat 'record: outside the date window, used for {}'.Replace('{}', $Entry['Via'])
    }
}

function Get-CrossReferenceLogLine {
    # A line of run.log's Cross-refs: the rows that took a value, and where
    # there are any, those whose pair could not be told. Pure.
    param([string]$Name, [int]$RowCount, [int]$NotSettledCount)
    $line = '{0}, rows: {1}' -f $Name, $RowCount
    if ($NotSettledCount -gt 0) { $line += ', not settled: {0}' -f $NotSettledCount }
    return $line
}

function Invoke-CrossReference {
    # The step 'taking values from other actions': on each row the entries of
    # $CrossReferences, on the row of a task's run, or of a task that did not
    # start, then the task's creation or last change, on the row of an update who
    # most likely made it (Find-LikelyChange), on the row of a service's
    # start, or of one that timed out, its installation, on the row of a
    # service's stop the time of its start, for each 4688 a row holds the
    # creator's own start record, which brings no value: it is there to be
    # tested and cited, on the row of a program's start what that is put down
    # by, a task, a service or an account (Find-StartOrigin), and on the row of
    # a program's run its uses in a period (Invoke-UseJoin). What it could not
    # settle is counted in $Run.NotSettled.
    param([hashtable]$Run)
    $rows = $Run['Rows']
    if ($rows.Count -eq 0) { return }
    $identifierRows = Group-TableRow -Rows $IdentifierValues -Field 'Identifier'
    $logLines = [System.Collections.Generic.List[string]]::new()
    foreach ($reference in $CrossReferences) {
        $notSettled = [System.Collections.Generic.List[object]]::new()
        $entries = Get-CrossReference -Rows $rows -Reference $reference -RecordsByKind $Run['RecordsByKind'] `
            -IdentifierValues $identifierRows -HostClock $Run['HostClock'] -NotSettled $notSettled
        $Run.NotSettled[$reference['Name']] = $notSettled.Count
        $rowCount = 0
        for ($i = 0; $i -lt $rows.Count; $i++) {
            if ($null -eq $entries[$i]) { continue }
            Add-RowCrossReference -Row $rows[$i] -Entry $entries[$i]
            $rowCount++
        }
        $logLines.Add((Get-CrossReferenceLogLine -Name $reference['Name'] -RowCount $rowCount -NotSettledCount $notSettled.Count))
    }

    $besideSeconds = Get-TaskBesideSeconds -JoinRules $JoinRules
    $rowCount = 0
    $notToldCount = 0
    if ($null -ne $Run['SpanOccurrences']) {
        $entries = Find-TaskChange -Rows $rows -Occurrences $Run['SpanOccurrences'] -BesideSeconds $besideSeconds -HostClock $Run['HostClock']
        for ($i = 0; $i -lt $rows.Count; $i++) {
            if ($null -eq $entries[$i]) { continue }
            if ($entries[$i]['OrderNotTold']) {
                if ($rows[$i]['Actions'] -ccontains 'scheduled task ran') { $rows[$i]['TaskChangeNotTold'] = $true; $notToldCount++ }
                continue
            }
            Add-RowCrossReference -Row $rows[$i] -Entry $entries[$i]
            $rows[$i]['NamedBy'] = $entries[$i]['NamedBy']
            $rowCount++
        }
        $likely = Find-LikelyChange -Changes (Get-TaskChangeList -Occurrences $Run['SpanOccurrences'] -HostClock $Run['HostClock']) `
            -Occurrences $Run['SpanOccurrences'] -BesideSeconds $besideSeconds -HostClock $Run['HostClock']
        foreach ($row in $rows) {
            if ($likely.Contains($row['Records'][0]['Id'])) { $row['NamedBy'] = @{ Record = $row['Records'][0]; Field = 'UserName'; Likely = $LikelyChangeNotes['Change'] } }
        }
    }
    $Run.NotSettled['a task''s creation or last change'] = $notToldCount
    $logLines.Add((Get-CrossReferenceLogLine -Name 'task''s creation or last change' -RowCount $rowCount -NotSettledCount $notToldCount))

    $rowCount = 0
    $notToldCount = 0
    $notTied = [System.Collections.Generic.Dictionary[int, string]]::new() # by the Id of a start's record
    $installIndex = $null
    if ($null -ne $Run['SpanOccurrences']) {
        $installIndex = Get-ServiceInstallIndex -Occurrences $Run['SpanOccurrences'] -RecordsByKind $Run['RecordsByKind'] -BroaderActions $BroaderActions -HostClock $Run['HostClock']
        $entries = Find-ServiceInstall -Rows $rows -Occurrences $Run['SpanOccurrences'] -RecordsByKind $Run['RecordsByKind'] `
            -BroaderActions $BroaderActions -HostClock $Run['HostClock'] -Index $installIndex
        for ($i = 0; $i -lt $rows.Count; $i++) {
            if ($null -eq $entries[$i]) { continue }
            if ($entries[$i]['NotTied']) {
                $notTied[$rows[$i]['Records'][0]['Id']] = $entries[$i]['NotTied']
                if ($entries[$i]['OrderNotTold']) { $notToldCount++ }
                continue
            }
            Add-RowCrossReference -Row $rows[$i] -Entry $entries[$i]
            $rowCount++
        }
    }
    $Run.ServiceStartNotTied = $notTied
    $Run.NotSettled['a service''s installation'] = $notToldCount
    $logLines.Add((Get-CrossReferenceLogLine -Name 'service''s installation' -RowCount $rowCount -NotSettledCount $notToldCount))

    $rowCount = Add-ServiceStart -Rows $rows -RecordsByKind $Run['RecordsByKind'] -HostClock $Run['HostClock']
    $logLines.Add((Get-CrossReferenceLogLine -Name 'start that a service''s stop ended' -RowCount $rowCount -NotSettledCount 0))

    $starts = [System.Collections.Generic.List[object]]::new()
    if ($Run['RecordsByKind'].ContainsKey('Security 4688')) { $starts = $Run['RecordsByKind']['Security 4688'] }
    $notSettled = [System.Collections.Generic.List[object]]::new()
    $parentById = [System.Collections.Generic.Dictionary[int, object]]::new() # what is put down by its parent takes a path in another letter case too
    $creators = Find-CreatorStart -Starts $starts -HostClock $Run['HostClock'] -NotSettled $notSettled -OtherCase $parentById
    $Run.NotSettled['a process''s creator'] = $notSettled.Count
    $creatorById = [System.Collections.Generic.Dictionary[int, object]]::new()
    for ($i = 0; $i -lt $starts.Count; $i++) {
        if ($null -ne $creators[$i]) {
            $creatorById[$starts[$i]['Id']] = $creators[$i]
            $parentById[$starts[$i]['Id']] = $creators[$i]
        }
    }
    $rowCount = 0
    foreach ($row in $rows) {
        $cited = $false
        foreach ($record in $row['Records']) {
            if (-not $creatorById.ContainsKey($record['Id'])) { continue }
            Add-RowCrossReference -Row $row -Entry @{
                Record = $creatorById[$record['Id']]; RecordKind = 'Security 4688'; Via = 'creator'; Brings = $NoStrings
            }
            $cited = $true
        }
        if ($cited) { $rowCount++ }
    }
    $logLines.Add((Get-CrossReferenceLogLine -Name 'creator''s start record' -RowCount $rowCount -NotSettledCount $notSettled.Count))

    $counts = @{ Rows = 0; NotTold = 0; NamedRows = 0; AutostartRows = 0 }
    if ($null -ne $installIndex) {
        $windowsFolders = @{
            current = [string]$Run['HostFacts']['SystemRoot']
            previous = [string](Get-PreviousSystemRoot -Readings $Run['HiveReadings'] -Records $Run['HiveRecords'])
        }
        # Not known: Windows' default, as for a program's path (src\ProgramPath.cs).
        foreach ($installation in 'current', 'previous') {
            $windowsFolders[$installation] = $windowsFolders[$installation].TrimEnd('\')
            if ($windowsFolders[$installation].Length -eq 0) { $windowsFolders[$installation] = 'C:\Windows' }
        }
        $logons = [System.Collections.Generic.List[object]]::new()
        if ($Run['RecordsByKind'].ContainsKey('Security 4624')) { $logons = $Run['RecordsByKind']['Security 4624'] }
        if ($null -eq $Run['ComputerAccountSids']) { $Run.ComputerAccountSids = Get-ComputerAccountSid -RecordsByKind $Run['RecordsByKind'] }
        $originById = Find-StartOrigin -Occurrences $Run['SpanOccurrences'] -Index $installIndex -ParentById $parentById -BesideSeconds $besideSeconds `
            -WindowsFolders $windowsFolders -HostClock $Run['HostClock'] -Logons $logons -ComputerSids $Run.ComputerAccountSids -AutostartStarts $Run.AutostartStarts
        $counts = Add-StartOrigin -Rows $rows -OriginById $originById -NotTied $notTied `
            -StartActions ([System.Collections.Generic.HashSet[string]]::new([string[]]@((Get-ActionAndNarrower -Action 'process created' -BroaderActions $BroaderActions); 'autostart entry ran'; 'autostart entry tried')))
    }
    $Run.NotSettled['what started a program'] = $counts['NotTold']
    $logLines.Add((Get-CrossReferenceLogLine -Name 'start by a task or a service' -RowCount $counts['Rows'] -NotSettledCount $counts['NotTold']))
    $logLines.Add((Get-CrossReferenceLogLine -Name 'start by an autostart entry that is no user''s own' -RowCount $counts['AutostartRows'] -NotSettledCount 0))
    $logLines.Add((Get-CrossReferenceLogLine -Name 'start by an account a record names' -RowCount $counts['NamedRows'] -NotSettledCount 0))

    $logLines.Add(('use in a period, rows: {0}' -f (Add-UseCrossReference -Rows $rows -UsesOfRun $Run['UsesOfRun'] -UtcFields $Run['HostClock']['UtcFields'] -OfTaskRuns $Run['UsesOfTaskRuns'])))
    Write-RunLogField 'Cross-refs' ($logLines -join "`n")
}

function Invoke-SrumAccount {
    # The step 'taking accounts from SRUM': on each row of a process's start
    # that no event or BAM value is part of, so that nothing says what account
    # the program ran as, the SID SRUM's application timeline gives, as a
    # cross-reference to the row of SRUM's it is from. Only where one row's
    # period holds the start and every row of that program, in every database
    # of the input, is of that one account: SRUM names a program by its file
    # name alone, and the period by itself gave wrong accounts. So a database
    # that did not pass ends the step: a row it lost could be another account's.
    # It is never the account the row is put down to. What was given, and why
    # not, is in the run log.
    param([hashtable]$Run)
    $databases = @($Run.FilesToRead | Where-Object { $_.Role -ceq 'SRUM database' })
    if ($databases.Count -eq 0) { return }
    $notPassed = @($databases | Where-Object {
            $database = $_
            @($Run.FileOutcomes | Where-Object { [object]::ReferenceEquals($_.File, $database) -and $_.Status -ceq 'PASS' }).Count -eq 0
        })
    if ($notPassed.Count -gt 0) {
        Write-RunLogField 'SRUM accounts' (@("none taken: a row SrumECmd lost could be another account's",
                ('databases not passed: {0} of {1}' -f (Format-Count $notPassed.Count), (Format-Count $databases.Count))) -join "`n")
        return
    }

    $starts = [System.Collections.Generic.List[object]]::new() # each @{ Row; Name }
    $names = [System.Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
    $counts = [ordered]@{
        'given one, by its file name alone' = 0
        'not given, its file name or its time in UTC not known' = 0
        'not given, no row of it in SRUM names an account' = 0
        'not given, its rows in SRUM are of several accounts' = 0
        'not given, its rows in SRUM are of an OpenSSH connection''s own account' = 0
        'not given, no row''s period holds the start' = 0
    }
    foreach ($row in $Run['Rows']) {
        if ($row['Actions'] -cnotcontains 'process created') { continue }
        $prefetchRun = $null
        $isSaid = $false
        foreach ($record in $row['Records']) {
            if ($record['EventId'] -ge 0 -or $record['Kinds'] -ccontains 'BAM value') { $isSaid = $true }
            elseif ($null -eq $prefetchRun -and $record['Kinds'] -ccontains 'Prefetch run') { $prefetchRun = $record }
        }
        if ($isSaid -or $null -eq $prefetchRun) { continue }
        $name = Get-StartFileName -Fields $prefetchRun['Fields']
        if ($name.Length -eq 0 -or $null -eq $row['Time'] -or -not $row['TimeKnownUtc']) { $name = '' } else { $null = $names.Add($name) }
        $starts.Add(@{ Row = $row; Name = $name })
    }

    $useOf = Get-SrumUseByProgram -Records $Run.ToolRecords['SrumECmd'] -Names $names
    foreach ($start in $starts) {
        if ($start['Name'].Length -eq 0) { $counts['not given, its file name or its time in UTC not known']++; continue }
        if (-not $useOf.ContainsKey($start['Name'])) { $counts['not given, no row of it in SRUM names an account']++; continue }
        $program = $useOf[$start['Name']]
        if ($program['Several']) { $counts['not given, its rows in SRUM are of several accounts']++; continue }
        if ($program['Sid'].StartsWith($SrumUse['ConnectionSid'], [StringComparison]::OrdinalIgnoreCase)) {
            $counts['not given, its rows in SRUM are of an OpenSSH connection''s own account']++
            continue
        }
        $use = Find-SrumUseAt -Uses $program['Uses'] -Time $start['Row']['Time']
        if ($null -eq $use) { $counts['not given, no row''s period holds the start']++; continue }
        $fields = [System.Collections.Generic.Dictionary[string, object]]::new()
        $fields[$SrumUse['SidField']] = $use['Values']['Sid']
        # No record of $Run.Records, so it has no place there.
        $record = New-KeptRecord -Id -1 -Kinds $SrumUse['RecordKind'] -Fields $fields -File $use['File'] -OutputFile $use['OutputFile'] -Line $use['Line']
        Add-RowCrossReference -Row $start['Row'] -Entry @{
            Record = $record; RecordKind = $SrumUse['RecordKind']; Via = $SrumUse['Via']; Brings = [string[]]@($SrumUse['SidField'])
        }
        $counts['given one, by its file name alone']++
    }

    $Run.SrumAccounts = $counts['given one, by its file name alone']
    $lines = @('starts whose records give no account they ran as: {0}' -f (Format-Count $starts.Count))
    foreach ($count in $counts.GetEnumerator()) { if ($count.Value -gt 0) { $lines += '{0}: {1}' -f $count.Key, (Format-Count $count.Value) } }
    Write-RunLogField 'SRUM accounts' ($lines -join "`n")
}
