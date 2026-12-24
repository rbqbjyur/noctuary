# SPDX-License-Identifier: 0BSD
# Copyright (C) 2026 by outis
#
# Functions of noctuary, read by noctuary.ps1; not a script to run.

# Change t-amcache: Amcache.hve read with AmcacheParser, one process a hive,
# and the databases Windows 11 keeps beside it with it. A hive whose logs were
# applied is read again as the hive file alone, and one with no log is read
# once, as it is (HiveParsers.ps1).

function Get-AmcacheArgument {
    # AmcacheParser's arguments for one hive. -i: without it the files of
    # installed programs are not written. --temp: its copies of the databases go
    # there and not into its own folder. -Alone: --nl true, with which it reads
    # a dirty hive as it is; it applies no log then, so the first run over a
    # hive that has one goes without (the knowledge base at c8e0cc4f, run). Pure.
    param([string]$HivePath, [string]$OutputFolder, [string]$TemporaryFolder, [bool]$Alone)
    $arguments = @('-f', $HivePath, '-i', '--csv', $OutputFolder, '--temp', $TemporaryFolder, '--dt', 'yyyy-MM-ddTHH:mm:ss.fffffff', '--co', 'false')
    if ($Alone) { $arguments += @('--nl', 'true') }
    return $arguments
}

function Get-AmcacheDatabaseGap {
    # Whether the database that holds the details of a host's files,
    # InventoryApplicationFile.db, is 'missing' or 'empty'; $null where it is
    # neither, or nothing shows that the host has databases: an Inventory*.db
    # beside the hive, or an entry of the hive with a SHA-1 and no path, which
    # only points to them. -Rows: the hive's file entries, as Read-ToolCsv gives
    # them; -Folder: @{ Name; Length } for each .db file beside the hive. Pure.
    param([object[]]$Rows, [object[]]$Folder)
    $fileDatabase = @($Folder | Where-Object { $_.Name -eq 'InventoryApplicationFile.db' })
    if ($fileDatabase.Count -gt 0) {
        if ($fileDatabase[0].Length -eq 0) { return 'empty' }
        return $null
    }
    if (@($Folder | Where-Object { $_.Name -like 'Inventory*.db' }).Count -gt 0) { return 'missing' }
    foreach ($row in $Rows) {
        if ($row.Values['SHA1'] -ne '' -and $row.Values['FullPath'] -eq '') { return 'missing' }
    }
    return $null
}

function Get-AmcacheCountProblem {
    # What is wrong with the numbers of rows one run wrote out, each table's
    # against AmcacheParser's own count, a line each. The hive's count and the
    # databases' are the same line: the databases' stands after the line that
    # begins them. A table with no CSV has no rows, and rows AmcacheParser gave
    # no count of are held against 0. Pure.
    param([hashtable]$Csv, [hashtable]$Console)
    $databasesBegin = $null
    if ($Console.Shown['databases begin'] -gt 0) { $databasesBegin = $Console.Groups['databases begin'][0].LineIndex }
    $ofHive = $null
    $ofDatabases = $null
    foreach ($count in $Console.Groups['files counted']) {
        if ($null -eq $databasesBegin -or $count.LineIndex -lt $databasesBegin) { if ($null -eq $ofHive) { $ofHive = $count } }
        elseif ($null -eq $ofDatabases) { $ofDatabases = $count }
    }
    $ofOlderKeys = $null
    if ($Console.Shown['older files counted'] -gt 0) { $ofOlderKeys = $Console.Groups['older files counted'][0] }

    $tables = @()
    if ($null -eq $ofHive -and $null -eq $ofOlderKeys) {
        'AmcacheParser''s console does not give its count of file entries'
    } else {
        $tables += @{ Table = 'unassociated files'; Count = $ofHive; Group = 'unassociated' }
        $tables += @{ Table = 'program files'; Count = $ofHive; Group = 'program' }
        $tables += @{ Table = 'older unassociated files'; Count = $ofOlderKeys; Group = 'unassociated' }
        $tables += @{ Table = 'older program files'; Count = $ofOlderKeys; Group = 'program' }
    }
    if ($null -ne $databasesBegin -and $null -eq $ofDatabases) {
        'AmcacheParser''s console does not give its count of the databases'' file entries'
    } else {
        $tables += @{ Table = 'database unassociated files'; Count = $ofDatabases; Group = 'unassociated' }
        $tables += @{ Table = 'database program files'; Count = $ofDatabases; Group = 'program' }
    }
    foreach ($table in $tables) {
        $counted = [long]0
        if ($null -ne $table.Count) { $counted = [long]$table.Count[$table.Group] }
        $written = 0
        if ($Csv.ContainsKey($table.Table)) { $written = @($Csv[$table.Table].Rows).Count }
        if ($written -ne $counted) { '{0}: {1} rows, not the {2} AmcacheParser counted' -f $table.Table, (Format-Count $written), (Format-Count $counted) }
    }
}

