# SPDX-License-Identifier: 0BSD
# Copyright (C) 2026 by outis
#
# Functions of noctuary, read by noctuary.ps1; not a script to run.

function Invoke-RulesFileReading {
    # Fills the script's tables of $RulesFileTables from the rules file in the
    # script's own folder.
    param([hashtable]$Run)
    $path = Join-Path (Split-Path -Parent $Run.ScriptPath) $RulesFile['Name']
    $tables = Read-RulesFile -Path $path -Sha256 $FileList.Sha256Of[$RulesFile['Name']] -Format $RulesFile['Format'] -Commit $KnowledgePointInTime['Commit'] `
        -TableNames $RulesFileTables
    foreach ($name in $RulesFileTables) { Set-Variable -Name $name -Scope Script -Value $tables[$name] }
}

function Read-RulesFile {
    # The tables of a rules file, each of -TableNames to its rows, an
    # object[], as literals of the script would give them (ConvertTo-TableRow).
    # Its bytes are read once, and are used only where their SHA-256 is
    # -Sha256. Throws where it cannot be used, naming the file, its folder and
    # what was found.
    param([string]$Path, [string]$Sha256, [int]$Format, [string]$Commit, [string[]]$TableNames)
    try {
        $text = (Read-FileContent -Path $Path -Sha256 $Sha256).Text
        return ConvertFrom-RulesText -Text $text -Format $Format -Commit $Commit -TableNames $TableNames
    } catch {
        throw ("the rules file cannot be used:`n{0}`nfile: {1}`nfolder: {2}`n{3}" -f
            (Get-ErrorMessage $_.Exception), (Split-Path -Leaf $Path), (Split-Path -Parent $Path), $FilesBelongTogether)
    }
}

function ConvertFrom-RulesText {
    # The tables in a rules file's text: a JSON object a line. The first says
    # what the file is: What, for whoever opens it; Format, its format's
    # number; Commit, the knowledge base's; Rows, each table's name to its
    # number of rows. Each later line is one row under its table's name:
    # {"Indicators": {...}}. A line, a table or a key of the first line that is
    # not known throws; a row's keys are for the project's tests
    # to check (Assert-TableShape). Pure.
    param([string]$Text, [int]$Format, [string]$Commit, [string[]]$TableNames)
    $serializer = New-PayloadSerializer
    $rowsOf = [System.Collections.Generic.Dictionary[string, System.Collections.Generic.List[object]]]::new()
    foreach ($name in $TableNames) { $rowsOf[$name] = [System.Collections.Generic.List[object]]::new() }
    $first = $null
    # A last line that is not ended is a line; what follows a last line feed is none.
    $lines = ($Text -replace '\n\z', '').Split("`n")
    for ($at = 0; $at -lt $lines.Length; $at++) {
        # The parser's own words would repeat the line.
        try {
            $object = $serializer.DeserializeObject($lines[$at])
            if ($object -isnot [System.Collections.IDictionary]) { throw 'no object' }
            $line = ConvertTo-TableRow -Object $object
        } catch { throw ('line {0} could not be read' -f ($at + 1)) }
        if ($at -eq 0) { $first = $line; Assert-RulesFirstLine -First $first -Format $Format -Commit $Commit -TableNames $TableNames; continue }
        if ($line.get_Count() -ne 1) { throw ('line {0} is not one row' -f ($at + 1)) }
        foreach ($pair in $line.GetEnumerator()) {
            if (-not $rowsOf.ContainsKey($pair.Key)) { throw ("line {0} is of no table this script knows:`n'{1}'" -f ($at + 1), $pair.Key) }
            $rowsOf[$pair.Key].Add($pair.Value)
        }
    }
    $tables = @{}
    foreach ($name in $TableNames) {
        if ($rowsOf[$name].Count -ne $first['Rows'][$name]) {
            throw ('rows of table {0}: {1}; its first line says {2}' -f $name, $rowsOf[$name].Count, $first['Rows'][$name])
        }
        $tables[$name] = $rowsOf[$name].ToArray()
    }
    return $tables
}

