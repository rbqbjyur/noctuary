# SPDX-License-Identifier: 0BSD
# Copyright (C) 2026 by outis
#
# Functions of noctuary, read by noctuary.ps1; not a script to run.

# Stage 2: 2-correlator
function Find-ConditionGroup {
    # The groups of rows that meet one condition over several actions (ADR
    # 0012), each a count: every row of one key in a run of AtLeast rows of
    # that key whose first and last lie within WithinSeconds on the host's
    # clock; runs that share a row are one group. A row's key is the one value
    # it holds of each of KeyFields in its RecordKind records, compared as
    # written, and its installation of Windows. A field left out, written empty,
    # with a value that means none or with two values makes no key. A row is of Action where one of its
    # kinds is it or a narrower one; one with no place on the clock is in no
    # group. A row's places are its Time's where OrderTicks is one of them
    # (several where the clock was set back over it), else OrderTicks alone. A
    # run is one only if it is with every place of its rows; a row whose own
    # places are further apart than WithinSeconds is in none. Gives Groups, a
    # List[object] of Lists of rows, each in the order of time (a row's
    # earliest place); NoKey, the count of the rows of Action with no key; and
    # SeveralPlaces, that of the rows with a key left out for their places.
    # Pure.
    param([hashtable]$Condition, $Rows, $BroaderActions, $SpecialValues, $HostClock)
    # The condition's kind of action and every narrower one, however far.
    $meeting = [System.Collections.Generic.HashSet[string]]::new()
    $null = $meeting.Add($Condition['Action'])
    do {
        $added = $false
        foreach ($narrower in $BroaderActions.Keys) {
            foreach ($pair in $BroaderActions[$narrower]) {
                if ($meeting.Contains($pair['Broader']) -and $meeting.Add($narrower)) { $added = $true }
            }
        }
    } while ($added)

    $within = [long]$Condition['WithinSeconds'] * [TimeSpan]::TicksPerSecond
    $clockStepped = $null -ne $HostClock -and $HostClock['Map'].Count -gt 1
    $noKey = 0
    $severalPlaces = 0
    # The places of each row in $byKey that has several, by the row itself.
    $placesOf = [System.Collections.Generic.Dictionary[object, long[]]]::new()
    $byKey = [System.Collections.Generic.Dictionary[string, System.Collections.Generic.List[object]]]::new()
    foreach ($row in $Rows) {
        if ($row['OrderTicks'] -eq -1 -or -not $meeting.Overlaps([string[]]$row['Actions'])) { continue }
        $key = $row['Records'][0]['Installation'] + '|'
        foreach ($field in $Condition['KeyFields']) {
            $values = Get-RowValue -Row $row -RecordKind $Condition['RecordKind'] -Field $field
            $none = $values.Count -ne 1 -or $values[0]['Value'].Length -eq 0
            if (-not $none) {
                # A special value named on any kind the record is holds for it.
                foreach ($kind in $values[0]['Record']['Kinds']) {
                    if (-not $SpecialValues.ContainsKey($kind)) { continue }
                    foreach ($special in $SpecialValues[$kind]) {
                        if ($special['Means'] -ceq 'no value' -and $special['Field'] -ceq $field -and
                            [string]::Equals($special['Value'], $values[0]['Value'], [StringComparison]::Ordinal)) { $none = $true }
                    }
                }
            }
            if ($none) { $key = $null; break }
            # The length before the value keeps two fields' values apart.
            $key += [string]$values[0]['Value'].Length + ':' + $values[0]['Value']
        }
        if ($null -eq $key) { $noKey++; continue }
        if ($clockStepped -and $null -ne $row['Time']) {
            $rowPlaces = Get-RowPlace -Row $row -HostClock $HostClock
            if ($rowPlaces.Count -gt 1 -and $rowPlaces -contains $row['OrderTicks']) {
                if ($rowPlaces[-1] - $rowPlaces[0] -gt $within) { $severalPlaces++; continue }
                $placesOf[$row] = $rowPlaces
            }
        }
        if (-not $byKey.ContainsKey($key)) { $byKey[$key] = [System.Collections.Generic.List[object]]::new() }
        $byKey[$key].Add($row)
    }

    $atLeast = $Condition['AtLeast']
    $groups = [System.Collections.Generic.List[object]]::new()
    foreach ($members in $byKey.Values) {
        $ticks = [long[]]::new($members.Count)
        $places = [int[]]::new($members.Count)
        for ($i = 0; $i -lt $members.Count; $i++) { $ticks[$i] = $members[$i]['OrderTicks']; $places[$i] = $i }
        $latest = $null # each member's latest place, where one of them has several
        if ($placesOf.Count -gt 0) {
            $latest = [long[]]$ticks.Clone()
            for ($i = 0; $i -lt $members.Count; $i++) {
                if (-not $placesOf.ContainsKey($members[$i])) { continue }
                $ticks[$i] = $placesOf[$members[$i]][0]
                $latest[$i] = $placesOf[$members[$i]][-1]
            }
        }
        [Array]::Sort($ticks, $places)
        $group = $null
        $held = -1 # the last place, in time order, that the group in hand holds
        for ($first = 0; $first + $atLeast -le $members.Count; $first++) {
            $last = $first + $atLeast - 1
            if ($ticks[$last] - $ticks[$first] -gt $within) { continue }
            if ($null -ne $latest) {
                # The next AtLeast rows whose latest place is within the time too.
                $run = [System.Collections.Generic.List[int]]::new()
                for ($i = $first; $i -lt $members.Count -and $run.Count -lt $atLeast -and $ticks[$i] - $ticks[$first] -le $within; $i++) {
                    if ($latest[$places[$i]] - $ticks[$first] -le $within) { $run.Add($i) }
                }
                if ($run.Count -lt $atLeast) { continue }
                $last = $run[$atLeast - 1]
            }
            if ($first -gt $held) {
                $group = [System.Collections.Generic.List[object]]::new()
                $groups.Add($group)
                $inGroup = [System.Collections.Generic.List[int]]::new() # its rows' places in time order, where $latest is made
                $held = $first - 1
            }
            if ($null -eq $latest) {
                for ($i = $held + 1; $i -le $last; $i++) { $group.Add($members[$places[$i]]) }
            } else {
                # A run can hold a row that an earlier one passed over.
                foreach ($i in $run) {
                    $at = $inGroup.BinarySearch($i)
                    if ($at -lt 0) { $inGroup.Insert(-bnot $at, $i); $group.Insert(-bnot $at, $members[$places[$i]]) }
                }
            }
            $held = [Math]::Max($held, $last)
        }
    }
    return @{ Groups = $groups; NoKey = $noKey; SeveralPlaces = $severalPlaces }
}

