# SPDX-License-Identifier: 0BSD
# Copyright (C) 2026 by outis
#
# Functions of noctuary, read by noctuary.ps1; not a script to run.

# The ODS form (ADR 0011): two workbooks for LibreOffice Calc, written as
# OpenDocument 1.3. The results workbook holds the overview, the timeline and
# the outputs beside it, the noise workbook the noise files, a sheet each. The
# overview's sheet stands first and is made last, and a workbook's sheets are
# one stream: so each sheet's rows go to a part file in the run folder as they
# are made, and the workbooks are put together from the parts at the end.

# The rows Calc opens on a sheet, the header among them: it drops any past
# them without a word (Calc 26.8.3.1). More go on in further sheets.
$OdsSheetRowLimit = 1048576

# The workbooks, in the order written.
#   Output - its file's name, as an output's (Get-OutputFileName)
#   Title  - its title in the metadata, after the host's name
$OdsWorkbooks = @(
    @{ Output = 'noctuary'; Title = 'noctuary results' }
    @{ Output = 'noise'; Title = 'noctuary noise' }
)

# Their sheets, in order; a workbook opens on its first.
#   Output   - the output whose rows it holds
#   Workbook - the Output of its row in $OdsWorkbooks
#   Name     - the sheet's name
#   Styled   - whether rows are as high as Details, up to four lines, Details
#              is wrapped and cells have colours; a noise sheet is only searched
$OdsSheets = @(
    @{ Output = 'overview'; Workbook = 'noctuary'; Name = 'Overview'; Styled = $true }
    @{ Output = 'timeline'; Workbook = 'noctuary'; Name = 'Timeline'; Styled = $true }
    @{ Output = 'accounts'; Workbook = 'noctuary'; Name = 'Accounts'; Styled = $true }
    @{ Output = 'programs'; Workbook = 'noctuary'; Name = 'Programs'; Styled = $true }
    @{ Output = 'files'; Workbook = 'noctuary'; Name = 'Files'; Styled = $true }
    @{ Output = 'autostart'; Workbook = 'noctuary'; Name = 'Autostart entries'; Styled = $true }
    @{ Output = 'noise'; Workbook = 'noise'; Name = 'Noise'; Styled = $false }
    @{ Output = 'accounts-noise'; Workbook = 'noise'; Name = 'Accounts noise'; Styled = $false }
    @{ Output = 'autostart-noise'; Workbook = 'noise'; Name = 'Autostart noise'; Styled = $false }
)

# The heights Calc itself gives a row of one line, two and so on of the
# default cell style's font, Liberation Sans 10 pt; a row shows as many lines
# as there are heights here, at most.
$OdsRowHeights = @('0.452cm', '0.841cm', '1.236cm', '1.632cm')
# The characters of a Details line that a centimetre of its column holds, on
# average: the estimate a wrapped line's height is worked out by. On one real
# timeline it gave Calc's own height for 9567 of 9604 rows, else a line off.
$OdsCharactersPerCm = 5.6