function Assert-RulesFirstLine {
    # Throws unless a rules file's first line is of this format, this point in
    # time and these tables. The format first: another has other keys. Pure.
    param([hashtable]$First, [int]$Format, [string]$Commit, [string[]]$TableNames)
    if ($First['Format'] -isnot [int] -or $First['Format'] -ne $Format) {
        throw ('its format is {0}; this script reads format {1}' -f $First['Format'], $Format)
    }
    if ($First['Commit'] -cne $Commit) { throw ("its knowledge base commit is '{0}';`nthis script's is '{1}'" -f $First['Commit'], $Commit) }
    foreach ($pair in $First.GetEnumerator()) {
        if ($pair.Key -cnotin 'What', 'Format', 'Commit', 'Rows') { throw ("its first line has a key not known: '{0}'" -f $pair.Key) }
    }
    $rows = $First['Rows']
    if ($rows -isnot [hashtable]) { $rows = @{} }
    foreach ($pair in $rows.GetEnumerator()) {
        if ($pair.Key -cnotin $TableNames) { throw ("its first line has a table not known: '{0}'" -f $pair.Key) }
    }
    foreach ($name in $TableNames) {
        if (-not $rows.ContainsKey($name)) { throw ("its first line has no table '{0}'" -f $name) }
    }
}

function ConvertTo-TableRow {
    # An object the JSON parser gave, as a literal of the script would give it:
    # each object in it a hashtable, whose keys mind no letter case (two that
    # differ in nothing else throw); each list, which the parser gives as an
    # object[] or an ArrayList, an object[]; any other value as it is. One loop
    # and no call of its own: there are tens of thousands of lists. Pure.
    param([System.Collections.IDictionary]$Object)
    $anyCase = [System.StringComparer]::OrdinalIgnoreCase
    $row = [hashtable]::new($Object, $anyCase)
    # What is still to be looked through: as the parser gave it, and as made.
    $given = [System.Collections.Generic.Stack[object]]::new()
    $made = [System.Collections.Generic.Stack[object]]::new()
    $given.Push($Object)
    $made.Push($row)
    while ($given.Count -gt 0) {
        $from = $given.Pop()
        $to = $made.Pop()
        if ($to -is [hashtable]) {
            # GetEnumerator, never .Keys: a member of that name would answer for it.
            foreach ($pair in $from.GetEnumerator()) {
                $item = $pair.Value
                if ($item -isnot [System.Collections.ICollection]) { continue }
                if ($item -is [System.Collections.IDictionary]) { $new = [hashtable]::new($item, $anyCase) } else { $new = [object[]]$item }
                $to[$pair.Key] = $new
                $given.Push($item)
                $made.Push($new)
            }
        } else {
            for ($i = 0; $i -lt $to.Length; $i++) {
                $item = $to[$i]
                if ($item -isnot [System.Collections.ICollection]) { continue }
                if ($item -is [System.Collections.IDictionary]) { $new = [hashtable]::new($item, $anyCase) } else { $new = [object[]]$item }
                $to[$i] = $new
                $given.Push($item)
                $made.Push($new)
            }
        }
    }
    return $row
}

function Assert-TableShape {
    # Throws, naming every problem, unless each table has its shape. A table
    # -LeftOut names must be defined; its shape is not checked. A run leaves out
    # the knowledge file's and the rules file's: each file is used only with the
    # SHA-256 the file list gives (Read-FileContent), so the project's tests,
    # which leave out none, have checked those very rows (ADR 0007).
    param([string[]]$LeftOut = @())
    $tables = Get-ShapeCheckedTable -Shapes $TableShapes
    $shapes = $TableShapes.Clone()
    foreach ($tableName in $LeftOut) {
        if ($tables.ContainsKey($tableName)) { $tables.Remove($tableName); $shapes.Remove($tableName) }
    }
    $problems = @(Get-TableShapeProblem -Tables $tables -Shapes $shapes)
    if ($problems.Count -gt 0) {
        # A row of the rules file is one of its lines, not one of the script's.
        $fromFile = @($RulesFileTables | Where-Object { @($problems -cmatch ('^table ' + $_ + '[ :]')).Count -gt 0 } | Sort-Object)
        if ($fromFile.Count -gt 0) { $problems += 'read from {0}: {1}' -f $RulesFile['Name'], ($fromFile -join ', ') }
        throw ((@('a table is not in its shape:') + $problems) -join "`n")
    }
}

