# SPDX-License-Identifier: 0BSD
# Copyright (C) 2026 by outis
#
# The join rules of the records that a reader has put together itself: records
# of one act have one value in their field Act (Group-ActRecord), which no
# compare of the joiner's could find. For each action, each kind of record of
# $ActRecordKinds that shows it is tied with itself and with every other. Read
# after the part files that add to $HandHeldTables and $ActRecordKinds, whose
# names sort before this one's.

foreach ($actLeft in $HandHeldTables['ActionTraces']) {
    $actReached = $false
    foreach ($actRight in $HandHeldTables['ActionTraces']) {
        # Each pair once: with itself and with those after it.
        if ([object]::ReferenceEquals($actRight, $actLeft)) { $actReached = $true }
        if (-not $actReached -or $actLeft['Action'] -cne $actRight['Action'] -or
            $ActRecordKinds -cnotcontains $actLeft['RecordKind'] -or $ActRecordKinds -cnotcontains $actRight['RecordKind']) { continue }
        $HandHeldTables['JoinRules'] += @(
            @{ Name = '{0}: {1} and {2} of one act' -f $actLeft['Action'], $actLeft['RecordKind'], $actRight['RecordKind']; Action = $actLeft['Action']
               LeftKind = $actLeft['RecordKind']; LeftField = 'Act'; LeftTime = $actLeft['TimeField']
               RightKind = $actRight['RecordKind']; RightField = 'Act'; RightTime = $actRight['TimeField']
               Basis = 'identifier'; Identifier = ''; Compare = 'equal'; Order = 'any'; Choice = 'every'; BeforeLeftField = ''; NotAcross = ''; WindowSeconds = -1; SameBoot = $false
               SameAccount = @(); AlsoEqual = @(); SoleCandidate = $false; LeftLogReachesBack = $false; MeasuredAsWritten = $false
               BothWays = $false; Candidate = $false; ShownOn = @(); Grade = 'inferred'
               RestsOn = 'the tie between two records of one action' }
        )
    }
}
