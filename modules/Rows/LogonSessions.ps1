# SPDX-License-Identifier: 0BSD
# Copyright (C) 2026 by outis
#
# Functions of noctuary, read by noctuary.ps1; not a script to run.

# Stage 2: 2-logon-sessions/sessions

# The releases on which a 4688 whose Target is set is shown to name, as its
# Subject, whoever started the process, where the Subject is in its creator's
# session (the knowledge base, inferred: shown on Windows 10 20H2,
# Windows 11 25H2 and Windows Server 2019, carried to the others here; not
# known on an earlier release).
$CreatorSubjectReleases = @(
    'Windows 10 20H2', 'Windows 10 21H1', 'Windows 10 21H2', 'Windows 10 22H2', 'Windows 11 21H2', 'Windows 11 22H2'
    'Windows 11 23H2', 'Windows 11 24H2', 'Windows 11 25H2', 'Windows 11 26H1', 'Windows 11 26H2'
    'Windows Server 2019', 'Windows Server 2022', 'Windows Server 2025'
)

# A row whose records name nobody as acting, and every account they do name is
# one of Windows' own, is put down to nobody either (ADR 0011). The accounts are
# those of $FieldRoles, in any part, bar $ServiceAccountFields: the service a
# ticket is for and the account an installed service is to run as are neither
# who acted nor whose the action was. With them the accounts below, whose part
# in the action is not held: Field, in the Form of $FieldRoles, of RecordKinds.
$ServiceAccountFields = @('ServiceAccount', 'ServiceName', 'ServiceSid')
# The kinds whose record's header is read by $AttributionFields alone: one of
# Windows' own there puts no row down to nobody.
$UncountedHeaderKinds = @('WinRM 6', 'WinRM 142', 'WinRM 161')
$GivenAccounts = @(
    @{ Field = 'Header/UserId'; Form = 'SID'; RecordKinds = @('Kernel-General 1'); DecidedBy = 'ADR 0011' }
    @{ Field = 'Operation_TemporaryEssStarted/User'; Form = 'qualified name'; RecordKinds = @('WMI-Activity 5860'); DecidedBy = 'ADR 0011' }
    @{ Field = 'Sid'; Form = 'SID'; RecordKinds = @('SRUM application timeline row'); DecidedBy = 'ADR 0011' }
    @{ Field = 'User'; Form = 'qualified name'; DecidedBy = 'ADR 0011'; RecordKinds = @(
        'Defender 1000', 'Defender 1001', 'Defender 1002', 'Defender 1005', 'Defender 1006', 'Defender 1007', 'Defender 1008', 'Defender 1010'
        'Defender 1013', 'Defender 2003', 'Sysmon 3', 'Sysmon 5'
    ) }
    @{ Field = 'UserContext'; Form = 'qualified name'; RecordKinds = @('TaskScheduler 106'); DecidedBy = 'ADR 0011' }
    @{ Field = 'UserName'; Form = 'qualified name'; RecordKinds = @('TaskScheduler 140'); DecidedBy = 'ADR 0011' }
)

# Defender's settings, among the values a 5007 says were changed: such a change
# is an act, left to who was active then; that of any other value, which Defender
# may have written by itself, is put down to nobody (ADR 0011). Name: the value's,
# whole, in any case, or, where Test is 'below', that of a key above it.
$DefenderSettings = @(
    @{ Test = 'below'; Name = 'Exclusions'; Grade = 'opinion'; RestsOn = 'knowledge base' }
    @{ Test = 'equals'; Name = 'DisableAntiSpyware'; Grade = 'opinion'; RestsOn = 'knowledge base' }
    @{ Test = 'equals'; Name = 'DisableRemovableDriveScanning'; Grade = 'opinion'; RestsOn = 'knowledge base' }
    @{ Test = 'equals'; Name = 'DisableScanningMappedNetworkDrivesForFullScan'; Grade = 'opinion'; RestsOn = 'knowledge base' }
    @{ Test = 'equals'; Name = 'DisableBlockAtFirstSeen'; Grade = 'opinion'; RestsOn = 'knowledge base' }
    @{ Test = 'equals'; Name = 'DisableAutoExclusions'; Grade = 'opinion'; RestsOn = 'knowledge base' }
    @{ Test = 'equals'; Name = 'SpyNetReporting'; Grade = 'opinion'; RestsOn = 'knowledge base' }
    @{ Test = 'equals'; Name = 'SubmitSamplesConsent'; Grade = 'opinion'; RestsOn = 'knowledge base' }
    @{ Test = 'equals'; Name = 'PUAProtection'; Grade = 'opinion'; RestsOn = 'knowledge base' }
    @{ Test = 'equals'; Name = 'DisableRealtimeMonitoring'; Grade = 'inferred'; RestsOn = 'knowledge base' }
    @{ Test = 'equals'; Name = 'TamperProtection'; Grade = 'inferred'; RestsOn = 'knowledge base' }
)

