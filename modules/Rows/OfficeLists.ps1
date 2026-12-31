# SPDX-License-Identifier: 0BSD
# Copyright (C) 2026 by outis
#
# Functions of noctuary, read by noctuary.ps1; not a script to run.

function Add-OfficeListRecord {
    # Adds the records of the documents opened or saved in an Office
    # application, by its own lists to -Records and -RecordsByKind. The other
    # parameters: Add-OtherRecord's.
    param([hashtable]$Run, $Records, $RecordsByKind, $TimesNotRead, $TracesByKind)
}
