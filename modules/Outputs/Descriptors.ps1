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
    # the whole (src\ValueFiles.cs). Pure.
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

function Get-ProgramPathField {
    # The fields that hold a program's path, those of $ProgramFields and
    # $OtherPathFields: a Dictionary of "<kind of record>`n<field>" to the name
    # the signs test the field by, which is Image for the path of the program a
    # row is of ($ProgramPathFields). Pure.
    param($ProgramFields, $SharedFieldNames, $ProgramPathFields, $OtherPathFields)
    $testedAs = [System.Collections.Generic.Dictionary[string, string]]::new()
    foreach ($row in $ProgramFields) { if ($row['Holds'] -cin 'path', 'path and host') { $testedAs[$row['RecordKind'] + "`n" + $row['Field']] = $row['Field'] } }
    foreach ($row in $SharedFieldNames) {
        $key = $row['RecordKind'] + "`n" + $row['Field']
        if ($testedAs.ContainsKey($key)) { $testedAs[$key] = $row['Shared'] }
    }
    foreach ($kind in $ProgramPathFields.Keys) { foreach ($field in $ProgramPathFields[$kind]) { $testedAs[$kind + "`n" + $field] = 'Image' } }
    foreach ($row in $OtherPathFields) { $testedAs[$row['RecordKind'] + "`n" + $row['Field']] = 'Image' }
    return ,$testedAs
}

