# SPDX-License-Identifier: 0BSD
# Copyright (C) 2026 by outis
#
# Functions of noctuary, read by noctuary.ps1; not a script to run.

# Change 1-processing: each file a tool is run for judged by the records the
# tool wrote out (ADR 0009). An event log's records are counted here, from
# its chunks; a hive's are not, so a hive passes on RECmd's word alone. What
# is said of the event log format is the knowledge base's,
# research unless marked: some 850 logs up to Windows 11 26H1 and Windows
# Server 2025.

# How many of one file's problems run.log names before "and <n> more", bar
# the first of each further kind, named too (Format-FileOutcome).
$ProcessingProblemsShown = 5

function New-FileOutcome {
    # A record of $Run.FileOutcomes: one input file, whatever the number of
    # its readings.
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '',
        Justification = 'Makes a hashtable in memory; changes nothing outside it.')]
    param([hashtable]$File)
    return @{
        File        = $File   # its record in $Run.FilesToRead
        Status      = $null   # PASS, WARN, FAIL or 'not read' (Complete-FileOutcome)
        RecordsHeld = $null   # an event log's records, by the walk of its chunks; $null where not counted
        CutRecordNumber = $null # of a cut event log: the RecordNumber of the record it is cut in, where EvtxECmd wrote that out
        Problems    = New-Object 'System.Collections.Generic.List[string]' # any is a FAIL
        PartsRead   = New-Object 'System.Collections.Generic.List[string]' # why it is read in part, or not at all, where that is a WARN
        Notes       = New-Object 'System.Collections.Generic.List[string]' # shown, never graded
        Logged      = New-Object 'System.Collections.Generic.List[string]' # for run.log alone, never graded
        Judgements  = New-Object 'System.Collections.Generic.List[object]' # what each tool shows of it (New-ToolJudgement), in the order added
        JudgedBy    = New-Object 'System.Collections.Generic.List[string]' # the tools of those judgements
    }
}

function Get-ProcessingStatus {
    # Pure.
    param([int]$Problems, [int]$PartsRead)
    if ($Problems -gt 0) { return 'FAIL' }
    if ($PartsRead -gt 0) { return 'WARN' }
    return 'PASS'
}

function Get-UsedLength {
    # The bytes of a block up to its last one that is not zero. Pure.
    param([byte[]]$Block)
    return [System.Text.Encoding]::GetEncoding(28591).GetString($Block).TrimEnd([char]0).Length
}

function Measure-ChunkRecord {
    # Walks one chunk's records: @{ Count; First; End; DataEnds }, First the
    # first one's identifier, End where the walk stopped, DataEnds whether
    # the chunk's data runs out there, inside a record. A record starts with
    # 2A 2A 00 00, its size (4 bytes) and its identifier (8), and ends with
    # its size again; the next one starts there, up to the free-space offset
    # (inferred). No size or offset read leads outside the block. Pure.
    param([byte[]]$Block)
    $end = [Math]::Min([long]$Block.Length, [long][BitConverter]::ToUInt32($Block, 48))
    $position = 512
    $count = 0
    $first = $null
    $next = $null
    $size = [long]8   # what a record cut inside its signature or size can hold
    while ($position + 28 -le $end) {
        $size = [long]8
        if ([BitConverter]::ToUInt32($Block, $position) -ne 0x2A2A) { break }
        $size = [Math]::Max([long]8, [long][BitConverter]::ToUInt32($Block, $position + 4))
        if ($size -lt 28 -or $position + $size -gt $end) { break }
        if ([BitConverter]::ToUInt32($Block, $position + $size - 4) -ne $size) { break }
        $identifier = [BitConverter]::ToInt64($Block, $position + 8)
        if ($null -eq $first) { $first = $identifier; $next = $identifier }
        if ($identifier -ne $next) { $size = [long]0; break }   # a whole record, out of turn: no end of the data
        $next++
        $count++
        $position += [int]$size
        $size = [long]8
    }
    $dataEnds = $position -lt $end -and $size -gt 0 -and (Get-UsedLength -Block $Block) -le $position + $size
    return @{ Count = $count; First = $first; End = $position; DataEnds = $dataEnds }
}

