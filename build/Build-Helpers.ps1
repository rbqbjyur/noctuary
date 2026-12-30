# SPDX-License-Identifier: 0BSD
# Copyright (C) 2026 by outis
#Requires -Version 5.1

<#
.SYNOPSIS
    Builds noctuary-helpers.dll, beside noctuary.ps1, and makes the file list.
.DESCRIPTION
    The DLL holds the C# noctuary uses, the files of src\. It is built with
    the .NET SDK for the .NET Framework: the same bytes from the same source
    and the same SDK, whatever the folder. global.json names the SDK; one with
    a later patch number builds it too, and may give other bytes. NuGet takes
    the two packages src\packages.lock.json names, at the hashes there, from
    its cache or from nuget.org.

    A release holds its DLL. A clone does not: run this once, and again after
    any change in src\. A DLL already there is replaced, and the file list is
    made again (Write-FileList.ps1).
.PARAMETER Folder
    The folder noctuary.ps1 stands in. Default: the one above this script's.
.EXAMPLE
    powershell.exe -File .\build\Build-Helpers.ps1
#>
[CmdletBinding()]
param([string]$Folder)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version 2.0
# Not param's default: Windows PowerShell 5.1 has no $PSScriptRoot there yet
# when it is started with -File.
if (-not $Folder) { $Folder = Split-Path -Parent $PSScriptRoot }
$Folder = (Resolve-Path -LiteralPath $Folder).ProviderPath

$env:DOTNET_CLI_TELEMETRY_OPTOUT = '1'
$env:DOTNET_NOLOGO = '1'
if ($null -eq (Get-Command -Name 'dotnet' -CommandType Application -ErrorAction SilentlyContinue)) {
    throw 'dotnet is not on PATH: building noctuary-helpers.dll needs the .NET SDK that global.json names'
}

# All but the DLL goes there, and is removed at the end.
$workFolder = Join-Path ([System.IO.Path]::GetTempPath()) ('noctuary-build-' + [guid]::NewGuid().ToString('N'))
# dotnet looks for global.json from the current directory up.
Push-Location -LiteralPath $Folder
try {
    $pinnedVersion = (Get-Content -LiteralPath 'global.json' -Raw | ConvertFrom-Json).sdk.version
    $version = & dotnet --version
    if ($LASTEXITCODE -ne 0) { throw ('no .NET SDK here that global.json allows: it names {0}' -f $pinnedVersion) }
    & dotnet build (Join-Path 'src' 'noctuary-helpers.csproj') -c Release -p:RestoreLockedMode=true --artifacts-path $workFolder -v quiet | Out-Host
    if ($LASTEXITCODE -ne 0) { throw 'the DLL was not built' }
    Copy-Item -LiteralPath (Join-Path $workFolder 'bin/noctuary-helpers/release/noctuary-helpers.dll') -Destination $Folder -Force
} finally {
    Pop-Location
    Remove-Item -LiteralPath $workFolder -Recurse -Force -ErrorAction SilentlyContinue
}

$path = Join-Path $Folder 'noctuary-helpers.dll'
'{0}: SHA-256 {1}, .NET SDK {2}' -f $path, (Get-FileHash -LiteralPath $path -Algorithm SHA256).Hash.ToLowerInvariant(), $version
if ($version -cne $pinnedVersion) { 'not the SDK global.json names, {0}: the bytes may be others than its' -f $pinnedVersion }
& (Join-Path $PSScriptRoot 'Write-FileList.ps1') -Folder $Folder
