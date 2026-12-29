# SPDX-License-Identifier: 0BSD
# Copyright (C) 2026 by outis
#
# Functions of noctuary, read by noctuary.ps1; not a script to run.

# Stage 3: 4-accounts
# Who was active when (ADR 0011): a row for each active window and each
# running period of the host, a span (New-HostSpan). What a span does not
# hold is said in its cell, never left empty as if there were nothing.

# From how many seconds on a span whose two times, taken from each other, do
# not give its Duration says that the clock was changed inside it.
$ClockChangedSeconds = 60

# Stage 3: 4-accounts
# The columns of the accounts output and of its noise file (ADR 0011).
$AccountsColumns = @(
    'Window', 'Kind', 'Account', 'Logon session', 'Logon kind', 'Source host', 'Start', 'Start because'
    'End', 'End because', 'Duration', 'Caveats', 'Source'
)
$AccountsNoiseColumns = @(
    'Window', 'Kind', 'Account', 'Logon session', 'Logon kind', 'Source host', 'Start', 'Start because'
    'End', 'End because', 'Duration', 'Caveats', 'Noise rule', 'Source'
)

function Select-AccountsRow {
    # The spans in the accounts output's order, List of @{ Span; DroppedBy }:
    # by where each starts on the host's clock, a running period before the
    # active windows of the same place, those by their number. DroppedBy: the
    # noise rule that dropped the row of an active window's logon, which sends
    # it to the accounts noise file; '' for every other span, and for an active
    # window of -NamedWindows, the names that rows' Attribution gives: such a
    # name must be found in the accounts output. Pure.
    param($Windows, $Periods, [System.Collections.Generic.HashSet[string]]$NamedWindows)
    $spans = [System.Collections.Generic.List[object]]::new()
    foreach ($span in $Periods) { $spans.Add($span) }
    foreach ($span in $Windows) { $spans.Add($span) }
    $keys = [string[]]::new($spans.Count)
    $positions = [int[]]::new($spans.Count)
    for ($i = 0; $i -lt $spans.Count; $i++) {
        $number = 0
        if ($spans[$i]['Name'] -cne '') { $number = [int]$spans[$i]['Name'].Substring(1) }
        $keys[$i] = $spans[$i]['StartTicks'].ToString('D19') + $number.ToString('D9') + $i.ToString('D9')
        $positions[$i] = $i
    }
    [Array]::Sort($keys, $positions, [System.StringComparer]::Ordinal)
    $rows = [System.Collections.Generic.List[object]]::new($spans.Count)
    foreach ($position in $positions) {
        $span = $spans[$position]
        $droppedBy = ''
        if ($null -ne $span['LogonRow'] -and -not $NamedWindows.Contains($span['Name'])) { $droppedBy = $span['LogonRow']['DroppedBy'] }
        $rows.Add(@{ Span = $span; DroppedBy = $droppedBy })
    }
    return ,$rows
}

function Format-Duration {
    # The time between two places on the host's clock, d.hh:mm:ss, a part of a
    # second cut. The end is never before the start (Close-HostSpan). Pure.
    param([long]$StartTicks, [long]$EndTicks)
    return [TimeSpan]::FromTicks($EndTicks - $StartTicks).ToString('d\.hh\:mm\:ss', [System.Globalization.CultureInfo]::InvariantCulture)
}

function Get-SpanCaveat {
    # A span's caveats. A crash's own time is not recorded, but the input
    # shows the crash: its End is when a later start wrote the record. Times
    # of which one alone is known to be UTC are not compared. Pure.
    param([hashtable]$Span)
    $subject = $Span['Kind']
    if ($Span['Name'] -cne '') { $subject += ' (' + $Span['Name'] + ')' }
    $caveats = [System.Collections.Generic.List[string]]::new()
    if (-not $Span['StartKnown']) { $caveats.Add($subject + ': its start is not recorded') }
    if ($Span['EndNotTold']) { $caveats.Add($subject + ': its end cannot be told') }
    elseif (-not $Span['EndKnown'] -and $Span['EndBecause'] -cne 'crash') { $caveats.Add($subject + ': its end is not recorded') }
    if ($Span['StartOutside'] -or $Span['EndOutside']) { $caveats.Add($subject + ': rests on a record outside the date window') }
    # From here on the words the timeline's row of the same record has.
    if ($Span['EndBecause'] -ceq 'crash') { $caveats.Add('time: when the record was written; the action came before this time') }
    if (($null -ne $Span['Start'] -and $Span['Start']['AsWritten']) -or ($null -ne $Span['End'] -and $Span['End']['AsWritten'] -and $Span['EndBecause'] -cne 'crash')) {
        $caveats.Add('time: when the record was written; the action''s own time is not recorded')
    }
    if ($null -ne $Span['Start'] -and $null -ne $Span['Start']['Time'] -and $null -ne $Span['End'] -and $null -ne $Span['End']['Time'] -and
        $Span['Start']['KnownUtc'] -eq $Span['End']['KnownUtc'] -and $Span['EndBecause'] -cne 'crash') {
        $shown = $Span['End']['Time'].Ticks - $Span['Start']['Time'].Ticks
        if ($shown -lt 0 -or [Math]::Abs($shown - ($Span['EndTicks'] - $Span['StartTicks'])) -ge $ClockChangedSeconds * [TimeSpan]::TicksPerSecond) {
            $caveats.Add($subject + ': the host''s clock was changed inside it; Duration is the time that passed')
        }
    }
    foreach ($time in $Span['Start'], $Span['End']) {
        if ($null -eq $time -or $null -eq $time['Time'] -or $time['KnownUtc']) { continue }
        $caveat = 'time: of unknown zone (' + $time['Label'] + ')'
        if (-not $caveats.Contains($caveat)) { $caveats.Add($caveat) }
    }
    if ($null -ne $Span['Session'] -and [string]::Equals($Span['Session']['SourceHost'], '?', [StringComparison]::Ordinal)) { $caveats.Add('host: the source is not named by the record') }
    return ,$caveats.ToArray()
}