function Measure-EventLogRecord {
    # The records an event log holds, by its chunks: @{ Records; Runs;
    # CutInRecord; Problems; CutSigns }. Runs: the identifiers walked, @{
    # Block; First; Last; Count } a chunk, in order. CutInRecord: whether
    # the last chunk of a cut file ends inside a record. Problems: why the
    # count cannot be relied on. CutSigns: what a cut leaves (inferred, lab,
    # Windows 11 25H2). A file is taken as cut where staging marked it
    # (-Cut) or it shows a sign (ADR 0002). The count is never taken from
    # the file's header. One function, so that a compiled helper could
    # replace it.
    param([System.IO.Stream]$Stream, [bool]$Cut)
    $blockLength = 65536
    $problems = New-Object 'System.Collections.Generic.List[string]'
    $runs = New-Object 'System.Collections.Generic.List[object]'
    $count = @{ Records = [long]0; Runs = @(); CutInRecord = $false; Problems = $problems; CutSigns = @() }

    $header = New-Object byte[] 4096
    $null = Read-LogBlock -Stream $Stream -Offset 0 -Block $header
    if ([System.Text.Encoding]::ASCII.GetString($header, 0, 7) -cne 'ElfFile') {
        $problems.Add('it is no event log: it does not start as one')
        return $count
    }
    # The signs first, since how the last block is judged rests on them.
    $signedChunks = 0
    $signature = New-Object byte[] 8
    for ($offset = [long]4096; $offset -lt $Stream.Length; $offset += $blockLength) {
        Read-LogBlock -Stream $Stream -Offset $offset -Block $signature
        if (Test-ChunkSignature -Block $signature) { $signedChunks++ }
    }
    $count.CutSigns = @(Get-CutSign -Header $header -SignedChunks $signedChunks -Length $Stream.Length)
    $takenAsCut = $Cut -or $count.CutSigns.Count -gt 0

    $cutInRecord = $false
    $cutBlockProblem = $null   # what is wrong with the block a cut file ends in; a problem after all where another one follows
    $block = New-Object byte[] $blockLength
    for ($number = 0; 4096 + [long]$number * $blockLength -lt $Stream.Length; $number++) {
        Read-LogBlock -Stream $Stream -Offset (4096 + [long]$number * $blockLength) -Block $block
        $signed = Test-ChunkSignature -Block $block
        if (-not $signed) {
            $usedLength = Get-UsedLength -Block $block
            if ($usedLength -eq 0) { continue }
        }
        if ($null -ne $cutBlockProblem) { $problems.Add($cutBlockProblem); $cutBlockProblem = $null }
        if (-not $signed) {
            $problem = 'the block at offset {0} is not empty and has no chunk signature' -f (Format-Count (4096 + [long]$number * $blockLength))
            if ($takenAsCut -and $usedLength -lt 8) { $cutBlockProblem = $problem } else { $problems.Add($problem) }
            continue
        }
        # Its first and last record, as numbers and as identifiers; an empty
        # chunk has all bits set in both identifiers.
        $firstIdentifier = [BitConverter]::ToInt64($block, 24)
        $lastIdentifier = [BitConverter]::ToInt64($block, 32)
        $byNumber = [BitConverter]::ToInt64($block, 16) - [BitConverter]::ToInt64($block, 8) + 1
        $byIdentifier = $lastIdentifier - $firstIdentifier + 1
        if ($firstIdentifier -eq -1 -and $lastIdentifier -eq -1 -and [BitConverter]::ToUInt32($block, 48) -eq 512) { $byNumber = 0; $byIdentifier = 0 }
        $walk = Measure-ChunkRecord -Block $block
        if ($walk.Count -gt 0) {
            $count.Records += $walk.Count
            $runs.Add(@{ Block = $number; First = $walk.First; Last = $walk.First + $walk.Count - 1; Count = $walk.Count })
        }
        $sameStart = $walk.Count -eq 0 -or $walk.First -eq $firstIdentifier
        # A walk ends at the free-space offset, bar in a chunk damaged or cut
        # (47,803 chunks read): short of it, records can lie past its end that
        # the header's ranges do not give, and EvtxECmd stops at those.
        $recordsEnd = [BitConverter]::ToUInt32($block, 48)
        $sameCount = $byNumber -eq $byIdentifier -and $walk.Count -eq $byIdentifier
        if ($sameCount -and $sameStart -and $walk.End -eq $recordsEnd) { continue }
        $chunkOffset = Format-Count (4096 + [long]$number * $blockLength)
        if ($sameCount -and $sameStart) {
            $problem = 'the chunk at offset {0} gives {1} as the end of its records, a walk of them ends at {2}' -f
                $chunkOffset, (Format-Count $recordsEnd), (Format-Count $walk.End)
        } else {
            $problem = 'the chunk at offset {0} holds {1} records by its record numbers, {2} by its identifiers and {3} by a walk of them' -f
                $chunkOffset, $byNumber, $byIdentifier, $walk.Count
        }
        if (-not $sameStart) { $problem += ', which starts at another identifier than its header gives' }
        $endsInHeader = $takenAsCut -and $walk.Count -eq 0 -and (Get-UsedLength -Block $block) -le 512
        $endsInRecord = $takenAsCut -and $walk.DataEnds -and $sameStart -and $byNumber -eq $byIdentifier -and $walk.Count -lt $byIdentifier
        if ($endsInHeader -or $endsInRecord) { $cutBlockProblem = $problem } else { $problems.Add($problem) }
        $cutInRecord = $endsInRecord
    }
    $count.CutInRecord = $cutInRecord -and $null -ne $cutBlockProblem
    # Not excused by a sign: nothing of it was read, and a log wiped behind
    # its header shows the same one.
    if ($signedChunks -eq 0 -and -not $Cut) { $problems.Add('it holds no chunk of records') }

    # In order of identifier, not of place: a log that wrapped steps back
    # once in the file, and can start past 1 (inferred). A cut of one leaves
    # a gap between the last chunk held and the chunk in the first block
    # (inferred, lab, Windows 11 25H2, cuts between chunks); no other gap is
    # known to be normal, a resized log's included (not held).
    $lastBlock = -1
    if ($runs.Count -gt 0) { $lastBlock = $runs[$runs.Count - 1].Block }
    $count.Runs = @($runs | Sort-Object -Property { $_.First })
    for ($i = 1; $i -lt $count.Runs.Count; $i++) {
        $before = $count.Runs[$i - 1]
        $after = $count.Runs[$i]
        if ($after.First -eq $before.Last + 1) { continue }
        if ($takenAsCut -and $before.Block -eq $lastBlock -and $after.Block -eq 0 -and $after.First -gt $before.Last) { continue }
        $problems.Add(('its records'' identifiers do not run on: {0} comes after {1}' -f $after.First, $before.Last))
    }
    return $count
}

