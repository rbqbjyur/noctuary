# SPDX-License-Identifier: 0BSD
# Copyright (C) 2026 by outis
#
# Functions of noctuary, read by noctuary.ps1; not a script to run.

function Invoke-AutostartStart {
    # The step 'tying the autostart entries to the starts': the starts that autostart
    # entries caused, by the log of them, each with its entry. This build ties none.
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSReviewUnusedParameter', '', Justification = 'Given to every step.')]
    param([hashtable]$Run)
}