# The form of each output's columns; their order is the output's own.
#   Outputs - the outputs that have the column in this form
#   Name    - the column's name
#   Width   - in millimetres; Calc reads no optimal width from a file
#   Kind    - 'time' (a time known to be UTC as a date-time cell, any other
#             text as text), 'count' (a number, or empty), 'details' (text of
#             several lines, wrapped, which sets the row's height) or 'text'
$OdsColumnForms = @(
    @{ Outputs = @('timeline', 'noise'); Name = 'Time (UTC)'; Width = 56; Kind = 'time' }
    @{ Outputs = @('timeline', 'noise'); Name = 'Time (host local)'; Width = 66; Kind = 'text' }
    @{ Outputs = @('timeline', 'noise'); Name = 'Criticality'; Width = 30; Kind = 'text' }
    @{ Outputs = @('timeline', 'noise'); Name = 'Host'; Width = 45; Kind = 'text' }
    @{ Outputs = @('timeline', 'noise'); Name = 'Account'; Width = 45; Kind = 'text' }
    @{ Outputs = @('timeline', 'noise'); Name = 'Attribution'; Width = 45; Kind = 'text' }
    @{ Outputs = @('timeline', 'noise'); Name = 'Tactics'; Width = 55; Kind = 'text' }
    @{ Outputs = @('timeline', 'noise'); Name = 'Descriptor'; Width = 120; Kind = 'text' }
    @{ Outputs = @('timeline', 'noise'); Name = 'Details'; Width = 160; Kind = 'details' }
    @{ Outputs = @('timeline', 'noise'); Name = 'Techniques'; Width = 65; Kind = 'text' }
    @{ Outputs = @('timeline', 'noise'); Name = 'Indicator match'; Width = 55; Kind = 'text' }
    @{ Outputs = @('timeline', 'noise'); Name = 'Caveats'; Width = 65; Kind = 'text' }
    @{ Outputs = @('timeline', 'noise'); Name = 'Time label'; Width = 40; Kind = 'text' }
    @{ Outputs = @('timeline', 'noise'); Name = 'Source'; Width = 55; Kind = 'text' }
    @{ Outputs = @('accounts', 'accounts-noise'); Name = 'Window'; Width = 22; Kind = 'text' }
    @{ Outputs = @('accounts', 'accounts-noise'); Name = 'Kind'; Width = 32; Kind = 'text' }
    @{ Outputs = @('accounts', 'accounts-noise'); Name = 'Account'; Width = 55; Kind = 'text' }
    @{ Outputs = @('accounts', 'accounts-noise'); Name = 'Logon session'; Width = 35; Kind = 'text' }
    @{ Outputs = @('accounts', 'accounts-noise'); Name = 'Logon kind'; Width = 65; Kind = 'text' }
    @{ Outputs = @('accounts', 'accounts-noise'); Name = 'Source host'; Width = 55; Kind = 'text' }
    @{ Outputs = @('accounts', 'accounts-noise'); Name = 'Start'; Width = 56; Kind = 'time' }
    @{ Outputs = @('accounts', 'accounts-noise'); Name = 'Start because'; Width = 35; Kind = 'text' }
    @{ Outputs = @('accounts', 'accounts-noise'); Name = 'End'; Width = 56; Kind = 'time' }
    @{ Outputs = @('accounts', 'accounts-noise'); Name = 'End because'; Width = 35; Kind = 'text' }
    @{ Outputs = @('accounts', 'accounts-noise'); Name = 'Duration'; Width = 30; Kind = 'text' }
    @{ Outputs = @('accounts', 'accounts-noise'); Name = 'Caveats'; Width = 90; Kind = 'text' }
    @{ Outputs = @('accounts', 'accounts-noise'); Name = 'Source'; Width = 65; Kind = 'text' }
    @{ Outputs = @('noise', 'accounts-noise', 'autostart-noise'); Name = 'Noise rule'; Width = 55; Kind = 'text' }
    @{ Outputs = @('programs'); Name = 'Program'; Width = 120; Kind = 'text' }
    @{ Outputs = @('programs'); Name = 'Criticality'; Width = 30; Kind = 'text' }
    @{ Outputs = @('programs'); Name = 'Indicator match'; Width = 55; Kind = 'text' }
    @{ Outputs = @('programs'); Name = 'Host'; Width = 45; Kind = 'text' }
    @{ Outputs = @('programs'); Name = 'Account'; Width = 45; Kind = 'text' }
    @{ Outputs = @('programs'); Name = 'Named by'; Width = 45; Kind = 'text' }
    @{ Outputs = @('programs'); Name = 'SHA-1'; Width = 85; Kind = 'text' }
    @{ Outputs = @('programs'); Name = 'Size'; Width = 30; Kind = 'text' }
    @{ Outputs = @('programs'); Name = 'File modified (UTC)'; Width = 56; Kind = 'time' }
    @{ Outputs = @('programs'); Name = 'Caveats'; Width = 120; Kind = 'text' }
    @{ Outputs = @('programs'); Name = 'Source'; Width = 65; Kind = 'text' }
    @{ Outputs = @('files'); Name = 'File or address'; Width = 120; Kind = 'text' }
    @{ Outputs = @('files'); Name = 'Criticality'; Width = 30; Kind = 'text' }
    @{ Outputs = @('files'); Name = 'Indicator match'; Width = 55; Kind = 'text' }
    @{ Outputs = @('files'); Name = 'Host'; Width = 45; Kind = 'text' }
    @{ Outputs = @('files'); Name = 'Account'; Width = 45; Kind = 'text' }
    @{ Outputs = @('files'); Name = 'Listed by'; Width = 120; Kind = 'text' }
    @{ Outputs = @('files'); Name = 'Latest time (UTC)'; Width = 56; Kind = 'time' }
    @{ Outputs = @('files'); Name = 'Caveats'; Width = 120; Kind = 'text' }
    @{ Outputs = @('files'); Name = 'Source'; Width = 65; Kind = 'text' }
    @{ Outputs = @('autostart', 'autostart-noise'); Name = 'Name'; Width = 55; Kind = 'text' }
    @{ Outputs = @('autostart', 'autostart-noise'); Name = 'Command'; Width = 120; Kind = 'text' }
    @{ Outputs = @('autostart', 'autostart-noise'); Name = 'Criticality'; Width = 30; Kind = 'text' }
    @{ Outputs = @('autostart', 'autostart-noise'); Name = 'Indicator match'; Width = 55; Kind = 'text' }
    @{ Outputs = @('autostart', 'autostart-noise'); Name = 'Techniques'; Width = 65; Kind = 'text' }
    @{ Outputs = @('autostart', 'autostart-noise'); Name = 'Host'; Width = 45; Kind = 'text' }
    @{ Outputs = @('autostart', 'autostart-noise'); Name = 'Account'; Width = 45; Kind = 'text' }
    @{ Outputs = @('autostart', 'autostart-noise'); Name = 'Place'; Width = 90; Kind = 'text' }
    @{ Outputs = @('autostart', 'autostart-noise'); Name = 'Starts at'; Width = 65; Kind = 'text' }
    @{ Outputs = @('autostart', 'autostart-noise'); Name = 'Switched off'; Width = 55; Kind = 'text' }
    @{ Outputs = @('autostart', 'autostart-noise'); Name = 'Starts on record'; Width = 45; Kind = 'text' }
    @{ Outputs = @('autostart', 'autostart-noise'); Name = 'First start on record (UTC)'; Width = 56; Kind = 'time' }
    @{ Outputs = @('autostart', 'autostart-noise'); Name = 'Last start on record (UTC)'; Width = 56; Kind = 'time' }
    @{ Outputs = @('autostart', 'autostart-noise'); Name = 'Key last written (UTC)'; Width = 56; Kind = 'time' }
    @{ Outputs = @('autostart', 'autostart-noise'); Name = 'File created (UTC)'; Width = 56; Kind = 'time' }
    @{ Outputs = @('autostart', 'autostart-noise'); Name = 'Caveats'; Width = 90; Kind = 'text' }
    @{ Outputs = @('autostart', 'autostart-noise'); Name = 'Source'; Width = 65; Kind = 'text' }
    @{ Outputs = @('overview'); Name = 'Section'; Width = 45; Kind = 'text' }
    @{ Outputs = @('overview'); Name = 'Item'; Width = 90; Kind = 'text' }
    @{ Outputs = @('overview'); Name = 'Value'; Width = 160; Kind = 'text' }
    @{ Outputs = @('overview'); Name = 'Count'; Width = 25; Kind = 'count' }
    @{ Outputs = @('overview'); Name = 'Rests on'; Width = 90; Kind = 'text' }
)

