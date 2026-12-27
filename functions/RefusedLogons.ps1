# SPDX-License-Identifier: 0BSD
# Copyright (C) 2026 by outis
#
# Functions of noctuary, read by noctuary.ps1; not a script to run.

# Stage 3: 3-refused-logons
# A run of attempts ($AttemptRuns) told as one row: what an analyst asks of
# them is how many there were, from where, for whom and until when.

function Get-AttemptPlace {
    # Where an attempt came from, as text to compare: the addresses in the Host
    # cell's text of the other side, else its client's name without case; on
    # the examined host itself the address the record gives for it (loopback),
    # '' for none; '?' from a host the record does not name. -FieldRoles,
    # -SpecialValues: by RecordKind. Pure.
    param([hashtable]$Record, [string]$OtherSide, $FieldRoles, $SpecialValues)
    if ([string]::Equals($OtherSide, '?', [StringComparison]::Ordinal)) { return '?' }
    if ($OtherSide.Length -gt 0) { return (Get-OtherSidePlace -OtherSide $OtherSide -Held @())['Keys'] -join ' ' }
    foreach ($kind in $Record['Kinds']) {
        if (-not $FieldRoles.ContainsKey($kind)) { continue }
        foreach ($role in $FieldRoles[$kind]) {
            $name = $role['Field']
            if ($role['Form'] -cne 'address' -or $role['Side'] -cne 'source' -or -not $Record['Fields'].ContainsKey($name)) { continue }
            $value = [string]$Record['Fields'][$name]
            if ((Get-HostValueMeaning -Kinds $Record['Kinds'] -Field $name -Value $value -SpecialValues $SpecialValues) -ceq 'examined host') { return $value }
        }
    }
    return ''
}

function Get-AttemptOtherSide {
    # The other side of the record of an attempt alone, as the Host cell gives
    # it: '' for one made on the examined host itself. -FieldRoles,
    # -SpecialValues: by RecordKind. Pure.
    param([hashtable]$Record, $FieldRoles, $SpecialValues, [hashtable]$HostFacts)
    $row = @{ Records = @($Record); Traces = @(@{ Part = 'foundational'; Side = 'either' }); CrossReferences = @() }
    $named = Get-RowHost -Row $row -FieldRoles $FieldRoles -SpecialValues $SpecialValues -HostFacts $HostFacts
    if ($named['ExaminedSide'] -cne 'destination') { return '' }
    return $named['OtherSide']
}

function Get-OutsideAttempt {
    # The refused logons outside the date window, of which no row is made: a
    # List[object] of @{ Records; OtherSide; OrderTicks; Time; TimeKnownUtc;
    # Placement }, as a row of one gives them. -Records: every one of their
    # kind. Thousands can have the same values, whose other side is asked
    # once. -FieldRoles, -SpecialValues: by RecordKind. Pure.
    param($Records, [bool]$KnownUtc, $FieldRoles, $SpecialValues, [hashtable]$HostFacts)
    $outside = [System.Collections.Generic.List[object]]::new()
    $fieldsOf = [System.Collections.Generic.Dictionary[string, object]]::new() # the kinds of a record to the fields that can name a host
    $sideOf = [System.Collections.Generic.Dictionary[string, string]]::new()
    foreach ($record in $Records) {
        if ($record['Placement'] -cne 'Outside' -or $record['OrderTicks'] -lt 0) { continue }
        $key = $record['Kinds'] -join '|'
        if (-not $fieldsOf.ContainsKey($key)) {
            $fieldsOf[$key] = @(foreach ($kind in $record['Kinds']) {
                if (-not $FieldRoles.ContainsKey($kind)) { continue }
                foreach ($role in $FieldRoles[$kind]) { if ($role['Party'] -ceq 'host' -and $role['Form'] -cne 'port') { $role['Field'] } }
            })
        }
        foreach ($name in $fieldsOf[$key]) { if ($record['Fields'].ContainsKey($name)) { $key += "`n" + $name + '=' + $record['Fields'][$name] } }
        if (-not $sideOf.ContainsKey($key)) { $sideOf[$key] = Get-AttemptOtherSide -Record $record -FieldRoles $FieldRoles -SpecialValues $SpecialValues -HostFacts $HostFacts }
        $outside.Add(@{ Records = @($record); OtherSide = $sideOf[$key]; OrderTicks = $record['OrderTicks']; Time = $record['Time']; TimeKnownUtc = $KnownUtc; Placement = 'Outside' })
    }
    return ,$outside
}

