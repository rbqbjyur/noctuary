# SPDX-License-Identifier: 0BSD
# Copyright (C) 2026 by outis
#
# Functions of noctuary, read by noctuary.ps1; not a script to run.

# Stage 3: 3-evaluator/forms

# Stage 3: 5-overview
# The overview's columns (ADR 0011).
$OverviewColumns = @('Section', 'Item', 'Value', 'Count', 'Rests on')

# The most lines of Other hosts; only the least telling lines are cut.
$OtherHostLinesShown = 40

# The actions, and those narrower, whose lines of Other hosts name the account
# acted on, not who acted: whom a logon was tried for, whose credentials were
# used. By action, the words before the names, as JSON Lines has them for key.
$ActedOnAccountWords = @{
    'logon refused'             = 'Accounts tried'
    'explicit credentials used' = 'Credentials of'
}

# Two choices of noctuary's own for the section Searched. A kind of record of
# which none was read is named where at least so many indicators read it.
$MainKindIndicators = 10

# A log is named where its first record is later than its folder's earliest, or
# its last is earlier than its folder's latest, by more than this: nothing it
# would show of the time before, or after, is there, and that is no sign that
# nothing happened. A day, since a log that is quiet overnight is ordinary.
$LogSpanDiffersBy = [TimeSpan]::FromDays(1)

# What a caveat means for the rows that carry it, in one clause, for the
# overview's Warnings: Holds, a part of the caveat's text; the first row whose
# Holds the caveat has gives Means.
$CaveatMeanings = @(
    @{ Holds = $RunBoxSignCaveat; Means = 'an indicator match on the row is of a command whose own time is not known; the caveat names it' }
    @{ Holds = 'join: rests on an identifier not known to be unique'; Means = 'a record joined to the row may be of another action' }
    @{ Holds = 'join: not shown on this release'; Means = 'the row''s records are joined by a rule shown on other releases of Windows alone' }
    @{ Holds = 'join: may be the same action as another row'; Means = 'one action may stand on two rows' }
    @{ Holds = 'record: joined from the parts that are there'; Means = 'a part of the record''s text is not in the input, so not on the row' }
    @{ Holds = 'record: recovered'; Means = 'the tool recovered a record of the row: it was not among the live records of its log or hive' }
    @{ Holds = 'record: may repeat a record of'; Means = 'one record held by two files may stand on two rows' }
    @{ Holds = 'record: its Prefetch file holds this run time'; Means = 'the program may have been started more than once at that time' }
    @{ Holds = 'record: outside the date window'; Means = 'a value on the row comes from a record outside the date window' }
    @{ Holds = 'time: when the record was written; the action came before'; Means = 'the row stands later on the timeline than its action was' }
    @{ Holds = 'time: when the record was written; the action''s own time'; Means = 'the row may stand later on the timeline than its action was' }
    @{ Holds = 'no run shown'; Means = 'the row shows a program''s file in Amcache, not that the program ran, nor when the file came' }
    @{ Holds = 'or more other entries too, within 1 s'; Means = 'Windows wrote many of Amcache''s entries at once: the time is no sign of when the program ran' }
    @{ Holds = 'another record gives a program of this file name'; Means = 'another row can be of the same program' }
    @{ Holds = 'record: a shortcut goes by the'; Means = 'the row stands at the first time of a shortcut''s name: it can be of another file or folder than its path says' }
    @{ Holds = 'record: of another '; Means = 'the row is not of the file or folder that the shortcut names now: where this one lay is not known' }
    @{ Holds = 'record: most likely of another file of that name'; Means = 'the row is most likely not of the file that the shortcut names now: where this one lay is not known' }
    @{ Holds = 'of this path was sent to the Recycle Bin before this'; Means = 'the row can be of the restoring, or of another file or folder of that path' }
    @{ Holds = 'time: to the minute, its seconds are not recorded'; Means = 'the act came within the minute that begins at the row''s time' }
    @{ Holds = 'time: most likely that of enabling the content'; Means = 'the content may have been enabled later than the row''s time' }
    @{ Holds = 'time: of unknown zone'; Means = 'the time is as its source wrote it, not known to be UTC, so its place among the others is not sure' }
    @{ Holds = 'time: the Timestamp given is of unknown zone'; Means = 'the time up to which Defender removed its history is as its record wrote it, perhaps hours from UTC' }
    @{ Holds = 'time: the last write of the Run box''s key'; Means = 'each command on the row was opened at or before its time, not known when' }
    @{ Holds = 'time: kept on the date window''s margin'; Means = 'the action may lie outside the date window' }
    @{ Holds = 'time: began before the date window'; Means = 'the action''s start lies before the window: the action was under way when the window opens or, for a network logon or a Remote Desktop connection, may have been' }
    @{ Holds = 'time: ended after the date window'; Means = 'the action was still under way when the window closes' }
    @{ Holds = 'time: may have ended after the date window'; Means = 'the network logon''s logoff was written after the window closes: the logon, or the Remote Desktop connection it opened, had ended by then, perhaps before; or a use was last recorded in the minute the window closes in, and may have gone on after it' }
    @{ Holds = 'time: first recorded before the date window'; Means = 'the use went on into the window: its first record lies before it' }
    @{ Holds = 'time: may have begun before the date window'; Means = 'the use was first recorded in the window, and may have begun before it' }
    @{ Holds = 'time: last recorded after the date window'; Means = 'the use went on after the window closes' }
    @{ Holds = 'time: first recorded after the date window'; Means = 'the use came before its first record, which is after the window, and may lie in the window or after it' }
    @{ Holds = 'time: active windows taken by when the record was written'; Means = 'the accounts put forward were active when the record was written, perhaps not at the action' }
    @{ Holds = 'time: the host''s clock was set back over it'; Means = 'the time was on the clock more than once: the accounts put forward were active at any of the times it can be' }
    @{ Holds = $SetBackCaveat; Means = 'the row stands later on the timeline than rows of acts that came after it' }
    @{ Holds = 'account: active when the task was created or last changed'; Means = 'the accounts put forward are those who can have set the task up, not those active when it ran' }
    @{ Holds = 'account: not every one put forward was active at every attempt'; Means = 'the row stands for several attempts: an account put forward was active at one of them at least' }
    @{ Holds = $NetworkLogonAloneCaveat; Means = 'an account put forward may have held no more than a connection from another host, such as to a share' }
    @{ Holds = $ProgramCredentialsAloneCaveat; Means = 'an account put forward may never have signed in: its password was given to start a program, as with runas or at an elevation prompt' }
    @{ Holds = 'account: the record shows whose program asked'; Means = 'the account is the one the program that asked ran as (inferred from the record), whichever account''s credentials it gave: a person need not have done it' }
    @{ Holds = 'account: named as the process''s creator'; Means = 'whom a process start with a Target account names as its creator is known from other releases of Windows alone' }
    @{ Holds = $PasswordGiverCaveat; Means = 'the program ran as an account other than the one the row is put down to: its password was given, by that person or by someone else' }
    @{ Holds = $ServicePathAloneCaveat; Means = 'the start is that of a service at this path; that its installation is of this very service is not shown' }
    @{ Holds = 'active window: its account is not recorded'; Means = 'an account active then has no name in the records, so it is not among those put forward' }
    @{ Holds = 'active window: its start is not recorded'; Means = 'an account put forward may not have been active yet' }
    @{ Holds = 'active window: its end is not recorded'; Means = 'an account put forward may no longer have been active' }
    @{ Holds = 'active window: its end cannot be told'; Means = 'a logoff is in the input, but not whether it came after the logon: an account put forward may no longer have been active' }
    @{ Holds = 'active window: ended by a lock'; Means = 'an account put forward had locked its session just before' }
    @{ Holds = 'host: '; Means = 'which host the action came from, or reached, is open to that extent' }
    @{ Holds = ': may name the program that acted'; Means = 'an indicator on a program''s name was not tested there, so a match can have been missed' }
    @{ Holds = ': a program''s name stands in its text'; Means = 'an indicator on a program''s name was not tested there, so a match can have been missed' }
    @{ Holds = 'parent name not recorded'; Means = 'Sysmon could not name the parent: no sign of an unexpected one can match, and a detection rule that leaves out some parents can match for that alone' }
    @{ Holds = ': Windows makes this start itself'; Means = 'Windows can have made the start, but an intruder can make the same values: the match stands' }
    @{ Holds = ': a pattern was not tested to its end'; Means = 'an indicator was not tested whole there, so a match can have been missed' }
)

# MITRE's notice for ATT&CK's identifiers and names, as MITRE words it.
$AttackNotice = [string][char]0xA9 + ' 2026 The MITRE Corporation. This work is reproduced and distributed with the permission of The MITRE Corporation.'

function New-OverviewLine {
    # A line of the overview, a key a column. -Count: an int, or $null for a
    # line that counts nothing. -Members: the names behind Value, which the
    # JSON Lines form gives in its place; $null where it stands for none.
    # -Keys: what that form alone gives beside the columns, each under a key of
    # its own: an [ordered] dictionary, a text or a string[] a key.
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '',
        Justification = 'Makes a hashtable in memory; changes nothing outside it.')]
    param([string]$Section, [string]$Item, [string]$Value, $Count = $null, [string]$RestsOn, [string[]]$Members = $null, $Keys = $null)
    return @{ Section = $Section; Item = $Item; Value = $Value; Count = $Count; RestsOn = $RestsOn; Members = $Members; Keys = $Keys }
}

# Stage 3: 5-overview/matches
# The sections on what the rows show: each function gives one section's lines,
# in their order, and one line that says so where it has none. All pure. A
# table is given by its key (Group-TableRow), bar those a function walks.

function Get-RowGroupFact {
    # What the overview says of a group of rows: @{ Level; NotStated; Times;
    # First; Last; FirstTicks; Noise }. Level: their highest criticality cell;
    # NotStated: how many have the level 6 not stated. Times: 'first
    # ..., last ...' as the timeline writes a time, and on how many none was
    # determined; First, Last: each alone, '' with none.
    # FirstTicks: the first one's place in the timeline's order. Noise: how
    # many are in the noise file. A row of several actions runs to its last.
    # Pure.
    param($Rows)
    $runRow = $CompiledHelperTypes['AttemptRunRow']
    $level = $Rows[0]['Criticality']
    $first = $null; $last = $null; $noTime = 0; $noise = 0; $notStated = 0
    $firstTicks = [long]::MaxValue; $lastTicks = [long]-1
    foreach ($row in $Rows) {
        if ([string]::CompareOrdinal($row['Criticality'], $level) -lt 0) { $level = $row['Criticality'] }
        if ($row['Criticality'] -ceq '6 not stated') { $notStated++ }
        if ($row['DroppedBy'] -cne '') { $noise++ }
        if ($null -eq $row['Time']) { $noTime++; continue }
        # As the timeline has them (src\TimelineWriter.cs): a time of unknown zone before the same in UTC.
        $ticks = $row['Time'].Ticks * 2 + [int]$row['TimeKnownUtc']
        if ($ticks -lt $firstTicks) { $firstTicks = $ticks; $first = $row }
        $end = @{ Time = $row['Time']; KnownUtc = $row['TimeKnownUtc'] }
        $several = $runRow::RunOf($row)
        if ($null -ne $several) { $end = $several['Last']; $ticks = $end['Time'].Ticks * 2 + [int]$end['KnownUtc'] }
        if ($ticks -gt $lastTicks) { $lastTicks = $ticks; $last = $end }
    }
    $times = 'time not determined'
    $firstText = ''; $lastText = ''
    if ($null -ne $first) {
        $firstText = ConvertTo-TimeText -Time $first['Time'] -KnownUtc $first['TimeKnownUtc']
        $lastText = ConvertTo-TimeText -Time $last['Time'] -KnownUtc $last['KnownUtc']
        $times = 'first ' + $firstText + ', last ' + $lastText
        if ($firstText -ceq $lastText) { $times = 'first and last ' + $firstText }
        if ($noTime -gt 0) { $times += '; time not determined on ' + (Format-Count $noTime) }
    }
    return @{ Level = $level; NotStated = $notStated; Times = $times; First = $firstText; Last = $lastText; FirstTicks = $firstTicks; Noise = $noise }
}

function New-LevelKey {
    # The keys JSON Lines has of a group of rows: Level; First and Last, none
    # where no time was determined. -Fact: Get-RowGroupFact's. Pure.
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '',
        Justification = 'Makes a dictionary in memory; changes nothing outside it.')]
    param([string]$Level, [hashtable]$Fact)
    $keys = [ordered]@{ Level = $Level }
    if ($Fact['First'] -cne '') { $keys['First'] = $Fact['First']; $keys['Last'] = $Fact['Last'] }
    return $keys
}

function Get-ActWord {
    # What the rows that stand for several count: 'attempts', the word of their
    # kind ($FoldedKinds), or 'acts' where they are of more than one. Pure.
    param($Rows)
    $words = [System.Collections.Generic.HashSet[string]]::new()
    foreach ($row in $Rows) {
        if ($null -ne $row['Attempts']) { $null = $words.Add('attempts') }
        elseif ($null -ne $row['Repeats']) { $null = $words.Add($row['Repeats']['Kind']['Several']) }
    }
    if ($words.Count -ne 1) { return 'acts' }
    return @($words)[0]
}

function Format-ActCount {
    # What a line of the overview says where it counts actions and they are on
    # fewer rows: 'attempts counted, on 9 rows; '; '' where they are as many.
    # -Rows: the rows, by which the word is chosen. Pure.
    param([int]$Counted, $Rows)
    if ($Counted -eq $Rows.Count) { return '' }
    return (Get-ActWord -Rows $Rows) + ' counted, on ' + (Format-RowCount $Rows.Count) + '; '
}

function Get-IndicatorOrigin {
    # What a matched title rests on: 'Sigma rule by <author>', the author as
    # the rule gives it, or 'knowledge base (<grade>)'; several, each once,
    # where the title is of several indicators. -Keys: their keys, '' for a
    # condition over several actions. Pure.
    param($Keys, $Indicators, $DetectionRules, $RuleSets)
    $origins = [System.Collections.Generic.List[string]]::new()
    foreach ($key in $Keys) {
        if ($key -ceq '') {
            $origin = 'condition over several actions'
        } elseif ($Indicators[$key][0]['Rule'] -ceq '') {
            $origin = $Indicators[$key][0]['RestsOn'] + ' (' + $Indicators[$key][0]['Grade'] + ')'
        } else {
            $rule = $DetectionRules[$Indicators[$key][0]['Rule']][0]
            $origin = $RuleSets[$rule['Set']][0]['Words'] + ' by ' + $rule['Author']
        }
        if (-not $origins.Contains($origin)) { $origins.Add($origin) }
    }
    return $origins.ToArray() -join '; '
}

