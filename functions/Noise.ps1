# SPDX-License-Identifier: 0BSD
# Copyright (C) 2026 by outis
#
# Functions of noctuary, read by noctuary.ps1; not a script to run.

# Stage 3: 3-noise
# The rows are put to the rules in src\NoiseDropper.cs; what a rule asks beyond
# its record's own values is src\NoiseNeed.cs's. What is made once a run stands
# here.

function Get-NoiseWay {
    # The noise rules as the ways of a clause store. Owner: the rule's name. A
    # field the record left out leaves a rule undecided, never met. Pure.
    param([object[]]$Rules)
    $ways = [System.Collections.Generic.List[object]]::new()
    foreach ($rule in $Rules) { $ways.Add(@{ Owner = $rule['Name']; Kinds = $rule['Kinds']; Clauses = $rule['Clauses']; LeftOut = 'unknown' }) }
    return ,$ways
}

function Get-WindowsPlace {
    # Where the Windows folder of one installation is, as its records of
    # Prefetch and BAM name it: @{ Drive; Folder; Volumes }: 'C:'; the path
    # after it, '\Windows'; Get-WindowsVolume's. $null where -WindowsFolder is
    # no folder on a drive. -RecordsByKind: $Run's; those of -Installation
    # alone tell. Pure.
    param($RecordsByKind, [string]$Installation, [string]$WindowsFolder)
    $split = Split-ProgramPath -Value $WindowsFolder.TrimEnd('\') -WindowsFolder ''
    if ($null -eq $split -or $split['Form'] -cne 'drive') { return $null }
    $ofOne = [System.Collections.Generic.Dictionary[string, object]]::new()
    foreach ($kind in 'Prefetch run', 'BAM value') {
        if ($RecordsByKind.ContainsKey($kind)) { $ofOne[$kind] = @($RecordsByKind[$kind] | Where-Object { $_['Installation'] -ceq $Installation }) }
    }
    return @{ Drive = $split['Volume']; Folder = $split['Path']; Volumes = (Get-WindowsVolume -RecordsByKind $ofOne -WindowsFolder $WindowsFolder) }
}

function Test-WindowsProgram {
    # Whether a path as Prefetch or BAM gives it is one of -Programs (paths
    # below the Windows folder) in the folder -Place gives (Get-WindowsPlace),
    # on its volume. No where the place, or its volume, is not known
    # (src\WindowsPlace.cs). Pure.
    param([string]$Path, $Programs, [hashtable]$Place)
    return $CompiledHelperTypes['WindowsPlace']::Holds($Path, $Programs, $Place)
}

function Get-OtherDriveCaveat {
    # What a row says where a rule went by a Windows folder on -Drive ('D:'),
    # not the C: the knowledge base has seen its records with. Pure.
    param([string]$Drive)
    return 'the Windows folder is on ' + $Drive + ', and the knowledge base has seen such records with it on C: alone'
}

function Get-CleanInstallTask {
    # The rows of $CleanInstallTasks for a run of -Release, '' where not known.
    # On a release no row names, every row: nobody read a clean install of it. Pure.
    param([string]$Release)
    $rows = [object[]]@($CleanInstallTasks | Where-Object { $_['Releases'] -ccontains $Release })
    if ($rows.Count -eq 0) { $rows = [object[]]$CleanInstallTasks }
    return ,$rows
}

function Get-HostNoiseRule {
    # -Rules ($NoiseRules) for a host whose Windows folder is -WindowsFolder, ''
    # where not known, in their order. A rule with no value under C:\Windows\,
    # and every rule where the folder is C:\Windows, is the same object. Any
    # other is a copy whose Clauses name the host's folder (ConvertTo-HostTest),
    # with NoFolder: true where the folder is not known and some test has no
    # value but such paths. Where the folder is known, its Words name it, and on
    # another drive than C: its Caveat says so. Pure.
    param([object[]]$Rules, [string]$WindowsFolder)
    $root = $WindowsFolder.TrimEnd('\')
    foreach ($rule in $Rules) {
        $changed = $false
        $noFolder = $false
        $clauses = @(foreach ($clause in $rule['Clauses']) {
                , [object[]]@(foreach ($test in $clause) {
                        $hostTest = ConvertTo-HostTest -Test $test -WindowsFolder $root
                        if (-not [object]::ReferenceEquals($hostTest, $test)) {
                            $changed = $true
                            if ($root -eq '' -and @($test['Values'] | Where-Object { $_ -notlike 'C:\Windows\*' }).Count -eq 0) { $noFolder = $true }
                        }
                        $hostTest
                    })
            })
        if (-not $changed) { $rule; continue }
        $hostRule = $rule.Clone()
        $hostRule['Clauses'] = $clauses
        $hostRule['NoFolder'] = $noFolder
        if ($root -ne '') {
            $hostRule['Words'] = $rule['Words'].Replace('C:\Windows', $root)
            $drive = $root.Substring(0, 2)
            if ($drive -ne 'C:') { $hostRule['Caveat'] = $rule['Caveat'] + '; ' + (Get-OtherDriveCaveat -Drive $drive) }
        }
        $hostRule
    }
}

function Get-NoiseContextText {
    # What comes before the number of rows a rule kept for what it asks beyond
    # a record's own values. -Counts: an entry of $Run.NoiseCounts; -Rule: what
    # the line calls the rule. Pure.
    param([hashtable]$Counts, [string]$Rule)
    if ($Counts['Needs'] -ceq 'its place in the Windows folder') { return 'kept, with another record on the row or not known to be in the host''s own Windows folder: ' }
    if ($Counts['Needs'] -ceq 'a task of a clean install') { return 'kept, no such task and action on the host''s release, somebody asked for the run to be stopped, the last the input shows of the task before the run its creation or a change by an account not Windows'' own, or whether a change of the task came before the run not told: ' }
    if (@($Counts['ServicesKept'] | Where-Object { $null -ne $_ }).Count -eq 0) { return 'kept, what ' + $Rule + ' asks of other records not met: ' }
    return 'kept, no key of the service in the SYSTEM hive or another file than Windows sets for it (' + ($Counts['ServicesKept'] -join ', ') + '): '
}

function Get-NoiseRuleText {
    # One rule's entry in the run log: its name and its counts, one a line.
    # -Counts: its entry of $Run.NoiseCounts. Pure.
    param([string]$Name, [hashtable]$Counts)
    $lines = [System.Collections.Generic.List[string]]::new()
    $lines.Add($Name)
    if ($Counts['NoFolder'] -or $Counts['OffRelease']) { $lines.Add('not applied, ' + $Counts['Why']) }
    elseif (-not $Counts['Applied']) { $lines.Add('not applied, the host''s role: ' + $Counts['Why']) }
    $lines.Add('rows dropped: ' + (Format-Count $Counts['Rows']))
    $lines.Add('records dropped: ' + (Format-Count $Counts['Records']))
    foreach ($output in $Counts['ByOutput'].Keys) { $lines.Add('of ' + $output + ': ' + (Format-Count $Counts['ByOutput'][$output])) }
    $lines.Add('kept for an indicator match: ' + (Format-Count $Counts['KeptByMatch']))
    $lines.Add('kept, a tested value not recorded: ' + (Format-Count $Counts['KeptForValue']))
    $lines.Add('kept, the row also shows an action the rule does not name: ' + (Format-Count $Counts['KeptForAction']))
    $lines.Add((Get-NoiseContextText -Counts $Counts -Rule 'the rule') + (Format-Count $Counts['KeptForContext']))
    if ([string]$Counts['NotChecked'] -cne '') { $lines.Add('the services'' files not checked: ' + $Counts['NotChecked']) }
    return $lines.ToArray() -join "`n"
}

function Invoke-NoiseRule {
    # Drops the rows a noise rule covers (ADR 0005): their DroppedBy, and a
    # caveat where the rule's knowledge is not settled. Nothing else of a row
    # changes: its records still serve logon sessions, active windows and
    # cross-references. Counts into $Run.NoiseCounts and RecordCounts.Dropped.
    param([hashtable]$Run)
    $facts = $Run['HostFacts']
    if ($null -eq $facts) { $facts = @{} }
    $hostRoles = [string[]]@($facts['Roles'] | Where-Object { $null -ne $_ })
    # The rules by the host's Windows folder, and, where the input holds files of
    # Windows.old, by that installation's own for its records.
    $hostRules = [object[]]@(Get-HostNoiseRule -Rules $NoiseRules -WindowsFolder $facts['SystemRoot'])
    $previousFolder = Get-PreviousWindowsFolder -Run $Run
    $previousRules = $null
    if ($null -ne $previousFolder) { $previousRules = [object[]]@(Get-HostNoiseRule -Rules $NoiseRules -WindowsFolder $previousFolder) }
    $recordKinds = [System.Collections.Generic.HashSet[string]]::new()
    foreach ($rule in $hostRules) { foreach ($kind in $rule['Kinds']) { $null = $recordKinds.Add($kind) } }
    $reading = New-RunFieldReading -HostFacts $facts
    $store = New-ClauseStore -Ways (Get-NoiseWay -Rules $hostRules) -RecordKinds $recordKinds -Reading $reading
    $previousStore = $null
    if ($null -ne $previousRules) { $previousStore = New-ClauseStore -Ways (Get-NoiseWay -Rules $previousRules) -RecordKinds $recordKinds -Reading $reading }
    $kindTests = Group-TableRow -Rows (Get-HostKindTest -Tests $RecordKindTests -WindowsFolder $facts['SystemRoot']) -Field 'RecordKind'
    $previousKindTests = $null
    if ($null -ne $previousFolder) { $previousKindTests = Group-TableRow -Rows (Get-HostKindTest -Tests $RecordKindTests -WindowsFolder $previousFolder) -Field 'RecordKind' }
    $windowsPlaces = @{
        current  = Get-WindowsPlace -RecordsByKind $Run['RecordsByKind'] -Installation 'current' -WindowsFolder $facts['SystemRoot']
        previous = Get-WindowsPlace -RecordsByKind $Run['RecordsByKind'] -Installation 'previous' `
            -WindowsFolder (Get-PreviousSystemRoot -Readings $Run['HiveReadings'] -Records $Run['HiveRecords'])
    }
    # By installation, what a row says where a rule went by a program's place on
    # another drive than C:.
    $driveCaveats = @{}
    foreach ($installation in $windowsPlaces.Keys) {
        $place = $windowsPlaces[$installation]
        if ($null -ne $place -and $place['Drive'] -ne 'C:') { $driveCaveats[$installation] = Get-OtherDriveCaveat -Drive $place['Drive'] }
    }
    # By installation: the release Windows.old was of is not read.
    $tasksByInstallation = @{ current = (Get-CleanInstallTask -Release $facts['Release']); previous = (Get-CleanInstallTask -Release '') }
    $stop = [System.Threading.CancellationToken]::None
    if ($null -ne $Run.Progress.Stop) { $stop = $Run.Progress.Stop.Token }
    $progressCounts = $Run.Progress.Counts
    if ($null -eq $progressCounts) { $progressCounts = [long[]]@(0, 0) }
    # What each rule asks beyond its record's own values, by its name.
    $needs = $CompiledHelperTypes['NoiseNeeds']::Read($NoiseContext, $hostRules, $previousRules, $Run['RecordsByKind'], $reading['Evaluator'],
        $facts['ServicesAsSet'], $windowsPlaces, $driveCaveats, $tasksByInstallation, $TaskChangeVia, $stop)

    $Run.NoiseCounts = [System.Collections.Specialized.OrderedDictionary]::new([System.StringComparer]::Ordinal)
    $rules = [System.Collections.Generic.List[object]]::new()
    $previousRuleOf = [System.Collections.Generic.Dictionary[string, object]]::new()
    foreach ($rule in $previousRules) { $previousRuleOf[$rule['Name']] = $rule }
    foreach ($rule in $hostRules) {
        $holdsForRole = Test-RoleApplies -Roles $rule['Roles'] -HostRoles $hostRoles
        $applied = $holdsForRole
        $why = ''
        if (-not $applied) { $why = [string]$facts['RoleText'] }
        $offRelease = [bool]($applied -and $rule['Releases'].Count -gt 0 -and
            -not (Test-HeldOnRelease -Releases $rule['Releases'] -Release $facts['Release'] -ReadableReleases $ReadableReleases))
        if ($offRelease) {
            $applied = $false
            $why = 'the host''s release: ' + $(if ([string]$facts['Release'] -ceq '') { 'not determined' } else { $facts['Release'] })
        }
        # Not where the folder is known neither for the host nor, where the
        # input holds any, for Windows.old.
        $noFolder = [bool]($applied -and $rule['NoFolder'] -and ($null -eq $previousRules -or $previousRuleOf[$rule['Name']]['NoFolder']))
        if ($noFolder) { $applied = $false; $why = 'the Windows folder is not known' }
        $Run.NoiseCounts[$rule['Name']] = @{
            Rows = 0; Records = 0; ByOutput = $null; KeptByMatch = 0; KeptForValue = 0; KeptForAction = 0; KeptForContext = 0; Applied = $applied; Why = $why
            NoFolder = $noFolder; OffRelease = $offRelease; Needs = ''; NotChecked = ''; ServicesKept = [string[]]@()
            Caveats = [System.Collections.Specialized.OrderedDictionary]::new([System.StringComparer]::Ordinal)
        }
        if ($offRelease) { continue }
        $previousRule = $null
        if ($null -ne $previousRules) { $previousRule = $previousRuleOf[$rule['Name']] }
        $rules.Add($CompiledHelperTypes['NoiseRule']::new($rule, $previousRule, $holdsForRole, $needs))
    }
    $narrowerKinds = $CompiledHelperTypes['NarrowerKinds']::new($ActionTraces, $kindTests, $previousKindTests)
    $dropper = $CompiledHelperTypes['NoiseDropper']::new($rules, $store, $previousStore, $narrowerKinds, $reading['Evaluator'])
    $dropper.DropAll($Run['Rows'], $Run['LogonSessions'], $progressCounts, $stop)
    foreach ($rule in $rules) {
        $counts = $Run.NoiseCounts[$rule.Name]
        foreach ($name in 'Rows', 'Caveats', 'KeptByMatch', 'KeptForValue', 'KeptForAction', 'KeptForContext') { $counts[$name] = $rule.$name }
    }

    foreach ($name in $needs.Keys) {
        $ofRule = $needs[$name]
        $Run.NoiseCounts[$name]['Needs'] = $ofRule[0].Needs
        if ($ofRule[0].Needs -cne 'the service''s own file') { continue }
        if ($null -eq $facts['ServicesAsSet']) { $Run.NoiseCounts[$name]['NotChecked'] = [string]$facts['ServicesReason'] }
        else { $Run.NoiseCounts[$name]['ServicesKept'] = [string[]]@($ofRule | ForEach-Object { $_.NotAsSet } | Sort-Object -Unique) }
    }

    $outputs = [string[]]@(foreach ($output in $Run['EventLogOutputs']) { $output['OutputFile'] })
    $records = $CompiledHelperTypes['DroppedRecords']::new($Run['Rows'], [string[]]@(foreach ($rule in $hostRules) { $rule['Name'] }), $outputs, $stop)
    if ($null -ne $Run['RecordCounts']) { $Run.RecordCounts['Dropped'] = $records.Count }
    foreach ($name in $Run.NoiseCounts.Keys) {
        $counts = $Run.NoiseCounts[$name]
        $counts['ByOutput'] = $records.ByRule[$name]
        foreach ($count in $counts['ByOutput'].Values) { $counts['Records'] += $count }
        Add-RunLogField -Run $Run -Label 'Noise rule' -Value (Get-NoiseRuleText -Name $name -Counts $counts)
    }
}
