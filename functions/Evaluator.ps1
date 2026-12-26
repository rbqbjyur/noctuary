# SPDX-License-Identifier: 0BSD
# Copyright (C) 2026 by outis
#
# Functions of noctuary, read by noctuary.ps1; not a script to run.

# The one evaluator of Clauses, for indicators, technique ties, noise rules and
# the fields that name a program.
# Stage 3: 3-evaluator/tests
# How it is used: one reading of a record's fields a run (New-FieldReading),
# then, for the ways of a table, one store (New-ClauseStore) that each record
# is put to (Find-ClauseMatch); or, for a few clauses by themselves, tests made
# ready once (New-ReadyTest) and their result (Get-ClauseResult). The work is
# the compiled helper's, ClauseEvaluator; what stands here hands it the tables.
#
# A test answers 1, it holds; 0, it does not; or -1, it cannot be told. A
# clause is 1 where a test is, else -1 where one is, else 0; clauses are 0
# where one is, else -1 where one is, else 1. A field the record left out:
#   LeftOut 'fails'     a test is -1, one with not- 1 (the converted rules)
#   LeftOut 'unknown'   -1 for both
# exists is 1 or 0 whatever LeftOut says. A field in $EmptyMeansNotRecorded
# that is written empty is left out; any other is a value, ''.

function New-FieldReading {
    # How every test of a run reads a record's fields. A hashtable of the
    # first seven parameters, the tables among them keyed for lookup; TimedOut, each
    # pattern to how many values it ran past the limit on, the one thing the
    # functions below write to; and Evaluator, the compiled helper made of
    # them. -SharedFieldNames: by RecordKind (Group-TableRow). -SystemRoot: the
    # examined host's Windows folder, $null where it is not known.
    # -PatternTimeLimit: in milliseconds. -HostName, -HostAddresses: the
    # examined host's, '' and @() where not known.
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '',
        Justification = 'Makes objects in memory; changes nothing outside them.')]
    param($SharedFieldNames, [object[]]$HexadecimalFields, [object[]]$EmptyFields, [object[]]$OwnSids, $SystemRoot, [int]$PatternTimeLimit, [int]$PatternTimeOutsAllowed,
        [string]$HostName = '', [string[]]$HostAddresses = @())
    $evaluatorType = Get-CompiledHelperType -Name 'ClauseEvaluator'
    $sharedByKey = [System.Collections.Generic.Dictionary[string, string]]::new()
    foreach ($kind in $SharedFieldNames.Keys) {
        foreach ($row in $SharedFieldNames[$kind]) { $sharedByKey[$evaluatorType::FieldKey($kind, $row['Shared'])] = $row['Field'] }
    }
    $hexadecimalKeys = [System.Collections.Generic.HashSet[string]]::new()
    foreach ($row in $HexadecimalFields) { $null = $hexadecimalKeys.Add($evaluatorType::FieldKey($row['RecordKind'], $row['Field'])) }
    $emptyKeys = [System.Collections.Generic.HashSet[string]]::new()
    foreach ($row in $EmptyFields) { $null = $emptyKeys.Add($evaluatorType::FieldKey($row['RecordKind'], $row['Field'])) }
    $timedOut = [System.Collections.Generic.Dictionary[string, int]]::new()
    $ownSidRows = [object[]]@($OwnSids)
    return @{
        SharedFieldNames       = $sharedByKey
        HexadecimalFields      = $hexadecimalKeys
        EmptyFields            = $emptyKeys
        OwnSids                = $ownSidRows
        SystemRoot             = $SystemRoot
        PatternTimeLimit       = $PatternTimeLimit
        PatternTimeOutsAllowed = $PatternTimeOutsAllowed
        TimedOut               = $timedOut
        Evaluator              = $evaluatorType::new($sharedByKey, $hexadecimalKeys, $emptyKeys, $ownSidRows, $SystemRoot, $PatternTimeLimit, $PatternTimeOutsAllowed, $timedOut,
            $HostName, $HostAddresses)
    }
}

function New-RunFieldReading {
    # New-FieldReading of the script's tables, for a run whose host facts are
    # -HostFacts ($Run.HostFacts), $null or without a fact where not known.
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '',
        Justification = 'Makes objects in memory; changes nothing outside them.')]
    param($HostFacts)
    if ($null -eq $HostFacts) { $HostFacts = @{} }
    return New-FieldReading -SharedFieldNames (Group-TableRow -Rows $SharedFieldNames -Field 'RecordKind') -HexadecimalFields $HexadecimalFields `
        -EmptyFields $EmptyMeansNotRecorded -OwnSids $WindowsOwnSids -SystemRoot $HostFacts['SystemRoot'] -PatternTimeLimit $PatternTimeLimit `
        -PatternTimeOutsAllowed $PatternTimeOutsAllowed -HostName $HostFacts['Name'] -HostAddresses ([string[]]@($HostFacts['Addresses'] | Where-Object { $null -ne $_ }))
}

function ConvertFrom-EscapedText {
    # A table's text with each \uXXXX in it read as the character it stands
    # for (a row's Escaped), since the script is ASCII. Pure.
    param([string]$Text)
    return (Get-CompiledHelperType -Name 'ClauseEvaluator')::ReadEscaped($Text)
}

function New-ReadyTest {
    # One test of Clauses made ready for one kind of record: Field, as the
    # tool output has it; Word and Not, its Test; Values, as they are
    # compared. Throws on a word, a network or a flag it does not know.
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '',
        Justification = 'Makes an object in memory; changes nothing outside it.')]
    param([hashtable]$Test, [string]$RecordKind, [hashtable]$Reading)
    return $Reading['Evaluator'].MakeReady($Test, $RecordKind)
}

