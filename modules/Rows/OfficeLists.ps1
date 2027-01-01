# SPDX-License-Identifier: 0BSD
# Copyright (C) 2026 by outis
#
# Functions of noctuary, read by noctuary.ps1; not a script to run.

# The documents opened, saved, closed or trusted in an Office application, from
# what Office itself keeps in a user's profile: the File MRU list of each
# application, the folder of shortcuts beside Windows' own, Word's Reading
# Locations and TrustRecords. What is said of them here is the knowledge base's,
# inferred unless another certainty is given.

# A key's application, and the account that Office was signed in to, where the
# list lies below one.
$OfficeKeyForm = '\\Office\\[^\\]+\\(?<application>[^\\]+)\\(?:User MRU\\(?<account>[^\\]+)\\)?(?:File MRU|Place MRU|Security\\Trusted Documents\\TrustRecords)\z'

# An entry of File MRU or Place MRU: a FILETIME after T, a path after the star.
$OfficeEntryForm = '\A\[F[0-9A-Fa-f]{8}\]\[T(?<time>[0-9A-Fa-f]{16})\]\[O[0-9A-Fa-f]{8}\]\*(?<path>.+)\z'

# What was enabled, by the last four bytes of a value of TrustRecords, and the
# field that says so in the Descriptor. Any other state: EnabledFor.
$TrustStates = @{ '01-00-00-00' = 'EditingEnabledFor'; 'FF-FF-FF-7F' = 'ContentEnabledFor' }

# At most how many seconds Windows' own records of a document, Office's shortcut
# and the folder in Place MRU are from the entry of File MRU, or from Office's
# shortcut, whose act they are of; and a shortcut or an entry after a closing.
$OfficeActSeconds = @{ WindowsToEntry = 5; ToOfficeShortcut = 1; PlaceToEntry = 0.05; AfterClosing = 2 }

# How long before the act its document was last modified for the act to be most
# likely a saving (at most), and most likely an opening (at least: "well
# before" in the knowledge base, the number our own choice).
$SavedSeconds = 1
$OpenedSeconds = 60

# Windows' own records of a file, as Add-OpenedFileRecord made them, each kind
# that can be of an act in Office.
$BesideKinds = @('Recent shortcut', 'Recent shortcut, new file', 'Recent shortcut, first time', 'automatic Jump List entry', 'automatic Jump List entry, new file')

function Get-OfficeListEntry {
    # What a value of File MRU or Place MRU holds: @{ Path; Time; Application;
    # Account }; $null where it is no entry, or its time is none. Pure.
    param($Line)
    if ([string]$Line['Values']['ValueData'] -notmatch $OfficeEntryForm) { return $null }
    $path = $Matches['path']
    $time = ConvertFrom-FileTimeNumber -Number ([Convert]::ToInt64($Matches['time'], 16))
    if ($null -eq $time -or [string]$Line['Values']['KeyPath'] -notmatch $OfficeKeyForm) { return $null }
    return @{ Path = $path; Time = $time; Application = $Matches['application']; Account = [string]$Matches['account'] }
}

function Get-TrustRecord {
    # What a value of TrustRecords holds: @{ Time; Created; State; SaidIn }; $null
    # where its data are not the 24 bytes. Time: to the minute. Created: the
    # file's own created time, as a text, '' for none. SaidIn: $TrustStates'. Pure.
    param([string]$Data)
    $bytes = ConvertFrom-HexText $Data
    if ($null -eq $bytes -or $bytes.Length -ne 24) { return $null }
    $state = [BitConverter]::ToString($bytes, 20, 4)
    $record = @{ Time = [DateTime]::new(1970, 1, 1, 0, 0, 0, [DateTimeKind]::Utc).AddMinutes([BitConverter]::ToUInt32($bytes, 16)); Created = ''; State = $state; SaidIn = 'EnabledFor' }
    if ($TrustStates.ContainsKey($state)) { $record['SaidIn'] = $TrustStates[$state] }
    $created = ConvertFrom-FileTimeNumber -Number ([BitConverter]::ToInt64($bytes, 0))
    if ($null -ne $created) { $record['Created'] = ConvertTo-TimeText -Time $created -KnownUtc $true }
    return $record
}