function Get-AcceptedPlace {
    # What a record of an attempt that succeeded ends the runs of: @{ Places;
    # OnHost }. Places: string[], each place it names (Get-AttemptPlace), its
    # address and its client's name apart. OnHost: whether it came from the
    # examined host itself, so that it ends the runs of its account that give
    # no place. -FieldRoles, -SpecialValues: by RecordKind. Pure.
    param([hashtable]$Record, $FieldRoles, $SpecialValues, [hashtable]$HostFacts)
    $other = Get-AttemptOtherSide -Record $Record -FieldRoles $FieldRoles -SpecialValues $SpecialValues -HostFacts $HostFacts
    $places = [System.Collections.Generic.List[string]]::new()
    $place = Get-AttemptPlace -Record $Record -OtherSide $other -FieldRoles $FieldRoles -SpecialValues $SpecialValues
    if ($place.Length -gt 0) { $places.Add($place) }
    if ($other -cmatch '^(.+) \([^()]*\)\z') { $places.Add($Matches[1].ToUpperInvariant()) }
    return @{ Places = $places; OnHost = ($other.Length -eq 0) }
}

function Get-FieldOfForm {
    # The fields of a record of -Kinds that hold what -Forms names ($FieldRoles'
    # Form): a HashSet[string]. -FieldRoles: by RecordKind. Pure.
    param($Kinds, [string[]]$Forms, $FieldRoles)
    $fields = [System.Collections.Generic.HashSet[string]]::new()
    foreach ($kind in $Kinds) {
        if (-not $FieldRoles.ContainsKey($kind)) { continue }
        foreach ($role in $FieldRoles[$kind]) { if ($role['Form'] -cin $Forms) { $null = $fields.Add($role['Field']) } }
    }
    return ,$fields
}

