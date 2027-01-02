# SPDX-License-Identifier: 0BSD
# Copyright (C) 2026 by outis
#
# The rows of the tables written by hand for USB disks connected and removed
# (modules\Rows\UsbDisks.ps1), put after those of Config.ps1's $HandHeldTables;
# its kinds of record whose Act ties them into one row in $ActRecordKinds.
#
# Which record shows a connection or a removal, and the zone of the registry's
# times, is the knowledge base's, inferred; the levels and the order of the
# values its opinion. The file of the log of partitions is named as every other
# log's is; the knowledge base does not hold it.

$RecordUses += @(
    foreach ($usbFact in 'USB devices', 'USB disks', 'SCSI devices', 'storage volumes', 'device times', 'disk IDs', 'MountedDevices', 'portable devices', 'EMDMgmt', 'MountPoints2') {
        @{ Tool = 'RECmd'; Table = $usbFact; Columns = @(); UsedFor = 'USB disks connected and removed' }
    }
)
$HandHeldTables['EventLogs'] += @(
    @{ Log = 'Microsoft-Windows-Partition/Diagnostic'; File = 'Microsoft-Windows-Partition%4Diagnostic.evtx'; Grade = 'inferred'; RestsOn = 'the file the log is kept in' }
)
$HandHeldTables['RecordKinds'] += @(
    @{ Name = 'Partition 1006'; Provider = 'Microsoft-Windows-Partition'; EventId = 1006; FieldsHeld = $true; Logs = @('Microsoft-Windows-Partition/Diagnostic'); Grade = 'none'; RestsOn = 'the event' }
)

# A connection whose beginning is recorded, and a disk that was in already when
# Windows started, whose connection is not: two kinds of action, since the second
# says another thing at both its ends. Each has its own kinds of record, so that
# a removal alone is one row, of the first.
$usbConnected = 'USB disk connected'
$usbAtStart = 'USB disk there at a start of Windows'
$HandHeldTables['ActionKinds'] += @(
    @{ Name = $usbConnected; Label = 'A USB disk was connected'; Place = 1070; Grade = 'none'; RestsOn = 'the name of the action' }
    @{ Name = $usbAtStart; Label = 'A USB disk was already connected when Windows started'; Place = 1071; Grade = 'none'; RestsOn = 'the name of the action' }
)

# The kinds of an event's record by what it says of a USB disk, which the reader
# of these records works out from several (Add-UsbDiskRecord) and keeps in
# UsbDiskSays: no field of the event holds it.
#   Shows - the action it shows, with the order its time is taken in; @() for
#           one that only adds to an action, of AddsTo
$usbEventKinds = @(
    @{ Name = 'Partition 1006 where a USB disk was connected'; Of = 'Partition 1006'; Says = 'connected'; Shows = @($usbConnected); Order = 1; AddsTo = @() }
    @{ Name = 'Partition 1006 where a USB disk was there at a start of Windows'; Of = 'Partition 1006'; Says = 'there at a start of Windows'; Shows = @($usbAtStart); Order = 1; AddsTo = @() }
    @{ Name = 'Partition 1006 where a USB disk was removed'; Of = 'Partition 1006'; Says = 'removed'; Shows = @($usbConnected); Order = 4; AddsTo = @() }
    @{ Name = 'Partition 1006 where a USB disk there at a start of Windows was removed'; Of = 'Partition 1006'; Says = 'removed, there at a start of Windows'; Shows = @(); Order = 0; AddsTo = @($usbAtStart) }
    @{ Name = 'Partition 1006 where a USB disk was neither connected nor removed'; Of = 'Partition 1006'; Says = 'neither'; Shows = @(); Order = 0; AddsTo = @($usbConnected, $usbAtStart) }
    @{ Name = 'DriverFrameworks-UserMode 10000 where it is a USB disk''s volume'; Of = 'DriverFrameworks-UserMode 10000'; Says = 'volume installed'; Shows = @(); Order = 0; AddsTo = @($usbConnected, $usbAtStart) }
    @{ Name = 'UserPnp 20001 where it is a USB disk''s volume'; Of = 'UserPnp 20001'; Says = 'volume installed'; Shows = @(); Order = 0; AddsTo = @($usbConnected, $usbAtStart) }
    @{ Name = 'UserPnp 20003 where it is a USB disk''s volume'; Of = 'UserPnp 20003'; Says = 'volume installed'; Shows = @(); Order = 0; AddsTo = @($usbConnected, $usbAtStart) }
)
$usbEventOf = @{
    'Partition 1006'                  = @{ Provider = 'Microsoft-Windows-Partition'; EventId = 1006; Log = 'Microsoft-Windows-Partition/Diagnostic' }
    'DriverFrameworks-UserMode 10000' = @{ Provider = 'Microsoft-Windows-DriverFrameworks-UserMode'; EventId = 10000; Log = 'System' }
    'UserPnp 20001'                   = @{ Provider = 'Microsoft-Windows-UserPnp'; EventId = 20001; Log = 'System' }
    'UserPnp 20003'                   = @{ Provider = 'Microsoft-Windows-UserPnp'; EventId = 20003; Log = 'System' }
}
foreach ($usbKind in $usbEventKinds) {
    $usbEvent = $usbEventOf[$usbKind['Of']]
    $HandHeldTables['RecordKinds'] += @{ Name = $usbKind['Name']; Provider = $usbEvent['Provider']; EventId = $usbEvent['EventId']; FieldsHeld = $true; Logs = @($usbEvent['Log']); Grade = 'none'; RestsOn = 'the event' }
    $HandHeldTables['RecordKindTests'] += @{ RecordKind = $usbKind['Name']; Field = 'UsbDiskSays'; Test = 'equals'; Values = @($usbKind['Says']); AnyCase = $false; Grade = 'inferred'; RestsOn = 'the record that shows the action' }
}

