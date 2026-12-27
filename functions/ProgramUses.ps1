# SPDX-License-Identifier: 0BSD
# Copyright (C) 2026 by outis
#
# Functions of noctuary, read by noctuary.ps1; not a script to run.

# The uses of programs and apps that SRUM counts. About once an hour, and as
# Windows shuts down, it writes a row for each program and account that used the
# host since the writing before. Such a row shows that the program ran in that
# time, and gives no start (the knowledge base at 473f1a24, inferred). The rows
# of one program and account with no long gap between them are one period, one
# record. A period in which another record shows a run of the program goes with
# that run's row; any other is a row of its own.

function Get-UsedProgramPath {
    # The path in the text by which SRUM names what was used, the name of the
    # group of services in brackets after it taken off; '' for a text that is
    # no path: an app package, or the made name of a host of services. Pure.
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
    # Whether that text names a program or an app: not Windows' own parts, which
    # are none ($SrumNoPrograms), nor nothing. Pure.
    param([string]$Text)
    if ($Text.Length -eq 0) { return $false }
    if ($Text.StartsWith('\', [StringComparison]::Ordinal)) { return $true }
    if ($Text.StartsWith($SrumNoPrograms['Prefix'], [StringComparison]::OrdinalIgnoreCase)) { return $false }
    foreach ($name in $SrumNoPrograms['Names']) { if ([string]::Equals($name, $Text, [StringComparison]::OrdinalIgnoreCase)) { return $false } }
    return $true
}

function Join-UsePeriod {
    # The periods of one program and account, from the times of its rows: a List
    # of @{ First; Last; Line; Times; At }, First and Last in ticks, Line that of
    # the first row, Times the number of different times in it, At those times,
    # a List of ticks from the first on. A period ends where the
    # next row's use begins more than -GapTicks after the last time.
    # -Ticks, -Lines: a row's time and line, in any order; -Lengths: how long
    # before its time a row's use began, $null where the rows do not say. Pure.
    param([long[]]$Ticks, [long[]]$Lines, [long]$GapTicks, [long[]]$Lengths = $null)
    $order = [int[]]@(0..($Ticks.Length - 1))
    $sorted = [long[]]$Ticks.Clone()
    [Array]::Sort($sorted, $order)
    $periods = [System.Collections.Generic.List[object]]::new()
    $period = $null
    for ($i = 0; $i -lt $sorted.Length; $i++) {
        $length = [long]0
        if ($null -ne $Lengths) { $length = $Lengths[$order[$i]] }
        if ($null -eq $period -or $sorted[$i] - $length - $period['Last'] -gt $GapTicks) {
            $period = @{ First = $sorted[$i]; Last = $sorted[$i]; Line = $Lines[$order[$i]]; Times = 1; Length = $length; At = [System.Collections.Generic.List[long]]::new() }
            $period['At'].Add($sorted[$i])
            $periods.Add($period)
        } elseif ($sorted[$i] -ne $period['Last']) {
            $period['Last'] = $sorted[$i]
            $period['At'].Add($sorted[$i])
            $period['Times']++
        }
    }
    return ,$periods
}

function Read-SrumUse {
    # The periods of use in the rows of one database's application resource use,
    # a List of @{ Text; Sid; First; Last; Line; Times; At; Began; Sent; Received }.
    # Text and Sid as SRUM has them; Began the time, in ticks, of the table's
    # writing before the first one, whatever programs it names, -1 where that is
    # the oldest held. -Read: Read-ToolCsv's result; -Seen: a HashSet of the
    # rows met before, for one that a second database holds again; -Counts: the
    # rows that go into no period, by why, added to. The date window is held
    # against each row. -KnownUtc: whether these times are held in UTC.
    param([hashtable]$Read, $Seen, [hashtable]$DateWindow, [bool]$KnownUtc, [hashtable]$Counts)
    $rowsOf = [System.Collections.Generic.Dictionary[string, object]]::new([StringComparer]::OrdinalIgnoreCase)
    $writings = [System.Collections.Generic.HashSet[long]]::new()
    $placementOf = [System.Collections.Generic.Dictionary[string, string]]::new()
    $times = $Read['Times']['Timestamp']
    # No call a row: a table can hold a hundred and fifty thousand.
    foreach ($row in $Read['Rows']) {
        $values = $row['Values']
        $timeText = $values['Timestamp']
        $utc = $times[$timeText].Utc
        if ($null -eq $utc) { $Counts['NoTime']++; continue }
        $ticks = $utc.Ticks
        $null = $writings.Add($ticks)
        if ($null -ne $DateWindow) {
            if (-not $placementOf.ContainsKey($timeText)) { $placementOf[$timeText] = Get-DateWindowPlacement -Time $utc -TimeKnownUtc $KnownUtc -DateWindow $DateWindow }
            if ($placementOf[$timeText] -ceq 'Outside') { $Counts['Outside']++; continue }
        }
        $text = $values['ExeInfo']
        $key = $text + "`n" + $values['Sid']
        $ofKey = $null
        if (-not $rowsOf.TryGetValue($key, [ref]$ofKey)) {
            $ofKey = @{
                Text = $text; Sid = $values['Sid']; IsProgram = (Test-UsedProgram -Text $text)
                Ticks = [System.Collections.Generic.List[long]]::new(); Lines = [System.Collections.Generic.List[long]]::new()
            }
            $rowsOf[$key] = $ofKey
        }
        if (-not $ofKey['IsProgram']) { $Counts['NoProgram']++; continue }
        if ($null -ne $Seen -and -not $Seen.Add($key + "`n" + $ticks)) { $Counts['Further']++; continue }
        $ofKey['Ticks'].Add($ticks)
        $ofKey['Lines'].Add($row['Line'])
    }

    $written = [long[]]@($writings)
    [Array]::Sort($written)
    $gapTicks = $SrumPeriodUse['GapMinutes'] * [TimeSpan]::TicksPerMinute
    $periods = [System.Collections.Generic.List[object]]::new()
    foreach ($ofKey in $rowsOf.Values) {
        if ($ofKey['Ticks'].Count -eq 0) { continue }
        $found = Join-UsePeriod -Ticks $ofKey['Ticks'].ToArray() -Lines $ofKey['Lines'].ToArray() -GapTicks $gapTicks
        $Counts['Further'] += $ofKey['Ticks'].Count - $found.Count
        foreach ($period in $found) {
            $before = [Array]::BinarySearch($written, $period['First']) - 1
            $began = [long]-1
            if ($before -ge 0) { $began = $written[$before] }
            $periods.Add(@{
                    Text = $ofKey['Text']; Sid = $ofKey['Sid']; First = $period['First']; Last = $period['Last']; Line = $period['Line']
                    Times = $period['Times']; At = $period['At']; Began = $began; Sent = [long]0; Received = [long]0
                })
        }
    }
    return ,$periods
}

function Add-SrumNetworkUse {
    # Adds the bytes of one database's network use to the periods of the same
    # program and account, -Periods (Read-SrumUse's), one of whose rows was
    # written within a minute of the network use's: SRUM writes the two tables
    # together. Held of a program named by its path alone, so an app package's
    # network use is tied to none (the knowledge base at 473f1a24, inferred).
    # The date window is held against each row. The others: as there.
    param([hashtable]$Read, $Periods, [hashtable]$DateWindow, [bool]$KnownUtc, [hashtable]$Counts)
    $periodsOf = [System.Collections.Generic.Dictionary[string, object]]::new([StringComparer]::OrdinalIgnoreCase)
    foreach ($period in $Periods) {
        $key = $period['Text'] + "`n" + $period['Sid']
        if (-not $periodsOf.ContainsKey($key)) { $periodsOf[$key] = [System.Collections.Generic.List[object]]::new() }
        $periodsOf[$key].Add($period)
    }
    $times = $Read['Times']['Timestamp']
    $placementOf = [System.Collections.Generic.Dictionary[string, string]]::new()
    $minute = [TimeSpan]::TicksPerMinute
    $style = [Globalization.NumberStyles]::None
    $culture = [Globalization.CultureInfo]::InvariantCulture
    foreach ($row in $Read['Rows']) {
        $values = $row['Values']
        $timeText = $values['Timestamp']
        $utc = $times[$timeText].Utc
        if ($null -ne $utc -and $null -ne $DateWindow) {
            if (-not $placementOf.ContainsKey($timeText)) { $placementOf[$timeText] = Get-DateWindowPlacement -Time $utc -TimeKnownUtc $KnownUtc -DateWindow $DateWindow }
            if ($placementOf[$timeText] -ceq 'Outside') { $Counts['Outside']++; continue }
        }
        $held = $null
        $use = $null
        if ($null -ne $utc -and $values['ExeInfo'].StartsWith('\Device\', [StringComparison]::OrdinalIgnoreCase) -and
            $periodsOf.TryGetValue($values['ExeInfo'] + "`n" + $values['Sid'], [ref]$held)) {
            foreach ($period in $held) {
                # The first row's time from a minute before on, or where it would stand.
                $at = $period['At'].BinarySearch($utc.Ticks - $minute)
                if ($at -lt 0) { $at = -bnot $at }
                if ($at -lt $period['At'].Count -and $period['At'][$at] -le $utc.Ticks + $minute) { $use = $period; break }
            }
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
    #   InUseAfter    the table's writing before the first one: the use is later
    #   LastRecorded, TimesRecorded   the last row's time and the number of
    #                 different times, where there are two or more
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
    if ($Period['Times'] -gt 1) {
        $fields['LastRecorded'] = ConvertTo-TimeText -Time ([DateTime]::new($Period['Last'], [DateTimeKind]::Utc)) -KnownUtc $KnownUtc
        $fields['TimesRecorded'] = $Period['Times'].ToString([Globalization.CultureInfo]::InvariantCulture)
    }
    foreach ($of in 'Sent', 'Received') {
        if ($Period[$of] -gt 0) { $fields['Bytes' + $of] = $Period[$of].ToString([Globalization.CultureInfo]::InvariantCulture) }
    }
    $time = [DateTime]::new($Period['First'], [DateTimeKind]::Utc)
    return New-KeptRecord -Id $Id -Kinds $Kind['Name'] -Fields $fields -Time $time -TimeText (ConvertTo-TimeText -Time $time -KnownUtc $KnownUtc) `
        -TimeField $Kind['TimeField'] -TimeLabel ('SrumECmd ' + $Kind['TimeField']) -File $File -OutputFile $OutputFile -Line $Period['Line'] -Caveat $Kind['Caveat']
}

function Get-NamedFile {
    # Those of -Names, a HashSet of file names, that no record of -Records in
    # the date window names in a field holding a program's path or name
    # ($ProgramFields), nor a use in it. Changes nothing given.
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
        if ($record['Placement'] -ceq 'Outside') { continue }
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
    # knowledge base at f9bf01a3, inferred).
    param([object[]]$Records, $Known, [hashtable]$DateWindow, [bool]$KnownUtc)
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
        if (-not $alone.Contains($name)) { continue }
        if ($null -ne $DateWindow -and (Get-DateWindowPlacement -Time $record['TimeUtc'] -TimeKnownUtc $KnownUtc -DateWindow $DateWindow) -ceq 'Outside') { continue }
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
        $gapTicks = $SrumPeriodUse['GapMinutes'] * [TimeSpan]::TicksPerMinute
        foreach ($period in (Join-UsePeriod -Ticks $ofKey['Ticks'].ToArray() -Lines $ofKey['Lines'].ToArray() -Lengths $ofKey['Lengths'].ToArray() -GapTicks $gapTicks)) {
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
    $Run.UseRowCounts = @{ Further = 0; NoProgram = 0; NoTime = 0; Outside = 0; NetworkAlone = 0 }
    $kindOf = @{}
    foreach ($kind in $SrumPeriodUse['Kinds']) { $kindOf[$kind['Table']] = $kind }
    $to = @{ Run = $Run; Records = $Records; RecordsByKind = $RecordsByKind; TimesNotRead = $TimesNotRead; TracesByKind = $TracesByKind }

    $kind = $kindOf['AppResourceUseInfo']
    $knownUtc = $Run.UtcFields.Contains($kind['Name'] + '|' + $kind['TimeField'])
    $tables = @($Run.SrumUseTables)
    $ofUse = @($tables | Where-Object { $_['Table'] -ceq 'AppResourceUseInfo' })
    $seen = $null
    if ($ofUse.Count -gt 1) { $seen = [System.Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase) }
    $rowCount = 0
    $periodCount = 0
    foreach ($table in $tables) { $rowCount += $table['Read']['Rows'].Count }
    foreach ($table in $ofUse) {
        $periods = Read-SrumUse -Read $table['Read'] -Seen $seen -DateWindow $Run.DateWindow -KnownUtc $knownUtc -Counts $Run.UseRowCounts
        foreach ($network in $tables) {
            if ($network['Table'] -ceq 'NetworkUsages' -and [object]::ReferenceEquals($network['File'], $table['File'])) {
                Add-SrumNetworkUse -Read $network['Read'] -Periods $periods -DateWindow $Run.DateWindow -KnownUtc $knownUtc -Counts $Run.UseRowCounts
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
        $periods = Read-TimelineUse -Records $Run.ToolRecords['SrumECmd'] -Known $Records -DateWindow $Run.DateWindow -KnownUtc $knownUtc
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
    # What an occurrence of a process's start or exit shows of its program's
    # run: @{ Path; First; Last; Sid; Name; RecordId; Record }, $null where no
    # record of it gives the program's path and a place on the host's clock.
    # First and Last: the places the program is known to have run at, from its
    # start to its exit where -StartOf or -ExitOf (each a record's Id to the
    # other's record) has it. Sid, Name: the account it ran as, '' where not
    # given: the one of its token, a 4688's Target where that is set, else its
    # Subject, as a program runs as whoever starts it. Pure.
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
            if ($account['Name'].Length -eq 0 -and $fieldSet['Name'] -cne '' -and $fields[$fieldSet['Name']] -is [string]) { $account['Name'] = $fields[$fieldSet['Name']] }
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

function Invoke-UseJoin {
    # The step 'setting the uses beside the runs': a period of use in which
    # another record shows the same program, and the same account where it gives
    # one, to have run is no action of its own (the knowledge base at 473f1a24,
    # inferred): a start, an exit or a kept Prefetch run in it, or a start
    # before it with its exit after it. It leaves $Run.Occurrences and goes into
    # $Run.UsesOfRun, the Id of that run's record to the uses its row cites; of
    # several runs in the period the first takes it. A BAM value tied to no
    # start or exit does not settle it. Nor does a use or a run with no place on
    # the host's clock. What was set beside what is in the run log.
    param([hashtable]$Run)
    $Run.UsesOfRun = [System.Collections.Generic.Dictionary[int, System.Collections.Generic.List[object]]]::new()
    if ($null -eq $Run.RecordsByKind -or $null -eq $Run.HostClock -or $null -eq $Run.UsePeriods -or $Run.UsePeriods.Count -eq 0) { return }
    $windowsFolder = [string]$Run.HostFacts['SystemRoot']
    $clock = $Run.HostClock
    $usesOfPath = [System.Collections.Generic.Dictionary[string, System.Collections.Generic.List[object]]]::new()
    foreach ($occurrence in $Run.Occurrences) {
        $record = $occurrence['Records'][0]
        if ($occurrence['Action'] -cne $SrumPeriodUse['Action'] -or -not $Run.UsePeriods.ContainsKey($record['Id'])) { continue }
        if (-not $record['Fields'].ContainsKey('Program') -or $record['OrderTicks'] -lt 0 -or -not (Test-PlacedByOwnTime -Record $record -HostClock $clock)) { continue }
        $path = ConvertTo-ComparedValue -Value $record['Fields']['Program'] -Compare 'program path' -WindowsFolder $windowsFolder
        if ($null -eq $path) { continue }
        $period = $Run.UsePeriods[$record['Id']]
        # A row's time is its minute, rounded down.
        $use = @{ Record = $record; First = $record['OrderTicks']; Last = (Get-OrderTicks -ClockMap $clock['Map'] -Ticks $period['Last'])[-1] + [TimeSpan]::TicksPerMinute; Run = $null }
        # The period begins at the writing before, or at a later start of
        # Windows; where neither is known, no earlier than the row's own minute.
        if ($period['Began'] -ge 0) { $use['First'] = (Get-OrderTicks -ClockMap $clock['Map'] -Ticks $period['Began'])[0] }
        foreach ($start in $clock['SpanStarts']) { if ($start -gt $use['First'] -and $start -le $record['OrderTicks']) { $use['First'] = $start } }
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
        foreach ($occurrence in $Run.Occurrences) {
            if (-not $occurrence['Shown'] -or $SrumPeriodUse['RunActions'] -cnotcontains $occurrence['Action']) { continue }
            $programRun = Get-RunOfProgram -Occurrence $occurrence -StartOf $startOf -ExitOf $exitOf -HostClock $clock
            if ($null -eq $programRun) { continue }
            $path = $programRun['Path']
            if (-not $comparedOf.ContainsKey($path)) { $comparedOf[$path] = [string](ConvertTo-ComparedValue -Value $path -Compare 'program path' -WindowsFolder $windowsFolder) }
            $uses = $null
            if (-not $usesOfPath.TryGetValue($comparedOf[$path], [ref]$uses)) { continue }
            foreach ($use in $uses) {
                if ($programRun['First'] -gt $use['Last'] -or $programRun['Last'] -lt $use['First']) { continue }
                if ($null -ne $use['Run'] -and $use['Run']['First'] -le $programRun['First']) { continue }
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
    # On each row that holds a run's record (-UsesOfRun, Invoke-UseJoin's), the
    # uses set beside it, as cross-references: what they count is of every run
    # in the period, and their account is never the row's. How many rows took one.
    param($Rows, $UsesOfRun, $UtcFields)
    $rowCount = 0
    if ($null -eq $UsesOfRun -or $UsesOfRun.Count -eq 0) { return $rowCount }
    foreach ($row in $Rows) {
        $cited = $false
        foreach ($record in $row['Records']) {
            if (-not $UsesOfRun.ContainsKey($record['Id'])) { continue }
            foreach ($use in $UsesOfRun[$record['Id']]) {
                $kind = $use['Kinds'][0]
                Add-RowCrossReference -Row $row -Entry @{
                    Record = $use; RecordKind = $kind; Via = $SrumPeriodUse['Via']; Brings = [string[]]$SrumPeriodUse['Brings']
                    Label = $SrumPeriodUse['TimeLabel']; Time = (Get-RecordTime -Record $use -RecordKind $kind -Field $use['TimeField'] -UtcFields $UtcFields)
                }
            }
            $cited = $true
        }
        if ($cited) { $rowCount++ }
    }
    return $rowCount
}
