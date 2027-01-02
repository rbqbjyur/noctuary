# SPDX-License-Identifier: 0BSD
# Copyright (C) 2026 by outis
#
# Functions of noctuary, read by noctuary.ps1; not a script to run.

# Stage 2: 2-active-windows/windows
# When the host ran (running periods) and when each account could act on it
# (active windows), ADR 0011. $WindowEdges says which kinds of action open
# and close them. Both are made by one walk over marks: what opened or
# closed something, in the order of the host's clock. A mark:
#   Place    long: the place of the action's own time, else of when it was
#            written: it bounds the span, and marks follow each other by it
#   Time     @{ Time; KnownUtc; Label }, that own time; $null where no action is there
#   Edge     'opens', 'closes', 'bounds' ($WindowEdges), or 'ends', a logoff
#   Because  the reason the accounts output gives
#   Reaches  'host' or 'logon session'
#   LogonKey the logon session it names (Get-LogonKey), '' for none; it
#            reaches that one's linked pair's other too
#   Reached  the logon sessions it reaches (Get-ActiveWindow's), for a logon session's mark
#   Record   the event record its time is of; $null where no action is there
#   Outside  whether that record is outside the date window

# How far apart two records of one resume can be: the most its records' ties
# by time allow between Kernel-General 1 and Power-Troubleshooter 1.
$SameResumeSeconds = 10

# How long before a System 7001 the logon that opened its session can be, at most.
$SignInSeconds = 60

# The logon types of a sign-in: one that can open a session at the console or over
# Remote Desktop.
$SignInLogonTypes = [string[]]@('2', '7', '10', '11')

# The logon types of a network logon: 8 is one whose password was passed on unhashed.
$NetworkLogonTypes = [string[]]@('3', '8')

function Get-WrittenTime {
    # When a record was written, as a time. Its zone is not said here: that
    # rests on the host's release, which Invoke-ActiveWindow adds. Pure.
    param([hashtable]$Record)
    $time = $Record['Time']
    if ($null -ne $time) { $time = [DateTime]::SpecifyKind($time, [DateTimeKind]::Unspecified) }
    return @{ Time = $time; KnownUtc = $false; Label = 'EvtxECmd TimeCreated' }
}

function Get-LogonKey {
    # What names one logon session on one host: the boot span and the logon ID
    # as a number. '' where the boot is not established or the ID is no
    # number, which ties nothing. Pure.
    param([int]$BootSpan, $LogonId)
    if ($BootSpan -lt 0 -or $LogonId -isnot [string]) { return '' }
    $number = ConvertTo-ComparedValue -Value $LogonId -Compare 'number'
    if ($null -eq $number) { return '' }
    return '{0}|{1}' -f $BootSpan, $number
}

function Get-EdgeMark {
    # A mark for each occurrence of the actions $WindowEdges names, unsorted.
    # An occurrence with no place marks nothing. Its first record is the one
    # that shows the action; the first record of LogonIdKind names the logon
    # session. OwnTime is Get-DatedOccurrence's; an occurrence without one is
    # dated by when its first record was written. A resume whose own time has no
    # place, its zone not known, is as long before its record's place as that time
    # is before the record was written, where that is at most $SameResumeSeconds:
    # so near, the two are in one zone, and the host can have gone back to sleep
    # before the record was written. Record: the one the mark's time is of, and
    # Outside is said of it. Pure.
    param([object[]]$Edges, $Occurrences)
    $marks = [System.Collections.Generic.List[object]]::new()
    foreach ($edge in $Edges) {
        if (-not $Occurrences.ContainsKey($edge['Action'])) { continue }
        foreach ($occurrence in $Occurrences[$edge['Action']]) {
            if ($occurrence['OrderTicks'] -lt 0) { continue }
            $place = $occurrence['OrderTicks']
            $ownTime = $occurrence['OwnTime']
            $dated = $occurrence['Records'][0]
            if ($null -ne $ownTime) {
                if ($null -ne $ownTime['DatedBy']) { $dated = $ownTime['DatedBy'] }
                $time = @{ Time = $ownTime['Time']; KnownUtc = $ownTime['KnownUtc']; Label = $ownTime['Label']; AsWritten = $ownTime['AsWritten'] }
                if ($ownTime['OrderTicks'] -ge 0) {
                    $place = $ownTime['OrderTicks']
                } elseif ($edge['Because'] -ceq 'resume' -and $null -ne $dated['Time'] -and $null -ne $time['Time'] -and $dated['OrderTicks'] -ge 0) {
                    $sinceResume = $dated['Time'].Ticks - $time['Time'].Ticks
                    if ($sinceResume -ge 0 -and $sinceResume -le $SameResumeSeconds * [TimeSpan]::TicksPerSecond) { $place = $dated['OrderTicks'] - $sinceResume }
                }
            } else {
                $time = Get-WrittenTime -Record $dated
            }
            $logonKey = ''
            if ($edge['Reaches'] -ceq 'logon session') {
                foreach ($record in $occurrence['Records']) {
                    if ($record['Kinds'] -cnotcontains $edge['LogonIdKind'] -or -not $record['Fields'].ContainsKey($edge['LogonIdField'])) { continue }
                    $logonKey = Get-LogonKey -BootSpan $record['BootSpan'] -LogonId $record['Fields'][$edge['LogonIdField']]
                    break
                }
            }
            $marks.Add(@{
                Place = $place; Time = $time; Edge = $edge['Edge']; Because = $edge['Because']
                Reaches = $edge['Reaches']; LogonKey = $logonKey; Reached = $NoObjects
                Outside = ($dated['Placement'] -ceq 'Outside'); Record = $dated
            })
        }
    }
    return ,$marks
}

function Sort-SpanMark {
    # Marks in the order of the host's clock. At one place: what stops the
    # host, what starts it, then a logon, what opens an active window, what
    # closes one, a logoff. Else as given. Pure.
    param($Marks)
    $keys = [string[]]::new($Marks.Count)
    $positions = [int[]]::new($Marks.Count)
    for ($i = 0; $i -lt $Marks.Count; $i++) {
        $mark = $Marks[$i]
        $rank = switch -CaseSensitive ($mark['Edge']) { 'closes' { 5 } 'bounds' { 1 } 'opens' { 4 } 'ends' { 6 } }
        if ($mark['Reaches'] -ceq 'host') { if ($rank -eq 5) { $rank = 0 } elseif ($rank -eq 4) { $rank = 2 } }
        if ($mark['Because'] -ceq 'logon') { $rank = 3 }
        $keys[$i] = $mark['Place'].ToString('D19') + $rank + $i.ToString('D9')
        $positions[$i] = $i
    }
    [Array]::Sort($keys, $positions, [System.StringComparer]::Ordinal)
    $sorted = [System.Collections.Generic.List[object]]::new($Marks.Count)
    foreach ($position in $positions) { $sorted.Add($Marks[$position]) }
    return ,$sorted
}

function Sort-HostSpan {
    # Spans by start, then account, ordinal, then the logon ID as a number,
    # else as given. Pure.
    param($Spans)
    $keys = [string[]]::new($Spans.Count)
    $positions = [int[]]::new($Spans.Count)
    for ($i = 0; $i -lt $Spans.Count; $i++) {
        $number = ''
        if ($null -ne $Spans[$i]['Session']) { $number = [string](ConvertTo-ComparedValue -Value $Spans[$i]['Session']['LogonId'] -Compare 'number') }
        $keys[$i] = $Spans[$i]['StartTicks'].ToString('D19') + [char]0 + $Spans[$i]['Account'] + [char]0 + $number.PadLeft(20, '0') + $i.ToString('D9')
        $positions[$i] = $i
    }
    [Array]::Sort($keys, $positions, [System.StringComparer]::Ordinal)
    $sorted = [System.Collections.Generic.List[object]]::new($Spans.Count)
    foreach ($position in $positions) { $sorted.Add($Spans[$position]) }
    return ,$sorted
}

function Open-HostSpan {
    # A span that begins at a mark. -Known: whether its start is recorded.
    # -Session: an active window's logon session.
    param([string]$Kind, [hashtable]$Mark, [bool]$Known, [hashtable]$Session = $null)
    $span = New-HostSpan -Kind $Kind
    if ($null -ne $Session) {
        $span.Session = $Session
        $span.Account = $Session['Account']
        $span.LogonRow = $Session['LogonRow']
    }
    $span.StartTicks = $Mark['Place']
    $span.Start = $Mark['Time']
    $span.StartBecause = $Mark['Because']
    $span.StartKnown = $Known
    $span.StartOutside = $Mark['Outside']
    $span.StartRecord = $Mark['Record']
    return $span
}

function Close-HostSpan {
    # Ends a span at a mark; never before its own start, where an action's own
    # time lies before the input's first record. -Known: whether its end is
    # recorded.
    param([hashtable]$Span, [hashtable]$Mark, [bool]$Known)
    $Span.EndTicks = [Math]::Max($Span.StartTicks, $Mark['Place'])
    $Span.End = $Mark['Time']
    $Span.EndBecause = $Mark['Because']
    $Span.EndKnown = $Known
    $Span.EndOutside = $Mark['Outside']
    $Span.EndRecord = $Mark['Record']
}

function Get-RunningPeriod {
    # The host's running periods, by start: each from a start of the host to
    # the nearest stop before the next start, else to that start, its end not
    # recorded (inferred). One with neither after it keeps EndTicks -1: the
    # input's last record is its end, which Invoke-ActiveWindow knows. A
    # resume at most -SameResumeSeconds after the one that starts a period, no
    # stop between, is another record of it; one later is a resume of its own,
    # since the host may have slept between with no record of it. Pure.
    param([object[]]$Edges, $Occurrences, [int]$SameResumeSeconds = 0)
    $periods = [System.Collections.Generic.List[object]]::new()
    $hostEdges = @($Edges | Where-Object { $_['Reaches'] -ceq 'host' })
    $marks = Get-EdgeMark -Edges $hostEdges -Occurrences $Occurrences
    $marks = Sort-SpanMark -Marks $marks
    $running = $null
    foreach ($mark in $marks) {
        $stops = $mark['Edge'] -ceq 'closes'
        if ($null -ne $running -and $mark['Because'] -ceq 'resume' -and $running['StartBecause'] -ceq 'resume' -and
            $mark['Place'] - $running['StartTicks'] -le $SameResumeSeconds * [TimeSpan]::TicksPerSecond) { continue }
        if ($null -ne $running) {
            Close-HostSpan -Span $running -Mark $mark -Known $stops
            $running = $null
        }
        if (-not $stops) {
            $running = Open-HostSpan -Kind 'running period' -Mark $mark -Known $true
            $periods.Add($running)
        }
    }
    $sorted = Sort-HostSpan -Spans $periods
    return ,$sorted
}