function Get-TestedValue {
    # The texts a record holds of a ready test's field, as string[], or $null
    # where the field is left out. -Fields: a record's Fields. Pure.
    param($Ready, $Fields)
    $texts = $Ready.Evaluator.TestedValue($Ready, $Fields)
    if ($null -eq $texts) { return $null }
    return , $texts
}

function Test-ReadyTest {
    # What a ready test gives of a record's Fields: 1, 0 or -1.
    param($Ready, $Fields, [string]$LeftOut)
    return $Ready.Evaluator.ResultOfTest($Ready, $Fields, $LeftOut)
}

function Get-ClauseResult {
    # What clauses give of a record's Fields: @{ Result; LeftOut; TimedOut }.
    # -Clauses: a list of clauses, each a list of ready tests of one reading;
    # @() holds for every record. Result: 1, 0 or -1. LeftOut: string[], the
    # fields left out in the clauses that are -1. TimedOut: a pattern in one of
    # those ran past its time. A -1 with neither rests on a Windows folder not
    # known, or on a value of the table that cannot be read.
    param([object[]]$Clauses, $Fields, [string]$LeftOut)
    if ($Clauses.Count -eq 0) { return @{ Result = 1; LeftOut = $NoStrings; TimedOut = $false } }
    return $Clauses[0][0].Evaluator.ResultOfClauses($Clauses, $Fields, $LeftOut)
}

function ConvertTo-HostTest {
    # A test of a table with each value that starts with the store's
    # C:\Windows\ turned to the host's Windows folder (-WindowsFolder, '' where
    # not known): the same object where the folder is C:\Windows or no value
    # starts so, else a copy with the new Values. Where the folder is not known
    # {SystemRoot} stands for it, which no record holds: a test is then not met,
    # but one with not- would be, so this is sound for positive tests alone.
    # Only for the tables of Windows' own programs, never for the converted
    # detection rules. Pure.
    param([hashtable]$Test, [string]$WindowsFolder)
    $root = $WindowsFolder.TrimEnd('\')
    if ($root -eq '') { $root = '{SystemRoot}' }
    if ($root -eq 'C:\Windows') { return $Test }
    $changed = $false
    $values = @(foreach ($value in $Test['Values']) {
            if ($value.StartsWith('C:\Windows\', [System.StringComparison]::OrdinalIgnoreCase)) {
                $changed = $true
                $root + $value.Substring('C:\Windows'.Length)
            } else { $value }
        })
    if (-not $changed) { return $Test }
    $hostTest = $Test.Clone()
    $hostTest['Values'] = $values
    return $hostTest
}

function Test-WindowsOwnSid {
    # The row of $WindowsOwnSids (-OwnSids) that a SID is one of, or $null.
    # Pure. The compiled helper asks the same for the test windows-own-sid.
    param([string]$Sid, [object[]]$OwnSids)
    foreach ($own in $OwnSids) {
        if ($own['Test'] -ceq 'equals') { $isOwn = [string]::Equals($Sid, $own['Sid'], [StringComparison]::Ordinal) }
        else { $isOwn = $Sid.StartsWith($own['Sid'], [System.StringComparison]::Ordinal) }
        if ($isOwn) { return $own }
    }
    return $null
}

# Stage 3: 3-evaluator/index
# Without an index the same ways took 11 times as long (measured 2026-12-22 in
# PowerShell 7). For each kind of record and each set of fields held, a way is
# looked up by one clause it needs: by whole values, by the last parts of
# paths, by three characters in a row, or, where none of these serves, by
# trying that clause's tests on every different record.

function New-ClauseStore {
    # The ways of a table made ready for the kinds of record a run holds, and
    # what each different record gave. -Ways: a list of @{ Owner; Kinds;
    # Clauses; LeftOut }, Owner whatever the caller gives and gets back: two
    # ways with an equal Owner are one owner's. Its Kinds: each kind to its
    # ways (Count, Reads, RecordsTested, ResultsRemembered). A local of the
    # step that makes it, never in $Run.
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '',
        Justification = 'Makes an object in memory; changes nothing outside it.')]
    param($Ways, [System.Collections.Generic.HashSet[string]]$RecordKinds, [hashtable]$Reading)
    return $Reading['Evaluator'].NewStore($Ways, $RecordKinds)
}

function New-ClauseIndex {
    # The index of one kind's ways, of a store's Kinds, for the records that
    # hold the fields of -Held and no other field the ways read. The store
    # makes its own as it meets each set.
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '',
        Justification = 'Makes an object in memory; changes nothing outside it.')]
    param($Ways, [string[]]$Held = @())
    return $Ways.NewIndex($Held)
}

function Get-ValueKey {
    # One text for which of the fields -Reads names a record holds, and each
    # of their texts with its length before it. Pure.
    param($Fields, [string[]]$Reads)
    return (Get-CompiledHelperType -Name 'ClauseEvaluator')::ValueKey($Fields, $Reads)
}

function Find-ClauseMatch {
    # The owners of a store's ways that a record's Fields match, and those
    # they leave undecided, in the ways' order: @{ Matched = object[] of
    # Owner; Undecided = object[] of @{ Owner; Fields; TimedOut } }, Fields
    # and TimedOut as LeftOut and TimedOut of Get-ClauseResult. An owner that
    # one way matches is not undecided by another. Records of the same values
    # share one object, and so do entries: never change one.
    param($Store, [string]$RecordKind, $Fields)
    return $Store.Find($RecordKind, $Fields)
}
