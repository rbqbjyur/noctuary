# SPDX-License-Identifier: 0BSD
# Copyright (C) 2026 by outis
#
# Functions of noctuary, read by noctuary.ps1; not a script to run.

# What started a program (ADR 0011): a scheduled task, the service manager or an
# autostart entry, or an account that a record names, with what each such start
# starts itself. So it is put down as the task's run or the service's start is, or to that
# account, not to the one it ran as.

function Get-OneFieldText {
    # A record's value of one field; '' where there is no record, and for a field
    # left out or repeated (a string[]). Pure.
    param($Record, [string]$Field)
    if ($null -eq $Record -or $Record['Fields'][$Field] -isnot [string]) { return '' }
    return $Record['Fields'][$Field]
}

function Get-RunSession {
    # The logon ID a process runs under, by the record of its start, as a number's
    # digits; '' where that is not told. A 4688's Target is another logon session
    # than its Subject's, where set. Pure.
    param([hashtable]$Record)
    if ($Record['Kinds'] -ccontains 'Sysmon 1') { return [string]$CompiledHelperTypes['LogonIdNumber']::Of((Get-OneFieldText -Record $Record -Field 'LogonId')) }
    $session = [string]$CompiledHelperTypes['LogonIdNumber']::Of((Get-OneFieldText -Record $Record -Field 'TargetLogonId'))
    if ($session -cin '', '0') { $session = [string]$CompiledHelperTypes['LogonIdNumber']::Of((Get-OneFieldText -Record $Record -Field 'SubjectLogonId')) }
    return $session
}

function Get-SessionKey {
    # A logon session of one boot of one installation of Windows, by its logon
    # ID, a number's digits; '' where the boot or the ID is not told. Pure.
    param([hashtable]$Record, [string]$LogonId)
    if ($LogonId.Length -eq 0 -or $Record['BootSpan'] -lt 0) { return '' }
    return $Record['Installation'], $Record['BootSpan'], $LogonId -join "`n"
}

function Test-PersonSid {
    # Whether a SID is one that a person's account has, and not known to be a
    # computer's. -ComputerSids: Get-ComputerAccountSid's. Pure.
    param([string]$Sid, $ComputerSids)
    if ($ComputerSids.Contains($Sid)) { return $false }
    foreach ($beginning in $OwnLogonSidBeginnings) { if ($Sid.StartsWith($beginning, [StringComparison]::OrdinalIgnoreCase)) { return $true } }
    return $false
}

function New-StartOrigin {
    # What a start is put down by, as Find-StartOrigin gives it: a task's run or
    # a service's start, -Via, with nothing tied yet; or, with -Via '', the
    # account that -Field of -Record names, the record cited as -CitedAs on a row
    # that is not its own. Likely: why that is most likely alone, '' where the
    # record shows it. Pure.
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '',
        Justification = 'Makes a hashtable in memory; changes nothing outside it.')]
    param([string]$Via = '', $Record = $null, [string]$RecordKind = '', [string]$Field = '', [string]$CitedAs = '')
    return @{
        Via = $Via; Entry = $null; OrderNotTold = $false; NotTied = ''
        Record = $Record; RecordKind = $RecordKind; Field = $Field; CitedAs = $CitedAs; Likely = ''
        Caveats = $NoStrings; IsHandedOn = $true
    }
}

