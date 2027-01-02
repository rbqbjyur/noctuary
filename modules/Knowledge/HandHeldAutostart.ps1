# SPDX-License-Identifier: 0BSD
# Copyright (C) 2026 by outis
#
# The rows of the tables written by hand for autostart entries and the starts
# they cause (modules\Rows\AutostartEntries.ps1, AutostartStarts.ps1), put after
# those of Config.ps1's $HandHeldTables; its kinds of record whose Act ties them
# into one row in $ActRecordKinds.

$HandHeldTables['EventLogs'] += @(
    @{ Log = 'Microsoft-Windows-Shell-Core/Operational'; File = 'Microsoft-Windows-Shell-Core%4Operational.evtx'; Grade = 'run'; RestsOn = 'the file the log is kept in' }
)
# 9703 and 9704: RunOnce's entries begun and done. 9705 and 9706: a key's reading
# begun and done. 9707 and 9708: an entry's start begun and done. 62408 and
# 62409: the same of an app from a package.
foreach ($eventId in 9703, 9704, 9705, 9706, 9707, 9708, 62408, 62409) {
    $shellCoreName = 'Shell-Core {0}' -f $eventId
    $EventsToRead += @{ EventId = $eventId; WindowOnTimeCreated = $false }
    $HandHeldTables['RecordKinds'] += @{ Name = $shellCoreName; Provider = 'Microsoft-Windows-Shell-Core'; EventId = $eventId; FieldsHeld = $true; Logs = @('Microsoft-Windows-Shell-Core/Operational'); Grade = 'none'; RestsOn = 'the event' }
}
# Which key an entry was started from, the records of the same process and thread
# before and after its start tell, and that none is missing between them the
# numbers do, where they are the log's own.
foreach ($eventId in 9703, 9704, 9705, 9706, 9707, 9708, 62408, 62409) {
    foreach ($headerValue in 'ThreadId', 'EventRecordId') { $HeaderFields += @{ RecordKind = 'Shell-Core {0}' -f $eventId; Value = $headerValue; Grade = 'none'; RestsOn = 'the key a start is of is told by it' } }
}

