# SPDX-License-Identifier: 0BSD
# Copyright (C) 2026 by outis
#
# Functions of noctuary, read by noctuary.ps1; not a script to run.

# Stage 3: 3-criticality
# A row's criticality (ADR 0008): the highest of its actions' own level and
# its matches'.

function Get-ActionLevel {
    # A kind of action's own level on the examined host: the cell -Levels
    # ($ActionLevels by Action) gives it for every role the host may still be
    # (-HostRoles); '6 not stated' where they differ, where a role has none,
    # or where the action has no row. With no role told, a level for every
    # role alone holds. Pure.
    param([string]$Action, $Levels, [string[]]$HostRoles)
    if (-not $Levels.ContainsKey($Action)) { return '6 not stated' }
    $roles = $HostRoles
    if ($null -eq $roles -or $roles.Count -eq 0) { $roles = [string[]]@('') }
    $level = $null
    foreach ($role in $roles) {
        $given = $null
        foreach ($row in $Levels[$Action]) {
            if (Test-RoleApplies -Roles $row['Roles'] -HostRoles $role) { $given = $row['Criticality']; break }
        }
        if ($null -eq $given -or ($null -ne $level -and $given -cne $level)) { return '6 not stated' }
        $level = $given
    }
    return $level
}

function Get-RowCriticality {
    # A row's cell: its own level, the highest of its actions' and
    # '6 not stated' where one of those is; raised, never lowered, by a match
    # of a higher one. The cells compare as text, the highest first. Pure.
    param([hashtable]$Row, $Levels, [string[]]$HostRoles)
    $criticality = $null
    foreach ($action in $Row['Actions']) {
        $given = Get-ActionLevel -Action $action -Levels $Levels -HostRoles $HostRoles
        if ($given -ceq '6 not stated') { $criticality = $given; break }
        if ($null -eq $criticality -or [string]::CompareOrdinal($given, $criticality) -lt 0) { $criticality = $given }
    }
    foreach ($match in $Row['Matches']) {
        if ([string]::CompareOrdinal($match['Criticality'], $criticality) -lt 0) { $criticality = $match['Criticality'] }
    }
    return $criticality
}

function Invoke-RowCriticality {
    # The step 'rating the rows': each row's Criticality, and run.log's count
    # of rows at each level. Rows alike in their actions and their matches'
    # levels are rated once. With no row, nothing to rate or to log.
    param([hashtable]$Run)
    if ($Run.Rows.Count -eq 0) { return }
    $levels = Group-TableRow -Rows $ActionLevels -Field 'Action'
    $hostRoles = [string[]]$Run.HostFacts['Roles']
    $rated = [System.Collections.Generic.Dictionary[string, string]]::new()
    $counts = [System.Collections.Generic.Dictionary[string, int]]::new()
    foreach ($level in $CriticalityLevels) { $counts[$level] = 0 }
    foreach ($row in $Run.Rows) {
        $key = $row['Actions'] -join "`n"
        foreach ($match in $row['Matches']) { $key += "`t" + $match['Criticality'] }
        if (-not $rated.ContainsKey($key)) { $rated[$key] = Get-RowCriticality -Row $row -Levels $levels -HostRoles $hostRoles }
        $row['Criticality'] = $rated[$key]
        $counts[$rated[$key]]++
    }
    $lines = foreach ($level in $CriticalityLevels) { $level + ': ' + (Format-Count $counts[$level]) }
    Write-RunLogField 'Criticality' ($lines -join "`n")
}
