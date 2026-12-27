# SPDX-License-Identifier: 0BSD
# Copyright (C) 2026 by outis
#
# Functions of noctuary, read by noctuary.ps1; not a script to run.

# Stage 2: 2-logon-sessions/sessions
function Get-LogonSession {
    # The logon sessions (ADR 0011), by StartTicks: a List[object] of
    # New-LogonSession's form. src\LogonSessionFinder.cs makes them, and says
    # what one is; which end is a logon's own is Find-PairedRecord's. -LogonRows:
    # a 4624's Id to the row of its logon.
    param($Records, $Occurrences, $LogonRows, $IdentifierValues, [hashtable]$HostClock,
        [System.Threading.CancellationToken]$Stop = [System.Threading.CancellationToken]::None)
    $finder = $CompiledHelperTypes['LogonSessionFinder']::new($IdentifierValues)
    $finder.Read($Records, $Occurrences, $Stop)
    if ($finder.Logons.Count -gt 0) {
        $rule = @{
            Name = 'logon session and its end'
            LeftKind = 'Security 4624'; LeftField = 'TargetLogonId'; LeftTime = 'TimeCreated'
            RightKind = 'Security 4634'; RightField = 'TargetLogonId'; RightTime = 'TimeCreated'
            Basis = 'identifier'; Identifier = 'logon ID'; Compare = 'number'; Order = 'left first'; Choice = 'nearest'
            BeforeLeftField = ''; NotAcross = ''; WindowSeconds = -1; SameBoot = $true
        }
        $paired = Find-PairedRecord -Seeds $finder.Logons -Candidates $finder.Ends -Rule $rule -SeedSide 'left' `
            -IdentifierValues $IdentifierValues -HostClock $HostClock
        $finder.GiveEnds($paired['Partners'], $paired['Undetermined'], $Stop)
    }
    return ,$finder.Finish($LogonRows, $Stop)
}

function Get-LogonTypeOfLogoff {
    # The logon type of the logon of each 4634 that gives another one: a
    # Dictionary by the 4634's Id. Pure.
    param($Sessions)
    $typeOf = [System.Collections.Generic.Dictionary[int, string]]::new()
    foreach ($session in $Sessions) { foreach ($id in $session['LogoffsOfOtherType']) { $typeOf[$id] = $session['LogonType'] } }
    return ,$typeOf
}

function Invoke-LogonSession {
    # Keeps the logon sessions in $Run.LogonSessions. A logon outside the date
    # window has no row in the timeline: one is made of it and its hosts named,
    # for its session alone, so it is never written or counted. The sessions
    # whose end cannot be told are counted in $Run.NotSettled and in run.log.
    param([hashtable]$Run)
    if ($null -eq $Run['RecordsByKind'] -or $null -eq $Run['SpanOccurrences']) { return }
    $stop = [System.Threading.CancellationToken]::None
    if ($null -ne $Run.Progress.Stop) { $stop = $Run.Progress.Stop.Token }
    $counts = $Run.Progress.Counts
    if ($null -eq $counts) { $counts = [long[]]@(0, 0) }
    $finderType = $CompiledHelperTypes['LogonSessionFinder']
    $outside = $finderType::LogonsOutside($Run['SpanOccurrences'], $stop)
    $made = @()
    if ($outside.Count -gt 0) {
        $made = (ConvertTo-ActionRow -Occurrences $outside -ActionKinds (Group-TableRow -Rows $ActionKinds -Field 'Name') `
                -BroaderActions (Group-TableRow -Rows $BroaderActions -Field 'Narrower') `
                -PairsLeftApart ([System.Collections.Generic.List[object]]::new()))['Rows']
        $hostNaming = $CompiledHelperTypes['HostNaming']::new((Group-TableRow -Rows $FieldRoles -Field 'RecordKind'),
            (Group-TableRow -Rows $SpecialValues -Field 'RecordKind'), $Run['HostFacts'])
        $finderType::NameHosts($made, $hostNaming, $stop)
    }
    $logonRows = $finderType::RowsOfLogons($Run['Rows'], $made, $counts, $stop)
    $Run.LogonSessions = Get-LogonSession -Records $Run['RecordsByKind'] -Occurrences $Run['SpanOccurrences'] -LogonRows $logonRows `
        -IdentifierValues (Group-TableRow -Rows $IdentifierValues -Field 'Identifier') -HostClock $Run['HostClock'] -Stop $stop
    $notToldCount = 0
    foreach ($session in $Run.LogonSessions) { if ($session['EndNotTold']) { $notToldCount++ } }
    $Run.NotSettled['ends of logon sessions'] = $notToldCount
    if ($notToldCount -gt 0) { Write-RunLogField 'Logon ends' ('not settled: {0}' -f $notToldCount) }
}

# Stage 2: 2-logon-sessions/accounts

function Invoke-RowAccount {
    # The step 'attributing to the accounts the records name': writes each row's
    # Accounts, AttributionBasis, AttributionNote and their caveats
    # (src\RowAttribution.cs), and keeps the accounts' names in $Run.NameOfSid.
    param([hashtable]$Run)
    $stop = [System.Threading.CancellationToken]::None
    if ($null -ne $Run.Progress.Stop) { $stop = $Run.Progress.Stop.Token }
    $counts = $Run.Progress.Counts
    if ($null -eq $counts) { $counts = [long[]]@(0, 0) }
    $creatorShown = Test-HeldOnRelease -Releases $CreatorSubjectReleases -Release $Run.HostFacts['Release'] -ReadableReleases $ReadableReleases
    $nameOfSid = Get-NameOfSid -Sessions $Run.LogonSessions -WindowsOwnSids $WindowsOwnSids -RecordsByKind $Run.RecordsByKind
    $Run.NameOfSid = $nameOfSid
    $tables = @{
        AttributionFields = (Group-TableRow -Rows $AttributionFields -Field 'Action'); NotDeterminedActions = (Group-TableRow -Rows $NotDeterminedActions -Field 'Action')
        BroaderActions = (Group-TableRow -Rows $BroaderActions -Field 'Narrower'); FieldRoles = (Group-TableRow -Rows $FieldRoles -Field 'RecordKind')
        SpecialValues = (Group-TableRow -Rows $SpecialValues -Field 'RecordKind'); IdentifierValues = (Group-TableRow -Rows $IdentifierValues -Field 'Identifier')
    }
    $rowAttribution = $CompiledHelperTypes['RowAttribution']::new($tables, $nameOfSid, $TaskChangeVia, $creatorShown)
    $rowAttribution.AttributeAll($Run.Rows, $counts, $stop)
}

function Get-NameOfSid {
    # The name of each account by its SID: the fixed one of -WindowsOwnSids,
    # since a session of SYSTEM's can name the computer's account; else the
    # first of the run's logon sessions to name it; else that of a record of
    # the account's own creation, change, deletion or group listing: one
    # created and never logged on has no other. Pure.
    param($Sessions, $WindowsOwnSids, $RecordsByKind = $null)
    $nameOfSid = [System.Collections.Generic.Dictionary[string, string]]::new([StringComparer]::OrdinalIgnoreCase)
    foreach ($own in $WindowsOwnSids) { if ($own['Name'] -cne '') { $nameOfSid[$own['Sid']] = $own['Name'] } }
    foreach ($session in $Sessions) {
        if ($session['Sid'].Length -eq 0 -or $session['Account'].Length -eq 0 -or $nameOfSid.ContainsKey($session['Sid'])) { continue }
        $nameOfSid[$session['Sid']] = $session['Account']
    }
    if ($null -eq $RecordsByKind) { return $nameOfSid }
    foreach ($kind in 'Security 4720', 'Security 4741', 'Security 4738', 'Security 4742', 'Security 4722', 'Security 4724', 'Security 4725', 'Security 4726', 'Security 4743', 'Security 4798') {
        if (-not $RecordsByKind.ContainsKey($kind)) { continue }
        foreach ($record in $RecordsByKind[$kind]) {
            $fields = $record['Fields']
            $sid = $fields['TargetSid']
            # A value the event repeats (a string[]) names no one account.
            if ($sid -isnot [string] -or $sid -cnotlike 'S-1-*' -or $nameOfSid.ContainsKey($sid)) { continue }
            $name = $fields['TargetUserName']
            if ($name -isnot [string] -or $name.Length -eq 0 -or [string]::Equals($name, '-', [StringComparison]::Ordinal)) { continue }
            $domain = $fields['TargetDomainName']
            if ($domain -is [string] -and $domain.Length -gt 0 -and -not [string]::Equals($domain, '-', [StringComparison]::Ordinal)) { $name = $domain + '\' + $name }
            $nameOfSid[$sid] = $name
        }
    }
    return $nameOfSid
}

function Get-ActionAndBroader {
    # A kind of action and every broader one, the nearest first: a
    # List[object] of strings (src\DetailTables.cs). Pure.
    param([string]$Action, $BroaderActions)
    return ,$CompiledHelperTypes['DetailTables']::ActionAndBroader($Action, $BroaderActions)
}
