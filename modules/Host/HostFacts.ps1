# SPDX-License-Identifier: 0BSD
# Copyright (C) 2026 by outis
#
# Functions of noctuary, read by noctuary.ps1; not a script to run.

# Change 1-host-facts: the examined host's facts, from the registry values
# RECmd gave ($Run.HiveRecords), and a time converted by the host's zone.
# What each value holds: the knowledge base, inferred bar where a
# function says otherwise, mostly from Windows 10 and 11 and Windows Server
# 2022. A fact is a hashtable: Text, what the outputs show; Data, what later
# steps read, $null where it is not determined, bar the host role's, which
# holds the roles it may still be ($null only where two hives differ: the set's
# Roles and RoleRestsOn are what to read); Short, the text in few words, for the
# display, with no reason where it is not determined; Notes, what goes with it;
# AlsoCompared, what else two hives must give alike for the fact to be one.

# Change 1-host-facts.
# The first build of Windows 11, whose ProductName says Windows 10 (the
# knowledge base, inferred: 22000 is Windows 11 21H2).
$FirstWindows11Build = 22000

# What each fact is called where no control set can be read, or no hive.
$HostFactLabels = @('Host name', 'Host release', 'Host zone', 'Host role', 'Host domain', 'Host Entra ID', 'Host MDM', 'Host addresses', 'Host MAC addresses')

# The services a host is enrolled in device management with, by the ProviderID
# an enrolment's key has (the knowledge base, inferred): what an
# output calls it. Any other is called by its ProviderID.
$ManagementServices = @{
    'MS DM Server'      = 'Microsoft Intune'
    'MAM SyncML Server' = 'MAM SyncML Server (apps alone)'   # by its name it manages apps, not the host
}

# The entries of Enrollments that Windows 11 25H2 has of its own with a
# ProviderID, on a host no service manages: each entry's GUID and its ProviderID
# (the knowledge base, inferred). An entry with both is no enrolment.
$WindowsOwnEnrolments = @{
    '8345CBE6-CEFC-462A-8219-78F3FC0377C1' = 'Deploy Authority'
    'C429BE2D-071B-4E13-B616-4141C334ECDF' = 'Cloud Authority'
    'E17005D5-A50E-4E57-BE94-1D4FA69C6F93' = 'Local Authority'
}

# How the name begins that stands in an enrolment where no user made it.
$EnrolmentPlaceholder = 'fooUser@'

# The network adapter class, whose entries tell a physical adapter from a virtual one.
$AdapterClass = '{4d36e972-e325-11ce-bfc1-08002be10318}'

function Get-HostFactSet {
    # The examined host's facts from every hive read. The SYSTEM hives of the
    # first host basis present give them (ADR 0002); where several stand
    # equal, only what all of them give is stated. A hive of a previous
    # installation (Windows.old) gives none, nor does a user's. With no SYSTEM
    # hive, -LogHostName, the name in the collector's log, is the host's: ''
    # where no log is tied to the input by its hash. Pure.
    param([object[]]$Readings, [object[]]$Records, [string]$LogHostName = '')
    $hives = @(foreach ($reading in $Readings) {
        if ($reading.Alone -or $reading.File.Installation -ceq 'previous') { continue }
        $name = $reading.File.StoredName.Substring($reading.File.StoredName.LastIndexOf('/') + 1)
        if (@('System', 'Software', 'Security') -ccontains (Get-HiveKind -Name $name)) { Get-HostHive -Reading $reading -Records $Records }
    })
    $systems = @($hives | Where-Object { $_.Kind -eq 'SYSTEM' })
    $rank = $systems | ForEach-Object { $_.Rank } | Sort-Object | Select-Object -First 1
    $chosen = @($systems | Where-Object { $_.Rank -eq $rank })
    $placed = @('a SYSTEM hive in the collection', 'a SYSTEM hive beside the collection', 'a SYSTEM hive among the loose files')
    $basis = 'not determined (no SYSTEM hive was read)'
    if ($chosen.Count -gt 0) { $basis = $placed[$rank] }
    $otherBases = @(foreach ($system in $systems | Where-Object { $_.Rank -ne $rank } | Sort-Object { $_.Rank }, { $_.InputPath }) {
        @{ Name = (Get-HostNameFact -System $system).Text; RestsOn = '{0}: {1}' -f $placed[$system.Rank], $system.InputPath }
    })

    $sets = @(foreach ($system in $chosen) { Get-HostFactOfHive -System $system -Hives $hives })
    if ($sets.Count -eq 0) { $sets = @(Get-HostFactOfHive -System $null -Hives $hives) }
    $facts = $sets[0].Facts
    if ($sets.Count -gt 1) {
        $facts = [ordered]@{}
        foreach ($label in $HostFactLabels) { $facts[$label] = Join-HostFact -Facts @($sets | ForEach-Object { $_.Facts[$label] }) }
    }

    $logBasis = 'the collector''s log, tied by its hash'
    if ($LogHostName -ne '') {
        if ($chosen.Count -gt 0) {
            $otherBases += @{ Name = $LogHostName; RestsOn = $logBasis }
        } else {
            $basis = $logBasis
            $facts['Host name'] = New-HostFact -Text $LogHostName -Data $LogHostName -Notes 'from the collector''s log: the machine it ran on (at most 15 characters)'
        }
    }

    $role = Get-HostRoleSet -Facts @($sets | ForEach-Object { $_.Facts['Host role'] })
    # Hives that differ may still leave a server's roles alone: its note stays.
    if ($role.Roles -cnotcontains 'workstation') {
        $facts['Host role'].Notes = @($sets | ForEach-Object { $_.Facts['Host role'].Notes } | Select-Object -Unique)
    }
    # Of several hives of equal standing, what each that tells gives.
    $services = $null
    foreach ($set in $sets) {
        if ($null -eq $set.ServicesAsSet) { continue }
        if ($null -eq $services) { $services = $set.ServicesAsSet } else { $services = @($services | Where-Object { $set.ServicesAsSet -ccontains $_ }) }
    }
    $startedAutomatically = $null
    foreach ($set in $sets) {
        if ($null -eq $set.AutomaticServicesAsSet) { continue }
        if ($null -eq $startedAutomatically) { $startedAutomatically = $set.AutomaticServicesAsSet }
        else { $startedAutomatically = @($startedAutomatically | Where-Object { $set.AutomaticServicesAsSet -ccontains $_ }) }
    }
    $servicesReason = ''
    if ($null -eq $services) { $servicesReason = $sets[0].ServicesReason }
    $systemRoot = $sets[0].SystemRoot
    foreach ($set in $sets) { if ($set.SystemRoot -ne $systemRoot) { $systemRoot = $null } }

    $name = $facts['Host name'].Data
    $given = 'no name'
    if ($null -ne $name) { $given = $name }
    $warnings = @(foreach ($system in $systems) {
        $itsName = (Get-HostNameFact -System $system).Data
        if ($null -ne $itsName -and $itsName -ne $name) {
            'the SYSTEM hive {0} names the host {1}; the host facts give {2}' -f $system.InputPath, $itsName, $given
        }
    })
    # The log's is a computer name, cut to 15 characters.
    if ($LogHostName -ne '' -and $null -ne $name -and $LogHostName -ne $name.Substring(0, [Math]::Min(15, $name.Length))) {
        $warnings += 'the collector''s log names the host {0}; the host facts give {1}' -f $LogHostName, $given
    }
    $usedHives = @($hives | Where-Object { $path = $_.InputPath; @($sets | Where-Object { [Array]::IndexOf([string[]]$_.HivePaths, $path) -ge 0 }).Count -gt 0 })
    return @{
        Name       = $name                               # string, or $null where not determined
        NameReason = $facts['Host name'].Reason          # why Name is $null, else ''
        Basis      = $basis                              # the host basis
        OtherBases = $otherBases                         # each other one there: @{ Name; RestsOn }, the name it gives, or why none
        Zone       = $facts['Host zone'].Data            # for src\HostZone.cs (New-HostZone), or $null
        ZoneReason = $facts['Host zone'].Reason          # why Zone is $null, else ''
        Roles      = $role.Roles                         # string[], each of $HostRoleWords the host may still be, never empty
        RoleText   = $facts['Host role'].Text            # the role as an output shows it
        RoleRestsOn = $role.RestsOn                      # string[], the statements of $HostRoleTests that held
        SystemRoot = $systemRoot                         # its Windows folder, or $null where not read or not alike
        ProgramFiles = (Get-ProgramFolder -Records $Records -ValueName 'ProgramFilesDir')          # its Program Files folder and the
        ProgramFilesX86 = (Get-ProgramFolder -Records $Records -ValueName 'ProgramFilesDir (x86)') # 32-bit one, or $null as above
        ServicesAsSet = $services                        # each service of $ServiceFiles that runs the file Windows sets for it, or $null
        AutomaticServicesAsSet = $startedAutomatically      # each of $AutomaticServices that starts automatically with a clean install's files, or $null
        ServicesReason = $servicesReason                 # why those two are $null, else ''
        Domain     = $facts['Host domain'].Data          # @{ Joined; DnsName; ShortName; Sid }, or $null
        Addresses  = [string[]]@($facts['Host addresses'].Data | Where-Object { $null -ne $_ }) # IPv4, each held at some time
        Facts      = $facts                              # each fact whole, by its label in $HostFactLabels
        Hives      = $usedHives                          # the hives they rest on (Get-HostHive), their caveats and problems in Notes
        Warnings   = $warnings                           # lines for the Warnings section: a hive that names another host
    }
}

