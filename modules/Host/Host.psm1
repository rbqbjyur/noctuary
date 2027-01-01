# SPDX-License-Identifier: 0BSD
# Copyright (C) 2026 by outis
#
# The module Host: the host facts, the host's clock, the days with a logon, and
# what names the host.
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

foreach ($used in 'Common', 'Knowledge', 'Tools') {
    Import-Module -Name ([WildcardPattern]::Escape((Join-Path (Split-Path -Parent $PSScriptRoot) "$used/$used.psm1"))) -DisableNameChecking
}
foreach ($part in 'Config', 'Host', 'HostClock', 'HostFacts', 'LogonDays') { . (Join-Path $PSScriptRoot "$part.ps1") }

Export-ModuleMember -Function @(
    'Get-BootSpan', 'Get-HostFactSet', 'Get-HostValueMeaning', 'Get-OrderTicks', 'Get-PreviousSystemRoot', 'Get-PreviousWindowsFolder', 'Get-ProgramFolder'
    'Get-ReadableReleaseName', 'Get-RecordPlace', 'Get-RecordTicksPlace', 'Get-RecordTime', 'Get-ReleaseNeighbour', 'Get-SystemLogDrive', 'Get-SystemLogFile', 'Get-WindowsStartTrace', 'Get-WrittenPlaceOf'
    'Invoke-HostClock', 'Invoke-LogonDay', 'Invoke-RowHost', 'New-EmptyHostClock', 'Select-FurthestLog', 'Test-ClientRelease', 'Test-ClockSet'
    'Test-FieldNamesOtherHost', 'Test-InOtherInstallation', 'Test-OfPreviousClock', 'Test-PlacedByOwnTime', 'Test-RoleApplies', 'Test-SystemLogTwice', 'Write-HostFactRecord'
) -Variable @(
    'OwnLogonSidBeginnings', 'SameActSeconds'
)
