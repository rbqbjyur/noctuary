# SPDX-License-Identifier: 0BSD
# Copyright (C) 2026 by outis
#
# Functions of noctuary, read by noctuary.ps1; not a script to run.

function Get-RunFolderName {
    # noctuary_<yyyyMMddTHHmmss>Z for the run's start (ADR 0011), in the
    # invariant culture, so that no calendar or digits of the machine's own
    # enter it.
    param([DateTime]$StartUtc)
    if ($StartUtc.Kind -ne [DateTimeKind]::Utc) { throw 'the run folder''s name needs a UTC time' }
    return $RunFolderPrefix + $StartUtc.ToString("yyyyMMdd'T'HHmmss'Z'", [Globalization.CultureInfo]::InvariantCulture)
}

function New-RunFolder {
    # Makes the run folder in the output parent and returns its path. A
    # folder of that name already there (a run started in the same second)
    # is never reused: New-Item throws.
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '',
        Justification = 'The run folder is the run''s own record; noctuary declares no -WhatIf (no ShouldProcess support).')]
    param([string]$OutputParent, [DateTime]$StartUtc)
    $folder = Join-Path $OutputParent (Get-RunFolderName -StartUtc $StartUtc)
    $null = New-Item -ItemType Directory -Path $folder
    return $folder
}

function Open-RunLog {
    # Points the run-log helpers at run.log and creates it, empty. Pointed
    # first, so that a run interrupted here still writes its ending there; a
    # file that cannot be created is not the run's log.
    param([string]$Path)
    $script:RunLogPath = $Path
    $stream = $null
    try {
        $stream = [System.IO.File]::Open($Path, [System.IO.FileMode]::CreateNew, [System.IO.FileAccess]::Write)
    } catch {
        $script:RunLogPath = $null
        throw
    } finally {
        # In the finally, which an interruption runs: left open, the file
        # would be locked against the ending.
        if ($null -ne $stream) { $stream.Dispose() }
    }
}

function Get-RegistryValueOrNull {
    # A registry value, or $null where the key or the value can't be read.
    param([string]$KeyPath, [string]$ValueName)
    try {
        return Get-ItemPropertyValue -LiteralPath $KeyPath -Name $ValueName -ErrorAction Stop
    } catch {
        return $null
    }
}

function Get-OperatingSystemName {
    # The analysis machine's OS as a person names it (console-output, OS
    # names): CIM's caption, then the release (DisplayVersion, else
    # ReleaseId). The name is recorded, never used for a decision.
    $currentVersionKey = 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion'
    try {
        $product = (Get-CimInstance -ClassName Win32_OperatingSystem -ErrorAction Stop).Caption
    } catch {
        $product = $null
    }
    if (-not $product) { return 'not determined' }
    $release = Get-RegistryValueOrNull -KeyPath $currentVersionKey -ValueName 'DisplayVersion'
    if (-not $release) { $release = Get-RegistryValueOrNull -KeyPath $currentVersionKey -ValueName 'ReleaseId' }
    if (-not $release) { return $product.Trim() }
    return ('{0} {1}' -f $product.Trim(), $release)
}

function Write-RunRecord {
    # The run log's opening: what ran, the knowledge it carries, when, by
    # whom, where, on what, and in which language mode.
    param([hashtable]$Run)
    Write-RunLogLine 'noctuary run log'
    Write-RunLogField 'Ran' ('noctuary {0} (SHA-256 {1})' -f $NoctuaryVersion, $Run.ScriptSha256)
    # The ones they were read by: another stopped the run (Read-FileContent).
    Write-RunLogField 'File list' ('{0} (SHA-256 {1}): {2} files' -f $FileListName, $FileList.Sha256, (Format-Count $FileList.Sha256Of.Count))
    Write-RunLogField 'Knowledge file' ('{0} (SHA-256 {1})' -f $KnowledgeFileName, $FileList.Sha256Of[$KnowledgeFileName])
    Write-RunLogField 'Rules file' ('{0} (SHA-256 {1}): {2} detection rules' -f $RulesFile['Name'], $FileList.Sha256Of[$RulesFile['Name']], (Format-Count $DetectionRules.Count))
    $pointsInTime = @('{0} ({1}, {2})' -f $KnowledgePointInTime['Commit'], $KnowledgePointInTime['Build'], $KnowledgePointInTime['Grading'])
    foreach ($later in $LaterKnowledge) { $pointsInTime += $later['Commit'] + ': ' + $later['Of'] }
    Write-RunLogField 'Knowledge base' ($pointsInTime -join "`n")
    Write-RunLogField 'Started' (Format-UtcTime $Run.StartUtc)
    $account = Get-RunAccount
    Write-RunLogField 'Account' $account
    Write-RunLogField 'Machine' ([System.Environment]::MachineName)
    $operatingSystem = Get-OperatingSystemName
    Write-RunLogField 'OS' $operatingSystem
    Write-RunLogField 'PowerShell' ('{0} {1}' -f $PSVersionTable.PSEdition, $PSVersionTable.PSVersion)
    Write-RunLogField 'Language mode' ([string]$ExecutionContext.SessionState.LanguageMode)
    Write-RunLogField 'Output parent' $Run.OutputParent
    Write-RunLogField 'Run folder' $Run.Folder
    if ($Run.Prompted) { $mode = 'prompted' } else { $mode = 'unprompted' }
    Write-RunLogField 'Mode' $mode
    Write-RunLogField 'Arguments' (Format-RunArgument -Arguments $Run.Arguments -Parameters $CommandLineParameters)
    if ($Run.CommonParameters.Count -gt 0) {
        Write-RunLogField 'Common params' ("taken, changing nothing:`n" + ($Run.CommonParameters -join "`n"))
    }
    if ($Run.OutputParentsSkipped.Count -gt 0) { Write-RunLogField 'Skipped' ($Run.OutputParentsSkipped -join "`n") }
    if ($Run.CallerParameterDefaults.Count -gt 0) {
        Write-RunLogField 'Caller defaults' ("cleared for the run:`n" + ($Run.CallerParameterDefaults -join "`n"))
    }
    if ($null -ne $Run.CaseIndicators) { Write-RunLogField 'Case indicators' ('{0} values read' -f $Run.CaseIndicators.Count) }
    foreach ($field in $Run.FieldsBeforeRunLog) { Write-RunLogField $field.Label $field.Value }
    Write-RunLogField 'Date window' (Format-DateWindow -DateWindow $Run.DateWindow)
    Write-ConsoleHeader -Run $Run -OperatingSystem $operatingSystem -Account $account -Mode $mode
}

function Format-RunArgument {
    # The parameters given, one a line, in the order of -Parameters (rows as
    # $CommandLineParameters): -Name 'value', or -Name for a switch; 'none'
    # where none was given. Pure.
    param([hashtable]$Arguments, [object[]]$Parameters)
    $lines = @()
    foreach ($parameter in $Parameters) {
        $name = $parameter['Name']
        if (-not $Arguments.ContainsKey($name)) { continue }
        if ($parameter['Value'] -eq 'switch') { $lines += '-' + $name } else { $lines += ("-{0} '{1}'" -f $name, $Arguments[$name]) }
    }
    if ($lines.Count -eq 0) { return 'none' }
    return ($lines -join "`n")
}