function Get-HostHive {
    # One hive's values by key path and name, from its replayed reading where
    # it has one, else its only one; BeforeLogs, those only the hive file
    # alone holds. A deleted value is no fact's, nor is one read for
    # something else ($RecordUses). Rank: the host basis the hive is (0 in the
    # collection, 1 beside it, 2 loose). Pure.
    param([hashtable]$Reading, [object[]]$Records)
    $file = $Reading.File
    $rank = 2
    if ($null -ne $file.HostPath) { $rank = 0 } elseif ($file.Beside) { $rank = 1 }
    $notes = @()
    if ($null -ne $Reading.Caveat) { $notes += $Reading.Caveat }
    $notes += @($Reading.Problems | ForEach-Object { 'problem: {0}' -f $_ })
    $hive = @{
        Kind       = $file.StoredName.Substring($file.StoredName.LastIndexOf('/') + 1).ToUpperInvariant()
        Folder     = $file.StoredName.Substring(0, $file.StoredName.LastIndexOf('/') + 1)
        InputPath  = $file.InputPath
        Rank       = $rank
        Notes      = $notes
        ControlSet = $null # a SYSTEM hive's current one: its name, or $null where not known
        Values     = (New-Object 'System.Collections.Specialized.OrderedDictionary' -ArgumentList ([System.StringComparer]::OrdinalIgnoreCase))
        BeforeLogs = (New-Object 'System.Collections.Specialized.OrderedDictionary' -ArgumentList ([System.StringComparer]::OrdinalIgnoreCase))
    }
    $readForElse = @($RecordUses | Where-Object { $_['Tool'] -ceq 'RECmd' } | ForEach-Object { $_['Table'] })
    foreach ($record in $Records) {
        if (-not [object]::ReferenceEquals($record.File, $file) -or $record.Values['Deleted'] -or $readForElse -ccontains $record.Values['Category']) { continue }
        $values = $hive.BeforeLogs
        if ($null -ne $Reading.Output -and $record.OutputFile -eq $Reading.Output.OutputFile) { $values = $hive.Values }
        # The root key's own name comes first: ROOT\Select.
        $keyPath = $record.Values['KeyPath']
        $values[('{0}|{1}' -f $keyPath.Substring($keyPath.IndexOf('\') + 1), $record.Values['ValueName'])] =
            ConvertTo-OneLineText -Text $record.Values['ValueData']
    }
    if ($hive.Kind -eq 'SYSTEM') {
        $current = Get-CurrentControlSet -System $hive
        $hive.ControlSet = $current.Name
        $hive.Notes += $current.Notes
    }
    return $hive
}

function Get-CurrentControlSet {
    # The control set a SYSTEM hive's facts are read from, as @{ Name; Notes }:
    # the one Select's Current names. Whether that was the one in use is in
    # conflict (one run set Current by hand), and which one was where it names
    # none there is not held: then the only one there, said so, or none. Pure.
    param([hashtable]$System)
    $sets = @($System.Values.Keys | ForEach-Object { ($_ -split '[\\|]')[0] } | Where-Object { $_ -match '^ControlSet\d{3}$' } | Sort-Object -Unique)
    $current = Get-ValueText -Hive $System -Place 'Select|Current'
    if ($current -match '^\d{1,3}$' -and $sets -contains ('ControlSet{0:D3}' -f [int]$current)) {
        return @{ Name = 'ControlSet{0:D3}' -f [int]$current; Notes = @() }
    }
    if ($current -match '^\d+$') { $current += ', a control set not there' }
    if ($sets.Count -eq 1) { return @{ Name = $sets[0]; Notes = @('Select\Current: {0}; read: {1}, the only one there' -f $current, $sets[0]) } }
    $there = 'none'
    if ($sets.Count -gt 1) { $there = $sets -join ', ' }
    return @{ Name = $null; Notes = @('Select\Current: {0}; control sets there: {1}' -f $current, $there) }
}

function Get-ValueText {
    # A value as a line shows it: its data, 'empty' or 'not there'. An empty
    # one is never said to be none: data zeroed by damage reads so too, with
    # no line from RECmd (the project's round 0.4.3). Pure.
    param([hashtable]$Hive, [string]$Place)
    if ($null -eq $Hive -or -not $Hive.Values.Contains($Place)) { return 'not there' }
    if ($Hive.Values[$Place] -eq '') { return 'empty' }
    return $Hive.Values[$Place]
}

function Get-ValueData {
    # A value's data, or $null where it is empty or not there. Pure.
    param([hashtable]$Hive, [string]$Place)
    if ($null -eq $Hive -or -not $Hive.Values.Contains($Place) -or $Hive.Values[$Place] -eq '') { return $null }
    return $Hive.Values[$Place]
}

function New-HostFact {
    # A host fact. Text: the fact as a line shows it; without it the fact is
    # not determined, for the Reason. Reason: why Data is $null, or tells no
    # role (Get-HostRole), else ''. Short: '' where Text is short enough.
    # AlsoCompared: what else must agree between hives of equal standing. Pure.
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '',
        Justification = 'Makes a hashtable in memory; changes nothing outside it.')]
    param([string]$Text = '', $Data, [string[]]$Notes = @(), [string]$AlsoCompared = '', [string]$Reason = '', [string]$Short = '')
    if ($Text -eq '') {
        $Text = 'not determined ({0})' -f $Reason
        $Short = $HostFactNotDetermined
    }
    if ($Short -eq '') { $Short = $Text }
    return @{ Text = $Text; Short = $Short; Data = $Data; Reason = $Reason; Notes = @($Notes | Where-Object { "$_" -ne '' }); AlsoCompared = $AlsoCompared }
}

function Join-HostFact {
    # One fact of several hives of equal standing: the first's where all give
    # the same, letter case aside, with the notes of each; else not
    # determined. Pure.
    param([object[]]$Facts)
    $given = @($Facts | ForEach-Object { '{0}|{1}' -f $_.Text, $_.AlsoCompared } | Sort-Object -Unique)
    if ($given.Count -eq 1) {
        $fact = $Facts[0].Clone()
        $fact.Notes = @($Facts | ForEach-Object { $_.Notes } | Select-Object -Unique)
        return $fact
    }
    return (New-HostFact -Reason ('{0} SYSTEM hives of equal standing differ' -f $Facts.Count))
}

function Get-HostFactOfHive {
    # The facts one SYSTEM hive gives, with the SOFTWARE and SECURITY hives
    # that go with it: those in its folder, else the only one of the input.
    # Returns @{ Facts; HivePaths; SystemRoot; ServicesAsSet; AutomaticServicesAsSet; ServicesReason },
    # the last two as Get-HostFactSet gives them. With no SYSTEM hive, or none
    # of its control sets known to be the current one, what rests on one is
    # not determined. Pure.
    param([hashtable]$System, [object[]]$Hives)
    $companions = @{}
    foreach ($kind in @('SOFTWARE', 'SECURITY')) {
        $ofKind = @($Hives | Where-Object { $_.Kind -eq $kind })
        $inFolder = @($ofKind | Where-Object { $null -ne $System -and $_.Folder -eq $System.Folder })
        $companions[$kind] = $null
        if ($inFolder.Count -gt 0) { $companions[$kind] = $inFolder[0] } elseif ($ofKind.Count -eq 1) { $companions[$kind] = $ofKind[0] }
    }
    $facts = [ordered]@{}
    $why = $null
    if ($null -eq $System) { $why = 'no SYSTEM hive was read' } elseif ($null -eq $System.ControlSet) { $why = 'which control set was current is not known' }
    foreach ($label in $HostFactLabels) { $facts[$label] = New-HostFact -Reason $why }
    $services = $null
    $startedAutomatically = $null
    $facts['Host release'] = Get-HostReleaseFact -Software $companions['SOFTWARE']
    $facts['Host MDM'] = Get-EnrolmentFact -Software $companions['SOFTWARE']
    $release = Get-ReadableReleaseName -Release $facts['Host release'].Data
    $facts['Host role'] = Get-HostRole -System $System -Security $companions['SECURITY'] -Tests $HostRoleTests `
        -Release $release
    if ($null -eq $why) {
        $facts['Host name'] = Get-HostNameFact -System $System
        $facts['Host zone'] = Get-HostZoneFact -System $System -Software $companions['SOFTWARE']
        $facts['Host domain'] = Get-HostDomainFact -System $System -Security $companions['SECURITY']
        $facts['Host Entra ID'] = Get-EntraJoinFact -System $System -Domain $facts['Host domain'].Data
        $facts['Host addresses'] = Get-HostAddressFact -System $System
        $facts['Host MAC addresses'] = Get-MacAddressFact -System $System
        $services = @(Get-ServiceAsSet -System $System -Files $ServiceFiles -Release $release)
        $startedAutomatically = @(Get-AutomaticServiceAsSet -System $System -Files $AutomaticServices -Release $release)
    }
    $used = @(@($System, $companions['SOFTWARE'], $companions['SECURITY']) | Where-Object { $null -ne $_ } | ForEach-Object { $_.InputPath })
    return @{
        Facts = $facts; HivePaths = $used; SystemRoot = (Get-HostSystemRoot -Software $companions['SOFTWARE'])
        ServicesAsSet = $services; AutomaticServicesAsSet = $startedAutomatically; ServicesReason = [string]$why
    }
}

function Get-ServiceAsSet {
    # The services of -Files ($ServiceFiles) that a SYSTEM hive has as Windows
    # sets them on -Release: ImagePath and ServiceDll, each whole and in its
    # place, letter case aside. On a release no row names, '' too, the values of
    # any release will do. A service with no key, or with any other value, is
    # none of them. It is what the hive says of the current installation as it
    # was collected; not that the file there is Windows' own. Pure.
    param([hashtable]$System, [object[]]$Files, [string]$Release)
    $rows = @($Files | Where-Object { $_['Releases'] -ccontains $Release })
    if ($rows.Count -eq 0) { $rows = $Files }
    foreach ($row in $rows) {
        $key = '{0}\Services\{1}' -f $System.ControlSet, $row['Service']
        if ((Test-ServiceValue -Hive $System -Place ($key + '|ImagePath') -Expected $row['ImagePath']) -and
            (Test-ServiceValue -Hive $System -Place ($key + '\Parameters|ServiceDll') -Expected $row['ParametersDll']) -and
            (Test-ServiceValue -Hive $System -Place ($key + '|ServiceDll') -Expected $row['KeyDll'])) { $row['Service'] }
    }
}

function Get-AutomaticServiceAsSet {
    # The services of -Files ($AutomaticServices) that a SYSTEM hive starts
    # automatically (Start 2) with the files clean installs of -Release have:
    # ImagePath and ServiceDll, each whole, letter case aside. A ServiceDll
    # stands below Parameters, on the key itself, or on both, the same there.
    # None on a release no row names. As Get-ServiceAsSet, what the hive says
    # as it was collected. Pure.
    param([hashtable]$System, [object[]]$Files, [string]$Release)
    foreach ($row in $Files) {
        if ($row['Releases'] -cnotcontains $Release) { continue }
        $key = '{0}\Services\{1}' -f $System.ControlSet, $row['Service']
        if (-not (Test-ServiceValue -Hive $System -Place ($key + '|Start') -Expected '2')) { continue }
        if (-not (Test-ServiceValue -Hive $System -Place ($key + '|ImagePath') -Expected $row['ImagePath'])) { continue }
        $dllPlaces = @(($key + '\Parameters|ServiceDll'), ($key + '|ServiceDll') | Where-Object { $System.Values.Contains($_) })
        if (($dllPlaces.Count -gt 0) -ne ($row['ServiceDll'] -cne '')) { continue }
        $others = @($dllPlaces | Where-Object { -not (Test-ServiceValue -Hive $System -Place $_ -Expected $row['ServiceDll']) })
        if ($others.Count -eq 0) { $row['Service'] }
    }
}

function Test-ServiceValue {
    # Whether a hive holds -Expected at a place, letter case aside; '': no value
    # there. <version> in it stands for four numbers with a dot between two. Pure.
    param([hashtable]$Hive, [string]$Place, [string]$Expected)
    if ($Expected -ceq '') { return -not $Hive.Values.Contains($Place) }
    if (-not $Hive.Values.Contains($Place)) { return $false }
    $pattern = [regex]::Escape($Expected).Replace([regex]::Escape('<version>'), '[0-9]+(\.[0-9]+){3}')
    return [regex]::IsMatch($Hive.Values[$Place], '\A' + $pattern + '\z', 'IgnoreCase, CultureInvariant')
}

function Get-HostNameFact {
    # The name: Tcpip's Hostname, whole, in its own letter case, and until a
    # restart the name before a rename; where that is empty or not there,
    # ComputerName, in upper case and cut to 15 characters. Each of the
    # others that gives another name is a note: NV Hostname and ComputerName
    # hold a new name before the restart. Pure.
    param([hashtable]$System)
    if ($null -eq $System.ControlSet) { return (New-HostFact -Reason 'which control set was current is not known') }
    $places = [ordered]@{
        'Hostname'     = '{0}\Services\Tcpip\Parameters|Hostname' -f $System.ControlSet
        'NV Hostname'  = '{0}\Services\Tcpip\Parameters|NV Hostname' -f $System.ControlSet
        'ComputerName' = '{0}\Control\ComputerName\ComputerName|ComputerName' -f $System.ControlSet
    }
    $notes = @()
    $name = Get-ValueData -Hive $System -Place $places['Hostname']
    if ($null -eq $name) {
        $hostnameText = Get-ValueText -Hive $System -Place $places['Hostname']
        $name = Get-ValueData -Hive $System -Place $places['ComputerName']
        if ($null -eq $name) {
            return (New-HostFact -Reason ('Hostname: {0}; ComputerName: {1}' -f $hostnameText, (Get-ValueText -Hive $System -Place $places['ComputerName'])))
        }
        $notes += 'from ComputerName (at most 15 characters, upper case); Hostname: {0}' -f $hostnameText
    }
    $shortName = $name.Substring(0, [Math]::Min(15, $name.Length))
    foreach ($label in @('NV Hostname', 'ComputerName')) {
        $other = Get-ValueText -Hive $System -Place $places[$label]
        if (-not [string]::Equals($other, $name, [StringComparison]::Ordinal) -and -not ($label -eq 'ComputerName' -and $other -eq $shortName)) { $notes += '{0}: {1}' -f $label, $other }
    }
    foreach ($label in $places.Keys) {
        if ($System.BeforeLogs.Contains($places[$label])) {
            $notes += '{0} in the hive without its logs: {1}' -f $label, $System.BeforeLogs[$places[$label]]
        }
    }
    return (New-HostFact -Text $name -Data $name -Notes $notes)
}

function Get-HostReleaseFact {
    # Product, release and build. The release is DisplayVersion's, or where
    # that is not there (before Windows 10 20H2) ReleaseId's. Pure.
    param([hashtable]$Software)
    $key = 'Microsoft\Windows NT\CurrentVersion|'
    $product = Get-ValueData -Hive $Software -Place ($key + 'ProductName')
    $build = Get-ValueData -Hive $Software -Place ($key + 'CurrentBuild')
    if ($null -eq $product -or $build -notmatch '^\d{1,9}$') {
        return (New-HostFact -Reason ('ProductName: {0}; CurrentBuild: {1}' -f
            (Get-ValueText -Hive $Software -Place ($key + 'ProductName')), (Get-ValueText -Hive $Software -Place ($key + 'CurrentBuild'))))
    }
    if ([int]$build -ge $FirstWindows11Build) { $product = $product.Replace('Windows 10', 'Windows 11') }
    $release = Get-ValueData -Hive $Software -Place ($key + 'DisplayVersion')
    if ($null -eq $release) { $release = Get-ValueData -Hive $Software -Place ($key + 'ReleaseId') }
    $revision = Get-ValueData -Hive $Software -Place ($key + 'UBR')
    $text = 'Microsoft {0}' -f $product
    if ($null -ne $release) { $text += ' {0}' -f $release }
    $buildText = $build
    if ($null -ne $revision) { $buildText += '.{0}' -f $revision }
    $data = @{ Product = $product; Release = $release; Build = [int]$build; Revision = $revision
        Edition = (Get-ValueData -Hive $Software -Place ($key + 'EditionID')) }
    $note = ''
    $between = @(Get-ReleaseNeighbour -Release $data)
    if ($between.Count -eq 2) { $note = 'its build lies between {0} and {1}: a time that is UTC on both is expected to be UTC here' -f $between }
    return (New-HostFact -Text ('{0} (build {1})' -f $text, $buildText) -Short $text -Data $data -Notes $note -AlsoCompared $data.Edition)
}

function Get-HostDomainFact {
    # The Active Directory domain, from SECURITY's Policy: PolPrDmS holds its
    # SID, and nothing in no domain; PolPrDmN its short name, or the
    # workgroup's; PolDnDDN its DNS name. No domain is never joined to
    # nothing: Entra ID is a fact of its own. SYSTEM's DNS domain is shown
    # where it is not that name: it can be a suffix set by hand, or a domain
    # just left. Pure.
    param([hashtable]$System, [hashtable]$Security)
    $sidPlace = 'Policy\PolPrDmS|(default)'
    $shortName = ConvertFrom-PolicyName -Bytes (ConvertFrom-HexText (Get-ValueData -Hive $Security -Place 'Policy\PolPrDmN|(default)'))
    $dnsName = ConvertFrom-PolicyName -Bytes (ConvertFrom-HexText (Get-ValueData -Hive $Security -Place 'Policy\PolDnDDN|(default)'))
    $systemDomain = Get-ValueData -Hive $System -Place ('{0}\Services\Tcpip\Parameters|Domain' -f $System.ControlSet)
    $systemNote = $null
    if ($null -ne $systemDomain -and $systemDomain -ne $dnsName) { $systemNote = 'DNS domain in SYSTEM: {0}' -f $systemDomain }
    if ($null -eq $Security -or -not $Security.Values.Contains($sidPlace)) {
        return (New-HostFact -Reason 'PolPrDmS: not there' -Notes $systemNote)
    }
    if ($Security.Values[$sidPlace] -eq '') {
        $workgroup = 'not read'
        if ($null -ne $shortName) { $workgroup = $shortName }
        return (New-HostFact -Text 'in no Active Directory domain' -Data @{ Joined = $false; DnsName = $null; ShortName = $null; Sid = $null } `
            -Notes ('workgroup: {0}' -f $workgroup), $systemNote)
    }
    try {
        $sid = (New-Object System.Security.Principal.SecurityIdentifier -ArgumentList (ConvertFrom-HexText $Security.Values[$sidPlace]), 0).Value
    } catch {
        return (New-HostFact -Reason 'PolPrDmS holds no SID that can be read' -Notes $systemNote)
    }
    $names = @('DNS name not read', 'not read')
    if ($null -ne $dnsName) { $names[0] = $dnsName }
    if ($null -ne $shortName) { $names[1] = $shortName }
    return (New-HostFact -Text ('{0} (short name {1})' -f $names) -Short ('{0} ({1})' -f $names) -Data @{ Joined = $true; DnsName = $dnsName; ShortName = $shortName; Sid = $sid } `
        -Notes $systemNote -AlsoCompared $sid)
}

function Get-EntraJoinFact {
    # A Microsoft Entra ID join, as far as it is held: a subkey of JoinInfo
    # shows one, the keys above it do not; what a join leaves elsewhere, and
    # whether the subkey goes with it, is not held. So never 'not joined'. The
    # tenant by its name, else its ID. UserEmail is whom the device was joined
    # for on a host in no Active Directory domain (-Domain: that fact's Data);
    # in one too, whom it names is not held. Pure.
    param([hashtable]$System, [hashtable]$Domain)
    $key = '{0}\Control\CloudDomainJoin' -f $System.ControlSet
    $joins = @(Get-SubkeyName -Hive $System -Key ($key + '\JoinInfo'))
    if ($joins.Count -eq 0) { return (New-HostFact -Reason 'no JoinInfo subkey; what a join not shown there leaves is not known') }
    $texts = @()
    $shorts = @()
    $notes = @()
    foreach ($join in $joins) {
        $tenant = Get-ValueData -Hive $System -Place ('{0}\JoinInfo\{1}|TenantId' -f $key, $join)
        $user = Get-ValueData -Hive $System -Place ('{0}\JoinInfo\{1}|UserEmail' -f $key, $join)
        $name = $null
        if ($null -ne $tenant) { $name = Get-ValueData -Hive $System -Place ('{0}\TenantInfo\{1}|DisplayName' -f $key, $tenant) }
        if ($null -ne $name) {
            $texts += 'joined: {0} (tenant {1})' -f $name, $tenant
            $shorts += 'joined: {0}' -f $name
        } elseif ($null -ne $tenant) {
            $texts += 'joined: tenant {0}' -f $tenant
            $shorts += 'joined: tenant {0}' -f $tenant
        } else {
            $texts += 'joined (a JoinInfo subkey)'
            $shorts += 'joined'
        }
        if ($null -eq $user) { continue }
        if ($null -ne $Domain -and -not $Domain.Joined) { $notes += 'joined for {0}: not shown to be who uses the host, or who made the join' -f $user }
        else { $notes += 'UserEmail of the join: {0}; whom it names is not known for a host that is, or may be, in an Active Directory domain too' -f $user }
    }
    return (New-HostFact -Text ($texts -join "`n") -Short ($shorts -join "`n") -Data $true -Notes $notes)
}

function Get-SubkeyName {
    # The names of the keys right below a hive's key, of the values read, each
    # once, in order of name. Pure.
    param([hashtable]$Hive, [string]$Key)
    $prefix = $Key + '\'
    return @($Hive.Values.Keys | Where-Object { $_.StartsWith($prefix, [StringComparison]::OrdinalIgnoreCase) } |
            ForEach-Object { ($_.Substring($prefix.Length) -split '[\\|]')[0] } | Sort-Object -Unique)
}

function Get-EnrolmentFact {
    # The host's enrolments in device management: the keys of Enrollments that
    # name a service, ProviderID; Windows has others there of its own, most with
    # none and three with one ($WindowsOwnEnrolments). UPN: whom
    # it was enrolled for. No such key does not show that the host was not
    # enrolled, and one can be left of an enrolment that has ended. Pure.
    param([hashtable]$Software)
    if ($null -eq $Software) { return (New-HostFact -Reason 'no SOFTWARE hive was read') }
    $key = 'Microsoft\Enrollments'
    $texts = @()
    $shorts = @()
    $ownNames = @()
    $namesUser = $false
    foreach ($enrolment in (Get-SubkeyName -Hive $Software -Key $key)) {
        $provider = Get-ValueData -Hive $Software -Place ('{0}\{1}|ProviderID' -f $key, $enrolment)
        if ($null -eq $provider) { continue }
        $user = Get-ValueData -Hive $Software -Place ('{0}\{1}|UPN' -f $key, $enrolment)
        if ($WindowsOwnEnrolments[$enrolment] -ceq $provider) {
            $ownNames += $provider
            continue
        }
        $service = $provider
        $serviceText = $provider
        if ($ManagementServices.ContainsKey($provider)) {
            $service = $ManagementServices[$provider]
            $serviceText = $service
            if (-not $service.StartsWith($provider, [StringComparison]::Ordinal)) { $serviceText = '{0} ({1})' -f $service, $provider }
        }
        $for = 'no user named'
        $forText = $for
        if ($null -ne $user -and $user.StartsWith($EnrolmentPlaceholder, [StringComparison]::OrdinalIgnoreCase)) {
            $forText = 'no user named ({0}, a placeholder)' -f $user
        } elseif ($null -ne $user) {
            $namesUser = $true
            $for = 'enrolled for {0}' -f $user
            $forText = $for
        }
        $texts += '{0}, {1}' -f $serviceText, $forText
        $shorts += '{0}, {1}' -f $service, $for
    }
    $ownNote = @()
    if ($ownNames.Count -gt 0) { $ownNote = @('not counted, since Windows 11 25H2 has them of its own: {0}' -f (@($ownNames | Sort-Object -Unique) -join ', ')) }
    if ($texts.Count -eq 0) {
        return (New-HostFact -Text 'no enrolment found (no key of Enrollments in the SOFTWARE hive names a management service)' -Short 'no enrolment found' `
            -Notes (@('that does not show that the host was not enrolled') + $ownNote))
    }
    $notes = $ownNote + @('a key of an enrolment can outlast it', 'when it was enrolled is not in the hive')
    if ($namesUser) { $notes += 'whom it was enrolled for is not shown to be who uses it, or who enrolled it' }
    return (New-HostFact -Text ($texts -join "`n") -Short ($shorts -join "`n") -Data $true -Notes $notes)
}