function Get-ComputerAccountSid {
    # The SIDs of the accounts that are a computer's, another host's above all,
    # and no person's: HashSet[string]. Never by the name alone: a user can be
    # made with one that ends in $. What tells one (knowledge base):
    # a record of the account made or changed as a computer's (4741, 4742); or a
    # sign, not proof: its own domain's Domain Computers, Domain Controllers or
    # Read-only Domain Controllers among the groups of its logon (4627), or a
    # service ticket issued for it (4769) under a name that ends in $, bar a
    # user-to-user one (0x8 in TicketOptions). A managed service account can
    # give the last as well. One that a record shows as a user's (4720, 4738)
    # is not taken for a computer's. Pure.
    param($RecordsByKind)
    $computers = [System.Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
    $none = [System.Collections.Generic.List[object]]::new()
    $ofKind = @{}
    foreach ($kind in 'Security 4741', 'Security 4742', 'Security 4627', 'Security 4769', 'Security 4720', 'Security 4738') {
        $ofKind[$kind] = $none
        if ($RecordsByKind.ContainsKey($kind)) { $ofKind[$kind] = $RecordsByKind[$kind] }
    }
    # A value the event repeats (a string[]) names no one account.
    foreach ($kind in 'Security 4741', 'Security 4742') {
        foreach ($record in $ofKind[$kind]) {
            $sid = $record['Fields']['TargetSid']
            if ($sid -is [string] -and $sid -clike 'S-1-5-21-*') { $null = $computers.Add($sid) }
        }
    }
    foreach ($record in $ofKind['Security 4627']) {
        $sid = $record['Fields']['TargetUserSid']
        if ($sid -isnot [string] -or $sid -cnotlike 'S-1-5-21-*' -or $computers.Contains($sid)) { continue }
        $domain = $sid.Substring(0, $sid.LastIndexOf('-') + 1)
        if ([string]$record['Fields']['GroupMembership'] -cmatch ([regex]::Escape($domain) + '(515|516|521)(?![0-9])')) { $null = $computers.Add($sid) }
    }
    foreach ($record in $ofKind['Security 4769']) {
        $fields = $record['Fields']
        $sid = $fields['ServiceSid']
        if ($sid -isnot [string] -or $sid -cnotlike 'S-1-5-21-*' -or $computers.Contains($sid)) { continue }
        if ($fields['ServiceName'] -isnot [string] -or -not $fields['ServiceName'].EndsWith('$', [StringComparison]::Ordinal)) { continue }
        # Issued, and the bit 0x8 not set: the last digit is one of 0 to 7.
        if (-not [string]::Equals([string]$fields['Status'], '0x0', [StringComparison]::Ordinal)) { continue }
        if ($fields['TicketOptions'] -isnot [string] -or $fields['TicketOptions'] -cnotmatch '^0x[0-9A-Fa-f]*[0-7]$') { continue }
        $null = $computers.Add($sid)
    }
    foreach ($kind in 'Security 4720', 'Security 4738') {
        foreach ($record in $ofKind[$kind]) {
            if ($record['Fields']['TargetSid'] -is [string]) { $null = $computers.Remove($record['Fields']['TargetSid']) }
        }
    }
    return ,$computers
}

function Add-UnplacedDisconnect {
    # Puts into -Change (Get-SessionChange) each disconnect with no start of
    # Windows or no place, as beside a clock set back: it is tied to no logon. The
    # record of its session number before it and the one after are then those of its
    # own log by record number, and From and To are times as written (Written).
    # -Read: Get-SessionChange's entries.
    param([hashtable]$Change, $Read)
    $entries = [System.Collections.Generic.List[object]]::new()
    $numbers = [System.Collections.Generic.List[long]]::new()
    foreach ($entry in $Read) {
        if ($entry['Record']['EventId'] -gt 25 -or $entry['Record']['RecordNumber'] -lt 0) { continue }
        $entries.Add($entry)
        $numbers.Add($entry['Record']['RecordNumber'])
    }
    if ($entries.Count -eq 0) { return }
    $inOrder = $numbers.ToArray()
    $positions = [int[]]@(0..($entries.Count - 1))
    [Array]::Sort($inOrder, $positions)

    $files = [System.Collections.Generic.Dictionary[object, hashtable]]::new()
    foreach ($position in $positions) {
        $entry = $entries[$position]
        $record = $entry['Record']
        if (-not $files.ContainsKey($record['File'])) { $files[$record['File']] = @{} }
        $states = $files[$record['File']]
        # No number, no session: such records are not one another's.
        if (-not $states.ContainsKey($entry['Number']) -or $entry['Number'].Length -eq 0) { $states[$entry['Number']] = @{ Last = 0; Away = $null } }
        $state = $states[$entry['Number']]
        $before = $state['Last']
        $state['Last'] = $record['EventId']
        if ($record['EventId'] -ne 24) {
            if ($null -ne $state['Away'] -and $null -ne $record['Time']) {
                $state['Away']['ToRecord'] = $record
                if ($record['Time'].Ticks -ge $state['Away']['From']) { $state['Away']['To'] = $record['Time'].Ticks }
            }
            $state['Away'] = $null
            continue
        }
        if ($before -eq 23 -or ($record['BootSpan'] -ge 0 -and $record['OrderTicks'] -ge 0)) { continue }
        $Change.Disconnects++
        if ((Get-OneFieldText -Record $record -Field 'EventXML/Address').Length -eq 0 -or $null -ne $state['Away'] -or $null -eq $record['Time']) { continue }
        $state['Away'] = @{
            Account = (Get-OneFieldText -Record $record -Field 'EventXML/User'); Sid = ''; Session = $entry['Number']; BootSpan = -1; Written = $true
            From = $record['Time'].Ticks; To = [long]::MaxValue; FromRecord = $record; ToRecord = $null
        }
        $Change.Untied.Add($state['Away'])
    }
}

function Get-SessionChange {
    # What LocalSessionManager shows of the sessions' disconnects and reconnects,
    # for an input with no Security 4778 or 4779, whose logon IDs else tell it;
    # nothing where one was read. @{ Marks; Untied; Disconnects; Reconnects;
    # TiedDisconnects; TiedReconnects }: Marks, for Get-ActiveWindow; Untied, the
    # times that a session was disconnected whose logon is not known, @{ Account;
    # Sid; Session; BootSpan; Written; From; To; FromRecord; ToRecord }, To the
    # clock's last place and ToRecord $null where nothing shows its end; for
    # Written, Add-UnplacedDisconnect.
    # A 24 and a 25 give a session number and no logon ID. The number leads to the
    # logon by the last System 7001 of it in the same start of Windows, no 7002 of
    # it between, and that 7001 to the last sign-in of its SID at most
    # $SignInSeconds before it (inferred). A 24 is a disconnect where the record of
    # its number before it, of 21 to 25, is no 23: after one it is the end of a
    # logoff. It closes an active window only where that record is a 21, 22 or 25
    # and its Address is written: another host's, or LOCAL for the console. A 25
    # opens one whatever its Address, which says where the user came back from. Pure.
    param($RecordsByKind, $Sessions)
    $change = @{
        Marks = [System.Collections.Generic.List[object]]::new(); Untied = [System.Collections.Generic.List[object]]::new()
        Disconnects = 0; Reconnects = 0; TiedDisconnects = 0; TiedReconnects = 0
    }
    if ($RecordsByKind.ContainsKey('Security 4778') -or $RecordsByKind.ContainsKey('Security 4779')) { return $change }
    if (-not $RecordsByKind.ContainsKey('LocalSessionManager 24') -and -not $RecordsByKind.ContainsKey('LocalSessionManager 25')) { return $change }

    $read = [System.Collections.Generic.List[object]]::new()
    $keys = [System.Collections.Generic.List[string]]::new()
    foreach ($kind in 'Winlogon 7001', 'Winlogon 7002', 'LocalSessionManager 21', 'LocalSessionManager 22', 'LocalSessionManager 23', 'LocalSessionManager 24', 'LocalSessionManager 25') {
        if (-not $RecordsByKind.ContainsKey($kind)) { continue }
        $field = 'EventXML/SessionID'
        if ($kind -cin @('Winlogon 7001', 'Winlogon 7002')) { $field = 'TSId' }
        foreach ($record in $RecordsByKind[$kind]) {
            $number = Get-OneFieldText -Record $record -Field $field
            $read.Add(@{ Kind = $kind; Record = $record; Number = $number })
            $keys.Add($record['OrderTicks'].ToString('D19') + $record['Id'].ToString('D10'))
        }
    }
    $inOrder = $keys.ToArray()
    $positions = [int[]]@(0..($read.Count - 1))
    [Array]::Sort($inOrder, $positions, [System.StringComparer]::Ordinal)

    # The sign-ins by SID: a busy host has many thousand logon sessions.
    $signIns = [System.Collections.Generic.Dictionary[string, System.Collections.Generic.List[object]]]::new([System.StringComparer]::OrdinalIgnoreCase)
    foreach ($candidate in $Sessions) {
        if (-not $candidate['StartKnown'] -or $candidate['Sid'].Length -eq 0 -or [Array]::IndexOf($SignInLogonTypes, $candidate['LogonType']) -lt 0) { continue }
        if (-not $signIns.ContainsKey($candidate['Sid'])) { $signIns[$candidate['Sid']] = [System.Collections.Generic.List[object]]::new() }
        $signIns[$candidate['Sid']].Add($candidate)
    }

    # By start of Windows and session number: @{ SignIn: the 7001 that no 7002
    # ended, or $null; Last: the event ID before; Away: its entry in Untied }.
    $states = [System.Collections.Generic.Dictionary[string, hashtable]]::new()
    foreach ($position in $positions) {
        $entry = $read[$position]
        $record = $entry['Record']
        $eventId = $record['EventId']
        if ($eventId -eq 25) { $change.Reconnects++ }
        $key = '{0}|{1}' -f $record['BootSpan'], $entry['Number']
        # No number, no session: such records are not one another's.
        if (-not $states.ContainsKey($key) -or $entry['Number'].Length -eq 0) { $states[$key] = @{ SignIn = $null; Last = 0; Away = $null } }
        $state = $states[$key]
        $before = $state['Last']
        if ($record['BootSpan'] -lt 0 -or $record['OrderTicks'] -lt 0) { continue }
        if ($eventId -eq 24 -and $before -ne 23) { $change.Disconnects++ }
        if ($eventId -eq 7001) { $state['SignIn'] = $record; continue }
        if ($eventId -eq 7002) { $state['SignIn'] = $null; continue }
        $state['Last'] = $eventId
        if ($null -ne $state['Away'] -and $eventId -ne 24) {
            $state['Away']['To'] = $record['OrderTicks']
            $state['Away']['ToRecord'] = $record
            $state['Away'] = $null
        }
        if ($eventId -ne 24 -and $eventId -ne 25) { continue }
        $address = Get-OneFieldText -Record $record -Field 'EventXML/Address'
        $atConsole = [string]::Equals($address, 'LOCAL', [StringComparison]::OrdinalIgnoreCase)
        if ($eventId -eq 24 -and ($address.Length -eq 0 -or $before -eq 23)) { continue }

        $session = $null
        $sid = ''
        if ($null -ne $state['SignIn']) {
            $sid = Get-OneFieldText -Record $state['SignIn'] -Field 'UserSid'
            $signedInAt = $state['SignIn']['OrderTicks']
            $candidates = $NoObjects
            if ($signIns.ContainsKey($sid)) { $candidates = $signIns[$sid] }
            foreach ($candidate in $candidates) {
                $before7001 = $signedInAt - $candidate['StartTicks']
                if ($candidate['BootSpan'] -ne $record['BootSpan'] -or $before7001 -lt 0 -or $before7001 -gt $SignInSeconds * [TimeSpan]::TicksPerSecond) { continue }
                if ($null -eq $session -or $candidate['StartTicks'] -gt $session['StartTicks']) { $session = $candidate }
            }
        }
        # A 24 with no 21, 22 or 25 of its number right before it is not shown to
        # be a disconnect of the session that the 7001 opened.
        if ($null -eq $session -or ($eventId -eq 24 -and @(21, 22, 25) -notcontains $before)) {
            if ($eventId -eq 24 -and $null -eq $state['Away']) {
                $state['Away'] = @{
                    Account = (Get-OneFieldText -Record $record -Field 'EventXML/User'); Sid = $sid; Session = $entry['Number']; BootSpan = $record['BootSpan']; Written = $false
                    From = $record['OrderTicks']; To = [long]::MaxValue; FromRecord = $record; ToRecord = $null
                }
                $change.Untied.Add($state['Away'])
            }
            continue
        }
        $mark = @{
            Place = $record['OrderTicks']; Time = (Get-WrittenTime -Record $record); Edge = 'opens'; Because = 'reconnect'
            Reaches = 'logon session'; LogonKey = (Get-LogonKey -BootSpan $session['BootSpan'] -LogonId $session['LogonId']); Reached = $NoObjects
            Outside = ($record['Placement'] -ceq 'Outside'); Record = $record
        }
        if ($eventId -eq 24) {
            $mark['Edge'] = 'closes'
            $mark['Because'] = 'disconnect'
            if ($atConsole) { $mark['Because'] = 'switch away' }
            $change.TiedDisconnects++
        } else {
            if ($atConsole) { $mark['Because'] = 'switch back' }
            $change.TiedReconnects++
        }
        $change.Marks.Add($mark)
    }
    Add-UnplacedDisconnect -Change $change -Read $read
    return $change
}

function Get-ActiveWindow {
    # The active windows of the logon sessions, in their names' order. What
    # ends one: the first mark after its start that closes it, its end
    # recorded, bar a crash's, which came before the start that shows it; a
    # boot with no stop shown before it, or the input's last record, its end
    # not recorded. A session with no known logon is taken as
    # active from the host's last boot before its first mark, or from a stop
    # other than a sleep after that boot, else from the input's first record,
    # unless that mark opens it; a sleep and a resume before that mark close
    # and open its window as those of a known logon, no start recorded. A
    # network one (type 3) with no logon record has no window before
    # -SecurityFrom, the input's first Security record's place. A
    # session whose boot is not established has none: nothing shows where
    # that boot ends. Nor has one whose SID is one of -WindowsOwnSids, or of
    # -ComputerSids, a computer's account (Get-ComputerAccountSid). -Previous:
    # the clock's Previous. No window reaches over an upgrade: one of the
    # installation in Windows.old ends at the latest with its System log's last
    # record, its end not recorded, and one with no known logon begins no
    # earlier than its own installation's System log, the current one's at
    # -CurrentFrom. Nor does an event of one installation, dated in the other's
    # time, open or end any there. -SessionMarks: Get-SessionChange's Marks, which
    # reach their logon session as an edge's do. Pure.
    param([object[]]$Sessions, [object[]]$Edges, $Occurrences, [long]$FirstTicks, [long]$LastTicks, [object[]]$WindowsOwnSids = @(), [long]$SecurityFrom = -1,
        [System.Collections.Generic.HashSet[string]]$ComputerSids = [System.Collections.Generic.HashSet[string]]::new(), [hashtable]$Previous = $null, [long]$CurrentFrom = -1,
        $SessionMarks = $NoObjects)
    $windows = [System.Collections.Generic.List[object]]::new()

    # Each logon session as the walk follows it. State: 'not begun',
    # 'active' (Window is its open one), 'inactive', 'asleep' (closed by the
    # host's sleep, so a resume opens it again) or 'ended', for good.
    # Key and TwinKey: Get-LogonKey's of it and of its linked pair's other.
    $everyFollowed = [System.Collections.Generic.List[object]]::new()
    $followedByKey = [System.Collections.Generic.Dictionary[string, System.Collections.Generic.List[object]]]::new()
    foreach ($session in $Sessions) {
        if ($session['BootSpan'] -lt 0) { continue }
        if ($null -ne (Test-WindowsOwnSid -Sid $session['Sid'] -OwnSids $WindowsOwnSids) -or $ComputerSids.Contains($session['Sid'])) { continue }
        $key = Get-LogonKey -BootSpan $session['BootSpan'] -LogonId $session['LogonId']
        $twinKey = ''
        if ($null -ne $session['Twin']) { $twinKey = Get-LogonKey -BootSpan $session['Twin']['BootSpan'] -LogonId $session['Twin']['LogonId'] }
        $followed = @{ Number = $everyFollowed.Count; Session = $session; Key = $key; TwinKey = $twinKey; State = 'not begun'; Window = $null }
        $everyFollowed.Add($followed)
        if ($key -ceq '') { continue }
        if (-not $followedByKey.ContainsKey($key)) { $followedByKey[$key] = [System.Collections.Generic.List[object]]::new() }
        $followedByKey[$key].Add($followed)
    }

    $marks = Get-EdgeMark -Edges $Edges -Occurrences $Occurrences
    foreach ($mark in $SessionMarks) { $marks.Add($mark.Clone()) }
    foreach ($followed in $everyFollowed) {
        $session = $followed['Session']
        if ($session['StartKnown']) {
            $marks.Add(@{
                Place = $session['StartTicks']; Time = (Get-WrittenTime -Record $session['Logon'])
                Edge = 'opens'; Because = 'logon'; Reaches = 'logon session'; LogonKey = ''; Reached = @($followed)
                Outside = ($session['Logon']['Placement'] -ceq 'Outside'); Record = $session['Logon']
            })
        }
        if ($session['EndKnown']) {
            # A 4634 ends the one logon session it names, a 4647 the pair.
            $key = ''
            if ($session['End']['Kinds'] -ccontains 'Security 4647') { $key = $followed['Key'] }
            $marks.Add(@{
                Place = $session['EndTicks']; Time = (Get-WrittenTime -Record $session['End'])
                Edge = 'ends'; Because = 'logoff'; Reaches = 'logon session'; LogonKey = $key; Reached = @($followed)
                Outside = ($session['End']['Placement'] -ceq 'Outside'); Record = $session['End']
            })
        }
    }
    if ($null -ne $Previous) {
        $ownMarks = [System.Collections.Generic.List[object]]::new()
        foreach ($mark in $marks) {
            if ($mark['Reaches'] -ceq 'host' -and (Test-InOtherInstallation -Record $mark['Record'] -Place $mark['Place'] -Previous $Previous)) { continue }
            $ownMarks.Add($mark)
        }
        $marks = $ownMarks
        $marks.Add(@{
            Place = $Previous['LogEnd']; Time = $null; Edge = 'bounds'; Because = ''; Reaches = 'host'; LogonKey = ''; Reached = $NoObjects
            Outside = $false; Record = $null
        })
    }
    # A change of state and a 4647 reach both sessions of a linked pair,
    # since their record names only one of the two (inferred).
    foreach ($mark in $marks) {
        if ($mark['LogonKey'] -ceq '' -or -not $followedByKey.ContainsKey($mark['LogonKey'])) { continue }
        $mark['Reached'] = @(foreach ($followed in $followedByKey[$mark['LogonKey']]) {
            $followed
            if ($followedByKey.ContainsKey($followed['TwinKey'])) { $followedByKey[$followed['TwinKey']] }
        })
    }
    $marks = Sort-SpanMark -Marks $marks

    $begun = [System.Collections.Generic.Dictionary[int, object]]::new() # the sessions begun and not ended
    # When a session with no known logon was active before its first mark, as
    # far as the host's own marks say: @{ From; To; AfterStop }, From and To
    # marks, To $null while no sleep is shown, AfterStop whether From is a
    # stop, so that the next start of the host is its start instead.
    $unseen = [System.Collections.Generic.List[object]]::new()
    $unseen.Add(@{ From = @{ Place = $FirstTicks; Time = $null; Because = ''; Outside = $false; Record = $null }; To = $null; AfterStop = $false })
    foreach ($mark in $marks) {
        if ($mark['Reaches'] -ceq 'host') {
            $stops = $mark['Edge'] -ceq 'closes'
            # A resume opens what a sleep closed; every other stop, and a
            # boot, ends the logon sessions.
            $sleeps = $mark['Because'] -cin @('sleep', 'hibernation')
            foreach ($followed in $begun.Values) {
                if ($mark['Edge'] -ceq 'opens') {
                    if ($followed['State'] -cne 'asleep') { continue }
                    $followed['Window'] = Open-HostSpan -Kind 'active window' -Mark $mark -Known $true -Session $followed['Session']
                    $windows.Add($followed['Window'])
                    $followed['State'] = 'active'
                    continue
                }
                if ($followed['State'] -ceq 'active') {
                    Close-HostSpan -Span $followed['Window'] -Mark $mark -Known ($stops -and $mark['Because'] -cne 'crash')
                    $followed['Window'].EndNotTold = $followed['Session']['EndNotTold']
                    $followed['State'] = 'asleep'
                }
                if (-not $sleeps) { $followed['State'] = 'ended' }
            }
            if ($mark['Edge'] -cne 'opens' -and -not $sleeps) { $begun.Clear() }
            $last = $unseen[$unseen.Count - 1]
            if ($sleeps) {
                if ($null -eq $last['To']) { $last['To'] = $mark }
                continue
            }
            $asleep = $null -ne $last['To']
            if ($mark['Edge'] -ceq 'opens' -and -not $asleep -and -not $last['AfterStop']) { continue }
            if ($mark['Edge'] -cne 'opens' -or -not $asleep) { $unseen.Clear() }
            $from = @{ Place = $mark['Place']; Time = $mark['Time']; Because = $mark['Because']; Outside = $mark['Outside']; Record = $mark['Record'] }
            if ($stops) { $from['Because'] = '' }
            $unseen.Add(@{ From = $from; To = $null; AfterStop = $stops })
            continue
        }
        foreach ($followed in $mark['Reached']) {
            if ($followed['State'] -ceq 'ended') { continue }
            if ($followed['State'] -ceq 'not begun') {
                # Nothing reaches a session with a known logon before it.
                if ($followed['Session']['StartKnown'] -and $mark['Because'] -cne 'logon') { continue }
                $begun[$followed['Number']] = $followed
                $followed['State'] = 'inactive'
                if ($mark['Edge'] -cne 'opens') {
                    $notBefore = [long]-1
                    if ($null -ne $Previous) {
                        $notBefore = $CurrentFrom
                        if ($followed['Session']['BootSpan'] -ge $Previous['FirstSpan']) { $notBefore = $Previous['LogStart'] }
                    }
                    if ($null -eq $followed['Session']['Logon'] -and [string]::Equals($followed['Session']['LogonType'], '3', [StringComparison]::Ordinal)) { $notBefore = [Math]::Max($notBefore, $SecurityFrom) }
                    foreach ($stretch in $unseen) {
                        if ($null -ne $stretch['To'] -and $stretch['To']['Place'] -lt $notBefore) { continue }
                        $from = $stretch['From']
                        if ($from['Place'] -lt $notBefore) { $from = @{ Place = $notBefore; Time = $null; Because = ''; Outside = $false; Record = $null } }
                        $followed['Window'] = Open-HostSpan -Kind 'active window' -Mark $from -Known $false -Session $followed['Session']
                        $windows.Add($followed['Window'])
                        $followed['State'] = 'active'
                        if ($null -eq $stretch['To']) { continue }
                        Close-HostSpan -Span $followed['Window'] -Mark $stretch['To'] -Known $true
                        $followed['State'] = 'asleep'
                    }
                }
            }
            if ($mark['Edge'] -ceq 'opens') {
                if ($followed['State'] -ceq 'active') { continue }
                $followed['Window'] = Open-HostSpan -Kind 'active window' -Mark $mark -Known $true -Session $followed['Session']
                $windows.Add($followed['Window'])
                $followed['State'] = 'active'
                continue
            }
            if ($followed['State'] -ceq 'active') { Close-HostSpan -Span $followed['Window'] -Mark $mark -Known $true }
            $followed['State'] = 'inactive'
            if ($mark['Edge'] -ceq 'ends') {
                $followed['State'] = 'ended'
                $null = $begun.Remove($followed['Number'])
            }
        }
    }
    $inputEnd = @{ Place = $LastTicks; Time = $null; Because = ''; Outside = $false; Record = $null }
    foreach ($followed in $begun.Values) {
        if ($followed['State'] -cne 'active') { continue }
        Close-HostSpan -Span $followed['Window'] -Mark $inputEnd -Known $false
        $followed['Window'].EndNotTold = $followed['Session']['EndNotTold']
    }

    $sorted = Sort-HostSpan -Spans $windows
    $number = 0
    foreach ($window in $sorted) {
        $number++
        $window.Name = 'W{0}' -f $number
    }
    return ,$sorted
}

function Get-LockStatement {
    # The overview's line where no 4800 or 4801, or no 4778 or 4779, was read,
    # else ''. They are written only where auditing of them is on, and nothing
    # else bounds an active window at a lock. At a disconnect a
    # LocalSessionManager 24 or 25 does, where its logon is known: -Change
    # (Get-SessionChange) counts those read and those tied. Pure.
    param($RecordsByKind, [hashtable]$Change)
    $locks = $RecordsByKind.ContainsKey('Security 4800') -or $RecordsByKind.ContainsKey('Security 4801')
    $disconnects = $RecordsByKind.ContainsKey('Security 4778') -or $RecordsByKind.ContainsKey('Security 4779')
    if ($locks -and $disconnects) { return '' }
    if ($disconnects) { return 'no Security 4800 or 4801 read: an active window may run through a lock' }
    $statement = 'no Security 4778, 4779, 4800 or 4801 read: an active window may run through a lock or a disconnect'
    if ($locks) { $statement = 'no Security 4778 or 4779 read: an active window may run through a disconnect' }
    if ($Change.Disconnects + $Change.Reconnects -eq 0) { return $statement }
    $disconnected = Format-Count $Change.Disconnects
    $reconnected = Format-Count $Change.Reconnects
    if ($Change.TiedDisconnects + $Change.TiedReconnects -eq 0) {
        return $statement + ('; LocalSessionManager 24 (disconnect): {0}, 25 (reconnect): {1}, neither closing nor opening one' -f $disconnected, $reconnected)
    }
    return $statement + ('; LocalSessionManager 24 (disconnect): {0}, of a known logon: {1}; 25 (reconnect): {2}, of a known logon: {3}; only those of a known logon close and open one' -f
        $disconnected, (Format-Count $Change.TiedDisconnects), $reconnected, (Format-Count $Change.TiedReconnects))
}

function Get-RowPlace {
    # Every place a row's own time can have, long[], ascending: a row placed
    # by one of its records has that record's (Get-WrittenPlaceOf), which the
    # record's log may have settled; one dated by a field, that field's
    # (Get-RecordPlace); else its time's. Pure.
    param([hashtable]$Row, [hashtable]$HostClock)
    foreach ($record in $Row['Records']) {
        if ($null -eq $record['Time'] -or $record['Time'].Ticks -ne $Row['Time'].Ticks -or $record['OrderTicks'] -ne $Row['OrderTicks']) { continue }
        return ,(Get-WrittenPlaceOf -Record $record -HostClock $HostClock)
    }
    $field = $Row['TimeLabel'] -creplace '^EvtxECmd Payload ', ''
    foreach ($record in $Row['Records']) {
        if (-not $record['Fields'].ContainsKey($field)) { continue }
        $places = Get-RecordPlace -Record $record -RecordKind $record['Kinds'][0] -Field $field -HostClock $HostClock
        if ($places -contains $Row['OrderTicks']) { return ,$places }
    }
    return ,(Get-RecordTicksPlace -Record $Row['Records'][0] -Ticks $Row['Time'].Ticks -HostClock $HostClock)
}

function Get-InputBound {
    # The places of the input's first and last event record, of whatever kind; -1
    # each where none has a time. -NoKindTimes: $Run.NoKindTimes. Pure.
    param($Records, [hashtable]$NoKindTimes, [hashtable]$HostClock)
    $places = [System.Collections.Generic.List[long]]::new()
    foreach ($ticks in $NoKindTimes['First'], $NoKindTimes['Last']) {
        if ($ticks -ge 0) { $places.AddRange([long[]](Get-OrderTicks -ClockMap $HostClock['Map'] -Ticks $ticks)) }
    }
    foreach ($record in $Records) {
        # Accounts are seen to be active by events alone: a program's run from
        # before the logs begin says nothing of who was.
        if ($record['EventId'] -ge 0 -and $record['OrderTicks'] -ge 0) { $places.Add($record['OrderTicks']) }
    }
    if ($places.Count -eq 0) { return @{ First = [long]-1; Last = [long]-1 } }
    $places.Sort()
    return @{ First = $places[0]; Last = $places[$places.Count - 1] }
}

function Get-DatedOccurrence {
    # Copies of the occurrences of the actions $WindowEdges names, by action,
    # each with OwnTime, the time a row of it alone would show (src\RowTimes.cs):
    # it bounds a span and orders it.
    # -Traces: the held traces by Action; -TimeFields: by RecordKind. Pure.
    param([object[]]$Edges, $Occurrences, $Traces, $BroaderActions, $TimeFields, $UtcFields, [hashtable]$HostClock)
    $rowTimes = $CompiledHelperTypes['RowTimes']::new($Traces, $BroaderActions, $TimeFields, $UtcFields, $HostClock, $SameActSeconds)
    $dated = [System.Collections.Generic.Dictionary[string, System.Collections.Generic.List[object]]]::new()
    foreach ($edge in $Edges) {
        $action = $edge['Action']
        if (-not $Occurrences.ContainsKey($action) -or $dated.ContainsKey($action)) { continue }
        $dated[$action] = [System.Collections.Generic.List[object]]::new()
        foreach ($occurrence in $Occurrences[$action]) {
            $placedTicks = $null
            if ($occurrence['WrittenLater']) { $placedTicks = $occurrence['OrderTicks'] }
            $row = New-Row -Actions @($action) -Records $occurrence['Records'] -Traces $occurrence['Traces']
            $copy = $occurrence.Clone()
            $copy['OwnTime'] = $rowTimes.Of($row, $placedTicks)
            $dated[$action].Add($copy)
        }
    }
    return $dated
}

function Get-RowRecord {
    # A row's first record of -Kind, else $null. Pure.
    param($Row, [string]$Kind)
    foreach ($record in $Row['Records']) { if ($record['Kinds'] -ccontains $Kind) { return $record } }
    return $null
}

function Test-TimerWake {
    # Whether a timer woke the host: a time the 107 says the wake was programmed
    # for is at most $TimerWake.TimerSeconds from the time the clock was then set
    # to. Both in UTC, else it is not shown. Pure.
    param($Clock, $Programmed, $UtcFields)
    if ($null -eq $Clock -or $null -eq $Programmed) { return $false }
    $woke = Get-RecordTime -Record $Clock -RecordKind $Clock['Kinds'][0] -Field $TimerWake['ClockField'] -UtcFields $UtcFields
    if (-not $woke['KnownUtc']) { return $false }
    foreach ($field in $TimerWake['ProgrammedFields']) {
        $due = Get-RecordTime -Record $Programmed -RecordKind $TimerWake['ProgrammedKind'] -Field $field -UtcFields $UtcFields
        if ($due['KnownUtc'] -and [Math]::Abs(($woke['Time'] - $due['Time']).TotalSeconds) -le $TimerWake['TimerSeconds']) { return $true }
    }
    return $false
}

function Get-WakeTask {
    # The task of Windows' own that a report of a wake names as having asked for
    # it, by its path, else ''. None where the report was written over
    # $TimerWake.ReportWithinSeconds after the wake: its text can then be a later
    # wake's. -OwnTasks: the paths $CleanInstallTasks holds. Pure.
    param($Report, [System.Collections.Generic.HashSet[string]]$OwnTasks, $UtcFields)
    if ($null -eq $Report -or -not $Report['Fields'].ContainsKey($TimerWake['TextField'])) { return '' }
    $task = [regex]::Match([string]$Report['Fields'][$TimerWake['TextField']], $TimerWake['TextTask'], [System.Text.RegularExpressions.RegexOptions]::CultureInvariant)
    if (-not $task.Success -or -not $OwnTasks.Contains($task.Groups[1].Value)) { return '' }
    $written = Get-RecordTime -Record $Report -RecordKind $TimerWake['ReportKind'] -Field 'TimeCreated' -UtcFields $UtcFields
    $woke = Get-RecordTime -Record $Report -RecordKind $TimerWake['ReportKind'] -Field 'WakeTime' -UtcFields $UtcFields
    if (-not $written['KnownUtc'] -or -not $woke['KnownUtc'] -or ($written['Time'] - $woke['Time']).TotalSeconds -gt $TimerWake['ReportWithinSeconds']) { return '' }
    return $task.Groups[1].Value
}

function Get-EntryAfterWake {
    # Where the host went back to sleep or into hibernation straight after a
    # timer's wake: @{ Record; Action }, the first 42 written within
    # $TimerWake.AgainSeconds of the record of the clock's setting, where its
    # Reason is one of $TimerWake.Again; else $null. Both times are when a record
    # of one System log was written, so one zone's. Pure.
    param($Clock, $RecordsByKind)
    $first = $null
    if (-not $RecordsByKind.ContainsKey($TimerWake['EntryKind'])) { return $null }
    foreach ($record in $RecordsByKind[$TimerWake['EntryKind']]) {
        if ($record['Installation'] -cne $Clock['Installation'] -or $record['BootSpan'] -ne $Clock['BootSpan'] -or $null -eq $record['Time']) { continue }
        $seconds = ($record['Time'] - $Clock['Time']).TotalSeconds
        if ($seconds -ge 0 -and $seconds -le $TimerWake['AgainSeconds'] -and ($null -eq $first -or $record['Time'] -lt $first['Time'])) { $first = $record }
    }
    if ($null -eq $first) { return $null }
    $action = $TimerWake['Again'][[string]$first['Fields']['Reason']]
    if ($null -eq $action) { return $null }
    return @{ Record = $first; Action = $action }
}

function Get-TimerWake {
    # The resumes of -Rows that show no act of a person (ADR 0011): one by a
    # timer, and one that its record says a task of Windows' own asked for. A
    # List[object] of @{ Records; Note; Again }: the records of the resume's row;
    # why it is not determined; and Get-EntryAfterWake's, of a timer's wake
    # alone, else $null. Pure.
    param($Rows, $RecordsByKind, $UtcFields)
    $wakes = [System.Collections.Generic.List[object]]::new()
    $ownTasks = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::OrdinalIgnoreCase)
    foreach ($entry in $CleanInstallTasks) { foreach ($task in $entry['TaskNames']) { $null = $ownTasks.Add($task) } }
    foreach ($row in $Rows) {
        if ($TimerWake['Actions'] -cnotcontains $row['Actions'][0]) { continue }
        $clock = Get-RowRecord -Row $row -Kind $TimerWake['ClockKind']
        $byTimer = Test-TimerWake -Clock $clock -Programmed (Get-RowRecord -Row $row -Kind $TimerWake['ProgrammedKind']) -UtcFields $UtcFields
        $task = Get-WakeTask -Report (Get-RowRecord -Row $row -Kind $TimerWake['ReportKind']) -OwnTasks $ownTasks -UtcFields $UtcFields
        if (-not $byTimer -and $task -ceq '') { continue }
        $note = $TimerWake['Note']
        if ($task -cne '') { $note = $TimerWake['TaskNote'] -f $task }
        $again = $null
        if ($byTimer) { $again = Get-EntryAfterWake -Clock $clock -RecordsByKind $RecordsByKind }
        $wakes.Add(@{ Records = $row['Records']; Note = $note; Again = $again })
    }
    return ,$wakes
}