function ConvertFrom-TrustName {
    # The path that the name of a value of TrustRecords stands for: the profile's
    # folder for %USERPROFILE%, \ for /, a space for %20. A web address stays as
    # it is. -ProfilePath: '' where it is not known. Pure.
    param([string]$Name, [string]$ProfilePath)
    if ($Name -match '\A[A-Za-z][A-Za-z0-9+.-]+://') { return $Name }
    $path = $Name.Replace('%20', ' ').Replace('/', '\')
    if ($ProfilePath -ne '' -and $path.StartsWith('%USERPROFILE%', [StringComparison]::OrdinalIgnoreCase)) { $path = $ProfilePath + $path.Substring('%USERPROFILE%'.Length) }
    return $path
}

function New-DocumentNote {
    # One moment of a document by a value of a user's hive: New-OpenedNote's, with
    # Kind, the kind of record it becomes, and Set, the fields that are its kind's
    # own. -Line: the value's (New-ToolRecord). A web address is never of one act
    # with a path on a drive: it has one Name, its own.
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '',
        Justification = 'Makes a hashtable in memory; changes nothing outside it.')]
    param([string]$Kind, $Line, [string]$Path, $Time, [hashtable]$Set, [hashtable]$Context)
    $user = Get-OpenedUser -Context $Context -File $Line['File']
    if ($Path -match '\A[A-Za-z][A-Za-z0-9+.-]+://') {
        $names = [string[]]@($Path)
        $place = New-OpenedPlace -Place ''
    } else {
        $target = @{ Listed = $Path; Shell = ''; Local = ''; Share = ''; Below = ''; Serial = ''; Label = ''; DriveType = ''; IsFolder = $false }
        if ($Path -match '\A[A-Za-z]:\\') { $target['Local'] = $Path }
        if ($Path -match '\A(?<share>\\\\[^\\]+\\[^\\]+)\\(?<below>.+)\z') { $target['Share'] = $Matches['share']; $target['Below'] = $Matches['below'] }
        $forms = Get-OpenedPath -Target $target -Class 'file' -ProfilePath $user['ProfilePath']
        $names = $forms['Names']
        $place = Get-OpenedPlace -Path $forms -Class 'file' -Target $target -User $user -Context $Context
    }
    $note = New-OpenedNote -Item @{ Record = $Line; Class = 'file'; User = $user; Path = $Path; Names = $names; Place = $place } -Time $Time -IsFirst $false -Names $names -Act ''
    $note['Kind'] = $Kind
    $note['Set'] = $Set
    return $note
}

function Get-ClosingNote {
    # The closings in Word that the lines of Reading Locations hold: a note
    # (New-DocumentNote) for each of its keys, at the key's last write. The other
    # values of a key are counted, as are those of one that names no document.
    param([hashtable]$Run, [object[]]$Lines, [hashtable]$Context)
    $keys = [ordered]@{}
    foreach ($line in $Lines) {
        $key = $line['OutputFile'], $line['Values']['KeyPath'], $line['TimeText'], [bool]$line['Values']['Deleted'] -join "`n"
        if (-not $keys.Contains($key)) { $keys[$key] = @{} }
        $keys[$key][[string]$line['Values']['ValueName']] = $line
    }
    foreach ($values in $keys.Values) {
        $named = $values['File Path']
        if ($null -eq $named -or [string]$named['Values']['ValueData'] -eq '') {
            Add-OpenedCount -Run $Run -Reason 'of Reading Locations, a key that names no document' -Records @($values.Values)
            continue
        }
        $set = @{}
        if ($null -ne $values['Datetime']) { $set['ClosedLocalTime'] = [string]$values['Datetime']['Values']['ValueData'] }
        New-DocumentNote -Kind 'Word Reading Locations key' -Line $named -Path ([string]$named['Values']['ValueData']) -Time $named['TimeUtc'] -Set $set -Context $Context
        Add-OpenedCount -Run $Run -Reason 'of Reading Locations, a value of a closing''s row' -Records @($values.Values | Where-Object { -not [object]::ReferenceEquals($_, $named) })
    }
}

