# SPDX-License-Identifier: 0BSD
# Copyright (C) 2026 by outis
#
# Functions of noctuary, read by noctuary.ps1; not a script to run.

# Stage 2 turns the event records the reader hands on into the timeline's
# rows: event records, then occurrences (one action's records), then rows.
# The forms every step shares are the classes src\KeptRecord.cs,
# src\Occurrence.cs, src\Row.cs and src\RowMatch.cs, made here and nowhere else,
# but for an event's kept record (src\EventRecordKinds.cs);
# each class gives its fields, their types and the piece that writes each. A
# step writes its own fields alone. In PowerShell each reads and is written as
# a hashtable is (src\FieldsByName.cs).

# Every empty list a step gives a record or a row is this one object, or for a
# list of texts $NoStrings. A step replaces a list, never changes one in place.
$NoObjects = [object[]]@()

# The other values of an event in a line of EvtxECmd's ($ToolOutputKeys), by
# key, for telling a record
# that two files hold: two records of two files with the same Computer, Channel,
# EventRecordId and TimeCreated are one read twice where each of these is the
# same too, and two where one differs (the knowledge base, inferred
# from the copies and exports read). Not among them: RecordNumber,
# ChunkNumber, ExtraDataOffset, HiddenRecord, Recovered and SourceFile, which
# say where the record lay, and the keys a map makes from the payload.
$EventRecordValues = @('Provider', 'EventId', 'Level', 'Keywords', 'ProcessId', 'ThreadId', 'UserId', 'Payload', 'RenderingInfo')

# From how many seconds on a step back of the clock puts a caveat on the rows
# that so stand too late (Invoke-SetBackCaveat). At an hour a row is far enough
# from its place to mislead; one server's clock was set back by 1 to 20 minutes
# about 100 times, which would put it on rows that are not (our own choice).
$LeastSetBackSeconds = 3600

function New-KeptRecord {
    # One record as stage 2 keeps it, made once from the reader's
    # (New-ToolRecord), which is then let go; an event's is made in the same form
    # by src\EventRecordKinds.cs. All by 2-row-values/reading bar the last three.
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '',
        Justification = 'Makes an object in memory; changes nothing outside it.')]
    param(
        [int]$Id, [string[]]$Kinds, [System.Collections.Generic.Dictionary[string, object]]$Fields,
        $Time = $null, [string]$TimeText = '', [string]$TimeField = 'TimeCreated', [string]$TimeLabel = 'EvtxECmd TimeCreated',
        [int]$EventId = -1, [long]$RecordNumber = -1,
        [hashtable]$File, [string]$SourceKey = '', [string]$OutputFile = '', [long]$Line, [string]$Recovered = '', [string]$Placement = '',
        [string]$Caveat = '', [bool]$Unasked = $false
    )
    if ($null -eq $Fields) { $Fields = New-Object 'System.Collections.Generic.Dictionary[string, object]' }
    # A loose file is taken to be the examined host's own.
    $installation = 'current'
    if ($null -ne $File -and $File['Installation'] -ceq 'previous') { $installation = 'previous' }
    $record = $CompiledHelperTypes['KeptRecord']::new()
    $record['Id'] = $Id
    $record['Kinds'] = $Kinds
    $record['Fields'] = $Fields
    $record['Time'] = $Time
    $record['TimeText'] = $TimeText
    $record['TimeField'] = $TimeField
    $record['TimeLabel'] = $TimeLabel
    $record['EventId'] = $EventId
    $record['RecordNumber'] = $RecordNumber
    $record['File'] = $File
    $record['SourceKey'] = $SourceKey
    $record['Installation'] = $installation
    $record['OutputFile'] = $OutputFile
    $record['Line'] = $Line
    $record['Recovered'] = $Recovered
    $record['Caveat'] = $Caveat
    $record['Unasked'] = $Unasked
    $record['Placement'] = $Placement
    return $record
}

function New-Row {
    # One row of the timeline. The three given are never empty.
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '',
        Justification = 'Makes an object in memory; changes nothing outside it.')]
    param([string[]]$Actions, [object[]]$Records, [object[]]$Traces)
    $row = $CompiledHelperTypes['Row']::new()
    $row['Actions'] = $Actions
    $row['Records'] = $Records
    $row['Traces'] = $Traces
    return $row
}

function New-Match {
    # What a row says of one indicator, case indicator or condition over
    # several actions that it met.
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '',
        Justification = 'Makes an object in memory; changes nothing outside it.')]
    param([string]$Name, [string]$Indicator, [string]$Behaviour, [string]$Criticality, [string[]]$Techniques = @(), [bool]$OfLaunch = $false)
    $match = $CompiledHelperTypes['RowMatch']::new()
    $match['Name'] = $Name
    $match['Indicator'] = $Indicator
    $match['Behaviour'] = $Behaviour
    $match['Criticality'] = $Criticality
    $match['Techniques'] = $Techniques
    $match['OfLaunch'] = $OfLaunch
    return $match
}

function New-HostSpan {
    # An active window or a running period. By 2-active-windows/windows.
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '',
        Justification = 'Makes a hashtable in memory; changes nothing outside it.')]
    param([ValidateSet('active window', 'running period')][string]$Kind)
    return @{
        Name         = ''        # string: 'W1' on for an active window, once numbered; '' for a running period
        Kind         = $Kind     # string: 'active window' or 'running period'
        Account      = ''        # string: its logon session's; '' for a running period
        Session      = $null     # hashtable or $null: its logon session; $null for a running period
        StartTicks   = [long]-1  # long: the places it runs between, both ends in; once made never -1
        EndTicks     = [long]-1
        Start        = $null     # @{ Time; KnownUtc; Label } (Get-RecordTime's form): the time of the action at that end;
        End          = $null     # $null where no action is there, and the span runs from or to the input's own end
        StartBecause = ''        # string: 'logon', 'logoff' or a word of $WindowEdges' Because; '' where nothing shows it
        EndBecause   = ''
        StartKnown   = $false    # bool: whether the end is recorded; where not, its row gets a caveat
        EndKnown     = $false
        EndNotTold   = $false    # bool: whether its logon session may have ended before the host's stop, or the input's end, that closed it
        StartOutside = $false    # bool: whether StartRecord, or EndRecord, is outside the date window
        EndOutside   = $false
        StartRecord  = $null     # hashtable or $null: the event record behind Start, the one its time is of; $null where Start is
        EndRecord    = $null
        LogonRow     = $null     # hashtable or $null: its logon session's
    }
}

function Get-RowValue {
    # Each distinct value a row holds of one field of one kind of record: a
    # List[object] of @{ Value; Record; Via }, the row's own records first
    # (Via ''), then those of the cross-references that bring the field.
    # Empty where none holds it; a field written empty gives ''. Values that
    # differ in case are two. Of the field '@Via', which no record has: the Via
    # of each record of that kind the row took in. Pure. ::new(), since New-Object is over a
    # hundred times slower and this runs several times a row.
    param([hashtable]$Row, [string]$RecordKind, [string]$Field)
    $values = [System.Collections.Generic.List[object]]::new()
    $seen = [System.Collections.Generic.HashSet[string]]::new()
    foreach ($record in $Row['Records']) {
        if ($record['Kinds'] -cnotcontains $RecordKind -or -not $record['Fields'].ContainsKey($Field)) { continue }
        foreach ($value in $record['Fields'][$Field]) {
            if ($seen.Add($value)) { $values.Add(@{ Value = $value; Record = $record; Via = '' }) }
        }
    }
    foreach ($reference in $Row['CrossReferences']) {
        $record = $reference['Record']
        if ($Field -ceq '@Via' -and $reference['TakenIn'] -and $record['Kinds'] -ccontains $RecordKind) { $values.Add(@{ Value = $reference['Via']; Record = $record; Via = $reference['Via'] }) }
        if ($reference['Brings'] -cnotcontains $Field) { continue }
        if ($record['Kinds'] -cnotcontains $RecordKind -or -not $record['Fields'].ContainsKey($Field)) { continue }
        foreach ($value in $record['Fields'][$Field]) {
            if ($seen.Add($value)) { $values.Add(@{ Value = $value; Record = $record; Via = $reference['Via'] }) }
        }
    }
    return ,$values
}

function Add-RowCaveat {
    # Puts one caveat on a row, once: the one way Caveats is written.
    param([hashtable]$Row, [string]$Caveat)
    if ($Row['Caveats'] -cnotcontains $Caveat) { $Row['Caveats'] = [string[]]($Row['Caveats'] + $Caveat) }
}

# Stage 2: 2-row-values/reading

