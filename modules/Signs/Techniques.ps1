# SPDX-License-Identifier: 0BSD
# Copyright (C) 2026 by outis
#
# Functions of noctuary, read by noctuary.ps1; not a script to run.

# Stage 3: 3-techniques
# The ATT&CK techniques a row shows, and the tactic its cell starts with (ADR
# 0008): those tied to a kind of record it holds, to its kind of action, to an indicator it matches,
# and those of a condition over several actions it met.

function Get-TieWay {
    # The ties of a kind of record as ways of the evaluator, for
    # New-ClauseStore: a List of @{ Owner; Kinds; Clauses; LeftOut }, Owner
    # the row of -Ties ($TechniqueTies) itself. An indicator's are
    # Get-SignTieWay's. Pure.
    param([object[]]$Ties)
    $ways = [System.Collections.Generic.List[object]]::new()
    foreach ($tie in $Ties) {
        if ($tie['Of'] -cne 'record') { continue }
        $ways.Add(@{ Owner = $tie; Kinds = [string[]]@($tie['Subject']); Clauses = $tie['Clauses']; LeftOut = 'unknown' })
    }
    return ,$ways
}

function Get-SignTieWay {
    # The ties of an indicator that have Clauses as such ways, one for each way
    # the indicator matches (-Tests: $IndicatorTests by Indicator) on one of the
    # tie's Kinds: the clauses of both, so that the record the indicator matches
    # is the one that has to meet the tie's. Owner: the tie's place in -Ties, as
    # text. Pure.
    param([object[]]$Ties, $Tests)
    $ways = [System.Collections.Generic.List[object]]::new()
    for ($i = 0; $i -lt $Ties.Count; $i++) {
        $tie = $Ties[$i]
        if ($tie['Of'] -cne 'indicator' -or $tie['Clauses'].Count -eq 0) { continue }
        foreach ($test in $Tests[$tie['Subject']]) {
            $kinds = [string[]]@(foreach ($kind in $test['Kinds']) { if ($tie['Kinds'] -ccontains $kind) { $kind } })
            if ($kinds.Count -gt 0) { $ways.Add(@{ Owner = [string]$i; Kinds = $kinds; Clauses = [object[]]($test['Clauses'] + $tie['Clauses']); LeftOut = 'unknown' }) }
        }
    }
    return ,$ways
}

function New-SignTieSet {
    # Those ways as Find-SignTie puts them to a row: @{ Ties; Store; Paths;
    # Lines }, $null where there is none. Store: for the events; Paths, Lines:
    # for a program's path alone and for the command line of a PowerShell
    # engine's start, which can meet an indicator too. A Run box key is in
    # Store, by each of its commands.
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '',
        Justification = 'Makes objects in memory; changes nothing outside them.')]
    param([object[]]$Ties, $Tests, [hashtable]$Reading)
    $ways = Get-SignTieWay -Ties $Ties -Tests $Tests
    if ($ways.Count -eq 0) { return $null }
    $kinds = [System.Collections.Generic.HashSet[string]]::new()
    foreach ($way in $ways) { $kinds.UnionWith([string[]]$way['Kinds']) }
    return @{
        Ties  = $Ties
        Store = New-ClauseStore -Ways $ways -RecordKinds $kinds -Reading $Reading
        Paths = New-PathSignSet -Ways $ways -Reading $Reading
        Lines = New-CommandLineSignSet -Ways $ways -Reading $Reading
    }
}

function Find-SignTie {
    # The ties of -Set (New-SignTieSet's) that a row's own records hold:
    # @{ Held; TimedOut }, a List of rows of $TechniqueTies each. TimedOut: those
    # not told for a pattern past its time. They say nothing of whether the row
    # still has the indicator's match.
    param([hashtable]$Row, [hashtable]$Set)
    $held = [System.Collections.Generic.HashSet[string]]::new()
    $timedOut = [System.Collections.Generic.HashSet[string]]::new()
    foreach ($record in $Row['Records']) {
        if ($record['PartOf'] -ne -1) { continue }
        foreach ($kind in $record['Kinds']) {
            if (-not $Set['Store'].Kinds.ContainsKey($kind)) { continue }
            $tested = @($record['Fields'])
            if ($kind -ceq 'RunMRU key') { $tested = @(foreach ($reading in (Get-RunBoxReading -Record $record)) { $reading['Fields'] }) }
            foreach ($fields in $tested) {
                $found = Find-ClauseMatch -Store $Set['Store'] -RecordKind $kind -Fields $fields
                $held.UnionWith([string[]]$found['Matched'])
                foreach ($entry in $found['Undecided']) { if ($entry['TimedOut']) { $null = $timedOut.Add($entry['Owner']) } }
            }
        }
    }
    foreach ($given in (Get-RowPathSign -Row $Row -Set $Set['Paths']), (Get-RowCommandLineSign -Row $Row -Set $Set['Lines'])) {
        if ($null -ne $given) { $held.UnionWith([string[]]$given['Matched']) }
    }
    $result = @{ Held = [System.Collections.Generic.List[object]]::new(); TimedOut = [System.Collections.Generic.List[object]]::new() }
    foreach ($place in $held) { $result['Held'].Add($Set['Ties'][[int]$place]) }
    foreach ($place in $timedOut) { $result['TimedOut'].Add($Set['Ties'][[int]$place]) }
    return $result
}