function Get-MatchLine {
    # Indicator matches: a line a title on the timeline's rows, by level, then
    # fewest rows first, so that many rows of one never hide a rare other. It
    # names a matched rule's author (ADR 0008), as Get-AutostartLine does. It
    # counts the attempts that meet it, where a row stands for several, and every
    # one of several actions alike, which all meet it; says on how many rows where
    # those are fewer, and gives those attempts' times. Last, all
    # that a sign is of where the Descriptor has only its title for it
    # ($DescriptorSignLength).
    # -Indicators by Indicator, -DetectionRules by Rule, -RuleSets by Set.
    param($Rows, $Indicators, $DetectionRules, $RuleSets)
    $titles = [System.Collections.Generic.Dictionary[string, object]]::new()
    $withCaseIndicator = $false
    foreach ($row in $Rows) {
        if ($row['Matches'].Count -eq 0 -or $row['DroppedBy'] -cne '') { continue }
        # The row's titles, each to the attempts that meet it, $null on a row that is not of several.
        $counted = [System.Collections.Generic.Dictionary[string, object]]::new()
        foreach ($match in $row['Matches']) {
            # Neither an indicator nor a condition: a case indicator, which has its own section.
            if ($match['Indicator'] -ceq '' -and $match['Behaviour'] -ceq '') { $withCaseIndicator = $true; continue }
            $name = $match['Name']
            if (-not $titles.ContainsKey($name)) {
                $titles[$name] = @{
                    Level = $match['Criticality']; Rows = [System.Collections.Generic.List[object]]::new()
                    MetBy = [System.Collections.Generic.List[object]]::new() # the rows, or their attempts, it is dated by
                    Count = 0 # the attempts, a row that stands for one being one
                    Keys = [System.Collections.Generic.SortedSet[string]]::new([System.StringComparer]::Ordinal)
                    Signs = [System.Collections.Generic.SortedSet[string]]::new([System.StringComparer]::Ordinal) # what it is a sign of, too long for a Descriptor
                }
            }
            $title = $titles[$name]
            $null = $title['Keys'].Add($match['Indicator'])
            if ($match['Behaviour'].Length -gt $DescriptorSignLength) { $null = $title['Signs'].Add($match['Behaviour']) }
            if ([string]::CompareOrdinal($match['Criticality'], $title['Level']) -lt 0) { $title['Level'] = $match['Criticality'] }
            $isCounted = $counted.ContainsKey($name)
            if (-not $isCounted) { $title['Rows'].Add($row); $counted[$name] = $null }
            if ($null -ne $row['Attempts']) {
                $key = $match['Indicator']
                if ($key -ceq '') { $key = $match['Behaviour'] }
                $met = $row['Attempts']['MetBy'][$key]
                foreach ($end in 'First', 'Last') { $title['MetBy'].Add($row['Attempts']['Rows'][$met[$end]]) }
                if (-not $isCounted) { $counted[$name] = [System.Collections.Generic.HashSet[int]]::new() }
                $counted[$name].UnionWith($met['Places'])
            } elseif (-not $isCounted) { $title['MetBy'].Add($row) }
        }
        $actsOfRow = 1
        if ($null -ne $row['Repeats']) { $actsOfRow = $row['Repeats']['Count'] }
        foreach ($pair in $counted.GetEnumerator()) {
            if ($null -eq $pair.Value) { $titles[$pair.Key]['Count'] += $actsOfRow } else { $titles[$pair.Key]['Count'] += $pair.Value.Count }
        }
    }
    $sorted = [System.Collections.Generic.SortedDictionary[string, object]]::new([System.StringComparer]::Ordinal)
    foreach ($pair in $titles.GetEnumerator()) {
        $title = $pair.Value
        $fact = Get-RowGroupFact -Rows $title['MetBy']
        $value = $title['Level'] + '; ' + (Format-ActCount -Counted $title['Count'] -Rows $title['Rows']) + $fact['Times']
        foreach ($sign in $title['Signs']) { $value += '; sign of: ' + $sign }
        $origin = Get-IndicatorOrigin -Keys $title['Keys'] -Indicators $Indicators -DetectionRules $DetectionRules -RuleSets $RuleSets
        $sorted[$title['Level'] + $title['Rows'].Count.ToString('D10') + $pair.Key] = New-OverviewLine -Section 'Indicator matches' -Item $pair.Key `
            -Value $value -Count $title['Count'] -RestsOn $origin -Keys (New-LevelKey -Level $title['Level'] -Fact $fact)
    }
    $lines = [System.Collections.Generic.List[object]]::new()
    foreach ($pair in $sorted.GetEnumerator()) { $lines.Add($pair.Value) }
    if ($lines.Count -eq 0) {
        $item = 'none'
        if ($withCaseIndicator) { $item = 'none but case indicators' }
        $lines.Add((New-OverviewLine -Section 'Indicator matches' -Item $item -Value 'on the rows made, within the date window' -Count 0))
    }
    return ,$lines
}

function Get-ClearedSignLine {
    # Indicator matches, after Get-MatchLine's: a line for each sign and the
    # known ordinary form that took it off a row, with how many rows; none
    # where no sign was. -ClearedSigns: $Run's; -Indicators by Indicator.
    param($ClearedSigns, $Indicators)
    foreach ($cleared in $ClearedSigns) {
        New-OverviewLine -Section 'Indicator matches' -Item $Indicators[$cleared['Indicator']][0]['Title'] -Count $cleared['Rows'] `
            -Value ('no match on these rows, a known ordinary form: ' + $cleared['Form']) -RestsOn ($cleared['RestsOn'] + ' (' + $cleared['Grade'] + ')')
    }
}

