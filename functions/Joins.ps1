# SPDX-License-Identifier: 0BSD
# Copyright (C) 2026 by outis
#
# Functions of noctuary, read by noctuary.ps1; not a script to run.

# Stage 2: 2-joins/pairing
# Which records a rule ties (src\RecordPairing.cs).

function Split-ProgramPath {
    # A program's path as the volume in front and the rest: @{ Form; Volume;
    # Path }, Form how the volume is named (a drive, a device, a shadow copy,
    # an ID, SYSVOL), or $null with no volume in front (src\ProgramPath.cs).
    # -WindowsFolder: what Windows' own variable stands for, Windows' default
    # where that is ''. Pure.
    param([string]$Value, [string]$WindowsFolder)
    $path = $CompiledHelperTypes['ProgramPath']::Read($Value, $WindowsFolder)
    if ($null -eq $path) { return $null }
    return @{ Form = $path.Form; Volume = $path.Volume; Path = $path.Path }
}

function Test-VolumeAgree {
    # Whether two paths alike after the volume (Split-ProgramPath) can be on
    # one (src\ProgramPath.cs). Pure.
    param([string]$One, [string]$Other, [string]$WindowsFolder)
    return $CompiledHelperTypes['ProgramPath']::VolumesAgree($One, $Other, $WindowsFolder)
}

function ConvertTo-ComparedValue {
    # A field's value as a rule compares it ($JoinRules' Compare), so that two
    # tie where the texts are the same, case and all; $null: it ties nothing
    # (src\ComparedValue.cs). -WindowsFolder: Split-ProgramPath's. Pure.
    param([string]$Value, [string]$Compare, [string]$WindowsFolder)
    return $CompiledHelperTypes['ComparedValue']::Read($Value, $Compare, $WindowsFolder)
}

function Find-PairedRecord {
    # The candidates one rule ties to each seed. -Rule: a row of $JoinRules or
    # $CrossReferences, or of $TakenInRules with what those have and it leaves
    # out; -SeedSide: which side of it the seeds are, 'left' or
    # 'right'. -IdentifierValues: $IdentifierValues by Identifier.
    # @{ Partners; Distances; Undetermined }, an entry a seed: object[] of a
    # List of records (Choice 'nearest' one, 'every' all, nearest first) or
    # $null; long[], ticks to the nearest partner (of several, the smallest),
    # -1 with none; bool[], whether an order or a distance that cannot be told
    # kept a candidate out. BothWays, SoleCandidate, Candidate and ShownOn are
    # not applied here. -WindowsFolder: the host's, '' where not known.
    # -LogFirstTimes: Get-LogFirstTime's, for LeftLogReachesBack.
    # -UnknownBootSeconds: a rule that compares logon IDs in one boot also ties
    # two records of one file, in no boot span either, whose times as written
    # are no further apart than that; below 0, none. A rule of one field
    # (src\PairingRule.cs) measures its times as written. The compiled
    # src\RecordPairing.cs. Pure.
    param(
        [System.Collections.Generic.List[object]]$Seeds, [System.Collections.Generic.List[object]]$Candidates, [hashtable]$Rule,
        [ValidateSet('left', 'right')][string]$SeedSide, [System.Collections.Generic.Dictionary[string, System.Collections.Generic.List[object]]]$IdentifierValues,
        [hashtable]$HostClock, [string]$WindowsFolder, [int]$UnknownBootSeconds = -1, $LogFirstTimes = $null
    )
    $pairing = $CompiledHelperTypes['RecordPairing']::new($IdentifierValues, $HostClock, $SameActSeconds, $WindowsFolder, $LogFirstTimes)
    return $pairing.Pair($Seeds, $Candidates, $Rule, ($SeedSide -ceq 'left'), $UnknownBootSeconds)
}

function Test-SeveralPlace {
    # Whether one time of a record has more than one place on the host's
    # clock, which was set back over it. Pure.
    param([hashtable]$Record, [string]$Field, [hashtable]$HostClock)
    return (Get-RecordPlace -Record $Record -RecordKind $Record['Kinds'][0] -Field $Field -HostClock $HostClock).Length -gt 1
}

# Stage 2: 2-joins/engine
# From event records to occurrences (ADR 0012): the records one action
# wrote, tied by $JoinRules alone (src\RecordJoiner.cs).

