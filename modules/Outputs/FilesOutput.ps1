# SPDX-License-Identifier: 0BSD
# Copyright (C) 2026 by outis
#
# Functions of noctuary, read by noctuary.ps1; not a script to run.

# The columns of the files output (ADR 0011).
$FilesColumns = @('File or address', 'Criticality', 'Indicator match', 'Host', 'Account', 'Listed by', 'Latest time (UTC)', 'Caveats', 'Source')

# The web page that a browser's entry in its custom Jump List opens, by the
# entry's arguments, never by the heading, which is in the user's language. The
# first row that fits.
#   Form   - the arguments; <address> the page, <profile> the browser's profile
#            where they name it
#   Closed - the entry is of a closed tab: the page was open in that profile, and
#            the tab or its window was closed before the list's file was last
#            modified (the knowledge base's, inferred from Chromium's code; not
#            read in Edge's own), which is its latest time
#   Caveat - what the entry does not show, '' where it shows an act
$BrowserEntryForms = @(
    @{ Closed = $true; Caveat = ''; Form = '\A(?:--profile-directory="(?<profile>[^"]+)" )?--win-jumplist-action=recently-closed (?<address>.+)\z' }
    @{ Closed = $false; Caveat = 'no visit shown: the browser lists the pages it ranks highest, and some of its own'
        Form = '\A(?:--profile-directory="(?<profile>[^"]+)" )?--win-jumplist-action=most-visited (?<address>.+)\z' }
    # Of the Edge before the one on Chromium.
    @{ Closed = $false; Caveat = 'no visit shown: whether the user''s visits or Edge itself put it there is not known'; Form = '\A-topSite (?<address>.+)\z' }
)

# The programs whose entries do not name them, by their list's ID: Internet
# Explorer's, seen in one user's profile alone (the knowledge base's).
$ProgramOfListId = @{ '28c8b86deab549a1' = 'Internet Explorer' }

function ConvertTo-FileLine {
    # What an entry of a custom Jump List gives the files output, in the form of
    # $Run.FileLines and with its Caveat; $null where what is read of it names no
    # file, folder or address, as a command a program always lists. A program's
    # own task is not for this. -Item: one of $Run.OpenedItems. Pure.
    param([hashtable]$Item)
    $values = $Item['Record']['Values']
    $arguments = [string]$values['Arguments']
    $line = @{ Text = ''; Kind = 'address'; User = $Item['User']; ListedBy = ''; Said = ''; Latest = $null; Record = $Item['Record']; Caveat = '' }
    $program = [string]$ProgramOfListId[[string]$values['AppId']]
    foreach ($row in $BrowserEntryForms) {
        if ($arguments -cnotmatch $row['Form']) { continue }
        $line['Text'] = $Matches['address']
        $line['Caveat'] = $row['Caveat']
        # The entry's own path is the browser, an app's the part of its ID before the publisher's.
        $program = Get-ProgramFileName -Text ([string]$values['LocalPath'])
        if ($program.Length -eq 0) { $program = ([string]$values['TargetIDAbsolutePath'] -split '_')[0] }
        if ($Matches.ContainsKey('profile')) { $program += ', ' + $Matches['profile'] }
        if ($row['Closed']) {
            if ($null -ne $Item['Record']['File']['HostTimes']) { $line['Latest'] = $Item['Record']['File']['HostTimes']['Modified'] }
            $line['Said'] = 'was open in this browser profile and was closed by the latest time'
            if ($null -eq $line['Latest']) { $line['Said'] = 'was open in this browser profile and was closed, by when is not known' }
        }
        break
    }
    if ($line['Text'].Length -eq 0) {
        if ($arguments.Length -gt 0 -or $Item['Class'] -cnotin 'file', 'folder', 'address') { return $null }
        $line['Text'] = $Item['Path']
        $line['Kind'] = $Item['Class']
        $line['Caveat'] = 'no act of the user shown: the program can have listed it of itself'
    }
    if ($program.Length -gt 0) { $program = ' of ' + $program }
    $line['ListedBy'] = 'custom Jump List{0} ({1}), under "{2}"' -f $program, $values['AppId'], $values['CategoryName']
    return $line
}