function Get-AmcacheReadingJudgement {
    # What one run of AmcacheParser shows of the hive it was given, by itself.
    # -Folder: as Get-AmcacheDatabaseGap takes it; -Second: whether it is the
    # run over a replayed hive's file alone, a copy with no database beside it.
    # Any other run, one given --nl too, reads the databases. Pure.
    param([hashtable]$Reading, [object[]]$Folder, [bool]$Second)
    $judgement = New-ParserReadingJudgement -Reading $Reading
    if ($Reading.ToolRun.Outcome -eq 'not started') { return $judgement }
    $found = $Reading.Console.Lines['data found']
    if (@($found | Where-Object { $_.Contains('registry hive (') }).Count -eq 0) {
        $judgement.Problems.Add('AmcacheParser''s console does not show that it found the hive')
    }
    if (-not $Second -and @($Folder | Where-Object { $_.Name -like 'Inventory*.db' }).Count -gt 0 -and
        @($found | Where-Object { $_.Contains('SQLite databases (') }).Count -eq 0) {
        $judgement.Problems.Add('AmcacheParser''s console does not show that it found the databases beside the hive')
    }
    Add-ParserHiveState -Judgement $judgement -Reading $Reading -Second $Second
    foreach ($table in (Get-AmcacheTable)) {
        if (-not $Reading.Csv.ContainsKey($table)) { continue }
        foreach ($problem in $Reading.Csv[$table].Problems) { $judgement.Problems.Add(('{0}: {1}' -f $table, $problem)) }
    }
    if ($null -eq $Reading['CsvProblem']) {   # else named already, with no rows to count
        foreach ($problem in @(Get-AmcacheCountProblem -Csv $Reading.Csv -Console $Reading.Console)) { $judgement.Problems.Add($problem) }
    }
    return $judgement
}

function Get-AmcacheJudgement {
    # What AmcacheParser shows of one Amcache hive (New-ToolJudgement), its
    # databases with it. -Readings: as Invoke-ParserReading gives them;
    # -Folder: as Get-AmcacheDatabaseGap takes it; -Logs: as Get-HiveLogPart
    # does. Pure.
    param([object[]]$Readings, [object[]]$Folder, [object[]]$Logs)
    $judgement = New-ToolJudgement -Tool 'AmcacheParser'
    $first = $Readings[0]
    Add-ParserReadingJudgement -Judgement $judgement -OfReading (Get-AmcacheReadingJudgement -Reading $first -Folder $Folder -Second $false) -Second $false
    if ($first.ToolRun.Outcome -eq 'not started') { return $judgement }
    foreach ($part in @(Get-ParserLogPart -Reading $first -Logs $Logs)) { $judgement.FileParts.Add($part) }
    $rows = @(foreach ($table in @('unassociated files', 'program files')) { if ($first.Csv.ContainsKey($table)) { $first.Csv[$table].Rows } })
    $gap = Get-AmcacheDatabaseGap -Rows $rows -Folder $Folder
    if ($null -ne $gap) {
        $judgement.Notes.Add(('its file details are in InventoryApplicationFile.db, which is {0}: a look-up in Amcache may find nothing' -f $gap))
    }
    if ($Readings.Count -gt 1) {
        Add-ParserReadingJudgement -Judgement $judgement -OfReading (Get-AmcacheReadingJudgement -Reading $Readings[1] -Folder @() -Second $true) -Second $true
    }
    if ($judgement.Problems.Count -eq 0 -and $judgement.PartsRead.Count -eq 0 -and $judgement.FileParts.Count -eq 0) {
        $judgement.Pass = 'AmcacheParser reported no damage and wrote out each file entry it counts'
    }
    return $judgement
}

function Get-AmcacheTable {
    # The names of AmcacheParser's tables that are read, in $ToolCsvForms'
    # order. Pure.
    foreach ($form in $ToolCsvForms) { if ($form['Tool'] -ceq 'AmcacheParser') { $form['Table'] } }
}

function Get-AmcacheSideFile {
    # The .db files beside a hive, as Get-AmcacheDatabaseGap takes them, from
    # the hive's side files (-Files). One not staged has failed the hive
    # already: it is in the input, so not missing, and its length is not known
    # here.
    param([object[]]$Files)
    foreach ($file in $Files) {
        $name = $file.InputPath.Substring($file.InputPath.LastIndexOfAny('/\'.ToCharArray()) + 1)
        if ($file.Role -cne 'Amcache database' -or -not $name.EndsWith('.db', [StringComparison]::OrdinalIgnoreCase)) { continue }
        $length = $null
        if ($null -ne $file.ReadPath) { $length = (New-Object System.IO.FileInfo -ArgumentList $file.ReadPath).Length }
        @{ Name = $name; Length = $length }
    }
}

function Invoke-AmcacheReading {
    # The step 'reading the Amcache hives': each through AmcacheParser, with the
    # databases beside it, into $Run.ToolRecords and $Run.ToolJudgements.
    param([hashtable]$Run)
    Invoke-ParserStep -Run $Run -ToolName 'AmcacheParser' -Arguments {
        param($HivePath, $OutputFolder, $Alone)
        # One run after another: the folder serves them all.
        $temporaryFolder = $Run.WorkingFolder + '\AmcacheParser-temp'
        $null = [System.IO.Directory]::CreateDirectory($temporaryFolder)
        Get-AmcacheArgument -HivePath $HivePath -OutputFolder $OutputFolder -TemporaryFolder $temporaryFolder -Alone $Alone
    } -Judge {
        param($File, $Readings, $Logs)
        $folder = @(Get-AmcacheSideFile -Files @($Run.FilesToRead | Where-Object { [object]::ReferenceEquals($_.Main, $File) }))
        Get-AmcacheJudgement -Readings $Readings -Folder $folder -Logs $Logs
    }
}