function Get-TrustNote {
    # The enablings that the lines of TrustRecords hold, a note
    # (New-DocumentNote) each. Data of another length are counted.
    param([hashtable]$Run, [object[]]$Lines, [hashtable]$Context)
    foreach ($line in $Lines) {
        $trust = Get-TrustRecord -Data ([string]$line['Values']['ValueData'])
        if ($null -eq $trust -or [string]$line['Values']['KeyPath'] -notmatch $OfficeKeyForm) {
            Add-OpenedCount -Run $Run -Reason 'of TrustRecords, a value of another form than its 24 bytes' -Records @($line)
            continue
        }
        $set = @{ OfficeApplication = $Matches['application']; ItemCreated = $trust['Created'] }
        $name = [string]$line['Values']['ValueName']
        $path = ConvertFrom-TrustName -Name $name -ProfilePath (Get-OpenedUser -Context $Context -File $line['File'])['ProfilePath']
        if ($path -cne $name) { $set['NameInRecord'] = $name }
        if ($trust['SaidIn'] -ceq 'EnabledFor') { $set['EnabledState'] = $trust['State'] }
        $note = New-DocumentNote -Kind 'Office TrustRecords value' -Line $line -Path $path -Time $trust['Time'] -Set $set -Context $Context
        $set[$trust['SaidIn']] = Get-DocumentInWords -Item $note['Item']
        $note['Caveats'] += 'time: to the minute, its seconds are not recorded'
        if ($trust['SaidIn'] -ceq 'ContentEnabledFor') { $note['Caveats'] += 'time: most likely that of enabling the content; it can be that of enabling its editing before' }
        $note
    }
}

function Get-DocumentInWords {
    # A document as a Descriptor says it: its name and where it lies. Pure.
    param([hashtable]$Item)
    return $Item['Path'].Substring($Item['Path'].LastIndexOfAny([char[]]'\/') + 1) + (Get-PlaceWording -Place $Item['Place'])
}

function Set-DocumentAct {
    # Gives the notes of File MRU's entries and of closings (New-DocumentNote)
    # their Act: one for each document of a user, application and time, which
    # another reading or copy of the hive can hold too.
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '',
        Justification = 'Changes hashtables in memory, and nothing outside them.')]
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseLiteralInitializerForHashtable', '',
        Justification = 'Keys are told apart by letter case: an ordinal comparer, which @{} has not.')]
    param([hashtable]$Run, [object[]]$Notes)
    $actOf = [hashtable]::new([StringComparer]::Ordinal)
    foreach ($note in $Notes) {
        $key = $note['Kind'], [string]$note['Set']['OfficeApplication'], $note['Time'].Ticks, @(Get-ActKey -Item $note)[0] -join "`n"
        if (-not $actOf.ContainsKey($key)) { $Run.LastAct++; $actOf[$key] = 'act {0}' -f $Run.LastAct }
        $note['Act'] = $actOf[$key]
    }
}