# An entry's start, and one that was tried whose program did not run: two kinds of
# action, since the second is no start. A record's kind of the second the reader
# tells by the process ID of the 9708 (Add-AutostartStartRecord), and keeps in
# ProgramRan: no field of the event holds it. Which record shows a start, and that
# a process ID of 0 is of none, is the knowledge base's, inferred; the level and
# the order of the values its opinion.
$entryRan = 'autostart entry ran'
$entryTried = 'autostart entry tried'
$HandHeldTables['ActionKinds'] += @(
    @{ Name = $entryRan; Label = 'An autostart entry ran'; Place = 1072; Grade = 'none'; RestsOn = 'the name of the action' }
    @{ Name = $entryTried; Label = 'An autostart entry was tried, and its program did not run'; Place = 1073; Grade = 'none'; RestsOn = 'the name of the action' }
)
$entryStartKinds = @(
    @{ Name = 'Shell-Core 9707'; EventId = 9707; Action = $entryRan; Order = 1 }
    @{ Name = 'Shell-Core 9708'; EventId = 9708; Action = $entryRan; Order = 2 }
    @{ Name = 'Shell-Core 62408'; EventId = 62408; Action = $entryRan; Order = 3 }
    @{ Name = 'Shell-Core 62409'; EventId = 62409; Action = $entryRan; Order = 4 }
    @{ Name = 'Shell-Core 9707 where the program did not run'; EventId = 9707; Action = $entryTried; Order = 1 }
    @{ Name = 'Shell-Core 9708 where the program did not run'; EventId = 9708; Action = $entryTried; Order = 2 }
)
$AutostartStartKinds = [string[]]@(foreach ($entryKind in $entryStartKinds) { $entryKind['Name'] })
foreach ($entryKind in $entryStartKinds) {
    $entryKindName = $entryKind['Name']
    if ($entryKind['Action'] -ceq $entryTried) {
        $HandHeldTables['RecordKinds'] += @{ Name = $entryKindName; Provider = 'Microsoft-Windows-Shell-Core'; EventId = $entryKind['EventId']; FieldsHeld = $true; Logs = @('Microsoft-Windows-Shell-Core/Operational'); Grade = 'none'; RestsOn = 'the event' }
        $HandHeldTables['RecordKindTests'] += @{ RecordKind = $entryKindName; Field = 'ProgramRan'; Test = 'equals'; Values = @('no'); AnyCase = $false; Grade = 'inferred'; RestsOn = 'what the process ID means' }
    }
    $ActRecordKinds += $entryKindName
    $HandHeldTables['ActionTraces'] += @{ Action = $entryKind['Action']; RecordKind = $entryKindName; Part = 'foundational'; Side = 'local'; TimeField = 'TimeCreated'; SeedPlace = $entryKind['Order']; OwnTimePlace = $entryKind['Order']
        Releases = @(); Grade = 'inferred'; RestsOn = 'the record that shows the action' }
    $HandHeldTables['DescriptorPieces'] += @{ Action = $entryKind['Action']; Piece = 1; InsteadOfLabel = $false; Text = ': {}'; FieldPlace = $entryKind['Order']; RecordKind = $entryKindName; Field = 'Command'; NoValue = @()
        Grade = 'opinion'; RestsOn = 'the phrase of the action' }
    # The account at whose sign-in the entry was started, and as which its program
    # runs: of an entry of the machine's nobody who set it.
    $HandHeldTables['FieldRoles'] += @{ RecordKind = $entryKindName; Field = 'Header/UserId'; Party = 'account'; Form = 'SID'; Side = 'runs-as'; OtherHostIn = ''; Grade = 'inferred'; RestsOn = 'whom the field names' }
    $entryRank = 0
    foreach ($entryField in 'Command', 'Header/UserId', 'PID') {
        $entryRank++
        if ($entryField -ceq 'PID' -and $entryKind['EventId'] -cin 9707, 62408) { continue }
        $HandHeldTables['DetailFields'] += @{ Action = $entryKind['Action']; RecordKind = $entryKindName; Field = $entryField; Rank = $entryRank; Grade = 'opinion'; RestsOn = 'the order of the values that matter' }
    }
    $entryRank = 89
    foreach ($entryField in 'AutostartEntry', 'EntryTie', 'EntrySetBy') {
        $entryRank++
        $OwnDetailFields += @{ Action = $entryKind['Action']; RecordKind = $entryKindName; Field = $entryField; Rank = $entryRank; Grade = 'none'; RestsOn = 'our own choice' }
    }
}
foreach ($entryAction in $entryRan, $entryTried) {
    $HandHeldTables['ActionLevels'] += @{ Action = $entryAction; Roles = @(); Criticality = '5 informational'; Grade = 'opinion'; RestsOn = 'knowledge base' }
    $NotDeterminedActions += @{ Action = $entryAction; Note = 'no record shows who set the autostart entry'; DecidedBy = 'ADR 0011' }
}
# A start by entries that a clean install has alone: on its own row, and on that of
# the start's other records, which Invoke-AutostartStart puts the field on.
$HandHeldTables['NoiseRules'] += @{
    Name = 'start by an autostart entry as on a clean install'; Kinds = @('Shell-Core 9707', 'Security 4688', 'Sysmon 1', 'Prefetch run'); Roles = @(); Releases = @()
    Actions = @($entryRan, 'process created', 'Windows start or session program started')
    Clauses = @(, @(, @{ Field = 'OrdinaryEntry'; Test = 'exists'; Values = @() }))
    Words = 'the entry, or each that it can be, is one a clean install of Windows has, by its place, name and whole command'
    Caveat = 'the program the entry names was not checked: one put in its place looks the same'
    Grade = 'inferred'; RestsOn = 'knowledge base'
}

