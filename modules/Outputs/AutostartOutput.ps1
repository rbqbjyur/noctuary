# SPDX-License-Identifier: 0BSD
# Copyright (C) 2026 by outis
#
# Functions of noctuary, read by noctuary.ps1; not a script to run.

function Invoke-AutostartOutput {
    # The step 'writing the autostart entries output': the entries, off the
    # timeline, and their noise file. This build writes neither.
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSReviewUnusedParameter', '', Justification = 'Given to every step.')]
    param([hashtable]$Run)
}
