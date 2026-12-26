# SPDX-License-Identifier: 0BSD
# Copyright (C) 2026 by outis
#
# Functions of noctuary, read by noctuary.ps1; not a script to run.

# Stage 3: 3-evaluator/forms

function New-OutputFile {
    # One of the analyser's output files, for $Run.Outputs: its name, its full
    # path, its form, whether it takes the rows a noise rule dropped or the
    # others, its columns, and the rows written, which its writer counts.
    # Forms: 'csv'; 'jsonl', JSON Lines; 'ods', a workbook; 'ods-part', the
    # rows of a workbook's sheet until it is put together (Add-OdsSheet);
    # 'folder', the values folder (Write-ValueFile), its Rows its files.
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '',
        Justification = 'Makes a hashtable in memory; changes nothing outside it.')]
    param([string]$Name, [string]$Path, [ValidateSet('csv', 'jsonl', 'ods', 'ods-part', 'folder')][string]$Form, [bool]$Noise, [string[]]$Columns)
    return @{ Name = $Name; Path = $Path; Form = $Form; Noise = $Noise; Columns = $Columns; Rows = 0 }
}

# Stage 3: 5-csv/one-walk

function Get-AskedForm {
    # The forms the outputs' rows are written in: CSV unless -NoCsv, the
    # workbooks' part files with -Ods, JSON Lines with -JsonLines. JSON Lines
    # last: the overview has more lines in it than in the others
    # (Invoke-OverviewOutput). Pure.
    param([hashtable]$Arguments)
    if (-not $Arguments.ContainsKey('NoCsv')) { 'csv' }
    if ($Arguments.ContainsKey('Ods')) { 'ods-part' }
    if ($Arguments.ContainsKey('JsonLines')) { 'jsonl' }
}

function New-RunOutputFile {
    # The file of an output in that form, in the run folder (New-OutputFile).
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '',
        Justification = 'Makes a hashtable in memory; changes nothing outside it.')]
    param([hashtable]$Run, [string]$HostName, [string]$Output, [string]$Form, [bool]$Noise, [string[]]$Columns)
    $name = Get-OutputFileName -HostName $HostName -Output $Output -Extension $Form
    $file = New-OutputFile -Name $name -Path (Join-Path $Run.Folder $name) -Form $Form -Noise $Noise -Columns $Columns
    if ($Form -ceq 'ods-part') { Add-OdsSheet -File $file -Output $Output -HostName $HostName }
    return $file
}

function Get-RowOutputFile {
    # The files one walk of rows writes, in each form asked for (Get-AskedForm)
    # that the step can write (-Forms); of each the output's file, of the rows
    # not dropped, and its noise file, of the dropped ones. Each is added to
    # $Run.Outputs here, before any is opened, so that a run that stops finds
    # it.
    param([hashtable]$Run, [string]$Output, [string]$NoiseOutput, [string[]]$Columns, [string[]]$NoiseColumns, [string[]]$Forms)
    $files = [System.Collections.Generic.List[object]]::new()
    foreach ($form in (Get-AskedForm -Arguments $Run.Arguments)) {
        if ($Forms -cnotcontains $form) { continue }
        foreach ($noise in $false, $true) {
            if ($noise) { $outputName = $NoiseOutput; $header = $NoiseColumns } else { $outputName = $Output; $header = $Columns }
            $file = New-RunOutputFile -Run $Run -HostName $Run.HostFacts['Name'] -Output $outputName -Form $form -Noise $noise -Columns $header
            $Run.Outputs += $file
            $files.Add($file)
        }
    }
    return ,$files
}

