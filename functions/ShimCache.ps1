# SPDX-License-Identifier: 0BSD
# Copyright (C) 2026 by outis
#
# Functions of noctuary, read by noctuary.ps1; not a script to run.

# Change t-shimcache: the ShimCache of each SYSTEM hive, read with
# AppCompatCacheParser (HiveParsers.ps1). The tool does not say when it stops
# short in a cache, so its rows are held against the entries noctuary counts
# in the cache's own bytes, which RECmd gives. What is said of the cache's
# format is the knowledge base's at c8e0cc4f, inferred unless marked.

function Get-ShimCacheArgument {
    # AppCompatCacheParser's arguments for one hive; -Alone: its transaction
    # logs not applied. Without -c it reads every control set. Pure.
    param([string]$HivePath, [string]$OutputFolder, [bool]$Alone)
    '-f', $HivePath, '--csv', $OutputFolder, '--dt', 'yyyy-MM-ddTHH:mm:ss.fffffff', '--co', 'false'
    if ($Alone) { '--nl', 'true' }
}

function Measure-ShimCacheEntry {
    # The entries a cache holds, by its bytes: @{ EntryCount; End; AfterEnd;
    # Problem }, each $null where its form is not one counted.
    #   EntryCount - the whole entries
    #   End        - the offset just after the last of them, or where the first
    #                would begin
    #   AfterEnd   - what follows End: 'nothing', 'zeros' or 'other'
    #   Problem    - an entry that runs past the value's end
    # Windows 7, Server 2008 and 2008 R2 give their number, which is taken.
    # From Windows 8 on the entries are walked: one is its mark (4 bytes), 4
    # bytes, the length of what follows (4 bytes), and that. Windows 10 and 11
    # give a number too, which can be less than that of the entries, so it is
    # not read. Pure.
    param([byte[]]$Bytes)
    $measure = @{ EntryCount = $null; End = $null; AfterEnd = $null; Problem = $null }
    if ($null -eq $Bytes -or $Bytes.Length -lt 8) { return $measure }
    $ascii = [System.Text.Encoding]::ASCII
    $firstNumber = [long][BitConverter]::ToUInt32($Bytes, 0)
    # 0xBADC0FEE and 0xBADC0FFE; as hexadecimal PowerShell reads them negative.
    if ($firstNumber -eq 3134984174 -or $firstNumber -eq 3134984190) {
        $measure.EntryCount = [long][BitConverter]::ToUInt32($Bytes, 4)
        return $measure
    }
    if ($firstNumber -eq 48 -or $firstNumber -eq 52) {
        # Windows 10 and 11: the number is the header's length.
        $position = $firstNumber
        $mark = '10ts'
        if ($Bytes.Length -lt $position) { return $measure }
    } else {
        # Windows 8 to Server 2012 R2: a header of 128 bytes.
        $position = [long]128
        if ($Bytes.Length -lt $position + 4) { return $measure }
        $mark = $ascii.GetString($Bytes, $position, 4)
        if ($mark -cne '00ts' -and $mark -cne '10ts') { return $measure }
    }

    $count = 0
    while ($position + 4 -le $Bytes.Length -and $ascii.GetString($Bytes, $position, 4) -ceq $mark) {
        $next = [long]::MaxValue   # an entry of fewer than 12 bytes has no length
        if ($position + 12 -le $Bytes.Length) { $next = $position + 12 + [BitConverter]::ToUInt32($Bytes, $position + 8) }
        if ($next -gt $Bytes.Length) {
            $measure.Problem = 'entry {0} runs past the end of the value' -f (Format-Count $count)
            break
        }
        $count++
        $position = $next
    }
    $measure.EntryCount = $count
    $measure.End = $position
    $measure.AfterEnd = 'other'
    if ($position -eq $Bytes.Length) { $measure.AfterEnd = 'nothing' }
    elseif ((Get-UsedLength -Block $Bytes) -le $position) { $measure.AfterEnd = 'zeros' }
    return $measure
}

