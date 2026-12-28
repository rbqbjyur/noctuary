# SPDX-License-Identifier: 0BSD
# Copyright (C) 2026 by outis
#
# Functions of noctuary, read by noctuary.ps1; not a script to run.

# Change d-panes, slice 2: on how many days each account was used at the
# examined host, at its console or over Remote Desktop, in the last days of the
# input ($LogonDaysCounted). For the display and the overview: who uses the host.

function Get-OwnLogonSid {
    # The SID of the account whose own logon a Security 4624 is, at the console
    # or over Remote Desktop, an unlock or a reconnect among them; '' for any
    # other logon. Both tests are the knowledge base's (inferred). They leave out
    # Windows' own accounts and computers', the set-up of Windows, an elevation
    # prompt, runas and a program that asked for a logon; the logon type tells
    # none of these. Pure.
    param($Record)
    $process = $Record['Fields']['LogonProcessName']
    $sid = $Record['Fields']['TargetUserSid']
    # A value the event repeats (a string[]) names no one account.
    if ($process -isnot [string] -or $sid -isnot [string]) { return '' }
    if (-not [string]::Equals($process, $OwnLogonProcess, [StringComparison]::Ordinal)) { return '' }
    foreach ($beginning in $OwnLogonSidBeginnings) {
        if ($sid.StartsWith($beginning, [StringComparison]::OrdinalIgnoreCase)) { return $sid }
    }
    return ''
}

function Test-SetupAccount {
    # Whether -Sid is, in this 4624, the account that Windows' setup makes for
    # the first start: its number and its name together, as the knowledge base
    # tells it. Another account may have either alone. Pure.
    param($Record, [string]$Sid)
    return ($Sid.EndsWith($SetupAccount['SidEnd'], [StringComparison]::Ordinal) -and
        [string]::Equals($Record['Fields']['TargetUserName'], $SetupAccount['Name'], [StringComparison]::OrdinalIgnoreCase))
}

function Get-EndRecordTime {
    # When the first and the last event record of the kinds that begin with
    # -KindPrefix were written, @{ First; Last; LastPlace }, by their places on
    # the host's clock; $null and -1 where none has one. A list of $Run.RecordsByKind is in
    # that order, the records with no place first. Pure.
    param($RecordsByKind, [string]$KindPrefix = '')
    $first = $null; $last = $null
    foreach ($kind in $RecordsByKind.Keys) {
        if (-not $kind.StartsWith($KindPrefix, [StringComparison]::Ordinal)) { continue }
        $records = $RecordsByKind[$kind]
        # Not an event's: a program's run says nothing of how far the logs reach.
        if ($records.Count -eq 0 -or $records[0]['EventId'] -lt 0) { continue }
        $end = $records[$records.Count - 1]
        if ($end['OrderTicks'] -lt 0) { continue }
        if ($null -eq $last -or $end['OrderTicks'] -gt $last['OrderTicks']) { $last = $end }
        foreach ($record in $records) {
            if ($record['OrderTicks'] -lt 0) { continue }
            if ($null -eq $first -or $record['OrderTicks'] -lt $first['OrderTicks']) { $first = $record }
            break
        }
    }
    $times = @{ First = $null; Last = $null; LastPlace = [long]-1 }
    if ($null -ne $first) { $times['First'] = $first['Time']; $times['Last'] = $last['Time']; $times['LastPlace'] = $last['OrderTicks'] }
    return $times
}

function New-AccountDay {
    # Each account of -DaysOfSid as @{ Sid; Name; Days; Last }, Name the last one
    # it had: those with most days first, then the one used last. Pure.
    param($DaysOfSid, $NameOfSid)
    $inOrder = [System.Collections.Generic.SortedDictionary[string, object]]::new([StringComparer]::Ordinal)
    foreach ($sid in $DaysOfSid.Keys) {
        $name = $NameOfSid.Find($sid, -1)
        if ([string]::IsNullOrEmpty($name)) { $name = $sid }
        $account = @{ Sid = $sid; Name = $name; Days = $DaysOfSid[$sid].Count; Last = $DaysOfSid[$sid].Max }
        $order = ([int]::MaxValue - $account['Days']).ToString('D10') + ([long]::MaxValue - $account['Last'].Ticks).ToString('D19') + $name + [char]0 + $sid
        $inOrder[$order] = $account
    }
    return $inOrder.Values
}

