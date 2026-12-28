# SPDX-License-Identifier: 0BSD
# Copyright (C) 2026 by outis
#
# Functions of noctuary, read by noctuary.ps1; not a script to run.

# Change 1-intake-forms: the input's form, recognised from its listing, and
# the listing (ADR 0002; ticket "Collections: what is accepted"). 2.0.0
# recognises one form, a Velociraptor collection (from 2.2.0 of any artefact),
# zipped, as the zip parts of one split zip, or extracted (its root given);
# any other input is read by the loose fallback. Nothing here reads a
# file's content: a zip's directory is its listing.

# not-read.csv's reason for a .gz that Select-WrappedFile passes over.
$WrapperNotOpenedReason = 'a .gz of a zip or a zip part that lies beside it: not opened'

function ConvertTo-IndexLimit {
    # -IndexLimit's value, checked once: $null (not given) gives the least,
    # the default; otherwise digits only, a whole number of at least the
    # least. Anything else throws, naming the parameter and the value. Pure.
    param([AllowNull()][object]$Given)
    if ($null -eq $Given) { return [long]$IndexLimitLeast }
    $limit = [long]0
    $isWholeNumber = "$Given" -match '^[0-9]+$' -and
        [long]::TryParse("$Given", [Globalization.NumberStyles]::None, [Globalization.CultureInfo]::InvariantCulture, [ref]$limit)
    if (-not $isWholeNumber -or $limit -lt $IndexLimitLeast) {
        throw ("{0}-IndexLimit takes a whole number of at least {1},`nthe most files and folders the loose fallback indexes;`ngiven: '{2}'" -f
            $RefusalPrefix, (Format-Count $IndexLimitLeast), $Given)
    }
    return $limit
}

function Get-CollectionRootFile {
    # The names of the files that can stand at a collection's root, by
    # $VelociraptorCollectionRoot: the four that mark it ($VelociraptorRootMark)
    # and three more.
    $root = $VelociraptorCollectionRoot[0]
    return @($root['ClientInfo'], $root['CollectionContext'], $root['Requests'], $root['Log'],
        $root['LogIndex'], $root['Uploads'], $root['UploadsIndex'])
}

function Test-HoldsCollectionRootFile {
    # Whether names (a folder's children, or a zip's root entries) hold any
    # root file of a collection: the folder or zip holds part of a root at
    # least, and what it lacks of the mark is told (Get-CollectionRootMatch).
    # Pure.
    param([string[]]$Names)
    foreach ($name in (Get-CollectionRootFile)) {
        if ($Names -contains $name) { return $true }
    }
    return $false
}

function Get-CollectionRootMatch {
    # Whether names (a folder's children, or a zip's root entries) are those of
    # a collection's root: Recognised where every file of $VelociraptorRootMark
    # is there; otherwise Absent names each that is not. Compared without case.
    # Pure.
    param([string[]]$Names)
    $absent = @($VelociraptorRootMark | Where-Object { $Names -notcontains $_ })
    return @{ Recognised = ($absent.Count -eq 0); Absent = $absent }
}