# The fills of the Tactics and Criticality cells, black text on them, chosen
# by how the cell's text starts; the Timeline Explorer plugin's colours
# (timeline-explorer/Layouts/Program.cs).
#   Column - the column; Start - the text's start
$OdsFills = @(
    @{ Column = 'Tactics'; Start = 'TA0043'; Fill = '#77aadd' }
    @{ Column = 'Tactics'; Start = 'TA0042'; Fill = '#a3c5e8' }
    @{ Column = 'Tactics'; Start = 'TA0001'; Fill = '#c6dbf1' }
    @{ Column = 'Tactics'; Start = 'TA0002'; Fill = '#ee8866' }
    @{ Column = 'Tactics'; Start = 'TA0003'; Fill = '#f2a288' }
    @{ Column = 'Tactics'; Start = 'TA0004'; Fill = '#f5baa6' }
    @{ Column = 'Tactics'; Start = 'TA0005'; Fill = '#f8cfc2' }
    @{ Column = 'Tactics'; Start = 'TA0112'; Fill = '#fbe2da' }
    @{ Column = 'Tactics'; Start = 'TA0006'; Fill = '#eedd88' }
    @{ Column = 'Tactics'; Start = 'TA0007'; Fill = '#44bb99' }
    @{ Column = 'Tactics'; Start = 'TA0009'; Fill = '#93d8c4' }
    @{ Column = 'Tactics'; Start = 'TA0008'; Fill = '#bebada' }
    @{ Column = 'Tactics'; Start = 'TA0011'; Fill = '#dedcec' }
    @{ Column = 'Tactics'; Start = 'TA0010'; Fill = '#ffaabb' }
    @{ Column = 'Tactics'; Start = 'TA0040'; Fill = '#ffd0da' }
    @{ Column = 'Tactics'; Start = 'not stated'; Fill = '#dddddd' }
    @{ Column = 'Tactics'; Start = 'not told'; Fill = '#dddddd' }
    @{ Column = 'Criticality'; Start = '1 '; Fill = '#ff6666' }
    @{ Column = 'Criticality'; Start = '2 '; Fill = '#ff8c8c' }
    @{ Column = 'Criticality'; Start = '3 '; Fill = '#ffb2b2' }
    @{ Column = 'Criticality'; Start = '4 '; Fill = '#ffd9d9' }
    @{ Column = 'Criticality'; Start = '5 '; Fill = '#ffffff' }
    @{ Column = 'Criticality'; Start = '6 '; Fill = '#c4c4c4' }
)

$OdsNamespaces = -join @(
    ' xmlns:office="urn:oasis:names:tc:opendocument:xmlns:office:1.0"'
    ' xmlns:style="urn:oasis:names:tc:opendocument:xmlns:style:1.0"'
    ' xmlns:text="urn:oasis:names:tc:opendocument:xmlns:text:1.0"'
    ' xmlns:table="urn:oasis:names:tc:opendocument:xmlns:table:1.0"'
    ' xmlns:number="urn:oasis:names:tc:opendocument:xmlns:datastyle:1.0"'
    ' xmlns:fo="urn:oasis:names:tc:opendocument:xmlns:xsl-fo-compatible:1.0"'
    ' xmlns:svg="urn:oasis:names:tc:opendocument:xmlns:svg-compatible:1.0"'
    ' xmlns:config="urn:oasis:names:tc:opendocument:xmlns:config:1.0"'
    ' xmlns:meta="urn:oasis:names:tc:opendocument:xmlns:meta:1.0"'
    ' xmlns:dc="http://purl.org/dc/elements/1.1/"'
    ' xmlns:xlink="http://www.w3.org/1999/xlink"'
    ' xmlns:ooo="http://openoffice.org/2004/office"'
    ' office:version="1.3"'
)
$OdsXmlDeclaration = '<?xml version="1.0" encoding="UTF-8"?>' + "`n"
$OdsMediaType = 'application/vnd.oasis.opendocument.spreadsheet'
$OdsMediaTypeCrc32 = [uint32]2319019141 # of the text above, as a zip has it
$OdsFontFaces = '<office:font-face-decls><style:font-face style:name="Liberation Sans" svg:font-family="&apos;Liberation Sans&apos;"/></office:font-face-decls>'