function Find-AttemptRun {
    # The runs of attempts: a List[object] of List[object] of rows, each in the
    # clock's order. -Rows: the attempts, each of one record; -Accepted: each
    # that succeeded, @{ Ticks; Id; Installation; Places; OnHost; Account;
    # IsAnonymous }, Places and OnHost as Get-AcceptedPlace gives them; -HostChanges: the
    # places the host started or stopped at. A run from an address, or a client's name, ends
    # where the account, a value of -SameFields (a name or a domain in any
    # letter case) or whom the row is put down to changes, by an attempt of
    # -CountedOnly too where its record shows another, and at a success
    # from there, whoever it is for. With neither to
    # go by, each account and its values have a run of their own, which a
    # success of that account on the host itself ends. Every run ends where the
    # host started or stopped, where its next attempt is $RefusedLogonGap or more
    # after its last, and where the clock was set back over its last attempt, so
    # that its last is never before its first. An installation of Windows has
    # runs and refusals of its own, which a success in the other leaves.
    # Each of -Accepted gets RefusedBefore: @{ Count; First; Last; HasOutside;
    # ByName }, the attempts, whoever they were for, refused from the places it
    # names since the last success from there and the last of -HostChanges, one
    # of -Rows or -CountedOnly each; $null for none, and for an anonymous one,
    # which is no such success. HasOutside: one is outside the date window.
    # ByName: the success gives an address, and one of them the client's name
    # alone. -CountedOnly: attempts that make no run (Get-OutsideAttempt's form,
    # or a row). One made on the examined host itself, or from a host its record
    # does not name, is not counted.
    # -FieldRoles, -SpecialValues: by RecordKind.
    param($Rows, $CountedOnly, $Accepted, [long[]]$HostChanges, [string]$AccountField, [string[]]$SameFields, $FieldRoles, $SpecialValues)
    # Everything on the clock in one order: at one place a start or stop
    # first, then the records as they were read.
    $marks = [System.Collections.Generic.List[object]]::new()
    $order = [System.Collections.Generic.List[string]]::new()
    foreach ($ticks in $HostChanges) { $marks.Add($null); $order.Add($ticks.ToString('D19')) }
    foreach ($success in $Accepted) { $marks.Add($success); $order.Add($success['Ticks'].ToString('D19') + $success['Id'].ToString('D10')) }
    foreach ($row in $Rows) { $marks.Add($row); $order.Add($row['OrderTicks'].ToString('D19') + $row['Records'][0]['Id'].ToString('D10')) }
    $countedOnlyFrom = $marks.Count
    foreach ($row in $CountedOnly) { $marks.Add($row); $order.Add($row['OrderTicks'].ToString('D19') + $row['Records'][0]['Id'].ToString('D10')) }
    $keys = $order.ToArray()
    $positions = [int[]]::new($keys.Length)
    for ($i = 0; $i -lt $positions.Length; $i++) { $positions[$i] = $i }
    [Array]::Sort($keys, $positions, [System.StringComparer]::Ordinal)

    $runs = [System.Collections.Generic.List[object]]::new()
    # By installation, the runs not ended: a place to its identities, each to its run.
    $openOf = @{ current = [System.Collections.Generic.Dictionary[string, object]]::new(); previous = [System.Collections.Generic.Dictionary[string, object]]::new() }
    $placeOf = [System.Collections.Generic.Dictionary[string, string]]::new() # an OtherSide to its place, where it names one
    # By installation, a place to its @{ Count; First; Last; HasOutside; ByName }.
    $refusedOf = @{ current = [System.Collections.Generic.Dictionary[string, object]]::new(); previous = [System.Collections.Generic.Dictionary[string, object]]::new() }
    $namedFields = $null
    foreach ($position in $positions) {
        $mark = $marks[$position]
        if ($null -eq $mark) { foreach ($held in @($openOf.Values) + @($refusedOf.Values)) { $held.Clear() }; continue }
        $isSuccess = $mark.ContainsKey('Places')
        if ($isSuccess) { $installation = $mark['Installation'] } else { $installation = $mark['Records'][0]['Installation'] }
        $open = $openOf[$installation]
        $refused = $refusedOf[$installation]
        if ($isSuccess) {
            $mark['RefusedBefore'] = $null
            foreach ($place in $mark['Places']) {
                $null = $open.Remove($place)
                $since = $null
                if ($mark['IsAnonymous'] -or -not $refused.TryGetValue($place, [ref]$since)) { continue }
                $null = $refused.Remove($place)
                $since['ByName'] = -not [string]::Equals($place, $mark['Places'][0], [StringComparison]::Ordinal)
                $before = $mark['RefusedBefore']
                if ($null -eq $before) { $mark['RefusedBefore'] = $since; continue }
                # By its address and by its client's name.
                $before['Count'] += $since['Count']
                $before['HasOutside'] = $before['HasOutside'] -or $since['HasOutside']
                $before['ByName'] = $true
                if ($since['First']['OrderTicks'] -lt $before['First']['OrderTicks']) { $before['First'] = $since['First'] }
                if ($since['Last']['OrderTicks'] -gt $before['Last']['OrderTicks']) { $before['Last'] = $since['Last'] }
            }
            if ($mark['OnHost']) { $null = $open.Remove("`n" + $mark['Account'].ToUpperInvariant()) }
            continue
        }
        $side = $mark['OtherSide']
        $place = $null
        if (-not $placeOf.TryGetValue($side, [ref]$place)) {
            $place = Get-AttemptPlace -Record $mark['Records'][0] -OtherSide $side -FieldRoles $FieldRoles -SpecialValues $SpecialValues
            if ($side.Length -gt 0) { $placeOf[$side] = $place }
        }
        $isNamed = $place.Length -gt 0 -and -not [string]::Equals($place, '?', [StringComparison]::Ordinal)
        if ($isNamed -and $side.Length -gt 0) {
            $since = $null
            if (-not $refused.TryGetValue($place, [ref]$since)) { $since = @{ Count = 0; First = $mark; Last = $null; HasOutside = $false; ByName = $false }; $refused[$place] = $since }
            $since['Count']++
            if ($mark['Placement'] -ceq 'Outside') { $since['HasOutside'] = $true }
            $since['Last'] = $mark
        }
        $fields = $mark['Records'][0]['Fields']
        if ($position -ge $countedOnlyFrom) {
            if (-not $isNamed -or -not $open.ContainsKey($place)) { continue }
            # A named place has one run open: an account or a reason that this
            # one shows to be another ends it.
            $runFields = @($open[$place].Values)[0][0]['Records'][0]['Fields']
            foreach ($name in @($AccountField) + $SameFields) {
                if ($fields.ContainsKey($name) -and -not [string]::Equals([string]$fields[$name], $runFields[$name], [System.StringComparison]::OrdinalIgnoreCase)) {
                    $null = $open.Remove($place)
                    break
                }
            }
            continue
        }
        $account = $fields[$AccountField].ToUpperInvariant()
        # The logon type is the kind of action; the place and the accounts, the
        # attribution's basis.
        $identity = $account + "`n" + $place
        if ($null -eq $namedFields) { $namedFields = Get-FieldOfForm -Kinds $mark['Records'][0]['Kinds'] -Forms 'name', 'domain' -FieldRoles $FieldRoles }
        foreach ($name in $SameFields) {
            $value = $fields[$name]
            if ($namedFields.Contains($name)) { $value = $value.ToUpperInvariant() }
            $identity += "`n" + $value
        }
        $identity += "`n" + ($mark['Accounts'] -join '|')
        if (-not $isNamed) { $place = "`n" + $account }
        if (-not $open.ContainsKey($place)) { $open[$place] = [System.Collections.Generic.Dictionary[string, object]]::new() }
        $run = $null
        if ($open[$place].TryGetValue($identity, [ref]$run)) {
            $pause = $mark['Time'] - $run[$run.Count - 1]['Time']
            if ($pause -ge [TimeSpan]::Zero -and $pause -lt $RefusedLogonGap) { $run.Add($mark); continue }
        }
        if ($isNamed) { $open[$place].Clear() }
        $run = [System.Collections.Generic.List[object]]::new()
        $run.Add($mark)
        $open[$place][$identity] = $run
        $runs.Add($run)
    }
    return ,$runs
}