function Write-RowOutput {
    # One walk of the rows, in the order given. -ToParts gives a row's parts,
    # made once, @{ Cells = string[]; Exact = an ordered dictionary of what
    # JSON Lines holds otherwise than the cell, or $null; ValueFiles = string[],
    # where it has long values: Format-DetailsCell's -ValueFileOfLine }; they go to every
    # file of -Files whose Noise is whether the row's DroppedBy is not ''. A
    # noise file's cells have DroppedBy before the last one, Source. CSV is
    # CR LF with a header, JSON Lines and a workbook's part file LF with none;
    # all UTF-8 without BOM. A file already there is never written over. Each file's Rows counts its
    # rows. All files are closed, or all those made are removed: a part of an
    # output would read as a whole one (ADR 0011). -ToParts sees this
    # function's variables: its own must not take the same names.
    param($Rows, $Files, [scriptblock]$ToParts)
    $utf8WithoutBom = New-Object System.Text.UTF8Encoding -ArgumentList $false
    $opened = [System.Collections.Generic.List[object]]::new()
    $whole = $false
    try {
        foreach ($file in $Files) {
            $stream = [System.IO.File]::Open($file['Path'], [System.IO.FileMode]::CreateNew, [System.IO.FileAccess]::Write)
            $writer = New-Object System.IO.StreamWriter -ArgumentList $stream, $utf8WithoutBom
            $opened.Add(@{ File = $file; Writer = $writer })
            if ($file['Form'] -ceq 'csv') {
                $writer.NewLine = "`r`n"
                $writer.WriteLine((Format-CsvLine -Cells $file['Columns']))
            } else {
                $writer.NewLine = "`n"
            }
        }
        foreach ($row in $Rows) {
            $parts = & $ToParts $row
            $noise = $row['DroppedBy'] -cne ''
            $cells = $parts['Cells']
            if ($noise) {
                # The noise rule stands before Source, the last cell (ADR 0011).
                $last = $cells.Length - 1
                $withRule = [string[]]::new($cells.Length + 1)
                [Array]::Copy($cells, $withRule, $last)
                $withRule[$last] = $row['DroppedBy']
                $withRule[$last + 1] = $cells[$last]
                $cells = $withRule
            }
            foreach ($open in $opened) {
                $file = $open['File']
                if ($file['Noise'] -ne $noise) { continue }
                if ($file['Form'] -ceq 'csv') {
                    $open['Writer'].WriteLine((Format-CsvLine -Cells $cells))
                } elseif ($file['Form'] -ceq 'ods-part') {
                    # The helper itself: a function call a row would cost more than the row.
                    $open['Writer'].WriteLine($file['RowText'].Of($cells, $parts['ValueFiles']))
                } else {
                    $object = ConvertTo-CellObject -Columns $file['Columns'] -Cells $cells -Exact $parts['Exact']
                    $open['Writer'].WriteLine((ConvertTo-JsonText -Value $object))
                }
                $file['Rows']++
            }
        }
        # Closing writes what is still held: a failure there is the walk's.
        foreach ($open in $opened) { $open['Writer'].Dispose() }
        $whole = $true
    } finally {
        if (-not $whole) {
            foreach ($open in $opened) {
                # The walk's own failure is the one that stands; a file that
                # stays is Remove-RunOutput's to name.
                try { $open['Writer'].Dispose() } catch { $null = $_ }
                try {
                    [System.IO.File]::Delete($open['File']['Path'])
                    $open['File']['Removed'] = $true
                } catch { $null = $_ }
            }
        }
    }
}

# Stage 2: 5-csv
# The timeline's CSV (ADR 0011): UTF-8 without a byte order mark, CR LF,
# every cell quoted (Format-CsvLine). The writer and the cells' text are the
# noise file's too, and the accounts output's when it comes.

function ConvertTo-CellText {
    # A value as a CSV cell holds it: every control character below U+0020
    # bar tab as its control picture (U+2400 plus its code), a line break's
    # CR and LF among them. -KeepLineBreaks, for Details alone: a CR LF or an
    # LF is a line break, written CR LF, and a lone CR is not. Pure.
    param([string]$Text, [bool]$KeepLineBreaks)
    $pictured = '[\x00-\x08\x0A-\x1F]'
    if ($KeepLineBreaks) {
        $Text = $Text.Replace("`r`n", "`n")
        $pictured = '[\x00-\x08\x0B-\x1F]'
    }
    $Text = [regex]::Replace($Text, $pictured, { param($found) [string][char](0x2400 + [int][char]$found.Value) })
    if ($KeepLineBreaks) { $Text = $Text.Replace("`n", "`r`n") }
    return $Text
}

