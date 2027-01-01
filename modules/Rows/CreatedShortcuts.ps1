# SPDX-License-Identifier: 0BSD
# Copyright (C) 2026 by outis
#
# Functions of noctuary, read by noctuary.ps1; not a script to run.

# The shortcuts outside the Recent folders: on a desktop, in a Start menu, in
# Quick Launch, or wherever else a program or a person put one. Each .lnk file
# is one record, when its own file was created there, and joined to nothing: it
# says what it would open, never that this was opened, and neither the profile
# it lies in nor the file's owner tells who made it. Modified over a second
# before it was created, it was copied there from another, and the time is the
# copying's. Where a program made it anew within 15 seconds of deleting it, the
# time can be the earlier one's. What is said here of Windows is the knowledge
# base's, inferred.

# The folders whose shortcuts Windows opens at a logon, by the end of their
# path: a user's own, and that of all users in ProgramData.
$StartupFolderForm = '\\Microsoft\\Windows\\Start Menu\\Programs\\Startup\z'

function Get-ShortcutTarget {
    # What a shortcut would open, as LECmd's values give it: its path on a drive,
    # else on a share, else a path with variables such as %windir% in it, else
    # its place in Windows' shell, which can be a name on the screen and no path.
    # '' where it names nothing. Pure.
    param([hashtable]$Values)
    foreach ($field in 'LocalPath', 'NetworkPath') {
        $path = [string]$Values[$field]
        $below = [string]$Values['CommonPath']
        if ($path -eq '') { continue }
        if ($below -eq '') { return $path }
        return $path.TrimEnd('\') + '\' + $below
    }
    if ([string]$Values['EnvironmentVariables'] -ne '') { return [string]$Values['EnvironmentVariables'] }
    return [string]$Values['TargetIDAbsolutePath'] -replace '\AThis PC\\(?=[A-Za-z]:)', ''
}

function Get-ShortcutTargetPlace {
    # Where a shortcut's target lies, in words, from -Place (New-OpenedPlace's);
    # '' on the Windows volume, where it is not known, and for what lies nowhere.
    # Pure.
    param([hashtable]$Place)
    if ($Place['Place'] -cin '', 'not known', 'Windows volume') { return '' }
    $said = @(
        if ($Place['DriveType'] -ne '') { $Place['DriveType'] }
        if ($Place['Label'] -ne '') { 'label ' + $Place['Label'] }
        if ($Place['Serial'] -ne '') { 'serial number ' + $Place['Serial'] }
    )
    if ($said.Count -eq 0) { return $Place['Place'] }
    return '{0} ({1})' -f $Place['Place'], ($said -join ', ')
}

function Add-CreatedShortcutRecord {
    # Adds a record (New-KeptRecord) for each shortcut outside the Recent folders
    # ($Run.OpenedItems) to -Records and -RecordsByKind, when its file was
    # created. Its Fields, each left out where there is nothing to say:
    #   Name              the shortcut's file name
    #   Shortcut          its whole path
    #   Target            Get-ShortcutTarget's
    #   TargetName        the last part of that, for the Descriptor; the whole of a
    #                     name on the screen kept as a text of a library (@...dll,-1)
    #   Arguments         given to the target, as the shortcut holds them
    #   WorkingDirectory  that the target is started in
    #   TargetPlace       Get-ShortcutTargetPlace's
    #   Modified          when the shortcut was last written, where that is not
    #                     when it was created
    #   CopiedFrom        the same of a copy: when the one copied was
    #   Profile           the folder name of the profile it lies in
    #   StartupFolder     the folder, where it is a Startup folder
    # One in the Default profile, which nobody uses, is counted alone. One whose
    # created time is not known is a line of the files output. What was read is
    # in the run log. The other parameters: Add-OtherRecord's.
    param([hashtable]$Run, $Records, $RecordsByKind, $TimesNotRead, $TracesByKind)
    $kept = 0
    $copies = 0
    foreach ($item in $Run.OpenedItems) {
        if ($item['Class'] -cne 'created shortcut') { continue }
        $file = $item['Record']['File']
        $values = $item['Record']['Values']
        $path = [string]$file['HostPath']
        $folder = $path.Substring(0, $path.LastIndexOf('\'))
        $profileFolder = ''
        if ($path -match '\A[A-Za-z]:(?:\\Windows\.old)?\\Users\\(?<name>[^\\]+)\\') { $profileFolder = $Matches['name'] }
        if ($profileFolder -eq 'Default') {
            Add-OpenedCount -Run $Run -Reason 'a shortcut in the Default profile' -Records @($item['Record'])
            continue
        }
        $target = Get-ShortcutTarget -Values $values
        $times = $file['HostTimes']
        if ($null -eq $times -or $null -eq $times['Created']) {
            $said = 'shortcut outside the Recent folders'
            if ($target -ne '') { $said += ', which points to ' + $target }
            $Run.FileLines.Add(@{ Text = $path; Kind = 'file'; User = $item['User']; ListedBy = 'shortcut'; Said = $said; Latest = $null; Record = $item['Record'] })
            Add-OpenedCount -Run $Run -Reason 'with no time of its own, for the files output: a line there, unless a row names the item' -Records @($item['Record'])
            continue
        }

        $created = $times['Created']
        $modified = $times['Modified']
        $given = [ordered]@{
            Name = $path.Substring($folder.Length + 1); Shortcut = $path
            Target = $target; TargetName = $target; Arguments = [string]$values['Arguments']; WorkingDirectory = [string]$values['WorkingDirectory']
            TargetPlace = Get-ShortcutTargetPlace -Place $item['Place']; Modified = ''; CopiedFrom = ''; Profile = $profileFolder; StartupFolder = ''
        }
        if ($target -match '\A[^@].*\\(?<name>[^\\]+)\\?\z') { $given['TargetName'] = $Matches['name'] }
        if ($folder -match $StartupFolderForm) { $given['StartupFolder'] = $folder }
        if ($null -ne $modified -and $modified -ne $created) {
            $when = 'Modified'
            if (($created - $modified).TotalSeconds -gt 1) { $when = 'CopiedFrom'; $copies++ }
            $given[$when] = ConvertTo-TimeText -Time $modified -KnownUtc $true
        }
        $fields = [System.Collections.Generic.Dictionary[string, object]]::new()
        foreach ($name in $given.Keys) { if ($given[$name] -ne '') { $fields[$name] = $given[$name] } }
        $record = New-KeptRecord -Id $Records.Count -Kinds 'shortcut outside the Recent folders' -Fields $fields -Time $created -TimeText (ConvertTo-TimeText -Time $created -KnownUtc $true) `
            -TimeField 'Created' -TimeLabel 'collector''s record, created' -File $file -OutputFile $item['Record']['OutputFile'] -Line $item['Record']['Line']
        Add-OtherRecord -Record $record -Run $Run -Records $Records -RecordsByKind $RecordsByKind -TimesNotRead $TimesNotRead -TracesByKind $TracesByKind
        $null = $Run.OpenedTaken.Add($item['Record'])
        $kept++
    }
    if ($kept -eq 0) { return }
    Write-RunLogField 'Shortcuts' (@(
            'made outside the Recent folders: {0}, of them copies of another shortcut: {1}' -f (Format-Count $kept), (Format-Count $copies)
            'no sign of the knowledge base was looked for on them: a case indicator alone keeps one on the timeline, and one in a Startup folder stays there'
        ) -join "`n")
}