function Get-MacAddressFact {
    # The MAC address of each network adapter SYSTEM holds, a removed one's
    # included: PermanentAddress and CurrentAddress of its key in NetworkSetup2,
    # 6 bytes each; what has another length is none. The adapter's kind, and an
    # address set for it in Windows, from the class entry of the same GUID.
    # Short: every adapter's but the virtual ones', or theirs where there is
    # no other. Not there before Windows 10 and Windows Server 2016. Pure.
    param([hashtable]$System)
    $class = '{0}\Control\Class\{1}' -f $System.ControlSet, $AdapterClass
    $entries = @{}   # each class entry's key by the GUID of its interface, letter case aside
    foreach ($number in (Get-SubkeyName -Hive $System -Key $class)) {
        $guid = Get-ValueData -Hive $System -Place ('{0}\{1}|NetCfgInstanceId' -f $class, $number)
        if ($null -ne $guid) { $entries[$guid] = '{0}\{1}' -f $class, $number }
    }
    $interfaces = '{0}\Control\NetworkSetup2\Interfaces' -f $System.ControlSet
    $adapters = @(foreach ($guid in (Get-SubkeyName -Hive $System -Key $interfaces)) {
        $permanent = Get-ValueData -Hive $System -Place ('{0}\{1}\Kernel|PermanentAddress' -f $interfaces, $guid)
        $current = Get-ValueData -Hive $System -Place ('{0}\{1}\Kernel|CurrentAddress' -f $interfaces, $guid)
        if (-not (Test-MacText -Text $current)) { $current = $null }
        if (-not (Test-MacText -Text $permanent)) { $permanent = $current }
        if ($null -eq $permanent) { continue }
        $flags = $null
        $set = $null
        if ($entries.ContainsKey($guid)) {
            $flags = Get-ValueData -Hive $System -Place ($entries[$guid] + '|Characteristics')
            $set = Get-ValueData -Hive $System -Place ($entries[$guid] + '|NetworkAddress')
        }
        $kind = 'adapter of a kind not known'
        $place = 2
        if ($flags -match '^\d{1,9}$') {
            if ([int]$flags -band 4) { $kind = 'physical adapter'; $place = 1 }
            elseif ([int]$flags -band 2) { $kind = 'software-enumerated adapter'; $place = 3 }
            elseif ([int]$flags -band 1) { $kind = 'virtual adapter'; $place = 4 }
        }
        $words = @($kind)
        if (Test-LocalMac -Text $permanent) { $words += 'given locally' }
        if ($null -ne $set) { $words += 'one set for it in Windows: {0}' -f $set }
        $short = $permanent
        if ($null -ne $current -and $current -cne $permanent) {
            $other = 'current when recorded: {0}' -f $current
            $short += ', ' + $other
            if (Test-LocalMac -Text $current) { $other += ', given locally' }
            $words += $other
        }
        @{ Text = '{0} ({1})' -f $permanent, ($words -join '; '); Short = $short; Place = $place; Address = $permanent }
    })
    if ($adapters.Count -eq 0) { return (New-HostFact -Reason 'no adapter''s address in NetworkSetup2') }
    $adapters = @($adapters | Sort-Object -Property { $_['Place'] }, { $_['Address'] })
    $shorts = @($adapters | Where-Object { $_['Place'] -ne 4 } | ForEach-Object { $_['Short'] } | Select-Object -Unique)
    if ($shorts.Count -eq 0) { $shorts = @($adapters | ForEach-Object { '{0} (virtual adapter)' -f $_['Short'] } | Select-Object -Unique) }
    return (New-HostFact -Text (@($adapters | ForEach-Object { $_['Text'] }) -join "`n") -Short ($shorts -join "`n") -Data @($adapters | ForEach-Object { $_['Address'] } | Select-Object -Unique) `
        -Notes 'as each adapter''s driver gave it: neither the card maker''s own nor in use at collection is shown')
}

function Test-MacText {
    # Whether a text is 6 bytes as RECmd writes them. Pure.
    param([string]$Text)
    return $Text -match '^[0-9A-F]{2}(-[0-9A-F]{2}){5}$'
}

function Test-LocalMac {
    # Whether a MAC address has the local bit, that of an address not from a
    # maker's range; without it nothing is shown. Pure.
    param([string]$Text)
    return ([Convert]::ToByte($Text.Substring(0, 2), 16) -band 2) -ne 0
}

function Get-HostAddressFact {
    # The IPv4 addresses last recorded for the host's own interfaces, a
    # removed or disabled one's included: IPAddress (set by hand, several in
    # one value, a space between them as RECmd writes them), DhcpIPAddress (a
    # lease) and bytes 136 to 139 of a Nsi value, 169.254 only (self-assigned).
    # DhcpServer is another host's and never read as one. Pure.
    param([hashtable]$System)
    $interfaces = '{0}\Services\Tcpip\Parameters\Interfaces\' -f $System.ControlSet
    $selfAssigned = '{0}\Control\Nsi\{{eb004a00-9b1a-11d4-9123-0050047759bc}}\7|' -f $System.ControlSet
    $found = @()
    $notes = @()
    foreach ($place in $System.Values.Keys) {
        $data = $System.Values[$place]
        if ($place.StartsWith($selfAssigned, [StringComparison]::OrdinalIgnoreCase)) {
            $bytes = ConvertFrom-HexText $data
            if ($null -ne $bytes -and $bytes.Count -ge 140 -and $bytes[136] -eq 169 -and $bytes[137] -eq 254) {
                $found += @{ Address = $bytes[136..139] -join '.'; How = 'self-assigned'; Leased = $null }
            }
            continue
        }
        if (-not $place.StartsWith($interfaces, [StringComparison]::OrdinalIgnoreCase)) { continue }
        $interface, $valueName = $place.Substring($interfaces.Length) -split '\|'
        if ($valueName -notin @('IPAddress', 'DhcpIPAddress')) { continue }
        $how = 'set by hand'
        $leased = $null
        if ($valueName -eq 'DhcpIPAddress') {
            $leaseObtainedTime = Get-ValueData -Hive $System -Place ('{0}{1}|LeaseObtainedTime' -f $interfaces, $interface)
            $how = Get-LeaseText -LeaseObtainedTime $leaseObtainedTime
            $leased = Get-LeaseUtc -LeaseObtainedTime $leaseObtainedTime
            if ($data -eq '') { $notes += 'DhcpIPAddress of {0}: empty' -f $interface }
        }
        foreach ($address in @($data -split ' ' | Where-Object { $_ -ne '' -and $_ -ne '0.0.0.0' })) {
            if (Test-IPv4Text -Text $address) { $found += @{ Address = $address; How = $how; Leased = $leased } }
            else { $notes += '{0} of {1}: {2}, not an IPv4 address' -f $valueName, $interface, $address }
        }
    }
    $text = 'no address in the values read'
    if ($found.Count -gt 0) {
        $text = @($found | ForEach-Object { '{0} ({1})' -f $_.Address, $_.How } | Select-Object -Unique) -join "`n"
        $notes += 'each held at some time, not shown to be held at collection'
    }
    $notes += 'IPv4 only: IPv6, VPN and tunnel addresses are not read'
    return (New-HostFact -Text $text -Short (Format-ShortAddress -Found $found) -Data @($found | ForEach-Object { $_.Address } | Select-Object -Unique) -Notes $notes)
}