function Add-DataPart {
    # The values that one text of a record holds, each put with its fields
    # under a name of its own; the text stays, and where no value of it is left
    # without a name the record has the field DataAllNamed too, with no value:
    # Details leaves that text out. -Parts: a row of $DataParts. Nothing is
    # added where the text does not parse whole, where it does so in two ways,
    # or where the record has a field of such a name.
    param($Fields, [hashtable]$Parts)
    if (-not $Fields.ContainsKey($Parts['Field']) -or $Fields[$Parts['Field']] -isnot [string]) { return }
    $text = $Fields[$Parts['Field']]
    $found = [System.Collections.Generic.List[object]]::new() # @(name, value)
    $isAllNamed = $true
    if ($Parts['Names'].Count -gt 0) {
        $from = [System.Collections.Generic.List[int]]::new()
        foreach ($name in $Parts['Names']) {
            $pair = "`t" + $name + '='
            $at = $text.IndexOf($pair, [System.StringComparison]::Ordinal)
            if ($at -lt 0 -or $text.IndexOf($pair, $at + 1, [System.StringComparison]::Ordinal) -ge 0) { return }
            if ($from.Count -gt 0 -and $at -lt $from[$from.Count - 1]) { return }
            $from.Add($at)
        }
        $breaks = [char[]]"`r`n"
        for ($i = 0; $i -lt $from.Count; $i++) {
            # A value's own line breaks at its end cannot be told from those the
            # text puts between its pairs: neither is kept.
            $end = $text.Length
            if ($i + 1 -lt $from.Count) { $end = $from[$i + 1] }
            $start = $from[$i] + $Parts['Names'][$i].Length + 2
            $found.Add(@($Parts['Names'][$i], $text.Substring($start, $end - $start).TrimEnd($breaks)))
        }
        $ahead = $text.Substring(0, $from[0])
        if ($Parts['After'] -cne '') {
            # What stands before the pairs says where the last one's value ends.
            if (-not $ahead.EndsWith(', ', [System.StringComparison]::Ordinal)) { return }
            $value = $ahead.Substring(0, $ahead.Length - 2).TrimEnd($breaks)
            $last = $found[$found.Count - 1]
            if (-not $last[1].StartsWith($value, [System.StringComparison]::Ordinal)) { return }
            $rest = $last[1].Substring($value.Length).TrimStart($breaks)
            if (-not $rest.StartsWith(', ', [System.StringComparison]::Ordinal)) { return }
            $last[1] = $value
            $found.Add(@($Parts['After'], $rest.Substring(2)))
        } elseif (-not [string]::Equals($ahead, ($found[0][1] + ', ' + $found[1][1] + ', '), [StringComparison]::Ordinal)) { return }
    } else {
        # Read from either end, a text of one meaning gives the same values; the
        # first form that does so is the text's.
        $options = [System.Text.RegularExpressions.RegexOptions]'CultureInvariant, Singleline'
        $limit = [TimeSpan]::FromMilliseconds($PatternTimeLimit)
        foreach ($pattern in $Parts['Patterns']) {
            $found.Clear()
            try {
                $match = [regex]::Match($text, $pattern, $options, $limit)
                if (-not $match.Success) { continue }
                $other = [regex]::Match($text, $pattern, ($options -bor [System.Text.RegularExpressions.RegexOptions]::RightToLeft), $limit)
            } catch [System.Text.RegularExpressions.RegexMatchTimeoutException] { continue }
            $isAllNamed = -not $match.Groups['Rest'].Success
            $isOneWay = $true
            foreach ($name in [regex]::new($pattern).GetGroupNames()) {
                if ($name -ceq '0' -or $name -ceq 'Rest') { continue }
                if (-not $match.Groups[$name].Success -and -not $other.Groups[$name].Success) { continue }
                if (-not [string]::Equals($match.Groups[$name].Value, $other.Groups[$name].Value, [StringComparison]::Ordinal)) { $isOneWay = $false; break }
                $found.Add(@($name, $match.Groups[$name].Value))
            }
            if ($isOneWay) { break }
            $found.Clear()
        }
        if ($found.Count -eq 0) { return }
    }
    foreach ($pair in $found) { if ($Fields.ContainsKey($pair[0])) { return } }
    foreach ($pair in $found) { $Fields[$pair[0]] = $pair[1] }
    if ($isAllNamed) { $Fields['DataAllNamed'] = '' }
}

function Add-HangKind {
    # The kinds of a hang (Application Hang 1002) from its record's Binary, as
    # the values of HangType: UTF-16 text, a null character after each and one
    # more at the end (the knowledge base's, inferred). The first is the
    # record's own HangType, which one of Windows 10 1507 to 1803 lacks. Binary
    # then says no more and goes; one of another form, or whose first kind is
    # not the record's, stays, and HangType as it was.
    param($Fields)
    if (-not $Fields.ContainsKey('Binary')) { return }
    $bytes = ConvertFrom-HexText ([string]$Fields['Binary'])
    if ($null -eq $bytes) { return }
    # Refused, not replaced, where the bytes are no UTF-16.
    try { $text = [System.Text.UnicodeEncoding]::new($false, $false, $true).GetString($bytes) } catch [System.Text.DecoderFallbackException] { return }
    if ($text -cnotmatch '\A(?:\P{Cc}+\0)+\0\z') { return }
    $kinds = $text.Substring(0, $text.Length - 2).Split([char]0)
    if ($Fields.ContainsKey('HangType') -and -not [string]::Equals($Fields['HangType'], $kinds[0], [StringComparison]::Ordinal)) { return }
    $Fields['HangType'] = $kinds
    $null = $Fields.Remove('Binary')
}