function Get-SpanSource {
    # Each file and event ID a span rests on, once, by Get-RowSource's rule:
    # of the record at its start, then of the one at its end, where there is
    # one, each file of a record that several hold (HeldAt). Pure.
    param([hashtable]$Span, [System.Collections.Generic.Dictionary[string, int]]$FileNames)
    $entries = [System.Collections.Generic.List[string]]::new()
    foreach ($record in $Span['StartRecord'], $Span['EndRecord']) {
        if ($null -eq $record) { continue }
        $places = $record
        if ($null -ne $record['HeldAt']) { $places = $record['HeldAt'] }
        foreach ($place in $places) {
            $entry = Get-RowSource -Row @{ Records = @($place); CrossReferences = $NoObjects } -FileNames $FileNames
            if (-not $entries.Contains($entry)) { $entries.Add($entry) }
        }
    }
    return ,$entries.ToArray()
}

function Get-SpanCell {
    # A span's cells, string[13], in $AccountsColumns' order, with any control
    # character as it stands: JSON Lines keeps it. -LogonTypes: $LogonTypes by
    # LogonType. An end that is not recorded but has a time, of the boot or
    # the crash that closed it, shows that time. Duration goes to it, but for a
    # crash to just before the next boot, since Windows writes a crash's record
    # after that boot. Pure.
    param([hashtable]$Span, $LogonTypes, [System.Collections.Generic.Dictionary[string, int]]$FileNames)
    # A running period is the host's own: it has none of these.
    $account = ''; $logonId = ''; $logonKind = ''; $sourceHost = ''
    $session = $Span['Session']
    if ($null -ne $session) {
        $account = $Span['Account']
        if ($account.Length -eq 0) { $account = 'not determined (no record names it)' }
        $logonId = $session['LogonId']
        $logonType = $session['LogonType']
        $sourceHost = $session['SourceHost']
        $noLogon = 'not determined (no Security 4624 read for it)'
        $givenBy = ''
        if ($null -eq $session['Logon']) {
            # An empty Source host says that the logon was a local one. Why
            # none was read is not known: the session may be older than the log.
            $sourceHost = $noLogon
            $givenBy = ', from the Security 4634'
        }
        if ($logonType.Length -gt 0) {
            $logonKind = 'logon type ' + $logonType + $givenBy
            if ($LogonTypes.ContainsKey($logonType)) {
                $words = $LogonTypes[$logonType][0]['Words']
                # The logoff of a cached interactive logon (11) can give 2.
                if ($null -eq $session['Logon'] -and [string]::Equals($logonType, '2', [StringComparison]::Ordinal)) { $words += ' or ' + $LogonTypes['11'][0]['Words'] }
                $logonKind = $words + ' (' + $logonKind + ')'
            }
        } elseif ($null -eq $session['Logon']) {
            $logonKind = $noLogon
        } else {
            $logonKind = 'not determined (the logon record gives no logon type)'
        }
    }

    $shown = @{}
    $hasTime = @{}
    foreach ($edge in 'Start', 'End') {
        $hasTime[$edge] = $null -ne $Span[$edge] -and $null -ne $Span[$edge]['Time']
        if ($hasTime[$edge]) { $shown[$edge] = ConvertTo-TimeText -Time $Span[$edge]['Time'] -KnownUtc $Span[$edge]['KnownUtc'] }
        elseif ($null -ne $Span[$edge]) { $shown[$edge] = 'not determined (the record''s time cannot be read)' }
        elseif ($edge -ceq 'End' -and $Span['EndNotTold']) { $shown[$edge] = 'not determined (its end cannot be told)' }
        else { $shown[$edge] = 'not determined (its {} is not recorded)'.Replace('{}', $edge.ToLowerInvariant()) }
    }
    if (-not $hasTime['End']) { $duration = $shown['End'] }
    elseif (-not $hasTime['Start']) { $duration = $shown['Start'] }
    else { $duration = Format-Duration -StartTicks $Span['StartTicks'] -EndTicks $Span['EndTicks'] }

    $cells = [string[]]@(
        $Span['Name'], $Span['Kind'], $account, $logonId, $logonKind, $sourceHost, $shown['Start'], $Span['StartBecause']
        $shown['End'], $Span['EndBecause'], $duration, ((Get-SpanCaveat -Span $Span) -join '; ')
        ((Get-SpanSource -Span $Span -FileNames $FileNames) -join '; ')
    )
    return ,$cells
}

