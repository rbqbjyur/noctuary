# SPDX-License-Identifier: 0BSD
# Copyright (C) 2026 by outis
#
# Functions of noctuary, read by noctuary.ps1; not a script to run.

# Stage 2: 2-host
# An action that crosses hosts (ADR 0011). The rule is src\HostNaming.cs's, and
# what a value says of a host src\HostValues.cs's. The first three functions ask
# it of one value for the steps in PowerShell; -SpecialValues is $SpecialValues
# and -FieldRoles $FieldRoles by RecordKind (Group-TableRow). Without
# -FieldRoles no field is taken to hold an address.

function Get-HostValueMeaning {
    # What a value of a field says of the host it names: 'no value',
    # 'examined host', or '' for a host under that value. Pure.
    param([string[]]$Kinds, [string]$Field, [string]$Value, $SpecialValues, $FieldRoles = $null)
    return $CompiledHelperTypes['HostValues']::new($SpecialValues, $FieldRoles, $null).MeaningOf($Kinds, $Field, $Value)
}

function Test-FieldNamesOtherHost {
    # Whether a record's field names a host other than the examined one,
    # -HostName the host facts' Name. Pure.
    param([hashtable]$Record, [string]$Field, $SpecialValues, $HostName, $FieldRoles = $null)
    return $CompiledHelperTypes['HostValues']::new($SpecialValues, $FieldRoles, $HostName).NamesOtherHost($Record, $Field)
}

function Test-ClientRelease {
    # Whether a release, by its name in $ReadableReleases, is a client edition;
    # $false for '', not known. Pure.
    param([string]$Release)
    return $CompiledHelperTypes['HostNaming']::IsClientRelease($Release)
}

function Invoke-RowHost {
    # Writes each row's ExaminedSide, OtherSide and their caveats.
    param([hashtable]$Run)
    $stop = [System.Threading.CancellationToken]::None
    if ($null -ne $Run.Progress.Stop) { $stop = $Run.Progress.Stop.Token }
    $counts = $Run.Progress.Counts
    if ($null -eq $counts) { $counts = [long[]]@(0, 0) }
    $hostNaming = $CompiledHelperTypes['HostNaming']::new((Group-TableRow -Rows $FieldRoles -Field 'RecordKind'),
        (Group-TableRow -Rows $SpecialValues -Field 'RecordKind'), $Run['HostFacts'])
    $hostNaming.NameAll($Run['Rows'], $counts, $stop)
}
