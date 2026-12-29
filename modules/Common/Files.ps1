# SPDX-License-Identifier: 0BSD
# Copyright (C) 2026 by outis
#
# Functions of noctuary, read by noctuary.ps1; not a script to run.

function Resolve-InputPath {
    # The input's full path from the text given for it, on the command line
    # or as an answer. Refuses one where nothing is.
    param([string]$Text)
    $inputFullPath = Resolve-GivenPath -ParameterName 'InputPath' -Text $Text
    if (-not (Test-Path -LiteralPath $inputFullPath)) {
        throw ("{0}-InputPath {1}:`nnothing there, or it cannot be reached" -f $RefusalPrefix, $inputFullPath)
    }
    return $inputFullPath
}

function Resolve-GivenPath {
    # A path given on the command line as a full file-system path, resolved
    # by PowerShell against its current location, never as a wildcard.
    # Refuses text that is empty or no file-system path.
    param([string]$ParameterName, [string]$Text)
    if ([string]::IsNullOrWhiteSpace($Text)) {
        throw ('{0}-{1} was given no value' -f $RefusalPrefix, $ParameterName)
    }
    $provider = $null
    $drive = $null
    try {
        $fullPath = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($Text, [ref]$provider, [ref]$drive)
    } catch {
        throw ("{0}-{1} '{2}'`nis not a path: {3}" -f $RefusalPrefix, $ParameterName, $Text, (Get-ErrorMessage $_.Exception))
    }
    if ($provider.Name -ne 'FileSystem') {
        throw ("{0}-{1} '{2}'`nis not a file-system path" -f $RefusalPrefix, $ParameterName, $Text)
    }
    return $fullPath
}

function ConvertFrom-HexText {
    # The bytes RECmd writes as upper-case pairs joined by hyphens, or $null
    # for no such text. A loop, since a ShimCache has some 100,000s of bytes,
    # for which a pipeline takes seconds. Pure.
    param([string]$Text)
    if ($Text -notmatch '^[0-9A-F]{2}(-[0-9A-F]{2})*$') { return $null }
    $pairs = $Text.Split('-')
    $bytes = New-Object byte[] $pairs.Length
    for ($i = 0; $i -lt $pairs.Length; $i++) { $bytes[$i] = [Convert]::ToByte($pairs[$i], 16) }
    return ,$bytes
}

function Split-ProgramPath {
    # A program's path as the volume in front and the rest: @{ Form; Volume;
    # Path }, Form how the volume is named (a drive, a device, a shadow copy,
    # an ID, SYSVOL), or $null with no volume in front (src\ProgramPath.cs).
    # -WindowsFolder: what Windows' own variable stands for, Windows' default
    # where that is ''. Pure.
    param([string]$Value, [string]$WindowsFolder)
    $path = $CompiledHelperTypes['ProgramPath']::Read($Value, $WindowsFolder)
    if ($null -eq $path) { return $null }
    return @{ Form = $path.Form; Volume = $path.Volume; Path = $path.Path }
}