function Invoke-ConditionGroup {
    # The step 'testing conditions over several actions': every row of a group
    # that meets a condition gets that condition's match, and run.log names
    # each condition with its groups, each counted once, their rows, and the
    # rows left out for their key or their places, where there are any.
    # $Run.ConditionCounts keeps the first three for the overview. A row of
    # several attempts is tested as the row of each, and marked once.
    param([hashtable]$Run)
    $Run.ConditionCounts = [System.Collections.Specialized.OrderedDictionary]::new([System.StringComparer]::Ordinal)
    $broader = Group-TableRow -Rows $BroaderActions -Field 'Narrower'
    $special = Group-TableRow -Rows $SpecialValues -Field 'RecordKind'
    $rows = [System.Collections.Generic.List[object]]::new()
    $rowOf = [System.Collections.Generic.Dictionary[object, object]]::new() # an attempt's row, by reference, to the one it is told on, @{ Row; Place }
    foreach ($row in $(if ($GroupConditions.Count -gt 0) { $Run.Rows })) {
        if ($null -eq $row['Attempts']) { $rows.Add($row); continue }
        $place = 0
        foreach ($attempt in $row['Attempts']['Rows']) { $rows.Add($attempt); $rowOf[$attempt] = @{ Row = $row; Place = $place }; $place++ }
    }
    foreach ($condition in $GroupConditions) {
        $found = Find-ConditionGroup -Condition $condition -Rows $rows -BroaderActions $broader -SpecialValues $special -HostClock $Run.HostClock
        $match = New-Match -Name $condition['Name'] -Indicator '' -Behaviour $condition['Name'] -Criticality $condition['Criticality'] -Techniques $condition['Techniques']
        # A row has one key a condition, so it is in one group of it at most;
        # only one of several attempts can be in two.
        $marked = 0
        $isMarked = [System.Collections.Generic.HashSet[object]]::new()
        foreach ($group in $found['Groups']) {
            foreach ($row in $group) {
                if ($rowOf.ContainsKey($row)) {
                    $place = $rowOf[$row]['Place']
                    $row = $rowOf[$row]['Row']
                    Add-MeetingAttempt -Attempts $row['Attempts'] -Match $condition['Name'] -Places $place
                    if (-not $isMarked.Add($row)) { continue }
                }
                $row['Matches'] = [object[]]($row['Matches'] + $match)
                $marked++
            }
        }
        $Run.ConditionCounts[[string]$condition['Name']] = @{ Groups = $found['Groups'].Count; Rows = $marked; NoKey = $found['NoKey'] }
        $text = $condition['Name'] + "`ngroups: " + (Format-Count $found['Groups'].Count) + "`nrows marked: " + (Format-Count $marked)
        if ($found['NoKey'] -gt 0) { $text += "`nrows left out, no one value for the key: " + (Format-Count $found['NoKey']) }
        if ($found['SeveralPlaces'] -gt 0) {
            $text += "`nrows left out, the clock was set back over their time: " + (Format-Count $found['SeveralPlaces'])
        }
        Write-RunLogField 'Condition' $text
    }
}
