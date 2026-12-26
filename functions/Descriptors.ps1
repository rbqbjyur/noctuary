# SPDX-License-Identifier: 0BSD
# Copyright (C) 2026 by outis
#
# Functions of noctuary, read by noctuary.ps1; not a script to run.

# Stage 2: 2-descriptors
function Get-HeldKind {
    # The kinds of action and of record that the knowledge base's rows of a
    # table (-Held) speak of: HashSet[string], '<action>', a line break and
    # '<kind of record>'. A value of the record's header, which does not say
    # what happened, does not count. Pure.
    param([object[]]$Held)
    $kinds = [System.Collections.Generic.HashSet[string]]::new()
    foreach ($row in $Held) {
        if (-not $row['Field'].StartsWith('Header/', [System.StringComparison]::Ordinal)) { $null = $kinds.Add($row['Action'] + "`n" + $row['RecordKind']) }
    }
    return ,$kinds
}

function Join-OwnTableRow {
    # The knowledge base's rows of a table (-Held) with those of our own choice
    # (-Own) after them: an own row stands where the knowledge base has none
    # for its action and kind of record (Get-HeldKind), and from 90 on in its
    # place (-Order, the field that orders an action's rows) beside the
    # knowledge base's too; so does a field of a phrase from FieldPlace 90 on,
    # for where none of the knowledge base's for that piece has a value. So a
    # later answer of the knowledge base takes the own row's place. Pure.
    param([object[]]$Held, [object[]]$Own, [string]$Order)
    $heldFor = Get-HeldKind -Held $Held
    return @($Held; foreach ($row in $Own) {
            if (-not $heldFor.Contains($row['Action'] + "`n" + $row['RecordKind']) -or $row[$Order] -ge 90 -or $row['FieldPlace'] -ge 90) { $row }
        })
}

function Get-OwnDetailRow {
    # $OwnDetailOrder in $DetailFields' form: a row a field, ranked from 1; from
    # 90 Binary and the record's header, which do not say what happened. Where
    # the knowledge base ranks fields of the action and kind of record (-Held,
    # Get-HeldKind), only those it does not rank, from 90 on, after its. Pure.
    param([object[]]$Order, [object[]]$Held = @())
    $heldFor = Get-HeldKind -Held $Held
    $heldFields = [System.Collections.Generic.HashSet[string]]::new()
    foreach ($row in $Held) { $null = $heldFields.Add($row['Action'] + "`n" + $row['RecordKind'] + "`n" + $row['Field']) }
    foreach ($row in $Order) {
        $rank = 0
        $lastRank = 89
        $kind = $row['Action'] + "`n" + $row['RecordKind']
        $isHeld = $heldFor.Contains($kind)
        foreach ($field in $row['Fields']) {
            if ($isHeld -and $heldFields.Contains($kind + "`n" + $field)) { continue }
            if ($isHeld -or $field -ceq 'Binary' -or $field.StartsWith('Header/', [System.StringComparison]::Ordinal)) { $lastRank++; $place = $lastRank } else { $rank++; $place = $rank }
            @{ Action = $row['Action']; RecordKind = $row['RecordKind']; Field = $field; Rank = $place; Grade = $row['Grade']; RestsOn = $row['RestsOn'] }
        }
    }
}

function Get-DescriptorValue {
    # A value as a Descriptor has it: cut at $DescriptorValueLength; its length
    # alone where Details names its file, so that no start of it is taken for
    # the whole (Move-LongValue). Pure.
    param([string]$Value)
    if ($Value.Length -le $DescriptorValueLength) { return $Value }
    if ($Value.Length -gt $LongValueLength) { return '(' + (Format-Count $Value.Length) + ' characters)' }
    $length = $DescriptorValueLength
    # Never between the two halves of one character.
    if ([char]::IsHighSurrogate($Value[$length - 1])) { $length-- }
    return $Value.Substring(0, $length) + '...'
}

function Get-LoneSidField {
    # The fields that give an account by its SID with no field for its name
    # beside it: the one acted on, as a group's record gives its member, and of
    # a record that is no event's (-OtherRecordKinds) the one a program ran as
    # and the one who acted.
    # A HashSet of "<kind of record>`n<field>". Pure.
    param($FieldRoles, $OtherRecordKinds = @())
    $lone = [System.Collections.Generic.HashSet[string]]::new()
    $named = [System.Collections.Generic.HashSet[string]]::new()
    $notEvents = [string[]]@(foreach ($kind in $OtherRecordKinds) { $kind['Name'] })
    foreach ($role in $FieldRoles) {
        if ($role['Party'] -cne 'account') { continue }
        if ($role['Side'] -cne 'acted-on' -and -not ($role['Side'] -cin @('runs-as', 'acting') -and $notEvents -ccontains $role['RecordKind'])) { continue }
        if ($role['Form'] -ceq 'SID') { $null = $lone.Add($role['RecordKind'] + "`n" + $role['Field']) }
        elseif ($role['Form'] -cin @('name', 'qualified name')) { $null = $named.Add($role['RecordKind']) }
    }
    $null = $lone.RemoveWhere({ param($field) $named.Contains(($field -csplit "`n")[0]) })
    return ,$lone
}

