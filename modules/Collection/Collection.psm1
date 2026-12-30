# SPDX-License-Identifier: 0BSD
# Copyright (C) 2026 by outis
#
# The module Collection: the command line, the input's form and listing,
# unwrapping, the intake check and staging.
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

foreach ($used in 'Common', 'Knowledge', 'Display') {
    Import-Module -Name ([WildcardPattern]::Escape((Join-Path (Split-Path -Parent $PSScriptRoot) "$used/$used.psm1"))) -DisableNameChecking
}
foreach ($part in 'CommandLine', 'Config', 'Intake', 'Staging', 'Unwrapping') { . (Join-Path $PSScriptRoot "$part.ps1") }

Export-ModuleMember -Function @(
    'Assert-InputLocation', 'ConvertTo-IndexLimit', 'Format-CsvLine', 'Get-FileRole', 'Get-FolderListing', 'Get-InputFilePath'
    'Get-OutputParent', 'Get-RuleInstallation', 'Invoke-FileChoice', 'Invoke-IntakeCheck', 'Invoke-Staging', 'Invoke-Unwrapping'
    'New-WorkingFolder', 'Read-CommandLine', 'Read-InputListing', 'Test-DiskFull', 'Test-InZip', 'Test-KapeLog', 'Write-IntakeRecord'
    'Write-NotReadFile'
) -Variable @(
    'CommandLineParameters', 'CopyPieceBytes', 'FilesToReadRules'
)