function Get-SpanExact {
    # A span as JSON Lines holds it: each of -Columns with its text in -Cells
    # (Get-SpanCell's), bar Caveats and Source, arrays always; then Records,
    # where the records at its two ends stand in the tool output, one where
    # both are one record, none where neither end has one, and every place of a
    # record that several files hold (HeldAt). Pure.
    param([hashtable]$Span, [string[]]$Columns, [string[]]$Cells, [System.Collections.Generic.Dictionary[string, int]]$FileNames)
    $exact = [System.Collections.Specialized.OrderedDictionary]::new([System.StringComparer]::Ordinal)
    for ($i = 0; $i -lt $Columns.Length; $i++) { $exact[$Columns[$i]] = $Cells[$i] }
    $exact['Caveats'] = Get-SpanCaveat -Span $Span
    $exact['Source'] = Get-SpanSource -Span $Span -FileNames $FileNames
    $locators = [System.Collections.Generic.List[object]]::new()
    $ends = @($Span['StartRecord'])
    if (-not [object]::ReferenceEquals($Span['StartRecord'], $Span['EndRecord'])) { $ends += $Span['EndRecord'] }
    foreach ($record in $ends) {
        if ($null -eq $record) { continue }
        $places = $record
        if ($null -ne $record['HeldAt']) { $places = $record['HeldAt'] }
        foreach ($place in $places) { $locators.Add((Get-RecordLocator -Record $place -CrossReferenced $false)) }
    }
    $exact['Records'] = $locators.ToArray()
    return $exact
}

function Get-AccountName {
    # The SIDs that the logon sessions give more than one name, a list of
    # @{ Sid; Names }, in the order first met; Names: object[] of
    # @{ Name; First; Last }, the first and the last time that a session's
    # logon or its end (End: with a 4647 and a 4634, the 4647) gives it, $null
    # where neither does. The times are a
    # record's (New-KeptRecord): whether they are known to be UTC is
    # HostClock.WrittenKnownUtc. Two names that differ in case alone are one,
    # as in Account. A property of a table keyed by name is read through its
    # method: PowerShell would take an account named Count for it. Pure.
    param($Sessions)
    $accounts = [System.Collections.Specialized.OrderedDictionary]::new([System.StringComparer]::OrdinalIgnoreCase)
    foreach ($session in $Sessions) {
        if ($session['Sid'].Length -eq 0 -or $session['Account'].Length -eq 0) { continue }
        if (-not $accounts.Contains($session['Sid'])) {
            $accounts[$session['Sid']] = [System.Collections.Specialized.OrderedDictionary]::new([System.StringComparer]::OrdinalIgnoreCase)
        }
        $names = $accounts[$session['Sid']]
        $atLogon = $session['Account']
        if ($session['LogonAccount'].Length -gt 0) { $atLogon = $session['LogonAccount'] }
        foreach ($given in @{ Name = $atLogon; Record = $session['Logon'] }, @{ Name = $session['Account']; Record = $session['End'] }) {
            if ($null -eq $given.Record -and ($null -ne $session['Logon'] -or $null -ne $session['End'])) { continue }
            if (-not $names.Contains($given.Name)) { $names[$given.Name] = @{ Name = $given.Name; First = $null; Last = $null } }
            if ($null -eq $given.Record -or $null -eq $given.Record['Time']) { continue }
            $name = $names[$given.Name]
            $time = $given.Record['Time']
            if ($null -eq $name['First'] -or $time -lt $name['First']) { $name['First'] = $time }
            if ($null -eq $name['Last'] -or $time -gt $name['Last']) { $name['Last'] = $time }
        }
    }
    $several = [System.Collections.Generic.List[object]]::new()
    foreach ($sid in $accounts.Keys) {
        if ($accounts[$sid].get_Count() -gt 1) { $several.Add(@{ Sid = $sid; Names = [object[]]@($accounts[$sid].get_Values()) }) }
    }
    return ,$several
}