function Format-ShortAddress {
    # The host's addresses for the display, a line each, an address once: those
    # set by hand, then the leased ones from the last lease on, then those with
    # no date; '' for none. -Found: Get-HostAddressFact's. Pure.
    param([object[]]$Found)
    $byHand = @($Found | Where-Object { $_['How'] -ceq 'set by hand' })
    $dated = @($Found | Where-Object { $null -ne $_['Leased'] } | Sort-Object -Property @{ Expression = { $_['Leased'] }; Descending = $true }, @{ Expression = { $_['Address'] } })
    $others = @($Found | Where-Object { $_['How'] -cne 'set by hand' -and $null -eq $_['Leased'] })
    $shown = @()
    $lines = foreach ($entry in $byHand + $dated + $others) {
        if ($shown -ccontains $entry['Address']) { continue }
        $shown += $entry['Address']
        $how = ($entry['How'] -split ';')[0]   # 'leased', without why it has no date
        if ($null -ne $entry['Leased']) { $how = 'lease of {0}' -f (Format-UtcTime $entry['Leased']).Substring(0, 10) }
        '{0} ({1})' -f $entry['Address'], $how
    }
    return ($lines -join "`n")
}

function Get-LeaseUtc {
    # When an address was last leased or its lease renewed: LeaseObtainedTime
    # counts seconds from 1970. $null for no such number, and where it reads as
    # a time in 1970, as on Windows 10 1709 to 1809, which is no date. Pure.
    param([string]$LeaseObtainedTime)
    if ($LeaseObtainedTime -notmatch '^\d{1,10}$') { return $null }
    $time = (New-Object DateTime -ArgumentList 1970, 1, 1, 0, 0, 0, ([DateTimeKind]::Utc)).AddSeconds([long]$LeaseObtainedTime)
    if ($time.Year -eq 1970) { return $null }
    return $time
}

