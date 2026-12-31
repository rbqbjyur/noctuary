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
    # -NotSettled as Find-LatestBefore has it. Else pure.
    param($Starts, [hashtable]$HostClock, $NotSettled = $null)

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
    # 140 names). A change that only a 106 or 140 shows takes the 4698 or 4702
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
        }
        $entries[$entries.Count - 1] = $entry
    }
    return ,$entries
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
    # start, then the task's creation or last change, for each 4688 a row
    # holds the creator's own start record, which brings no value: it is there
    # to be tested and cited, and on the row of a program's run its uses in a
    # period (Invoke-UseJoin). What it could not settle is counted in
    # $Run.NotSettled.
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
            $rowCount++
        }
    }
    $Run.NotSettled['a task''s creation or last change'] = $notToldCount
    $logLines.Add((Get-CrossReferenceLogLine -Name 'task''s creation or last change' -RowCount $rowCount -NotSettledCount $notToldCount))

    $starts = [System.Collections.Generic.List[object]]::new()
    if ($Run['RecordsByKind'].ContainsKey('Security 4688')) { $starts = $Run['RecordsByKind']['Security 4688'] }
    $notSettled = [System.Collections.Generic.List[object]]::new()
    $creators = Find-CreatorStart -Starts $starts -HostClock $Run['HostClock'] -NotSettled $notSettled
    $Run.NotSettled['a process''s creator'] = $notSettled.Count
    $creatorById = [System.Collections.Generic.Dictionary[int, object]]::new()
    for ($i = 0; $i -lt $starts.Count; $i++) {
        if ($null -ne $creators[$i]) { $creatorById[$starts[$i]['Id']] = $creators[$i] }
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

    $logLines.Add(('use in a period, rows: {0}' -f (Add-UseCrossReference -Rows $rows -UsesOfRun $Run['UsesOfRun'] -UtcFields $Run['HostClock']['UtcFields'])))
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
