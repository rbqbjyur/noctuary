# SPDX-License-Identifier: 0BSD
# Copyright (C) 2026 by outis
#
# Functions of noctuary, read by noctuary.ps1; not a script to run.

# Stage 2: 2-logon-sessions/sessions
function Get-LogonSessionKey {
    # What the records of one logon session share: '<boot span>|<logon ID>'.
    # Where no boot span is established a logon ID ties nothing, so the
    # record's Id goes on it and no other record has the same key. Pure.
    param([hashtable]$Record, [string]$ComparedId)
    $key = [string]$Record['BootSpan'] + '|' + $ComparedId
    if ($Record['BootSpan'] -lt 0) { $key += '|' + [string]$Record['Id'] }
    return $key
}

function Get-LogonSession {
    # The logon sessions (ADR 0011), by StartTicks: one for each logon ID of a
    # 4624 in one boot span, so a linked pair is two, each the other's Twin;
    # and one, with no known start, for a logon ID that only an end or a change
    # of state names. A record in no established boot span is one of its own,
    # with no Twin, and with no End unless it is itself an end. Pure.
    param($Records, $Occurrences, $LogonRows, $IdentifierValues, [hashtable]$HostClock)
    # The records that name a logon session, the logon first: the field of its
    # logon ID, of its account's name, domain and SID ('' for none), and
    # whether it ends one.
    $namings = @(
        @{ Kind = 'Security 4624'; Id = 'TargetLogonId'; Name = 'TargetUserName'; Domain = 'TargetDomainName'; Sid = 'TargetUserSid'; Ends = $false }
        @{ Kind = 'Security 4647'; Id = 'TargetLogonId'; Name = 'TargetUserName'; Domain = 'TargetDomainName'; Sid = 'TargetUserSid'; Ends = $true }
        @{ Kind = 'Security 4634'; Id = 'TargetLogonId'; Name = 'TargetUserName'; Domain = 'TargetDomainName'; Sid = 'TargetUserSid'; Ends = $true }
        @{ Kind = 'Security 4800'; Id = 'TargetLogonId'; Name = 'TargetUserName'; Domain = 'TargetDomainName'; Sid = 'TargetUserSid'; Ends = $false }
        @{ Kind = 'Security 4801'; Id = 'TargetLogonId'; Name = 'TargetUserName'; Domain = 'TargetDomainName'; Sid = 'TargetUserSid'; Ends = $false }
        @{ Kind = 'Security 4778'; Id = 'LogonID'; Name = 'AccountName'; Domain = 'AccountDomain'; Sid = ''; Ends = $false }
        @{ Kind = 'Security 4779'; Id = 'LogonID'; Name = 'AccountName'; Domain = 'AccountDomain'; Sid = ''; Ends = $false }
    )
    # A logon ID that names no one logon session: none (0x0), or one that comes
    # back at each boot (0x3e4, 0x3e5, 0x3e7; inferred).
    $noSession = [System.Collections.Generic.HashSet[string]]::new()
    if ($IdentifierValues.ContainsKey('logon ID')) {
        foreach ($row in $IdentifierValues['logon ID']) {
            $null = $noSession.Add((ConvertTo-ComparedValue -Value $row['Value'] -Compare 'number'))
        }
    }
    # A logon tied to an unlock, a reconnect or a switch back has a logon ID of
    # its own that opens no logon session, whatever record names it later
    # (inferred: each seen to end within a second).
    $barred = [System.Collections.Generic.HashSet[string]]::new()
    foreach ($action in 'session unlocked', 'remote desktop session reconnected', 'console session switched back to') {
        if (-not $Occurrences.ContainsKey($action)) { continue }
        foreach ($occurrence in $Occurrences[$action]) {
            foreach ($record in $occurrence['Records']) {
                if ($record['Kinds'] -cnotcontains 'Security 4624' -or -not $record['Fields'].ContainsKey('TargetLogonId')) { continue }
                $id = ConvertTo-ComparedValue -Value $record['Fields']['TargetLogonId'] -Compare 'number'
                $null = $barred.Add((Get-LogonSessionKey -Record $record -ComparedId $id))
            }
        }
    }
    # A record's key (Get-LogonSessionKey) to its session.
    $byKey = [System.Collections.Generic.Dictionary[string, object]]::new()
    # The same key of a logon's session to that of the one its 4624 links to.
    $linkedKeys = [System.Collections.Generic.Dictionary[string, string]]::new()
    $logons = [System.Collections.Generic.List[object]]::new()
    $noStart = [System.Collections.Generic.List[object]]::new()
    $ends = [System.Collections.Generic.List[object]]::new()
    foreach ($naming in $namings) {
        $isLogon = $naming['Kind'] -ceq 'Security 4624'
        if (-not $Records.ContainsKey($naming['Kind'])) { continue }
        foreach ($record in $Records[$naming['Kind']]) {
            $fields = $record['Fields']
            if (-not $fields.ContainsKey($naming['Id'])) { continue }
            $id = ConvertTo-ComparedValue -Value $fields[$naming['Id']] -Compare 'number'
            if ($null -eq $id -or $noSession.Contains($id)) { continue }
            if ($naming['Ends']) { $ends.Add($record) }
            $key = Get-LogonSessionKey -Record $record -ComparedId $id
            if ($barred.Contains($key)) { continue }
            $session = $null
            $new = -not $byKey.ContainsKey($key)
            if ($new) {
                $session = New-LogonSession -LogonId $fields[$naming['Id']] -BootSpan $record['BootSpan']
                $byKey[$key] = $session
                if ($isLogon) {
                    $session['Logon'] = $record
                    if ($fields.ContainsKey('LogonType') -and $fields['LogonType'] -is [string]) { $session['LogonType'] = $fields['LogonType'] }
                    $logons.Add($session)
                    if ($record['BootSpan'] -ge 0 -and $fields.ContainsKey('TargetLinkedLogonId')) {
                        $linked = ConvertTo-ComparedValue -Value $fields['TargetLinkedLogonId'] -Compare 'number'
                        $linkedKeys[$key] = Get-LogonSessionKey -Record $record -ComparedId $linked
                    }
                } else {
                    $noStart.Add($session)
                }
            } else {
                $session = $byKey[$key]
                # A second 4624 of one logon ID in one span is the same logon.
                # A record before the logon is not its session's.
                if ($null -ne $session['Logon'] -and $record['OrderTicks'] -lt $session['Logon']['OrderTicks']) { continue }
            }
            # Windows can write another logon type at the logoff than at the logon.
            if ($naming['Kind'] -ceq 'Security 4634' -and $null -ne $session['Logon'] -and $session['LogonType'].Length -gt 0 -and
                $fields['LogonType'] -is [string] -and $fields['LogonType'].Length -gt 0 -and
                -not [string]::Equals($fields['LogonType'], $session['LogonType'], [StringComparison]::Ordinal) -and
                $fields[$naming['Sid']] -is [string] -and $fields[$naming['Sid']].Length -gt 0 -and
                [string]::Equals($fields[$naming['Sid']], $session['Logon']['Fields'][$naming['Sid']], [StringComparison]::Ordinal)) {
                $session['LogoffsOfOtherType'].Add($record['Id'])
            }
            # With no known start, its end is the first that names it; a
            # logon's own is paired below.
            if ($naming['Ends'] -and $null -eq $session['Logon'] -and ($null -eq $session['End'] -or $record['OrderTicks'] -lt $session['End']['OrderTicks'])) {
                $session['End'] = $record
            }
            # With no logon record, the logon type is its 4634's: no other
            # record that names a logon session gives one.
            if ($null -eq $session['Logon'] -and $session['LogonType'].Length -eq 0 -and $fields.ContainsKey('LogonType') -and $fields['LogonType'] -is [string]) {
                $session['LogonType'] = $fields['LogonType']
            }
            # The SID, alone: of the first of its records read that gives one.
            if ($session['Sid'].Length -eq 0 -and $naming['Sid'] -cne '' -and $fields.ContainsKey($naming['Sid']) -and $fields[$naming['Sid']] -is [string]) {
                $session['Sid'] = $fields[$naming['Sid']]
            }
            # The account: of the first of its records read that names one. '-'
            # is taken for no name and no domain in every one of these fields,
            # though what it means is held for some of them only; the value
            # itself stays in Details. A name or a domain the event repeats (a
            # string[]) names no account.
            if ($session['Account'].Length -gt 0 -or -not $fields.ContainsKey($naming['Name'])) { continue }
            $name = $fields[$naming['Name']]
            $domain = ''
            if ($fields.ContainsKey($naming['Domain'])) { $domain = $fields[$naming['Domain']] }
            if ($name -isnot [string] -or $domain -isnot [string] -or $name.Length -eq 0 -or [string]::Equals($name, '-', [StringComparison]::Ordinal)) { continue }
            if ($domain.Length -gt 0 -and -not [string]::Equals($domain, '-', [StringComparison]::Ordinal)) { $name = $domain + '\' + $name }
            $session['Account'] = $name
        }
    }
    # A linked pair: each 4624's linked logon ID is the other's logon ID, in one
    # boot (inferred).
    foreach ($key in $linkedKeys.Keys) {
        $other = $linkedKeys[$key]
        if ($linkedKeys.ContainsKey($other) -and $linkedKeys[$other] -ceq $key) { $byKey[$key]['Twin'] = $byKey[$other] }
    }
    # A logon's end: the nearest following 4647 or 4634 of its logon ID in its
    # boot span (inferred for the 4647, reported for the 4634); not every
    # logon has one.
    if ($logons.Count -gt 0) {
        $seeds = [System.Collections.Generic.List[object]]::new()
        foreach ($session in $logons) { $seeds.Add($session['Logon']) }
        $rule = @{
            Name = 'logon session and its end'
            LeftKind = 'Security 4624'; LeftField = 'TargetLogonId'; LeftTime = 'TimeCreated'
            RightKind = 'Security 4634'; RightField = 'TargetLogonId'; RightTime = 'TimeCreated'
            Basis = 'identifier'; Identifier = 'logon ID'; Compare = 'number'; Order = 'left first'; Choice = 'nearest'
            BeforeLeftField = ''; NotAcross = ''; WindowSeconds = -1; SameBoot = $true
        }
        $paired = Find-PairedRecord -Seeds $seeds -Candidates $ends -Rule $rule -SeedSide 'left' `
            -IdentifierValues $IdentifierValues -HostClock $HostClock
        for ($i = 0; $i -lt $logons.Count; $i++) {
            if ($null -ne $paired['Partners'][$i]) { $logons[$i]['End'] = $paired['Partners'][$i][0] }
            else { $logons[$i]['EndNotTold'] = $paired['Undetermined'][$i] }
        }
        # A 4647 ends both sessions of a linked pair, a 4634 the one it names.
        foreach ($session in $logons) {
            $end = $session['End']
            $twin = $session['Twin']
            if ($null -eq $end -or $null -eq $twin -or $end['Kinds'] -cnotcontains 'Security 4647') { continue }
            if ($null -eq $twin['End'] -or $end['OrderTicks'] -lt $twin['End']['OrderTicks']) { $twin['End'] = $end }
        }
    }
    foreach ($session in $logons) {
        $session['StartTicks'] = $session['Logon']['OrderTicks']
        $session['StartKnown'] = ($session['StartTicks'] -ge 0)
        $id = $session['Logon']['Id']
        if (-not $LogonRows.ContainsKey($id)) { continue }
        $row = $LogonRows[$id]
        $session['LogonRow'] = $row
        if ($row['ExaminedSide'] -ceq 'destination') { $session['SourceHost'] = $row['OtherSide'] }
    }
    # Those with no known start sort first; the 4624s are in clock order.
    $sessions = [System.Collections.Generic.List[object]]::new()
    $sessions.AddRange($noStart)
    $sessions.AddRange($logons)
    foreach ($session in $sessions) {
        if ($null -eq $session['End']) { continue }
        $session['EndNotTold'] = $false
        $session['EndTicks'] = $session['End']['OrderTicks']
        $session['EndKnown'] = ($session['EndTicks'] -ge 0)
    }
    return ,$sessions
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
    $outside = [System.Collections.Generic.List[object]]::new()
    foreach ($occurrences in $Run['SpanOccurrences'].Values) {
        foreach ($occurrence in $occurrences) {
            for ($i = 0; $i -lt $occurrence['Records'].Count; $i++) {
                $record = $occurrence['Records'][$i]
                if ($record['Placement'] -ceq 'Outside' -and $record['Kinds'] -ccontains 'Security 4624' -and
                    $occurrence['Traces'][$i]['Part'] -ceq 'foundational') {
                    $outside.Add($occurrence)
                    break
                }
            }
        }
    }
    $made = @()
    if ($outside.Count -gt 0) {
        $made = (ConvertTo-ActionRow -Occurrences $outside -ActionKinds (Group-TableRow -Rows $ActionKinds -Field 'Name') `
                -BroaderActions (Group-TableRow -Rows $BroaderActions -Field 'Narrower') `
                -PairsLeftApart ([System.Collections.Generic.List[object]]::new()))['Rows']
        $rolesByKind = Group-TableRow -Rows $FieldRoles -Field 'RecordKind'
        $specialByKind = Group-TableRow -Rows $SpecialValues -Field 'RecordKind'
        foreach ($row in $made) {
            $named = Get-RowHost -Row $row -FieldRoles $rolesByKind -SpecialValues $specialByKind -HostFacts $Run['HostFacts']
            $row['ExaminedSide'] = $named['ExaminedSide']
            $row['OtherSide'] = $named['OtherSide']
        }
    }
    # A 4624's Id to the row of its logon: the one it shows an action in alone,
    # or that such a row folded into, not one it only adds to (an unlock).
    $logonRows = [System.Collections.Generic.Dictionary[int, object]]::new()
    foreach ($rows in $Run['Rows'], $made) {
        foreach ($row in $rows) {
            for ($i = 0; $i -lt $row['Records'].Count; $i++) {
                $record = $row['Records'][$i]
                if ($record['Kinds'] -ccontains 'Security 4624' -and $row['Traces'][$i]['Part'] -ceq 'foundational') {
                    $logonRows[$record['Id']] = $row
                }
            }
            foreach ($reference in $row['CrossReferences']) {
                $id = $reference['Record']['Id']
                if ($reference['TakenIn'] -and $reference['Record']['Kinds'] -ccontains 'Security 4624' -and -not $logonRows.ContainsKey($id)) { $logonRows[$id] = $row }
            }
        }
    }
    $Run.LogonSessions = Get-LogonSession -Records $Run['RecordsByKind'] -Occurrences $Run['SpanOccurrences'] `
        -LogonRows $logonRows -IdentifierValues (Group-TableRow -Rows $IdentifierValues -Field 'Identifier') `
        -HostClock $Run['HostClock']
    $notToldCount = 0
    foreach ($session in $Run.LogonSessions) { if ($session['EndNotTold']) { $notToldCount++ } }
    $Run.NotSettled['ends of logon sessions'] = $notToldCount
    if ($notToldCount -gt 0) { Write-RunLogField 'Logon ends' ('not settled: {0}' -f $notToldCount) }
}

# Stage 2: 2-logon-sessions/accounts

# Whose action a row is, by what the records say (ADR 0011, "Attribution").
# A row no record settles keeps its basis '', and is looked at again among
# the active windows (2-active-windows/attribution).

function Invoke-RowAccount {
    # The step 'attributing to the accounts the records name'.
    param([hashtable]$Run)
    $attributionFieldsByAction = Group-TableRow -Rows $AttributionFields -Field 'Action'
    $notDeterminedByAction = Group-TableRow -Rows $NotDeterminedActions -Field 'Action'
    $broaderActionsByNarrower = Group-TableRow -Rows $BroaderActions -Field 'Narrower'
    $fieldRolesByKind = Group-TableRow -Rows $FieldRoles -Field 'RecordKind'
    $specialValuesByKind = Group-TableRow -Rows $SpecialValues -Field 'RecordKind'
    $valuesByIdentifier = Group-TableRow -Rows $IdentifierValues -Field 'Identifier'
    $isRefusedLogon = [System.Collections.Generic.Dictionary[string, bool]]::new() # by kind of action, each asked once
    $creatorShown = Test-HeldOnRelease -Releases $CreatorSubjectReleases -Release $Run.HostFacts['Release'] -ReadableReleases $ReadableReleases
    $nameOfSid = Get-NameOfSid -Sessions $Run.LogonSessions -WindowsOwnSids $WindowsOwnSids -RecordsByKind $Run.RecordsByKind
    $Run.NameOfSid = $nameOfSid
    foreach ($row in $Run.Rows) {
        $first = $row['Actions'][0]
        if (-not $isRefusedLogon.ContainsKey($first)) {
            $isRefusedLogon[$first] = (Get-ActionAndBroader -Action $first -BroaderActions $broaderActionsByNarrower).Contains('logon refused')
        }
        if ($isRefusedLogon[$first]) {
            $account = Get-RefusedLogonAccount -Row $row -FieldRoles $fieldRolesByKind -SpecialValues $specialValuesByKind -IdentifierValues $valuesByIdentifier
        } else {
            $account = Get-RowAccount -Row $row -AttributionFields $attributionFieldsByAction -BroaderActions $broaderActionsByNarrower `
                -NotDeterminedActions $notDeterminedByAction -FieldRoles $fieldRolesByKind -SpecialValues $specialValuesByKind -CreatorShown $creatorShown
        }
        $row['Accounts'] = $account['Accounts']
        # A record that gives an account's SID alone: its name, once.
        $givesSid = $false
        foreach ($text in $account['Accounts']) { if ($nameOfSid.ContainsKey($text)) { $givesSid = $true; break } }
        if ($givesSid) {
            $given = [System.Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
            $row['Accounts'] = [string[]]@(foreach ($text in $account['Accounts']) {
                if ($nameOfSid.ContainsKey($text)) { $text = $nameOfSid[$text] }
                if ($given.Add($text)) { $text }
            })
        }
        $row['AttributionBasis'] = $account['Basis']
        $row['AttributionNote'] = $account['Note']
        foreach ($caveat in $account['Caveats']) { Add-RowCaveat -Row $row -Caveat $caveat }
    }
}

function Get-NameOfSid {
    # The name of each account by its SID: the first of the run's logon
    # sessions to name it, else the fixed one of -WindowsOwnSids, else that
    # of a record of the account's own creation, change, deletion or group
    # listing: one created and never logged on has no other. Pure.
    param($Sessions, $WindowsOwnSids, $RecordsByKind = $null)
    $nameOfSid = [System.Collections.Generic.Dictionary[string, string]]::new([StringComparer]::OrdinalIgnoreCase)
    foreach ($session in $Sessions) {
        if ($session['Sid'].Length -eq 0 -or $session['Account'].Length -eq 0 -or $nameOfSid.ContainsKey($session['Sid'])) { continue }
        $nameOfSid[$session['Sid']] = $session['Account']
    }
    foreach ($own in $WindowsOwnSids) {
        if ($own['Name'] -cne '' -and -not $nameOfSid.ContainsKey($own['Sid'])) { $nameOfSid[$own['Sid']] = $own['Name'] }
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

function Get-RowAccount {
    # The accounts a row's records put its action down to, for every kind of
    # action but a refused logon: @{ Accounts; Basis; Note; Caveats }, Basis
    # '' where they settle nothing. In order: the account the owner's decision
    # names for the kind of action (-AttributionFields); each account with the
    # acting role in a record that shows the action, or in a value that a
    # cross-reference or a record taken in brings, never in a record that only
    # adds to it (a lock beside the host's sleep, tied by time alone); none, and
    # a record that is no event's names who acted, the user in whose shell a
    # program's launch was asked for; none, and a record's data could not be
    # read; none, and the action came from another host. An account whose part in the action is not held names
    # nobody. A scheduled task's run is whose its creation or last change was
    # (Find-TaskChange), never an account of the run's own records; none,
    # where the input shows no such change or its order with the run cannot be
    # told, each with its own note. Where a record of the row is a launch that
    # nobody need have asked for (Unasked), only an event's record names who
    # acted. None too, where every kind of
    # action of the row is in -NotDeterminedActions, by the nearest broader
    # one's note, and no record names who acted. -CreatorShown: whether, on the
    # host's release, a 4688 whose Target is set is shown to name who started
    # the process ($CreatorSubjectReleases); where not, an account taken so has
    # a caveat that says it. Pure.
    param([hashtable]$Row, $AttributionFields, $BroaderActions, $NotDeterminedActions, $FieldRoles, $SpecialValues, [bool]$CreatorShown)
    $accounts = [System.Collections.Generic.List[object]]::new()
    $isTaskRun = $false
    $notDetermined = ''
    $isLeftOpen = $false # by one kind of action at least
    foreach ($rowAction in $Row['Actions']) {
        $note = ''
        $named = @($rowAction)
        if ($BroaderActions.ContainsKey($rowAction)) { $named = Get-ActionAndBroader -Action $rowAction -BroaderActions $BroaderActions }
        foreach ($action in $named) {
            if ($action -ceq 'scheduled task ran') { $isTaskRun = $true }
            if ($note -ceq '' -and $NotDeterminedActions.ContainsKey($action)) { $note = $NotDeterminedActions[$action][0]['Note'] }
            if (-not $AttributionFields.ContainsKey($action)) { continue }
            foreach ($decision in $AttributionFields[$action]) {
                foreach ($record in $Row['Records']) {
                    if ($record['Kinds'] -cnotcontains $decision['RecordKind']) { continue }
                    $account = Get-DecidedAccount -Record $record -Field $decision['Field'] -FieldRoles $FieldRoles -SpecialValues $SpecialValues
                    if ($null -ne $account) { $accounts.Add($account) }
                }
            }
            if ($accounts.Count -gt 0) { return New-AccountAnswer -Accounts $accounts -Basis 'definitive' }
        }
        if ($note -ceq '') { $isLeftOpen = $true } elseif ($notDetermined -ceq '') { $notDetermined = $note }
    }

    # What each record may name who acted by: all its fields, or what a
    # cross-reference brings. A process start's creator brings nothing.
    $caveats = [System.Collections.Generic.List[string]]::new()
    $creator = $null
    $isUnasked = $false
    foreach ($record in $Row['Records']) { if ($record['Unasked']) { $isUnasked = $true; break } }
    $sources = [System.Collections.Generic.List[object]]::new()
    for ($i = 0; $i -lt $Row['Records'].Count; $i++) {
        if (-not $isTaskRun -and $Row['Traces'][$i]['Part'] -ceq 'foundational') { $sources.Add(@{ Record = $Row['Records'][$i]; OnlyFields = $null; Via = '' }) }
    }
    $taskChangeShown = $false
    foreach ($reference in $Row['CrossReferences']) {
        if ($reference['Via'] -ceq $TaskChangeVia) { $taskChangeShown = $true } elseif ($isTaskRun) { continue }
        if ($reference['Via'] -ceq 'creator') { $creator = $reference['Record'] }
        if ($reference['Brings'].Count -gt 0) { $sources.Add(@{ Record = $reference['Record']; OnlyFields = $reference['Brings']; Via = $reference['Via'] }) }
    }
    foreach ($source in $sources) {
        $record = $source['Record']
        if ($isUnasked -and $record['EventId'] -lt 0) { continue }
        # The one who asked for a logon acted in asking for it, never in what
        # the row shows: a logon beside an unlock names the computer's own.
        if (Test-RecordNamesRequester -Record $record -AttributionFields $AttributionFields) { continue }
        $usedFrom = $source['Via']
        $usedRecord = $record
        if ($record['Kinds'] -ccontains 'Security 4688' -and (Get-LogonIdNumber -Record $record -Field 'TargetLogonId') -cne '0') {
            # The Subject of a 4688 whose Target is set, or left out.
            if ($null -eq $creator -or -not (Test-SubjectInCreatorSession -Record $record -Creator $creator)) { continue }
            $usedFrom = 'creator'
            $usedRecord = $creator
        }
        $account = Get-SideAccount -Record $record -Side 'acting' -OnlyFields $source['OnlyFields'] -FieldRoles $FieldRoles -SpecialValues $SpecialValues
        if ($null -eq $account) { continue }
        $accounts.Add($account)
        if ($usedFrom -cne '' -and $usedRecord['Placement'] -ceq 'Outside') { $caveats.Add('record: outside the date window, used for ' + $usedFrom) }
        if ($usedFrom -ceq 'creator' -and -not $CreatorShown) { $caveats.Add('account: named as the process''s creator, a reading not shown on this release') }
    }
    if ($accounts.Count -gt 0) { return New-AccountAnswer -Accounts $accounts -Basis 'definitive' -Caveats $caveats.ToArray() }

    foreach ($record in $Row['Records']) {
        if ($isTaskRun -or $isUnasked -or $record['EventId'] -ge 0) { continue }
        $account = Get-SideAccount -Record $record -Side 'acting' -FieldRoles $FieldRoles -SpecialValues $SpecialValues
        if ($null -ne $account) { $accounts.Add($account) }
    }
    if ($accounts.Count -gt 0) { return New-AccountAnswer -Accounts $accounts -Basis 'definitive' }

    if (Test-UnreadRecordData -Row $Row) {
        return New-AccountAnswer -Basis 'not determined' -Note 'the record''s data could not be read'
    }
    if ($isUnasked) { return New-AccountAnswer -Basis 'not determined' -Note 'whether a person''s act was behind it is not known' }
    if (-not $isLeftOpen) { return New-AccountAnswer -Basis 'not determined' -Note $notDetermined }
    if ($isTaskRun -and -not $taskChangeShown) {
        if ($Row['TaskChangeNotTold']) { return New-AccountAnswer -Basis 'not determined' -Note 'the order of the run and the task''s changes cannot be told' }
        return New-AccountAnswer -Basis 'not determined' -Note 'the input does not show when the task was created or last changed'
    }
    if ($Row['ExaminedSide'] -ceq 'destination') {
        return New-AccountAnswer -Basis 'not determined' -Note 'the action came from another host; its records do not say who acted'
    }
    return New-AccountAnswer -Basis ''
}

function Get-RefusedLogonAccount {
    # The same answer for a refused logon: the account that asked for it,
    # where its 4625 shows that to be a person's; none, and a record's data
    # could not be read; none, and the examined host is the destination, the
    # source named or not. The account tried is never the answer. A requester
    # is a person's where its logon ID is a number that $IdentifierValues has
    # neither as none nor as recurring, which are the host's and the service
    # accounts'. A service account with a logon session of its own that
    # passes on another's attempt reads as a person's: no value tells it. Pure.
    param([hashtable]$Row, $FieldRoles, $SpecialValues, $IdentifierValues)
    $accounts = [System.Collections.Generic.List[object]]::new()
    foreach ($record in $Row['Records']) {
        if ($record['Kinds'] -cnotcontains 'Security 4625') { continue }
        $requesterId = Get-LogonIdNumber -Record $record -Field 'SubjectLogonId'
        $isPerson = $null -ne $requesterId
        foreach ($special in $IdentifierValues['logon ID']) {
            if (-not $isPerson) { break }
            $isPerson = (ConvertTo-ComparedValue -Value $special['Value'] -Compare 'number') -cne $requesterId
        }
        if (-not $isPerson) { continue }
        $account = Get-SideAccount -Record $record -Side 'acting' -FieldRoles $FieldRoles -SpecialValues $SpecialValues
        if ($null -ne $account) { $accounts.Add($account) }
    }
    if ($accounts.Count -gt 0) { return New-AccountAnswer -Accounts $accounts -Basis 'definitive' }
    if (Test-UnreadRecordData -Row $Row) {
        return New-AccountAnswer -Basis 'not determined' -Note 'the record''s data could not be read'
    }
    if ($Row['ExaminedSide'] -cne 'destination') { return New-AccountAnswer -Basis '' }
    if ([string]::Equals($Row['OtherSide'], '?', [StringComparison]::Ordinal)) {
        return New-AccountAnswer -Basis 'not determined' -Note 'its records do not say where it came from or who acted'
    }
    return New-AccountAnswer -Basis 'not determined' -Note 'the action came from another host; its records do not say who acted'
}

function New-AccountAnswer {
    # What Get-RowAccount and Get-RefusedLogonAccount return. -Accounts: a
    # List of @{ Name; Sid }, where one account can stand several times.
    # Pure.
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '',
        Justification = 'Makes a hashtable in memory; changes nothing outside it.')]
    param($Accounts = $null, [string]$Basis, [string]$Note = '', [string[]]$Caveats = @())
    $texts = $NoStrings
    if ($null -ne $Accounts -and $Accounts.Count -eq 1) {
        # The usual row's: Get-AccountText's answer for one account.
        $texts = [string[]]@($Accounts[0]['Name'])
        if ($texts[0].Length -eq 0) { $texts[0] = $Accounts[0]['Sid'] }
    } elseif ($null -ne $Accounts) { $texts = [string[]]@(Get-AccountText -Accounts $Accounts) }
    return @{ Accounts = $texts; Basis = $Basis; Note = $Note; Caveats = $Caveats }
}

function Get-AccountText {
    # Each account of a List of @{ Name; Sid } once, as Account gives it: its
    # name, else its SID. Two are one where they have one SID, or one name in
    # any case. Pure.
    param($Accounts)
    $nameOfSid = [System.Collections.Generic.Dictionary[string, string]]::new([StringComparer]::OrdinalIgnoreCase)
    foreach ($account in $Accounts) {
        if ($account['Name'].Length -eq 0 -or $account['Sid'].Length -eq 0 -or $nameOfSid.ContainsKey($account['Sid'])) { continue }
        $nameOfSid[$account['Sid']] = $account['Name']
    }
    $given = [System.Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
    foreach ($account in $Accounts) {
        $text = $account['Name']
        if ($nameOfSid.ContainsKey($account['Sid'])) { $text = $nameOfSid[$account['Sid']] }
        if ($text.Length -eq 0) { $text = $account['Sid'] }
        if ($given.Add($text)) { $text }
    }
}

function Get-DecidedAccount {
    # The account an event record gives in one field, a name, as @{ Name; Sid }
    # (Get-SideAccount), or $null. Its domain and SID are those of the side
    # the field has. Pure.
    param([hashtable]$Record, [string]$Field, $FieldRoles, $SpecialValues)
    $side = ''
    foreach ($kind in $Record['Kinds']) {
        if (-not $FieldRoles.ContainsKey($kind)) { continue }
        foreach ($role in $FieldRoles[$kind]) {
            if ($role['Field'] -ceq $Field -and $role['Party'] -ceq 'account') { $side = $role['Side'] }
        }
    }
    return Get-SideAccount -Record $Record -Side $side -NameField $Field -FieldRoles $FieldRoles -SpecialValues $SpecialValues
}

function Get-SideAccount {
    # The account an event record names on one side (acting, acted-on), as
    # @{ Name; Sid }, or $null for none. Name: 'CORP\anna', 'anna' where the
    # record gives no domain, '' where it gives the SID alone; Sid '' where
    # it gives none. -NameField: the field the name is taken from, whatever
    # its role. -OnlyFields: the fields that may be read, $null for all. Pure.
    param([hashtable]$Record, [string]$Side, [string]$NameField = '', $OnlyFields = $null, $FieldRoles, $SpecialValues)
    $valueOfForm = @{ 'name' = ''; 'qualified name' = ''; 'domain' = ''; 'SID' = '' }
    $nothing = @(foreach ($kind in $Record['Kinds']) {
        if (-not $SpecialValues.ContainsKey($kind)) { continue }
        foreach ($special in $SpecialValues[$kind]) { if ($special['Means'] -ceq 'no value') { $special } }
    })
    if ($NameField -cne '') { $valueOfForm['name'] = Get-AccountFieldValue -Record $Record -Field $NameField -SpecialValues $SpecialValues }
    foreach ($kind in $Record['Kinds']) {
        if (-not $FieldRoles.ContainsKey($kind)) { continue }
        foreach ($role in $FieldRoles[$kind]) {
            $form = $role['Form']
            if ($role['Party'] -cne 'account' -or $role['Side'] -cne $Side -or -not $valueOfForm.ContainsKey($form)) { continue }
            if ($valueOfForm[$form].Length -gt 0 -or -not $Record['Fields'].ContainsKey($role['Field'])) { continue }
            if ($NameField -cne '' -and ($form -ceq 'name' -or $form -ceq 'qualified name')) { continue }
            if ($null -ne $OnlyFields -and $OnlyFields -cnotcontains $role['Field']) { continue }
            # Get-AccountFieldValue's answer, without a call a field.
            $value = $Record['Fields'][$role['Field']]
            if ($value -isnot [string] -or [string]::Equals($value, '-', [StringComparison]::Ordinal)) { continue }
            foreach ($special in $nothing) { if ($special['Field'] -ceq $role['Field'] -and [string]::Equals($special['Value'], $value, [StringComparison]::Ordinal)) { $value = '' } }
            $valueOfForm[$form] = $value
        }
    }
    $name = $valueOfForm['qualified name']
    if ($name.Length -eq 0) {
        $name = $valueOfForm['name']
        if ($name.Length -gt 0 -and $valueOfForm['domain'].Length -gt 0) { $name = $valueOfForm['domain'] + '\' + $name }
    }
    if ($name.Length -eq 0 -and $valueOfForm['SID'].Length -eq 0) { return $null }
    return @{ Name = $name; Sid = $valueOfForm['SID'] }
}

function Get-AccountFieldValue {
    # An event record's value of one field, '' where it has none: the field
    # left out, written empty or repeated, or a value that means none. A '-'
    # is not taken for an account's name, domain or SID, whatever the field:
    # what it means is held for some fields only ($SpecialValues). The value
    # itself stays in Details. Pure.
    param([hashtable]$Record, [string]$Field, $SpecialValues)
    if (-not $Record['Fields'].ContainsKey($Field)) { return '' }
    $value = $Record['Fields'][$Field]
    if ($value -isnot [string] -or [string]::Equals($value, '-', [StringComparison]::Ordinal)) { return '' }
    foreach ($kind in $Record['Kinds']) {
        if (-not $SpecialValues.ContainsKey($kind)) { continue }
        foreach ($special in $SpecialValues[$kind]) {
            if ($special['Field'] -ceq $Field -and [string]::Equals($special['Value'], $value, [StringComparison]::Ordinal) -and $special['Means'] -ceq 'no value') { return '' }
        }
    }
    return $value
}

function Get-ActionAndBroader {
    # A kind of action and every broader one, the nearest first: a
    # List[object] of strings. Pure.
    param([string]$Action, $BroaderActions)
    $names = [System.Collections.Generic.List[object]]::new()
    $names.Add($Action)
    for ($i = 0; $i -lt $names.Count; $i++) {
        if (-not $BroaderActions.ContainsKey($names[$i])) { continue }
        foreach ($pair in $BroaderActions[$names[$i]]) {
            if (-not $names.Contains($pair['Broader'])) { $names.Add($pair['Broader']) }
        }
    }
    return ,$names
}

function Get-LogonIdNumber {
    # A logon ID field of an event record as ConvertTo-ComparedValue's decimal
    # digits; $null where the record leaves it out or it is no number. Pure.
    param([hashtable]$Record, [string]$Field)
    if (-not $Record['Fields'].ContainsKey($Field)) { return $null }
    return ConvertTo-ComparedValue -Value $Record['Fields'][$Field] -Compare 'number'
}

function Test-SubjectInCreatorSession {
    # Whether a 4688's Subject is in the logon session its creator ran in, by
    # the creator's own 4688: the Target's session where that is set, else the
    # Subject's. With the Target set, the Subject is the one who started the
    # process only so (inferred, from two lab runs on Windows 11 25H2). $false
    # where either session is not shown. Pure.
    param([hashtable]$Record, [hashtable]$Creator)
    $session = Get-LogonIdNumber -Record $Creator -Field 'TargetLogonId'
    if ($session -ceq '0') { $session = Get-LogonIdNumber -Record $Creator -Field 'SubjectLogonId' }
    return ($null -ne $session -and $session -cne '0' -and $session -ceq (Get-LogonIdNumber -Record $Record -Field 'SubjectLogonId'))
}

function Test-RecordNamesRequester {
    # Whether an event record is of a kind whose acting account asked for the
    # action (a RequesterField of $AttributionFields), a logon's. Pure.
    param([hashtable]$Record, $AttributionFields)
    foreach ($decisions in $AttributionFields.Values) {
        foreach ($decision in $decisions) {
            if ($decision['RequesterField'] -cne '' -and $Record['Kinds'] -ccontains $decision['RecordKind']) { return $true }
        }
    }
    return $false
}

function Test-UnreadRecordData {
    # Whether the data of a foundational record of the row could not be read:
    # the tool gave an error in its place. Pure.
    param([hashtable]$Row)
    for ($i = 0; $i -lt $Row['Records'].Count; $i++) {
        if ($Row['Traces'][$i]['Part'] -ceq 'foundational' -and $Row['Records'][$i]['Fields'].ContainsKey('ProcessingErrorData/ErrorCode')) { return $true }
    }
    return $false
}