function Get-LeaseText {
    # How a leased address was got, its last lease or renewal in UTC. Pure.
    param([string]$LeaseObtainedTime)
    if ($LeaseObtainedTime -notmatch '^\d{1,10}$') { return 'leased' }
    $time = Get-LeaseUtc -LeaseObtainedTime $LeaseObtainedTime
    if ($null -eq $time) { return 'leased; its lease time reads 1970, no date' }
    return ('leased; last lease or renewal {0}' -f (Format-UtcTime $time))
}

function Test-IPv4Text {
    # Whether a text is an IPv4 address in dotted decimal. Pure.
    param([string]$Text)
    if ($Text -notmatch '^\d{1,3}(\.\d{1,3}){3}$') { return $false }
    return @($Text -split '\.' | Where-Object { [int]$_ -gt 255 }).Count -eq 0
}

function ConvertFrom-PolicyName {
    # The name a Policy key's unnamed value holds: its length and maximum
    # length in bytes (16-bit numbers), four bytes, then the name in UTF-16LE.
    # $null where the bytes are not so: the layout was read on one host for
    # PolPrDmN, and PolDnDDN's is taken as the same only where it fits. Pure.
    param([byte[]]$Bytes)
    if ($null -eq $Bytes -or $Bytes.Count -lt 8) { return $null }
    $length = [BitConverter]::ToUInt16($Bytes, 0)
    if ($length -eq 0 -or $length % 2 -ne 0 -or [BitConverter]::ToUInt16($Bytes, 2) -lt $length -or 8 + $length -gt $Bytes.Count) { return $null }
    return (ConvertTo-OneLineText -Text ([System.Text.Encoding]::Unicode.GetString($Bytes, 8, $length)))
}