# The same of the registry's times of a device. One beside an event of the log
# that says the same only adds to its row.
$usbRegistryKinds = @(
    @{ Name = 'USB disk first installed, by the registry'; Field = 'FirstInstalled'; Shows = @($usbConnected); Order = 2; AddsTo = @() }
    @{ Name = 'USB disk last connected, by the registry'; Field = 'LastConnected'; Shows = @($usbConnected); Order = 3; AddsTo = @() }
    @{ Name = 'USB disk there at a start of Windows, by the registry'; Field = 'LastConnected'; Shows = @($usbAtStart); Order = 2; AddsTo = @() }
    @{ Name = 'USB disk last removed, by the registry'; Field = 'LastRemoved'; Shows = @($usbConnected); Order = 5; AddsTo = @() }
    @{ Name = 'USB disk last removed that was there at a start of Windows, by the registry'; Field = 'LastRemoved'; Shows = @(); Order = 0; AddsTo = @($usbAtStart) }
    @{ Name = 'USB disk first installed, by the registry beside an event'; Field = 'FirstInstalled'; Shows = @(); Order = 0; AddsTo = @($usbConnected, $usbAtStart) }
    @{ Name = 'USB disk last connected, by the registry beside an event'; Field = 'LastConnected'; Shows = @(); Order = 0; AddsTo = @($usbConnected, $usbAtStart) }
    @{ Name = 'USB disk last removed, by the registry beside an event'; Field = 'LastRemoved'; Shows = @(); Order = 0; AddsTo = @($usbConnected, $usbAtStart) }
)
# The zone of these times, UTC where it is held. Not held for Windows 10 before
# 1607, nor for Windows Server before 2025: there a time's zone is not known.
$usbTimeVerdicts = @(
    @{ Verdict = 'shown'; Releases = @('Windows 10 1607', 'Windows 10 1709', 'Windows 10 1803', 'Windows 10 1809', 'Windows 11 21H2', 'Windows 11 22H2', 'Windows 11 25H2', 'Windows Server 2025') }
    @{ Verdict = 'interpolated'; Releases = @(
            'Windows 10 1703', 'Windows 10 1903', 'Windows 10 1909', 'Windows 10 2004', 'Windows 10 20H2', 'Windows 10 21H1', 'Windows 10 21H2', 'Windows 10 22H2', 'Windows 11 23H2', 'Windows 11 24H2') }
    @{ Verdict = 'extrapolated'; Releases = @('Windows 11 26H1', 'Windows 11 26H2') }
)
foreach ($usbKind in $usbRegistryKinds) {
    $HandHeldTables['OtherRecordKinds'] += @{ Name = $usbKind['Name']; Tool = 'RECmd'; Table = 'device times'; Grade = 'none'; RestsOn = 'the record in the tool''s output' }
    foreach ($usbVerdict in $usbTimeVerdicts) {
        $HandHeldTables['TimeFields'] += @{ RecordKind = $usbKind['Name']; Field = $usbKind['Field']; Verdict = $usbVerdict['Verdict']; Releases = $usbVerdict['Releases']; Grade = 'inferred'; RestsOn = 'the zone of the field' }
    }
}