function Get-ShapeCheckedTable {
    # Every table the shape check covers, name to value: each table -Shapes
    # names, and each one the knowledge file assigns, so that a table added
    # there without a shape is caught. A name with no variable is
    # left out, for the check to report.
    param([hashtable]$Shapes)
    $tableNames = @{}
    foreach ($tableName in (Get-KnowledgeTableName)) { $tableNames[$tableName] = $true }
    foreach ($tableName in $Shapes.Keys) { $tableNames[$tableName] = $true }
    $tables = @{}
    foreach ($tableName in $tableNames.Keys) {
        # Get-Variable looks from here outward through the calling scopes to
        # the one where CONFIG and MAIN defined the tables (the script's,
        # or a test's that dot-sourced it). The PSVariable is taken, not its
        # value, so that an array is not unrolled.
        $variable = Get-Variable -Name $tableName -ErrorAction SilentlyContinue
        if ($null -ne $variable) { $tables[$tableName] = $variable.Value }
    }
    return $tables
}

function Get-KnowledgeTableName {
    # The table each statement of the knowledge file assigns, in the file's
    # order, from the statements as read ($KnowledgeTables).
    foreach ($statement in $KnowledgeTables.Ast.EndBlock.Statements) { $statement.Left.VariablePath.UserPath }
}

function Get-TableShapeProblem {
    # The problems found in -Tables (name to value) against -Shapes (name to
    # @{ Form; Fields }, as $TableShapes), one line each naming the table,
    # the row and the field; nothing where every table has its shape.
    param([hashtable]$Tables, [hashtable]$Shapes)
    foreach ($tableName in ($Tables.Keys | Sort-Object)) {
        $table = $Tables[$tableName]
        $shape = $Shapes[$tableName]
        if ($null -eq $shape) {
            'table {0}: no shape in $TableShapes' -f $tableName
        } elseif ($shape['Form'] -eq 'hashtable') {
            if ($table -is [hashtable]) {
                Get-RowShapeProblem -Where ('table {0}' -f $tableName) -Row $table -Fields $shape['Fields']
            } else {
                'table {0}: a hashtable expected, found {1}' -f $tableName, (Get-TypeNameOfValue $table)
            }
        } elseif ($shape['Form'] -eq 'rows' -or $shape['Form'] -eq 'clause rows') {
            Get-TableRowProblem -TableName $tableName -Table $table -Fields $shape['Fields'] -StatesConditions ($shape['Form'] -eq 'clause rows')
        } elseif ($shape['Form'] -eq 'strings') {
            if (-not (Test-StringList -Value $table)) { 'table {0}: an array of strings expected' -f $tableName }
        } else {
            'table {0}: its shape''s Form is none of hashtable, rows, clause rows and strings' -f $tableName
        }
    }
    foreach ($tableName in ($Shapes.Keys | Sort-Object)) {
        if (-not $Tables.ContainsKey($tableName)) {
            'table {0}: in $TableShapes, but not defined' -f $tableName
        }
    }
}

function Get-RowShapeProblem {
    # The problems in a table that is one hashtable, against its fields.
    param([string]$Where, [hashtable]$Row, [hashtable]$Fields)
    foreach ($field in ($Fields.Keys | Sort-Object)) {
        if (-not $Row.ContainsKey($field)) {
            '{0} field {1}: missing' -f $Where, $field
        } elseif (-not (Test-FieldValue -Value $Row[$field] -FieldType $Fields[$field])) {
            $found = Get-TypeNameOfValue $Row[$field]
            if ($Fields[$field] -like 'one of: *' -and $Row[$field] -is [string]) { $found = "'{0}'" -f $Row[$field] }
            '{0} field {1}: {2} expected, found {3}' -f $Where, $field, $Fields[$field], $found
        }
    }
    foreach ($field in ($Row.Keys | Sort-Object)) {
        if (-not $Fields.ContainsKey($field)) {
            '{0} field {1}: not in the table''s shape' -f $Where, $field
        }
    }
}