function Find-TechniqueTie {
    # The rows of $TechniqueTies that hold on a row, a List, each once: of its
    # own records, one that a record of the kind meets, for every role the
    # host may be (-HostRoles); of its action (-ActionTies, by Subject too); and of the indicators it matches (-IndicatorTies:
    # those ties by Subject), each with no Clauses, or that a record the
    # indicator matches meets (-SignTies: New-SignTieSet's), but none on a launch
    # only asked for, which shows no start. With FromOtherHost, only where the
    # action came from another host the row names. -Store: of Get-TieWay's
    # ways. A tie that cannot be told, a field left out, is not given; where
    # it is for a pattern past its time, and no other tie of that technique and
    # kind holds, -NotTold, a HashSet of texts, gets its words. A further part
    # of a text in parts is not read: its first part has the whole text.
    param([hashtable]$Row, $Store, $IndicatorTies, [string[]]$HostRoles, $NotTold = $null, $SignTies = $null, $ActionTies = @{})
    $held = [System.Collections.Generic.List[object]]::new()
    $fromOtherHost = $Row['ExaminedSide'] -ceq 'destination' -and $Row['OtherSide'].Length -gt 0 -and -not [string]::Equals($Row['OtherSide'], '?', [StringComparison]::Ordinal)
    foreach ($record in $Row['Records']) {
        if ($record['PartOf'] -ne -1) { continue }
        foreach ($kind in $record['Kinds']) {
            if (-not $Store.Kinds.ContainsKey($kind)) { continue }
            $found = Find-ClauseMatch -Store $Store -RecordKind $kind -Fields $record['Fields']
            foreach ($tie in $found['Matched']) {
                if ($held.Contains($tie) -or ($tie['FromOtherHost'] -and -not $fromOtherHost)) { continue }
                if (Test-RoleApplies -Roles $tie['Roles'] -HostRoles $HostRoles) { $held.Add($tie) }
            }
            if ($null -eq $NotTold) { continue }
            foreach ($entry in $found['Undecided']) {
                $tie = $entry['Owner']
                if (-not $entry['TimedOut'] -or ($tie['FromOtherHost'] -and -not $fromOtherHost)) { continue }
                if (Test-RoleApplies -Roles $tie['Roles'] -HostRoles $HostRoles) { $null = $NotTold.Add($tie['Technique'] + ' by ' + $tie['Subject']) }
            }
        }
    }
    foreach ($action in $Row['Actions']) { if ($ActionTies.ContainsKey($action)) { $held.AddRange([object[]]$ActionTies[$action]) } }
    $onlyAskedFor = $Row['Actions'].Count -eq 1 -and $Row['Actions'][0] -ceq 'program launch asked for'
    $ofSigns = $null
    foreach ($match in $Row['Matches']) {
        if ($onlyAskedFor -or $match['OfLaunch'] -or -not $IndicatorTies.ContainsKey($match['Indicator'])) { continue }
        foreach ($tie in $IndicatorTies[$match['Indicator']]) {
            if ($held.Contains($tie) -or ($tie['FromOtherHost'] -and -not $fromOtherHost)) { continue }
            if ($tie['Clauses'].Count -gt 0) {
                if ($null -eq $ofSigns) { $ofSigns = Find-SignTie -Row $Row -Set $SignTies }
                if (-not $ofSigns['Held'].Contains($tie)) {
                    if ($null -ne $NotTold -and $ofSigns['TimedOut'].Contains($tie)) { $null = $NotTold.Add($tie['Technique'] + ' by ' + $tie['Subject']) }
                    continue
                }
            }
            $held.Add($tie)
        }
    }
    if ($null -ne $NotTold -and $NotTold.Count -gt 0) {
        foreach ($tie in $held) { $null = $NotTold.Remove($tie['Technique'] + ' by ' + $tie['Subject']) }
    }
    return ,$held
}