function Get-RatedActionLine {
    # Actions rated high: a line a kind of action whose rows on the timeline
    # are critical or high with no match, so by the action's own level; ordered
    # as Get-MatchLine's. Rows of several actions are named by all of them,
    # since any can be the one so rated. -KindsByName: $ActionKinds by Name.
    param($Rows, $KindsByName)
    $groups = [System.Collections.Generic.Dictionary[string, System.Collections.Generic.List[object]]]::new()
    foreach ($row in $Rows) {
        if ($row['Criticality'] -cnotin '1 critical', '2 high' -or $row['Matches'].Count -gt 0 -or $row['DroppedBy'] -cne '') { continue }
        $key = $row['Actions'] -join [string][char]0
        if (-not $groups.ContainsKey($key)) { $groups[$key] = [System.Collections.Generic.List[object]]::new() }
        $groups[$key].Add($row)
    }
    $sorted = [System.Collections.Generic.SortedDictionary[string, object]]::new([System.StringComparer]::Ordinal)
    foreach ($pair in $groups.GetEnumerator()) {
        $fact = Get-RowGroupFact -Rows $pair.Value
        $labels = @(foreach ($action in $pair.Value[0]['Actions']) { $KindsByName[$action][0]['Label'] }) -join '; '
        $sorted[$fact['Level'] + $pair.Value.Count.ToString('D10') + $labels + [char]0 + $pair.Key] = New-OverviewLine -Section 'Actions rated high' `
            -Item $labels -Value ($fact['Level'] + '; ' + $fact['Times']) -Count $pair.Value.Count -RestsOn 'the action''s own level' -Keys (New-LevelKey -Level $fact['Level'] -Fact $fact)
    }
    $lines = [System.Collections.Generic.List[object]]::new()
    foreach ($pair in $sorted.GetEnumerator()) { $lines.Add($pair.Value) }
    if ($lines.Count -eq 0) {
        $lines.Add((New-OverviewLine -Section 'Actions rated high' -Item 'none' -Value 'no action rated high or critical without an indicator match' -Count 0))
    }
    return ,$lines
}

function Get-CaseIndicatorLine {
    # Case indicators: a line a value of -IndicatorPath's file that a row or a
    # line of the programs, files or autostart entries output matched, in the file's order, then one
    # with the number of the rest: the file can hold any number. A line counts the
    # attempts a value is on, as Get-MatchLine does, and the lines of the three
    # outputs, and says how many those are. -CaseIndicatorRows,
    # -CaseIndicatorAttempts, -CaseIndicatorLines, -CaseIndicatorFileLines,
    # -CaseIndicatorEntryLines: $Run's; -Rows: $Run.Rows, for what a row of several counts.
    # Read by their enumerator: a value can be a word such as Count or Keys.
    param($CaseIndicatorRows, $CaseIndicatorAttempts, $CaseIndicatorLines = $null, $CaseIndicatorFileLines = $null, $CaseIndicatorEntryLines = $null, $Rows = @())
    $lines = [System.Collections.Generic.List[object]]::new()
    if ($null -eq $CaseIndicatorRows) {
        $lines.Add((New-OverviewLine -Section 'Case indicators' -Item 'none' -Value 'no case indicator file was given (-IndicatorPath)'))
        return ,$lines
    }
    $notMatched = 0
    $ofSeveral = $null # the rows that stand for several, once asked for
    foreach ($pair in $CaseIndicatorRows.GetEnumerator()) {
        $inPrograms = 0
        if ($null -ne $CaseIndicatorLines) { $inPrograms = $CaseIndicatorLines[[string]$pair.Key] }
        $inFiles = 0
        if ($null -ne $CaseIndicatorFileLines) { $inFiles = $CaseIndicatorFileLines[[string]$pair.Key] }
        $inEntries = 0
        if ($null -ne $CaseIndicatorEntryLines) { $inEntries = $CaseIndicatorEntryLines[[string]$pair.Key] }
        if ($pair.Value + $inPrograms + $inFiles + $inEntries -eq 0) { $notMatched++; continue }
        $counted = $CaseIndicatorAttempts[[string]$pair.Key]
        $value = 'matched'
        if ($counted -ne $pair.Value) {
            if ($null -eq $ofSeveral) { $ofSeveral = @(foreach ($row in $Rows) { if ($null -ne $row['Attempts'] -or $null -ne $row['Repeats']) { $row } }) }
            $withValue = foreach ($row in $ofSeveral) { foreach ($match in $row['Matches']) { if ($match['Indicator'] -ceq '' -and $match['Name'] -ceq ('case indicator: ' + $pair.Key)) { $row } } }
            $value += '; ' + (Get-ActWord -Rows $withValue) + ' counted, on ' + (Format-RowCount $pair.Value)
        }
        if ($inPrograms -gt 0) { $value += '; of them in the programs output: ' + (Format-Count $inPrograms) }
        if ($inFiles -gt 0) { $value += '; of them in the files output: ' + (Format-Count $inFiles) }
        if ($inEntries -gt 0) { $value += '; of them in the autostart entries output: ' + (Format-Count $inEntries) }
        $counted += $inPrograms + $inFiles + $inEntries
        $lines.Add((New-OverviewLine -Section 'Case indicators' -Item $pair.Key -Value $value -Count $counted -RestsOn 'case-indicators.txt'))
    }
    if ($notMatched -gt 0) {
        $lines.Add((New-OverviewLine -Section 'Case indicators' -Item 'not matched' -Value 'values of the file that no row and no line of the programs, files or autostart entries output matched' -Count $notMatched -RestsOn 'case-indicators.txt'))
    }
    if ($lines.Count -eq 0) {
        $lines.Add((New-OverviewLine -Section 'Case indicators' -Item 'none' -Value 'the case indicator file holds no value' -Count 0 -RestsOn 'case-indicators.txt'))
    }
    return ,$lines
}

function Get-OtherSidePlace {
    # Where the lines of another host stand, from the Host cell's text of it,
    # 'KALI (203.0.113.50)': @{ Keys; Place; IsLocal; IsHeld }. Keys: its
    # addresses, whatever name is before them, a loopback one and one of -Held
    # only where it has no other; without an address its text, without case.
    # Place: 0 with a public address, 2 with none but loopback ones and those
    # of -Held, else 1. IsLocal: it has an address and none is public. IsHeld:
    # one is of -Held, the examined host's, as ConvertTo-IpAddress writes them.
    # Not public here: RFC 1918, RFC 4193, link-local, multicast and the
    # unspecified address. Pure.
    param([string]$OtherSide, $Held)
    $place = $CompiledHelperTypes['OtherSidePlace']::new($OtherSide, $Held)
    return @{ Keys = $place.Keys; Place = $place.Place; IsLocal = $place.IsLocal; IsHeld = $place.IsHeld }
}

function Get-ActedOnAccount {
    # The accounts rows' actions were done to, or with ($ActedOnAccountWords),
    # those of most records first: string[], the names their own records give
    # for the account acted on, letter case apart. Never the rows' Accounts,
    # which name who acted. Pure.
    param($Rows, $RolesByKind)
    $countOf = [System.Collections.Generic.Dictionary[string, int]]::new([System.StringComparer]::OrdinalIgnoreCase)
    $fieldsOfKind = [System.Collections.Generic.Dictionary[string, string[]]]::new() # each kind of record looked up once
    foreach ($row in $Rows) {
        foreach ($record in $row['Records']) {
            foreach ($kind in $record['Kinds']) {
                if (-not $fieldsOfKind.ContainsKey($kind)) {
                    $fieldsOfKind[$kind] = [string[]]@(if ($RolesByKind.ContainsKey($kind)) {
                            foreach ($role in $RolesByKind[$kind]) {
                                if ($role['Party'] -ceq 'account' -and $role['Side'] -ceq 'acted-on' -and $role['Form'] -cin 'name', 'qualified name') { $role['Field'] }
                            }
                        })
                }
                foreach ($field in $fieldsOfKind[$kind]) {
                    if (-not $record['Fields'].ContainsKey($field)) { continue }
                    # '-' and '' name no account, as src\RecordAccounts.cs has it.
                    foreach ($name in $record['Fields'][$field]) {
                        if ($name.Length -eq 0 -or [string]::Equals($name, '-', [StringComparison]::Ordinal)) { continue }
                        if ($countOf.ContainsKey($name)) { $countOf[$name]++ } else { $countOf[$name] = 1 }
                    }
                }
            }
        }
    }
    return ,(Get-NameByCount -CountOf $countOf)
}

function Get-NameByCount {
    # The keys of a dictionary of counts, the highest first, then as text:
    # string[]. Pure.
    param($CountOf)
    $sorted = [System.Collections.Generic.SortedDictionary[string, string]]::new([System.StringComparer]::Ordinal)
    foreach ($pair in $CountOf.GetEnumerator()) { $sorted[([int]::MaxValue - $pair.Value).ToString('D10') + $pair.Key] = $pair.Key }
    return ,[string[]]@(foreach ($pair in $sorted.GetEnumerator()) { $pair.Value })
}

function Format-FirstName {
    # The first three of -Names, and how many more there are: 'CORP\anna,
    # CORP\ben, CORP\carl, and 2 more'. Pure.
    param([string[]]$Names)
    if ($Names.Length -le 3) { return $Names -join ', ' }
    return ($Names[0..2] -join ', ') + ', and ' + (Format-Count ($Names.Length - 3)) + ' more'
}

function Get-NamedAccount {
    # The accounts rows name, those on most rows first, letter case apart:
    # string[]. Only those a row's records name: one given by active window was
    # active at the time, and is not said to have done this. Pure.
    param($Rows)
    $countOf = [System.Collections.Generic.Dictionary[string, int]]::new([System.StringComparer]::OrdinalIgnoreCase)
    foreach ($row in $Rows) {
        if ($row['AttributionBasis'] -cne 'definitive') { continue }
        foreach ($account in $row['Accounts']) {
            if ($countOf.ContainsKey($account)) { $countOf[$account]++ } else { $countOf[$account] = 1 }
        }
    }
    return ,(Get-NameByCount -CountOf $countOf)
}

function Get-OtherHostLine {
    # Other hosts: a line for each other side of an action that crosses hosts,
    # the way it went ('from' the other host, or 'to' it) and kind of action,
    # on the timeline or in the noise file, so that what
    # was refused and what was accepted from one address stand together, with
    # any line that shares an address with one of them. An address by its
    # highest level, then public ones first, then most rows; a loopback address
    # and those the examined host held after all others. Of more than -Shown
    # lines only informational ones with no public address and no row whose
    # level is not stated are cut, into one line; [int]::MaxValue for every
    # one, as the JSON Lines form has. A line counts actions, where a row
    # stands for several, and says on how many rows where those are fewer.
    # -KindsByName: $ActionKinds by Name; -BroaderActions by Narrower;
    # -RolesByKind: $FieldRoles by RecordKind.
    param($Rows, $KindsByName, $BroaderActions, $RolesByKind, $HostFacts, [int]$Shown)
    $groups = [System.Collections.Generic.Dictionary[string, System.Collections.Generic.List[object]]]::new()
    $runRow = $CompiledHelperTypes['AttemptRunRow']
    $unnamed = 0; $unnamedRows = [System.Collections.Generic.List[object]]::new()
    foreach ($row in $Rows) {
        $other = $row['OtherSide']
        if ($other.Length -eq 0) { continue }
        if ([string]::Equals($other, '?', [StringComparison]::Ordinal)) {
            $unnamedRows.Add($row)
            $several = $runRow::RunOf($row)
            if ($null -eq $several) { $unnamed++ } else { $unnamed += $several['Count'] }
            continue
        }
        $key = $row['Actions'][0] + [char]0 + $row['ExaminedSide'] + [char]0 + $other
        if (-not $groups.ContainsKey($key)) { $groups[$key] = [System.Collections.Generic.List[object]]::new() }
        $groups[$key].Add($row)
    }
    $held = @(foreach ($text in $HostFacts['Addresses']) {
            $address = ConvertTo-IpAddress -Text $text
            if ($null -ne $address) { $address.ToString() }
        })

    # A line a group, under its addresses: one entry for all that are shared.
    $addresses = [System.Collections.Generic.Dictionary[string, object]]::new()
    foreach ($pair in $groups.GetEnumerator()) {
        $rowsOfLine = $pair.Value
        $other = $rowsOfLine[0]['OtherSide']
        $action = $rowsOfLine[0]['Actions'][0]
        $fact = Get-RowGroupFact -Rows $rowsOfLine
        $side = Get-OtherSidePlace -OtherSide $other -Held $held
        $value = $KindsByName[$action][0]['Label']
        # What JSON Lines alone has: every account, never the first three.
        $direction = 'from'
        if ($rowsOfLine[0]['ExaminedSide'] -ceq 'source') { $direction = 'to' }
        $keys = New-LevelKey -Level $fact['Level'] -Fact $fact
        $keys.Insert(0, 'Direction', $direction)
        $keys.Insert(1, 'Other host', $other)
        $keys.Insert(2, 'Action', $value)
        $counted = 0
        foreach ($row in $rowsOfLine) {
            $several = $runRow::RunOf($row)
            if ($null -eq $several) { $counted++ } else { $counted += $several['Count'] }
        }
        $actedOnWords = $null
        foreach ($name in (Get-ActionAndBroader -Action $action -BroaderActions $BroaderActions)) {
            if ($ActedOnAccountWords.ContainsKey($name)) { $actedOnWords = $ActedOnAccountWords[$name] }
        }
        if ($null -ne $actedOnWords) {
            $actedOn = Get-ActedOnAccount -Rows $rowsOfLine -RolesByKind $RolesByKind
            if ($actedOn.Length -gt 0) { $value += '; ' + $actedOnWords.ToLowerInvariant() + ': ' + (Format-FirstName -Names $actedOn) }
            else { $value += '; ' + $actedOnWords.ToLowerInvariant() + ': not recorded' }
            $keys[$actedOnWords] = $actedOn
        } else {
            $named = Get-NamedAccount -Rows $rowsOfLine
            if ($named.Length -gt 0) { $value += ': ' + (Format-FirstName -Names $named); $keys['Accounts'] = $named }
        }
        $value += '; ' + (Format-ActCount -Counted $counted -Rows $rowsOfLine) + 'highest level ' + $fact['Level']
        # A level not stated is not a low one.
        $isPartStated = $fact['NotStated'] -gt 0 -and $fact['Level'] -cne '6 not stated'
        if ($isPartStated) { $value += ', not stated on ' + (Format-Count $fact['NotStated']) }
        $value += '; ' + $fact['Times']
        if ($fact['Noise'] -gt 0) { $value += '; in the noise file: ' + (Format-Count $fact['Noise']) }
        if ($side['IsHeld']) { $value += '; an address the examined host held' }

        $address = $null
        foreach ($key in $side['Keys']) {
            if (-not $addresses.ContainsKey($key)) { continue }
            $known = $addresses[$key]
            if ($null -eq $address) { $address = $known }
            if ([object]::ReferenceEquals($known, $address)) { continue }
            # This line joins two entries made before it: the second goes into the first.
            if ([string]::CompareOrdinal($known['Level'], $address['Level']) -lt 0) { $address['Level'] = $known['Level'] }
            if ($known['Place'] -lt $address['Place']) { $address['Place'] = $known['Place'] }
            $address['Rows'] += $known['Rows']
            $address['Lines'].AddRange($known['Lines'])
            $address['Keys'].UnionWith($known['Keys'])
            foreach ($knownKey in $known['Keys']) { $addresses[$knownKey] = $address }
        }
        if ($null -eq $address) {
            $address = @{
                Level = $fact['Level']; Place = $side['Place']; Rows = 0; Lines = [System.Collections.Generic.List[object]]::new()
                Keys = [System.Collections.Generic.SortedSet[string]]::new([System.StringComparer]::Ordinal)
            }
        }
        if ([string]::CompareOrdinal($fact['Level'], $address['Level']) -lt 0) { $address['Level'] = $fact['Level'] }
        if ($side['Place'] -lt $address['Place']) { $address['Place'] = $side['Place'] }
        $address['Rows'] += $counted
        foreach ($key in $side['Keys']) { $null = $address['Keys'].Add($key); $addresses[$key] = $address }
        $address['Lines'].Add(@{
                Line = New-OverviewLine -Section 'Other hosts' -Item ($direction + ' ' + $other) -Value $value -Count $counted -RestsOn 'rows' -Keys $keys
                Rows = $rowsOfLine
                Order = ([int]::MaxValue - $counted).ToString('D10') + $fact['FirstTicks'].ToString('D19') + $pair.Key
                CanBeCut = $side['IsLocal'] -and $fact['Level'] -ceq '5 informational' -and -not $isPartStated
            })
    }

    $sorted = [System.Collections.Generic.SortedDictionary[string, object]]::new([System.StringComparer]::Ordinal)
    foreach ($pair in $addresses.GetEnumerator()) {
        $address = $pair.Value
        if (-not [string]::Equals($pair.Key, $address['Keys'].Min, [StringComparison]::Ordinal)) { continue } # it is under each of its addresses; taken once
        $isLast = '0'
        if ($address['Place'] -eq 2) { $isLast = '1' }
        $order = $isLast + $address['Level'] + $address['Place'] + ([int]::MaxValue - $address['Rows']).ToString('D10') + $pair.Key + [char]0
        foreach ($made in $address['Lines']) { $sorted[$order + $made['Order']] = $made }
    }
    $lines = [System.Collections.Generic.List[object]]::new()
    $cut = 0; $cutRows = [System.Collections.Generic.List[object]]::new(); $cutCount = 0
    foreach ($pair in $sorted.GetEnumerator()) {
        if ($lines.Count -ge $Shown -and $pair.Value['CanBeCut']) { $cut++; $cutRows.AddRange($pair.Value['Rows']); $cutCount += $pair.Value['Line']['Count']; continue }
        $lines.Add($pair.Value['Line'])
    }
    if ($cut -gt 0) {
        $lines.Add((New-OverviewLine -Section 'Other hosts' -Item ((Format-Count $cut) + ' more') -Count $cutCount -RestsOn 'rows' `
                    -Value ('at level 5 informational, from or to an address that is not public, or that the examined host held; ' +
                        (Format-ActCount -Counted $cutCount -Rows $cutRows) + 'the JSON Lines form (-JsonLines) has each')))
    }
    if ($unnamed -gt 0) {
        $lines.Add((New-OverviewLine -Section 'Other hosts' -Item '?' -Count $unnamed -RestsOn 'rows' `
                    -Value ((Format-ActCount -Counted $unnamed -Rows $unnamedRows) + 'the other side is not named by the record')))
    }
    if ($lines.Count -eq 0) {
        $lines.Add((New-OverviewLine -Section 'Other hosts' -Item 'none' -Value 'no row made shows an action that crosses hosts' -Count 0 -RestsOn 'rows'))
    }
    return ,$lines
}

function New-UntestedLine {
    # One line of Indicators not tested: how many, their titles in Members, a
    # title as often as there are indicators of it. Pure.
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '',
        Justification = 'Makes a hashtable in memory; changes nothing outside it.')]
    param([string]$Item, [string[]]$Keys, $Count = $null, [string]$RestsOn, $Indicators, $LineKeys = $null)
    $titles = [string[]]@(foreach ($key in $Keys) { $Indicators[$key][0]['Title'] })
    $value = (Format-Count $titles.Length) + ' indicators; -JsonLines names each'
    if ($titles.Length -eq 1) { $value = '1 indicator; -JsonLines names each' }
    return New-OverviewLine -Section 'Indicators not tested' -Item $Item -Value $value -Count $Count -RestsOn $RestsOn -Members $titles -Keys $LineKeys
}

function Get-IncludedSet {
    # The largest other set whose indicators the one at -At all has, $null
    # with none; of two alike the earlier has no part of the later, so that no
    # set comes back to itself. Pure.
    param($Sets, [int]$At)
    $members = [System.Collections.Generic.HashSet[string]]::new([string[]]$Sets[$At]['Indicators'])
    $largest = $null
    for ($i = 0; $i -lt $Sets.Count; $i++) {
        $others = [string[]]$Sets[$i]['Indicators']
        if ($i -eq $At -or $others.Length -gt $members.Count -or ($others.Length -eq $members.Count -and $i -gt $At)) { continue }
        if ($null -ne $largest -and $others.Length -le $largest['Indicators'].Count) { continue }
        if ($members.IsSupersetOf($others)) { $largest = $Sets[$i] }
    }
    return $largest
}

function Get-UntestedLine {
    # Indicators not tested: those a release never tests, in one line with
    # each reason and how many it is of; one for those untested for a reason
    # that only the rows' caveats give. Those untested for want of a field
    # stand in the Warnings, a line a field (Get-WarningEntry), and the last
    # line says so. -EachSet, for
    # JSON Lines: a line a reason of the first, and before them a line a set of
    # a field's, its name under Set as the rows have it, one that has all of
    # another given as that set, under Includes set, and the rest of its
    # titles. -Sets and -UntestedIndicators: $Run's; -LeftOut:
    # $IndicatorsLeftOut; -Indicators by Indicator; -FieldWords by Field.
    param($Sets, $UntestedIndicators, $LeftOut, $Indicators, $FieldWords, [bool]$EachSet = $false)
    $lines = [System.Collections.Generic.List[object]]::new()
    $inSet = [System.Collections.Generic.HashSet[string]]::new()
    for ($i = 0; $i -lt $Sets.Count; $i++) {
        $set = $Sets[$i]
        $inSet.UnionWith([string[]]$set['Indicators'])
        if (-not $EachSet) { continue }
        $words = $set['Field']
        if ($FieldWords.ContainsKey($words)) { $words = $FieldWords[$words][0]['Words'] }
        $item = $words + ' of ' + $set['RecordKind']
        $keys = [ordered]@{ 'Set' = $set['Name'] }
        $rest = [string[]]$set['Indicators']
        $included = Get-IncludedSet -Sets $Sets -At $i
        if ($null -ne $included) {
            $keys['Includes set'] = $included['Name']
            $known = [System.Collections.Generic.HashSet[string]]::new([string[]]$included['Indicators'])
            $rest = [string[]]@(foreach ($key in $rest) { if (-not $known.Contains($key)) { $key } })
        }
        $lines.Add((New-UntestedLine -Item $item -Keys $rest -Count $set['Rows'] -RestsOn $set['Why'] -Indicators $Indicators -LineKeys $keys))
    }
    $others = [string[]]@(foreach ($pair in $UntestedIndicators.GetEnumerator()) { if (-not $inSet.Contains($pair.Key)) { $pair.Key } })
    if ($others.Length -gt 0) {
        [Array]::Sort($others, [System.StringComparer]::Ordinal)
        $lines.Add((New-UntestedLine -Item 'other' -Keys $others -RestsOn 'the rows'' caveats say why' -Indicators $Indicators))
    }
    $keysOfReason = [System.Collections.Specialized.OrderedDictionary]::new([System.StringComparer]::Ordinal)
    foreach ($row in $LeftOut) {
        if (-not $keysOfReason.Contains($row['Why'])) { $keysOfReason[$row['Why']] = [System.Collections.Generic.List[string]]::new() }
        $keysOfReason[$row['Why']].Add($row['Indicator'])
    }
    if ($EachSet) {
        foreach ($pair in $keysOfReason.GetEnumerator()) {
            $lines.Add((New-UntestedLine -Item 'not tested by this release' -Keys $pair.Value -RestsOn $pair.Key -Indicators $Indicators))
        }
    } elseif ($keysOfReason.Count -gt 0) {
        $keys = [string[]]@(foreach ($pair in $keysOfReason.GetEnumerator()) { $pair.Value })
        $reasons = @(foreach ($pair in $keysOfReason.GetEnumerator()) { $pair.Key + ' (' + (Format-Count $pair.Value.Count) + ')' })
        $lines.Add((New-UntestedLine -Item 'not tested by this release' -Keys $keys -RestsOn ($reasons -join '; ') -Indicators $Indicators))
    }
    if ($lines.Count -eq 0 -and $inSet.Count -gt 0) {
        $lines.Add((New-OverviewLine -Section 'Indicators not tested' -Item 'none but those in the Warnings' -Value 'a line a field there; -JsonLines names each'))
    } elseif (-not $EachSet -and $inSet.Count -gt 0) {
        $lines[$lines.Count - 1]['Value'] += '; those not tested on some rows are in the Warnings'
    } elseif ($lines.Count -eq 0) {
        $lines.Add((New-OverviewLine -Section 'Indicators not tested' -Item 'none' -Value 'every indicator was tested on every row it applies to' -Count 0))
    }
    return ,$lines
}

function Get-NoiseLine {
    # Noise rules: a line a rule, one that dropped nothing too (ADR 0005): its
    # condition in words, the rows it covers that stayed on the timeline, and
    # why where it was not applied. -NoiseRules: the table; -NoiseCounts:
    # $Run's. A rule not counted there has no Count, never 0. -Folded, for the
    # CSV: the rules applied that dropped no row and kept none are one last
    # line that names them. -NotCovered: the one installation of two whose
    # Windows folder is not known, '' for none: a line says that no rule went
    # by it on its records. One can still have met another form of the path
    # (%systemroot%), so the line names no rule as not applied.
    param($NoiseRules, $NoiseCounts, [bool]$Folded = $false, [string]$NotCovered = '')
    $lines = [System.Collections.Generic.List[object]]::new()
    $noRow = [System.Collections.Generic.List[string]]::new()
    foreach ($rule in $NoiseRules) {
        $value = $rule['Words']
        $dropped = $null
        if ($NoiseCounts.Contains($rule['Name'])) {
            $counts = $NoiseCounts[$rule['Name']]
            $dropped = $counts['Rows']
            $touched = $dropped + $counts['KeptByMatch'] + $counts['KeptForAction'] + $counts['KeptForValue'] + $counts['KeptForContext']
            if ($Folded -and $counts['Applied'] -and $touched -eq 0) { $noRow.Add($rule['Name']); continue }
            if ($counts['KeptByMatch'] -gt 0) { $value += '; kept for an indicator match: ' + (Format-Count $counts['KeptByMatch']) }
            if ($counts['KeptForAction'] -gt 0) { $value += '; kept for another action: ' + (Format-Count $counts['KeptForAction']) }
            if ($counts['KeptForValue'] -gt 0) { $value += '; kept, a value it tests not recorded: ' + (Format-Count $counts['KeptForValue']) }
            if ($counts['KeptForContext'] -gt 0) { $value += '; ' + (Get-NoiseContextText -Counts $counts -Rule 'it') + (Format-Count $counts['KeptForContext']) }
            if ($dropped -gt 0 -and [string]$counts['NotChecked'] -cne '') { $value += '; the services'' files not checked: ' + $counts['NotChecked'] }
            if (-not $counts['Applied']) { $value += '; not applied: ' + $counts['Why'] }
        } else {
            $value += '; not applied'
        }
        $lines.Add((New-OverviewLine -Section 'Noise rules' -Item $rule['Name'] -Value $value -Count $dropped -RestsOn ($rule['RestsOn'] + ' (' + $rule['Grade'] + ')')))
    }
    if ($noRow.Count -gt 0) {
        $lines.Add((New-OverviewLine -Section 'Noise rules' -Item ((Format-Count $noRow.Count) + ' more') -Value ('applied, and dropped no row: ' + ($noRow -join '; ')) -Count 0))
    }
    if ($NotCovered -cne '') {
        $lines.Add((New-OverviewLine -Section 'Noise rules' -Item $NotCovered -Value ('a file''s whole path in the Windows folder met no rule ' +
                    'on its records: its Windows folder is not known')))
    }
    return ,$lines
}

# Stage 3: 5-overview
# The sections on the run itself, the files and the console's counts. Every
# function but the last two is pure, and gives a section's lines in their
# order, with one line that says so where it has none.

function Get-WarningEntry {
    # The entries of $Run.Warnings that the rows give, after stage 1's: a
    # caveat with its rows, each text once (-Counts: $Run.RowCounts), a time of
    # unknown zone with each file it was read from; a field
    # not tested, with how many indicators, which the overview's CSV says here
    # alone, but one for the host where a folder of it is not known
    # (-FolderNotKnown: $Run's), whatever the fields; one for all the noise
    # rules, with the rows dropped by what is not settled, each row under one
    # caveat;
    # the host's role where it is not determined; each installation with records
    # of programs below its Windows folder on a volume that two could be
    # (-UnknownVolumes: by its name, Get-UnknownVolumeCount's); the patterns not
    # tested to their end, and the techniques not told for one. A caveat that
    # says a field was not tested has that field's
    # entry alone, in the caveat's words. -FieldWords by Field; -CaveatMeanings:
    # the table; -Indicators by Indicator.
    param($Counts, $UntestedFields, $FolderNotKnown, $NoiseCounts, $NoiseRules, $HostFacts, $PatternsTimedOut, $TechniquesNotTold, $FieldWords, $CaveatMeanings, $Indicators, $UnknownVolumes = @{})
    $entries = [System.Collections.Generic.List[object]]::new()
    $ofFields = [System.Collections.Generic.HashSet[string]]::new()
    $fieldEntries = @(foreach ($untested in $UntestedFields) {
            if ($untested['Why'] -ceq $FolderNotKnownReason) { continue }
            # Without its number, as Get-RowCount counts the caveat.
            $lackingKind = ''
            if ($untested['HeldByAnother']) { $lackingKind = $untested['RecordKind'] }
            $item = (Get-UntestedCaveat -Field $untested['Field'] -Count 0 -FieldWords $FieldWords -Why $untested['Why'] -LackingKind $lackingKind) -creplace ' \([^()]*\)', ''
            $null = $ofFields.Add($item)
            # Not each of them on every such row.
            $number = '1 indicator, named with -JsonLines'
            if ($untested['Indicators'] -ne 1) { $number = (Format-Count $untested['Indicators']) + ' indicators in all, each named with -JsonLines' }
            ConvertTo-WarningEntry -Item $item -Count $untested['Rows'] -RestsOn '' -Value ('on ' + (Format-Count $untested['Rows']) + ' of ' +
                (Format-Count $untested['Of']) + ' rows with a ' + $untested['RecordKind'] + ' record; ' + $untested['Why'] + '; ' + $number)
        })
    foreach ($caveat in $Counts['ByCaveat'].Keys) {
        if ($ofFields.Contains($caveat)) { continue }
        $means = 'the rows with it say so in their Caveats'
        foreach ($row in $CaveatMeanings) { if ($caveat.Contains($row['Holds'])) { $means = $row['Means']; break } }
        if ($caveat -ceq 'time: of unknown zone' -and $Counts['UnknownZoneByFile'].Count -gt 0) {
            $byFile = foreach ($file in $Counts['UnknownZoneByFile'].GetEnumerator()) { '{0} in {1}' -f (Format-Count $file.Value), $file.Key }
            $means += '; its rows: ' + ($byFile -join ', ')
        }
        $entries.Add((ConvertTo-WarningEntry -Item $caveat -Value $means -Count $Counts['ByCaveat'][$caveat] -RestsOn ''))
    }
    $entries.AddRange($fieldEntries)
    if ($FolderNotKnown['Rows'] -gt 0) {
        $number = '1 indicator'
        if ($FolderNotKnown['Indicators'] -ne 1) { $number = (Format-Count $FolderNotKnown['Indicators']) + ' indicators in all' }
        $entries.Add((ConvertTo-WarningEntry -Item 'a folder of the host not known: indicators not tested' -Count $FolderNotKnown['Rows'] -RestsOn '' `
                    -Value ('its Windows folder or a Program Files folder; on rows with a path that may lie in it; ' + $number)))
    }
    $notSettled = 0
    foreach ($rule in $NoiseRules) {
        if (-not $NoiseCounts.Contains($rule['Name'])) { continue }
        foreach ($pair in $NoiseCounts[$rule['Name']]['Caveats'].GetEnumerator()) { $notSettled += $pair.Value }
    }
    if ($notSettled -gt 0) {
        $entries.Add((ConvertTo-WarningEntry -Item 'noise rules not settled' -Count $notSettled -RestsOn 'the section Noise rules' `
                    -Value 'rows dropped as ordinary though that is not confirmed: what seems missing from the timeline can be among them, in the noise file'))
    }
    if ($null -ne $HostFacts -and $HostFacts['Roles'].Count -gt 1) {
        $entries.Add((ConvertTo-WarningEntry -Item 'host role not determined' -Count ([int]$Counts['ByCriticality']['6 not stated']) -RestsOn '' `
                    -Value ($HostFacts['RoleText'] + '; counted: the rows whose level is not stated, for this or another reason')))
    }
    foreach ($installation in 'current', 'previous') {
        $unknown = $UnknownVolumes[$installation]
        if ($null -eq $unknown -or $unknown.Count -eq 0) { continue }
        $item = 'volume of the Windows folder not determined'
        if ($installation -ceq 'previous') { $item += ', Windows.old' }
        $records = 0
        foreach ($number in $unknown.Values) { $records += $number }
        $bySource = @(foreach ($source in $unknown.Keys) { '{0} {1}' -f $source, (Format-Count $unknown[$source]) }) -join ', '
        $entries.Add((ConvertTo-WarningEntry -Item $item -Count $records -RestsOn 'the section Noise rules' `
                    -Value ('records of programs below the Windows folder (' + $bySource + ') whose volume could be one of two: nothing recorded shows which was Windows'' own ' +
                    'at their time, so no noise rule and no known normal case that goes by that folder holds for them')))
    }
    if ($PatternsTimedOut.Count -gt 0) {
        $values = 0
        foreach ($number in $PatternsTimedOut.Values) { $values += $number }
        $titles = @(foreach ($name in $PatternsTimedOut.Keys) { $Indicators[$name][0]['Title'] }) | Select-Object -Unique
        $entries.Add((ConvertTo-WarningEntry -Item 'a pattern not tested to its end' -Count $values -RestsOn '' `
                    -Value ('on these values a match can have been missed of: ' + ($titles -join '; '))))
    }
    foreach ($name in $TechniquesNotTold.Keys) {
        $entries.Add((ConvertTo-WarningEntry -Item ($name + ' not told') -Count $TechniquesNotTold[$name] -RestsOn '' `
                    -Value 'a pattern was not tested to its end on these rows, so the technique can have been missed'))
    }
    return ,$entries
}

function Get-WarningLine {
    # Warnings: a line an entry of $Run.Warnings, as the console has them too.
    param($Warnings)
    $lines = [System.Collections.Generic.List[object]]::new()
    foreach ($entry in $Warnings) {
        $lines.Add((New-OverviewLine -Section 'Warnings' -Item $entry['Item'] -Value $entry['Value'] -Count $entry['Count'] -RestsOn $entry['RestsOn']))
    }
    if ($lines.Count -eq 0) { $lines.Add((New-OverviewLine -Section 'Warnings' -Item 'none' -Value 'no step of the run gave a warning' -Count 0)) }
    return ,$lines
}

function Get-ResultLine {
    # Results: the actions counted ($Run.RowCounts), with the number of rows
    # they are on, each of -Levels ($CriticalityLevels) with none too, and each condition over several
    # actions ($Run.ConditionCounts) with its groups. -Folded, for the CSV:
    # the levels, the margin and the place on the clock with no row are one
    # last line that names them.
    param($Counts, [string[]]$Levels, $ConditionCounts, [bool]$Folded = $false)
    $lines = [System.Collections.Generic.List[object]]::new()
    $noLevel = [System.Collections.Generic.List[string]]::new() # with no row, as the last line names them
    $noRow = [System.Collections.Generic.List[string]]::new()
    $add = {
        param([string]$Item, [string]$Value, $Count, $Keys)
        $lines.Add((New-OverviewLine -Section 'Results' -Item $Item -Value $Value -Count $Count -Keys $Keys))
    }
    $value = 'in ' + (Format-RowCount $Counts['TimelineRows']) + '; every other count of rows, but those of the files under Run, takes an action once'
    if ($Counts['Rows'] -eq 0) {
        $value = 'no row was made'
        if ($Counts['Dropped'] -gt 0) { $value = 'every row is in the noise file' }
    }
    & $add 'actions on the timeline' $value $Counts['Rows']
    & $add 'actions with an indicator match' '' $Counts['WithMatch']
    foreach ($level in $Levels) {
        $number = [int]$Counts['ByCriticality'][$level]
        if ($Folded -and $number -eq 0) { $noLevel.Add($level.Substring(2)); continue }
        & $add ('actions at level ' + $level.Substring(2)) $level $number ([ordered]@{ Level = $level })
    }
    $value = ''
    if ($Counts['Dropped'] -gt 0) { $value = 'in ' + (Format-RowCount $Counts['NoiseRows']) }
    & $add 'actions in the noise file' $value $Counts['Dropped']
    if ($Folded -and $Counts['NoEnd'] -eq 0) { $noRow.Add('whose end is not recorded') }
    else { & $add 'actions whose end is not recorded' 'of a kind that has a row at its start and one at its end; each has the first alone' $Counts['NoEnd'] }
    $value = ''
    if ($Counts['MarginRecords'] -gt 0) { $value = 'records kept on it, in a row or not: ' + (Format-Count $Counts['MarginRecords']) }
    if ($Folded -and $Counts['MarginRows'] + $Counts['MarginRecords'] -eq 0) { $noRow.Add('on the date window''s margin') }
    else { & $add 'actions on the date window''s margin' $value $Counts['MarginRows'] }
    if ($Folded -and $Counts['NoPlace'] -eq 0) { $noRow.Add('with no place on the clock') }
    else { & $add 'actions with no place on the clock' '' $Counts['NoPlace'] }
    foreach ($name in $ConditionCounts.Keys) {
        $condition = $ConditionCounts[$name]
        $value = 'groups of rows that meet it'
        if ($condition['Rows'] -gt 0) { $value += '; rows in them: ' + (Format-Count $condition['Rows']) }
        if ($condition['NoKey'] -gt 0) { $value += '; rows left out, no one value to group them by: ' + (Format-Count $condition['NoKey']) }
        & $add $name $value $condition['Groups']
    }
    $more = $noLevel.Count + $noRow.Count
    if ($noLevel.Count -gt 0) { $noRow.Insert(0, 'at level ' + ($noLevel -join ', ' -creplace ', ([^,]*)\z', ' or $1')) }
    if ($noRow.Count -gt 1) { $noRow[$noRow.Count - 1] = 'or ' + $noRow[$noRow.Count - 1] }
    if ($more -gt 0) { & $add ([string]$more + ' more') ('no action ' + ($noRow -join ', ')) 0 }
    return ,$lines
}

function Get-HostLine {
    # Host: a line a fact of the examined host, its value or why it is not
    # determined, with its notes, and what it was read from: for the role each
    # test of the statements it rests on (-RoleTests: $HostRoleTests by
    # Statement), for the release and the enrolment the SOFTWARE hive, else the host basis; the
    # name each other host basis gives; then
    # the clock, in its own words.
    param($HostFacts, $HostClock, $RoleTests)
    $lines = [System.Collections.Generic.List[object]]::new()
    if ($null -ne $HostFacts) {
        foreach ($fact in @('Host name', 'name'), @('Host release', 'release'), @('Host zone', 'zone'), @('Host role', 'role'),
            @('Host domain', 'domain'), @('Host addresses', 'addresses'), @('Host MAC addresses', 'MAC addresses'), @('Host Entra ID', 'Entra ID join'), @('Host MDM', 'MDM enrolment')) {
            $label, $item = $fact
            $stated = $HostFacts['Facts'][$label]
            $value = $stated['Text']
            $restsOn = $HostFacts['Basis']
            if ($label -cin 'Host release', 'Host MDM') {
                $restsOn = @(foreach ($hive in $HostFacts['Hives']) { if ($hive['Kind'] -ceq 'SOFTWARE') { 'the hive ' + $hive['InputPath'] } }) -join '; '
                if ($restsOn -ceq '') { $restsOn = 'no SOFTWARE hive' }
            }
            if ($label -ceq 'Host role') {
                $value = $HostFacts['RoleText']
                $restsOn = @(foreach ($statement in $HostFacts['RoleRestsOn']) {
                        foreach ($test in $RoleTests[$statement]) {
                            $read = $test['ValueName'] + ' ' + $test['Value']
                            if ($test['Test'] -cne 'equals') { $read = $test['KeyPath'] + ' ' + $test['Test'].Replace('-', ' ') }
                            $read + ' (' + $test['Grade'] + ')'
                        }
                    }) -join '; '
            }
            $value = (@($value.Replace("`n", '; ')) + $stated['Notes']) -join '; '
            $lines.Add((New-OverviewLine -Section 'Host' -Item $item -Value $value -RestsOn $restsOn))
            if ($label -cne 'Host name') { continue }
            foreach ($other in $HostFacts['OtherBases']) {
                $lines.Add((New-OverviewLine -Section 'Host' -Item 'name, by another host basis' -Value $other['Name'].Replace("`n", '; ') -RestsOn $other['RestsOn']))
            }
        }
    }
    if ($null -ne $HostClock) { $lines.Add((New-OverviewLine -Section 'Host' -Item 'clock' -Value $HostClock['Statement'] -RestsOn 'the event logs')) }
    if ($lines.Count -eq 0) { $lines.Add((New-OverviewLine -Section 'Host' -Item 'none' -Value 'no fact of the host was stated' -Count 0)) }
    return ,$lines
}

