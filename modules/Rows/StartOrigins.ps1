# SPDX-License-Identifier: 0BSD
# Copyright (C) 2026 by outis
#
# Functions of noctuary, read by noctuary.ps1; not a script to run.

# What started a program (ADR 0011): a scheduled task or the service manager,
# or a program that one of them started, so that the start is put down as the
# task's run or the service's start is, not to the account it ran as.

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
    # of either; Origin, $null, and Settled, $false (Find-StartOrigin). One with
    # no 4688 is placed by the time Sysmon gives the start, which its record is
    # written after. Pure.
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
        $start['Audit'] = $audit
        $start['Sysmon'] = $sysmon
        $start['Origin'] = $null
        $start['Settled'] = $false
        $starts.Add($start)
    }
    return ,$starts
}

function Set-TaskOrigin {
    # Gives each of -Starts that a task's run made its Origin: the run's
    # TaskScheduler 200 names the process in EnginePID, in one boot and
    # installation, the start being the latest of that process ID before it and at
    # most $StartOrigin's seconds, and the action's file being the program's. The
    # origin is what the run's row takes (Find-TaskChange).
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
    foreach ($occurrence in $Occurrences['scheduled task ran']) {
        foreach ($record in $occurrence['Records']) {
            if ($record['Kinds'] -cnotcontains 'TaskScheduler 200' -or $record['OrderTicks'] -lt 0) { continue }
            $key = $record['Installation'], $record['BootSpan'], $CompiledHelperTypes['LogonIdNumber']::Of((Get-OneFieldText -Record $record -Field 'EnginePID')) -join "`n"
            if (-not $byProcess.ContainsKey($key)) { continue }
            $action = New-PlacedRecord -Record $record -HostClock $HostClock
            $start = Find-LatestBefore -Candidates $byProcess[$key] -Placed $action
            if ($null -eq $start -or $action['First'] - $start['First'] -gt $StartOrigin['ActionSeconds'] * [TimeSpan]::TicksPerSecond) { continue }
            $file = Get-ProgramFileName -Text (Get-OneFieldText -Record $record -Field 'ActionName').Trim().Trim('"')
            if (-not [string]::Equals($file, (Get-ProgramFileName -Text $start['Program']), [StringComparison]::OrdinalIgnoreCase)) { continue }
            $made.Add($start)
            $runs.Add(@{ Records = $occurrence['Records'] })
        }
    }
    $changes = Find-TaskChange -Rows $runs -Occurrences $Occurrences -BesideSeconds $BesideSeconds -HostClock $HostClock
    for ($i = 0; $i -lt $made.Count; $i++) {
        $made[$i]['Origin'] = @{ Via = $TaskChangeVia; Entry = $null; OrderNotTold = $false; NotTied = '' }
        if ($null -eq $changes[$i]) { continue }
        if ($changes[$i]['OrderNotTold']) { $made[$i]['Origin']['OrderNotTold'] = $true } else { $made[$i]['Origin']['Entry'] = $changes[$i] }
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
        $start['Origin'] = @{ Via = $ServiceInstallVia; Entry = $null; OrderNotTold = $false; NotTied = '' }
        if ($entry['NotTied']) {
            $start['Origin']['NotTied'] = $entry['NotTied']
            $start['Origin']['OrderNotTold'] = $entry['OrderNotTold']
        } else { $start['Origin']['Entry'] = $entry }
    }
}

function Find-ParentStart {
    # The start of the process that made -Start, where the two run in one logon
    # session: by the 4688 of the start's creator, else by Sysmon's process GUID;
    # else $null. -ParentById: Find-CreatorStart's, by the start's Id. Pure.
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
    if ($session.Length -eq 0 -or $session -cne (Get-RunSession -Record $parent)) { return $null }
    return $StartById[$parent['Id']]
}

function Find-StartOrigin {
    # What the start of each program is put down by, where a task or the service
    # manager made it, or a program that one of them started, itself or through
    # others, all in one logon session: a Dictionary[int, hashtable], the Id of the
    # start's 4688 and of its Sysmon 1 to @{ Via; Entry; OrderNotTold; NotTied }:
    # the Via of what its row takes, $TaskChangeVia or $ServiceInstallVia; that
    # cross-reference, $null where there is none; whether an order that cannot be
    # told is why; and of a service, why. No key for any other start.
    # -Occurrences: over all records, by action. -Index: Get-ServiceInstallIndex's.
    # -ParentById: Find-CreatorStart's, by the start's Id, those of -OtherCase
    # among them. Pure.
    param($Occurrences, [hashtable]$Index, $ParentById, [int]$BesideSeconds, [hashtable]$WindowsFolders, [hashtable]$HostClock)
    $starts = Get-ProgramStart -Occurrences $Occurrences -HostClock $HostClock
    Set-TaskOrigin -Starts $starts -Occurrences $Occurrences -BesideSeconds $BesideSeconds -HostClock $HostClock
    Set-ServiceOrigin -Starts $starts -Index $Index -WindowsFolders $WindowsFolders -HostClock $HostClock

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
        # Up from parent to parent, to the first whose origin is known; each on the
        # way is then settled too.
        $way = [System.Collections.Generic.List[object]]::new()
        $at = $start
        while ($null -ne $at -and $null -eq $at['Origin'] -and -not $at['Settled']) {
            $at['Settled'] = $true
            $way.Add($at)
            $at = Find-ParentStart -Start $at -ParentById $ParentById -StartById $startById -StartByGuid $startByGuid
        }
        if ($null -ne $at) { foreach ($passed in $way) { $passed['Origin'] = $at['Origin'] } }
        if ($null -eq $start['Origin']) { continue }
        foreach ($record in $start['Audit'], $start['Sysmon']) { if ($null -ne $record) { $originById[$record['Id']] = $start['Origin'] } }
    }
    return ,$originById
}

function Add-StartOrigin {
    # Puts on the row of each program's start what Find-StartOrigin found of it:
    # PutDownBy with the cross-reference, or why there is none, a service's in
    # -NotTied by the Id of the row's first record. @{ Rows; NotTold }: how many
    # rows, and how many of them for an order that cannot be told.
    param($Rows, $OriginById, $NotTied)
    $counts = @{ Rows = 0; NotTold = 0 }
    foreach ($row in $Rows) {
        if ($row['Actions'] -cnotcontains 'process created') { continue }
        $origin = $null
        foreach ($record in $row['Records']) { if ($null -eq $origin -and $OriginById.ContainsKey($record['Id'])) { $origin = $OriginById[$record['Id']] } }
        if ($null -eq $origin) { continue }
        $row['PutDownBy'] = $origin['Via']
        $counts['Rows']++
        if ($origin['OrderNotTold']) { $counts['NotTold']++ }
        if ($null -ne $origin['Entry']) { Add-RowCrossReference -Row $row -Entry $origin['Entry'].Clone() }
        elseif ($origin['Via'] -ceq $TaskChangeVia) { $row['TaskChangeNotTold'] = $origin['OrderNotTold'] }
        else { $NotTied[$row['Records'][0]['Id']] = $origin['NotTied'] }
    }
    return $counts
}