function Test-ChunkSignature {
    # Whether a block starts as a chunk. Pure.
    param([byte[]]$Block)
    return [string]::Equals([System.Text.Encoding]::ASCII.GetString($Block, 0, 8), "ElfChnk`0", [StringComparison]::Ordinal)
}

function Get-CutSign {
    # What of an event log shows that it may be cut, a line each (ADR 0002).
    # Below its maximum size a whole log has a multiple of 16 blocks, or one
    # more; at it, whatever number the maximum gives, so another length is a
    # sign only where the header does not show the log whole (the knowledge
    # base, inferred). -Header: the file's first 4,096 bytes. Pure.
    param([byte[]]$Header, [int]$SignedChunks, [long]$Length)
    $countedByHeader = [BitConverter]::ToUInt16($Header, 42)
    if ($countedByHeader -gt $SignedChunks) {
        'its header counts {0} chunks, {1} are held with their signature' -f $countedByHeader, $SignedChunks
    }
    if (Test-HeaderShowsWholeLog -Header $Header -SignedChunks $SignedChunks -Length $Length) { return }
    $lengthOver = ($Length - 4096) % (16 * 65536)
    if ($lengthOver -ne 0 -and $lengthOver -ne 65536) { 'neither its length, {0} bytes, nor its header shows it whole' -f (Format-Count $Length) }
}

function Test-HeaderShowsWholeLog {
    # Whether an event log's header shows that no chunk was cut from its end.
    # It must count every block of the file, each a chunk with its signature,
    # and either not be marked in use or be that of a log that had wrapped, its
    # first chunk's number above its last's. Inferred (the knowledge base); not
    # tested: a header written anew after a cut, and a maximum size raised after
    # the wrap. $false does not show a cut: a log can wrap after its header was
    # written. Pure.
    param([byte[]]$Header, [int]$SignedChunks, [long]$Length)
    $blocks = ($Length - 4096) / 65536
    if ($SignedChunks -ne $blocks -or [BitConverter]::ToUInt16($Header, 42) -ne $blocks) { return $false }
    $inUse = ([BitConverter]::ToUInt32($Header, 120) -band 1) -ne 0
    $wrapped = [BitConverter]::ToUInt64($Header, 8) -gt [BitConverter]::ToUInt64($Header, 16)
    return $wrapped -or -not $inUse
}

function Read-LogBlock {
    # Fills a block from a stream at -Offset, zeros after the stream's end.
    param([System.IO.Stream]$Stream, [long]$Offset, [byte[]]$Block)
    [Array]::Clear($Block, 0, $Block.Length)
    $Stream.Position = $Offset
    $filled = 0
    while ($filled -lt $Block.Length -and ($bytesRead = $Stream.Read($Block, $filled, $Block.Length - $filled)) -gt 0) { $filled += $bytesRead }
}

function Get-ConsolePathPattern {
    # The pattern of what a console can give for a path with characters outside
    # ASCII: each run of them any text that ends no folder (Find-ConsolePath).
    # Pure.
    param([string]$Path)
    return [regex]::Replace([regex]::Escape($Path), '[^\x00-\x7f]+', '[^\\/:*"<>|\x00-\x1f]+')
}

function Find-ConsolePath {
    # The path a console line names, of those with characters outside ASCII
    # (-Patterns: a pattern by path); $null where none fits, or more than one.
    # A tool writes in the code page of its console, and gives a character
    # that one lacks as '?' or another (the knowledge base,
    # inferred from runs of EvtxECmd 2026.11.0 on Windows 11 25H2, no other
    # code page tried), so what stands for them is not compared, only that
    # it ends no folder. Pure.
    param([string]$Line, [hashtable]$Patterns, [string]$Before = '', [string]$After = '')
    $found = @(foreach ($path in $Patterns.Keys) { if ($Line -cmatch ($Before + $Patterns[$path] + $After)) { $path } })
    if ($found.Count -eq 1) { return $found[0] }
    return $null
}

