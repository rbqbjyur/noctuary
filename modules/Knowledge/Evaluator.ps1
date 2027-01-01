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
    # them. -SharedFieldNames: by RecordKind (Group-TableRow). -SystemRoot,
    # -ProgramFiles, -ProgramFilesX86: the examined host's Windows folder and
    # its two Program Files folders, $null or '' where not known.
    # -PatternTimeLimit: in milliseconds. -HostName, -HostAddresses: the
    # examined host's, '' and @() where not known.
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '',
        Justification = 'Makes objects in memory; changes nothing outside them.')]
    param($SharedFieldNames, [object[]]$HexadecimalFields, [object[]]$EmptyFields, [object[]]$OwnSids, $SystemRoot, [int]$PatternTimeLimit, [int]$PatternTimeOutsAllowed,
        [string]$HostName = '', [string[]]$HostAddresses = @(), [string]$ProgramFiles = '', [string]$ProgramFilesX86 = '')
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
    # By the names a pattern has them under; what is not known is left out.
    $folders = @{ SystemRoot = [string]$SystemRoot; SystemDrive = [string]$SystemRoot -replace '\A([A-Za-z]:)?.*\z', '$1'; ProgramFiles = $ProgramFiles; ProgramFilesX86 = $ProgramFilesX86 }
    foreach ($name in @($folders.Keys)) {
        $folders[$name] = $folders[$name].TrimEnd('\')
        if ($folders[$name] -ceq '') { $folders.Remove($name) }
    }
    return @{
        SharedFieldNames       = $sharedByKey
        HexadecimalFields      = $hexadecimalKeys
        EmptyFields            = $emptyKeys
        OwnSids                = $ownSidRows
        SystemRoot             = $SystemRoot
        Folders                = $folders
        PatternTimeLimit       = $PatternTimeLimit
        PatternTimeOutsAllowed = $PatternTimeOutsAllowed
        TimedOut               = $timedOut
        Evaluator              = $evaluatorType::new($sharedByKey, $hexadecimalKeys, $emptyKeys, $ownSidRows, $folders, $PatternTimeLimit, $PatternTimeOutsAllowed, $timedOut,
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
        -PatternTimeOutsAllowed $PatternTimeOutsAllowed -HostName $HostFacts['Name'] -HostAddresses ([string[]]@($HostFacts['Addresses'] | Where-Object { $null -ne $_ })) `
        -ProgramFiles $HostFacts['ProgramFiles'] -ProgramFilesX86 $HostFacts['ProgramFilesX86']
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

function Get-ClauseResult {
    # What clauses give of a record's Fields: @{ Result; LeftOut; TimedOut }.
    # -Clauses: a list of clauses, each a list of ready tests of one reading;
    # @() holds for every record. Result: 1, 0 or -1. LeftOut: string[], the
    # fields left out in the clauses that are -1. TimedOut: a pattern in one of
    # those ran past its time. A -1 with neither rests on a folder of the host
    # not known, or on a value of the table that cannot be read.
    param([object[]]$Clauses, $Fields, [string]$LeftOut)
    if ($Clauses.Count -eq 0) { return @{ Result = 1; LeftOut = $NoStrings; TimedOut = $false } }
    return $Clauses[0][0].Evaluator.ResultOfClauses($Clauses, $Fields, $LeftOut)
}

function Test-HostFolderValue {
    # Whether a value of a table is a path in a folder of the examined host: one
    # that {SystemRoot} or {SystemDrive} begins, the host's Windows folder and
    # the drive it is on, or one below C:\Windows as the knowledge base has seen
    # a record write it. -Test: the word of the value's test. Of 'matches' and
    # 'not-matches' the value is an expression, and the answer is whether a mark
    # is anywhere in it, {ProgramFiles} and {ProgramFilesX86} among them. Pure.
    param([string]$Value, [string]$Test = '')
    if ($Test -cin 'matches', 'not-matches') { return $Value -cmatch '\{(SystemRoot|SystemDrive|ProgramFiles|ProgramFilesX86)\}' }
    return $Value.StartsWith('{SystemRoot}\', [System.StringComparison]::Ordinal) -or $Value.StartsWith('{SystemDrive}\', [System.StringComparison]::Ordinal) -or
        $Value.StartsWith('C:\Windows\', [System.StringComparison]::OrdinalIgnoreCase)
}

function ConvertTo-HostTest {
    # A test of a table with each value that names a folder of the host
    # (Test-HostFolderValue) turned to the host's own by its Windows folder
    # (-WindowsFolder, '' where not known): a copy with the new Values, or the
    # same object where no value names one. Where the folder is not known the
    # marks {SystemRoot} and {SystemDrive} stand, which no record holds: a test
    # is then not met, but one with not- would be, so this is sound for positive
    # tests alone. Only for the tables of Windows' own programs, never for the
    # detection rules, whose patterns the evaluator reads.
    # In the expressions of a test 'matches' or 'not-matches' a mark is turned
    # wherever it stands, to the folder's own characters, {ProgramFiles} and
    # {ProgramFilesX86} too (-ProgramFiles, -ProgramFilesX86, '' where not known).
    # Where its folder is not known a mark stands, and the evaluator of Clauses
    # cannot tell a test on it, a not- test either; with -UnknownMatchesNothing,
    # for a test 'matches' that is compiled as it is, it is an expression that
    # nothing matches, a record that writes the mark itself neither. Pure.
    param([hashtable]$Test, [string]$WindowsFolder, [string]$ProgramFiles = '', [string]$ProgramFilesX86 = '', [switch]$UnknownMatchesNothing)
    if (@($Test['Values'] | Where-Object { Test-HostFolderValue -Value $_ -Test $Test['Test'] }).Count -eq 0) { return $Test }
    $root = $WindowsFolder.TrimEnd('\')
    $drive = '{SystemDrive}'
    if ($root -eq '') { $root = '{SystemRoot}' } else { $drive = $root.Substring(0, 2) }
    if ($root -eq 'C:\Windows') { $root = 'C:\Windows'; $drive = 'C:' } # as the tables write it, not C:\WINDOWS
    $hostTest = $Test.Clone()
    if ($Test['Test'] -cin 'matches', 'not-matches') {
        $folders = @{ '{SystemRoot}' = ''; '{SystemDrive}' = ''; '{ProgramFiles}' = $ProgramFiles.TrimEnd('\'); '{ProgramFilesX86}' = $ProgramFilesX86.TrimEnd('\') }
        if ($WindowsFolder -ne '') { $folders['{SystemRoot}'] = $root; $folders['{SystemDrive}'] = $drive }
        $hostTest['Values'] = @(foreach ($value in $Test['Values']) {
                # The expression in parts, each mark one of its own: so each is turned
                # once, and a folder's name that holds a mark is left as it is.
                $parts = foreach ($part in [regex]::Split($value, '(\{(?:SystemRoot|SystemDrive|ProgramFiles|ProgramFilesX86)\})')) {
                    if (-not $folders.ContainsKey($part)) { $part }
                    elseif ($folders[$part] -ne '') { [regex]::Escape($folders[$part]) }
                    elseif ($UnknownMatchesNothing) { '(?!)' }
                    else { $part }
                }
                $parts -join ''
            })
        return $hostTest
    }
    $hostTest['Values'] = @(foreach ($value in $Test['Values']) {
            if (-not (Test-HostFolderValue -Value $value)) { $value }
            elseif ($value.StartsWith('{SystemDrive}\', [System.StringComparison]::Ordinal)) { $drive + $value.Substring('{SystemDrive}'.Length) }
            elseif ($value.StartsWith('{SystemRoot}\', [System.StringComparison]::Ordinal)) { $root + $value.Substring('{SystemRoot}'.Length) }
            else { $root + $value.Substring('C:\Windows'.Length) }
        })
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
