# SPDX-License-Identifier: 0BSD
# Copyright (C) 2026 by outis
#
# The module Display: the display, whether it can be shown, and a prompted
# run's questions.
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

foreach ($used in 'Common') {
    Import-Module -Name ([WildcardPattern]::Escape((Join-Path (Split-Path -Parent $PSScriptRoot) "$used/$used.psm1"))) -DisableNameChecking
}
foreach ($part in 'Config', 'Display', 'DisplayChoice', 'DisplayRun', 'Prompts') { . (Join-Path $PSScriptRoot "$part.ps1") }

Export-ModuleMember -Function @(
    'Confirm-LittleFreeSpace', 'Read-MissingToolChoice', 'Read-PromptedRunInput', 'Set-DisplayChoice', 'Start-Display'
) -Variable @(
    'FreeSpaceLeastBytes'
)