function Get-LogonSession {
    # The logon sessions (ADR 0011), by StartTicks: a List[object] of
    # src\LogonSession.cs. src\LogonSessionFinder.cs makes them, and says
    # what one is; which end is a logon's own is Find-PairedRecord's. -LogonRows:
    # a 4624's Id to the row of its logon. -AccountDomains: $Run's.
    param($Records, $Occurrences, $LogonRows, $IdentifierValues, [hashtable]$HostClock, $AccountDomains = $null,
        [System.Threading.CancellationToken]$Stop = [System.Threading.CancellationToken]::None)
    $finder = $CompiledHelperTypes['LogonSessionFinder']::new($IdentifierValues, $AccountDomains)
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

function Set-AccountDomain {
    # Keeps in $Run.AccountDomains the domains whose DNS name and short name the
    # host's own registry or the records tie (src\AccountDomains.cs), $null for
    # none, and names them in run.log.
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '',
        Justification = 'Writes to $Run, in memory, and to run.log.')]
    param([hashtable]$Run, [System.Threading.CancellationToken]$Stop = [System.Threading.CancellationToken]::None)
    $facts = $Run['HostFacts']
    $hostDomain = $null
    $hostName = ''
    if ($null -ne $facts) { $hostDomain = $facts['Domain']; $hostName = [string]$facts['Name'] }
    $domains = $CompiledHelperTypes['AccountDomains']::new($hostDomain, $hostName, $Run['RecordsByKind'], (Group-TableRow -Rows $FieldRoles -Field 'RecordKind'), $Stop)
    $Run.AccountDomains = $null
    if ($domains.Tied.Count -eq 0) { return }
    $Run.AccountDomains = $domains
    Write-RunLogField 'Domain names' ($domains.Tied -join "`n")
}