function Get-AccountsLine {
    # Accounts: the active windows, the running periods and the logon sessions
    # of Windows' own and of computers' accounts (-AccountsCounts: $Run's), the
    # rows attributed
    # by active window, what the lock statement says, and each SID that the
    # logon sessions give several names (-AccountNames: Get-AccountName's;
    # -KnownUtc: whether its times are known to be UTC). Before them all the
    # lines on who uses the host, -LogonDayLines (Get-LogonDayLine's).
    param($AccountsCounts, [int]$RowsByWindow, [string]$LockStatement, $AccountNames, [bool]$KnownUtc, [object[]]$LogonDayLines = @())
    $lines = [System.Collections.Generic.List[object]]::new()
    foreach ($line in $LogonDayLines) { $lines.Add($line) }
    $add = {
        param([string]$Item, [string]$Value, $Count, [string]$RestsOn, $Keys)
        $lines.Add((New-OverviewLine -Section 'Accounts' -Item $Item -Value $Value -Count $Count -RestsOn $RestsOn -Keys $Keys))
    }
    if ($null -eq $AccountsCounts) {
        & $add 'active windows and running periods' 'not counted: the accounts output was not written' $null ''
    } else {
        & $add 'active windows' '' $AccountsCounts['Windows'] ''
        if ($AccountsCounts['NoiseWindows'] -gt 0) {
            & $add 'active windows in the accounts noise file' 'a noise rule dropped the logon''s row, and no row names them' $AccountsCounts['NoiseWindows'] ''
        }
        & $add 'running periods' '' $AccountsCounts['Periods'] ''
        & $add 'logon sessions of Windows'' own accounts' 'they open no active window' $AccountsCounts['OwnSessions'] 'the kind of SID'
        if ($AccountsCounts['ComputerSessions'] -gt 0) {
            & $add 'logon sessions of computers'' accounts' ('they open no active window; accounts: ' + (Format-Count $AccountsCounts['ComputerAccounts']) + '. A person can act through one: see its logon rows') `
                $AccountsCounts['ComputerSessions'] 'the account''s 4741 or 4742, else a sign, not proof: the groups in a 4627, or a 4769 issued for it'
        }
        if ($AccountsCounts['NoBootLogons'] -gt 0) {
            & $add 'other accounts'' logons whose boot is not established' 'their sessions open no active window: the host''s System log read does not reach them' $AccountsCounts['NoBootLogons'] ''
        }
    }
    & $add 'rows attributed by active window' 'their accounts were active then, not named by the records' $RowsByWindow ''
    if ($LockStatement -cne '') { & $add 'locks and disconnects' $LockStatement $null '' }
    foreach ($account in $AccountNames) {
        $first = $null; $last = $null
        $names = @(foreach ($name in $account['Names']) {
                if ($null -eq $name['First']) { $name['Name'] + ', time not determined'; continue }
                if ($null -eq $first -or $name['First'] -lt $first) { $first = $name['First'] }
                if ($null -eq $last -or $name['Last'] -gt $last) { $last = $name['Last'] }
                $name['Name'] + ', first ' + (ConvertTo-TimeText -Time $name['First'] -KnownUtc $KnownUtc) + ', last ' + (ConvertTo-TimeText -Time $name['Last'] -KnownUtc $KnownUtc)
            })
        $keys = [ordered]@{ Accounts = [string[]]@(foreach ($name in $account['Names']) { $name['Name'] }) }
        if ($null -ne $first) {
            $keys['First'] = ConvertTo-TimeText -Time $first -KnownUtc $KnownUtc
            $keys['Last'] = ConvertTo-TimeText -Time $last -KnownUtc $KnownUtc
        }
        & $add $account['Sid'] ('one SID of ' + (Format-Count $names.Count) + ' names: ' + ($names -join '; ')) $names.Count 'the logon sessions in the input' $keys
    }
    return ,$lines
}

function Get-EventLogSpan {
    # The reach of each event log that gave a row, or a record taken into one,
    # or holds a copy of such a record (HeldAt): @{ Path; First; Last;
    # Records }, by what EvtxECmd's console says of every record it read, of an
    # event this release reads or not and whatever the date window: a log that
    # starts inside the window shows nothing of the time before. Recovered
    # records are left out, and of Records hidden ones and the one a cut log
    # ends in (Add-EventLogOutcome); so is a log judged a FAIL (-FileOutcomes),
    # whose first and last record are not known. Path: on the examined host, or in the input where
    # that is not known. In the order of -EventLogOutputs ($Run's). Pure.
    param($EventLogOutputs, $FileOutcomes, $Rows)
    $gaveRow = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::Ordinal)
    foreach ($row in $Rows) {
        $records = $row['Records']
        if ($row['CrossReferences'].Count -gt 0) { $records = Get-RecordWithTakenIn -Row $row }
        foreach ($record in $records) {
            $null = $gaveRow.Add($record['File']['InputPath'])
            if ($null -ne $record['HeldAt']) { foreach ($place in $record['HeldAt']) { $null = $gaveRow.Add($place['File']['InputPath']) } }
        }
    }
    foreach ($outcome in $FileOutcomes) { if ($outcome['Status'] -ceq 'FAIL') { $null = $gaveRow.Remove($outcome['File']['InputPath']) } }
    return ,[object[]]@(foreach ($output in $EventLogOutputs) {
            foreach ($fileOutput in $output['FileOutputs']) {
                $file = $fileOutput['File']
                $first = ConvertFrom-ToolTimeText -Text $fileOutput['FirstTimeText']; $last = ConvertFrom-ToolTimeText -Text $fileOutput['LastTimeText']
                if ($null -eq $first -or $null -eq $last -or -not $gaveRow.Contains($file['InputPath'])) { continue }
                $shown = $file['HostPath']
                if ($null -eq $shown) { $shown = $file['InputPath'] }
                @{ Path = $shown; First = $first; Last = $last; Records = $fileOutput['Records'] }
            }
        })
}

function Get-KindWithNone {
    # The kinds of record of which none was read, by name: @{ All; Main }, of
    # an event's own kinds, never a narrower one of -RecordKindTests, and of
    # those that are no event's (-OtherRecordKinds).
    # Main: those that -Least or more indicators read. -RecordsByKind: $Run's,
    # $null with no record. Pure.
    param($RecordKinds, $RecordKindTests, $RecordsByKind, $IndicatorTests, [int]$Least, $OtherRecordKinds = @())
    $indicatorsOf = [System.Collections.Generic.Dictionary[string, System.Collections.Generic.HashSet[string]]]::new()
    foreach ($test in $IndicatorTests) {
        foreach ($kind in $test['Kinds']) {
            if (-not $indicatorsOf.ContainsKey($kind)) { $indicatorsOf[$kind] = [System.Collections.Generic.HashSet[string]]::new() }
            $null = $indicatorsOf[$kind].Add($test['Indicator'])
        }
    }
    $narrower = [System.Collections.Generic.HashSet[string]]::new()
    foreach ($test in $RecordKindTests) { $null = $narrower.Add($test['RecordKind']) }
    # One of these has no narrower kind: its tests are its own.
    foreach ($kind in $OtherRecordKinds) { $null = $narrower.Remove($kind['Name']) }
    $all = [string[]]@(foreach ($kind in @($RecordKinds; $OtherRecordKinds)) {
            if ($narrower.Contains($kind['Name']) -or ($null -ne $RecordsByKind -and $RecordsByKind.ContainsKey($kind['Name']))) { continue }
            $kind['Name']
        })
    [Array]::Sort($all, [System.StringComparer]::Ordinal)
    $main = [string[]]@(foreach ($kind in $all) { if ($indicatorsOf.ContainsKey($kind) -and $indicatorsOf[$kind].Count -ge $Least) { $kind } })
    return @{ All = $all; Main = $main }
}

function Get-LogSpanLine {
    # The time the event logs cover: a line a folder of them, with its first
    # and last record, the logs whose first is much later than that and those
    # whose last is much earlier ($LogSpanDiffersBy), those with most records
    # first. -EachLog, for JSON Lines: then a line a log. -Spans: Get-EventLogSpan's. Pure.
    param($Spans, [bool]$KnownUtc, [bool]$EachLog)
    $lines = [System.Collections.Generic.List[object]]::new()
    $folders = [System.Collections.Specialized.OrderedDictionary]::new([System.StringComparer]::Ordinal)
    foreach ($span in $Spans) {
        $folder = $span['Path'].Substring(0, [Math]::Max(0, $span['Path'].LastIndexOf('\')))
        if (-not $folders.Contains($folder)) { $folders[$folder] = [System.Collections.Generic.List[object]]::new() }
        $folders[$folder].Add($span)
    }
    # To the second: a log's reach needs no more.
    $say = { param($time) (ConvertTo-TimeText -Time $time -KnownUtc $KnownUtc) -creplace '\.[0-9]{7}', '' }
    foreach ($pair in $folders.GetEnumerator()) {
        $first = [DateTime]::MaxValue; $last = [DateTime]::MinValue
        foreach ($span in $pair.Value) {
            if ($span['First'] -lt $first) { $first = $span['First'] }
            if ($span['Last'] -gt $last) { $last = $span['Last'] }
        }
        $later = [System.Collections.Generic.SortedDictionary[string, string]]::new([System.StringComparer]::Ordinal)
        $earlier = [System.Collections.Generic.SortedDictionary[string, string]]::new([System.StringComparer]::Ordinal)
        foreach ($span in $pair.Value) {
            $name = $span['Path'].Substring($span['Path'].LastIndexOf('\') + 1) -creplace '\.[Ee][Vv][Tt][Xx]\z', ''
            $order = ([int]::MaxValue - $span['Records']).ToString('D10') + $span['Path']
            if ($span['First'] - $first -gt $LogSpanDiffersBy) { $later[$order] = $name + ' ' + (& $say $span['First']) }
            if ($last - $span['Last'] -gt $LogSpanDiffersBy) { $earlier[$order] = $name + ' ' + (& $say $span['Last']) }
        }
        $value = 'their live records of every event: first ' + (& $say $first) + ', last ' + (& $say $last)
        if ($later.Count -gt 0) { $value += '; first more than a day later in: ' + ($later.Values -join ', ') }
        if ($earlier.Count -gt 0) { $value += '; last more than a day earlier in: ' + ($earlier.Values -join ', ') }
        $lines.Add((New-OverviewLine -Section 'Searched' -Item 'time span of the event logs with a row' -Value $value -Count $pair.Value.Count -RestsOn $pair.Key `
                    -Keys ([ordered]@{ First = (ConvertTo-TimeText -Time $first -KnownUtc $KnownUtc); Last = (ConvertTo-TimeText -Time $last -KnownUtc $KnownUtc) })))
    }
    if (-not $EachLog) { return ,$lines }
    foreach ($span in $Spans) {
        $lines.Add((New-OverviewLine -Section 'Searched' -Item 'event log' -Value $span['Path'] -Count $span['Records'] -RestsOn 'its live records of every event' `
                    -Keys ([ordered]@{ First = (ConvertTo-TimeText -Time $span['First'] -KnownUtc $KnownUtc); Last = (ConvertTo-TimeText -Time $span['Last'] -KnownUtc $KnownUtc) })))
    }
    return ,$lines
}

function Test-WindowsOldInInput {
    # Whether the input's listing (-Intake) names a folder Windows.old or
    # anything below it, read or not. By the stored paths, so that it holds of
    # loose files too. Pure.
    param($Intake)
    if ($null -eq $Intake) { return $false }
    foreach ($listed in $Intake['Files'], $Intake['NotRead']) {
        foreach ($entry in $listed) {
            $path = '\' + $entry['Path'].Replace('/', '\') + '\'
            if ($path.IndexOf('\Windows.old\', [StringComparison]::OrdinalIgnoreCase) -ge 0) { return $true }
        }
    }
    return $false
}

function Format-RulePlace {
    # The place of a rule of $FilesToReadRules in one installation, as the
    # overview writes it. Pure.
    param([hashtable]$Rule, [string]$Installation)
    $installationFolder = ''
    if ($Installation -ceq 'previous') { $installationFolder = 'Windows.old\' }
    $place = $installationFolder + $Rule['HostFolder']
    if ($Rule['FoldersBelow']) { $place += ' or a folder below it' }
    if ($null -ne $Rule['NotBelow']) { $place += ', ' + $installationFolder + $Rule['NotBelow'] + ' left out' }
    return $place
}

function Get-CollectorOutcome {
    # The collector's own words for each place of $FilesToReadRules it failed
    # on, by the place as Get-SearchedLine writes it: each outcome once, of the
    # main files not collected (-UncollectedFiles, $Run's). Pure.
    param([object[]]$UncollectedFiles)
    $outcomes = @{}
    foreach ($file in $UncollectedFiles) {
        if ($null -eq $file['Rule'] -or $null -ne (Get-FileRole -Name $file['Rule']['Role'])['Main']) { continue }
        $folder = Format-RulePlace -Rule $file['Rule'] -Installation $file['Installation']
        $place = @($ToolTable | Where-Object { $_['Name'] -ceq $file['Rule']['Tools'][0] })[0]['Reads'] + ' in ' + $folder
        if (-not $outcomes.ContainsKey($place)) { $outcomes[$place] = $file['Outcome'] }
        elseif (($outcomes[$place] -split '; ') -cnotcontains $file['Outcome']) { $outcomes[$place] += '; ' + $file['Outcome'] }
    }
    return $outcomes
}

function Get-SearchedLine {
    # Searched: what the run looked at, and what it did not. -CollectorFiles:
    # the listing rows of the collector's own records, $null for none;
    # -Rules: $FilesToReadRules; -CollectorOutcomes: the collector's own words
    # for a place it failed on, by the line's Item; -KindsWithRecord and
    # -KindsRead: kinds of record; -KnownUtc: whether the event records' times
    # are; -CaseIndicators: $Run.CaseIndicatorRows, $null with none given;
    # -FileOutcomes and -FilesPassedOver: $Run's; -LogSpans: Get-EventLogSpan's,
    # -EachLog as Get-LogSpanLine has it; -KindsWithNone: Get-KindWithNone's;
    # -HostRelease: the host release's Data ($Run.HostFacts), $null where not
    # known; -KindsNotRead: Get-KindNotRead's; -RowsPastBounds: the timeline's
    # rows that reach past a bound of the date window.
    param($IntakeCheck, $Intake, $FilesToRead, $FilesPassedOver, $CollectorFiles, $Rules, $CollectorOutcomes, $EventLogOutputs, $HiveReadings, $FileOutcomes,
        [int]$KindsWithRecord, [int]$KindsRead, $DateWindow, [bool]$KnownUtc, $CaseIndicators, $LogSpans, [bool]$EachLog, $KindsWithNone, $HostRelease, $KindsNotRead, [int]$RowsPastBounds = 0)
    $lines = [System.Collections.Generic.List[object]]::new()
    $add = {
        param([string]$Item, [string]$Value, $Count, [string]$RestsOn, $Keys)
        $lines.Add((New-OverviewLine -Section 'Searched' -Item $Item -Value $Value -Count $Count -RestsOn $RestsOn -Keys $Keys))
    }
    if ($null -eq $IntakeCheck) {
        & $add 'the collection against its reference hash' 'not checked' $null ''
    } else {
        # Its reason states the result too.
        & $add 'the collection against its reference hash' ($IntakeCheck['Reason'] -creplace '\s*\n\s*', ' ') $null $IntakeCheck['ReferencePath']
    }

    # A file is read where it was judged so: PASS, or WARN for a part of it.
    # A Prefetch file of zeros alone was not, one cut too (a WARN) among them, nor a
    # shortcut file of 0 bytes (a WARN).
    $filesRead = [System.Collections.Generic.HashSet[object]]::new()
    $filesOfNothing = [System.Collections.Generic.HashSet[object]]::new()
    foreach ($outcome in $FileOutcomes) {
        if ($outcome['Status'] -cnotin @('PASS', 'WARN', 'not read')) { continue }
        if (Test-FileOfNothing -Outcome $outcome) { $null = $filesOfNothing.Add($outcome['File']) } else { $null = $filesRead.Add($outcome['File']) }
    }
    $logs = 0; $logsFailed = 0; $records = [long]0; $leftOut = [long]0; $otherEvents = [long]0
    foreach ($output in $EventLogOutputs) {
        foreach ($fileOutput in $output['FileOutputs']) {
            if ($filesRead.Contains($fileOutput['File'])) { $logs++ } else { $logsFailed++ }
            $records += $fileOutput['Kept'] + $fileOutput['LeftOutByWindow']; $leftOut += $fileOutput['LeftOutByWindow']; $otherEvents += $fileOutput['LeftOutByEvent']
        }
    }
    # A record kept though outside the date window is in the section Records.
    $value = 'records of an event this release reads: ' + (Format-Count $records)
    if ($leftOut -gt 0) { $value += ', of them left out as outside the date window: ' + (Format-Count $leftOut) }
    $value += '; of other events: ' + (Format-Count $otherEvents)
    if ($logsFailed -gt 0) { $value += '; failed: ' + (Format-Count $logsFailed) + ', see Warnings' }
    & $add 'event logs read' $value $logs ''
    $lines.AddRange((Get-LogSpanLine -Spans $LogSpans -KnownUtc $KnownUtc -EachLog $EachLog))
    $hives = 0; $hivesFailed = 0
    foreach ($reading in $HiveReadings) {
        if ($reading['Alone']) { continue }
        if ($filesRead.Contains($reading['File'])) { $hives++ } else { $hivesFailed++ }
    }
    $value = ''
    if ($hivesFailed -gt 0) { $value = 'failed: ' + (Format-Count $hivesFailed) + ', see Warnings' }
    & $add 'registry hives read' $value $hives ''
    # SBECmd reads the users' hives too: by its own judgement of each. A hive's log has its
    # hive's tools, and is no hive.
    $userHives = @($FilesToRead | Where-Object { $_['Tools'] -ccontains 'SBECmd' -and $null -eq (Get-FileRole -Name $_['Role'])['Main'] })
    if ($userHives.Count -gt 0) {
        $shellBagsRead = [System.Collections.Generic.HashSet[object]]::new()
        foreach ($outcome in $FileOutcomes) {
            foreach ($judgement in $outcome['Judgements']) { if ($judgement['Tool'] -ceq 'SBECmd' -and $judgement['Problems'].Count -eq 0) { $null = $shellBagsRead.Add($outcome['File']) } }
        }
        $goneWithout = @($userHives | Where-Object { $_['ToolsGoneWithout'] -ccontains 'SBECmd' }).Count
        $failed = $userHives.Count - $shellBagsRead.Count - $goneWithout
        $values = @()
        if ($failed -gt 0) { $values += 'failed: ' + (Format-Count $failed) + ', see Warnings' }
        if ($goneWithout -gt 0) { $values += 'its tool gone without, not read: ' + (Format-Count $goneWithout) }
        & $add 'user hives read for ShellBags' ($values -join '; ') $shellBagsRead.Count ''
    }
    # The other kinds, a line for each the input holds: one with none is told
    # below, by its places.
    foreach ($role in $FileRoles) {
        if ($null -ne $role['Main'] -or $role['Role'] -cin @('event log', 'hive')) { continue }
        $ofRole = @($FilesToRead | Where-Object { $_['Role'] -ceq $role['Role'] })
        if ($ofRole.Count -eq 0) { continue }
        $readOfRole = 0; $failed = 0; $nothingToRead = 0; $goneWithout = 0
        foreach ($file in $ofRole) {
            if ($file['How'] -ceq 'not needed') { $goneWithout++ }
            elseif ($filesRead.Contains($file)) { $readOfRole++ }
            elseif ($filesOfNothing.Contains($file)) { $nothingToRead++ }
            else { $failed++ }
        }
        $values = @()
        if ($failed -gt 0) { $values += 'failed: ' + (Format-Count $failed) + ', see Warnings' }
        $holds = 'zeros alone'
        if ($role['Role'] -ceq 'shortcut file') { $holds = '0 bytes long' }
        if ($nothingToRead -gt 0) { $values += $holds + ', not read: ' + (Format-Count $nothingToRead) }
        if ($goneWithout -gt 0) { $values += 'its tool gone without, not read: ' + (Format-Count $goneWithout) }
        $tool = @($ToolTable | Where-Object { $_['Name'] -ceq $ofRole[0]['Tools'][0] })[0]
        & $add ($tool['Reads'] + ' read') ($values -join '; ') $readOfRole ''
    }
    & $add 'kinds of record with a record in the input' ('of ' + (Format-Count $KindsRead) + ' this release reads') $KindsWithRecord ''
    if ($null -ne $KindsWithNone -and $KindsWithNone['All'].Length -gt 0) {
        $value = 'none of those that most indicators read'
        if ($KindsWithNone['Main'].Length -gt 0) { $value = 'what only these show is not on the timeline: ' + (Format-KindList -Kinds $KindsWithNone['Main']) }
        $value += '; -JsonLines names every kind'
        if ($leftOut -gt 0) { $value += '; a record outside the date window counts as none' }
        & $add 'kinds of record with none read' $value $KindsWithNone['All'].Length `
            ('noctuary''s own choice of those to name: the kinds that ' + $MainKindIndicators + ' or more indicators read') ([ordered]@{ Names = $KindsWithNone['All'] })
    }

    if ($null -eq $DateWindow) {
        & $add 'date window' 'none given' $null ''
    } else {
        $bounds, $asGiven = (Format-DateWindow -DateWindow $DateWindow) -split "`n"
        & $add 'date window' $bounds $null (@($asGiven | ForEach-Object { $_.Trim() }) -join ' ')
        $applied = 'applied'
        if (-not $KnownUtc) { $applied = 'applied with the margin: its times are not known to be UTC' }
        foreach ($output in $EventLogOutputs) {
            $anyRead = $false
            foreach ($fileOutput in $output['FileOutputs']) { if ($filesRead.Contains($fileOutput['File'])) { $anyRead = $true; break } }
            if ($anyRead) { & $add ('date window on ' + $output['OutputFile']) $applied $null '' }
        }
        foreach ($reading in $HiveReadings) {
            if ($null -ne $reading['Output']) { & $add ('date window on ' + $reading['Output']['OutputFile']) 'not applied: its values are read whatever their time' $null '' }
        }
        & $add 'actions over a time' ('rows that reach past a bound of the date window, shown whole; one that began before it, with no end in the records ' +
            'noctuary reads, is not shown') $RowsPastBounds ''
    }

    # With nothing of Windows.old in the input, one line says so for all its
    # places; one the collector's record speaks of keeps its own.
    $windowsOldInInput = Test-WindowsOldInInput -Intake $Intake
    $windowsOldPlaceMissing = $false
    $placesSeen = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::OrdinalIgnoreCase)   # two rules can share one
    foreach ($rule in $Rules) {
        if ($null -ne (Get-FileRole -Name $rule['Role'])['Main']) { continue }   # a side file is said with its main file
        $places = [ordered]@{ current = Format-RulePlace -Rule $rule -Installation 'current' }
        if ($rule['BelowWindowsOld']) { $places['previous'] = Format-RulePlace -Rule $rule -Installation 'previous' }
        $tool = @($ToolTable | Where-Object { $_['Name'] -ceq $rule['Tools'][0] })[0]
        # As in the Warnings (Get-StageWarning): a file that later builds do not
        # have is said to be missing only on a host known to be of one that has.
        if ($null -ne $tool['LastBuild'] -and ($null -eq $HostRelease -or $HostRelease['Build'] -gt $tool['LastBuild'])) { continue }
        foreach ($installation in $places.Keys) {
            if (-not $placesSeen.Add($rule['Role'] + '|' + $places[$installation])) { continue }
            $found = $false
            foreach ($file in $FilesToRead) {
                if ($file['Role'] -cne $rule['Role']) { continue }
                # A loose file has no path on the host: it is of its role alone,
                # but beside a collection it is not the collection's.
                if ($null -eq $file['HostPath']) { if ($file['Beside']) { continue }; $found = $true; break }
                # A folder whose name -eq alone takes for the place's (a soft
                # hyphen in it) is not the place.
                if ((Get-RuleInstallation -HostPath $file['HostPath'] -Rule $rule -Comparison OrdinalIgnoreCase) -ceq $installation) { $found = $true; break }
            }
            if ($found) { continue }
            $place = $tool['Reads'] + ' in ' + $places[$installation]
            $value = 'not in the input'
            if ($CollectorOutcomes.ContainsKey($place)) { $value += '; the collector''s record: "' + $CollectorOutcomes[$place] + '"' }
            elseif ($installation -ceq 'previous' -and -not $windowsOldInInput) { $windowsOldPlaceMissing = $true; continue }
            & $add $place $value $null ''
        }
    }
    if ($windowsOldPlaceMissing) { & $add 'Windows.old' 'not in the input' $null '' }

    foreach ($kind in $KindsNotRead) { & $add $kind['Kind'] ('not read by this release; ' + $kind['Tool'] + ' reads them') $kind['Count'] '' }

    $reasons = [System.Collections.Specialized.OrderedDictionary]::new([System.StringComparer]::Ordinal)
    if ($null -ne $Intake) {
        $others = $Intake['Files'].Count
        foreach ($file in $FilesPassedOver) { $others-- }
        foreach ($file in $FilesToRead) { $others -= 1 + [int]($null -ne $file['Index']) }
        foreach ($file in $CollectorFiles) { if ($null -ne $file) { $others-- } }
        foreach ($kind in $KindsNotRead) { $others -= $kind['Count'] + $kind['IndexCount'] }
        if ($others -gt 0) { & $add 'other files in the input' 'not read by this release' $others '' }
        foreach ($file in $Intake['NotRead']) { $reasons[$file['Reason']] = 1 + $reasons[$file['Reason']] }
    }
    foreach ($file in $FilesPassedOver) { $reasons[$file['Reason']] = 1 + $reasons[$file['Reason']] }
    foreach ($file in $FilesToRead) {
        if ($null -ne $file['ReadPath']) { continue }
        $reason = [string]$file['Reason']
        if ($file['How'] -ceq 'not needed') { $reason = 'its tool was not found, gone on without at the analyst''s request' }
        $reasons[$reason] = 1 + $reasons[$reason]
    }
    foreach ($reason in $reasons.Keys) { & $add 'files not read' $reason $reasons[$reason] $NotReadFileName }

    if ($null -ne $CaseIndicators) {
        & $add 'case indicators' ('compared, letter case apart, with each whole value of a row''s records and of those it takes values from, a value''s part after its last \ or /, ' +
            'the address before a port, and each account its records name; not with one given by active window, nor inside a value; ' +
            'and with each path, file name and SHA-1 of Amcache, the ShimCache, MUICache and RecentFileCache') $null ''
    }
    return ,$lines
}