function Get-OfficeShortcutNote {
    # The notes of the documents' shortcuts in Office's own folder
    # (Get-OpenedNote), a last time and a first as of a Recent shortcut, each
    # with its Kind, and with the Act of the entry of File MRU it lies beside
    # (-Entries: those notes), else one of its own. A folder's shortcut is no act
    # and is counted; one whose times are not known is for the files output.
    param([hashtable]$Run, [object[]]$Entries)
    $ofOffice = @($Run.OpenedItems | Where-Object { $null -ne $_ -and $_['Kind'] -ceq 'Office shortcut' })
    Add-OpenedCount -Run $Run -Reason 'a folder''s shortcut in Office''s own folder, which is no act' -Records @($ofOffice | Where-Object { $_['IsFolder'] } | ForEach-Object { $_['Record'] })
    $documents = @(foreach ($item in $ofOffice) {
            if ($item['IsFolder']) { continue }
            # As Get-OpenedNote reads a shortcut with two times of a file.
            $document = $item.Clone()
            $document['Kind'] = 'Recent shortcut'
            $document['Class'] = 'file'
            $document
        })
    Add-FileLineOfShortcut -Run $Run -Items @($documents | Where-Object { $null -eq $_['Time'] })
    $documents = @($documents | Where-Object { $null -ne $_['Time'] })
    if ($documents.Count -eq 0) { return }
    $notes = (Get-OpenedNote -Run $Run -Items $documents).ToArray()
    foreach ($note in $notes) {
        $note['Act'] = ''
        $note['Kind'] = 'Office shortcut'
        $note['Set'] = @{}
    }
    Group-ActRecord -Run $Run -Items (@($Entries) + $notes) -Seconds $OfficeActSeconds['ToOfficeShortcut']
    foreach ($note in $notes) {
        # An entry between the two times is the last one's.
        if ($note['IsFirst'] -and $note['Act'] -ceq $note['Last']['Act']) { $Run.LastAct++; $note['Act'] = 'act {0}' -f $Run.LastAct }
        $note
    }
}

function Get-BesideRecord {
    # Windows' own records of files (-RecordsByKind, $BesideKinds) as the acts in
    # Office are tied to them: @{ User; Names; Time; Act; IsFirst; IsNew; File;
    # Record }, as Get-ActKey reads an item. IsNew: whether one of its act shows a
    # new file. One with no path is shown to be of another file of the name.
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseLiteralInitializerForHashtable', '',
        Justification = 'Keys are told apart by letter case: an ordinal comparer, which @{} has not.')]
    param([hashtable]$Run, $RecordsByKind)
    $namesOf = [hashtable]::new([StringComparer]::Ordinal) # by the file read and the path, which a kept record has
    foreach ($item in $Run.OpenedItems) { if ($null -ne $item) { $namesOf[$item['Record']['File']['InputPath'] + "`n" + $item['Path']] = $item['Names'] } }
    $beside = @(foreach ($kind in $BesideKinds) {
            if (-not $RecordsByKind.ContainsKey($kind)) { continue }
            foreach ($record in $RecordsByKind[$kind]) {
                $fields = $record['Fields']
                if (-not $fields.ContainsKey('ItemPath')) { continue }
                $file = $record['File']['InputPath']
                @{ User = @{ Folder = $fields['UserFolder'] }; Names = $namesOf[$file + "`n" + $fields['ItemPath']]; Time = $record['Time']; Act = $fields['Act']
                    IsFirst = $kind.EndsWith(', first time', [StringComparison]::Ordinal); IsNew = $kind.EndsWith(', new file', [StringComparison]::Ordinal); File = $file; Record = $record }
            }
        })
    $newActs = @{}
    foreach ($one in $beside) { if ($one['IsNew']) { $newActs[$one['Act']] = $true } }
    foreach ($one in $beside) { $one['IsNew'] = $newActs.ContainsKey($one['Act']) }
    return $beside
}

