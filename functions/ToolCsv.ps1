# SPDX-License-Identifier: 0BSD
# Copyright (C) 2026 by outis
#
# Functions of noctuary, read by noctuary.ps1; not a script to run.

# Change t-csv: a CSV a tool wrote, read against the headers tested
# ($ToolCsvForms). What is not of a form tested is a problem, never a row. A
# problem names a line or a column, never a value: a value is evidence.

function Read-ToolCsvFolder {
    # What one run of a tool wrote as CSV into -Folder: a hashtable, each table
    # of -Forms (rows of $ToolCsvForms) with a file there to Read-ToolCsv's
    # result, with the file's Path. A file is known by its name after the 14
    # digits of the tool's time stamp; any other is left alone. One with none
    # of the headers stands under the first table its name matches. Two files
    # of one table are a problem and no rows, since which of them holds the
    # run's is not known; Path and Form are then the first one's.
    param([string]$Folder, [object[]]$Forms)
    $names = [string[]]@([System.IO.Directory]::GetFiles((ConvertTo-ExtendedLengthPath $Folder)) | ForEach-Object { [System.IO.Path]::GetFileName($_) })
    [Array]::Sort($names, [System.StringComparer]::Ordinal)
    $anyCase = [System.Text.RegularExpressions.RegexOptions]'IgnoreCase, CultureInvariant'
    $readOfTable = @{}   # a table to what was read of each of its files, in the names' order
    foreach ($name in $names) {
        if ($name -cnotmatch '^[0-9]{14}_') { continue }
        $nameAfterStamp = $name.Substring(15)
        $formsOfName = @($Forms | Where-Object { [regex]::IsMatch($nameAfterStamp, $_['NamePattern'], $anyCase) })
        if ($formsOfName.Count -eq 0) { continue }
        $path = [System.IO.Path]::Combine($Folder, $name)
        $read = Read-ToolCsv -Path $path -Forms $formsOfName
        $read['Path'] = $path
        if ($null -ne $read.Form) { $table = $read.Form['Table'] } else { $table = $formsOfName[0]['Table'] }
        if (-not $readOfTable.ContainsKey($table)) { $readOfTable[$table] = @() }
        $readOfTable[$table] += $read
    }
    $tables = @{}
    foreach ($table in $readOfTable.Keys) {
        $first = $readOfTable[$table][0]
        if ($readOfTable[$table].Count -gt 1) {
            $first.Rows = @()
            $first.Problems = @('two files of it: {0} and {1}' -f [System.IO.Path]::GetFileName($first.Path), [System.IO.Path]::GetFileName($readOfTable[$table][1].Path))
        }
        $tables[$table] = $first
    }
    return $tables
}

function Read-ToolCsv {
    # One CSV file, read as UTF-8 with a byte-order mark or none, against
    # -Forms (rows of $ToolCsvForms):
    #   Rows     - a row a record of the form: @{ Line; Values }, the physical
    #              line it begins on (the header's is 1) and the form's Keep
    #              columns to their texts as written, an empty field as ''
    #   Problems - what is not of the form, in the order met
    #   Form     - the one of -Forms whose Header the file has, letter case
    #              included; $null for none, and then no row is read
    # A record with another number of fields, or with a time of another form,
    # is left out and the rest read. A last record with no line end is left
    # out: the file may be cut there.
    param([string]$Path, [object[]]$Forms)
    $rows = New-Object 'System.Collections.Generic.List[object]'
    $problems = New-Object 'System.Collections.Generic.List[string]'
    $form = $null
    # $false: a file is never taken for UTF-16 or UTF-32 by its first bytes.
    $reader = New-Object System.IO.StreamReader -ArgumentList (ConvertTo-ExtendedLengthPath $Path), ([System.Text.Encoding]::UTF8), $false
    try {
        $header = Read-CsvRecord -Reader $reader -Line 1
        if ($null -eq $header) {
            $problems.Add('it is empty')
        } elseif ($null -ne $header.Problem) {
            $problems.Add($header.Problem)
        } else {
            foreach ($candidate in $Forms) {
                if ([System.Linq.Enumerable]::SequenceEqual([string[]]$header.Fields, [string[]]$candidate['Header'])) { $form = $candidate; break }
            }
            if ($null -eq $form) { $problems.Add('its header is not the one tested') }
            elseif (-not $header.Ended) { $problems.Add('its last line has no line end') }
        }

        if ($problems.Count -eq 0) {
            $columns = $form['Keep']
            $places = @(foreach ($column in $columns) { [Array]::IndexOf($form['Header'], $column) })
            if ($places -contains -1) { throw ('$ToolCsvForms: a column of Keep is not in the Header of {0} {1}' -f $form['Tool'], $form['Table']) }
            $timeColumns = @($columns | Where-Object { $form['Times'].ContainsKey($_) })
            $record = Read-CsvRecord -Reader $reader -Line $header.NextLine
            while ($null -ne $record) {
                if ($null -ne $record.Problem) { $problems.Add($record.Problem); break }
                if (-not $record.Ended) { $problems.Add('its last line has no line end'); break }
                $problem = $null
                if ($record.Fields.Count -ne $form['Header'].Count) {
                    $problem = '{0} fields, not {1}' -f (Format-Count $record.Fields.Count), (Format-Count $form['Header'].Count)
                } else {
                    $values = @{}
                    for ($i = 0; $i -lt $columns.Count; $i++) { $values[$columns[$i]] = $record.Fields[$places[$i]] }
                    foreach ($column in $timeColumns) {
                        $time = Get-ToolTime -Text $values[$column] -Form $form['Times'][$column] -NoTime $form['NoTime']
                        if ($null -ne $time.Problem) { $problem = 'its {0} is {1}' -f $column, $time.Problem; break }
                    }
                }
                if ($null -eq $problem) { $rows.Add(@{ Line = $record.Line; Values = $values }) }
                else { $problems.Add(('line {0}: {1}' -f (Format-Count $record.Line), $problem)) }
                $record = Read-CsvRecord -Reader $reader -Line $record.NextLine
            }
        }
    } finally {
        $reader.Dispose()
    }
    return @{ Rows = $rows.ToArray(); Problems = $problems.ToArray(); Form = $form }
}

