# SPDX-License-Identifier: 0BSD
# Copyright (C) 2026 by outis
#
# Functions of noctuary, read by noctuary.ps1; not a script to run.

# The Recycle Bin $I files read with RBCmd.

function Invoke-RecycleBinReading {
    # The step 'reading the Recycle Bin files': RBCmd over the Recycle Bin $I files
    # that have a ReadPath.
    param([hashtable]$Run)
    if (-not $Run.Tools.ContainsKey('RBCmd')) { return }
    throw 'the reading with RBCmd is not written yet'
}