function Set-FailedActionName {
    # The task's name and the action's name of an action that failed (Task
    # Scheduler 202), each in its own field: Windows Server 2012 R2 writes the
    # two in each other's (the knowledge base's). A task's name begins with \,
    # the root of the tasks' folders; where not exactly one of the two does,
    # both stay as they were.
    param($Fields)
    if (-not $Fields.ContainsKey('TaskName') -or -not $Fields.ContainsKey('ActionName')) { return }
    $task = [string]$Fields['TaskName']
    $action = [string]$Fields['ActionName']
    if ($task.StartsWith('\', [StringComparison]::Ordinal) -or -not $action.StartsWith('\', [StringComparison]::Ordinal)) { return }
    $Fields['TaskName'] = $action
    $Fields['ActionName'] = $task
}

function Set-SmbServer {
    # The other host of an access over SMB that failed (SMBClient 30803,
    # 31010), in the forms $FieldRoles gives. An address held as the bytes of a
    # socket address becomes its text: the family, the port, then the address,
    # of IPv6 four bytes later (the knowledge base's, inferred); bytes of
    # another form stay. The server's name goes into the field OtherServer:
    # that of the share, \SERVER\SHARE, or the one given, where that is not the
    # address itself.
    param($Fields)
    $address = ''
    foreach ($field in 'RemoteAddress', 'Address') {
        if (-not $Fields.ContainsKey($field)) { continue }
        $bytes = ConvertFrom-HexText ([string]$Fields[$field])
        if ($null -eq $bytes) { continue }
        $family = [BitConverter]::ToString($bytes, 0, [Math]::Min(2, $bytes.Length))
        if ($family -ceq '02-00' -and $bytes.Length -ge 8) { $held = $bytes[4..7] }
        elseif ($family -ceq '17-00' -and $bytes.Length -ge 24) { $held = $bytes[8..23] }
        else { continue }
        $address = [System.Net.IPAddress]::new([byte[]]$held).ToString()
        $Fields[$field] = $address
    }
    if ($Fields.ContainsKey('ServerName') -and [string]$Fields['ServerName'] -cne $address) { $Fields['OtherServer'] = $Fields['ServerName'] }
    if ($Fields.ContainsKey('ShareName') -and [string]$Fields['ShareName'] -cmatch '\A\\([^\\]+)\\') { $Fields['OtherServer'] = $Matches[1] }
}

function Set-RemovedHistoryTime {
    # Up to when Defender removed its history (Defender 1013, Timestamp), in
    # UTC where the text has no zone: month/day/year in the host's local time,
    # at the offset in force when the record was written (the knowledge base's,
    # inferred); the text stays as the field TimestampAsWritten. It is so read
    # only where that puts it $RemovedHistoryAge before the record, which also
    # shows that the host's zone was this one then; else it stays as it is, and
    # the record says so. -ExaminedHost: src\ExaminedHost.cs. -KnownUtc: the
    # record's own time is.
    param([hashtable]$Record, $ExaminedHost, [bool]$KnownUtc)
    $text = [string]$Record['Fields']['Timestamp']
    if ($text.Length -eq 0 -or $text.EndsWith('Z', [StringComparison]::Ordinal)) { return }
    $invariant = [System.Globalization.CultureInfo]::InvariantCulture
    $time = [DateTime]::MinValue
    $written = $null
    if ($null -ne $Record['Time']) { $written = $ExaminedHost.FindLocalTime($Record['Time'], $KnownUtc) }
    if ($null -ne $written -and [DateTime]::TryParseExact($text, 'M/d/yyyy h:mm:ss tt', $invariant, [System.Globalization.DateTimeStyles]::None, [ref]$time)) {
        $time -= [DateTimeOffset]::Parse($written, $invariant).Offset
        if (($Record['Time'] - $time - $RemovedHistoryAge).Duration() -le $RemovedHistoryAgeWithin) {
            $Record['Fields']['TimestampAsWritten'] = $text
            $Record['Fields']['Timestamp'] = $time.ToString('yyyy-MM-ddTHH:mm:ssZ', $invariant)
            return
        }
    }
    $Record['Caveat'] = 'time: the Timestamp given is of unknown zone'
}

function Add-ClockStep {
    # By how much and which way a record says the host's clock was set, as its
    # field ClockStep; none where either time cannot be read. -ClockField: a
    # row of $ClockFields. The two are of one record and one zone, so their
    # difference holds whatever that zone is.
    param([hashtable]$Record, [hashtable]$ClockField)
    $noUtcFields = [System.Collections.Generic.HashSet[string]]::new()
    $times = foreach ($field in $ClockField['Before'], $ClockField['After']) {
        if (-not $Record['Fields'].ContainsKey($field)) { return }
        $read = Get-RecordTime -Record $Record -RecordKind $ClockField['RecordKind'] -Field $field -UtcFields $noUtcFields
        if ($null -eq $read['Time']) { return }
        $read['Time']
    }
    $ticks = $times[1].Ticks - $times[0].Ticks
    if ($ticks -eq 0) { $text = 'clock not moved' }
    else {
        $text = $(if ($ticks -gt 0) { 'set forward by ' } else { 'set back by ' })
        $size = [TimeSpan]::FromTicks([Math]::Abs($ticks))
        if ($size.Days -gt 0) { $text += '{0} {1} ' -f $size.Days, $(if ($size.Days -eq 1) { 'day' } else { 'days' }) }
        if ($size.Ticks -lt [TimeSpan]::TicksPerMillisecond) { $text += 'less than 1 ms' }
        else { $text += $size.ToString('hh\:mm\:ss\.fff', [System.Globalization.CultureInfo]::InvariantCulture) }
    }
    $Record['Fields']['ClockStep'] = $text
}

function New-KindIndex {
    # The kinds of event record by their event, as src\KindIndex.cs gives a
    # record its kinds: those of $RecordKinds, each with its rows of
    # $RecordKindTests (src\FieldTest.cs). Pure.
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '',
        Justification = 'Makes an object in memory; changes nothing outside it.')]
    param([object[]]$RecordKinds, [object[]]$RecordKindTests)
    $testsByKind = Group-TableRow -Rows $RecordKindTests -Field 'RecordKind'
    $index = $CompiledHelperTypes['KindIndex']::new()
    foreach ($row in $RecordKinds) {
        $tests = $NoObjects
        if ($testsByKind.ContainsKey($row['Name'])) {
            $tests = @(foreach ($test in $testsByKind[$row['Name']]) {
                    $CompiledHelperTypes['FieldTest']::new($test['Field'], $test['Test'], [string[]]$test['Values'], $test['AnyCase'])
                })
        }
        $index.Add($row['Provider'], $row['EventId'], $row['Name'], $tests)
    }
    return $index
}

function Get-HostKindTest {
    # The rows of $RecordKindTests (-Tests) for a host whose Windows folder is
    # -WindowsFolder and whose two Program Files folders are -ProgramFiles and
    # -ProgramFilesX86, '' where not known (ConvertTo-HostTest). Pure.
    param([object[]]$Tests, [string]$WindowsFolder, [string]$ProgramFiles = '', [string]$ProgramFilesX86 = '')
    return , [object[]]@(foreach ($test in $Tests) { ConvertTo-HostTest -Test $test -WindowsFolder $WindowsFolder -ProgramFiles $ProgramFiles -ProgramFilesX86 $ProgramFilesX86 -UnknownMatchesNothing })
}

function ConvertTo-IpAddress {
    # The address a text writes, or $null where it writes none: what .NET
    # takes as one and that holds a ':' or three '.', so that 1234 is none. An
    # IPv4 address written as IPv6 (::ffff:127.0.0.1) is given as the IPv4
    # one, so that it is a loopback or multicast address where that one is.
    param([string]$Text)
    $address = $null
    if (-not ($Text.Contains(':') -or $Text.Split('.').Length -eq 4)) { return $null }
    if (-not [System.Net.IPAddress]::TryParse($Text, [ref]$address)) { return $null }
    if ($address.IsIPv4MappedToIPv6) { return $address.MapToIPv4() }
    return $address
}

function Test-FieldCondition {
    # Whether a record's field meets one test of $RecordKindTests. A field the
    # record left out meets not-exists and fails every other test; a repeated
    # field's every text has to meet it. Texts compare by their characters:
    # exactly, or with -AnyCase a capital and its small letter alike.
    # equals-field and not-equals-field compare with the text of another field
    # of the record, the one -Values names, and both fail where the record left
    # that out or has it more than once. An event record is given its kinds by
    # the same rule in src\FieldTest.cs. Pure.
    param($Fields, [string]$Field, [string]$Test, [string[]]$Values, [bool]$AnyCase)
    $comparison = if ($AnyCase) { [System.StringComparison]::OrdinalIgnoreCase } else { [System.StringComparison]::Ordinal }
    if ($Test -ceq 'not-exists') { return -not $Fields.ContainsKey($Field) }
    if (-not $Fields.ContainsKey($Field)) { return $false }
    $comparedWith = $Values
    if ($Test -cin 'equals-field', 'not-equals-field') {
        if (-not $Fields.ContainsKey($Values[0]) -or $Fields[$Values[0]] -isnot [string]) { return $false }
        $comparedWith = [string[]]@($Fields[$Values[0]])
    }
    foreach ($text in $Fields[$Field]) {
        if ($Test -clike 'is-*') {
            $address = ConvertTo-IpAddress -Text $text
        } else {
            $found = $false
            foreach ($value in $comparedWith) {
                $found = $found -or $(switch ($Test) {
                    { $_ -in 'starts-with', 'not-starts-with' } { $text.StartsWith($value, $comparison) }
                    { $_ -in 'ends-with', 'not-ends-with' } { $text.EndsWith($value, $comparison) }
                    'contains' { $text.IndexOf($value, $comparison) -ge 0 }
                    'matches' { [regex]::IsMatch($text, $value, [System.Text.RegularExpressions.RegexOptions]$(if ($AnyCase) { 'CultureInvariant, IgnoreCase' } else { 'CultureInvariant' })) }
                    # equals, equals-field, not-equals-field, in, not-in. Not -eq, which passes over some characters.
                    default { [string]::Equals($text, $value, $comparison) }
                })
            }
        }
        $met = switch -CaseSensitive ($Test) {
            'is-address' { $null -ne $address }
            'is-not-address' { $null -eq $address }
            'is-not-loopback' { $null -ne $address -and -not [System.Net.IPAddress]::IsLoopback($address) }
            'is-not-multicast' {
                # IPv4's multicast addresses are 224.0.0.0 to 239.255.255.255.
                $null -ne $address -and -not ($address.IsIPv6Multicast -or ($address.AddressFamily -eq 'InterNetwork' -and
                        $address.GetAddressBytes()[0] -ge 224 -and $address.GetAddressBytes()[0] -le 239))
            }
            { $_ -cin 'not-in', 'not-equals-field', 'not-starts-with', 'not-ends-with' } { -not $found }
            default { $found } # equals, equals-field, in, starts-with, ends-with, contains, matches
        }
        if (-not $met) { return $false }
    }
    return $true
}