function Read-CsvRecord {
    # The next record of a CSV text, -Line the physical line it begins on;
    # $null at the end of the text.
    #   Fields   - its fields, the quotes round one taken off and a doubled
    #              quote inside them made one; $null with a Problem
    #   Line     - as given
    #   NextLine - the line the next record begins on
    #   Ended    - whether a line end closed it, not the end of the text
    #   Problem  - '<line>: <why>', where the text is no CSV from here on
    # A line ends at each line feed, inside quotes too; a carriage return just
    # before it belongs to the line end, any other is text. Read character by
    # character: the .NET readers' ReadLine ends a line at a lone carriage
    # return too, and does not say whether a line end was there.
    param([System.IO.TextReader]$Reader, [long]$Line)
    $endOfText = -1; $lineFeed = 10; $carriageReturn = 13; $quote = 34; $comma = 44
    $character = $Reader.Read()
    if ($character -eq $endOfText) { return $null }
    $fields = New-Object 'System.Collections.Generic.List[string]'
    $field = New-Object System.Text.StringBuilder
    $nextLine = $Line
    $why = $null
    while ($true) {
        # A field begins at $character, and is over at a comma, a line feed or
        # the end of the text.
        if ($character -eq $quote) {
            while ($true) {
                $character = $Reader.Read()
                if ($character -eq $endOfText) { $why = 'it ends inside a quoted field'; break }
                if ($character -eq $quote) {
                    if ($Reader.Peek() -ne $quote) { break }
                    $character = $Reader.Read()
                }
                if ($character -eq $lineFeed) { $nextLine++ }
                $null = $field.Append([char]$character)
            }
            if ($null -ne $why) { break }
            $character = $Reader.Read()
            if ($character -eq $carriageReturn -and $Reader.Peek() -eq $lineFeed) { $character = $Reader.Read() }
            if ($character -ne $comma -and $character -ne $lineFeed -and $character -ne $endOfText) { $why = 'text after a closing quote'; break }
        } else {
            while ($true) {
                # A character above the comma is text; all that is not is no
                # higher than it. One comparison, not four, for most.
                if ($character -le $comma) {
                    if ($character -eq $comma -or $character -eq $lineFeed -or $character -eq $endOfText) { break }
                    if ($character -eq $quote) { $why = 'a quote inside a field without quotes'; break }
                    if ($character -eq $carriageReturn -and $Reader.Peek() -eq $lineFeed) { $character = $Reader.Read(); break }
                }
                $null = $field.Append([char]$character)
                $character = $Reader.Read()
            }
            if ($null -ne $why) { break }
        }
        $fields.Add($field.ToString())
        $null = $field.Clear()
        if ($character -ne $comma) { break }
        $character = $Reader.Read()
    }
    if ($null -ne $why) {
        return @{ Fields = $null; Line = $Line; NextLine = $null; Ended = $false; Problem = 'line {0}: {1}' -f (Format-Count $Line), $why }
    }
    $ended = $character -eq $lineFeed
    if ($ended) { $nextLine++ }
    return @{ Fields = $fields.ToArray(); Line = $Line; NextLine = $nextLine; Ended = $ended; Problem = $null }
}