function ConvertTo-WrittenOutCommand {
    # A service's ImagePath as the command line of its start has it: Windows' own
    # variable, a leading \SystemRoot\ and a leading \??\ written out. Pure.
    param([string]$Text, [string]$WindowsFolder)
    $folder = $WindowsFolder.Replace('$', '$$')
    $written = [regex]::Replace($Text.Trim(), '%(SystemRoot|windir)%', $folder, 'IgnoreCase, CultureInvariant')
    $written = [regex]::Replace($written, '\A("?)\\SystemRoot\\', ('${1}' + $folder + '\'), 'IgnoreCase, CultureInvariant')
    return [regex]::Replace($written, '\A("?)\\\?\?\\', '${1}')
}

function Get-ProgramStart {
    # Each start of a program that a 4688 or a Sysmon 1 shows: a List of
    # New-PlacedRecord's form with Audit and Sysmon, those records, $null for
    # none; ProcessId, a number's digits; Program; Parent; Line, the command line
    # of either; Session, a key to the logon session it ran in, '' where that is
    # not told; NamesTwo, whether its 4688 names an account to run as beside the
    # Subject; Task, '', TaskOrigin, $null, and OtherTaskFrom, the last moment there
    # is (Set-TaskOrigin); Origin, $null, Settled, $false, and MadeBy, $null
    # (Find-StartOrigin). One with no 4688 is placed by the time Sysmon gives the
    # start, which its record is written after. Pure.
    param($Occurrences, [hashtable]$HostClock)
    $starts = [System.Collections.Generic.List[object]]::new()
    if (-not $Occurrences.ContainsKey('process created')) { return ,$starts }
    foreach ($occurrence in $Occurrences['process created']) {
        $audit = $null
        $sysmon = $null
        foreach ($record in $occurrence['Records']) {
            if ($null -eq $audit -and $record['Kinds'] -ccontains 'Security 4688') { $audit = $record }
            elseif ($null -eq $sysmon -and $record['Kinds'] -ccontains 'Sysmon 1') { $sysmon = $record }
        }
        if ($null -eq $audit -and $null -eq $sysmon) { continue }
        if ($null -ne $audit) {
            $start = New-PlacedRecord -Record $audit -HostClock $HostClock
            $start['ProcessId'] = Get-OneFieldText -Record $audit -Field 'NewProcessId'
            $start['Program'] = Get-OneFieldText -Record $audit -Field 'NewProcessName'
            $start['Parent'] = Get-OneFieldText -Record $audit -Field 'ParentProcessName'
        } else {
            $start = New-PlacedRecord -Record $sysmon -HostClock $HostClock
            $places = Get-RecordPlace -Record $sysmon -RecordKind 'Sysmon 1' -Field 'UtcTime' -HostClock $HostClock
            if ($places.Length -gt 0) { $start['First'] = $places[0]; $start['Last'] = $places[$places.Length - 1] }
            $start['ProcessId'] = Get-OneFieldText -Record $sysmon -Field 'ProcessId'
            $start['Program'] = Get-OneFieldText -Record $sysmon -Field 'Image'
            $start['Parent'] = Get-OneFieldText -Record $sysmon -Field 'ParentImage'
        }
        $start['ProcessId'] = [string]$CompiledHelperTypes['LogonIdNumber']::Of($start['ProcessId'])
        $start['Line'] = (Get-OneFieldText -Record $audit -Field 'CommandLine').Trim()
        if ($start['Line'].Length -eq 0) { $start['Line'] = (Get-OneFieldText -Record $sysmon -Field 'CommandLine').Trim() }
        $start['Session'] = Get-SessionKey -Record $start['Record'] -LogonId (Get-RunSession -Record $start['Record'])
        $target = [string]$CompiledHelperTypes['LogonIdNumber']::Of((Get-OneFieldText -Record $audit -Field 'TargetLogonId'))
        $start['NamesTwo'] = $target -cnotin '', '0'
        $start['Audit'] = $audit
        $start['Sysmon'] = $sysmon
        $start['Task'] = ''
        $start['TaskOrigin'] = $null
        $start['OtherTaskFrom'] = [long]::MaxValue
        $start['Origin'] = $null
        $start['Settled'] = $false
        $start['MadeBy'] = $null
        $starts.Add($start)
    }
    return ,$starts
}

function Set-TaskOrigin {
    # Gives each of -Starts that a task's run made its TaskOrigin: a record of the run
    # names the process (TaskRecords), in one boot and installation, the start being
    # the latest of that process ID before it and at most $StartOrigin's seconds, and
    # the record's file being the program's. The origin is what the run's row takes
    # (Find-TaskChange). A handler has no program of its own: it runs in a
    # taskhostw.exe, which its 129 names where the run started it, and which then
    # runs other tasks' handlers too. So a start has Task, the name of the task that
    # made it, and OtherTaskFrom, when the first action of another task began in it:
    # what it starts from then on is not known to be this task's. TaskOrigin is its
    # Origin too, bar one that another task used: that is left to the other rules,
    # for what it starts after.
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '',
        Justification = 'Writes to hashtables in memory; changes nothing outside them.')]
    param($Starts, $Occurrences, [int]$BesideSeconds, [hashtable]$HostClock)
    if (-not $Occurrences.ContainsKey('scheduled task ran')) { return }
    $byProcess = [System.Collections.Generic.Dictionary[string, System.Collections.Generic.List[object]]]::new()
    foreach ($start in $Starts) {
        if ($start['ProcessId'].Length -eq 0 -or $start['First'] -lt 0 -or $start['Record']['BootSpan'] -lt 0) { continue }
        $key = $start['Record']['Installation'], $start['Record']['BootSpan'], $start['ProcessId'] -join "`n"
        if (-not $byProcess.ContainsKey($key)) { $byProcess[$key] = [System.Collections.Generic.List[object]]::new() }
        $byProcess[$key].Add($start)
    }

    $made = [System.Collections.Generic.List[object]]::new() # the starts, and beside each its run
    $runs = [System.Collections.Generic.List[object]]::new()
    $inHost = [System.Collections.Generic.List[object]]::new() # the actions in a process that they did not start: @{ Start; Action }
    foreach ($occurrence in $Occurrences['scheduled task ran']) {
        $ofRun = [System.Collections.Generic.List[object]]::new()
        foreach ($record in $occurrence['Records']) {
            if ($record['OrderTicks'] -lt 0) { continue }
            foreach ($names in $StartOrigin['TaskRecords']) {
                if ($record['Kinds'] -cnotcontains $names['Kind']) { continue }
                $key = $record['Installation'], $record['BootSpan'], $CompiledHelperTypes['LogonIdNumber']::Of((Get-OneFieldText -Record $record -Field $names['ProcessId'])) -join "`n"
                if (-not $byProcess.ContainsKey($key)) { continue }
                $placed = New-PlacedRecord -Record $record -HostClock $HostClock
                $start = Find-LatestBefore -Candidates $byProcess[$key] -Placed $placed
                if ($null -eq $start -or ($names['OfAuditAlone'] -and $null -eq $start['Audit'])) { continue }
                $file = Get-ProgramFileName -Text (Get-OneFieldText -Record $record -Field $names['Program']).Trim().Trim('"')
                if ($placed['First'] - $start['First'] -gt $StartOrigin['ActionSeconds'] * [TimeSpan]::TicksPerSecond -or
                    -not [string]::Equals($file, (Get-ProgramFileName -Text $start['Program']), [StringComparison]::OrdinalIgnoreCase)) {
                    $inHost.Add(@{ Start = $start; Action = $placed })
                } elseif (-not $ofRun.Contains($start)) {
                    $start['Task'] = Get-OneFieldText -Record $record -Field 'TaskName'
                    $ofRun.Add($start)
                }
            }
        }
        foreach ($start in $ofRun) {
            $made.Add($start)
            $runs.Add(@{ Records = $occurrence['Records'] })
        }
    }
    foreach ($one in $inHost) {
        $start = $one['Start']
        if ($start['Task'].Length -eq 0 -or (Get-OneFieldText -Record $one['Action']['Record'] -Field 'TaskName') -ceq $start['Task']) { continue }
        $start['OtherTaskFrom'] = [Math]::Min($start['OtherTaskFrom'], $one['Action']['First'])
    }
    $changes = Find-TaskChange -Rows $runs -Occurrences $Occurrences -BesideSeconds $BesideSeconds -HostClock $HostClock
    for ($i = 0; $i -lt $made.Count; $i++) {
        $origin = New-StartOrigin -Via $TaskChangeVia
        if ($null -ne $changes[$i]) {
            if ($changes[$i]['OrderNotTold']) { $origin['OrderNotTold'] = $true } else { $origin['Entry'] = $changes[$i] }
        }
        $made[$i]['TaskOrigin'] = $origin
        if ($made[$i]['OtherTaskFrom'] -eq [long]::MaxValue) { $made[$i]['Origin'] = $origin }
    }
}