function Get-PastBoundCount {
    # How many rows of the timeline have one of $PeriodCaveats: they reach past
    # a bound of the date window. Pure.
    param($Rows)
    $rowCount = 0
    foreach ($row in $Rows) {
        if ($row['DroppedBy'] -cne '') { continue }
        foreach ($caveat in $row['Caveats']) { if ($PeriodCaveats.Values -ccontains $caveat) { $rowCount++; break } }
    }
    return $rowCount
}

function Get-JoinLine {
    # Joins: a line a join rule that made a tie (-JoinRuleCounts: $Run's;
    # -JoinRules by Name), the records left apart by reason, what could not be
    # settled outside the join rules (-NotSettled: an ordered dictionary, what
    # to how many; no line for a 0), one line of the rows whose records were
    # taken into the row of another act (-TakenIn: $Run's; none for a 0), the
    # rows that have an account from SRUM (-SrumAccounts; no line for a 0) or
    # values of their program's file (-FileValues: $Run's; no line for a 0), and
    # the rows of
    # $ActionTraces not used since the host's release is not determined, or
    # (-ReleaseStated) is none of $ReadableReleases. -HasDateWindow: whether one
    # is given, which these counts are made without.
    param($JoinRuleCounts, $JoinRules, $PairsLeftApart, [int]$TracesNotUsed, [bool]$ReleaseStated, $NotSettled, [int]$SrumAccounts = 0, $FileValues = @{}, $TakenIn = $null, [bool]$HasDateWindow = $false)
    $lines = [System.Collections.Generic.List[object]]::new()
    $over = ''
    if ($HasDateWindow) { $over = ', counted over all records read, those outside the date window among them' }
    foreach ($name in $JoinRuleCounts.Keys) {
        if ($JoinRuleCounts[$name] -eq 0) { continue }
        $rule = $JoinRules[$name][0]
        $lines.Add((New-OverviewLine -Section 'Joins' -Item $name -Value ('ties made' + $over) -Count $JoinRuleCounts[$name] -RestsOn ($rule['RestsOn'] + ' (' + $rule['Grade'] + ')')))
    }
    if ($lines.Count -eq 0) { $lines.Add((New-OverviewLine -Section 'Joins' -Item 'none' -Value 'no two records were joined' -Count 0)) }
    $reasons = [System.Collections.Specialized.OrderedDictionary]::new([System.StringComparer]::Ordinal)
    foreach ($pair in $PairsLeftApart) { $reasons[$pair['Why']] = 1 + $reasons[$pair['Why']] }
    foreach ($why in $reasons.Keys) { $lines.Add((New-OverviewLine -Section 'Joins' -Item 'records left apart' -Value ($why + $over) -Count $reasons[$why])) }
    foreach ($what in $NotSettled.Keys) {
        if ($NotSettled[$what] -eq 0) { continue }
        $lines.Add((New-OverviewLine -Section 'Joins' -Item ('not settled: ' + $what) -Value 'an order or a distance that cannot be told' -Count $NotSettled[$what]))
    }
    if ($null -ne $TakenIn) {
        $folded = 0
        $byRule = @(foreach ($name in $TakenIn.Keys) { if ($TakenIn[$name] -gt 0) { $folded += $TakenIn[$name]; $name + ' ' + (Format-Count $TakenIn[$name]) } })
        if ($folded -gt 0) {
            $lines.Add((New-OverviewLine -Section 'Joins' -Item 'taken in' -Value ('rows whose records stand on the row of the act they are part of: ' + ($byRule -join '; ') + $over) -Count $folded))
        }
    }
    if ($SrumAccounts -gt 0) {
        $lines.Add((New-OverviewLine -Section 'Joins' -Item 'account a program ran as, from SRUM' -Value 'rows given one, by the program''s file name only' -Count $SrumAccounts `
                    -RestsOn ($SrumUse['RestsOn'] + ' (' + $SrumUse['Grade'] + ')')))
    }
    foreach ($source in $FileValueSources) {
        if (-not $FileValues.Contains($source['Name']) -or $FileValues[$source['Name']] -eq 0) { continue }
        $lines.Add((New-OverviewLine -Section 'Joins' -Item ('values of a program''s file, from ' + $source['Name']) -Value 'rows given some, by the program''s path only' `
                    -Count $FileValues[$source['Name']] -RestsOn ($source['RestsOn'] + ' (' + $source['Grade'] + ')')))
    }
    if ($TracesNotUsed -gt 0) {
        $why = 'not used: the host''s release was not determined'
        if ($ReleaseStated) { $why = 'not used: the host''s release is not among those this version of noctuary knows' }
        $lines.Add((New-OverviewLine -Section 'Joins' -Item 'signs of an action held for some releases alone' -Value $why -Count $TracesNotUsed))
    }
    return ,$lines
}

