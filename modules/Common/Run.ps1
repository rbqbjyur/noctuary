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
