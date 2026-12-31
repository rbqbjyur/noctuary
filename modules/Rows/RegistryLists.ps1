# SPDX-License-Identifier: 0BSD
# Copyright (C) 2026 by outis
#
# Functions of noctuary, read by noctuary.ps1; not a script to run.

function Add-RecentDocsValue {
    # Gives the shortcuts' records what RecentDocs holds of them, before those
    # are made. The parameters: Add-OtherRecord's.
    param([hashtable]$Run, $Records, $RecordsByKind, $TimesNotRead, $TracesByKind)
}

function Add-RegistryListRecord {
    # Adds the records of the files chosen in a dialog, and the paths entered
    # and terms searched for in File Explorer to -Records and -RecordsByKind.
    # The other parameters: Add-OtherRecord's.
    param([hashtable]$Run, $Records, $RecordsByKind, $TimesNotRead, $TracesByKind)
}