function Set-WakeNotDetermined {
    # After the attribution by the accounts the records name: each wake of
    # -Wakes (Get-TimerWake) that still has its row, the hibernation that took
    # one in, and the sleep straight after one, are not determined.
    param($Rows, $Wakes)
    $notes = [System.Collections.Generic.Dictionary[int, string]]::new() # a record's Id to its row's note
    foreach ($wake in $Wakes) {
        foreach ($record in $wake['Records']) { $notes[$record['Id']] = $wake['Note'] }
        if ($null -eq $wake['Again']) { continue }
        $note = $TimerWake['AgainNote']
        if ($wake['Again']['Action'] -ceq $TimerWake['TakenInBy']) { $note = $wake['Note'] }
        $notes[$wake['Again']['Record']['Id']] = $note
    }
    foreach ($row in $Rows) {
        if ($row['AttributionBasis'] -cne '') { continue }
        foreach ($record in $row['Records']) {
            if (-not $notes.ContainsKey($record['Id'])) { continue }
            $row['AttributionBasis'] = 'not determined'
            $row['AttributionNote'] = $notes[$record['Id']]
            break
        }
    }
}

function Remove-WakeSleptAgain {
    # Takes out of -Occurrences (Get-DatedOccurrence's) each resume of -Wakes
    # after which the host went straight back to sleep: it opens no active
    # window.
    param($Occurrences, $Wakes)
    $ids = [System.Collections.Generic.HashSet[int]]::new()
    foreach ($wake in $Wakes) {
        if ($null -eq $wake['Again']) { continue }
        foreach ($record in $wake['Records']) { $null = $ids.Add($record['Id']) }
    }
    if ($ids.Count -eq 0) { return }
    foreach ($action in $TimerWake['Actions']) {
        if (-not $Occurrences.ContainsKey($action)) { continue }
        $kept = [System.Collections.Generic.List[object]]::new()
        foreach ($occurrence in $Occurrences[$action]) {
            $slept = $false
            foreach ($record in $occurrence['Records']) { if ($ids.Contains($record['Id'])) { $slept = $true } }
            if (-not $slept) { $kept.Add($occurrence) }
        }
        $Occurrences[$action] = $kept
    }
}