function Join-BesideAct {
    # Ties the acts of Windows' own records (-Beside, Get-BesideRecord's) to those
    # of -Notes: into -ActOf, by the Act of such a record, that of the nearest
    # note of its user and path from which it lies -From to -To seconds. Such an
    # act goes whole, with a record of it that lies further off: it was one before.
    # An act tied before stays so. Of one shortcut's two times a note takes the last
    # alone. -NewFiles: whether an act that shows a new file is tied too.
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseLiteralInitializerForHashtable', '',
        Justification = 'Keys are told apart by letter case: an ordinal comparer, which @{} has not.')]
    param([object[]]$Notes, [object[]]$Beside, [double]$From, [double]$To, [bool]$NewFiles, [hashtable]$ActOf)
    $byKey = [hashtable]::new([StringComparer]::Ordinal)
    foreach ($one in $Beside) {
        foreach ($key in (Get-ActKey -Item $one)) { $byKey[$key] = @($byKey[$key] | Where-Object { $null -ne $_ }) + $one }
    }
    $pairs = @(foreach ($note in $Notes) {
            foreach ($key in (Get-ActKey -Item $note)) {
                foreach ($one in $byKey[$key]) {
                    if ($null -eq $one -or ($one['IsNew'] -and -not $NewFiles)) { continue }
                    $after = ($one['Time'] - $note['Time']).TotalSeconds
                    if ($after -ge $From -and $after -le $To) { @{ Note = $note; Beside = $one; Apart = [Math]::Abs($after) } }
                }
            }
        })
    $places = @(for ($place = 0; $place -lt $pairs.Count; $place++) { $place })
    $lastOf = [hashtable]::new([StringComparer]::Ordinal) # by a shortcut's file and the act its last time went to
    foreach ($place in @($places | Sort-Object -Property { $pairs[$_]['Beside']['IsFirst'] }, { $pairs[$_]['Apart'] }, { $_ })) {
        $one = $pairs[$place]['Beside']
        $act = $pairs[$place]['Note']['Act']
        $shortcut = $one['File'] + "`n" + $act
        if ($one['IsFirst'] -and $lastOf.ContainsKey($shortcut)) { continue }
        if (-not $ActOf.ContainsKey($one['Act'])) { $ActOf[$one['Act']] = $act }
        if (-not $one['IsFirst'] -and $ActOf[$one['Act']] -ceq $act) { $lastOf[$shortcut] = $true }
    }
}

function Get-OpenedOrSaved {
    # Which of the two an act in Office most likely was, by when its document was
    # last modified: -ModifiedTexts, each as a record of the act has it. '' where
    # they do not tell, as of a document written later. Pure.
    param($Time, [string[]]$ModifiedTexts)
    $before = @(foreach ($text in $ModifiedTexts) {
            $modified = ConvertFrom-ToolTimeText -Text $text
            if ($null -ne $modified) { ($Time - $modified).TotalSeconds }
        })
    if (@($before | Where-Object { $_ -ge 0 -and $_ -le $SavedSeconds }).Count -gt 0) { return 'most likely saved' }
    if ($before.Count -gt 0 -and @($before | Where-Object { $_ -lt $OpenedSeconds }).Count -eq 0) { return 'most likely opened' }
    return ''
}

function Add-PlaceCount {
    # Counts the values of Place MRU, which make no row: the folder of a document
    # that the same application's File MRU has at that moment (-Entries, notes),
    # or one with no such document.
    param([hashtable]$Run, [object[]]$Lines, [object[]]$Entries, [hashtable]$Context)
    foreach ($line in $Lines) {
        $reason = 'of Place MRU, a folder with no document of that moment in File MRU'
        $place = Get-OfficeListEntry -Line $line
        if ($null -ne $place) {
            $folder = (Get-OpenedUser -Context $Context -File $line['File'])['Folder']
            foreach ($entry in $Entries) {
                $ofEntry = $entry['Item']['Path'].Substring(0, $entry['Item']['Path'].LastIndexOfAny([char[]]'\/') + 1)
                if ($entry['User']['Folder'] -eq $folder -and $entry['Set']['OfficeApplication'] -eq $place['Application'] -and [string]::Equals($ofEntry, $place['Path'], [StringComparison]::OrdinalIgnoreCase) -and
                    [Math]::Abs(($entry['Time'] - $place['Time']).TotalSeconds) -le $OfficeActSeconds['PlaceToEntry']) { $reason = 'of Place MRU, the folder of a document in File MRU' }
            }
        }
        Add-OpenedCount -Run $Run -Reason $reason -Records @($line)
    }
}

