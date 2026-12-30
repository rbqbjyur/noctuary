# SPDX-License-Identifier: 0BSD
# Copyright (C) 2026 by outis
#
# Functions of noctuary, read by noctuary.ps1; not a script to run.

# The Jump Lists read with JLECmd.

function Invoke-JumpListReading {
    # The step 'reading the Jump Lists': JLECmd over the Jump Lists
    # that have a ReadPath.
    param([hashtable]$Run)
    if (-not $Run.Tools.ContainsKey('JLECmd')) { return }
    throw 'the reading with JLECmd is not written yet'
}