function Test-SleepNotTimed {
    # Whether a report of a wake gives the wake's own time as the sleep's, so
    # that neither that time nor the duration of 0 says anything. Pure.
    param($Record)
    $fields = $Record['Fields']
    return $fields.ContainsKey('SleepTime') -and $fields.ContainsKey('WakeTime') -and
        [string]::Equals([string]$fields['SleepTime'], [string]$fields['WakeTime'], [System.StringComparison]::Ordinal)
}

function Get-RowWithoutSleepTime {
    # The row, or where a report of a wake on it gives the wake's own time as
    # the sleep's, a copy whose report has neither field of
    # $TimerWake.NoSleepFields. The row and its records stay as they are. Pure.
    param([hashtable]$Row)
    $place = -1
    foreach ($record in $Row['Records']) {
        $place++
        if ($record['Kinds'] -cnotcontains $TimerWake['ReportKind'] -or -not (Test-SleepNotTimed -Record $record)) { continue }
        $report = $record.Clone()
        $report['Fields'] = [System.Collections.Generic.Dictionary[string, object]]::new($record['Fields'])
        foreach ($field in $TimerWake['NoSleepFields']) { $null = $report['Fields'].Remove($field) }
        $shown = $Row.Clone()
        $shown['Records'] = [object[]]$Row['Records'].Clone()
        $shown['Records'][$place] = $report
        $shown['OtherTimes'] = [object[]]@($Row['OtherTimes'] | Where-Object { $_['Label'] -cne 'EvtxECmd Payload SleepTime' })
        return $shown
    }
    return $Row
}