function Test-HeldOnRelease {
    # Whether what is held on these releases is held on the host's: it is one
    # of them, or, the host's release not determined (''), every release a run
    # can read is.
    param([string[]]$Releases, [string]$Release, [string[]]$ReadableReleases)
    if ($Release -cne '') { return ($Releases -ccontains $Release) }
    foreach ($readable in $ReadableReleases) {
        if ($Releases -cnotcontains $readable) { return $false }
    }
    return $true
}
function Get-UtcField {
    # The times known to be UTC on the host's release: a HashSet of
    # '<own kind>|<field>', '|TimeCreated' for that one. A field's rows of
    # $TimeFields name its releases together; a 'not held' one and one 'by its
    # text' name none.
    # -Between: the two releases around the build of a host whose release is not
    # known by name (Get-ReleaseNeighbour), or none: a field that both hold.
    # Pure.
    param([object[]]$TimeFields, [string]$Release, [string[]]$ReadableReleases, [string[]]$Between = @())
    $asked = $ReadableReleases
    if ($null -ne $Between -and $Between.Count -gt 0) { $asked = $Between }
    $releasesByField = New-Object 'System.Collections.Generic.Dictionary[string, System.Collections.Generic.List[string]]'
    foreach ($row in $TimeFields) {
        if ($row['Verdict'] -cin 'not held', 'by its text') { continue }
        $key = $row['RecordKind'] + '|' + $row['Field']
        if (-not $releasesByField.ContainsKey($key)) { $releasesByField[$key] = New-Object 'System.Collections.Generic.List[string]' }
        $releasesByField[$key].AddRange([string[]]$row['Releases'])
    }
    $utcFields = New-Object 'System.Collections.Generic.HashSet[string]'
    foreach ($field in $releasesByField.GetEnumerator()) {
        if (Test-HeldOnRelease -Releases $field.Value.ToArray() -Release $Release -ReadableReleases $asked) {
            $null = $utcFields.Add($field.Key)
        }
    }
    return ,$utcFields
}

function Get-HeldTrace {
    # The rows of $ActionTraces that stand on the host: those held on every
    # release (no Releases), and those held on the host's; those of a host that
    # is no domain controller only where its release or its role tells that it
    # is none. -HostRoles: every role it may have. Pure.
    param([object[]]$Traces, [string]$Release, [string[]]$ReadableReleases, [string[]]$HostRoles = @())
    $isNoController = (Test-ClientRelease -Release $Release) -or ($HostRoles.Count -gt 0 -and $HostRoles -cnotcontains 'domain controller')
    $held = New-Object 'System.Collections.Generic.List[object]'
    foreach ($trace in $Traces) {
        if ($trace['Side'] -ceq 'no domain controller' -and -not $isNoController) { continue }
        if ($trace['Releases'].Count -eq 0 -or
            (Test-HeldOnRelease -Releases $trace['Releases'] -Release $Release -ReadableReleases $ReadableReleases)) {
            $held.Add($trace)
        }
    }
    return ,$held
}

function Get-RecordPlacement {
    # Where a record falls against the date window, by the time a row made
    # from it alone is sorted by (ADR 0004): the TimeField of its foundational
    # trace, a narrower kind's before its event's own; its own time where there
    # is none, or the field gives no time. One that shows a period is placed by
    # the whole of it. '' with no date window. -Traces:
    # the held traces by RecordKind. An event record is placed by the same rule
    # in src\EventRecordKinds.cs. Pure.
    param([hashtable]$Record, $Traces, $UtcFields, [hashtable]$DateWindow)
    if ($null -eq $DateWindow) { return '' }
    if ($null -ne $Record['PeriodEnd']) {
        $period = Get-RecordPeriod -Record $Record
        return Get-PeriodPlacement -Start $period['Start'] -End $period['End'] -KnownUtc $period['KnownUtc'] -DateWindow $DateWindow
    }
    $field = $Record['TimeField']
    foreach ($kind in $Record['Kinds']) {
        if (-not $Traces.ContainsKey($kind)) { continue }
        foreach ($trace in $Traces[$kind]) {
            if ($trace['Part'] -ceq 'foundational' -and $trace['TimeField'] -cne '') { $field = $trace['TimeField'] }
        }
    }
    $time = Get-RecordTime -Record $Record -RecordKind $Record['Kinds'][0] -Field $field -UtcFields $UtcFields
    if ($null -eq $time['Time'] -and $field -cne $Record['TimeField']) {
        $time = Get-RecordTime -Record $Record -RecordKind $Record['Kinds'][0] -Field $Record['TimeField'] -UtcFields $UtcFields
    }
    if ($null -eq $time['Time']) { return 'NoTime' }
    return Get-DateWindowPlacement -Time $time['Time'] -TimeKnownUtc $time['KnownUtc'] -DateWindow $DateWindow
}

function Get-PlacingField {
    # Each kind of record to the time field of its foundational trace, by which
    # Get-RecordPlacement places a record of it; no key for a kind with none.
    # Dictionary[string, string]. -Traces: the held traces. Pure.
    param([object[]]$Traces)
    $placingFields = [System.Collections.Generic.Dictionary[string, string]]::new()
    foreach ($trace in $Traces) {
        if ($trace['Part'] -ceq 'foundational' -and $trace['TimeField'] -cne '') { $placingFields[$trace['RecordKind']] = $trace['TimeField'] }
    }
    return ,$placingFields
}

function Find-LooseSystemLog {
    # The host's own System log in an input with no collection, whose files
    # are all taken as one host's (ADR 0002): its record in
    # $Run.FilesToRead, or $null. With no path on the host to tell it by, a
    # System log is a file whose records all name that channel, whatever the
    # file's name; not one archived, by its name (inferred), as in
    # Get-SystemLogFile. Of several, the one whose records reach the highest
    # EventRecordID; of those that reach the same, the one that holds more
    # records, then the first read. Not RecordNumber, which starts from 1
    # again in an exported log (seen in one export of Security and System
    # logs; whether every export does so is not held).
    # -EventLogOutputs: $Run's. The number reached and the channels are those of
    # the records written out, of an event noctuary reads (EventLogOutputReader.cs),
    # inside the date window or not; the number of records, of all. Pure.
    param($EventLogOutputs)
    $found = $null
    foreach ($output in $EventLogOutputs) {
        foreach ($fileOutput in $output['FileOutputs']) {
            if ($null -eq $fileOutput['HighestSystemRecordId'] -or $fileOutput['HoldsOtherChannel']) { continue }
            if ((Get-SourceFileName -File $fileOutput['File']) -like 'Archive-*') { continue }
            if ($null -ne $found) {
                if ($fileOutput['HighestSystemRecordId'] -lt $found['HighestSystemRecordId']) { continue }
                if ($fileOutput['HighestSystemRecordId'] -eq $found['HighestSystemRecordId'] -and $fileOutput['Records'] -le $found['Records']) { continue }
            }
            $found = $fileOutput
        }
    }
    if ($null -eq $found) { return $null }
    return $found['File']
}

function Get-EventLogReach {
    # How far each event log's file reaches, by the records the reader handed
    # on: a Dictionary, the file to @{ Highest; Records; First }: the highest
    # EventRecordID of its live records (neither recovered nor hidden), -1 with
    # none, how many those are, and the place in -Records of its first record,
    # live or not. Pure.
    param($Records)
    $reach = [System.Collections.Generic.Dictionary[object, hashtable]]::new()
    $number = [long]0
    for ($i = 0; $i -lt $Records.Count; $i++) {
        $file = $Records[$i]['File']
        if (-not $reach.ContainsKey($file)) { $reach[$file] = @{ Highest = [long]-1; Records = 0; First = $i } }
        $values = $Records[$i]['Values']
        if ($values.ContainsKey('Recovered') -or $values['HiddenRecord']) { continue }
        $ofFile = $reach[$file]
        $ofFile['Records']++
        if (-not [long]::TryParse([string]$values['EventRecordId'], [Globalization.NumberStyles]::None, [Globalization.CultureInfo]::InvariantCulture, [ref]$number)) { continue }
        if ($number -gt $ofFile['Highest']) { $ofFile['Highest'] = $number }
    }
    return ,$reach
}

function Test-SameEventRecord {
    # Whether two lines of EvtxECmd have the same in each of
    # $EventRecordValues; a key left out is the same only as one left out.
    # -One, -Other: the lines' Values. Pure.
    param([hashtable]$One, [hashtable]$Other)
    foreach ($key in $EventRecordValues) { if (-not [object]::Equals($One[$key], $Other[$key])) { return $false } }
    return $true
}

function Group-EventRecordCopy {
    # The records of one time that may be one event record: of those at
    # -Places in -Records, each set of two or more with the same computer,
    # channel and EventRecordID, its places as an int[] in the order given; a
    # List of these. A record that lacks one of the three, or has it empty, is
    # in none. Pure.
    param($Records, [int[]]$Places)
    $byIdentity = [System.Collections.Generic.Dictionary[string, System.Collections.Generic.List[int]]]::new()
    foreach ($place in $Places) {
        $values = $Records[$place]['Values']
        $parts = @([string]$values['Computer'], [string]$values['Channel'], [string]$values['EventRecordId'])
        if ($parts -ccontains '') { continue } # A value left out is '' here too.
        $identity = $parts -join "`n"
        if (-not $byIdentity.ContainsKey($identity)) { $byIdentity[$identity] = [System.Collections.Generic.List[int]]::new() }
        $byIdentity[$identity].Add($place)
    }
    $sets = [System.Collections.Generic.List[int[]]]::new()
    foreach ($set in $byIdentity.Values) { if ($set.Count -gt 1) { $sets.Add($set.ToArray()) } }
    return ,$sets
}