function Get-SpanAction {
    # The kinds of action joined over all records, not those in the date
    # window alone. What a logon session, a running period or an active window
    # rests on: those $WindowEdges names, a logon with every narrower kind, and
    # the three whose own logons open no logon session. And what a task's run
    # is put down by: its creation, change and deletion (Find-TaskChange). Pure.
    param([object[]]$Edges, [object[]]$BroaderActions)
    $actions = [System.Collections.Generic.HashSet[string]]::new()
    $null = $actions.Add('logon')
    do {
        $added = $false
        foreach ($pair in $BroaderActions) {
            if ($actions.Contains($pair['Broader']) -and $actions.Add($pair['Narrower'])) { $added = $true }
        }
    } while ($added)
    foreach ($edge in $Edges) { $null = $actions.Add($edge['Action']) }
    foreach ($name in @('session unlocked', 'remote desktop session reconnected', 'console session switched back to')) { $null = $actions.Add($name) }
    foreach ($name in @('scheduled task created', 'scheduled task updated', 'scheduled task deleted')) { $null = $actions.Add($name) }
    return ,$actions
}

function Format-NumberRun {
    # Whole numbers, ascending, each once, as '1, 3-5'. Pure.
    param([int[]]$Numbers)
    $runs = [System.Collections.Generic.List[string]]::new()
    for ($i = 0; $i -lt $Numbers.Count; $i++) {
        $from = $Numbers[$i]
        while ($i + 1 -lt $Numbers.Count -and $Numbers[$i + 1] -eq $Numbers[$i] + 1) { $i++ }
        if ($Numbers[$i] -eq $from) { $runs.Add([string]$from) } else { $runs.Add([string]$from + '-' + $Numbers[$i]) }
    }
    return $runs -join ', '
}

function Get-OneLogPath {
    # Which files are one event log read more than once: those that hold a
    # record of -Records in common (HeldAt). A Dictionary, each such file's
    # path in the input to one path for them all; no other file is in it. Pure.
    param($Records)
    $oneOf = [System.Collections.Generic.Dictionary[string, string]]::new([System.StringComparer]::Ordinal)
    foreach ($record in $Records) {
        if ($null -eq $record['HeldAt']) { continue }
        $one = $record['File']['InputPath']
        if ($oneOf.ContainsKey($one)) { $one = $oneOf[$one] }
        foreach ($place in $record['HeldAt']) {
            $path = $place['File']['InputPath']
            $joined = @($path)
            # All that were one with this file are one with the others now.
            if ($oneOf.ContainsKey($path)) { $joined = @(foreach ($known in $oneOf.Keys) { if ([string]::Equals($oneOf[$known], $oneOf[$path], [StringComparison]::Ordinal)) { $known } }) }
            foreach ($known in $joined) { $oneOf[$known] = $one }
        }
    }
    return ,$oneOf
}