function Set-ServiceOrigin {
    # Gives each of -Starts that the service manager made, and no task's run, its
    # Origin: the installation whose ImagePath is the start's whole command line,
    # or, with none recorded, begins with the program's path, by the rules of a
    # service's start (Get-ServiceInstallEntry). None is taken where services of
    # two names have it, nor one whose service was installed again before the
    # start with another ImagePath. -Index: Get-ServiceInstallIndex's.
    # -WindowsFolders: by the name of the installation of Windows.
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '',
        Justification = 'Writes to hashtables in memory; changes nothing outside them.')]
    param($Starts, [hashtable]$Index, [hashtable]$WindowsFolders, [hashtable]$HostClock)
    $byLine = New-NameDictionary # what a service runs, written out, to its installations
    foreach ($serviceInstall in $Index['All']) {
        $record = $serviceInstall['Record']
        $line = ConvertTo-WrittenOutCommand -Text (Get-OneFieldText -Record $record -Field 'ImagePath') -WindowsFolder $WindowsFolders[$record['Installation']]
        Add-ToNameList -Lists $byLine -Record $record -Name $line -Item $serviceInstall
    }

    foreach ($start in $Starts) {
        $installation = $start['Record']['Installation']
        if ($null -ne $start['Origin'] -or
            -not [string]::Equals($start['Parent'], $WindowsFolders[$installation] + $StartOrigin['ServiceManager'], [StringComparison]::OrdinalIgnoreCase)) { continue }
        $of = $installation + "`n"
        $candidates = [System.Collections.Generic.List[object]]::new()
        if ($start['Line'].Length -gt 0) {
            if ($byLine.ContainsKey($of + $start['Line'])) { $candidates = $byLine[$of + $start['Line']] }
        } elseif ($start['Program'].Length -gt 0 -and $StartOrigin['HostPrograms'] -notcontains (Get-ProgramFileName -Text $start['Program'])) {
            $pattern = '\A' + [regex]::Escape($of) + '("{0}"|{0}( |\z))' -f [regex]::Escape($start['Program'])
            foreach ($line in $byLine.Keys) { if ([regex]::IsMatch($line, $pattern, 'IgnoreCase, CultureInvariant')) { $candidates.AddRange($byLine[$line]) } }
        }

        $entry = @{ NotTied = $ServiceNotTied['NotInstalled']; OrderNotTold = $false }
        $installsOf = New-NameDictionary # each service that has it, by its name, to all its installations, a later one than the start's left out
        $isUndated = $start['First'] -lt 0
        foreach ($candidate in $candidates) {
            $name = $candidate['Name']
            $isDated = $candidate['First'] -ge 0 -and $start['First'] -ge 0
            if ($installsOf.ContainsKey($name) -or ($isDated -and (Test-RecordEarlier -One $start -Other $candidate))) { continue }
            $ofName = [System.Collections.Generic.List[object]]::new()
            if ($isDated) {
                foreach ($one in $Index['ByName'][$of + $name]) { if (-not (Test-RecordEarlier -One $start -Other $one)) { $ofName.Add($one) } }
                $latest = Find-LatestBefore -Candidates $ofName -Placed $start
                if ($null -ne $latest -and -not $candidates.Contains($latest)) { continue }
            }
            if ($Index['Undated'].Contains($of + $name)) { $isUndated = $true }
            $installsOf[$name] = $ofName
        }
        if ($installsOf.Count -eq 1) {
            if ($isUndated) { $entry = @{ NotTied = $ServiceNotTied['OrderNotTold']; OrderNotTold = $true } }
            else {
                $name = @($installsOf.Keys)[0]
                $entry = Get-ServiceInstallEntry -Near $installsOf[$name] -Began $start -Of $of -Key '' -Names $name -Changes $Index['Changes'] -HostClock $HostClock
            }
        }
        $start['Origin'] = New-StartOrigin -Via $ServiceInstallVia
        if ($entry['NotTied']) {
            $start['Origin']['NotTied'] = $entry['NotTied']
            $start['Origin']['OrderNotTold'] = $entry['OrderNotTold']
        } else {
            $start['Origin']['Entry'] = $entry
            if ($start['Line'].Length -eq 0) { $start['Origin']['Caveats'] = [string[]]@($ServicePathAloneCaveat) }
        }
    }
}

