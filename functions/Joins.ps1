# SPDX-License-Identifier: 0BSD
# Copyright (C) 2026 by outis
#
# Functions of noctuary, read by noctuary.ps1; not a script to run.

# Stage 2: 2-joins/pairing
# Which records a rule ties. A clock set back can give a time several places
# (New-EmptyHostClock), and every comparison is made at each: a pair the rule
# holds for at some of them alone is undetermined, never tied.

# A program's path as a record writes it: a prefix that names no volume, what
# names the volume (or Windows' own variable), then the path on it.
$ProgramPathForm = [regex]::new('\A(?:\\\?\?\\|\\\\\?\\)?(?:(?<windows>%SystemRoot%|%windir%)|(?<drive>[A-Z]:)|(?<device>\\Device\\HarddiskVolume[0-9]+)|' +
        '(?<shadow>\\Device\\HarddiskVolumeShadowCopy[0-9]+)|(?<id>\\VOLUME\{[^\\{}]+\})|(?<system>SYSVOL))(?<path>\\.+)\z',
    [System.Text.RegularExpressions.RegexOptions]'IgnoreCase, CultureInvariant, Singleline')

function Split-ProgramPath {
    # A program's path as the volume in front and the rest: @{ Form; Volume;
    # Path }, Form how the volume is named (a drive, a device, a shadow copy,
    # an ID, SYSVOL). A \??\ or \\?\ in front is dropped, and Windows' own
    # variable is -WindowsFolder, or Windows' default where that is ''. $null
    # with no volume in front: a name alone, an app package, a share. Pure.
    param([string]$Value, [string]$WindowsFolder)
    $match = $ProgramPathForm.Match($Value)
    if ($match.Success -and $match.Groups['windows'].Success) {
        if ($WindowsFolder -ceq '') { $WindowsFolder = 'C:\Windows' }
        $match = $ProgramPathForm.Match($WindowsFolder.TrimEnd('\') + $match.Groups['path'].Value)
    }
    foreach ($form in 'drive', 'device', 'shadow', 'id', 'system') {
        if ($match.Groups[$form].Success) { return @{ Form = $form; Volume = $match.Groups[$form].Value; Path = $match.Groups['path'].Value } }
    }
    return $null
}

function Test-VolumeAgree {
    # Whether two paths alike after the volume (Split-ProgramPath) can be on
    # one: named in one form, the names have to be the same; in two, nothing
    # says they differ. A shadow copy is no volume but itself. Pure.
    param([string]$One, [string]$Other, [string]$WindowsFolder)
    $oneSplit = Split-ProgramPath -Value $One -WindowsFolder $WindowsFolder
    $otherSplit = Split-ProgramPath -Value $Other -WindowsFolder $WindowsFolder
    if ($oneSplit['Form'] -ceq $otherSplit['Form']) { return [string]::Equals($oneSplit['Volume'], $otherSplit['Volume'], [StringComparison]::OrdinalIgnoreCase) }
    return $oneSplit['Form'] -cne 'shadow' -and $otherSplit['Form'] -cne 'shadow'
}

function Test-LogReachesBack {
    # Whether the log of a tie's left record begins before the right record was
    # written ($JoinRules, LeftLogReachesBack): one from before it may be of a
    # left record the log no longer holds. Not where the log's first time is
    # not known. -LogFirstTimes: Get-LogFirstTime's. Pure.
    param([hashtable]$Left, [hashtable]$Right, $LogFirstTimes)
    $first = $null
    if ($null -eq $LogFirstTimes -or $null -eq $Right['Time']) { return $false }
    if (-not $LogFirstTimes.TryGetValue($Left['File']['InputPath'], [ref]$first)) { return $false }
    return $Right['Time'] -gt $first
}

function Get-AccountRunAs {
    # The SID a record gives of the account its process ran as, in -Field of
    # the records of -RecordKind; '' for one that gives none, S-1-0-0 (nobody)
    # included. Pure.
    param([hashtable]$Record, [string]$RecordKind, [string]$Field)
    $sid = $null
    if ($Record['Kinds'] -cnotcontains $RecordKind -or -not $Record['Fields'].TryGetValue($Field, [ref]$sid)) { return '' }
    if ($sid -isnot [string] -or [string]::Equals($sid, 'S-1-0-0', [StringComparison]::Ordinal)) { return '' }
    return $sid
}

function Test-AccountAgree {
    # Whether two records can be of one process by the account it ran as
    # (-SameAccount: $JoinRules' field): not where both give one and they
    # differ. Pure.
    param([hashtable]$Left, [hashtable]$Right, [string[]]$SameAccount)
    $leftSid = Get-AccountRunAs -Record $Left -RecordKind $SameAccount[0] -Field $SameAccount[1]
    $rightSid = Get-AccountRunAs -Record $Right -RecordKind $SameAccount[2] -Field $SameAccount[3]
    return $leftSid.Length -eq 0 -or $rightSid.Length -eq 0 -or [string]::Equals($leftSid, $rightSid, [StringComparison]::OrdinalIgnoreCase)
}

function Test-AlsoAgree {
    # Whether two records can be a pair by the further fields a rule of
    # $TakenInRules names: not where two of -AlsoEqual (left field, right field,
    # compare) are not equal, one without a value among them, or are program
    # paths on two volumes (Test-VolumeAgree), nor where both
    # of -NotDiffering (left field, right field) name something and differ,
    # ignoring case. '-' is what Windows writes for no name. Pure.
    param([hashtable]$Left, [hashtable]$Right, [object[]]$AlsoEqual, [object[]]$NotDiffering, [string]$WindowsFolder)
    foreach ($fields in $AlsoEqual) {
        $leftText = $Left['Fields'][$fields[0]]
        $rightText = $Right['Fields'][$fields[1]]
        if ($leftText -isnot [string] -or $rightText -isnot [string]) { return $false }
        $compared = ConvertTo-ComparedValue -Value $leftText -Compare $fields[2] -WindowsFolder $WindowsFolder
        if ($null -eq $compared -or -not [string]::Equals($compared, (ConvertTo-ComparedValue -Value $rightText -Compare $fields[2] -WindowsFolder $WindowsFolder), [StringComparison]::Ordinal)) { return $false }
        if ($fields[2] -ceq 'program path' -and -not (Test-VolumeAgree -One $leftText -Other $rightText -WindowsFolder $WindowsFolder)) { return $false }
    }
    foreach ($fields in $NotDiffering) {
        $named = @(foreach ($text in $Left['Fields'][$fields[0]], $Right['Fields'][$fields[1]]) {
                if ($text -is [string] -and $text.Length -gt 0 -and -not [string]::Equals($text, '-', [StringComparison]::Ordinal)) { $text }
            })
        if ($named.Count -eq 2 -and -not [string]::Equals($named[0], $named[1], [StringComparison]::OrdinalIgnoreCase)) { return $false }
    }
    return $true
}

function ConvertTo-ComparedValue {
    # A field's value as a rule compares it ($JoinRules' Compare), so that two
    # tie where the texts are the same, case and all. $null: it ties nothing,
    # as '' never does, nor, as a number, what is none. A program's path is
    # what follows its volume: whether the volumes agree is asked of each pair
    # (Test-VolumeAgree). 'hex, any case': hexadecimal digits and hyphens alone,
    # braces round them aside. 'leading GUID': the GUID in braces that the bytes
    # begin with, which EvtxECmd writes as pairs joined by hyphens.
    # -WindowsFolder: Split-ProgramPath's. Pure.
    param([string]$Value, [string]$Compare, [string]$WindowsFolder)
    $compared = ''
    switch -CaseSensitive ($Compare) {
        'equal' { $compared = $Value }
        'account name' { $compared = $Value.Substring($Value.LastIndexOf('\') + 1).ToUpperInvariant() }
        'program path' {
            $split = Split-ProgramPath -Value $Value -WindowsFolder $WindowsFolder
            if ($null -ne $split) { $compared = $split['Path'].ToUpperInvariant() }
        }
        'number' {
            # One that begins 0x is hexadecimal, any other decimal.
            $digits = $Value
            $style = [Globalization.NumberStyles]::None
            if ($Value.StartsWith('0x', [StringComparison]::OrdinalIgnoreCase)) {
                $digits = $Value.Substring(2)
                $style = [Globalization.NumberStyles]::AllowHexSpecifier
            }
            $number = [uint64]0
            if ([uint64]::TryParse($digits, $style, [Globalization.CultureInfo]::InvariantCulture, [ref]$number)) {
                $compared = $number.ToString([Globalization.CultureInfo]::InvariantCulture)
            }
        }
        'hex, any case' {
            $digits = $Value.TrimStart('{').TrimEnd('}')
            if ($digits -match '\A[0-9A-Fa-f-]+\z') { $compared = $digits.ToUpperInvariant() }
        }
        'leading GUID' {
            # 38 characters, a byte each.
            $bytes = ConvertFrom-HexText -Text $Value
            $guid = [guid]::Empty
            if ($null -ne $bytes -and $bytes.Length -ge 38 -and [guid]::TryParseExact([System.Text.Encoding]::ASCII.GetString($bytes, 0, 38), 'B', [ref]$guid)) {
                $compared = $guid.ToString('B').ToUpperInvariant()
            }
        }
    }
    if ($compared.Length -eq 0) { return $null }
    return $compared
}

function Get-PairingKey {
    # What each record is looked up by: object[], a string for each of
    # -Records, equal for two the rule's values and boot allow to tie; $null
    # for one that ties nothing: a field left out, empty or repeated, a value
    # that names nothing or recurs (-NothingValues, as written, as numbers and
    # as the rule compares), or, where the rule asks for one boot, no boot span. A process ID or a
    # logon ID ends with its boot, so no upgrade carries it: where the rule asks
    # for no one boot, it ties two records from below Windows.old or two that
    # are not. -WithoutBoot: a record in no boot span has a key too, one no record
    # of a span has. Pure.
    param(
        [System.Collections.Generic.List[object]]$Records, [string]$Field, [hashtable]$Rule, [System.Collections.Generic.HashSet[string]]$NothingValues,
        [string]$WindowsFolder, [switch]$WithoutBoot
    )
    $keys = [object[]]::new($Records.Count)
    $compare = $Rule['Compare']
    $sameBoot = $Rule['SameBoot']
    # All that a rule compares as a number is a process ID or a logon ID.
    $endsWithBoot = $compare -ceq 'number' -or $Rule['LeftField'] -like '*ProcessId' -or $Rule['RightField'] -like '*ProcessId'
    # Each value is converted once: a logon ID stands on many records.
    $comparedValues = [System.Collections.Generic.Dictionary[string, object]]::new()
    for ($i = 0; $i -lt $Records.Count; $i++) {
        $record = $Records[$i]
        if ($sameBoot -and $record['BootSpan'] -eq -1 -and -not $WithoutBoot) { continue }
        $compared = ''
        if ($compare -cne 'none') {
            $value = $null
            if (-not $record['Fields'].TryGetValue($Field, [ref]$value) -or $value -isnot [string]) { continue }
            if (-not $comparedValues.TryGetValue($value, [ref]$compared)) {
                $compared = ConvertTo-ComparedValue -Value $value -Compare $compare -WindowsFolder $WindowsFolder
                if ($NothingValues.Count -gt 0) {
                    $number = ConvertTo-ComparedValue -Value $value -Compare 'number'
                    if ($NothingValues.Contains($value) -or ($null -ne $number -and $NothingValues.Contains($number)) -or
                        ($null -ne $compared -and $NothingValues.Contains($compared))) { $compared = $null }
                }
                $comparedValues[$value] = $compared
            }
            if ($null -eq $compared) { continue }
        }
        if ($sameBoot) { $keys[$i] = '{0}|{1}' -f $record['BootSpan'], $compared }
        elseif ($endsWithBoot) { $keys[$i] = '{0}|{1}' -f $record['Installation'], $compared }
        else { $keys[$i] = $compared }
    }
    return ,$keys
}

function Get-NothingValue {
    # The values of an identifier that tie nothing, as written, as numbers and
    # as -Compare has them: a HashSet[string], empty where none are held. Pure.
    param([string]$Identifier, $IdentifierValues, [string]$Compare)
    $values = [System.Collections.Generic.HashSet[string]]::new()
    if ($IdentifierValues.ContainsKey($Identifier)) {
        foreach ($row in $IdentifierValues[$Identifier]) {
            $null = $values.Add($row['Value'])
            foreach ($as in 'number', $Compare) {
                $compared = ConvertTo-ComparedValue -Value $row['Value'] -Compare $as
                if ($null -ne $compared) { $null = $values.Add($compared) }
            }
        }
    }
    return ,$values
}

function Test-RuleOfOneField {
    # Whether both times of a rule are one field of a record that is no event's,
    # read off one clock, so that the distance is taken as written, whatever
    # their zone and also where the clock was set back over them (ADR 0012,
    # 'Order and distance'). Not TimeCreated: record numbers and boots say more
    # of an event's; but so too where the rule goes by the record numbers of
    # one log, which tell the order themselves (First). Pure.
    param([hashtable]$Rule)
    if ($Rule['First'] -ceq 'by record number') { return $true }
    return $Rule['LeftTime'] -ceq $Rule['RightTime'] -and $Rule['LeftTime'] -cne 'TimeCreated'
}

function Get-PairingPlace {
    # The places of one time of each of -Records: object[] of long[], $null
    # for a time with no place, which nothing is ordered against.
    # -AsWritten: of a record's own time, the time as it was written, in place
    # of the places it can have, also where it has none; another field as
    # without it. -WrittenWithoutBoot: the same as -AsWritten, of a record in no
    # boot span alone, and only where it has a place. Pure.
    param([System.Collections.Generic.List[object]]$Records, [string]$Field, [hashtable]$HostClock, [switch]$WrittenWithoutBoot, [switch]$AsWritten)
    $placesOfEach = [object[]]::new($Records.Count)
    $several = $HostClock['Several']
    for ($i = 0; $i -lt $Records.Count; $i++) {
        $record = $Records[$i]
        if ($Field -cne $record['TimeField']) {
            $places = Get-RecordPlace -Record $record -RecordKind $record['Kinds'][0] -Field $Field -HostClock $HostClock
            if ($null -ne $places) { $places = [long[]]$places }
            if ($null -ne $places -and $places.Count -gt 0) { $placesOfEach[$i] = $places }
        } elseif ($AsWritten -and $null -ne $record['Time']) {
            $placesOfEach[$i] = [long[]]@($record['Time'].Ticks)
        } elseif ($WrittenWithoutBoot -and $record['BootSpan'] -eq -1 -and $record['OrderTicks'] -ge 0) {
            $placesOfEach[$i] = [long[]]@($record['Time'].Ticks)
        } elseif ($several.ContainsKey($record['Id'])) {
            $placesOfEach[$i] = $several[$record['Id']]
        } elseif ($record['OrderTicks'] -ge 0) {
            $placesOfEach[$i] = [long[]]@($record['OrderTicks'])
        }
    }
    return ,$placesOfEach
}

function Select-PairedRecord {
    # The partners of one seed, of the candidates its rule holds for at one
    # place or more. -Found: a List of @{ Candidate; SeedPlace; Distance; Ways;
    # WaysNeeded } for each place of a candidate and each of the seed's
    # (SeedPlace, from 0) the rule holds at: Ways, how many places of its
    # BeforeLeftField it holds by, 1 with none; WaysNeeded, the ways there are
    # in all, which its pairs' Ways add up to where the candidate ties.
    # @{ Partners; Distance; Undetermined }, a List or $null, long, bool. Pure.
    param([System.Collections.Generic.List[object]]$Found, [hashtable]$Seed, [System.Collections.Generic.List[object]]$Candidates, [int]$SeedPlaceCount, [string]$Choice)
    $byCandidate = [ordered]@{}
    foreach ($pair in $Found) {
        $key = [string]$pair['Candidate']
        $distance = $pair['Distance']
        $at = $pair['SeedPlace']
        if (-not $byCandidate.Contains($key)) {
            $record = $Candidates[$pair['Candidate']]
            # How far off in the seed's own log, where the numbers tell.
            $numbersApart = [long]-1
            if ([object]::ReferenceEquals($record['File'], $Seed['File']) -and $record['RecordNumber'] -ge 0 -and $Seed['RecordNumber'] -ge 0) {
                $numbersApart = [Math]::Abs($record['RecordNumber'] - $Seed['RecordNumber'])
            }
            $byCandidate[$key] = @{
                Record = $record; Id = $record['Id']; Ways = 0; WaysNeeded = $pair['WaysNeeded']; NumbersApart = $numbersApart
                Smallest = [long]::MaxValue; Nearest = @{}; Farthest = @{} # the last two by SeedPlace
            }
        }
        $candidate = $byCandidate[$key]
        $candidate['Ways'] += $pair['Ways']
        $candidate['Smallest'] = [Math]::Min($candidate['Smallest'], $distance)
        if (-not $candidate['Nearest'].ContainsKey($at)) { $candidate['Nearest'][$at] = $distance; $candidate['Farthest'][$at] = $distance }
        $candidate['Nearest'][$at] = [Math]::Min($candidate['Nearest'][$at], $distance)
        $candidate['Farthest'][$at] = [Math]::Max($candidate['Farthest'][$at], $distance)
    }
    $tied = @($byCandidate.Values | Where-Object { $_['Ways'] -eq $_['WaysNeeded'] } |
        Sort-Object -Property { $_['Smallest'] }, { $_['NumbersApart'] }, { $_['Id'] })
    $partners = [System.Collections.Generic.List[object]]::new()
    if ($Choice -ceq 'every') {
        foreach ($candidate in $tied) { $partners.Add($candidate['Record']) }
        $undetermined = $tied.Count -lt $byCandidate.Count
    } else {
        # The nearest is nearer than every other from each place of the seed,
        # or as near and nearer by record number.
        $undetermined = $tied.Count -eq 0
        for ($at = 0; $at -lt $SeedPlaceCount -and -not $undetermined; $at++) {
            $farthest = $tied[0]['Farthest'][$at]
            foreach ($other in $byCandidate.Values) {
                if ([object]::ReferenceEquals($other, $tied[0]) -or -not $other['Nearest'].ContainsKey($at) -or $farthest -lt $other['Nearest'][$at]) { continue }
                $nearerByNumber = $tied[0]['NumbersApart'] -ge 0 -and $tied[0]['NumbersApart'] -lt $other['NumbersApart']
                if ($farthest -gt $other['Nearest'][$at] -or -not $nearerByNumber) { $undetermined = $true; break }
            }
        }
        if (-not $undetermined) { $partners.Add($tied[0]['Record']) }
    }
    if ($partners.Count -eq 0) { return @{ Partners = $null; Distance = [long]-1; Undetermined = $undetermined } }
    return @{ Partners = $partners; Distance = $tied[0]['Smallest']; Undetermined = $undetermined }
}

function Find-PairedRecord {
    # The candidates one rule ties to each seed. -Rule: a row of $JoinRules or
    # $CrossReferences, or of $TakenInRules with what those have and it leaves
    # out; -SeedSide: which side of it the seeds are, 'left' or
    # 'right'. -IdentifierValues: $IdentifierValues by Identifier.
    # @{ Partners; Distances; Undetermined }, an entry a seed: object[] of a
    # List of records (Choice 'nearest' one, 'every' all, nearest first) or
    # $null; long[], ticks to the nearest partner (of several, the smallest),
    # -1 with none; bool[], whether an order or a distance that cannot be told
    # kept a candidate out. BothWays, SoleCandidate, Candidate and ShownOn are
    # not applied here. -WindowsFolder: the host's, '' where not known.
    # -LogFirstTimes: Get-LogFirstTime's, for LeftLogReachesBack.
    # -UnknownBootSeconds: a rule that compares logon IDs in one boot also ties
    # two records of one file, in no boot span either, whose times as written
    # are no further apart than that; below 0, none. A rule of one field
    # (Test-RuleOfOneField) measures its times as written. Pure.
    #
    # Candidates are looked up by compared value (Get-PairingKey), then by
    # place, and taken outwards from the seed's: never every one for each seed.
    param(
        [System.Collections.Generic.List[object]]$Seeds, [System.Collections.Generic.List[object]]$Candidates, [hashtable]$Rule,
        [ValidateSet('left', 'right')][string]$SeedSide, [System.Collections.Generic.Dictionary[string, System.Collections.Generic.List[object]]]$IdentifierValues,
        [hashtable]$HostClock, [string]$WindowsFolder, [int]$UnknownBootSeconds = -1, $LogFirstTimes = $null
    )
    $partners = [object[]]::new($Seeds.Count)
    $distances = [long[]]::new($Seeds.Count)
    $undetermined = [bool[]]::new($Seeds.Count)
    $seedsLeft = $SeedSide -ceq 'left'
    $candidateSide = 'Right'
    if (-not $seedsLeft) { $candidateSide = 'Left' }

    # Whether a partner comes after the seed, before it, or either way.
    $partnerComes = 'either'
    if ($Rule['Order'] -cne 'any') {
        $partnerComes = 'before'
        if ($seedsLeft -eq ($Rule['Order'] -ceq 'left first')) { $partnerComes = 'after' }
    }
    $seedField = $Rule[$SeedSide + 'Field']
    $candidateField = $Rule[$candidateSide + 'Field']
    $comparesPaths = $Rule['Compare'] -ceq 'program path'
    # The further fields of a row of $TakenInRules, each entry split at its '='.
    $alsoEqual = @(foreach ($fields in $Rule['AlsoEqual']) { , $fields.Split([char[]]'=', 3) })
    $notDiffering = @(foreach ($fields in $Rule['NotDiffering']) { , $fields.Split([char[]]'=', 2) })
    $asksMoreFields = $alsoEqual.Count + $notDiffering.Count -gt 0
    $window = [long]$Rule['WindowSeconds'] * 10000000 # below 0: no limit
    $tiesWithoutBoot = $UnknownBootSeconds -ge 0 -and $Rule['SameBoot'] -and $Rule['Identifier'] -ceq 'logon ID'
    $ofOneField = Test-RuleOfOneField -Rule $Rule
    $windowWithoutBoot = [long]$UnknownBootSeconds * 10000000
    if ($window -ge 0 -and $window -lt $windowWithoutBoot) { $windowWithoutBoot = $window }
    $splits = [long[]]@()
    if ($Rule['NotAcross'] -cne '') {
        if (-not $HostClock['Splits'].ContainsKey($Rule['NotAcross'])) {
            throw ('rule ''{0}'': no times held of ''{1}''' -f $Rule['Name'], $Rule['NotAcross'])
        }
        $splits = $HostClock['Splits'][$Rule['NotAcross']]
    }
    $nothingValues = Get-NothingValue -Identifier $Rule['Identifier'] -IdentifierValues $IdentifierValues -Compare $Rule['Compare']

    $seedKeys = Get-PairingKey -Records $Seeds -Field $seedField -Rule $Rule -NothingValues $nothingValues -WindowsFolder $WindowsFolder -WithoutBoot:$tiesWithoutBoot
    $seedPlaces = Get-PairingPlace -Records $Seeds -Field $Rule[$SeedSide + 'Time'] -HostClock $HostClock -WrittenWithoutBoot:$tiesWithoutBoot -AsWritten:$ofOneField
    $candidateKeys = Get-PairingKey -Records $Candidates -Field $candidateField -Rule $Rule -NothingValues $nothingValues -WindowsFolder $WindowsFolder -WithoutBoot:$tiesWithoutBoot
    $candidatePlaces = Get-PairingPlace -Records $Candidates -Field $Rule[$candidateSide + 'Time'] -HostClock $HostClock -WrittenWithoutBoot:$tiesWithoutBoot -AsWritten:$ofOneField
    # The left record's field that the right one's time must be before.
    $limits = $null
    if ($Rule['BeforeLeftField'] -cne '') {
        $leftRecords = $Candidates
        if ($seedsLeft) { $leftRecords = $Seeds }
        $limits = Get-PairingPlace -Records $leftRecords -Field $Rule['BeforeLeftField'] -HostClock $HostClock
    }

    # Every place of every candidate, sorted once, then shared out by key, so
    # that each key's are in order: its places, and beside each the candidate.
    $allPlaces = [System.Collections.Generic.List[long]]::new()
    $allOwners = [System.Collections.Generic.List[int]]::new()
    for ($j = 0; $j -lt $Candidates.Count; $j++) {
        if ($null -eq $candidateKeys[$j] -or $null -eq $candidatePlaces[$j]) { continue }
        foreach ($place in $candidatePlaces[$j]) { $allPlaces.Add($place); $allOwners.Add($j) }
    }
    $sortedPlaces = $allPlaces.ToArray()
    $sortedOwners = $allOwners.ToArray()
    [Array]::Sort($sortedPlaces, $sortedOwners)
    $placesByKey = [System.Collections.Generic.Dictionary[string, System.Collections.Generic.List[long]]]::new()
    $ownersByKey = [System.Collections.Generic.Dictionary[string, System.Collections.Generic.List[int]]]::new()
    for ($n = 0; $n -lt $sortedPlaces.Length; $n++) {
        $key = $candidateKeys[$sortedOwners[$n]]
        if (-not $placesByKey.ContainsKey($key)) {
            $placesByKey[$key] = [System.Collections.Generic.List[long]]::new()
            $ownersByKey[$key] = [System.Collections.Generic.List[int]]::new()
        }
        $placesByKey[$key].Add($sortedPlaces[$n])
        $ownersByKey[$key].Add($sortedOwners[$n])
    }

    for ($i = 0; $i -lt $Seeds.Count; $i++) {
        $distances[$i] = -1
        if ($null -eq $seedKeys[$i] -or $null -eq $seedPlaces[$i] -or -not $placesByKey.ContainsKey($seedKeys[$i])) { continue }
        $seed = $Seeds[$i]
        $places = $placesByKey[$seedKeys[$i]]
        $owners = $ownersByKey[$seedKeys[$i]]
        $found = [System.Collections.Generic.List[object]]::new()
        $seedPlaceCount = $seedPlaces[$i].Length
        # Its key ties it to records in no boot span alone.
        $withoutBoot = $tiesWithoutBoot -and $seed['BootSpan'] -eq -1
        $seedWindow = $window
        if ($withoutBoot) { $seedWindow = $windowWithoutBoot }
        for ($at = 0; $at -lt $seedPlaceCount; $at++) {
            $seedPlace = $seedPlaces[$i][$at]
            # Where a partner may be, both ends in.
            $from = [long]::MinValue
            $to = [long]::MaxValue
            if ($seedWindow -ge 0) { $from = $seedPlace - $seedWindow; $to = $seedPlace + $seedWindow }
            if ($partnerComes -ceq 'after') { $from = $seedPlace }
            if ($partnerComes -ceq 'before') { $to = $seedPlace }
            if ($splits.Length -gt 0) {
                # Not past the nearest split on either side; one at the seed's own place splits nothing.
                $next = [Array]::BinarySearch($splits, $seedPlace)
                if ($next -lt 0) { $next = -bnot $next }
                $last = $next - 1
                while ($last -ge 0 -and $splits[$last] -eq $seedPlace) { $last-- }
                while ($next -lt $splits.Length -and $splits[$next] -eq $seedPlace) { $next++ }
                if ($last -ge 0 -and $splits[$last] -gt $from) { $from = $splits[$last] }
                if ($next -lt $splits.Length -and $splits[$next] -lt $to) { $to = $splits[$next] }
            }
            # Outwards from the seed's place, the nearer side first.
            $after = $places.BinarySearch($seedPlace)
            if ($after -lt 0) { $after = -bnot $after }
            while ($after -gt 0 -and $places[$after - 1] -eq $seedPlace) { $after-- }
            $before = $after - 1
            $farEnough = [long]::MaxValue
            while ($true) {
                $canGoOn = $after -lt $places.Count -and $places[$after] -le $to
                $canGoBack = $before -ge 0 -and $places[$before] -ge $from
                if (-not $canGoOn -and -not $canGoBack) { break }
                if ($canGoOn -and (-not $canGoBack -or $places[$after] - $seedPlace -le $seedPlace - $places[$before])) {
                    $place = $places[$after]
                    $owner = $owners[$after]
                    $distance = $place - $seedPlace
                    $after++
                } else {
                    $place = $places[$before]
                    $owner = $owners[$before]
                    $distance = $seedPlace - $place
                    $before--
                }
                if ($distance -gt $farEnough) { break }
                $candidate = $Candidates[$owner]
                if ($candidate['Id'] -eq $seed['Id']) { continue }
                if ($withoutBoot -and -not [object]::ReferenceEquals($candidate['File'], $seed['File'])) { continue }
                if ($comparesPaths -and -not (Test-VolumeAgree -One $seed['Fields'][$seedField] -Other $candidate['Fields'][$candidateField] -WindowsFolder $WindowsFolder)) { continue }
                if ($Rule['SameAccount'] -or $Rule['LeftLogReachesBack'] -or $asksMoreFields) {
                    $left = $candidate
                    $right = $seed
                    if ($seedsLeft) { $left = $seed; $right = $candidate }
                    if ($Rule['SameAccount'] -and -not (Test-AccountAgree -Left $left -Right $right -SameAccount $Rule['SameAccount'])) { continue }
                    if ($Rule['LeftLogReachesBack'] -and -not (Test-LogReachesBack -Left $left -Right $right -LogFirstTimes $LogFirstTimes)) { continue }
                    if ($asksMoreFields -and -not (Test-AlsoAgree -Left $left -Right $right -AlsoEqual $alsoEqual -NotDiffering $notDiffering -WindowsFolder $WindowsFolder)) { continue }
                }
                if ($distance -eq 0 -and $partnerComes -cne 'either') {
                    # At one place only one log's record numbers tell the order.
                    if (-not [object]::ReferenceEquals($candidate['File'], $seed['File']) -or $candidate['RecordNumber'] -lt 0 -or $seed['RecordNumber'] -lt 0) { continue }
                    if ($partnerComes -ceq 'after' -and $candidate['RecordNumber'] -le $seed['RecordNumber']) { continue }
                    if ($partnerComes -ceq 'before' -and $candidate['RecordNumber'] -ge $seed['RecordNumber']) { continue }
                }
                $ways = 1
                $waysNeeded = $seedPlaceCount * $candidatePlaces[$owner].Length
                if ($null -ne $limits) {
                    $rightPlace = $seedPlace
                    $limitPlaces = $limits[$owner]
                    if ($seedsLeft) { $rightPlace = $place; $limitPlaces = $limits[$i] }
                    if ($null -eq $limitPlaces) { continue }
                    $ways = 0
                    foreach ($limit in $limitPlaces) { if ($rightPlace -lt $limit) { $ways++ } }
                    if ($ways -eq 0) { continue }
                    $waysNeeded *= $limitPlaces.Length
                }
                $found.Add(@{ Candidate = $owner; SeedPlace = $at; Distance = $distance; Ways = $ways; WaysNeeded = $waysNeeded })
                # The nearest is found where it can be read one way alone; what is as near is still looked at.
                if ($waysNeeded -eq 1 -and $Rule['Choice'] -ceq 'nearest') { $farEnough = $distance }
            }
        }
        if ($found.Count -eq 0) { continue }
        if ($found.Count -eq 1 -and $found[0]['Ways'] -eq $found[0]['WaysNeeded']) {
            $partners[$i] = [System.Collections.Generic.List[object]]::new()
            $partners[$i].Add($Candidates[$found[0]['Candidate']])
            $distances[$i] = $found[0]['Distance']
            continue
        }
        $selected = Select-PairedRecord -Found $found -Seed $seed -Candidates $Candidates -SeedPlaceCount $seedPlaceCount -Choice $Rule['Choice']
        $partners[$i] = $selected['Partners']
        $distances[$i] = $selected['Distance']
        $undetermined[$i] = $selected['Undetermined']
    }
    return @{ Partners = $partners; Distances = $distances; Undetermined = $undetermined }
}

# Stage 2: 2-joins/engine
# From event records to occurrences (ADR 0012): the records one action
# wrote, tied by $JoinRules alone. Where a tie is in doubt none is made, and
# the record left apart is listed. Which two records a rule ties is
# Find-PairedRecord's; whose a record is, where several would take it, is
# decided here.
function Group-ActionRecord {
    # The occurrences of one kind of action, by OrderTicks, with what tied
    # them: @{ Occurrences; RuleCounts; Undetermined; Ambiguous }. The kinds
    # of record seed in the action's seed order. For each:
    #   1. Each of its records not yet in an occurrence starts one; those that
    #      an identifier ties are one, the earliest its seed.
    #   2. A rule by time or shared values ties to the seed alone, one record
    #      of each kind at most. So a Prefetch run near a start's Sysmon 1 but
    #      too far from its 4688, the seed, has a row of its own: accepted, as
    #      the two events are nearly always milliseconds apart.
    #   3. A rule by an identifier ties to any member, until none adds more.
    # A record several would take goes to the nearest (Select-NearestClaim).
    # RuleCounts has each rule of the action, 0 where it tied nothing. A
    # record outside the date window is taken only with -IncludeOutside.
    # -LogFirstTimes: Get-LogFirstTime's. Pure.
    param(
        [string]$Action, $RecordsByKind, $Traces, $Rules, $IdentifierValues, $WrittenAt,
        $LaterOccurrences, [string]$Release, [hashtable]$HostClock, [string]$WindowsFolder, $LogFirstTimes = $null, [switch]$IncludeOutside
    )
    # What the functions below share of this one call.
    $joining = @{
        RecordsOfKind    = [System.Collections.Generic.Dictionary[string, System.Collections.Generic.List[object]]]::new()
        TraceOf          = [System.Collections.Generic.Dictionary[int, object]]::new()  # a record's Id to its row of $ActionTraces
        OccurrenceOf     = [System.Collections.Generic.Dictionary[int, object]]::new()  # a record's Id to the occurrence it is in
        KindsToSeed      = [System.Collections.Generic.HashSet[string]]::new()          # whose records may still be free
        LeftApart        = [System.Collections.Generic.HashSet[int]]::new()             # the Ids of records in doubt: tied to none
        RuleCounts       = [System.Collections.Generic.Dictionary[string, int]]::new()
        Undetermined     = [System.Collections.Generic.List[object]]::new()
        Ambiguous        = [System.Collections.Generic.List[object]]::new()
        WithoutSoleLeft  = [System.Collections.Generic.Dictionary[string, object]]::new()  # Get-RecordWithoutSoleLeft's answer by the rule's name
        IdentifierValues = $IdentifierValues; HostClock = $HostClock; Release = $Release; WindowsFolder = $WindowsFolder; LogFirstTimes = $LogFirstTimes
    }
    $occurrences = [System.Collections.Generic.List[object]]::new()
    $identifierRules = [System.Collections.Generic.List[object]]::new()
    $seedRules = [System.Collections.Generic.List[object]]::new()
    if ($Rules.ContainsKey($Action)) {
        foreach ($rule in $Rules[$Action]) {
            $joining['RuleCounts'][$rule['Name']] = 0
            if ($rule['Basis'] -ceq 'identifier') { $identifierRules.Add($rule) } else { $seedRules.Add($rule) }
        }
    }
    # A kind of record with no place in the seed order (0) seeds last; of one
    # event's kinds the narrower first, whose trace says more of the record.
    $seedOrder = @()
    if ($Traces.ContainsKey($Action)) {
        $seedOrder = @($Traces[$Action] | Sort-Object -Property { $_['SeedPlace'] -eq 0 }, { $_['SeedPlace'] },
                { $_['RecordKind'] -creplace '(?<= \d+) .*\z', '' }, { -$_['RecordKind'].Length }, { $_['RecordKind'] })
    }
    foreach ($trace in $seedOrder) {
        $ofKind = [System.Collections.Generic.List[object]]::new()
        if ($RecordsByKind.ContainsKey($trace['RecordKind'])) {
            foreach ($record in $RecordsByKind[$trace['RecordKind']]) {
                if (-not $IncludeOutside -and $record['Placement'] -ceq 'Outside') { continue }
                $ofKind.Add($record)
                if (-not $joining['TraceOf'].ContainsKey($record['Id'])) { $joining['TraceOf'][$record['Id']] = $trace }
            }
        }
        $joining['RecordsOfKind'][$trace['RecordKind']] = $ofKind
        $null = $joining['KindsToSeed'].Add($trace['RecordKind'])
    }

    foreach ($trace in $seedOrder) {
        $null = $joining['KindsToSeed'].Remove($trace['RecordKind'])
        $members = [System.Collections.Generic.List[object]]::new()
        foreach ($record in $joining['RecordsOfKind'][$trace['RecordKind']]) {
            if (-not $joining['OccurrenceOf'].ContainsKey($record['Id'])) { $members.Add($record) }
        }
        if ($members.Count -eq 0) { continue }
        $ties = Find-SeedTie -Seeds $members -RecordKind $trace['RecordKind'] -Rules $identifierRules -Joining $joining
        $seeds = [System.Collections.Generic.List[object]]::new()
        foreach ($record in $members) {
            if ($joining['OccurrenceOf'].ContainsKey($record['Id'])) { continue }
            $occurrence = New-Occurrence -Action $Action -Records @($record) -Traces @($trace)
            $joining['OccurrenceOf'][$record['Id']] = $occurrence
            $occurrences.Add($occurrence)
            $seeds.Add($record)
            if ($ties.ContainsKey($record['Id'])) {
                $tie = $ties[$record['Id']]
                foreach ($other in $tie['Records']) {
                    if ($other['Id'] -ne $record['Id']) { Add-OccurrenceRecord -Occurrence $occurrence -Record $other -Rule $tie['Rule'] -Joining $joining }
                }
            }
        }
        $claims = Find-JoinClaim -Members $seeds -Rules $seedRules -Joining $joining
        $claims = Select-NearestClaim -Claims $claims -Key 'SeedAndKind' -Joining $joining
        $members.AddRange((Add-ClaimedRecord -Claims $claims -Joining $joining))
        while ($members.Count -gt 0) {
            $claims = Find-JoinClaim -Members $members -Rules $identifierRules -Joining $joining
            $members = Add-ClaimedRecord -Claims $claims -Joining $joining
        }
    }

    Complete-Occurrence -Occurrences $occurrences
    if ($WrittenAt.ContainsKey($Action)) {
        foreach ($row in $WrittenAt[$Action]) {
            Set-PlaceBeforeLaterAction -Occurrences $occurrences -WrittenAtRow $row -LaterOccurrences $LaterOccurrences -Joining $joining
        }
    }
    return @{
        Occurrences  = Get-OccurrenceInOrder -Occurrences $occurrences
        RuleCounts   = $joining['RuleCounts']
        Undetermined = $joining['Undetermined']
        Ambiguous    = $joining['Ambiguous']
    }
}

function Find-SeedTie {
    # The records of one kind that an identifier ties to each other: a
    # Dictionary[int, object], a record's Id to @{ Records; Rule }, there for
    # each of them. Two fields, such as a linked pair of logons: a tie only
    # where each is the other's nearest, so that it is the same whichever
    # seeds. One field compared with itself, at any distance and in any order,
    # such as a report's ID: every record of the same value, in -Seeds' order.
    param($Seeds, [string]$RecordKind, $Rules, [hashtable]$Joining)
    $ties = [System.Collections.Generic.Dictionary[int, object]]::new()
    foreach ($rule in $Rules) {
        if ($rule['LeftKind'] -cne $RecordKind -or $rule['RightKind'] -cne $RecordKind) { continue }
        if ($rule['LeftField'] -ceq $rule['RightField'] -and $rule['Choice'] -ceq 'every' -and $rule['Order'] -ceq 'any' -and $rule['WindowSeconds'] -eq -1) {
            $nothingValues = Get-NothingValue -Identifier $rule['Identifier'] -IdentifierValues $Joining['IdentifierValues'] -Compare $rule['Compare']
            $keys = Get-PairingKey -Records $Seeds -Field $rule['LeftField'] -Rule $rule -NothingValues $nothingValues
            $tieOf = [System.Collections.Generic.Dictionary[string, object]]::new()
            for ($i = 0; $i -lt $Seeds.Count; $i++) {
                if ($null -eq $keys[$i]) { continue }
                if (-not $tieOf.ContainsKey($keys[$i])) { $tieOf[$keys[$i]] = @{ Records = [System.Collections.Generic.List[object]]::new(); Rule = $rule } }
                $tieOf[$keys[$i]]['Records'].Add($Seeds[$i])
                $ties[$Seeds[$i]['Id']] = $tieOf[$keys[$i]]
            }
            continue
        }
        $partners = Find-NearestPartner -Askers $Seeds -Candidates $Seeds -Rule $rule -AskerSide 'left' -Joining $Joining
        $partnerOf = [System.Collections.Generic.Dictionary[int, object]]::new()
        for ($i = 0; $i -lt $Seeds.Count; $i++) {
            if ($null -ne $partners[$i]) { $partnerOf[$Seeds[$i]['Id']] = $partners[$i]['Record'] }
        }
        foreach ($id in $partnerOf.Keys) {
            $partner = $partnerOf[$id]
            if ($partnerOf.ContainsKey($partner['Id']) -and $partnerOf[$partner['Id']]['Id'] -eq $id) {
                $ties[$id] = @{ Records = @($partner); Rule = $rule }
            }
        }
    }
    return $ties
}

function Find-JoinClaim {
    # What the rules would add to the occurrences -Members are in: a
    # List[object] of @{ Occurrence; Record; RecordId; SeedAndKind; Distance;
    # Open; Rule }, only of records in no occurrence and not left apart. Open:
    # a time the rule compares, of either record, has more than one place, so
    # that the distance is open, and Distance is the least it can be.
    # A rule with Choice 'every' is asked the other way round, each free
    # record for its nearest member, which finds the same records and the
    # distance of each.
    param($Members, $Rules, [hashtable]$Joining)
    $claims = [System.Collections.Generic.List[object]]::new()
    # A clock never set gives every time one place.
    $clockWasSet = $Joining['HostClock']['Map'].Count -gt 1
    foreach ($rule in $Rules) {
        foreach ($memberSide in @('left', 'right')) {
            # One that holds both ways is asked on both sides at once.
            if ($rule['BothWays'] -and $memberSide -ceq 'right') { continue }
            $memberKind = $rule['LeftKind']; $otherKind = $rule['RightKind']; $otherSide = 'right'
            if ($memberSide -ceq 'right') { $memberKind = $rule['RightKind']; $otherKind = $rule['LeftKind']; $otherSide = 'left' }
            # A kind not to seed any more has every record in an occurrence.
            if (-not $Joining['KindsToSeed'].Contains($otherKind)) { continue }
            $askers = [System.Collections.Generic.List[object]]::new()
            foreach ($member in $Members) { if ($member['Kinds'] -ccontains $memberKind) { $askers.Add($member) } }
            if ($askers.Count -eq 0) { continue }
            $others = $Joining['RecordsOfKind'][$otherKind]
            $membersAsk = $rule['Choice'] -ceq 'nearest'
            if ($membersAsk) {
                $partners = Find-NearestPartner -Askers $askers -Candidates $others -Rule $rule -AskerSide $memberSide -Joining $Joining
            } else {
                $asked = $askers
                $askers = [System.Collections.Generic.List[object]]::new()
                foreach ($record in $others) {
                    if (-not $Joining['OccurrenceOf'].ContainsKey($record['Id']) -and -not $Joining['LeftApart'].Contains($record['Id'])) { $askers.Add($record) }
                }
                $partners = Find-NearestPartner -Askers $askers -Candidates $asked -Rule $rule -AskerSide $otherSide -Joining $Joining
            }
            for ($i = 0; $i -lt $askers.Count; $i++) {
                if ($null -eq $partners[$i]) { continue }
                $member = $askers[$i]; $record = $partners[$i]['Record']
                if (-not $membersAsk) { $member = $record; $record = $askers[$i] }
                if ($Joining['OccurrenceOf'].ContainsKey($record['Id']) -or $Joining['LeftApart'].Contains($record['Id'])) { continue }
                $occurrence = $Joining['OccurrenceOf'][$member['Id']]
                # A tie in no boot, or of one field, is by the times as written, so its distance is known.
                $open = $clockWasSet -and -not (Test-RuleOfOneField -Rule $rule) -and -not ($rule['SameBoot'] -and $record['BootSpan'] -eq -1) -and
                    ((Test-SeveralPlace -Record $member -Field $rule[$memberSide + 'Time'] -HostClock $Joining['HostClock']) -or
                        (Test-SeveralPlace -Record $record -Field $rule[$otherSide + 'Time'] -HostClock $Joining['HostClock']))
                $claims.Add(@{
                    Open = $open
                    Occurrence = $occurrence; Record = $record; RecordId = $record['Id']; Distance = $partners[$i]['Distance']; Rule = $rule
                    SeedAndKind = [string]$occurrence['Records'][0]['Id'] + '|' + $otherKind
                })
            }
        }
    }
    return ,$claims
}

function Test-SeveralPlace {
    # Whether one time of a record has more than one place on the host's
    # clock, which was set back over it. Pure.
    param([hashtable]$Record, [string]$Field, [hashtable]$HostClock)
    return (Get-RecordPlace -Record $Record -RecordKind $Record['Kinds'][0] -Field $Field -HostClock $HostClock).Length -gt 1
}

function Find-NearestPartner {
    # For each of -Askers, on -AskerSide of the rule, the nearest of
    # -Candidates it ties: object[], @{ Record; Distance } or $null. An asker
    # whose partner is in doubt has none, and is left apart: ambiguous where
    # two records are equally near, else undetermined. Of a rule with
    # SoleCandidate, a right record that several left ones could be tied to has
    # none either (Get-RecordWithoutSoleLeft).
    param($Askers, $Candidates, [hashtable]$Rule, [string]$AskerSide, [hashtable]$Joining)
    $given = @{
        IdentifierValues = $Joining['IdentifierValues']; HostClock = $Joining['HostClock']; WindowsFolder = $Joining['WindowsFolder']
        UnknownBootSeconds = $UnknownBootSeconds; LogFirstTimes = $Joining['LogFirstTimes']
    }
    $withoutSoleLeft = [System.Collections.Generic.HashSet[int]]::new()
    if ($Rule['SoleCandidate']) { $withoutSoleLeft = Get-RecordWithoutSoleLeft -Rule $Rule -Given $given -Joining $Joining }
    $allowed = $Candidates
    if ($AskerSide -ceq 'left' -and $withoutSoleLeft.Count -gt 0) {
        $allowed = [System.Collections.Generic.List[object]]::new()
        foreach ($candidate in $Candidates) { if (-not $withoutSoleLeft.Contains($candidate['Id'])) { $allowed.Add($candidate) } }
    }
    $nearestRule = $Rule.Clone()
    $nearestRule['Choice'] = 'nearest'
    if ($Rule['BothWays']) {
        $answer = Find-PartnerBothWays -Askers $Askers -Candidates $allowed -NearestRule $nearestRule -Given $given
    } else {
        $answer = Find-PairedRecord -Seeds $Askers -Candidates $allowed -Rule $nearestRule -SeedSide $AskerSide @given
    }
    $partners = [object[]]::new($Askers.Count)
    $inDoubt = [System.Collections.Generic.List[object]]::new()
    for ($i = 0; $i -lt $Askers.Count; $i++) {
        if ($AskerSide -ceq 'right' -and $withoutSoleLeft.Contains($Askers[$i]['Id'])) { continue }
        if ($answer['Undetermined'][$i]) {
            $inDoubt.Add($Askers[$i])
        } elseif ($null -ne $answer['Partners'][$i]) {
            $partners[$i] = @{ Record = $answer['Partners'][$i][0]; Distance = $answer['Distances'][$i] }
        }
    }
    if ($inDoubt.Count -gt 0) {
        # Asked for every partner, only what cannot be told is undetermined.
        $everyRule = $Rule.Clone()
        $everyRule['Choice'] = 'every'
        $answer = Find-PairedRecord -Seeds $inDoubt -Candidates $allowed -Rule $everyRule -SeedSide $AskerSide @given
        for ($i = 0; $i -lt $inDoubt.Count; $i++) {
            $list = 'Ambiguous'
            if ($answer['Undetermined'][$i]) { $list = 'Undetermined' }
            Add-RecordLeftApart -Record $inDoubt[$i] -Rule $Rule -List $list -Joining $Joining
        }
    }
    return ,$partners
}

function Get-RecordWithoutSoleLeft {
    # The right records of a rule with SoleCandidate that it ties to nothing: a
    # HashSet[int] of their Ids. The rule allows two left records or more for
    # them, one in an occurrence already among them, or whether it allows one
    # cannot be told. Each is left apart and listed, once for the rule: the
    # answer is kept in -Joining. -Given: Find-PairedRecord's.
    param([hashtable]$Rule, [hashtable]$Given, [hashtable]$Joining)
    if ($Joining['WithoutSoleLeft'].ContainsKey($Rule['Name'])) { return ,$Joining['WithoutSoleLeft'][$Rule['Name']] }
    $ids = [System.Collections.Generic.HashSet[int]]::new()
    $Joining['WithoutSoleLeft'][$Rule['Name']] = $ids
    $rights = $Joining['RecordsOfKind'][$Rule['RightKind']]
    $everyRule = $Rule.Clone()
    $everyRule['Choice'] = 'every'
    $answer = Find-PairedRecord -Seeds $rights -Candidates $Joining['RecordsOfKind'][$Rule['LeftKind']] -Rule $everyRule -SeedSide 'right' @Given
    for ($i = 0; $i -lt $rights.Count; $i++) {
        $isSeveral = $null -ne $answer['Partners'][$i] -and $answer['Partners'][$i].Count -gt 1
        if (-not $isSeveral -and -not $answer['Undetermined'][$i]) { continue }
        $null = $ids.Add($rights[$i]['Id'])
        if ($isSeveral) {
            Add-RecordLeftApart -Record $rights[$i] -Rule $Rule -List 'Ambiguous' -Joining $Joining -Why 'more than one record it may belong to'
        } else {
            Add-RecordLeftApart -Record $rights[$i] -Rule $Rule -List 'Undetermined' -Joining $Joining
        }
    }
    return ,$ids
}

function Find-PartnerBothWays {
    # The nearest of -Candidates each asker is tied to on both sides of a
    # rule with BothWays, in Find-PairedRecord's form. One nearer that is
    # tied on one side alone is no partner, and hides none. -Given: what
    # every call of Find-PairedRecord is given.
    param($Askers, $Candidates, [hashtable]$NearestRule, [hashtable]$Given)
    $everyRule = $NearestRule.Clone()
    $everyRule['Choice'] = 'every'
    $onLeft = Find-PairedRecord -Seeds $Askers -Candidates $Candidates -Rule $everyRule -SeedSide 'left' @Given
    $onRight = Find-PairedRecord -Seeds $Askers -Candidates $Candidates -Rule $everyRule -SeedSide 'right' @Given
    $answer = @{ Partners = [object[]]::new($Askers.Count); Distances = [long[]]::new($Askers.Count); Undetermined = [bool[]]::new($Askers.Count) }
    for ($i = 0; $i -lt $Askers.Count; $i++) {
        $answer['Distances'][$i] = -1
        $lefts = $onLeft['Partners'][$i]
        $rights = $onRight['Partners'][$i]
        if (($null -eq $lefts -and -not $onLeft['Undetermined'][$i]) -or ($null -eq $rights -and -not $onRight['Undetermined'][$i])) { continue }
        if ($onLeft['Undetermined'][$i] -or $onRight['Undetermined'][$i]) { $answer['Undetermined'][$i] = $true; continue }
        $onBoth = [System.Collections.Generic.List[object]]::new()
        foreach ($record in $lefts) { if ($rights.Contains($record)) { $onBoth.Add($record) } }
        if ($onBoth.Count -eq 0) { continue }
        if ($lefts.Count -eq 1) {
            $answer['Partners'][$i] = $onBoth
            $answer['Distances'][$i] = $onLeft['Distances'][$i]
            continue
        }
        # IDs used again within a boot, so seldom enough to ask one by one.
        $asker = [System.Collections.Generic.List[object]]::new()
        $asker.Add($Askers[$i])
        $nearest = Find-PairedRecord -Seeds $asker -Candidates $onBoth -Rule $NearestRule -SeedSide 'left' @Given
        foreach ($field in @('Partners', 'Distances', 'Undetermined')) { $answer[$field][$i] = $nearest[$field][0] }
    }
    return $answer
}

function Add-RecordLeftApart {
    # Lists a record in doubt, once a rule, and keeps it from any later tie.
    # -Why: the reason run.log gives, where it is not the list's own.
    param([hashtable]$Record, [hashtable]$Rule, [ValidateSet('Ambiguous', 'Undetermined')][string]$List, [hashtable]$Joining, [string]$Why = '')
    $reason = $Why
    if ($reason -ceq '') { $reason = @{ Ambiguous = 'two records equally near'; Undetermined = 'its order or distance cannot be told' }[$List] }
    $null = $Joining['LeftApart'].Add($Record['Id'])
    $Joining[$List].Add(@{ Record = $Record; Rule = $Rule['Name']; Why = $reason })
}

function Select-NearestClaim {
    # Of the claims alike in -Key, the nearest: by 'SeedAndKind' the one
    # record of a kind a seed ties, by 'RecordId' the one occurrence a record
    # goes to. Where two are equally near, none: the seed, or the record, is
    # ambiguous. Nor where the nearest is Open and has a rival: that one may
    # be the nearer, so it is undetermined. Returns a List[object]; the claim
    # that lost gets nothing else in its place.
    param($Claims, [ValidateSet('SeedAndKind', 'RecordId')][string]$Key, [hashtable]$Joining)
    $nearest = [System.Collections.Generic.Dictionary[string, object]]::new()
    $equal = [System.Collections.Generic.HashSet[string]]::new()
    $withRival = [System.Collections.Generic.HashSet[string]]::new()
    $keys = [System.Collections.Generic.List[string]]::new()
    foreach ($claim in $Claims) {
        $of = [string]$claim[$Key]
        if (-not $nearest.ContainsKey($of)) {
            $keys.Add($of)
            $nearest[$of] = $claim
            continue
        }
        $other = $nearest[$of]
        # Two rules, or two members, can claim one record for one occurrence.
        $same = $claim['RecordId'] -eq $other['RecordId'] -and [object]::ReferenceEquals($claim['Occurrence'], $other['Occurrence'])
        if (-not $same) { $null = $withRival.Add($of) }
        if ($claim['Distance'] -gt $other['Distance']) { continue }
        if ($claim['Distance'] -lt $other['Distance']) {
            $nearest[$of] = $claim
            $null = $equal.Remove($of)
        } elseif (-not $same) {
            $null = $equal.Add($of)
        }
    }
    $selected = [System.Collections.Generic.List[object]]::new()
    foreach ($of in $keys) {
        $claim = $nearest[$of]
        $open = $claim['Open'] -and $withRival.Contains($of)
        if (-not $equal.Contains($of) -and -not $open) { $selected.Add($claim); continue }
        $record = $claim['Record']
        if ($Key -ceq 'SeedAndKind') { $record = $claim['Occurrence']['Records'][0] }
        $list = 'Ambiguous'
        if ($open) { $list = 'Undetermined' }
        Add-RecordLeftApart -Record $record -Rule $claim['Rule'] -List $list -Joining $Joining
    }
    return ,$selected
}

function Add-ClaimedRecord {
    # Puts each claimed record in the occurrence nearest to it; returns the
    # records added, a List[object].
    param($Claims, [hashtable]$Joining)
    $added = [System.Collections.Generic.List[object]]::new()
    foreach ($claim in (Select-NearestClaim -Claims $Claims -Key 'RecordId' -Joining $Joining)) {
        Add-OccurrenceRecord -Occurrence $claim['Occurrence'] -Record $claim['Record'] -Rule $claim['Rule'] -Joining $Joining
        $added.Add($claim['Record'])
    }
    return ,$added
}

function Add-OccurrenceRecord {
    # Puts one record in an occurrence by one rule, with the caveats that
    # rule brings, once a rule.
    param([hashtable]$Occurrence, [hashtable]$Record, [hashtable]$Rule, [hashtable]$Joining)
    $Occurrence['Records'] += $Record
    $Occurrence['Traces'] += $Joining['TraceOf'][$Record['Id']]
    $Joining['OccurrenceOf'][$Record['Id']] = $Occurrence
    $name = $Rule['Name']
    $Joining['RuleCounts'][$name]++
    if ($Occurrence['JoinRules'] -ccontains $name) { return }
    $Occurrence['JoinRules'] = [string[]]($Occurrence['JoinRules'] + $name)
    if ($Rule['Candidate']) {
        $Occurrence['Caveats'] = [string[]]($Occurrence['Caveats'] + ('join: rests on an identifier not known to be unique ({0})' -f $name))
    }
    if ($Rule['ShownOn'].Count -gt 0 -and $Rule['ShownOn'] -cnotcontains $Joining['Release']) {
        $Occurrence['Caveats'] = [string[]]($Occurrence['Caveats'] + ('join: not shown on this release ({0})' -f $name))
    }
}

function Complete-Occurrence {
    # Once the occurrences have all their records: puts those after the seed
    # in order, the foundational first, each part by OrderTicks, then Id, and
    # says whether each is shown and where it is placed.
    param($Occurrences)
    foreach ($occurrence in $Occurrences) {
        $records = $occurrence['Records']
        if ($records.Count -gt 2) {
            $rest = @(for ($i = 1; $i -lt $records.Count; $i++) { @{ Record = $records[$i]; Trace = $occurrence['Traces'][$i] } }) |
                Sort-Object -Property { $_['Trace']['Part'] -cne 'foundational' }, { $_['Record']['OrderTicks'] }, { $_['Record']['Id'] }
            $occurrence['Records'] = [object[]](@($records[0]) + @(foreach ($one in $rest) { $one['Record'] }))
            $occurrence['Traces'] = [object[]](@($occurrence['Traces'][0]) + @(foreach ($one in $rest) { $one['Trace'] }))
        }
        foreach ($trace in $occurrence['Traces']) { if ($trace['Part'] -ceq 'foundational') { $occurrence['Shown'] = $true } }
        foreach ($record in $records) {
            $ticks = $record['OrderTicks']
            if ($ticks -ne -1 -and ($occurrence['OrderTicks'] -eq -1 -or $ticks -lt $occurrence['OrderTicks'])) { $occurrence['OrderTicks'] = $ticks }
        }
    }
}

function Set-PlaceBeforeLaterAction {
    # Places each occurrence whose seed is written only at a later action (a
    # row of $WrittenAt) just before the one it was written at, the nearest
    # before its earliest record within the window; -1 where there is none,
    # or the clock's steps leave open which.
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '',
        Justification = 'Sets fields of occurrences in memory; changes nothing outside them.')]
    param($Occurrences, [hashtable]$WrittenAtRow, $LaterOccurrences, [hashtable]$Joining)
    $placed = [System.Collections.Generic.List[object]]::new()
    $written = [System.Collections.Generic.List[object]]::new()
    foreach ($occurrence in $Occurrences) {
        if ($occurrence['Traces'][0]['RecordKind'] -cne $WrittenAtRow['RecordKind']) { continue }
        $placed.Add($occurrence)
        $written.Add((Get-EarliestRecord -Occurrence $occurrence))
        $occurrence['WrittenLater'] = $true
        $occurrence['OrderTicks'] = [long]-1
    }
    if ($placed.Count -eq 0 -or -not $LaterOccurrences.ContainsKey($WrittenAtRow['LaterAction'])) { return }
    $placeOf = [System.Collections.Generic.Dictionary[int, long]]::new()
    $candidates = [System.Collections.Generic.List[object]]::new()
    foreach ($later in $LaterOccurrences[$WrittenAtRow['LaterAction']]) {
        $record = Get-EarliestRecord -Occurrence $later
        $candidates.Add($record)
        $placeOf[$record['Id']] = Get-EarliestPlace -Occurrence $later -HostClock $Joining['HostClock']
    }
    # A tie by time alone, in $JoinRules' form.
    $rule = @{
        Name = 'written at a later action'; LeftKind = $WrittenAtRow['RecordKind']; LeftField = ''; LeftTime = 'TimeCreated'
        RightKind = ''; RightField = ''; RightTime = 'TimeCreated'; Basis = 'time'; Identifier = ''; Compare = 'none'
        Order = 'right first'; Choice = 'nearest'; BeforeLeftField = ''; NotAcross = ''
        WindowSeconds = $WrittenAtRow['WindowSeconds']; SameBoot = $false
    }
    $answer = Find-PairedRecord -Seeds $written -Candidates $candidates -Rule $rule -SeedSide 'left' `
        -IdentifierValues $Joining['IdentifierValues'] -HostClock $Joining['HostClock']
    for ($i = 0; $i -lt $placed.Count; $i++) {
        $found = $answer['Partners'][$i]
        if ($null -ne $found) { $placed[$i]['OrderTicks'] = $placeOf[$found[0]['Id']] - 1 }
    }
}

function Get-EarliestRecord {
    # The record an occurrence was first written by: the first of its records
    # with the smallest OrderTicks; one with no time only where all are.
    param([hashtable]$Occurrence)
    $earliest = $null
    foreach ($record in $Occurrence['Records']) {
        if ($null -eq $earliest -or ($record['OrderTicks'] -ne -1 -and
                ($earliest['OrderTicks'] -eq -1 -or $record['OrderTicks'] -lt $earliest['OrderTicks']))) { $earliest = $record }
    }
    return $earliest
}

function Get-EarliestPlace {
    # The first place an action's records give it: by when one was written, or
    # by the field that dates one, such as a start's own time, which lies
    # before its record was written. Pure.
    param([hashtable]$Occurrence, [hashtable]$HostClock)
    $earliest = $Occurrence['OrderTicks']
    for ($i = 0; $i -lt $Occurrence['Records'].Count; $i++) {
        $field = $Occurrence['Traces'][$i]['TimeField']
        $record = $Occurrence['Records'][$i]
        if ($field -ceq '' -or $field -ceq $record['TimeField']) { continue }
        foreach ($place in (Get-RecordPlace -Record $record -RecordKind $record['Kinds'][0] -Field $field -HostClock $HostClock)) {
            if ($place -lt $earliest) { $earliest = $place }
        }
    }
    return $earliest
}

function Get-OccurrenceInOrder {
    # The occurrences by OrderTicks, then their seeds' Id: a List[object].
    # One kind of record alone comes in order, so it is sorted only where not.
    param($Occurrences)
    $inOrder = $true
    for ($i = 1; $i -lt $Occurrences.Count; $i++) {
        if ($Occurrences[$i]['OrderTicks'] -lt $Occurrences[$i - 1]['OrderTicks']) { $inOrder = $false; break }
    }
    if ($inOrder) { return ,$Occurrences }
    $sorted = [System.Collections.Generic.List[object]]::new($Occurrences.Count)
    foreach ($occurrence in ($Occurrences | Sort-Object -Property { $_['OrderTicks'] }, { $_['Records'][0]['Id'] })) { $sorted.Add($occurrence) }
    return ,$sorted
}

function Get-RecordsRunAs {
    # The SID of the account a program ran as, by the first of -Records, all of
    # one occurrence, that gives one in a field -Rules compare (SameAccount), ''
    # where none does. -Side: the side of the rules the records are on. Pure.
    param($Records, $Rules, [ValidateSet('left', 'right')][string]$Side)
    $at = 0
    if ($Side -ceq 'right') { $at = 2 }
    foreach ($rule in $Rules) {
        if (-not $rule['SameAccount']) { continue }
        foreach ($record in $Records) {
            $sid = Get-AccountRunAs -Record $record -RecordKind $rule['SameAccount'][$at] -Field $rule['SameAccount'][$at + 1]
            if ($sid.Length -gt 0) { return $sid }
        }
    }
    return ''
}

function Get-LeastDistance {
    # The ticks between two times, the least over their places (Get-PairingPlace). Pure.
    param([long[]]$One, [long[]]$Other)
    $least = [long]::MaxValue
    foreach ($place in $One) { foreach ($otherPlace in $Other) { $least = [Math]::Min($least, [Math]::Abs($place - $otherPlace)) } }
    return $least
}

function Find-EveryClaim {
    # Every tie of -Records, on the right side of -Rules, to a record of an
    # occurrence, -Members: a List[object] of claims as Find-JoinClaim gives
    # them, but not the nearest alone. A record with a tie that cannot be told
    # has none, and is listed.
    param([System.Collections.Generic.List[object]]$Records, $Members, $Rules, [hashtable]$Joining)
    $given = @{ IdentifierValues = $Joining['IdentifierValues']; HostClock = $Joining['HostClock']; WindowsFolder = $Joining['WindowsFolder']; LogFirstTimes = $Joining['LogFirstTimes'] }
    $claims = [System.Collections.Generic.List[object]]::new()
    foreach ($rule in $Rules) {
        $candidates = [System.Collections.Generic.List[object]]::new()
        foreach ($member in $Members) { if ($member['Kinds'] -ccontains $rule['LeftKind']) { $candidates.Add($member) } }
        if ($candidates.Count -eq 0) { continue }
        $everyRule = $rule.Clone()
        $everyRule['Choice'] = 'every'
        $answer = Find-PairedRecord -Seeds $Records -Candidates $candidates -Rule $everyRule -SeedSide 'right' @given
        $places = Get-PairingPlace -Records $Records -Field $rule['RightTime'] -HostClock $Joining['HostClock']
        for ($i = 0; $i -lt $Records.Count; $i++) {
            if ($answer['Undetermined'][$i]) { Add-RecordLeftApart -Record $Records[$i] -Rule $rule -List 'Undetermined' -Joining $Joining }
            $partners = $answer['Partners'][$i]
            if ($null -eq $partners) { continue }
            $partnerPlaces = Get-PairingPlace -Records $partners -Field $rule['LeftTime'] -HostClock $Joining['HostClock']
            for ($n = 0; $n -lt $partners.Count; $n++) {
                $occurrence = $Joining['OccurrenceOf'][$partners[$n]['Id']]
                $claims.Add(@{
                    Open = $places[$i].Length -gt 1 -or $partnerPlaces[$n].Length -gt 1
                    Occurrence = $occurrence; Record = $Records[$i]; RecordId = $Records[$i]['Id']; Rule = $rule
                    Distance = Get-LeastDistance -One $places[$i] -Other $partnerPlaces[$n]
                    SeedAndKind = [string]$occurrence['Records'][0]['Id'] + '|' + $rule['RightKind']
                })
            }
        }
    }
    $told = [System.Collections.Generic.List[object]]::new()
    foreach ($claim in $claims) { if (-not $Joining['LeftApart'].Contains($claim['RecordId'])) { $told.Add($claim) } }
    return ,$told
}

function Group-EitherActionRecord {
    # The occurrences of the kinds of action that some kinds of record are at
    # without saying which (-Rows, $EitherActionRecords): a Dictionary, the
    # kind of action to Group-ActionRecord's answer; empty where no such record
    # was read. Those of Actions are made without any of these kinds. The
    # records of the kinds with one Otherwise are joined with one another as
    # that action, and each occurrence of it then chooses among those of
    # Actions as a whole (Join-EitherActionRecord). One in none stays as it is.
    # -Given: Group-ActionRecord's parameters but Action.
    param([object[]]$Rows, [hashtable]$Given)
    $grouped = [System.Collections.Generic.Dictionary[string, object]]::new()
    $read = @($Rows | Where-Object { $Given['RecordsByKind'].ContainsKey($_['RecordKind']) })
    if ($read.Count -eq 0) { return $grouped }
    $without = $Given.Clone()
    $without['RecordsByKind'] = [System.Collections.Generic.Dictionary[string, System.Collections.Generic.List[object]]]::new($Given['RecordsByKind'])
    foreach ($row in $read) { $null = $without['RecordsByKind'].Remove($row['RecordKind']) }
    foreach ($row in $read) {
        foreach ($action in $row['Actions']) { if (-not $grouped.ContainsKey($action)) { $grouped[$action] = Group-ActionRecord -Action $action @without } }
    }
    foreach ($row in $read) { $without['RecordsByKind'][$row['RecordKind']] = $Given['RecordsByKind'][$row['RecordKind']] }
    foreach ($row in $read) {
        if ($grouped.ContainsKey($row['Otherwise'])) { continue }
        $grouped[$row['Otherwise']] = Group-ActionRecord -Action $row['Otherwise'] @without
        Join-EitherActionRecord -Rows @($read | Where-Object { $_['Otherwise'] -ceq $row['Otherwise'] }) -Given $Given -Grouped $grouped
    }
    return $grouped
}

function Join-EitherActionRecord {
    # Puts each occurrence of the action Otherwise that -Rows, rows of
    # $EitherActionRecords, have in common in the one it chooses of the
    # occurrences of their Actions, and takes it out of its own; both are in
    # -Grouped (Group-EitherActionRecord's), where those left apart are listed
    # with Otherwise. One chooses, of all those that a rule by time or shared
    # values ties any of its records to, the nearest; equally near to two,
    # neither. An occurrence of Actions stands where any of its event records
    # does, one with no event where its seed does; one that names another
    # account its program ran as is none of the record's. One that several
    # choose keeps the nearest. The kinds are on the right side of their rules.
    # One of a kind that is no trace of the chosen action itself, as a
    # shortcut's value of a start, goes along as one that only adds to it.
    # -Given: as there.
    param([object[]]$Rows, [hashtable]$Given, $Grouped)
    $otherwise = $Rows[0]['Otherwise']
    $joining = @{
        TraceOf          = [System.Collections.Generic.Dictionary[int, object]]::new()
        OccurrenceOf     = [System.Collections.Generic.Dictionary[int, object]]::new()
        LeftApart        = [System.Collections.Generic.HashSet[int]]::new()
        RuleCounts       = [System.Collections.Generic.Dictionary[string, int]]::new()
        Undetermined     = [System.Collections.Generic.List[object]]::new()
        Ambiguous        = [System.Collections.Generic.List[object]]::new()
        IdentifierValues = $Given['IdentifierValues']; HostClock = $Given['HostClock']; Release = $Given['Release']; WindowsFolder = $Given['WindowsFolder']
    }
    # The rules that made the occurrences that choose, for the records that go with the one that is claimed.
    $ownRules = @{}
    if ($Given['Rules'].ContainsKey($otherwise)) { foreach ($rule in $Given['Rules'][$otherwise]) { $ownRules[$rule['Name']] = $rule; $joining['RuleCounts'][$rule['Name']] = 0 } }
    $choosing = [System.Collections.Generic.Dictionary[int, object]]::new() # a record's Id to the occurrence of Otherwise it is in
    foreach ($occurrence in $Grouped[$otherwise]['Occurrences']) { foreach ($record in $occurrence['Records']) { $choosing[$record['Id']] = $occurrence } }

    $claims = [System.Collections.Generic.List[object]]::new()
    $traceOf = @{} # by kind of record and action
    $allRules = [System.Collections.Generic.List[object]]::new()
    foreach ($row in $Rows) {
        $kind = $row['RecordKind']
        $rules = [System.Collections.Generic.List[object]]::new()
        foreach ($action in $row['Actions']) {
            foreach ($trace in $Given['Traces'][$action]) { if ($trace['RecordKind'] -ceq $kind) { $traceOf[$kind + "`n" + $action] = $trace } }
            foreach ($rule in $Given['Rules'][$action]) {
                if ($rule['Basis'] -ceq 'identifier' -or @($rule['LeftKind'], $rule['RightKind']) -cnotcontains $kind) { continue }
                $rules.Add($rule)
                $joining['RuleCounts'][$rule['Name']] = 0
            }
        }
        $allRules.AddRange($rules)

        # What an occurrence is found by, each with the SID its program ran as, '' where it names none.
        $members = [System.Collections.Generic.List[object]]::new()
        $sidOfMember = [System.Collections.Generic.Dictionary[int, string]]::new()
        foreach ($action in $row['Actions']) {
            foreach ($occurrence in $Grouped[$action]['Occurrences']) {
                $sid = Get-RecordsRunAs -Records $occurrence['Records'] -Rules $rules -Side 'left'
                foreach ($record in $occurrence['Records']) {
                    if ($record['EventId'] -lt 0 -and -not [object]::ReferenceEquals($record, $occurrence['Records'][0])) { continue }
                    $members.Add($record)
                    $sidOfMember[$record['Id']] = $sid
                    $joining['OccurrenceOf'][$record['Id']] = $occurrence
                }
            }
        }
        $recordsOfSid = [System.Collections.Generic.Dictionary[string, System.Collections.Generic.List[object]]]::new([StringComparer]::OrdinalIgnoreCase)
        foreach ($record in $Given['RecordsByKind'][$kind]) {
            if (-not $choosing.ContainsKey($record['Id'])) { continue } # outside the date window
            $sid = Get-RecordsRunAs -Records @($record) -Rules $rules -Side 'right'
            if (-not $recordsOfSid.ContainsKey($sid)) { $recordsOfSid[$sid] = [System.Collections.Generic.List[object]]::new() }
            $recordsOfSid[$sid].Add($record)
        }
        foreach ($sid in $recordsOfSid.Keys) {
            $agreeing = [System.Collections.Generic.List[object]]::new()
            foreach ($member in $members) {
                $memberSid = $sidOfMember[$member['Id']]
                if ($sid.Length -eq 0 -or $memberSid.Length -eq 0 -or $memberSid -eq $sid) { $agreeing.Add($member) }
            }
            $claims.AddRange((Find-EveryClaim -Records $recordsOfSid[$sid] -Members $agreeing -Rules $rules -Joining $joining))
        }
    }

    # A claim stands for the whole occurrence its record is in, by the Id of its first record; none stands where one of its records is in doubt.
    $whole = [System.Collections.Generic.List[object]]::new()
    foreach ($claim in $claims) {
        $records = $choosing[$claim['RecordId']]['Records']
        if (@($records | Where-Object { $joining['LeftApart'].Contains($_['Id']) }).Count -gt 0) { continue }
        $claim['RecordId'] = $records[0]['Id']
        $claim['SeedAndKind'] = [string]$claim['Occurrence']['Records'][0]['Id'] + '|' + $otherwise
        $whole.Add($claim)
    }
    $whole = Select-NearestClaim -Claims $whole -Key 'RecordId' -Joining $joining
    $tied = [System.Collections.Generic.HashSet[int]]::new()
    $changed = [System.Collections.Generic.List[object]]::new()
    foreach ($claim in (Select-NearestClaim -Claims $whole -Key 'SeedAndKind' -Joining $joining)) {
        $chosen = $claim['Occurrence']
        $chooser = $choosing[$claim['RecordId']]
        foreach ($record in $chooser['Records']) {
            $rule = $claim['Rule']
            $kind = $record['Kinds'][0]
            if (-not [object]::ReferenceEquals($record, $claim['Record'])) {
                foreach ($name in $chooser['JoinRules']) { $rule = $ownRules[$name]; if (@($rule['LeftKind'], $rule['RightKind']) -ccontains $kind) { break } }
            }
            $trace = $traceOf[$kind + "`n" + $chosen['Action']]
            if ($null -eq $trace) {
                $trace = @($Given['Traces'][$otherwise] | Where-Object { $_['RecordKind'] -ceq $kind })[0].Clone()
                $trace['Action'] = $chosen['Action']; $trace['Part'] = 'complementary'; $trace['OwnTimePlace'] = 0
            }
            $joining['TraceOf'][$record['Id']] = $trace
            Add-OccurrenceRecord -Occurrence $chosen -Record $record -Rule $rule -Joining $joining
        }
        $null = $tied.Add($claim['RecordId'])
        $changed.Add($chosen)
    }
    # Their places may have moved, by less than a rule's window.
    Complete-Occurrence -Occurrences $changed
    foreach ($action in $Rows[0]['Actions']) { $Grouped[$action]['Occurrences'] = Get-OccurrenceInOrder -Occurrences $Grouped[$action]['Occurrences'] }
    foreach ($rule in $allRules) { $Grouped[$rule['Action']]['RuleCounts'][$rule['Name']] = $joining['RuleCounts'][$rule['Name']] }

    $free = [System.Collections.Generic.List[object]]::new()
    foreach ($occurrence in $Grouped[$otherwise]['Occurrences']) { if (-not $tied.Contains($occurrence['Records'][0]['Id'])) { $free.Add($occurrence) } }
    $Grouped[$otherwise]['Occurrences'] = $free
    foreach ($list in @('Undetermined', 'Ambiguous')) { $Grouped[$otherwise][$list].AddRange($joining[$list]) }
}

function Get-SpanAction {
    # The kinds of action joined over all records, not those in the date
    # window alone. What a logon session, a running period or an active window
    # rests on: those $WindowEdges names, a logon with every narrower kind, and
    # the three whose own logons open no logon session. And what a task's run
    # is put down by: its creation, change and deletion (Find-TaskChange). Pure.
    param([object[]]$Edges, [object[]]$BroaderActions)
    $actions = [System.Collections.Generic.HashSet[string]]::new()
    $null = $actions.Add('logon')
    do {
        $added = $false
        foreach ($pair in $BroaderActions) {
            if ($actions.Contains($pair['Broader']) -and $actions.Add($pair['Narrower'])) { $added = $true }
        }
    } while ($added)
    foreach ($edge in $Edges) { $null = $actions.Add($edge['Action']) }
    foreach ($name in @('session unlocked', 'remote desktop session reconnected', 'console session switched back to')) { $null = $actions.Add($name) }
    foreach ($name in @('scheduled task created', 'scheduled task updated', 'scheduled task deleted')) { $null = $actions.Add($name) }
    return ,$actions
}

function Format-NumberRun {
    # Whole numbers, ascending, each once, as '1, 3-5'. Pure.
    param([int[]]$Numbers)
    $runs = [System.Collections.Generic.List[string]]::new()
    for ($i = 0; $i -lt $Numbers.Count; $i++) {
        $from = $Numbers[$i]
        while ($i + 1 -lt $Numbers.Count -and $Numbers[$i + 1] -eq $Numbers[$i] + 1) { $i++ }
        if ($Numbers[$i] -eq $from) { $runs.Add([string]$from) } else { $runs.Add([string]$from + '-' + $Numbers[$i]) }
    }
    return $runs -join ', '
}

function Get-OneLogPath {
    # Which files are one event log read more than once: those that hold a
    # record of -Records in common (HeldAt). A Dictionary, each such file's
    # path in the input to one path for them all; no other file is in it. Pure.
    param($Records)
    $oneOf = [System.Collections.Generic.Dictionary[string, string]]::new([System.StringComparer]::Ordinal)
    foreach ($record in $Records) {
        if ($null -eq $record['HeldAt']) { continue }
        $one = $record['File']['InputPath']
        if ($oneOf.ContainsKey($one)) { $one = $oneOf[$one] }
        foreach ($place in $record['HeldAt']) {
            $path = $place['File']['InputPath']
            $joined = @($path)
            # All that were one with this file are one with the others now.
            if ($oneOf.ContainsKey($path)) { $joined = @(foreach ($known in $oneOf.Keys) { if ([string]::Equals($oneOf[$known], $oneOf[$path], [StringComparison]::Ordinal)) { $known } }) }
            foreach ($known in $joined) { $oneOf[$known] = $one }
        }
    }
    return ,$oneOf
}

function Join-RecordPart {
    # Makes one record of each event written in parts ($RecordParts), before
    # anything reads the records' values: the lowest-numbered part there
    # stands for the event and alone stays in -RecordsByKind. Its Joined
    # field then holds the parts' texts put together, a value made here: no
    # one record has it, and each part's own stays in the tool's output, at
    # its OutputFile and Line. The other parts keep neither that field nor,
    # like the first, their number, and fall against the date window as the
    # first does. The parts of one event are of one log and one process
    # (Header/ProcessId): one file, or files that hold a record of the kind
    # in common (Get-OneLogPath), so that an event is whole whose parts lie
    # in two partly overlapping copies of a log. Of a number met twice the
    # first record gives the text. A record without the fields, or whose
    # event has no total over 1, is left as it is. Returns a Dictionary[int,
    # object], the first part's Id to @{ Others; Caveat }: the other parts'
    # records, object[], for Add-RecordPart, and '' where each part is there
    # once.
    param($RecordsByKind, [object[]]$RecordParts)
    $joined = [System.Collections.Generic.Dictionary[int, object]]::new()
    $laterParts = [System.Collections.Generic.HashSet[int]]::new()
    $kinds = [System.Collections.Generic.HashSet[string]]::new()
    foreach ($row in $RecordParts) {
        if (-not $RecordsByKind.ContainsKey($row['RecordKind'])) { continue }
        # Each event's parts: their numbers, ascending, to their records.
        $partsOf = [System.Collections.Generic.Dictionary[string, object]]::new()
        $oneLog = Get-OneLogPath -Records $RecordsByKind[$row['RecordKind']]
        foreach ($record in $RecordsByKind[$row['RecordKind']]) {
            $fields = $record['Fields']
            $values = @(foreach ($name in @($row['WholeBy'], $row['Number'], $row['Total'], $row['Joined'])) {
                if ($fields.ContainsKey($name) -and $fields[$name] -is [string]) { $fields[$name] }
            })
            if ($values.Count -ne 4 -or $values[0].Length -eq 0) { continue }
            if ($values[1] -cnotmatch '^[0-9]{1,9}\z' -or $values[2] -cnotmatch '^[0-9]{1,9}\z') { continue }
            $process = ''
            if ($fields.ContainsKey('Header/ProcessId')) { $process = $fields['Header/ProcessId'] }
            $log = $record['File']['InputPath']
            if ($oneLog.ContainsKey($log)) { $log = $oneLog[$log] }
            $key = @($log, $process, $values[0]) -join "`n"
            if (-not $partsOf.ContainsKey($key)) {
                $partsOf[$key] = @{
                    ByNumber = [System.Collections.Generic.SortedDictionary[int, System.Collections.Generic.List[object]]]::new()
                    Totals   = [System.Collections.Generic.SortedSet[int]]::new()
                }
            }
            $byNumber = $partsOf[$key]['ByNumber']
            $number = [int]$values[1]
            if (-not $byNumber.ContainsKey($number)) { $byNumber[$number] = [System.Collections.Generic.List[object]]::new() }
            $byNumber[$number].Add($record)
            $null = $partsOf[$key]['Totals'].Add([int]$values[2])
        }

        foreach ($one in $partsOf.Values) {
            # Every total 1: whole events, one record each.
            if ($one['Totals'].Max -lt 2) { continue }
            $records = [System.Collections.Generic.List[object]]::new()
            $texts = [System.Collections.Generic.List[string]]::new()
            $repeated = [System.Collections.Generic.List[int]]::new()
            foreach ($entry in $one['ByNumber'].GetEnumerator()) {
                $records.AddRange($entry.Value)
                $texts.Add($entry.Value[0]['Fields'][$row['Joined']])
                if ($entry.Value.Count -gt 1) { $repeated.Add($entry.Key) }
            }
            $numbers = [int[]]@($one['ByNumber'].Keys)
            $totals = [int[]]@($one['Totals'])
            $caveat = ''
            if ($totals.Count -ne 1 -or $repeated.Count -gt 0 -or $numbers.Count -ne $totals[0] -or
                $numbers[0] -ne 1 -or $numbers[$numbers.Count - 1] -ne $totals[0]) {
                $there = (Format-NumberRun -Numbers $numbers) + ' of ' + ($totals -join ' or ')
                if ($repeated.Count -gt 0) { $there += '; ' + (Format-NumberRun -Numbers $repeated.ToArray()) + ' more than once' }
                $caveat = 'record: joined from the parts that are there (' + $row['Joined'] + ': ' + $there + ')'
            }

            $first = $records[0]
            $records.RemoveAt(0)
            $first['Fields'][$row['Joined']] = $texts -join ''
            $null = $first['Fields'].Remove($row['Number'])
            foreach ($part in $records) {
                $null = $part['Fields'].Remove($row['Joined'])
                $null = $part['Fields'].Remove($row['Number'])
                $part['Placement'] = $first['Placement']
                $part['PartOf'] = $first['Id']
                $null = $laterParts.Add($part['Id'])
                foreach ($kind in $part['Kinds']) { $null = $kinds.Add($kind) }
            }
            $joined[$first['Id']] = @{ Others = $records.ToArray(); Caveat = $caveat }
        }
    }
    foreach ($kind in $kinds) {
        $kept = [System.Collections.Generic.List[object]]::new()
        foreach ($record in $RecordsByKind[$kind]) { if (-not $laterParts.Contains($record['Id'])) { $kept.Add($record) } }
        $RecordsByKind[$kind] = $kept
    }
    return $joined
}

function Add-RecordPart {
    # Puts the other parts of an event (-Parts, Join-RecordPart's) in every
    # occurrence that has its first part: directly after it, by the same row
    # of $ActionTraces, with their caveat.
    param($Occurrences, $Parts)
    foreach ($occurrence in $Occurrences) {
        # From the last on, so that a place still to come stays the same.
        for ($i = $occurrence['Records'].Count - 1; $i -ge 0; $i--) {
            $id = $occurrence['Records'][$i]['Id']
            if (-not $Parts.ContainsKey($id)) { continue }
            $records = [System.Collections.Generic.List[object]]::new([object[]]$occurrence['Records'])
            $traces = [System.Collections.Generic.List[object]]::new([object[]]$occurrence['Traces'])
            foreach ($part in $Parts[$id]['Others']) { $traces.Insert($i + 1, $occurrence['Traces'][$i]) }
            $records.InsertRange($i + 1, [object[]]$Parts[$id]['Others'])
            $occurrence['Records'] = $records.ToArray()
            $occurrence['Traces'] = $traces.ToArray()
            if ($Parts[$id]['Caveat'] -cne '') { $occurrence['Caveats'] = [string[]]($occurrence['Caveats'] + $Parts[$id]['Caveat']) }
        }
    }
}

function Get-LogFirstTime {
    # When each event log begins: a Dictionary, its path in the input to its
    # first record's time, UTC, by EvtxECmd's console, so whatever events are
    # read; a log whose first time that does not give is left out. Pure.
    param($EventLogOutputs)
    $firstTimes = [System.Collections.Generic.Dictionary[string, object]]::new([System.StringComparer]::Ordinal)
    foreach ($output in $EventLogOutputs) {
        foreach ($fileOutput in $output['FileOutputs']) {
            $first = ConvertFrom-ToolTimeText -Text $fileOutput['FirstTimeText']
            if ($null -ne $first) { $firstTimes[$fileOutput['File']['InputPath']] = $first }
        }
    }
    return ,$firstTimes
}

function Invoke-RecordJoin {
    # The step 'joining the records': each kind of action's occurrences in the
    # date window, those of Get-SpanAction over all records, and what each
    # join rule tied and left apart. The actions others are written at go
    # first, over all records, since a start outside the window places a
    # crash inside it.
    param([hashtable]$Run)
    # Nothing to join while no step has read the records.
    if ($null -eq $Run.RecordsByKind -or $null -eq $Run.HostClock) { return }
    # After the host's clock, which fills RecordsByKind anew from every record.
    $parts = Join-RecordPart -RecordsByKind $Run.RecordsByKind -RecordParts $RecordParts
    $given = @{
        RecordsByKind    = $Run.RecordsByKind
        Traces           = Group-TableRow -Rows $Run.HeldTraces -Field 'Action'
        Rules            = Group-TableRow -Rows $JoinRules -Field 'Action'
        IdentifierValues = Group-TableRow -Rows $IdentifierValues -Field 'Identifier'
        WrittenAt        = Group-TableRow -Rows $WrittenAt -Field 'Action'
        LaterOccurrences = [System.Collections.Generic.Dictionary[string, System.Collections.Generic.List[object]]]::new()
        Release          = $Run.HostFacts['Release']
        HostClock        = $Run.HostClock
        WindowsFolder    = [string]$Run.HostFacts['SystemRoot']
        LogFirstTimes    = Get-LogFirstTime -EventLogOutputs $Run.EventLogOutputs
    }
    $overAllRecords = [System.Collections.Generic.Dictionary[string, object]]::new()
    foreach ($row in $WrittenAt) {
        $name = $row['LaterAction']
        if ($overAllRecords.ContainsKey($name)) { continue }
        $overAllRecords[$name] = Group-ActionRecord -Action $name @given -IncludeOutside
        $given['LaterOccurrences'][$name] = Get-ShownOccurrence -Occurrences $overAllRecords[$name]['Occurrences']
    }
    $spanActions = Get-SpanAction -Edges $WindowEdges -BroaderActions $BroaderActions
    $Run.Occurrences = [System.Collections.Generic.List[object]]::new()
    $Run.SpanOccurrences = [System.Collections.Generic.Dictionary[string, System.Collections.Generic.List[object]]]::new()
    $Run.JoinRuleCounts = [System.Collections.Generic.Dictionary[string, int]]::new()
    $Run.PairsLeftApart = [System.Collections.Generic.List[object]]::new()
    $ofEither = Group-EitherActionRecord -Rows $EitherActionRecords -Given $given
    foreach ($kindOfAction in ($ActionKinds | Sort-Object -Property { $_['Place'] })) {
        $name = $kindOfAction['Name']
        # With no date window no record is outside it, and one call serves both.
        if ($null -eq $Run.DateWindow -and $overAllRecords.ContainsKey($name)) {
            $found = $overAllRecords[$name]
        } elseif ($ofEither.ContainsKey($name)) {
            $found = $ofEither[$name]
        } else {
            $found = Group-ActionRecord -Action $name @given
        }
        $Run.Occurrences.AddRange($found['Occurrences'])
        foreach ($rule in $found['RuleCounts'].Keys) { $Run.JoinRuleCounts[$rule] = $found['RuleCounts'][$rule] }
        $Run.PairsLeftApart.AddRange($found['Undetermined'])
        $Run.PairsLeftApart.AddRange($found['Ambiguous'])
        if (-not $spanActions.Contains($name)) { continue }
        if ($null -ne $Run.DateWindow) {
            if (-not $overAllRecords.ContainsKey($name)) { $overAllRecords[$name] = Group-ActionRecord -Action $name @given -IncludeOutside }
            $found = $overAllRecords[$name]
        }
        $shown = Get-ShownOccurrence -Occurrences $found['Occurrences']
        if ($shown.Count -gt 0) { $Run.SpanOccurrences[$name] = $shown }
    }
    Write-JoinRecord -RuleCounts $Run.JoinRuleCounts -PairsLeftApart $Run.PairsLeftApart
    if ($parts.Count -eq 0) { return }
    Add-RecordPart -Occurrences $Run.Occurrences -Parts $parts
    $partRecords = $parts.Count
    $notWhole = 0
    foreach ($one in $parts.Values) {
        $partRecords += $one['Others'].Count
        if ($one['Caveat'] -cne '') { $notWhole++ }
    }
    Write-RunLogField 'Parts joined' ('{0} records to {1} events; {2} not of each part once' -f (Format-Count $partRecords), (Format-Count $parts.Count), (Format-Count $notWhole))
}

function Get-ShownOccurrence {
    # The occurrences that show their action, in the order given: a
    # List[object].
    param($Occurrences)
    $shown = [System.Collections.Generic.List[object]]::new()
    foreach ($occurrence in $Occurrences) { if ($occurrence['Shown']) { $shown.Add($occurrence) } }
    return ,$shown
}

function Write-JoinRecord {
    # The run log's lines on the joins: each rule's ties, then the records
    # left apart, by reason and rule.
    param($RuleCounts, $PairsLeftApart)
    $ties = 0
    $lines = @(foreach ($rule in $RuleCounts.Keys) {
        $ties += $RuleCounts[$rule]
        if ($RuleCounts[$rule] -gt 0) { '{0}: {1}' -f $rule, (Format-Count $RuleCounts[$rule]) }
    })
    Write-RunLogField 'Joins' ((@('{0} ties, by {1} of {2} join rules' -f (Format-Count $ties), $lines.Count, $RuleCounts.Count) + $lines) -join "`n")
    if ($PairsLeftApart.Count -eq 0) { return }
    $lines = @(foreach ($reason in ($PairsLeftApart | Group-Object -Property { $_['Why'] })) {
        '{0}: {1}' -f $reason.Name, (Format-Count $reason.Count)
        foreach ($rule in ($reason.Group | Group-Object -Property { $_['Rule'] })) { '  {0}: {1}' -f $rule.Name, (Format-Count $rule.Count) }
    })
    Write-RunLogField 'Left apart' ($lines -join "`n")
}