function Invoke-LogonSession {
    # Keeps the logon sessions in $Run.LogonSessions. The hosts of a logon's
    # row that the date window took out are named here, for its session alone:
    # it is never written or counted. The sessions whose end cannot be told are
    # counted in $Run.NotSettled and in run.log.
    param([hashtable]$Run)
    if ($null -eq $Run['RecordsByKind'] -or $null -eq $Run['SpanOccurrences']) { return }
    $stop = [System.Threading.CancellationToken]::None
    if ($null -ne $Run.Progress.Stop) { $stop = $Run.Progress.Stop.Token }
    $counts = $Run.Progress.Counts
    if ($null -eq $counts) { $counts = [long[]]@(0, 0) }
    Set-AccountDomain -Run $Run -Stop $stop
    $finderType = $CompiledHelperTypes['LogonSessionFinder']
    $outside = $finderType::LogonRowsOf($Run['RowsOutside'], $stop)
    if ($outside.Count -gt 0) {
        $hostNaming = $CompiledHelperTypes['HostNaming']::new((Group-TableRow -Rows $FieldRoles -Field 'RecordKind'),
            (Group-TableRow -Rows $SpecialValues -Field 'RecordKind'), $Run['HostFacts'])
        $finderType::NameHosts($outside, $hostNaming, $stop)
    }
    $logonRows = $finderType::RowsOfLogons($Run['Rows'], $outside, $counts, $stop)
    $Run.LogonSessions = Get-LogonSession -Records $Run['RecordsByKind'] -Occurrences $Run['SpanOccurrences'] -LogonRows $logonRows `
        -IdentifierValues (Group-TableRow -Rows $IdentifierValues -Field 'Identifier') -HostClock $Run['HostClock'] -AccountDomains $Run['AccountDomains'] -Stop $stop
    $notToldCount = 0
    foreach ($session in $Run.LogonSessions) { if ($session['EndNotTold']) { $notToldCount++ } }
    $Run.NotSettled['ends of logon sessions'] = $notToldCount
    if ($notToldCount -gt 0) { Write-RunLogField 'Logon ends' ('not settled: {0}' -f $notToldCount) }
}

# Stage 2: 2-logon-sessions/accounts

function Get-CountedAccountField {
    # The fields whose accounts, where every one is Windows' own, put a row that
    # names nobody as acting down to nobody: rows in $FieldRoles' form, those of
    # an account there bar -ServiceAccountFields and the header's of
    # $UncountedHeaderKinds, and those of -GivenAccounts, of Side 'given'. Pure.
    param([object[]]$FieldRoles, [object[]]$GivenAccounts, [string[]]$ServiceAccountFields)
    foreach ($role in $FieldRoles) {
        if ($role['Party'] -cne 'account' -or $ServiceAccountFields -ccontains $role['Field']) { continue }
        if ($role['Field'] -ceq 'Header/UserId' -and $UncountedHeaderKinds -ccontains $role['RecordKind']) { continue }
        $role
    }
    foreach ($given in $GivenAccounts) {
        foreach ($kind in $given['RecordKinds']) { @{ RecordKind = $kind; Field = $given['Field']; Party = 'account'; Form = $given['Form']; Side = 'given' } }
    }
}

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
    $nameOfSid = Get-NameOfSid -Sessions $Run.LogonSessions -WindowsOwnSids $WindowsOwnSids -RecordsByKind $Run.RecordsByKind -AccountDomains $Run.AccountDomains
    $Run.NameOfSid = $nameOfSid
    $tables = @{
        AttributionFields = (Group-TableRow -Rows $AttributionFields -Field 'Action'); NotDeterminedActions = (Group-TableRow -Rows $NotDeterminedActions -Field 'Action')
        BroaderActions = (Group-TableRow -Rows $BroaderActions -Field 'Narrower'); FieldRoles = (Group-TableRow -Rows $FieldRoles -Field 'RecordKind')
        SpecialValues = (Group-TableRow -Rows $SpecialValues -Field 'RecordKind'); IdentifierValues = (Group-TableRow -Rows $IdentifierValues -Field 'Identifier')
        CountedAccounts = (Group-TableRow -Rows (Get-CountedAccountField -FieldRoles $FieldRoles -GivenAccounts $GivenAccounts -ServiceAccountFields $ServiceAccountFields) -Field 'RecordKind')
        CarriedOutActions = (Group-TableRow -Rows $CarriedOutActions -Field 'Action'); WindowsOwnSids = $WindowsOwnSids; DefenderSettings = $DefenderSettings; AccountDomains = $Run.AccountDomains
        AutostartVia = $AutostartVia
    }
    $rowAttribution = $CompiledHelperTypes['RowAttribution']::new($tables, $nameOfSid, $TaskChangeVia, $creatorShown, [string]$Run.HostFacts['Name'])
    $rowAttribution.AttributeAll($Run.Rows, $counts, $stop)
    Set-UseNotDetermined -Run $Run
    Set-ServiceStartNotDetermined -Run $Run
}

function Get-NameOfSid {
    # The name of each account by its SID, at a time (src\AccountNames.cs): the
    # fixed one of -WindowsOwnSids, since a session of SYSTEM's can name the
    # computer's account; else that of the run's logon sessions; else that of
    # a record of the account's own creation, change, deletion or group
    # listing: one created and never logged on has no other. -Sessions:
    # $Run.LogonSessions; -AccountDomains: $Run's.
    param($Sessions, $WindowsOwnSids, $RecordsByKind = $null, $AccountDomains = $null)
    $nameOfSid = $CompiledHelperTypes['AccountNames']::new($Sessions)
    foreach ($own in $WindowsOwnSids) { if ($own['Name'] -cne '') { $nameOfSid.SetAtAnyTime($own['Sid'], $own['Name']) } }
    if ($null -eq $RecordsByKind) { return $nameOfSid }
    foreach ($kind in 'Security 4720', 'Security 4741', 'Security 4738', 'Security 4742', 'Security 4722', 'Security 4724', 'Security 4725', 'Security 4726', 'Security 4743', 'Security 4798') {
        if (-not $RecordsByKind.ContainsKey($kind)) { continue }
        foreach ($record in $RecordsByKind[$kind]) {
            $fields = $record['Fields']
            $sid = $fields['TargetSid']
            # A value the event repeats (a string[]) names no one account.
            if ($sid -isnot [string] -or $sid -cnotlike 'S-1-*') { continue }
            $name = $fields['TargetUserName']
            if ($name -isnot [string] -or $name.Length -eq 0 -or [string]::Equals($name, '-', [StringComparison]::Ordinal)) { continue }
            $domain = $fields['TargetDomainName']
            if ($domain -is [string] -and $domain.Length -gt 0 -and -not [string]::Equals($domain, '-', [StringComparison]::Ordinal)) {
                $oneForm = $null
                if ($null -ne $AccountDomains) { $oneForm = $AccountDomains.NameOf($record, $name, $domain, $sid) }
                if ($null -ne $oneForm) { $name = $oneForm } else { $name = $domain + '\' + $name }
            }
            $nameOfSid.AddAtAnyTime($sid, $name)
        }
    }
    return $nameOfSid
}

function Get-LoneSidField {
    # The fields that give an account by its SID with no field for its name
    # beside it: the one acted on, as a group's record gives its member, and of
    # a record that is no event's (-OtherRecordKinds), or of an autostart entry's
    # start, the one a program ran as and the one who acted.
    # A HashSet of "<kind of record>`n<field>". Pure.
    param($FieldRoles, $OtherRecordKinds = @())
    $lone = [System.Collections.Generic.HashSet[string]]::new()
    $named = [System.Collections.Generic.HashSet[string]]::new()
    $notEvents = [string[]]@(foreach ($kind in $OtherRecordKinds) { $kind['Name'] }; $AutostartStartKinds)
    foreach ($role in $FieldRoles) {
        if ($role['Party'] -cne 'account') { continue }
        if ($role['Side'] -cne 'acted-on' -and -not ($role['Side'] -cin @('runs-as', 'acting') -and $notEvents -ccontains $role['RecordKind'])) { continue }
        if ($role['Form'] -ceq 'SID') { $null = $lone.Add($role['RecordKind'] + "`n" + $role['Field']) }
        elseif ($role['Form'] -cin @('name', 'qualified name')) { $null = $named.Add($role['RecordKind']) }
    }
    $null = $lone.RemoveWhere({ param($field) $named.Contains(($field -csplit "`n")[0]) })
    return ,$lone
}

