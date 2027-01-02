# SPDX-License-Identifier: 0BSD
# Copyright (C) 2026 by outis
#
# Functions of noctuary, read by noctuary.ps1; not a script to run.

function Add-AutostartEntryRecord {
    # Adds the records (New-KeptRecord) of the autostart entries whose setting has a
    # time, by the registry's keys and the files in the Startup folders, to -Records
    # and -RecordsByKind. This build makes none.
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSReviewUnusedParameter', '',
        Justification = 'Given to every part that adds records (Invoke-RecordKind).')]
    param([hashtable]$Run, $Records, $RecordsByKind, $TimesNotRead, $TracesByKind)
}
