# SPDX-License-Identifier: 0BSD
# Copyright (C) 2026 by outis
#
# The rows of the tables written by hand for USB storage (modules\Rows\UsbDisks.ps1),
# put after those of Config.ps1's $HandHeldTables. The file of the log of
# partitions is named as every other log's is; the knowledge base does not hold it.

$KindsWithNoRow += 'Partition 1006'
$HandHeldTables['RecordKinds'] += @(
    @{ Name = 'Partition 1006'; Provider = 'Microsoft-Windows-Partition'; EventId = 1006; FieldsHeld = $true; Logs = @('Microsoft-Windows-Partition/Diagnostic'); Grade = 'none'; RestsOn = 'the event' }
)
$HandHeldTables['EventLogs'] += @(
    @{ Log = 'Microsoft-Windows-Partition/Diagnostic'; File = 'Microsoft-Windows-Partition%4Diagnostic.evtx'; Grade = 'inferred'; RestsOn = 'the file the log is kept in' }
)