function Get-RowTechnique {
    # The parts of a row's two cells: @{ Techniques; Tactics }, string[] each.
    # -Ties: Find-TechniqueTie's; -ConditionTechniques: the IDs its conditions
    # over several actions carry, whose strength is not judged. The tables by
    # their key (Group-TableRow).
    # Each technique once, by the best of its ties. The order: the strength's
    # rank; one whose tactic is stated before one whose is not; a record's,
    # an indicator's or an action's, a condition's; the ID. The knowledge base gives none
    # within a rank: an arrangement, not a claim. Tactics starts with the
    # first technique's: those it serves there, 'not told' where the knowledge
    # base says the record does not tell ('none' in the tables), else its only
    # one, else 'not stated'; then every other tactic of every technique, by
    # Place. Where an indicator's tie states none, what a record's of the same
    # technique does is its own too. Pure.
    param($Ties, [string[]]$ConditionTechniques, $Techniques, $Strengths, $Tactics)
    $claims = [System.Collections.Generic.List[object]]::new()
    foreach ($tie in $Ties) {
        $claims.Add(@{ Technique = $tie['Technique']; Strength = $tie['Strength']; Serves = $tie['Serves']; Source = [int]($tie['Of'] -cne 'record') })
        if ($tie['Of'] -ceq 'record' -or $tie['Serves'].Count -gt 0) { continue }
        foreach ($other in $Ties) {
            if ($other['Of'] -cne 'record' -or $other['Technique'] -cne $tie['Technique'] -or $other['Serves'].Count -eq 0) { continue }
            $claims.Add(@{ Technique = $tie['Technique']; Strength = $tie['Strength']; Serves = $other['Serves']; Source = 1 })
        }
    }
    foreach ($technique in $ConditionTechniques) {
        $claims.Add(@{ Technique = $technique; Strength = 'not judged'; Serves = @(); Source = 2 })
    }

    # The tactics served stand last in the key, so that of two ties alike in
    # all else the same one is taken whatever order they come in, and 'none'
    # before 'not stated'.
    $ordered = [System.Collections.Generic.SortedDictionary[string, object]]::new([System.StringComparer]::Ordinal)
    foreach ($claim in $claims) {
        $serves = $claim['Serves']
        if ($serves.Count -eq 0) { $serves = $Techniques[$claim['Technique']][0]['Tactics'] }
        if ($claim['Serves'].Count -eq 0 -and $serves.Count -ne 1) { $serves = @('not stated') }
        $claim['Starts'] = $serves
        $notStated = [int](-not $Tactics.ContainsKey($serves[0]))
        $key = '{0:d3}' -f $Strengths[$claim['Strength']][0]['Rank']
        $key = $key, $notStated, $claim['Source'], $claim['Technique'], ($serves -join ' ') -join "`0"
        $ordered[$key] = $claim
    }

    $techniqueParts = [System.Collections.Generic.List[string]]::new()
    $tacticParts = [System.Collections.Generic.List[string]]::new()
    $shown = [System.Collections.Generic.HashSet[string]]::new()
    $tacticsShown = [System.Collections.Generic.HashSet[string]]::new()
    $others = [System.Collections.Generic.SortedDictionary[int, string]]::new() # by Place
    foreach ($claim in $ordered.get_Values()) {
        if (-not $shown.Add($claim['Technique'])) { continue }
        $technique = $Techniques[$claim['Technique']][0]
        $part = $technique['Technique'] + ' ' + $technique['Name']
        if ($claim['Strength'] -ceq 'not judged') { $part += ' (strength not stated)' }
        $techniqueParts.Add($part)
        if ($techniqueParts.Count -eq 1) {
            $starts = [System.Collections.Generic.SortedDictionary[int, string]]::new()
            foreach ($name in $claim['Starts']) {
                if ($name -ceq 'none') { $name = 'not told' }
                if (-not $Tactics.ContainsKey($name)) { $tacticParts.Add($name); continue } # 'not told', 'not stated'
                $null = $tacticsShown.Add($name)
                $starts[$Tactics[$name][0]['Place']] = $name + ' ' + $Tactics[$name][0]['Name']
            }
            $tacticParts.AddRange($starts.get_Values())
        }
        foreach ($name in $technique['Tactics']) {
            if ($tacticsShown.Add($name)) { $others[$Tactics[$name][0]['Place']] = $name + ' ' + $Tactics[$name][0]['Name'] }
        }
    }
    $tacticParts.AddRange($others.get_Values())
    return @{ Techniques = $techniqueParts.ToArray(); Tactics = $tacticParts.ToArray() }
}

