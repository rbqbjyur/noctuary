# SPDX-License-Identifier: 0BSD
# Copyright (C) 2026 by outis
#
# Functions of noctuary, read by noctuary.ps1; not a script to run.

function Add-UsbDiskRecord {
    # Adds the records (New-KeptRecord) of USB storage connected and removed, by the
    # registry's keys of devices and the log of their partitions, to -Records and
    # -RecordsByKind. This build makes none.
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSReviewUnusedParameter', '',
        Justification = 'Given to every part that adds records (Invoke-RecordKind).')]
    param([hashtable]$Run, $Records, $RecordsByKind, $TimesNotRead, $TracesByKind)
}