function Test-ReadsFolder {
    # Whether a test of a program's path reads the folder, not the file's name
    # alone: what the path contains, starts with or matches is looked for in all
    # of it; what it is or ends with, only where a value has a folder's name in
    # front of the file's. Pure.
    param([hashtable]$Test)
    $word = $Test['Test'] -creplace '\Anot-', ''
    if ($word -cin 'contains', 'contains-all', 'starts-with', 'matches') { return $true }
    if ($word -cnotin 'equals', 'ends-with') { return $false }
    foreach ($value in $Test['Values']) { if ($value.LastIndexOf('\') -gt 0) { return $true } }
    return $false
}

function Get-FolderTest {
    # The signs of -Tests ($IndicatorTests) and the known normal cases of them
    # in -Cases ($KnownNormalCases) whose own tests read the folder of a program's
    # path (Test-ReadsFolder): a Dictionary of the indicator's key, or of
    # "<indicator>`n<form>", to the fields so read, a HashSet[string].
    # -PathFields: Get-ProgramPathField's. Pure.
    param([object[]]$Tests, [object[]]$Cases, $PathFields)
    $names = [System.Collections.Generic.HashSet[string]]::new([string[]]@($PathFields.Values))
    $fieldsOf = [System.Collections.Generic.Dictionary[string, System.Collections.Generic.HashSet[string]]]::new()
    foreach ($row in @($Tests; $Cases)) {
        $key = $row['Indicator']
        if ($row.ContainsKey('Form')) { $key += "`n" + $row['Form'] }
        foreach ($clause in $row['Clauses']) {
            foreach ($test in $clause) {
                if (-not $names.Contains($test['Field']) -or -not (Test-ReadsFolder -Test $test)) { continue }
                if (-not $fieldsOf.ContainsKey($key)) { $fieldsOf[$key] = [System.Collections.Generic.HashSet[string]]::new() }
                $null = $fieldsOf[$key].Add($test['Field'])
            }
        }
    }
    return ,$fieldsOf
}

function Get-ProgramInPhrase {
    # A program's path, -Value, as the row's Descriptor gives it: the file's
    # name, with a computer's name or a group of services that stands after it.
    # The whole path where the folder tells how the row is rated: a sign that
    # matches, or a known normal case of one, reads it (-FolderTests,
    # Get-FolderTest's; -TestedAs: the name they test the field by), or a case
    # indicator is that path. Pure.
    param([hashtable]$Row, [string]$Value, [string]$TestedAs, $FolderTests)
    $name = $Value.Substring($Value.LastIndexOfAny([char[]]'\/') + 1)
    if ($name.Length -eq 0) { return $Value }
    foreach ($sign in @(foreach ($match in $Row['Matches']) { $match['Indicator'] }; $Row['NormalCases'])) {
        if ($null -ne $sign -and $FolderTests.ContainsKey($sign) -and $FolderTests[$sign].Contains($TestedAs)) { return $Value }
    }
    $asIndicator = 'case indicator: ' + $Value
    foreach ($match in $Row['Matches']) {
        if ($match['Indicator'] -cne '' -or -not $asIndicator.StartsWith($match['Name'], [StringComparison]::OrdinalIgnoreCase)) { continue }
        # What stands after the path, a computer's name or a group, holds no folder.
        if ($asIndicator.Substring($match['Name'].Length) -cmatch '\A(?: [^\\/]*)?\z') { return $Value }
    }
    return $name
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
    # last, with how many are in the date window where not all are; a logon that
    # got in after refused ones, after how many,
    # 'from there' where the phrase gives the address, else from what the Host
    # cell gives. Each match's addition goes on the end. An account given by
    # its SID alone (-LoneSidFields, Get-LoneSidField's) has its name at the
    # row's time before it, where -NameOfSid (Get-NameOfSid's) holds one. A
    # return code is in hexadecimal, a bug check code other than 0 in
    # hexadecimal with its decimal number after it. A program's path in a field
    # of -PathFields (Get-ProgramPathField's) is its file's name, unless its
    # folder tells how the row is rated (Get-ProgramInPhrase); Details have it
    # whole (src\LeadingValues.cs). A use in SRUM recorded more
    # than once says from when to when it was in use and how often
    # ($SrumPeriodUse), in place of its program's piece. A PowerShell pipeline
    # with an 800 is told by that record alone ($PipelinePhrase).
    # -Pieces: $DescriptorPieces by Action; -ActionKinds: $ActionKinds by Name.
    # Pure.
    param([hashtable]$Row, $Pieces, $ActionKinds, $NameOfSid = $null, $LoneSidFields = $null, $PathFields = $null, $FolderTests = $null)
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
            if ($null -ne $NameOfSid -and $LoneSidFields.Contains($field['RecordKind'] + "`n" + $field['Field'])) {
                $name = $NameOfSid.Find($value, $Row['OrderTicks'])
                if ($null -ne $name) { $value = $name + ' (' + $value + ')' }
            }
            # A crash's program that is a service host, with what is read as the
            # service's name after it.
            if ($field['RecordKind'] -ceq 'Application Error 1000' -and $field['Field'] -ceq 'AppName' -and $value -imatch '\A(svchost\.exe)_(.+)\z') {
                $value = $Matches[1] + ' (read as service ' + $Matches[2] + ')'
            }
            if ($field['Field'] -ceq $ReturnCode['Field'] -and $ReturnCode['RecordKinds'] -ccontains $field['RecordKind']) {
                $hexadecimal = ConvertTo-HexadecimalCode -Value $value
                if ($hexadecimal -cne '') { $value = $hexadecimal }
            }
            if ($field['Field'] -ceq $BugCheckCode['Field'] -and $BugCheckCode['RecordKinds'] -ccontains $field['RecordKind']) {
                $hexadecimal = ConvertTo-HexadecimalCode -Value $value
                if ($hexadecimal -cnotin @('', '0x0')) { $value = $hexadecimal + ' (' + $value + ')' }
            }
            $key = $field['RecordKind'] + "`n" + $field['Field']
            if ($null -ne $PathFields -and $PathFields.ContainsKey($key)) {
                $value = Get-ProgramInPhrase -Row $Row -Value $value -TestedAs $PathFields[$key] -FolderTests $FolderTests
            }
            if ($value.Length -gt $DescriptorValueLength) { $value = Get-DescriptorValue -Value $value }
            $text = $field['Text']
            # The row's time is the first writing, in the form Details give the last.
            if ($number -eq 1 -and $action -ceq $SrumPeriodUse['Action'] -and $Row['Records'][0]['Fields'].ContainsKey('TimesRecorded')) {
                $use = $Row['Records'][0]['Fields']
                $text = $SrumPeriodUse['RepeatedText'] -f '{}', (ConvertTo-TimeText -Time $Row['Time'] -KnownUtc $Row['TimeKnownUtc']),
                    $use['LastRecorded'], (Format-Count ([long]$use['TimesRecorded']))
            }
            $filled[$number] = @{ Place = $field['FieldPlace']; RecordKind = $field['RecordKind']; Replaces = $field['InsteadOfLabel']; Text = $text.Replace('{}', $value) }
        }
        $said = $filled.Values
        if ($action -ceq $PipelinePhrase['Action']) {
            $alone = @($said | Where-Object { $_['RecordKind'] -ceq $PipelinePhrase['RecordKind'] })
            if ($alone.Count -gt 0) { $said = $alone }
        }
        foreach ($piece in $said) {
            if ($piece['Replaces']) { $phrase = $piece['Text'] } else { $phrase += $piece['Text'] }
        }
    }
    if ($null -ne $attempts -and $null -ne $attempts['Spray']) { $phrase = Get-SprayPhrase -Row $Row }
    if ($null -ne $attempts) {
        # To the second: Details have the time as the record gives it.
        $phrase += ', until ' + ((ConvertTo-TimeText -Time $attempts['Last']['Time'] -KnownUtc $attempts['Last']['KnownUtc']) -creplace '\.[0-9]{7}', '')
        $inWindow = $CompiledHelperTypes['AttemptRunRow']::TellInWindow($Row)
        if ($inWindow -cne '') { $phrase += ', ' + $inWindow }
    }
    $before = $Row['RefusedBefore']
    if ($null -ne $before) {
        # Of its own account; those of other accounts beside them, or alone.
        $own = $before['Own']; $others = $before['Others']
        $told = $own
        if ($null -eq $own) { $told = $others }
        $phrase += ', after ' + (Format-Count $told['Count']) + ' refused logon'
        if ($told['Count'] -ne 1) { $phrase += 's' }
        $from = 'there'
        $other = $Row['OtherSide']
        if ($other -cnotmatch '\(([^()]*)\)\z' -or @($Matches[1] -csplit ', ' | Where-Object { $phrase.Contains($_) }).Count -eq 0) {
            $from = Get-DescriptorValue -Value ($other -creplace '\A\(([^()]*)\)\z', '$1')
        }
        $phrase += ' from ' + $from
        if ($null -ne $others) {
            if ($null -eq $own) { $phrase += ', for ' } else { $phrase += ', and ' + (Format-Count $others['Count']) + ' for ' }
            $phrase += (Format-Count $others['Accounts']) + ' other account'
            if ($others['Accounts'] -ne 1) { $phrase += 's' }
        }
    }
    foreach ($match in $Row['Matches']) { $phrase += $match['Addition'] }
    return $phrase
}

function Get-SprayPhrase {
    # What a password spray's row says first: '20 accounts tried from
    # 203.0.113.50, 1 got in', the accounts being those its records name. With
    # no address the client's name; nothing of who got in where no logon shows
    # one. Pure.
    param([hashtable]$Row)
    $spray = $Row['Attempts']['Spray']
    $phrase = (Format-Count $spray['Tried']) + ' accounts tried from ' + (Get-DescriptorValue -Value ($Row['OtherSide'] -creplace '\A.*\(([^()]*)\)\z', '$1'))
    if ($spray['GotIn'].Count -gt 0) { $phrase += ', ' + (Format-Count $spray['GotIn'].Count) + ' got in' }
    return $phrase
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
    # $FieldLabels as the Details look a label up: a Dictionary of
    # "<kind of record>`n<field>" to the label, the kind '' for any. Pure.
    param($Rows)
    $labelOf = [System.Collections.Generic.Dictionary[string, string]]::new()
    foreach ($row in $Rows) { foreach ($kind in $row['RecordKinds']) { $labelOf[$kind + "`n" + $row['Field']] = $row['Label'] } }
    return ,$labelOf
}

function Get-ValueMeaningTable {
    # $ValueMeanings as the Details look a value up: a Dictionary of
    # "<kind of record>`n<field>`n<value>" to its meaning. Pure.
    param($Rows)
    $meaningOf = [System.Collections.Generic.Dictionary[string, string]]::new()
    foreach ($row in $Rows) { $meaningOf[$row['RecordKind'] + "`n" + $row['Field'] + "`n" + $row['Value']] = $row['Meaning'] }
    return ,$meaningOf
}

function Get-MessageReferenceTable {
    # $MessageReferences as the Details look a value up: a HashSet of
    # "<kind of record>`n<field>". Pure.
    param($Rows)
    $references = [System.Collections.Generic.HashSet[string]]::new()
    foreach ($row in $Rows) { $null = $references.Add($row['RecordKind'] + "`n" + $row['Field']) }
    return ,$references
}

function Get-MessageTextTable {
    # $MessageTexts as the Details look a value up: a Dictionary of %% and a
    # message's number, as a record has it, to its text. Pure.
    param($Rows)
    $textOf = [System.Collections.Generic.Dictionary[string, string]]::new()
    foreach ($row in $Rows) { $textOf['%%' + $row['Number']] = $row['Text'] }
    return ,$textOf
}