function ConvertFrom-EventLogConsole {
    # What one EvtxECmd process's console shows: @{ Logs; Problems }. Logs:
    # by each path given (-Paths), its number of 'counts' lines, its records
    # included, its errors, the events dropped at it; the records found in it,
    # hidden ones among them, the hidden and the recovered; its first and last
    # time in the form of the tools' JSON, $null where not given; and its lines
    # not known, by their number and the first. Problems: the lines not known
    # that name no log, and a count of files that is not the number given.
    # A line belongs to the log it names (by its path as given, else by
    # Find-ConsolePath), else to the one in hand. Pure.
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseLiteralInitializerForHashtable', '',
        Justification = 'Paths are told apart by letter case: an ordinal comparer, which @{} has not.')]
    param([string[]]$Lines, [string[]]$Paths, [object[]]$Patterns)
    $unsurePaths = New-Object hashtable -ArgumentList ([System.StringComparer]::Ordinal)
    foreach ($path in $Paths) {
        if ($path -cmatch '[^\x00-\x7f]') { $unsurePaths[$path] = Get-ConsolePathPattern -Path $path }
    }
    $console = @{
        Logs     = New-Object 'System.Collections.Generic.Dictionary[string,object]' -ArgumentList ([System.StringComparer]::Ordinal)
        Problems = New-Object 'System.Collections.Generic.List[string]'
    }
    foreach ($path in $Paths) {
        $console.Logs.Add($path, @{ Counts = 0; Included = [long]0; Errors = [long]0; Dropped = [long]0; Found = $null; Hidden = [long]0; Recovered = $null
                FirstTimeText = $null; LastTimeText = $null; NotKnown = 0; FirstNotKnown = $null })
    }
    $log = $null
    $droppedBefore = [long]0
    $filesLines = 0
    foreach ($line in $Lines) {
        if ($line -eq '') { continue }
        $shows = $null
        foreach ($pattern in $Patterns) { if ($line -cmatch $pattern['Pattern']) { $shows = $pattern['Shows']; break } }
        if ($shows -eq 'no loss') { continue }
        if ($shows -eq 'a log') {
            $log = $null
            $path = $Matches['path']
            if (-not $console.Logs.ContainsKey($path)) { $path = Find-ConsolePath -Line $path -Patterns $unsurePaths -Before '^' -After '$' }
            if ($null -ne $path) { $log = $console.Logs[$path]; continue }
        } elseif ($shows -eq 'counts' -and $null -ne $log) {
            $log.Counts++
            $log.Included = [long]$Matches['included'].Replace(',', '')
            $log.Errors = [long]$Matches['errors'].Replace(',', '')
            $dropped = [long]$Matches['dropped'].Replace(',', '')
            $log.Dropped = $dropped - $droppedBefore
            $droppedBefore = $dropped
            continue
        } elseif ($shows -cin @('records found', 'records recovered', 'first time', 'last time', 'a hidden record')) {
            # Of a log not given: its 'counts' line is the one problem.
            if ($null -eq $log) { continue }
            # A time is that of a record's header (the knowledge base, by its code).
            if ($shows -ceq 'a hidden record') { $log.Hidden++ }
            elseif ($Matches['records']) { $log[@{ 'records found' = 'Found'; 'records recovered' = 'Recovered' }[$shows]] = [long]$Matches['records'].Replace(',', '') }
            elseif ($Matches['day']) { $log[@{ 'first time' = 'FirstTimeText'; 'last time' = 'LastTimeText' }[$shows]] = '{0}T{1}Z' -f $Matches['day'], $Matches['time'] }
            continue
        } elseif ($shows -eq 'files') {
            $log = $null
            $filesLines++
            $files = [long]$Matches['files'].Replace(',', '')
            if ($files -ne $Paths.Count) { $console.Problems.Add(('event logs given: {0}, by EvtxECmd''s count: {1}' -f $Paths.Count, $files)) }
            continue
        }
        $named = $log
        $namedLength = 0
        if ($line.Contains('\\?\')) {
            foreach ($path in $Paths) {
                if ($path.Length -gt $namedLength -and $line.Contains($path)) { $named = $console.Logs[$path]; $namedLength = $path.Length }
            }
            if ($namedLength -eq 0) {
                $path = Find-ConsolePath -Line $line -Patterns $unsurePaths
                if ($null -ne $path) { $named = $console.Logs[$path] }
            }
        }
        # Quoted as inert text, and cut: the console is not kept.
        $quoted = $line -replace '[\x00-\x1f\x7f-\x9f]', '?'
        if ($quoted.Length -gt 200) { $quoted = $quoted.Substring(0, 200) + '...' }
        if ($null -eq $named) { $console.Problems.Add(('a console line of EvtxECmd''s that noctuary does not know: {0}' -f $quoted)); continue }
        $named.NotKnown++
        if ($null -eq $named.FirstNotKnown) { $named.FirstNotKnown = $quoted }
    }
    if ($filesLines -ne 1) { $console.Problems.Add(('console lines that give the number of event logs EvtxECmd read: {0}, 1 expected' -f $filesLines)) }
    return $console
}