function Get-ShimCacheValue {
    # The caches RECmd gave of a hive in one of its readings, as @{ ControlSet;
    # Bytes }: the control set's number and the value's bytes, $null where
    # they are not such a text. -HiveReadings, -HiveRecords: $Run's. -Alone:
    # whether of the hive file alone. A record joined from both readings is in
    # each. A deleted value is not the hive's cache. Pure.
    param([hashtable]$File, [bool]$Alone, [object[]]$HiveReadings, [object[]]$HiveRecords)
    $outputFiles = @($HiveReadings | Where-Object {
        [object]::ReferenceEquals($_.File, $File) -and $_.Alone -eq $Alone -and $null -ne $_.Output
    } | ForEach-Object { $_.Output.OutputFile })
    foreach ($record in $HiveRecords) {
        if ($record.Values['Category'] -cne 'ShimCache' -or $record.Values['Deleted'] -or -not [object]::ReferenceEquals($record.File, $File)) { continue }
        $alsoIn = $null
        if ($null -ne $record.AlsoAt) { $alsoIn = $record.AlsoAt.OutputFile }
        if ($outputFiles -cnotcontains $record.OutputFile -and $outputFiles -cnotcontains $alsoIn) { continue }
        if ($record.Values['KeyPath'] -notmatch '\\ControlSet(?<set>[0-9]+)\\') { continue }
        @{ ControlSet = [int]$Matches['set']; Bytes = ConvertFrom-HexText $record.Values['ValueData'] }
    }
}

function Add-ShimCacheSetJudgement {
    # Holds one control set's rows (-Rows) against the tool's own counts and
    # against its cache's bytes (-Caches: those of this set). An entry from the
    # value's slack is no longer in the cache, and is held against its own
    # count alone.
    param([hashtable]$Judgement, [int]$ControlSet, [object[]]$Rows, [hashtable]$Console, [object[]]$Caches)
    $name = 'ControlSet{0:D3}' -f $ControlSet
    $inCache = @($Rows | Where-Object { $_.Values['FromSlack'] -ceq 'False' }).Count
    $rowsOf = @{ 'entries found' = $inCache; 'entries from slack' = $Rows.Count - $inCache }
    foreach ($shows in @('entries found', 'entries from slack')) {
        $counted = [long]0
        foreach ($line in $Console.Groups[$shows]) { if ([int]$line['set'] -eq $ControlSet) { $counted += [long]$line['entries'] } }
        if ($rowsOf[$shows] -ne $counted) {
            $Judgement.Problems.Add(('{0}: {1} rows, not the {2} AppCompatCacheParser counted' -f $name, (Format-Count $rowsOf[$shows]), (Format-Count $counted)))
        }
    }

    if ($Caches.Count -eq 0) { $Judgement.PartsRead.Add(('{0}: RECmd gave no cache to hold the entries against' -f $name)); return }
    if ($Caches.Count -gt 1) { $Judgement.PartsRead.Add(('{0}: RECmd gave more than one cache, so its entries are not counted' -f $name)); return }
    $measure = $Caches[0].Measure
    if ($null -eq $measure.EntryCount) { $Judgement.PartsRead.Add(('{0}: noctuary cannot count the entries of this form of cache' -f $name)); return }
    if ($inCache -ne $measure.EntryCount) {
        $Judgement.Problems.Add(('{0}: {1} of the {2} entries its cache holds written out' -f $name, (Format-Count $inCache), (Format-Count $measure.EntryCount)))
    }
    if ($null -ne $measure.Problem) { $Judgement.Problems.Add(('{0}: {1}' -f $name, $measure.Problem)) }
    elseif ($measure.AfterEnd -ceq 'other') {
        $Judgement.PartsRead.Add(('{0}: bytes after the last entry noctuary can read; whether they are entries is not known' -f $name))
    }
}

