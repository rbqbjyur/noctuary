# SPDX-License-Identifier: 0BSD
# Copyright (C) 2026 by outis
#
# Functions of noctuary, read by noctuary.ps1; not a script to run.

# Stage 3: 3-noise

function Get-NoiseWay {
    # The noise rules as the ways of a clause store. Owner: the rule's name. A
    # field the record left out leaves a rule undecided, never met. Pure.
    param([object[]]$Rules)
    $ways = [System.Collections.Generic.List[object]]::new()
    foreach ($rule in $Rules) { $ways.Add(@{ Owner = $rule['Name']; Kinds = $rule['Kinds']; Clauses = $rule['Clauses']; LeftOut = 'unknown' }) }
    return ,$ways
}

function Get-NoiseContext {
    # What the rows of $NoiseContext (-Context) ask for, looked up once in
    # every record of the input, those outside the date window too. By the
    # rule's name: @{ Needs; Field; Beside; Starts; Usual; DroppedLogons;
    # ServicesAsSet; ServiceOf; RowKinds; Programs; WindowsPlaces }.
    # Beside: for each row @{ Records; Field; Places; Stayed; Before; After }:
    # the records that meet it; their field that is to hold what the rule's
    # record holds in Field; their places by it (Get-NoisePlace), of 'a dropped
    # logon beside' empty until Invoke-NoiseRule knows which were dropped; its
    # places of those that stayed; and ticks. Starts: each
    # log to the record numbers a start of Windows begins at. Usual: each start
    # (Get-NoiseStart) to the value more than half of the rule's records there
    # hold. DroppedLogons: the keys of logon sessions, empty until
    # Get-DroppedLogonKey. ServicesAsSet: -HostFacts' own, $null where the hive
    # does not tell; ServiceOf: a record's bytes to the service they name, as
    # Test-NoiseContext meets them. RowKinds: the kinds of record a row may
    # hold; Programs: the rule's own paths below the Windows folder, in any
    # case; WindowsPlaces: -WindowsPlaces, each installation's
    # Get-WindowsPlace. -RecordsByKind: $Run's. -PreviousRules: the rules a
    # record of Windows.old meets the usual value by, $null where -Rules.
    param([object[]]$Context, [object[]]$Rules, $RecordsByKind, [hashtable]$Reading, [hashtable]$HostFacts = @{}, [hashtable]$WindowsPlaces = @{},
        [object[]]$PreviousRules = $null)
    $byRule = [System.Collections.Generic.Dictionary[string, object]]::new()
    $ruleOf = Group-TableRow -Rows $Rules -Field 'Name'
    $previousRuleOf = $ruleOf
    if ($null -ne $PreviousRules) { $previousRuleOf = Group-TableRow -Rows $PreviousRules -Field 'Name' }
    $ways = [System.Collections.Generic.List[object]]::new()
    $previousWays = [System.Collections.Generic.List[object]]::new()
    $kinds = [System.Collections.Generic.HashSet[string]]::new()
    # An Owner is the row's position in -Context.
    for ($i = 0; $i -lt $Context.Count; $i++) {
        $row = $Context[$i]
        if (-not $byRule.ContainsKey($row['Rule'])) {
            $byRule[$row['Rule']] = @{
                Needs = $row['Needs']; Field = $row['Field']; Beside = [System.Collections.Generic.List[object]]::new()
                Starts = [System.Collections.Generic.Dictionary[string, object]]::new(); Usual = [System.Collections.Generic.Dictionary[string, string]]::new()
                DroppedLogons = [System.Collections.Generic.HashSet[string]]::new()
                ServicesAsSet = $HostFacts['ServicesAsSet']; ServiceOf = [System.Collections.Generic.Dictionary[string, string]]::new()
                RowKinds = @(); Programs = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::OrdinalIgnoreCase); WindowsPlaces = $WindowsPlaces
            }
            if ($row['Needs'] -ceq 'its place in the Windows folder') {
                $rule = $ruleOf[$row['Rule']][0]
                $byRule[$row['Rule']]['RowKinds'] = @($rule['Kinds']) + $row['RecordKind']
                foreach ($clause in $rule['Clauses']) { foreach ($test in $clause) { $byRule[$row['Rule']]['Programs'].UnionWith([string[]]$test['Values']) } }
            }
        }
        if ($row['Needs'] -cin @('a record beside', 'a dropped logon beside')) {
            $way = @{ Owner = $i; Kinds = @($row['RecordKind']); Clauses = $row['Clauses']; LeftOut = 'fails' }
            $previousWay = $way
        } elseif ($row['Needs'] -ceq 'the usual value') {
            $rule = $ruleOf[$row['Rule']][0]
            $way = @{ Owner = $i; Kinds = $rule['Kinds']; Clauses = $rule['Clauses']; LeftOut = 'fails' }
            $previousWay = @{ Owner = $i; Kinds = $rule['Kinds']; Clauses = $previousRuleOf[$row['Rule']][0]['Clauses']; LeftOut = 'fails' }
        } else { continue }
        $ways.Add($way)
        $previousWays.Add($previousWay)
        foreach ($kind in $way['Kinds']) { if ($null -ne $RecordsByKind -and $RecordsByKind.ContainsKey($kind)) { $null = $kinds.Add($kind) } }
    }
    $met = [System.Collections.Generic.Dictionary[int, System.Collections.Generic.List[object]]]::new()
    foreach ($way in $ways) { $met[$way['Owner']] = [System.Collections.Generic.List[object]]::new() }
    $store = New-ClauseStore -Ways $ways -RecordKinds $kinds -Reading $Reading
    $previousStore = $store
    if ($null -ne $PreviousRules) { $previousStore = New-ClauseStore -Ways $previousWays -RecordKinds $kinds -Reading $Reading }
    foreach ($kind in $kinds) {
        foreach ($record in $RecordsByKind[$kind]) {
            $ofRecord = $store
            if ($record['Installation'] -ceq 'previous') { $ofRecord = $previousStore }
            foreach ($owner in (Find-ClauseMatch -Store $ofRecord -RecordKind $kind -Fields $record['Fields'])['Matched']) { $met[$owner].Add($record) }
        }
    }
    foreach ($i in $met.Keys) {
        $row = $Context[$i]
        $needed = $byRule[$row['Rule']]
        if ($row['Needs'] -cne 'the usual value') {
            $now = @()
            if ($row['Needs'] -ceq 'a record beside') { $now = $met[$i] }
            $needed['Beside'].Add(@{
                    Records = $met[$i]; Field = $row['RecordField']; Places = (Get-NoisePlace -Records $now -Field $row['RecordField']); Stayed = (Get-NoisePlace)
                    Before = $row['SecondsBefore'] * [TimeSpan]::TicksPerSecond; After = $row['SecondsAfter'] * [TimeSpan]::TicksPerSecond
                })
            continue
        }
        if ($null -ne $RecordsByKind -and $RecordsByKind.ContainsKey($row['RecordKind'])) {
            foreach ($record in $RecordsByKind[$row['RecordKind']]) {
                $log = $record['File']['InputPath']
                if (-not $needed['Starts'].ContainsKey($log)) { $needed['Starts'][$log] = [System.Collections.Generic.List[long]]::new() }
                $needed['Starts'][$log].Add($record['RecordNumber'])
            }
            foreach ($numbers in $needed['Starts'].Values) { $numbers.Sort() }
        }
        # Each start to its records' values, each to how many hold it.
        $valuesOf = [System.Collections.Generic.Dictionary[string, object]]::new()
        foreach ($record in $met[$i]) {
            $start = Get-NoiseStart -Record $record -Starts $needed['Starts']
            if (-not $valuesOf.ContainsKey($start)) { $valuesOf[$start] = [System.Collections.Generic.Dictionary[string, int]]::new() }
            $value = [string]$record['Fields'][$row['Field']]
            $valuesOf[$start][$value] = 1 + $valuesOf[$start][$value]
        }
        foreach ($start in $valuesOf.Keys) {
            $of = 0
            foreach ($count in $valuesOf[$start].Values) { $of += $count }
            foreach ($value in $valuesOf[$start].Keys) { if (2 * $valuesOf[$start][$value] -gt $of) { $needed['Usual'][$start] = $value } }
        }
    }
    return ,$byRule
}

