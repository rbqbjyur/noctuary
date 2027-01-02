# SPDX-License-Identifier: 0BSD
# Copyright (C) 2026 by outis
#
# Functions of noctuary, read by noctuary.ps1; not a script to run.

# Change 1-recmd: the hives read with RECmd, one process a hive, by
# noctuary's own batch file. A hive whose logs were applied is read again as
# the hive file alone, and the two readings are made one. What a plugin of
# RECmd's reads is taken from the file the plugin writes: the row RECmd's own
# output has for it gives the last write of another key.

# Change t-recmd-system.
# The kinds of hive RECmd is given, by file name; the first row that matches
# is the hive's (Get-HiveKind):
#   NamePattern - the file's whole name, a regular expression, letter case
#                 aside
#   HiveType    - the word RECmd's output has for the kind; its batch file's
#                 can be another ($HiveBatchFileName)
#   HoldsRuns   - whether a program's run, a look-up of one, or what a user
#                 opened or chose comes from it: of a dirty one, what its transaction logs show that
#                 RECmd did not apply is then a part read. The latest runs can
#                 be in the logs alone: of four dirty SYSTEM hives read with
#                 and without them, 7 to 21 of the 41 to 65 BAM values
#                 differed, and no host fact (the project's own measure)
$HiveKinds = @(
    @{ NamePattern = '^SYSTEM$'; HiveType = 'System'; HoldsRuns = $true }
    @{ NamePattern = '^SOFTWARE$'; HiveType = 'Software'; HoldsRuns = $false }
    @{ NamePattern = '^SECURITY$'; HiveType = 'Security'; HoldsRuns = $false }
    @{ NamePattern = '^NTUSER\.DAT$'; HiveType = 'NtUser'; HoldsRuns = $true }
    @{ NamePattern = '^UsrClass\.dat$'; HiveType = 'UsrClass'; HoldsRuns = $true }
    @{ NamePattern = '^User\.dat$'; HiveType = 'User'; HoldsRuns = $true }   # a packaged program's own
)

# The facts whose values are dated by their key's last write alone, so that two
# readings of a hive with another last write hold two states of them.
$KeyTimedFacts = @('RunMRU', 'RecentDocs', 'TypedPaths', 'WordWheelQuery', 'Reading Locations', 'Paint Recent File List', 'MountPoints2')

# The facts whose values are read and kept, and make no row in this build: they
# are counted as such (Add-RowlessValueCount). A fact goes from here to
# $RecordUses once a reader makes rows of it.
$FactsWithNoRow = @('recent items', 'Paint Recent File List') + @(
    # Of USB storage.
    'USB devices', 'USB disks', 'SCSI devices', 'storage volumes', 'device times', 'disk IDs', 'MountedDevices', 'portable devices', 'EMDMgmt', 'MountPoints2'
) + @(
    # Of autostart entries.
    'Run keys', 'StartupApproved', 'Winlogon', 'Active Setup', 'Load and Run', 'logon script', 'policy scripts'
)

# A plugin's error line as the Warnings have it: the plugin, and what it says. It
# caught the error and went on, so the rows it gave and those of the other entries
# stay; what it did not read can be nothing the key still holds: a deleted value,
# which --recover true adds, gives such a line too (the knowledge base, inferred).
$PluginErrorText = 'RECmd''s plugin {0} could not read something in the hive; its other rows and all other values stand. It reports: {1}'