function Add-EventLogOutcome {
    # Judges one event log's records by their totals (ADR 0009): those it holds
    # (-Count) against those EvtxECmd says it read, and those against the lines
    # written out for it (-FileOutput) and the records its filter dropped, by
    # its console (-ConsoleLog, $null where there is none). It counts a hidden
    # record among those read, and warns of each; -Count has none. A recovered
    # record is counted apart, dropped or not (the knowledge base, by its
    # code, and 146 logs read with the filter and without). Each live line must
    # be of a record its chunks show, once: RecordNumber is the identifier the
    # walk reads (inferred). Leaves in -FileOutput what the console gives of
    # the log as a whole. -Judgement: EvtxECmd's of the log, which gets each
    # text too; the caller adds it to the outcome's judgements.
    param([hashtable]$Outcome, [hashtable]$Count, [hashtable]$FileOutput, $ConsoleLog, [hashtable]$Judgement = (New-ToolJudgement -Tool 'EvtxECmd'))
    $Outcome.RecordsHeld = $Count.Records
    if (-not $Outcome.File.Decision.Cut) { foreach ($sign in $Count.CutSigns) { $Judgement.PartsRead.Add(('it may be cut: {0}' -f $sign)) } }
    foreach ($problem in $Count.Problems) { $Judgement.Problems.Add($problem) }
    foreach ($problem in $FileOutput.Problems) { $Judgement.Problems.Add(('line {0}' -f $problem)) }

    $counted = $null -ne $ConsoleLog -and $ConsoleLog.Counts -eq 1 -and $null -ne $ConsoleLog.Found -and $null -ne $ConsoleLog.Recovered
    # A record the file is cut in: read or not is known by the count alone.
    $cutRecordRead = $Count.CutInRecord
    if ($counted) {
        $recordsRead = $ConsoleLog.Found - $ConsoleLog.Hidden
        $cutRecordRead = $Count.CutInRecord -and $recordsRead -eq $Count.Records + 1
        if ($cutRecordRead) { $recordsRead-- }
        $FileOutput.Records = $recordsRead
        $FileOutput.LeftOutByEvent = $ConsoleLog.Dropped
        $FileOutput.FirstTimeText = $ConsoleLog.FirstTimeText
        $FileOutput.LastTimeText = $ConsoleLog.LastTimeText
        if ($recordsRead -lt $Count.Records) {
            $Judgement.Problems.Add(('records it holds, not read by EvtxECmd: {0} of {1}' -f (Format-Count ($Count.Records - $recordsRead)), (Format-Count $Count.Records)))
        } elseif ($recordsRead -gt $Count.Records) {
            $Judgement.Problems.Add(('records EvtxECmd read that its chunks do not show: {0}' -f (Format-Count ($recordsRead - $Count.Records))))
        }
    }

    # The chunks' runs of identifiers, in order, those that run on made one: a
    # sound log has one, whatever its number of chunks.
    $ranges = New-Object 'System.Collections.Generic.List[object]'
    foreach ($run in $Count.Runs) {
        if ($ranges.Count -gt 0 -and $ranges[$ranges.Count - 1].End -eq $run.First) { $ranges[$ranges.Count - 1].End += $run.Count }
        else { $ranges.Add(@{ First = $run.First; End = $run.First + $run.Count }) }
    }
    $FileOutput.NumbersHeld = $ranges
    $numbersOfNoRecord = New-Object 'System.Collections.Generic.List[long]'
    foreach ($number in $FileOutput.LiveNumbers) {
        $shown = $false
        foreach ($range in $ranges) { if ($number -ge $range.First -and $number -lt $range.End) { $shown = $true; break } }
        if (-not $shown) { $numbersOfNoRecord.Add($number) }
    }
    $linesOfNoRecord = $FileOutput.LiveLines - $FileOutput.LiveNumbers.Count + $numbersOfNoRecord.Count
    if ($cutRecordRead -and $linesOfNoRecord -eq 1 -and $numbersOfNoRecord.Count -eq 1) {
        # EvtxECmd reads the bytes missing from a record as zeros. It can write
        # such a record out with values empty, zero or cut short and no error:
        # this case. Or it drops it, by the event ID it then has, and no line
        # is there to leave out. Or it gives an error, which fails the file
        # below. The record's number, right each time, is the one no whole
        # record has (the knowledge base, inferred).
        $Outcome.CutRecordNumber = $numbersOfNoRecord[0]
        $Judgement.Notes.Add(('one line, with record number {0}, is of the record the file is cut in, and is left out: its values are not all the record''s own' -f $Outcome.CutRecordNumber))
    } elseif ($linesOfNoRecord -gt 0) {
        $Judgement.Problems.Add(('lines of no record its chunks show: {0}' -f (Format-Count $linesOfNoRecord)))
    }

    if (-not $counted) {
        $Judgement.Problems.Add('EvtxECmd''s console does not give its counts for it once')
    } else {
        if ($ConsoleLog.Included -ne $FileOutput.Lines) {
            $Judgement.Problems.Add(('records EvtxECmd counts as included: {0}, lines of it in its output: {1}' -f
                (Format-Count $ConsoleLog.Included), (Format-Count $FileOutput.Lines)))
        }
        # A record with an error can be in none of its other counts.
        if ($ConsoleLog.Errors -ne 0) { $Judgement.Problems.Add(('errors EvtxECmd counts: {0}' -f (Format-Count $ConsoleLog.Errors))) }
        elseif ($ConsoleLog.Included + $ConsoleLog.Dropped -ne $ConsoleLog.Found + $ConsoleLog.Recovered) {
            $Judgement.Problems.Add(('records EvtxECmd read or recovered: {0}, included or dropped by its counts: {1}' -f
                (Format-Count ($ConsoleLog.Found + $ConsoleLog.Recovered)), (Format-Count ($ConsoleLog.Included + $ConsoleLog.Dropped))))
        }
    }
    if ($null -ne $ConsoleLog -and $ConsoleLog.NotKnown -gt 0) {
        $Judgement.Problems.Add(('console lines of EvtxECmd''s that noctuary does not know: {0}, the first: {1}' -f
            (Format-Count $ConsoleLog.NotKnown), $ConsoleLog.FirstNotKnown))
    }
    Add-JudgementText -Outcome $Outcome -Judgement $Judgement
}