function Get-SharedRecord {
    # What every one of -Records holds: @{ Record; Differ }. Record: the first,
    # with the kinds all are of and the fields that have one value in all,
    # names and domains compared without case, an address however it is
    # written, and each written as the first has it; the records are not
    # changed. Differ: each other field to @{ Values; LeftOut }, how many
    # values it has and whether a record gives none: '', '-' and what
    # -SpecialValues holds as none are no value. -FieldRoles, -SpecialValues:
    # by RecordKind. Pure.
    param($Records, $FieldRoles, $SpecialValues)
    $kinds = [System.Collections.Generic.List[string]]::new([string[]]$Records[0]['Kinds'])
    $valuesOf = [System.Collections.Generic.Dictionary[string, System.Collections.Generic.HashSet[string]]]::new()
    $heldBy = [System.Collections.Generic.Dictionary[string, int]]::new()
    $namedFields = Get-FieldOfForm -Kinds $kinds -Forms 'name', 'domain' -FieldRoles $FieldRoles
    $addressFields = Get-FieldOfForm -Kinds $kinds -Forms 'address' -FieldRoles $FieldRoles
    foreach ($record in $Records) {
        if ($record['Kinds'].Count -ne $kinds.Count -or ($record['Kinds'] -join '|') -cne ($kinds -join '|')) {
            foreach ($kind in $kinds.ToArray()) { if ($record['Kinds'] -cnotcontains $kind) { $null = $kinds.Remove($kind) } }
        }
        foreach ($field in $record['Fields'].GetEnumerator()) {
            $name = $field.Key
            if (-not $valuesOf.ContainsKey($name)) {
                $compare = [System.StringComparer]::Ordinal
                if ($namedFields.Contains($name)) { $compare = [System.StringComparer]::OrdinalIgnoreCase }
                $valuesOf[$name] = [System.Collections.Generic.HashSet[string]]::new([System.Collections.Generic.IEqualityComparer[string]]$compare)
                $heldBy[$name] = 0
            }
            $null = $valuesOf[$name].Add($field.Value -join "`n")
            $heldBy[$name]++
        }
    }
    $shared = $Records[0].Clone()
    $shared['Kinds'] = $kinds.ToArray()
    $shared['Fields'] = [System.Collections.Generic.Dictionary[string, object]]::new()
    $differ = [System.Collections.Specialized.OrderedDictionary]::new([System.StringComparer]::Ordinal)
    foreach ($field in $valuesOf.GetEnumerator()) {
        $name = $field.Key
        $values = $field.Value
        if ($values.Count -gt 1 -and $addressFields.Contains($name)) {
            $values = [System.Collections.Generic.HashSet[string]]::new([string[]]@(foreach ($value in $values) {
                $address = ConvertTo-IpAddress -Text $value
                if ($null -eq $address) { $value } else { $address.ToString() }
            }))
        }
        $leftOut = $heldBy[$name] -lt $Records.Count
        if ($values.Count -eq 1 -and -not $leftOut) { $shared['Fields'][$name] = $Records[0]['Fields'][$name]; continue }
        $number = $values.Count
        $nothing = [System.Collections.Generic.HashSet[string]]::new([string[]]@('', '-'))
        foreach ($kind in $kinds) {
            if (-not $SpecialValues.ContainsKey($kind)) { continue }
            foreach ($special in $SpecialValues[$kind]) { if ($special['Means'] -ceq 'no value' -and $special['Field'] -ceq $name) { $null = $nothing.Add($special['Value']) } }
        }
        foreach ($value in $nothing) { if ($values.Contains($value)) { $number--; $leftOut = $true } }
        $differ[$name] = @{ Values = $number; LeftOut = $leftOut }
    }
    return @{ Record = $shared; Differ = $differ }
}