function Add-CustomEntry {
    # Hands what the custom Jump Lists' entries name to the files output
    # ($Run.FileLines), and counts the others as in no row. A program's own tasks
    # are told by their category's type, 2, not by a name (the knowledge base's).
    param([hashtable]$Run)
    foreach ($item in $Run.OpenedItems) {
        if ($item['Kind'] -cne 'custom list entry') { continue }
        if ($item['Record']['Values']['CategoryType'] -eq 2) { Add-OpenedCount -Run $Run -Reason 'a program''s own task in its Jump List' -Records $item['Record']; continue }
        $line = ConvertTo-FileLine -Item $item
        if ($null -eq $line) { Add-OpenedCount -Run $Run -Reason 'a custom Jump List''s entry with no file, folder or address in what is read of it' -Records $item['Record']; continue }
        $Run.FileLines.Add($line)
    }
}

function Set-NamedByRow {
    # Sets NamedByRow on each line (-Lines: $Run.UntimedFiles) whose whole path or
    # address is a value of a record of -Rows, one that another act's row took in
    # among them. A record out of another user's profile names no line, since what
    # the line's own user did is in no row then; nor does a name with no folder,
    # which can be another file's. A path goes by any letter case, an address by
    # its own.
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '',
        Justification = 'Changes hashtables in memory; changes nothing outside them.')]
    param($Lines, $Rows)
    $linesOf = [System.Collections.Generic.Dictionary[string, System.Collections.Generic.List[object]]]::new([StringComparer]::OrdinalIgnoreCase)
    foreach ($line in $Lines) {
        $text = $line['Items'][0]['Text']
        if ($line['Items'][0]['Kind'] -cne 'address' -and $text -notmatch '\A(?:[A-Za-z]:|\\)\\') { continue }
        if (-not $linesOf.ContainsKey($text)) { $linesOf[$text] = [System.Collections.Generic.List[object]]::new() }
        $linesOf[$text].Add($line)
    }
    if ($linesOf.Count -eq 0) { return }
    foreach ($row in $Rows) {
        $records = $row['Records']
        if ($row['CrossReferences'].Count -gt 0) { $records = @($records; foreach ($reference in $row['CrossReferences']) { if ($reference['TakenIn']) { $reference['Record'] } }) }
        foreach ($record in $records) {
            foreach ($pair in $record['Fields'].GetEnumerator()) {
                foreach ($value in $pair.Value) {
                    if ($value -isnot [string] -or -not $linesOf.ContainsKey($value)) { continue }
                    foreach ($line in $linesOf[$value]) {
                        $item = $line['Items'][0]
                        if ($item['Kind'] -ceq 'address' -and -not [string]::Equals($item['Text'], $value, [StringComparison]::Ordinal)) { continue }
                        if ([string]$record['File']['HostPath'] -match '\\Users\\(?<name>[^\\]+)\\' -and
                            -not [string]::Equals($Matches['name'], $item['User']['Folder'], [StringComparison]::OrdinalIgnoreCase)) { continue }
                        $line['NamedByRow'] = $true
                    }
                }
            }
        }
    }
}