function Get-NoisePlace {
    # The places of records, in the clock's order as -Records has them, one
    # with no place left out, by the value of -Field in any case, '' for all
    # of them where -Field is ''. Pure.
    param($Records, [string]$Field)
    $places = [System.Collections.Generic.Dictionary[string, System.Collections.Generic.List[long]]]::new([System.StringComparer]::OrdinalIgnoreCase)
    foreach ($record in $Records) {
        if ($record['OrderTicks'] -lt 0) { continue }
        $value = ''
        if ($Field -cne '') { $value = [string]$record['Fields'][$Field] }
        if (-not $places.ContainsKey($value)) { $places[$value] = [System.Collections.Generic.List[long]]::new() }
        $places[$value].Add($record['OrderTicks'])
    }
    return ,$places
}

function Test-NoisePlace {
    # Whether one of -Places (Get-NoisePlace) under -Value is from -From to -To,
    # in ticks. Pure.
    param($Places, [string]$Value, [long]$From, [long]$To)
    $under = $null
    if (-not $Places.TryGetValue($Value, [ref]$under)) { return $false }
    # The first place from From on, or where it would stand.
    $at = $under.BinarySearch($From)
    if ($at -lt 0) { $at = -bnot $at }
    return ($at -lt $under.Count -and $under[$at] -le $To)
}

