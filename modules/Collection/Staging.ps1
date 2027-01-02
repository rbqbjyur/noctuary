# SPDX-License-Identifier: 0BSD
# Copyright (C) 2026 by outis
#
# Functions of noctuary, read by noctuary.ps1; not a script to run.

# Change 1-staging: what the tools read, staged from the input (ADR 0002,
# 0003, 0009; ticket "Staging evidence for the tools").
#
# What a Velociraptor collection records of an upload, and how it stores one
# by ranges (the knowledge base):
# - uploads.json: JSON Lines, one row an upload, an index's own row (Type
#   'idx') among them (run, offline collectors 0.77.3, ten collections,
#   carried to 0.77.5, extrapolated). vfs_path: the host path. _Components:
#   the stored name's parts unescaped, uploads and the accessor first; the
#   stored name decoded part by part equalled them joined with '/' in all
#   24,899 rows (inferred). file_size: the size when the copy was asked for.
#   uploaded_size: the bytes the copy counted, which for a plain copy cut by
#   the time limit is its last read alone (inferred, code of 0.77.5). A
#   member can have no row (inferred).
# - An upload stored by ranges is its ranges of data one after another, with
#   an index beside it, its name with .idx added: {"ranges": [...]}, each
#   range with file_offset (its data's place in the stored bytes, counted
#   from the bytes read), original_offset (its place in the file),
#   file_length (its data's length, none for a sparse range) and length (its
#   length in the file); a field of value 0 is left out (run, 11 indexes of
#   0.77.3; the meanings inferred, code of 0.77.4 and 0.77.5). Laid out so,
#   uploads matched the host's files wherever that was tested (inferred,
#   0.77.5, one live Windows 11 25H2 host).
# - A range that reads short is logged in log.json ('Unable to fully copy
#   range <range> in <stored name> - padding <n> bytes') and padded with
#   zeros, which uploaded_size does not count, so later ranges' file_offset
#   is wrong (inferred, code of 0.77.4 and 0.77.5: no run made one). Where
#   the collection was cancelled, some or all of the zeros can be missing
#   (inferred). A cut upload with an index: stored as long as recorded, the
#   ranges after the cut placed at its stored end (run, 0.77.6 on Linux over
#   disk images with a time limit; the knowledge base).
# - A copy that a time limit ended can end in up to 1 MiB of zeros the file
#   does not have (there: 5 of 10 cut files with an index; for a live host not
#   known). 1 of 12,448 files of full length did too, every length agreeing:
#   that one is not looked for (ADR 0002).

$PaddingLogPhrase = 'Unable to fully copy range'
$RangeIndexSuffix = '.idx'
# The layouts that store a file under its own name, nothing escaped, below a
# folder of its drive's letter, and none by ranges (Get-StoredHostPath).
$PlainNameLayouts = @('latro', 'KAPE')
# The name of a virtual disk among loose files, such as KAPE's --vhdx leaves.
$VirtualDiskNamePattern = '\.vhdx?$'
# not-read.csv's path of a file that the collection does not hold (Get-UncollectedFile):
# one fetched by hand may lie beside it.
$NotInCollectionPath = 'not in the collection'
# The most the collector copies at once, 1 MiB: the most zeros a copy that was
# ended can end in, and a plain copy recorded as stored in no more than this
# can be whole (the knowledge base, inferred).
$CollectorCopyBytes = 1048576

# The outcomes in latro's manifest that name no file: what was there is not
# known (the knowledge base, inferred).
$LatroOutcomesOfMany = @('folder not listed', 'artefact failed', 'not collected')

# What the input holds that a Zimmerman tool reads and this release does not
# run: the overview gives each kind found a line. A release that reads one
# takes its row out. Of other files not read (an event log with no event read,
# a hive not read, what none of these tools reads) there is only a count. The
# first row that matches a file is its kind.
#   Kind        - its words in the overview
#   Tool        - the tool that reads it
#   NamePattern - the file's name as stored, a regular expression, letter case
#                 aside; a loose file is of the kind by it alone
#   HostPattern - in a collection, the file's host path below its drive, and
#                 below Windows.old; '' where its name is enough
# Which tool reads which files, and their places: the knowledge base,
# run, but documented for SQLECmd.
$KindsNotRead = @(
    @{ Kind = 'NTFS files ($MFT, $J, $LogFile, $Boot, $Secure:$SDS)'; Tool = 'MFTECmd'; NamePattern = '(^\$(MFT|LogFile|Boot)|\$J|\$SDS)$'
        HostPattern = '^(\$MFT|\$LogFile|\$Boot|\$Extend\\\$UsnJrnl:\$J|\$Secure:\$SDS)$' }
    @{ Kind = 'browser history databases'; Tool = 'SQLECmd'; NamePattern = '^(History|places\.sqlite)$'
        HostPattern = '\\(User Data[^\\]*\\[^\\]+|Opera Software\\Opera Stable(\\[^\\]+)?)\\History$|\\Mozilla\\Firefox\\Profiles\\[^\\]+\\places\.sqlite$' }
    @{ Kind = 'Windows Timeline databases'; Tool = 'WxTCmd'; NamePattern = '^ActivitiesCache\.db$'; HostPattern = '\\AppData\\Local\\ConnectedDevicesPlatform\\' }
    @{ Kind = 'User Access Logging databases'; Tool = 'SumECmd'; NamePattern = '^(Current|SystemIdentity|\{[0-9a-f-]{36}\})\.mdb$'; HostPattern = '^Windows\\System32\\LogFiles\\Sum\\' }
)

function ConvertFrom-StoredName {
    # A stored name with each part unescaped, '/' between parts: a run of
    # %XX is the UTF-8 bytes of what it stands for. $null where a % starts no
    # %XX (upper-case hex) or the bytes are not UTF-8: such a name is tied
    # to no row. The escaping: the knowledge base, inferred from
    # the code of 0.77.4; the forms seen, run, ten collections. Pure.
    param([string]$StoredName)
    if ($StoredName -cmatch '%(?![0-9A-F]{2})') { return $null }
    $strictUtf8 = New-Object System.Text.UTF8Encoding -ArgumentList $false, $true
    $decoded = New-Object System.Text.StringBuilder
    foreach ($piece in [regex]::Split($StoredName, '((?:%[0-9A-F]{2})+)')) {
        if ($piece.StartsWith('%')) {
            $bytes = [byte[]]@($piece.Substring(1).Split('%') | ForEach-Object { [Convert]::ToByte($_, 16) })
            try { $piece = $strictUtf8.GetString($bytes) } catch { return $null }
        }
        $null = $decoded.Append($piece)
    }
    return $decoded.ToString()
}

function Get-JsonField {
    # A field of an object ConvertFrom-Json made; throws where it is absent.
    param($JsonObject, [string]$Name)
    $property = $JsonObject.PSObject.Properties[$Name]
    if ($null -eq $property) { throw ('it has no {0}' -f $Name) }
    return $property.Value
}