function Invoke-RowTechnique {
    # The step 'giving the rows their techniques': each row's Techniques and
    # Tactics, one pair of lists for the rows with the same ties, and
    # run.log's count of the rows with a technique, then, a line a
    # technique, of those it is not told on for a pattern past its time. With no row, nothing
    # to give or to log.
    param([hashtable]$Run)
    if ($Run.Rows.Count -eq 0) { return }
    $ways = Get-TieWay -Ties $TechniqueTies
    $kinds = [System.Collections.Generic.HashSet[string]]::new()
    foreach ($way in $ways) { $null = $kinds.Add($way['Kinds'][0]) }
    $reading = New-RunFieldReading -HostFacts $Run.HostFacts
    $store = New-ClauseStore -Ways $ways -RecordKinds $kinds -Reading $reading
    $indicatorTies = Group-TableRow -Rows @(foreach ($tie in $TechniqueTies) { if ($tie['Of'] -ceq 'indicator') { $tie } }) -Field 'Subject'
    $actionTies = Group-TableRow -Rows @(foreach ($tie in $TechniqueTies) { if ($tie['Of'] -ceq 'action') { $tie } }) -Field 'Subject'
    $signTies = New-SignTieSet -Ties $TechniqueTies -Tests (Group-TableRow -Rows $IndicatorTests -Field 'Indicator') -Reading $reading
    $byTechnique = Group-TableRow -Rows $Techniques -Field 'Technique'
    $byStrength = Group-TableRow -Rows $TieStrengths -Field 'Strength'
    $byTactic = Group-TableRow -Rows $Tactics -Field 'Tactic'
    $hostRoles = [string[]]$Run.HostFacts['Roles']

    $numberOf = [System.Collections.Generic.Dictionary[object, int]]::new() # a tie, by reference, to its number
    $givenOf = [System.Collections.Generic.Dictionary[string, object]]::new() # the numbers and conditions of a row's to its lists
    $rowsWithOne = 0
    $notTold = [System.Collections.Generic.HashSet[string]]::new() # the ties not told on one row, in words
    $rowsNotTold = [System.Collections.Specialized.OrderedDictionary]::new() # such words to their rows
    foreach ($row in $Run.Rows) {
        # Most rows can show none; the calls below are what the step costs.
        $mayShow = $row['Matches'].Count -gt 0
        foreach ($action in $row['Actions']) { if ($actionTies.ContainsKey($action)) { $mayShow = $true } }
        foreach ($record in $row['Records']) {
            if ($mayShow) { break }
            foreach ($kind in $record['Kinds']) { if ($kinds.Contains($kind)) { $mayShow = $true } }
        }
        if (-not $mayShow) { continue }
        $notTold.Clear()
        $held = Find-TechniqueTie -Row $row -Store $store -IndicatorTies $indicatorTies -HostRoles $hostRoles -NotTold $notTold -SignTies $signTies -ActionTies $actionTies
        # And those of a use that a task's run took, as on its own row (Invoke-IndicatorTest).
        foreach ($reference in $row['CrossReferences']) {
            if ($null -eq $reference['AsOwnRow']) { continue }
            foreach ($tie in (Find-TechniqueTie -Row $reference['AsOwnRow'] -Store $store -IndicatorTies $indicatorTies -HostRoles $hostRoles -NotTold $notTold -SignTies $signTies -ActionTies $actionTies)) {
                if (-not $held.Contains($tie)) { $held.Add($tie) }
            }
        }
        foreach ($name in $notTold) { $rowsNotTold[$name] += 1 }
        $ofConditions = [string[]]@(foreach ($match in $row['Matches']) { $match['Techniques'] })
        if ($held.Count + $ofConditions.Count -eq 0) { continue }
        $numbers = foreach ($tie in $held) {
            if (-not $numberOf.ContainsKey($tie)) { $numberOf[$tie] = $numberOf.Count }
            $numberOf[$tie]
        }
        $key = ($numbers -join ' ') + '|' + ($ofConditions -join ' ')
        if (-not $givenOf.ContainsKey($key)) {
            $givenOf[$key] = Get-RowTechnique -Ties $held -ConditionTechniques $ofConditions -Techniques $byTechnique -Strengths $byStrength -Tactics $byTactic
        }
        $row['Techniques'] = $givenOf[$key]['Techniques']
        $row['Tactics'] = $givenOf[$key]['Tactics']
        $rowsWithOne++
    }
    $Run.TechniquesNotTold = $rowsNotTold
    $said = 'rows with a technique: ' + (Format-Count $rowsWithOne)
    foreach ($name in $rowsNotTold.Keys) {
        $said += "`nnot told on {0}, a pattern not tested to its end: {1}" -f (Format-RowCount $rowsNotTold[$name]), $name
    }
    Write-RunLogField 'Techniques' $said
}
