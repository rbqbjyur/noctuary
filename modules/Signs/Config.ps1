# SPDX-License-Identifier: 0BSD
# Copyright (C) 2026 by outis
#
# Tables and settings of noctuary, read by noctuary.ps1; not a script to run.

# The most characters of what an indicator is a sign of that a Descriptor
# takes; of a longer one, its title. The longest of 2.1.0 had as many, and read
# well in the cell; later ones have up to 463.
$DescriptorSignLength = 101

# A field in the words of a caveat; one not here is given by its name.
$FieldWords = @(
    @{ Field = 'CommandLine'; Words = 'command line' }
    @{ Field = 'ParentProcessName'; Words = 'parent name' }
)

# The fields that hold a host's name and have no role in $FieldRoles: a case
# indicator that is a domain is met by each host in it there too.
$OwnHostNameFields = @(
    @{ RecordKind = 'Sysmon 22'; Field = 'QueryName' }
)

# Why an indicator was not tested where a folder of the host is not known, as
# UndecidedReason has it (src\IndicatorWays.cs).
$FolderNotKnownReason = 'a folder of the host not known'

# The caveat of a sign that a command of the Run box meets whose time is not the
# row's (Add-RunBoxMatch): ': ' and the command follow, which the overview's
# count leaves out.
$RunBoxSignCaveat = 'sign met by a command opened at or before this time'