function ConvertTo-ByteCount {
    # A number read from JSON as a count of bytes; throws for anything but a
    # whole number of at least 0. Pure.
    param($Value)
    if (($Value -isnot [int] -and $Value -isnot [long]) -or $Value -lt 0) { throw ('''{0}'' is not a count of bytes' -f $Value) }
    return [long]$Value
}

function ConvertFrom-UploadRecordText {
    # uploads.json's rows by the upload they name: Rows, a dictionary (case
    # kept) from the name ConvertFrom-StoredName gives to an array of
    # @{ HostPath; FileSize; StoredSize }, an index's own rows left out;
    # and Problems, one line for each line that could not be read. Pure.
    param([string]$Text)
    $rows = New-Object 'System.Collections.Generic.Dictionary[string,object]' -ArgumentList ([System.StringComparer]::Ordinal)
    $problems = @()
    $lineNumber = 0
    foreach ($line in $Text.Split("`n")) {
        $lineNumber++
        if ([string]::IsNullOrWhiteSpace($line)) { continue }
        try {
            $record = ConvertFrom-Json -InputObject $line
            $type = Get-JsonField $record 'Type'
            if ([string]::Equals([string]$type, 'idx', [StringComparison]::Ordinal)) { continue }
            if ($type -isnot [string] -or $type.Length -gt 0) { throw ('its Type ''{0}'' is not known' -f $type) }
            $row = @{
                HostPath   = [string](Get-JsonField $record 'vfs_path')
                FileSize   = ConvertTo-ByteCount (Get-JsonField $record 'file_size')
                StoredSize = ConvertTo-ByteCount (Get-JsonField $record 'uploaded_size')
            }
            $name = @(Get-JsonField $record '_Components') -join '/'
            if ($rows.ContainsKey($name)) { $rows[$name] = @($rows[$name]) + $row } else { $rows[$name] = @($row) }
        } catch {
            $problems += ('uploads.json line {0} could not be read: {1}' -f $lineNumber, (Get-EvidenceErrorMessage $_.Exception))
        }
    }
    return @{ Rows = $rows; Problems = $problems }
}

function Select-PaddingLogMessage {
    # The messages in log.json's text (JSON Lines, its field message) that
    # say a range was not copied whole. A line that says so and cannot be
    # read as JSON is given as it stands. Pure.
    param([string]$Text)
    foreach ($line in $Text.Split("`n")) {
        if (-not $line.Contains($PaddingLogPhrase)) { continue }
        try { $message = [string](Get-JsonField (ConvertFrom-Json -InputObject $line) 'message') } catch { $message = $line }
        if ($message.Contains($PaddingLogPhrase)) { $message }
    }
}

function Test-PaddingLogged {
    # Whether one of -Messages (Select-PaddingLogMessage) names the upload:
    # its stored name, or that after a '/', between ' in ' and ' - padding '.
    # Matched from the end, so that a name holding ' in ' is matched whole.
    # Pure.
    param([string[]]$Messages, [string]$StoredName)
    foreach ($message in $Messages) {
        $nameEnd = $message.LastIndexOf(' - padding ', [StringComparison]::Ordinal)
        if ($nameEnd -lt 0) { continue }
        $upToName = $message.Substring(0, $nameEnd)
        if ($upToName.EndsWith(' in ' + $StoredName, [StringComparison]::Ordinal) -or
            $upToName.EndsWith(' in /' + $StoredName, [StringComparison]::Ordinal)) { return $true }
    }
    return $false
}

function ConvertFrom-RangeIndexText {
    # An index's ranges in order, each @{ FileOffset; OriginalOffset;
    # FileLength; Length }. Throws, saying why, where the index cannot be
    # followed: another form, or ranges that do not cover the file one after
    # another from its start. Pure.
    param([string]$Text)
    $fields = @{ file_offset = 'FileOffset'; original_offset = 'OriginalOffset'; file_length = 'FileLength'; length = 'Length' }
    $index = ConvertFrom-Json -InputObject $Text
    if ($null -eq $index -or (@($index.PSObject.Properties | ForEach-Object { $_.Name }) -join '|') -cne 'ranges') {
        throw 'it is not one list of ranges'
    }
    $ranges = @()
    $covered = [long]0
    foreach ($entry in @(Get-JsonField $index 'ranges')) {
        $number = $ranges.Count + 1
        if ($entry -isnot [System.Management.Automation.PSCustomObject]) { throw ('its range {0} is not a range' -f $number) }
        $range = @{ FileOffset = [long]0; OriginalOffset = [long]0; FileLength = [long]0; Length = [long]0 }
        foreach ($property in $entry.PSObject.Properties) {
            if (-not $fields.ContainsKey($property.Name)) { throw ('its range {0} has a field not known, {1}' -f $number, $property.Name) }
            $range[$fields[$property.Name]] = ConvertTo-ByteCount $property.Value
        }
        if ($range.OriginalOffset -ne $covered) {
            throw ('its range {0} starts at byte {1}, the one before ends at {2}' -f $number,
                (Format-Count $range.OriginalOffset), (Format-Count $covered))
        }
        if ($range.FileLength -ne 0 -and $range.FileLength -ne $range.Length) {
            throw ('its range {0} is {1} bytes long and has {2} of data' -f $number, (Format-Count $range.Length), (Format-Count $range.FileLength))
        }
        $covered += $range.Length
        $ranges += $range
    }
    if ($ranges.Count -eq 0) { throw 'it lists no range' }
    return ,$ranges
}

function Get-CutEndText {
    # What is to be known of the end of a cut file, of which -StoredLength
    # bytes are held; -LaidOut: whether zeros are put for the rest. Pure.
    param([long]$StoredLength, [bool]$LaidOut)
    $standing = ''
    if ($LaidOut) { $standing = ' and stands as zeros' }
    if ($StoredLength -eq 0) { return 'nothing of it was read' + $standing }
    return ('the rest was not read{0}, and up to 1 MiB before it may be zeros not the file''s' -f $standing)
}

function Get-UploadDecision {
    # What is done with one stored upload, judged from lengths alone (ADR
    # 0002, 0003). With an index, S the stored bytes' length, L its ranges of
    # data added up, R what the collector recorded as stored:
    #   cut     S = R, below L  laid out as far as its bytes go, whether or
    #                           not the collector logged a range not whole
    #   padded  S above R, or that log line in any other case: not staged
    #   whole   S = L = R       laid out
    #   anything else           not staged
    # S against R, since the padding zeros are stored and not counted in R;
    # R below L alone would not tell a padded file from a cut one. S = R
    # below L: a copy cancelled in a range can log the line too, and none of
    # the zeros were stored, so the bytes held are at their places (cut: run;
    # padded: inferred, the collector's code as read).
    # With no index nothing is laid out and no place can be wrong: each file is
    # read as stored. F the file's length as its copy began:
    #   S below F               cut. R is a plain copy's last read alone, so S
    #                           above R shows no zeros without the log line
    #   S = F, R below F        a range read short, zeros in its place; or, R
    #                           no more than $CollectorCopyBytes, perhaps whole
    #   S above F and above R   the file grew, its copy cut or read short:
    #                           whether it is whole is not known
    #   anything else           whole; with the log line, not known
    # Zeros are told by the lengths; the log line stands for a cut as well (the
    # knowledge base; the cut ones run, the others inferred).
    # -Records: uploads.json's rows for it (ConvertFrom-UploadRecordText);
    # -Ranges: its index's (ConvertFrom-RangeIndexText), $null with no index.
    # Returns @{ Action; Cut; Padded; WholeNotKnown; StoredLength; WholeLength;
    # Reason }:
    #   Action - 'read as stored', 'lay out' or 'not staged' (Processing FAIL)
    #   Cut    - $true where the collection holds less than the file was
    #            (Processing WARN); WholeLength then the length it falls
    #            short of, StoredLength what is held of it
    #   Padded - $true where the collector padded, or may have padded, with
    #            zeros a range it could not read whole: a file read with them in
    #            it (Processing WARN), or one with an index, not staged. Not Cut
    #            by itself: the zeros can stand anywhere, so an event log's
    #            records are counted as a whole log's
    #   WholeNotKnown - $true where it is neither, and whether it is whole is
    #            not known all the same (Processing WARN)
    #   Reason - why, or $null for a whole file. On a file read and none of the
    #            three, what is to be known of it: a Warnings line, no grade
    # Pure.
    param([long]$StoredLength, [object[]]$Records = @(), [object[]]$Ranges = $null, [bool]$PaddingLogged = $false)
    $decision = @{ Action = 'not staged'; Cut = $false; Padded = $false; WholeNotKnown = $false; StoredLength = $StoredLength; WholeLength = $null; Reason = $null }
    if ($Records.Count -gt 1) {
        $decision.Reason = 'the collector''s uploads.json holds {0} rows for it: which lengths are its own is not known' -f $Records.Count
        return $decision
    }
    if ($null -eq $Ranges) {
        $decision.Action = 'read as stored'
        $reasons = @()
        if ($Records.Count -eq 0) {
            $reasons += 'the collector''s uploads.json holds no row for it: whether it is whole is not determined'
            if ($PaddingLogged) {
                $decision.Padded = $true
                $reasons += 'the collector logged a range it could not read whole, and zeros may stand there'
            }
        } else {
            $fileLength = $Records[0].FileSize
            $recordedLength = $Records[0].StoredSize
            $decision.WholeLength = $fileLength
            if ($StoredLength -lt $fileLength) {
                $decision.Cut = $true
                $reasons += 'stored shorter than the file: {0} of {1} bytes; {2}' -f (Format-Count $StoredLength), (Format-Count $fileLength),
                    (Get-CutEndText -StoredLength $StoredLength -LaidOut $false)
                if ($PaddingLogged -and $StoredLength -ne $recordedLength) {
                    $decision.Padded = $true
                    $reasons += 'the collector logged a range it could not read whole, and zeros may stand there'
                }
            } elseif ($StoredLength -gt $fileLength -and $StoredLength -gt $recordedLength) {
                $decision.WholeNotKnown = $true
                $reasons += ('stored in {0} bytes, more than the {1} the file had as its copy began and the {2} the collector recorded: ' +
                    'it grew, and its copy was cut or read short, so whether it is whole is not known') -f (Format-Count $StoredLength),
                    (Format-Count $fileLength), (Format-Count $recordedLength)
            } else {
                if ($StoredLength -ne $recordedLength) {
                    $reasons += 'stored in {0} bytes, the collector recorded {1}' -f (Format-Count $StoredLength), (Format-Count $recordedLength)
                }
                if ($recordedLength -lt $StoredLength) {
                    $decision.Padded = $true
                    if ($recordedLength -le $CollectorCopyBytes) {
                        $reasons += 'it may be whole, or hold zeros for a range the collector could not read whole'
                    } else {
                        $reasons += 'the collector could not read a range of it whole, and zeros stand there'
                    }
                } elseif ($PaddingLogged) {
                    $decision.WholeNotKnown = $true
                    $reasons += 'the collector logged a range it could not read whole, and its lengths show none: whether it is whole is not known'
                }
            }
        }
        if ($reasons.Count -gt 0) { $decision.Reason = $reasons -join '; ' }
        return $decision
    }
    if ($Records.Count -eq 0) {
        $decision.Reason = 'stored by ranges, and no row of the collector''s uploads.json is there to check its index against'
        return $decision
    }
    $dataLength = [long]0
    $laidOutLength = [long]0
    foreach ($range in $Ranges) {
        $dataLength += $range.FileLength
        $laidOutLength += $range.Length
    }
    $recordedLength = $Records[0].StoredSize
    $lengths = '{0} bytes stored, {1} recorded as stored, {2} of data by its index' -f (Format-Count $StoredLength),
        (Format-Count $recordedLength), (Format-Count $dataLength)
    $cutWithNoPadding = $StoredLength -eq $recordedLength -and $StoredLength -lt $dataLength
    if ($PaddingLogged -and -not $cutWithNoPadding) {
        $decision.Padded = $true
        $decision.Reason = 'stored by ranges, and the collector logged a range it could not copy whole ({0})' -f $lengths
    } elseif ($StoredLength -gt $recordedLength) {
        $decision.Padded = $true
        $decision.Reason = ('stored by ranges, and longer than the collector recorded as stored, the sign of a range it padded: ' +
            'later ranges'' places cannot be relied on ({0})') -f $lengths
    } elseif ($StoredLength -lt $recordedLength -or $StoredLength -gt $dataLength) {
        $decision.Reason = 'stored by ranges, and its lengths do not agree ({0})' -f $lengths
    } else {
        $problem = Get-RangeOffsetProblem -Ranges $Ranges -StoredLength $StoredLength
        if ($null -ne $problem) {
            $decision.Reason = 'stored by ranges, and its index cannot be followed: {0}' -f $problem
            return $decision
        }
        $decision.Action = 'lay out'
        $decision.WholeLength = $dataLength
        if ($cutWithNoPadding) {
            $decision.Cut = $true
            $decision.Reason = 'stored by ranges, shorter than the file: {0} of {1} bytes of data; {2}' -f
                (Format-Count $StoredLength), (Format-Count $dataLength), (Get-CutEndText -StoredLength $StoredLength -LaidOut $true)
        } elseif ($laidOutLength -lt $Records[0].FileSize) {
            $decision.Cut = $true
            $decision.StoredLength = $laidOutLength
            $decision.WholeLength = $Records[0].FileSize
            $decision.Reason = 'stored by ranges that cover less than the file: {0} of {1} bytes; {2}' -f
                (Format-Count $laidOutLength), (Format-Count $Records[0].FileSize), (Get-CutEndText -StoredLength $laidOutLength -LaidOut $false)
        } elseif (Test-GapInside -Ranges $Ranges) {
            $decision.Reason = 'rebuilt with a gap inside it, where the collector stored no data'
        }
    }
    return $decision
}

function Test-GapInside {
    # Whether data follows a range with none. One at the file's end alone is
    # ordinary: every rebuilt file that was compared with the host's own lacked
    # no more than its end, and was right (the knowledge base,
    # inferred, 346 files). Pure.
    param([object[]]$Ranges)
    $gapBefore = $false
    foreach ($range in $Ranges) {
        if ($range.FileLength -gt 0) {
            if ($gapBefore) { return $true }
        } elseif ($range.Length -gt 0) {
            $gapBefore = $true
        }
    }
    return $false
}

function Get-RangeOffsetProblem {
    # Why the ranges' places in the stored bytes cannot be followed, or
    # $null: each range's data starts where the data before it ends, and
    # after a cut at the stored bytes' end, since the collector counts the
    # places from what it read. Pure.
    param([object[]]$Ranges, [long]$StoredLength)
    $dataBefore = [long]0
    for ($i = 0; $i -lt $Ranges.Count; $i++) {
        $expected = [Math]::Min($dataBefore, $StoredLength)
        if ($Ranges[$i].FileOffset -ne $expected) {
            return ('range {0} is placed at stored byte {1}, the data before it ends at {2}' -f ($i + 1),
                (Format-Count $Ranges[$i].FileOffset), (Format-Count $expected))
        }
        $dataBefore += $Ranges[$i].FileLength
    }
    return $null
}

function Write-LaidOutUpload {
    # Writes to -Target the file an upload stored by ranges stands for: each
    # range's data from -Source, read forward once, and zeros for a range
    # with none and for data past -StoredLength (a cut file). The zeros are
    # written, never left to the file system. Throws where the source ends
    # before -StoredLength bytes. The ranges: judged by Get-UploadDecision.
    param([System.IO.Stream]$Source, [System.IO.Stream]$Target, [object[]]$Ranges, [long]$StoredLength)
    $buffer = New-Object byte[] $CopyPieceBytes
    $zeros = New-Object byte[] $CopyPieceBytes
    $storedLeft = $StoredLength
    foreach ($range in $Ranges) {
        $dataLeft = [Math]::Min($range.FileLength, $storedLeft)
        $zerosLeft = $range.Length - $dataLeft
        $storedLeft -= $dataLeft
        while ($dataLeft -gt 0) {
            $read = $Source.Read($buffer, 0, [int][Math]::Min([long]$buffer.Length, $dataLeft))
            if ($read -le 0) { throw ('its stored bytes ended {0} bytes early' -f (Format-Count ($dataLeft + $storedLeft))) }
            $Target.Write($buffer, 0, $read)
            $dataLeft -= $read
        }
        while ($zerosLeft -gt 0) {
            $count = [int][Math]::Min([long]$zeros.Length, $zerosLeft)
            $Target.Write($zeros, 0, $count)
            $zerosLeft -= $count
        }
    }
}

# The files a run reads: chosen from the listing alone, then staged. One
# record a file, in $Run.FilesToRead (New-FileToRead): the steps that run
# the tools read each file at its ReadPath and no other. In an extracted
# collection an upload stored by ranges stays in its folder as its bare
# ranges: that folder is never given to a tool whole where a record in it
# has another ReadPath, or none.

function New-FileToRead {
    # A record of $Run.FilesToRead, before staging.
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '',
        Justification = 'Makes a hashtable in memory; changes nothing outside it.')]
    param([hashtable]$File, [string]$StoredName, [string[]]$Tools, [string]$Role, $HostPath, [bool]$Beside, $Installation)
    return @{
        InputPath    = $File.Path       # its path in the input, as listed
        StoredName   = $StoredName      # the same from the collection's root, '/' between parts
        Tools        = $Tools           # the names of the tools that read it; a side file's, its main file's
        Role         = $Role            # what it is, as $FileRoles names it
        Main         = $null            # a side file's main file: its record; $null for a main file
        HostPath     = $HostPath        # its path on the examined host, or $null (loose files)
        Installation = $Installation    # the one it is of, 'current' or 'previous' (Windows.old); $null, not known (loose files)
        Length       = $File.Length     # its length as the input stores it
        StoredAt     = $File['StoredAt'] # where in the input its content is, for one KAPE left out as a duplicate
                                        # (Read-KapeRecord): InputPath is then where it would have been; else $null
        Beside       = $Beside          # whether it is a loose file beside a collection
        Index        = $null            # its index's listing row, where it is stored by ranges
        SetCopied    = $false           # a main file, for its side files too: whether it is not read in place, one of
                                        # them stored by ranges or under another path (StoredAt), a side file not staged (Set-FileDecision), or an event
                                        # log where another is left out (Select-FileToRead)
        Decision     = $null            # what is done with it, and why (Get-UploadDecision's form, and its Ranges)
        HostTimes    = $null            # of a role whose TimesKept is $true: its own times on the host (Get-FileHostTime's), $null
                                        # where the collector recorded none
        LogsListedEmpty = [string[]]@() # a hive's: the endings of its transaction logs that the collector lists with 0 bytes (Set-LogListedEmpty)
        # Set by staging:
        ToolsGoneWithout = [string[]]@() # those of Tools the run goes on without, at the analyst's request
        How          = $null            # 'in place', 'extracted', 'laid out', 'copied', 'not staged' (Processing
                                        # FAIL) or 'not needed' (none of its tools is run, at the analyst's request)
        ReadPath     = $null            # where a tool reads it (\\?\ form); $null where it is not read
        Reason       = $null            # why it was not staged or is a part read, or what is to be known of it
    }
}

function Get-FileRole {
    # The row of $FileRoles of this name. Pure.
    param([string]$Name)
    foreach ($role in $FileRoles) { if ($role['Role'] -ceq $Name) { return $role } }
}

function Get-RuleInstallation {
    # Whose file a path on the examined host is by a rule of
    # $FilesToReadRules: 'current' where its folder is the rule's, 'previous'
    # where it is that below Windows.old and the rule takes it, else $null.
    # The file's name is not looked at. -Comparison: how two folder names are
    # compared; as -eq compares them where it is not given. Pure.
    param([string]$HostPath, [hashtable]$Rule, [StringComparison]$Comparison = [StringComparison]::InvariantCultureIgnoreCase)
    $parts = $HostPath.Substring(3).Split('\')   # below the drive, the file's name last
    $folders = @($parts | Select-Object -First ($parts.Count - 1))
    foreach ($place in (Get-RulePlace -Rule $Rule)) {
        if ($folders.Count -ne $place.Folders.Count -and -not ($Rule['FoldersBelow'] -and $folders.Count -gt $place.Folders.Count)) { continue }
        if (-not (Test-FolderStart -Folders $folders -Start $place.Folders -Comparison $Comparison)) { continue }
        if ($null -ne $place.NotBelow -and (Test-FolderStart -Folders $folders -Start $place.NotBelow -Comparison $Comparison)) { continue }
        return $place.Installation
    }
    return $null
}

function Get-RulePlace {
    # A rule's folder in each installation it is taken from: @{ Installation;
    # Folders; NotBelow }, the folders' names in order, below the drive;
    # NotBelow those of the folder left out, $null for none. Pure.
    param([hashtable]$Rule)
    $folders = $Rule['HostFolder'].Split('\')
    $notBelow = $null
    if ($null -ne $Rule['NotBelow']) { $notBelow = $Rule['NotBelow'].Split('\') }
    @{ Installation = 'current'; Folders = $folders; NotBelow = $notBelow }
    if (-not $Rule['BelowWindowsOld']) { return }
    if ($null -ne $notBelow) { $notBelow = @('Windows.old') + $notBelow }
    @{ Installation = 'previous'; Folders = @('Windows.old') + $folders; NotBelow = $notBelow }
}

function Test-FolderStart {
    # Whether a path's folders (-Folders) begin with those of -Start, a * there
    # standing for any one folder's name. Pure.
    param([string[]]$Folders, [string[]]$Start, [StringComparison]$Comparison)
    if ($Folders.Count -lt $Start.Count) { return $false }
    for ($i = 0; $i -lt $Start.Count; $i++) {
        if ($Start[$i] -eq '*') { if ($Folders[$i] -eq '') { return $false } }
        elseif (-not [string]::Equals($Folders[$i], $Start[$i], $Comparison)) { return $false }
    }
    return $true
}

function Get-MainFileKey {
    # What a side file and its main file share, for a side role's BesideBy:
    # the main file's stored name ('name') or its folder ('folder'), and
    # whether both are beside a collection. -SideFile: whether -File is the
    # side file. Pure.
    param([hashtable]$File, [string]$BesideBy, [bool]$SideFile)
    $shared = $File.StoredName
    if ($BesideBy -ceq 'folder') { $shared = $shared.Substring(0, $shared.LastIndexOf('/') + 1) }
    elseif ($SideFile) { $shared = $shared.Substring(0, $shared.LastIndexOf('.')) }
    return ('{0}|{1}' -f $File.Beside, $shared)
}

function Get-SourcePathText {
    # A file's source path as not-read.csv gives it. Pure.
    param([hashtable]$File)
    if ($null -eq $File.HostPath) { return 'not determined (a loose file)' }
    return $File.HostPath
}

function Get-StoredHostPath {
    # The host path (<letter>:\...) a collection's stored name stands for,
    # the device form's \\.\ left out; $null where it stands for none. latro
    # and KAPE escape nothing (the knowledge base): a % in their
    # names, as in an event log's %4, is the file's own; KAPE stores a few files
    # under another name ($KapeStoredNames). -Layout: the intake's. Pure.
    param([string]$StoredName, [string]$Layout = 'Velociraptor')
    if ($PlainNameLayouts -ccontains $Layout) {
        if ($StoredName -notmatch '^(?<drive>[a-z])/(?<path>.+)$') { return $null }
        $drive = $Matches['drive'] + ':\'
        $path = $Matches['path'].Replace('/', '\')
        if ($Layout -ceq 'KAPE') { foreach ($name in $KapeStoredNames) { if ($path -eq $name['Stored']) { $path = $name['OnHost'] } } }
        return $drive + $path
    }
    $decoded = ConvertFrom-StoredName -StoredName $StoredName
    if ($null -eq $decoded) { return $null }
    $uploadsFolder = [regex]::Escape($VelociraptorCollectionRoot[0]['UploadsFolder'])
    if ($decoded -notmatch ('^{0}[^/]+/(?:\\\\\.\\)?(?<path>[a-z]:/.+)$' -f $uploadsFolder)) { return $null }
    return $Matches['path'].Replace('/', '\')
}

function Get-ShadowCopyPath {
    # Where in a shadow copy a collection's stored name says its file was:
    # @{ Device; Path }, the shadow copy's device and the path below it; $null
    # where it says none. Told by the device's name, never by the accessor's
    # folder: live files stand in uploads/ntfs_vss/ too (the knowledge base,
    # inferred). No drive letter is known: the device's number names
    # no volume. In KAPE's output it is the folder at the root, named by the
    # copy's number ($KapeShadowCopyFolderPattern). -Layout: the intake's. Pure.
    param([string]$StoredName, [string]$Layout = 'Velociraptor')
    if ($PlainNameLayouts -ccontains $Layout) {
        $folder, $path = $StoredName -split '/', 2
        if ($Layout -cne 'KAPE' -or $folder -notmatch $KapeShadowCopyFolderPattern) { return $null }
        return @{ Device = $folder; Path = $path.Replace('/', '\') }
    }
    $decoded = ConvertFrom-StoredName -StoredName $StoredName
    if ($null -eq $decoded) { return $null }
    $uploadsFolder = [regex]::Escape($VelociraptorCollectionRoot[0]['UploadsFolder'])
    if ($decoded -notmatch ('^{0}[^/]+/(?<device>\\\\\?\\GLOBALROOT\\Device\\HarddiskVolumeShadowCopy[0-9]+)/(?<path>.+)$' -f $uploadsFolder)) { return $null }
    return @{ Device = $Matches['device']; Path = $Matches['path'].Replace('/', '\') }
}

function Get-FilePassedOver {
    # not-read.csv's row for a file of a collection that a rule names and whose
    # stored name gives no path on a drive; $null where it is not one to read:
    # not an upload, in a shadow copy but in no folder of a rule that names it,
    # or an event log left out by its name (-EventLogFiles: Select-FileToRead).
    # -Rules: those whose NamePattern its name matches. -Layout: the intake's;
    # every file of latro's is below a drive folder, and of KAPE's output only
    # a shadow copy's files are told. Pure.
    param([hashtable]$File, [string]$StoredName, [object[]]$Rules, [string[]]$EventLogFiles, [string]$Layout = 'Velociraptor')
    $shadowCopy = Get-ShadowCopyPath -StoredName $StoredName -Layout $Layout
    $isPlainName = $PlainNameLayouts -ccontains $Layout
    if ($isPlainName -and $null -eq $shadowCopy) { return $null }
    if (-not $isPlainName -and -not $StoredName.StartsWith($VelociraptorCollectionRoot[0]['UploadsFolder'], [StringComparison]::OrdinalIgnoreCase)) { return $null }
    $rule = $Rules[0]
    $sourcePath = 'not determined (its stored name gives none)'
    $reason = $NoDrivePathReason
    if ($null -ne $shadowCopy) {
        # A rule is held against the folders below the drive, whatever its letter.
        $rule = @($Rules | Where-Object { $null -ne (Get-RuleInstallation -HostPath ('C:\' + $shadowCopy.Path) -Rule $_) })[0]
        if ($null -eq $rule) { return $null }
        $sourcePath = $shadowCopy.Device + '\' + $shadowCopy.Path
        $reason = $ShadowCopyReason
    }
    if ($rule['Role'] -ceq 'event log' -and $null -ne $EventLogFiles) {
        $name = $StoredName.Substring($StoredName.LastIndexOf('/') + 1)
        if (-not $isPlainName) { $name = ConvertFrom-StoredName -StoredName $name }
        if ($null -ne $name -and -not (Test-EventLogToRead -Name $name -LogFiles $EventLogFiles)) { return $null }
    }
    return (New-NotReadRow -Path $File.Path -SourcePath $sourcePath -Artefact (Get-FileRole -Name $rule['Role'])['Artefact'] -Reason $reason)
}

function Test-EventLogToRead {
    # Whether an event log of a collection is read, by its file's name on the
    # host. Not read: one whose name shows that it is another log than those
    # of -LogFiles (the File of each of $EventLogs), so that no event read is
    # written to it. A name shows its log where it holds %4, which stands for
    # the / in the log's name; it is one of -LogFiles where it holds the name
    # of one that has %4 too, as an archive's (Archive-<log>-<time>.evtx) or a
    # copy's does. Any other name tells nothing, and its log is read. Pure.
    param([string]$Name, [string[]]$LogFiles)
    if (-not $Name.Contains('%4')) { return $true }
    foreach ($logFile in $LogFiles) {
        $logName = $logFile.Substring(0, $logFile.LastIndexOf('.'))
        if ($logName.Contains('%4') -and $Name.IndexOf($logName, [StringComparison]::OrdinalIgnoreCase) -ge 0) { return $true }
    }
    return $false
}

function Get-KindNotRead {
    # What the input holds of each of -Kinds ($KindsNotRead), a file counted
    # for the first that matches it and a kind with nothing left out:
    # @{ Kind; Tool; Count; IndexCount }.
    # -Others: the files no rule chose, each @{ Name; HostPath; HasIndex },
    # HostPath $null for a loose file. IndexCount: the range indexes of the
    # files counted. Pure.
    param([object[]]$Kinds, $Others)
    $counts = @(foreach ($kind in $Kinds) { @{ Kind = $kind['Kind']; Tool = $kind['Tool']; Count = 0; IndexCount = 0 } })
    foreach ($file in $Others) {
        for ($i = 0; $i -lt $Kinds.Count; $i++) {
            if ($file['Name'] -notmatch $Kinds[$i]['NamePattern']) { continue }
            if ($null -ne $file['HostPath'] -and ($file['HostPath'].Substring(3) -replace '^Windows\.old\\', '') -notmatch $Kinds[$i]['HostPattern']) { continue }
            $counts[$i]['Count']++
            if ($file['HasIndex']) { $counts[$i]['IndexCount']++ }
            break
        }
    }
    foreach ($count in $counts) { if ($count['Count'] -gt 0) { $count } }
}

function Get-RecycleBinItem {
    # The deleted items ($R...) a collection holds in its Recycle Bins, by their
    # paths on the host, each once: of a deleted folder its own path, never its
    # files'. Their content is not read. An item whose $I file is there and that
    # is not itself among them can have been restored, or was not collected: with
    # none at all, the collection says nothing of them. A deleted folder with
    # no file in it is never among them: only files are listed.
    # -StoredNames: the collection's that can be one. Pure.
    param([string[]]$StoredNames, [string]$Layout)
    $items = New-Object 'System.Collections.Generic.HashSet[string]' -ArgumentList ([System.StringComparer]::OrdinalIgnoreCase)
    foreach ($storedName in $StoredNames) {
        $hostPath = Get-StoredHostPath -StoredName $storedName -Layout $Layout
        if ($null -eq $hostPath -or $hostPath -notmatch '^(?<item>[a-z]:\\\$Recycle\.Bin\\(?:(?!\$R)[^\\]+\\)?\$R[^\\]+)(?:\\|$)') { continue }
        if ($items.Add($Matches['item'])) { $Matches['item'] }
    }
}

function Get-StartupFile {
    # The record (New-FileToRead) of a file of a collection in a Startup folder
    # ($StartupFolders), read by no tool; nothing for any other file. -StoredName:
    # its path from the collection's root. Pure.
    param([hashtable]$File, [string]$StoredName, [string]$Layout)
    if ($StoredName.IndexOf('/Startup/', [StringComparison]::OrdinalIgnoreCase) -lt 0) { return }
    $hostPath = Get-StoredHostPath -StoredName $StoredName -Layout $Layout
    if ($null -eq $hostPath) { return }
    foreach ($folder in $StartupFolders) {
        $installation = Get-RuleInstallation -HostPath $hostPath -Rule $folder
        if ($null -ne $installation) { return New-FileToRead -File $File -StoredName $StoredName -Tools @() -Role 'Startup folder file' -HostPath $hostPath -Beside $false -Installation $installation }
    }
}

function Select-FileToRead {
    # The files of a listing that a run reads, by -Rules ($FilesToReadRules):
    # in a collection by name and host path; loose files, beside a
    # collection too, by name alone. Returns @{ Files; NotRead; UploadRecords;
    # Log; Manifest; KapeLogs; ArtifactUploads; ArtifactMatches; KindsNotRead; RecycleBinItems;
    # StartupFiles }:
    # the main files' records by role, in the order of -Roles
    # ($FileRoles), then in the listing's, each followed by its side files,
    # ordered the same; rows for not-read.csv for the side files with no main
    # file beside them, and for the files of a collection that a rule names and
    # no path on a drive is known of (Get-FilePassedOver), and for a virtual disk
    # outside a collection; the listing rows
    # of the collector's uploads.json and log.json, and, where the times of a file
    # chosen are needed ($FileRoles, TimesKept), of each file of its results
    # that holds them (ArtifactUploads). RecycleBinItems: Get-RecycleBinItem's,
    # empty where no $I file is chosen. StartupFiles: Get-StartupFile's, whose
    # times are needed too. -CollectionRoot: the folder of the input an extracted
    # collection's root is, '' where it is the input itself; its stored names
    # are taken from there. -EventLogFiles: in a collection, the event logs
    # are those Test-EventLogToRead takes by it, and where it leaves one out,
    # none is read in place: EvtxECmd takes a folder whole or one file, and a
    # process for each log takes longer than copying them (measured). Every
    # one where it is not given, and every loose one, whose name may not be
    # its log's. -Layout: whose collection it is, the intake's; of latro's, the
    # listing row of its manifest too (Manifest), and of KAPE's output those of
    # its logs (KapeLogs). -Kinds: what Get-KindNotRead tells of the files not chosen.
    # Pure.
    param([object[]]$Files, [bool]$Recognised, [object[]]$Rules, [object[]]$Roles = $FileRoles, [string]$CollectionRoot = '', [string[]]$EventLogFiles = $null,
        [object[]]$Kinds = $KindsNotRead, [string]$Layout = 'Velociraptor')
    $byRole = @{}
    foreach ($role in $Roles) { $byRole[$role['Role']] = New-Object 'System.Collections.Generic.List[object]' }
    $rootPrefix = "$CollectionRoot".Replace('\', '/').TrimEnd('/')
    if ($rootPrefix -ne '') { $rootPrefix += '/' }
    $indexes = New-Object 'System.Collections.Generic.Dictionary[string,object]' -ArgumentList ([System.StringComparer]::OrdinalIgnoreCase)
    $collectorFiles = @{}
    $artifactUploadsNames = @(foreach ($name in $VelociraptorCollectionRoot[0]['TargetsUploads'], $LatroArtifactUploads) { $VelociraptorCollectionRoot[0]['ResultsFolder'] + $name })
    $artifactUploads = @()
    $matchesListingNames = @(foreach ($name in $ArtifactMatchesNames) { $VelociraptorCollectionRoot[0]['ResultsFolder'] + $name })
    $artifactMatches = @()
    $deletedNames = New-Object 'System.Collections.Generic.List[string]'   # stored names that can be a deleted item's, or lie below one
    $logLeftOut = $false
    $others = New-Object 'System.Collections.Generic.List[object]'   # files no rule chose, whose name is one of a kind not read
    $startupFiles = New-Object 'System.Collections.Generic.List[object]'
    $passedOver = New-Object 'System.Collections.Generic.List[object]'   # not-read.csv's rows of files no path on a drive is known of
    $kindPatterns = @($Kinds | ForEach-Object { '(?:' + $_['NamePattern'] + ')' }) -join '|'
    foreach ($file in $Files) {
        $storedName = $file.Path.Replace('\', '/')
        $inCollection = $Recognised -and -not $file.ContainsKey('Beside') -and
            $storedName.StartsWith($rootPrefix, [StringComparison]::OrdinalIgnoreCase)
        if ($inCollection) { $storedName = $storedName.Substring($rootPrefix.Length) }
        # latro and KAPE store no file by ranges: there it is a file's own name.
        if ($storedName.EndsWith($RangeIndexSuffix, [StringComparison]::OrdinalIgnoreCase) -and -not ($inCollection -and $PlainNameLayouts -ccontains $Layout)) {
            $indexes[('{0}|{1}' -f $inCollection, $storedName)] = $file
            continue
        }
        if ($inCollection -and -not $storedName.Contains('/')) { $collectorFiles[$storedName] = $file; continue }
        if ($inCollection -and $artifactUploadsNames -contains $storedName) { $artifactUploads += $file }
        if ($inCollection -and $matchesListingNames -contains $storedName) { $artifactMatches += $file }
        if ($inCollection -and $storedName.IndexOf('/$R', [StringComparison]::OrdinalIgnoreCase) -ge 0) { $deletedNames.Add($storedName) }
        $name = $storedName.Substring($storedName.LastIndexOf('/') + 1)
        if (-not $inCollection -and $name -match $VirtualDiskNamePattern) {
            $passedOver.Add((New-NotReadRow -Path $file.Path -SourcePath 'not determined (a loose file)' -Reason $VirtualDiskReason))
            continue
        }
        $ruled = $false
        $rulesWithNoPath = @()   # those that name the file, where its stored name gives no path on a drive
        foreach ($rule in $Rules) {
            if ($name -notmatch $rule['NamePattern']) { continue }
            $hostPath = $null
            $installation = $null
            if ($inCollection) {
                $hostPath = Get-StoredHostPath -StoredName $storedName -Layout $Layout
                if ($null -eq $hostPath) { $rulesWithNoPath += $rule; continue }
                $installation = Get-RuleInstallation -HostPath $hostPath -Rule $rule
                if ($null -eq $installation) { continue }
                if ($rule['Role'] -ceq 'event log' -and $null -ne $EventLogFiles -and
                    -not (Test-EventLogToRead -Name $hostPath.Substring($hostPath.LastIndexOf('\') + 1) -LogFiles $EventLogFiles)) { $logLeftOut = $true; $ruled = $true; break }
            }
            $byRole[$rule['Role']].Add((New-FileToRead -File $file -StoredName $storedName -Tools $rule['Tools'] -Role $rule['Role'] -HostPath $hostPath `
                -Beside ($Recognised -and -not $inCollection) -Installation $installation))
            $ruled = $true
            break
        }
        if ($rulesWithNoPath.Count -gt 0) {
            $row = Get-FilePassedOver -File $file -StoredName $storedName -Rules $rulesWithNoPath -EventLogFiles $EventLogFiles -Layout $Layout
            if ($null -ne $row) { $passedOver.Add($row) }
        }
        if ($inCollection -and -not $ruled) { foreach ($startupFile in (Get-StartupFile -File $file -StoredName $storedName -Layout $Layout)) { $startupFiles.Add($startupFile) } }
        if ($ruled -or $kindPatterns -eq '' -or $name -notmatch $kindPatterns) { continue }
        $hostPath = $null
        if ($inCollection) {
            $hostPath = Get-StoredHostPath -StoredName $storedName -Layout $Layout
            if ($null -eq $hostPath) { continue }
        }
        $others.Add(@{ Name = $name; HostPath = $hostPath; IndexKey = ('{0}|{1}{2}' -f $inCollection, $storedName, $RangeIndexSuffix); HasIndex = $false })
    }
    foreach ($other in $others) { $other['HasIndex'] = $indexes.ContainsKey($other['IndexKey']) }
    if ($logLeftOut) { foreach ($file in $byRole['event log']) { if (-not $file.Beside) { $file.SetCopied = $true } } }
    $sideRoles = @($Roles | Where-Object { $null -ne $_['Main'] })
    $sideFilesByKey = @{}   # a side role's name to its files by what they share with their main file
    foreach ($role in $sideRoles) {
        $byKey = New-Object 'System.Collections.Generic.Dictionary[string,object]' -ArgumentList ([System.StringComparer]::OrdinalIgnoreCase)
        foreach ($sideFile in $byRole[$role['Role']]) {
            $key = Get-MainFileKey -File $sideFile -BesideBy $role['BesideBy'] -SideFile $true
            if (-not $byKey.ContainsKey($key)) { $byKey[$key] = New-Object 'System.Collections.Generic.List[object]' }
            $byKey[$key].Add($sideFile)
        }
        $sideFilesByKey[$role['Role']] = $byKey
    }
    $chosen = New-Object 'System.Collections.Generic.List[object]'
    foreach ($mainRole in $Roles) {
        if ($null -ne $mainRole['Main']) { continue }
        foreach ($mainFile in $byRole[$mainRole['Role']]) {
            $chosen.Add($mainFile)
            foreach ($role in $sideRoles) {
                if ($role['Main'] -cne $mainRole['Role']) { continue }
                $key = Get-MainFileKey -File $mainFile -BesideBy $role['BesideBy'] -SideFile $false
                if (-not $sideFilesByKey[$role['Role']].ContainsKey($key)) { continue }
                foreach ($sideFile in $sideFilesByKey[$role['Role']][$key]) {
                    # Two main files whose names differ by letter case alone:
                    # the first has them.
                    if ($null -ne $sideFile.Main) { continue }
                    $sideFile.Main = $mainFile
                    $sideFile.Tools = $mainFile.Tools
                    $chosen.Add($sideFile)
                }
            }
        }
    }
    foreach ($file in $chosen) {
        if ($null -ne $file.StoredAt) {
            if ($null -ne $file.Main) { $file.Main.SetCopied = $true } else { $file.SetCopied = $true }
        }
        $indexKey = '{0}|{1}{2}' -f ($Recognised -and -not $file.Beside), $file.StoredName, $RangeIndexSuffix
        if (-not $indexes.ContainsKey($indexKey)) { continue }
        $file.Index = $indexes[$indexKey]
        if ($null -ne $file.Main) { $file.Main.SetCopied = $true } else { $file.SetCopied = $true }
    }
    $notRead = @(foreach ($role in $sideRoles) {
        foreach ($sideFile in $byRole[$role['Role']]) {
            if ($null -ne $sideFile.Main) { continue }
            New-NotReadRow -Path $sideFile.InputPath -SourcePath (Get-SourcePathText $sideFile) -Artefact $role['Artefact'] -Reason $role['NoMain']
        }
    })
    $rolesWithTimes = @($Roles | Where-Object { $_['TimesKept'] } | ForEach-Object { $_['Role'] })
    if ($Layout -cne 'Velociraptor' -or ($startupFiles.Count -eq 0 -and @($chosen | Where-Object { $rolesWithTimes -ccontains $_.Role }).Count -eq 0)) { $artifactUploads = @() }
    if ($Layout -cne 'Velociraptor' -or @($chosen | Where-Object { $_.Role -cin @('hive', 'Amcache hive') }).Count -eq 0) { $artifactMatches = @() }
    $recycleBinItems = @()
    if ($byRole.ContainsKey('Recycle Bin $I file') -and $byRole['Recycle Bin $I file'].Count -gt 0) { $recycleBinItems = @(Get-RecycleBinItem -StoredNames $deletedNames -Layout $Layout) }
    $manifest = $null
    if ($Layout -ceq 'latro') { $manifest = $collectorFiles[$LatroManifestName] }
    $kapeLogs = @()
    if ($Layout -ceq 'KAPE') { $kapeLogs = @($collectorFiles.Keys | Where-Object { $_ -match $KapeLogNamePattern } | ForEach-Object { $collectorFiles[$_] }) }
    return @{
        Files = $chosen; NotRead = @($notRead) + $passedOver.ToArray(); Manifest = $manifest; KapeLogs = $kapeLogs
        KindsNotRead = @(Get-KindNotRead -Kinds $Kinds -Others $others)
        UploadRecords = $collectorFiles[$VelociraptorCollectionRoot[0]['Uploads']]
        Log = $collectorFiles[$VelociraptorCollectionRoot[0]['Log']]
        ArtifactUploads = $artifactUploads; ArtifactMatches = $artifactMatches; RecycleBinItems = $recycleBinItems
        StartupFiles = $startupFiles.ToArray()
    }
}

function Invoke-FileChoice {
    # The step 'choosing the files to read': keeps the files in
    # $Run.FilesToRead. Reads no file but KAPE's logs, whose duplicates are
    # files to choose from too: they are added to $Run.Intake.Files. Throws
    # where there is none to read (ADR 0003).
    param([hashtable]$Run)
    $kapeRecord = $null
    if ($Run.Intake['Layout'] -ceq 'KAPE') {
        $kapeRecord = Read-KapeRecord -Intake $Run.Intake -Rules $FilesToReadRules -EventLogFiles @($EventLogs | ForEach-Object { $_['File'] })
        foreach ($duplicate in $kapeRecord.Duplicates) { $Run.Intake.Files.Add($duplicate) }
        Write-KapeRecord -KapeRecord $kapeRecord
    }
    # CollectionRoot may be absent from the intake: $null is then taken as ''.
    $chosen = Select-FileToRead -Files $Run.Intake.Files -Recognised $Run.Intake.Recognised -Rules $FilesToReadRules `
        -CollectionRoot $Run.Intake['CollectionRoot'] -EventLogFiles @($EventLogs | ForEach-Object { $_['File'] }) -Layout ([string]$Run.Intake['Layout'])
    $Run.FilesToRead = $chosen.Files
    $Run.CollectorRecords = @{ Uploads = $chosen.UploadRecords; Log = $chosen.Log; Manifest = $chosen.Manifest; KapeLogs = $chosen.KapeLogs; Kape = $kapeRecord
        ArtifactUploads = $chosen.ArtifactUploads; ArtifactMatches = $chosen.ArtifactMatches }
    $Run.RecycleBinItems = $chosen.RecycleBinItems
    $Run.StartupFiles = $chosen.StartupFiles
    $Run.FilesPassedOver = $chosen.NotRead
    $Run.KindsNotRead = $chosen.KindsNotRead
    foreach ($row in $chosen.NotRead) { Add-NotReadRow -Path $Run.NotReadPath -Row $row }
    $counts = @(foreach ($role in $FileRoles) {
        $ofRole = @($chosen.Files | Where-Object { $_.Role -ceq $role['Role'] })
        '{0}: {1}' -f $role['Role'], (Format-Count $ofRole.Count)
    })
    Write-RunLogField 'Files to read' ($counts -join "`n")
    if ($Run.FilesToRead.Count -gt 0) { return }
    $notListed = ''
    if ($Run.Intake.Unlisted.Count -gt 0) {
        $notListed = "`nfolders that could not be listed: {0}, the first:`n  {1}" -f (Format-Count $Run.Intake.Unlisted.Count), $Run.Intake.Unlisted[0]
    }
    $wherePassedOver = ''
    if ($chosen.NotRead.Count -gt 0) {
        $wherePassedOver = "`nfiles it passed over: {0},`neach in {1} with its reason, the first:`n  {2}:`n  {3}" -f
            (Format-Count $chosen.NotRead.Count), $NotReadFileName, $chosen.NotRead[0].Path, $chosen.NotRead[0].Reason
    }
    # Each line at most 61 columns: run.log and the console start it at 19.
    throw (("{0}`nholds no file this release reads:`ngive the path of a collection, or of its files (event logs,`n" +
        "registry hives, Prefetch files, SRUM databases, Amcache.hve,`nshortcut files, Jump Lists, Recycle Bin `$I files,`nRecentFileCache.bcf){1}{2}") -f $Run.Intake.InputPath, $notListed, $wherePassedOver)
}

function New-Crc32Stream {
    # The compiled Crc32Stream over a stream: reads it, and keeps the CRC-32
    # of what was read.
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '',
        Justification = 'Makes a stream that reads; changes nothing outside it.')]
    param([System.IO.Stream]$Source)
    return (New-Object -TypeName (Get-CompiledHelperType -Name 'Crc32Stream').FullName -ArgumentList $Source)
}

function Read-StreamPart {
    # -Count bytes of a stream from -Offset; throws where it ends before.
    param([System.IO.Stream]$Stream, [long]$Offset, [int]$Count)
    if ($Offset -lt 0 -or $Offset + $Count -gt $Stream.Length) { throw 'the zip''s directory lies outside the zip' }
    $bytes = New-Object byte[] $Count
    $Stream.Position = $Offset
    $filled = 0
    while ($filled -lt $Count) {
        $read = $Stream.Read($bytes, $filled, $Count - $filled)
        if ($read -le 0) { throw 'the zip ended before its directory did' }
        $filled += $read
    }
    return ,$bytes
}

function Get-ZipDirectoryRecord {
    # Each entry's name, CRC-32 and compression method as the zip's central
    # directory records them, in its order: @{ Names; Crc32s; Methods }. .NET
    # Framework's zip reader neither checks a CRC-32 nor gives the recorded one,
    # nor the method. The layout: PKWARE's
    # APPNOTE.TXT 4.3.12 (an entry), 4.3.14 to 4.3.16 (the directory's end,
    # Zip64's among them). Throws where the directory does not follow it.
    param([System.IO.Stream]$Stream)
    # The end record is 22 bytes and a comment of at most 65,535.
    $tailLength = [int][Math]::Min($Stream.Length, [long]65557)
    $tailStart = $Stream.Length - $tailLength
    $tail = Read-StreamPart -Stream $Stream -Offset $tailStart -Count $tailLength
    $end = $tailLength - 22
    while ($end -ge 0 -and [BitConverter]::ToUInt32($tail, $end) -ne 0x06054b50) { $end-- }
    if ($end -lt 0) { throw 'the zip''s directory has no end record' }
    $count = [long][BitConverter]::ToUInt16($tail, $end + 10)
    $size = [long][BitConverter]::ToUInt32($tail, $end + 12)
    $start = [long][BitConverter]::ToUInt32($tail, $end + 16)
    # A field at its highest value stands for the Zip64 end record's.
    if ($count -eq [uint16]::MaxValue -or $size -eq [uint32]::MaxValue -or $start -eq [uint32]::MaxValue) {
        $locator = Read-StreamPart -Stream $Stream -Offset ($tailStart + $end - 20) -Count 20
        if ([BitConverter]::ToUInt32($locator, 0) -ne 0x07064b50) { throw 'the zip''s Zip64 directory is not found' }
        $record = Read-StreamPart -Stream $Stream -Offset ([BitConverter]::ToInt64($locator, 8)) -Count 56
        if ([BitConverter]::ToUInt32($record, 0) -ne 0x06064b50) { throw 'the zip''s Zip64 directory is not found' }
        $count = [BitConverter]::ToInt64($record, 32)
        $size = [BitConverter]::ToInt64($record, 40)
        $start = [BitConverter]::ToInt64($record, 48)
    }
    $directory = Read-StreamPart -Stream $Stream -Offset $start -Count $size
    $names = New-Object 'System.Collections.Generic.List[string]'
    $crc32s = New-Object 'System.Collections.Generic.List[uint32]'
    $methods = New-Object 'System.Collections.Generic.List[int]'
    $at = 0
    for ($i = [long]0; $i -lt $count; $i++) {
        if ($at + 46 -gt $directory.Length -or [BitConverter]::ToUInt32($directory, $at) -ne 0x02014b50) {
            throw ('entry {0} of the zip''s directory cannot be read' -f ($i + 1))
        }
        $nameLength = [BitConverter]::ToUInt16($directory, $at + 28)
        $crc32s.Add([BitConverter]::ToUInt32($directory, $at + 16))
        $methods.Add([BitConverter]::ToUInt16($directory, $at + 10))
        $names.Add([System.Text.Encoding]::UTF8.GetString($directory, $at + 46, $nameLength))
        $at += 46 + $nameLength + [BitConverter]::ToUInt16($directory, $at + 30) + [BitConverter]::ToUInt16($directory, $at + 32)
    }
    return @{ Names = $names; Crc32s = $crc32s; Methods = $methods }
}

function Open-InputSource {
    # The input opened for reading its files: @{ Intake; Stream; Archive;
    # Entries }, the last three $null where nothing is read from a zip.
    # Entries: a zip's entries by name, each @{ Entry; Crc32 }, Crc32 the
    # recorded one with -CheckCrc32, else $null; $null for a name two entries
    # share. Throws where the zip's directory read for the CRC-32s is not
    # the one .NET's zip reader read. Close with Close-InputSource.
    param([hashtable]$Intake, [bool]$CheckCrc32)
    $source = @{ Intake = $Intake; Stream = $null; Archive = $null; Entries = $null }
    if ($Intake.ZipParts.Count -eq 0) { return $source }
    Add-Type -AssemblyName System.IO.Compression
    $source.Stream = Open-ZipStream -Paths $Intake.ZipParts
    try {
        if ($CheckCrc32) { $recorded = Get-ZipDirectoryRecord -Stream $source.Stream }
        $source.Archive = New-Object System.IO.Compression.ZipArchive -ArgumentList @($source.Stream,
            [System.IO.Compression.ZipArchiveMode]::Read, $false, [System.Text.Encoding]::UTF8)
        $source.Entries = New-Object 'System.Collections.Generic.Dictionary[string,object]' -ArgumentList ([System.StringComparer]::Ordinal)
        $entries = $source.Archive.get_Entries()   # not the property: Get-ZipListing says why
        if ($CheckCrc32 -and $recorded.Names.Count -ne $entries.Count) { throw 'the zip''s directory was read in two ways that differ' }
        for ($i = 0; $i -lt $entries.Count; $i++) {
            $name = $entries[$i].FullName
            $crc32 = $null
            if ($CheckCrc32) {
                if (-not $name.Equals($recorded.Names[$i])) { throw 'the zip''s directory was read in two ways that differ' }
                $crc32 = $recorded.Crc32s[$i]
            }
            if ($source.Entries.ContainsKey($name)) { $source.Entries[$name] = $null } else { $source.Entries[$name] = @{ Entry = $entries[$i]; Crc32 = $crc32 } }
        }
    } catch {
        Close-InputSource -Source $source
        throw
    }
    return $source
}

function Close-InputSource {
    param([hashtable]$Source)
    if ($null -ne $Source.Archive) { $Source.Archive.Dispose() }
    if ($null -ne $Source.Stream) { $Source.Stream.Dispose() }
}

function Test-InZip {
    # Whether a listed file is an entry of the input's zip, not a file on
    # disk. Pure.
    param([hashtable]$Intake, [bool]$Beside)
    return ($Intake.ZipParts.Count -gt 0 -and -not $Beside)
}

function Get-InputFilePath {
    # Where a listed file on disk is, as an extended-length path. Pure.
    param([hashtable]$Intake, [string]$InputPath)
    $root = ConvertTo-ExtendedLengthPath $Intake.InputPath
    if ($Intake.Packing -eq 'file') { return $root }
    return $root.TrimEnd('\') + '\' + $InputPath
}

function Copy-StreamContent {
    # Copies a stream from where it stands to its end, a piece at a time.
    # Not Stream.CopyTo: PowerShell acts on a Ctrl+C between two calls, never
    # inside one, and a large file's copy is one call of many seconds.
    param([System.IO.Stream]$Source, [System.IO.Stream]$Target)
    $piece = New-Object byte[] $CopyPieceBytes
    while (($bytesRead = $Source.Read($piece, 0, $piece.Length)) -gt 0) { $Target.Write($piece, 0, $bytesRead) }
}

function Open-StoredFile {
    # A file of the input opened as it is stored: @{ Stream; Crc32 }, Crc32 the
    # zip's record of it where Open-InputSource was asked for them, else $null.
    # The caller disposes of the stream.
    param([hashtable]$Source, [string]$InputPath, [bool]$Beside)
    if (Test-InZip -Intake $Source.Intake -Beside $Beside) {
        $entry = $Source.Entries[$InputPath]
        if ($null -eq $entry) { throw 'the zip holds two entries of its name' }
        return @{ Stream = $entry.Entry.Open(); Crc32 = $entry.Crc32 }
    }
    return @{ Crc32 = $null; Stream = [System.IO.File]::Open((Get-InputFilePath -Intake $Source.Intake -InputPath $InputPath),
            [System.IO.FileMode]::Open, [System.IO.FileAccess]::Read, [System.IO.FileShare]::Read) }
}

function Copy-InputFile {
    # Copies one file of the input to -Target, laid out where -Ranges gives
    # its ranges, and throws where what was read is not the file as listed:
    # another length than -Length, or another CRC-32 than the zip records
    # (where Open-InputSource was asked for them). .NET Framework's zip
    # reader reports neither.
    param([hashtable]$Source, [string]$InputPath, [bool]$Beside, [long]$Length, [System.IO.Stream]$Target, [object[]]$Ranges = $null)
    $opened = Open-StoredFile -Source $Source -InputPath $InputPath -Beside $Beside
    $stored = $opened.Stream
    $crc32 = $opened.Crc32
    try {
        $reader = $stored
        if ($null -ne $crc32) { $reader = New-Crc32Stream -Source $stored }
        if ($null -ne $Ranges) {
            Write-LaidOutUpload -Source $reader -Target $Target -Ranges $Ranges -StoredLength $Length
            if ($reader.ReadByte() -ne -1) { throw ('it holds more than the {0} bytes listed' -f (Format-Count $Length)) }
        } else {
            Copy-StreamContent -Source $reader -Target $Target
            if ($Target.Length -ne $Length) {
                throw ('{0} bytes of it could be read, {1} are listed' -f (Format-Count $Target.Length), (Format-Count $Length))
            }
        }
        if ($null -ne $crc32 -and $reader.Crc32 -ne $crc32) {
            throw ('damaged in the zip: its CRC-32 is {0:x8}, the zip records {1:x8}' -f $reader.Crc32, $crc32)
        }
    } finally {
        $stored.Dispose()
    }
}

function Read-InputText {
    # A small file of the input (a record of the collector's) as UTF-8 text,
    # checked as Copy-InputFile checks it. -File: its listing row.
    param([hashtable]$Source, [hashtable]$File)
    $bytes = New-Object System.IO.MemoryStream
    Copy-InputFile -Source $Source -InputPath $File.Path -Beside $File.ContainsKey('Beside') -Length $File.Length -Target $bytes
    return [System.Text.Encoding]::UTF8.GetString($bytes.ToArray())
}

function ConvertFrom-ArtifactUploadText {
    # The Uploads rows of Velociraptor's artifact Windows.Triage.Targets or of
    # latro's, JSON Lines (-Name: the file's, for a problem),
    # for the files' own times: Rows, a dictionary (letter case aside) from a
    # file's path on the host to an array of its rows, each @{ Created;
    # Modified }, as written; and Problems, one line for each line that could
    # not be read. A row of a file in a shadow copy, which has no path on a
    # drive, is passed over. Pure.
    param([string]$Text, [string]$Name)
    $rows = New-Object 'System.Collections.Generic.Dictionary[string,object]' -ArgumentList ([System.StringComparer]::OrdinalIgnoreCase)
    $problems = @()
    $lineNumber = 0
    foreach ($line in $Text.Split("`n")) {
        $lineNumber++
        if ([string]::IsNullOrWhiteSpace($line)) { continue }
        try {
            $record = ConvertFrom-Json -InputObject $line
            $hostPath = ([string](Get-JsonField $record 'SourceFile')) -replace '^\\\\\.\\', ''
            if ($hostPath -notmatch '^[a-z]:\\.') { continue }
            $row = @{ Created = [string](Get-JsonField $record $CollectorTimes['Velociraptor']['Created']); Modified = [string](Get-JsonField $record $CollectorTimes['Velociraptor']['Modified']) }
            if ($rows.ContainsKey($hostPath)) { $rows[$hostPath] = @($rows[$hostPath]) + $row } else { $rows[$hostPath] = @($row) }
        } catch {
            $problems += ('{0} line {1} could not be read: {2}' -f $Name, $lineNumber, (Get-EvidenceErrorMessage $_.Exception))
        }
    }
    return @{ Rows = $rows; Problems = $problems }
}

function ConvertFrom-ArtifactMatchText {
    # The hive logs (.LOG1, .LOG2) that All_Matches_Metadata, JSON Lines
    # (-Name: the file's, for a problem), gives 0 bytes in every row it has of
    # them: EmptyLogs, a set (letter case aside) of their paths on the host;
    # LogsWithBytes, one of those that any row gives more; and Problems, one line for each such row that could not be read. Any
    # other file's row is not looked at, one of a shadow copy's is passed
    # over. Pure.
    param([string]$Text, [string]$Name)
    $empty = New-Object 'System.Collections.Generic.HashSet[string]' -ArgumentList ([System.StringComparer]::OrdinalIgnoreCase)
    $withBytes = New-Object 'System.Collections.Generic.HashSet[string]' -ArgumentList ([System.StringComparer]::OrdinalIgnoreCase)
    $problems = @()
    $lineNumber = 0
    foreach ($line in $Text.Split("`n")) {
        $lineNumber++
        if ($line -notmatch '\.LOG[12]"') { continue }
        try {
            $record = ConvertFrom-Json -InputObject $line
            $hostPath = ([string](Get-JsonField $record 'SourceFile')) -replace '^\\\\\.\\', ''
            if ($hostPath -notmatch '^[a-z]:\\.') { continue }
            if ((ConvertTo-ByteCount (Get-JsonField $record 'Size')) -eq 0) { $null = $empty.Add($hostPath) } else { $null = $withBytes.Add($hostPath) }
        } catch {
            $problems += ('{0} line {1} could not be read: {2}' -f $Name, $lineNumber, (Get-EvidenceErrorMessage $_.Exception))
        }
    }
    $empty.ExceptWith($withBytes)
    return @{ EmptyLogs = $empty; LogsWithBytes = $withBytes; Problems = $problems }
}

function ConvertFrom-CollectorTimeText {
    # A file's time as a collector wrote it, in the collector's own form
    # (-Form, $CollectorTimes'), to the tick and of kind Utc. $null for a text
    # of any other form, never a guess, and for a time of 1601 or before, which
    # stands for none. Pure.
    param([string]$Text, [string]$Form)
    if ($Text -cnotmatch $Form) { return $null }
    $fraction = ''
    if ($Matches.ContainsKey('fraction')) { $fraction = $Matches['fraction'] }
    return (ConvertTo-HostTime -Text ('{0}T{1}.{2}' -f $Matches['date'], $Matches['time'], $fraction.PadRight(7, '0')))
}

function ConvertTo-HostTime {
    # yyyy-MM-ddTHH:mm:ss.fffffff as a time of kind Utc; $null where it is none, or of 1601 or before. Pure.
    param([string]$Text)
    $time = [DateTime]::MinValue
    $styles = [System.Globalization.DateTimeStyles]::AssumeUniversal -bor [System.Globalization.DateTimeStyles]::AdjustToUniversal
    if (-not [DateTime]::TryParseExact($Text, "yyyy-MM-dd'T'HH:mm:ss.fffffff", [System.Globalization.CultureInfo]::InvariantCulture, $styles, [ref]$time)) { return $null }
    if ($time.Year -le 1601) { return $null }
    return $time
}

function Get-FileHostTime {
    # A file's own times on the examined host, by the collector's record of it:
    # @{ Created; Modified; From }, a time $null where the record has none, From
    # the record's name. $null where neither is known: no row, rows that differ
    # (several runs into one folder), a loose file, or one KAPE left out as a
    # duplicate, whose rows are those of the file with its content. Never the
    # times of the copy in the input. -TimeRows: Read-UploadRecord's. Pure.
    param([hashtable]$File, $TimeRows, [string]$Layout)
    if ($File.Beside -or $null -ne $File['StoredAt'] -or $null -eq $File.HostPath -or -not $CollectorTimes.ContainsKey($Layout)) { return $null }
    $key = $File.HostPath
    if ($PlainNameLayouts -ccontains $Layout) { $key = $File.StoredName }
    if (-not $TimeRows.ContainsKey($key)) { return $null }
    $rows = @($TimeRows[$key])
    foreach ($row in $rows) { if ($row.Created -cne $rows[0].Created -or $row.Modified -cne $rows[0].Modified) { return $null } }
    $form = $CollectorTimes[$Layout]['Form']
    $times = @{ Created = ConvertFrom-CollectorTimeText -Text $rows[0].Created -Form $form; Modified = ConvertFrom-CollectorTimeText -Text $rows[0].Modified -Form $form
        From = $CollectorTimes[$Layout]['Record'] }
    if ($null -eq $times.Created -and $null -eq $times.Modified) { return $null }
    return $times
}

function Get-ColumnText {
    # A CSV row's cell, '' where the CSV has no such column. Pure.
    param($Record, [string]$Column)
    $property = $Record.PSObject.Properties[$Column]
    if ($null -eq $property) { return '' }
    return [string]$property.Value
}

function Read-UploadRecord {
    # What the collector recorded of its files: @{ Rows; PaddingMessages;
    # Problems; ManifestRows; TimeRows; EmptyLogs }, from Velociraptor's uploads.json and log.json,
    # or latro's manifest (their listing rows, $null where the input holds
    # none), or KAPE's logs, read already (Read-KapeRecord). One that cannot be read is a problem named, and what it records is
    # not known. ManifestRows: the manifest's rows, in order. TimeRows: the rows
    # that hold the files' own times, by stored name, Velociraptor's by the path
    # on the host and empty where none is needed. EmptyLogs: the paths on the
    # host of the hive logs that Velociraptor's artifacts list with 0 bytes.
    param([hashtable]$Source, [hashtable]$CollectorRecords)
    $records = @{ Rows = @{}; PaddingMessages = @(); Problems = @(); ManifestRows = @(); TimeRows = @{}; EmptyLogs = @() }
    if ($null -ne $CollectorRecords['Kape']) {
        $kape = $CollectorRecords['Kape']
        return @{ Rows = $kape.Rows; PaddingMessages = @(); Problems = $kape.Problems; ManifestRows = $kape.InOrder; TimeRows = $kape.Rows; EmptyLogs = @() }
    }
    if ($null -ne $CollectorRecords['Manifest']) {
        try {
            $manifest = ConvertFrom-LatroManifestText -Text (Read-InputText -Source $Source -File $CollectorRecords['Manifest'])
            $records.Rows = $manifest.Rows
            $records.TimeRows = $manifest.Rows
            $records.ManifestRows = $manifest.InOrder
        } catch {
            $records.Problems += ('{0} could not be read: {1}' -f $CollectorRecords['Manifest'].Path, (Get-EvidenceErrorMessage $_.Exception))
        }
    }
    if ($null -ne $CollectorRecords.Uploads) {
        try {
            $uploads = ConvertFrom-UploadRecordText -Text (Read-InputText -Source $Source -File $CollectorRecords.Uploads)
            $records.Rows = $uploads.Rows
            $records.Problems += $uploads.Problems
        } catch {
            $records.Problems += ('{0} could not be read: {1}' -f $CollectorRecords.Uploads.Path, (Get-EvidenceErrorMessage $_.Exception))
        }
    }
    foreach ($file in $CollectorRecords['ArtifactUploads']) {
        if ($null -eq $file) { continue }
        try {
            $uploads = ConvertFrom-ArtifactUploadText -Text (Read-InputText -Source $Source -File $file) -Name $file.Path
            foreach ($hostPath in $uploads.Rows.Keys) {
                if ($records.TimeRows.ContainsKey($hostPath)) { $records.TimeRows[$hostPath] = @($records.TimeRows[$hostPath]) + $uploads.Rows[$hostPath] }
                else { $records.TimeRows[$hostPath] = $uploads.Rows[$hostPath] }
            }
            $records.Problems += $uploads.Problems
        } catch {
            $records.Problems += ('{0} could not be read: {1}' -f $file.Path, (Get-EvidenceErrorMessage $_.Exception))
        }
    }
    $logsWithBytes = @()   # in either artifact's listing: such a log is not empty, whatever the other says
    foreach ($file in $CollectorRecords['ArtifactMatches']) {
        if ($null -eq $file) { continue }
        try {
            $found = ConvertFrom-ArtifactMatchText -Text (Read-InputText -Source $Source -File $file) -Name $file.Path
            $records.EmptyLogs += @($found.EmptyLogs)
            $logsWithBytes += @($found.LogsWithBytes)
            $records.Problems += $found.Problems
        } catch {
            $records.Problems += ('{0} could not be read: {1}' -f $file.Path, (Get-EvidenceErrorMessage $_.Exception))
        }
    }
    $records.EmptyLogs = @($records.EmptyLogs | Where-Object { $logsWithBytes -notcontains $_ })
    if ($null -ne $CollectorRecords.Log) {
        try {
            $records.PaddingMessages = @(Select-PaddingLogMessage -Text (Read-InputText -Source $Source -File $CollectorRecords.Log))
        } catch {
            $records.Problems += ('{0} could not be read: {1}' -f $CollectorRecords.Log.Path, (Get-EvidenceErrorMessage $_.Exception))
        }
    }
    return $records
}

function ConvertFrom-LatroManifestText {
    # latro's collection.csv: @{ InOrder; Rows }, InOrder each row as it stands
    # there, @{ Artefact; Outcome; Source; Entry; Size; BytesCopied; Detail;
    # Created; Modified }, the last two '' where it has no such column,
    # and Rows a dictionary (letter case aside) from each stored name to an
    # array of its rows. Size and BytesCopied: a count of bytes, $null where
    # empty or none. Throws where it holds no row or lacks a column. Pure.
    param([string]$Text)
    $inOrder = New-Object 'System.Collections.Generic.List[object]'
    $rows = New-Object 'System.Collections.Generic.Dictionary[string,object]' -ArgumentList ([System.StringComparer]::OrdinalIgnoreCase)
    foreach ($record in (ConvertFrom-Csv -InputObject $Text)) {
        if ($inOrder.Count -eq 0) {
            $columns = @($record.PSObject.Properties | ForEach-Object { $_.Name })
            foreach ($column in $LatroManifestColumns) { if ($columns -cnotcontains $column) { throw ('it has no column {0}' -f $column) } }
        }
        $row = @{ Artefact = [string]$record.Artefact; Outcome = [string]$record.Outcome; Source = [string]$record.Source; Entry = [string]$record.Entry
            Size = $null; BytesCopied = $null; Detail = [string]$record.Detail
            Created = Get-ColumnText -Record $record -Column $CollectorTimes['latro']['Created']; Modified = Get-ColumnText -Record $record -Column $CollectorTimes['latro']['Modified'] }
        $count = [long]0
        foreach ($column in 'Size', 'BytesCopied') {
            if ([long]::TryParse([string]$record.$column, [Globalization.NumberStyles]::None, [Globalization.CultureInfo]::InvariantCulture, [ref]$count)) { $row[$column] = $count }
        }
        $inOrder.Add($row)
        if ($row.Entry -eq '') { continue }
        if ($rows.ContainsKey($row.Entry)) { $rows[$row.Entry] = @($rows[$row.Entry]) + $row } else { $rows[$row.Entry] = @($row) }
    }
    if ($inOrder.Count -eq 0) { throw 'it holds no row' }
    return @{ InOrder = $inOrder.ToArray(); Rows = $rows }
}

function Read-KapeRecord {
    # What KAPE's logs at the root of its output record of its files:
    # @{ Starts; Stored; LeftOut; Duplicates; Rows; InOrder; Problems }. Starts: each
    # run's, as its copy log's name gives it. Rows and InOrder: as
    # ConvertFrom-LatroManifestText's, of every copy log, and in InOrder of the
    # files left out too, but for a duplicate whose content is here. Stored,
    # LeftOut: how many files the copy logs, and the skip logs, name.
    # Duplicates: listing rows of the files left out as duplicates that this
    # release reads, each where KAPE would have stored it, with StoredAt, the
    # path in the input of the file with the same content. A log that cannot be
    # read is a problem named. -Rules, -EventLogFiles: as in Select-FileToRead.
    param([hashtable]$Intake, [object[]]$Rules, [string[]]$EventLogFiles)
    $record = @{ Starts = @(); Stored = 0; LeftOut = 0; Duplicates = @(); Problems = @(); InOrder = (New-Object 'System.Collections.Generic.List[object]')
        Rows = (New-Object 'System.Collections.Generic.Dictionary[string,object]' -ArgumentList ([System.StringComparer]::OrdinalIgnoreCase)) }
    $rootLength = 0
    if ("$($Intake['CollectionRoot'])" -ne '') { $rootLength = $Intake['CollectionRoot'].Length + 1 }
    $listed = New-Object 'System.Collections.Generic.Dictionary[string,object]' -ArgumentList ([System.StringComparer]::OrdinalIgnoreCase)
    foreach ($file in $Intake['Files']) { if (-not $file.ContainsKey('Beside')) { $listed[$file.Path.Substring($rootLength).Replace('\', '/')] = $file } }
    $skipped = @()
    $source = Open-InputSource -Intake $Intake -CheckCrc32 $true
    try {
        foreach ($name in @($listed.Keys | Sort-Object)) {
            if ($name -notmatch $KapeLogNamePattern -or $Matches['log'] -eq 'ConsoleLog.txt') { continue }
            $isCopyLog = $Matches['log'] -eq 'CopyLog.csv'
            if ($isCopyLog) { $record.Starts += $Matches['start'] }
            try {
                $text = Read-InputText -Source $source -File $listed[$name]
                if ($isCopyLog) { $record.InOrder.AddRange([object[]]@(ConvertFrom-KapeCopyLogText -Text $text)) }
                else { $skipped += @(ConvertFrom-KapeSkipLogText -Text $text) }
            } catch {
                $record.Problems += ('{0} could not be read: {1}' -f $listed[$name].Path, (Get-EvidenceErrorMessage $_.Exception))
            }
        }
    } finally {
        Close-InputSource -Source $source
    }
    foreach ($row in $record.InOrder) {
        if ($record.Rows.ContainsKey($row.Entry)) { $record.Rows[$row.Entry] = @($record.Rows[$row.Entry]) + $row } else { $record.Rows[$row.Entry] = @($row) }
    }
    $storedBySha1 = @{}   # SHA-1 to the stored name of a file of the input with that content
    foreach ($entry in $record.Rows.Keys) {
        # Of a path that two runs stored with two contents, which one is there is not known.
        $sha1s = @($record.Rows[$entry] | ForEach-Object { $_.Sha1 } | Select-Object -Unique)
        if ($sha1s.Count -eq 1 -and $listed.ContainsKey($entry) -and -not $storedBySha1.ContainsKey($sha1s[0])) { $storedBySha1[$sha1s[0]] = $entry }
    }
    $record.Stored = $record.Rows.Count   # before the duplicates' rows, below
    $record.LeftOut = $skipped.Count
    foreach ($row in $skipped) {
        $storedName = ($row.Source -replace '^([a-z]):', '$1').Replace('\', '/')
        if ($listed.ContainsKey($storedName)) { continue }   # another run into the same folder stored it
        $twin = $null
        if ($row.Outcome -ceq $KapeDuplicateReason) { $twin = $storedBySha1[$row.Sha1] }
        if ($null -eq $twin) { $record.InOrder.Add($row); continue }
        if ($null -eq (Find-FileRule -HostPath $row.Source -Rules $Rules -EventLogFiles $EventLogFiles)) { continue }
        $path = $listed[$twin].Path
        $separator = '\'
        if ($Intake.ZipParts.Count -gt 0) { $separator = '/' }
        $duplicate = @{ Path = $path.Substring(0, $rootLength) + $storedName.Replace('/', $separator); Length = $listed[$twin].Length; StoredAt = $path }
        $listed[$storedName] = $duplicate
        $record.Rows[$storedName] = $record.Rows[$twin]
        $record.Duplicates += $duplicate
    }
    return $record
}

function Write-KapeRecord {
    # The run log's lines on KAPE's logs: when each run began, how many files it
    # stored and left out, and each file read from the one with its content.
    param([hashtable]$KapeRecord)
    Write-RunLogField 'KAPE started' ((@($KapeRecord.Starts | ForEach-Object { ConvertFrom-KapeStart -Start $_ }) -join "`n"))
    Write-RunLogField 'KAPE''s logs' ("{0} files stored, {1} left out" -f (Format-Count $KapeRecord.Stored), (Format-Count $KapeRecord.LeftOut))
    if ($KapeRecord.Duplicates.Count -eq 0) { return }
    Write-RunLogField 'Duplicates' (("left out by KAPE, and read here from the file`nit stored with the same SHA-1: {0}" -f (Format-Count $KapeRecord.Duplicates.Count)))
    foreach ($duplicate in $KapeRecord.Duplicates) { Write-RunLogField 'Duplicate' ("{0}`nread from {1}" -f $duplicate.Path, $duplicate.StoredAt) }
}

function ConvertFrom-KapeStart {
    # The start of a run in a log's name (2026-12-23T12_46_12_6615719), UTC, as
    # 2026-12-23T12:46:12Z. Pure.
    param([string]$Start)
    return ($Start.Substring(0, 19).Replace('_', ':') + 'Z')
}

function Get-KapeLogRow {
    # A log of KAPE's text (CSV, UTF-8 with a byte order mark) as objects;
    # throws where a column of -Columns is not there. None for a log with its
    # header alone. Pure.
    param([string]$Text, [string[]]$Columns)
    $csv = $Text.TrimStart([char]0xFEFF)
    $header = @(($csv -split '\r?\n', 2)[0].Split(','))
    foreach ($column in $Columns) { if ($header -cnotcontains $column) { throw ('it has no column {0}' -f $column) } }
    return (ConvertFrom-Csv -InputObject $csv)
}

function ConvertFrom-KapeCopyLogText {
    # A copy log's rows, in ConvertFrom-LatroManifestText's form and with Sha1:
    # Entry is DestinationFile below the folder KAPE wrote to, which is what
    # stands before the drive's letter and the source path in a row stored under
    # its own name. Throws where no row tells that folder. Pure.
    param([string]$Text)
    $records = @(Get-KapeLogRow -Text $Text -Columns $KapeCopyLogColumns)
    if ($records.Count -eq 0) { return }
    $folder = $null
    foreach ($record in $records) {
        if ($record.SourceFile -notmatch '^[a-z]:\\.') { continue }
        $below = '\' + $record.SourceFile.Remove(1, 1)
        if ($record.DestinationFile.EndsWith($below, [StringComparison]::OrdinalIgnoreCase)) {
            $folder = $record.DestinationFile.Substring(0, $record.DestinationFile.Length - $below.Length + 1)
            break
        }
    }
    if ($null -eq $folder) { throw 'no row of it tells the folder KAPE wrote to' }
    foreach ($record in $records) {
        if (-not $record.DestinationFile.StartsWith($folder, [StringComparison]::OrdinalIgnoreCase)) { throw ('a row of it lies outside the folder {0}' -f $folder) }
        $size = [long]0
        if (-not [long]::TryParse($record.FileSize, [Globalization.NumberStyles]::None, [Globalization.CultureInfo]::InvariantCulture, [ref]$size)) {
            throw ('its FileSize ''{0}'' is not a count of bytes' -f $record.FileSize)
        }
        @{ Artefact = ''; Outcome = 'copied'; Source = $record.SourceFile; Entry = $record.DestinationFile.Substring($folder.Length).Replace('\', '/')
            Size = $size; BytesCopied = $size; Detail = ''; Sha1 = $record.SourceFileSha1
            Created = Get-ColumnText -Record $record -Column $CollectorTimes['KAPE']['Created']; Modified = Get-ColumnText -Record $record -Column $CollectorTimes['KAPE']['Modified'] }
    }
}

function ConvertFrom-KapeSkipLogText {
    # A skip log's rows, in the form of ConvertFrom-KapeCopyLogText's: Outcome
    # is KAPE's reason, and nothing was stored. Pure.
    param([string]$Text)
    foreach ($record in (Get-KapeLogRow -Text $Text -Columns $KapeSkipLogColumns)) {
        @{ Artefact = ''; Outcome = $record.Reason; Source = $record.SourceFile; Entry = ''; Size = $null; BytesCopied = $null; Detail = ''; Sha1 = $record.SourceFileSha1 }
    }
}

function Get-KapeFileDecision {
    # What is known of one file of KAPE's output, in Get-UploadDecision's form:
    # always read as stored. -Records: its rows of the copy logs, one a run that
    # stored it. FileSize is the length KAPE stored (the knowledge base),
    # so another length shows a change since. Pure.
    param([long]$StoredLength, [object[]]$Records = @())
    $decision = @{ Action = 'read as stored'; Cut = $false; Padded = $false; WholeNotKnown = $false; StoredLength = $StoredLength; WholeLength = $null; Reason = $null }
    if ($Records.Count -eq 0) {
        $decision.Reason = 'KAPE''s copy log holds no row for it: whether it is whole is not determined'
        return $decision
    }
    $sizes = @($Records | ForEach-Object { $_.Size } | Sort-Object)
    $decision.WholeLength = $sizes[0]
    if ($sizes -contains $StoredLength) { return $decision }
    if ($StoredLength -lt $sizes[0]) {
        $decision.Cut = $true
        $decision.Reason = 'shorter than KAPE stored it: {0} of {1} bytes' -f (Format-Count $StoredLength), (Format-Count $sizes[0])
    } else {
        $decision.WholeNotKnown = $true
        $decision.Reason = 'whether it is whole is not known: {0} bytes long, and KAPE stored {1}' -f (Format-Count $StoredLength),
            (@($sizes | ForEach-Object { Format-Count $_ }) -join ' or ')
    }
    return $decision
}

function Find-FileRule {
    # The rule of -Rules that reads the file of this path on the host, and whose
    # installation it is of: @{ Rule; Installation }, or nothing where none
    # does. -EventLogFiles: as in Select-FileToRead. Pure.
    param([string]$HostPath, [object[]]$Rules, [string[]]$EventLogFiles)
    if ($HostPath -notmatch '^[a-z]:\\.') { return }
    $name = $HostPath.Substring($HostPath.LastIndexOf('\') + 1)
    foreach ($rule in $Rules) {
        if ($name -notmatch $rule['NamePattern']) { continue }
        $installation = Get-RuleInstallation -HostPath $HostPath -Rule $rule
        if ($null -eq $installation) { continue }
        if ($rule['Role'] -ceq 'event log' -and $null -ne $EventLogFiles -and -not (Test-EventLogToRead -Name $name -LogFiles $EventLogFiles)) { return }
        return @{ Rule = $rule; Installation = $installation }
    }
}

function Get-LatroFileDecision {
    # What is known of one file of latro's collection, in Get-UploadDecision's
    # form: always read as stored, since latro stores each file's bytes one
    # after another. -Records: its rows of the manifest. Judged by the outcome
    # and the lengths: S as stored, B the bytes latro counted, F the file's size
    # as it was opened ($null: not known):
    #   'collected', S = B, F the same or not known   whole
    #   'size changed', S = B                         all of it was read as it
    #                                                 changed: said, no grade
    #   'incomplete', or S below B, or, of a          cut
    #   'collected' one, S below F
    #   anything else                                 not known to be whole
    # (The outcomes: the knowledge base, inferred.) Pure.
    param([long]$StoredLength, [object[]]$Records = @())
    $decision = @{ Action = 'read as stored'; Cut = $false; Padded = $false; WholeNotKnown = $false; StoredLength = $StoredLength; WholeLength = $null; Reason = $null }
    if ($Records.Count -eq 0) {
        $decision.Reason = 'the collector''s {0} holds no row for it: whether it is whole is not determined' -f $LatroManifestName
        return $decision
    }
    if ($Records.Count -gt 1) {
        $decision.WholeNotKnown = $true
        $decision.Reason = 'the collector''s {0} holds {1} rows for it: whether it is whole is not known' -f $LatroManifestName, (Format-Count $Records.Count)
        return $decision
    }
    $record = $Records[0]
    $decision.WholeLength = $record.Size
    $sizeText = 'not recorded'
    if ($null -ne $record.Size) { $sizeText = Format-Count $record.Size }
    $copiedText = 'not recorded'
    if ($null -ne $record.BytesCopied) { $copiedText = Format-Count $record.BytesCopied }
    $lengths = 'its size as its copy began: {0}, bytes copied: {1}, stored: {2}' -f $sizeText, $copiedText, (Format-Count $StoredLength)
    $isCollected = $record.Outcome -ceq 'collected'
    $storedAsCopied = $StoredLength -eq $record.BytesCopied
    if ($isCollected -and $storedAsCopied -and ($null -eq $record.Size -or $record.Size -eq $StoredLength)) { return $decision }
    if ($record.Outcome -ceq 'size changed' -and $storedAsCopied) {
        $decision.Reason = 'its size changed while it was copied, and all there was of it was read ({0})' -f $lengths
    } elseif ($record.Outcome -ceq 'incomplete' -or ($null -ne $record.BytesCopied -and $StoredLength -lt $record.BytesCopied) -or
        ($isCollected -and $null -ne $record.Size -and $StoredLength -lt $record.Size)) {
        $decision.Cut = $true
        $decision.Reason = 'its copy ended before the file did ({0})' -f $lengths
    } else {
        $decision.WholeNotKnown = $true
        $decision.Reason = 'whether it is whole is not known: the collector''s record of it is "{0}" ({1})' -f $record.Outcome, $lengths
    }
    return $decision
}

function Get-UncollectedFile {
    # What latro's manifest, or KAPE's logs (-ManifestRows, in order), say is not in the collection
    # and this release would read: a row each, @{ Rule; Installation; Outcome;
    # Item; Shown; Reason; Row }, Rule and Installation the rule of -Rules that
    # names it and whose installation it is; Item, Shown (its path on the host)
    # and Reason (the collector's own outcome) for the Warnings, Row for
    # not-read.csv, which has Detail too.
    # A row of one of $LatroOutcomesOfMany names no file: it is here, with no
    # Rule, but for a folder that no rule's files are in or below. A file of a
    # Startup folder that no tool reads is here with no Rule too. A stored file
    # that the collection does not hold is here as well. -EventLogFiles: as in
    # Select-FileToRead. Pure.
    param([object[]]$ManifestRows, [hashtable]$Intake, [object[]]$Rules, [string[]]$EventLogFiles)
    if ($ManifestRows.Count -eq 0) { return }
    $rootLength = 0
    if ("$($Intake['CollectionRoot'])" -ne '') { $rootLength = $Intake['CollectionRoot'].Length + 1 }
    $storedNames = New-Object 'System.Collections.Generic.HashSet[string]' -ArgumentList ([System.StringComparer]::OrdinalIgnoreCase)
    foreach ($file in $Intake['Files']) {
        if (-not $file.ContainsKey('Beside')) { $null = $storedNames.Add($file.Path.Substring($rootLength).Replace('\', '/')) }
    }
    foreach ($record in $ManifestRows) {
        if ($record.Entry -ne '' -and $storedNames.Contains($record.Entry)) { continue }
        $rule = $null
        $installation = $null
        $artefact = 'not determined (not collected)'
        $shown = $record.Source
        $item = 'not collected'
        $reason = 'the collector''s record: "{0}"' -f $record.Outcome
        if ($LatroOutcomesOfMany -ccontains $record.Outcome) {
            if ($record.Source -eq '') { $shown = 'the collector''s "{0}"' -f $record.Artefact }
            elseif (-not (Test-FolderOfRule -Folder $record.Source -Rules $Rules)) { continue }
            $reason += ': what was there is not known'
        } else {
            $ruled = Find-FileRule -HostPath $record.Source -Rules $Rules -EventLogFiles $EventLogFiles
            if ($null -ne $ruled) {
                $rule = $ruled.Rule
                $installation = $ruled.Installation
                $artefact = (Get-FileRole -Name $rule['Role'])['Artefact']
            } else {
                # No tool reads it, so it has no Rule and no kind of file counts it.
                if ($record.Source -notmatch '^[a-z]:\\.') { continue }
                foreach ($folder in $StartupFolders) { if ($null -eq $installation) { $installation = Get-RuleInstallation -HostPath $record.Source -Rule $folder } }
                if ($null -eq $installation) { continue }
                $artefact = 'Startup folder file'
            }
            if ($record.Entry -ne '') {
                $item = 'not in the collection'
                $reason = 'stored, by the collector''s record: "{0}"' -f $record.Outcome
            }
        }
        $reasonWithDetail = '{0}; {1}' -f $item, $reason
        if ($record.Detail -ne '') { $reasonWithDetail += ' ({0})' -f $record.Detail }
        @{ Rule = $rule; Installation = $installation; Outcome = $record.Outcome; Item = $item; Shown = $shown; Reason = $reason
            Row = (New-NotReadRow -Path $NotInCollectionPath -SourcePath $shown -Artefact $artefact -Reason $reasonWithDetail) }
    }
}

function Test-FolderOfRule {
    # Whether a folder of the examined host is one that a rule's files are in,
    # or can be in below it, or one above it, below Windows.old too where the
    # rule takes it. Pure.
    param([string]$Folder, [object[]]$Rules)
    if ($Folder -notmatch '^[a-z]:(?:\\(?<below>.*))?$') { return $false }
    $parts = @("$($Matches['below'])".Split('\') | Where-Object { $_ -ne '' })
    foreach ($rule in $Rules) {
        foreach ($place in (Get-RulePlace -Rule $rule)) {
            if ($parts.Count -gt $place.Folders.Count -and -not $rule['FoldersBelow']) { continue }
            $same = $true
            for ($i = 0; $i -lt [Math]::Min($parts.Count, $place.Folders.Count); $i++) {
                if ($place.Folders[$i] -ne '*' -and $place.Folders[$i] -ne $parts[$i]) { $same = $false; break }
            }
            if (-not $same) { continue }
            if ($null -ne $place.NotBelow -and (Test-FolderStart -Folders $parts -Start $place.NotBelow -Comparison InvariantCultureIgnoreCase)) { continue }
            return $true
        }
    }
    return $false
}

function Get-FileDecision {
    # What is done with one file to read, in Get-UploadDecision's form. A
    # loose file has no record to judge it by: read as stored, or, with an
    # index beside it, not staged.
    param([hashtable]$Source, [hashtable]$File, [hashtable]$UploadRecords)
    $ranges = $null
    if ($null -ne $File.Index) {
        try {
            $ranges = ConvertFrom-RangeIndexText -Text (Read-InputText -Source $Source -File $File.Index)
        } catch {
            return @{ Action = 'not staged'; Cut = $false; Padded = $false; WholeNotKnown = $false; StoredLength = $File.Length; WholeLength = $null
                Reason = 'stored by ranges, and its index cannot be followed: {0}' -f (Get-EvidenceErrorMessage $_.Exception) }
        }
    } elseif ($File.Beside -or -not $Source.Intake.Recognised) {
        return @{ Action = 'read as stored'; Cut = $false; Padded = $false; WholeNotKnown = $false; StoredLength = $File.Length; WholeLength = $null; Reason = $null }
    }
    if (-not $File.Beside -and $PlainNameLayouts -ccontains $Source.Intake['Layout']) {
        $rows = @()
        if ($UploadRecords.Rows.ContainsKey($File.StoredName)) { $rows = @($UploadRecords.Rows[$File.StoredName]) }
        if ($Source.Intake['Layout'] -ceq 'KAPE') { return (Get-KapeFileDecision -StoredLength $File.Length -Records $rows) }
        return (Get-LatroFileDecision -StoredLength $File.Length -Records $rows)
    }
    $rows = @()
    $name = ConvertFrom-StoredName -StoredName $File.StoredName
    if ($null -ne $name -and -not $File.Beside -and $UploadRecords.Rows.ContainsKey($name)) { $rows = @($UploadRecords.Rows[$name]) }
    $paddingLogged = Test-PaddingLogged -Messages $UploadRecords.PaddingMessages -StoredName $File.StoredName
    $decision = Get-UploadDecision -StoredLength $File.Length -Records $rows -Ranges $ranges -PaddingLogged $paddingLogged
    $decision['Ranges'] = $ranges
    return $decision
}

function Set-CopiedAlways {
    # Has each file of a role that is always copied ($FileRoles, AlwaysCopied)
    # copied; a side file with its main file and that file's other side files.
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '',
        Justification = 'Sets fields of the run''s state in memory; changes nothing outside it.')]
    param([object[]]$Files, [object[]]$Roles)
    $rolesCopied = @($Roles | Where-Object { $_['AlwaysCopied'] } | ForEach-Object { $_['Role'] })
    foreach ($file in $Files) {
        if ($rolesCopied -cnotcontains $file.Role) { continue }
        if ($null -ne $file.Main) { $file.Main.SetCopied = $true } else { $file.SetCopied = $true }
    }
}

function Set-HostTime {
    # Gives each file whose role's times are needed ($FileRoles, TimesKept), and
    # each of $Run.StartupFiles, its own times on the host, and says in run.log how
    # many have them.
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '',
        Justification = 'Sets fields of the run''s state in memory; changes nothing outside it.')]
    param([hashtable]$Run, $TimeRows)
    $rolesWithTimes = @($FileRoles | Where-Object { $_['TimesKept'] } | ForEach-Object { $_['Role'] })
    $files = @($Run.FilesToRead | Where-Object { $rolesWithTimes -ccontains $_.Role }) + @($Run.StartupFiles)
    if ($files.Count -eq 0) { return }
    foreach ($file in $files) { $file.HostTimes = Get-FileHostTime -File $file -TimeRows $TimeRows -Layout ([string]$Run.Intake['Layout']) }
    $known = @($files | Where-Object { $null -ne $_.HostTimes }).Count
    Write-RunLogField 'File times' ("files whose own times on the host are needed: {0},`nof them with a time in the collector's record: {1}" -f (Format-Count $files.Count), (Format-Count $known))
}

function Set-LogListedEmpty {
    # Gives each main file of a collection the endings of its transaction logs
    # that are in -EmptyLogs, paths on the host (Read-UploadRecord's).
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '',
        Justification = 'Sets fields of the run''s state in memory; changes nothing outside it.')]
    param([object[]]$Files, $EmptyLogs)
    foreach ($file in $Files) {
        if ($null -ne $file.Main -or $file.Beside -or $null -eq $file.HostPath) { continue }
        $file.LogsListedEmpty = [string[]]@(foreach ($ending in '.LOG1', '.LOG2') { if ($EmptyLogs -contains ($file.HostPath + $ending)) { $ending } })
    }
}

function Set-FileDecision {
    # Decides what is done with each of $Run.FilesToRead: 'not needed' where
    # the run goes on without every tool that reads it; not staged where names
    # in the zip differ by letter case alone, or not at all, since the
    # working folder holds one of them; else by Get-FileDecision. A main file
    # one of whose side files is not staged is not read in place, where a tool
    # would find that one beside it (RECmd a hive's log): its set is copied
    # without it. So it is with the files of a folder one process reads
    # ($FileRoles, ReadByFolder), where one of them is not staged or is copied.
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '',
        Justification = 'Sets fields of the run''s state in memory; changes nothing outside it.')]
    param([hashtable]$Run, [hashtable]$Source, [hashtable]$UploadRecords)
    $nameCounts = New-Object 'System.Collections.Generic.Dictionary[string,int]' -ArgumentList ([System.StringComparer]::OrdinalIgnoreCase)
    foreach ($file in $Run.FilesToRead) {
        if (-not (Test-InZip -Intake $Run.Intake -Beside $file.Beside)) { continue }
        if ($nameCounts.ContainsKey($file.StoredName)) { $nameCounts[$file.StoredName] += 1 } else { $nameCounts[$file.StoredName] = 1 }
    }
    foreach ($file in $Run.FilesToRead) {
        $file.ToolsGoneWithout = [string[]]@($file.Tools | Where-Object { $Run.ToolsGoneWithout -contains $_ })
        if ($file.ToolsGoneWithout.Count -gt 0 -and $file.ToolsGoneWithout.Count -eq $file.Tools.Count) {
            $file.How = 'not needed'
            $file.Reason = 'its tool was not found and is not run, at the analyst''s request'
        } elseif ((Test-InZip -Intake $Run.Intake -Beside $file.Beside) -and $nameCounts[$file.StoredName] -gt 1) {
            $file.Decision = @{ Action = 'not staged'; Cut = $false; Padded = $false; WholeNotKnown = $false; StoredLength = $file.Length; WholeLength = $null
                Reason = 'the zip holds {0} entries of this name, letter case aside' -f $nameCounts[$file.StoredName] }
        } else {
            $file.Decision = Get-FileDecision -Source $Source -File $file -UploadRecords $UploadRecords
        }
        if ($null -ne $file.Main -and $null -ne $file.Decision -and $file.Decision.Action -eq 'not staged') { $file.Main.SetCopied = $true }
    }
    foreach ($role in $FileRoles) {
        if (-not $role['ReadByFolder']) { continue }
        $ofRole = @($Run.FilesToRead | Where-Object { $_.Role -ceq $role['Role'] })
        $foldersCopied = New-Object 'System.Collections.Generic.HashSet[string]' -ArgumentList ([System.StringComparer]::Ordinal)
        foreach ($file in $ofRole) {
            if ($file.SetCopied -or ($null -ne $file.Decision -and $file.Decision.Action -eq 'not staged')) {
                $null = $foldersCopied.Add($file.InputPath.Substring(0, $file.InputPath.LastIndexOfAny('/\'.ToCharArray()) + 1))
            }
        }
        foreach ($file in $ofRole) {
            if ($foldersCopied.Contains($file.InputPath.Substring(0, $file.InputPath.LastIndexOfAny('/\'.ToCharArray()) + 1))) { $file.SetCopied = $true }
        }
    }
}

function New-WorkingFolder {
    # Makes the working folder in %TEMP%, noctuary_<start>Z_<random>, and
    # returns its path. Never inside the input, by where both lead, and
    # never one already there: New-Item throws, and no run touches another's.
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '',
        Justification = 'The run''s own temporary folder; noctuary declares no -WhatIf (no ShouldProcess support).')]
    param([string]$TempFolder, [DateTime]$StartUtc, [string]$InputPath)
    $name = '{0}_{1}' -f (Get-RunFolderName -StartUtc $StartUtc), [Guid]::NewGuid().ToString('N').Substring(0, 8)
    $folder = [System.IO.Path]::Combine([System.IO.Path]::GetFullPath($TempFolder), $name)
    $inputFinalPath = Get-FinalPath -Path $InputPath
    if (Test-PathInside -Path (Get-OutputFinalPath -Path $folder -InputFinalPath $inputFinalPath) -Folder $inputFinalPath) {
        throw ("the working folder would sit inside the input:`n%TEMP% is {0}" -f $TempFolder)
    }
    $null = New-Item -ItemType Directory -Path $folder
    return $folder
}

function Get-WorkingFileProblem {
    # Why a stored name cannot be a path below the working folder, or $null:
    # each part a name Windows can hold through a \\?\ path, so none leads
    # out of the folder or into a file's alternate stream. Reserved names and
    # a trailing dot or space are such names. Pure.
    param([string]$StoredName)
    foreach ($part in $StoredName.Split('/')) {
        if ($part -eq '' -or $part -eq '.' -or $part -eq '..' -or $part.Length -gt 255 -or $part -match '[\x00-\x1F<>:"|?*\\]') {
            return ('its name cannot be a path on Windows, at the part ''{0}''' -f $part)
        }
    }
    return $null
}