function Add-OdsSheet {
    # Makes -File, an output file of the form 'ods-part' (New-OutputFile), the
    # part file of its output's sheet. Name: the workbook and the sheet, as the
    # run log and the overview give it. Sheet: its row of $OdsSheets. Columns:
    # the rows of $OdsColumnForms for the output's columns, in their order; one
    # with no row there throws. RowText: what makes a row's text (OdsRowText).
    param([hashtable]$File, [string]$Output, [string]$HostName)
    $sheet = @($OdsSheets | Where-Object { $_['Output'] -ceq $Output })[0]
    $File['Sheet'] = $sheet
    $File['Name'] = '{0}, sheet {1}' -f (Get-OutputFileName -HostName $HostName -Output $sheet['Workbook'] -Extension 'ods'), $sheet['Name']
    $File['SheetColumns'] = @(foreach ($name in $File['Columns']) {
            $form = @($OdsColumnForms | Where-Object { $_['Outputs'] -ccontains $Output -and $_['Name'] -ceq $name })
            if ($form.Count -ne 1) { throw ('no one form in $OdsColumnForms for the column {0} of {1}' -f $name, $Output) }
            $form[0]
        })
    $File['RowText'] = New-OdsRowText -Columns $File['SheetColumns'] -Styled $sheet['Styled']
}

function New-OdsRowText {
    # The compiled helper OdsRowText for a sheet's columns, rows of
    # $OdsColumnForms: its Of gives a row's cells, as the CSV holds them, as one
    # table:table-row on one line, the name of each long value's file a link to
    # it. Not -Styled: a cell has no style but a
    # time's, and every row is one line high.
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '',
        Justification = 'Makes an object in memory; changes nothing outside it.')]
    param([object[]]$Columns, [bool]$Styled)
    $charactersPerLine = 0
    $textStarts = foreach ($column in $Columns) {
        $style = ''
        if ($Styled) {
            if ($column['Kind'] -ceq 'time' -or $column['Kind'] -ceq 'details') { $style = $column['Kind'] }
            elseif (@($OdsFills | Where-Object { $_['Column'] -ceq $column['Name'] }).Count -gt 0) { $style = $column['Name'].ToLowerInvariant() }
            if ($column['Kind'] -ceq 'details') { $charactersPerLine = [int][Math]::Floor($column['Width'] / 10 * $OdsCharactersPerCm) }
        }
        if ($style -cne '') { $style = ' table:style-name="' + $style + '"' }
        '<table:table-cell' + $style + ' office:value-type="string"><text:p>'
    }
    $kinds = [string[]]@($Columns | ForEach-Object { $_['Kind'] })
    return (Get-CompiledHelperType -Name 'OdsRowText')::new($kinds, [string[]]@($textStarts), $charactersPerLine, $OdsRowHeights.Length)
}

function Get-OdsSheetSplit {
    # The sheets that -Rows rows take, each @{ Name; Rows }: one, or further
    # ones, 'Timeline (2)' and on, where they pass -RowLimit with the header
    # that each sheet has. -Name: the first one's. Pure.
    param([string]$Name, [int]$Rows, [int]$RowLimit)
    $left = $Rows
    $number = 1
    do {
        $sheetName = $Name
        if ($number -gt 1) { $sheetName += ' (' + $number + ')' }
        $taken = [Math]::Min($left, $RowLimit - 1)
        @{ Name = $sheetName; Rows = $taken }
        $left -= $taken
        $number++
    } while ($left -gt 0)
}

function ConvertTo-OdsAttribute {
    # A text as an attribute's value. Pure.
    param([string]$Text)
    return $Text.Replace('&', '&amp;').Replace('<', '&lt;').Replace('>', '&gt;').Replace('"', '&quot;')
}

function Get-OdsFillStyleName {
    # The cell style of one of $OdsFills, an XML name. Pure.
    param([hashtable]$Fill)
    return $Fill['Column'].ToLowerInvariant() + '-' + $Fill['Start'].Trim().Replace(' ', '-')
}