function Split-DroppedRecord {
    # -Records as @{ Dropped; Stayed }. Dropped: those that stand in a row of
    # -Rows, and in none that no noise rule dropped. Stayed: the others. Pure.
    param($Records, $Rows)
    $ids = [System.Collections.Generic.HashSet[int]]::new()
    foreach ($record in $Records) { $null = $ids.Add($record['Id']) }
    $dropped = [System.Collections.Generic.HashSet[int]]::new()
    $kept = [System.Collections.Generic.HashSet[int]]::new()
    foreach ($row in $Rows) {
        $of = $dropped
        if ($row['DroppedBy'] -ceq '') { $of = $kept }
        foreach ($record in $row['Records']) { if ($ids.Contains($record['Id'])) { $null = $of.Add($record['Id']) } }
    }
    $dropped.ExceptWith($kept)
    return @{ Dropped = @($Records | Where-Object { $dropped.Contains($_['Id']) }); Stayed = @($Records | Where-Object { -not $dropped.Contains($_['Id']) }) }
}

function Get-NoiseStart {
    # Which start of Windows a record was written in, as text: its log and how
    # many of -Starts (Get-NoiseContext's) come before it there. By record
    # number, never the clock, which a start can set back. Pure.
    param([hashtable]$Record, $Starts)
    $log = $Record['File']['InputPath']
    $before = 0
    if ($Starts.ContainsKey($log)) {
        $before = $Starts[$log].BinarySearch($Record['RecordNumber'])
        if ($before -lt 0) { $before = -bnot $before }
    }
    return $log + '|' + [string]$before
}

function ConvertFrom-ServiceStateByte {
    # The key name of the service in the bytes of a System 7036, as EvtxECmd
    # writes them: '<key name>/<state>' in UTF-16; '' where they hold no such
    # text. Pure.
    param([string]$Text)
    $bytes = ConvertFrom-HexText $Text
    if ($null -eq $bytes) { return '' }
    $said = [System.Text.Encoding]::Unicode.GetString($bytes)
    return $said.Substring(0, [Math]::Max(0, $said.LastIndexOf('/')))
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
    # on its volume. No where the place, or its volume, is not known. Pure.
    param([string]$Path, $Programs, [hashtable]$Place)
    if ($null -eq $Place) { return $false }
    $split = Split-ProgramPath -Value $Path -WindowsFolder ($Place['Drive'] + $Place['Folder'])
    if ($null -eq $split) { return $false }
    if ($split['Form'] -ceq 'drive') { if ($split['Volume'] -ne $Place['Drive']) { return $false } }
    elseif (-not $Place['Volumes'].Contains($split['Volume'])) { return $false }
    if (-not $split['Path'].StartsWith($Place['Folder'], [StringComparison]::OrdinalIgnoreCase)) { return $false }
    return $Programs.Contains($split['Path'].Substring($Place['Folder'].Length))
}