function Add-HiveOutcome {
    # Judges a hive by its reading, or a dirty one's two, as one: what RECmd
    # shows of each (Get-HiveReadingProblem) and what a dirty one's logs show
    # that it did not apply (Get-HiveLogPart). The number of values a hive
    # holds is not counted. With no reading there is no judgement, which
    # Complete-FileOutcome says. Pure but for -Outcome.
    param([hashtable]$Outcome, [object[]]$Readings)
    if ($Readings.Count -eq 0) { return }
    $judgement = New-ToolJudgement -Tool 'RECmd'
    foreach ($reading in $Readings) {
        foreach ($problem in $reading.Problems) { $judgement.Problems.Add($problem) }
        if ($null -ne $reading.Caveat) { $judgement.PartsRead.Add($reading.Caveat) }
        # What a plugin reports of both readings is said once.
        foreach ($part in $reading.LogParts) { if (-not $judgement.FileParts.Contains($part)) { $judgement.FileParts.Add($part) } }
    }
    if ($judgement.Problems.Count -eq 0) {
        if ($judgement.FileParts.Count -eq 0) { $judgement.Pass = 'RECmd reported no damage' }
        # Of a hive with a problem the same lines can be of damage inside it.
        if (@($Readings | Where-Object { $_.DataAfter }).Count -gt 0) {
            $judgement.Notes.Add('RECmd found data after the length the hive''s header gives, and did not read it')
        }
    }
    Add-ToolJudgement -Outcome $Outcome -Judgement $judgement
}

function Add-StagingOutcome {
    # What staging left of a file: not staged is a problem; a part read by its
    # lengths (Test-PartRead) or not needed, a part read. A side file's goes to its main file's outcome, -Prefix
    # naming it.
    param([hashtable]$Outcome, [hashtable]$File, [string]$Prefix = '')
    if ($File.How -eq 'not needed') {
        $Outcome.PartsRead.Add(('{0}not read: {1}' -f $Prefix, $File.Reason))
    } elseif ($null -eq $File.ReadPath) {
        $Outcome.Problems.Add(('{0}not read: {1}' -f $Prefix, $File.Reason))
    } elseif (Test-PartRead -Decision $File.Decision) {
        $Outcome.PartsRead.Add(('{0}{1}' -f $Prefix, $File.Reason))
    }
}