function Select-KeptCopy {
    # Which copy of one event record stays, of those at -Places in
    # $Run.EventRecords, its place: a live one before one recovered or hidden;
    # of several the one of the loose file taken as the host's System log
    # ($Run.LooseSystemLog), else, of live ones, that of the log that
    # reaches furthest (Select-FurthestLog), else the first read. Makes
    # $Run.LogReach the first time it is asked for.
    param([hashtable]$Run, [int[]]$Places)
    $records = $Run.EventRecords
    $live = [int[]]@(foreach ($place in $Places) {
            $values = $records[$place]['Values']
            if (-not $values.ContainsKey('Recovered') -and -not $values['HiddenRecord']) { $place }
        })
    if ($live.Length -eq 1) { return $live[0] }
    $among = $live
    if ($live.Length -eq 0) { $among = $Places }
    foreach ($place in $among) { if ([object]::ReferenceEquals($records[$place]['File'], $Run.LooseSystemLog)) { return $place } }
    if ($live.Length -eq 0) { return $among[0] }
    if ($null -eq $Run.LogReach) { $Run.LogReach = Get-EventLogReach -Records $records }
    $furthest = Select-FurthestLog -Files @(foreach ($place in $live) { $records[$place]['File'] }) -LogReach $Run.LogReach
    foreach ($place in $live) { if ([object]::ReferenceEquals($records[$place]['File'], $furthest)) { return $place } }
}

function New-HeldPlace {
    # Where one copy of an event record is, for HeldAt: what Source and Records
    # say of a record. -Read: the reader's record. Pure.
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '',
        Justification = 'Makes a hashtable in memory; changes nothing outside it.')]
    param([hashtable]$Read)
    return @{ File = $Read['File']; EventId = [int]$Read['Values']['EventId']; SourceKey = ''; OutputFile = $Read['OutputFile']; Line = $Read['Line'] }
}

function Get-AlikeFile {
    # The files that hold another of -Stay, the records of one identity that
    # stay beside each other: of one held at several places (HeldAt) each of
    # them. -Record's own file is one only where another file holds it too: two
    # of one file alone repeat nothing. An object[], none for none. Pure.
    param([hashtable]$Record, $Stay)
    $files = [System.Collections.Generic.List[object]]::new()
    foreach ($other in $Stay) {
        if ([object]::ReferenceEquals($other, $Record)) { continue }
        $heldAt = @($other) # Each has a File, a record as a place it is held at.
        if ($null -ne $other['HeldAt']) { $heldAt = $other['HeldAt'] }
        foreach ($held in $heldAt) {
            if ($null -eq $Record['HeldAt'] -and [object]::ReferenceEquals($held['File'], $Record['File'])) { continue }
            if (-not $files.Contains($held['File'])) { $files.Add($held['File']) }
        }
    }
    return ,$files.ToArray()
}

function Join-RepeatedEventRecord {
    # Makes one of an event record that several files hold: of those in
    # $Run.EventRecords with the same time, computer, channel and
    # EventRecordID, the copy Select-KeptCopy gives stays, and each other that
    # is of another file and the same in every other value of the event
    # (Test-SameEventRecord) is left out: its place is $null, and it is counted
    # in $Run.RepeatedEventRecords. The one that stays then has HeldAt set,
    # every place it is held at (New-HeldPlace), an object[], its own first.
    # What is left of them is gone through the same way; of several that stay
    # each has AlikeIn set, the other files that hold one (Get-AlikeFile).
    # A record with no time is compared with none.
    param([hashtable]$Run)
    $records = $Run.EventRecords
    $count = $records.Count
    # Sorted by time rather than kept in a dictionary: few records share one.
    $ticks = [long[]]::new($count)
    $places = [int[]]::new($count)
    for ($i = 0; $i -lt $count; $i++) {
        $time = $records[$i]['TimeUtc']
        $ticks[$i] = -1
        if ($null -ne $time) { $ticks[$i] = $time.Ticks }
        $places[$i] = $i
    }
    [Array]::Sort($ticks, $places)
    $leftOut = [System.Collections.Generic.List[int]]::new()
    $next = 0
    while ($next -lt $count) {
        $first = $next
        $file = $records[$places[$first]]['File']
        $severalFiles = $false
        do {
            if (-not [object]::ReferenceEquals($records[$places[$next]]['File'], $file)) { $severalFiles = $true }
            $next++
        } while ($next -lt $count -and $ticks[$next] -eq $ticks[$first])
        if (-not $severalFiles -or $ticks[$first] -lt 0) { continue }
        $ofOneTime = [int[]]$places[$first..($next - 1)]
        [Array]::Sort($ofOneTime)   # the order read
        foreach ($copies in (Group-EventRecordCopy -Records $records -Places $ofOneTime)) {
            $stay = [System.Collections.Generic.List[object]]::new()
            $left = $copies
            while ($left.Length -gt 0) {
                $keptPlace = Select-KeptCopy -Run $Run -Places $left
                $kept = $records[$keptPlace]
                $stay.Add($kept)
                $heldAt = [System.Collections.Generic.List[object]]::new()
                $heldAt.Add((New-HeldPlace -Read $kept))
                $apart = [System.Collections.Generic.List[int]]::new()
                foreach ($place in $left) {
                    if ($place -eq $keptPlace) { continue }
                    $copy = $records[$place]
                    if ([object]::ReferenceEquals($copy['File'], $kept['File']) -or -not (Test-SameEventRecord -One $kept['Values'] -Other $copy['Values'])) {
                        $apart.Add($place)
                        continue
                    }
                    $heldAt.Add((New-HeldPlace -Read $copy))
                    $leftOut.Add($place)
                }
                if ($heldAt.Count -gt 1) { $kept['HeldAt'] = $heldAt.ToArray() }
                $left = $apart.ToArray()
            }
            foreach ($one in $stay) {
                $alikeIn = Get-AlikeFile -Record $one -Stay $stay
                if ($alikeIn.Length -gt 0) { $one['AlikeIn'] = $alikeIn }
            }
        }
    }
    # Last, so that $Run.LogReach is of every record whenever it is made.
    foreach ($place in $leftOut) { $records[$place] = $null }
    $Run.RepeatedEventRecords = $leftOut.Count
}

function Add-OtherRecord {
    # Puts a record that is no event's, just made, in -Records and under its
    # kind in -RecordsByKind, with its placement in the date window. A time of
    # it that cannot be read is counted in -TimesNotRead. -TracesByKind: the
    # held traces by RecordKind.
    param([hashtable]$Record, [hashtable]$Run, $Records, $RecordsByKind, $TimesNotRead, $TracesByKind)
    if ($null -ne $Run.DateWindow) {
        $Record['Placement'] = Get-RecordPlacement -Record $Record -Traces $TracesByKind -UtcFields $Run.UtcFields -DateWindow $Run.DateWindow
    }
    $Records.Add($Record)
    $kind = $Record['Kinds'][0]
    if (-not $RecordsByKind.ContainsKey($kind)) { $RecordsByKind[$kind] = [System.Collections.Generic.List[object]]::new() }
    $RecordsByKind[$kind].Add($Record)
    if ($null -ne $Record['Time']) { return }
    $counted = $kind + ' ' + $Record['TimeField']
    if ($TimesNotRead.ContainsKey($counted)) { $TimesNotRead[$counted]++ } else { $TimesNotRead[$counted] = 1 }
}