function Get-OdsAutomaticStyle {
    # The automatic styles of a workbook's content: the time format, the rows'
    # heights, the columns' widths, the cells' styles with their colours'
    # conditions. -Sheets: Write-OdsWorkbook's. Pure.
    param([object[]]$Sheets)
    $xml = [System.Text.StringBuilder]::new()
    $null = $xml.Append('<office:automatic-styles>')
    $null = $xml.Append('<number:date-style style:name="utc-time"><number:year number:style="long"/><number:text>-</number:text><number:month number:style="long"/>')
    $null = $xml.Append('<number:text>-</number:text><number:day number:style="long"/><number:text>T</number:text><number:hours number:style="long"/>')
    $null = $xml.Append('<number:text>:</number:text><number:minutes number:style="long"/><number:text>:</number:text>')
    $null = $xml.Append('<number:seconds number:style="long" number:decimal-places="5"/><number:text>Z</number:text></number:date-style>')
    $null = $xml.Append('<style:style style:name="sheet" style:family="table"><style:table-properties table:display="true"/></style:style>')
    for ($lines = 1; $lines -le $OdsRowHeights.Length; $lines++) {
        $null = $xml.Append('<style:style style:name="lines' + $lines + '" style:family="table-row"><style:table-row-properties style:row-height="')
        $null = $xml.Append($OdsRowHeights[$lines - 1] + '" style:use-optimal-row-height="false"/></style:style>')
    }
    foreach ($width in @($Sheets | ForEach-Object { $_['Columns'] } | ForEach-Object { $_['Width'] } | Sort-Object -Unique)) {
        $null = $xml.Append('<style:style style:name="width' + $width + '" style:family="table-column"><style:table-column-properties style:column-width="')
        $null = $xml.Append([string]$width + 'mm"/></style:style>')
    }
    $null = $xml.Append('<style:style style:name="time" style:family="table-cell" style:parent-style-name="Default" style:data-style-name="utc-time"><style:paragraph-properties fo:text-align="start"/></style:style>')
    $null = $xml.Append('<style:style style:name="details" style:family="table-cell" style:parent-style-name="Default"><style:table-cell-properties fo:wrap-option="wrap"/></style:style>')
    foreach ($sheet in $Sheets) {
        if (-not $sheet['Styled']) { continue }
        for ($i = 0; $i -lt $sheet['Columns'].Count; $i++) {
            $name = $sheet['Columns'][$i]['Name']
            $fills = @($OdsFills | Where-Object { $_['Column'] -ceq $name })
            if ($fills.Count -eq 0) { continue }
            # The first data cell of the column, which the conditions are written for.
            $cell = [string][char](65 + $i) + '2'
            $null = $xml.Append('<style:style style:name="' + $name.ToLowerInvariant() + '" style:family="table-cell" style:parent-style-name="Default">')
            foreach ($fill in $fills) {
                $condition = 'is-true-formula(LEFT([.' + $cell + '];' + $fill['Start'].Length + ')="' + $fill['Start'] + '")'
                $null = $xml.Append('<style:map style:condition="' + (ConvertTo-OdsAttribute -Text $condition) + '" style:apply-style-name="')
                $null = $xml.Append((Get-OdsFillStyleName -Fill $fill) + '" style:base-cell-address="' + $sheet['Name'] + '.' + $cell + '"/>')
            }
            $null = $xml.Append('</style:style>')
        }
    }
    $null = $xml.Append('</office:automatic-styles>')
    return $xml.ToString()
}

function Get-OdsStylesPart {
    # styles.xml: the default cell style, with the font whose line height the
    # rows are written for, cells aligned at the top so that every cell's first
    # line is on one line (in the style Default: Calc reads no alignment from
    # the default-style), and no language, so that no spell check marks them;
    # and the fills, which a condition can name only among the common styles.
    # Pure.
    $xml = [System.Text.StringBuilder]::new($OdsXmlDeclaration)
    $null = $xml.Append('<office:document-styles' + $OdsNamespaces + '>' + $OdsFontFaces + '<office:styles>')
    $null = $xml.Append('<style:default-style style:family="table-cell">')
    $null = $xml.Append('<style:text-properties style:font-name="Liberation Sans" fo:font-size="10pt" fo:language="zxx" fo:country="none"/></style:default-style>')
    $null = $xml.Append('<style:style style:name="Default" style:family="table-cell"><style:table-cell-properties style:vertical-align="top"/></style:style>')
    foreach ($fill in $OdsFills) {
        $null = $xml.Append('<style:style style:name="' + (Get-OdsFillStyleName -Fill $fill) + '" style:family="table-cell" style:parent-style-name="Default">')
        $null = $xml.Append('<style:table-cell-properties fo:background-color="' + $fill['Fill'] + '"/><style:text-properties fo:color="#000000"/></style:style>')
    }
    $null = $xml.Append('</office:styles></office:document-styles>')
    return $xml.ToString()
}