function Get-QualifiedNameField {
    # The fields that give an account's name with its domain, a user principal
    # name left out: its part before the @ can be another than the account's
    # name. A HashSet of "<kind of record>`n<field>". Pure.
    param($FieldRoles)
    $fields = [System.Collections.Generic.HashSet[string]]::new()
    foreach ($role in $FieldRoles) {
        if ($role['Party'] -ceq 'account' -and $role['Form'] -ceq 'qualified name' -and $role['Field'] -cne 'UserPrincipalName') { $null = $fields.Add($role['RecordKind'] + "`n" + $role['Field']) }
    }
    return ,$fields
}

function Get-ActionAndBroader {
    # A kind of action and every broader one, the nearest first: a
    # List[object] of strings (src\DetailTables.cs). Pure.
    param([string]$Action, $BroaderActions)
    return ,$CompiledHelperTypes['DetailTables']::ActionAndBroader($Action, $BroaderActions)
}

function Get-ActionAndNarrower {
    # A kind of action and every narrower one: a HashSet[string]. Pure.
    param([string]$Action, [object[]]$BroaderActions)
    $actions = [System.Collections.Generic.HashSet[string]]::new()
    $null = $actions.Add($Action)
    $broaderOf = Group-TableRow -Rows $BroaderActions -Field 'Narrower'
    foreach ($narrower in $broaderOf.Keys) {
        if ((Get-ActionAndBroader -Action $narrower -BroaderActions $broaderOf).Contains($Action)) { $null = $actions.Add($narrower) }
    }
    return ,$actions
}