function Invoke-RecordKind {
    # The step 'giving the records their kinds': each record the reader handed
    # on becomes an event record (New-KeptRecord) with its payload's fields,
    # its kinds and its placement in the date window, and is let go; first, one
    # that several files hold is made one (Join-RepeatedEventRecord). One of no
    # kind a run reads, or of one that makes no row in this build
    # ($KindsWithNoRow), is counted, its TimeCreated kept for the input's first
    # and last: what is done with every event record is
    # src\EventRecordKinds.cs's. After them come the runs of the Prefetch files
    # (Add-PrefetchRecord), then BAM's values (Add-BamRecord), then the launches
    # asked for in the shell (Add-LaunchRecord), then the commands opened from
    # the Run box (Add-RunBoxRecord), then the uses in a period (Add-UseRecord),
    # then what says that files and folders were opened, browsed or deleted
    # (Read-OpenedItem and the parts after it, each for its records).
    param([hashtable]$Run)
    $release = $Run.HostFacts['Release']
    $Run.UtcFields = Get-UtcField -TimeFields $TimeFields -Release $release -ReadableReleases $ReadableReleases -Between $Run.HostFacts['Between']
    $Run.HeldTraces = Get-HeldTrace -Traces $ActionTraces -Release $release -ReadableReleases $ReadableReleases -HostRoles $Run.HostFacts['Roles']
    $tracesByKind = Group-TableRow -Rows $Run.HeldTraces -Field 'RecordKind'
    $kindIndex = New-KindIndex -RecordKinds $RecordKinds -RecordKindTests (Get-HostKindTest -Tests $RecordKindTests -WindowsFolder $Run.HostFacts['SystemRoot'] `
            -ProgramFiles $Run.HostFacts['ProgramFiles'] -ProgramFilesX86 $Run.HostFacts['ProgramFilesX86'])
    # A record of Windows.old is given its kinds by its own installation's folders.
    $previousFolder = Get-PreviousWindowsFolder -Run $Run
    $previousKindIndex = $null
    if ($null -ne $previousFolder) {
        $previousKindIndex = New-KindIndex -RecordKinds $RecordKinds -RecordKindTests (Get-HostKindTest -Tests $RecordKindTests -WindowsFolder $previousFolder `
                -ProgramFiles (Get-ProgramFolder -Records $Run['HiveRecords'] -ValueName 'ProgramFilesDir' -Previous) `
                -ProgramFilesX86 (Get-ProgramFolder -Records $Run['HiveRecords'] -ValueName 'ProgramFilesDir (x86)' -Previous))
    }
    # Each kind's payload fields that hold a time, each once: a field can have
    # several rows of $TimeFields, one a verdict.
    $payloadTimes = New-Object 'System.Collections.Generic.Dictionary[string, System.Collections.Generic.HashSet[string]]'
    foreach ($row in $TimeFields) {
        if ($row['Field'] -ceq 'TimeCreated') { continue }
        $kind = $row['RecordKind']
        if (-not $payloadTimes.ContainsKey($kind)) { $payloadTimes[$kind] = New-Object 'System.Collections.Generic.HashSet[string]' }
        $null = $payloadTimes[$kind].Add($row['Field'])
    }
    $headerValues = [System.Collections.Generic.Dictionary[string, string[]]]::new()
    foreach ($group in (Group-TableRow -Rows $HeaderFields -Field 'RecordKind').GetEnumerator()) {
        $headerValues[$group.Key] = [string[]]@(foreach ($row in $group.Value) { $row['Value'] })
    }
    $dataParts = Group-TableRow -Rows $DataParts -Field 'RecordKind'
    $clockFields = Group-TableRow -Rows $ClockFields -Field 'RecordKind'
    $records = New-Object 'System.Collections.Generic.List[object]'
    $recordsByKind = New-Object 'System.Collections.Generic.Dictionary[string, System.Collections.Generic.List[object]]'
    $timesNotRead = New-Object 'System.Collections.Generic.Dictionary[string, int]'
    $Run.LooseSystemLog = Find-LooseSystemLog -EventLogOutputs $Run['EventLogOutputs']
    # For Get-SystemLogFile, which asks when the records are let go.
    if (Test-SystemLogTwice -Files $Run.FilesToRead) { $Run.LogReach = Get-EventLogReach -Records $Run.EventRecords }
    Join-RepeatedEventRecord -Run $Run
    $stop = [System.Threading.CancellationToken]::None
    if ($null -ne $Run.Progress.Stop) { $stop = $Run.Progress.Stop.Token }
    $counts = $Run.Progress.Counts
    if ($null -eq $counts) { $counts = [long[]]@(0, 0) }
    $eventRecords = $CompiledHelperTypes['EventRecordKinds']::new($Run.EventRecords, (New-PayloadSerializer), $records, $recordsByKind, $timesNotRead)
    $eventRecords.Kinds = $kindIndex
    $eventRecords.PreviousKinds = $previousKindIndex
    $eventRecords.KindsWithMadeValues = [System.Collections.Generic.HashSet[string]]::new([string[]]@($dataParts.Keys; $clockFields.Keys; 'TaskScheduler 202'; 'SMBClient 30803'; 'SMBClient 31010'; 'Defender 1013'))
    $eventRecords.KindsWithNoRow = [System.Collections.Generic.HashSet[string]]::new([string[]]$KindsWithNoRow)
    $eventRecords.HeaderValues = $headerValues
    $eventRecords.PayloadTimes = $payloadTimes
    if ($null -ne $Run.DateWindow) {
        $window = $Run.DateWindow
        $eventRecords.SetDateWindow($window.Start, $window.End, $window.MarginStart, $window.MarginEnd, (Get-PlacingField -Traces $Run.HeldTraces), $Run.UtcFields)
    }
    $examinedHost = $CompiledHelperTypes['ExaminedHost']::new($Run.HostFacts)
    while ($true) {
        try { $hasValuesToMake = $eventRecords.GiveToMadeValues($counts, $stop) } catch {
            $read = $eventRecords.PayloadInHand
            if ($null -eq $read) { throw }
            throw ("the payload of a record cannot be read`n{0} line {1}`n{2}" -f $read['OutputFile'], $read['Line'], (Get-ErrorMessage $_.Exception))
        }
        if (-not $hasValuesToMake) { break }
        # The values made of others come first: a kind can be told by one.
        $record = $eventRecords.InHand
        $ownKind = $eventRecords.OwnKind
        if ($dataParts.ContainsKey($ownKind)) { foreach ($parts in $dataParts[$ownKind]) { Add-DataPart -Fields $record['Fields'] -Parts $parts } }
        if ($ownKind -ceq 'Application Hang 1002') { Add-HangKind -Fields $record['Fields'] }
        if ($ownKind -ceq 'TaskScheduler 202') { Set-FailedActionName -Fields $record['Fields'] }
        if ($ownKind -cin 'SMBClient 30803', 'SMBClient 31010') { Set-SmbServer -Fields $record['Fields'] }
        if ($ownKind -ceq 'Defender 1013') { Set-RemovedHistoryTime -Record $record -ExaminedHost $examinedHost -KnownUtc $Run.UtcFields.Contains('|TimeCreated') }
        if ($clockFields.ContainsKey($ownKind)) { Add-ClockStep -Record $record -ClockField $clockFields[$ownKind][0] }
    }
    $given = @{ Run = $Run; Records = $records; RecordsByKind = $recordsByKind; TimesNotRead = $timesNotRead; TracesByKind = $tracesByKind }
    Add-PrefetchRecord @given
    Add-BamRecord @given
    Add-LaunchRecord @given
    Add-RunBoxRecord @given
    Add-UseRecord @given
    Read-OpenedItem -Run $Run -RecordsByKind $recordsByKind
    Add-RecentDocsValue @given
    Add-OpenedFileRecord @given
    Add-OpenedAddressRecord @given
    Add-BrowseRecord @given
    Add-RecycledItemRecord @given
    Add-CreatedShortcutRecord @given
    Add-RegistryListRecord @given
    Add-OfficeListRecord @given
    Add-UsbDiskRecord @given
    Add-AutostartEntryRecord @given
    Add-AutostartStartRecord @given
    $Run.Records = $records
    $Run.RecordsByKind = $recordsByKind
    $Run.NoKindRecords = $eventRecords.NoKindRecords
    if ($eventRecords.NoRowRecords -gt 0) { $Run.OpenedCounts['not made into rows by this build'] += $eventRecords.NoRowRecords }
    $Run.NoKindTimes = @{ First = $eventRecords.NoKindFirst; Last = $eventRecords.NoKindLast }
    $Run.TimesNotRead = $timesNotRead
    foreach ($counted in ($timesNotRead.Keys | Sort-Object)) {
        Write-RunLogField 'Time not read' ('{0}, records: {1}' -f $counted, (Format-Count $timesNotRead[$counted]))
    }
}

# Stage 2: 2-row-values/order
function Get-FileNameCount {
    # How many of -Files ($Run.FilesToRead) have each file name:
    # Dictionary[string, int], without case as Windows compares names. Pure.
    param([object[]]$Files)
    $counts = [System.Collections.Generic.Dictionary[string, int]]::new([System.StringComparer]::OrdinalIgnoreCase)
    foreach ($file in $Files) {
        $name = Get-SourceFileName -File $file
        if ($counts.ContainsKey($name)) { $counts[$name]++ } else { $counts[$name] = 1 }
    }
    return $counts
}

function Get-SourceFileName {
    # A file's name: of its path on the examined host, else of its path in the
    # input. Pure.
    param([hashtable]$File)
    $path = $File['HostPath']
    if ($null -eq $path) { $path = $File['StoredName'] }
    return $path.Substring($path.LastIndexOfAny([char[]]'\/') + 1)
}

function Get-RowSource {
    # The Source cell (ADR 0011): each file, with an event's ID or a registry
    # value's key, the row rests on, once, in the order of the row's records
    # (foundational first), then of those it takes values from, joined by '; ';
    # of a record that several files hold (HeldAt) each of them, the one it was
    # kept from first. A file is given by its name
    # where one file of the input has it (-FileNames, Get-FileNameCount's) and
    # it sits in its usual place, else by its path on the host; with no such
    # path by its name. Pure.
    param([hashtable]$Row, [System.Collections.Generic.Dictionary[string, int]]$FileNames)
    $entries = [System.Collections.Generic.List[string]]::new()
    $seen = [System.Collections.Generic.HashSet[string]]::new()
    $records = @($Row['Records']; foreach ($reference in $Row['CrossReferences']) { $reference['Record'] })
    $records = @(foreach ($record in $records) { if ($null -ne $record['HeldAt']) { $record['HeldAt'] } else { $record } })
    foreach ($record in $records) {
        $file = $record['File']
        # Get-SourceFileName's name, without a call a record.
        $path = $file['HostPath']
        $name = $path
        if ($null -eq $name) { $name = $file['StoredName'] }
        $name = $name.Substring($name.LastIndexOfAny([char[]]'\/') + 1)
        # An event log's usual place, on any drive letter: every channel's log
        # is in Windows\System32\winevt\logs (inferred; the list of usual places
        # is partial on Server 2016 and 2025 Standard and on Windows 11 Pro
        # 21H2, 22H2 and 24H2, and none is held for 23H2, 25H2 or later
        # clients). A Prefetch file's is Windows\Prefetch, a hive's of the system
        # Windows\System32\config (run), a SRUM database's
        # Windows\System32\sru (run, on clients), Amcache.hve's
        # Windows\AppCompat\Programs (as $FilesToReadRules). A user's hive has none
        # here: its path says whose it is. From index 1, the path's ':' on.
        $usualFolder = ':\Windows\System32\winevt\logs\'
        if ($file['Role'] -ceq 'Prefetch file') { $usualFolder = ':\Windows\Prefetch\' }
        elseif ($file['Role'] -ceq 'SRUM database') { $usualFolder = ':\Windows\System32\sru\' }
        elseif ($file['Role'] -ceq 'Amcache hive') { $usualFolder = ':\Windows\AppCompat\Programs\' }
        elseif ($record['SourceKey']) { $usualFolder = ':\Windows\System32\config\' }
        if ($null -ne $path -and ($FileNames[$name] -ne 1 -or
                -not [string]::Equals($path.Substring(1), $usualFolder + $name, [System.StringComparison]::OrdinalIgnoreCase))) {
            $name = $path
        }
        $entry = $name
        if ($record['EventId'] -ge 0) { $entry += ' [' + $record['EventId'] + ']' }
        elseif ($record['SourceKey']) { $entry += ' [' + $record['SourceKey'] + ']' }
        if ($seen.Add($entry)) { $entries.Add($entry) }
    }
    return ($entries.ToArray() -join '; ')
}

function ConvertTo-TimeText {
    # A time as the outputs write it (ADR 0011): seven digits of a second, one
    # width so that a text sort is a time sort, with Z only where it is known
    # to be UTC; otherwise as it stands, never converted. Pure.
    param([DateTime]$Time, [bool]$KnownUtc)
    $text = $Time.ToString("yyyy-MM-dd'T'HH:mm:ss.fffffff", [System.Globalization.CultureInfo]::InvariantCulture)
    if ($KnownUtc) { return $text + 'Z' }
    return $text
}

function Invoke-SetBackCaveat {
    # The step 'finding the rows from before the clock was set back': a caveat,
    # with by how much (at least, for a step over a stop of Windows), on each
    # row that stands later than records of its log written after it, the clock
    # set back by $LeastSetBackSeconds or more in between; of several such
    # steps the first. The row is dated by an event's record, or by a field of
    # one, and every place of that time is from before the step. Where no
    # record of that log is from after the step with an earlier time, as where
    # the clock was set on again at once, the log's order shows nothing. None
    # where the row's caveat says that the clock was set back over a time of
    # it, a task's change among them: the two would contradict each other. A
    # row of the installation in Windows.old goes by the steps of its own clock
    # (Test-OfPreviousClock). The rows stay where they are.
    param([hashtable]$Run)
    if ($null -eq $Run.HostClock) { return }
    $maps = @(, @{ Map = $Run.HostClock['Map']; OfPrevious = $false })
    if ($null -ne $Run.HostClock['Previous']) { $maps += @{ Map = $Run.HostClock['Previous']['Map']; OfPrevious = $true } }
    $steps = @(foreach ($one in $maps) {
        $map = $one['Map']
        $last = [long]0 # the latest time the clock had shown by each step
        for ($i = 0; $i -lt $map.Count - 1; $i++) {
            $last = [Math]::Max($last, $map[$i]['To'])
            $back = [TimeSpan]::FromTicks($map[$i]['To'] - $map[$i + 1]['From'])
            if ($back.TotalSeconds -lt $LeastSetBackSeconds) { continue }
            $place = $map[$i]['To'] - $map[$i]['Shift']
            @{ OfPrevious = $one['OfPrevious']; New = $map[$i + 1]['From']; Last = $last; Place = $place; Back = $back; By = $(if ($map[$i + 1]['OverStop']) { ' by at least ' } else { ' by ' }); Earliest = $CompiledHelperTypes['HostClockPlaces']::EarliestTimesAfter($Run.Records, $place) }
        }
    })
    if ($steps.Count -eq 0) { return }
    $timePlaces = $CompiledHelperTypes['TimePlaces']::new($Run.HostClock, $SameActSeconds)
    foreach ($row in $Run.Rows) {
        if ($null -eq $row['Time']) { continue }
        $ticks = $row['Time'].Ticks
        $over = @(foreach ($step in $steps) { if ($ticks -gt $step['New'] -and $ticks -le $step['Last']) { $step } })
        if ($over.Count -eq 0 -or ($row['Caveats'] -clike 'time: the host''s clock was set back over it*').Count -gt 0) { continue }
        $field = $row['TimeLabel'] -creplace '^EvtxECmd (Payload )?', ''
        foreach ($record in $row['Records']) {
            if ($record['EventId'] -lt 0) { continue }
            $time = (Get-RecordTime -Record $record -RecordKind $record['Kinds'][0] -Field $field -UtcFields $Run.HostClock['UtcFields'])['Time']
            if ($null -eq $time -or $time.Ticks -ne $ticks) { continue }
            $places = $timePlaces.Of($record, $field)
            $ofPrevious = Test-OfPreviousClock -Record $record -Ticks $ticks -HostClock $Run.HostClock
            foreach ($step in $over) {
                if ($step['OfPrevious'] -ne $ofPrevious) { continue }
                if ($places.Length -eq 0 -or $places[-1] -gt $step['Place']) { continue }
                if (-not $step['Earliest'].ContainsKey($record['File']) -or $step['Earliest'][$record['File']] -ge $ticks) { continue }
                Add-RowCaveat -Row $row -Caveat ('{0}{1}{2:00}:{3:00}:{4:00}' -f $SetBackCaveat, $step['By'], [Math]::Floor($step['Back'].TotalHours), $step['Back'].Minutes, $step['Back'].Seconds)
                break
            }
            break
        }
    }
}

function Get-PathInWinSxS {
    # A path from its WinSxS folder on, in capitals: the same for a drive's letter
    # and a volume's name. Nothing for a path elsewhere. Pure.
    param([string]$Path)
    $match = [regex]::Match($Path, '\\WINSXS\\.+\z', 'IgnoreCase, CultureInvariant, Singleline')
    if ($match.Success) { return $match.Value.ToUpperInvariant() }
}

function Get-WinSxSStart {
    # The paths in WinSxS that the starts read (4688, Sysmon 1) name, as
    # Get-PathInWinSxS gives them: a set.
    param($RecordsByKind)
    $started = [System.Collections.Generic.HashSet[string]]::new()
    foreach ($kind in @('Security 4688', 'Sysmon 1')) {
        if (-not $RecordsByKind.ContainsKey($kind)) { continue }
        $field = $ProgramPathFields[$kind][0]
        foreach ($record in $RecordsByKind[$kind]) {
            $path = Get-PathInWinSxS ([string]$record['Fields'][$field])
            if ($path) { $null = $started.Add($path) }
        }
    }
    return ,$started
}

function Get-PrefetchTiePath {
    # The path in System32 that the runs of a Prefetch file are tied by, where
    # the file lists the program in WinSxS; $null where they are tied by the path
    # it gives. Windows 11 25H2 lists dllhost.exe and RuntimeBroker.exe there,
    # alone or beside System32, while the events of their starts name System32: a
    # finding of our own, not in the knowledge this version holds. So the path
    # of a file in an AMD64_ folder of WinSxS, as those two have, counts as that
    # of the file of its name in System32 of the same Windows folder. Not where
    # the file's hash proves a path, as it does TiWorker.exe's in WinSxS, nor
    # where the paths then still name two files, nor where the file lists WinSxS
    # alone and a program was started from that path. -Paths: those the file does
    # not prove. -StartedInWinSxS: Get-WinSxSStart's. Pure.
    param([string[]]$Paths, [System.Collections.Generic.HashSet[string]]$StartedInWinSxS)
    $tiePath = $null
    $inWinSxS = $false
    $below = @(foreach ($path in $Paths) { Get-PathInWinSxS $path })
    if ($null -ne $StartedInWinSxS -and $below.Count -eq @($Paths).Count) {
        foreach ($path in $below) { if ($StartedInWinSxS.Contains($path)) { return $null } }
    }
    foreach ($path in $Paths) {
        $named = $path
        $match = [regex]::Match($path, '\A(.+)\\WINSXS\\AMD64_[^\\]+(\\[^\\]+)\z', 'IgnoreCase, CultureInvariant, Singleline')
        if ($match.Success) {
            $inWinSxS = $true
            $named = $match.Groups[1].Value + '\SYSTEM32' + $match.Groups[2].Value
        }
        if ($null -ne $tiePath -and -not [string]::Equals($tiePath, $named, [StringComparison]::OrdinalIgnoreCase)) { return $null }
        $tiePath = $named
    }
    if ($inWinSxS) { return $tiePath }
    return $null
}

function Get-PrefetchRun {
    # The runs in one line of PECmd's, a file: @{ Fields; Time; TimeText;
    # TimeLabel; TiePath; Caveat } each, in PECmd's order; none where it gives no
    # time. TiePath: Get-PrefetchTiePath's, never a field: signs, noise rules and
    # the output of programs read those, and nothing proves it.
    # A time it holds more than once is one run with a caveat: one start or
    # several is not known. One that cannot be read is a run with no time.
    # Fields, a Dictionary a run:
    #   ExecutableName  the program's name as the file holds it, which cuts it
    #                   to 29 characters
    #   NameAtLimit     'True' on a name of that length, which may be cut
    #   FullPath        the program's path, where PECmd gives one alone
    #   PathValidated   'False' where the file's hash does not prove it, else 'True'
    #   PathInWinSxS    'True' where FullPath is in WinSxS and TiePath is not
    #   CandidatePath   string[]: the paths, where PECmd gives several; no
    #                   join reads them
    #   RunCount        on the latest run alone, whose number it is, and only
    #                   where it was read: 0 with a parsing error is no count
    # -Values: the line's. -StartedInWinSxS: Get-WinSxSStart's. Pure.
    param([hashtable]$Values, [System.Collections.Generic.HashSet[string]]$StartedInWinSxS)
    $runs = [System.Collections.Generic.List[object]]::new()
    $runOfText = [System.Collections.Generic.Dictionary[string, object]]::new()
    foreach ($column in 'LastRun', 'PreviousRun0', 'PreviousRun1', 'PreviousRun2', 'PreviousRun3', 'PreviousRun4', 'PreviousRun5', 'PreviousRun6') {
        $text = [string]$Values[$column]
        # A stored 0 is no time: a file of Windows 7 and before that holds none.
        if ($text.Length -eq 0 -or [string]::Equals($text, '1601-01-01T00:00:00.0000000Z', [StringComparison]::Ordinal)) { continue }
        if ($runOfText.ContainsKey($text)) { $runOfText[$text]['Held']++; continue }
        $run = @{ Fields = $null; Time = (ConvertFrom-ToolTimeText -Text $text); TimeText = $text; TimeLabel = 'PECmd ' + $column; Caveat = ''; Held = 1 }
        $runOfText[$text] = $run
        $runs.Add($run)
    }

    $name = [string]$Values['ExecutableName']
    $proved = [bool]$Values['PathValidated']
    $count = [string]$Values['RunCount']
    $countRead = $count -cne '' -and -not ($count -ceq '0' -and $Values['ParsingError'])
    $paths = [string[]]@()
    if ($proved) { $paths = [string[]]@([string]$Values['FullPath']) } else { $paths = Split-CandidatePath -FullPath ([string]$Values['FullPath']) }
    $tiePath = $null
    if (-not $proved) { $tiePath = Get-PrefetchTiePath -Paths $paths -StartedInWinSxS $StartedInWinSxS }
    # Not always PECmd's first: the file's order is not always the times'.
    $latest = $null
    foreach ($run in $runs) {
        if ($null -ne $run['Time'] -and ($null -eq $latest -or $run['Time'] -gt $latest['Time'])) { $latest = $run }
    }
    foreach ($run in $runs) {
        $fields = [System.Collections.Generic.Dictionary[string, object]]::new()
        $fields['ExecutableName'] = $name
        if ($name.Length -ge 29) { $fields['NameAtLimit'] = 'True' }
        if ($paths.Length -eq 1) {
            $fields['FullPath'] = $paths[0]
            $fields['PathValidated'] = [string]$proved
            if ($null -ne $tiePath) { $fields['PathInWinSxS'] = 'True' }
        } elseif ($paths.Length -gt 1) {
            $fields['CandidatePath'] = $paths
        }
        if ([object]::ReferenceEquals($run, $latest) -and $countRead) { $fields['RunCount'] = $count }
        $run['Fields'] = $fields
        $run['TiePath'] = $tiePath
        if ($run['Held'] -gt 1) {
            $run['Caveat'] = 'record: its Prefetch file holds this run time {0} times; one start or several is not known' -f $run['Held']
        }
    }
    return ,$runs
}

function Add-PrefetchRecord {
    # Adds a record (New-KeptRecord) for each run of each line PECmd wrote
    # ($Run.ToolRecords['PECmd']) to -Records and -RecordsByKind, whether or not
    # its file passed. The runs of a file that is no program's, by the tests of
    # the kind in $RecordKindTests, are counted in $Run.NoProgramRuns and left
    # out. What was read is in the run log. The other parameters:
    # Add-OtherRecord's.
    param([hashtable]$Run, $Records, $RecordsByKind, $TimesNotRead, $TracesByKind)
    $Run.NoProgramRuns = 0
    $lines = @($Run.ToolRecords['PECmd'] | Where-Object { $null -ne $_ })
    if ($lines.Count -eq 0) { return }
    $kind = @($OtherRecordKinds | Where-Object { $_['Tool'] -ceq 'PECmd' })[0]['Name']
    $tests = @($RecordKindTests | Where-Object { $_['RecordKind'] -ceq $kind })
    $kept = 0
    $heldAgain = 0
    $noTime = 0
    $startedInWinSxS = Get-WinSxSStart -RecordsByKind $RecordsByKind
    foreach ($line in $lines) {
        $runs = Get-PrefetchRun -Values $line['Values'] -StartedInWinSxS $startedInWinSxS
        if ($runs.Count -eq 0) { $noTime++; continue }
        $ofProgram = $true
        foreach ($test in $tests) {
            if (-not (Test-FieldCondition -Fields $runs[0]['Fields'] -Field $test['Field'] -Test $test['Test'] -Values $test['Values'] -AnyCase $test['AnyCase'])) { $ofProgram = $false }
        }
        if (-not $ofProgram) { $Run.NoProgramRuns += $runs.Count; continue }
        foreach ($start in $runs) {
            $record = New-KeptRecord -Id $Records.Count -Kinds $kind -Fields $start['Fields'] -Time $start['Time'] -TimeText $start['TimeText'] `
                -TimeField 'RunTime' -TimeLabel $start['TimeLabel'] -File $line['File'] -OutputFile $line['OutputFile'] -Line $line['Line'] -Caveat $start['Caveat']
            $record['TiePath'] = $start['TiePath']
            Add-OtherRecord -Record $record -Run $Run -Records $Records -RecordsByKind $RecordsByKind -TimesNotRead $TimesNotRead -TracesByKind $TracesByKind
            $kept++
            if ($start['Held'] -gt 1) { $heldAgain++ }
        }
    }
    $said = @('{0}, of {1} files PECmd wrote out' -f (Format-Count $kept), (Format-Count $lines.Count))
    if ($heldAgain -gt 0) { $said += 'of them held more than once by their file: {0}' -f (Format-Count $heldAgain) }
    if ($Run.NoProgramRuns -gt 0) { $said += 'left out, of files that are no program''s: {0}' -f (Format-Count $Run.NoProgramRuns) }
    if ($noTime -gt 0) { $said += 'files with no run time: {0}' -f (Format-Count $noTime) }
    Write-RunLogField 'Prefetch runs' ($said -join "`n")
}