function Get-HostZoneFact {
    # The zone SYSTEM names, with its rules from SOFTWARE's Time Zones. A
    # time is converted by these rules alone: ActiveTimeBias need not be the
    # bias in force, and the key's last write does not date a change of zone
    # (both in conflict). DynamicDaylightTimeDisabled is 0 on a fresh install (run)
    # and 1 with the adjustment off: with neither, no time is converted. Pure.
    param([hashtable]$System, [hashtable]$Software)
    $zoneKey = '{0}\Control\TimeZoneInformation|' -f $System.ControlSet
    $keyName = Get-ValueData -Hive $System -Place ($zoneKey + 'TimeZoneKeyName')
    if ($null -eq $keyName) {
        return (New-HostFact -Reason ('TimeZoneKeyName: {0}' -f (Get-ValueText -Hive $System -Place ($zoneKey + 'TimeZoneKeyName'))))
    }
    $notes = @()
    $daylightSetting = Get-ValueText -Hive $System -Place ($zoneKey + 'DynamicDaylightTimeDisabled')
    $daylightOff = $daylightSetting -eq '1'
    if ($daylightOff) { $notes += 'automatic daylight adjustment off: standard time all year, for every time' }
    $rules = 'Microsoft\Windows NT\CurrentVersion\Time Zones\{0}' -f $keyName
    $yearPrefix = $rules + '\Dynamic DST|'
    $years = @{}
    if ($null -ne $Software) {
        foreach ($place in $Software.Values.Keys) {
            if ($place.StartsWith($yearPrefix, [StringComparison]::OrdinalIgnoreCase) -and $place.Substring($yearPrefix.Length) -match '^\d{4}$') {
                $years[[int]$place.Substring($yearPrefix.Length)] = $Software.Values[$place]
            }
        }
    }
    $tzi = Get-ValueData -Hive $Software -Place ($rules + '|TZI')
    $firstEntry = Get-ValueData -Hive $Software -Place ($yearPrefix + 'FirstEntry')
    $lastEntry = Get-ValueData -Hive $Software -Place ($yearPrefix + 'LastEntry')
    $reason = ''
    $zone = New-HostZone -KeyName $keyName -Tzi $tzi -Years $years -FirstEntry $firstEntry -LastEntry $lastEntry -DaylightOff $daylightOff
    if ($null -eq $zone) {
        $notes += 'its rules were not read: no time is given in host local time'
        $reason = 'the rules of the zone {0} were not read' -f $keyName
    } elseif ($daylightSetting -notin @('0', '1')) {
        $zone = $null
        $reason = 'whether the host adjusted for daylight time is not known, DynamicDaylightTimeDisabled: {0}' -f $daylightSetting
        $notes += '{0}: no time is given in host local time' -f $reason
    }
    $given = @($daylightSetting, $tzi, $firstEntry, $lastEntry) + @($years.Keys | Sort-Object | ForEach-Object { '{0} {1}' -f $_, $years[$_] })
    return (New-HostFact -Text $keyName -Data $zone -Notes $notes -AlsoCompared ($given -join '|') -Reason $reason)
}