function New-DocumentField {
    # The Fields of a note's record; one with no value is left out. Of a shortcut
    # New-OpenedField's, its first and last time only where no shortcut of
    # Windows' own gives them on the row (-HasWindowsShortcut), and its file's own
    # values only where no other record does (-GivesFileValues). Beside these:
    #   InApplication      the application as the Descriptor says it
    #   OfficeApplication  the same by the key that names it
    #   OfficeAccountKey   the key of the account Office was signed in to
    #   ClosedLocalTime    a closing in the host's local time, to the minute
    #   EditingEnabledFor, ContentEnabledFor, EnabledFor   the document in words, in
    #                      the one that fits the state; EnabledState: another state
    #   NameInRecord       the value's name, where the path was made of it
    #   OpenedOrSaved      Get-OpenedOrSaved's
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '',
        Justification = 'Makes a dictionary in memory; changes nothing outside it.')]
    param([hashtable]$Note, [bool]$HasWindowsShortcut, [bool]$GivesFileValues, [string]$HostName)
    $item = $Note['Item']
    if ($Note['Kind'] -ceq 'Office shortcut') {
        $fields = New-OpenedField -Note $Note -IsFirstOfAct $GivesFileValues -Names @{} -HostName $HostName
        $fields['InApplication'] = 'an Office application'
        if ($HasWindowsShortcut) { foreach ($field in 'FirstNoted', 'LastNoted') { $null = $fields.Remove($field) } }
    } else {
        $fields = [System.Collections.Generic.Dictionary[string, object]]::new()
        $fields['UserFolder'] = $item['User']['Folder']
        if ($Note['Act'] -cne '') { $fields['Act'] = $Note['Act'] }
        if ($item['User']['Sid'] -ne '') { $fields['SID'] = $item['User']['Sid'] } else { $fields['UnknownProfile'] = $item['User']['Folder'] }
        $fields['ItemInWords'] = Get-DocumentInWords -Item $item
        $fields['ItemPath'] = $item['Path']
    }
    foreach ($field in $Note['Set'].Keys) { if ([string]$Note['Set'][$field] -ne '') { $fields[$field] = $Note['Set'][$field] } }
    return ,$fields
}

