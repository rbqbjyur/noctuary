# SPDX-License-Identifier: 0BSD
# Copyright (C) 2026 by outis
#
# Functions of noctuary, read by noctuary.ps1; not a script to run.

# The uses of programs and apps that SRUM counts. About once an hour, and as
# Windows shuts down, it writes a row for each program and account that used the
# host since the writing before. Such a row shows that the program ran in that
# time, and gives no start (the knowledge base, inferred). The rows
# of one program and account with no writing between them that lacks it, and no
# start of Windows, are one period, one record. A period in which another record
# shows a run of the program goes with that run's row; any other is a row of its
# own.

# What SRUM names that is no program, in either of its tables (the knowledge
# base, inferred): Windows' own parts, and a virtual machine's memory, whose
# name begins so and has no extension. SystemNames: MemCompression, the
# application timeline's name for Memory Compression, read under SYSTEM's SID
# alone.
$SrumNoPrograms = @{
    Names = @('Memory Compression', 'Registry', 'Secure System', 'System', 'System Interrupts'); Prefix = 'vmmem'
    SystemNames = @('MemCompression'); SystemSid = 'S-1-5-18'
}

# Where a record of a process's start or exit, or of a scheduled task's run,
# gives the program's path and the account it ran as, by kind of record. Path: ''
# for a record that gives the account alone. Sid: the first with an account's
# SID; a 4688's Target is set only where the new process has another token than
# its creator. Name: the field of a record that gives a name alone; Task
# Scheduler writes (NONE) there for no account. Proved: whether the path counts
# only where the file proves it (Get-PrefetchRun).
$ProgramRunFields = @(
    @{ RecordKind = 'Security 4688'; Path = 'NewProcessName'; Sid = @('TargetUserSid', 'SubjectUserSid'); Name = ''; Proved = $false }
    @{ RecordKind = 'Sysmon 1'; Path = 'Image'; Sid = @(); Name = 'User'; Proved = $false }
    @{ RecordKind = 'Prefetch run'; Path = 'FullPath'; Sid = @(); Name = ''; Proved = $true }
    @{ RecordKind = 'BAM value'; Path = 'ValueName'; Sid = @('SID'); Name = ''; Proved = $false }
    @{ RecordKind = 'Security 4689'; Path = 'ProcessName'; Sid = @('SubjectUserSid'); Name = ''; Proved = $false }
    @{ RecordKind = 'Sysmon 5'; Path = 'Image'; Sid = @(); Name = 'User'; Proved = $false }
    @{ RecordKind = 'TaskScheduler 100'; Path = ''; Sid = @(); Name = 'UserContext'; Proved = $false }
    @{ RecordKind = 'TaskScheduler 200'; Path = 'ActionName'; Sid = @(); Name = ''; Proved = $false }
    # Of a run whose start the log no longer holds: its end alone.
    @{ RecordKind = 'TaskScheduler 201'; Path = 'ActionName'; Sid = @(); Name = ''; Proved = $false }
    @{ RecordKind = 'TaskScheduler 102'; Path = ''; Sid = @(); Name = 'UserContext'; Proved = $false }
)

