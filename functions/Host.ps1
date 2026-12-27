# SPDX-License-Identifier: 0BSD
# Copyright (C) 2026 by outis
#
# Functions of noctuary, read by noctuary.ps1; not a script to run.

# Stage 2: 2-host
# An action that crosses hosts (ADR 0011). The examined host's side is what
# the traces of the row's records say. What names the other side is what
# $FieldRoles says of the records' fields, each value as the record gives it,
# with no name looked up and no two forms of a name read as one.

function Get-HostValueMeaning {
    # What a value of a field says of the host it names: 'no value',
    # 'examined host', or '' for a host under that value. A field written
    # empty names nothing; any other value says something else only where
    # $SpecialValues does so for a kind the record is of, compared exactly.
    param([string[]]$Kinds, [string]$Field, [string]$Value, $SpecialValues)
    if ($Value.Length -eq 0) { return 'no value' }
    foreach ($kind in $Kinds) {
        if (-not $SpecialValues.ContainsKey($kind)) { continue }
        foreach ($special in $SpecialValues[$kind]) {
            if ($special['Field'] -ceq $Field -and [string]::Equals($special['Value'], $Value, [StringComparison]::Ordinal)) { return $special['Means'] }
        }
    }
    return ''
}

function Test-OwnHostName {
    # Whether a name is the examined host's own: the host facts' Name, that
    # name as its computer account has it, with a $ after it, or localhost,
    # which every host calls itself (RFC 6761); without case.
    param([string]$Name, $HostName)
    if ([string]::Equals($Name, 'localhost', [StringComparison]::OrdinalIgnoreCase)) { return $true }
    if ([string]::IsNullOrEmpty($HostName)) { return $false }
    return [string]::Equals($Name, $HostName, [StringComparison]::OrdinalIgnoreCase) -or
        [string]::Equals($Name, $HostName + '$', [StringComparison]::OrdinalIgnoreCase)
}

function Test-FieldNamesOtherHost {
    # Whether a record's field names a host other than the examined one: what
    # a role with OtherHostIn holds under.
    param([hashtable]$Record, [string]$Field, $SpecialValues, $HostName)
    if (-not $Record['Fields'].ContainsKey($Field)) { return $false }
    foreach ($value in $Record['Fields'][$Field]) {
        if ((Get-HostValueMeaning -Kinds $Record['Kinds'] -Field $Field -Value $value -SpecialValues $SpecialValues) -cne '') { continue }
        if (-not (Test-OwnHostName -Name $value -HostName $HostName)) { return $true }
    }
    return $false
}

function Add-HostSideValue {
    # Puts what one record's host fields name on the side each field's role
    # gives (-Sides: 'source' and 'destination', as Get-RowHost makes them).
    # A port is no part of a side. -Brings: the fields a cross-reference takes
    # from the record, $null for a record of the row's own. A cross-referenced
    # value adds a name or an address and nothing else: it makes no action
    # cross hosts, and takes no crossing away.
    param([hashtable]$Sides, [hashtable]$Record, $Brings, $FieldRoles, $SpecialValues, $HostName)
    foreach ($kind in $Record['Kinds']) {
        if (-not $FieldRoles.ContainsKey($kind)) { continue }
        foreach ($role in $FieldRoles[$kind]) {
            $field = $role['Field']
            if ($role['Party'] -cne 'host' -or $role['Form'] -ceq 'port' -or -not $Record['Fields'].ContainsKey($field)) { continue }
            if ($null -ne $Brings -and $Brings -cnotcontains $field) { continue }
            if ($role['OtherHostIn'] -cne '' -and
                -not (Test-FieldNamesOtherHost -Record $Record -Field $role['OtherHostIn'] -SpecialValues $SpecialValues -HostName $HostName)) { continue }
            $side = $Sides[$role['Side']]
            foreach ($value in $Record['Fields'][$field]) {
                $meaning = Get-HostValueMeaning -Kinds $Record['Kinds'] -Field $field -Value $value -SpecialValues $SpecialValues
                if ($meaning -ceq 'no value') { continue }
                if ($meaning -ceq 'examined host') {
                    if ($null -eq $Brings) { $side['SaysExaminedHost'] = $true }
                    continue
                }
                $written = $value
                # <IPv4>:<port>, as RdpCoreTS 131 writes its ClientIP on TCP
                # (inferred): the address. Any other form stays whole.
                if ($role['Form'] -ceq 'address and port') { $written = $value -creplace '^([0-9]{1,3}(?:\.[0-9]{1,3}){3}):[0-9]+\z', '$1' }
                if ($null -eq $Brings) {
                    $isOwnName = $role['Form'] -ceq 'name' -and (Test-OwnHostName -Name $value -HostName $HostName)
                    if ($isOwnName) { $side['NamesOwnName'] = $true } else { $side['NamesOtherHost'] = $true }
                    if ($role['Form'] -cne 'name') { $side['GivesAddress'] = $true }
                }
                $list = $side['Addresses']
                if ($role['Form'] -ceq 'name') { $list = $side['Names'] }
                # Each distinct value once: List.Contains compares ordinally.
                if (-not $list.Contains($written)) { $list.Add($written) }
            }
        }
    }
}