function New-HostZone {
    # A zone for src\HostZone.cs, or $null where its rules cannot be read.
    # -Tzi, and each of -Years (a year to its text): 44 bytes as RECmd writes
    # them. -DaylightOff: the host had the automatic adjustment off, which kept
    # its clock on the standard bias over the one change run; since when is not
    # shown, so every time is taken so. Pure.
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '',
        Justification = 'Makes a hashtable in memory; changes nothing outside it.')]
    param([string]$KeyName, [string]$Tzi, [hashtable]$Years, $FirstEntry, $LastEntry, [bool]$DaylightOff)
    $rule = ConvertFrom-ZoneRule -Bytes (ConvertFrom-HexText $Tzi)
    if ($null -eq $rule) { return $null }
    $yearRules = @{}
    foreach ($year in $Years.Keys) { $yearRules[$year] = ConvertFrom-ZoneRule -Bytes (ConvertFrom-HexText $Years[$year]) }
    $hasYears = $FirstEntry -match '^\d{4}$' -and $LastEntry -match '^\d{4}$'
    if ($Years.Count -gt 0 -and -not $hasYears) { return $null }
    return @{
        KeyName     = $KeyName
        Rule        = $rule                                         # for a zone with no Dynamic DST subkey
        YearRules   = $yearRules                                    # the subkey's, by year; $null for one not read
        FirstYear   = $(if ($hasYears) { [int]$FirstEntry })        # $null with no subkey
        LastYear    = $(if ($hasYears) { [int]$LastEntry })
        DaylightOff = $DaylightOff
    }
}

function ConvertFrom-ZoneRule {
    # One rule: the biases in minutes, and the two changes, $null where the
    # zone has no daylight time; $null for bytes not of the form read. A
    # change on a fixed date (its year not 0) is of no form read: none of the
    # 699 rules of the one hive read had one. Pure.
    param([byte[]]$Bytes)
    if ($null -eq $Bytes -or $Bytes.Count -ne 44) { return $null }
    $bias = [long][BitConverter]::ToInt32($Bytes, 0)
    $rule = @{ StandardBias = $bias + [BitConverter]::ToInt32($Bytes, 4); DaylightBias = $bias + [BitConverter]::ToInt32($Bytes, 8); ToStandard = $null; ToDaylight = $null }
    $changes = @(foreach ($offset in @(12, 28)) {
        $field = @(0, 2, 4, 6, 8, 10, 12, 14 | ForEach-Object { [BitConverter]::ToUInt16($Bytes, $offset + $_) })
        if ($field[0] -ne 0 -or $field[1] -gt 12 -or $field[2] -gt 6 -or $field[4] -gt 23 -or $field[5] -gt 59 -or $field[6] -gt 59 -or $field[7] -gt 999) { return $null }
        if ($field[1] -ne 0 -and $field[3] -notin 1..5) { return $null }
        @{ Month = $field[1]; DayOfWeek = $field[2]; Occurrence = $field[3]; TimeOfDay = (New-Object TimeSpan -ArgumentList 0, $field[4], $field[5], $field[6], $field[7]) }
    })
    if ($changes[0].Month -ne 0 -and $changes[1].Month -ne 0) {
        $rule.ToStandard = $changes[0]
        $rule.ToDaylight = $changes[1]
    }
    # An offset from UTC beyond 14 hours is no zone's, and none .NET takes. The
    # daylight one counts only where daylight time comes: Line Islands Standard
    # Time (UTC+14) has none, and a daylight bias that would make it 15 hours.
    if ([Math]::Abs($rule.StandardBias) -gt 840) { return $null }
    if ($null -ne $rule.ToDaylight -and [Math]::Abs($rule.DaylightBias) -gt 840) { return $null }
    return $rule
}

function Format-HostFactLine {
    # A fact as run.log gives it: its text, then a line a note. Pure.
    param([hashtable]$Fact)
    return (@($Fact.Text) + @($Fact.Notes | ForEach-Object { 'note: {0}' -f $_ })) -join "`n"
}

function Write-HostFactRecord {
    # The run log's lines on the host: its basis and the hives the facts rest
    # on, each with its caveats once, each other host basis, then each fact.
    param([hashtable]$HostFacts)
    $lines = @($HostFacts.Basis)
    foreach ($hive in $HostFacts.Hives) {
        $lines += $hive.InputPath
        $lines += @($hive.Notes | Select-Object -First $HiveProblemsShown | ForEach-Object { '  {0}' -f $_ })
        if ($hive.Notes.Count -gt $HiveProblemsShown) { $lines += '  and {0} more' -f (Format-Count ($hive.Notes.Count - $HiveProblemsShown)) }
    }
    foreach ($other in $HostFacts.OtherBases) { $lines += 'also there: {0}: {1}' -f $other.RestsOn, $other.Name }
    Write-RunLogField 'Host basis' ($lines -join "`n")
    foreach ($label in $HostFactLabels) { Write-RunLogField $label (Format-HostFactLine -Fact $HostFacts.Facts[$label]) }
    foreach ($warning in $HostFacts.Warnings) { Write-RunLogField 'Host warning' $warning }
}


# Stage 3: 3-evaluator/forms

function Test-RoleApplies {
    # Whether what a table states for -Roles holds on the examined host:
    # every role it may still be (-HostRoles, $Run.HostFacts.Roles) is among
    # them, so that nothing is taken as true for a role not told. @() is
    # every role. Pure.
    param([string[]]$Roles, [string[]]$HostRoles)
    if ($null -eq $Roles -or $Roles.Count -eq 0) { return $true }
    if ($null -eq $HostRoles -or $HostRoles.Count -eq 0) { return $false }
    foreach ($role in $HostRoles) { if ($Roles -cnotcontains $role) { return $false } }
    return $true
}

# Stage 3: 3-host-role

function Test-HostRoleRow {
    # Whether one row of $HostRoleTests holds: on the host's release, its key
    # below the current control set, or below SECURITY's root. equals: letter
    # case aside; present: the key, by any value or by the row RECmd gives one
    # with none; empty, not-empty: a value that is there. What was not read
    # holds nothing. Pure.
    param([hashtable]$Test, [hashtable]$System, [hashtable]$Security, [string]$Release)
    if ($Test['Releases'].Count -gt 0 -and $Test['Releases'] -cnotcontains $Release) { return $false }
    $hive = $Security
    $key = $Test['KeyPath'] + '|'
    if ($Test['HiveType'] -ceq 'System') {
        $hive = $System
        $key = $System.ControlSet + '\' + $key
    }
    if ($null -eq $hive) { return $false }
    if ($Test['Test'] -ceq 'present') {
        return (@($hive.Values.Keys | Where-Object { $_.StartsWith($key, [StringComparison]::OrdinalIgnoreCase) }).Count -gt 0)
    }
    $place = $key + $Test['ValueName']
    if (-not $hive.Values.Contains($place)) { return $false }
    if ($Test['Test'] -ceq 'equals') { return [string]::Equals($hive.Values[$place], $Test['Value'], [StringComparison]::OrdinalIgnoreCase) }
    return (($hive.Values[$place] -eq '') -eq ($Test['Test'] -ceq 'empty'))
}