function Format-DetailsCell {
    # The Details cell from Get-RowDetail's list, in its order: a value of one
    # line as "Label: value"; below them each value of several lines, those
    # under five lines before longer ones, as "Label:" and the value's lines,
    # a blank line between two such values. The line breaks that end a value
    # add no line. A cross-referenced value's label says so already.
    # -ValueFileOfLine, a list, is given for each value of one line, and so by
    # the cell's lines from its first, the file of a long value, else ''. Pure
    # but for that.
    param($Details, [System.Collections.Generic.List[string]]$ValueFileOfLine)
    $oneLine = [System.Collections.Generic.List[string]]::new()
    $short = [System.Collections.Generic.List[string]]::new()
    $long = [System.Collections.Generic.List[string]]::new()
    foreach ($detail in $Details) {
        $label = $detail['Label']
        $value = $detail['Value']
        # The usual value: one line, as it stands.
        $line = $label + ': ' + $value
        if ($line -cnotmatch '[\x00-\x1F]') {
            $oneLine.Add($line)
            if ($null -ne $ValueFileOfLine) { $ValueFileOfLine.Add([string]$detail['File']) }
            continue
        }
        if ($label -cmatch '[\x00-\x1F]') { $label = ConvertTo-CellText -Text $label -KeepLineBreaks $false }
        $value = $value -creplace '(\r?\n)+\z', ''
        if ($value -cmatch '[\x00-\x1F]') { $value = ConvertTo-CellText -Text $value -KeepLineBreaks $true }
        $lineCount = $value.Split("`n").Length
        if ($lineCount -eq 1) {
            $oneLine.Add($label + ': ' + $value)
            if ($null -ne $ValueFileOfLine) { $ValueFileOfLine.Add([string]$detail['File']) }
        } elseif ($lineCount -lt 5) { $short.Add($label + ":`r`n" + $value) }
        else { $long.Add($label + ":`r`n" + $value) }
    }
    $short.AddRange($long)
    if ($short.Count -gt 0) { $oneLine.Add($short -join "`r`n`r`n") }
    return $oneLine -join "`r`n"
}

function Get-RowCount {
    # The rows, counted once, for the verdict and the overview: every count
    # but Dropped is of the rows not dropped, bar MarginRecords, which counts
    # the records of -Records kept on the date window's margin, in a row or
    # not. ByCaveat: the rows that carry each caveat, its text taken without
    # what stands in brackets. UnknownZoneByFile: under the file its first
    # record was read from, by its path on the host where it has one. Accounts: of the rows attributed by active window. The
    # dictionaries are in the order first met. Pure.
    param($Rows, $Records)
    $byCaveat = [System.Collections.Specialized.OrderedDictionary]::new([System.StringComparer]::Ordinal)
    $byFile = [System.Collections.Specialized.OrderedDictionary]::new([System.StringComparer]::Ordinal)
    $byCriticality = [System.Collections.Specialized.OrderedDictionary]::new([System.StringComparer]::Ordinal)
    $accounts = [System.Collections.Generic.List[int]]::new()
    $counted = 0; $dropped = 0; $marginRecords = 0; $marginRows = 0; $withMatch = 0; $noPlace = 0
    foreach ($record in $Records) { if ($record['Placement'] -ceq 'KeptOnMargin') { $marginRecords++ } }
    foreach ($row in $Rows) {
        if ($row['DroppedBy'] -cne '') { $dropped++; continue }
        $counted++
        if ($row['Caveats'].Count -gt 0) {
            $texts = [System.Collections.Generic.HashSet[string]]::new()
            foreach ($caveat in $row['Caveats']) {
                # Brackets within brackets go from the inside out.
                do { $before = $caveat; $caveat = $before -creplace ' \([^()]*\)', '' } while ($caveat -cne $before)
                if ($texts.Add($caveat)) { $byCaveat[$caveat] = 1 + $byCaveat[$caveat] }
            }
        }
        if ($null -ne $row['Time'] -and -not $row['TimeKnownUtc']) {
            $file = $row['Records'][0]['File']
            $path = $file['HostPath']
            if ($null -eq $path) { $path = $file['InputPath'] }
            $byFile[$path] = 1 + $byFile[$path]
        }
        if ($row['Placement'] -ceq 'KeptOnMargin') { $marginRows++ }
        if ($row['Matches'].Count -gt 0) { $withMatch++ }
        $criticality = $row['Criticality']
        $byCriticality[$criticality] = 1 + $byCriticality[$criticality]
        if ($row['OrderTicks'] -eq -1) { $noPlace++ }
        if ($row['AttributionBasis'] -ceq 'active window') { $accounts.Add($row['Accounts'].Count) }
    }
    $median = [double]0
    $largest = 0
    if ($accounts.Count -gt 0) {
        $accounts.Sort()
        # The middle one, or the mean of the two in the middle.
        $middle = ($accounts.Count - 1) / 2
        $median = [double]($accounts[[int][Math]::Floor($middle)] + $accounts[[int][Math]::Ceiling($middle)]) / 2
        $largest = $accounts[$accounts.Count - 1]
    }
    return @{
        Rows = $counted; Dropped = $dropped; ByCaveat = $byCaveat; UnknownZoneByFile = $byFile
        MarginRecords = $marginRecords; MarginRows = $marginRows; WithMatch = $withMatch
        ByCriticality = $byCriticality; NoPlace = $noPlace; Accounts = @{ Median = $median; Largest = $largest }
    }
}

