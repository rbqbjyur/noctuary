# SPDX-License-Identifier: 0BSD
# Copyright (C) 2026 by outis
#
# Tables and settings of noctuary, read by noctuary.ps1; not a script to run.

$RunFolderPrefix = 'noctuary_'
$RunLogFileName = 'run.log'

# Change 1-date-window. The margin a time not known to be UTC is kept on
# (ADR 0004): such a time is kept where, read in some zone whose offset from
# UTC lies between these two, it would fall inside the date window, so from
# the start plus the earliest offset to the end plus the latest: UTC-12:00 to
# UTC+14:00. This release reads such times: some events' own time fields.
$DateWindowMarginEarliestOffsetHours = -12
$DateWindowMarginLatestOffsetHours = 14

# The forms -StartUtc and -EndUtc take (ADR 0004), as a refusal and a
# prompt name them: one line each, to sit under a "label : value" line.
$DateWindowBoundForms = @(
    'yyyy-MM-dd, yyyy-MM-dd HH:mm or yyyy-MM-dd HH:mm:ss, in UTC,'
    'with up to seven digits of a second; a T in place of the'
    'space and a trailing Z or +00:00 are accepted after a time'
)

# What a fact's Short says where it is not determined.
$HostFactNotDetermined = 'not determined'

# How many days, up to that of the last event record read, the days with a logon are
# counted over, and how many accounts the display and the overview show of them.
$LogonDaysCounted = 30
$LogonAccountsShown = 3

# not-read.csv's reasons for a file of a collection whose stored name gives no
# path on a drive (Get-FilePassedOver).
$ShadowCopyReason = 'in a shadow copy: not read by this release'
$NoDrivePathReason = 'its stored name gives no path on a drive, so its place on the host is not known'
# ... and for a virtual disk among loose files, such as KAPE's --vhdx leaves.
$VirtualDiskReason = 'a virtual disk, not opened by this release: give the files copied out of it'
