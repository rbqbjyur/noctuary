# SPDX-License-Identifier: 0BSD
# Copyright (C) 2026 by outis
#
# The module Rows: from records to rows: joins, kinds, logon sessions, active
# windows, cross-references, programs and their uses, the date window on rows.
# Loaded by noctuary.ps1, which checks its files first (ADR 0007); not a script to
# run. A new part file, and a function or table another module uses, is named
# here.

# As noctuary.ps1 sets them for itself. A module sees none of that, only the
# caller's own, where they are the session's: its $PSDefaultParameterValues first,
# before any command.
$PSDefaultParameterValues = @{}
Set-StrictMode -Version 2.0
$ErrorActionPreference = 'Stop'
$VerbosePreference = 'SilentlyContinue'
$DebugPreference = 'SilentlyContinue'
$WarningPreference = 'Continue'
$InformationPreference = 'SilentlyContinue'

foreach ($used in 'Common', 'Knowledge', 'Tools', 'Host') {
    Import-Module -Name ([WildcardPattern]::Escape((Join-Path (Split-Path -Parent $PSScriptRoot) "$used/$used.psm1"))) -DisableNameChecking
}
foreach ($part in 'ActionRows', 'ActiveWindows', 'AutostartEntries', 'AutostartStarts', 'Bam', 'Browses', 'Config', 'CreatedShortcuts', 'CrossReferences', 'FileValues', 'FoldedKinds', 'Joins', 'Launches', 'LogonSessions', 'OfficeLists', 'OpenedAddresses', 'OpenedFiles', 'OpenedItems', 'OpeningStarts', 'ProgramUses', 'Programs', 'RecordedFiles', 'RecycledItems', 'RefusedLogons', 'RegistryLists', 'RowDateWindow', 'Rows', 'RunBox', 'StartOrigins', 'TakenIn', 'TwoRows', 'UsbDisks') { . (Join-Path $PSScriptRoot "$part.ps1") }

Export-ModuleMember -Function @(
    'Add-MeetingAttempt', 'Add-OpenedCount', 'Add-RowCaveat', 'ConvertTo-IpAddress', 'ConvertTo-TimeText', 'Get-ActionAndBroader', 'Get-FileNameCount'
    'Get-HostKindTest', 'Get-LogonTypeOfLogoff', 'Get-LoneSidField', 'Get-ProgramCaveat', 'Get-ProgramCount', 'Get-ProgramFileName', 'Get-QualifiedNameField', 'Get-RecordProgram'
    'Get-RecordWithTakenIn', 'Get-RowPlace', 'Get-RowSource', 'Get-RowValue', 'Get-RunBoxProgram', 'Get-RunBoxReading', 'Get-RunBoxSignLogText', 'Get-ShownRow'
    'Get-UnknownVolumeCount', 'Get-WindowsPlaceByInstallation', 'Get-WrittenRow', 'Invoke-ActionRow', 'Invoke-ActiveWindow', 'Invoke-AutostartStart', 'Invoke-CrossReference', 'Invoke-FileValue'
    'Invoke-LogonSession', 'Invoke-OpeningStart', 'Invoke-RecordAccount', 'Invoke-RecordedFileFold', 'Invoke-RecordJoin', 'Invoke-RecordKind', 'Invoke-RefusedLogonRun', 'Invoke-RepeatFold', 'Invoke-RowAccount'
    'Invoke-RowDateWindow', 'Invoke-RowPair', 'Invoke-SetBackCaveat', 'Invoke-SrumAccount', 'Invoke-TakenInRow', 'Invoke-UnnamedProgram', 'Invoke-UsbDiskAttribution', 'Invoke-UseJoin'
    'Invoke-WindowAttribution', 'New-KeptRecord', 'New-Match', 'New-Row', 'Test-HeldOnRelease', 'Test-ProvedPath', 'Test-SameVolume', 'Test-WindowsVolume'
) -Variable @(
    'ActionPeriods', 'ConnectionEndedVia', 'DesktopIniRule', 'FileValueSources', 'NetworkLogonAloneCaveat', 'NoObjects', 'OrdinaryEntryRule', 'PasswordGiverCaveat', 'PeriodCaveats'
    'ProgramCredentialsAloneCaveat', 'ProgramEntryFates', 'ProgramPathFields', 'ProgramSources', 'ServicePathAloneCaveat', 'SetBackCaveat', 'SrumUse', 'TaskChangeVia'
)