function Join-RecordPart {
    # Makes one record of each event written in parts ($RecordParts), before
    # anything reads the records' values: the lowest-numbered part there
    # stands for the event and alone stays in -RecordsByKind. Its Joined
    # field then holds the parts' texts put together, a value made here: no
    # one record has it, and each part's own stays in the tool's output, at
    # its OutputFile and Line. The other parts keep neither that field nor,
    # like the first, their number, and fall against the date window as the
    # first does. The parts of one event are of one log and one process
    # (Header/ProcessId): one file, or files that hold a record of the kind
    # in common (Get-OneLogPath), so that an event is whole whose parts lie
    # in two partly overlapping copies of a log. Of a number met twice the
    # first record gives the text. A record without the fields, or whose
    # event has no total over 1, is left as it is. Returns a Dictionary[int,
    # object], the first part's Id to @{ Others; Caveat }: the other parts'
    # records, object[], for src\RecordJoiner.cs, and '' where each part is there
    # once.
    param($RecordsByKind, [object[]]$RecordParts)
    $joined = [System.Collections.Generic.Dictionary[int, object]]::new()
    $laterParts = [System.Collections.Generic.HashSet[int]]::new()
    $kinds = [System.Collections.Generic.HashSet[string]]::new()
    foreach ($row in $RecordParts) {
        if (-not $RecordsByKind.ContainsKey($row['RecordKind'])) { continue }
        # Each event's parts: their numbers, ascending, to their records.
        $partsOf = [System.Collections.Generic.Dictionary[string, object]]::new()
        $oneLog = Get-OneLogPath -Records $RecordsByKind[$row['RecordKind']]
        foreach ($record in $RecordsByKind[$row['RecordKind']]) {
            $fields = $record['Fields']
            $values = @(foreach ($name in @($row['WholeBy'], $row['Number'], $row['Total'], $row['Joined'])) {
                if ($fields.ContainsKey($name) -and $fields[$name] -is [string]) { $fields[$name] }
            })
            if ($values.Count -ne 4 -or $values[0].Length -eq 0) { continue }
            if ($values[1] -cnotmatch '^[0-9]{1,9}\z' -or $values[2] -cnotmatch '^[0-9]{1,9}\z') { continue }
            $process = ''
            if ($fields.ContainsKey('Header/ProcessId')) { $process = $fields['Header/ProcessId'] }
            $log = $record['File']['InputPath']
            if ($oneLog.ContainsKey($log)) { $log = $oneLog[$log] }
            $key = @($log, $process, $values[0]) -join "`n"
            if (-not $partsOf.ContainsKey($key)) {
                $partsOf[$key] = @{
                    ByNumber = [System.Collections.Generic.SortedDictionary[int, System.Collections.Generic.List[object]]]::new()
                    Totals   = [System.Collections.Generic.SortedSet[int]]::new()
                }
            }
            $byNumber = $partsOf[$key]['ByNumber']
            $number = [int]$values[1]
            if (-not $byNumber.ContainsKey($number)) { $byNumber[$number] = [System.Collections.Generic.List[object]]::new() }
            $byNumber[$number].Add($record)
            $null = $partsOf[$key]['Totals'].Add([int]$values[2])
        }

        foreach ($one in $partsOf.Values) {
            # Every total 1: whole events, one record each.
            if ($one['Totals'].Max -lt 2) { continue }
            $records = [System.Collections.Generic.List[object]]::new()
            $texts = [System.Collections.Generic.List[string]]::new()
            $repeated = [System.Collections.Generic.List[int]]::new()
            foreach ($entry in $one['ByNumber'].GetEnumerator()) {
                $records.AddRange($entry.Value)
                $texts.Add($entry.Value[0]['Fields'][$row['Joined']])
                if ($entry.Value.Count -gt 1) { $repeated.Add($entry.Key) }
            }
            $numbers = [int[]]@($one['ByNumber'].Keys)
            $totals = [int[]]@($one['Totals'])
            $caveat = ''
            if ($totals.Count -ne 1 -or $repeated.Count -gt 0 -or $numbers.Count -ne $totals[0] -or
                $numbers[0] -ne 1 -or $numbers[$numbers.Count - 1] -ne $totals[0]) {
                $there = (Format-NumberRun -Numbers $numbers) + ' of ' + ($totals -join ' or ')
                if ($repeated.Count -gt 0) { $there += '; ' + (Format-NumberRun -Numbers $repeated.ToArray()) + ' more than once' }
                $caveat = 'record: joined from the parts that are there (' + $row['Joined'] + ': ' + $there + ')'
            }

            $first = $records[0]
            $records.RemoveAt(0)
            $first['Fields'][$row['Joined']] = $texts -join ''
            $null = $first['Fields'].Remove($row['Number'])
            foreach ($part in $records) {
                $null = $part['Fields'].Remove($row['Joined'])
                $null = $part['Fields'].Remove($row['Number'])
                $part['Placement'] = $first['Placement']
                $part['PartOf'] = $first['Id']
                $null = $laterParts.Add($part['Id'])
                foreach ($kind in $part['Kinds']) { $null = $kinds.Add($kind) }
            }
            $joined[$first['Id']] = @{ Others = $records.ToArray(); Caveat = $caveat }
        }
    }
    foreach ($kind in $kinds) {
        $kept = [System.Collections.Generic.List[object]]::new()
        foreach ($record in $RecordsByKind[$kind]) { if (-not $laterParts.Contains($record['Id'])) { $kept.Add($record) } }
        $RecordsByKind[$kind] = $kept
    }
    return $joined
}

function Get-LogFirstTime {
    # When each event log begins: a Dictionary, its path in the input to its
    # first record's time, UTC, by EvtxECmd's console, so whatever events are
    # read; a log whose first time that does not give is left out. Pure.
    param($EventLogOutputs)
    $firstTimes = [System.Collections.Generic.Dictionary[string, object]]::new([System.StringComparer]::Ordinal)
    foreach ($output in $EventLogOutputs) {
        foreach ($fileOutput in $output['FileOutputs']) {
            $first = ConvertFrom-ToolTimeText -Text $fileOutput['FirstTimeText']
            if ($null -ne $first) { $firstTimes[$fileOutput['File']['InputPath']] = $first }
        }
    }
    return ,$firstTimes
}

