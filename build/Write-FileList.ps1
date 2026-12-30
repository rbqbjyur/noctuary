# SPDX-License-Identifier: 0BSD
# Copyright (C) 2026 by outis
#Requires -Version 5.1

<#
.SYNOPSIS
    Makes noctuary's file list, noctuary-files.sha256, beside noctuary.ps1.
.DESCRIPTION
    The list names every file a run reads with its SHA-256, in the form
    sha256sum writes: noctuary.ps1, noctuary-knowledge.ps1,
    noctuary-rules.json, each .ps1 and .psm1 file in a module's folder in
    modules\ and each .cs file in src\. noctuary.ps1 reads it at each start and
    stops where a file is missing or another.

    A release holds its list. A clone does not: run this once, and again
    after any change to one of the files. A list already there is replaced.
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

# In an order no machine's language changes, so that the same files give the
# same list everywhere.
$names = [string[]]@(
    foreach ($module in (Get-ChildItem -LiteralPath (Join-Path $Folder 'modules') -Directory)) {
        Get-ChildItem -LiteralPath $module.FullName -File | Where-Object { $_.Extension -in '.ps1', '.psm1' } |
            ForEach-Object { 'modules/' + $module.Name + '/' + $_.Name }
    }
    Get-ChildItem -LiteralPath (Join-Path $Folder 'src') -Filter '*.cs' -File | ForEach-Object { 'src/' + $_.Name }
)
[Array]::Sort($names, [StringComparer]::Ordinal)
$names += 'noctuary-knowledge.ps1', 'noctuary-rules.json', 'noctuary.ps1'

$lines = foreach ($name in $names) {
    (Get-FileHash -LiteralPath (Join-Path $Folder $name) -Algorithm SHA256).Hash.ToLowerInvariant() + '  ' + $name
}
$path = Join-Path (Resolve-Path -LiteralPath $Folder).ProviderPath 'noctuary-files.sha256'
[System.IO.File]::WriteAllText($path, ($lines -join "`n") + "`n")
'{0}: {1} files' -f $path, $names.Count