function ConvertTo-HostLocalText {
    # A time in the examined host's zone as the outputs write it, or 'not
    # determined (<why>)'. Pure, bar the year's changes Test-DaylightTime keeps
    # in the zone.
    param([DateTime]$Time, [bool]$KnownUtc, $HostFacts)
    if (-not $KnownUtc) { return 'not determined (the time is not known to be UTC)' }
    if ($null -eq $HostFacts['Zone']) { return 'not determined (' + $HostFacts['ZoneReason'] + ')' }
    $local = ConvertTo-HostLocalTime -Utc $Time -Zone $HostFacts['Zone']
    if ($null -eq $local) { return 'not determined (no rule of the host''s zone was read for this time)' }
    return $local.ToString("yyyy-MM-dd'T'HH:mm:ss.fffffffzzz", [System.Globalization.CultureInfo]::InvariantCulture)
}

function Get-TimelineCell {
    # A row's cells, in $TimelineColumns' order (ADR 0011), each as the CSV
    # holds it: one line a cell bar Details. -Details: Get-RowDetail's list.
    # Pure, bar the year's changes Test-DaylightTime keeps in the host's zone.
    param($Row, [string]$Descriptor, $Details, [string]$Source, $HostFacts)
    if ($null -eq $Row['Time']) {
        $time = 'not determined (' + $Row['TimeNote'] + ')'
        $hostLocal = $time
    } else {
        $time = ConvertTo-TimeText -Time $Row['Time'] -KnownUtc $Row['TimeKnownUtc']
        $hostLocal = ConvertTo-HostLocalText -Time $Row['Time'] -KnownUtc $Row['TimeKnownUtc'] -HostFacts $HostFacts
    }

    # An examined host with no name: not determined, or ? as a side of a
    # crossing, its caveat already on the row.
    $name = $HostFacts['Name']
    if ($Row['ExaminedSide'] -ceq '') {
        if ($null -eq $name) { $name = 'not determined (' + $HostFacts['NameReason'] + ')' }
        $hosts = $name
    } else {
        if ($null -eq $name) { $name = '?' }
        if ($Row['ExaminedSide'] -ceq 'source') { $hosts = $name + ' > ' + $Row['OtherSide'] }
        else { $hosts = $Row['OtherSide'] + ' > ' + $name }
    }

    $attribution = $Row['AttributionBasis']
    if ($attribution -ceq 'active window') { $attribution += ' (' + ($Row['ActiveWindows'] -join '; ') + ')' }
    elseif ($attribution -ceq 'not determined') { $attribution += ' (' + $Row['AttributionNote'] + ')' }

    $indicators = [System.Collections.Generic.List[string]]::new() # a title once: two indicators can have one
    foreach ($found in $Row['Matches']) { if (-not $indicators.Contains($found['Name'])) { $indicators.Add($found['Name']) } }
    $cells = [string[]]@(
        $time, $hostLocal, $Row['Criticality'], $hosts, ($Row['Accounts'] -join '; '), $attribution
        ($Row['Tactics'] -join '; '), $Descriptor, '', ($Row['Techniques'] -join '; '), ($indicators -join '; ')
        ($Row['Caveats'] -join '; '), $Row['TimeLabel'], $Source
    )
    if (($cells -join '') -cmatch '[\x00-\x1F]') {
        for ($i = 0; $i -lt $cells.Length; $i++) { $cells[$i] = ConvertTo-CellText -Text $cells[$i] -KeepLineBreaks $false }
    }
    # Details last, its line breaks its own.
    $cells[8] = Format-DetailsCell -Details $Details
    return ,$cells
}