function Add-ShimCacheReadingJudgement {
    # What one reading of the ShimCache shows beyond its process, its console
    # and the hive's state. Returns whether it is whole because its caches hold
    # no entry, of which the tool writes no row.
    param([hashtable]$Judgement, [hashtable]$Reading)
    $console = $Reading.Console
    $caches = @(foreach ($cache in $Reading.Caches) { @{ ControlSet = $cache.ControlSet; Measure = Measure-ShimCacheEntry -Bytes $cache.Bytes } })
    if ($console.Shown['cache not known'] -gt 0) {
        $notEmpty = @($caches | Where-Object { $_.Measure.EntryCount -ne 0 -or $_.Measure.AfterEnd -cne 'nothing' -or $null -ne $_.Measure.Problem })
        if ($caches.Count -gt 0 -and $notEmpty.Count -eq 0) { return $true }
        $Judgement.Problems.Add('AppCompatCacheParser wrote no row: it stops at a cache that is empty or of a form it does not know')
        return $false
    }
    if ($console.Shown['no caches'] -gt 0) { $Judgement.Problems.Add('AppCompatCacheParser found no cache'); return $false }
    if ($null -ne $Reading['CsvProblem']) { return $false }   # named already
    if ($console.Shown['output written'] -eq 0 -or -not $Reading.Csv.ContainsKey('cache entries')) {
        $Judgement.Problems.Add('AppCompatCacheParser wrote no output of it')
        return $false
    }

    $csv = $Reading.Csv['cache entries']
    foreach ($problem in $csv.Problems) { $Judgement.Problems.Add(('cache entries: {0}' -f $problem)) }
    $rowsOfSet = @{}
    foreach ($row in $csv.Rows) {
        $set = [int]$row.Values['ControlSet']
        if (-not $rowsOfSet.ContainsKey($set)) { $rowsOfSet[$set] = New-Object 'System.Collections.Generic.List[object]' }
        $rowsOfSet[$set].Add($row)
    }
    $sets = @($rowsOfSet.Keys) + @($console.Groups['entries found'] | ForEach-Object { [int]$_['set'] }) + @($caches | ForEach-Object { $_.ControlSet })
    foreach ($set in @($sets | Sort-Object -Unique)) {
        $rows = @()
        if ($rowsOfSet.ContainsKey($set)) { $rows = $rowsOfSet[$set].ToArray() }
        Add-ShimCacheSetJudgement -Judgement $Judgement -ControlSet $set -Rows $rows -Console $console -Caches @($caches | Where-Object { $_.ControlSet -eq $set })
    }
    return $false
}

function Get-ShimCacheJudgement {
    # What AppCompatCacheParser shows of a SYSTEM hive, from its one or two
    # readings. -Readings: Invoke-ParserReading's, each with Caches, what
    # Get-ShimCacheValue gives for it. -Logs: the hive's logs, as Read-HiveLog
    # gives them. Pure.
    param([object[]]$Readings, [object[]]$Logs)
    $judgement = New-ToolJudgement -Tool 'AppCompatCacheParser'
    $noEntry = 0   # the readings whose caches hold none
    for ($i = 0; $i -lt $Readings.Count; $i++) {
        $reading = $Readings[$i]
        $ofReading = New-ParserReadingJudgement -Reading $reading
        if ($reading.ToolRun.Outcome -ne 'not started') {
            Add-ParserHiveState -Judgement $ofReading -Reading $reading -Second ($i -gt 0)
            if (Add-ShimCacheReadingJudgement -Judgement $ofReading -Reading $reading) { $noEntry++ }
        }
        Add-ParserReadingJudgement -Judgement $judgement -OfReading $ofReading -Second ($i -gt 0)
    }
    foreach ($part in (Get-ParserLogPart -Reading $Readings[0] -Logs $Logs)) { $judgement.FileParts.Add($part) }
    if ($judgement.Problems.Count + $judgement.PartsRead.Count + $judgement.FileParts.Count -eq 0) {
        $judgement.Pass = 'each entry noctuary counts in its caches was written out; a cache cut or zeroed at the end of an entry would look the same'
        if ($noEntry -eq $Readings.Count) { $judgement.Pass = 'its caches hold no entry' }
    }
    return $judgement
}

function Invoke-ShimCacheReading {
    # The step 'reading the ShimCaches': each SYSTEM hive through
    # AppCompatCacheParser into $Run.ToolRecords. After 'reading the hives',
    # which gives the caches' bytes.
    param([hashtable]$Run)
    Invoke-ParserStep -Run $Run -ToolName 'AppCompatCacheParser' -Arguments {
        param([string]$HivePath, [string]$OutputFolder, [bool]$Alone)
        Get-ShimCacheArgument -HivePath $HivePath -OutputFolder $OutputFolder -Alone $Alone
    } -Judge {
        param([hashtable]$File, [object[]]$Readings, [object[]]$Logs)
        for ($i = 0; $i -lt $Readings.Count; $i++) {
            $Readings[$i].Caches = @(Get-ShimCacheValue -File $File -Alone ($i -gt 0) -HiveReadings $Run.HiveReadings -HiveRecords $Run.HiveRecords)
        }
        Get-ShimCacheJudgement -Readings $Readings -Logs $Logs
    }
}