function Join-AttemptRun {
    # The one row of a run of several attempts: the first's, with every
    # attempt's records and caveats, and Attempts: Count, how many; Last, the
    # last one's @{ Time; KnownUtc }; Shared and Differ, Get-SharedRecord's;
    # Rows, the attempts' own rows, which it leaves as they are; MetBy, empty
    # here (Add-MeetingAttempt). Each record an attempt took in is on the run's
    # row, its entry of CrossReferences a copy with Attempt, the attempt's place
    # in Rows, in their order. The other side is what all name. -Attempts: a run
    # of Find-AttemptRun's. -FieldRoles, -SpecialValues: by RecordKind. Pure.
    param($Attempts, $FieldRoles, $SpecialValues, [hashtable]$HostFacts)
    $first = $Attempts[0]
    $last = $Attempts[$Attempts.Count - 1]
    $records = [object[]]::new($Attempts.Count)
    $traces = [object[]]::new($Attempts.Count)
    $caveats = [System.Collections.Generic.List[string]]::new()
    $takenIn = [System.Collections.Generic.List[object]]::new()
    $row = $first.Clone()
    $isOneSide = $true
    for ($i = 0; $i -lt $Attempts.Count; $i++) {
        $attempt = $Attempts[$i]
        $records[$i] = $attempt['Records'][0]
        $traces[$i] = $attempt['Traces'][0]
        foreach ($caveat in $attempt['Caveats']) { if (-not $caveats.Contains($caveat)) { $caveats.Add($caveat) } }
        # An attempt has no other entry: Invoke-RefusedLogonRun's $isWhole.
        foreach ($reference in $attempt['CrossReferences']) {
            $entry = $reference.Clone()
            $entry['Attempt'] = $i
            $takenIn.Add($entry)
        }
        if ($attempt['Placement'] -ceq 'KeptOnMargin') { $row['Placement'] = 'KeptOnMargin' }
        if (-not [string]::Equals($attempt['OtherSide'], $first['OtherSide'], [StringComparison]::Ordinal)) { $isOneSide = $false }
    }
    $shared = Get-SharedRecord -Records $records -FieldRoles $FieldRoles -SpecialValues $SpecialValues
    $row['Records'] = $records
    $row['Traces'] = $traces
    $row['CrossReferences'] = $takenIn.ToArray()
    $row['Caveats'] = $caveats.ToArray()
    $row['Attempts'] = @{
        Count = $Attempts.Count; Last = @{ Time = $last['Time']; KnownUtc = $last['TimeKnownUtc'] }
        Shared = $shared['Record']; Differ = $shared['Differ']; Rows = $Attempts
        MetBy = [System.Collections.Generic.Dictionary[string, object]]::new()
    }
    if (-not $isOneSide) {
        $row['OtherSide'] = (Get-RowHost -Row (Get-ShownRow -Row $row) -FieldRoles $FieldRoles -SpecialValues $SpecialValues -HostFacts $HostFacts)['OtherSide']
    }
    return $row
}