function Get-LogonOfSession {
    # The logon, a 4624, of the session that each of -Starts ran in, where a rule
    # can ask for it (one of two accounts, or one that Sysmon alone recorded): a
    # Dictionary[string, List[object]], by Session, of New-PlacedRecord's form.
    # -Logons: every 4624. Pure.
    param($Starts, $Logons, [hashtable]$HostClock)
    $logonsOf = [System.Collections.Generic.Dictionary[string, System.Collections.Generic.List[object]]]::new()
    foreach ($start in $Starts) {
        if ($start['Session'].Length -eq 0 -or -not ($start['NamesTwo'] -or $null -eq $start['Audit'])) { continue }
        if (-not $logonsOf.ContainsKey($start['Session'])) { $logonsOf[$start['Session']] = [System.Collections.Generic.List[object]]::new() }
    }
    if ($logonsOf.Count -eq 0) { return ,$logonsOf }
    $logonIdNumber = $CompiledHelperTypes['LogonIdNumber']
    foreach ($record in $Logons) {
        # In line: a domain controller has hundreds of thousands of them.
        $logonId = $record['Fields']['TargetLogonId']
        if ($logonId -isnot [string] -or $record['OrderTicks'] -lt 0 -or $record['BootSpan'] -lt 0) { continue }
        $key = $record['Installation'], $record['BootSpan'], $logonIdNumber::Of($logonId) -join "`n"
        if ($logonsOf.ContainsKey($key)) { $logonsOf[$key].Add((New-PlacedRecord -Record $record -HostClock $HostClock)) }
    }
    return ,$logonsOf
}

