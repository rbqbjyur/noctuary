# SPDX-License-Identifier: 0BSD
# Copyright (C) 2026 by outis
#
# The module Outputs: Details and Descriptors, the forms the outputs are
# written in, long values, the accounts and programs outputs, the overview, the
# run record.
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

foreach ($used in 'Common', 'Knowledge', 'Collection', 'Tools', 'Host', 'Rows', 'Signs') {
    Import-Module -Name ([WildcardPattern]::Escape((Join-Path (Split-Path -Parent $PSScriptRoot) "$used/$used.psm1"))) -DisableNameChecking
}
foreach ($part in 'Accounts', 'AutostartOutput', 'Config', 'Descriptors', 'FilesOutput', 'LongValues', 'Ods', 'Outputs', 'Overview', 'RunRecord') { . (Join-Path $PSScriptRoot "$part.ps1") }

Export-ModuleMember -Function @(
    'Invoke-AccountsOutput', 'Invoke-AutostartOutput', 'Invoke-FilesOutput', 'Invoke-OverviewOutput', 'Invoke-ProgramsOutput', 'Invoke-RowCount', 'Invoke-TimelineOutput'
    'Invoke-UntimedFile', 'Invoke-ValueFileCheck', 'Invoke-WorkbookOutput', 'Write-RunRecord'
)
