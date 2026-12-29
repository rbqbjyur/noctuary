# SPDX-License-Identifier: 0BSD
# Copyright (C) 2026 by outis
#
# Functions of noctuary, read by noctuary.ps1; not a script to run.

# A .gz around a zip or a zip part, a transfer wrapper (GLOSSARY.md; ADR
# 0002): unwrapped into the working folder before the input is listed, since
# a zip is read from its end and a .gz only from its start. What is inside is
# then read as if it lay in the .gz's place, under its name without .gz. Told
# by the name alone; any other .gz is a file like every other.

$WrappedZipNamePattern = '^(?<file>.+\.zip(?:\.[0-9]{3})?)\.gz$'

function Get-UnwrappedName {
    # The name of the zip or zip part a .gz is around, or $null for a file
    # that is no such .gz. Pure.
    param([string]$Name)
    if ($Name -match $WrappedZipNamePattern) { return $Matches['file'] }
    return $null
}

function Select-WrappedFile {
    # Of a folder's files (FileInfo), the .gz to unwrap: each around a zip or a
    # zip part that does not lie beside it already. A link is never opened.
    param([object[]]$Files)
    $names = @($Files | ForEach-Object { $_.Name })
    foreach ($file in $Files) {
        $unwrappedName = Get-UnwrappedName -Name $file.Name
        if ($null -eq $unwrappedName -or $names -contains $unwrappedName -or (Test-ReparsePoint $file)) { continue }
        $file
    }
}

function Find-WrappedFile {
    # The .gz to unwrap for an input, wherever Read-InputListing looks for a
    # zip: a wrapped zip given, whatever lies beside it; the parts of a split
    # zip one of which is given; or a folder's files, at its top and one level
    # down. A folder that cannot be listed is
    # passed over here and named by the listing.
    param([string]$InputPath)
    $extended = ConvertTo-ExtendedLengthPath $InputPath
    if ([System.IO.Directory]::Exists($extended)) {
        $top = New-Object System.IO.DirectoryInfo -ArgumentList $extended
        $folders = @($top) + @($top.EnumerateDirectories() | Where-Object { -not (Test-ReparsePoint $_) })
        foreach ($folder in $folders) {
            try { $files = @($folder.EnumerateFiles()) } catch { continue }
            Select-WrappedFile -Files $files
        }
        return
    }
    if (-not [System.IO.File]::Exists($extended)) { return }   # the listing refuses it
    $given = New-Object System.IO.FileInfo -ArgumentList $extended
    $unwrappedName = Get-UnwrappedName -Name $given.Name
    if ($null -eq $unwrappedName) { $zipFileName = $given.Name } else { $zipFileName = $unwrappedName }
    if ($zipFileName -notmatch $ZipPartNamePattern) {
        if ($null -ne $unwrappedName) { $given }
        return
    }
    $zipName = $Matches['zip']
    foreach ($file in @(Select-WrappedFile -Files @($given.Directory.EnumerateFiles()))) {
        if ((Get-UnwrappedName -Name $file.Name) -match $ZipPartNamePattern -and $Matches['zip'] -eq $zipName) { $file }
    }
}

function Save-UnwrappedFile {
    # Writes to -TargetPath, a new file, what the .gz at -Path is around.
    # Throws where that is not the whole of it: the .gz ends with the CRC-32
    # and the length of what it is around (RFC 1952, 2.3.1), and .NET
    # Framework's reader takes a .gz cut short for a whole one. A .gz of
    # several members is refused by the same check. -Counts: the step's
    # progress, the bytes of the .gz read are added to its first.
    param([string]$Path, [string]$TargetPath, [long[]]$Counts = @(0, 0))
    $source = [System.IO.File]::Open($Path, [System.IO.FileMode]::Open, [System.IO.FileAccess]::Read, [System.IO.FileShare]::Read)
    try {
        if ($source.Length -lt 18) { throw 'it is too short to be a .gz' }   # its header and its end
        $end = New-Object byte[] 8
        $source.Position = $source.Length - $end.Length
        $filled = 0
        while ($filled -lt $end.Length) {
            $read = $source.Read($end, $filled, $end.Length - $filled)
            if ($read -le 0) { throw 'its end could not be read' }
            $filled += $read
        }
        $source.Position = 0
        $countBefore = $Counts[0]
        $unzipped = New-Object System.IO.Compression.GZipStream -ArgumentList $source, ([System.IO.Compression.CompressionMode]::Decompress)
        $reader = New-Crc32Stream -Source $unzipped
        $target = [System.IO.File]::Open($TargetPath, [System.IO.FileMode]::CreateNew, [System.IO.FileAccess]::Write, [System.IO.FileShare]::None)
        try {
            $piece = New-Object byte[] $CopyPieceBytes
            while (($bytesRead = $reader.Read($piece, 0, $piece.Length)) -gt 0) {
                $target.Write($piece, 0, $bytesRead)
                $Counts[0] = $countBefore + $source.Position
            }
            $target.Flush()
            $length = $target.Length
        } finally {
            $target.Dispose()
        }
        # The length is recorded modulo 2^32.
        if ($reader.Crc32 -ne [BitConverter]::ToUInt32($end, 0) -or ($length % 4294967296) -ne [BitConverter]::ToUInt32($end, 4)) {
            throw ("it is cut or damaged: the {0} bytes unwrapped`ndo not have the length and CRC-32 it records" -f (Format-Count $length))
        }
        $Counts[0] = $countBefore + $source.Length
    } finally {
        $source.Dispose()
    }
}