function Find-SessionLogon {
    # The 4624 of the session a start ran in, the latest at or before the start,
    # in New-PlacedRecord's form; $null for none. -LogonsOf: Get-LogonOfSession's.
    # Pure.
    param([hashtable]$Start, $LogonsOf)
    if ($Start['First'] -lt 0 -or $Start['Session'].Length -eq 0 -or -not $LogonsOf.ContainsKey($Start['Session'])) { return $null }
    return Find-LatestBefore -Candidates $LogonsOf[$Start['Session']] -Placed $Start
}

function Set-GivenOrigin {
    # Gives each of -Starts of two accounts that no task or service made its
    # Origin, where a record names the person who had it run as the other one: its
    # own 4688, by its Subject, or, for the first program of a logon session, the
    # session's 4624, whose Subject gave the credentials (runas). This comes
    # before what its parent is put down by: a program can name another process
    # as its parent.
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '',
        Justification = 'Writes to hashtables in memory; changes nothing outside them.')]
    param($Starts, $LogonsOf, $ComputerSids)
    $startsOf = [System.Collections.Generic.Dictionary[string, System.Collections.Generic.List[object]]]::new() # by Session
    foreach ($start in $Starts) {
        if (-not $startsOf.ContainsKey($start['Session'])) { $startsOf[$start['Session']] = [System.Collections.Generic.List[object]]::new() }
        $startsOf[$start['Session']].Add($start)
    }
    foreach ($start in $Starts) {
        if ($null -ne $start['Origin'] -or -not $start['NamesTwo']) { continue }
        if (Test-PersonSid -Sid (Get-OneFieldText -Record $start['Audit'] -Field 'SubjectUserSid') -ComputerSids $ComputerSids) {
            $start['Origin'] = New-StartOrigin -Record $start['Audit'] -RecordKind 'Security 4688' -Field 'SubjectUserName' -CitedAs $StartOrigin['StartVia']
            continue
        }
        $logon = Find-SessionLogon -Start $start -LogonsOf $LogonsOf
        if ($null -eq $logon -or $start['First'] - $logon['First'] -gt $StartOrigin['CredentialSeconds'] * [TimeSpan]::TicksPerSecond) { continue }
        if ($StartOrigin['CredentialLogonTypes'] -cnotcontains (Get-OneFieldText -Record $logon['Record'] -Field 'LogonType')) { continue }
        if (-not (Test-PersonSid -Sid (Get-OneFieldText -Record $logon['Record'] -Field 'SubjectUserSid') -ComputerSids $ComputerSids)) { continue }
        $isFirst = $true
        foreach ($other in $startsOf[$start['Session']]) {
            if (-not [object]::ReferenceEquals($other, $start) -and -not (Test-RecordEarlier -One $start -Other $other)) { $isFirst = $false; break }
        }
        if (-not $isFirst) { continue }
        $start['Origin'] = New-StartOrigin -Record $logon['Record'] -RecordKind 'Security 4624' -Field 'SubjectUserName' -CitedAs $StartOrigin['LogonVia']
    }
}

