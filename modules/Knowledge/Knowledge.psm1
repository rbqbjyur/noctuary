# SPDX-License-Identifier: 0BSD
# Copyright (C) 2026 by outis
#
# The module Knowledge: the tables: the knowledge file's, the rules file's and
# noctuary's own beside them, the checks of their shapes and references, and
# the evaluator.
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
# The knowledge file's tables, empty until a run reads it (Invoke-KnowledgeFileReading): made here, so that they can be exported.
$KnowledgeTables = $null
foreach ($table in 'KnowledgePointInTime', 'KnowledgeGaps', 'VelociraptorCollectionRoot', 'RecordKinds', 'OtherRecordKinds', 'RecordKindTests',
        'EventLogs', 'TimeFields', 'IdentifierValues', 'ActionTraces', 'JoinRules', 'WrittenAt', 'RecordParts', 'ActionKinds',
        'BroaderActions', 'ActionsOfSeveralRecords', 'CrossReferences', 'TakenInRules', 'FieldRoles', 'SpecialValues', 'ValueMeanings', 'MessageReferences',
        'WindowEdges', 'DescriptorPieces', 'DetailFields', 'ProgramFields', 'SharedFieldNames', 'HexadecimalFields', 'KnownNormalCases',
        'TechniqueTies', 'Techniques', 'Tactics', 'TieStrengths', 'ActionLevels', 'HostRoleTests', 'NoiseRules', 'NoiseContext',
        'ServiceFiles', 'AutomaticServices', 'UsualServiceRuns', 'CleanInstallTasks', 'LogonTypes') {
    Set-Variable -Name $table -Value $null
}
foreach ($part in 'Config', 'Evaluator', 'HandHeldAutostart', 'HandHeldBrowses', 'HandHeldCreatedShortcuts', 'HandHeldOfficeLists', 'HandHeldOpenedAddresses', 'HandHeldOpenedFiles', 'HandHeldRecycledItems', 'HandHeldRegistryLists', 'HandHeldUsbDisks', 'JoinRulesOfActs', 'Tables') { . (Join-Path $PSScriptRoot "$part.ps1") }

Export-ModuleMember -Function @(
    'Assert-TableReference', 'Assert-TableShape', 'ConvertTo-HostTest', 'Find-ClauseMatch', 'Get-ClauseResult', 'Get-KnowledgeTableName'
    'Group-TableRow', 'Invoke-HiveBatchFileReading', 'Invoke-KnowledgeFileReading', 'Invoke-RulesFileReading', 'New-ClauseStore', 'New-ReadyTest', 'New-RunFieldReading'
    'Test-HostFolderValue', 'Test-StringList', 'Test-WindowsOwnSid'
) -Variable @(
    'ActionKinds', 'ActionLevels', 'ActionsOfSeveralRecords', 'ActionTraces', 'AttemptLabels', 'AttemptRuns', 'AttributionFields', 'AutomaticServices', 'AutostartPlaces', 'AutostartReleasesRead', 'AutostartStartKinds', 'AutostartTechniques', 'BroaderActions', 'CarriedOutActions', 'CleanInstallTasks'
    'ClockFields', 'CrossReferences', 'DataParts', 'DescriptorPieces', 'DetailFields', 'DetectionRules', 'EitherActionRecords', 'EventLogs'
    'EventsToRead', 'FieldRoles', 'FoldedKinds', 'GapConditionValues', 'GapStatements', 'GroupConditions', 'HeaderFields', 'HiveBatchFile', 'HiveReadFact'
    'HostRoleTests', 'HostRoleWords', 'IdentifierValues', 'Indicators', 'IndicatorsLeftOut', 'IndicatorTests', 'JoinRules', 'KindsWithNoRow'
    'KnowledgePointInTime', 'KnownNormalCases', 'LogonSessionEndedVia', 'LogonTypes', 'MessageReferences', 'MessageTexts', 'NoiseContext'
    'NoiseRules', 'NoStrings', 'NotDeterminedActions', 'NotDeterminedPrograms', 'OpenValueLabels', 'OrdinaryAutostartEntries', 'OtherRecordKinds', 'OwnDescriptorPieces', 'OwnDetailFields'
    'OwnDetailOrder', 'PatternTimeLimit', 'PolicyScriptStarts', 'ProgramFields', 'ProgramNames', 'ReadableReleases', 'RecordKinds', 'RecordKindTests', 'RecordParts'
    'RecordUses', 'ReleaseBuilds', 'RuleSets', 'RulesFileTables', 'ServiceFiles', 'SharedFieldNames', 'SpecialValues', 'Tactics', 'TakenInRules', 'Techniques', 'TechniqueTies'
    'TieStrengths', 'TimeFields', 'ToolCsvForms', 'UsualServiceRuns', 'ValueMeanings', 'VelociraptorCollectionRoot', 'WindowEdges', 'WindowsOwnSids', 'WindowsVolumeUse', 'WrittenAt'
)
