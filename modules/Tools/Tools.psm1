# SPDX-License-Identifier: 0BSD
# Copyright (C) 2026 by outis
#
# The module Tools: finding and running the tools, reading what each wrote, and
# judging the processing.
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

foreach ($used in 'Common', 'Knowledge', 'Display', 'Collection') {
    Import-Module -Name ([WildcardPattern]::Escape((Join-Path (Split-Path -Parent $PSScriptRoot) "$used/$used.psm1"))) -DisableNameChecking
}
foreach ($part in 'Amcache', 'Config', 'EventLogs', 'HiveParsers', 'Hives', 'JumpLists', 'Prefetch', 'Processing', 'RecentFileCache', 'RecycleBin', 'ShellBags', 'ShimCache', 'Shortcuts', 'Srum', 'ToolCsv', 'ToolJudgements', 'ToolOutput', 'Tools') { . (Join-Path $PSScriptRoot "$part.ps1") }

Export-ModuleMember -Function @(
    'ConvertFrom-ToolTimeText', 'Find-RunTool', 'Find-SrumUseAt', 'Get-HiveKind', 'Get-SrumUseByProgram', 'Get-StartFileName'
    'Invoke-AmcacheReading', 'Invoke-EventLogReading', 'Invoke-HiveReading', 'Invoke-JumpListReading', 'Invoke-PrefetchReading'
    'Invoke-ProcessingCheck', 'Invoke-RecentFileCacheReading', 'Invoke-RecycleBinReading', 'Invoke-ShellBagReading'
    'Invoke-ShimCacheReading', 'Invoke-ShortcutReading', 'Invoke-SrumReading', 'Read-ToolArgument', 'Split-CandidatePath'
    'Test-FileOfNothing'
) -Variable @(
    'HiveProblemsShown', 'HiveValueSources'
)