function Save-WorkingFile {
    # Copies one file to read into the working folder, under its stored
    # name, and returns its path (\\?\ form). Written under another name and
    # moved to its own once Copy-InputFile's checks passed, so that a file
    # that failed is never found beside a hive as its log. What a failure
    # leaves goes with the working folder.
    param([hashtable]$Source, [hashtable]$File, [object[]]$Ranges, [string]$WorkingFolder)
    $problem = Get-WorkingFileProblem -StoredName $File.StoredName
    if ($null -ne $problem) { throw $problem }
    $contentPath = $File.InputPath
    if ($null -ne $File['StoredAt']) { $contentPath = $File.StoredAt }
    $root = ConvertTo-ExtendedLengthPath $WorkingFolder
    $unchecked = '{0}\unchecked-{1}' -f $root, [Guid]::NewGuid().ToString('N')
    $target = $root + '\' + $File.StoredName.Replace('/', '\')
    $stream = [System.IO.File]::Open($unchecked, [System.IO.FileMode]::CreateNew, [System.IO.FileAccess]::Write, [System.IO.FileShare]::None)
    try {
        Copy-InputFile -Source $Source -InputPath $contentPath -Beside $File.Beside -Length $File.Length -Target $stream -Ranges $Ranges
        $stream.Flush()
    } finally {
        $stream.Dispose()
    }
    $null = [System.IO.Directory]::CreateDirectory($target.Substring(0, $target.LastIndexOf('\')))
    [System.IO.File]::Move($unchecked, $target)
    return $target
}

function Test-DiskFull {
    # Whether an error, or one it wraps, is Windows' own for a full volume:
    # ERROR_DISK_FULL (112) or ERROR_HANDLE_DISK_FULL (39), as an HRESULT.
    # Pure.
    param([System.Exception]$Exception)
    while ($null -ne $Exception) {
        if ($Exception.HResult -eq -2147024784 -or $Exception.HResult -eq -2147024857) { return $true }
        $Exception = $Exception.InnerException
    }
    return $false
}

function Get-VolumeFreeSpace {
    # The free bytes this account can use on a path's volume, by its drive
    # letter; $null where that cannot be determined (a share among them).
    param([string]$Path)
    try {
        $root = [System.IO.Path]::GetPathRoot($Path)
        if ($root -notmatch '^[a-z]:\\$') { return $null }
        return (New-Object System.IO.DriveInfo -ArgumentList $root).AvailableFreeSpace
    } catch {
        return $null
    }
}

function Get-FreeSpaceWarning {
    # A line for each of -Places (@{ Name; Path; FreeBytes }) whose volume
    # has less than -LeastBytes free, or whose free space is not determined.
    # Pure.
    param([object[]]$Places, [long]$LeastBytes)
    foreach ($place in $Places) {
        if ($null -eq $place.FreeBytes) {
            'the free space for {0} is not determined ({1})' -f $place.Name, $place.Path
        } elseif ($place.FreeBytes -lt $LeastBytes) {
            'little free space for {0}: {1} bytes, less than {2} ({3})' -f $place.Name, (Format-Count $place.FreeBytes),
                (Format-Count $LeastBytes), $place.Path
        }
    }
}

function Invoke-Staging {
    # The step 'staging the files': gives each of $Run.FilesToRead the path a
    # tool reads it at. A file on disk is read where it is, bar the event logs
    # of a collection one of whose logs is left out, which are copied into the
    # working folder; a zip's entries are extracted into it, and an upload
    # stored by ranges is laid out there, its hive or its hive logs with it. A
    # hive with a log that is not staged is copied there too, without that
    # log: RECmd looks for a hive's logs in the hive's own folder (the
    # knowledge base, inferred from its code, 2026.11.0), and a
    # symbolic link there was not used as a log (inferred, a run, 2026.11.0).
    # A file that fails is named and not read, and the run goes on; a full
    # volume stops it.
    # With little free space a prompted run asks whether to go on; an
    # unprompted one goes on, with the warning.
    param([hashtable]$Run)
    $tempFolder = [System.IO.Path]::GetTempPath()
    $places = @(
        @{ Name = 'the working folder'; Path = $tempFolder; FreeBytes = Get-VolumeFreeSpace -Path $tempFolder }
        @{ Name = 'the run folder'; Path = $Run.Folder; FreeBytes = Get-VolumeFreeSpace -Path $Run.Folder }
    )
    $Run.FreeSpaceWarnings = @(Get-FreeSpaceWarning -LeastBytes $FreeSpaceLeastBytes -Places $places)
    foreach ($warning in $Run.FreeSpaceWarnings) { Write-RunLogField 'Free space' $warning }
    # Space that is not determined is warned of, never asked about.
    $placesShort = @($places | Where-Object { $null -ne $_.FreeBytes -and $_.FreeBytes -lt $FreeSpaceLeastBytes })
    if ($Run.Prompted -and $placesShort.Count -gt 0) { Confirm-LittleFreeSpace -Run $Run -Places $placesShort }

    # An entry of a zip that matched its reference hash is not checked again
    # (ADR 0009). No check's result by here is no match.
    $checkCrc32 = $null -eq $Run['IntakeCheck'] -or $Run['IntakeCheck']['Result'] -ne 'verified'
    $source = Open-InputSource -Intake $Run.Intake -CheckCrc32 $checkCrc32
    try {
        $uploadRecords = Read-UploadRecord -Source $source -CollectorRecords $Run.CollectorRecords
        $Run.CollectorRecordProblems = $uploadRecords.Problems
        $Run.UncollectedFiles = @(Get-UncollectedFile -ManifestRows $uploadRecords['ManifestRows'] -Intake $Run.Intake -Rules $FilesToReadRules `
                -EventLogFiles @($EventLogs | ForEach-Object { $_['File'] }))
        Set-CopiedAlways -Files $Run.FilesToRead -Roles $FileRoles
        Set-FileDecision -Run $Run -Source $source -UploadRecords $uploadRecords
        Set-HostTime -Run $Run -TimeRows $uploadRecords['TimeRows']
        Set-LogListedEmpty -Files $Run.FilesToRead -EmptyLogs $uploadRecords['EmptyLogs']
        $counts = $Run.Progress.Counts
        $counts[1] = $Run.FilesToRead.Count
        $filesBefore = 0
        foreach ($file in $Run.FilesToRead) {
            $counts[0] = $filesBefore
            $filesBefore++
            if ($file.How -eq 'not needed') { continue }
            if ($null -ne $file.Main) { $setCopied = $file.Main.SetCopied } else { $setCopied = $file.SetCopied }
            $file.Reason = $file.Decision.Reason
            if ($file.Decision.Action -eq 'not staged') {
                $file.How = 'not staged'
            } elseif ($null -ne $file.Main -and $file.Main.How -eq 'not staged') {
                $file.How = 'not staged'
                $file.Reason = 'its {0} was not staged' -f (Get-FileRole -Name $file.Main.Role)['Called']
            } elseif (-not $setCopied -and -not (Test-InZip -Intake $Run.Intake -Beside $file.Beside)) {
                $file.How = 'in place'
                $file.ReadPath = Get-InputFilePath -Intake $Run.Intake -InputPath $file.InputPath
            } else {
                if ($null -eq $Run.WorkingFolder) {
                    $Run.WorkingFolder = New-WorkingFolder -TempFolder $tempFolder -StartUtc $Run.StartUtc -InputPath $Run.Intake.InputPath
                    Write-RunLogField 'Working folder' $Run.WorkingFolder
                }
                try {
                    $file.ReadPath = Save-WorkingFile -Source $source -File $file -Ranges $file.Decision['Ranges'] -WorkingFolder $Run.WorkingFolder
                    if ($file.Decision.Action -eq 'lay out') { $file.How = 'laid out' }
                    elseif (Test-InZip -Intake $Run.Intake -Beside $file.Beside) { $file.How = 'extracted' }
                    else { $file.How = 'copied' }
                } catch {
                    if (Test-DiskFull -Exception $_.Exception) {
                        throw ("no space left in the working folder`n{0}`nfor {1}:`n{2}" -f $Run.WorkingFolder, $file.InputPath, (Get-ErrorMessage $_.Exception))
                    }
                    $file.How = 'not staged'
                    $file.Reason = Get-ErrorMessage $_.Exception
                }
            }
        }
        $counts[0] = $filesBefore
    } finally {
        Close-InputSource -Source $source
    }
    Write-StagingRecord -Run $Run -Crc32Checked $checkCrc32 -PaddingMessages $uploadRecords.PaddingMessages -ManifestRows $uploadRecords['ManifestRows']
}