function Test-NoiseContext {
    # Whether a record has what its rule asks beyond its own values (-Needed,
    # an entry of Get-NoiseContext): 1 where it has, 0 where not, -1 where it
    # left out the field asked for. -Row: the record's, which 'its place in
    # the Windows folder' reads. Changes nothing but ServiceOf there.
    param([hashtable]$Record, [hashtable]$Needed, [hashtable]$Row = @{})
    $value = ''
    if ($Needed['Field'] -cne '') {
        $value = $Record['Fields'][$Needed['Field']]
        if ($value -isnot [string] -or $value.Length -eq 0) { return -1 }
    }
    if ($Needed['Beside'].Count -gt 0) {
        foreach ($beside in $Needed['Beside']) {
            $near = @{ Value = $value; From = $Record['OrderTicks'] - $beside['Before']; To = $Record['OrderTicks'] + $beside['After'] }
            if ((Test-NoisePlace -Places $beside['Places'] @near) -and -not (Test-NoisePlace -Places $beside['Stayed'] @near)) { return 1 }
        }
        return 0
    }
    if ($Needed['Needs'] -ceq 'the service''s own file') {
        # With no hive that tells, the rule's own list alone.
        if ($null -eq $Needed['ServicesAsSet']) { return 1 }
        if (-not $Needed['ServiceOf'].ContainsKey($value)) { $Needed['ServiceOf'][$value] = ConvertFrom-ServiceStateByte -Text $value }
        return [int]($Needed['ServicesAsSet'] -ccontains $Needed['ServiceOf'][$value])
    }
    if ($Needed['Needs'] -ceq 'its place in the Windows folder') {
        foreach ($other in $Row['Records']) { if ($Needed['RowKinds'] -cnotcontains $other['Kinds'][0]) { return 0 } }
        return [int](Test-WindowsProgram -Path $value -Programs $Needed['Programs'] -Place $Needed['WindowsPlaces'][$Record['Installation']])
    }
    if ($Needed['Needs'] -ceq 'the usual value') {
        $usual = ''
        return [int]($Needed['Usual'].TryGetValue((Get-NoiseStart -Record $Record -Starts $Needed['Starts']), [ref]$usual) -and [string]::Equals($usual, $value, [StringComparison]::Ordinal))
    }
    $id = ConvertTo-ComparedValue -Value $value -Compare 'number'
    return [int]($null -ne $id -and $Needed['DroppedLogons'].Contains((Get-LogonSessionKey -Record $Record -ComparedId $id)))
}

function Get-DroppedLogonKey {
    # The keys of the logon sessions whose logon a noise rule dropped
    # (Get-LogonSessionKey). One of no established boot span has none. Pure.
    param($Sessions)
    $keys = [System.Collections.Generic.HashSet[string]]::new()
    foreach ($session in $Sessions) {
        if ($null -eq $session['LogonRow'] -or $session['LogonRow']['DroppedBy'] -ceq '' -or $session['BootSpan'] -lt 0) { continue }
        $id = ConvertTo-ComparedValue -Value $session['LogonId'] -Compare 'number'
        if ($null -ne $id) { $null = $keys.Add((Get-LogonSessionKey -Record $session -ComparedId $id)) }
    }
    return ,$keys
}

function Test-MayShowAction {
    # Whether nothing a record holds speaks against its showing one of -Actions:
    # some kind of record that shows it asks for no value the record has
    # otherwise; one it left out leaves that open. -KindsByAction: $ActionTraces
    # by Action; -KindTests: $RecordKindTests by RecordKind. Pure.
    param($Record, [string[]]$Actions, $KindsByAction, $KindTests)
    foreach ($action in $Actions) {
        if (-not $KindsByAction.ContainsKey($action)) { continue }
        foreach ($trace in $KindsByAction[$action]) {
            $kind = $trace['RecordKind']
            if (-not $KindTests.ContainsKey($kind) -or -not $kind.StartsWith($Record['Kinds'][0] + ' where ', [System.StringComparison]::Ordinal)) { continue }
            $against = $false
            foreach ($test in $KindTests[$kind]) {
                if (-not $Record['Fields'].ContainsKey($test['Field'])) { continue }
                if (-not (Test-FieldCondition -Fields $Record['Fields'] -Field $test['Field'] -Test $test['Test'] -Values $test['Values'] -AnyCase $test['AnyCase'])) { $against = $true; break }
            }
            if (-not $against) { return $true }
        }
    }
    return $false
}