function Get-RecordLine {
    # Records: the records handed on, in rows, in dropped rows alone,
    # and in no row by reason (-RecordCounts: $Run's).
    param($RecordCounts)
    $lines = [System.Collections.Generic.List[object]]::new()
    if ($null -eq $RecordCounts) {
        $lines.Add((New-OverviewLine -Section 'Records' -Item 'none' -Value 'the records were not counted'))
        return ,$lines
    }
    $lines.Add((New-OverviewLine -Section 'Records' -Item 'handed on by the reader' -Count $RecordCounts['HandedOn']))
    $lines.Add((New-OverviewLine -Section 'Records' -Item 'in rows' -Count $RecordCounts['InRows']))
    $lines.Add((New-OverviewLine -Section 'Records' -Item 'in rows of the noise file alone' -Value 'among those in rows' -Count $RecordCounts['Dropped']))
    foreach ($reason in $RecordCounts['NotInRows'].Keys) {
        $number = $RecordCounts['NotInRows'][$reason]
        if ($number -gt 0) { $lines.Add((New-OverviewLine -Section 'Records' -Item 'in no row' -Value $reason -Count $number)) }
    }
    return ,$lines
}

function Get-MetCondition {
    # What the run holds of all that Met in $GapStatements can name: each kind
    # of record, one taken into it too, and kind of action of a row, and each
    # word of $GapConditionWords that holds, as the comment there says it is
    # told. HashSet[string]. -ConditionValues: $GapConditionValues, the kind of
    # record and field that one of the words reads, the record one of a
    # row's own, not one taken in. -OwnPieces: the rows
    # of $OwnDescriptorPieces by Action, of the kinds of action and of record
    # the knowledge base has no piece for. -EngineSignRows: $Run's. Pure.
    param($HostFacts, $Intake, $FilesToRead, $HiveReadings, $Tools, $FileOutcomes, $Rows, $ConditionValues, $OwnPieces, [int]$EngineSignRows = 0)
    $met = [System.Collections.Generic.HashSet[string]]::new()
    $null = $met.Add('always')
    if ($EngineSignRows -gt 0) { $null = $met.Add('a sign read on an engine start') }

    $roles = $NoStrings
    if ($null -ne $HostFacts) { $roles = $HostFacts['Roles'] }
    $roleNotDetermined = $roles.Count -gt 1
    if ($roleNotDetermined) { $null = $met.Add('role not determined') }
    foreach ($role in $roles) { if ($role -cne 'workstation') { $null = $met.Add('a server') } }

    if ($null -ne $Intake) {
        if ($Intake['Recognised'] -eq $false) { $null = $met.Add('loose input') }
        if ($Intake['Layout'] -ceq 'Velociraptor') {
            $null = $met.Add('a Velociraptor collection')
            if ($Intake['Packing'] -ceq 'extracted') { $null = $met.Add('an extracted Velociraptor collection') }
        }
        if ($Intake['Layout'] -ceq 'KAPE' -and $Intake['Packing'] -ceq 'extracted' -and
            @($Intake['Files'] | Where-Object { Test-KapeLog -Name ($_['Path'] -replace '^.*[/\\]') -Log 'SkipLog.csv.csv' }).Count -eq 0) {
            $null = $met.Add('an extracted KAPE collection with no skip log')
        }
        $isZip = $Intake['Packing'] -cin @('zip', 'split zip')
        foreach ($listed in $Intake['Files'], $Intake['NotRead']) {
            foreach ($file in $listed) {
                if ($isZip -and $file['Path'] -cmatch '[^\x00-~]') { $null = $met.Add('a zip name outside ASCII') }
            }
        }
    }
    foreach ($file in $FilesToRead) {
        if ($null -eq $file['Decision']) { continue }
        if ($file['Decision']['Cut']) { $null = $met.Add('a cut file') }
        if ($file['Decision']['Padded']) { $null = $met.Add('a padded file') }
    }
    foreach ($reading in $HiveReadings) {
        $null = $met.Add('a hive read')
        if ($null -ne $reading['Output'] -and $reading['Output']['Reading'] -cne 'clean') { $null = $met.Add('a dirty hive') }
    }
    foreach ($tool in $Tools.Values) { if ($null -ne $tool['Build'] -and $tool['Build']['ClrHeader'] -ceq 'present') { $null = $met.Add('a .NET Framework tool') } }
    foreach ($outcome in $FileOutcomes) { if ($outcome['File']['Role'] -ceq 'event log' -and $outcome['Status'] -cne 'PASS') { $null = $met.Add('an event log not passed') } }

    # The one walk of the rows: no call in it but for an address not seen yet,
    # and for a phrase of our own until one is met.
    $ofPublicAddress = [System.Collections.Generic.Dictionary[string, object]]::new()
    foreach ($value in $ConditionValues) { $ofPublicAddress[$value['RecordKind']] = $value }
    $notPublic = [System.Collections.Generic.HashSet[string]]::new()
    $recordsSeen = [System.Collections.Generic.HashSet[int]]::new()
    foreach ($row in $Rows) {
        foreach ($action in $row['Actions']) { $null = $met.Add($action) }
        $records = $row['Records']
        if ($row['CrossReferences'].Count -gt 0) {
            $records = Get-RecordWithTakenIn -Row $row
            if ($records.Count -gt $row['Records'].Count) { $null = $met.Add('a record taken in') }
            foreach ($entry in $row['CrossReferences']) {
                if (-not $entry['TakenIn'] -or $null -eq $entry['Time']) { continue }
                if ($entry['Via'] -ceq $ConnectionEndedVia) { $null = $met.Add('a connection with its end') }
                if ($entry['Via'] -ceq $LogonSessionEndedVia) { $null = $met.Add('a logon session with its end') }
            }
        }
        $place = -1 # the row's own records come first
        foreach ($record in $records) {
            $place++
            if (-not $recordsSeen.Add($record['Id'])) { $null = $met.Add('a record on several rows') }
            foreach ($kind in $record['Kinds']) {
                $null = $met.Add($kind)
                if ($place -ge $row['Records'].Count -or -not $ofPublicAddress.ContainsKey($kind) -or $met.Contains($ofPublicAddress[$kind]['Word'])) { continue }
                $address = $record['Fields'][$ofPublicAddress[$kind]['Field']]
                if ($address -isnot [string] -or $notPublic.Contains($address)) { continue }
                if ((Get-OtherSidePlace -OtherSide $address -Held $NoStrings)['Place'] -eq 0) { $null = $met.Add($ofPublicAddress[$kind]['Word']) }
                else { $null = $notPublic.Add($address) }
            }
        }
        if ($row['OtherSide'].Length -gt 0) { $null = $met.Add('another host') }
        if ($roleNotDetermined -and $row['Criticality'] -ceq '6 not stated') { $null = $met.Add('a level not stated for the role') }
        if ($row['AttributionBasis'] -ceq 'active window') {
            $null = $met.Add('attribution by active window')
            foreach ($account in $row['Accounts']) { if ($account.EndsWith('$', [StringComparison]::Ordinal)) { $null = $met.Add('a name ending in $ by active window') } }
        }
        if ($row['AttributionBasis'] -ceq 'not determined') { $null = $met.Add('an account not determined') }
        foreach ($account in $row['Accounts']) { if ($account.StartsWith('S-1-', [StringComparison]::Ordinal)) { $null = $met.Add('an account shown as its SID') } }
        if ($null -ne $row['Time'] -and -not $row['TimeKnownUtc']) { $null = $met.Add('a time of unknown zone') }
        foreach ($time in $row['OtherTimes']) { if ($null -ne $time['Time'] -and -not $time['KnownUtc']) { $null = $met.Add('a time of unknown zone') } }
        if ($row['Tactics'] -ccontains 'not stated') { $null = $met.Add('a tactic not stated') }
        if ($row['Tactics'] -ccontains 'not told') { $null = $met.Add('a tactic not told') }
        if ($row['Tactics'].Count -gt 1 -and @('not stated', 'not told') -cnotcontains $row['Tactics'][0]) { $null = $met.Add('a tactic of several') }
        if ($row['Techniques'].Count -gt 1) { $null = $met.Add('several techniques') }
        foreach ($caveat in $row['Caveats']) {
            if ($caveat.StartsWith('join: rests on', [StringComparison]::Ordinal) -or $caveat.StartsWith('join: not shown on this release', [StringComparison]::Ordinal)) { $null = $met.Add('a join caveat') }
            if ($caveat.StartsWith('record: may repeat a record of', [StringComparison]::Ordinal)) { $null = $met.Add('a record that may repeat') }
        }
        if ($row['DroppedBy'] -cne '') { $null = $met.Add('rows in the noise file') }
        if ($OwnPieces.ContainsKey($row['Actions'][0]) -and -not $met.Contains('a phrase of our own')) {
            foreach ($piece in $OwnPieces[$row['Actions'][0]]) {
                foreach ($held in (Get-RowValue -Row $row -RecordKind $piece['RecordKind'] -Field $piece['Field'])) {
                    if ($held['Value'].Length -gt 0) { $null = $met.Add('a phrase of our own') }
                }
            }
        }
    }
    return ,$met
}

function Select-GapStatement {
    # The rows of -Statements ($GapStatements) that the run met (-IsMet), or
    # those it could have met and did not. One with no Met is neither: it is
    # of the build alone. -Met: Get-MetCondition's. Pure.
    param($Statements, $Met, [bool]$IsMet)
    $selected = [System.Collections.Generic.List[object]]::new()
    foreach ($row in $Statements) {
        if ($row['Met'].Count -eq 0) { continue }
        $holds = $false
        foreach ($name in $row['Met']) { if ($Met.Contains($name)) { $holds = $true; break } }
        if ($holds -eq $IsMet) { $selected.Add($row) }
    }
    return ,$selected
}

function Get-KnowledgeLine {
    # Knowledge: the point in time of the knowledge the script holds, then
    # what is not known and was met in this run, and how many more there are.
    # -All: each of those too, as the JSON Lines form has them. -Later:
    # $LaterKnowledge.
    param($PointInTime, $Statements, $Met, [bool]$All, $Later = @())
    $lines = [System.Collections.Generic.List[object]]::new()
    $lines.Add((New-OverviewLine -Section 'Knowledge' -Item 'point in time' -Value $PointInTime['Commit'] -RestsOn ($PointInTime['Build'] + ', ' + $PointInTime['Grading'])))
    foreach ($row in $Later) { $lines.Add((New-OverviewLine -Section 'Knowledge' -Item 'taken at a later commit' -Value ($row['Commit'] + ': ' + $row['Of']))) }
    foreach ($row in (Select-GapStatement -Statements $Statements -Met $Met -IsMet $true)) {
        $lines.Add((New-OverviewLine -Section 'Knowledge' -Item 'knowledge gap, met' -Value $row['Statement']))
    }
    $notMet = Select-GapStatement -Statements $Statements -Met $Met -IsMet $false
    if ($All) {
        foreach ($row in $notMet) { $lines.Add((New-OverviewLine -Section 'Knowledge' -Item 'knowledge gap, not met' -Value $row['Statement'])) }
    } elseif ($notMet.Count -gt 0) {
        $lines.Add((New-OverviewLine -Section 'Knowledge' -Item ((Format-Count $notMet.Count) + ' more') -Value 'not met in this run: named in the run log' -Count $notMet.Count))
    }
    return ,$lines
}