function Get-TableRowProblem {
    # The problems in a table of rows against its fields, in one loop: a
    # function call a value is what a start's check cost. -StatesConditions:
    # whether the table may have a field of the type 'clauses', what the values
    # of a record must be, the one form every table that states conditions uses:
    #   Clauses   a list of clauses, each of which must hold; @() holds for
    #             every record
    #   a clause  a list of tests, one of which must hold. One clause of one
    #             test is written @(, @(@{ ... })): without the comma
    #             PowerShell takes the test itself for a clause, a problem here
    #   a test    @{ Field; Test; Values }, and Exact, Dashes or Escaped, each
    #             $true, where the test needs it
    param([string]$TableName, $Table, [hashtable]$Fields, [bool]$StatesConditions)
    if ($Table -isnot [array]) {
        'table {0}: an array of rows expected, found {1}' -f $TableName, (Get-TypeNameOfValue $Table)
        return
    }
    # Each word of Test, and how many Values it takes. A word of a test has
    # its case, and each has its opposite with not- before it.
    $valuesOf = [System.Collections.Generic.Dictionary[string, string]]::new()
    foreach ($word in 'equals', 'starts-with', 'ends-with', 'contains', 'contains-all', 'matches', 'in-network') { $valuesOf[$word] = 'some' }
    foreach ($word in 'equals-field', 'ends-with-field') { $valuesOf[$word] = 'one' }
    foreach ($word in 'exists', 'windows-own-sid', 'examined-host-account', 'examined-host-address') { $valuesOf[$word] = 'none' }
    foreach ($word in @($valuesOf.Keys)) { $valuesOf['not-' + $word] = $valuesOf[$word] }

    # Each field's name and type, in the order the problems are given.
    $names = @($Fields.Keys | Sort-Object)
    $types = @(foreach ($name in $names) {
        if ($Fields[$name] -like 'one of: *') { 'one of' }
        elseif ('string', 'string-or-null', 'integer', 'integer-or-null', 'boolean', 'string-list', 'string-table' -ccontains $Fields[$name]) { $Fields[$name] }
        elseif ($StatesConditions -and $Fields[$name] -ceq 'clauses') { 'clauses' }
        else { throw ('$TableShapes names a field type it does not define: ''{0}''' -f $Fields[$name]) }
    })
    $words = @(for ($i = 0; $i -lt $names.Count; $i++) {
        $allowed = [System.Collections.Generic.HashSet[string]]::new()
        if ($types[$i] -ceq 'one of') { foreach ($word in ($Fields[$names[$i]].Substring(8) -split ', ')) { $null = $allowed.Add($word) } }
        , $allowed
    })

    $rowNumber = 0
    foreach ($row in $Table) {
        $rowNumber++
        if ($row -isnot [hashtable]) {
            'table {0} row {1}: a hashtable expected, found {2}' -f $TableName, $rowNumber, (Get-TypeNameOfValue $row)
            continue
        }
        $held = 0
        for ($i = 0; $i -lt $names.Count; $i++) {
            $value = $row[$names[$i]]
            if ($null -eq $value -and -not $row.ContainsKey($names[$i])) {
                'table {0} row {1} field {2}: missing' -f $TableName, $rowNumber, $names[$i]
                continue
            }
            $held++
            $type = $types[$i]
            if ($type -ceq 'string') { $right = $value -is [string] }
            elseif ($type -ceq 'one of') { $right = $value -is [string] -and $words[$i].Contains($value) }
            elseif ($type -ceq 'string-or-null') { $right = $null -eq $value -or $value -is [string] }
            elseif ($type -ceq 'integer') { $right = $value -is [int] -or $value -is [long] }
            elseif ($type -ceq 'integer-or-null') { $right = $null -eq $value -or $value -is [int] -or $value -is [long] }
            elseif ($type -ceq 'boolean') { $right = $value -is [bool] }
            elseif ($type -ceq 'string-table') { $right = Test-StringTable -Value $value }
            else {
                $right = $value -is [array]
                if ($right -and $type -ceq 'string-list') { foreach ($item in $value) { if ($item -isnot [string]) { $right = $false } } }
            }
            if (-not $right) {
                $found = Get-TypeNameOfValue $value
                if ($type -ceq 'one of' -and $value -is [string]) { $found = "'" + $value + "'" }
                'table {0} row {1} field {2}: {3} expected, found {4}' -f $TableName, $rowNumber, $names[$i], $Fields[$names[$i]], $found
                continue
            }
            if ($type -cne 'clauses') { continue }

            $clauseNumber = 0
            foreach ($clause in $value) {
                $clauseNumber++
                if ($clause -isnot [array] -or $clause.Count -eq 0) {
                    'table {0} row {1} clause {2}: a list of tests expected' -f $TableName, $rowNumber, $clauseNumber
                    continue
                }
                foreach ($test in $clause) {
                    if ($test -isnot [hashtable]) {
                        'table {0} row {1} clause {2}: a test expected, found {3}' -f $TableName, $rowNumber, $clauseNumber, (Get-TypeNameOfValue $test)
                        continue
                    }
                    $word = $test['Test']
                    $needs = ''
                    if ($null -ne $word -and $word -isnot [string]) {
                        'table {0} row {1} clause {2} key Test: string expected, found {3}' -f $TableName, $rowNumber, $clauseNumber, (Get-TypeNameOfValue $word)
                    } elseif (-not $valuesOf.TryGetValue([string]$word, [ref]$needs)) { 'table {0} row {1} clause {2}: no test ''{3}''' -f $TableName, $rowNumber, $clauseNumber, $word }
                    foreach ($key in $test.Keys) {
                        $what = ''
                        if ($key -ceq 'Exact' -or $key -ceq 'Dashes' -or $key -ceq 'Escaped') {
                            if ($test[$key] -isnot [bool]) { $what = 'boolean expected, found ' + (Get-TypeNameOfValue $test[$key]) }
                        } elseif ($key -cne 'Field' -and $key -cne 'Test' -and $key -cne 'Values') { $what = 'not one of a test' }
                        if ($what -cne '') { 'table {0} row {1} clause {2} key {3}: {4}' -f $TableName, $rowNumber, $clauseNumber, $key, $what }
                    }
                    if ($test['Field'] -isnot [string] -or $test['Field'] -ceq '') {
                        'table {0} row {1} clause {2} key Field: a field''s name expected' -f $TableName, $rowNumber, $clauseNumber
                    }
                    $values = $test['Values']
                    $what = ''
                    if ($values -is [array]) { foreach ($item in $values) { if ($item -isnot [string]) { $what = 'string-list expected, found ' + (Get-TypeNameOfValue $values) } } }
                    else { $what = 'string-list expected, found ' + (Get-TypeNameOfValue $values) }
                    if ($what -ceq '') {
                        if ($needs -ceq 'some' -and $values.Count -eq 0) { $what = "'" + $word + "' needs a value" }
                        elseif ($needs -ceq 'none' -and $values.Count -gt 0) { $what = "'" + $word + "' takes no value" }
                        elseif ($needs -ceq 'one' -and ($values.Count -ne 1 -or $values[0] -ceq '')) { $what = "'" + $word + "' takes one field" }
                    }
                    if ($what -cne '') { 'table {0} row {1} clause {2} key Values: {3}' -f $TableName, $rowNumber, $clauseNumber, $what }
                }
            }
        }
        # As many fields as are known to be there are all the row has. Never
        # .Count: a field of that name would answer for it.
        if ($held -ne $row.get_Count()) {
            foreach ($key in ($row.Keys | Sort-Object)) {
                if (-not $Fields.ContainsKey($key)) { 'table {0} row {1} field {2}: not in the table''s shape' -f $TableName, $rowNumber, $key }
            }
        }
    }
}

