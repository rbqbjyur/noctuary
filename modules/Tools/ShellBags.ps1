# SPDX-License-Identifier: 0BSD
# Copyright (C) 2026 by outis
#
# Functions of noctuary, read by noctuary.ps1; not a script to run.

# The ShellBags of the user hives read with SBECmd.

function Invoke-ShellBagReading {
    # The step 'reading the ShellBags': SBECmd over the user hives
    # that have a ReadPath.
    param([hashtable]$Run)
    if (-not $Run.Tools.ContainsKey('SBECmd')) { return }
    throw 'the reading with SBECmd is not written yet'
}
