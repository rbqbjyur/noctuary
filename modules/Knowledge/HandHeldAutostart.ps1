# SPDX-License-Identifier: 0BSD
# Copyright (C) 2026 by outis
#
# The rows of the tables written by hand for autostart entries and the starts
# they cause (modules\Rows\AutostartEntries.ps1, AutostartStarts.ps1), put after
# those of Config.ps1's $HandHeldTables.

$HandHeldTables['EventLogs'] += @(
    @{ Log = 'Microsoft-Windows-Shell-Core/Operational'; File = 'Microsoft-Windows-Shell-Core%4Operational.evtx'; Grade = 'run'; RestsOn = 'the file the log is kept in' }
)
# 9703 and 9704: RunOnce's entries begun and done. 9705 and 9706: a key's reading
# begun and done. 9707 and 9708: an entry's start begun and done. 62408 and
# 62409: the same of an app from a package.
foreach ($eventId in 9703, 9704, 9705, 9706, 9707, 9708, 62408, 62409) {
    $shellCoreName = 'Shell-Core {0}' -f $eventId
    $EventsToRead += @{ EventId = $eventId; WindowOnTimeCreated = $false }
    $KindsWithNoRow += $shellCoreName
    $HandHeldTables['RecordKinds'] += @{ Name = $shellCoreName; Provider = 'Microsoft-Windows-Shell-Core'; EventId = $eventId; FieldsHeld = $true; Logs = @('Microsoft-Windows-Shell-Core/Operational'); Grade = 'none'; RestsOn = 'the event' }
}
# Which key an entry was started from, the records of the same process and thread
# before and after its start tell.
foreach ($eventId in 9705, 9706, 9707, 9708) {
    $HeaderFields += @{ RecordKind = 'Shell-Core {0}' -f $eventId; Value = 'ThreadId'; Grade = 'none'; RestsOn = 'the key a start is of is told by it' }
}