function Invoke-ActiveWindow {
    # The step: the running periods, the active windows and the overview's
    # line on locks and disconnects, stored in $Run.
    # The wakes that show no act of a person are then not determined, and one
    # the host slept again after opens no window.
    param([hashtable]$Run)
    $noneByName = [System.Collections.Generic.Dictionary[string, System.Collections.Generic.List[object]]]::new()
    $recordsByKind = $Run.RecordsByKind
    if ($null -eq $recordsByKind) { $recordsByKind = $noneByName }
    $occurrences = $Run.SpanOccurrences
    if ($null -eq $occurrences) { $occurrences = $noneByName }
    $hostClock = $Run.HostClock
    if ($null -eq $hostClock) { $hostClock = New-EmptyHostClock }

    $change = Get-SessionChange -RecordsByKind $recordsByKind -Sessions $Run.LogonSessions
    $Run.UntiedDisconnects = $change.Untied.ToArray()
    $Run.LockStatement = Get-LockStatement -RecordsByKind $recordsByKind -Change $change
    $bounds = Get-InputBound -Records $Run.Records -NoKindTimes $Run.NoKindTimes -HostClock $hostClock
    $dated = Get-DatedOccurrence -Edges $WindowEdges -Occurrences $occurrences -Traces (Group-TableRow -Rows $Run.HeldTraces -Field 'Action') `
        -BroaderActions (Group-TableRow -Rows $BroaderActions -Field 'Narrower') -TimeFields (Group-TableRow -Rows $TimeFields -Field 'RecordKind') `
        -UtcFields $hostClock.UtcFields -HostClock $hostClock
    $Run.RunningPeriods = Get-RunningPeriod -Edges $WindowEdges -Occurrences $dated -SameResumeSeconds $SameResumeSeconds
    foreach ($period in $Run.RunningPeriods) {
        if ($period.EndTicks -lt 0) { $period.EndTicks = [Math]::Max($period.StartTicks, $bounds.Last) }
    }
    # Each kind's records are in the clock's order, those with no place first.
    $securityFrom = [long]-1
    foreach ($kind in $recordsByKind.Keys) {
        if (-not $kind.StartsWith('Security ', [System.StringComparison]::Ordinal)) { continue }
        foreach ($record in $recordsByKind[$kind]) {
            if ($record['OrderTicks'] -lt 0) { continue }
            if ($securityFrom -lt 0 -or $record['OrderTicks'] -lt $securityFrom) { $securityFrom = $record['OrderTicks'] }
            break
        }
    }
    if ($null -eq $Run.ComputerAccountSids) { $Run.ComputerAccountSids = Get-ComputerAccountSid -RecordsByKind $recordsByKind }
    $currentFrom = $hostClock['LogStart']
    if ($currentFrom -ge 0 -and $hostClock['SpanStarts'].Count -gt 0) { $currentFrom = [Math]::Min($currentFrom, $hostClock['SpanStarts'][0]) }
    Remove-WakeSleptAgain -Occurrences $dated -Wakes $Run.TimerWakes
    $Run.ActiveWindows = Get-ActiveWindow -Sessions $Run.LogonSessions -Edges $WindowEdges -Occurrences $dated `
        -FirstTicks $bounds.First -LastTicks $bounds.Last -WindowsOwnSids $WindowsOwnSids -SecurityFrom $securityFrom -ComputerSids $Run.ComputerAccountSids `
        -Previous $hostClock['Previous'] -CurrentFrom $currentFrom -SessionMarks $change.Marks

    Set-WakeNotDetermined -Rows $Run.Rows -Wakes $Run.TimerWakes
    # A logon and a logoff are dated without their zone, which is every
    # written time's on this host (Get-WrittenTime).
    if (-not $hostClock.WrittenKnownUtc) { return }
    foreach ($window in $Run.ActiveWindows) {
        foreach ($time in $window.Start, $window.End) {
            if ($null -eq $time -or $time.KnownUtc -or $null -eq $time.Time -or $time.Label -cne 'EvtxECmd TimeCreated') { continue }
            $time.Time = [DateTime]::SpecifyKind($time.Time, [DateTimeKind]::Utc)
            $time.KnownUtc = $true
        }
    }
}