function Add-MeetingAttempt {
    # Keeps on a row of several attempts which of them meet what gives it a
    # match: MetBy, a match's Indicator, of a condition over several actions
    # its Behaviour, or of a case indicator its Name, to @{ Places; First;
    # Last }, their places in its Attempts.Rows, which are in the clock's
    # order. -Places: some of them, the lowest first.
    param([hashtable]$Attempts, [string]$Match, [int[]]$Places)
    $met = $null
    if (-not $Attempts['MetBy'].TryGetValue($Match, [ref]$met)) {
        $met = @{ Places = [System.Collections.Generic.HashSet[int]]::new(); First = $Places[0]; Last = $Places[$Places.Length - 1] }
        $Attempts['MetBy'][$Match] = $met
    }
    $met['Places'].UnionWith($Places)
    if ($Places[0] -lt $met['First']) { $met['First'] = $Places[0] }
    if ($Places[$Places.Length - 1] -gt $met['Last']) { $met['Last'] = $Places[$Places.Length - 1] }
}

function Add-RefusedBefore {
    # Puts on the row of each logon of -Accepted (Find-AttemptRun's) that got
    # in directly after refused ones RefusedBefore: @{ Count; First; Last;
    # RecordKind }, First and Last each a time, @{ Time; KnownUtc }; with a
    # caveat where one of them is outside the date window, and one where only
    # the client's name ties one to the logon's address. The row is the
    # logon's own, or the one its own folded into, else the first its record
    # stands in, such as a reconnect's. Of two such logons on one row the
    # larger number stands, with its times and caveats.
    # None for a logon from an address of -Held, the examined host's
    # (Get-OtherSidePlace).
    param($Rows, $Accepted, $Held, [string]$RecordKind)
    $rowOf = [System.Collections.Generic.Dictionary[int, object]]::new() # by the Id of the logon's record; $null until one is found
    foreach ($success in $Accepted) { if ($null -ne $success['RefusedBefore']) { $rowOf[$success['Id']] = $null } }
    if ($rowOf.Count -eq 0) { return }
    $own = [System.Collections.Generic.HashSet[int]]::new()
    foreach ($row in $Rows) {
        if ($row['OtherSide'].Length -eq 0) { continue }
        for ($i = 0; $i -lt $row['Records'].Count; $i++) {
            $id = $row['Records'][$i]['Id']
            if (-not $rowOf.ContainsKey($id) -or $own.Contains($id)) { continue }
            $isOwn = $row['Traces'][$i]['Part'] -ceq 'foundational'
            if ($isOwn) { $null = $own.Add($id) }
            if ($isOwn -or $null -eq $rowOf[$id]) { $rowOf[$id] = $row }
        }
        foreach ($reference in $row['CrossReferences']) {
            if (-not $reference['TakenIn'] -or -not $rowOf.ContainsKey($reference['Record']['Id'])) { continue }
            $null = $own.Add($reference['Record']['Id'])
            $rowOf[$reference['Record']['Id']] = $row
        }
    }
    $beforeOf = [System.Collections.Generic.Dictionary[object, object]]::new() # a row, by reference, to the RefusedBefore of its logon that has most
    foreach ($success in $Accepted) {
        $before = $success['RefusedBefore']
        if ($null -eq $before) { continue }
        $row = $rowOf[$success['Id']]
        if ($null -eq $row -or (Get-OtherSidePlace -OtherSide $row['OtherSide'] -Held $Held)['IsHeld']) { continue }
        if (-not $beforeOf.ContainsKey($row) -or $before['Count'] -gt $beforeOf[$row]['Count']) { $beforeOf[$row] = $before }
    }
    foreach ($pair in $beforeOf.GetEnumerator()) {
        $row = $pair.Key
        $before = $pair.Value
        $row['RefusedBefore'] = @{
            Count = $before['Count']; RecordKind = $RecordKind
            First = @{ Time = $before['First']['Time']; KnownUtc = $before['First']['TimeKnownUtc'] }
            Last = @{ Time = $before['Last']['Time']; KnownUtc = $before['Last']['TimeKnownUtc'] }
        }
        if ($before['HasOutside']) { Add-RowCaveat -Row $row -Caveat 'record: outside the date window, used for the refused logons before it' }
        if ($before['ByName']) { Add-RowCaveat -Row $row -Caveat 'host: refused logons before it counted by the client''s name, their records giving no address' }
    }
}