function Get-CommonHostRole {
    # The roles every one of -Given (each with Roles) allows, in the order of
    # $HostRoleWords: all of them where none is given, none where they have
    # none in common. Pure.
    param([object[]]$Given)
    foreach ($role in $HostRoleWords) {
        if (@($Given | Where-Object { $_['Roles'] -cnotcontains $role }).Count -eq 0) { $role }
    }
}

function Get-HostRole {
    # The host role, as a host fact, from the statements of -Tests that hold on
    # the host's release (-Release, Get-ReadableReleaseName's; '' where not
    # known). Data is never $null: @{ Roles, every role the host may still be,
    # all where none is told; RestsOn, the statements that held }; Reason says
    # why no role is told. A test that does not hold states nothing.
    # Between a promotion or a demotion and its restart the hive reads as after
    # the restart (the knowledge base, inferred: Windows Server
    # 2022), and nothing read tells that state: a server's note. Pure.
    param([hashtable]$System, [hashtable]$Security, [object[]]$Tests, [string]$Release)
    $held = @()
    $reason = ''
    if ($null -eq $System) {
        $reason = 'no SYSTEM hive was read'
    } elseif ($null -eq $System.ControlSet) {
        $reason = 'which control set was current is not known'
    } else {
        foreach ($statement in @($Tests | ForEach-Object { $_['Statement'] } | Select-Object -Unique)) {
            $rows = @($Tests | Where-Object { $_['Statement'] -ceq $statement })
            $failed = @($rows | Where-Object { -not (Test-HostRoleRow -Test $_ -System $System -Security $Security -Release $Release) })
            if ($failed.Count -eq 0) { $held += $rows }
        }
        if ($held.Count -eq 0) {
            # The one value that the tests compare.
            $compared = @($Tests | Where-Object { $_['Test'] -ceq 'equals' })[0]
            $place = '{0}\{1}|{2}' -f $System.ControlSet, $compared['KeyPath'], $compared['ValueName']
            $reason = 'its SYSTEM hive has no {0}' -f $compared['ValueName']
            if ($System.Values.Contains($place)) {
                $reason = '{0} is {1}, which no rule here reads' -f $compared['ValueName'], (Get-ValueText -Hive $System -Place $place)
            }
        }
    }
    $roles = @(Get-CommonHostRole -Given $held)
    if ($roles.Count -eq 0) {
        $reason = 'its registry values are at odds'
        $roles = $HostRoleWords
    }
    $text = ''
    $notes = @()
    if ($reason -eq '') {
        $text = $roles -join ' or '
        if ($roles -cnotcontains 'workstation') { $notes += 'a promotion or demotion not yet followed by its restart reads as if it were' }
    }
    $data = @{ Roles = [string[]]$roles; RestsOn = [string[]]@($held | ForEach-Object { $_['Statement'] } | Select-Object -Unique) }
    return (New-HostFact -Text $text -Data $data -Notes $notes -AlsoCompared ($roles -join '|') -Reason $reason)
}

function Get-HostRoleSet {
    # The roles the host may be by the SYSTEM hives of equal standing, from each
    # one's fact (Get-HostRole): what they have in common, else all; and every
    # statement that held in one. Pure.
    param([object[]]$Facts)
    $given = @($Facts | ForEach-Object { $_.Data })
    $roles = @(Get-CommonHostRole -Given $given)
    if ($roles.Count -eq 0) { $roles = $HostRoleWords }
    return @{ Roles = [string[]]$roles; RestsOn = [string[]]@($given | ForEach-Object { $_['RestsOn'] } | Select-Object -Unique) }
}

function Get-HostSystemRoot {
    # The host's Windows folder as its registry holds it, or $null (the
    # knowledge base, catalogued; the form it takes is not held).
    # Pure.
    param([hashtable]$Software)
    return (Get-ValueData -Hive $Software -Place 'Microsoft\Windows NT\CurrentVersion|SystemRoot')
}

function Get-ProgramFolder {
    # A Program Files folder of the examined host, by the value of its registry
    # that gives it, or $null where none was read, two do not agree or it is no
    # path with a drive. -Previous: that of the installation before an upgrade
    # (Windows.old), by its own registry.
    # -Records: $Run's of the hives. Pure.
    param([object[]]$Records, [string]$ValueName, [switch]$Previous)
    $folders = @(foreach ($record in $Records) {
        $values = $record.Values
        if ($values['Category'] -cne 'program folders' -or $values['ValueName'] -cne $ValueName -or $values['Deleted'] -or ($record.File.Installation -ceq 'previous') -ne $Previous.IsPresent) { continue }
        ([string]$values['ValueData']).TrimEnd('\')
    })
    if (@($folders | Sort-Object -Unique).Count -ne 1 -or $folders[0] -notmatch '\A[A-Za-z]:(\\|\z)') { return $null }
    return $folders[0]
}

function Get-PreviousSystemRoot {
    # The Windows folder that the installation before an upgrade (Windows.old)
    # had, by its own SOFTWARE hive; '' where none was read, or two do not
    # agree. -Readings and -Records: $Run's of the hives. Pure.
    param([object[]]$Readings, [object[]]$Records)
    $folders = @(foreach ($reading in $Readings) {
        if ($reading.Alone -or $reading.File.Installation -cne 'previous' -or $reading.File.StoredName -notmatch '(\A|/)SOFTWARE\z') { continue }
        [string](Get-HostSystemRoot -Software (Get-HostHive -Reading $reading -Records $Records))
    })
    if (@($folders | Sort-Object -Unique).Count -ne 1) { return '' }
    return $folders[0]
}

function Get-PreviousWindowsFolder {
    # The Windows folder that the records of Windows.old go by, where the input
    # holds a file of Windows.old's: Get-PreviousSystemRoot's, '' where not
    # known. $null where it holds none. -Run: $Run. Pure.
    param([hashtable]$Run)
    if (@($Run['FilesToRead'] | Where-Object { $_['Installation'] -ceq 'previous' }).Count -eq 0) { return $null }
    return (Get-PreviousSystemRoot -Readings $Run['HiveReadings'] -Records $Run['HiveRecords'])
}

function Get-ReadableReleaseName {
    # The name in $ReadableReleases of a host's release (Get-HostReleaseFact's
    # Data, or $null), without its edition; '' where none is it. Pure.
    param($Release)
    $found = ''
    if ($null -eq $Release) { return $found }
    $product = $Release['Product'] + ' '
    foreach ($name in $ReadableReleases) {
        $start = $name + ' '
        # 'Windows 10 1709' is the product's 'Windows 10 ' and the release.
        if ($null -ne $Release['Release'] -and $name.EndsWith(' ' + $Release['Release'], [System.StringComparison]::Ordinal)) {
            $start = $name.Substring(0, $name.Length - $Release['Release'].Length)
        }
        # 'Windows Server 2012' starts the product of a 2012 R2 too.
        if ($name.Length -gt $found.Length -and $product.StartsWith($start, [System.StringComparison]::Ordinal)) { $found = $name }
    }
    return $found
}

function Get-ReleaseNeighbour {
    # The two releases of $ReleaseBuilds that the build of a host lies between,
    # the older build first, of the host's own line, client or server; none
    # where its release is one of $ReadableReleases, where its build is one of
    # the table's or has no release on a side, or where -Release
    # (Get-HostReleaseFact's Data) is $null. Pure.
    param($Release)
    if ($null -eq $Release -or (Get-ReadableReleaseName -Release $Release) -cne '') { return }
    $isClient = Test-ClientRelease -Release $Release['Product']
    $below = $null
    $above = $null
    foreach ($row in $ReleaseBuilds) {
        if ((Test-ClientRelease -Release $row['Release']) -ne $isClient) { continue }
        if ($row['Build'] -eq $Release['Build']) { return }
        if ($row['Build'] -lt $Release['Build']) {
            if ($null -eq $below -or $row['Build'] -gt $below['Build']) { $below = $row }
        } elseif ($null -eq $above -or $row['Build'] -lt $above['Build']) { $above = $row }
    }
    if ($null -ne $below -and $null -ne $above) { $below['Release'], $above['Release'] }
}
