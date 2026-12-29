# SPDX-License-Identifier: 0BSD
# Copyright (C) 2026 by outis
#
# Functions of noctuary, read by noctuary.ps1; not a script to run.

# A value of Details over $LongValueLength characters goes to a text file of
# its own in the run folder's values\, and its field names the file (ADR 0011).

function Add-ValueFileOutput {
    # Keeps the long values' files (-Files, src\ValueFiles.cs's) in
    # $Run.ValueFiles, each as @{ Name; Path; Bytes; Problem }: Name from the run
    # folder, Bytes as written, Problem why it could not be written, else ''.
    # Their folder is an output of the run, its Rows its files.
    param([hashtable]$Run, [string]$Folder, $Files)
    $output = New-OutputFile -Name 'values\' -Path $Folder -Form 'folder' -Noise $false -Columns $NoStrings
    $output['Rows'] = $Files.Count
    $Run.Outputs += $output
    $Run.ValueFiles = @(foreach ($file in $Files) {
        $problem = ''
        if ($null -ne $file.Failure) { $problem = 'could not be written: ' + (Get-ErrorMessage $file.Failure) }
        @{ Name = 'values\' + $file.FileName; Path = (Join-Path $Folder $file.FileName); Bytes = $file.Bytes; Problem = $problem }
    })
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
    $Run.ValueFilesGone = [string[]]@(foreach ($file in $Run.ValueFiles) {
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
    $lines = @('values\', ('files: ' + (Format-Count $Run.ValueFiles.Count)))
    if ($Run.ValueFilesGone.Count -gt 0) { $lines += @('not as written: ' + (Format-Count $Run.ValueFilesGone.Count)) + $Run.ValueFilesGone }
    Add-RunLogField -Run $Run -Label 'Value files' -Value ($lines -join "`n")
}