function Get-ShownRow {
    # The row as its Descriptor and Details speak of it: itself, or of several
    # attempts one whose only record is what all of them hold, so that no
    # attempt's own value is given for every one. Pure.
    param([hashtable]$Row)
    if ($null -eq $Row['Attempts']) { return $Row }
    $shown = $Row.Clone()
    $shown['Records'] = [object[]]@($Row['Attempts']['Shared'])
    $shown['Traces'] = [object[]]@($Row['Traces'][0])
    return $shown
}

function Invoke-RefusedLogonRun {
    # The step 'folding the refused logons': of the rows of each of
    # $AttemptRuns, every run of several attempts is one row, in the place of
    # its first; run.log says how many attempts are on how many rows. A row
    # that is not one attempt by one record that holds the account and the
    # reason, whatever that attempt took in, or that has no place on the clock,
    # is left as it is. A logon that got in directly after refused ones gets their number
    # (Add-RefusedBefore), for which those outside the date window count too.
    param([hashtable]$Run)
    $held = @(foreach ($text in $Run['HostFacts']['Addresses']) {
            $address = ConvertTo-IpAddress -Text $text
            if ($null -ne $address) { $address.ToString() }
        })
    $hostClock = $Run['HostClock']
    if ($null -eq $hostClock) { $hostClock = New-EmptyHostClock }
    $rolesByKind = Group-TableRow -Rows $FieldRoles -Field 'RecordKind'
    $specialByKind = Group-TableRow -Rows $SpecialValues -Field 'RecordKind'
    $broaderByNarrower = Group-TableRow -Rows $BroaderActions -Field 'Narrower'
    foreach ($kindOfRun in $AttemptRuns) {
        $isOfAction = [System.Collections.Generic.Dictionary[string, bool]]::new()
        $needed = [string[]]@($kindOfRun['AccountField']) + $kindOfRun['SameFields']
        $attempts = [System.Collections.Generic.List[object]]::new()
        $countedOnly = [System.Collections.Generic.List[object]]::new()
        if ($null -ne $Run['RecordsByKind'] -and $Run['RecordsByKind'].ContainsKey($kindOfRun['RecordKind'])) {
            $countedOnly = Get-OutsideAttempt -Records $Run['RecordsByKind'][$kindOfRun['RecordKind']] -KnownUtc $hostClock['WrittenKnownUtc'] `
                -FieldRoles $rolesByKind -SpecialValues $specialByKind -HostFacts $Run['HostFacts']
        }
        $seen = 0
        foreach ($row in $Run['Rows']) {
            $record = $row['Records'][0]
            if ($record['Kinds'] -cnotcontains $kindOfRun['RecordKind']) { continue }
            $action = $row['Actions'][0]
            if (-not $isOfAction.ContainsKey($action)) {
                $isOfAction[$action] = (Get-ActionAndBroader -Action $action -BroaderActions $broaderByNarrower).Contains($kindOfRun['Action'])
            }
            if (-not $isOfAction[$action]) { continue }
            $seen++
            if ($row['OrderTicks'] -lt 0) { continue }
            $isWhole = $row['Records'].Count -eq 1 -and $row['OtherTimes'].Count -eq 0
            foreach ($reference in $row['CrossReferences']) { if (-not $reference['TakenIn']) { $isWhole = $false } }
            foreach ($name in $needed) { if (-not $record['Fields'].ContainsKey($name) -or $record['Fields'][$name] -isnot [string]) { $isWhole = $false } }
            if ($isWhole) { $attempts.Add($row) } else { $countedOnly.Add($row) }
        }

        # One attempt alone, on the examined host itself: no run, and no logon to tell of it.
        $isAsked = $attempts.Count -gt 1
        foreach ($list in $attempts, $countedOnly) { foreach ($row in $list) { if ($isAsked) { break }; $isAsked = $row['OtherSide'].Length -gt 0 } }

        $runs = @()
        if ($isAsked) {
            $accepted = [System.Collections.Generic.List[object]]::new()
            if ($Run['RecordsByKind'].ContainsKey($kindOfRun['EndedBy'])) {
                foreach ($record in $Run['RecordsByKind'][$kindOfRun['EndedBy']]) {
                    if ($record['OrderTicks'] -lt 0) { continue }
                    $account = ''
                    if ($record['Fields'].ContainsKey($kindOfRun['AccountField'])) { $account = [string]$record['Fields'][$kindOfRun['AccountField']] }
                    $from = Get-AcceptedPlace -Record $record -FieldRoles $rolesByKind -SpecialValues $specialByKind -HostFacts $Run['HostFacts']
                    $accepted.Add(@{ Ticks = $record['OrderTicks']; Id = $record['Id']; Installation = $record['Installation']
                            Places = $from['Places']; OnHost = $from['OnHost']; Account = $account
                            IsAnonymous = $record['Kinds'] -ccontains $kindOfRun['Anonymous'] })
                }
            }
            $hostChanges = [System.Collections.Generic.List[long]]::new()
            foreach ($period in $Run['RunningPeriods']) {
                $hostChanges.Add($period['StartTicks'])
                if ($period['EndKnown']) { $hostChanges.Add($period['EndTicks']) }
            }
            $runs = Find-AttemptRun -Rows $attempts -CountedOnly $countedOnly -Accepted $accepted -HostChanges $hostChanges.ToArray() -AccountField $kindOfRun['AccountField'] `
                -SameFields $kindOfRun['SameFields'] -FieldRoles $rolesByKind -SpecialValues $specialByKind
            Add-RefusedBefore -Rows $Run['Rows'] -Accepted $accepted -Held $held -RecordKind $kindOfRun['RecordKind']
        }
        if ($seen -eq 0) { continue }
        $several = 0
        # A row, by reference, to the one in its place; $null for none.
        $inPlaceOf = [System.Collections.Generic.Dictionary[object, object]]::new()
        foreach ($attemptRun in $runs) {
            if ($attemptRun.Count -eq 1) { continue }
            $several++
            foreach ($attempt in $attemptRun) { $inPlaceOf[$attempt] = $null }
            $inPlaceOf[$attemptRun[0]] = Join-AttemptRun -Attempts $attemptRun -FieldRoles $rolesByKind -SpecialValues $specialByKind -HostFacts $Run['HostFacts']
        }
        if ($several -gt 0) {
            $rows = [System.Collections.Generic.List[object]]::new()
            foreach ($row in $Run['Rows']) {
                if (-not $inPlaceOf.ContainsKey($row)) { $rows.Add($row) } elseif ($null -ne $inPlaceOf[$row]) { $rows.Add($inPlaceOf[$row]) }
            }
            $Run['Rows'] = $rows
        }
        Add-RunLogField -Run $Run -Label 'Refused logons' -Value (
            "attempts: {0}`nrows: {1}`nrows of several attempts: {2}" -f (Format-Count $seen), (Format-Count ($seen - $inPlaceOf.Count + $several)), (Format-Count $several))
    }
}
