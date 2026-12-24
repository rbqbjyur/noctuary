# SPDX-License-Identifier: 0BSD
# Copyright (C) 2026 by outis
#
# Functions of noctuary, read by noctuary.ps1; not a script to run.

# The values of BAM, the Background Activity Moderator, which RECmd gives with a
# hive's others: each a program or an app package, the account it ran as and a
# time at which it was running. What is said of them here is the knowledge
# base's at 16129dc3, with its grade.

function Get-BamValue {
    # What one of BAM's values says: @{ Fields; Time; TimeText }, or $null for
    # one that is no program's. A program's is binary and its data begins with
    # the time, a FILETIME in UTC; the others under a SID's key (Version,
    # SequenceNumber) are numbers (inferred). Time: $null where the data gives
    # none. Fields:
    #   ValueName  the program's path as the kernel names it, or the name of an
    #              app package, which has no backslash
    #   SID        whose key the value is under: the account it ran as
    # -Values: the line's of RECmd's. Pure.
    param([hashtable]$Values)
    if ([string]$Values['ValueType'] -cne 'RegBinary') { return $null }
    $fields = [System.Collections.Generic.Dictionary[string, object]]::new()
    $fields['ValueName'] = [string]$Values['ValueName']
    if ([string]$Values['KeyPath'] -match '\\UserSettings\\(?<sid>[^\\]+)\z') { $fields['SID'] = $Matches['sid'] }
    $time = $null
    $bytes = ConvertFrom-HexText ([string]$Values['ValueData'])
    if ($null -ne $bytes -and $bytes.Length -ge 8) {
        $fileTime = [BitConverter]::ToInt64($bytes, 0)
        # 0 is no time, and beyond the last DateTime there is none to give.
        if ($fileTime -gt 0 -and $fileTime -le [DateTime]::MaxValue.ToFileTimeUtc()) { $time = [DateTime]::FromFileTimeUtc($fileTime) }
    }
    return @{ Fields = $fields; Time = $time; TimeText = [string]$Values['ValueData'] }
}

function Add-BamRecord {
    # Adds a record (New-KeptRecord) for each program BAM names in the hives
    # ($Run.HiveRecords) to -Records and -RecordsByKind. The same program, SID
    # and time is one record of an installation, whether two control sets hold
    # it, two readings or two hives: the first one read stands, one RECmd
    # recovered only where no other is there. The further ones are counted in
    # $Run.RepeatedBamValues, those that are no program's in
    # $Run.NoProgramBamValues. What was read is in the run log. The other
    # parameters: Add-OtherRecord's.
    param([hashtable]$Run, $Records, $RecordsByKind, $TimesNotRead, $TracesByKind)
    $Run.NoProgramBamValues = 0
    $Run.RepeatedBamValues = 0
    $kind = @($OtherRecordKinds | Where-Object { $_['Tool'] -ceq 'RECmd' -and $_['Table'] -ceq 'BAM' })[0]
    # A key with no value gives a line too, with no name.
    $lines = @($Run.HiveRecords | Where-Object { $null -ne $_ -and $_['Values']['Category'] -ceq $kind['Table'] -and ([string]$_['Values']['ValueName']).Length -gt 0 })
    if ($lines.Count -eq 0) { return }
    $seen = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::OrdinalIgnoreCase)
    $kept = 0
    $recovered = 0
    foreach ($line in @(@($lines | Where-Object { -not $_['Values']['Deleted'] }) + @($lines | Where-Object { $_['Values']['Deleted'] }))) {
        $value = Get-BamValue -Values $line['Values']
        if ($null -eq $value) { $Run.NoProgramBamValues++; continue }
        $when = $value['TimeText']
        if ($null -ne $value['Time']) { $when = [string]$value['Time'].Ticks }
        if (-not $seen.Add(@($line['File']['Installation'], $value['Fields']['SID'], $when, $value['Fields']['ValueName']) -join "`n")) {
            $Run.RepeatedBamValues++
            continue
        }
        $how = ''
        if ($line['Values']['Deleted']) { $how = 'RECmd Deleted'; $recovered++ }
        $record = New-KeptRecord -Id $Records.Count -Kinds $kind['Name'] -Fields $value['Fields'] -Time $value['Time'] -TimeText $value['TimeText'] `
            -TimeField 'ValueData' -TimeLabel 'RECmd ValueData' -File $line['File'] -SourceKey 'Services\bam' -OutputFile $line['OutputFile'] `
            -Line $line['Line'] -Recovered $how
        Add-OtherRecord -Record $record -Run $Run -Records $Records -RecordsByKind $RecordsByKind -TimesNotRead $TimesNotRead -TracesByKind $TracesByKind
        $kept++
    }
    $said = @('{0}, of {1} values RECmd wrote out' -f (Format-Count $kept), (Format-Count $lines.Count))
    if ($recovered -gt 0) { $said += 'of them deleted from their key, recovered by RECmd: {0}' -f (Format-Count $recovered) }
    if ($Run.RepeatedBamValues -gt 0) { $said += 'left out, held again by another control set, reading or hive: {0}' -f (Format-Count $Run.RepeatedBamValues) }
    if ($Run.NoProgramBamValues -gt 0) { $said += 'left out, no program''s: {0}' -f (Format-Count $Run.NoProgramBamValues) }
    Write-RunLogField 'BAM values' ($said -join "`n")
}