function Get-OutputFileName {
    # <host>_<output>.<extension>, every character of the host's name other
    # than a letter or a decimal digit, of any script, and - written _; with
    # no host's name, <output>.<extension> (ADR 0011). -Extension has no dot.
    # Pure.
    param([string]$HostName, [string]$Output, [string]$Extension)
    $name = $Output + '.' + $Extension
    if ($HostName -eq '') { return $name }
    $part = [System.Text.StringBuilder]::new()
    for ($i = 0; $i -lt $HostName.Length; $i++) {
        # A letter outside the basic plane is two chars.
        $width = 1
        if ([char]::IsSurrogatePair($HostName, $i)) { $width = 2 }
        $kept = $HostName[$i] -eq '-' -or [char]::IsLetter($HostName, $i) -or [char]::IsDigit($HostName, $i)
        if ($kept) { $null = $part.Append($HostName, $i, $width) } else { $null = $part.Append('_') }
        $i += $width - 1
    }
    return $part.ToString() + '_' + $name
}

function Invoke-RowCount {
    # The step 'counting the rows'.
    param([hashtable]$Run)
    $Run.RowCounts = Get-RowCount -Rows $Run.Rows -Records $Run.Records
}

function Invoke-TimelineOutput {
    # The step 'writing the timeline and the noise file': every row, sorted
    # once, to <host>_timeline or, where a noise rule dropped it, to
    # <host>_noise, in the run folder, in each form asked for, every file named
    # with its rows in the run log. A long value goes to a file of its own as
    # its row is written, so that the file is named for the value's first row;
    # rows of one time are sorted by the whole value. The outputs are not
    # hashed (ADR 0009).
    param([hashtable]$Run)
    $files = Get-RowOutputFile -Run $Run -Output 'timeline' -NoiseOutput 'noise' -Columns $TimelineColumns -NoiseColumns $NoiseColumns -Forms 'csv', 'ods-part', 'jsonl'
    if ($files.Count -eq 0) { return }
    $withExact = $Run.Arguments.ContainsKey('JsonLines')
    $withOds = $Run.Arguments.ContainsKey('Ods')
    $piecesByAction = Group-TableRow -Rows (Join-OwnTableRow -Held $DescriptorPieces -Own $OwnDescriptorPieces -Order 'Piece') -Field 'Action'
    $kindsByName = Group-TableRow -Rows $ActionKinds -Field 'Name'
    $ownDetails = @($OwnDetailFields; Get-OwnDetailRow -Order $OwnDetailOrder -Held $DetailFields)
    $detailFieldsByAction = Group-TableRow -Rows (Join-OwnTableRow -Held $DetailFields -Own $ownDetails -Order 'Rank') -Field 'Action'
    $timeFieldsByKind = Group-TableRow -Rows $TimeFields -Field 'RecordKind'
    $attributionByAction = Group-TableRow -Rows $AttributionFields -Field 'Action'
    $broaderByNarrower = Group-TableRow -Rows $BroaderActions -Field 'Narrower'
    $rolesByKind = Group-TableRow -Rows $FieldRoles -Field 'RecordKind'
    $specialByKind = Group-TableRow -Rows $SpecialValues -Field 'RecordKind'
    $fileNames = Get-FileNameCount -Files $Run.FilesToRead
    $sidTables = @{ NameOfSid = $Run.NameOfSid; LoneSidFields = (Get-LoneSidField -FieldRoles $FieldRoles -OtherRecordKinds $OtherRecordKinds) }
    $null = $sidTables.LoneSidFields.Add($SrumUse['RecordKind'] + "`n" + $SrumUse['SidField'])

    # Run by Sort-TimelineRow and Write-RowOutput, which see these
    # variables: theirs must not take the same names.
    $detailTables = @{
        DetailFields = $detailFieldsByAction; Pieces = $piecesByAction; AttributionFields = $attributionByAction; BroaderActions = $broaderByNarrower
        FieldRoles = $rolesByKind; SpecialValues = $specialByKind; TimeFields = $timeFieldsByKind
        KindTests = (Group-TableRow -Rows (Get-HostKindTest -Tests $RecordKindTests -WindowsFolder $Run.HostFacts['SystemRoot']) -Field 'RecordKind'); FieldLabels = (Get-FieldLabelTable -Rows $FieldLabels)
        ValueMeanings = (Get-ValueMeaningTable -Rows $ValueMeanings); ActionKinds = $kindsByName; OpenValueLabels = $OpenValueLabels
        MessageReferences = (Get-MessageReferenceTable -Rows $MessageReferences); LogonTypeOfLogoff = (Get-LogonTypeOfLogoff -Sessions $Run.LogonSessions)
    }
    $detailTables += $sidTables
    # The two texts a row was sorted by, kept until it is written, so that
    # they are made once: a hashtable is its own key, by reference.
    $tieTextOf = [System.Collections.Generic.Dictionary[object, string[]]]::new()
    $tieDetailsOf = [System.Collections.Generic.Dictionary[object, object]]::new() # and the Details list, for JSON Lines or a long value
    $tieText = {
        param($row)
        $details = Get-WrittenDetail -Row $row -Tables $detailTables -HostFacts $Run.HostFacts
        $texts = [string[]]@((Get-RowSource -Row $row -FileNames $fileNames), (Format-DetailsCell -Details $details))
        $tieTextOf[$row] = $texts
        if ($withExact -or (Test-LongValue -Details $details)) { $tieDetailsOf[$row] = $details }
        return ,$texts
    }
    $toParts = {
        param($row)
        $descriptor = Get-RowDescriptor -Row (Get-ShownRow -Row $row) -Pieces $piecesByAction -ActionKinds $kindsByName @sidTables
        $details = $null
        $detailsCell = $null
        $valueFiles = $null
        if ($tieTextOf.ContainsKey($row)) {
            $source = $tieTextOf[$row][0]
            $detailsCell = $tieTextOf[$row][1]
            $null = $tieTextOf.Remove($row)
            if ($tieDetailsOf.TryGetValue($row, [ref]$details)) { $null = $tieDetailsOf.Remove($row) }
        } else {
            $source = Get-RowSource -Row $row -FileNames $fileNames
            $details = Get-WrittenDetail -Row $row -Tables $detailTables -HostFacts $Run.HostFacts
        }
        if ($null -ne $details -and (Test-LongValue -Details $details)) {
            Move-LongValue -Run $Run -Row $row -Details $details
            $valueFileOfLine = [System.Collections.Generic.List[string]]::new()
            $detailsCell = Format-DetailsCell -Details $details -ValueFileOfLine $valueFileOfLine # the one before held the whole value
            $valueFiles = $valueFileOfLine.ToArray()
        }
        if ($null -eq $detailsCell) {
            $cells = Get-TimelineCell -Row $row -Descriptor $descriptor -Details $details -Source $source -HostFacts $Run.HostFacts
        } else {
            $cells = Get-TimelineCell -Row $row -Descriptor $descriptor -Details $NoObjects -Source $source -HostFacts $Run.HostFacts
            $cells[8] = $detailsCell
        }
        # A tab is four characters there: a shorter cell cannot pass the limit.
        if ($withOds -and 4 * $cells[8].Length -gt $OdsShownCharacters -and (Get-OdsTextLength -Text $cells[8]) -gt $OdsShownCharacters) {
            $Run.DetailsCalcCuts += $cells[0] + '  ' + $source
        }
        $exact = $null
        if ($withExact) {
            # A call saved on nearly every row: one entry is the cell itself.
            $entries = [string[]]@($source)
            if ($source.Contains('; ')) { $entries = Get-RowSourceEntry -Row $row -Source $source -FileNames $fileNames }
            $exact = Get-RowExact -Row $row -Descriptor $descriptor -Details $details -HostFacts $Run.HostFacts -Source $entries
        }
        return @{ Cells = $cells; Exact = $exact; ValueFiles = $valueFiles }
    }

    $sorted = Sort-TimelineRow -Rows $Run.Rows -TieText $tieText
    Write-RowOutput -Rows $sorted -Files $files -ToParts $toParts
    foreach ($kind in @{ Label = 'Timeline'; Noise = $false }, @{ Label = 'Noise file'; Noise = $true }) {
        $lines = @()
        $rows = 0
        foreach ($file in $files) { if ($file['Noise'] -eq $kind.Noise) { $lines += $file['Name']; $rows = $file['Rows'] } }
        $lines += 'rows: ' + (Format-Count $rows)
        Add-RunLogField -Run $Run -Label $kind.Label -Value ($lines -join "`n")
    }
    if ($Run.DetailsCalcCuts.Count -gt 0) {
        $lines = @('rows whose Details passes {0} characters, by time and source;' -f (Format-Count $OdsShownCharacters)) +
            'Calc shows the start of such a cell, which holds it whole:' + $Run.DetailsCalcCuts
        Add-RunLogField -Run $Run -Label 'Long Details' -Value ($lines -join "`n")
    }
}