function Get-HiveArgument {
    # RECmd's arguments for one hive. --nl true: a dirty hive with no log
    # beside it is read as it is, where RECmd would refuse it; one with its
    # logs beside it is replayed all the same (the knowledge base,
    # inferred). --recover true: deleted keys and values too. Pure.
    param([string]$HivePath, [string]$BatchPath, [string]$OutputPath)
    $split = $OutputPath.LastIndexOf('\')
    return @('-f', $HivePath, '--bn', $BatchPath, '--json', $OutputPath.Substring(0, $split), '--jsonf', $OutputPath.Substring($split + 1),
        '--nl', 'true', '--recover', 'true', '--co', 'false')
}

function ConvertFrom-HiveConsole {
    # What RECmd's console lines show of the one hive it was given: how many
    # lines show each thing ($HiveConsoleLines), the counts, the log names, the
    # number of the first entry applied (First) and the sequence number after a
    # replay they hold, where it stopped and the
    # bytes it read, what is wrong with those (Get-HiveLengthProblem, which
    # -BinsEnd is for), its plugins' errors, and the lines not known. Pure.
    param($Lines, [object[]]$Patterns, $BinsEnd = $null)
    $console = @{ Shown = @{}; Rows = $null; Hives = $null; LogsApplied = $null; First = $null; Sequence = $null; StopsAt = $null; BytesRead = $null; LengthProblem = $null; PluginErrors = @(); NotKnown = @() }
    foreach ($pattern in $Patterns) { $console.Shown[$pattern['Shows']] = 0 }
    $console.NotKnown = @(foreach ($line in $Lines) {
        $known = $line -eq ''
        foreach ($pattern in $Patterns) {
            if ($line -cmatch $pattern['Pattern']) {
                $known = $true
                $console.Shown[$pattern['Shows']]++
                if ($Matches.ContainsKey('rows')) {
                    $console.Rows = [long]($Matches['rows'].Replace(',', ''))
                    $console.Hives = [long]($Matches['hives'].Replace(',', ''))
                }
                if ($Matches.ContainsKey('first')) {
                    $first = [long]($Matches['first'].Replace(',', ''))
                    if ($null -eq $console.First -or $first -lt $console.First) { $console.First = $first }
                }
                if ($Matches.ContainsKey('logs')) { $console.LogsApplied = $Matches['logs'] }
                if ($Matches.ContainsKey('sequence') -and $null -eq $console.Sequence) { $console.Sequence = [Convert]::ToInt64($Matches['sequence'], 16) }
                if ($Matches.ContainsKey('stop')) { $console.StopsAt = [Convert]::ToInt64($Matches['stop'], 16) }
                if ($Matches.ContainsKey('plugin')) { $console.PluginErrors += $PluginErrorText -f $Matches['plugin'], (ConvertTo-QuotedConsoleLine -Line $Matches['errors']) }
                if ($Matches.ContainsKey('read')) { $console.BytesRead = [Convert]::ToInt64($Matches['read'], 16) }
            }
        }
        if (-not $known) { $line }
    })
    $console.LengthProblem = Get-HiveLengthProblem -Console $console -BinsEnd $BinsEnd -Patterns $Patterns
    return $console
}

function Read-HiveBinsEnd {
    # Where a hive's bins end, a long: 4,096 bytes and the length its header
    # gives at offset 40 (the knowledge base; after that there can
    # be padding or remnants), but only where the bins, followed from the
    # first by the size at offset 8 of each, reach that very offset. $null
    # where they do not, as with a page of size 0 among them, which RECmd steps
    # over and counts as read, or where the file cannot be read.
    param([string]$HivePath)
    try {
        $stream = [System.IO.File]::Open($HivePath, [System.IO.FileMode]::Open, [System.IO.FileAccess]::Read, [System.IO.FileShare]::Read)
    } catch [System.IO.IOException], [System.UnauthorizedAccessException] {
        return $null
    }
    try {
        $reader = New-Object System.IO.BinaryReader -ArgumentList $stream
        $header = $reader.ReadBytes(44)
        if ($header.Length -lt 44) { return $null }
        $end = 4096 + [long][BitConverter]::ToUInt32($header, 40)
        $position = [long]4096
        while ($position -lt $end) {
            $stream.Position = $position
            $bin = $reader.ReadBytes(12)
            if ($bin.Length -lt 12 -or [System.Text.Encoding]::ASCII.GetString($bin, 0, 4) -cne 'hbin') { return $null }
            $size = [long][BitConverter]::ToUInt32($bin, 8)
            if ($size -eq 0) { return $null }
            $position += $size
        }
        if ($position -eq $end) { return $end }
        return $null
    } finally {
        $stream.Dispose()
    }
}

function Get-HiveLengthProblem {
    # What is wrong where RECmd says that the bytes it read are not the length
    # in the hive's header; $null where it does not say so, or where all of
    # the hive's bins were read all the same. RECmd counts each page of size 0 it
    # steps over, so of a hive with such pages after its last bin it reads
    # more than the header gives (its code; run on one hive). That is so only
    # where the end of the bins is known (-BinsEnd, Read-HiveBinsEnd), and it
    # stopped there or after it, and read as many bytes as there are up to
    # its stop: fewer, and a bin was not read whole. Never of a dirty hive:
    # after a replay the header RECmd goes by is not the hive file's. Pure.
    param([hashtable]$Console, $BinsEnd, [object[]]$Patterns)
    if ($Console.Shown['bytes read not the length'] -eq 0) { return $null }
    $dirty = $Console.Shown['sequence numbers differ'] -gt 0 -or
        @($Patterns | Where-Object { $null -ne $_['Reading'] -and $Console.Shown[$_['Shows']] -gt 0 }).Count -gt 0
    if (-not $dirty -and $null -ne $BinsEnd -and $null -ne $Console.StopsAt -and $Console.StopsAt -ge $BinsEnd -and
        $Console.BytesRead -eq $Console.StopsAt) { return $null }
    $offsets = @(foreach ($offset in @($Console.BytesRead, $Console.StopsAt, $BinsEnd)) {
        if ($null -eq $offset) { 'not known' } else { '0x{0:X}' -f $offset }
    })
    return ('the bytes RECmd read are not the length in the hive''s header, so part of the hive may not be read: read {0}, stopped at {1}, the end of its bins {2}' -f $offsets)
}

function Get-HiveKind {
    # RECmd's word for the kind of hive a file name stands for ($HiveKinds);
    # $null for a name no row has. Pure.
    param([string]$Name)
    foreach ($kind in $HiveKinds) { if ($Name -match $kind['NamePattern']) { return $kind['HiveType'] } }
    return $null
}

function Get-HiveLogLastEntry {
    # The highest sequence number of a transaction log's entries, a long; $null
    # where it has none. The entries follow one another from offset 512, each
    # with its mark, its size at 4 and its number at 12; what stands after the
    # newest can only be older, so the last one read need not be the highest.
    # One that runs past the log's end counts, since what it changed is not
    # applied; one of which fewer than 16 bytes are left does not.
    param([System.IO.Stream]$Stream)
    $last = $null
    $reader = New-Object System.IO.BinaryReader -ArgumentList $Stream   # not closed: the stream is the caller's
    $position = [long]512
    while ($position + 16 -le $Stream.Length) {
        $Stream.Position = $position
        $head = $reader.ReadBytes(16)
        $size = [BitConverter]::ToUInt32($head, 4)
        if ([System.Text.Encoding]::ASCII.GetString($head, 0, 4) -cne 'HvLE' -or $size -lt 16) { break }
        $number = [long][BitConverter]::ToUInt32($head, 12)
        if ($null -eq $last -or $number -gt $last) { $last = $number }
        $position += $size
    }
    return $last
}

function Read-HiveOwnNumber {
    # A hive file's own sequence number, its secondary one (4 bytes at offset 8
    # of its header; the knowledge base), a long: a replay needs the log entries
    # from that number on. Throws where the file cannot be read or is shorter.
    param([string]$HivePath)
    $stream = [System.IO.File]::Open($HivePath, [System.IO.FileMode]::Open, [System.IO.FileAccess]::Read, [System.IO.FileShare]::Read)
    try {
        $header = (New-Object System.IO.BinaryReader -ArgumentList $stream).ReadBytes(12)
    } finally {
        $stream.Dispose()
    }
    if ($header.Length -lt 12) { throw 'the hive is shorter than its header' }
    return [long][BitConverter]::ToUInt32($header, 8)
}

function Get-HiveLogPart {
    # What a dirty hive's logs show that was not applied, or cannot be known
    # to have been, a part read each; nothing where the hive was not dirty,
    # nor where no log holds a byte, which its state's own caveat says.
    # -Reading: its state; -Shown: what RECmd's lines show; -Sequence: the
    # hive's sequence number after the replay, $null where no line gives it;
    # -First: that of the first entry applied, $null likewise; -Logs:
    # Read-HiveLog's.
    # A log that is not there is no sign of a loss where the hive is not dirty: 11
    # of 28 hives of packaged programs were collected with no .LOG2, each clean and
    # its .LOG2 of 0 bytes in the $MFT (the knowledge base, inferred). Of a dirty
    # one the same holds, in the input or not, only where the collector lists the
    # log with 0 bytes, so that it held no later entry as its size was read, and
    # the other log was applied from the hive's own number on, so that no earlier
    # one is missing (there, inferred). Neither alone shows it.
    # That no log holds an entry above that number does not show the logs
    # whole, and nothing here says so. Pure.
    param([string]$Reading, [hashtable]$Shown, $Sequence, $First, [object[]]$Logs)
    if (@('replayed', 'unreplayed') -cnotcontains $Reading) { return }
    if (@($Logs | Where-Object { $_.Length -gt 0 }).Count -eq 0) { return }
    foreach ($ending in @('.LOG1', '.LOG2')) {
        $ofEnding = @($Logs | Where-Object { $_.Name.EndsWith($ending, [StringComparison]::OrdinalIgnoreCase) })
        if ($null -ne $First -and @($ofEnding | Where-Object { $_['OtherBeginsAt'] -eq $First }).Count -gt 0) { continue }
        if ($ofEnding.Count -eq 0 -or $ofEnding[0]['InInput'] -eq $false) { 'its {0} is not in the input' -f $ending }
        elseif ($ofEnding[0].Length -eq 0) { 'its {0} is empty' -f $ending }
    }
    if ($Reading -cne 'replayed') { return }
    $above = @($Logs | Where-Object { $null -ne $Sequence -and $null -ne $_.LastEntry -and $_.LastEntry -gt $Sequence })
    if ($above.Count -gt 0 -or $Shown['log not after the last'] -gt 0) { 'its transaction logs hold entries that were not applied' }
    elseif ($Shown['log with no entries'] -gt 0) { 'one of its transaction logs gave no entry to apply' }
}

function Read-HiveLog {
    # A hive's transaction logs as staged, as Get-HiveLogPart takes them, from
    # their records (-Files) and the hive's (-Hive): @{ Name; Length; LastEntry;
    # InInput; OtherBeginsAt }. One that was not staged has no length: staging
    # has said why. One that the collector lists with 0 bytes has
    # OtherBeginsAt, the number the other log's entries must begin at for
    # nothing to be missing, and is given where it is not in the input too
    # (InInput $false). Throws where a log, or a hive looked at for that
    # number, cannot be read.
    param([object[]]$Files, [hashtable]$Hive)
    $listedEmpty = @($Hive['LogsListedEmpty'] | Where-Object { $null -ne $_ })
    $ownNumber = $null
    if ($listedEmpty.Count -gt 0) { $ownNumber = Read-HiveOwnNumber -HivePath $Hive.ReadPath }
    $notInInput = $listedEmpty
    foreach ($file in $Files) {
        $log = @{ Name = $file.InputPath.Substring($file.InputPath.LastIndexOfAny('/\'.ToCharArray()) + 1); Length = $null; LastEntry = $null
            InInput = $true; OtherBeginsAt = $null }
        $ending = [System.IO.Path]::GetExtension($log.Name)
        if ($listedEmpty -contains $ending) { $log.OtherBeginsAt = $ownNumber }
        $notInInput = @($notInInput | Where-Object { $_ -ne $ending })
        if ($null -ne $file.ReadPath) {
            $stream = [System.IO.File]::Open($file.ReadPath, [System.IO.FileMode]::Open, [System.IO.FileAccess]::Read, [System.IO.FileShare]::Read)
            try {
                $log.Length = $stream.Length
                $log.LastEntry = Get-HiveLogLastEntry -Stream $stream
            } finally {
                $stream.Dispose()
            }
        }
        $log
    }
    $hiveName = $Hive.InputPath.Substring($Hive.InputPath.LastIndexOfAny('/\'.ToCharArray()) + 1)
    foreach ($ending in $notInInput) { @{ Name = $hiveName + $ending; Length = $null; LastEntry = $null; InInput = $false; OtherBeginsAt = $ownNumber } }
}

function Get-HiveState {
    # How a hive was read, as @{ Reading; Caveat }: 'replayed', 'unreplayed',
    # 'clean' or 'not determined'. -ShownRead: whether a line of the output
    # shows the hive was read. No line on a hive's state means not dirty only
    # then, and where every line is known: a hive RECmd passed over prints
    # none either. Pure.
    param([hashtable]$Console, [bool]$ShownRead, [object[]]$Patterns)
    $notDetermined = @{ Reading = 'not determined'; Caveat = $null }
    $shown = $Console.Shown
    if (-not $ShownRead -or $shown['processing'] -ne 1) { return $notDetermined }
    if ($shown['an error'] -gt 0 -or $shown['not processed'] -gt 0 -or $shown['in use'] -gt 0) { return $notDetermined }
    $states = @($Patterns | Where-Object { $null -ne $_['Reading'] -and $shown[$_['Shows']] -gt 0 })
    if ($states.Count -gt 1) { return $notDetermined }
    if ($shown['sequence numbers differ'] -gt 0 -and ($states.Count -eq 0 -or $states[0]['Reading'] -eq 'replayed')) { return $notDetermined }
    if ($states.Count -eq 0 -and ($Console.NotKnown.Count -gt 0 -or $null -ne $Console.LengthProblem)) { return $notDetermined }
    if ($states.Count -eq 0) { return @{ Reading = 'clean'; Caveat = $null } }
    return @{ Reading = $states[0]['Reading']; Caveat = $states[0]['Caveat'] }
}

function Get-HiveReadingProblem {
    # What is wrong with a reading of a hive, as far as RECmd shows it, a
    # line each; none only where RECmd's end, its counts, its output and the
    # hive given all agree, and a line of the output shows the hive was read:
    # that RECmd reported nothing wrong, not that the hive is whole. Pure.
    param([hashtable]$Reading, [hashtable]$Console, [bool]$ShownRead)
    $toolRun = $Reading.ToolRun
    if ($toolRun.Outcome -ne 'exited') { 'RECmd: {0}' -f $toolRun.Outcome }
    elseif ($toolRun.ExitCode -ne 0) { 'RECmd exited with code {0}' -f $toolRun.ExitCode }
    if ($toolRun.Outcome -eq 'not started') { return }
    if ($toolRun.ConsoleComplete -ne $true) { 'RECmd''s console was not copied whole' }
    foreach ($shows in @('processing', 'counts')) {
        if ($Console.Shown[$shows] -ne 1) { 'console lines that show ''{0}'': {1}, 1 expected' -f $shows, $Console.Shown[$shows] }
    }
    foreach ($shows in @('not processed', 'an error', 'in use')) {
        if ($Console.Shown[$shows] -gt 0) { 'RECmd''s console shows ''{0}'' for the hive' -f $shows }
    }
    if ($Console.NotKnown.Count -gt 0) {
        'RECmd''s console holds lines not known: {0}, so part of the hive may not be read; the first: {1}' -f $Console.NotKnown.Count, $Console.NotKnown[0]
    }
    if ($null -ne $Console.LengthProblem) { $Console.LengthProblem }
    if ($null -ne $Console.Hives -and $Console.Hives -ne 1) { '1 hive was given, RECmd counts {0}' -f $Console.Hives }
    if ($null -ne $Console.Rows -and $Console.Rows -ne $Reading.Output.Lines) {
        'rows RECmd counts: {0}, lines in its output: {1}' -f $Console.Rows, $Reading.Output.Lines
    }
    if ($Reading.Output.Problems.Count -gt 0) { 'lines of its output not read: {0}' -f $Reading.Output.Problems.Count }
    if (-not $ShownRead) { 'no line of the output shows the hive was read: RECmd passed it over, or takes it for another kind of hive by its header' }
    elseif ($Reading.Output.Reading -eq 'not determined') { 'RECmd''s lines do not show whether the hive was not dirty, replayed or read as it is' }
    elseif ($Reading.Alone -and $Reading.Output.Reading -ne 'unreplayed') { 'read alone, the hive is not shown to be dirty, but its logs were applied before' }
}

function New-HiveReading {
    # A record of $Run.HiveReadings: one hive to be read by one process. Its
    # problem until that reading is judged is that it was not made.
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '',
        Justification = 'Makes a hashtable in memory; changes nothing outside it.')]
    param([hashtable]$File, [string]$Name, [bool]$Alone)
    return @{
        File        = $File            # the hive: its record in $Run.FilesToRead
        Name        = $Name            # the reading's name, in its output's and console files' names
        Alone       = $Alone           # whether it is the second reading: the hive file without its logs
        HivePath    = $File.ReadPath   # the path RECmd is given; a second reading's is a copy in the working folder
        OutputPath  = $null            # the JSON file RECmd is to write
        ToolRun     = $null            # the process: its record in $Run.ToolRuns; $null where none was tried
        Output      = $null            # what was read of the output: its record in $Run.ToolOutputs, its Reading 'clean', 'replayed', 'unreplayed' or 'not determined'
        LogsApplied = $null            # the names of the logs RECmd says it applied
        Caveat      = $null            # what rests on this reading says so, and Processing is WARN; $null for none
        DataAfter   = $false           # whether RECmd found data after the length the hive's header gives
        LogParts    = @()              # parts read, WARN: what the logs of a dirty hive ($HiveKinds, HoldsRuns) show was not applied, or cannot be told (Get-HiveLogPart), and what a plugin says it did not read
        PluginFiles = @()              # the files its plugins wrote, from the run folder, each with its number of lines
        Problems    = @('not read')    # what is wrong with it, as far as RECmd shows it: any fails Processing
        Records     = @()              # its records, until the hive's readings are made one
    }
}

function Copy-HiveAlone {
    # Copies a hive file, without its logs, into a folder of its own and
    # returns the copy's path. Its attributes are cleared, so that a
    # read-only one goes with the working folder.
    param([string]$HivePath, [string]$Folder)
    $null = [System.IO.Directory]::CreateDirectory($Folder)
    $target = $Folder + $HivePath.Substring($HivePath.LastIndexOf('\'))
    [System.IO.File]::Copy($HivePath, $target)
    [System.IO.File]::SetAttributes($target, [System.IO.FileAttributes]::Normal)
    return $target
}

function Invoke-WaitingHiveReading {
    # Runs RECmd for each reading in the queue, side by side: while
    # Invoke-ToolProcess waits for one, its -BetweenWaits comes back here
    # and starts the next, so each call sits inside the one before and all
    # have ended when the first returns. A stop of the run stops them all,
    # through the finally of each. The script block is no closure (a closure
    # would not find this script's functions): it finds $Waiting,
    # $BatchPath, $ConsoleFolder, $Limit and $Running in this function's
    # scope, above Invoke-ToolProcess's, which has none of those names.
    # -Limit: how many processes may run at once, 0 for as many as there are
    # readings; -Running: how many calls this one sits inside, a process each.
    # With a limit a call from inside another starts one reading and returns
    # once it has ended, so that the calls never sit deeper than the limit,
    # and one from inside as many as the limit starts none.
    param([hashtable]$Run, [System.Collections.Queue]$Waiting, [string]$BatchPath, [string]$ConsoleFolder, [int]$Limit = 0, [int]$Running = 0)
    if ($Limit -gt 0 -and $Running -ge $Limit) { return }
    while ($Waiting.Count -gt 0) {
        $reading = $Waiting.Dequeue()
        $reading.ToolRun = Invoke-ToolProcess -Run $Run -ToolName 'RECmd' -ProgramPath $Run.Tools['RECmd'].Path `
            -Arguments (Get-HiveArgument -HivePath $reading.HivePath -BatchPath $BatchPath -OutputPath $reading.OutputPath) `
            -WorkingFolder $Run.WorkingFolder `
            -StandardOutputPath ('{0}\{1}.out' -f $ConsoleFolder, $reading.Name) -StandardErrorPath ('{0}\{1}.err' -f $ConsoleFolder, $reading.Name) `
            -BetweenWaits {
                Invoke-WaitingHiveReading -Run $Run -Waiting $Waiting -BatchPath $BatchPath -ConsoleFolder $ConsoleFolder -Limit $Limit -Running ($Running + 1)
            }
        # A hive's second reading is its last; whether its first is, is known
        # once that is judged (Invoke-HiveReading).
        if ($reading.Alone) { $Run.Progress.Counts[0]++ }
        if ($Limit -gt 0 -and $Running -gt 0) { return }
    }
}

function Get-PluginFile {
    # The file that the plugin behind a line of RECmd's output wrote, as
    # @{ OutputFile; Lines; Next }, its lines read once and kept in -PluginFiles
    # by path; $null where the line names none that this reading's process
    # writes. RECmd puts it in a folder named by the time beside its own output,
    # its name the output's and the plugin's (the knowledge base, inferred). Only
    # that end of the path is taken from the line: no other file is opened.
    param([string]$RunFolder, [hashtable]$Reading, [hashtable]$Values, [hashtable]$PluginFiles)
    $end = '\\(?<file>[0-9]{14}\\' + [regex]::Escape($Reading.Name) + '_[A-Za-z0-9]+\.json)\z'
    if (-not ([string]$Values['PluginDetailFile'] -cmatch $end)) { return $null }
    $path = $Reading.OutputPath.Substring(0, $Reading.OutputPath.LastIndexOf('\') + 1) + $Matches['file']
    if (-not $PluginFiles.ContainsKey($path)) {
        $lineReader = New-ToolLineReader -Tool ('RECmd ' + $Values['Category']) -Keys $ToolOutputKeys
        $PluginFiles[$path] = @{
            OutputFile = Get-PathInRunFolder -RunFolder $RunFolder -Path $path
            Lines      = @(Read-ToolJsonLine -Path (ConvertTo-ExtendedLengthPath $path) -LineReader $lineReader)
            Next       = 0   # the place in Lines of the next one not yet taken
        }
    }
    return $PluginFiles[$path]
}

function Get-PluginLine {
    # What a plugin's own file has of the value that a line of RECmd's output
    # (-Values) is of, in that line's place: @{ Values; OutputFile; Line;
    # TimeKey; Problem }. The two have the plugin's rows in one order (the
    # knowledge base, inferred), so the next line of the file is this one's,
    # which its name and its key are held to; where the plugin reads the keys
    # below the one asked for, RECmd's line has their name, its Extension, and
    # the path in its text (the project's own runs, 2026.11.0). The key is then
    # the value's own.
    # The last write in RECmd's line is that of the key asked for: it is left
    # out, and the plugin's OpenedOn is the time.
    param([string]$RunFolder, [hashtable]$Reading, [hashtable]$Values, [hashtable]$PluginFiles)
    $notTaken = @{ Values = $null; OutputFile = $null; Line = $null; TimeKey = $null; Problem = 'it names no file of a plugin of this hive''s' }
    $file = Get-PluginFile -RunFolder $RunFolder -Reading $Reading -Values $Values -PluginFiles $PluginFiles
    if ($null -eq $file) { return $notTaken }
    if ($file.Next -ge $file.Lines.Count) {
        $notTaken.Problem = 'its plugin''s file holds no line for it: {0}' -f $file.OutputFile
        return $notTaken
    }
    $line = $file.Lines[$file.Next]
    $file.Next++
    $notTaken.Problem = $line.Problem
    if ($null -eq $line.Problem) {
        $ofPlugin = $line.Values
        $keyAsked = [string]$Values['KeyPath']
        $isOfKey = $ofPlugin['BatchKeyPath'] -ceq $keyAsked -or $ofPlugin['BatchKeyPath'].StartsWith($keyAsked + '\', [StringComparison]::Ordinal)
        $isOfText = -not $ofPlugin.ContainsKey('Extension') -or
            $Values['ValueData'] -ceq ('Extension: {0} Absolute path: {1}' -f $ofPlugin['Extension'], $ofPlugin['AbsolutePath'])
        if (-not $isOfKey -or -not $isOfText -or $ofPlugin['BatchValueName'] -cne $Values['ValueName']) { $notTaken.Problem = 'of another value' }
    }
    if ($null -ne $notTaken.Problem) {
        $notTaken.Problem = 'its line {0} in {1}: {2}' -f $line.Line, $file.OutputFile, $notTaken.Problem
        return $notTaken
    }
    $both = $Values.Clone()
    $both.Remove('LastWriteTimestamp')
    foreach ($key in $ofPlugin.Keys) { $both[$key] = $ofPlugin[$key] }
    $both['KeyPath'] = $ofPlugin['BatchKeyPath']
    return @{ Values = $both; OutputFile = $file.OutputFile; Line = $line.Line; TimeKey = 'OpenedOn'; Problem = $null }
}

function Get-HiveLineSource {
    # Where the record of a line of RECmd's output (-Values, its number -Line)
    # comes from, as Get-PluginLine gives it: the line itself, or, of a fact the
    # batch file asks a plugin for (-PluginFacts), the plugin's own. A line of a
    # plugin not asked for, or a value as itself where one was, is a problem.
    param([string]$RunFolder, [hashtable]$Reading, [hashtable]$Values, [long]$Line, [string[]]$PluginFacts, [hashtable]$PluginFiles)
    $byPlugin = $PluginFacts -ccontains $Values['Category']
    if ($byPlugin -ne ($Values['ValueType'] -ceq '(plugin)')) {
        $problem = 'it is of a plugin, where none was asked for'
        if ($byPlugin) { $problem = 'it is of no plugin, where one was asked for' }
        return @{ Values = $null; OutputFile = $null; Line = $null; TimeKey = $null; Problem = $problem }
    }
    if ($byPlugin) { return (Get-PluginLine -RunFolder $RunFolder -Reading $Reading -Values $Values -PluginFiles $PluginFiles) }
    return @{ Values = $Values; OutputFile = $Reading.Output.OutputFile; Line = $Line; TimeKey = 'LastWriteTimestamp'; Problem = $null }
}

function Read-HiveOutput {
    # Reads one reading's JSON line by line into its records and its Output,
    # and with it the files its plugins wrote (Get-HiveLineSource). A line that
    # names another hive than the one given, or a time not of the form tested,
    # is a problem, never a record, and so is a plugin's line that RECmd's
    # output has none for.
    param([hashtable]$Run, [hashtable]$Reading)
    $output = $Reading.Output
    if (-not [System.IO.File]::Exists($Reading.OutputPath)) { return }
    $lineReader = New-ToolLineReader -Tool 'RECmd' -Keys $ToolOutputKeys
    $pluginFacts = [string[]]@($HiveBatchFile['Entries'] | Where-Object { $_['ByPlugin'] } | ForEach-Object { $_['Fact'] } | Select-Object -Unique)
    $pluginFiles = @{}
    $reader = New-Object System.IO.StreamReader -ArgumentList $Reading.OutputPath, ([System.Text.Encoding]::UTF8)
    try {
        $Reading.Records = @(while ($null -ne ($line = $reader.ReadLine())) {
            $output.Lines++
            $read = ConvertFrom-ToolOutputLine -Line $line -LineReader $lineReader
            $problem = $read.Problem
            if ($null -eq $problem -and -not [string]::Equals([string]$read.Values['HivePath'], $Reading.HivePath, [StringComparison]::Ordinal)) { $problem = 'its HivePath is not the hive given' }
            if ($null -eq $problem) {
                $source = Get-HiveLineSource -RunFolder $Run['Folder'] -Reading $Reading -Values $read.Values -Line $output.Lines -PluginFacts $pluginFacts -PluginFiles $pluginFiles
                $problem = $source.Problem
            }
            if ($null -eq $problem) {
                $record = New-ToolRecord -Tool 'RECmd' -File $Reading.File -OutputFile $source.OutputFile -Line $source.Line `
                    -Values $source.Values -TimeKey $source.TimeKey
                if ($null -ne $record.TimeText -and $null -eq $record.TimeUtc) { $problem = 'its {0} is not of the form tested' -f $source.TimeKey }
            }
            if ($null -ne $problem) {
                $output.Problems += '{0}: {1}' -f $output.Lines, $problem
                continue
            }
            Set-RecordWindowPlacement -Record $record -DateWindow $Run.DateWindow
            $output.Kept++
            $record
        })
    } finally {
        $reader.Dispose()
    }
    foreach ($file in @($pluginFiles.Values | Sort-Object { $_.OutputFile })) {
        $Reading.PluginFiles += '{0}: {1} lines' -f $file.OutputFile, (Format-Count $file.Lines.Count)
        if ($file.Next -lt $file.Lines.Count) {
            $output.Problems += '{0}: none for {1} of the lines of {2}' -f ($output.Lines + 1), ($file.Lines.Count - $file.Next), $file.OutputFile
        }
    }
}

function Complete-HiveReading {
    # Reads what one RECmd process wrote and judges the reading by it. The
    # root key's row shows the hive was read only where RECmd takes the hive
    # for the kind its file name says ($HiveKinds).
    param([hashtable]$Run, [hashtable]$Reading)
    $Reading.Output = New-ToolOutput -File $Reading.File -Reading 'not determined' -ToolRun $Reading.ToolRun `
        -OutputFile (Get-PathInRunFolder -RunFolder $Run.Folder -Path $Reading.OutputPath)
    $Run.ToolOutputs += $Reading.Output
    Read-HiveOutput -Run $Run -Reading $Reading
    $consoleLines = @()
    $binsEnd = $null
    if ($Reading.ToolRun.Outcome -ne 'not started') {
        $consoleLines = @(foreach ($path in @($Reading.ToolRun.StandardOutputPath, $Reading.ToolRun.StandardErrorPath)) { [System.IO.File]::ReadAllLines($path) })
        if (@($consoleLines -cmatch $HivePatternOf['bytes read not the length']).Count -gt 0) { $binsEnd = Read-HiveBinsEnd -HivePath $Reading.HivePath }
    }
    $console = ConvertFrom-HiveConsole -Lines $consoleLines -Patterns $HiveConsoleLines -BinsEnd $binsEnd
    $kind = Get-HiveKind -Name $Reading.HivePath.Substring($Reading.HivePath.LastIndexOf('\') + 1)
    $shownRead = @($Reading.Records | Where-Object { $_.Values['Category'] -ceq $HiveReadFact -and $_.Values['HiveType'] -eq $kind }).Count -gt 0
    $state = Get-HiveState -Console $console -ShownRead $shownRead -Patterns $HiveConsoleLines
    $Reading.Output.Reading = $state.Reading
    $Reading.LogsApplied = $console.LogsApplied
    $Reading.DataAfter = $console.Shown['data after the length in the header'] -gt 0
    if (-not $Reading.Alone) { $Reading.Caveat = $state.Caveat }
    $Reading.Problems = @(Get-HiveReadingProblem -Reading $Reading -Console $console -ShownRead $shownRead)
    $Reading.LogParts = @($console.PluginErrors)
    # The hive file alone has none of its logs beside it, and those of a hive
    # not dirty are nothing it lacks.
    if ($Reading.Alone -or $state.Reading -ceq 'clean' -or @($HiveKinds | Where-Object { $_['HiveType'] -ceq $kind -and $_['HoldsRuns'] }).Count -eq 0) { return }
    try {
        $logs = @(Read-HiveLog -Files @($Run.FilesToRead | Where-Object { [object]::ReferenceEquals($_.Main, $Reading.File) }) -Hive $Reading.File)
        $Reading.LogParts += @(Get-HiveLogPart -Reading $state.Reading -Shown $console.Shown -Sequence $console.Sequence -First $console.First -Logs $logs)
    } catch {
        $Reading.Problems += 'its transaction logs could not be read: {0}' -f (Get-ErrorMessage $_.Exception)
    }
}

function Invoke-HiveReadingSet {
    # Runs a set of readings side by side, no more at once than the machine
    # has logical processors, then judges each. A reading whose hive could not
    # be copied has no path to read, and keeps its problem.
    param([hashtable]$Run, [hashtable[]]$Readings, [string]$BatchPath, [string]$ConsoleFolder)
    $toRun = @($Readings | Where-Object { $null -ne $_.HivePath })
    $waiting = New-Object System.Collections.Queue
    foreach ($reading in $toRun) {
        $reading.OutputPath = '{0}\native\RECmd\{1}.json' -f $Run.Folder, $reading.Name
        $waiting.Enqueue($reading)
    }
    Invoke-WaitingHiveReading -Run $Run -Waiting $waiting -BatchPath $BatchPath -ConsoleFolder $ConsoleFolder -Limit ([Environment]::ProcessorCount)
    foreach ($reading in $toRun) { Complete-HiveReading -Run $Run -Reading $reading }
}

function Get-HiveValueKey {
    # What makes a value the same in both readings of its hive: its key
    # path, name, type, data and whether it was deleted, each text with its
    # length before it, so that no two values share one. The key's last
    # write time is not part of it: another value's change moves it. Only of
    # $KeyTimedFacts is it, whose values have no other time. Of a plugin's row the
    # time and the place it gives the value are part of it, for the same reason.
    # -KeyColumns: what makes a row of a parser's CSV the same instead, those
    # columns alone. Pure.
    param([hashtable]$Values, [string[]]$KeyColumns = @())
    $names = $KeyColumns
    if ($names.Count -eq 0) { $names = @('KeyPath', 'ValueName', 'ValueType', 'ValueData') }
    $parts = @(foreach ($name in $names) { '{0}:{1}' -f ([string]$Values[$name]).Length, $Values[$name] })
    if ($KeyColumns.Count -eq 0) { $parts += [string]$Values['Deleted'] }
    if ($KeyTimedFacts -ccontains $Values['Category']) { $parts += [string]$Values['LastWriteTimestamp'] }
    if ($Values['ValueType'] -ceq '(plugin)') { $parts += foreach ($name in 'OpenedOn', 'MruPosition', 'Details') { '{0}:{1}' -f ([string]$Values[$name]).Length, $Values[$name] } }
    return $parts -join ' '
}

function Join-HiveReading {
    # A replayed hive's two readings made one: a value the same in both is
    # the replayed reading's record, AlsoAt its place in the other; one in a
    # single reading is kept with where it came from. Where a reading has a
    # problem (-NoProblem $false), a value missing from it shows nothing, and
    # where such a value came from is not determined. -KeyColumns: as
    # Get-HiveValueKey's. Pure.
    param([object[]]$Replayed, [object[]]$Alone, [bool]$NoProblem, [hashtable]$Sources, [string[]]$KeyColumns = @())
    $onlyReplayed = $Sources['NotDetermined']
    $onlyAlone = $Sources['NotDetermined']
    if ($NoProblem) { $onlyReplayed = $Sources['Logs']; $onlyAlone = $Sources['BeforeLogs'] }
    $unmatched = New-Object 'System.Collections.Generic.Dictionary[string,object]' -ArgumentList ([System.StringComparer]::Ordinal)
    foreach ($record in $Alone) {
        $record.ValueSource = $onlyAlone
        $key = Get-HiveValueKey -Values $record.Values -KeyColumns $KeyColumns
        if (-not $unmatched.ContainsKey($key)) { $unmatched[$key] = New-Object System.Collections.Queue }
        $unmatched[$key].Enqueue($record)
    }
    foreach ($record in $Replayed) {
        $record.ValueSource = $onlyReplayed
        $key = Get-HiveValueKey -Values $record.Values -KeyColumns $KeyColumns
        if ($unmatched.ContainsKey($key) -and $unmatched[$key].Count -gt 0) {
            $same = $unmatched[$key].Dequeue()
            $same.ValueSource = $null
            $record.ValueSource = $Sources['HiveFile']
            $record.AlsoAt = @{ OutputFile = $same.OutputFile; Line = $same.Line }
        }
        $record
    }
    $Alone | Where-Object { $null -ne $_ -and $null -ne $_.ValueSource }
}

function Get-HiveRecord {
    # One hive's records from its reading, and its second one where it has
    # one, each with its ValueSource. -KeyColumns: as Get-HiveValueKey's.
    # Pure.
    param([hashtable]$Reading, [hashtable]$SecondReading, [hashtable]$Sources, [string[]]$KeyColumns = @())
    if ($null -ne $SecondReading) {
        $noProblem = $Reading.Problems.Count -eq 0 -and $SecondReading.Problems.Count -eq 0
        return (Join-HiveReading -Replayed $Reading.Records -Alone $SecondReading.Records -NoProblem $noProblem -Sources $Sources -KeyColumns $KeyColumns)
    }
    $source = $Sources['NotDetermined']
    if ($Reading.Problems.Count -eq 0) {
        if ($Reading.Output.Reading -eq 'clean') { $source = $Sources['HiveFile'] }
        elseif ($Reading.Output.Reading -eq 'unreplayed') { $source = $Sources['WithoutLogs'] }
    }
    foreach ($record in $Reading.Records) { $record.ValueSource = $source; $record }
}

function Write-PluginLibraryRecord {
    # Records each plugin library RECmd loads, by name and SHA-256 (ADR
    # 0009): a batch run opens every one whatever its entries say (the
    # knowledge base, run, 2026.11.0).
    param([string]$ProgramPath)
    $folder = [System.IO.Path]::Combine([System.IO.Path]::GetDirectoryName($ProgramPath), 'Plugins')
    $files = @()
    if ([System.IO.Directory]::Exists($folder)) {
        $files = [System.IO.Directory]::GetFiles($folder, 'RegistryPlugin.*.dll', [System.IO.SearchOption]::AllDirectories)
        [Array]::Sort($files, [System.StringComparer]::OrdinalIgnoreCase)
    }
    $lines = @('{0} in {1}' -f (Format-Count $files.Count), $folder)
    foreach ($file in $files) { $lines += '{0}: SHA-256 {1}' -f $file.Substring($folder.Length + 1), (Get-FileSha256 -Path $file) }
    Write-RunLogField 'RECmd plugins' ($lines -join "`n")
}

function Write-HiveReadingRecord {
    # The run log's lines for one reading of a hive: how it was read, the
    # counts, and the first of its problems.
    param([hashtable]$Reading)
    $lines = @($Reading.File.InputPath)
    if ($Reading.Alone) { $lines[0] += ' (the hive file alone)' }
    if ($null -ne $Reading.Output) {
        $lines += '{0}: {1} lines, {2} kept, {3} not read' -f $Reading.Output.OutputFile, (Format-Count $Reading.Output.Lines),
            (Format-Count $Reading.Output.Kept), (Format-Count $Reading.Output.Problems.Count)
        $how = 'read: {0}' -f $Reading.Output.Reading
        if ($Reading.Output.Reading -eq 'clean') { $how = 'read: not dirty' }
        if ($null -ne $Reading.LogsApplied) { $how += '; logs RECmd says it applied: {0}' -f $Reading.LogsApplied }
        $lines += $how
    }
    $lines += @($Reading.PluginFiles | ForEach-Object { 'its plugin''s own file: {0}' -f $_ })
    if ($null -ne $Reading.Caveat) { $lines += 'caveat: {0}' -f $Reading.Caveat }
    $problems = @($Reading.Problems)
    if ($null -ne $Reading.Output) { $problems += @($Reading.Output.Problems | ForEach-Object { 'line {0}' -f $_ }) }
    $lines += @($problems | Select-Object -First $HiveProblemsShown | ForEach-Object { 'problem: {0}' -f $_ })
    if ($problems.Count -gt $HiveProblemsShown) { $lines += 'and {0} more' -f (Format-Count ($problems.Count - $HiveProblemsShown)) }
    Write-RunLogField 'Hive' ($lines -join "`n")
}

function Add-RowlessValueCount {
    # Counts the values read of $FactsWithNoRow into $Run.OpenedCounts, by why
    # they are in no row. A key with no value gives a record too, with no name,
    # and holds nothing to count.
    param([hashtable]$Run)
    $values = @($Run.HiveRecords | Where-Object { $FactsWithNoRow -ccontains $_.Values['Category'] -and ([string]$_.Values['ValueName']).Length -gt 0 })
    $Run.OpenedCounts['not made into rows by this build'] += $values.Count
}

function Invoke-HiveReading {
    # The step 'reading the hives': each main file RECmd is to read, whatever
    # its name's count, through RECmd into $Run.HiveRecords. A hive RECmd replayed is
    # then read again as the hive file alone, from a copy without its logs.
    # Whether a hive is dirty is RECmd's to say, never noctuary's.
    param([hashtable]$Run)
    if (-not $Run.Tools.ContainsKey('RECmd')) { return }
    $hives = @($Run.FilesToRead | Where-Object {
        $null -ne $_.ReadPath -and $_.Tools -ccontains 'RECmd' -and $null -eq (Get-FileRole -Name $_.Role)['Main']
    })
    if ($hives.Count -eq 0) { return }
    if ($null -eq $Run.WorkingFolder) {
        $Run.WorkingFolder = New-WorkingFolder -TempFolder ([System.IO.Path]::GetTempPath()) -StartUtc $Run.StartUtc -InputPath $Run.Intake.InputPath
        Write-RunLogField 'Working folder' $Run.WorkingFolder
    }
    $consoleFolder = '{0}\RECmd-console' -f $Run.WorkingFolder
    $filterFolder = '{0}\filters' -f $Run.Folder
    foreach ($folder in @($consoleFolder, $filterFolder, ('{0}\native\RECmd' -f $Run.Folder))) { $null = [System.IO.Directory]::CreateDirectory($folder) }
    # The very bytes whose SHA-256 was checked.
    $batchPath = '{0}\{1}' -f $filterFolder, $HiveBatchFileName
    [System.IO.File]::WriteAllBytes($batchPath, $HiveBatchFile['Bytes'])
    Write-PluginLibraryRecord -ProgramPath $Run.Tools['RECmd'].Path
    $Run.Progress.Counts[1] = $hives.Count

    $number = 0
    $firstReadings = @(foreach ($hive in $hives) {
        $number++
        New-HiveReading -File $hive -Name ('{0}-{1}' -f $number, $hive.ReadPath.Substring($hive.ReadPath.LastIndexOf('\') + 1)) -Alone $false
    })
    $Run.HiveReadings = $firstReadings
    Invoke-HiveReadingSet -Run $Run -Readings $firstReadings -BatchPath $batchPath -ConsoleFolder $consoleFolder

    $secondReadings = @{}
    foreach ($reading in $firstReadings) {
        if ($reading.Output.Reading -ne 'replayed') { continue }
        $second = New-HiveReading -File $reading.File -Name ($reading.Name + '-alone') -Alone $true
        $second.HivePath = $null
        $secondReadings[$reading.Name] = $second
        $Run.HiveReadings += $second
        try {
            $second.HivePath = Copy-HiveAlone -HivePath $reading.HivePath -Folder ('{0}\{1}' -f (ConvertTo-ExtendedLengthPath $Run.WorkingFolder), $second.Name)
        } catch {
            if (Test-DiskFull -Exception $_.Exception) {
                throw ("no space left in the working folder`n{0}`nfor {1}:`n{2}" -f $Run.WorkingFolder, $reading.File.InputPath, (Get-ErrorMessage $_.Exception))
            }
            $second.Problems = @('the hive file could not be copied: {0}' -f (Get-ErrorMessage $_.Exception))
        }
    }
    # The hives done: those with no second reading still to run.
    $Run.Progress.Counts[0] = $hives.Count - @($secondReadings.Values | Where-Object { $null -ne $_.HivePath }).Count
    if ($secondReadings.Count -gt 0) {
        Invoke-HiveReadingSet -Run $Run -Readings @($secondReadings.Values) -BatchPath $batchPath -ConsoleFolder $consoleFolder
    }

    foreach ($reading in $firstReadings) {
        $Run.HiveRecords += @(Get-HiveRecord -Reading $reading -SecondReading $secondReadings[$reading.Name] -Sources $HiveValueSources)
    }
    Add-RowlessValueCount -Run $Run
    foreach ($reading in $Run.HiveReadings) {
        Write-HiveReadingRecord -Reading $reading
        $reading.Records = @()
    }
    $counts = @($Run.HiveRecords | Group-Object { $_.ValueSource } | Sort-Object Name | ForEach-Object { '{0}: {1}' -f $_.Name, (Format-Count $_.Count) })
    Write-RunLogField 'Registry values' ((@('{0} records' -f (Format-Count $Run.HiveRecords.Count)) + $counts) -join "`n")
}