function Invoke-UntimedFile {
    # The step 'finding the files no row names', after every row is made and
    # before the date window is applied to them: makes the lines of the files
    # output, $Run.UntimedFiles, from $Run.FileLines, one for one item of one
    # user, each @{ Items; NamedByRow; Matches; Note; DroppedBy }. One that a row
    # names (Set-NamedByRow) is not written out, and a row of any time names it.
    param([hashtable]$Run)
    $Run.UntimedFiles = [System.Collections.Generic.List[object]]::new()
    Add-CustomEntry -Run $Run
    $lineOf = [System.Collections.Generic.Dictionary[string, object]]::new([StringComparer]::Ordinal)
    foreach ($item in $Run.FileLines) {
        $text = $item['Text']
        if ($item['Kind'] -cne 'address') { $text = $text.ToUpperInvariant() }
        $key = $item['Kind'] + "`n" + $item['User']['Folder'].ToUpperInvariant() + "`n" + $text
        if (-not $lineOf.ContainsKey($key)) {
            $lineOf[$key] = @{ Items = [System.Collections.Generic.List[object]]::new(); NamedByRow = $false; Matches = $NoObjects; Note = ''; DroppedBy = '' }
            $Run.UntimedFiles.Add($lineOf[$key])
        }
        $lineOf[$key]['Items'].Add($item)
    }
    Set-NamedByRow -Lines $Run.UntimedFiles -Rows $Run.Rows
    # One reason for both: a match can still make a line of an item that a row names.
    Add-OpenedCount -Run $Run -Reason 'with no time of its own, for the files output: a line there, unless a row names the item' -Records @(foreach ($item in $Run.FileLines) { $item['Record'] })
}

