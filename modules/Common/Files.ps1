# SPDX-License-Identifier: 0BSD
# Copyright (C) 2026 by outis
#
# Functions of noctuary, read by noctuary.ps1; not a script to run.

# noctuary's files that are read as text, each once and checked against the
# file list: the knowledge file and the rules file. The modules and the
# helpers' DLL are checked by noctuary.ps1, then loaded (ADR 0007).

function Set-FileList {
    # Keeps the file list noctuary.ps1 read (its Read-FileList), for every module.
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '',
        Justification = 'Sets a value of the run''s in memory; changes nothing outside it.')]
    param([hashtable]$List)
    $script:FileList = $List
}

function Get-FileSha256 {
    param([string]$Path)
    return (Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash.ToLowerInvariant()
}

function ConvertTo-ExtendedLengthPath {
    # An absolute path as \\?\<path> (or \\?\UNC\<server>\...), so that no
    # name is normalised (a trailing dot or space, a reserved name) and no
    # length limit applies (dfir "Scripting style").
    param([string]$Path)
    if ($Path.StartsWith('\\?\')) { return $Path }
    if ($Path.StartsWith('\\')) { return '\\?\UNC\' + $Path.Substring(2) }
    return '\\?\' + $Path
}

function Read-FileByte {
    # A file's bytes and their SHA-256, read once: @{ Bytes; Sha256 }. Throws
    # why it cannot be read, and, with -Sha256, where its own is another.
    param([string]$Path, [string]$Sha256)
    try {
        $bytes = [System.IO.File]::ReadAllBytes($Path)
    } catch [System.IO.FileNotFoundException], [System.IO.DirectoryNotFoundException] {
        throw 'it is not there'
    } catch {
        throw ("it could not be read:`n{0}" -f (Get-ErrorMessage $_.Exception))
    }
    $algorithm = [System.Security.Cryptography.SHA256]::Create()
    try { $found = [BitConverter]::ToString($algorithm.ComputeHash($bytes)).Replace('-', '').ToLowerInvariant() } finally { $algorithm.Dispose() }
    if ($PSBoundParameters.ContainsKey('Sha256') -and $found -cne $Sha256) { throw ("its SHA-256 is`n{0}`nthe file list's is`n{1}" -f $found, $Sha256) }
    return @{ Bytes = $bytes; Sha256 = $found }
}

function Read-FileContent {
    # A file's text and the SHA-256 of the very bytes it was made from, read
    # once: @{ Text; Sha256 }. Throws as Read-FileByte does.
    param([string]$Path, [string]$Sha256)
    $file = Read-FileByte @PSBoundParameters
    # $false, $true: no BOM expected; bytes that are no UTF-8 throw.
    $utf8 = New-Object System.Text.UTF8Encoding -ArgumentList $false, $true
    try { return @{ Text = $utf8.GetString($file.Bytes); Sha256 = $file.Sha256 } } catch { throw 'it is not UTF-8' }
}

function Read-ScriptFile {
    # The statements of a .ps1 file the file list names, for the caller to run
    # in its own scope: made from the text whose SHA-256 was checked, never by
    # a second read of the file. -What: the file in a few words. Throws where
    # it cannot be used, naming the file, its folder and what was found.
    param([string]$Folder, [string]$Name, [string]$What)
    $path = Join-Path $Folder $Name
    try {
        $text = (Read-FileContent -Path $path -Sha256 $FileList.Sha256Of[$Name]).Text
        $tokens = $null
        $problems = $null
        # Given its path, so that an error in it names the file and its line.
        $tree = [System.Management.Automation.Language.Parser]::ParseInput($text, $path, [ref]$tokens, [ref]$problems)
        if ($problems.Count -gt 0) { throw ("line {0} could not be read" -f $problems[0].Extent.StartLineNumber) }
        return $tree.GetScriptBlock()
    } catch {
        throw ("{0} cannot be used:`n{1}`nfile: {2}`nfolder: {3}`n{4}" -f $What, (Get-ErrorMessage $_.Exception), $Name, $Folder, $FilesBelongTogether)
    }
}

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