function Test-FieldValue {
    # Whether a value is of a field type of $TableShapes.
    param($Value, [string]$FieldType)
    if ($FieldType -eq 'string') { return ($Value -is [string]) }
    if ($FieldType -eq 'string-or-null') { return ($null -eq $Value -or $Value -is [string]) }
    if ($FieldType -eq 'integer') { return ($Value -is [int] -or $Value -is [long]) }
    if ($FieldType -eq 'integer-or-null') { return ($null -eq $Value -or $Value -is [int] -or $Value -is [long]) }
    if ($FieldType -eq 'boolean') { return ($Value -is [bool]) }
    if ($FieldType -eq 'string-list') { return (Test-StringList -Value $Value) }
    if ($FieldType -eq 'string-table') { return (Test-StringTable -Value $Value) }
    if ($FieldType -like 'one of: *') {
        return ($Value -is [string] -and ($FieldType.Substring(8) -split ', ') -ccontains $Value)
    }
    throw ('$TableShapes names a field type it does not define: ''{0}''' -f $FieldType)
}

function Test-StringList {
    # Whether a value is an array of strings alone; an empty one is.
    param($Value)
    if ($Value -isnot [array]) { return $false }
    foreach ($item in $Value) { if ($item -isnot [string]) { return $false } }
    return $true
}

function Test-StringTable {
    # Whether a value is a hashtable of strings to strings alone; an empty one is.
    param($Value)
    if ($Value -isnot [hashtable]) { return $false }
    foreach ($pair in $Value.GetEnumerator()) { if ($pair.Key -isnot [string] -or $pair.Value -isnot [string]) { return $false } }
    return $true
}

function Get-TypeNameOfValue {
    param($Value)
    if ($null -eq $Value) { return '$null' }
    return $Value.GetType().Name
}
