# SPDX-License-Identifier: 0BSD
# Copyright (C) 2026 by outis
#Requires -Version 5.1

<#
.SYNOPSIS
    Makes noctuary's file list, noctuary-files.sha256, beside noctuary.ps1.
.DESCRIPTION
    The list names every file a run reads with its SHA-256, in the form
    sha256sum writes: noctuary.ps1, noctuary-knowledge.ps1,
    noctuary-rules.json, RECmd-registry-values.reb, noctuary-helpers.dll and each
    .ps1 and .psm1 file in a module's folder in modules\. noctuary.ps1 reads it
    at each start and stops where a file is missing or another.

    A release holds its list. A clone does not: Build-Helpers.ps1 makes the
    first one, with the DLL. Run this again after any change to one of the
    files; after one in src\, Build-Helpers.ps1, which this asks for where
    the DLL is older than a file there. A list already there is replaced.
.PARAMETER Folder
    The folder noctuary.ps1 stands in. Default: the one above this script's.
.EXAMPLE
    powershell.exe -File .\build\Write-FileList.ps1
#>
[CmdletBinding()]
param([string]$Folder)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version 2.0
# Not param's default: Windows PowerShell 5.1 has no $PSScriptRoot there yet
# when it is started with -File.
if (-not $Folder) { $Folder = Split-Path -Parent $PSScriptRoot }

$helpersPath = Join-Path $Folder 'noctuary-helpers.dll'
if (-not (Test-Path -LiteralPath $helpersPath)) { throw 'noctuary-helpers.dll is not there: build\Build-Helpers.ps1 builds it' }
$builtAt = (Get-Item -LiteralPath $helpersPath).LastWriteTimeUtc
# A release's folder has no src\.
$sourcePath = Join-Path $Folder 'src'
$newer = @(if (Test-Path -LiteralPath $sourcePath) { Get-ChildItem -LiteralPath $sourcePath -File | Where-Object { $_.LastWriteTimeUtc -gt $builtAt } | ForEach-Object { $_.Name } })
if ($newer.Count -gt 0) { throw ('noctuary-helpers.dll is older than src\{0}: build\Build-Helpers.ps1 builds it again' -f $newer[0]) }

# In an order no machine's language changes, so that the same files give the
# same list everywhere.
$names = [string[]]@(
    foreach ($module in (Get-ChildItem -LiteralPath (Join-Path $Folder 'modules') -Directory)) {
        Get-ChildItem -LiteralPath $module.FullName -File | Where-Object { $_.Extension -in '.ps1', '.psm1' } |
            ForEach-Object { 'modules/' + $module.Name + '/' + $_.Name }
    }
)
[Array]::Sort($names, [StringComparer]::Ordinal)
$names += 'noctuary-helpers.dll', 'noctuary-knowledge.ps1', 'noctuary-rules.json', 'noctuary.ps1', 'RECmd-registry-values.reb'

$lines = foreach ($name in $names) {
    (Get-FileHash -LiteralPath (Join-Path $Folder $name) -Algorithm SHA256).Hash.ToLowerInvariant() + '  ' + $name
}
$path = Join-Path (Resolve-Path -LiteralPath $Folder).ProviderPath 'noctuary-files.sha256'
[System.IO.File]::WriteAllText($path, ($lines -join "`n") + "`n")
'{0}: {1} files' -f $path, $names.Count