function Add-OfficeListRecord {
    # Adds a record (New-KeptRecord) to -Records and -RecordsByKind for each entry
    # of an application's File MRU, each time of a document's shortcut in Office's
    # own folder, each closing in Word and each value of TrustRecords. The records
    # that Windows made of the same act, kept before, get its Act, and with it all
    # that had theirs; an act of a new file stays one. What makes no row is
    # counted. What was made is in the run log. The Fields: New-DocumentField's.
    # The other parameters: Add-OtherRecord's.
    param([hashtable]$Run, $Records, $RecordsByKind, $TimesNotRead, $TracesByKind)
    $linesOf = @{ 'File MRU' = @(); 'Place MRU' = @(); 'Reading Locations' = @(); 'TrustRecords' = @() }
    # A key with no value gives a line too, with no name.
    foreach ($line in $Run.HiveRecords) { if ($null -ne $line -and $linesOf.ContainsKey([string]$line['Values']['Category']) -and [string]$line['Values']['ValueName'] -ne '') { $linesOf[$line['Values']['Category']] += $line } }
    $context = @{ Users = @{}; Letter = ''; HiveRecords = @() }
    if (@($linesOf.Values | ForEach-Object { $_ }).Count -gt 0) { $context = New-OpenedContext -Run $Run -RecordsByKind $RecordsByKind }

    $entries = @(foreach ($line in $linesOf['File MRU']) {
            $entry = Get-OfficeListEntry -Line $line
            if ($null -eq $entry) { Add-OpenedCount -Run $Run -Reason 'of File MRU, a value that is no entry of a document' -Records @($line); continue }
            New-DocumentNote -Kind 'Office File MRU entry' -Line $line -Path $entry['Path'] -Time $entry['Time'] -Context $context `
                -Set @{ InApplication = $entry['Application']; OfficeApplication = $entry['Application']; OfficeAccountKey = $entry['Account'] }
        })
    Add-PlaceCount -Run $Run -Lines $linesOf['Place MRU'] -Entries $entries -Context $context
    $closings = @(Get-ClosingNote -Run $Run -Lines $linesOf['Reading Locations'] -Context $context)
    $enablings = @(Get-TrustNote -Run $Run -Lines $linesOf['TrustRecords'] -Context $context)
    Set-DocumentAct -Run $Run -Notes ($entries + $closings)
    $shortcuts = @(Get-OfficeShortcutNote -Run $Run -Entries $entries)
    $notes = @($entries + $shortcuts + $closings + $enablings)
    if ($notes.Count -eq 0) { return }

    $beside = @(Get-BesideRecord -Run $Run -RecordsByKind $RecordsByKind)
    $actOf = @{}
    Join-BesideAct -Notes $entries -Beside $beside -From (-$OfficeActSeconds['WindowsToEntry']) -To $OfficeActSeconds['WindowsToEntry'] -NewFiles $true -ActOf $actOf
    Join-BesideAct -Notes $shortcuts -Beside $beside -From (-$OfficeActSeconds['ToOfficeShortcut']) -To $OfficeActSeconds['ToOfficeShortcut'] -NewFiles $true -ActOf $actOf
    Join-BesideAct -Notes $closings -Beside $beside -From 0 -To $OfficeActSeconds['AfterClosing'] -NewFiles $false -ActOf $actOf
    foreach ($ofKind in $RecordsByKind.Values) {
        # Either every record of a kind has an Act, or none has.
        if ($actOf.Count -eq 0 -or $ofKind.Count -eq 0 -or -not $ofKind[0]['Fields'].ContainsKey('Act')) { continue }
        foreach ($record in $ofKind) { if ($actOf.ContainsKey([string]$record['Fields']['Act'])) { $record['Fields']['Act'] = $actOf[$record['Fields']['Act']] } }
    }

    # By act: what Windows' records of it hold.
    $newActs = @{}; $withShortcut = @{}; $modified = @{}; $caveatsOf = @{}
    foreach ($one in $beside) {
        $act = $one['Record']['Fields']['Act']
        if ($one['IsNew']) { $newActs[$act] = $true }
        if ($one['Record']['Kinds'][0].StartsWith('Recent shortcut', [StringComparison]::Ordinal)) { $withShortcut[$act] = $true }
        if ($one['Record']['Fields'].ContainsKey('ItemModified')) { $modified[$act] = @($modified[$act] | Where-Object { $null -ne $_ }) + $one['Record']['Fields']['ItemModified'] }
        $caveatsOf[$act] = @($caveatsOf[$act] | Where-Object { $null -ne $_ }) + @($one['Record']['Caveat'] -split '; ')
    }
    $givesFileValues = @{}
    foreach ($note in $shortcuts) {
        $givesFileValues[$note['Act']] = -not $modified.ContainsKey($note['Act'])
        $text = [string](Get-ItemFactField -Record $note['Item']['Record'])['ItemModified']
        if (-not $note['IsFirst'] -and $givesFileValues[$note['Act']] -and $text -ne '') { $modified[$note['Act']] = @($text) }
    }
    # Said once of an act, by its entry where it has one.
    $entryIsUtc = $Run.UtcFields.Contains('Office File MRU entry|EntryTime')
    $told = @{}
    foreach ($note in ($entries + $shortcuts)) {
        $act = $note['Act']
        if ($told.ContainsKey($act)) { continue }
        $told[$act] = $true
        if ($newActs.ContainsKey($act) -or ($note['Kind'] -ceq 'Office File MRU entry' -and -not $entryIsUtc)) { continue }
        $note['Set']['OpenedOrSaved'] = Get-OpenedOrSaved -Time $note['Time'] -ModifiedTexts @($modified[$act] | Where-Object { $null -ne $_ })
    }
    Set-DeletedBeforeCaveat -Notes ($entries + $shortcuts + $closings) -BinItems @($Run.OpenedItems | Where-Object { $null -ne $_ -and $_['Kind'] -ceq 'Recycle Bin record' })

    $made = @{}
    foreach ($note in $notes) {
        $line = $note['Item']['Record']
        $kind = $note['Kind']
        $at = @{ Field = 'EntryTime'; Label = 'RECmd ValueData'; Key = 'File MRU'; KnownUtc = $entryIsUtc }
        if ($kind -ceq 'Word Reading Locations key') { $at = @{ Field = 'LastWriteTimestamp'; Label = 'RECmd LastWriteTimestamp'; Key = 'Reading Locations'; KnownUtc = $true } }
        if ($kind -ceq 'Office TrustRecords value') { $at = @{ Field = 'EnabledTime'; Label = 'RECmd ValueData'; Key = 'TrustRecords'; KnownUtc = $Run.UtcFields.Contains('Office TrustRecords value|EnabledTime') } }
        if ($kind -ceq 'Office shortcut') {
            $at = @{ Field = 'Modified'; Key = ''; KnownUtc = $true }
            if ($note['IsFirst']) { $at['Field'] = 'Created' }
            $at['Label'] = '{0} {1}' -f $line['File']['HostTimes']['From'], $at['Field']
            $null = $Run.OpenedTaken.Add($line)
        }
        if ($note['Act'] -cne '' -and $newActs.ContainsKey($note['Act'])) { $kind += ', new file' }
        if ($note['IsFirst']) { $kind += ', first time' }
        $fields = New-DocumentField -Note $note -HasWindowsShortcut $withShortcut.ContainsKey($note['Act']) -GivesFileValues ([bool]$givesFileValues[$note['Act']]) -HostName ([string]$Run.HostFacts['Name'])
        # Each once a row, whichever of its records it is of.
        $caveats = @($note['Caveats'] | Where-Object { $note['Act'] -ceq '' -or $caveatsOf[$note['Act']] -cnotcontains $_ })
        if ($note['Act'] -cne '') { $caveatsOf[$note['Act']] = @($caveatsOf[$note['Act']] | Where-Object { $null -ne $_ }) + $caveats }
        $how = ''
        if ($line['Tool'] -ceq 'RECmd' -and $line['Values']['Deleted']) { $how = 'RECmd Deleted' }
        $record = New-KeptRecord -Id $Records.Count -Kinds $kind -Fields $fields -Time $note['Time'] -TimeText (ConvertTo-TimeText -Time $note['Time'] -KnownUtc $at['KnownUtc']) `
            -TimeField $at['Field'] -TimeLabel $at['Label'] -File $line['File'] -SourceKey $at['Key'] -OutputFile $line['OutputFile'] -Line $line['Line'] -Recovered $how -Caveat ($caveats -join '; ')
        Add-OtherRecord -Record $record -Run $Run -Records $Records -RecordsByKind $RecordsByKind -TimesNotRead $TimesNotRead -TracesByKind $TracesByKind
        $made[$kind] += 1
    }
    $said = @('{0}; acts of Windows'' own shortcuts and Jump List entries that are theirs: {1}' -f (Format-Count $notes.Count), (Format-Count $actOf.Count))
    $said += @($made.Keys | Sort-Object | ForEach-Object { '{0}: {1}' -f $_, (Format-Count $made[$_]) })
    Write-RunLogField 'Documents in Office' ($said -join "`n")
}