function Invoke-RecordJoin {
    # The step 'joining the records': each kind of action's occurrences in the
    # date window, those of Get-SpanAction over all records, and what each
    # join rule tied and left apart. The actions others are written at go
    # first, over all records, since a start outside the window places a
    # crash inside it.
    param([hashtable]$Run)
    # Nothing to join while no step has read the records.
    if ($null -eq $Run.RecordsByKind -or $null -eq $Run.HostClock) { return }
    # After the host's clock, which fills RecordsByKind anew from every record.
    $parts = Join-RecordPart -RecordsByKind $Run.RecordsByKind -RecordParts $RecordParts
    $pairing = $CompiledHelperTypes['RecordPairing']::new((Group-TableRow -Rows $IdentifierValues -Field 'Identifier'), $Run.HostClock, $SameActSeconds,
        [string]$Run.HostFacts['SystemRoot'], (Get-LogFirstTime -EventLogOutputs $Run.EventLogOutputs))
    $joiner = $CompiledHelperTypes['RecordJoiner']::new($Run.RecordsByKind, (Group-TableRow -Rows $Run.HeldTraces -Field 'Action'),
        (Group-TableRow -Rows $JoinRules -Field 'Action'), @($WrittenAt), $pairing, $Run.HostFacts['Release'], $UnknownBootSeconds)
    $stop = [System.Threading.CancellationToken]::None
    if ($null -ne $Run.Progress.Stop) { $stop = $Run.Progress.Stop.Token }
    $counts = $Run.Progress.Counts
    if ($null -eq $counts) { $counts = [long[]]@(0, 0) }
    $joined = $joiner.Join(@($ActionKinds | Sort-Object -Property { $_['Place'] } | ForEach-Object { $_['Name'] }), @($EitherActionRecords),
        (Get-SpanAction -Edges $WindowEdges -BroaderActions $BroaderActions), ($null -ne $Run.DateWindow), $counts, $stop)
    $Run.Occurrences = $joined.Occurrences
    $Run.SpanOccurrences = $joined.SpanOccurrences
    $Run.JoinRuleCounts = $joined.JoinRuleCounts
    $Run.PairsLeftApart = $joined.PairsLeftApart
    Write-JoinRecord -RuleCounts $Run.JoinRuleCounts -PairsLeftApart $Run.PairsLeftApart
    if ($parts.Count -eq 0) { return }
    $CompiledHelperTypes['RecordJoiner']::AddParts($Run.Occurrences, $parts)
    $partRecords = $parts.Count
    $notWhole = 0
    foreach ($one in $parts.Values) {
        $partRecords += $one['Others'].Count
        if ($one['Caveat'] -cne '') { $notWhole++ }
    }
    Write-RunLogField 'Parts joined' ('{0} records to {1} events; {2} not of each part once' -f (Format-Count $partRecords), (Format-Count $parts.Count), (Format-Count $notWhole))
}

function Write-JoinRecord {
    # The run log's lines on the joins: each rule's ties, then the records
    # left apart, by reason and rule.
    param($RuleCounts, $PairsLeftApart)
    $ties = 0
    $lines = @(foreach ($rule in $RuleCounts.Keys) {
        $ties += $RuleCounts[$rule]
        if ($RuleCounts[$rule] -gt 0) { '{0}: {1}' -f $rule, (Format-Count $RuleCounts[$rule]) }
    })
    Write-RunLogField 'Joins' ((@('{0} ties, by {1} of {2} join rules' -f (Format-Count $ties), $lines.Count, $RuleCounts.Count) + $lines) -join "`n")
    if ($PairsLeftApart.Count -eq 0) { return }
    $lines = @(foreach ($reason in ($PairsLeftApart | Group-Object -Property { $_['Why'] })) {
        '{0}: {1}' -f $reason.Name, (Format-Count $reason.Count)
        foreach ($rule in ($reason.Group | Group-Object -Property { $_['Rule'] })) { '  {0}: {1}' -f $rule.Name, (Format-Count $rule.Count) }
    })
    Write-RunLogField 'Left apart' ($lines -join "`n")
}