function Get-RowDescriptor {
    # The row's Descriptor (ADR 0011): the phrase of its first action. A piece
    # takes the first of its fields, by FieldPlace, that a record of the row
    # holds with a value, '', a code (%% and a number, which names nothing)
    # and the field's NoValue being none; a piece with none is left out. A
    # value longer than $DescriptorValueLength is cut there and ends in '...';
    # of one longer than $LongValueLength only its length is given. The label
    # stands first unless a piece that replaces it has a value. A row of
    # several attempts says how many first ($AttemptLabels) and until when
    # last; a logon that got in directly after refused ones, after how many,
    # 'from there' where the phrase gives the address, else from what the Host
    # cell gives. Each match's addition goes on the end. An account given by
    # its SID alone (-LoneSidFields, Get-LoneSidField's) has its name before
    # it, where -NameOfSid holds one. A return code is in hexadecimal.
    # -Pieces: $DescriptorPieces by Action; -ActionKinds: $ActionKinds by Name.
    # Pure.
    param([hashtable]$Row, $Pieces, $ActionKinds, $NameOfSid = $null, $LoneSidFields = $null)
    $action = $Row['Actions'][0]
    $phrase = $ActionKinds[$action][0]['Label']
    $attempts = $Row['Attempts']
    if ($null -ne $attempts) {
        $number = Format-Count $attempts['Count']
        $phrase = $number + ' attempts: ' + $phrase
        foreach ($label in $AttemptLabels) { if ($label['Action'] -ceq $action) { $phrase = $label['Label'].Replace('{}', $number) } }
    }
    if ($Pieces.ContainsKey($action)) {
        # Each piece that has a value, under its place in the phrase.
        $filled = [System.Collections.Generic.SortedDictionary[int, object]]::new()
        foreach ($field in $Pieces[$action]) {
            $number = [int]$field['Piece']
            if ($filled.ContainsKey($number) -and $filled[$number]['Place'] -lt $field['FieldPlace']) { continue }
            # The row's own records first; no function call for them.
            $value = $null
            :own foreach ($record in $Row['Records']) {
                if ($record['Kinds'] -cnotcontains $field['RecordKind'] -or -not $record['Fields'].ContainsKey($field['Field'])) { continue }
                foreach ($text in $record['Fields'][$field['Field']]) {
                    if ($text.Length -gt 0 -and $text -cnotmatch '\A%%\d+\z' -and [Array]::IndexOf([string[]]$field['NoValue'], $text) -lt 0) { $value = $text; break own }
                }
            }
            if ($null -eq $value -and $Row['CrossReferences'].Count -gt 0) {
                foreach ($held in (Get-RowValue -Row $Row -RecordKind $field['RecordKind'] -Field $field['Field'])) {
                    if ($held['Value'].Length -gt 0 -and $held['Value'] -cnotmatch '\A%%\d+\z' -and [Array]::IndexOf([string[]]$field['NoValue'], $held['Value']) -lt 0) { $value = $held['Value']; break }
                }
            }
            if ($null -eq $value) { continue }
            if ($null -ne $NameOfSid -and $NameOfSid.ContainsKey($value) -and $LoneSidFields.Contains($field['RecordKind'] + "`n" + $field['Field'])) {
                $value = $NameOfSid[$value] + ' (' + $value + ')'
            }
            # A crash's program that is a service host, with what is read as the
            # service's name after it.
            if ($field['RecordKind'] -ceq 'Application Error 1000' -and $field['Field'] -ceq 'AppName' -and $value -imatch '\A(svchost\.exe)_(.+)\z') {
                $value = $Matches[1] + ' (read as service ' + $Matches[2] + ')'
            }
            if ($field['Field'] -ceq $ReturnCode['Field'] -and $field['RecordKind'] -ceq $ReturnCode['RecordKind']) {
                $hexadecimal = ConvertTo-HexadecimalCode -Value $value
                if ($hexadecimal -cne '') { $value = $hexadecimal }
            }
            if ($value.Length -gt $DescriptorValueLength) { $value = Get-DescriptorValue -Value $value }
            $filled[$number] = @{ Place = $field['FieldPlace']; Replaces = $field['InsteadOfLabel']; Text = $field['Text'].Replace('{}', $value) }
        }
        foreach ($piece in $filled.Values) {
            if ($piece['Replaces']) { $phrase = $piece['Text'] } else { $phrase += $piece['Text'] }
        }
    }
    if ($null -ne $attempts) {
        # To the second: Details have the time as the record gives it.
        $phrase += ', until ' + ((ConvertTo-TimeText -Time $attempts['Last']['Time'] -KnownUtc $attempts['Last']['KnownUtc']) -creplace '\.[0-9]{7}', '')
    }
    $before = $Row['RefusedBefore']
    if ($null -ne $before) {
        $phrase += ', after ' + (Format-Count $before['Count']) + ' refused logon'
        if ($before['Count'] -ne 1) { $phrase += 's' }
        $from = 'there'
        $other = $Row['OtherSide']
        if ($other -cnotmatch '\(([^()]*)\)\z' -or @($Matches[1] -csplit ', ' | Where-Object { $phrase.Contains($_) }).Count -eq 0) {
            $from = Get-DescriptorValue -Value ($other -creplace '\A\(([^()]*)\)\z', '$1')
        }
        $phrase += ' from ' + $from
    }
    foreach ($match in $Row['Matches']) { $phrase += $match['Addition'] }
    return $phrase
}

function Add-RowDetail {
    # One entry of a row's Details, unless that name has given that value
    # already. A value through a cross-reference has its tie in the label.
    param($Details, $Said, [string]$Name, [string]$Value, [string]$Via = '', [string]$RecordKind = '')
    if (-not $Said.Add($Name + "`n" + $Value)) { return }
    $label = $Name
    if ($Via -cne '') { $label = $Name + ' (via ' + $Via + ')' }
    $Details.Add(@{ Label = $label; Value = $Value; Via = $Via; Field = $Name; RecordKind = $RecordKind })
}