function Get-OdsSettingsPart {
    # settings.xml: each sheet's header row frozen, and the first sheet the
    # one the workbook opens on. The names are Calc's own, not the standard's.
    # Pure.
    param([string[]]$SheetNames)
    $items = @(
        @('HorizontalSplitMode', 'short', '0'), @('VerticalSplitMode', 'short', '2'), @('HorizontalSplitPosition', 'int', '0')
        @('VerticalSplitPosition', 'int', '1'), @('ActiveSplitRange', 'short', '2'), @('PositionLeft', 'int', '0')
        @('PositionRight', 'int', '0'), @('PositionTop', 'int', '0'), @('PositionBottom', 'int', '1')
    )
    $frozen = -join @(foreach ($item in $items) {
            '<config:config-item config:name="' + $item[0] + '" config:type="' + $item[1] + '">' + $item[2] + '</config:config-item>'
        })
    $tables = -join @(foreach ($name in $SheetNames) { '<config:config-item-map-entry config:name="' + $name + '">' + $frozen + '</config:config-item-map-entry>' })
    return $OdsXmlDeclaration + '<office:document-settings' + $OdsNamespaces + '><office:settings><config:config-item-set config:name="ooo:view-settings">' +
        '<config:config-item-map-indexed config:name="Views"><config:config-item-map-entry>' +
        '<config:config-item config:name="ViewId" config:type="string">view1</config:config-item>' +
        '<config:config-item-map-named config:name="Tables">' + $tables + '</config:config-item-map-named>' +
        '<config:config-item config:name="ActiveTable" config:type="string">' + $SheetNames[0] + '</config:config-item>' +
        '</config:config-item-map-entry></config:config-item-map-indexed></config:config-item-set></office:settings></office:document-settings>'
}

function Get-OdsMetaPart {
    # meta.xml: the analyser and its version, the creation time, UTC, and the
    # title; no person and no account. Pure.
    param([string]$Title, [string]$Version, [DateTime]$CreatedUtc)
    $created = $CreatedUtc.ToString("yyyy-MM-dd'T'HH:mm:ss'Z'", [System.Globalization.CultureInfo]::InvariantCulture)
    return $OdsXmlDeclaration + '<office:document-meta' + $OdsNamespaces + '><office:meta><meta:generator>noctuary ' + $Version + '</meta:generator>' +
        '<dc:title>' + (ConvertTo-OdsAttribute -Text $Title) + '</dc:title><meta:creation-date>' + $created + '</meta:creation-date></office:meta></office:document-meta>'
}

function Get-OdsManifestPart {
    # META-INF/manifest.xml. Pure.
    $files = -join @(foreach ($name in 'content.xml', 'styles.xml', 'settings.xml', 'meta.xml') {
            '<manifest:file-entry manifest:full-path="' + $name + '" manifest:media-type="text/xml"/>'
        })
    return $OdsXmlDeclaration + '<manifest:manifest xmlns:manifest="urn:oasis:names:tc:opendocument:xmlns:manifest:1.0" manifest:version="1.3">' +
        '<manifest:file-entry manifest:full-path="/" manifest:version="1.3" manifest:media-type="' + $OdsMediaType + '"/>' + $files + '</manifest:manifest>'
}

function Write-OdsPart {
    # One text as one file of the zip.
    param([System.IO.Compression.ZipArchive]$Zip, [string]$Name, [string]$Text, [System.IO.Compression.CompressionLevel]$Compression, [DateTime]$CreatedUtc)
    $entry = $Zip.CreateEntry($Name, $Compression)
    $entry.LastWriteTime = [DateTimeOffset]::new($CreatedUtc) # else the local time
    $stream = $entry.Open()
    try {
        $bytes = [System.Text.UTF8Encoding]::new($false).GetBytes($Text)
        $stream.Write($bytes, 0, $bytes.Length)
    } finally {
        $stream.Dispose()
    }
}

function Write-OdsMediaType {
    # The file 'mimetype', which tells a file of this type by its first bytes:
    # it has to be the package's first, stored, with no extra field
    # (OpenDocument 1.3, part 2, 3.3), and .NET Framework's ZipArchive stores
    # no file, only compresses at level 0. -File: a workbook's stream, its
    # ZipArchive closed, that was begun -Room bytes in. The entry is written in
    # that room, and into the zip's directory before the others.
    param([System.IO.FileStream]$File, [int]$Room)
    $name = [System.Text.Encoding]::ASCII.GetBytes('mimetype')
    $text = [System.Text.Encoding]::ASCII.GetBytes($OdsMediaType)
    $reader = [System.IO.BinaryReader]::new($File, [System.Text.Encoding]::ASCII, $true)
    # The zip's last record, 22 bytes: at 8 and 10 the number of entries, at 12
    # the directory's size, at 16 its start.
    $File.Position = $File.Length - 22
    $end = $reader.ReadBytes(22)
    $start = [BitConverter]::ToUInt32($end, 16)
    if ([BitConverter]::ToUInt32($end, 0) -ne 0x06054B50 -or $start -eq [uint32]::MaxValue) { throw 'the zip''s directory is not where it should be' }
    $File.Position = $start
    $directory = $reader.ReadBytes([BitConverter]::ToInt32($end, 12))
    $length = [BitConverter]::GetBytes([uint32]$text.Length)
    # What both of an entry's headers hold: version 1.0, no flags, stored, the
    # time of the directory's first entry, CRC-32, both sizes, the name's length, no extra field.
    $shared = [byte[]](@(10, 0, 0, 0, 0, 0) + $directory[12..15] + [BitConverter]::GetBytes($OdsMediaTypeCrc32) + $length + $length + @($name.Length, 0, 0, 0))
    $local = [byte[]](@(0x50, 0x4B, 3, 4) + $shared + $name + $text)
    if ($local.Length -ne $Room) { throw 'the media type does not fill its room' }
    # No comment, disk 0, no attributes, at the file's start.
    $listed = [byte[]](@(0x50, 0x4B, 1, 2, 20, 0) + $shared + @(0) * 14 + $name)
    $entries = [BitConverter]::GetBytes([uint16]([BitConverter]::ToUInt16($end, 10) + 1))
    $size = [BitConverter]::GetBytes([uint32]($directory.Length + $listed.Length))
    $end = [byte[]]($end[0..7] + $entries + $entries + $size + $end[16..21])
    $File.Position = 0
    $File.Write($local, 0, $local.Length)
    $File.Position = $start
    foreach ($bytes in $listed, $directory, $end) { $File.Write($bytes, 0, $bytes.Length) }
}