function Write-StagingRecord {
    # The run log's lines on staging: how many files were staged how, what
    # was checked, each part read by staging and each
    # file not staged with its reason, and what is to be known of another, once for all the files it is said of;
    # and of latro's manifest, or KAPE's logs, the outcomes counted.
    # Each file not read also goes to not-read.csv, as does each not collected.
    param([hashtable]$Run, [bool]$Crc32Checked, [string[]]$PaddingMessages, [object[]]$ManifestRows = @())
    $counts = @($Run.FilesToRead | Group-Object { $_.How } | Sort-Object Name | ForEach-Object { '{0}: {1}' -f $_.Name, (Format-Count $_.Count) })
    if ($counts.Count -eq 0) { $counts = @('no file') }
    Write-RunLogField 'Staged' ($counts -join "`n")
    if ($Run.Intake.ZipParts.Count -gt 0) {
        if ($Crc32Checked) { $checked = 'each entry read, against the zip''s record of it' } else { $checked = 'not checked: the zip matched its reference hash' }
        Write-RunLogField 'CRC-32' $checked
    }
    if ($null -ne $PaddingMessages -and $PaddingMessages.Count -gt 0) {
        Write-RunLogField 'Padded' ('{0} ranges of uploads the collector logged as not copied whole' -f (Format-Count $PaddingMessages.Count))
    }
    if ($null -ne $ManifestRows -and $ManifestRows.Count -gt 0) {
        $outcomes = @($ManifestRows | Group-Object { $_.Outcome } | Sort-Object Name | ForEach-Object { '{0}: {1}' -f $_.Name, (Format-Count $_.Count) })
        $recordName = $LatroManifestName
        if ($Run.Intake['Layout'] -ceq 'KAPE') { $recordName = 'logs' }
        Write-RunLogField 'Outcomes' ("by the collector's {0}:`n{1}" -f $recordName, ($outcomes -join "`n"))
        Write-RunLogField 'Not collected' ("{0} that this release would read, each in`n{1} with the collector's record of it" -f
            (Format-Count @($Run.UncollectedFiles).Count), $NotReadFileName)
        foreach ($uncollected in $Run.UncollectedFiles) { Add-NotReadRow -Path $Run.NotReadPath -Row $uncollected.Row }
    }
    $problems = @($Run.CollectorRecordProblems)
    if ($problems.Count -gt 0) {
        $shown = @($problems | Select-Object -First $CollectorRecordProblemsShown)
        if ($problems.Count -gt $shown.Count) { $shown += ('and {0} more' -f (Format-Count ($problems.Count - $shown.Count))) }
        Write-RunLogField 'Records' ($shown -join "`n")
    }
    $notKnown = [ordered]@{}
    foreach ($file in $Run.FilesToRead) {
        if ($file.How -eq 'not staged' -or $file.How -eq 'not needed') {
            Add-NotReadRow -Path $Run.NotReadPath -Row (New-NotReadRow -Path $file.InputPath -SourcePath (Get-SourcePathText $file) `
                -Artefact (Get-FileRole -Name $file.Role)['Artefact'] -Reason $file.Reason)
            if ($file.How -eq 'not staged') { Write-RunLogField 'Not staged' ("{0}`n{1}" -f $file.InputPath, $file.Reason) }
        } elseif ($file.Decision.Cut) {
            Write-RunLogField 'Cut' ("{0}`n{1}" -f $file.InputPath, $file.Reason)
        } elseif (Test-PartRead -Decision $file.Decision) {
            Write-RunLogField 'Part read' ("{0}`n{1}" -f $file.InputPath, $file.Reason)
        } elseif ($null -ne $file.Reason) {
            if (-not $notKnown.Contains($file.Reason)) { $notKnown[$file.Reason] = @() }
            $notKnown[$file.Reason] += $file.InputPath
        }
    }
    foreach ($reason in $notKnown.Keys) { Write-RunLogField 'Read, but' ((@($reason) + $notKnown[$reason]) -join "`n") }
}