function Test-DetailValue {
    # Whether a field's value says anything: not empty, and not one
    # $SpecialValues (by RecordKind) holds as no value for a kind its record
    # is of. Pure.
    param([hashtable]$Record, [string]$Field, [string]$Value, $SpecialValues)
    if ($Value.Length -eq 0) { return $false }
    foreach ($kind in $Record['Kinds']) {
        if (-not $SpecialValues.ContainsKey($kind)) { continue }
        foreach ($special in $SpecialValues[$kind]) {
            if ($special['Means'] -ceq 'no value' -and $special['Field'] -ceq $Field -and [string]::Equals($special['Value'], $Value, [StringComparison]::Ordinal)) { return $false }
        }
    }
    return $true
}

function Test-AccountSaid {
    # Whether the account that one record's fields of one side give is among a
    # row's: its name, or with no name its SID. A name with a domain is not the
    # same name of another domain. Several names, domains or SIDs may be of
    # several accounts, so they are never said. Without case, as account names
    # compare. Pure.
    param([string[]]$Accounts, $Names, $Domains, $Sids)
    if ($Names.Count -gt 1 -or $Domains.Count -gt 1 -or $Sids.Count -gt 1) { return $false }
    if ($Names.Count -eq 0) { return $Sids.Count -eq 1 -and $Accounts -icontains $Sids[0] }
    foreach ($account in $Accounts) {
        if ($account -ieq $Names[0]) { return $true }
        if ($Domains.Count -eq 1) {
            if ($account -ieq ($Domains[0] + '\' + $Names[0])) { return $true }
        } elseif ($account.EndsWith('\' + $Names[0], [StringComparison]::OrdinalIgnoreCase)) { return $true }
    }
    return $false
}

function Get-DetailRank {
    # The ranked fields ($DetailFields by Action) of a kind of action, or with
    # none those of its nearest broader kind that ranks a field of a kind of
    # record the row holds. These without the fields that name an account:
    # Get-RowDetail's step 5 gives those of an account not in Account; and
    # without a field whose one value makes the record of its kind
    # (-KindTests, $RecordKindTests by RecordKind): the action says it. One
    # ranked from 90 on, by our own choice, stays: no action says it. A list,
    # empty where there are none. Pure.
    param([string]$Action, [hashtable]$Row, $DetailFields, $BroaderActions, $FieldRoles, $KindTests = @{})
    if ($DetailFields.ContainsKey($Action)) { return ,$DetailFields[$Action] }
    $ranked = [System.Collections.Generic.List[object]]::new()
    $held = [System.Collections.Generic.HashSet[string]]::new()
    foreach ($record in $Row['Records']) { $held.UnionWith([string[]]$record['Kinds']) }
    $fixed = [System.Collections.Generic.HashSet[string]]::new()
    foreach ($kind in $held) {
        if (-not $KindTests.ContainsKey($kind)) { continue }
        foreach ($test in $KindTests[$kind]) { if ($test['Test'] -ceq 'equals' -and $test['Values'].Count -eq 1) { $null = $fixed.Add($test['Field']) } }
    }
    foreach ($broader in (Get-ActionAndBroader -Action $Action -BroaderActions $BroaderActions)) {
        if (-not $DetailFields.ContainsKey($broader)) { continue }
        foreach ($field in $DetailFields[$broader]) {
            $kind = $field['RecordKind']
            if (-not $held.Contains($kind) -or ($field['Rank'] -lt 90 -and $fixed.Contains($field['Field']))) { continue }
            $namesAccount = $false
            if ($FieldRoles.ContainsKey($kind)) {
                foreach ($role in $FieldRoles[$kind]) {
                    if ($role['Field'] -ceq $field['Field'] -and $role['Party'] -ceq 'account' -and $role['Form'] -cne 'logon ID') { $namesAccount = $true }
                }
            }
            if (-not $namesAccount) { $ranked.Add($field) }
        }
        if ($ranked.Count -gt 0) { break }
    }
    return ,$ranked
}

function Test-OwnTimeText {
    # Whether -Text, a time in the timeline's form or as its tool wrote it, is
    # the record's own. Pure.
    param([hashtable]$Record, [string]$Text)
    if ($null -eq $Record['Time']) { return [string]::Equals($Record['TimeText'], $Text, [StringComparison]::Ordinal) }
    return [string]::Equals((ConvertTo-TimeText -Time $Record['Time'] -KnownUtc $false), $Text.TrimEnd('Z'), [StringComparison]::Ordinal)
}

function Get-RowDetail {
    # The row's Details (ADR 0011), the most telling first: a List[object] of
    # @{ Label; Value; Via; Field; RecordKind }, each of a field's values
    # once. Label: noctuary's own words ($FieldLabels), else the field's name
    # as the record gives it, which Field always is.
    #   1. of each of the row's actions in turn, its ranked fields or its
    #      nearest broader action's (Get-DetailRank), or with none those of its
    #      phrase; after every action's, those ranked from 90 on (our own
    #      choice: Binary, a header's, a logon's privileges); where none but
    #      those last and a logon ID gives a value, every field of the row's
    #      records, in the records' order; then a value of its phrase that the
    #      Descriptor cuts;
    #   2. the account that requested the action ($AttributionFields), of the
    #      action or a broader one;
    #   3. the row's other times, and each record's own that cannot be read;
    #   4. what its cross-references bring, and the time of one that has a Label;
    #   5. what is left that names a host, a port or an account not in
    #      Account.
    # A record's one text whose every value has a name (Add-DataPart) is left out.
    # A code whose meaning is held has it before it: "<meaning> (<code>)"; the
    # code of a logon type stands alone where the action's own label says both.
    # A return code that is not 0 is followed by the same in hexadecimal; a
    # reference to a message the record does not hold (-MessageReferences,
    # Get-MessageReferenceTable's), by those words; the logon type of a 4634
    # by its logon's where that is another (-LogonTypeOfLogoff,
    # Get-LogonTypeOfLogoff's).
    # A time stands under its time label in the timeline's form, at its rank
    # too; one whose text gives no time, as its text under that label. A value
    # that says nothing (Test-DetailValue) is left out. The tables:
    # $DetailFields and $DescriptorPieces by Action, $AttributionFields by
    # Action, $BroaderActions by Narrower, $FieldRoles, $SpecialValues,
    # $TimeFields and $RecordKindTests by RecordKind, $ActionKinds by Name. An
    # account given by its SID alone has its name before it, as in the
    # Descriptor (-NameOfSid, -LoneSidFields). -OpenValueLabels: the table. Pure.
    param([hashtable]$Row, $DetailFields, $Pieces, $AttributionFields, $BroaderActions, $FieldRoles, $SpecialValues, $TimeFields, $KindTests = @{}, $FieldLabels = $null, $ValueMeanings = @{}, $ActionKinds = @{}, $NameOfSid = $null, $LoneSidFields = $null, $OpenValueLabels = @(), $MessageReferences = $null, $LogonTypeOfLogoff = $null)
    $details = [System.Collections.Generic.List[object]]::new()
    $said = [System.Collections.Generic.HashSet[string]]::new()

    # The row's times as they are written, by time label.
    $times = [System.Collections.Generic.Dictionary[string, object]]::new()
    foreach ($time in (@(@{ Time = $Row['Time']; KnownUtc = $Row['TimeKnownUtc']; Label = $Row['TimeLabel'] }) + $Row['OtherTimes'])) {
        # A field's alone are looked up here: TimeCreated is none.
        if ($null -eq $time['Time'] -or $time['Label'] -ceq 'EvtxECmd TimeCreated') { continue }
        if (-not $times.ContainsKey($time['Label'])) { $times[$time['Label']] = [System.Collections.Generic.List[string]]::new() }
        $times[$time['Label']].Add((ConvertTo-TimeText -Time $time['Time'] -KnownUtc $time['KnownUtc']))
    }

    # What says nothing in each of the row's records: the rows of $SpecialValues
    # Test-DetailValue goes by. A function call costs fifty statements or more
    # (measured in PowerShell 7), so the loops over values make none, bar steps
    # 2 and 4, which few rows have.
    $nothingIn = [System.Collections.Generic.Dictionary[int, object[]]]::new() # by a record's Id
    foreach ($record in $Row['Records']) {
        $nothingIn[$record['Id']] = @(foreach ($kind in $record['Kinds']) {
            if (-not $SpecialValues.ContainsKey($kind)) { continue }
            foreach ($special in $SpecialValues[$kind]) { if ($special['Means'] -ceq 'no value') { $special } }
        })
    }

    # 1. The fields to give, each @{ Group; Record; Field; Value }: a group is
    # one rank or one piece of the phrase, whose fields carry one value.
    $leading = [System.Collections.Generic.List[object]]::new()
    $rankedLast = [System.Collections.Generic.List[object]]::new() # those ranked from 90 on, after every action's others
    $given = $false # one of them gives a value
    $group = 0
    foreach ($action in $Row['Actions']) {
        $fields = [System.Collections.Generic.SortedDictionary[int, object]]::new()
        if ($DetailFields.ContainsKey($action)) { $ranked = $DetailFields[$action] }
        else { $ranked = Get-DetailRank -Action $action -Row $Row -DetailFields $DetailFields -BroaderActions $BroaderActions -FieldRoles $FieldRoles -KindTests $KindTests }
        if ($ranked.Count -gt 0) {
            $place = 0
            foreach ($field in $ranked) { $place++; $fields[10000 * $field['Rank'] + $place] = $field }
        } elseif ($Pieces.ContainsKey($action)) {
            foreach ($field in $Pieces[$action]) { $fields[10000 * $field['Piece'] + $field['FieldPlace']] = $field }
        }
        $last = -1
        foreach ($entry in $fields.GetEnumerator()) {
            if ([Math]::Floor($entry.Key / 10000) -ne $last) { $last = [Math]::Floor($entry.Key / 10000); $group++ }
            $name = $entry.Value['Field']
            # Get-RowValue's values of the row's own records, without a call a field.
            $kind = $entry.Value['RecordKind']
            $seen = $null
            foreach ($record in $Row['Records']) {
                if ($record['Kinds'] -cnotcontains $kind -or -not $record['Fields'].ContainsKey($name)) { continue }
                if ($name -ceq 'Data' -and $record['Fields'].ContainsKey('DataAllNamed')) { continue }
                if ($null -eq $seen) { $seen = [System.Collections.Generic.HashSet[string]]::new() }
                foreach ($value in $record['Fields'][$name]) {
                    if (-not $seen.Add($value)) { continue }
                    $lead = @{ Group = $group; Record = $record; Field = $name; Value = $value }
                    if ($entry.Key -ge 900000) { $rankedLast.Add($lead); continue }
                    $leading.Add($lead)
                    if ($given) { continue }
                    $given = $value.Length -gt 0
                    foreach ($special in $nothingIn[$record['Id']]) {
                        if ($special['Field'] -ceq $name -and [string]::Equals($special['Value'], $value, [StringComparison]::Ordinal)) { $given = $false }
                    }
                    if (-not $given -or -not $FieldRoles.ContainsKey($kind)) { continue }
                    foreach ($role in $FieldRoles[$kind]) { if ($role['Field'] -ceq $name -and $role['Form'] -ceq 'logon ID') { $given = $false } }
                }
            }
        }
    }
    $leading.AddRange($rankedLast)
    if (-not $given) {
        $leading.Clear()
        foreach ($record in $Row['Records']) {
            # Never .Keys, as in step 5.
            foreach ($field in $record['Fields'].GetEnumerator()) {
                if ($field.Key -ceq 'ClockStep') { continue } # of two of these fields
                if ($field.Key -ceq 'Header/Computer') { continue } # the host that wrote the record, no value of the action's
                if ($field.Key -ceq 'Data' -and $record['Fields'].ContainsKey('DataAllNamed')) { continue }
                foreach ($value in $field.Value) {
                    $group++
                    $leading.Add(@{ Group = $group; Record = $record; Field = $field.Key; Value = $value })
                }
            }
        }
    }
    # Still in 1: a value the Descriptor cuts, whole, where no field above
    # gave it.
    if ($Pieces.ContainsKey($Row['Actions'][0])) {
        foreach ($field in $Pieces[$Row['Actions'][0]]) {
            $name = $field['Field']
            foreach ($record in $Row['Records']) {
                if ($record['Kinds'] -cnotcontains $field['RecordKind'] -or -not $record['Fields'].ContainsKey($name)) { continue }
                foreach ($value in $record['Fields'][$name]) {
                    if ($value.Length -le $DescriptorValueLength) { continue }
                    $group++
                    $leading.Add(@{ Group = $group; Record = $record; Field = $name; Value = $value })
                }
            }
        }
    }
    $inGroup = [System.Collections.Generic.HashSet[string]]::new()
    $noUtcFields = [System.Collections.Generic.HashSet[string]]::new()
    foreach ($entry in $leading) {
        $name = $entry['Field']
        $says = $entry['Value'].Length -gt 0
        foreach ($special in $nothingIn[$entry['Record']['Id']]) {
            if ($special['Field'] -ceq $name -and [string]::Equals($special['Value'], $entry['Value'], [StringComparison]::Ordinal)) { $says = $false }
        }
        if (-not $says) { continue }
        if (-not $inGroup.Add([string]$entry['Group'] + "`n" + $entry['Value'])) {
            # Given by the group's other field: not left over for step 5.
            $null = $said.Add($name + "`n" + $entry['Value'])
            continue
        }
        $label = 'EvtxECmd Payload ' + $name
        if (-not $times.ContainsKey($label)) {
            # A field that holds a time ($TimeFields) is labelled as one all the same.
            $shownAs = $name
            $ownKind = $entry['Record']['Kinds'][0]
            if ($TimeFields.ContainsKey($ownKind)) {
                foreach ($timeField in $TimeFields[$ownKind]) { if ($timeField['Field'] -ceq $name) { $shownAs = $label } }
            }
            # As Add-RowDetail.
            if ($said.Add($shownAs + "`n" + $entry['Value'])) { $details.Add(@{ Label = $shownAs; Value = $entry['Value']; Via = ''; Field = $shownAs; RecordKind = $ownKind }) }
            continue
        }
        $ownKind = $entry['Record']['Kinds'][0]
        foreach ($text in $times[$label]) { Add-RowDetail -Details $details -Said $said -Name $label -Value $text -RecordKind $ownKind }
        # A second record's text of that field that gives no time is not lost.
        $read = Get-RecordTime -Record $entry['Record'] -RecordKind $entry['Record']['Kinds'][0] -Field $name -UtcFields $noUtcFields
        if ($null -eq $read['Time']) { Add-RowDetail -Details $details -Said $said -Name $label -Value $entry['Value'] -RecordKind $ownKind }
    }

    # 2. The account that requested it.
    $actions = [System.Collections.Generic.List[string]]::new()
    foreach ($action in $Row['Actions']) { $actions.Add($action) }
    for ($i = 0; $i -lt $actions.Count; $i++) {
        if ($BroaderActions.ContainsKey($actions[$i])) {
            foreach ($pair in $BroaderActions[$actions[$i]]) { if (-not $actions.Contains($pair['Broader'])) { $actions.Add($pair['Broader']) } }
        }
    }
    foreach ($action in $actions) {
        if (-not $AttributionFields.ContainsKey($action)) { continue }
        foreach ($rule in $AttributionFields[$action]) {
            $name = $rule['RequesterField']
            if ($name -ceq '') { continue }
            foreach ($held in (Get-RowValue -Row $Row -RecordKind $rule['RecordKind'] -Field $name)) {
                if ($held['Via'] -ceq '' -and (Test-DetailValue -Record $held['Record'] -Field $name -Value $held['Value'] -SpecialValues $SpecialValues)) {
                    Add-RowDetail -Details $details -Said $said -Name $name -Value $held['Value'] -RecordKind $held['Record']['Kinds'][0]
                }
            }
        }
    }

    # 3. The other times.
    foreach ($time in $Row['OtherTimes']) {
        if ($null -eq $time['Time']) { continue }
        Add-RowDetail -Details $details -Said $said -Name $time['Label'] -Value (ConvertTo-TimeText -Time $time['Time'] -KnownUtc $time['KnownUtc'])
    }
    foreach ($record in $Row['Records']) {
        if ($null -eq $record['Time'] -and $record['TimeText'].Length -gt 0) { Add-RowDetail -Details $details -Said $said -Name $record['TimeLabel'] -Value $record['TimeText'] }
    }

    # 4. Values of other actions' records.
    foreach ($reference in $Row['CrossReferences']) {
        $record = $reference['Record']
        foreach ($name in $reference['Brings']) {
            if (-not $record['Fields'].ContainsKey($name)) { continue }
            foreach ($value in $record['Fields'][$name]) {
                if (Test-DetailValue -Record $record -Field $name -Value $value -SpecialValues $SpecialValues) {
                    Add-RowDetail -Details $details -Said $said -Name $name -Value $value -Via $reference['Via'] -RecordKind $record['Kinds'][0]
                }
            }
        }
        if ($null -ne $reference['Label']) {
            $value = ConvertTo-TimeText -Time $reference['Time']['Time'] -KnownUtc $reference['Time']['KnownUtc']
            $details.Add(@{ Label = $reference['Label']; Value = $value; Via = ''; Field = ''; RecordKind = $reference['RecordKind'] })
        }
    }

    # 5. Hosts, ports and accounts not yet given. The account fields of one
    # record and side are one account.
    foreach ($record in $Row['Records']) {
        $roles = [System.Collections.Generic.Dictionary[string, object]]::new()
        foreach ($kind in $record['Kinds']) {
            if (-not $FieldRoles.ContainsKey($kind)) { continue }
            foreach ($role in $FieldRoles[$kind]) {
                if ($record['Fields'].ContainsKey($role['Field'])) { $roles[$role['Field']] = $role }
            }
        }
        if ($roles.Count -eq 0) { continue }
        # Each field's values that say something, by Test-DetailValue's rule.
        $telling = [System.Collections.Generic.Dictionary[string, object]]::new()
        foreach ($name in $roles.Keys) {
            $telling[$name] = @(foreach ($value in $record['Fields'][$name]) {
                $says = $value.Length -gt 0
                foreach ($special in $nothingIn[$record['Id']]) {
                    if ($special['Field'] -ceq $name -and [string]::Equals($special['Value'], $value, [StringComparison]::Ordinal)) { $says = $false }
                }
                if ($says) { $value }
            })
        }
        $parties = [System.Collections.Generic.Dictionary[string, object]]::new()
        foreach ($role in $roles.Values) {
            if ($role['Party'] -cne 'account') { continue }
            $side = $role['Side']
            if (-not $parties.ContainsKey($side)) {
                $parties[$side] = @{ Repeated = $false; Names = [System.Collections.Generic.List[string]]::new()
                    Domains = [System.Collections.Generic.List[string]]::new(); Sids = [System.Collections.Generic.List[string]]::new() }
            }
            $list = switch -CaseSensitive ($role['Form']) { 'domain' { 'Domains' } 'SID' { 'Sids' } 'logon ID' { '' } default { 'Names' } }
            if ($list -ceq '') { continue }
            # Repeated, it names no one account, whatever its values say.
            if ($record['Fields'][$role['Field']] -isnot [string]) { $parties[$side]['Repeated'] = $true }
            foreach ($value in $telling[$role['Field']]) { $parties[$side][$list].Add($value) }
        }
        # Account gives the one who acted by name where a record of the input
        # names it, though this one, no event's, gives the SID alone.
        if ($record['EventId'] -lt 0 -and $null -ne $NameOfSid -and $parties.ContainsKey('acting')) {
            $acting = $parties['acting']
            if ($acting['Names'].Count -eq 0 -and $acting['Sids'].Count -eq 1 -and $NameOfSid.ContainsKey($acting['Sids'][0])) { $acting['Names'].Add($NameOfSid[$acting['Sids'][0]]) }
        }
        # Whether Account gives the party, asked once a party.
        foreach ($party in $parties.Values) {
            $party['Said'] = -not $party['Repeated'] -and $Row['Accounts'].Count -gt 0 -and ($party['Names'].Count -gt 0 -or $party['Sids'].Count -gt 0) -and
                (Test-AccountSaid -Accounts $Row['Accounts'] -Names $party['Names'] -Domains $party['Domains'] -Sids $party['Sids'])
        }
        # Never .Keys: a dictionary keeps the object that makes, and every
        # garbage collection then looks through all those kept (measured in
        # PowerShell 7: 5 of the 16 seconds 12,438 rows took to write).
        foreach ($entry in $record['Fields'].GetEnumerator()) {
            $name = $entry.Key
            if (-not $roles.ContainsKey($name)) { continue }
            if ($roles[$name]['Party'] -ceq 'account' -and $parties[$roles[$name]['Side']]['Said']) { continue }
            # As Add-RowDetail.
            foreach ($value in $telling[$name]) {
                if ($said.Add($name + "`n" + $value)) { $details.Add(@{ Label = $name; Value = $value; Via = ''; Field = $name; RecordKind = $record['Kinds'][0] }) }
            }
        }
    }

    $logonsType = $null
    if ($null -ne $LogonTypeOfLogoff -and $LogonTypeOfLogoff.Count -gt 0) {
        foreach ($record in $Row['Records']) { if ($LogonTypeOfLogoff.TryGetValue($record['Id'], [ref]$logonsType)) { break } }
    }

    # Each value's label in noctuary's words. Two fields can have one label:
    # a value both give stands once. A payload time's Field is the field's own
    # name from here on, not its time label.
    foreach ($detail in $details) {
        if ($detail['Field'].StartsWith('EvtxECmd Payload ', [System.StringComparison]::Ordinal)) { $detail['Field'] = $detail['Field'].Substring(17) }
        $meaning = $null
        $typeInLogon = ''
        if (-not [string]::IsNullOrEmpty($logonsType) -and $detail['Field'] -ceq 'LogonType' -and $detail['Via'] -ceq '' -and $detail['RecordKind'] -ceq 'Security 4634') {
            $words = $null
            $typeInLogon = '; ' + $logonsType + ' in its logon'
            if ($ValueMeanings.Count -gt 0 -and $ValueMeanings.TryGetValue("Security 4624`nLogonType`n" + $logonsType, [ref]$words)) { $typeInLogon = '; ' + $words + ' (' + $logonsType + ') in its logon' }
        }
        if ($ValueMeanings.Count -gt 0 -and $ValueMeanings.TryGetValue($detail['RecordKind'] + "`n" + $detail['Field'] + "`n" + $detail['Value'], [ref]$meaning)) {
            if ($detail['Field'] -ceq 'LogonType' -and $ActionKinds.ContainsKey($Row['Actions'][0]) -and
                $ActionKinds[$Row['Actions'][0]][0]['Label'].Contains('(logon type ' + $detail['Value'] + ')')) { continue }
            $detail['Value'] = $meaning + ' (' + $detail['Value'] + ')'
        } elseif ($detail['Field'] -ceq $ReturnCode['Field'] -and $detail['RecordKind'] -ceq $ReturnCode['RecordKind']) {
            $hexadecimal = ConvertTo-HexadecimalCode -Value $detail['Value']
            if ($hexadecimal -cne '' -and $hexadecimal -cne '0x0') { $detail['Value'] += ' (' + $hexadecimal + ')' }
        } elseif ($null -ne $MessageReferences -and $detail['Value'].StartsWith('%%', [System.StringComparison]::Ordinal) -and $detail['Value'] -cmatch '\A%%[0-9]+\z' -and
            $MessageReferences.Contains($detail['RecordKind'] + "`n" + $detail['Field'])) {
            $detail['Value'] += ' (message not in the record)'
        } elseif ($null -ne $NameOfSid -and $NameOfSid.ContainsKey($detail['Value']) -and $LoneSidFields.Contains($detail['RecordKind'] + "`n" + $detail['Field'])) {
            $detail['Sid'] = $detail['Value']
            $detail['Value'] = $NameOfSid[$detail['Value']] + ' (' + $detail['Value'] + ')'
        }
        $detail['Value'] += $typeInLogon
    }
    if ($null -eq $FieldLabels -or $FieldLabels.Count -eq 0) { return ,$details }
    # The labels that say what a record leaves open. No event has one.
    $openLabelOf = [System.Collections.Generic.Dictionary[string, string]]::new() # by "<kind of record>`n<field>"
    foreach ($record in $Row['Records']) {
        if ($record['EventId'] -ge 0) { continue }
        foreach ($open in $OpenValueLabels) {
            if ($record['Kinds'] -cnotcontains $open['RecordKind']) { continue }
            if (-not [string]::Equals([string]$record['Fields'][$open['WhereField']], $open['WhereValue'], [StringComparison]::Ordinal)) { continue }
            $beside = @(foreach ($other in $Row['Records']) { foreach ($kind in $other['Kinds']) { if ($open['NotBeside'] -ccontains $kind) { $kind } } })
            if ($beside.Count -eq 0) { $openLabelOf[$open['RecordKind'] + "`n" + $open['Field']] = $open['Label'] }
        }
    }
    $labelled = [System.Collections.Generic.List[object]]::new($details.Count)
    $shown = [System.Collections.Generic.HashSet[string]]::new()
    foreach ($detail in $details) {
        $label = $null
        if ($detail['Field'] -ceq 'EvtxECmd TimeCreated') { $label = 'Record written' }
        else {
            $name = $detail['Field']
            if ($detail['RecordKind'] -cne '') {
                $key = $detail['RecordKind'] + "`n" + $name
                if (-not $openLabelOf.TryGetValue($key, [ref]$label)) { $null = $FieldLabels.TryGetValue($key, [ref]$label) }
            } else {
                # One of the row's other times does not say of which record.
                foreach ($record in $Row['Records']) {
                    # The own time of a record that is no event: of two kinds one
                    # tool's column can give, the one with this time.
                    if ($record['TimeLabel'] -ceq $name -and (Test-OwnTimeText -Record $record -Text $detail['Value']) -and $FieldLabels.TryGetValue($record['Kinds'][0] + "`n" + $record['TimeField'], [ref]$label)) { break }
                    if ($record['Fields'].ContainsKey($name) -and $FieldLabels.TryGetValue($record['Kinds'][0] + "`n" + $name, [ref]$label)) { break }
                }
            }
        }
        if ([string]::IsNullOrEmpty($label)) { $null = $FieldLabels.TryGetValue("`n" + $detail['Field'], [ref]$label) } # of any kind
        if (-not [string]::IsNullOrEmpty($label)) {
            if ($detail['Via'] -cne '') { $label += ' (via ' + $detail['Via'] + ')' }
            $detail['Label'] = $label
        }
        # A SID that one record gives alone and another with its account's name
        # stands once, with the name, where it stood first.
        $recorded = $detail['Value']
        if ($detail.ContainsKey('Sid')) { $recorded = $detail['Sid'] }
        if (-not $shown.Add($detail['Label'] + "`n" + $recorded)) {
            if ($detail.ContainsKey('Sid')) {
                foreach ($first in $labelled) {
                    if ($first['Label'] -ceq $detail['Label'] -and [string]::Equals($first['Value'], $recorded, [StringComparison]::Ordinal)) { $first['Value'] = $detail['Value'] }
                }
            }
            continue
        }
        # One time, known as UTC by one record and of unknown zone in another,
        # stands once, as UTC, where it stood first.
        if ($detail['Value'] -cmatch '\A\d{4}-\d\d-\d\dT\d\d:\d\d:\d\d\.\d{7}Z?\z') {
            if (-not $detail['Value'].EndsWith('Z', [System.StringComparison]::Ordinal)) {
                if ($shown.Contains($detail['Label'] + "`n" + $detail['Value'] + 'Z')) { continue }
            } elseif ($shown.Contains($detail['Label'] + "`n" + $detail['Value'].TrimEnd('Z'))) {
                foreach ($first in $labelled) {
                    if ($first['Label'] -ceq $detail['Label'] -and [string]::Equals($first['Value'] + 'Z', $detail['Value'], [StringComparison]::Ordinal)) { $first['Value'] = $detail['Value'] }
                }
                continue
            }
        }
        $labelled.Add($detail)
    }
    return ,$labelled
}

function Get-WrittenDetail {
    # The row's Details as the outputs write them: Get-RowDetail's list; of a
    # row of several attempts, how many there were, the first and the last,
    # what all share, then the fields that are not the same in every one, by
    # how many values each has: those Details gives of such a record, which
    # are those with a label; of a logon that got in directly after refused
    # ones, their number, the first and the last, at the end. -Tables:
    # Get-RowDetail's other parameters. Pure, as ConvertTo-HostLocalText is.
    param([hashtable]$Row, [hashtable]$Tables, $HostFacts)
    $details = Get-RowDetail -Row (Get-ShownRow -Row $Row) @Tables
    $before = $Row['RefusedBefore']
    if ($null -ne $before) {
        $first = ConvertTo-TimeText -Time $before['First']['Time'] -KnownUtc $before['First']['KnownUtc']
        $value = '1, at ' + $first
        if ($before['Count'] -ne 1) { $value = (Format-Count $before['Count']) + ', first ' + $first + ', last ' + (ConvertTo-TimeText -Time $before['Last']['Time'] -KnownUtc $before['Last']['KnownUtc']) }
        $details.Add(@{ Label = 'Refused logons before it'; Value = $value; Via = ''; Field = ''; RecordKind = $before['RecordKind'] })
    }
    $attempts = $Row['Attempts']
    if ($null -eq $attempts) { return ,$details }
    $kind = $attempts['Shared']['Kinds'][0]
    $all = [System.Collections.Generic.List[object]]::new()
    $all.Add(@{ Label = 'Attempts'; Value = (Format-Count $attempts['Count']); Via = ''; Field = ''; RecordKind = $kind })
    foreach ($end in @{ Label = 'First attempt'; At = @{ Time = $Row['Time']; KnownUtc = $Row['TimeKnownUtc'] } }, @{ Label = 'Last attempt'; At = $attempts['Last'] }) {
        $text = ConvertTo-TimeText -Time $end.At['Time'] -KnownUtc $end.At['KnownUtc']
        $local = ConvertTo-HostLocalText -Time $end.At['Time'] -KnownUtc $end.At['KnownUtc'] -HostFacts $HostFacts
        if (-not $local.StartsWith('not determined', [System.StringComparison]::Ordinal)) { $text += ' (host local ' + $local + ')' }
        $all.Add(@{ Label = $end.Label; Value = $text; Via = ''; Field = 'TimeCreated'; RecordKind = $kind })
    }
    $all.AddRange($details)
    $differ = @(foreach ($field in $attempts['Differ'].GetEnumerator()) {
        $label = $null
        if ($field.Value['Values'] -eq 0 -or $null -eq $Tables['FieldLabels'] -or -not $Tables['FieldLabels'].TryGetValue($kind + "`n" + $field.Key, [ref]$label)) { continue }
        $number = (Format-Count $field.Value['Values']) + ' values'
        if ($field.Value['Values'] -eq 1) { $number = '1 value' }
        if ($field.Value['LeftOut']) { $number += ', not recorded in some' }
        $label + ' (' + $number + ')'
    })
    if ($differ.Count -gt 0) {
        $all.Add(@{ Label = 'Not the same in every attempt'; Value = ($differ -join ', '); Via = ''; Field = ''; RecordKind = $kind })
    }
    return ,$all
}

function ConvertTo-HexadecimalCode {
    # A decimal number of 32 bits as Windows writes such a code, '0x8007052E';
    # '' for any other text. Pure.
    param([string]$Value)
    $number = [uint32]0
    if ($Value -cnotmatch '\A[0-9]{1,10}\z' -or -not [uint32]::TryParse($Value, [ref]$number)) { return '' }
    return '0x' + $number.ToString('X', [cultureinfo]::InvariantCulture)
}

function Get-FieldLabelTable {
    # $FieldLabels as Get-RowDetail looks a label up: a Dictionary of
    # "<kind of record>`n<field>" to the label, the kind '' for any. Pure.
    param($Rows)
    $labelOf = [System.Collections.Generic.Dictionary[string, string]]::new()
    foreach ($row in $Rows) { foreach ($kind in $row['RecordKinds']) { $labelOf[$kind + "`n" + $row['Field']] = $row['Label'] } }
    return ,$labelOf
}

function Get-ValueMeaningTable {
    # $ValueMeanings as Get-RowDetail looks a value up: a Dictionary of
    # "<kind of record>`n<field>`n<value>" to its meaning. Pure.
    param($Rows)
    $meaningOf = [System.Collections.Generic.Dictionary[string, string]]::new()
    foreach ($row in $Rows) { $meaningOf[$row['RecordKind'] + "`n" + $row['Field'] + "`n" + $row['Value']] = $row['Meaning'] }
    return ,$meaningOf
}

function Get-MessageReferenceTable {
    # $MessageReferences as Get-RowDetail looks a value up: a HashSet of
    # "<kind of record>`n<field>". Pure.
    param($Rows)
    $references = [System.Collections.Generic.HashSet[string]]::new()
    foreach ($row in $Rows) { $null = $references.Add($row['RecordKind'] + "`n" + $row['Field']) }
    return ,$references
}