function Get-FilePart {
    # One line of the files output as Write-RowOutput takes it: @{ Cells; Exact },
    # a cell each of $FilesColumns; in JSON Lines a cell of several values is an
    # array, and Records says where each record stands in the tool output, a line
    # that holds several once. -NameOfSid: $Run.NameOfSid; -RowSources:
    # src\RowSources.cs's. Pure.
    param([hashtable]$Line, [string]$HostName, $NameOfSid, $RowSources)
    $items = $Line['Items']
    $user = $items[0]['User']
    $account = $user['Folder']
    if ([string]::Equals($account, $items[0]['Record']['File']['InputPath'], [StringComparison]::Ordinal)) { $account = 'not determined (a loose file shows no user)' }
    if ($null -ne $NameOfSid -and $user['Sid'].Length -gt 0) {
        # The last name it had: a line has no time.
        $name = $NameOfSid.Find($user['Sid'], -1)
        if ($null -ne $name) { $account = $name }
    }
    $latest = $null
    $listedBy = [System.Collections.Generic.List[string]]::new()
    $caveats = [System.Collections.Generic.List[string]]::new()
    if ($items[0]['Kind'] -cne 'address' -and -not $items[0]['Text'].Contains('\')) { $caveats.Add('a name alone: the folder is not recorded') }
    foreach ($item in $items) {
        if ($null -ne $item['Latest'] -and ($null -eq $latest -or $item['Latest'] -gt $latest)) { $latest = $item['Latest'] }
        $by = $item['ListedBy']
        if ($item['Said'].Length -gt 0) { $by += ': ' + $item['Said'] }
        if (-not $listedBy.Contains($by)) { $listedBy.Add($by) }
    }
    # What one record does not show is no caveat where another of the item does.
    if (@($items | Where-Object { -not $_['Caveat'] }).Count -eq 0) {
        foreach ($item in $items) { if (-not $caveats.Contains($item['Caveat'])) { $caveats.Add($item['Caveat']) } }
    }
    if ($Line['Note'] -cne '') { $caveats.Add($Line['Note']) }
    $time = ''
    if ($null -ne $latest) { $time = ConvertTo-TimeText -Time $latest -KnownUtc $true }
    $level = '6 not stated'
    if ($Line['Matches'].Count -gt 0) { $level = $Line['Matches'][0]['Criticality'] }
    $records = @(foreach ($item in $items) {
            $record = $item['Record']
            # Of a registry value its key, by the name of the table it was asked for.
            $sourceKey = ''
            if ($record['Tool'] -ceq 'RECmd') { $sourceKey = $record['Values']['Category'] }
            New-KeptRecord -Id -1 -Kinds $NoStrings -File $record['File'] -SourceKey $sourceKey -OutputFile $record['OutputFile'] -Line $record['Line']
        })
    $matched = [string[]]@(foreach ($one in $Line['Matches']) { $one['Name'] })
    $sources = $RowSources.EntriesOf((New-Row -Actions $NoStrings -Records $records -Traces $NoObjects))
    $given = @($items[0]['Text'], $level, $matched, [string[]]@($HostName), [string[]]@($account), $listedBy.ToArray(), $time, $caveats.ToArray(), $sources)
    $cells = [string[]]::new($given.Count)
    $exact = [System.Collections.Specialized.OrderedDictionary]::new([System.StringComparer]::Ordinal)
    for ($i = 0; $i -lt $cells.Length; $i++) {
        $exact[$FilesColumns[$i]] = $given[$i]
        $cells[$i] = ConvertTo-CellText -Text ($given[$i] -join '; ') -KeepLineBreaks $false
    }
    $places = [System.Collections.Generic.HashSet[string]]::new()
    $exact['Records'] = [object[]]@(foreach ($record in $records) { if ($places.Add($record['OutputFile'] + "`n" + $record['Line'])) { Get-RecordLocator -Record $record -CrossReferenced $false } })
    return @{ Cells = $cells; Exact = $exact }
}

function Invoke-FilesOutput {
    # The step 'writing the files output': the files, folders and addresses that
    # a record names with no time of its own and no row names, those with a match
    # first, then by path, to <host>_files in the run folder, in each form asked
    # for. Records that do not add up fail Processing.
    param([hashtable]$Run)
    $files = @(foreach ($form in (Get-AskedForm -Arguments $Run.Arguments)) {
            New-RunOutputFile -Run $Run -HostName $Run.HostFacts['Name'] -Output 'files' -Form $form -Noise $false -Columns $FilesColumns
        })
    # Each before it is opened, so that a run that stops finds it.
    $Run.Outputs += $files
    $examined = [string]$Run.HostFacts['Name']
    if ($examined -ceq '') { $examined = 'not determined (' + $Run.HostFacts['NameReason'] + ')' }
    $rowSources = $CompiledHelperTypes['RowSources']::new((Get-FileNameCount -Files $Run.FilesToRead))
    $lines = [object[]]@($Run.UntimedFiles | Where-Object { -not $_['NamedByRow'] })
    $keys = [string[]]@(foreach ($line in $lines) {
            $item = $line['Items'][0]
            [string][int]($line['Matches'].Count -eq 0) + $item['Text'].ToUpperInvariant() + [char]0 + $item['Text'] + [char]0 + $item['User']['Folder'].ToUpperInvariant() + [char]0 + $item['Kind']
        })
    [Array]::Sort([Array]$keys, [Array]$lines, [System.Collections.IComparer][System.StringComparer]::Ordinal)
    Write-RowOutput -Rows $lines -Files $files -ToParts {
        param($row)
        Get-FilePart -Line $row -HostName $examined -NameOfSid $Run.NameOfSid -RowSources $rowSources
    }

    $onLines = 0
    $ofRows = 0
    foreach ($line in $Run.UntimedFiles) { if ($line['NamedByRow']) { $ofRows += $line['Items'].Count } else { $onLines += $line['Items'].Count } }
    $said = @(foreach ($file in $files) { $file['Name'] })
    $said += 'files, folders and addresses: {0}, with a case indicator: {1}' -f (Format-Count $lines.Count), (Format-Count @($lines | Where-Object { $_['Matches'].Count -gt 0 }).Count)
    $said += 'records handed on: {0}' -f (Format-Count $Run.FileLines.Count)
    if ($onLines -gt 0) { $said += '  on these lines: {0}' -f (Format-Count $onLines) }
    if ($ofRows -gt 0) { $said += '  of a file, folder or address that a row names: {0}' -f (Format-Count $ofRows) }
    if ($onLines + $ofRows -ne $Run.FileLines.Count) {
        $problem = 'records handed to the files output: {0}, on a line of it or of an item that a row names: {1}' -f (Format-Count $Run.FileLines.Count), (Format-Count ($onLines + $ofRows))
        $said += 'FAIL: ' + $problem
        $Run.ProcessingProblems = @($Run.ProcessingProblems) + $problem
        $Run.ProcessingStatus = 'FAIL'
    }
    Add-RunLogField -Run $Run -Label 'Files output' -Value ($said -join "`n")
}