function Invoke-AccountsOutput {
    # The step 'writing the accounts output': every active window and running
    # period to <host>_accounts or, where a noise rule dropped its logon's row
    # and no row names it, to <host>_accounts-noise, in the run folder. Both
    # are named in the run log and counted in AccountsCounts: Windows, Periods
    # and NoiseWindows are the rows written; OwnSessions the logon sessions of
    # Windows' own accounts, which open no active window; ComputerSessions
    # those of computers' accounts, which open none either, ComputerAccounts
    # how many accounts those are; NoBootLogons the
    # logons of others whose boot is not established, whose sessions open none
    # either. Each record of such a boot is a session of its own
    # (Get-LogonSession), so those of a logon alone are counted.
    param([hashtable]$Run)
    $namedWindows = [System.Collections.Generic.HashSet[string]]::new()
    foreach ($row in $Run.Rows) { foreach ($name in $row['ActiveWindows']) { $null = $namedWindows.Add($name) } }
    $rows = Select-AccountsRow -Windows $Run.ActiveWindows -Periods $Run.RunningPeriods -NamedWindows $namedWindows
    $files = Get-RowOutputFile -Run $Run -Output 'accounts' -NoiseOutput 'accounts-noise' -Columns $AccountsColumns `
        -NoiseColumns $AccountsNoiseColumns -Forms 'csv', 'ods-part', 'jsonl'
    $wordsByLogonType = Group-TableRow -Rows $LogonTypes -Field 'LogonType'
    $fileNames = Get-FileNameCount -Files $Run.FilesToRead

    # Run by Write-RowOutput, which sees these variables: its own must not
    # take the same names.
    $toParts = {
        param($row)
        $spanCells = Get-SpanCell -Span $row['Span'] -LogonTypes $wordsByLogonType -FileNames $fileNames
        $exact = Get-SpanExact -Span $row['Span'] -Columns $AccountsColumns -Cells $spanCells -FileNames $fileNames
        if (($spanCells -join '') -cmatch '[\x00-\x1F]') {
            for ($i = 0; $i -lt $spanCells.Length; $i++) { $spanCells[$i] = ConvertTo-CellText -Text $spanCells[$i] -KeepLineBreaks $false }
        }
        return @{ Cells = $spanCells; Exact = $exact }
    }
    Write-RowOutput -Rows $rows -Files $files -ToParts $toParts

    $counts = @{ Windows = 0; Periods = 0; NoiseWindows = 0; OwnSessions = 0; ComputerSessions = 0; ComputerAccounts = 0; NoBootLogons = 0 }
    foreach ($row in $rows) {
        if ($row['Span']['Kind'] -ceq 'running period') { $counts.Periods++ }
        elseif ($row['DroppedBy'] -ceq '') { $counts.Windows++ }
        else { $counts.NoiseWindows++ }
    }
    $sessionsBySid = Group-TableRow -Rows $Run.LogonSessions -Field 'Sid'
    foreach ($sid in $sessionsBySid.Keys) {
        if ($null -ne (Test-WindowsOwnSid -Sid $sid -OwnSids $WindowsOwnSids)) { $counts.OwnSessions += $sessionsBySid[$sid].Count; continue }
        if ($null -ne $Run.ComputerAccountSids -and $Run.ComputerAccountSids.Contains($sid)) {
            $counts.ComputerSessions += $sessionsBySid[$sid].Count
            $counts.ComputerAccounts++
            continue
        }
        foreach ($session in $sessionsBySid[$sid]) { if ($session['BootSpan'] -lt 0 -and $null -ne $session['Logon']) { $counts.NoBootLogons++ } }
    }
    $Run.AccountsCounts = $counts

    $accountsLines = @(foreach ($file in $files) { if (-not $file['Noise']) { $file['Name'] } })
    $accountsLines += 'active windows: ' + (Format-Count $counts.Windows)
    $accountsLines += 'running periods: ' + (Format-Count $counts.Periods)
    Add-RunLogField -Run $Run -Label 'Accounts' -Value ($accountsLines -join "`n")
    $noiseLines = @(foreach ($file in $files) { if ($file['Noise']) { $file['Name'] } })
    $noiseLines += 'active windows: ' + (Format-Count $counts.NoiseWindows)
    Add-RunLogField -Run $Run -Label 'Accounts noise' -Value ($noiseLines -join "`n")
}
