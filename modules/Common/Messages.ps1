# SPDX-License-Identifier: 0BSD
# Copyright (C) 2026 by outis
#
# Functions of noctuary, read by noctuary.ps1; not a script to run.

function Format-Day {
    # A day as the outputs write a date. Pure.
    param([DateTime]$Day)
    return $Day.ToString('yyyy-MM-dd', [System.Globalization.CultureInfo]::InvariantCulture)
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