function Get-AccountOrigin {
    # The Origin of a start that neither its own making nor its parent's origin
    # settles, by the account a record names; $null where none does. One of two
    # accounts: the account its parent ran as, a person's; else, in a network
    # logon's session, the account that logged on. One that Sysmon alone recorded:
    # that logon's too, else its parent's account, or, that not told, its own.
    # -Start: with its MadeBy. Pure.
    param([hashtable]$Start, $LogonsOf, $ComputerSids)
    $isSysmonAlone = $null -eq $Start['Audit']
    if (-not $isSysmonAlone -and -not $Start['NamesTwo']) { return $null }
    if ($Start['NamesTwo'] -and $null -ne $Start['MadeBy'] -and $null -ne $Start['MadeBy']['Start']['Audit']) {
        $parent = $Start['MadeBy']['Start']
        $party = 'Subject'
        if ($parent['NamesTwo']) { $party = 'Target' }
        $sid = Get-OneFieldText -Record $parent['Audit'] -Field ($party + 'UserSid')
        if (Test-PersonSid -Sid $sid -ComputerSids $ComputerSids) {
            $origin = New-StartOrigin -Record $parent['Audit'] -RecordKind 'Security 4688' -Field ($party + 'UserName') -CitedAs $StartOrigin['StartVia']
            # By the SIDs, or, where the start's own says nobody, by the names with their domains.
            $asParent = $sid
            $ranAs = Get-OneFieldText -Record $Start['Audit'] -Field 'TargetUserSid'
            if ($ranAs -cin '', 'S-1-0-0') {
                $asParent = (Get-OneFieldText -Record $parent['Audit'] -Field ($party + 'DomainName')) + '\' + (Get-OneFieldText -Record $parent['Audit'] -Field ($party + 'UserName'))
                $ranAs = (Get-OneFieldText -Record $Start['Audit'] -Field 'TargetDomainName') + '\' + (Get-OneFieldText -Record $Start['Audit'] -Field 'TargetUserName')
            }
            if (-not [string]::Equals($asParent, $ranAs, [StringComparison]::OrdinalIgnoreCase)) { $origin['Caveats'] = [string[]]@($PasswordGiverCaveat) }
            return $origin
        }
    }
    $logon = Find-SessionLogon -Start $Start -LogonsOf $LogonsOf
    if ($null -ne $logon -and $StartOrigin['NetworkLogonTypes'] -ccontains (Get-OneFieldText -Record $logon['Record'] -Field 'LogonType') -and
        (Test-PersonSid -Sid (Get-OneFieldText -Record $logon['Record'] -Field 'TargetUserSid') -ComputerSids $ComputerSids)) {
        return New-StartOrigin -Record $logon['Record'] -RecordKind 'Security 4624' -Field 'TargetUserName' -CitedAs $StartOrigin['LogonVia']
    }
    if (-not $isSysmonAlone) { return $null }
    foreach ($field in 'ParentUser', 'User') {
        if ((Get-OneFieldText -Record $Start['Sysmon'] -Field $field) -cin '', '-') { continue }
        $origin = New-StartOrigin -Record $Start['Sysmon'] -RecordKind 'Sysmon 1' -Field $field
        # Not handed on: what this one starts names its own parent's account.
        $origin['IsHandedOn'] = $false
        return $origin
    }
    return $null
}

function Find-ParentStart {
    # The start of the process that made -Start: by the 4688 of the start's
    # creator, else by Sysmon's process GUID: @{ Start; IsInSession }, the second
    # whether the two run in one logon session; $null for none. -ParentById:
    # Find-CreatorStart's, by the start's Id. Pure.
    param([hashtable]$Start, $ParentById, $StartById, $StartByGuid)
    $own = $null
    $parent = $null
    if ($null -ne $Start['Audit'] -and $ParentById.ContainsKey($Start['Audit']['Id'])) {
        $own = $Start['Audit']
        $parent = $ParentById[$own['Id']]
    } elseif ($null -ne $Start['Sysmon']) {
        $own = $Start['Sysmon']
        $key = $own['BootSpan'], (Get-OneFieldText -Record $own -Field 'ParentProcessGuid') -join "`n"
        if ($StartByGuid.ContainsKey($key)) { $parent = $StartByGuid[$key] }
    }
    if ($null -eq $parent -or -not $StartById.ContainsKey($parent['Id'])) { return $null }
    $session = Get-RunSession -Record $own
    return @{ Start = $StartById[$parent['Id']]; IsInSession = $session.Length -gt 0 -and $session -ceq (Get-RunSession -Record $parent) }
}

