# SPDX-License-Identifier: 0BSD
# Copyright (C) 2026 by outis
#
# Functions of noctuary, read by noctuary.ps1; not a script to run.

# A value of Details over $LongValueLength characters goes to a text file of
# its own in the run folder's values\, and its field names the file (ADR 0011).

function Get-ValueFileName {
    # The name of a value's file without its number and .txt: the row's time,
    # with no Z where it is not known to be UTC, and the field's label, every
    # run of anything but A to Z, a to z and digits a hyphen. No value of the
    # evidence names a file. Pure.
    param($Time, [bool]$KnownUtc, [string]$Label)
    $stamp = 'no-time'
    if ($null -ne $Time) { $stamp = (ConvertTo-TimeText -Time $Time -KnownUtc $KnownUtc) -creplace '[-:]', '' }
    $part = $Label -creplace '[^A-Za-z0-9]+', '-'
    if ($part.Length -gt $ValueFileLabelLength) { $part = $part.Substring(0, $ValueFileLabelLength) }
    $part = $part.Trim('-')
    if ($part -ceq '') { $part = 'value' }
    return $stamp + '_' + $part
}

function Test-LongValue {
    # Whether one of the Details has a value over $LongValueLength. Pure.
    param($Details)
    foreach ($detail in $Details) { if ($detail['Value'].Length -gt $LongValueLength) { return $true } }
    return $false
}

function Write-ValueFile {
    # Writes a value to a file of its own, UTF-8 without a byte order mark and
    # nothing added, and returns its record, @{ Name; Path; Bytes; Problem }:
    # Name from the run folder, Bytes as written, Problem why it could not be
    # written, else ''. That stops no run: an antivirus product can refuse a
    # value that is an attacker's script, and Invoke-ValueFileCheck tells it.
    # The first file makes the folder, an output of the run from before it is
    # there, so that a run that stops removes it.
    param([hashtable]$Run, [string]$Value, [string]$BaseName)
    $folder = Join-Path $Run.Folder 'values'
    if ($null -eq $Run.ValueFiles) {
        $Run.ValueFiles = @{
            ByValue = [System.Collections.Generic.Dictionary[string, object]]::new()
            Names   = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::OrdinalIgnoreCase)
            Files   = [System.Collections.Generic.List[object]]::new()
            Output  = New-OutputFile -Name 'values\' -Path $folder -Form 'folder' -Noise $false -Columns $NoStrings
        }
        $Run.Outputs += $Run.ValueFiles.Output
        $null = [System.IO.Directory]::CreateDirectory((ConvertTo-ExtendedLengthPath $folder))
    }
    $name = $BaseName + '.txt'
    for ($number = 2; -not $Run.ValueFiles.Names.Add($name); $number++) { $name = $BaseName + '_' + $number + '.txt' }

    $bytes = (New-Object System.Text.UTF8Encoding -ArgumentList $false).GetBytes($Value)
    $file = @{ Name = 'values\' + $name; Path = (Join-Path $folder $name); Bytes = $bytes.Length; Problem = '' }
    try {
        [System.IO.File]::WriteAllBytes((ConvertTo-ExtendedLengthPath $file.Path), $bytes)
    } catch [System.IO.IOException], [System.UnauthorizedAccessException] {
        $file.Problem = 'could not be written: ' + (Get-ErrorMessage $_.Exception)
    }
    $Run.ValueFiles.ByValue[$Value] = $file
    $Run.ValueFiles.Files.Add($file)
    $Run.ValueFiles.Output['Rows']++
    return $file
}

function Move-LongValue {
    # Puts each long value of a row's Details in a file: in its entry Value
    # becomes its length and the file, and File and Length are added. Nothing
    # of the value stays: a start of it could be taken for the whole. A value
    # met before has its file already, named for its first row, so the rows are
    # to come in the order they are written in.
    param([hashtable]$Run, [hashtable]$Row, $Details)
    foreach ($detail in $Details) {
        $value = $detail['Value']
        if ($value.Length -le $LongValueLength) { continue }
        $file = $null
        if ($null -eq $Run.ValueFiles -or -not $Run.ValueFiles.ByValue.TryGetValue($value, [ref]$file)) {
            $baseName = Get-ValueFileName -Time $Row['Time'] -KnownUtc $Row['TimeKnownUtc'] -Label $detail['Label']
            $file = Write-ValueFile -Run $Run -Value $value -BaseName $baseName
        }
        $detail['Value'] = '({0} characters, whole in {1})' -f (Format-Count $value.Length), $file.Name
        $detail['File'] = $file.Name
        $detail['Length'] = $value.Length
    }
}

function Invoke-ValueFileCheck {
    # The step 'checking the value files', before the checks are graded: each
    # file of a long value that is not as it was written, to
    # $Run.ValueFilesGone and the run log, "<name>: <what is wrong>". Each is
    # read: an antivirus product blocks a file first and removes it later, and
    # until then the file is there at its length. Told by the length read, not
    # by the content. One blocked or removed after this step is not seen.
    param([hashtable]$Run)
    if ($null -eq $Run.ValueFiles) { return }
    $Run.ValueFilesGone = [string[]]@(foreach ($file in $Run.ValueFiles.Files) {
        if ($file.Problem -cne '') { $file.Name + ': ' + $file.Problem; continue }
        $found = New-Object System.IO.FileInfo -ArgumentList (ConvertTo-ExtendedLengthPath $file.Path)
        if (-not $found.Exists) { $file.Name + ': gone since it was written'; continue }
        try {
            $length = [System.IO.File]::ReadAllBytes((ConvertTo-ExtendedLengthPath $file.Path)).Length
        } catch [System.IO.IOException], [System.UnauthorizedAccessException] {
            $file.Name + ': could not be read: ' + (Get-ErrorMessage $_.Exception)
            continue
        }
        if ($length -ne $file.Bytes) { '{0}: {1} bytes, written with {2}' -f $file.Name, (Format-Count $length), (Format-Count $file.Bytes) }
    })
    $lines = @('values\', ('files: ' + (Format-Count $Run.ValueFiles.Files.Count)))
    if ($Run.ValueFilesGone.Count -gt 0) { $lines += @('not as written: ' + (Format-Count $Run.ValueFilesGone.Count)) + $Run.ValueFilesGone }
    Add-RunLogField -Run $Run -Label 'Value files' -Value ($lines -join "`n")
}