function Add-EventLogOutputOutcome {
    # Judges the event logs one EvtxECmd process read. What is wrong with
    # the process or its output goes to the log it was given, or, of several,
    # to -RunProblems. -OutcomeByPath: the outcomes by ReadPath.
    param([hashtable]$Output, $OutcomeByPath, [System.Collections.Generic.List[string]]$RunProblems)
    $shared = New-Object 'System.Collections.Generic.List[string]'
    foreach ($problem in $Output.Problems) { $shared.Add($problem) }
    if ($Output.Unplaced.Count -gt 0) { $shared.Add(('lines put to no event log: {0}, the first: line {1}' -f (Format-Count $Output.Unplaced.Count), $Output.Unplaced[0])) }
    if ($Output.TimesNotRead -gt 0) { $shared.Add(('records kept, their time not in the form tested: {0}' -f (Format-Count $Output.TimesNotRead))) }
    $paths = @($Output.FileOutputs | ForEach-Object { $_.File.ReadPath })
    $lines = @()
    if ($Output.ToolRun.Outcome -ne 'not started') {
        if ($Output.ToolRun.ConsoleComplete -ne $true) { $shared.Add('EvtxECmd''s console was not copied whole') }
        try {
            # The code page of noctuary's own console, which the tool's hidden
            # one has too unless a user changed the first (Find-ConsolePath).
            $lines = @(foreach ($path in @($Output.ToolRun.StandardOutputPath, $Output.ToolRun.StandardErrorPath)) { [System.IO.File]::ReadAllLines($path, [Console]::OutputEncoding) })
        } catch {
            $shared.Add(('EvtxECmd''s console could not be read: {0}' -f (Get-ErrorMessage $_.Exception)))
        }
    }
    $console = ConvertFrom-EventLogConsole -Lines $lines -Paths $paths -Patterns $EventLogConsoleLines
    foreach ($problem in $console.Problems) { $shared.Add($problem) }
    foreach ($fileOutput in $Output.FileOutputs) {
        $outcome = $OutcomeByPath[$fileOutput.File.ReadPath]
        $judgement = New-ToolJudgement -Tool 'EvtxECmd'
        $besideRecords = New-ToolJudgement -Tool 'EvtxECmd'   # what is wrong beside its records, given after them
        try {
            $stream = [System.IO.File]::Open($fileOutput.File.ReadPath, [System.IO.FileMode]::Open, [System.IO.FileAccess]::Read, [System.IO.FileShare]::Read)
            try { $count = Measure-EventLogRecord -Stream $stream -Cut $fileOutput.File.Decision.Cut } finally { $stream.Dispose() }
            Add-EventLogOutcome -Outcome $outcome -Count $count -FileOutput $fileOutput -ConsoleLog $console.Logs[$fileOutput.File.ReadPath] -Judgement $judgement
        } catch {
            $besideRecords.Problems.Add(('its records could not be counted: {0}' -f (Get-ErrorMessage $_.Exception)))
        }
        $fileOutput.LiveNumbers = $null   # read for the last time: up to one number a record
        if ($paths.Count -eq 1) { foreach ($problem in $shared) { $besideRecords.Problems.Add($problem) } }
        Add-JudgementText -Outcome $outcome -Judgement $besideRecords
        foreach ($problem in $besideRecords.Problems) { $judgement.Problems.Add($problem) }
        if ($judgement.Problems.Count -eq 0) { $judgement.Pass = 'records held: {0}, each read' -f (Format-Count $outcome.RecordsHeld) }
        # Its texts are in the outcome already.
        $outcome.Judgements.Add($judgement)
        $outcome.JudgedBy.Add($judgement.Tool)
    }
    if ($paths.Count -ne 1) { foreach ($problem in $shared) { $RunProblems.Add(('{0}: {1}' -f $Output.OutputFile, $problem)) } }
}

function Remove-CutRecord {
    # Takes the record a cut event log ends in out of $Run.EventRecords,
    # and out of its log's other channel (New-EventLogOutput): values that may
    # not be the record's own are never shown as if they were (ADR 0002). Its
    # line is the last of its log's (the knowledge base, inferred),
    # so a channel it was the first to name is named by no other.
    # The log's first and last time are left: EvtxECmd takes them from the
    # records' headers, and gives a record cut inside its header no line (the
    # knowledge base, by its code; inferred).
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '',
        Justification = 'Changes records in memory; nothing outside them.')]
    param([hashtable]$Run, [hashtable]$Outcome)
    for ($i = $Run.EventRecords.Count - 1; $i -ge 0; $i--) {
        $record = $Run.EventRecords[$i]
        if (-not [object]::ReferenceEquals($record.File, $Outcome.File) -or $record.Values['RecordNumber'] -ne $Outcome.CutRecordNumber) { continue }
        if ($record.Values.ContainsKey('Recovered') -or $record.Values['HiddenRecord']) { continue }
        $Run.EventRecords.RemoveAt($i)
        foreach ($fileOutput in @($Run.EventLogOutputs | ForEach-Object { $_.FileOutputs })) {
            if ([object]::ReferenceEquals($fileOutput.File, $Outcome.File)) { $fileOutput.Kept-- }
        }
    }
    foreach ($fileOutput in @($Run.EventLogOutputs | ForEach-Object { $_.FileOutputs })) {
        if (-not [object]::ReferenceEquals($fileOutput.File, $Outcome.File)) { continue }
        if ($fileOutput.OtherChannelLiveLine -eq $fileOutput.LiveLines) { $fileOutput.HoldsOtherChannel = $false }
    }
}

function Format-FileOutcome {
    # The run log's lines on one file: its status and path, then what it
    # rests on, the first -ProblemsShown of its problems and, past them, the
    # first of each kind not named yet: the Warnings group the files by kind
    # and leave the other files' names to run.log (Group-FileReason). Pure.
    param([hashtable]$Outcome, [int]$ProblemsShown)
    '{0}  {1}' -f $Outcome.Status, $Outcome.File.InputPath
    if ($Outcome.Status -eq 'PASS') { foreach ($judgement in $Outcome.Judgements) { if ($null -ne $judgement.Pass) { $judgement.Pass } } }
    elseif ($null -ne $Outcome.RecordsHeld) { 'records found in it: {0}' -f (Format-Count $Outcome.RecordsHeld) }
    $kinds = @{}
    $named = 0
    foreach ($problem in $Outcome.Problems) {
        $kind = Get-ReasonKind -Reason $problem
        if ($named -ge $ProblemsShown -and $kinds.ContainsKey($kind)) { continue }
        $kinds[$kind] = $true
        $named++
        'problem: {0}' -f $problem
    }
    if ($Outcome.Problems.Count -gt $named) { 'and {0} more' -f (Format-Count ($Outcome.Problems.Count - $named)) }
    foreach ($part in $Outcome.PartsRead) { 'part read: {0}' -f $part }
    foreach ($note in $Outcome.Notes) { 'note: {0}' -f $note }
    foreach ($text in $Outcome.Logged) { 'not graded: {0}' -f $text }
}

