# SPDX-License-Identifier: 0BSD
# Copyright (C) 2026 by outis
#
# The module Common: what every module and a run's end use: messages and
# run.log, the run's state and steps, the C# helpers, the console window, the
# verdict, the exit.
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

# What a run sets as it starts, each by a function of this module: MAIN's state of the run (New-RunState), the file list (Set-FileList),
# run.log's path (Open-RunLog) and the C# helpers (Add-CompiledHelper).
$Run = $null
$FileList = $null
$RunLogPath = $null
$CompiledHelpers = @()
foreach ($part in 'CompiledHelpers', 'Config', 'ConsoleWindow', 'DateWindow', 'Exit', 'Files', 'JsonLines', 'Messages', 'Run', 'Verdict') { . (Join-Path $PSScriptRoot "$part.ps1") }

Export-ModuleMember -Function @(
    'Add-CompiledHelper', 'Add-RunLogField', 'Complete-Run', 'Complete-UnendedRun', 'ConvertFrom-DateWindowBoundText', 'ConvertFrom-HexText'
    'ConvertTo-CellObject', 'ConvertTo-ExtendedLengthPath', 'ConvertTo-JsonText', 'ConvertTo-OneLineText', 'ConvertTo-WarningEntry'
    'Disable-QuickEdit', 'Enable-ControlCCancelling', 'Format-Count', 'Format-DateWindow', 'Format-Day', 'Format-FieldLine', 'Format-RowCount'
    'Format-StatusCount', 'Format-UtcTime', 'Get-CompiledHelperType', 'Get-ConsoleOpeningLine', 'Get-CountLine', 'Get-DateWindowPlacement'
    'Get-ErrorMessage', 'Get-EvidenceErrorMessage', 'Get-EvtxECmdRunProblem', 'Get-FileSha256', 'Get-FilesNotInInput', 'Get-GoneWithoutText'
    'Get-LevelCountText', 'Get-PeriodPlacement', 'Get-ReasonKind', 'Get-RecordLocator', 'Get-ResultBlockLine', 'Get-RunAccount'
    'Get-RunFolderName', 'Get-RunIntakeGrade', 'Get-RunOutcome', 'Get-RunProcessingGrade', 'Get-RunWarning', 'Get-SheetSplitLine'
    'Get-StopCauseLine', 'Get-TimelineCountText', 'Get-UsableFailText', 'Get-WindowBound', 'Initialize-CompiledHelper'
    'Initialize-ConsoleWindowHelper', 'Invoke-CheckGrading', 'Invoke-RunStep', 'New-CheckGrade', 'New-DateWindow', 'New-PayloadSerializer'
    'New-RunFolder', 'New-RunState', 'Open-RunLog', 'Read-FileContent', 'Read-ScriptFile', 'Read-SourceFile', 'Resolve-GivenPath'
    'Resolve-InputPath', 'Restore-QuickEdit', 'Set-DisplayShown', 'Set-FileList', 'Set-RunStopped', 'Split-ConsoleText', 'Split-ProgramPath'
    'Stop-Display', 'Test-DisplayShown', 'Test-FileJudged', 'Test-PartRead', 'Test-ShellStartedWith', 'Wait-LastFrame'
    'Write-CompiledHelperRecord', 'Write-ConsoleField', 'Write-ConsoleHeader', 'Write-ConsoleLine', 'Write-ConsoleOpening'
    'Write-ConsoleSection', 'Write-RunLogField', 'Write-RunLogLine'
) -Variable @(
    'CollectorRecordProblemsShown', 'CompiledHelpers', 'CompiledHelperTypes', 'CriticalityLevels', 'DateWindowBoundForms'
    'DateWindowMarginEarliestOffsetHours', 'DateWindowMarginLatestOffsetHours', 'DisplayShown', 'FileList', 'FileListName', 'FileRoles'
    'FilesBelongTogether', 'HostFactNotDetermined', 'KnowledgeFileName', 'LogonAccountsShown', 'LogonDaysCounted', 'NoctuaryVersion'
    'NoDrivePathReason', 'NotReadFileName', 'RefusalPrefix', 'RulesFile', 'RunLogFileName', 'RunLogPath', 'ShadowCopyReason'
    'StatusLinePattern', 'ToolTable', 'VirtualDiskReason'
)