function Write-OdsSheet {
    # A sheet's rows, from its part file, as one table or, past -RowLimit, as
    # further ones (Get-OdsSheetSplit), each with the header. Returns each
    # table: @{ Name; Columns; Rows }, Rows without the header. Throws where
    # the part file has not the rows the sheet is to have. -Counts: its [0]
    # grows by the rows written.
    param([System.IO.StreamWriter]$Writer, [hashtable]$Sheet, [int]$RowLimit, [long[]]$Counts = @(0, 0))
    $columns = -join @(foreach ($column in $Sheet['Columns']) { '<table:table-column table:style-name="width' + $column['Width'] + '"/>' })
    $header = '<table:table-row table:style-name="lines1">' +
        (-join @(foreach ($column in $Sheet['Columns']) { '<table:table-cell office:value-type="string"><text:p>' + $column['Name'] + '</text:p></table:table-cell>' })) + '</table:table-row>'
    $wrongRows = '{0}: its part file has not the {1} rows it should' -f $Sheet['Name'], $Sheet['Rows']
    $reader = [System.IO.StreamReader]::new($Sheet['PartPath'], [System.Text.Encoding]::UTF8)
    try {
        foreach ($table in (Get-OdsSheetSplit -Name $Sheet['Name'] -Rows $Sheet['Rows'] -RowLimit $RowLimit)) {
            $Writer.Write('<table:table table:name="' + $table['Name'] + '" table:style-name="sheet">' + $columns + $header)
            for ($i = 0; $i -lt $table['Rows']; $i++) {
                $line = $reader.ReadLine()
                if ($null -eq $line) { throw $wrongRows }
                $Writer.Write($line)
                $Counts[0]++
            }
            $Writer.Write('</table:table>')
            @{ Name = $table['Name']; Columns = $Sheet['Columns'].Count; Rows = $table['Rows'] }
        }
        if ($null -ne $reader.ReadLine()) { throw $wrongRows }
    } finally {
        $reader.Dispose()
    }
}