function Get-NoticeLine {
    # Notices: each licence that rule sets (-RuleSets) are under, once, and
    # ATT&CK's notice. The licences' texts are in the notices file.
    param($RuleSets, [string]$AttackNotice)
    $restsOn = 'THIRD-PARTY-NOTICES.txt, released with the script'
    $lines = [System.Collections.Generic.List[object]]::new()
    $wordsOfLicence = [System.Collections.Specialized.OrderedDictionary]::new([System.StringComparer]::Ordinal)
    foreach ($set in $RuleSets) { $wordsOfLicence[$set['Licence']] = @($wordsOfLicence[$set['Licence']] | Where-Object { $null -ne $_ }) + ($set['Words'] + 's') }
    foreach ($licence in $wordsOfLicence.Keys) {
        $lines.Add((New-OverviewLine -Section 'Notices' -Item 'detection rules' -RestsOn $restsOn `
                    -Value (($wordsOfLicence[$licence] -join ' and ') + ', changed for noctuary, under the ' + $licence)))
    }
    $lines.Add((New-OverviewLine -Section 'Notices' -Item 'MITRE ATT&CK' -Value $AttackNotice -RestsOn $restsOn))
    return ,$lines
}

function Get-RunLine {
    # Run: the script, the start, both checks as graded, the outcome they give
    # and each output file with its rows, a workbook's by sheet; the
    # overview's own (-Own) without, since they are not written yet.
    # -DetailsCalcCuts: the number of rows, the noise file's among them, whose
    # Details Calc does not show whole. -UsableFail: Get-UsableFailText's.
    param([string]$Version, [string]$ScriptSha256, $Started, $IntakeGrade, $ProcessingGrade, $Outcome, $Outputs, $Own, [int]$DetailsCalcCuts = 0,
        [string]$UsableFail = '')
    $lines = [System.Collections.Generic.List[object]]::new()
    $lines.Add((New-OverviewLine -Section 'Run' -Item 'script' -Value ('noctuary ' + $Version + ' (SHA-256 ' + $ScriptSha256 + ')')))
    if ($null -ne $Started) { $lines.Add((New-OverviewLine -Section 'Run' -Item 'started' -Value (Format-UtcTime $Started))) }
    foreach ($check in @('intake', $IntakeGrade), @('processing', $ProcessingGrade)) {
        $value = 'not graded'
        if ($null -ne $check[1]) { $value = $check[1]['Status'] + ': ' + $check[1]['Covers'] + '; ' + $check[1]['Detail'] }
        $lines.Add((New-OverviewLine -Section 'Run' -Item $check[0] -Value $value))
    }
    $lines.Add((New-OverviewLine -Section 'Run' -Item 'outcome' -Value ($Outcome['Outcome'] + ' (exit code ' + $Outcome['ExitCode'] + ')')))
    if ($UsableFail -ne '') { $lines.Add((New-OverviewLine -Section 'Run' -Item 'outputs after a FAIL' -Value $UsableFail)) }
    foreach ($file in $Outputs) {
        $places = @{ Name = $file['Name']; Rows = $file['Rows'] }
        if ($file['Form'] -ceq 'ods-part') { $places = Get-OdsSheetSplit -Name $file['Name'] -Rows $file['Rows'] -RowLimit $OdsSheetRowLimit }
        foreach ($place in $places) { $lines.Add((New-OverviewLine -Section 'Run' -Item 'output' -Value $place['Name'] -Count $place['Rows'])) }
    }
    foreach ($file in $Own) { $lines.Add((New-OverviewLine -Section 'Run' -Item 'output' -Value $file['Name'])) }
    if ($DetailsCalcCuts -gt 0) {
        $lines.Add((New-OverviewLine -Section 'Run' -Item 'Details not shown whole in Calc' -Count $DetailsCalcCuts -RestsOn 'run.log' `
                    -Value ('rows of the timeline and the noise file whose Details passes ' + (Format-Count $OdsShownCharacters) + ' characters; the cell holds it whole')))
    }
    return ,$lines
}

function Get-OverviewPart {
    # A line's parts, as Write-RowOutput takes them. In JSON Lines a count is
    # a number, null with none, Members stand in Value's place, a control
    # character stays as it is, and the line's own keys follow. Pure.
    param($Line)
    $texts = [string[]]@($Line['Section'], $Line['Item'], $Line['Value'], '', $Line['RestsOn'])
    $exact = [System.Collections.Specialized.OrderedDictionary]::new([System.StringComparer]::Ordinal)
    for ($i = 0; $i -lt $texts.Length; $i++) { $exact[$OverviewColumns[$i]] = $texts[$i] }
    $exact['Count'] = $Line['Count']
    if ($null -ne $Line['Count']) {
        $texts[3] = $Line['Count'].ToString([System.Globalization.CultureInfo]::InvariantCulture)
    }
    if ($null -ne $Line['Members']) { $exact['Value'] = $Line['Members'] }
    if ($null -ne $Line['Keys']) { foreach ($pair in $Line['Keys'].GetEnumerator()) { $exact[$pair.Key] = $pair.Value } }
    for ($i = 0; $i -lt $texts.Length; $i++) { $texts[$i] = ConvertTo-CellText -Text $texts[$i] }
    return @{ Cells = $texts; Exact = $exact }
}

function Invoke-OverviewOutput {
    # The step 'writing the overview': adds the rows' entries to $Run.Warnings,
    # then writes <host>_overview in each form asked for (Get-AskedForm); JSON
    # Lines alone has every line of Results, Other hosts and Noise rules, every
    # knowledge gap, each log, and each set of indicators not tested and each
    # reason. The knowledge gaps not met are
    # named in the run log.
    param([hashtable]$Run)
    $counts = $Run.RowCounts
    if ($null -eq $counts) { $counts = Get-RowCount -Rows $Run.Rows -Records $Run.Records }
    $fieldWordsByField = Group-TableRow -Rows $FieldWords -Field 'Field'
    $indicatorsByKey = Group-TableRow -Rows $Indicators -Field 'Indicator'
    $kindsByName = Group-TableRow -Rows $ActionKinds -Field 'Name'
    $hostTables = @{
        Rows = $Run.Rows; HostFacts = $Run.HostFacts; KindsByName = $kindsByName
        BroaderActions = (Group-TableRow -Rows $BroaderActions -Field 'Narrower'); RolesByKind = (Group-TableRow -Rows $FieldRoles -Field 'RecordKind')
    }
    if ($null -eq $Run.HostFacts) { $hostTables['HostFacts'] = @{ Addresses = $NoStrings } }
    $knownUtc = $null -ne $Run.HostClock -and $Run.HostClock['WrittenKnownUtc']
    $kindsWithRecord = 0
    if ($null -ne $Run.RecordsByKind) { $kindsWithRecord = $Run.RecordsByKind.Count }
    $joinRuleCounts = $Run.JoinRuleCounts
    if ($null -eq $joinRuleCounts) { $joinRuleCounts = @{} }
    $rowsByWindow = 0
    foreach ($row in $Run.Rows) { if ($row['AttributionBasis'] -ceq 'active window' -and $row['DroppedBy'] -ceq '') { $rowsByWindow++ } }
    # Without a release it knows, a trace held for some releases alone is not used.
    $tracesNotUsed = 0
    $releaseStated = $false
    if ($null -ne $Run.HostFacts -and $Run.HostFacts['Release'] -ceq '') {
        foreach ($trace in $ActionTraces) { if ($trace['Releases'].Count -gt 0) { $tracesNotUsed++ } }
        foreach ($trace in $Run.HeldTraces) { if ($trace['Releases'].Count -gt 0) { $tracesNotUsed-- } }
        $releaseStated = $null -ne $Run.HostFacts['Facts']['Host release']['Data']
    }
    # Checks not graded give FAIL, as in Complete-Run.
    $statuses = @{ IntakeStatus = ''; ProcessingStatus = '' }
    if ($null -ne $Run['IntakeGrade']) { $statuses['IntakeStatus'] = $Run['IntakeGrade']['Status'] }
    if ($null -ne $Run['ProcessingGrade']) { $statuses['ProcessingStatus'] = $Run['ProcessingGrade']['Status'] }

    $places = Get-WindowsPlaceByInstallation -Run $Run
    $unknownVolumes = @{}
    foreach ($installation in $places.Keys) { $unknownVolumes[$installation] = Get-UnknownVolumeCount -RecordsByKind $Run.RecordsByKind -Installation $installation -Place $places[$installation] }
    $entries = Get-WarningEntry -Counts $counts -UntestedFields $Run.UntestedFields -FolderNotKnown $Run.FolderNotKnown -NoiseCounts $Run.NoiseCounts -NoiseRules $NoiseRules -HostFacts $Run.HostFacts `
        -PatternsTimedOut $Run.PatternsTimedOut -TechniquesNotTold $Run.TechniquesNotTold -FieldWords $fieldWordsByField -CaveatMeanings $CaveatMeanings -Indicators $indicatorsByKey `
        -UnknownVolumes $unknownVolumes
    $Run.Warnings = @($Run.Warnings) + $entries.ToArray()
    $heldKinds = Get-HeldKind -Held $DescriptorPieces
    $ownPieces = Group-TableRow -Rows @(foreach ($piece in $OwnDescriptorPieces) { if (-not $heldKinds.Contains($piece['Action'] + "`n" + $piece['RecordKind'])) { $piece } }) -Field 'Action'
    $met = Get-MetCondition -HostFacts $Run.HostFacts -Intake $Run.Intake -FilesToRead $Run.FilesToRead -HiveReadings $Run.HiveReadings -Tools $Run.Tools `
        -FileOutcomes $Run.FileOutcomes -Rows $Run.Rows -ConditionValues $GapConditionValues -OwnPieces $ownPieces -EngineSignRows $Run.EngineSignRows

    $hostName = ''
    if ($null -ne $Run.HostFacts) { $hostName = $Run.HostFacts['Name'] }
    $files = @(foreach ($form in (Get-AskedForm -Arguments $Run.Arguments)) {
            New-RunOutputFile -Run $Run -HostName $hostName -Output 'overview' -Form $form -Noise $false -Columns $OverviewColumns
        })

    # A kind whose records are counted as not made into rows is neither among those
    # a run reads for its rows nor one of which none was read.
    $kindsOfRows = @($RecordKinds | Where-Object { $KindsWithNoRow -cnotcontains $_['Name'] })
    $searched = @{
        IntakeCheck = $Run.IntakeCheck; Intake = $Run.Intake; FilesToRead = $Run.FilesToRead; FilesPassedOver = $Run.FilesPassedOver
        CollectorFiles = @($Run.CollectorRecords['Uploads'], $Run.CollectorRecords['Log'], $Run.CollectorRecords['Manifest']) + @($Run.CollectorRecords['ArtifactUploads']) + @($Run.CollectorRecords['ArtifactMatches']) + @($Run.CollectorRecords['KapeLogs']); Rules = $FilesToReadRules
        CollectorOutcomes = (Get-CollectorOutcome -UncollectedFiles $Run.UncollectedFiles)
        EventLogOutputs = $Run.EventLogOutputs; HiveReadings = $Run.HiveReadings; FileOutcomes = $Run.FileOutcomes
        KindsWithRecord = $kindsWithRecord; KindsRead = $kindsOfRows.Count + $OtherRecordKinds.Count; DateWindow = $Run.DateWindow; KnownUtc = $knownUtc
        CaseIndicators = $Run.CaseIndicatorRows; LogSpans = (Get-EventLogSpan -EventLogOutputs $Run.EventLogOutputs -FileOutcomes $Run.FileOutcomes -Rows $Run.Rows)
        KindsWithNone = (Get-KindWithNone -RecordKinds $kindsOfRows -RecordKindTests $RecordKindTests -RecordsByKind $Run.RecordsByKind `
                -IndicatorTests $IndicatorTests -Least $MainKindIndicators -OtherRecordKinds $OtherRecordKinds)
        HostRelease = $null; KindsNotRead = $Run.KindsNotRead; RowsPastBounds = 0
    }
    if ($null -ne $Run.DateWindow) { $searched['RowsPastBounds'] = Get-PastBoundCount -Rows $Run.Rows }
    if ($null -ne $Run.HostFacts) { $searched['HostRelease'] = $Run.HostFacts['Facts']['Host release']['Data'] }
    # The noise rules in the words of the host's own Windows folder.
    $systemRoot = ''
    if ($null -ne $Run.HostFacts) { $systemRoot = $Run.HostFacts['SystemRoot'] }
    $hostRules = [object[]]@(Get-HostNoiseRule -Rules $NoiseRules -WindowsFolder $systemRoot)
    $previousFolder = Get-PreviousWindowsFolder -Run $Run
    $notCovered = ''
    if ($null -ne $previousFolder) {
        if ($previousFolder -eq '' -and $systemRoot) { $notCovered = 'Windows.old' }
        if ($previousFolder -ne '' -and -not $systemRoot) { $notCovered = 'the current installation' }
    }
    $untestedTables = @{
        Sets = $Run.UntestedSets; UntestedIndicators = $Run.UntestedIndicators; LeftOut = $IndicatorsLeftOut
        Indicators = $indicatorsByKey; FieldWords = $fieldWordsByField
    }
    $accountsTables = @{
        AccountsCounts = $Run.AccountsCounts; RowsByWindow = $rowsByWindow; LockStatement = $Run.LockStatement
        AccountNames = (Get-AccountName -Sessions $Run.LogonSessions); KnownUtc = $knownUtc
    }
    $sections = [ordered]@{
        'Warnings'              = Get-WarningLine -Warnings $Run.Warnings
        'Results'               = Get-ResultLine -Counts $counts -Levels $CriticalityLevels -ConditionCounts $Run.ConditionCounts -Folded $true
        'Indicator matches'     = Get-MatchLine -Rows $Run.Rows -Indicators $indicatorsByKey -DetectionRules (Group-TableRow -Rows $DetectionRules -Field 'Rule') `
            -RuleSets (Group-TableRow -Rows $RuleSets -Field 'Set')
        'Actions rated high'    = Get-RatedActionLine -Rows $Run.Rows -KindsByName $kindsByName
        'Case indicators'       = Get-CaseIndicatorLine -CaseIndicatorRows $Run.CaseIndicatorRows -CaseIndicatorAttempts $Run.CaseIndicatorAttempts `
            -CaseIndicatorLines $Run.CaseIndicatorLines -CaseIndicatorFileLines $Run.CaseIndicatorFileLines -CaseIndicatorEntryLines $Run.CaseIndicatorEntryLines -Rows $Run.Rows
        'Other hosts'           = Get-OtherHostLine @hostTables -Shown $OtherHostLinesShown
        'Host'                  = Get-HostLine -HostFacts $Run.HostFacts -HostClock $Run.HostClock -RoleTests (Group-TableRow -Rows $HostRoleTests -Field 'Statement')
        'Accounts'              = Get-AccountsLine @accountsTables -LogonDayLines @(Get-LogonDayLine -LogonDays $Run.LogonDays -KnownUtc $knownUtc -Shown $LogonAccountsShown)
        'Programs'              = Get-ProgramsLine -Lines $Run.ProgramLines -Rows $Run.Rows -HasDateWindow ($null -ne $Run.DateWindow)
        'Files'                 = Get-FilesLine -Lines $Run.UntimedFiles -HasDateWindow ($null -ne $Run.DateWindow)
        'Autostart entries'     = Get-AutostartLine -Run $Run -HasDateWindow ($null -ne $Run.DateWindow)
        'Searched'              = Get-SearchedLine @searched -EachLog $false
        'Indicators not tested' = Get-UntestedLine @untestedTables
        'Noise rules'           = Get-NoiseLine -NoiseRules $hostRules -NoiseCounts $Run.NoiseCounts -Folded $true -NotCovered $notCovered
        'Joins'                 = Get-JoinLine -JoinRuleCounts $joinRuleCounts -JoinRules (Group-TableRow -Rows $JoinRules -Field 'Name') `
            -PairsLeftApart $Run.PairsLeftApart -TracesNotUsed $tracesNotUsed -ReleaseStated $releaseStated -NotSettled $Run.NotSettled -SrumAccounts $Run.SrumAccounts `
            -FileValues $Run.FileValues -TakenIn $Run['TakenIn'] -HasDateWindow ($null -ne $Run.DateWindow)
        'Records'               = Get-RecordLine -RecordCounts $Run.RecordCounts
        'Knowledge'             = Get-KnowledgeLine -PointInTime $KnowledgePointInTime -Statements $GapStatements -Met $met -All $false -Later $LaterKnowledge
        'Notices'               = Get-NoticeLine -RuleSets $RuleSets -AttackNotice $AttackNotice
        'Run'                   = Get-RunLine -Version $NoctuaryVersion -ScriptSha256 $Run.ScriptSha256 -Started $Run.StartUtc -IntakeGrade $Run['IntakeGrade'] `
            -ProcessingGrade $Run['ProcessingGrade'] -Outcome (Get-RunOutcome -Stopped $false @statuses) -Outputs $Run.Outputs -Own $files `
            -DetailsCalcCuts $Run.DetailsCalcCuts.Count -UsableFail (Get-UsableFailText -Run $Run)
    }

    foreach ($line in (Get-ClearedSignLine -ClearedSigns $Run.ClearedSigns -Indicators $indicatorsByKey)) { $sections['Indicator matches'].Add($line) }
    foreach ($disk in $Run.UsbDisksWithNoRow) { $sections['Host'].Add((New-OverviewLine -Section 'Host' -Item $disk['Item'] -Value $disk['Value'])) }

    # The further sheets the overview itself needs in its workbook, each named
    # in a line more of it.
    foreach ($file in $files) {
        if ($file['Form'] -cne 'ods-part') { continue }
        $rows = 0
        foreach ($section in $sections.Values) { foreach ($line in $section) { $rows++ } }
        for ($number = 2; ; $number++) {
            $sheets = @(Get-OdsSheetSplit -Name $file['Name'] -Rows $rows -RowLimit $OdsSheetRowLimit)
            if ($sheets.Count -lt $number) { break }
            $sections['Run'].Add((New-OverviewLine -Section 'Run' -Item 'output' -Value $sheets[$number - 1]['Name']))
            $rows++
        }
    }

    # Each before it is opened, so that a run that stops finds it.
    $Run.Outputs += $files
    foreach ($file in $files) {
        if ($file['Form'] -ceq 'jsonl') {
            $sections['Results'] = Get-ResultLine -Counts $counts -Levels $CriticalityLevels -ConditionCounts $Run.ConditionCounts
            $sections['Noise rules'] = Get-NoiseLine -NoiseRules $hostRules -NoiseCounts $Run.NoiseCounts -NotCovered $notCovered
            $sections['Other hosts'] = Get-OtherHostLine @hostTables -Shown ([int]::MaxValue)
            $sections['Accounts'] = Get-AccountsLine @accountsTables -LogonDayLines @(Get-LogonDayLine -LogonDays $Run.LogonDays -KnownUtc $knownUtc -Shown ([int]::MaxValue))
            $sections['Knowledge'] = Get-KnowledgeLine -PointInTime $KnowledgePointInTime -Statements $GapStatements -Met $met -All $true -Later $LaterKnowledge
            $sections['Searched'] = Get-SearchedLine @searched -EachLog $true
            $sections['Indicators not tested'] = Get-UntestedLine @untestedTables -EachSet $true
        }
        $lines = [System.Collections.Generic.List[object]]::new()
        foreach ($section in $sections.Values) {
            # Write-RowOutput asks of each row which noise rule dropped it.
            foreach ($line in $section) { $line['DroppedBy'] = ''; $lines.Add($line) }
        }
        Write-RowOutput -Rows $lines -Files @($file) -ToParts { param($row) Get-OverviewPart -Line $row }
    }
    Add-RunLogField -Run $Run -Label 'Overview' -Value (@($files | ForEach-Object { $_['Name'] }) -join "`n")
    $notMet = Select-GapStatement -Statements $GapStatements -Met $met -IsMet $false
    $said = @('met: ' + (Format-Count (Select-GapStatement -Statements $GapStatements -Met $met -IsMet $true).Count)) + ('not met: ' + (Format-Count $notMet.Count))
    Add-RunLogField -Run $Run -Label 'Knowledge gaps' -Value (($said + @($notMet | ForEach-Object { $_['Statement'] })) -join "`n")
}