function Find-NoiseRule {
    # The rule that drops a row: @{ Rule; KeptBy; Would }. Rule '' where none
    # does; then Would is the first rule whose clauses its records meet, or
    # leave undecided, and KeptBy why it stays all the same:
    #   'action'    the row also shows a kind of action the rule does not name
    #   'value'     a value the rule tests is not recorded
    #   'context'   what the rule asks beyond the record's own values is not met
    #   'match'     the row has an indicator match, of whatever level
    # Every record of the row of the rule's Kinds must meet it, bar the further
    # parts of one written in parts. One that by itself shows another kind of
    # action keeps the row for its 'action', unless it only leaves out what
    # would tell (Test-MayShowAction, its -KindsByAction; -KindTests and
    # -PreviousKindTests, by the Windows folder of its installation).
    # -Store: made of Get-NoiseWay's; -PreviousStore: that for the records of
    # Windows.old, $null where -Store;
    # -Context: Get-NoiseContext's. A rule with NoFolder (Get-HostNoiseRule) is
    # not left undecided: it is not met.
    param([hashtable]$Row, [object[]]$Rules, $Store, [string[]]$HostRoles, $Context, $PreviousStore = $null, $KindsByAction = @{}, $KindTests = @{}, $PreviousKindTests = $null)
    if ($null -eq $PreviousStore) { $PreviousStore = $Store }
    if ($null -eq $PreviousKindTests) { $PreviousKindTests = $KindTests }
    $answer = @{ Rule = ''; KeptBy = ''; Would = '' }
    # Each record of a kind some rule tests, with what the store gives of it.
    $place = -1
    $tested = @(foreach ($record in $Row['Records']) {
        $place++
        if ($record['PartOf'] -ne -1) { continue }
        $ofRecord = $Store
        if ($record['Installation'] -ceq 'previous') { $ofRecord = $PreviousStore }
        foreach ($kind in $record['Kinds']) {
            if ($ofRecord.Kinds.ContainsKey($kind)) {
                @{ Record = $record; Kind = $kind; Action = $Row['Traces'][$place]['Action']; Found = (Find-ClauseMatch -Store $ofRecord -RecordKind $kind -Fields $record['Fields']) }
            }
        }
    })
    if ($tested.Count -eq 0) { return $answer }
    foreach ($rule in $Rules) {
        $name = $rule['Name']
        # A row that shows none of the rule's actions is of another form,
        # whatever its records meet: the rule keeps nothing there.
        $isOfForm = $false
        foreach ($action in $Row['Actions']) { if ($rule['Actions'] -ccontains $action) { $isOfForm = $true } }
        if (-not $isOfForm) { continue }
        # 1 where every one of them meets the rule, 0 where one does not.
        $result = -2
        $keptBy = ''
        $records = @(foreach ($one in $tested) {
            if ($rule['Kinds'] -cnotcontains $one['Kind']) { continue }
            if ($rule['Actions'] -cnotcontains $one['Action']) {
                $tests = if ($one['Record']['Installation'] -ceq 'previous') { $PreviousKindTests } else { $KindTests }
                if (-not (Test-MayShowAction -Record $one['Record'] -Actions $rule['Actions'] -KindsByAction $KindsByAction -KindTests $tests)) { $keptBy = 'action' }
            }
            $given = 0
            if ($one['Found']['Matched'] -ccontains $name) { $given = 1 }
            else { foreach ($undecided in $one['Found']['Undecided']) { if ($undecided['Owner'] -ceq $name) { $given = -1 } } }
            if ($result -eq -2 -or $given -eq 0 -or ($given -eq -1 -and $result -eq 1)) { $result = $given }
            $one['Record']
        })
        if ($result -eq -2 -or $result -eq 0 -or ($result -eq -1 -and $rule['NoFolder'])) { continue }
        if (-not (Test-RoleApplies -Roles $rule['Roles'] -HostRoles $HostRoles)) { continue }
        foreach ($action in $Row['Actions']) { if ($rule['Actions'] -cnotcontains $action) { $keptBy = 'action' } }
        if ($keptBy -ceq '' -and $result -eq -1) { $keptBy = 'value' }
        if ($keptBy -ceq '' -and $Context.ContainsKey($name)) {
            foreach ($record in $records) {
                $has = Test-NoiseContext -Record $record -Needed $Context[$name] -Row $Row
                if ($has -eq 0) { $keptBy = 'context'; break }
                if ($has -eq -1) { $keptBy = 'value' }
            }
        }
        if ($keptBy -ceq '' -and $Row['Matches'].Count -gt 0) { $keptBy = 'match' }
        if ($keptBy -ceq '') { return @{ Rule = $name; KeptBy = ''; Would = '' } }
        if ($answer['KeptBy'] -ceq '') { $answer = @{ Rule = ''; KeptBy = $keptBy; Would = $name } }
    }
    return $answer
}