function Get-UsedProgramPath {
    # The path in the text by which SRUM names what was used, the name of the
    # group of services in brackets after it taken off; '' for a text that is
    # no path: an app package, or a service host under a name that SRUM gives
    # it. Pure.
    param([string]$Text)
    if (-not $Text.StartsWith('\Device\', [StringComparison]::OrdinalIgnoreCase)) { return '' }
    if ($Text.EndsWith(']', [StringComparison]::Ordinal)) {
        $end = $Text.LastIndexOf('.exe [', [StringComparison]::OrdinalIgnoreCase)
        if ($end -gt 0) { return $Text.Substring(0, $end + 4) }
    }
    return $Text
}

function Get-TimelineFileName {
    # The file name in the text by which SRUM's application timeline names a
    # program: the text itself, or the third of the six parts of an app
    # package's, the services after svchost.exe taken off. Pure.
    param([string]$Text)
    if ($Text.IndexOf('!') -ge 0) {
        $parts = $Text.Split('!')
        if ($parts.Length -eq 6) { return $parts[2] }
    } elseif ($Text.EndsWith(']', [StringComparison]::Ordinal)) {
        $end = $Text.IndexOf('.exe [', [StringComparison]::OrdinalIgnoreCase)
        if ($end -gt 0) { return $Text.Substring(0, $end + 4) }
    }
    return $Text
}

function Test-UsedProgram {
    # Whether that text, under that account's SID, names a program or an app: not
    # Windows' own parts, which are none ($SrumNoPrograms), nor nothing. Pure.
    param([string]$Text, [string]$Sid)
    if ($Text.Length -eq 0) { return $false }
    if ($Text.StartsWith('\', [StringComparison]::Ordinal)) { return $true }
    if ($Text.StartsWith($SrumNoPrograms['Prefix'], [StringComparison]::OrdinalIgnoreCase) -and $Text.IndexOf('.') -lt 0) { return $false }
    $names = $SrumNoPrograms['Names']
    if ([string]::Equals($Sid, $SrumNoPrograms['SystemSid'], [StringComparison]::Ordinal)) { $names += $SrumNoPrograms['SystemNames'] }
    foreach ($name in $names) { if ([string]::Equals($name, $Text, [StringComparison]::OrdinalIgnoreCase)) { return $false } }
    return $true
}

function Get-WindowsStart {
    # The times Windows started at, ticks in UTC, ascending: by the host's own
    # System log, as New-HostClock takes it, and by Windows.old's, since after an
    # upgrade in place the database can go back to before it. None of a time not
    # known to be UTC.
    # -Traces, -UtcFields, -LooseSystemLog, -LogReach: $Run's. Pure.
    param($RecordsByKind, $Traces, $UtcFields, [hashtable]$LooseSystemLog, $LogReach)
    $startTraces = @(Get-WindowsStartTrace -Traces $Traces | Where-Object { $RecordsByKind.ContainsKey($_['RecordKind']) })
    $ofStart = @{}
    foreach ($trace in $startTraces) { $ofStart[$trace['RecordKind']] = $RecordsByKind[$trace['RecordKind']] }
    $systemLogs = Get-SystemLogFile -RecordsByKind $ofStart -LogReach $LogReach
    $systemLog = $LooseSystemLog
    if ($systemLogs.Count -eq 1) { $systemLog = $systemLogs[0] }
    $starts = [System.Collections.Generic.SortedSet[long]]::new()
    foreach ($trace in $startTraces) {
        foreach ($record in $ofStart[$trace['RecordKind']]) {
            if ($record['Installation'] -cne 'previous' -and -not [object]::ReferenceEquals($record['File'], $systemLog)) { continue }
            $time = @{ Time = $null }
            if ($trace['TimeField'] -cne '') { $time = Get-RecordTime -Record $record -RecordKind $record['Kinds'][0] -Field $trace['TimeField'] -UtcFields $UtcFields }
            if ($null -eq $time['Time']) { $time = Get-RecordTime -Record $record -RecordKind $record['Kinds'][0] -Field $record['TimeField'] -UtcFields $UtcFields }
            if ($time['KnownUtc']) { $null = $starts.Add($time['Time'].Ticks) }
        }
    }
    return ,[long[]]@($starts)
}

function Get-SrumWriting {
    # The times SRUM wrote at, ticks, ascending, by one database's application
    # resource use, whatever programs its rows name. -Read: Read-ToolCsv's. Pure.
    param([hashtable]$Read)
    $written = [long[]]@(foreach ($time in $Read['Times']['Timestamp'].Values) { if ($null -ne $time.Utc) { $time.Utc.Ticks } })
    [Array]::Sort($written)
    return ,$written
}

function Join-UsePeriod {
    # The periods of one program and account, from the times of its rows: a List
    # of @{ First; Last; Line; Times; At; Length }, First and Last in ticks, Line
    # and Length those of the first row, Times the number of different times in
    # it, At those times, a List of ticks from the first on. A period ends where
    # SRUM wrote without the program before its next use, or Windows started.
    # -Ticks, -Lines: a row's time and line, in any order; -Writings, -Starts:
    # Get-SrumWriting's and Get-WindowsStart's; -Lengths: how long before its time
    # a row's use began, $null where the rows do not say. With no writing known,
    # nothing shows two rows to be one period. Pure.
    param([long[]]$Ticks, [long[]]$Lines, [long[]]$Writings, [long[]]$Starts, [long[]]$Lengths = $null)
    $order = [int[]]@(0..($Ticks.Length - 1))
    $sorted = [long[]]$Ticks.Clone()
    [Array]::Sort($sorted, $order)
    $periods = [System.Collections.Generic.List[object]]::new()
    $period = $null
    $lastWriting = 0 # the place in -Writings of the one that counts the last use
    $nextStart = 0   # and in -Starts of the first start after it
    for ($i = 0; $i -lt $sorted.Length; $i++) {
        $length = [long]0
        if ($null -ne $Lengths) { $length = $Lengths[$order[$i]] }
        # Not found: the complement of the next later one's place.
        $firstWriting = [Array]::BinarySearch($Writings, $sorted[$i] - $length)
        if ($firstWriting -lt 0) { $firstWriting = -bnot $firstWriting }
        if ($null -ne $period) { while ($nextStart -lt $Starts.Length -and $Starts[$nextStart] -le $period['Last']) { $nextStart++ } }
        if ($null -eq $period -or $firstWriting -gt $lastWriting + 1 -or $Writings.Length -eq 0 -or
            ($nextStart -lt $Starts.Length -and $Starts[$nextStart] -le $sorted[$i])) {
            $period = @{ First = $sorted[$i]; Last = $sorted[$i]; Line = $Lines[$order[$i]]; Times = 1; Length = $length; At = [System.Collections.Generic.List[long]]::new() }
            $period['At'].Add($sorted[$i])
            $periods.Add($period)
        } elseif ($sorted[$i] -ne $period['Last']) {
            $period['Last'] = $sorted[$i]
            $period['At'].Add($sorted[$i])
            $period['Times']++
        }
        $lastWriting = $firstWriting
        if ($length -gt 0) {
            $lastWriting = [Array]::BinarySearch($Writings, $sorted[$i])
            if ($lastWriting -lt 0) { $lastWriting = -bnot $lastWriting }
        }
    }
    return ,$periods
}

function Read-SrumUse {
    # The periods of use in the rows of one database's application resource use,
    # a List of @{ Text; Sid; First; Last; Line; Times; At; Began; Sent; Received }.
    # Text and Sid as SRUM has them; Began the time, in ticks, after which the
    # use was: the table's writing before the first one, or a later start of
    # Windows; -1 where neither is held. -Read: Read-ToolCsv's result; -Starts:
    # Get-WindowsStart's; -Seen: a HashSet of the rows met before, for one that a
    # second database holds again; -Counts: the rows that make no period of their
    # own, by why, added to.
    param([hashtable]$Read, [long[]]$Starts, $Seen, [hashtable]$Counts)
    $rowsOf = [System.Collections.Generic.Dictionary[string, object]]::new() # by Get-UseKey's key
    $ofName = [System.Collections.Generic.Dictionary[string, object]]::new() # and by the text and SID as written
    $times = $Read['Times']['Timestamp']
    # No call a row: a table can hold a hundred and fifty thousand.
    foreach ($row in $Read['Rows']) {
        $values = $row['Values']
        $utc = $times[$values['Timestamp']].Utc
        if ($null -eq $utc) { $Counts['NoTime']++; continue }
        $ticks = $utc.Ticks
        $text = $values['ExeInfo']
        $name = $text + "`n" + $values['Sid']
        $ofKey = $null
        if (-not $ofName.TryGetValue($name, [ref]$ofKey)) {
            $key = Get-UseKey -Text $text -Sid $values['Sid']
            if (-not $rowsOf.TryGetValue($key, [ref]$ofKey)) {
                $ofKey = @{
                    Key = $key; Text = $text; Sid = $values['Sid']; IsProgram = (Test-UsedProgram -Text $text -Sid $values['Sid'])
                    Ticks = [System.Collections.Generic.List[long]]::new(); Lines = [System.Collections.Generic.List[long]]::new()
                }
                $rowsOf[$key] = $ofKey
            }
            $ofName[$name] = $ofKey
        }
        if (-not $ofKey['IsProgram']) { $Counts['NoProgram']++; continue }
        if ($null -ne $Seen -and -not $Seen.Add($ofKey['Key'] + "`n" + $ticks)) { $Counts['Further']++; continue }
        $ofKey['Ticks'].Add($ticks)
        $ofKey['Lines'].Add($row['Line'])
    }

    $written = Get-SrumWriting -Read $Read
    $periods = [System.Collections.Generic.List[object]]::new()
    foreach ($ofKey in $rowsOf.Values) {
        if ($ofKey['Ticks'].Count -eq 0) { continue }
        $found = Join-UsePeriod -Ticks $ofKey['Ticks'].ToArray() -Lines $ofKey['Lines'].ToArray() -Writings $written -Starts $Starts
        $Counts['Further'] += $ofKey['Ticks'].Count - $found.Count
        foreach ($period in $found) {
            $began = [long]-1
            foreach ($bounds in $written, $Starts) {
                $before = [Array]::BinarySearch($bounds, $period['First'])
                if ($before -lt 0) { $before = -bnot $before }
                if ($before -gt 0) { $began = [Math]::Max($began, $bounds[$before - 1]) }
            }
            $periods.Add(@{
                    Text = $ofKey['Text']; Sid = $ofKey['Sid']; First = $period['First']; Last = $period['Last']; Line = $period['Line']
                    Times = $period['Times']; At = $period['At']; Began = $began; Sent = [long]0; Received = [long]0
                })
        }
    }
    return ,$periods
}

function Get-UseKey {
    # What tells one program's or app's rows of SRUM's from another's, in both
    # tables: the text that names it and the account. Network use has a path in
    # lower case; an app package's name is the same letter for letter (the
    # knowledge base, inferred). Pure.
    param([string]$Text, [string]$Sid)
    if ($Text.StartsWith('\Device\', [StringComparison]::OrdinalIgnoreCase)) { $Text = $Text.ToLowerInvariant() }
    return $Text + "`n" + $Sid
}

function Add-SrumNetworkUse {
    # Adds the bytes of one database's network use to the periods of the same
    # program or app and account, -Periods (Read-SrumUse's), one of whose rows
    # was written in the network use's minute, else the one before or after: SRUM
    # writes the two tables together. A host of services has no such row (the
    # knowledge base, inferred). The others: as there.
    param([hashtable]$Read, $Periods, [hashtable]$Counts)
    $named = [System.Collections.Generic.HashSet[string]]::new()
    foreach ($row in $Read['Rows']) { $null = $named.Add((Get-UseKey -Text $row['Values']['ExeInfo'] -Sid $row['Values']['Sid'])) }
    $periodAt = [System.Collections.Generic.Dictionary[string, object]]::new()
    foreach ($period in $Periods) {
        $key = Get-UseKey -Text $period['Text'] -Sid $period['Sid']
        if ($named.Contains($key)) { foreach ($at in $period['At']) { $periodAt[$key + "`n" + $at] = $period } }
    }
    $times = $Read['Times']['Timestamp']
    $minute = [TimeSpan]::TicksPerMinute
    $style = [Globalization.NumberStyles]::None
    $culture = [Globalization.CultureInfo]::InvariantCulture
    foreach ($row in $Read['Rows']) {
        $values = $row['Values']
        $utc = $times[$values['Timestamp']].Utc
        $use = $null
        if ($null -ne $utc) {
            $key = Get-UseKey -Text $values['ExeInfo'] -Sid $values['Sid']
            foreach ($apart in 0, (-$minute), $minute) { if ($periodAt.TryGetValue($key + "`n" + ($utc.Ticks + $apart), [ref]$use)) { break } }
        }
        if ($null -eq $use) { $Counts['NetworkAlone']++; continue }
        $sent = [long]0
        $received = [long]0
        if ([long]::TryParse($values['BytesSent'], $style, $culture, [ref]$sent)) { $use['Sent'] += $sent }
        if ([long]::TryParse($values['BytesReceived'], $style, $culture, [ref]$received)) { $use['Received'] += $received }
        $Counts['Further']++
    }
}

function New-UseRecord {
    # One period of use as a record (New-KeptRecord). Fields:
    #   ExeInfo       what was used, as SRUM names it
    #   Program       the program's path in it (Get-UsedProgramPath), where one is
    #   Sid           the account it ran as
    #   InUseAfter    the time the use is later than (Read-SrumUse's Began)
    #   LastRecorded, TimesRecorded   the last row's time and the number of
    #                 different times, where there are two or more; its caveat
    #                 is then the kind's RepeatedCaveat
    #   BytesSent, BytesReceived      of network use, summed, where not 0
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '',
        Justification = 'Makes an object in memory; changes nothing outside it.')]
    param([int]$Id, [hashtable]$Kind, [hashtable]$Period, [hashtable]$File, [string]$OutputFile, [bool]$KnownUtc)
    $fields = [System.Collections.Generic.Dictionary[string, object]]::new()
    $fields['ExeInfo'] = $Period['Text']
    $path = Get-UsedProgramPath -Text $Period['Text']
    if ($path.Length -gt 0) { $fields['Program'] = $path }
    if ($Period['Sid'].Length -gt 0) { $fields['Sid'] = $Period['Sid'] }
    if ($Period['Began'] -ge 0) { $fields['InUseAfter'] = ConvertTo-TimeText -Time ([DateTime]::new($Period['Began'], [DateTimeKind]::Utc)) -KnownUtc $KnownUtc }
    $caveat = $Kind['Caveat']
    if ($Period['Times'] -gt 1) {
        $caveat = $Kind['RepeatedCaveat']
        $fields['LastRecorded'] = ConvertTo-TimeText -Time ([DateTime]::new($Period['Last'], [DateTimeKind]::Utc)) -KnownUtc $KnownUtc
        $fields['TimesRecorded'] = $Period['Times'].ToString([Globalization.CultureInfo]::InvariantCulture)
    }
    foreach ($of in 'Sent', 'Received') {
        if ($Period[$of] -gt 0) { $fields['Bytes' + $of] = $Period[$of].ToString([Globalization.CultureInfo]::InvariantCulture) }
    }
    $time = [DateTime]::new($Period['First'], [DateTimeKind]::Utc)
    $record = New-KeptRecord -Id $Id -Kinds $Kind['Name'] -Fields $fields -Time $time -TimeText (ConvertTo-TimeText -Time $time -KnownUtc $KnownUtc) `
        -TimeField $Kind['TimeField'] -TimeLabel ('SrumECmd ' + $Kind['TimeField']) -File $File -OutputFile $OutputFile -Line $Period['Line'] -Caveat $caveat
    $record['PeriodStart'] = $time
    if ($Period['Began'] -ge 0) { $record['PeriodStart'] = [DateTime]::new($Period['Began'], [DateTimeKind]::Utc) }
    $record['PeriodEnd'] = [DateTime]::new($Period['Last'], [DateTimeKind]::Utc)
    $record['PeriodKnownUtc'] = $KnownUtc
    return $record
}

function Get-NamedFile {
    # Those of -Names, a HashSet of file names, that no record of -Records
    # names in a field holding a program's path or name ($ProgramFields),
    # whatever the date window. Changes nothing given.
    param($Names, $Records)
    $left = [System.Collections.Generic.HashSet[string]]::new($Names, [StringComparer]::OrdinalIgnoreCase)
    $fieldsOf = @{}
    foreach ($row in $ProgramFields) {
        if ($row['Holds'] -cne 'path' -and $row['Holds'] -cne 'name') { continue }
        if (-not $fieldsOf.ContainsKey($row['RecordKind'])) { $fieldsOf[$row['RecordKind']] = [System.Collections.Generic.List[string]]::new() }
        if (-not $fieldsOf[$row['RecordKind']].Contains($row['Field'])) { $fieldsOf[$row['RecordKind']].Add($row['Field']) }
    }
    $met = [System.Collections.Generic.HashSet[string]]::new()
    foreach ($record in $Records) {
        if ($left.Count -eq 0) { break }
        foreach ($kind in $record['Kinds']) {
            if (-not $fieldsOf.ContainsKey($kind)) { continue }
            foreach ($field in $fieldsOf[$kind]) {
                $value = $null
                if (-not $record['Fields'].TryGetValue($field, [ref]$value) -or $value -isnot [string]) { continue }
                # Most values come again and again.
                if ($met.Add($value)) { $null = $left.Remove($value.Substring($value.LastIndexOf('\') + 1)) }
            }
        }
    }
    return ,$left
}

function Read-TimelineUse {
    # The periods of use (Read-SrumUse's form) of the programs that SRUM's
    # application timeline alone names, by their file name: those of -Records
    # (New-ToolRecord), a row with an account and a time, whose name no record
    # of -Known has. A row's use began DurationMs before its EndTime (the
    # knowledge base, inferred). SRUM writes this table less often, so
    # a period ends by the writings of application resource use. -BoundsOf: a
    # database's record in $Run.FilesToRead to its @{ Writings; Starts }.
    param([object[]]$Records, $Known, $BoundsOf)
    $names = [System.Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
    $nameOf = [System.Collections.Generic.Dictionary[string, string]]::new()
    foreach ($record in $Records) {
        $text = $record['Values']['ExeInfo']
        if ($record['Values']['Sid'].Length -eq 0 -or $text.Length -eq 0) { continue }
        if (-not $nameOf.ContainsKey($text)) { $nameOf[$text] = Get-TimelineFileName -Text $text }
        $null = $names.Add($nameOf[$text])
    }
    $alone = Get-NamedFile -Names $names -Records $Known
    $rowsOf = [System.Collections.Generic.Dictionary[string, object]]::new([StringComparer]::OrdinalIgnoreCase)
    foreach ($record in $Records) {
        $values = $record['Values']
        if ($values['Sid'].Length -eq 0 -or $null -eq $record['TimeUtc'] -or -not $nameOf.ContainsKey($values['ExeInfo'])) { continue }
        $name = $nameOf[$values['ExeInfo']]
        # The whole text is asked, so that a package's file of such a name is a program.
        if (-not $alone.Contains($name) -or -not (Test-UsedProgram -Text $values['ExeInfo'] -Sid $values['Sid'])) { continue }
        $key = $name + "`n" + $values['Sid'] + "`n" + $record['OutputFile']
        if (-not $rowsOf.ContainsKey($key)) {
            $rowsOf[$key] = @{
                Text = $name; Sid = $values['Sid']; File = $record['File']; OutputFile = $record['OutputFile']
                Ticks = [System.Collections.Generic.List[long]]::new(); Lines = [System.Collections.Generic.List[long]]::new(); Lengths = [System.Collections.Generic.List[long]]::new()
            }
        }
        $length = [long]0
        if (-not [long]::TryParse($values['DurationMs'], [Globalization.NumberStyles]::None, [Globalization.CultureInfo]::InvariantCulture, [ref]$length)) { $length = 0 }
        $rowsOf[$key]['Ticks'].Add($record['TimeUtc'].Ticks)
        $rowsOf[$key]['Lines'].Add($record['Line'])
        $rowsOf[$key]['Lengths'].Add($length * [TimeSpan]::TicksPerMillisecond)
    }
    $periods = [System.Collections.Generic.List[object]]::new()
    foreach ($ofKey in $rowsOf.Values) {
        $bounds = $BoundsOf[$ofKey['File']]
        foreach ($period in (Join-UsePeriod -Ticks $ofKey['Ticks'].ToArray() -Lines $ofKey['Lines'].ToArray() -Lengths $ofKey['Lengths'].ToArray() -Writings $bounds['Writings'] -Starts $bounds['Starts'])) {
            $periods.Add(@{
                    Text = $ofKey['Text']; Sid = $ofKey['Sid']; First = $period['First']; Last = $period['Last']; Line = $period['Line']; Times = $period['Times']
                    Began = $period['First'] - $period['Length']; Sent = [long]0; Received = [long]0; File = $ofKey['File']; OutputFile = $ofKey['OutputFile']
                })
        }
    }
    return ,$periods
}

function Add-UseRecord {
    # Adds a record for each period of use to -Records and -RecordsByKind: of
    # SRUM's application resource use, then of the programs its application
    # timeline alone names. After every other kind of record, whose programs
    # those are held against. The rows that make no record of their own are
    # counted in $Run.UseRowCounts, and the periods' bounds are in $Run.UsePeriods.
    # What was read is in the run log. The other parameters: Add-OtherRecord's.
    param([hashtable]$Run, $Records, $RecordsByKind, $TimesNotRead, $TracesByKind)
    $Run.UsePeriods = [System.Collections.Generic.Dictionary[int, object]]::new()
    $Run.UseRowCounts = @{ Further = 0; NoProgram = 0; NoTime = 0; NetworkAlone = 0 }
    $kindOf = @{}
    foreach ($kind in $SrumPeriodUse['Kinds']) { $kindOf[$kind['Table']] = $kind }
    $to = @{ Run = $Run; Records = $Records; RecordsByKind = $RecordsByKind; TimesNotRead = $TimesNotRead; TracesByKind = $TracesByKind }

    $kind = $kindOf['AppResourceUseInfo']
    $knownUtc = $Run.UtcFields.Contains($kind['Name'] + '|' + $kind['TimeField'])
    $tables = @($Run.SrumUseTables)
    $ofUse = @($tables | Where-Object { $_['Table'] -ceq 'AppResourceUseInfo' })
    $seen = $null
    if ($ofUse.Count -gt 1) { $seen = [System.Collections.Generic.HashSet[string]]::new() }
    $starts = [long[]]@()
    if ($knownUtc) { $starts = Get-WindowsStart -RecordsByKind $RecordsByKind -Traces $Run.HeldTraces -UtcFields $Run.UtcFields -LooseSystemLog $Run.LooseSystemLog -LogReach $Run.LogReach }
    $boundsOf = [System.Collections.Generic.Dictionary[object, object]]::new()
    foreach ($database in $Run.FilesToRead) {
        if ($database.Role -cne 'SRUM database') { continue }
        $boundsOf[$database] = @{ Writings = [long[]]@(); Starts = $starts }
    }
    $rowCount = 0
    $periodCount = 0
    foreach ($table in $tables) { $rowCount += $table['Read']['Rows'].Count }
    foreach ($table in $ofUse) {
        $bounds = $boundsOf[$table['File']]
        $bounds['Writings'] = Get-SrumWriting -Read $table['Read']
        $periods = Read-SrumUse -Read $table['Read'] -Starts $bounds['Starts'] -Seen $seen -Counts $Run.UseRowCounts
        foreach ($network in $tables) {
            if ($network['Table'] -ceq 'NetworkUsages' -and [object]::ReferenceEquals($network['File'], $table['File'])) {
                Add-SrumNetworkUse -Read $network['Read'] -Periods $periods -Counts $Run.UseRowCounts
                $network['Taken'] = $true
            }
        }
        foreach ($period in $periods) {
            $record = New-UseRecord -Id $Records.Count -Kind $kind -Period $period -File $table['File'] -OutputFile $table['OutputFile'] -KnownUtc $knownUtc
            $Run.UsePeriods[$record['Id']] = $period
            Add-OtherRecord -Record $record @to
        }
        $periodCount += $periods.Count
    }
    # Of a database whose resource use could not be read.
    foreach ($network in $tables) { if ($network['Table'] -ceq 'NetworkUsages' -and -not $network['Taken']) { $Run.UseRowCounts['NetworkAlone'] += $network['Read']['Rows'].Count } }
    # The rows are not needed again, and are many.
    $Run.SrumUseTables = @()

    $kind = $kindOf['AppTimelineProvider']
    $timelineCount = 0
    if ($Run.ToolRecords.ContainsKey('SrumECmd') -and $Run.ToolRecords['SrumECmd'].Count -gt 0) {
        $knownUtc = $Run.UtcFields.Contains($kind['Name'] + '|' + $kind['TimeField'])
        $periods = Read-TimelineUse -Records $Run.ToolRecords['SrumECmd'] -Known $Records -BoundsOf $boundsOf
        foreach ($period in $periods) {
            Add-OtherRecord -Record (New-UseRecord -Id $Records.Count -Kind $kind -Period $period -File $period['File'] -OutputFile $period['OutputFile'] -KnownUtc $knownUtc) @to
        }
        $timelineCount = $periods.Count
    }
    if ($rowCount + $timelineCount -eq 0) { return }
    Write-RunLogField 'Programs in use' (@(
            'periods of use: {0}, of {1} rows of application resource use and network use' -f (Format-Count $periodCount), (Format-Count $rowCount)
            'periods of a program the application timeline alone names: {0}' -f (Format-Count $timelineCount)
        ) -join "`n")
}

function Get-RunOfProgram {
    # What an occurrence of a process's start or exit, or of a scheduled task's
    # run, shows of its program's run: @{ Path; First; Last; Sid; Name;
    # RecordId; OfTask }, $null where no record of it gives the program's path
    # and a place on the host's clock, or a task's run names no account. First
    # and Last: the places the program is known to have run at, from its start
    # to its exit where -StartOf or -ExitOf (each a record's Id to the other's
    # record) has it, or to the last record of the task's run. Sid, Name: the
    # account it ran as, '' where not given: the one of its token, a 4688's
    # Target where that is set, else its Subject, as a program runs as whoever
    # starts it. Pure.
    param([hashtable]$Occurrence, $StartOf, $ExitOf, [hashtable]$HostClock)
    $run = $null
    $account = @{ Sid = ''; Name = '' }
    foreach ($record in $Occurrence['Records']) {
        foreach ($fieldSet in $ProgramRunFields) {
            if ($record['Kinds'] -cnotcontains $fieldSet['RecordKind']) { continue }
            $fields = $record['Fields']
            foreach ($field in $fieldSet['Sid']) {
                $value = $fields[$field]
                if ($account['Sid'].Length -eq 0 -and $value -is [string] -and $value.StartsWith('S-1-', [StringComparison]::Ordinal) -and -not [string]::Equals($value, 'S-1-0-0', [StringComparison]::Ordinal)) { $account['Sid'] = $value }
            }
            if ($account['Name'].Length -eq 0 -and $fieldSet['Name'] -cne '' -and $fields[$fieldSet['Name']] -is [string] -and
                -not [string]::Equals($fields[$fieldSet['Name']], '(NONE)', [StringComparison]::Ordinal)) { $account['Name'] = $fields[$fieldSet['Name']] }
            if ($null -ne $run -or $record['OrderTicks'] -lt 0 -or -not (Test-PlacedByOwnTime -Record $record -HostClock $HostClock)) { continue }
            $path = $fields[$fieldSet['Path']]
            if ($path -isnot [string] -or $path.Length -eq 0) { continue }
            if ($fieldSet['Proved'] -and -not [string]::Equals($fields['PathValidated'], 'True', [StringComparison]::Ordinal)) { continue }
            $run = @{ Path = $path; First = $record['OrderTicks']; Last = $record['OrderTicks']; RecordId = $record['Id'] }
            if ($StartOf.ContainsKey($record['Id']) -and $StartOf[$record['Id']]['OrderTicks'] -ge 0) { $run['First'] = [Math]::Min($run['First'], $StartOf[$record['Id']]['OrderTicks']) }
            if ($ExitOf.ContainsKey($record['Id'])) { $run['Last'] = [Math]::Max($run['Last'], $ExitOf[$record['Id']]['OrderTicks']) }
        }
    }
    if ($null -eq $run) { return $null }
    $run['Sid'] = $account['Sid']
    $run['Name'] = $account['Name']
    $run['OfTask'] = $Occurrence['Action'] -ceq 'scheduled task ran'
    if ($run['OfTask']) {
        if ($run['Name'].Length -eq 0) { return $null }
        foreach ($record in $Occurrence['Records']) { $run['Last'] = [Math]::Max($run['Last'], $record['OrderTicks']) }
    }
    return $run
}

function Get-SidsOfName {
    # The SIDs that the logons of the input give each account name, without its
    # domain, and Windows' own accounts: a Dictionary of the name, any letter
    # case, to a HashSet[string]. For a record that names an account by name
    # alone. Pure.
    param($RecordsByKind)
    $sidsOf = [System.Collections.Generic.Dictionary[string, object]]::new([StringComparer]::OrdinalIgnoreCase)
    $pairs = [System.Collections.Generic.List[object]]::new()
    foreach ($own in $WindowsOwnSids) { if ($own['Name'] -cne '') { $pairs.Add(@($own['Name'], $own['Sid'])) } }
    if ($RecordsByKind.ContainsKey('Security 4624')) {
        foreach ($record in $RecordsByKind['Security 4624']) { $pairs.Add(@($record['Fields']['TargetUserName'], $record['Fields']['TargetUserSid'])) }
    }
    foreach ($pair in $pairs) {
        if ($pair[0] -isnot [string] -or $pair[1] -isnot [string] -or $pair[0].Length -eq 0) { continue }
        if (-not $sidsOf.ContainsKey($pair[0])) { $sidsOf[$pair[0]] = [System.Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase) }
        $null = $sidsOf[$pair[0]].Add($pair[1])
    }
    return ,$sidsOf
}

function Test-SameRunAccount {
    # Whether a run (Get-RunOfProgram's) can be of the account of a use: yes
    # where its records give none; by SID; else by a name the input ties to that
    # SID. A name tied to none is not taken for it, so that the use keeps a row
    # of its own. Pure.
    param([hashtable]$ProgramRun, [string]$Sid, $SidsOfName)
    if ($ProgramRun['Sid'].Length -gt 0) { return [string]::Equals($ProgramRun['Sid'], $Sid, [StringComparison]::OrdinalIgnoreCase) }
    if ($ProgramRun['Name'].Length -eq 0) { return $true }
    $name = $ProgramRun['Name'].Substring($ProgramRun['Name'].LastIndexOf('\') + 1)
    return $SidsOfName.ContainsKey($name) -and $SidsOfName[$name].Contains($Sid)
}

function Test-RunOutside {
    # Whether the date window will take out the row of a program's start or exit,
    # by the time a row of it alone shows (-RowTimes: New-RowTimeReader's). Pure.
    param($Occurrence, $RowTimes, [hashtable]$DateWindow)
    $placedTicks = $null
    if ($Occurrence['WrittenLater']) { $placedTicks = $Occurrence['OrderTicks'] }
    $time = $RowTimes.Of((New-Row -Actions @($Occurrence['Action']) -Records $Occurrence['Records'] -Traces $Occurrence['Traces']), $placedTicks)
    if ($null -eq $time['Time']) { return $false }
    return (Get-DateWindowPlacement -Time $time['Time'] -TimeKnownUtc $time['KnownUtc'] -DateWindow $DateWindow) -ceq 'Outside'
}

function Get-HiveLaunch {
    # The launches of a program by its path that the users' hives hold, by that
    # path as compared: a Dictionary to a List of records. Pure.
    param($RecordsByKind, [string]$WindowsFolder)
    $launches = [System.Collections.Generic.Dictionary[string, System.Collections.Generic.List[object]]]::new()
    foreach ($kind in 'UserAssist value', 'RecentApps entry') {
        if (-not $RecordsByKind.ContainsKey($kind)) { continue }
        foreach ($record in $RecordsByKind[$kind]) {
            $path = ConvertTo-ComparedValue -Value (Get-RecordProgram -Record $record) -Compare 'program path' -WindowsFolder $WindowsFolder
            if ($null -eq $path) { continue }
            if (-not $launches.ContainsKey($path)) { $launches[$path] = [System.Collections.Generic.List[object]]::new() }
            $launches[$path].Add($record)
        }
    }
    return ,$launches
}

function Test-LaunchedInUse {
    # Whether the hive of a use's user holds one of -Launches (Get-HiveLaunch's
    # at the use's path) in the use's span. -Use: Invoke-UseJoin's. Pure.
    param([hashtable]$Use, $Launches, [string]$WindowsFolder)
    foreach ($launch in $Launches) {
        if (-not [string]::Equals([string]$launch['Fields']['SID'], [string]$Use['Record']['Fields']['Sid'], [StringComparison]::OrdinalIgnoreCase)) { continue }
        if ($launch['OrderTicks'] -lt $Use['First'] -or $launch['OrderTicks'] -gt $Use['Last']) { continue }
        if (Test-VolumeAgree -One (Get-RecordProgram -Record $launch) -Other $Use['Record']['Fields']['Program'] -WindowsFolder $WindowsFolder) { return $true }
    }
    return $false
}

function Invoke-UseJoin {
    # The step 'setting the uses beside the runs': a period of use in which
    # another record shows the same program, and the same account where it gives
    # one, to have run is no action of its own (the knowledge base,
    # inferred): a start, an exit or a kept Prefetch run in it, or a start
    # before it with its exit after it. It leaves $Run.Occurrences and goes into
    # $Run.UsesOfRun, the Id of that run's record to the uses its row cites; of
    # several runs in the period the first takes it. A BAM value tied to no
    # start or exit does not settle it. Nor does a use or a run with no place on
    # the host's clock. A scheduled task's run of the program takes a use that
    # none of those takes, and only one of one writing, under the account that
    # the run names, with no launch of the program in that account's hive in
    # the span; $Run.UsesOfTaskRuns gets the Ids of the uses it took, and
    # $Run.LaunchedUses those of the uses with such a launch. A
    # start or an exit that a row of its own would leave the date window with
    # does not take a use that is in the window, which could leave with it:
    # whether the two will be one row is not known yet. What was set beside what
    # is in the run log.
    param([hashtable]$Run)
    $Run.UsesOfRun = [System.Collections.Generic.Dictionary[int, System.Collections.Generic.List[object]]]::new()
    $Run.LaunchedUses = [System.Collections.Generic.HashSet[int]]::new()
    $Run.UsesOfTaskRuns = [System.Collections.Generic.HashSet[int]]::new()
    if ($null -eq $Run.RecordsByKind -or $null -eq $Run.HostClock -or $null -eq $Run.UsePeriods -or $Run.UsePeriods.Count -eq 0) { return }
    $windowsFolder = [string]$Run.HostFacts['SystemRoot']
    $clock = $Run.HostClock
    $spanStarts = $clock['SpanStarts']
    if ($null -ne $clock['Previous']) { $spanStarts = $clock['Previous']['SpanStarts'] + $spanStarts }
    $usesOfPath = [System.Collections.Generic.Dictionary[string, System.Collections.Generic.List[object]]]::new()
    $launches = Get-HiveLaunch -RecordsByKind $Run.RecordsByKind -WindowsFolder $windowsFolder
    foreach ($occurrence in $Run.Occurrences) {
        $record = $occurrence['Records'][0]
        if ($occurrence['Action'] -cne $SrumPeriodUse['Action'] -or -not $Run.UsePeriods.ContainsKey($record['Id'])) { continue }
        if (-not $record['Fields'].ContainsKey('Program') -or $record['OrderTicks'] -lt 0 -or -not (Test-PlacedByOwnTime -Record $record -HostClock $clock)) { continue }
        $path = ConvertTo-ComparedValue -Value $record['Fields']['Program'] -Compare 'program path' -WindowsFolder $windowsFolder
        if ($null -eq $path) { continue }
        $period = $Run.UsePeriods[$record['Id']]
        # A row's time is its minute, rounded down.
        $use = @{ Record = $record; First = $record['OrderTicks']; Last = (Get-RecordTicksPlace -Record $record -Ticks $period['Last'] -HostClock $clock)[-1] + [TimeSpan]::TicksPerMinute; Run = $null }
        # The period begins at the writing before, or at a later start of
        # Windows; where neither is known, no earlier than the row's own minute.
        if ($period['Began'] -ge 0) { $use['First'] = (Get-RecordTicksPlace -Record $record -Ticks $period['Began'] -HostClock $clock)[0] }
        foreach ($start in $spanStarts) { if ($start -gt $use['First'] -and $start -le $record['OrderTicks']) { $use['First'] = $start } }
        $isLaunched = $launches.ContainsKey($path) -and (Test-LaunchedInUse -Use $use -Launches $launches[$path] -WindowsFolder $windowsFolder)
        if ($isLaunched) { $null = $Run.LaunchedUses.Add($record['Id']) }
        $use['TaskRunMayTake'] = -not $isLaunched -and $period['Times'] -eq 1
        if (-not $usesOfPath.ContainsKey($path)) { $usesOfPath[$path] = [System.Collections.Generic.List[object]]::new() }
        $usesOfPath[$path].Add($use)
    }

    if ($usesOfPath.Count -gt 0) {
        $startOf = [System.Collections.Generic.Dictionary[int, object]]::new()
        $exitOf = [System.Collections.Generic.Dictionary[int, object]]::new()
        $Run.ProcessExits = Get-ProcessExitPair -RecordsByKind $Run.RecordsByKind
        foreach ($pair in $Run.ProcessExits) {
            $exitOf[$pair['Start']['Id']] = $pair['Exit']
            $startOf[$pair['Exit']['Id']] = $pair['Start']
        }
        $sidsOfName = Get-SidsOfName -RecordsByKind $Run.RecordsByKind
        $comparedOf = [System.Collections.Generic.Dictionary[string, string]]::new()
        $rowTimes = $null
        if ($null -ne $Run.DateWindow) { $rowTimes = New-RowTimeReader -Run $Run }
        foreach ($occurrence in $Run.Occurrences) {
            if (-not $occurrence['Shown'] -or $SrumPeriodUse['RunActions'] -cnotcontains $occurrence['Action']) { continue }
            $programRun = Get-RunOfProgram -Occurrence $occurrence -StartOf $startOf -ExitOf $exitOf -HostClock $clock
            if ($null -eq $programRun) { continue }
            $path = $programRun['Path']
            if (-not $comparedOf.ContainsKey($path)) { $comparedOf[$path] = [string](ConvertTo-ComparedValue -Value $path -Compare 'program path' -WindowsFolder $windowsFolder) }
            $uses = $null
            if (-not $usesOfPath.TryGetValue($comparedOf[$path], [ref]$uses)) { continue }
            $isRunOutside = $null # looked up for the first use it bears on
            foreach ($use in $uses) {
                if ($programRun['First'] -gt $use['Last'] -or $programRun['Last'] -lt $use['First']) { continue }
                if ($programRun['OfTask'] -and -not $use['TaskRunMayTake']) { continue }
                # A process's run takes a use before a task's run does; of one sort, the first.
                $holder = $use['Run']
                if ($null -ne $holder -and $programRun['OfTask'] -and -not $holder['OfTask']) { continue }
                if ($null -ne $holder -and $programRun['OfTask'] -eq $holder['OfTask'] -and $holder['First'] -le $programRun['First']) { continue }
                if ($null -ne $rowTimes -and $use['Record']['Placement'] -cne 'Outside') {
                    if ($null -eq $isRunOutside) { $isRunOutside = Test-RunOutside -Occurrence $occurrence -RowTimes $rowTimes -DateWindow $Run.DateWindow }
                    if ($isRunOutside) { continue }
                }
                if (-not (Test-VolumeAgree -One $path -Other $use['Record']['Fields']['Program'] -WindowsFolder $windowsFolder)) { continue }
                if (Test-SameRunAccount -ProgramRun $programRun -Sid ([string]$use['Record']['Fields']['Sid']) -SidsOfName $sidsOfName) { $use['Run'] = $programRun }
            }
        }
    }

    $taken = [System.Collections.Generic.HashSet[int]]::new()
    foreach ($uses in $usesOfPath.Values) {
        foreach ($use in $uses) {
            if ($null -eq $use['Run']) { continue }
            $id = $use['Run']['RecordId']
            if (-not $Run.UsesOfRun.ContainsKey($id)) { $Run.UsesOfRun[$id] = [System.Collections.Generic.List[object]]::new() }
            $Run.UsesOfRun[$id].Add($use['Record'])
            if ($use['Run']['OfTask']) { $null = $Run.UsesOfTaskRuns.Add($use['Record']['Id']) }
            $null = $taken.Add($use['Record']['Id'])
        }
    }
    if ($taken.Count -gt 0) {
        $left = [System.Collections.Generic.List[object]]::new()
        foreach ($occurrence in $Run.Occurrences) {
            if ($occurrence['Action'] -cne $SrumPeriodUse['Action'] -or -not $taken.Contains($occurrence['Records'][0]['Id'])) { $left.Add($occurrence) }
        }
        $Run.Occurrences = $left
    }
    Write-RunLogField 'Uses and runs' ("periods of use shown with a run of the program: {0}`nshown as an action of their own: {1}" -f (Format-Count $taken.Count), (Format-Count ($Run.UsePeriods.Count - $taken.Count)))
}

function Add-UseCrossReference {
    # On each row that holds a run's record (-UsesOfRun, Invoke-UseJoin's), one
    # taken in too, the uses set beside it, as cross-references: what they count is
    # of every run in the period, and their account is never the row's. Of a use
    # that a task's run took (-OfTaskRuns, the uses' Ids), the entry holds in
    # AsOwnRow the row the use would have been: the signs, the case indicators
    # and the file values read it as that, since a task's events give none of
    # its program's (ADR 0008). How many rows took one.
    param($Rows, $UsesOfRun, $UtcFields, $OfTaskRuns)
    $rowCount = 0
    if ($null -eq $UsesOfRun -or $UsesOfRun.Count -eq 0) { return $rowCount }
    foreach ($row in $Rows) {
        $cited = $false
        $records = $row['Records']
        if ($row['CrossReferences'].Count -gt 0) { $records = Get-RecordWithTakenIn -Row $row }
        foreach ($record in $records) {
            if (-not $UsesOfRun.ContainsKey($record['Id'])) { continue }
            foreach ($use in $UsesOfRun[$record['Id']]) {
                $kind = $use['Kinds'][0]
                $entry = @{
                    Record = $use; RecordKind = $kind; Via = $SrumPeriodUse['Via']; Brings = [string[]]$SrumPeriodUse['Brings']
                    Label = $SrumPeriodUse['TimeLabel']; Time = (Get-RecordTime -Record $use -RecordKind $kind -Field $use['TimeField'] -UtcFields $UtcFields)
                }
                if ($null -ne $OfTaskRuns -and $OfTaskRuns.Contains($use['Id'])) {
                    $entry['AsOwnRow'] = New-Row -Actions @($SrumPeriodUse['Action']) -Records @($use) -Traces @($null)
                }
                Add-RowCrossReference -Row $row -Entry $entry
            }
            $cited = $true
        }
        if ($cited) { $rowCount++ }
    }
    return $rowCount
}

function Set-UseNotDetermined {
    # After the attribution by the accounts the records name (Invoke-RowAccount):
    # a use under a person of a program of $NotDeterminedPrograms is not
    # determined, with that table's note, unless the entry leaves a launched use
    # the user's ($Run.LaunchedUses, Invoke-UseJoin).
    param([hashtable]$Run)
    $places = Get-WindowsPlaceByInstallation -Run $Run
    if ($places.Count -eq 0) { return }
    foreach ($row in $Run['Rows']) {
        # A use under no person's account names nobody already.
        if ($row['Actions'][0] -cne $SrumPeriodUse['Action'] -or $row['AttributionBasis'] -cne 'definitive') { continue }
        $entry = Get-NotDeterminedProgram -Row $row -Places $places
        if ($null -eq $entry -or ($entry['UnlessLaunched'] -and $Run['LaunchedUses'].Contains($row['Records'][0]['Id']))) { continue }
        $row['Accounts'] = [string[]]@()
        $row['AttributionBasis'] = 'not determined'
        $row['AttributionNote'] = $entry['Note']
    }
}