function Get-LogonDayLine {
    # The overview's lines on the days with a logon, in its section Accounts:
    # what was counted, then a line an account, at most -Shown, how many more
    # there are, and the account of Windows' setup, left out of the count. -LogonDays: Get-LogonDay's; -KnownUtc: whether the
    # records' times are known to be UTC. Pure.
    param($LogonDays, [bool]$KnownUtc, [int]$Shown)
    $restsOn = 'Security 4624 by the logon process User32 (inferred)'
    if ($null -eq $LogonDays) {
        return (New-OverviewLine -Section 'Accounts' -Item 'days with a logon' -Value ($HostFactNotDetermined + ': no Security record with a time was read') -RestsOn $restsOn)
    }
    $days = 'UTC days'
    if (-not $KnownUtc) { $days = 'days by the records'' own times, not known to be UTC,' }
    $said = ('counted: the {0} from {1} to {2}, that of the last event record read, on which an account logged on, unlocked or reconnected at the console or over Remote Desktop, ' +
        'whatever the date window. They do not show that a person sat there') -f $days, (Format-Day $LogonDays['From']), (Format-Day $LogonDays['To'])
    if ($null -ne $LogonDays['LogFrom']) { $said += '. The first Security record read is of {0}: no day before it is counted' -f (Format-Day $LogonDays['LogFrom']) }
    New-OverviewLine -Section 'Accounts' -Item ('accounts with a logon in the last {0} days' -f $LogonDaysCounted) -Value $said -Count $LogonDays['Accounts'].Count -RestsOn $restsOn
    $linesShown = [Math]::Min($Shown, $LogonDays['Accounts'].Count)
    for ($i = 0; $i -lt $linesShown; $i++) {
        $account = $LogonDays['Accounts'][$i]
        New-OverviewLine -Section 'Accounts' -Item 'days with a logon' -Value ('{0}, last {1}' -f $account['Name'], (Format-Day $account['Last'])) -Count $account['Days'] -RestsOn $account['Sid'] `
            -Keys ([ordered]@{ Account = $account['Name']; Sid = $account['Sid']; 'Last day' = (Format-Day $account['Last']) })
    }
    $more = $LogonDays['Accounts'].Count - $linesShown
    if ($more -gt 0) {
        New-OverviewLine -Section 'Accounts' -Item ((Format-Count $more) + ' more') -Value 'accounts with no more days than these; the JSON Lines form (-JsonLines) has each' -Count $more
    }
    foreach ($account in $LogonDays['Setup']) {
        New-OverviewLine -Section 'Accounts' -Item 'days with a logon, not counted' -Value ('{0}, last {1}: the account Windows'' setup makes for the first start (inferred)' -f $account['Name'], (Format-Day $account['Last'])) `
            -Count $account['Days'] -RestsOn $account['Sid'] -Keys ([ordered]@{ Account = $account['Name']; Sid = $account['Sid']; 'Last day' = (Format-Day $account['Last']) })
    }
}

function Get-ProgramsLine {
    # The overview's section Programs: the lines of the programs output, those
    # with a case indicator and, by level, those with an indicator, and the rows
    # of files recorded in Amcache, with the number of their entries where a row
    # has several.
    # -HasDateWindow: whether the run has one, which limits the rows alone. Pure.
    param($Lines, $Rows, [bool]$HasDateWindow = $false)
    $found = [System.Collections.Generic.List[object]]::new()
    $action = @($ProgramSources | Where-Object { $_['Name'] -ceq 'Amcache' })[0]['Action']
    $made = 0; $entries = 0
    foreach ($row in $Rows) { if ($row['Actions'] -ccontains $action -and $row['DroppedBy'] -ceq '') { $made++; $entries += $row['Records'].Count } }
    $told = 'on the timeline: no other row names the program'
    if ($entries -gt $made) { $told += '; entries: ' + (Format-Count $entries) }
    $shown = 'in the programs output: a file was there, no run of it is shown'
    if ($HasDateWindow) { $shown += '; not limited by the date window' }
    $found.Add((New-OverviewLine -Section 'Programs' -Item 'programs that no row names' -Value $shown -Count @($Lines).Count))
    $matched = Get-ProgramMatchCount -Lines $Lines
    if ($matched['OfCase'] -gt 0) { $found.Add((New-OverviewLine -Section 'Programs' -Item 'of them with a case indicator' -Value '1 critical' -Count $matched['OfCase'] -RestsOn 'case-indicators.txt')) }
    foreach ($level in $matched['Levels'].GetEnumerator()) {
        $found.Add((New-OverviewLine -Section 'Programs' -Item 'of them with an indicator' -Value $level.Key -Count $level.Value -RestsOn 'knowledge base'))
    }
    $found.Add((New-OverviewLine -Section 'Programs' -Item 'rows of a program''s file recorded in Amcache' -Value $told -Count $made))
    return ,$found
}

function Get-FilesLine {
    # The overview's section Files: the lines of the files output and those with a
    # match. -Lines: $Run.UntimedFiles, those that a row names among them;
    # -HasDateWindow: whether the run has one, which does not limit them. Pure.
    param($Lines, [bool]$HasDateWindow = $false)
    $found = [System.Collections.Generic.List[object]]::new()
    $written = @($Lines | Where-Object { -not $_['NamedByRow'] })
    $shown = 'in the files output: a record names each and gives it no time of its own'
    if ($HasDateWindow) { $shown += '; not limited by the date window' }
    $found.Add((New-OverviewLine -Section 'Files' -Item 'files, folders and addresses with no time' -Value $shown -Count $written.Count))
    $matched = @($written | Where-Object { $_['Matches'].Count -gt 0 }).Count
    if ($matched -gt 0) { $found.Add((New-OverviewLine -Section 'Files' -Item 'of them with a case indicator' -Value '1 critical' -Count $matched -RestsOn 'case-indicators.txt')) }
    return ,$found
}

function Get-MissingStartupFolder {
    # Whose Startup folder no file of the input is of, in a collection: 'all users'
    # and the folder names of the users whose own hive is read, string[]. Windows
    # puts a desktop.ini in each, so a folder with none was not collected, or was
    # changed. Pure.
    param($Entries, [object[]]$Files)
    $seen = [System.Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
    foreach ($entry in $Entries) {
        if ($entry['Place']['Hive'] -cne 'folder' -or $entry['File']['Installation'] -ceq 'previous') { continue }
        $name = 'all users'
        if ($null -ne $entry['User']) { $name = $entry['User']['Folder'] }
        $null = $seen.Add($name)
    }
    $expected = @('all users') + @(foreach ($file in $Files) { if ([string]$file['HostPath'] -match '\A[A-Za-z]:\\Users\\(?<name>[^\\]+)\\NTUSER\.DAT\z' -and $Matches['name'] -ne 'Default') { $Matches['name'] } })
    foreach ($name in $expected) { if (-not $seen.Contains($name)) { $name } }
}

function Get-AutostartLine {
    # The overview's section Autostart entries: how many the output and its noise
    # file hold, those with a match, each indicator by itself, and those switched
    # off, and what neither tells, once. -HasDateWindow: whether the run has one, which does not limit them. Pure.
    param([hashtable]$Run, [bool]$HasDateWindow = $false)
    $found = [System.Collections.Generic.List[object]]::new()
    $section = @{ Section = 'Autostart entries' }
    $entries = @($Run.AutostartEntries)
    $kept = @($entries | Where-Object { $_['DroppedBy'] -ceq '' })
    $shown = 'in the autostart entries output: who set one is not recorded'
    if ($HasDateWindow) { $shown += '; not limited by the date window' }
    if ($Run.AutostartCounts['Read'] -eq 0) { $shown += '; no registry value of one was read' }
    $found.Add((New-OverviewLine @section -Item 'autostart entries that a clean install of Windows does not have' -Value $shown -Count $kept.Count))
    $matched = Get-ProgramMatchCount -Lines $kept
    if ($matched['OfCase'] -gt 0) { $found.Add((New-OverviewLine @section -Item 'of them with a case indicator' -Value '1 critical' -Count $matched['OfCase'] -RestsOn 'case-indicators.txt')) }
    # A line a title, as Get-MatchLine's, which names the rule's author (ADR 0008).
    $titles = [System.Collections.Generic.SortedDictionary[string, object]]::new([System.StringComparer]::Ordinal)
    foreach ($entry in $kept) {
        foreach ($match in $entry['Matches']) {
            if ($match['Indicator'] -ceq '') { continue }
            $key = $match['Criticality'] + "`n" + $match['Name']
            if (-not $titles.ContainsKey($key)) { $titles[$key] = @{ Match = $match; Count = 0; Keys = [System.Collections.Generic.SortedSet[string]]::new([System.StringComparer]::Ordinal) } }
            $titles[$key]['Count']++
            $null = $titles[$key]['Keys'].Add($match['Indicator'])
        }
    }
    $tables = @{ Indicators = (Group-TableRow -Rows $Indicators -Field 'Indicator'); DetectionRules = (Group-TableRow -Rows $DetectionRules -Field 'Rule'); RuleSets = (Group-TableRow -Rows $RuleSets -Field 'Set') }
    foreach ($title in $titles.Values) {
        $found.Add((New-OverviewLine @section -Item ('of them matching ' + $title['Match']['Name']) -Value $title['Match']['Criticality'] -Count $title['Count'] `
                    -RestsOn (Get-IndicatorOrigin -Keys $title['Keys'] @tables)))
    }
    $tagged = @($kept | Where-Object { (Get-AutostartTechnique -Entry $_) -cne '' }).Count
    if ($tagged -gt 0) { $found.Add((New-OverviewLine @section -Item 'of them with a technique' -Value 'what the entry is if the program it starts is hostile' -Count $tagged -RestsOn 'knowledge base')) }
    $off = @($kept | Where-Object { $_['SwitchedOff'] -cne '' }).Count
    if ($off -gt 0) { $found.Add((New-OverviewLine @section -Item 'of them switched off' -Value 'as of the collection' -Count $off)) }
    foreach ($name in @(foreach ($place in $AutostartPlaces) { $place['SignsLeftOut'] }) | Select-Object -Unique) {
        $unread = @($kept | Where-Object { $_['Place']['SignsLeftOut'] -ccontains $name }).Count
        if ($unread -eq 0) { continue }
        $title = @($Indicators | Where-Object { $_['Indicator'] -ceq $name })[0]['Title']
        $found.Add((New-OverviewLine @section -Item ('the indicator ' + $title) -Value 'not read on an entry of RunOnce or RunOnceEx: set-ups start their own next step from a Temp folder there' -Count $unread -RestsOn 'knowledge base'))
    }
    $starts = @($Run.AutostartStarts)
    $state = Join-LogState -States ([string[]]@((Get-StartLogState -Run $Run).Values))
    if ($state -ceq 'not read') { $found.Add((New-OverviewLine @section -Item 'starts by autostart entries on record' -Value 'the log of them was not read')) }
    elseif ($state -cne '') {
        $times = [object[]]@(foreach ($start in $starts) { foreach ($record in $start['First'], $start['Done']) { if ($null -ne $record -and $null -ne $record['Time']) { $record['Time'] } } })
        $reach = 'none in the log of them'
        if ($state -ceq 'in part') { $reach = 'none in the part of the log that was read' }
        if ($times.Count -gt 0) {
            [Array]::Sort($times)
            $reach = 'the first in the log of them at {0}: an entry with none logged can have run before' -f (ConvertTo-TimeText -Time $times[0] -KnownUtc $true)
            if ($state -ceq 'in part') { $reach += '; the log of them was read in part' }
        }
        $found.Add((New-OverviewLine @section -Item 'starts by autostart entries on record' -Value $reach -Count $starts.Count -RestsOn 'knowledge base'))
        $unnamed = @($starts | Where-Object { $_['Entries'].Count -eq 0 }).Count
        if ($unnamed -gt 0) { $found.Add((New-OverviewLine @section -Item 'of them by an entry not known by name' -Value 'the log does not name it, and no entry read has the command; one of RunOnce is gone once it has run' -Count $unnamed)) }
    }
    $ordinary = @($entries | Where-Object { $_['DroppedBy'] -ceq $OrdinaryEntryRule }).Count
    $found.Add((New-OverviewLine @section -Item 'autostart entries as on a clean install of Windows' -Value 'in its noise file, by place, name and command: the programs they name were not checked' -Count $ordinary -RestsOn 'knowledge base'))
    $inis = @($entries | Where-Object { $_['DroppedBy'] -ceq $DesktopIniRule }).Count
    if ($inis -gt 0) {
        $found.Add((New-OverviewLine @section -Item 'desktop.ini in a Startup folder' -Count $inis -RestsOn 'knowledge base' `
                    -Value 'in its noise file: Windows puts one in each, which most likely starts nothing; its attributes, which tell a changed one, were not read'))
    }
    $found.Add((New-OverviewLine @section -Item 'services and scheduled tasks' -Value 'not in the autostart entries output'))
    if ($null -eq $Run.Intake -or -not $Run.Intake['Recognised']) {
        $found.Add((New-OverviewLine @section -Item 'files of Startup folders' -Value 'not told among loose files, whose place on the host is not known'))
        return ,$found
    }
    $missing = @(Get-MissingStartupFolder -Entries $entries -Files $Run.FilesToRead)
    if ($missing.Count -gt 0) {
        $found.Add((New-OverviewLine @section -Item 'Startup folders with no file in the input' -Count $missing.Count `
                    -Value ('not even the desktop.ini that Windows puts there, so not known to be empty: ' + ($missing -join ', '))))
    }
    return ,$found
}