function Test-ClientRelease {
    # Whether a release, by its name in $ReadableReleases, is a client edition;
    # $false for '', not known. Pure.
    param([string]$Release)
    return $Release -cne '' -and -not $Release.StartsWith('Windows Server ', [StringComparison]::Ordinal)
}

function Get-RowHost {
    # Whether a row's action crosses hosts, which side the examined host is,
    # and what Host gives for the other side: @{ ExaminedSide; OtherSide;
    # Caveats }. Both '' for an action on the examined host alone; OtherSide
    # '?' where the action crosses hosts and nothing names the other side.
    # -FieldRoles, -SpecialValues: by RecordKind (Group-TableRow). Pure.
    param([hashtable]$Row, $FieldRoles, $SpecialValues, [hashtable]$HostFacts)
    $onOneHost = @{ ExaminedSide = ''; OtherSide = ''; Caveats = $NoStrings }

    # The foundational records' traces: a side one states, the first in the
    # row's order, else 'either'. A domain controller stands as the
    # destination of the host that asked it. A client edition can never be one:
    # local. 'domain controller or local' is told by the host's role alone.
    $statedSide = ''
    $eitherSide = $false
    $roleNotTold = $false # whether a record's side waits on a role that is not told
    foreach ($trace in $Row['Traces']) {
        if ($trace['Part'] -cne 'foundational' -or $trace['Side'] -cin 'local', 'no domain controller') { continue }
        if ($trace['Side'] -ceq 'either') { $eitherSide = $true; continue }
        $side = $trace['Side']
        if ($side -clike 'domain controller*' -and (Test-ClientRelease -Release $HostFacts['Release'])) { continue }
        if ($side -ceq 'domain controller or local') {
            if ($HostFacts['Roles'] -cnotcontains 'domain controller') { continue }
            if ($HostFacts['Roles'].Count -gt 1) { $roleNotTold = $true; continue }
            $side = 'domain controller'
        }
        if ($statedSide -cne '') { continue }
        $statedSide = $side
        if ($statedSide -ceq 'domain controller') { $statedSide = 'destination' }
    }
    if ($statedSide -ceq '' -and -not $eitherSide) {
        if ($roleNotTold) {
            $onOneHost['Caveats'] = [string[]]@('host: not determined whether the examined host is a domain controller, so not whether the group is a domain''s or its own')
        }
        return $onOneHost
    }

    $sides = @{}
    foreach ($sideName in 'source', 'destination') {
        $sides[$sideName] = @{
            Names = [System.Collections.Generic.List[string]]::new()     # as written, each once
            Addresses = [System.Collections.Generic.List[string]]::new() # the same
            SaysExaminedHost = $false # a value of the row's own records says this side is the examined host
            NamesOwnName     = $false # one gives the examined host's own name
            NamesOtherHost   = $false # one gives another name, or an address
            GivesAddress     = $false # one gives an address
        }
    }
    $hostName = $HostFacts['Name']
    foreach ($record in $Row['Records']) {
        Add-HostSideValue -Sides $sides -Record $record -Brings $null -FieldRoles $FieldRoles -SpecialValues $SpecialValues -HostName $hostName
    }
    foreach ($reference in $Row['CrossReferences']) {
        Add-HostSideValue -Sides $sides -Record $reference['Record'] -Brings $reference['Brings'] -FieldRoles $FieldRoles -SpecialValues $SpecialValues -HostName $hostName
    }

    $examinedSide = ''
    $ownNameAlone = $false # the examined host's own name is all that names the other side
    $decidingAddress = ''  # the address in the host facts that alone says which side it is
    $source = $sides['source']
    $destination = $sides['destination']
    if ($statedSide -cne '') {
        $other = $destination
        if ($statedSide -ceq 'destination') { $other = $source }
        if (-not $other['SaysExaminedHost']) {
            $ownNameAlone = $other['NamesOwnName'] -and -not $other['NamesOtherHost']
            if (-not $ownNameAlone) { $examinedSide = $statedSide }
        }
    } elseif ($source['GivesAddress'] -and $destination['GivesAddress'] -and -not $source['SaysExaminedHost'] -and -not $destination['SaysExaminedHost']) {
        # 'either', an address on each side, as a packet's two ends: only the
        # examined host's own addresses can say which end it is. It held them
        # at some time, not necessarily then, so the row says what decided.
        $atSource = @($source['Addresses'] | Where-Object { $HostFacts['Addresses'] -contains $_ })
        $atDestination = @($destination['Addresses'] | Where-Object { $HostFacts['Addresses'] -contains $_ })
        if (($atSource.Count -gt 0) -eq ($atDestination.Count -gt 0)) {
            return @{ ExaminedSide = ''; OtherSide = ''; Caveats = [string[]]@('host: the record gives an address on each side and not which is the examined host''s') }
        }
        $examinedSide = 'destination'
        if ($atSource.Count -gt 0) { $examinedSide = 'source' }
        $decidingAddress = @($atSource + $atDestination)[0]
    } elseif ($source['NamesOtherHost'] -and -not $source['SaysExaminedHost']) {
        # 'either': the side whose values name another host is the other one.
        # Where both do, the source is taken: the destination's names can be
        # the recording host's own in a form not known to be its own.
        $examinedSide = 'destination'
    } elseif ($destination['NamesOtherHost'] -and -not $destination['SaysExaminedHost']) {
        $examinedSide = 'source'
    } else {
        # The source's name alone: Windows writes the recording host's own
        # name as a destination's (a 4624's WorkstationName for logon types 2
        # by User32, 7, 10 and 11: inferred, client Windows 11 25H2 and Server
        # 2022), so that one shows no other side.
        $ownNameAlone = $source['NamesOwnName'] -and -not $source['NamesOtherHost'] -and -not $source['SaysExaminedHost']
    }
    if ($ownNameAlone) {
        return @{ ExaminedSide = ''; OtherSide = ''; Caveats = [string[]]@('host: the other side is named only by the examined host''s own name; taken as the examined host') }
    }
    if ($examinedSide -ceq '') { return $onOneHost }

    $otherSideName = 'source'
    if ($examinedSide -ceq 'source') { $otherSideName = 'destination' }
    $other = $sides[$otherSideName]
    $caveats = [System.Collections.Generic.List[string]]::new()
    $parts = [System.Collections.Generic.List[string]]::new()
    if ($other['Names'].Count -gt 0) { $parts.Add($other['Names'] -join ', ') }
    if ($other['Addresses'].Count -gt 0) { $parts.Add('(' + ($other['Addresses'] -join ', ') + ')') }
    $otherSide = $parts -join ' '
    if ($otherSide.Length -eq 0) {
        $otherSide = '?'
        $caveats.Add('host: the {} is not named by the record'.Replace('{}', $otherSideName))
    }
    if ($decidingAddress.Length -gt 0) {
        $caveats.Add('host: the examined host is taken to be the side of {}, which it held at some time'.Replace('{}', $decidingAddress))
    }
    # One caveat a row, naming the first such address; a field for a host's name
    # can hold one too.
    foreach ($address in @($other['Addresses']) + @($other['Names'])) {
        if ($HostFacts['Addresses'] -contains $address) {
            $caveats.Add('host: the examined host held {} at some time; that side may be the examined host'.Replace('{}', $address))
            break
        }
    }
    if ($null -eq $hostName) { $caveats.Add('host: the examined host''s name was not determined') }
    return @{ ExaminedSide = $examinedSide; OtherSide = $otherSide; Caveats = $caveats.ToArray() }
}

function Invoke-RowHost {
    # Writes each row's ExaminedSide, OtherSide and their caveats.
    param([hashtable]$Run)
    $fieldRolesByKind = Group-TableRow -Rows $FieldRoles -Field 'RecordKind'
    $specialValuesByKind = Group-TableRow -Rows $SpecialValues -Field 'RecordKind'
    foreach ($row in $Run['Rows']) {
        $found = Get-RowHost -Row $row -FieldRoles $fieldRolesByKind -SpecialValues $specialValuesByKind -HostFacts $Run['HostFacts']
        $row['ExaminedSide'] = $found['ExaminedSide']
        $row['OtherSide'] = $found['OtherSide']
        foreach ($caveat in $found['Caveats']) { Add-RowCaveat -Row $row -Caveat $caveat }
    }
}