# The places that hold an autostart entry, each what the knowledge base says of
# it: whose logon starts it and what the key's last write dates inferred, that of
# RunOnceEx catalogued, whom a machine's or a user's policy script runs as documented. What an
# entry's command starts, it starts as the user who logs on, where nothing else
# is said.
#   Place         - its name, as the other table has it
#   Hive          - the hive: Software, the machine's; NtUser, a user's own; folder: a Startup folder
#   Fact          - of the batch file's entries, '' for a folder
#   Key           - the key below the hive's root
#   Below         - whether the entries stand in the key itself, in each key
#                   directly below it, or in any below it too
#   ValueNamed    - the one value that names a program, '' where each value does
#   StartsAt      - what starts it, in words
#   Approved      - the list of StartupApproved that says an entry is switched
#                   off, '' where none does
#   ReadsSigns    - whether signs are read on its command
#   SignsLeftOut  - the indicators not read there
#   Technique     - what an entry with a sign of medium or higher would be, if its
#                   program is hostile, '' where none is held
#   Caveat        - of every entry there, '' for none
#   KeyRead       - the key as the log of entries names it where it was read for
#                   starts; 'none' for a place whose starts stand there with no key
#                   named, '' for one whose starts it does not have, or not known to
$AutostartPlaces = @()
$runKey = 'Microsoft\Windows\CurrentVersion'
$winlogonKey = 'Microsoft\Windows NT\CurrentVersion\Winlogon'
$setupStartsInRunOnce = 'registry_set_susp_run_key_img_folder' # a set-up's own next step starts from a Temp folder there
foreach ($row in @(
        @('Run', 'Software', "$runKey\Run", 'none', '', 'any user''s logon', 'Run'), @('Run, 32-bit', 'Software', "WOW6432Node\$runKey\Run", 'none', '', 'any user''s logon', 'Run32')
        @('RunOnce', 'Software', "$runKey\RunOnce", 'none', '', 'the next logon of an administrator', ''), @('RunOnce, 32-bit', 'Software', "WOW6432Node\$runKey\RunOnce", 'none', '', 'the next logon of an administrator', '')
        @('RunOnceEx', 'Software', "$runKey\RunOnceEx", 'any key', '', 'the next logon', ''), @('RunOnceEx, 32-bit', 'Software', "WOW6432Node\$runKey\RunOnceEx", 'any key', '', 'the next logon', '')
        , @('Policies Run', 'Software', "$runKey\Policies\Explorer\Run", 'none', '', 'any user''s logon', '')
        @('a user''s Run', 'NtUser', "Software\$runKey\Run", 'none', '', 'this user''s logon', 'Run'), @('a user''s RunOnce', 'NtUser', "Software\$runKey\RunOnce", 'none', '', 'this user''s next logon', '')
        @('a user''s RunOnceEx', 'NtUser', "Software\$runKey\RunOnceEx", 'any key', '', 'this user''s next logon', ''), @('a user''s Policies Run', 'NtUser', "Software\$runKey\Policies\Explorer\Run", 'none', '', 'this user''s logon', '')
    )) {
    $leftOutThere = [string[]]@()
    if ($row[0].Contains('RunOnce')) { $leftOutThere = [string[]]@($setupStartsInRunOnce) }
    $gradeOfPlace = 'inferred'
    if ($row[0].Contains('RunOnceEx')) { $gradeOfPlace = 'catalogued' }
    $AutostartPlaces += @{ Place = $row[0]; Hive = $row[1]; Fact = 'Run keys'; Key = $row[2]; Below = $row[3]; ValueNamed = $row[4]; StartsAt = $row[5]; Approved = $row[6]; ReadsSigns = $true
        SignsLeftOut = $leftOutThere; Technique = 'T1547.001'; Caveat = ''; Grade = $gradeOfPlace; RestsOn = 'the key' }
}
$keyWrittenByWindows = 'the key''s last write dates no change of this entry: Windows writes the key at each of its starts'
foreach ($row in @(
        @('Winlogon Shell', 'Software', $winlogonKey, 'Shell', 'any user''s logon that opens a desktop', 'T1547.004'), @('Winlogon Userinit', 'Software', $winlogonKey, 'Userinit', 'any user''s logon that opens a desktop', 'T1547.004')
        @('Winlogon VMApplet', 'Software', $winlogonKey, 'VMApplet', 'not known', ''), @('a user''s Winlogon Shell', 'NtUser', "Software\$winlogonKey", 'Shell', 'this user''s logon that opens a desktop, in place of the machine''s Shell', 'T1547.004')
    )) {
    $ofMachine = ''
    if ($row[1] -ceq 'Software') { $ofMachine = $keyWrittenByWindows }
    $AutostartPlaces += @{ Place = $row[0]; Hive = $row[1]; Fact = 'Winlogon'; Key = $row[2]; Below = 'none'; ValueNamed = $row[3]; StartsAt = $row[4]; Approved = ''; ReadsSigns = $true
        SignsLeftOut = [string[]]@(); Technique = $row[5]; Caveat = $ofMachine; Grade = 'inferred'; RestsOn = 'the value' }
}
foreach ($row in @(@('Active Setup', ''), @('Active Setup, 32-bit', 'WOW6432Node\'))) {
    $AutostartPlaces += @{ Place = $row[0]; Hive = 'Software'; Fact = 'Active Setup'; Key = $row[1] + 'Microsoft\Active Setup\Installed Components'; Below = 'one key'; ValueNamed = 'StubPath'
        StartsAt = 'any user''s logon, most likely once a user for each version of the component'; Approved = ''; ReadsSigns = $true; SignsLeftOut = [string[]]@(); Technique = 'T1547.014'; Caveat = ''; Grade = 'inferred'; RestsOn = 'the key' }
}
foreach ($row in @(@('Load', 'Load and Run', 'Software\Microsoft\Windows NT\CurrentVersion\Windows', 'Load'), @('Run of the key Windows', 'Load and Run', 'Software\Microsoft\Windows NT\CurrentVersion\Windows', 'Run')
        , @('logon script', 'logon script', 'Environment', 'UserInitMprLogonScript'))) {
    $AutostartPlaces += @{ Place = $row[0]; Hive = 'NtUser'; Fact = $row[1]; Key = $row[2]; Below = 'none'; ValueNamed = $row[3]; StartsAt = 'this user''s logon'; Approved = ''; ReadsSigns = $false
        SignsLeftOut = [string[]]@(); Technique = ''; Caveat = ''; Grade = 'inferred'; RestsOn = 'the value' }
}
# What starts a policy's script, the key below says ($PolicyScriptStarts).
foreach ($hiveOfScripts in 'Software', 'NtUser') {
    $above = ''
    if ($hiveOfScripts -ceq 'NtUser') { $above = 'Software\' }
    foreach ($key in 'Policies\Microsoft\Windows\System\Scripts', 'Microsoft\Windows\CurrentVersion\Group Policy\Scripts', 'Microsoft\Windows\CurrentVersion\Group Policy\State\Machine\Scripts') {
        $AutostartPlaces += @{ Place = 'policy scripts'; Hive = $hiveOfScripts; Fact = 'policy scripts'; Key = $above + $key; Below = 'any key'; ValueNamed = 'Script'; StartsAt = 'not known'; Approved = ''; ReadsSigns = $false
            SignsLeftOut = [string[]]@(); Technique = ''; Caveat = ''; Grade = 'inferred'; RestsOn = 'the key' }
    }
}
$AutostartPlaces += @(
    @{ Place = 'Startup folder'; Hive = 'folder'; Fact = ''; Key = 'ProgramData\Microsoft\Windows\Start Menu\Programs\Startup'; Below = 'none'; ValueNamed = ''; StartsAt = 'any user''s logon'; Approved = 'StartupFolder'
        ReadsSigns = $false; SignsLeftOut = [string[]]@(); Technique = ''; Caveat = ''; Grade = 'inferred'; RestsOn = 'the folder' }
    @{ Place = 'a user''s Startup folder'; Hive = 'folder'; Fact = ''; Key = 'AppData\Roaming\Microsoft\Windows\Start Menu\Programs\Startup'; Below = 'none'; ValueNamed = ''; StartsAt = 'this user''s logon'; Approved = 'StartupFolder'
        ReadsSigns = $false; SignsLeftOut = [string[]]@(); Technique = ''; Caveat = ''; Grade = 'inferred'; RestsOn = 'the folder' }
)

$keysLogged = @('Run', 'Run, 32-bit', 'RunOnce', 'RunOnce, 32-bit', 'Policies Run', 'a user''s Run', 'a user''s RunOnce')
foreach ($place in $AutostartPlaces) {
    $place['KeyRead'] = ''
    if ($keysLogged -ccontains $place['Place']) { $place['KeyRead'] = ('Software\' + $place['Key'].Replace('WOW6432Node\', '')).Replace('Software\Software\', 'Software\') }
    elseif ($place['Fact'] -ceq 'Active Setup') { $place['KeyRead'] = 'none' }
}

# What starts a policy's script, by the key it stands below.
#   Key      - that key's name; StartsAt - of the machine's hive; OfUser - of a user's
$PolicyScriptStarts = @(
    @{ Key = 'Logon'; StartsAt = 'any user''s logon'; OfUser = 'this user''s logon'; Grade = 'documented'; RestsOn = 'the key' }
    @{ Key = 'Logoff'; StartsAt = 'any user''s logoff'; OfUser = 'this user''s logoff'; Grade = 'documented'; RestsOn = 'the key' }
    @{ Key = 'Startup'; StartsAt = 'a start of Windows, as Local System'; OfUser = 'a start of Windows, as Local System'; Grade = 'documented'; RestsOn = 'the key' }
    @{ Key = 'Shutdown'; StartsAt = 'a shutdown of Windows, as Local System'; OfUser = 'a shutdown of Windows, as Local System'; Grade = 'documented'; RestsOn = 'the key' }
)

# The names of the techniques above, as ATT&CK has them.
$AutostartTechniques = @(
    @{ Technique = 'T1547.001'; Name = 'Boot or Logon Autostart Execution: Registry Run Keys / Startup Folder' }
    @{ Technique = 'T1547.004'; Name = 'Boot or Logon Autostart Execution: Winlogon Helper DLL' }
    @{ Technique = 'T1547.014'; Name = 'Boot or Logon Autostart Execution: Active Setup' }
)

# The releases whose clean installs were read for the entries they have, clients
# first, each line in the order they came.
$AutostartReleasesRead = [string[]]@(
    'Windows 10 1507', 'Windows 10 1511', 'Windows 10 1607', 'Windows 10 1703', 'Windows 10 1709', 'Windows 10 1803', 'Windows 10 1809', 'Windows 10 1903', 'Windows 10 1909', 'Windows 10 2004'
    'Windows 10 20H2', 'Windows 10 21H1', 'Windows 10 21H2', 'Windows 10 22H2', 'Windows 11 21H2', 'Windows 11 22H2'
    'Windows Server 2008', 'Windows Server 2008 R2', 'Windows Server 2012', 'Windows Server 2012 R2', 'Windows Server 2016', 'Windows Server 2019', 'Windows Server 2022'
)

# The entries that a clean install of Windows has, each by its place, its name and
# its whole command as the hive holds it, and the releases that have it (the
# knowledge base, inferred; Test-OrdinaryAutostartEntry compares). In a name or a
# command <user> is the folder name of the profile the hive is of, <version> four
# numbers, _ and a digit after them or not, and <32 hex digits> those.
$OrdinaryAutostartEntries = @()
$oneDriveOfUser = '"C:\Users\<user>\AppData\Local\Microsoft\OneDrive\'
$ordinaryByPlace = [ordered]@{
    'Run'                  = @(
        , @('SecurityHealth', '%ProgramFiles%\Windows Defender\MSASCuiL.exe', '10 1703 to 10 1803')
        , @('SecurityHealth', '%windir%\system32\SecurityHealthSystray.exe', '10 1809 to 11 22H2', 'server 2019 to server 2022')
        , @('WindowsDefender', '"%ProgramFiles%\Windows Defender\MSASCuiL.exe"', '10 1607')
    )
    # A user's own, each on any client read: the installs were read soon after their first logon.
    'a user''s Run'        = @(
        , @('OneDriveSetup', 'C:\Windows\SysWOW64\OneDriveSetup.exe /thfirstsetup')
        , @('OneDriveSetup', 'C:\Windows\System32\OneDriveSetup.exe /thfirstsetup')
        , @('OneDrive', ($oneDriveOfUser + 'OneDrive.exe" /background'))
        , @('MicrosoftEdgeAutoLaunch_<32 hex digits>', '"C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe" --no-startup-window --win-session-start /prefetch:5')
        , @('Microsoft Edge Update', '"C:\Users\<user>\AppData\Local\Microsoft\EdgeUpdate\<version>\MicrosoftEdgeUpdateCore.exe"')
    )
    'a user''s RunOnce'    = @(
        , @('Delete Cached Standalone Update Binary', ('C:\Windows\system32\cmd.exe /q /c del /q ' + $oneDriveOfUser + 'StandaloneUpdater\OneDriveSetup.exe"'))
        , @('Delete Cached Update Binary', ('C:\Windows\system32\cmd.exe /q /c del /q ' + $oneDriveOfUser + 'Update\OneDriveSetup.exe"'))
        , @('Uninstall <version>', ('C:\Windows\system32\cmd.exe /q /c rmdir /s /q ' + $oneDriveOfUser + '<version>"'))
        , @('Uninstall <version>\amd64', ('C:\Windows\system32\cmd.exe /q /c rmdir /s /q ' + $oneDriveOfUser + '<version>\amd64"'))
    )
    'Winlogon Shell'       = @(, @('Shell', 'explorer.exe', '10 1507 to 11 22H2', 'server 2008 to server 2022'))
    'Winlogon Userinit'    = @(, @('Userinit', 'C:\Windows\system32\userinit.exe,', '10 1507 to 11 22H2', 'server 2008 to server 2022'))
    'Winlogon VMApplet'    = @(
        , @('VMApplet', 'SystemPropertiesPerformance.exe /pagefile', '10 1507 to 11 22H2', 'server 2008 R2 to server 2022')
        , @('VmApplet', 'rundll32 shell32,Control_RunDLL "sysdm.cpl"', 'server 2008')
    )
    'Active Setup'         = @(
        , @('>{22d6f312-b0f6-11d0-94ab-0080c74c7e95}', '%SystemRoot%\system32\unregmp2.exe /ShowWMP', '10 1507 to 11 22H2', 'server 2016 to server 2022')
        , @('>{26923b43-4d38-484f-9b9e-de460746276c}', 'C:\Windows\System32\ie4uinit.exe -UserIconConfig', 'server 2008 R2')
        , @('>{26923b43-4d38-484f-9b9e-de460746276c}', 'C:\Windows\system32\ie4uinit.exe -UserIconConfig', 'server 2008')
        , @('>{60B49E34-C7CC-11D0-8953-00A0C90347FF}', '"C:\Windows\System32\rundll32.exe" "C:\Windows\System32\iedkcs32.dll",BrandIEActiveSetup SIGNUP', 'server 2008 R2')
        , @('>{60B49E34-C7CC-11D0-8953-00A0C90347FF}', 'RunDLL32 IEDKCS32.DLL,BrandIE4 SIGNUP', 'server 2008')
        , @('{2C7339CF-2B09-4501-B3F3-F3508C9228ED}', '%SystemRoot%\system32\regsvr32.exe /s /n /i:/UserInstall %SystemRoot%\system32\themeui.dll', 'server 2008 to server 2012')
        , @('{2C7339CF-2B09-4501-B3F3-F3508C9228ED}', '/UserInstall', '10 1507 to 11 22H2', 'server 2012 R2 to server 2022')
        , @('{44BBA840-CC51-11CF-AAFA-00AA00B6015C}', '"%ProgramFiles%\Windows Mail\WinMail.exe" OCInstallUserConfigOE', '10 1507 to 10 1703', 'server 2008 to server 2016')
        , @('{6BF52A52-394A-11d3-B153-00C04F79FAA6}', '%SystemRoot%\system32\unregmp2.exe /FirstLogon', '10 1507 to 11 22H2', 'server 2016 to server 2022')
        , @('{89820200-ECBD-11cf-8B85-00AA005B4340}', 'U', '10 1507 to 11 22H2', 'server 2012 R2 to server 2022')
        , @('{89820200-ECBD-11cf-8B85-00AA005B4340}', 'regsvr32.exe /s /n /i:U %SystemRoot%\System32\shell32.dll', 'server 2012')
        , @('{89820200-ECBD-11cf-8B85-00AA005B4340}', 'regsvr32.exe /s /n /i:U shell32.dll', 'server 2008 to server 2008 R2')
        , @('{89820200-ECBD-11cf-8B85-00AA005B4383}', 'C:\Windows\System32\ie4uinit.exe -BaseSettings', 'server 2008 R2')
        , @('{89820200-ECBD-11cf-8B85-00AA005B4383}', 'C:\Windows\System32\ie4uinit.exe -UserConfig', '10 1507 to 11 22H2', 'server 2012 to server 2022')
        , @('{89820200-ECBD-11cf-8B85-00AA005B4383}', 'C:\Windows\system32\ie4uinit.exe -BaseSettings', 'server 2008')
        , @('{89B4C1CD-B018-4511-B0A1-5476DBF70820}', 'C:\Windows\System32\Rundll32.exe C:\Windows\System32\mscories.dll,Install', '10 1507 to 11 22H2', 'server 2012 to server 2022')
        , @('{89B4C1CD-B018-4511-B0A1-5476DBF70820}', 'C:\Windows\system32\Rundll32.exe C:\Windows\system32\mscories.dll,Install', 'server 2008 to server 2008 R2')
        , @('{9459C573-B17A-45AE-9F64-1857B5D58CEE}', '"C:\Program Files (x86)\Microsoft\Edge\Application\<version>\Installer\setup.exe" --configure-user-settings --verbose-logging --system-level', '10 20H2', 'server 2022')
        , @('{9459C573-B17A-45AE-9F64-1857B5D58CEE}', '"C:\Program Files (x86)\Microsoft\Edge\Application\<version>\Installer\setup.exe" --configure-user-settings --verbose-logging --system-level --msedge', '10 1903', '10 1909', '10 2004', '10 21H1', '10 21H2', '11 21H2')
        , @('{9459C573-B17A-45AE-9F64-1857B5D58CEE}', '"C:\Program Files (x86)\Microsoft\Edge\Application\<version>\Installer\setup.exe" --configure-user-settings --verbose-logging --system-level --msedge --channel=stable', '10 22H2', '11 22H2', '10 1909', '10 20H2', '10 21H1', '10 21H2', '11 21H2', 'server 2022')
        , @('{A509B1A7-37EF-4b3f-8CFC-4F3A74704073}', '"C:\Windows\System32\rundll32.exe" "C:\Windows\System32\iesetup.dll",IEHardenAdmin', 'server 2008 R2 to server 2022')
        , @('{A509B1A7-37EF-4b3f-8CFC-4F3A74704073}', '%systemroot%\system32\rundll32.exe iesetup.dll,IEHardenAdmin', 'server 2008')
        , @('{A509B1A8-37EF-4b3f-8CFC-4F3A74704073}', '"C:\Windows\System32\rundll32.exe" "C:\Windows\System32\iesetup.dll",IEHardenUser', 'server 2008 R2 to server 2022')
        , @('{A509B1A8-37EF-4b3f-8CFC-4F3A74704073}', '%systemroot%\system32\rundll32.exe iesetup.dll,IEHardenUser', 'server 2008')
    )
    'Active Setup, 32-bit' = @(
        , @('>{22d6f312-b0f6-11d0-94ab-0080c74c7e95}', '%SystemRoot%\system32\unregmp2.exe /ShowWMP', '10 1507 to 11 22H2', 'server 2016 to server 2022')
        , @('>{26923b43-4d38-484f-9b9e-de460746276c}', 'C:\Windows\SysWOW64\ie4uinit.exe -UserIconConfig', 'server 2008 to server 2008 R2')
        , @('>{60B49E34-C7CC-11D0-8953-00A0C90347FF}', '"C:\Windows\SysWOW64\rundll32.exe" "C:\Windows\SysWOW64\iedkcs32.dll",BrandIEActiveSetup SIGNUP', 'server 2008 R2')
        , @('>{60B49E34-C7CC-11D0-8953-00A0C90347FF}', 'RunDLL32 IEDKCS32.DLL,BrandIE4 SIGNUP', 'server 2008')
        , @('{2C7339CF-2B09-4501-B3F3-F3508C9228ED}', '%SystemRoot%\system32\regsvr32.exe /s /n /i:/UserInstall %SystemRoot%\system32\themeui.dll', 'server 2008 to server 2008 R2')
        , @('{44BBA840-CC51-11CF-AAFA-00AA00B6015C}', '"%ProgramFiles%\Windows Mail\WinMail.exe" OCInstallUserConfigOE', '10 1507 to 10 1703', 'server 2012 to server 2016')
        , @('{44BBA840-CC51-11CF-AAFA-00AA00B6015C}', '"%ProgramFiles(x86)%\Windows Mail\WinMail.exe" OCInstallUserConfigOE', 'server 2008 to server 2008 R2')
        , @('{6BF52A52-394A-11d3-B153-00C04F79FAA6}', '%SystemRoot%\system32\unregmp2.exe /FirstLogon', '10 1507 to 11 22H2', 'server 2016 to server 2022')
        , @('{89820200-ECBD-11cf-8B85-00AA005B4340}', 'regsvr32.exe /s /n /i:U shell32.dll', 'server 2008 to server 2008 R2')
        , @('{89820200-ECBD-11cf-8B85-00AA005B4383}', 'C:\Windows\SysWOW64\ie4uinit.exe -BaseSettings', 'server 2008 to server 2008 R2')
        , @('{89B4C1CD-B018-4511-B0A1-5476DBF70820}', 'C:\Windows\SysWOW64\Rundll32.exe C:\Windows\SysWOW64\mscories.dll,Install', '10 1507 to 11 22H2', 'server 2008 to server 2022')
        , @('{A509B1A7-37EF-4b3f-8CFC-4F3A74704073}', '"C:\Windows\SysWOW64\rundll32.exe" "C:\Windows\SysWOW64\iesetup.dll",IEHardenAdmin', 'server 2008 R2', 'server 2019')
        , @('{A509B1A7-37EF-4b3f-8CFC-4F3A74704073}', '%systemroot%\system32\rundll32.exe iesetup.dll,IEHardenAdmin', 'server 2008')
        , @('{A509B1A8-37EF-4b3f-8CFC-4F3A74704073}', '"C:\Windows\SysWOW64\rundll32.exe" "C:\Windows\SysWOW64\iesetup.dll",IEHardenUser', 'server 2008 R2', 'server 2019')
        , @('{A509B1A8-37EF-4b3f-8CFC-4F3A74704073}', '%systemroot%\system32\rundll32.exe iesetup.dll,IEHardenUser', 'server 2008')
    )
}
foreach ($placeName in $ordinaryByPlace.Keys) {
    foreach ($row in $ordinaryByPlace[$placeName]) {
        $spans = @('10 1507 to 11 22H2')
        if ($row.Count -gt 2) { $spans = @($row[2..($row.Count - 1)]) }
        $releasesOfEntry = [string[]]@(foreach ($span in $spans) {
                $ends = @(foreach ($end in $span -split ' to ') { [Array]::IndexOf($AutostartReleasesRead, 'Windows ' + $end.Replace('server', 'Server')) })
                $AutostartReleasesRead[$ends[0]..$ends[-1]]
            })
        $OrdinaryAutostartEntries += @{ Place = $placeName; Name = $row[0]; Command = $row[1]; Releases = $releasesOfEntry; Grade = 'inferred'; RestsOn = 'a clean install' }
    }
}

$RecordUses += @(foreach ($usedFact in 'Run keys', 'StartupApproved', 'Winlogon', 'Active Setup', 'Load and Run', 'logon script', 'policy scripts') {
        @{ Tool = 'RECmd'; Table = $usedFact; Columns = @(); UsedFor = 'the autostart entries output' }
    })