foreach ($usbKind in $usbEventKinds + $usbRegistryKinds) {
    $usbTimeField = 'TimeCreated'
    if ($usbKind.ContainsKey('Field')) { $usbTimeField = $usbKind['Field'] }
    $ActRecordKinds += $usbKind['Name']
    foreach ($usbAction in $usbKind['Shows']) {
        $HandHeldTables['ActionTraces'] += @{ Action = $usbAction; RecordKind = $usbKind['Name']; Part = 'foundational'; Side = 'local'; TimeField = $usbTimeField; SeedPlace = $usbKind['Order']; OwnTimePlace = $usbKind['Order']
            Releases = @(); Grade = 'inferred'; RestsOn = 'the record that shows the action' }
    }
    foreach ($usbAction in $usbKind['AddsTo']) {
        $HandHeldTables['ActionTraces'] += @{ Action = $usbAction; RecordKind = $usbKind['Name']; Part = 'complementary'; Side = 'local'; TimeField = $usbTimeField; SeedPlace = 0; OwnTimePlace = 0
            Releases = @(); Grade = 'inferred'; RestsOn = 'the record that shows the action' }
    }
}

# What a row says of its disk, from the values that Add-UsbDiskRecord puts on the
# first record of the act, which is always one that shows it.
$usbFieldPlace = 0
foreach ($usbKind in $usbEventKinds + $usbRegistryKinds) {
    if ($usbKind['Shows'].Count -eq 0) { continue }
    $usbFieldPlace++
    $usbAction = $usbKind['Shows'][0]
    $usbPhrase = 'USB disk {} connected'
    if ($usbAction -ceq $usbAtStart) { $usbPhrase = 'USB disk {} was already connected when Windows started' }
    $HandHeldTables['DescriptorPieces'] += @{ Action = $usbAction; Piece = 1; InsteadOfLabel = $true; Text = $usbPhrase; FieldPlace = $usbFieldPlace; RecordKind = $usbKind['Name']; Field = 'DiskName'; NoValue = @()
        Grade = 'opinion'; RestsOn = 'the phrase of the action' }
    $OwnDescriptorPieces += @(
        @{ Action = $usbAction; Piece = 90; InsteadOfLabel = $false; Text = ', first time on record'; FieldPlace = $usbFieldPlace; RecordKind = $usbKind['Name']; Field = 'FirstOnRecord'; NoValue = @(); Grade = 'none'; RestsOn = 'our own choice' }
        @{ Action = $usbAction; Piece = 91; InsteadOfLabel = $false; Text = ', removal not recorded'; FieldPlace = $usbFieldPlace; RecordKind = $usbKind['Name']; Field = 'RemovalNotRecorded'; NoValue = @(); Grade = 'none'; RestsOn = 'our own choice' }
    )
    $usbRank = 0
    foreach ($usbField in 'DiskModel', 'DiskMaker', 'DeviceId', 'DiskSize') {
        $usbRank++
        $HandHeldTables['DetailFields'] += @{ Action = $usbAction; RecordKind = $usbKind['Name']; Field = $usbField; Rank = $usbRank; Grade = 'opinion'; RestsOn = 'the order of the values that matter' }
    }
    $usbRank = 89
    foreach ($usbField in 'DiskSerial', 'IdMadeByWindows', 'VolumeName', 'VolumeSerial', 'DriveLetter', 'FirstConnected', 'StillThere', 'SignedIn') {
        $usbRank++
        $OwnDetailFields += @{ Action = $usbAction; RecordKind = $usbKind['Name']; Field = $usbField; Rank = $usbRank; Grade = 'none'; RestsOn = 'our own choice' }
    }
}

foreach ($usbAction in $usbConnected, $usbAtStart) {
    foreach ($usbLevel in @('workstation', '5 informational'), @('member server', '4 low'), @('standalone server', '4 low'), @('domain controller', '3 medium')) {
        $HandHeldTables['ActionLevels'] += @{ Action = $usbAction; Roles = @($usbLevel[0]); Criticality = $usbLevel[1]; Grade = 'opinion'; RestsOn = 'knowledge base' }
    }
    # Until the step for it asks who was active at the console (Invoke-UsbDiskAttribution).
    $NotDeterminedActions += @{ Action = $usbAction; Note = 'the records do not show who connected or removed the disk'; DecidedBy = 'ADR 0012' }
}