function Get-CollectionArtefactName {
    # The names of the Velociraptor artefacts a collection's results are of, by
    # the names of its files in results/ (<artefact>%2F<source>.json, or
    # <artefact>.json where the source has no name; .csv; .json.index), each
    # once, sorted; none where it holds no such file. -Paths: from the
    # collection's root, '/' or '\' between parts. No file is opened. Pure.
    param([string[]]$Paths)
    $pattern = '^{0}(?<artefact>[^/%]+)(?:%2F[^/]*)?\.(?:json|csv|json\.index)$' -f [regex]::Escape($VelociraptorCollectionRoot[0]['ResultsFolder'])
    return @($Paths | ForEach-Object { if ($_.Replace('\', '/') -match $pattern) { $Matches['artefact'] } } | Sort-Object -Unique)
}

function Get-ZipPartSet {
    # The split zips among a folder's file names: one row a zip name (Zip,
    # as the first part's name gives it), its Parts' names in number order,
    # and Problem: $null where they are numbered from 001 without a gap,
    # else the first part missing or out of the numbering. Pure.
    param([string[]]$Names)
    $sets = [ordered]@{}
    foreach ($name in $Names) {
        if ($name -match $ZipPartNamePattern) {
            $key = $Matches['zip'].ToLowerInvariant()
            if (-not $sets.Contains($key)) { $sets[$key] = @{ Zip = $Matches['zip']; Numbered = @{} } }
            $sets[$key].Numbered[[int]$Matches['number']] = $name
        }
    }
    foreach ($set in $sets.Values) {
        $numbers = @($set.Numbered.Keys | Sort-Object)
        $problem = $null
        for ($expected = 1; $expected -le $numbers.Count; $expected++) {
            if ($numbers[$expected - 1] -ne $expected) {
                if ($numbers[0] -lt 1) {
                    $problem = 'zip part {0} is outside the numbering from 001' -f $set.Numbered[$numbers[0]]
                } else {
                    $problem = 'zip part {0}.{1:000} is not in the folder' -f $set.Zip, $expected
                }
                break
            }
        }
        @{ Zip = $set.Zip; Parts = @($numbers | ForEach-Object { $set.Numbered[$_] }); Problem = $problem }
    }
}

function Get-ZipPartLengthProblem {
    # Why zip parts' lengths do not fit one split zip, or $null: every part
    # but the last as long as the first, the last no longer (ADR 0002: "of
    # the collector's fixed size"; no collector's size is held, so the
    # first part's stands for it). Pure.
    param([string[]]$Names, [long[]]$Lengths)
    for ($i = 1; $i -lt $Lengths.Count; $i++) {
        $isLast = $i -eq $Lengths.Count - 1
        if ((-not $isLast -and $Lengths[$i] -ne $Lengths[0]) -or ($isLast -and $Lengths[$i] -gt $Lengths[0])) {
            return ('zip part {0} is {1} bytes, the first {2}' -f $Names[$i], (Format-Count $Lengths[$i]), (Format-Count $Lengths[0]))
        }
    }
    return $null
}

function New-NotReadRow {
    # A row of not-read.csv: what was found and not read, and why.
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '',
        Justification = 'Makes a hashtable in memory; changes nothing outside it.')]
    param([string]$Path, [string]$Reason, [string]$SourcePath = 'not determined (not read)',
        [string]$Artefact = 'not determined (not read)')
    return @{ Path = $Path; SourcePath = $SourcePath; Artefact = $Artefact; Reason = $Reason }
}

function Open-ZipStream {
    # A zip, or a split zip's zip parts as one stream, opened for reading.
    param([string[]]$Paths)
    if ($Paths.Count -eq 1) {
        return [System.IO.File]::Open($Paths[0], [System.IO.FileMode]::Open, [System.IO.FileAccess]::Read, [System.IO.FileShare]::Read)
    }
    return (New-ZipPartStream -Paths $Paths)
}

function Get-ZipListing {
    # A zip's entries, or a split zip's through the ZipPartStream: one row
    # an entry, Path its name as stored and Length. .NET's zip reader reads
    # the central directory (Zip64 included); names are decoded as UTF-8
    # whether bit 11 marks them so or not, so that no machine's code page
    # enters them (knowledge gap zip-bit11-non-ascii-names: the collector's
    # names above 0x7F are not held), and an entry whose name is not valid
    # UTF-8 (U+FFFD in it) goes to NotRead. Throws where the directory
    # cannot be read.
    param([string[]]$Paths)
    Add-Type -AssemblyName System.IO.Compression
    $files = New-Object 'System.Collections.Generic.List[object]'
    $notRead = New-Object 'System.Collections.Generic.List[object]'
    $stream = Open-ZipStream -Paths $Paths
    try {
        $archive = New-Object System.IO.Compression.ZipArchive -ArgumentList @($stream,
            [System.IO.Compression.ZipArchiveMode]::Read, $false, [System.Text.Encoding]::UTF8)
        try {
            # get_Entries(), not the property: it throws where the directory is
            # damaged, and PowerShell 5.1 would give $null, an empty zip.
            foreach ($entry in $archive.get_Entries()) {
                if ($entry.FullName.Contains([string][char]0xFFFD)) {
                    $notRead.Add((New-NotReadRow -Path $entry.FullName -Reason 'its name is not valid UTF-8, so it is not matched to anything'))
                } elseif (-not $entry.FullName.EndsWith('/')) {
                    $files.Add(@{ Path = $entry.FullName; Length = $entry.Length })
                }
            }
        } finally {
            $archive.Dispose()
        }
    } finally {
        $stream.Dispose()
    }
    return @{ Files = $files; NotRead = $notRead }
}

function Get-FolderListing {
    # Every file below a folder, through extended-length paths: one row a
    # file, Path relative to the folder and Length. A reparse point
    # (junction, link) is listed, never entered or read; a folder that
    # cannot be listed goes to NotRead and Unlisted, and the walk goes on.
    # -Loose, the loose fallback's walk: every file and folder counts
    # against -IndexLimit, one past it throws (STOPPED, ADR 0003); a folder
    # that is a collection's root, a zip and a zip part are never
    # read into (ticket "Collections", question 2): each goes to NotRead.
    param([string]$Folder, [switch]$Loose, [long]$IndexLimit, [string]$ShownFolder)
    $files = New-Object 'System.Collections.Generic.List[object]'
    $notRead = New-Object 'System.Collections.Generic.List[object]'
    $unlisted = New-Object 'System.Collections.Generic.List[object]'
    $root = New-Object System.IO.DirectoryInfo -ArgumentList $Folder
    # Paths are cut from FullName, whose form is the root's own (\\?\ kept).
    $rootLength = $root.FullName.TrimEnd('\').Length + 1
    $pending = New-Object 'System.Collections.Generic.Stack[System.IO.DirectoryInfo]'
    $pending.Push($root)
    $indexed = [long]0
    while ($pending.Count -gt 0) {
        $directory = $pending.Pop()
        $relativeFolder = if ($directory.FullName.Length -ge $rootLength) { $directory.FullName.Substring($rootLength) } else { '' }
        try {
            # @() inside the try: the enumeration is lazy and can throw part-way
            $children = @($directory.EnumerateFileSystemInfos())
        } catch {
            $unlisted.Add($relativeFolder)
            $notRead.Add((New-NotReadRow -Path $relativeFolder -Reason ('its folder could not be listed: {0}' -f (Get-ErrorMessage $_.Exception))))
            continue
        }
        if ($Loose -and $relativeFolder -ne '' -and (Get-CollectionRootMatch -Names @($children | ForEach-Object { $_.Name })).Recognised) {
            $notRead.Add((New-NotReadRow -Path $relativeFolder -Reason 'a collection, not read by the loose fallback: give this path'))
            continue
        }
        foreach ($child in $children) {
            $indexed++
            if ($Loose -and $indexed -gt $IndexLimit) {
                throw ("the loose fallback indexed {0} files and folders,`nits limit, and stops before analysis; -IndexLimit raises it:`n{1}" -f
                    (Format-Count $IndexLimit), $ShownFolder)
            }
            $path = $child.FullName.Substring($rootLength)
            if (($child.Attributes -band [System.IO.FileAttributes]::ReparsePoint) -ne 0) {
                $notRead.Add((New-NotReadRow -Path $path -Reason 'a junction or link, not followed'))
            } elseif ($child -is [System.IO.DirectoryInfo]) {
                $pending.Push($child)
            } elseif ($Loose -and ($child.Name -like '*.zip' -or $child.Name -match $ZipPartNamePattern -or $child.Name -match $WrappedZipNamePattern)) {
                $notRead.Add((New-NotReadRow -Path $path -Reason 'a zip, not read by the loose fallback: give its path'))
            } else {
                $files.Add(@{ Path = $path; Length = $child.Length })
            }
        }
    }
    return @{ Files = $files; NotRead = $notRead; Unlisted = $unlisted; Indexed = $indexed }
}

function Read-ZipInput {
    # A zip or a split zip's zip parts: its listing, whether it is a
    # collection, and, where its root holds a root file of a collection but
    # not every one that marks it, those not there (RootMembersAbsent): such a
    # zip is not a collection, and goes to the loose fallback (ticket
    # "Collections": a form that does not match goes to the fallback).
    param([string[]]$Paths, [string]$Shown)
    try {
        $listing = Get-ZipListing -Paths $Paths
    } catch {
        throw ("{0}:`nits zip directory could not be read:`n{1}" -f $Shown, (Get-ErrorMessage $_.Exception))
    }
    $rootNames = @($listing.Files | ForEach-Object { $_.Path } | Where-Object { -not $_.Contains('/') })
    $match = Get-CollectionRootMatch -Names $rootNames
    $absent = @()
    if (-not $match.Recognised -and (Test-HoldsCollectionRootFile -Names $rootNames)) { $absent = $match.Absent }
    return @{ Listing = $listing; Recognised = $match.Recognised; RootMembersAbsent = $absent }
}

function Test-ReparsePoint {
    # Whether a file-system entry is a junction or link (a reparse point). Pure.
    param([System.IO.FileSystemInfo]$Entry)
    return (($Entry.Attributes -band [System.IO.FileAttributes]::ReparsePoint) -ne 0)
}

function Find-ZipCollection {
    # The collections among one folder's zips and split zips: a row each,
    # Packing ('zip' or 'split zip'), Files (the zip's or the zip parts'
    # rows, Get-ZipFile's), Names (their names in the folder), Name (as shown:
    # -Shown, then the zip's name) and Read (Read-ZipInput's). -Files: the
    # folder's rows (Get-ZipFile), links left out. A zip whose directory
    # cannot be read, or a split zip not complete, is refused with
    # -RefuseBroken (the folder given), else passed over (one level down,
    # where the listing names its folder).
    param([object[]]$Files, [string]$Shown, [switch]$RefuseBroken)
    $found = @()
    foreach ($zip in @($Files | Where-Object { $_.Name -like '*.zip' })) {
        try {
            Assert-ZipFileUnwrapped -Files @($zip) -Shown $Shown
            $read = Read-ZipInput -Paths @($zip.Path) -Shown ($Shown + $zip.GivenName)
        } catch {
            if ($RefuseBroken) { throw }
            continue
        }
        if ($read.Recognised) { $found += @{ Packing = 'zip'; Files = @($zip); Names = @($zip.GivenName); Name = $Shown + $zip.GivenName; Read = $read } }
    }
    foreach ($set in @(Get-ZipPartSet -Names @($Files | ForEach-Object { $_.Name }))) {
        try {
            $parts = Get-SplitZipPart -Files $Files -Set $set -Shown $Shown
            $read = Read-ZipInput -Paths @($parts | ForEach-Object { $_.Path }) -Shown ($Shown + $set.Zip)
        } catch {
            if ($RefuseBroken) { throw }
            continue
        }
        if ($read.Recognised) {
            $found += @{ Packing = 'split zip'; Files = $parts; Names = @($parts | ForEach-Object { $_.GivenName }); Name = $Shown + $set.Zip; Read = $read }
        }
    }
    return $found
}

function Assert-ZipFileUnwrapped {
    # Throws for the first of -Files (Get-ZipFile's rows) whose .gz could not
    # be unwrapped, naming it and why.
    param([object[]]$Files, [string]$Shown)
    foreach ($file in $Files) {
        if ($null -ne $file.Problem) { throw ("{0}{1}:`nits .gz could not be unwrapped:`n{2}" -f $Shown, $file.GivenName, $file.Problem) }
    }
}

function Get-SplitZipPart {
    # A split zip's zip parts, in order, each its row of -Files
    # (Get-ZipFile), once their numbering and lengths fit; otherwise the split
    # zip is refused, naming the zip part (ADR 0002).
    param([object[]]$Files, [hashtable]$Set, [string]$Shown = '')
    if ($null -ne $Set.Problem) { throw ("the split zip {0}`nis not complete or not in order:`n{1}" -f $Set.Zip, $Set.Problem) }
    $parts = @(foreach ($name in $Set.Parts) { @($Files | Where-Object { $_.Name -eq $name })[0] })
    Assert-ZipFileUnwrapped -Files $parts -Shown $Shown
    $lengths = [long[]]@($parts | ForEach-Object { (New-Object System.IO.FileInfo -ArgumentList $_.Path).Length })
    $problem = Get-ZipPartLengthProblem -Names $Set.Parts -Lengths $lengths
    if ($null -ne $problem) { throw ("the split zip {0}`nis not complete or not in order:`n{1}" -f $Set.Zip, $problem) }
    return ,$parts
}

function Read-InputListing {
    # Recognises the input's form from its listing and lists it. A folder:
    # its root a collection (extracted); else one collection at its top or
    # one level down (a zip, a split zip or an extracted root), the files in
    # the folder the collection sits in loose files beside it, everything
    # else not read; else the loose fallback. A zip or a zip part:
    # that zip or split zip, else the loose fallback over its entries. Any
    # other file: the loose fallback, that file alone. Two collections are
    # refused. Returns the intake's state for $Run.Intake: InputPath (full),
    # Recognised, Packing ('zip', 'split zip' or 'extracted' for a
    # collection; 'folder', 'zip', 'split zip' or 'file' for the loose
    # fallback), CollectionRoot (the subfolder that is an extracted
    # collection's root, one level down; '' otherwise), ZipParts (the paths
    # they are read at, \\?\ form), ZipPartsGiven (their paths in the input,
    # a wrapped one's its .gz), Files (Path: a zip's
    # entry name, '/' between parts, or a path relative to the folder given,
    # '\'; Length; Beside, on a loose file beside a collection), NotRead
    # (rows for not-read.csv), Unlisted (folders not listed) and Indexed
    # (the loose fallback's count, else $null), and RootMembersAbsent (where
    # the input given holds part of a collection's root: the files that mark
    # one and are not there; it is read by the loose fallback). -InputPath is the full path
    # the command line's step checked. -Unwrapped: $Run.UnwrappedFiles.
    param([string]$InputPath, [long]$IndexLimit, [System.Collections.IDictionary]$Unwrapped = @{})
    $fullPath = $InputPath
    $extended = ConvertTo-ExtendedLengthPath $fullPath
    $intake = @{
        InputPath = $fullPath; Recognised = $false; Packing = $null; CollectionRoot = ''; ZipParts = @(); ZipPartsGiven = @(); Indexed = $null
        RootMembersAbsent = @()
        Files     = New-Object 'System.Collections.Generic.List[object]'
        NotRead   = New-Object 'System.Collections.Generic.List[object]'
        Unlisted  = New-Object 'System.Collections.Generic.List[object]'
    }
    if ([System.IO.Directory]::Exists($extended)) {
        $top = @((New-Object System.IO.DirectoryInfo -ArgumentList $extended).EnumerateFileSystemInfos())
        # A junction or link is never opened or entered: the rows beside a
        # collection, or the loose fallback's walk, name it.
        $topFiles = @($top | Where-Object { $_ -is [System.IO.FileInfo] -and -not (Test-ReparsePoint $_) })
        # Each collection found, a row: Packing and Name (as a refusal shows
        # it); Root and Listing for an extracted one, Files and Read for a
        # zip or split zip; Folder ('' for the folder given, else the
        # subfolder it sits in), its Names there and Entries, all that folder
        # holds.
        $collections = @()
        $topNames = @($topFiles | ForEach-Object { $_.Name })
        if (Test-HoldsCollectionRootFile -Names $topNames) {
            $match = Get-CollectionRootMatch -Names $topNames
            if ($match.Recognised) {
                $collections += @{ Packing = 'extracted'; Name = [System.IO.Path]::GetFileName($fullPath); Root = ''; Listing = (Get-FolderListing -Folder $extended) }
            } else {
                # Part of a collection's root: not a collection; the folder
                # goes on to its zips, then to the loose fallback.
                $intake.RootMembersAbsent = $match.Absent
            }
        }
        foreach ($found in @(Find-ZipCollection -Files @(Get-ZipFile -Files $topFiles -Unwrapped $Unwrapped) -Shown '' -RefuseBroken)) {
            $found['Folder'] = ''
            $found['Entries'] = $top
            $collections += $found
        }
        # Collections are looked for one level down too (ticket "Collections",
        # question 2), so that a second one is refused, a zip beside its own
        # extracted folder among them; each folder directly inside is looked
        # in, an extracted collection's own included.
        foreach ($subfolder in @($top | Where-Object { $_ -is [System.IO.DirectoryInfo] -and -not (Test-ReparsePoint $_) })) {
            try {
                $children = @($subfolder.EnumerateFileSystemInfos())
            } catch {
                continue   # named by the rows beside a collection or the loose fallback's walk
            }
            $files = @($children | Where-Object { $_ -is [System.IO.FileInfo] -and -not (Test-ReparsePoint $_) })
            if ((Get-CollectionRootMatch -Names @($files | ForEach-Object { $_.Name })).Recognised) {
                $collections += @{ Packing = 'extracted'; Name = $subfolder.Name; Root = $subfolder.Name; Listing = (Get-FolderListing -Folder $subfolder.FullName)
                    Folder = ''; Names = @($subfolder.Name); Entries = $top }
            }
            foreach ($found in @(Find-ZipCollection -Files @(Get-ZipFile -Files $files -Unwrapped $Unwrapped) -Shown ($subfolder.Name + '\'))) {
                $found['Folder'] = $subfolder.Name
                $found['Entries'] = $children
                $collections += $found
            }
        }
        if ($collections.Count -gt 1) {
            throw ("{0}`nholds {1} collections:`n{2}`nthis release reads one a run: give the path of one" -f
                $fullPath, $collections.Count, (@($collections | ForEach-Object { '  {0} ({1})' -f $_.Name, $_.Packing }) -join "`n"))
        }
        if ($collections.Count -eq 1) {
            $collection = $collections[0]
            $intake.Recognised = $true
            $intake.Packing = $collection.Packing
            if ($collection.Packing -eq 'extracted') {
                $intake.CollectionRoot = $collection.Root
                Add-ListingToIntake -Intake $intake -Listing $collection.Listing -Under $collection.Root
                if ($collection.Root -eq '') { return $intake }   # the input is the collection: nothing sits beside it
                $readSubfolder = $collection.Root
            } else {
                $intake.ZipParts = @($collection.Files | ForEach-Object { $_.Path })
                $intake.ZipPartsGiven = @($collection.Files | ForEach-Object { $_.GivenPath })
                Add-ListingToIntake -Intake $intake -Listing $collection.Read.Listing
                $readSubfolder = $collection.Folder
            }
            if ($readSubfolder -ne '') {
                # The look one level down passed over a zip it could not read.
                # In the subfolder now read, it is refused as at the top.
                $subfolder = New-Object System.IO.DirectoryInfo -ArgumentList ([System.IO.Path]::Combine($extended, $readSubfolder))
                $files = @($subfolder.EnumerateFiles() | Where-Object { -not (Test-ReparsePoint $_) })
                $null = Find-ZipCollection -Files @(Get-ZipFile -Files $files -Unwrapped $Unwrapped) -Shown ($readSubfolder + '\') -RefuseBroken
            }
            Add-NeighbourToIntake -Intake $intake -Entries $collection.Entries -CollectionNames $collection.Names -Under $collection.Folder
            if ($collection.Folder -ne '') {
                Add-NeighbourToIntake -Intake $intake -Entries $top -CollectionNames @($collection.Folder) -FilesNotRead
            }
            return $intake
        }
        $listing = Get-FolderListing -Folder $extended -Loose -IndexLimit $IndexLimit -ShownFolder $fullPath
        $intake.Packing = 'folder'
        Add-ListingToIntake -Intake $intake -Listing $listing
        $intake.Indexed = $listing.Indexed
        return $intake
    }
    if (-not [System.IO.File]::Exists($extended)) { throw ("the input is not found:`n{0}" -f $fullPath) }
    $name = [System.IO.Path]::GetFileName($fullPath)
    $zipFileName = Get-UnwrappedName -Name $name
    if ($null -eq $zipFileName) { $zipFileName = $name }
    if ($zipFileName -like '*.zip' -or $zipFileName -match $ZipPartNamePattern) {
        if ($zipFileName -match $ZipPartNamePattern) {
            $zipName = $Matches['zip']
            $folder = [System.IO.Path]::GetDirectoryName($extended)
            $siblings = @(Get-ZipFile -Files @((New-Object System.IO.DirectoryInfo -ArgumentList $folder).EnumerateFiles()) -Unwrapped $Unwrapped)
            $set = @(Get-ZipPartSet -Names @($siblings | ForEach-Object { $_.Name }) | Where-Object { $_.Zip -eq $zipName })[0]
            $zipFiles = Get-SplitZipPart -Files $siblings -Set $set
            $packing = 'split zip'
        } else {
            $zipFiles = @(Get-ZipFile -Files @(New-Object System.IO.FileInfo -ArgumentList $extended) -Unwrapped $Unwrapped)
            Assert-ZipFileUnwrapped -Files $zipFiles
            $packing = 'zip'
        }
        $paths = @($zipFiles | ForEach-Object { $_.Path })
        $read = Read-ZipInput -Paths $paths -Shown $name
        $intake.Recognised = $read.Recognised
        $intake.RootMembersAbsent = $read.RootMembersAbsent
        $intake.Packing = $packing
        $intake.ZipParts = $paths
        $intake.ZipPartsGiven = @($zipFiles | ForEach-Object { $_.GivenPath })
        if (@($zipFiles | ForEach-Object { $_.GivenName }) -notcontains $name) {
            # The .gz of a zip part that lies beside it: that zip part is read.
            $intake.NotRead.Add((New-NotReadRow -Path $name -Reason $WrapperNotOpenedReason))
        }
        Add-ListingToIntake -Intake $intake -Listing $read.Listing
        if (-not $read.Recognised) {
            $intake.Indexed = [long]$read.Listing.Files.Count
            if ($intake.Indexed -gt $IndexLimit) {
                throw ("the loose fallback indexed {0} entries,`nits limit, and stops before analysis; -IndexLimit raises it:`n{1}" -f
                    (Format-Count $IndexLimit), $fullPath)
            }
        }
        return $intake
    }
    $intake.Packing = 'file'
    $intake.Files.Add(@{ Path = $name; Length = (New-Object System.IO.FileInfo -ArgumentList $extended).Length })
    $intake.Indexed = [long]1
    return $intake
}

function Add-NeighbourToIntake {
    # What a folder holds bar the collection (-CollectionNames, its names
    # there), added to the intake: a file as a loose file beside the
    # collection, or, with -FilesNotRead (the folder given, where the
    # collection sits in a subfolder), a row not read; a subfolder, with its
    # count, and a junction or link, a row not read. -Under: the folder's
    # path in the input, '' for the folder given.
    param([hashtable]$Intake, [object[]]$Entries, [string[]]$CollectionNames, [string]$Under = '', [switch]$FilesNotRead)
    $entryNames = @($Entries | ForEach-Object { $_.Name })
    foreach ($entry in $Entries) {
        if ($CollectionNames -contains $entry.Name) { continue }
        if ($Under -eq '') { $path = $entry.Name } else { $path = $Under + '\' + $entry.Name }
        if (Test-ReparsePoint $entry) {
            $reason = 'a junction or link, not followed'
        } elseif ($entry -is [System.IO.DirectoryInfo]) {
            try {
                $holds = '{0} files and folders directly in it' -f (Format-Count @($entry.EnumerateFileSystemInfos()).Count)
            } catch {
                $holds = 'which could not be listed'
            }
            $reason = 'a subfolder beside a collection, {0}: only the files at the top of its folder are read' -f $holds
        } elseif ($entryNames -contains (Get-UnwrappedName -Name $entry.Name)) {
            $reason = $WrapperNotOpenedReason
        } elseif ($FilesNotRead) {
            $reason = 'a file outside the subfolder the collection is in: only the files at the top of that subfolder are read'
        } else {
            $Intake.Files.Add(@{ Path = $path; Length = $entry.Length; Beside = $true })
            continue
        }
        $Intake.NotRead.Add((New-NotReadRow -Path $path -Reason $reason))
    }
}

function Add-ListingToIntake {
    # A listing's files, rows not read and folders not listed, added to the
    # intake's. -Under: the subfolder of the input the listing is of, put
    # before each of its paths; '' for the input itself, or a zip's entries.
    param([hashtable]$Intake, [hashtable]$Listing, [string]$Under = '')
    if ($Under -ne '') {
        foreach ($row in $Listing.Files) { $row.Path = $Under + '\' + $row.Path }
        foreach ($row in $Listing.NotRead) { $row.Path = $Under + '\' + $row.Path }
        $Listing.Unlisted = [object[]]@($Listing.Unlisted | ForEach-Object { $Under + '\' + $_ })
    }
    foreach ($name in @('Files', 'NotRead', 'Unlisted')) {
        if ($Listing.ContainsKey($name)) { $Intake[$name].AddRange($Listing[$name]) }
    }
}

function Write-NotReadFile {
    # not-read.csv in the run folder: its header and the rows given, UTF-8
    # without BOM, CRLF, every cell quoted (ADR 0011, "Names"; code.md,
    # "Conventions"). Later steps add theirs with Add-NotReadRow.
    param([string]$Path, [object[]]$Rows)
    $utf8WithoutBom = New-Object System.Text.UTF8Encoding -ArgumentList $false
    $lines = @(Format-CsvLine -Cells $NotReadColumns)
    foreach ($row in $Rows) { $lines += Format-CsvLine -Cells @($row.Path, $row.SourcePath, $row.Artefact, $row.Reason) }
    [System.IO.File]::WriteAllText($Path, (($lines -join "`r`n") + "`r`n"), $utf8WithoutBom)
}

function Add-NotReadRow {
    # One row appended to not-read.csv.
    param([string]$Path, [hashtable]$Row)
    $utf8WithoutBom = New-Object System.Text.UTF8Encoding -ArgumentList $false
    $line = Format-CsvLine -Cells @($Row.Path, $Row.SourcePath, $Row.Artefact, $Row.Reason)
    [System.IO.File]::AppendAllText($Path, $line + "`r`n", $utf8WithoutBom)
}

function Format-CsvLine {
    # One CSV line, every cell quoted, a quote inside doubled. Pure.
    param([string[]]$Cells)
    # No pipeline: a row a call, fourteen cells each.
    return (@(foreach ($cell in $Cells) { '"' + "$cell".Replace('"', '""') + '"' }) -join ',')
}

function Write-IntakeRecord {
    # The run log's lines on the input: its form and packing, the artefacts a
    # collection's results are of, what was found and not read, the index limit, and, for the loose fallback, that one
    # host is assumed.
    param([hashtable]$Intake, [long]$IndexLimit)
    Write-RunLogField 'Input' $Intake.InputPath
    if ($Intake.Recognised) {
        Write-RunLogField 'Form' ('a Velociraptor collection ({0})' -f $Intake.Packing)
        $rootLength = 0
        if ($Intake.CollectionRoot -ne '') { $rootLength = $Intake.CollectionRoot.Length + 1 }
        $artefacts = @(Get-CollectionArtefactName -Paths @($Intake.Files | Where-Object { -not $_.ContainsKey('Beside') } | ForEach-Object { $_.Path.Substring($rootLength) }))
        if ($artefacts.Count -eq 0) { $artefacts = @('not told: it holds no results') }
        Write-RunLogField 'Artefacts' ($artefacts -join "`n")
        Write-RunLogField 'Index limit' ('{0} (not used: a collection was recognised)' -f (Format-Count $IndexLimit))
        # The knowledge base (inferred, Velociraptor 0.77.5's code and the
        # collections of 0.77.3): client_info.json names the machine the
        # collector ran on, the examined host only in a live collection, and
        # nothing in the collection says whether it was live or of an image.
        # The zip's name holds that machine's name by default alone (0.77.4's
        # code): whoever builds the collector can change it (0.77.5's).
        Write-RunLogField 'Collector' ("client_info.json names the machine the collector ran on,`n" +
            "shown as the collector's, never as the examined host's")
    } else {
        Write-RunLogField 'Form' ('no collection recognised: the loose fallback ({0})' -f $Intake.Packing)
        if ($Intake.RootMembersAbsent.Count -gt 0) {
            Write-RunLogField 'Part of a root' ("it holds part of a Velociraptor collection's root; not there:`n" +
                ($Intake.RootMembersAbsent -join "`n"))
        }
        Write-RunLogField 'Index limit' ('{0} ({1} files and folders indexed)' -f (Format-Count $IndexLimit), (Format-Count $Intake.Indexed))
        Write-RunLogField 'Host' 'one host assumed, not checked (the loose fallback)'
    }
    # The collection read is named also where the input given is a folder
    # holding it.
    if ($Intake.CollectionRoot -ne '') { Write-RunLogField 'Collection at' $Intake.CollectionRoot }
    if ($Intake.ZipPartsGiven.Count -eq 1) { Write-RunLogField 'Zip' $Intake.ZipPartsGiven[0] }
    if ($Intake.ZipPartsGiven.Count -gt 1) { Write-RunLogField 'Zip parts' ($Intake.ZipPartsGiven -join "`n") }
    $beside = @($Intake.Files | Where-Object { $_.ContainsKey('Beside') }).Count
    if ($Intake.Recognised) {
        Write-RunLogField 'Found' ('{0} files in the collection, {1} beside it' -f (Format-Count ($Intake.Files.Count - $beside)), (Format-Count $beside))
    } else {
        Write-RunLogField 'Found' ('{0} files' -f (Format-Count $Intake.Files.Count))
    }
    # A count of the listing alone: later steps add rows, and name each of
    # theirs in run.log (Write-StagingRecord).
    Write-RunLogField 'Not read' ("{0} at the listing, each in {1} with its reason;`na file a later step does not read is added there" -f
        (Format-Count $Intake.NotRead.Count), $NotReadFileName)
    foreach ($folder in $Intake.Unlisted) { Write-RunLogField 'Not listed' ('{0}: a folder that could not be listed' -f $folder) }
}

# Change 1-intake-verify: the input against its reference hash (ADR 0002,
# 0003; ADR 0009, "Skipping the intake check"). In 2.0.0 that is the
# SHA-256 a Velociraptor offline collector's log gives for its zip.

function Invoke-IntakeCheck {
    # The step 'checking the input': checks the input, or skips the check at
    # the analyst's request, keeps the result in $Run.IntakeCheck and writes
    # it to run.log. On a mismatch the run is graded FAIL and no later step
    # runs. A prompted run always checks: -SkipIntakeCheck makes a run
    # unprompted ($CommandLineParameters).
    param([hashtable]$Run)
    $skip = $Run.Arguments.ContainsKey('SkipIntakeCheck')
    $Run.IntakeCheck = Get-IntakeCheck -Intake $Run.Intake -Skip $skip -Counts $Run.Progress.Counts
    Write-IntakeCheckRecord -IntakeCheck $Run.IntakeCheck -Intake $Run.Intake
    if ($Run.IntakeCheck.Result -ceq 'mismatch') {
        $Run.LaterStepsNotRunCause = 'the input failed the intake check'
    }
}

function Get-IntakeCheck {
    # The input's intake check: @{ Result; Expected; Actual; Reason;
    # ReferencePath }. Result:
    #   'verified'          - the zip's SHA-256 is the reference hash
    #   'mismatch'          - it is not
    #   'no reference hash' - nothing to check against; nothing is hashed
    #   'not checked'       - skipped, at the analyst's request
    # Expected is the reference hash and ReferencePath the log it came from;
    # Actual is the zip's own SHA-256 (hex, $null where not hashed). Reason
    # says the result in words, "`n" between its lines. A zip is checked
    # whether or not it is recognised as a collection (with a password, the
    # zip the log's hash covers holds the collection inside another zip). A
    # zip that has a reference hash and cannot be read throws: its check
    # cannot run. -Counts: the step's progress, bytes hashed and to hash.
    param([hashtable]$Intake, [bool]$Skip, [long[]]$Counts = @(0, 0))
    $check = @{ Result = 'no reference hash'; Expected = $null; Actual = $null; Reason = $null; ReferencePath = $null }
    if ($Skip) {
        $check.Result = 'not checked'
        $check.Reason = 'intake not checked, at the analyst''s request: not verified'
        return $check
    }
    if ($Intake.ZipParts.Count -eq 0) {
        if ($Intake.Recognised) { $kind = 'an extracted collection' } else { $kind = 'loose files' }
        $check.Reason = "unverified, no reference hash:`n{0}: the hash in a`ncollector's log is its zip's" -f $kind
        return $check
    }
    $logPath = Get-CollectorLogPath -ZipPath $Intake.ZipPartsGiven[0]
    $reference = Read-ReferenceHash -LogPath $logPath
    if ($null -eq $reference.Sha256) {
        $check.Reason = "unverified, no reference hash:`n{0}`n{1}" -f $reference.Problem, $logPath
        return $check
    }
    $check.Expected = $reference.Sha256
    $check.ReferencePath = $logPath
    $check.Actual = Get-ZipSha256 -Paths $Intake.ZipParts -Counts $Counts
    if ($Intake.ZipParts.Count -eq 1) { $what = 'the zip''s SHA-256' } else { $what = 'the zip parts'' SHA-256, read in order as one zip,' }
    if ($check.Actual -ceq $check.Expected) {
        $check.Result = 'verified'
        $check.Reason = "verified:`n{0}`nis the one its collector's log gives" -f $what
    } else {
        $check.Result = 'mismatch'
        $check.Reason = "mismatch, nothing is analysed:`n{0}`nis not the one its collector's log gives" -f $what
    }
    return $check
}

function Get-CollectorLogPath {
    # Where a zip's collector's log lies: in the zip's folder (the knowledge
    # base at 1c513dcc, for an offline collector made by Velociraptor's
    # CreateCollector artifact: inferred, 0.77.4's code, carried to 0.77.5,
    # extrapolated), under the zip's name with .log for .zip, whatever name
    # the collector was built to give (inferred, 0.77.5's code, for that
    # version alone; seen in one run of it); for a zip part, by its split
    # zip's name.
    # A renamed zip or log is not looked for: the log's hash line names no
    # file, so nothing else would tie the two. -ZipPath ends in .zip, or
    # .zip.<three digits>, in any letter case, and in .gz after either where
    # it is wrapped. Pure.
    param([string]$ZipPath)
    return [System.IO.Path]::ChangeExtension(($ZipPath -replace '(\.[0-9]{3})?(\.gz)?$', ''), '.log')
}

function Read-ReferenceHash {
    # The reference hash in a collector's log: @{ Sha256; Problem }, one of
    # them $null. A log that is not there, is a link (never followed, as in
    # the listing) or cannot be read gives none, and Problem says so.
    param([string]$LogPath)
    $log = New-Object System.IO.FileInfo -ArgumentList $LogPath
    if (-not $log.Exists) { return @{ Sha256 = $null; Problem = 'no collector''s log was found at' } }
    if (Test-ReparsePoint $log) { return @{ Sha256 = $null; Problem = 'the collector''s log is a junction or link, not followed:' } }
    try {
        # ReadLines gives the lines one at a time, as UTF-8.
        return (Get-ReferenceHashFromLine -Lines ([System.IO.File]::ReadLines($LogPath)))
    } catch {
        return @{ Sha256 = $null; Problem = "the collector's log could not be read:`n{0}" -f (Get-ErrorMessage $_.Exception) }
    }
}

function Get-ReferenceHashFromLine {
    # The reference hash in a collector's log's lines: @{ Sha256; Problem },
    # one of them $null. Taken only where the log holds exactly one hash
    # line, in the collector's form. The collector writes one, so with more,
    # equal or not, which is the zip's is not known. Pure.
    param([System.Collections.IEnumerable]$Lines)
    $hashLines = New-Object 'System.Collections.Generic.List[string]'
    foreach ($line in $Lines) {
        if ($line -cmatch $ContainerHashLinePattern) { $hashLines.Add($line) }
    }
    if ($hashLines.Count -eq 0) { return @{ Sha256 = $null; Problem = 'the collector''s log holds no Container hash line:' } }
    if ($hashLines.Count -gt 1) {
        return @{ Sha256 = $null; Problem = 'the collector''s log holds {0} Container hash lines, not one:' -f (Format-Count $hashLines.Count) }
    }
    if ($hashLines[0] -cmatch $ContainerHashLineForm) { return @{ Sha256 = $Matches['sha256']; Problem = $null } }
    return @{ Sha256 = $null; Problem = 'the log''s Container hash line is not in the collector''s form:' }
}

function Get-ZipSha256 {
    # A zip's SHA-256, or that of a split zip's zip parts read in order as
    # one stream, lower-case hex. Throws where a byte cannot be read.
    # -Counts: as Get-IntakeCheck's.
    param([string[]]$Paths, [long[]]$Counts = @(0, 0))
    try {
        foreach ($path in $Paths) { $Counts[1] += [System.IO.FileInfo]::new($path).Length }
        if ($Paths.Count -eq 1) {
            $stream = [System.IO.File]::Open($Paths[0], [System.IO.FileMode]::Open, [System.IO.FileAccess]::Read, [System.IO.FileShare]::Read)
        } else {
            $stream = New-ZipPartStream -Paths $Paths
        }
        try { return (Get-StreamSha256 -Stream $stream -Counts $Counts) } finally { $stream.Dispose() }
    } catch {
        throw ("the zip could not be hashed against its collector's log:`n{0}`n{1}" -f $Paths[0], (Get-ErrorMessage $_.Exception))
    }
}

function Get-StreamSha256 {
    # The SHA-256 of a stream from where it stands to its end, lower-case
    # hex, read in pieces of $HashPieceBytes, each added to -Counts[0] once
    # hashed.
    param([System.IO.Stream]$Stream, [long[]]$Counts = @(0, 0))
    $piece = New-Object byte[] $HashPieceBytes
    $sha256 = New-Object System.Security.Cryptography.SHA256CryptoServiceProvider
    try {
        while (($bytesRead = $Stream.Read($piece, 0, $piece.Length)) -gt 0) {
            $null = $sha256.TransformBlock($piece, 0, $bytesRead, $null, 0)
            $Counts[0] += $bytesRead
        }
        $null = $sha256.TransformFinalBlock($piece, 0, 0)
        return (-join ($sha256.Hash | ForEach-Object { $_.ToString('x2') }))
    } finally {
        $sha256.Dispose()
    }
}

function Write-IntakeCheckRecord {
    # The run log's lines on the intake check: its result; the reference
    # hash, the log it came from and the zip's own hash, where there is one;
    # else the input by path, size and times (ADR 0002, 0009), which help
    # match a later check to it and do not show its bytes unchanged.
    param([hashtable]$IntakeCheck, [hashtable]$Intake)
    Write-RunLogField 'Intake check' $IntakeCheck.Reason
    if ($null -ne $IntakeCheck.Expected) {
        Write-RunLogField 'Reference hash' ("{0}`nfrom {1}" -f $IntakeCheck.Expected, $IntakeCheck.ReferencePath)
        Write-RunLogField 'Zip SHA-256' $IntakeCheck.Actual
        return
    }
    foreach ($description in (Get-UnverifiedInputDescription -Intake $Intake)) { Write-RunLogField 'Not hashed' $description }
}

function Get-UnverifiedInputDescription {
    # What was given, by path, size and times: one text for the zip, each zip
    # part (a wrapped one's .gz) or the one loose file; for a folder, one text with its files'
    # count and lengths as listed and the folder's own times. The time last
    # accessed is left out: listing the input may have changed it.
    param([hashtable]$Intake)
    $filePaths = @($Intake.ZipPartsGiven)
    if ($Intake.Packing -ceq 'file') { $filePaths = @(ConvertTo-ExtendedLengthPath $Intake.InputPath) }
    foreach ($filePath in $filePaths) {
        $file = New-Object System.IO.FileInfo -ArgumentList $filePath
        "{0}`n{1} bytes`n{2}" -f $filePath, (Format-Count $file.Length), (Format-EntryTime -Entry $file)
    }
    if ($filePaths.Count -eq 0) {
        $folder = New-Object System.IO.DirectoryInfo -ArgumentList (ConvertTo-ExtendedLengthPath $Intake.InputPath)
        $listedBytes = [long]0
        foreach ($listedFile in $Intake.Files) { $listedBytes += $listedFile.Length }
        "{0}`n{1} files listed, {2} bytes in all`nthe folder itself:`n{3}" -f $Intake.InputPath, (Format-Count $Intake.Files.Count),
            (Format-Count $listedBytes), (Format-EntryTime -Entry $folder)
    }
}

function Format-EntryTime {
    # A file's or folder's created and modified times, in UTC.
    param([System.IO.FileSystemInfo]$Entry)
    return ('created {0}, modified {1}' -f (Format-UtcTime $Entry.CreationTimeUtc), (Format-UtcTime $Entry.LastWriteTimeUtc))
}

function New-ZipPartStream {
    # The compiled ZipPartStream over the zip parts given, in order.
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '',
        Justification = 'Makes a stream that reads; changes nothing outside it.')]
    param([string[]]$Paths)
    return (New-Object -TypeName (Get-CompiledHelperType -Name 'ZipPartStream').FullName -ArgumentList (, [string[]]$Paths))
}