function Write-OdsWorkbook {
    # One workbook, from its sheets' part files. -Sheets, in order, each
    # @{ Name; Columns; PartPath; Rows; Styled }: Columns are rows of
    # $OdsColumnForms, and PartPath's file has one row a line (New-OdsRowText),
    # Rows of them. Returns every table written (Write-OdsSheet). A file
    # already there is never written over. One not written whole is closed, and
    # left for the caller to remove. -Counts: Write-OdsSheet's.
    param([string]$Path, [string]$Title, [string]$Version, [DateTime]$CreatedUtc, [object[]]$Sheets, [int]$RowLimit, [long[]]$Counts = @(0, 0))
    Add-Type -AssemblyName System.IO.Compression
    $optimal = [System.IO.Compression.CompressionLevel]::Optimal
    $file = [System.IO.File]::Open($Path, [System.IO.FileMode]::CreateNew, [System.IO.FileAccess]::ReadWrite)
    $zip = $null
    try {
        # Room for the media type's entry: its header, its name and its text.
        $room = 30 + 'mimetype'.Length + $OdsMediaType.Length
        $file.Position = $room
        $zip = [System.IO.Compression.ZipArchive]::new($file, [System.IO.Compression.ZipArchiveMode]::Create, $true)
        $content = $zip.CreateEntry('content.xml', $optimal)
        $content.LastWriteTime = [DateTimeOffset]::new($CreatedUtc)
        $writer = [System.IO.StreamWriter]::new($content.Open(), [System.Text.UTF8Encoding]::new($false), 65536)
        try {
            $writer.Write($OdsXmlDeclaration + '<office:document-content' + $OdsNamespaces + '>' + $OdsFontFaces + (Get-OdsAutomaticStyle -Sheets $Sheets))
            $writer.Write('<office:body><office:spreadsheet>')
            $tables = @(foreach ($sheet in $Sheets) { Write-OdsSheet -Writer $writer -Sheet $sheet -RowLimit $RowLimit -Counts $Counts })
            $writer.Write('<table:database-ranges>')
            for ($i = 0; $i -lt $tables.Count; $i++) {
                $quoted = "'" + $tables[$i]['Name'] + "'"
                $last = [string][char](64 + $tables[$i]['Columns']) + ($tables[$i]['Rows'] + 1)
                $writer.Write('<table:database-range table:name="__Anonymous_Sheet_DB__' + $i + '" table:target-range-address="' + $quoted + '.A1:' + $quoted + '.' + $last +
                    '" table:display-filter-buttons="true"/>')
            }
            $writer.Write('</table:database-ranges></office:spreadsheet></office:body></office:document-content>')
        } finally {
            $writer.Dispose()
        }
        Write-OdsPart -Zip $zip -Name 'styles.xml' -Text (Get-OdsStylesPart) -Compression $optimal -CreatedUtc $CreatedUtc
        Write-OdsPart -Zip $zip -Name 'settings.xml' -Text (Get-OdsSettingsPart -SheetNames @($tables | ForEach-Object { $_['Name'] })) -Compression $optimal -CreatedUtc $CreatedUtc
        Write-OdsPart -Zip $zip -Name 'meta.xml' -Text (Get-OdsMetaPart -Title $Title -Version $Version -CreatedUtc $CreatedUtc) -Compression $optimal -CreatedUtc $CreatedUtc
        Write-OdsPart -Zip $zip -Name 'META-INF/manifest.xml' -Text (Get-OdsManifestPart) -Compression $optimal -CreatedUtc $CreatedUtc
        # Closing writes the zip's directory: a failure there is the workbook's.
        $zip.Dispose()
        $zip = $null
        Write-OdsMediaType -File $file -Room $room
        $file.Dispose()
    } finally {
        # After a failure, which is the one that stands: a ZipArchive that
        # cannot be closed leaves its file open, and it could not be removed.
        if ($null -ne $zip) { try { $zip.Dispose() } catch { $null = $_ } }
        try { $file.Dispose() } catch { $null = $_ }
    }
    return $tables
}

function Invoke-WorkbookOutput {
    # The step 'writing the workbooks': with -Ods, both of them from the part
    # files, each named in the run log with its sheets and their rows, an output
    # on several sheets in $Run.OutputsSplitOverSheets; the part files are then
    # removed. A step that fails stops the run, whose end
    # removes every file of $Run.Outputs, parts and workbooks alike.
    param([hashtable]$Run)
    $parts = @($Run.Outputs | Where-Object { $_['Form'] -ceq 'ods-part' })
    if ($parts.Count -eq 0) { return }
    $hostName = ''
    if ($null -ne $Run.HostFacts) { $hostName = [string]$Run.HostFacts['Name'] }
    foreach ($part in $parts) { $Run.Progress.Counts[1] += $part['Rows'] }
    foreach ($workbook in $OdsWorkbooks) {
        $name = Get-OutputFileName -HostName $hostName -Output $workbook['Output'] -Extension 'ods'
        $file = New-OutputFile -Name $name -Path (Join-Path $Run.Folder $name) -Form 'ods' -Noise $false -Columns @()
        $Run.Outputs += $file
        $sheets = @(foreach ($sheet in $OdsSheets) {
                if ($sheet['Workbook'] -cne $workbook['Output']) { continue }
                $part = @($parts | Where-Object { $_['Sheet']['Output'] -ceq $sheet['Output'] })[0]
                @{ Name = $sheet['Name']; Columns = $part['SheetColumns']; PartPath = $part['Path']; Rows = $part['Rows']; Styled = $sheet['Styled'] }
            })
        $tables = @(Write-OdsWorkbook -Path $file['Path'] -Title ($hostName + ' ' + $workbook['Title']).Trim() -Version $NoctuaryVersion `
                -CreatedUtc ([DateTime]::UtcNow) -Sheets $sheets -RowLimit $OdsSheetRowLimit -Counts $Run.Progress.Counts)
        $lines = @($name) + @($tables | ForEach-Object { 'sheet {0}, rows: {1}' -f $_['Name'], (Format-Count $_['Rows']) })
        Add-RunLogField -Run $Run -Label 'Workbook' -Value ($lines -join "`n")
    }
    foreach ($part in $parts) {
        $split = @(Get-OdsSheetSplit -Name $part['Sheet']['Name'] -Rows $part['Rows'] -RowLimit $OdsSheetRowLimit)
        if ($split.Count -gt 1) {
            $further = @($split | Select-Object -Skip 1 | ForEach-Object { $_['Name'] }) -join ', '
            $Run.OutputsSplitOverSheets += '{0} goes on in {1}: Calc opens {2} rows a sheet' -f $part['Name'], $further, (Format-Count $OdsSheetRowLimit)
        }
        [System.IO.File]::Delete($part['Path'])
    }
}