# Stage 2: 2-active-windows/attribution
function Get-WindowShownBy {
    # What kind of logon opened an active window, as far as it bears on whether
    # the account can have acted: 'network logon'; 'credentials for a program',
    # a logon that $ProgramCredentialLogons describes, which signed nobody in;
    # else 'another logon', one of no known type or with no 4624 among them. Pure.
    param([hashtable]$Window)
    $session = $Window['Session']
    if ($null -eq $session) { return 'another logon' }
    if ([Array]::IndexOf($NetworkLogonTypes, $session['LogonType']) -ge 0) { return 'network logon' }
    foreach ($entry in $ProgramCredentialLogons) {
        if ([Array]::IndexOf($entry['LogonTypes'], $session['LogonType']) -lt 0) { continue }
        if ((Get-OneFieldText -Record $session['Logon'] -Field 'LogonProcessName') -cne $entry['LogonProcess']) { continue }
        if ($entry['Program'].Length -gt 0) {
            if (-not (Get-OneFieldText -Record $session['Logon'] -Field 'ProcessName').EndsWith('\' + $entry['Program'], [StringComparison]::OrdinalIgnoreCase)) { continue }
            return 'credentials for a program'
        }
        $askedBy = Get-OneFieldText -Record $session['Logon'] -Field 'SubjectUserSid'
        $loggedOn = Get-OneFieldText -Record $session['Logon'] -Field 'TargetUserSid'
        # '': not known, so not shown to be another's.
        if ($loggedOn.Length -eq 0 -or [string]::Equals($askedBy, $loggedOn, [StringComparison]::OrdinalIgnoreCase)) { continue }
        foreach ($beginning in $OwnLogonSidBeginnings) {
            if ($askedBy.StartsWith($beginning, [StringComparison]::OrdinalIgnoreCase)) { return 'credentials for a program' }
        }
    }
    return 'another logon'
}

function Get-OpenWindowAttribution {
    # What a row takes from the active windows open at its place: -Open, their
    # positions in -Windows, which is in their names' order. One whose account
    # is not recorded adds no account, only a caveat; one SID is one account,
    # by the first name it has here. -LockedWith: those of
    # -Open that a lock ended at most -Seconds before the row, with a caveat.
    # That a crash's time is not known says nothing of a row before it: the
    # row shows the host still ran.
    # -RanAs: the SID of the account a program ran as, '' for none held: those of
    # its active windows alone, and where -Open has none, nobody.
    # A caveat, once, on the accounts whose active windows in -Open are all of a
    # network logon, and one on those whose are all of credentials given for a
    # program (Get-WindowShownBy): another logon shows them active at none of the
    # row's times. One with some of each has neither, which would not be true of it.
    # Two accounts of one name, which the row shows once, count as one. Shown, since a
    # session reconnected or locked, or begun before the records, can be missing
    # here.
    # An answer in Get-WindowAttribution's form. Pure.
    param($Windows, [System.Collections.Generic.SortedSet[int]]$Open, [int[]]$LockedWith = @(), [int]$Seconds = 0, [string]$RanAs = '')
    if ($Open.Count -eq 0) {
        return @{
            Accounts = $NoStrings; Basis = 'not determined'; Note = 'no active window contains its time'
            ActiveWindows = $NoStrings; Caveats = $NoStrings
        }
    }
    $accounts = [System.Collections.Generic.List[string]]::new()
    $accountsSeen = [System.Collections.Generic.HashSet[string]]::new()
    $nameOfSid = [System.Collections.Generic.Dictionary[string, string]]::new()
    $shownBy = [System.Collections.Generic.Dictionary[string, string]]::new() # an account's Get-WindowShownBy, 'another logon' where its active windows differ in it
    $names = [System.Collections.Generic.List[string]]::new()
    $caveats = [System.Collections.Generic.List[string]]::new()
    foreach ($position in $Open) {
        $window = $Windows[$position]
        $sid = ''
        if ($null -ne $window['Session']) { $sid = $window['Session']['Sid'] }
        if ($RanAs.Length -gt 0 -and -not [string]::Equals($sid, $RanAs, [StringComparison]::OrdinalIgnoreCase)) { continue }
        $names.Add($window['Name'])
        # Once each, in the order of the first active window that names it.
        if ($window['Account'].Length -eq 0) {
            $caveats.Add('active window ({}): its account is not recorded'.Replace('{}', $window['Name']))
        } else {
            $account = $window['Account']
            if ($sid.Length -gt 0) { if ($nameOfSid.ContainsKey($sid)) { $account = $nameOfSid[$sid] } else { $nameOfSid[$sid] = $account } }
            if ($accountsSeen.Add($account)) { $accounts.Add($account) }
            $by = Get-WindowShownBy -Window $window
            if ($shownBy.ContainsKey($account) -and $shownBy[$account] -cne $by) { $by = 'another logon' }
            $shownBy[$account] = $by
        }
        if ($LockedWith -contains $position) {
            $caveats.Add('active window ({}): ended by a lock at most {seconds} s before'.Replace('{}', $window['Name']).Replace('{seconds}', [string]$Seconds))
        }
        if (-not $window['StartKnown']) { $caveats.Add('active window ({}): its start is not recorded'.Replace('{}', $window['Name'])) }
        if ($window['EndNotTold']) { $caveats.Add('active window ({}): its end cannot be told'.Replace('{}', $window['Name'])) }
        elseif (-not $window['EndKnown'] -and $window['EndBecause'] -cne 'crash') { $caveats.Add('active window ({}): its end is not recorded'.Replace('{}', $window['Name'])) }
        if ($window['StartOutside'] -or $window['EndOutside']) {
            $caveats.Add('record: outside the date window, used for active window ({})'.Replace('{}', $window['Name']))
        }
    }
    foreach ($kind in $LogonAloneCaveats) {
        $byItAlone = @(foreach ($account in $accounts) { if ($shownBy[$account] -ceq $kind['ShownBy']) { $account } })
        if ($byItAlone.Count -eq 0) { continue }
        $caveat = $kind['Caveat'] + ' for ' + $byItAlone[0]
        if ($byItAlone.Count -gt 1) { $caveat += ' and {} more'.Replace('{}', [string]($byItAlone.Count - 1)) }
        $caveats.Add($caveat)
    }
    $basis = 'active window'
    $note = ''
    if ($accounts.Count -eq 0) {
        $basis = 'not determined'
        $note = 'no active window that contains its time names its account'
        if ($names.Count -eq 0) { $note = 'the account it ran as was not active then, by the records' }
    }
    return @{
        Accounts = $accounts.ToArray(); Basis = $basis; Note = $note
        ActiveWindows = $names.ToArray(); Caveats = $caveats.ToArray()
    }
}

function Get-DisconnectedCaveat {
    # A caveat for each time in -Untied (Get-SessionChange) that a place lies in,
    # of the account of an active window named in -Names that was open before it, in
    # the same start of Windows: by its SID, else by its name. -Written: the row's
    # time as written, for a time whose own place is not known; -1 for none.
    # -WindowOf: the active windows by name. string[]. Pure.
    param([object[]]$Untied, [long]$Place, [long]$Written, [string[]]$Names, [hashtable]$WindowOf, [bool]$WrittenKnownUtc)
    $caveats = [System.Collections.Generic.List[string]]::new()
    foreach ($away in $Untied) {
        $at = $Place
        if ($away['Written']) { $at = $Written }
        if ($at -lt $away['From'] -or $at -gt $away['To']) { continue }
        foreach ($name in $Names) {
            $window = $WindowOf[$name]
            $session = $window['Session']
            if ($null -eq $session) { continue }
            if ($away['Written']) {
                if ($null -ne $window['Start'] -and $null -ne $window['Start']['Time'] -and $window['Start']['Time'].Ticks -gt $away['From']) { continue }
            } elseif ($session['BootSpan'] -ne $away['BootSpan'] -or $window['StartTicks'] -gt $away['From']) { continue }
            $same = [string]::Equals($window['Account'], $away['Account'], [StringComparison]::OrdinalIgnoreCase)
            if ($away['Sid'].Length -gt 0 -and $session['Sid'].Length -gt 0) { $same = [string]::Equals($session['Sid'], $away['Sid'], [StringComparison]::OrdinalIgnoreCase) }
            if (-not $same) { continue }
            $times = 'from ' + (ConvertTo-TimeText -Time $away['FromRecord']['Time'] -KnownUtc $WrittenKnownUtc)
            if ($null -ne $away['ToRecord']) { $times += ' to ' + (ConvertTo-TimeText -Time $away['ToRecord']['Time'] -KnownUtc $WrittenKnownUtc) }
            $caveats.Add('account: LocalSessionManager shows {account} disconnected {times}; its logon is not known'.Replace('{account}', $away['Account']).Replace('{times}', $times))
            break
        }
    }
    return ,$caveats.ToArray()
}

function Test-AccountDiffers {
    # Whether an account of the active windows open at one of several places
    # had none at another. -OpenAtEach: int[] a place, positions in -Windows.
    # One SID is one account, as Get-OpenWindowAttribution has it; an account
    # not recorded is none. Pure.
    param($Windows, $OpenAtEach)
    $nameOfSid = [System.Collections.Generic.Dictionary[string, string]]::new()
    $different = [System.Collections.Generic.HashSet[string]]::new()
    foreach ($open in $OpenAtEach) {
        $accounts = [System.Collections.Generic.SortedSet[string]]::new([System.StringComparer]::Ordinal)
        foreach ($position in $open) {
            $account = $Windows[$position]['Account']
            if ($account.Length -eq 0) { continue }
            $sid = ''
            if ($null -ne $Windows[$position]['Session']) { $sid = $Windows[$position]['Session']['Sid'] }
            if ($sid.Length -gt 0) { if ($nameOfSid.ContainsKey($sid)) { $account = $nameOfSid[$sid] } else { $nameOfSid[$sid] = $account } }
            $null = $accounts.Add($account)
        }
        $null = $different.Add($accounts -join "`n")
    }
    return $different.Count -gt 1
}

function Get-NotDeterminedProgram {
    # The row of $NotDeterminedPrograms that -Row is of, or $null. Every record
    # of the row must be of that entry's kind, so that no other record names an
    # account for it, and its path proved (Test-ProvedPath). -Places:
    # Get-WindowsPlaceByInstallation's. Pure.
    param([hashtable]$Row, [hashtable]$Places)
    foreach ($entry in $NotDeterminedPrograms) {
        if ($Row['Actions'] -cnotcontains $entry['Action']) { continue }
        $otherKinds = $false
        foreach ($record in $Row['Records']) { if ($record['Kinds'] -cnotcontains $entry['RecordKind']) { $otherKinds = $true } }
        if ($otherKinds) { continue }
        $record = $Row['Records'][0]
        if (-not (Test-ProvedPath -Record $record)) { continue }
        $place = $Places[$record['Installation']]
        if (Test-PathInPlace -Record $record -Path (Get-RecordProgram -Record $record) -Pattern $entry['Path'] -Place $place) { return $entry }
    }
    return $null
}

function Get-WindowAttribution {
    # Attribution by active window (ADR 0011), for a row whose records name no
    # account: every account with an active window containing the row's place
    # on the host's clock, both ends in. It says who could have acted, not who
    # did. A row that is itself a start or stop of the host, one of whose
    # actions is in -HostEdges, does not take the active windows it bounds in
    # place of a start or end of their own that is not recorded. A crash's row
    # does take those the crash ends, though their end is not known.
    # -LockSeconds: kinds of action a lock is tied to by time alone (the
    # host's sleep and hibernation), to that tie's seconds: the lock comes
    # with the action, so each active window a lock ended at most so long
    # before was open then too.
    # -ActiveWindows: in their names' order. A List, an entry a row: $null
    # where the row's basis is set already, else @{ Accounts; Basis; Note;
    # ActiveWindows; Caveats }; rows may share one entry. The rows and the
    # bounds are walked once together. Pure.
    # A row whose time has no place on the clock (of unknown zone) is placed by
    # when its first record was written, where -WrittenKnownUtc (TimeCreated
    # is held in UTC), with a caveat where that puts an account forward; not
    # one of a record written at a later start, which would name who was active
    # after a crash.
    # A scheduled task's run, or a program's start by one (Find-StartOrigin),
    # whose task's creation or last change is shown
    # (Find-TaskChange), by a record that names nobody, is placed there: it is
    # put down to who was active then, never at the run, with a caveat; to
    # nobody where that change is an update alone, which the system may have
    # made by itself.
    # A row whose time, or that change's, has several places on the clock
    # takes the active windows at each, with a caveat where they differ; not a
    # row in -HostEdges, whose log settles its place (Limit-WrittenPlace). So
    # does a row of several attempts at the places of each, whose caveat is on
    # the accounts alone: two active windows of one account are no difference.
    # -LogonRecordsFrom: the place of the input's first logon or logoff
    # record, -1 for none: a row before it that is in no active window says so.
    # So does one whose boot is not established (Get-BootSpan): no logon
    # session of that boot has an active window (Get-ActiveWindow). Of a row
    # with several places, each is said only where it holds at every one.
    # A row with a value of BAM's goes to the account of its SID, where that was
    # active then, else to nobody: it says whom the program ran as, never who
    # started it, which a task can have done: where one is shown to have, the
    # value counts for nothing here, nor does the next table.
    # A row of a program of $NotDeterminedPrograms (Get-NotDeterminedProgram,
    # -WindowsPlaces) takes no account of an active window: it goes to nobody,
    # with that table's note.
    # -Untied: Get-SessionChange's, whose times put a caveat on a row that names
    # their account.
    param($Rows, $ActiveWindows, [bool]$WrittenKnownUtc, [System.Collections.Generic.HashSet[string]]$HostEdges, [hashtable]$LockSeconds = @{},
        [long]$LogonRecordsFrom, [hashtable]$HostClock = (New-EmptyHostClock), [hashtable]$WindowsPlaces = @{}, [object[]]$Untied = @())
    $noPlace = @{
        Accounts = $NoStrings; Basis = 'not determined'; Note = 'the row''s time has no place on the host''s clock'
        ActiveWindows = $NoStrings; Caveats = $NoStrings
    }
    $noLogonRecord = $noPlace.Clone()
    $noLogonRecord['Note'] = 'no dated Security 4624, 4634 or 4647 read from before this time'
    if ($LogonRecordsFrom -lt 0) { $noLogonRecord['Note'] = 'no dated Security 4624, 4634 or 4647 read' }
    $noBoot = $noPlace.Clone()
    $noBoot['Note'] = 'its boot is not established: it lies before the first record of the host''s System log'
    if ($HostClock['LogStart'] -lt 0) { $noBoot['Note'] = 'its boot is not established: no dated record of the host''s own System log was found' }
    # With the System log in Windows.old, the times that neither log reaches are
    # those before it and those of the upgrade.
    # An event dated in the other installation's time has no boot either.
    $noBootInUpgrade = $noBoot
    $noBootOfCurrent = $noBoot.Clone()
    $noBootAfterPrevious = $noBoot.Clone()
    $noBootAfterPrevious['Note'] = 'its boot is not established: it lies after the last record of the System log in Windows.old'
    if ($null -ne $HostClock['Previous']) {
        $noBootInUpgrade = $noBoot.Clone()
        $noBootInUpgrade['Note'] = 'its boot is not established: it lies between the last record of the System log in Windows.old and the first of the host''s'
        if ($HostClock['LogStart'] -lt 0) { $noBootInUpgrade['Note'] = 'its boot is not established: it lies after the last record of the System log in Windows.old, and no dated record of the host''s own was found' }
        $noBoot['Note'] = 'its boot is not established: it lies before the first record of the System log in Windows.old'
        # Of a row with a place before that log and one after it.
        $noBootOnEitherSide = $noBoot.Clone()
        $noBootOnEitherSide['Note'] = 'its boot is not established: no System log reaches it'
    }
    $placedByRecordTime = [System.Collections.Generic.HashSet[int]]::new()
    $placedByTaskChange = [System.Collections.Generic.Dictionary[int, object]]::new() # a row's position to the change's record
    $severalPlaces = [System.Collections.Generic.Dictionary[int, long[]]]::new() # a row's position to its places
    $clockStepped = Test-ClockSet -HostClock $HostClock
    $answers = [System.Collections.Generic.List[object]]::new()
    $rowPlaces = [System.Collections.Generic.List[long]]::new()
    $rowPositions = [System.Collections.Generic.List[int]]::new()
    for ($i = 0; $i -lt $Rows.Count; $i++) {
        $answers.Add($null)
        $row = $Rows[$i]
        if ($row['AttributionBasis'] -cne '') { continue }
        $place = $row['OrderTicks']
        $every = $null
        if ($null -ne $row['Attempts']) {
            $atAttempts = [System.Collections.Generic.SortedSet[long]]::new()
            foreach ($attempt in $row['Attempts']['Rows']) {
                $null = $atAttempts.Add($attempt['OrderTicks'])
                if ($clockStepped) { $atAttempts.UnionWith([long[]](Get-RowPlace -Row $attempt -HostClock $HostClock)) }
            }
            $every = [long[]]@($atAttempts)
        } elseif ($clockStepped -and $place -ne -1 -and $null -ne $row['Time']) { $every = Get-RowPlace -Row $row -HostClock $HostClock }
        # A trace with no TimeField: a record written at a later start.
        if ($place -eq -1 -and $WrittenKnownUtc -and $row['Traces'][0]['TimeField'] -cne '') {
            $place = $row['Records'][0]['OrderTicks']
            $every = Get-WrittenPlaceOf -Record $row['Records'][0] -HostClock $HostClock
            if ($place -ne -1) { $null = $placedByRecordTime.Add($i) }
        }
        foreach ($reference in $row['CrossReferences']) {
            if ($reference['Via'] -cne $TaskChangeVia) { continue }
            if ($reference['UpdateAlone']) {
                $changedAt = ConvertTo-TimeText -Time $reference['ChangedBy']['Time'] -KnownUtc $WrittenKnownUtc
                $answers[$i] = $noPlace.Clone()
                $answers[$i]['Note'] = 'whether a person''s act was behind the task''s last change ({}) is not known'.Replace('{}', $changedAt)
                break
            }
            $place = $reference['ChangedBy']['OrderTicks']
            $every = Get-WrittenPlaceOf -Record $reference['ChangedBy'] -HostClock $HostClock
            $placedByTaskChange[$i] = $reference['ChangedBy']
        }
        if ($null -ne $answers[$i]) { continue }
        if ($place -eq -1) {
            $answers[$i] = $noPlace
            continue
        }
        if ($null -ne $HostClock['Previous']) {
            $placedBy = $row['Records'][0]
            if ($placedByTaskChange.ContainsKey($i)) { $placedBy = $placedByTaskChange[$i] }
            $inOwnTime = [long[]]@(foreach ($one in $(if ($null -ne $every) { $every } else { $place })) {
                    if (-not (Test-InOtherInstallation -Record $placedBy -Place $one -Previous $HostClock['Previous'])) { $one }
                })
            if ($inOwnTime.Length -eq 0) {
                $answers[$i] = $noBootOfCurrent
                if ($placedBy['Installation'] -ceq 'previous') { $answers[$i] = $noBootAfterPrevious }
                continue
            }
            if ($null -ne $every) { $every = $inOwnTime }
            if ($inOwnTime -notcontains $place) { $place = $inOwnTime[0] }
        }
        if ($null -ne $every -and $every.Length -gt 1 -and $every -contains $place -and -not $HostEdges.Overlaps([string[]]$row['Actions'])) { $severalPlaces[$i] = $every }
        $rowPlaces.Add($place)
        $rowPositions.Add($i)
    }

    # That a noise rule dropped the logon's row takes no active window away.
    $windows = [System.Collections.Generic.List[object]]::new()
    $windowOf = @{}
    foreach ($window in $ActiveWindows) { $windows.Add($window); $windowOf[$window['Name']] = $window }
    $starts = [long[]]::new($windows.Count)
    $startPositions = [int[]]::new($windows.Count)
    $ends = [long[]]::new($windows.Count)
    $endPositions = [int[]]::new($windows.Count)
    for ($i = 0; $i -lt $windows.Count; $i++) {
        $starts[$i] = $windows[$i]['StartTicks']
        $startPositions[$i] = $i
        $ends[$i] = $windows[$i]['EndTicks']
        $endPositions[$i] = $i
    }
    [Array]::Sort($starts, $startPositions)
    [Array]::Sort($ends, $endPositions)
    $places = $rowPlaces.ToArray()
    $positions = $rowPositions.ToArray()
    [Array]::Sort($places, $positions)

    # The open active windows change only where a bound is passed, so their
    # accounts and names are made once between two bounds.
    $open = [System.Collections.Generic.SortedSet[int]]::new()
    $startsPassed = 0
    $endsPassed = 0
    $answer = $null
    for ($k = 0; $k -lt $places.Length; $k++) {
        while ($startsPassed -lt $starts.Length -and $starts[$startsPassed] -le $places[$k]) {
            $null = $open.Add($startPositions[$startsPassed])
            $startsPassed++
            $answer = $null
        }
        while ($endsPassed -lt $ends.Length -and $ends[$endsPassed] -lt $places[$k]) {
            $null = $open.Remove($endPositions[$endsPassed])
            $endsPassed++
            $answer = $null
        }
        $ranAs = ''
        if (-not $placedByTaskChange.ContainsKey($positions[$k])) {
            foreach ($record in $Rows[$positions[$k]]['Records']) { if ($record['Kinds'] -ccontains 'BAM value') { $ranAs = [string]$record['Fields']['SID'] } }
        }
        if ($severalPlaces.ContainsKey($positions[$k])) {
            $atEach = [System.Collections.Generic.Dictionary[string, int[]]]::new() # the active windows of each, by their positions
            $atAny = [System.Collections.Generic.SortedSet[int]]::new()
            foreach ($place in $severalPlaces[$positions[$k]]) {
                $openThen = [int[]]@(for ($i = 0; $i -lt $windows.Count; $i++) { if ($windows[$i]['StartTicks'] -le $place -and $windows[$i]['EndTicks'] -ge $place) { $i } })
                foreach ($position in $openThen) { $null = $atAny.Add($position) }
                if ($ranAs.Length -gt 0) { $openThen = [int[]]@($openThen | Where-Object { $null -ne $windows[$_]['Session'] -and [string]::Equals($windows[$_]['Session']['Sid'], $ranAs, [StringComparison]::OrdinalIgnoreCase) }) }
                $atEach[$openThen -join ' '] = $openThen
            }
            $rowAnswer = Get-OpenWindowAttribution -Windows $windows -Open $atAny -RanAs $ranAs
            $caveat = ''
            if ($null -eq $Rows[$positions[$k]]['Attempts']) {
                if ($atEach.Count -gt 1) { $caveat = 'time: the host''s clock was set back over it; active windows taken at each time it can be' }
            } elseif (Test-AccountDiffers -Windows $windows -OpenAtEach $atEach.Values) { $caveat = 'account: not every one put forward was active at every attempt' }
            if ($caveat -cne '') {
                $rowAnswer = $rowAnswer.Clone()
                $rowAnswer['Caveats'] = [string[]]($rowAnswer['Caveats'] + $caveat)
            }
        } elseif ($HostEdges.Overlaps([string[]]$Rows[$positions[$k]]['Actions'])) {
            $notBounded = [System.Collections.Generic.SortedSet[int]]::new()
            foreach ($position in $open) {
                $window = $windows[$position]
                if (-not $window['StartKnown'] -and $null -ne $window['Start'] -and $window['StartTicks'] -eq $places[$k]) { continue }
                if (-not $window['EndKnown'] -and $null -ne $window['End'] -and $window['EndTicks'] -eq $places[$k] -and $window['EndBecause'] -cne 'crash') { continue }
                $null = $notBounded.Add($position)
            }
            $seconds = 0
            foreach ($action in $Rows[$positions[$k]]['Actions']) {
                if ($LockSeconds.ContainsKey($action)) { $seconds = [Math]::Max($seconds, $LockSeconds[$action]) }
            }
            $lockedWith = [System.Collections.Generic.List[int]]::new()
            if ($seconds -gt 0) {
                $earliest = $places[$k] - $seconds * [TimeSpan]::TicksPerSecond
                for ($i = 0; $i -lt $windows.Count; $i++) {
                    if ($windows[$i]['EndBecause'] -cne 'lock' -or $windows[$i]['EndTicks'] -lt $earliest) { continue }
                    if ($windows[$i]['EndTicks'] -ge $places[$k]) { continue }
                    $lockedWith.Add($i)
                    $null = $notBounded.Add($i)
                }
            }
            $rowAnswer = Get-OpenWindowAttribution -Windows $windows -Open $notBounded -LockedWith $lockedWith.ToArray() -Seconds $seconds
        } elseif ($ranAs.Length -gt 0) {
            $rowAnswer = Get-OpenWindowAttribution -Windows $windows -Open $open -RanAs $ranAs
        } else {
            if ($null -eq $answer) { $answer = Get-OpenWindowAttribution -Windows $windows -Open $open }
            $rowAnswer = $answer
        }
        if ($rowAnswer['ActiveWindows'].Count -eq 0) {
            $everyPlace = [long[]]@($places[$k])
            if ($severalPlaces.ContainsKey($positions[$k])) { $everyPlace = $severalPlaces[$positions[$k]] }
            # In ascending order, so that the first and the last tell where all lie.
            if ($LogonRecordsFrom -lt 0 -or $everyPlace[-1] -lt $LogonRecordsFrom) { $rowAnswer = $noLogonRecord }
            else {
                $inABoot = $false
                foreach ($place in $everyPlace) { if ((Get-BootSpan -HostClock $HostClock -OrderTicks $place) -ge 0) { $inABoot = $true; break } }
                if (-not $inABoot) {
                    $rowAnswer = $noBoot
                    if ($null -ne $HostClock['Previous'] -and $everyPlace[-1] -gt $HostClock['Previous']['LogEnd']) {
                        $rowAnswer = $noBootOnEitherSide
                        if ($everyPlace[0] -gt $HostClock['Previous']['LogEnd']) { $rowAnswer = $noBootInUpgrade }
                    }
                }
            }
        }
        if ($rowAnswer['Accounts'].Count -gt 0 -and -not $placedByTaskChange.ContainsKey($positions[$k])) {
            $entry = Get-NotDeterminedProgram -Row $Rows[$positions[$k]] -Places $WindowsPlaces
            if ($null -ne $entry) {
                $rowAnswer = $noPlace.Clone()
                $rowAnswer['Note'] = $entry['Note']
            }
        }
        if ($Untied.Count -gt 0 -and $rowAnswer['Accounts'].Count -gt 0) {
            $written = [long]-1
            if ($null -ne $Rows[$positions[$k]]['Time']) { $written = $Rows[$positions[$k]]['Time'].Ticks }
            $disconnected = Get-DisconnectedCaveat -Untied $Untied -Place $places[$k] -Written $written -Names $rowAnswer['ActiveWindows'] -WindowOf $windowOf -WrittenKnownUtc $WrittenKnownUtc
            if ($disconnected.Length -gt 0) {
                $rowAnswer = $rowAnswer.Clone()
                $rowAnswer['Caveats'] = [string[]]($rowAnswer['Caveats'] + $disconnected)
            }
        }
        if ($placedByRecordTime.Contains($positions[$k]) -and $rowAnswer['Accounts'].Count -gt 0) {
            $rowAnswer = $rowAnswer.Clone()
            $rowAnswer['Caveats'] = [string[]]($rowAnswer['Caveats'] + 'time: active windows taken by when the record was written')
        }
        if ($placedByTaskChange.ContainsKey($positions[$k])) {
            $rowAnswer = $rowAnswer.Clone()
            if ($rowAnswer['Basis'] -ceq 'not determined') {
                $rowAnswer['Note'] = 'when the task was created or last changed: ' + $rowAnswer['Note']
            } else {
                $changedAt = ConvertTo-TimeText -Time $placedByTaskChange[$positions[$k]]['Time'] -KnownUtc $WrittenKnownUtc
                $rowAnswer['Caveats'] = [string[]]($rowAnswer['Caveats'] + 'account: active when the task was created or last changed ({}), not when it ran'.Replace('{}', $changedAt))
            }
        }
        $answers[$positions[$k]] = $rowAnswer
    }
    return ,$answers
}

function Invoke-WindowAttribution {
    # Attributes by active window each row the steps before left open, after
    # the noise rules: no row's basis is '' from here on. With no host clock
    # read, no row is placed by its record's time.
    param([hashtable]$Run)
    $hostClock = $Run['HostClock']
    if ($null -eq $hostClock) { $hostClock = New-EmptyHostClock }
    $writtenKnownUtc = $hostClock['WrittenKnownUtc']
    # The kinds of action that reach the host, and every narrower kind of each.
    $hostEdges = [System.Collections.Generic.HashSet[string]]::new()
    foreach ($edge in $WindowEdges) {
        if ($edge['Reaches'] -ceq 'host') { $null = $hostEdges.Add($edge['Action']) }
    }
    do {
        $added = $false
        foreach ($pair in $BroaderActions) {
            if ($hostEdges.Contains($pair['Broader']) -and $hostEdges.Add($pair['Narrower'])) { $added = $true }
        }
    } while ($added)
    $lockKinds = @(foreach ($edge in $WindowEdges) { if ($edge['Because'] -ceq 'lock') { $edge['LogonIdKind'] } })
    $lockSeconds = @{}
    foreach ($rule in $JoinRules) {
        if ($rule['Basis'] -ceq 'time' -and $hostEdges.Contains($rule['Action']) -and $lockKinds -ccontains $rule['RightKind']) {
            $lockSeconds[$rule['Action']] = $rule['WindowSeconds']
        }
    }
    # Each kind's records are in the clock's order, those with no place first.
    $logonRecordsFrom = [long]-1
    foreach ($kind in 'Security 4624', 'Security 4634', 'Security 4647') {
        if ($null -eq $Run['RecordsByKind'] -or -not $Run['RecordsByKind'].ContainsKey($kind)) { continue }
        foreach ($record in $Run['RecordsByKind'][$kind]) {
            if ($record['OrderTicks'] -lt 0) { continue }
            if ($logonRecordsFrom -lt 0 -or $record['OrderTicks'] -lt $logonRecordsFrom) { $logonRecordsFrom = $record['OrderTicks'] }
            break
        }
    }
    $answers = Get-WindowAttribution -Rows $Run['Rows'] -ActiveWindows $Run['ActiveWindows'] -WrittenKnownUtc $writtenKnownUtc `
        -HostEdges $hostEdges -LockSeconds $lockSeconds -LogonRecordsFrom $logonRecordsFrom -HostClock $hostClock -WindowsPlaces (Get-WindowsPlaceByInstallation -Run $Run) `
        -Untied @($Run['UntiedDisconnects'])
    $byActiveWindow = 0
    $notDetermined = 0
    for ($i = 0; $i -lt $answers.Count; $i++) {
        $answer = $answers[$i]
        if ($null -eq $answer) { continue }
        $row = $Run['Rows'][$i]
        $row['Accounts'] = $answer['Accounts']
        $row['AttributionBasis'] = $answer['Basis']
        $row['AttributionNote'] = $answer['Note']
        $row['ActiveWindows'] = $answer['ActiveWindows']
        foreach ($caveat in $answer['Caveats']) { Add-RowCaveat -Row $row -Caveat $caveat }
        if ($answer['Basis'] -ceq 'active window') { $byActiveWindow++ } else { $notDetermined++ }
    }
    # Add-RunLogField: it waits in $Run where no run log is open (the stage's
    # own tests open none).
    Add-RunLogField -Run $Run -Label 'Attribution' -Value (@(
            '{} rows left to the active windows'.Replace('{}', (Format-Count ($byActiveWindow + $notDetermined)))
            'by active window: {}'.Replace('{}', (Format-Count $byActiveWindow))
            'not determined: {}'.Replace('{}', (Format-Count $notDetermined))
        ) -join "`n")
}