function Find-StartOrigin {
    # What the start of each program is put down by, the first of these that
    # settles it: a task's run made it; the service manager did; an autostart
    # entry did (Set-AutostartOrigin); a person had it run as another account (Set-GivenOrigin); what its parent, in one logon
    # session, is put down by, bar a task's host that another task has used
    # (Set-TaskOrigin); an account that a record names (Get-AccountOrigin).
    # A Dictionary[int, hashtable], the Id of the start's 4688 and of its Sysmon 1
    # to New-StartOrigin's form. Of a task or a service: Via, that of what its row
    # takes, $TaskChangeVia or $ServiceInstallVia; Entry, that cross-reference,
    # $null where there is none; OrderNotTold, whether an order that cannot be
    # told is why; and NotTied, of a service, why. Of an autostart entry that is no
    # user's own: Via alone, $AutostartVia. Of an account: Record,
    # RecordKind, Field and CitedAs. Of all: Caveats; IsHandedOn, whether what the
    # start starts takes it. No key for any other start.
    # -Occurrences: over all records, by action. -Index: Get-ServiceInstallIndex's.
    # -ParentById: Find-CreatorStart's, by the start's Id, those of -OtherCase
    # among them. -Logons: every 4624. -ComputerSids: Get-ComputerAccountSid's.
    # -AutostartStarts: $Run's, whose own records have a key too.
    # Pure.
    param($Occurrences, [hashtable]$Index, $ParentById, [int]$BesideSeconds, [hashtable]$WindowsFolders, [hashtable]$HostClock, $Logons, $ComputerSids, $AutostartStarts = @())
    $starts = Get-ProgramStart -Occurrences $Occurrences -HostClock $HostClock
    Set-TaskOrigin -Starts $starts -Occurrences $Occurrences -BesideSeconds $BesideSeconds -HostClock $HostClock
    Set-ServiceOrigin -Starts $starts -Index $Index -WindowsFolders $WindowsFolders -HostClock $HostClock
    Set-AutostartOrigin -Starts $starts -AutostartStarts $AutostartStarts
    $logonsOf = Get-LogonOfSession -Starts $starts -Logons $Logons -HostClock $HostClock
    Set-GivenOrigin -Starts $starts -LogonsOf $logonsOf -ComputerSids $ComputerSids

    $startById = [System.Collections.Generic.Dictionary[int, hashtable]]::new()
    $startByGuid = [System.Collections.Generic.Dictionary[string, object]]::new([StringComparer]::OrdinalIgnoreCase) # a boot and a process GUID to the Sysmon 1
    foreach ($start in $starts) {
        if ($null -ne $start['Audit']) { $startById[$start['Audit']['Id']] = $start }
        if ($null -eq $start['Sysmon']) { continue }
        $startById[$start['Sysmon']['Id']] = $start
        $guid = Get-OneFieldText -Record $start['Sysmon'] -Field 'ProcessGuid'
        if ($guid.Length -gt 0 -and $start['Sysmon']['BootSpan'] -ge 0) { $startByGuid[($start['Sysmon']['BootSpan'], $guid -join "`n")] = $start['Sysmon'] }
    }

    $originById = [System.Collections.Generic.Dictionary[int, hashtable]]::new()
    foreach ($start in $starts) {
        # Up from parent to parent, in one logon session, to the first whose origin
        # is known; then down again, each on the way settled after its parent.
        $way = [System.Collections.Generic.List[object]]::new()
        $at = $start
        while ($null -ne $at -and $null -eq $at['Origin'] -and -not $at['Settled']) {
            $at['Settled'] = $true
            $way.Add($at)
            $at['MadeBy'] = Find-ParentStart -Start $at -ParentById $ParentById -StartById $startById -StartByGuid $startByGuid
            if ($null -eq $at['MadeBy'] -or -not $at['MadeBy']['IsInSession']) { break }
            $at = $at['MadeBy']['Start']
        }
        for ($i = $way.Count - 1; $i -ge 0; $i--) {
            $passed = $way[$i]
            $ofParent = $null
            if ($null -ne $passed['MadeBy'] -and $passed['MadeBy']['IsInSession']) {
                $parent = $passed['MadeBy']['Start']
                $ofParent = $parent['Origin']
                if ($null -ne $parent['TaskOrigin'] -and $passed['Last'] -lt $parent['OtherTaskFrom']) { $ofParent = $parent['TaskOrigin'] }
            }
            if ($null -ne $ofParent -and $ofParent['IsHandedOn']) { $passed['Origin'] = $ofParent }
            else { $passed['Origin'] = Get-AccountOrigin -Start $passed -LogonsOf $logonsOf -ComputerSids $ComputerSids }
        }
        $origin = $start['TaskOrigin']
        if ($null -eq $origin) { $origin = $start['Origin'] }
        if ($null -eq $origin) { continue }
        foreach ($record in $start['Audit'], $start['Sysmon']) { if ($null -ne $record) { $originById[$record['Id']] = $origin } }
    }
    foreach ($autostart in $AutostartStarts) {
        foreach ($record in $autostart['First'], $autostart['Done']) { if ($null -ne $record) { $originById[$record['Id']] = New-AutostartOrigin -Start $autostart } }
    }
    return ,$originById
}