function Get-OtherDriveCaveat {
    # What a row says where a rule went by a Windows folder on -Drive ('D:'),
    # not the C: the knowledge base has seen its records with. Pure.
    param([string]$Drive)
    return 'the Windows folder is on ' + $Drive + ', and the knowledge base has seen such records with it on C: alone'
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

function Get-NoiseCaveat {
    # What a dropped row says of the knowledge its rule rests on (ADR 0005):
    # the rule's own caveat, and that of the kind of SID the row was told to
    # be one of Windows' own accounts by; '' where all of it is settled. Of a
    # rule on programs by their place (-Needed, its entry of Get-NoiseContext),
    # a Windows folder on another drive than C: too; $null for a rule with none.
    # Pure.
    param([hashtable]$Row, [hashtable]$Rule, [object[]]$OwnSids, [hashtable]$Needed = $null)
    $caveats = [System.Collections.Generic.List[string]]::new()
    if ($Rule['Caveat'] -cne '') { $caveats.Add($Rule['Caveat']) }
    foreach ($clause in $Rule['Clauses']) {
        foreach ($test in $clause) {
            if ($test['Test'] -cne 'windows-own-sid') { continue }
            foreach ($record in $Row['Records']) {
                if ($record['PartOf'] -ne -1 -or -not $record['Fields'].ContainsKey($test['Field'])) { continue }
                $own = Test-WindowsOwnSid -Sid ([string]$record['Fields'][$test['Field']]) -OwnSids $OwnSids
                if ($null -ne $own -and $own['Caveat'] -cne '' -and -not $caveats.Contains($own['Caveat'])) { $caveats.Add($own['Caveat']) }
            }
        }
    }
    if ($null -ne $Needed -and $Needed['Needs'] -ceq 'its place in the Windows folder') {
        $drive = $Needed['WindowsPlaces'][$Row['Records'][0]['Installation']]['Drive']
        if ($drive -ne 'C:') { $caveats.Add((Get-OtherDriveCaveat -Drive $drive)) }
    }
    if ($caveats.Count -eq 0) { return '' }
    return 'noise rule: ' + ($caveats -join '; ')
}

function Get-NoiseRecordCount {
    # The records whose every row was dropped, one taken in from a row that
    # folded into another being that one's too, by the rule they are counted
    # under, the first of -Rules that dropped a row of theirs, and by the tool
    # output they came from: @{ Dropped; ByRule }, ByRule each rule's name to
    # an ordered dictionary, each of -Outputs to its count, 0 too. Pure.
    param($Rows, [object[]]$Rules, [string[]]$Outputs)
    $byRule = [System.Collections.Generic.Dictionary[string, object]]::new()
    $positionOf = [System.Collections.Generic.Dictionary[string, int]]::new()
    for ($i = 0; $i -lt $Rules.Count; $i++) {
        $positionOf[$Rules[$i]['Name']] = $i
        $byOutput = [System.Collections.Specialized.OrderedDictionary]::new([System.StringComparer]::Ordinal)
        foreach ($output in $Outputs) { $byOutput[$output] = 0 }
        $byRule[$Rules[$i]['Name']] = $byOutput
    }
    # A record's Id to @{ Position; Output } of its first rule.
    $dropped = [System.Collections.Generic.Dictionary[int, object]]::new()
    $known = $null
    foreach ($row in $Rows) {
        if ($row['DroppedBy'] -ceq '') { continue }
        $position = $positionOf[$row['DroppedBy']]
        $records = $row['Records']
        if ($row['CrossReferences'].Count -gt 0) { $records = Get-RecordWithTakenIn -Row $row }
        foreach ($record in $records) {
            if (-not $dropped.TryGetValue($record['Id'], [ref]$known)) { $dropped[$record['Id']] = @{ Position = $position; Output = $record['OutputFile'] } }
            elseif ($position -lt $known['Position']) { $known['Position'] = $position }
        }
    }
    foreach ($row in $Rows) {
        if ($row['DroppedBy'] -cne '') { continue }
        $records = $row['Records']
        if ($row['CrossReferences'].Count -gt 0) { $records = Get-RecordWithTakenIn -Row $row }
        foreach ($record in $records) { $null = $dropped.Remove($record['Id']) }
    }
    foreach ($record in $dropped.Values) {
        $byOutput = $byRule[$Rules[$record['Position']]['Name']]
        $byOutput[$record['Output']] = 1 + $byOutput[$record['Output']]
    }
    return @{ Dropped = $dropped.Count; ByRule = $byRule }
}

function Get-NoiseContextText {
    # What comes before the number of rows a rule kept for what it asks beyond
    # a record's own values. -Counts: an entry of $Run.NoiseCounts; -Rule: what
    # the line calls the rule. Pure.
    param([hashtable]$Counts, [string]$Rule)
    if ($Counts['Needs'] -ceq 'its place in the Windows folder') { return 'kept, with another record on the row or not known to be in the host''s own Windows folder: ' }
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
    $kindsOf = @{
        KindsByAction     = Group-TableRow -Rows $ActionTraces -Field 'Action'
        KindTests         = Group-TableRow -Rows (Get-HostKindTest -Tests $RecordKindTests -WindowsFolder $facts['SystemRoot']) -Field 'RecordKind'
        PreviousKindTests = $null
    }
    if ($null -ne $previousFolder) { $kindsOf['PreviousKindTests'] = Group-TableRow -Rows (Get-HostKindTest -Tests $RecordKindTests -WindowsFolder $previousFolder) -Field 'RecordKind' }
    $context = Get-NoiseContext -Context $NoiseContext -Rules $hostRules -PreviousRules $previousRules -RecordsByKind $Run['RecordsByKind'] -Reading $reading -HostFacts $facts -WindowsPlaces @{
        current  = Get-WindowsPlace -RecordsByKind $Run['RecordsByKind'] -Installation 'current' -WindowsFolder $facts['SystemRoot']
        previous = Get-WindowsPlace -RecordsByKind $Run['RecordsByKind'] -Installation 'previous' `
            -WindowsFolder (Get-PreviousSystemRoot -Readings $Run['HiveReadings'] -Records $Run['HiveRecords'])
    }

    $Run.NoiseCounts = [System.Collections.Specialized.OrderedDictionary]::new([System.StringComparer]::Ordinal)
    $ruleOf = [System.Collections.Generic.Dictionary[string, object]]::new()
    $previousRuleOf = [System.Collections.Generic.Dictionary[string, object]]::new()
    foreach ($rule in $previousRules) { $previousRuleOf[$rule['Name']] = $rule }
    foreach ($rule in $hostRules) {
        $ruleOf[$rule['Name']] = $rule
        $applied = Test-RoleApplies -Roles $rule['Roles'] -HostRoles $hostRoles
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
    }
    # Most rows hold no record of a kind a rule tests. A logon that got in
    # directly after refused ones is never noise, whatever its form.
    $rows = [System.Collections.Generic.List[object]]::new()
    foreach ($row in $Run['Rows']) {
        if ($null -ne $row['RefusedBefore']) { continue }
        foreach ($record in $row['Records']) { if ($recordKinds.Overlaps([string[]]$record['Kinds'])) { $rows.Add($row); break } }
    }
    # The rules on a dropped logon come last, once the logons are dropped.
    $first = [System.Collections.Generic.List[object]]::new()
    $afterLogons = [System.Collections.Generic.List[object]]::new()
    foreach ($rule in $hostRules) {
        if ($Run.NoiseCounts[$rule['Name']]['OffRelease']) { continue }
        if ($context.ContainsKey($rule['Name']) -and $context[$rule['Name']]['Needs'] -clike 'a dropped logon*') { $afterLogons.Add($rule) } else { $first.Add($rule) }
    }
    $keptKey = @{ match = 'KeptByMatch'; value = 'KeptForValue'; action = 'KeptForAction'; context = 'KeptForContext' }
    foreach ($rules in $first, $afterLogons) {
        if ($rules.Count -eq 0) { continue }
        if ([object]::ReferenceEquals($rules, $afterLogons)) {
            # The row of a logon outside the date window is in no output and no
            # count; what goes with it is.
            $withOutside = [System.Collections.Generic.List[object]]::new($rows)
            foreach ($session in $Run['LogonSessions']) {
                $row = $session['LogonRow']
                if ($null -eq $row -or $session['Logon']['Placement'] -cne 'Outside' -or $row['DroppedBy'] -cne '') { continue }
                $row['DroppedBy'] = (Find-NoiseRule -Row $row -Rules $first -Store $store -PreviousStore $previousStore -HostRoles $hostRoles -Context $context @kindsOf)['Rule']
                $withOutside.Add($row)
            }
            $keys = Get-DroppedLogonKey -Sessions $Run['LogonSessions']
            foreach ($rule in $rules) {
                $needed = $context[$rule['Name']]
                $needed['DroppedLogons'] = $keys
                foreach ($beside in $needed['Beside']) {
                    $split = Split-DroppedRecord -Records $beside['Records'] -Rows $withOutside
                    $beside['Places'] = Get-NoisePlace -Records $split['Dropped'] -Field $beside['Field']
                    $beside['Stayed'] = Get-NoisePlace -Records $split['Stayed'] -Field $beside['Field']
                }
            }
        }
        foreach ($row in $rows) {
            if ($row['DroppedBy'] -cne '') { continue }
            $found = Find-NoiseRule -Row $row -Rules $rules -Store $store -PreviousStore $previousStore -HostRoles $hostRoles -Context $context @kindsOf
            if ($found['Rule'] -ceq '') {
                if ($found['KeptBy'] -cne '') { $Run.NoiseCounts[$found['Would']][$keptKey[$found['KeptBy']]]++ }
                continue
            }
            $counts = $Run.NoiseCounts[$found['Rule']]
            $row['DroppedBy'] = $found['Rule']
            $counts['Rows']++
            $ofRow = $ruleOf
            if ($null -ne $previousRules -and $row['Records'][0]['Installation'] -ceq 'previous') { $ofRow = $previousRuleOf }
            $caveat = Get-NoiseCaveat -Row $row -Rule $ofRow[$found['Rule']] -OwnSids $WindowsOwnSids -Needed $context[$found['Rule']]
            if ($caveat -cne '') {
                Add-RowCaveat -Row $row -Caveat $caveat
                $counts['Caveats'][$caveat] = 1 + $counts['Caveats'][$caveat]
            }
        }
    }

    foreach ($name in $context.Keys) {
        $needed = $context[$name]
        $Run.NoiseCounts[$name]['Needs'] = $needed['Needs']
        if ($needed['Needs'] -cne 'the service''s own file') { continue }
        if ($null -eq $needed['ServicesAsSet']) { $Run.NoiseCounts[$name]['NotChecked'] = [string]$facts['ServicesReason'] }
        else { $Run.NoiseCounts[$name]['ServicesKept'] = [string[]]@($needed['ServiceOf'].Values | Where-Object { $needed['ServicesAsSet'] -cnotcontains $_ } | Sort-Object -Unique) }
    }

    $outputs = [string[]]@(foreach ($output in $Run['EventLogOutputs']) { $output['OutputFile'] })
    $records = Get-NoiseRecordCount -Rows $Run['Rows'] -Rules $hostRules -Outputs $outputs
    if ($null -ne $Run['RecordCounts']) { $Run.RecordCounts['Dropped'] = $records['Dropped'] }
    foreach ($name in $Run.NoiseCounts.Keys) {
        $counts = $Run.NoiseCounts[$name]
        $counts['ByOutput'] = $records['ByRule'][$name]
        foreach ($count in $counts['ByOutput'].Values) { $counts['Records'] += $count }
        Add-RunLogField -Run $Run -Label 'Noise rule' -Value (Get-NoiseRuleText -Name $name -Counts $counts)
    }
}