function Invoke-Unwrapping {
    # The step 'unwrapping the input': unwraps each .gz around a zip or a zip
    # part into the working folder, and keeps in $Run.UnwrappedFiles, by the
    # .gz's path, @{ Path; Problem }: where what it is around now lies, or why
    # it could not be unwrapped, which Read-InputListing acts on as on a zip
    # it cannot read. A full volume stops the run.
    param([hashtable]$Run)
    $wrapped = @(Find-WrappedFile -InputPath $Run.InputFullPath)
    if ($wrapped.Count -eq 0) { return }
    $counts = $Run.Progress.Counts
    foreach ($file in $wrapped) { $counts[1] += $file.Length }
    $Run.WorkingFolder = New-WorkingFolder -TempFolder ([System.IO.Path]::GetTempPath()) -StartUtc $Run.StartUtc -InputPath $Run.InputFullPath
    Write-RunLogField 'Working folder' $Run.WorkingFolder
    $Run.UnwrappedFiles = New-Object 'System.Collections.Generic.Dictionary[string,object]' -ArgumentList ([System.StringComparer]::OrdinalIgnoreCase)
    foreach ($file in $wrapped) {
        # A folder each: two subfolders can hold files of one name.
        $folder = '{0}\unwrapped\{1}' -f (ConvertTo-ExtendedLengthPath $Run.WorkingFolder), ($Run.UnwrappedFiles.Count + 1)
        $target = $folder + '\' + (Get-UnwrappedName -Name $file.Name)
        $outcome = @{ Path = $target; Problem = $null }
        try {
            $null = [System.IO.Directory]::CreateDirectory($folder)
            Save-UnwrappedFile -Path $file.FullName -TargetPath $target -Counts $counts
            Write-RunLogField 'Unwrapped' ("{0}`nto {1}" -f $file.FullName, $target)
        } catch {
            if (Test-DiskFull -Exception $_.Exception) {
                throw ("no space left in the working folder`n{0}`nto unwrap {1}:`n{2}" -f $Run.WorkingFolder, $file.FullName, (Get-ErrorMessage $_.Exception))
            }
            $outcome.Problem = Get-ErrorMessage $_.Exception
            Write-RunLogField 'Not unwrapped' ("{0}`n{1}" -f $file.FullName, $outcome.Problem)
        }
        $Run.UnwrappedFiles[$file.FullName] = $outcome
    }
}

function Get-ZipFile {
    # A folder's files as the zips and zip parts are looked for among them, a
    # row each: Name, a wrapped one's without .gz; GivenName, its name in the
    # folder; GivenPath; Path, where it is read; Problem, why it cannot be, or
    # $null. A .gz not unwrapped, its zip beside it, has no row. -Unwrapped:
    # $Run.UnwrappedFiles.
    param([object[]]$Files, [System.Collections.IDictionary]$Unwrapped)
    foreach ($file in $Files) {
        $unwrappedName = Get-UnwrappedName -Name $file.Name
        if ($null -eq $unwrappedName) {
            @{ Name = $file.Name; GivenName = $file.Name; GivenPath = $file.FullName; Path = $file.FullName; Problem = $null }
        } elseif ($Unwrapped.ContainsKey($file.FullName)) {
            $outcome = $Unwrapped[$file.FullName]
            @{ Name = $unwrappedName; GivenName = $file.Name; GivenPath = $file.FullName; Path = $outcome.Path; Problem = $outcome.Problem }
        }
    }
}
