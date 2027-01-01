# SPDX-License-Identifier: 0BSD
# Copyright (C) 2026 by outis
#
# noctuary's batch file for RECmd: the registry values noctuary reads. A run
# checks it against the file list and gives RECmd a copy, in filters\ of the
# run folder. After a change, build\Write-FileList.ps1 makes the list again.
#
# noctuary reads this file too, in this one form (ConvertFrom-HiveBatchText):
# each entry has the fields below, in the order they stand in; each text is in
# single quotes, so that * and { are text, a quote in it doubled; a comment has
# a line of its own.
#   Description   - what the entry is read for, its fact: a word or two of
#                   noctuary's own, by which the code finds the values
#   HiveType      - the hive it applies to, in the batch file's word, which for
#                   NTUSER.DAT is not the output's ($HiveKinds); RECmd takes a
#                   hive's type from the file name the hive's own header holds,
#                   not from the file's
#   Category      - the fact again: RECmd writes both on each row
#   KeyPath       - the key below the hive's root; * stands for any characters
#                   within one key name, and alone for the root key itself
#   ValueName     - the value, letter case aside; left out for every value of
#                   the key, or one row for the key itself where it has none
#   Recursive     - whether the keys below it are read too
#   DisablePlugin - true: a key's values come out as themselves; false: RECmd's
#                   own plugin for the key reads them, and gives its rows in place
#                   of the values. An entry with false says why in a comment, and
#                   so does one with true whose key has a plugin that misreads it
#   IncludeBinary - true: binary values come out, as their bytes (upper-case
#                   hexadecimal pairs joined by hyphens: the knowledge base,
#                   inferred)
# No two entries may select the same value: each would give its own row.
# CurrentControlSet is not resolved in a hive file, so every control set is
# read, and Select says which was current.
# The entries of the fact 'hive read' ($HiveReadFact) are the evidence that a
# hive was read: its root key is there whatever else is, and RECmd prints no
# line that says so.
# What an entry selects and gives: the knowledge base, inferred
# from the code of 2026.11.0 and from runs of it; the keys and what they
# hold: the same, run or inferred, mostly Windows 10 and 11 and Windows
# Server 2022. BAM's two keys, the older one of Windows 10 1709 and 1803, and
# the ShimCache's value: the knowledge base, inferred. The
# users' keys, the folders and the profile list: the same (runs of RECmd on
# Linux over the user hives of ten used hosts). RecentApps is read with what
# lies below an entry, which for mstsc.exe holds where Remote Desktop went and
# when. The Run box's key, the network adapters' addresses and the enrolments:
# the knowledge base, inferred, the enrolments from no host that had one. The
# files of every service are read, though $ServiceFiles names 41: an entry for
# each of those took RECmd no less time (the project's own measure).
# The folders and the profile list tell what a known folder's GUID in a
# program's path stands for, and whose profile a user's hive is.
# What a user opened, chose, typed or searched for: the entries after the
# profiles' (the knowledge base, inferred from runs of RECmd on Linux over the
# user hives of ten used hosts). A packaged program has a hive of its own, of
# the type User, to which no entry of NTUSER applies. Whatever the program itself
# writes for its user can be there. The 30 that were read held its dialogs'
# choices, Paint's files, a file's path in Notepad's key Autosave and a share in
# MountPoints2, the last two not asked for here, and none of RecentDocs,
# TypedPaths, WordWheelQuery, UserAssist, RunMRU, Office's keys or ShellBags; none
# was of an Office.
# An upgrade in place: SYSTEM then has a key Source OS, with a date in its name,
# for the Windows it replaced, and InstallDate says when the new one was
# installed (the knowledge base, inferred). The value CurrentBuild is read for
# the key's last write alone. Neither entry has been run with RECmd.
Description: 'The registry values noctuary reads'
Author: 'outis'
Version: '1'
Id: '5f0c1f0e-6d0b-4c39-9b53-0d2f3b8f4a61'
Keys:
    -
        Description: 'hive read'
        HiveType: 'System'
        Category: 'hive read'
        KeyPath: '*'
        Recursive: false
        DisablePlugin: true
        IncludeBinary: true
    -
        Description: 'hive read'
        HiveType: 'Software'
        Category: 'hive read'
        KeyPath: '*'
        Recursive: false
        DisablePlugin: true
        IncludeBinary: true
    -
        Description: 'hive read'
        HiveType: 'Security'
        Category: 'hive read'
        KeyPath: '*'
        Recursive: false
        DisablePlugin: true
        IncludeBinary: true
    -
        Description: 'control set'
        HiveType: 'System'
        Category: 'control set'
        KeyPath: 'Select'
        ValueName: 'Current'
        Recursive: false
        DisablePlugin: true
        IncludeBinary: true
    -
        Description: 'zone'
        HiveType: 'System'
        Category: 'zone'
        KeyPath: 'ControlSet00*\Control\TimeZoneInformation'
        Recursive: false
        DisablePlugin: true
        IncludeBinary: true
    -
        Description: 'zone'
        HiveType: 'Software'
        Category: 'zone'
        KeyPath: 'Microsoft\Windows NT\CurrentVersion\Time Zones\*'
        ValueName: 'TZI'
        Recursive: false
        DisablePlugin: true
        IncludeBinary: true
    -
        Description: 'zone'
        HiveType: 'Software'
        Category: 'zone'
        KeyPath: 'Microsoft\Windows NT\CurrentVersion\Time Zones\*\Dynamic DST'
        Recursive: false
        DisablePlugin: true
        IncludeBinary: true
    -
        Description: 'name'
        HiveType: 'System'
        Category: 'name'
        KeyPath: 'ControlSet00*\Control\ComputerName\ComputerName'
        ValueName: 'ComputerName'
        Recursive: false
        DisablePlugin: true
        IncludeBinary: true
    -
        Description: 'name'
        HiveType: 'System'
        Category: 'name'
        KeyPath: 'ControlSet00*\Services\Tcpip\Parameters'
        ValueName: 'Hostname'
        Recursive: false
        DisablePlugin: true
        IncludeBinary: true
    -
        Description: 'name'
        HiveType: 'System'
        Category: 'name'
        KeyPath: 'ControlSet00*\Services\Tcpip\Parameters'
        ValueName: 'NV Hostname'
        Recursive: false
        DisablePlugin: true
        IncludeBinary: true
    -
        Description: 'release'
        HiveType: 'Software'
        Category: 'release'
        KeyPath: 'Microsoft\Windows NT\CurrentVersion'
        ValueName: 'CurrentBuild'
        Recursive: false
        DisablePlugin: true
        IncludeBinary: true
    -
        Description: 'release'
        HiveType: 'Software'
        Category: 'release'
        KeyPath: 'Microsoft\Windows NT\CurrentVersion'
        ValueName: 'UBR'
        Recursive: false
        DisablePlugin: true
        IncludeBinary: true
    -
        Description: 'release'
        HiveType: 'Software'
        Category: 'release'
        KeyPath: 'Microsoft\Windows NT\CurrentVersion'
        ValueName: 'DisplayVersion'
        Recursive: false
        DisablePlugin: true
        IncludeBinary: true
    -
        Description: 'release'
        HiveType: 'Software'
        Category: 'release'
        KeyPath: 'Microsoft\Windows NT\CurrentVersion'
        ValueName: 'ReleaseId'
        Recursive: false
        DisablePlugin: true
        IncludeBinary: true
    -
        Description: 'release'
        HiveType: 'Software'
        Category: 'release'
        KeyPath: 'Microsoft\Windows NT\CurrentVersion'
        ValueName: 'EditionID'
        Recursive: false
        DisablePlugin: true
        IncludeBinary: true
    -
        Description: 'release'
        HiveType: 'Software'
        Category: 'release'
        KeyPath: 'Microsoft\Windows NT\CurrentVersion'
        ValueName: 'ProductName'
        Recursive: false
        DisablePlugin: true
        IncludeBinary: true
    -
        Description: 'release'
        HiveType: 'System'
        Category: 'release'
        KeyPath: 'ControlSet00*\Control\ProductOptions'
        ValueName: 'ProductType'
        Recursive: false
        DisablePlugin: true
        IncludeBinary: true
    -
        Description: 'Windows folder'
        HiveType: 'Software'
        Category: 'Windows folder'
        KeyPath: 'Microsoft\Windows NT\CurrentVersion'
        ValueName: 'SystemRoot'
        Recursive: false
        DisablePlugin: true
        IncludeBinary: true
    -
        Description: 'upgrade'
        HiveType: 'Software'
        Category: 'upgrade'
        KeyPath: 'Microsoft\Windows NT\CurrentVersion'
        ValueName: 'InstallDate'
        Recursive: false
        DisablePlugin: true
        IncludeBinary: true
    -
        Description: 'upgrade'
        HiveType: 'System'
        Category: 'upgrade'
        KeyPath: 'Setup\Source OS*'
        ValueName: 'CurrentBuild'
        Recursive: false
        DisablePlugin: true
        IncludeBinary: true
    -
        Description: 'role'
        HiveType: 'System'
        Category: 'role'
        KeyPath: 'ControlSet00*\Services\NTDS\Parameters'
        Recursive: false
        DisablePlugin: true
        IncludeBinary: true
    -
        Description: 'domain'
        HiveType: 'System'
        Category: 'domain'
        KeyPath: 'ControlSet00*\Services\Tcpip\Parameters'
        ValueName: 'Domain'
        Recursive: false
        DisablePlugin: true
        IncludeBinary: true
    -
        Description: 'domain'
        HiveType: 'System'
        Category: 'domain'
        KeyPath: 'ControlSet00*\Services\Tcpip\Parameters'
        ValueName: 'NV Domain'
        Recursive: false
        DisablePlugin: true
        IncludeBinary: true
    -
        Description: 'domain'
        HiveType: 'Security'
        Category: 'domain'
        KeyPath: 'Policy\PolPrDmS'
        Recursive: false
        DisablePlugin: true
        IncludeBinary: true
    -
        Description: 'domain'
        HiveType: 'Security'
        Category: 'domain'
        KeyPath: 'Policy\PolPrDmN'
        Recursive: false
        DisablePlugin: true
        IncludeBinary: true
    -
        Description: 'domain'
        HiveType: 'Security'
        Category: 'domain'
        KeyPath: 'Policy\PolDnDDN'
        Recursive: false
        DisablePlugin: true
        IncludeBinary: true
    -
        Description: 'domain'
        HiveType: 'Security'
        Category: 'domain'
        KeyPath: 'Policy\PolDnTrN'
        Recursive: false
        DisablePlugin: true
        IncludeBinary: true
    -
        Description: 'addresses'
        HiveType: 'System'
        Category: 'addresses'
        KeyPath: 'ControlSet00*\Services\Tcpip\Parameters\Interfaces\*'
        ValueName: 'EnableDHCP'
        Recursive: false
        DisablePlugin: true
        IncludeBinary: true
    -
        Description: 'addresses'
        HiveType: 'System'
        Category: 'addresses'
        KeyPath: 'ControlSet00*\Services\Tcpip\Parameters\Interfaces\*'
        ValueName: 'IPAddress'
        Recursive: false
        DisablePlugin: true
        IncludeBinary: true
    -
        Description: 'addresses'
        HiveType: 'System'
        Category: 'addresses'
        KeyPath: 'ControlSet00*\Services\Tcpip\Parameters\Interfaces\*'
        ValueName: 'DhcpIPAddress'
        Recursive: false
        DisablePlugin: true
        IncludeBinary: true
    -
        Description: 'addresses'
        HiveType: 'System'
        Category: 'addresses'
        KeyPath: 'ControlSet00*\Services\Tcpip\Parameters\Interfaces\*'
        ValueName: 'DhcpServer'
        Recursive: false
        DisablePlugin: true
        IncludeBinary: true
    -
        Description: 'addresses'
        HiveType: 'System'
        Category: 'addresses'
        KeyPath: 'ControlSet00*\Services\Tcpip\Parameters\Interfaces\*'
        ValueName: 'LeaseObtainedTime'
        Recursive: false
        DisablePlugin: true
        IncludeBinary: true
    -
        Description: 'addresses'
        HiveType: 'System'
        Category: 'addresses'
        KeyPath: 'ControlSet00*\Control\Nsi\{eb004a00-9b1a-11d4-9123-0050047759bc}\7'
        Recursive: false
        DisablePlugin: true
        IncludeBinary: true
    -
        Description: 'addresses'
        HiveType: 'System'
        Category: 'addresses'
        KeyPath: 'ControlSet00*\Control\Nsi\{eb004a00-9b1a-11d4-9123-0050047759bc}\10'
        Recursive: false
        DisablePlugin: true
        IncludeBinary: true
    -
        Description: 'MAC addresses'
        HiveType: 'System'
        Category: 'MAC addresses'
        KeyPath: 'ControlSet00*\Control\NetworkSetup2\Interfaces\*\Kernel'
        ValueName: 'PermanentAddress'
        Recursive: false
        DisablePlugin: true
        IncludeBinary: true
    -
        Description: 'MAC addresses'
        HiveType: 'System'
        Category: 'MAC addresses'
        KeyPath: 'ControlSet00*\Control\NetworkSetup2\Interfaces\*\Kernel'
        ValueName: 'CurrentAddress'
        Recursive: false
        DisablePlugin: true
        IncludeBinary: true
    -
        Description: 'MAC addresses'
        HiveType: 'System'
        Category: 'MAC addresses'
        KeyPath: 'ControlSet00*\Control\Class\{4d36e972-e325-11ce-bfc1-08002be10318}\*'
        ValueName: 'NetCfgInstanceId'
        Recursive: false
        DisablePlugin: true
        IncludeBinary: true
    -
        Description: 'MAC addresses'
        HiveType: 'System'
        Category: 'MAC addresses'
        KeyPath: 'ControlSet00*\Control\Class\{4d36e972-e325-11ce-bfc1-08002be10318}\*'
        ValueName: 'Characteristics'
        Recursive: false
        DisablePlugin: true
        IncludeBinary: true
    -
        Description: 'MAC addresses'
        HiveType: 'System'
        Category: 'MAC addresses'
        KeyPath: 'ControlSet00*\Control\Class\{4d36e972-e325-11ce-bfc1-08002be10318}\*'
        ValueName: 'NetworkAddress'
        Recursive: false
        DisablePlugin: true
        IncludeBinary: true
    -
        Description: 'Entra ID join'
        HiveType: 'System'
        Category: 'Entra ID join'
        KeyPath: 'ControlSet00*\Control\CloudDomainJoin\JoinInfo\*'
        Recursive: false
        DisablePlugin: true
        IncludeBinary: true
    -
        Description: 'Entra ID join'
        HiveType: 'System'
        Category: 'Entra ID join'
        KeyPath: 'ControlSet00*\Control\CloudDomainJoin\TenantInfo\*'
        Recursive: false
        DisablePlugin: true
        IncludeBinary: true
    -
        Description: 'MDM enrolment'
        HiveType: 'Software'
        Category: 'MDM enrolment'
        KeyPath: 'Microsoft\Enrollments\*'
        ValueName: 'ProviderID'
        Recursive: false
        DisablePlugin: true
        IncludeBinary: true
    -
        Description: 'MDM enrolment'
        HiveType: 'Software'
        Category: 'MDM enrolment'
        KeyPath: 'Microsoft\Enrollments\*'
        ValueName: 'UPN'
        Recursive: false
        DisablePlugin: true
        IncludeBinary: true
    -
        Description: 'service files'
        HiveType: 'System'
        Category: 'service files'
        KeyPath: 'ControlSet00*\Services\*'
        ValueName: 'ImagePath'
        Recursive: false
        DisablePlugin: true
        IncludeBinary: true
    -
        Description: 'service files'
        HiveType: 'System'
        Category: 'service files'
        KeyPath: 'ControlSet00*\Services\*'
        ValueName: 'ServiceDll'
        Recursive: false
        DisablePlugin: true
        IncludeBinary: true
    -
        Description: 'service files'
        HiveType: 'System'
        Category: 'service files'
        KeyPath: 'ControlSet00*\Services\*\Parameters'
        ValueName: 'ServiceDll'
        Recursive: false
        DisablePlugin: true
        IncludeBinary: true
    -
        Description: 'service start types'
        HiveType: 'System'
        Category: 'service start types'
        KeyPath: 'ControlSet00*\Services\*'
        ValueName: 'Start'
        Recursive: false
        DisablePlugin: true
        IncludeBinary: true
    -
        Description: 'BAM'
        HiveType: 'System'
        Category: 'BAM'
        KeyPath: 'ControlSet00*\Services\bam\State\UserSettings\*'
        Recursive: false
        DisablePlugin: true
        IncludeBinary: true
    -
        Description: 'BAM'
        HiveType: 'System'
        Category: 'BAM'
        KeyPath: 'ControlSet00*\Services\bam\UserSettings\*'
        Recursive: false
        DisablePlugin: true
        IncludeBinary: true
    -
        Description: 'ShimCache'
        HiveType: 'System'
        Category: 'ShimCache'
        KeyPath: 'ControlSet00*\Control\Session Manager\AppCompatCache'
        ValueName: 'AppCompatCache'
        Recursive: false
        DisablePlugin: true
        IncludeBinary: true
    -
        Description: 'hive read'
        HiveType: 'NTUSER'
        Category: 'hive read'
        KeyPath: '*'
        Recursive: false
        DisablePlugin: true
        IncludeBinary: true
    -
        Description: 'hive read'
        HiveType: 'UsrClass'
        Category: 'hive read'
        KeyPath: '*'
        Recursive: false
        DisablePlugin: true
        IncludeBinary: true
    -
        Description: 'hive read'
        HiveType: 'User'
        Category: 'hive read'
        KeyPath: '*'
        Recursive: false
        DisablePlugin: true
        IncludeBinary: true
    -
        Description: 'UserAssist'
        HiveType: 'NTUSER'
        Category: 'UserAssist'
        KeyPath: 'Software\Microsoft\Windows\CurrentVersion\Explorer\UserAssist\*\Count'
        Recursive: false
        DisablePlugin: true
        IncludeBinary: true
    -
        Description: 'RecentApps'
        HiveType: 'NTUSER'
        Category: 'RecentApps'
        KeyPath: 'Software\Microsoft\Windows\CurrentVersion\Search\RecentApps'
        Recursive: true
        DisablePlugin: true
        IncludeBinary: true
    -
        Description: 'RunMRU'
        HiveType: 'NTUSER'
        Category: 'RunMRU'
        KeyPath: 'Software\Microsoft\Windows\CurrentVersion\Explorer\RunMRU'
        Recursive: false
        DisablePlugin: true
        IncludeBinary: true
    -
        Description: 'MUICache'
        HiveType: 'UsrClass'
        Category: 'MUICache'
        KeyPath: 'Local Settings\Software\Microsoft\Windows\Shell\MuiCache'
        Recursive: false
        DisablePlugin: true
        IncludeBinary: true
    -
        Description: 'program folders'
        HiveType: 'Software'
        Category: 'program folders'
        KeyPath: 'Microsoft\Windows\CurrentVersion'
        ValueName: 'ProgramFilesDir'
        Recursive: false
        DisablePlugin: true
        IncludeBinary: true
    -
        Description: 'program folders'
        HiveType: 'Software'
        Category: 'program folders'
        KeyPath: 'Microsoft\Windows\CurrentVersion'
        ValueName: 'ProgramFilesDir (x86)'
        Recursive: false
        DisablePlugin: true
        IncludeBinary: true
    -
        Description: 'shortcut folders'
        HiveType: 'Software'
        Category: 'shortcut folders'
        KeyPath: 'Microsoft\Windows\CurrentVersion\Explorer\User Shell Folders'
        ValueName: 'Common Programs'
        Recursive: false
        DisablePlugin: true
        IncludeBinary: true
    -
        Description: 'shortcut folders'
        HiveType: 'NTUSER'
        Category: 'shortcut folders'
        KeyPath: 'Software\Microsoft\Windows\CurrentVersion\Explorer\User Shell Folders'
        ValueName: 'Programs'
        Recursive: false
        DisablePlugin: true
        IncludeBinary: true
    -
        Description: 'profiles'
        HiveType: 'Software'
        Category: 'profiles'
        KeyPath: 'Microsoft\Windows NT\CurrentVersion\ProfileList\*'
        ValueName: 'ProfileImagePath'
        Recursive: false
        DisablePlugin: true
        IncludeBinary: true
    # The files and folders noted last, below them a key for each ending and one
    # for folders. No plugin: its rows of those keys can have the last write
    # of the key above, where the values have their own key's.
    -
        Description: 'RecentDocs'
        HiveType: 'NTUSER'
        Category: 'RecentDocs'
        KeyPath: 'Software\Microsoft\Windows\CurrentVersion\Explorer\RecentDocs'
        Recursive: true
        DisablePlugin: true
        IncludeBinary: true
    # The paths entered in File Explorer. RECmd has no plugin for the key.
    -
        Description: 'TypedPaths'
        HiveType: 'NTUSER'
        Category: 'TypedPaths'
        KeyPath: 'Software\Microsoft\Windows\CurrentVersion\Explorer\TypedPaths'
        Recursive: false
        DisablePlugin: true
        IncludeBinary: true
    # The terms searched for in File Explorer, some of them in a key below. No
    # plugin: it fails on a key that has no value for the order.
    -
        Description: 'WordWheelQuery'
        HiveType: 'NTUSER'
        Category: 'WordWheelQuery'
        KeyPath: 'Software\Microsoft\Windows\CurrentVersion\Explorer\WordWheelQuery'
        Recursive: true
        DisablePlugin: true
        IncludeBinary: true
    # Office's documents and folders, in the application's key and in that of each
    # account. No plugin: it gives those of an account twice. Each value has its
    # own time in its text.
    -
        Description: 'File MRU'
        HiveType: 'NTUSER'
        Category: 'File MRU'
        KeyPath: 'Software\Microsoft\Office\*\*\File MRU'
        Recursive: false
        DisablePlugin: true
        IncludeBinary: true
    -
        Description: 'File MRU'
        HiveType: 'NTUSER'
        Category: 'File MRU'
        KeyPath: 'Software\Microsoft\Office\*\*\User MRU\*\File MRU'
        Recursive: false
        DisablePlugin: true
        IncludeBinary: true
    -
        Description: 'Place MRU'
        HiveType: 'NTUSER'
        Category: 'Place MRU'
        KeyPath: 'Software\Microsoft\Office\*\*\Place MRU'
        Recursive: false
        DisablePlugin: true
        IncludeBinary: true
    -
        Description: 'Place MRU'
        HiveType: 'NTUSER'
        Category: 'Place MRU'
        KeyPath: 'Software\Microsoft\Office\*\*\User MRU\*\Place MRU'
        Recursive: false
        DisablePlugin: true
        IncludeBinary: true
    # The documents closed in Word, a key for each, whose own last write is the
    # time of the last closing.
    -
        Description: 'Reading Locations'
        HiveType: 'NTUSER'
        Category: 'Reading Locations'
        KeyPath: 'Software\Microsoft\Office\*\Word\Reading Locations\*'
        Recursive: false
        DisablePlugin: true
        IncludeBinary: true
    # The documents whose editing or content was enabled. No plugin: the one time it
    # gives is the created time of the document's file; when the enabling was, in
    # the value's 24 bytes, it leaves out. It also fails, with no row, where
    # another key of the hive is missing.
    -
        Description: 'TrustRecords'
        HiveType: 'NTUSER'
        Category: 'TrustRecords'
        KeyPath: 'Software\Microsoft\Office\*\*\Security\Trusted Documents\TrustRecords'
        Recursive: false
        DisablePlugin: true
        IncludeBinary: true
    # The setting for recent items and the policies on them, which can tell why
    # an opening left no record. SOFTWARE's own Start_TrackDocs is not read: on
    # Windows 10 and 11 and on Windows Server from 2016 it is 1 from the
    # installation on (the knowledge base, inferred), so it is no user's choice.
    -
        Description: 'recent items'
        HiveType: 'NTUSER'
        Category: 'recent items'
        KeyPath: 'Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'
        ValueName: 'Start_TrackDocs'
        Recursive: false
        DisablePlugin: true
        IncludeBinary: true
    -
        Description: 'recent items'
        HiveType: 'NTUSER'
        Category: 'recent items'
        KeyPath: 'Software\Microsoft\Windows\CurrentVersion\Policies\Explorer'
        ValueName: 'NoRecentDocsHistory'
        Recursive: false
        DisablePlugin: true
        IncludeBinary: true
    -
        Description: 'recent items'
        HiveType: 'NTUSER'
        Category: 'recent items'
        KeyPath: 'Software\Microsoft\Windows\CurrentVersion\Policies\Explorer'
        ValueName: 'ClearRecentDocsOnExit'
        Recursive: false
        DisablePlugin: true
        IncludeBinary: true
    -
        Description: 'recent items'
        HiveType: 'NTUSER'
        Category: 'recent items'
        KeyPath: 'Software\Policies\Microsoft\Windows\Explorer'
        ValueName: 'NoRemoteDestinations'
        Recursive: false
        DisablePlugin: true
        IncludeBinary: true
    -
        Description: 'recent items'
        HiveType: 'NTUSER'
        Category: 'recent items'
        KeyPath: 'Software\Policies\Microsoft\Windows\Explorer'
        ValueName: 'DisableSearchBoxSuggestions'
        Recursive: false
        DisablePlugin: true
        IncludeBinary: true
    -
        Description: 'recent items'
        HiveType: 'Software'
        Category: 'recent items'
        KeyPath: 'Microsoft\Windows\CurrentVersion\Policies\Explorer'
        ValueName: 'NoRecentDocsHistory'
        Recursive: false
        DisablePlugin: true
        IncludeBinary: true
    # The files opened in Paint, in the hive of its package where it is one. No
    # time of their own, nor a plugin's.
    -
        Description: 'Paint Recent File List'
        HiveType: 'NTUSER'
        Category: 'Paint Recent File List'
        KeyPath: 'Software\Microsoft\Windows\CurrentVersion\Applets\Paint\Recent File List'
        Recursive: false
        DisablePlugin: true
        IncludeBinary: true
    -
        Description: 'Paint Recent File List'
        HiveType: 'User'
        Category: 'Paint Recent File List'
        KeyPath: 'Software\Microsoft\Windows\CurrentVersion\Applets\Paint\Recent File List'
        Recursive: false
        DisablePlugin: true
        IncludeBinary: true
    # Office's two lists again, of an Office from the Microsoft Store: expected in
    # the hive of its package, of which none was read.
    -
        Description: 'File MRU'
        HiveType: 'User'
        Category: 'File MRU'
        KeyPath: 'Software\Microsoft\Office\*\*\File MRU'
        Recursive: false
        DisablePlugin: true
        IncludeBinary: true
    -
        Description: 'File MRU'
        HiveType: 'User'
        Category: 'File MRU'
        KeyPath: 'Software\Microsoft\Office\*\*\User MRU\*\File MRU'
        Recursive: false
        DisablePlugin: true
        IncludeBinary: true
    -
        Description: 'Place MRU'
        HiveType: 'User'
        Category: 'Place MRU'
        KeyPath: 'Software\Microsoft\Office\*\*\Place MRU'
        Recursive: false
        DisablePlugin: true
        IncludeBinary: true
    -
        Description: 'Place MRU'
        HiveType: 'User'
        Category: 'Place MRU'
        KeyPath: 'Software\Microsoft\Office\*\*\User MRU\*\Place MRU'
        Recursive: false
        DisablePlugin: true
        IncludeBinary: true
    # What was chosen in the dialogs to open and to save, and which program showed
    # one last. The plugin: it reads the shell items, and its own file, which
    # noctuary reads in place of these rows, has each ending's key with its own
    # last write. Recursive would give the values again as themselves. Last of all,
    # as an exception in a plugin ends the hive's reading.
    -
        Description: 'OpenSavePidlMRU'
        HiveType: 'NTUSER'
        Category: 'OpenSavePidlMRU'
        KeyPath: 'Software\Microsoft\Windows\CurrentVersion\Explorer\ComDlg32\OpenSavePidlMRU'
        Recursive: false
        DisablePlugin: false
        IncludeBinary: true
    -
        Description: 'LastVisitedPidlMRU'
        HiveType: 'NTUSER'
        Category: 'LastVisitedPidlMRU'
        KeyPath: 'Software\Microsoft\Windows\CurrentVersion\Explorer\ComDlg32\LastVisitedPidlMRU'
        Recursive: false
        DisablePlugin: false
        IncludeBinary: true
    -
        Description: 'OpenSavePidlMRU'
        HiveType: 'User'
        Category: 'OpenSavePidlMRU'
        KeyPath: 'Software\Microsoft\Windows\CurrentVersion\Explorer\ComDlg32\OpenSavePidlMRU'
        Recursive: false
        DisablePlugin: false
        IncludeBinary: true
    -
        Description: 'LastVisitedPidlMRU'
        HiveType: 'User'
        Category: 'LastVisitedPidlMRU'
        KeyPath: 'Software\Microsoft\Windows\CurrentVersion\Explorer\ComDlg32\LastVisitedPidlMRU'
        Recursive: false
        DisablePlugin: false
        IncludeBinary: true
