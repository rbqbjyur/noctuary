# SPDX-License-Identifier: 0BSD
# Copyright (C) 2026 by outis
#
# Functions of noctuary, read by noctuary.ps1; not a script to run.

function Add-OpenedFileRecord {
    # Adds the records of the files and folders opened, by the Recent shortcuts
    # and the automatic Jump Lists to -Records and -RecordsByKind. The other
    # parameters: Add-OtherRecord's.
    param([hashtable]$Run, $Records, $RecordsByKind, $TimesNotRead, $TracesByKind)
}
