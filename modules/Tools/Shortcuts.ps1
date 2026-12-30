# SPDX-License-Identifier: 0BSD
# Copyright (C) 2026 by outis
#
# Functions of noctuary, read by noctuary.ps1; not a script to run.

# The shortcut files read with LECmd.

function Invoke-ShortcutReading {
    # The step 'reading the shortcut files': LECmd over the shortcut files
    # that have a ReadPath.
    param([hashtable]$Run)
    if (-not $Run.Tools.ContainsKey('LECmd')) { return }
    throw 'the reading with LECmd is not written yet'
}