function Get-LogonDay {
    # The days with an own logon (Get-OwnLogonSid) of each account, over the last
    # -Days days of the input, the day of the last event record read the last
    # of them: @{ From; To; LogFrom; Accounts; Setup }. A day is the date of
    # TimeCreated. LogFrom: the day of the first Security record read where that
    # is after From, else $null: no day before it can be counted. Accounts:
    # New-AccountDay's; Setup: the same of the account of Windows' setup, which
    # is no use of the host. $null where no Security record has a time: that is not known, never
    # no logon. -RecordsByKind: $Run's, of every time, whatever the date window;
    # -NoKindTimes: $Run's, of the records of no kind known here. Pure.
    param($RecordsByKind, [hashtable]$NoKindTimes, [hashtable]$HostClock, $NameOfSid, [int]$Days)
    $securityFrom = (Get-EndRecordTime -RecordsByKind $RecordsByKind -KindPrefix 'Security ')['First']
    if ($null -eq $securityFrom) { return $null }
    $end = Get-EndRecordTime -RecordsByKind $RecordsByKind
    $to = $end['Last'].Date
    if ($NoKindTimes['Last'] -ge 0) {
        $places = Get-OrderTicks -ClockMap $HostClock['Map'] -Ticks $NoKindTimes['Last']
        if (@($places | Where-Object { $_ -gt $end['LastPlace'] }).Count -gt 0) { $to = [DateTime]::new($NoKindTimes['Last'], [DateTimeKind]::Utc).Date }
    }
    $counted = @{ From = $to.AddDays(1 - $Days); To = $to; LogFrom = $null; Accounts = @(); Setup = @() }
    if ($securityFrom.Date -gt $counted['From']) { $counted['LogFrom'] = $securityFrom.Date }
    if (-not $RecordsByKind.ContainsKey('Security 4624')) { return $counted }

    $daysOfSid = [System.Collections.Generic.Dictionary[string, System.Collections.Generic.SortedSet[DateTime]]]::new([StringComparer]::OrdinalIgnoreCase)
    $daysOfSetup = [System.Collections.Generic.Dictionary[string, System.Collections.Generic.SortedSet[DateTime]]]::new([StringComparer]::OrdinalIgnoreCase)
    foreach ($record in $RecordsByKind['Security 4624']) {
        if ($null -eq $record['Time']) { continue }
        $day = $record['Time'].Date
        if ($day -lt $counted['From'] -or $day -gt $to) { continue }
        $sid = Get-OwnLogonSid -Record $record
        if ($sid.Length -eq 0) { continue }
        $daysOf = $daysOfSid
        if (Test-SetupAccount -Record $record -Sid $sid) { $daysOf = $daysOfSetup }
        if (-not $daysOf.ContainsKey($sid)) { $daysOf[$sid] = [System.Collections.Generic.SortedSet[DateTime]]::new() }
        $null = $daysOf[$sid].Add($day)
    }
    $counted['Accounts'] = [object[]]@(New-AccountDay -DaysOfSid $daysOfSid -NameOfSid $NameOfSid)
    $counted['Setup'] = [object[]]@(New-AccountDay -DaysOfSid $daysOfSetup -NameOfSid $NameOfSid)
    return $counted
}

function Invoke-LogonDay {
    # The step 'counting the days with a logon'.
    param([hashtable]$Run)
    $Run.LogonDaysMade = $true
    if ($null -eq $Run.RecordsByKind) { return }
    $hostClock = $Run.HostClock
    if ($null -eq $hostClock) { $hostClock = New-EmptyHostClock }
    $Run.LogonDays = Get-LogonDay -RecordsByKind $Run.RecordsByKind -NoKindTimes $Run.NoKindTimes -HostClock $hostClock -NameOfSid $Run.NameOfSid -Days $LogonDaysCounted
}

function Format-Day {
    # A day as the outputs write a date. Pure.
    param([DateTime]$Day)
    return $Day.ToString('yyyy-MM-dd', [System.Globalization.CultureInfo]::InvariantCulture)
}

function Get-DisplayLogonDay {
    # The days with a logon as the display shows them, @{ Heading; Lines;
    # Counted }, a line @{ Before; Text }: where the Security log begins later
    # than the days counted, the $LogonAccountsShown accounts with most days, and
    # how many more there are; or, in one line, after which row they come, or
    # why there are none. Pure.
    param([hashtable]$Run)
    $shown = @{ Heading = 'Days with a logon'; Lines = @(); Counted = $false }
    if (-not $Run.LogonDaysMade) {
        $shown['Lines'] = @(@{ Before = '  '; Text = Get-AfterRowText -Run $Run -Step 'counting the days with a logon' -NotDone 'not counted' })
        return $shown
    }
    $counted = $Run.LogonDays
    if ($null -eq $counted) {
        $shown['Lines'] = @(@{ Before = '  '; Text = $HostFactNotDetermined + ': no Security log read' })
        return $shown
    }
    $shown['Counted'] = $true
    $shown['Heading'] = 'Days with a logon, of the last {0}' -f $LogonDaysCounted
    $shown['Lines'] = @(
        # First: a window too small for every line cuts the last ones.
        if ($null -ne $counted['LogFrom']) { @{ Before = '  '; Text = 'Security log from {0} only' -f (Format-Day $counted['LogFrom']) } }
        for ($i = 0; $i -lt [Math]::Min($LogonAccountsShown, $counted['Accounts'].Count); $i++) {
            $account = $counted['Accounts'][$i]
            @{ Before = '  {0,2}, last {1}  ' -f $account['Days'], (Format-Day $account['Last']); Text = $account['Name'] }
        }
        if ($counted['Accounts'].Count -eq 0) {
            $none = 'none'
            if ($counted['Setup'].Count -gt 0) { $none = 'none but by the account of Windows'' setup' }
            @{ Before = '  '; Text = $none }
        }
        $more = $counted['Accounts'].Count - $LogonAccountsShown
        if ($more -gt 0) { @{ Before = '  '; Text = 'and {0} more' -f (Format-Count $more) } }
    )
    return $shown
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