function Invoke-ProcessingCheck {
    # The step 'judging the processing': each file a tool is run for gets one
    # outcome, made of what each of its tools shows of it, and Processing's
    # status is the worst of them, FAIL too where something failed that is put
    # to no one file. With no file to judge it is a FAIL: nothing was read that
    # a pass could rest on. An input with none to read stops the run before
    # (Invoke-FileChoice). With files, but none judged (Test-FileJudged), it is
    # 'not judged', which Get-ProcessingGrade makes a FAIL.
    param([hashtable]$Run)
    $runProblems = New-Object 'System.Collections.Generic.List[string]'
    $outcomes = New-Object 'System.Collections.Generic.List[object]'
    $outcomeByFile = New-Object 'System.Collections.Generic.Dictionary[object,object]'   # by the record itself: two files can share an InputPath
    $logOutcomeByPath = New-Object 'System.Collections.Generic.Dictionary[string,object]' -ArgumentList ([System.StringComparer]::Ordinal)
    foreach ($file in @($Run.FilesToRead | Where-Object { $null -eq $_.Main })) {
        $outcome = New-FileOutcome -File $file
        $outcomes.Add($outcome)
        $outcomeByFile.Add($file, $outcome)
        Add-StagingOutcome -Outcome $outcome -File $file
        if ($null -eq $file.ReadPath) { continue }
        if ($file.Role -eq 'event log') { $logOutcomeByPath.Add($file.ReadPath, $outcome) }
        else { Add-HiveOutcome -Outcome $outcome -Readings @($Run.HiveReadings | Where-Object { [object]::ReferenceEquals($_.File, $file) }) }
    }
    foreach ($file in @($Run.FilesToRead | Where-Object { $null -ne $_.Main })) {
        Add-StagingOutcome -Outcome $outcomeByFile[$file.Main] -File $file -Prefix ('its {0} {1}: ' -f (Get-FileRole -Name $file.Role)['Called'], $file.InputPath)
    }
    $elapsed = [System.Diagnostics.Stopwatch]::StartNew()
    foreach ($output in $Run.EventLogOutputs) { Add-EventLogOutputOutcome -Output $output -OutcomeByPath $logOutcomeByPath -RunProblems $runProblems }
    $elapsed.Stop()
    foreach ($outcome in $logOutcomeByPath.Values) {
        if ($null -ne $outcome.CutRecordNumber) { Remove-CutRecord -Run $Run -Outcome $outcome }
    }
    foreach ($toolJudgement in $Run.ToolJudgements) { Add-ToolJudgement -Outcome $outcomeByFile[$toolJudgement.File] -Judgement $toolJudgement.Judgement }
    foreach ($problem in $Run.ToolProblems) { $runProblems.Add($problem) }
    foreach ($folder in $Run.Intake.Unlisted) { $runProblems.Add(('a folder that could not be listed, so a file to read may be in it: {0}' -f $folder)) }
    if ($outcomes.Count -eq 0) { $runProblems.Add('the input holds no file that a tool is run for') }

    $counts = @{ 'PASS' = 0; 'not read' = 0; 'WARN' = 0; 'FAIL' = 0 }
    foreach ($outcome in $outcomes) {
        Complete-FileOutcome -Outcome $outcome
        $counts[$outcome.Status]++
        Write-RunLogField 'File' (@(Format-FileOutcome -Outcome $outcome -ProblemsShown $ProcessingProblemsShown) -join "`n")
    }
    $status = Get-ProcessingStatus -Problems ($counts['FAIL'] + $runProblems.Count) -PartsRead $counts['WARN']
    if ($status -ceq 'PASS' -and @($outcomes | Where-Object { Test-FileJudged -Outcome $_ }).Count -eq 0) { $status = 'not judged' }
    $lines = @($status, ('files: {0}' -f (Format-Count $outcomes.Count))) + @(Format-StatusCount -Counts $counts)
    foreach ($problem in $runProblems) { $lines += 'problem: {0}' -f $problem }
    $leftOut = [long]0
    foreach ($output in $Run.EventLogOutputs) { foreach ($fileOutput in $output.FileOutputs) { $leftOut += $fileOutput.LeftOutByEvent } }
    $lines += 'records EvtxECmd left out, of no event noctuary reads: {0}' -f (Format-Count $leftOut)
    $lines += 'event logs counted and judged in {0} s' -f $elapsed.Elapsed.TotalSeconds.ToString('0.0', [Globalization.CultureInfo]::InvariantCulture)
    Write-RunLogField 'Processing' ($lines -join "`n")
    $Run.FileOutcomes = $outcomes
    $Run.ProcessingProblems = $runProblems
    $Run.ProcessingStatus = $status
}
