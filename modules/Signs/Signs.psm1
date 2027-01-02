# SPDX-License-Identifier: 0BSD
# Copyright (C) 2026 by outis
#
# The module Signs: indicators, signs and ordinary forms, conditions over
# several actions, techniques, criticality and noise.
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

foreach ($used in 'Common', 'Knowledge', 'Host', 'Rows') {
    Import-Module -Name ([WildcardPattern]::Escape((Join-Path (Split-Path -Parent $PSScriptRoot) "$used/$used.psm1"))) -DisableNameChecking
}
foreach ($part in 'AutostartSigns', 'CommandLineSigns', 'Config', 'Correlator', 'Criticality', 'Indicators', 'Noise', 'OrdinaryForms', 'PathSigns', 'Techniques') { . (Join-Path $PSScriptRoot "$part.ps1") }

Export-ModuleMember -Function @(
    'Copy-CaseIndicatorFile', 'Format-KindList', 'Get-HostNoiseRule', 'Get-NoiseContextText', 'Get-UntestedCaveat', 'Invoke-AutostartSign', 'Invoke-ConditionGroup'
    'Invoke-FileIndicator', 'Invoke-IndicatorTest', 'Invoke-MatchOrder', 'Invoke-NoiseRule', 'Invoke-ProgramIndicator', 'Invoke-ProgramSign', 'Invoke-RowCriticality', 'Invoke-RowTechnique'
) -Variable @(
    'DescriptorSignLength', 'FieldWords', 'FolderNotKnownReason', 'RunBoxSignCaveat'
)