function Add-StartOrigin {
    # Puts on the row of each program's start what Find-StartOrigin found of it,
    # with its caveats: PutDownBy with the cross-reference and its NamedBy, or why there is none, a
    # service's in -NotTied by the Id of the row's first record; or NamedBy, whose
    # record is cited where the row has it neither as its own nor cited already.
    # -StartActions: the kinds of action that are a program's start, or an
    # autostart entry's; a row that has taken an entry's start in, and has none by
    # its own records, goes by that.
    # @{ Rows; NotTold; NamedRows; AutostartRows }: how many rows by a task or a service,
    # how many of them for an order that cannot be told, how many by an account, and
    # how many by an autostart entry that is no user's own.
    param($Rows, $OriginById, $NotTied, $StartActions)
    $counts = @{ Rows = 0; NotTold = 0; NamedRows = 0; AutostartRows = 0 }
    foreach ($row in $Rows) {
        if (-not $StartActions.Overlaps([string[]]$row['Actions'])) { continue }
        $origin = $null
        foreach ($record in $row['Records']) { if ($null -eq $origin -and $OriginById.ContainsKey($record['Id'])) { $origin = $OriginById[$record['Id']] } }
        foreach ($reference in $row['CrossReferences']) {
            if ($null -eq $origin -and $reference['TakenIn'] -and $AutostartStartKinds -ccontains $reference['RecordKind'] -and $OriginById.ContainsKey($reference['Record']['Id'])) { $origin = $OriginById[$reference['Record']['Id']] }
        }
        if ($null -eq $origin) { continue }
        if ($null -ne $origin['Record']) {
            $row['NamedBy'] = @{ Record = $origin['Record']; Field = $origin['Field'] }
            if ($origin['Likely'].Length -gt 0) { $row['NamedBy']['Likely'] = $origin['Likely'] }
            $counts['NamedRows']++
            $isThere = $false
            foreach ($record in $row['Records']) { if ($record['Id'] -eq $origin['Record']['Id']) { $isThere = $true } }
            foreach ($reference in $row['CrossReferences']) { if ($reference['Record']['Id'] -eq $origin['Record']['Id']) { $isThere = $true } }
            if (-not $isThere) {
                Add-RowCrossReference -Row $row -Entry @{ Record = $origin['Record']; RecordKind = $origin['RecordKind']; Via = $origin['CitedAs']; Brings = $NoStrings }
            }
        } elseif ($origin['Via'] -ceq $AutostartVia) {
            $row['PutDownBy'] = $AutostartVia
            $counts['AutostartRows']++
        } else {
            $row['PutDownBy'] = $origin['Via']
            $counts['Rows']++
            if ($origin['OrderNotTold']) { $counts['NotTold']++ }
            if ($null -ne $origin['Entry']) {
                Add-RowCrossReference -Row $row -Entry $origin['Entry'].Clone()
                $row['NamedBy'] = $origin['Entry']['NamedBy']
            }
            elseif ($origin['Via'] -ceq $TaskChangeVia) { $row['TaskChangeNotTold'] = $origin['OrderNotTold'] }
            else { $NotTied[$row['Records'][0]['Id']] = $origin['NotTied'] }
        }
        foreach ($caveat in $origin['Caveats']) { Add-RowCaveat -Row $row -Caveat $caveat }
    }
    return $counts
}
