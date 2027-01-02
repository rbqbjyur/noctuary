# SPDX-License-Identifier: 0BSD
# Copyright (C) 2026 by outis
#
# Tables and settings of noctuary, read by noctuary.ps1; not a script to run.

# Change r2-srum.
# How a row cites the application timeline's row it has an account from
# (Invoke-SrumAccount). It is of no kind in $OtherRecordKinds: a row of SRUM's
# is looked up, makes no row and is not accounted for as a record.
#   RecordKind    - what the outputs call that record
#   SidField      - its field, as in $ToolCsvForms
#   Via           - what Details says of the value: SRUM gives no path
#   ConnectionSid - how the SID begins of the account the OpenSSH server makes
#                   for each connection (as in $WindowsOwnSids): never given
#   Grade, RestsOn - of the rule, for the overview
$SrumUse = @{
    RecordKind = 'SRUM application timeline row'; SidField = 'Sid'; Via = 'SRUM, by file name only'
    ConnectionSid = 'S-1-5-111-3847866527-469524349-687026318-516638107-1125189541-'
    Grade = 'inferred'; RestsOn = 'knowledge base'
}

# The uses of programs that SRUM counts, as an action (modules\Rows\ProgramUses.ps1).
#   Action     - the kind of action of a use that no run is known of
#   RunActions - the kinds of action whose row a use goes with; a scheduled
#                task's run takes fewer (Invoke-UseJoin)
#   Kinds      - a row a table: Table, as in $ToolCsvForms; the Name of its
#                record; TimeField, the column that dates it; GivesStart,
#                whether its rows say when a use began, not only when it was
#                written; Caveat, its row's, and RepeatedCaveat, that of a use
#                recorded more than once, which has two rows and is true of both;
#                UseAfterSeconds, how long after that time the use can lie, which
#                is a whole minute rounded down; OldestPeriodSeconds, how long
#                before it the use can have begun where no earlier writing and no
#                start of Windows is held: a period is about an hour while the
#                host is on (3,138 of 3,293 on used hosts last 55 to 65 minutes).
#                Both are the knowledge base's, inferred, and for the date window
#                alone (Get-RecordPeriod)
#   Via, TimeLabel, Brings - how a run's row cites such a use, and the fields
#                it takes: what they count is of every run in the period
$SrumPeriodUse = @{
    Action = 'program used in a period'; RunActions = @('process created', 'process exited', 'scheduled task ran')
    Kinds = @(
        @{ Table = 'AppResourceUseInfo'; Name = 'SRUM use in a period'; TimeField = 'Timestamp'; GivesStart = $false
           Caveat = 'time: the end of a period in which it was used, not a start'
           RepeatedCaveat = 'time: the use began before its first record'
           UseAfterSeconds = 60; OldestPeriodSeconds = 3900 }
        @{ Table = 'AppTimelineProvider'; Name = 'SRUM use by file name'; TimeField = 'EndTime'; GivesStart = $true
           Caveat = 'time: the end of a period in which a program of this file name was used, not a start; its folder is not recorded'
           RepeatedCaveat = 'time: the use began before its first record; its folder is not recorded'
           UseAfterSeconds = 0; OldestPeriodSeconds = 0 }
    )
    Via = 'SRUM, by path, of every run in a period'; TimeLabel = 'Use in a period recorded'
    Brings = @('Sid', 'InUseAfter', 'LastRecorded', 'TimesRecorded', 'BytesSent', 'BytesReceived')
}

# What the time of a record taken in is the end of, as Via in $TakenInRules has
# it: a Remote Desktop connection, which had ended by that time; Windows can
# write the record minutes after the end. It gives the row a period. The other
# end: $LogonSessionEndedVia.
$ConnectionEndedVia = 'connection ended by'

# The same record on the row of the network logon itself, which opened no such
# connection: the logon had ended by that time. It gives that row a period too.
$NetworkLogonEndedVia = 'logon session ended by'

# How a process's exit stands on the row of its start, taken in by
# Get-ProcessExitPair's tie and no rule of $TakenInRules (Add-ProcessExitPair):
# its name among the rows taken in, its Via, the label of its time, the kinds of
# record that give that time, the one to take first before, and the fields it
# brings: not the account, which is the one its start names. Its time gives the
# row a period.
$ProcessExit = @{ Name = 'process''s exit'; Via = 'exit'; Label = 'Exited'; Kinds = @('Security 4689', 'Sysmon 5'); Brings = [string[]]@('Status') }

# A wake that shows no act of a person (ADR 0011): one by a timer, and one
# that its record says a task of Windows' own asked for ($CleanInstallTasks).
# Actions: those of a resume. A timer's wake: the time a 107 says it was
# programmed for (ProgrammedFields) is at most TimerSeconds from the time the
# clock was then set to. ReportWithinSeconds: the longest after its wake that a
# report of the wake can be written and still name its task. The host goes back
# to sleep or into hibernation where a 42 with a Reason of Again follows the
# wake within AgainSeconds. Name, Via and Brings: how the wake's records stand
# on the row of the hibernation that takes them in (Add-TimerWakePair), and
# Times: the fields whose times that row is given as its own;
# NoSleepFields: the two it leaves out, and no row shows, where the report
# gives the wake's own time as the sleep's. Note, TaskNote (its {0} the task)
# and AgainNote: why a row is not determined.
$TimerWake = @{
    Actions = [string[]]@('host resumed from sleep', 'host resumed from hibernation', 'host resumed')
    ClockKind = 'Kernel-General 1 where Reason is 2'; ClockField = 'NewTime'
    ProgrammedKind = 'Kernel-Power 107'; ProgrammedFields = [string[]]@('ProgrammedWakeTimeAc', 'ProgrammedWakeTimeDc'); TimerSeconds = 2
    ReportKind = 'Power-Troubleshooter 1'; TextField = 'WakeSourceText'; TextTask = "'NT TASK(\\[^']+)'"; ReportWithinSeconds = 60
    EntryKind = 'Kernel-Power 42'; AgainSeconds = 10
    Again = @{ '6' = 'host entered hibernation'; '7' = 'host entered sleep' }; TakenInBy = 'host entered hibernation'
    Name = 'wake by a timer, hibernation'; Via = 'wake from sleep'
    Brings = [string[]]@('WakeSourceType', 'WakeSourceText', 'SleepDuration')
    Times = [string[]]@('WakeTime', 'ProgrammedWakeTimeAc', 'ProgrammedWakeTimeDc', 'SleepTime')
    NoSleepFields = [string[]]@('SleepTime', 'SleepDuration')
    Note = 'a timer woke the host; the records show no act of a person'
    TaskNote = 'Windows'' own task {0} asked for the wake'
    AgainNote = 'a timer woke the host just before; the records show no act of a person'
    Grade = 'inferred'; RestsOn = 'what the value means'
}

# How the 140 of a task's update that Windows wrote with its creation stands on
# the creation's row, taken in by Find-CreationOfUpdate's test and no rule of
# $TakenInRules (Add-TaskUpdatePair): its name among the rows taken in, its Via,
# the kind of record that goes and the field it brings, the account it names,
# which is not shown to be who updated the task. It dates nothing and puts
# nothing down to anyone.
$TaskUpdate = @{ Name = 'scheduled task updated (TaskScheduler 140), part of scheduled task created'; Via = 'task update'
                 RecordKind = 'TaskScheduler 140'; Brings = [string[]]@('UserName') }

# How the errors PowerShell logged in an engine (RecordKind) stand on the row of
# the engine's start (EngineAction), by the tie that $CrossReferences has, and on
# that of the engine's first error where no start is tied (Add-EngineErrorPair):
# their name among the rows taken in and their Via; they bring nothing, the row
# has them counted (EngineErrors). A script that an antivirus blocked, by the
# start of its ErrorField, keeps its own row and is counted there too: the
# test of the indicator for it.
$EngineError = @{ Name = 'PowerShell error logged (PowerShell 4100), of the row''s engine'; Via = 'error in the engine'
                  Action = 'PowerShell error logged'; EngineAction = 'PowerShell engine started'; RecordKind = 'PowerShell 4100'
                  ErrorField = 'FullyQualifiedErrorId'; Blocked = 'ScriptContainedMaliciousContent' }

# The kinds of action that go on for a time and whose end a record of the row,
# or one taken into it, gives, for the date window (Get-RowPeriod): such a row
# is kept where any part of that time is in it. A use of a program in SRUM is
# one too, by its own record. For the label of that end in Details too
# (src\DetailLabels.cs).
#   Action   - the kind of action, with every narrower one ($BroaderActions);
#              its row's time is the start
#   EndKinds - the kinds of record that show the end, by when each was written:
#              the latest there is taken; @() where the end is the time that a
#              record taken in brings, its connection's, the network logon's
#              or the process's exit's, and no record of the row's own: a
#              reconnect's logoff is of its new logon
#   EndLabel - what Details calls the time of that end; '' for the label of any
#              other record's time, 'Record written'
#   TwoRows  - whether the action has a row at each end (Invoke-RowPair), by its
#              kind alone, never by how long it went on
$ActionPeriods = @(
    @{ Action = 'scheduled task ran'; EndLabel = 'Ended'; TwoRows = $true
       EndKinds = @('TaskScheduler 201', 'TaskScheduler 102', 'TaskScheduler 103', 'TaskScheduler 111', 'TaskScheduler 202', 'TaskScheduler 328', 'TaskScheduler 329', 'TaskScheduler 330') }
    @{ Action = 'PowerShell script block run'; EndKinds = @('PowerShell 4106'); EndLabel = ''; TwoRows = $false }
    @{ Action = 'remote interactive logon'; EndKinds = @(); EndLabel = ''; TwoRows = $true }
    @{ Action = 'remote desktop session reconnected'; EndKinds = @(); EndLabel = ''; TwoRows = $true }
    @{ Action = 'program used in a period'; EndKinds = @(); EndLabel = ''; TwoRows = $true }
    @{ Action = 'network logon'; EndKinds = @(); EndLabel = ''; TwoRows = $false }
    @{ Action = 'process created'; EndKinds = @(); EndLabel = ''; TwoRows = $false }
    @{ Action = 'USB disk connected'; EndLabel = 'Removed'; TwoRows = $true
       EndKinds = @('Partition 1006 where a USB disk was removed', 'USB disk last removed, by the registry') }
    @{ Action = 'USB disk there at a start of Windows'; EndLabel = 'Removed'; TwoRows = $true
       EndKinds = @('Partition 1006 where a USB disk there at a start of Windows was removed', 'USB disk last removed that was there at a start of Windows, by the registry') }
)

# What a row says that reaches past a bound of the date window (Get-PeriodCaveat).
$PeriodCaveats = @{
    'began before'          = 'time: began before the date window'
    'ended after'           = 'time: ended after the date window'
    'may have ended after'  = 'time: may have ended after the date window'
    'first recorded before' = 'time: first recorded before the date window'
    'may have begun before' = 'time: may have begun before the date window'
    'last recorded after'   = 'time: last recorded after the date window'
    'first recorded after'  = 'time: first recorded after the date window, the use may lie in it'
}

# Change r2-look-ups.
# How a row cites what it has of its program's file (Invoke-FileValue), in the
# order Details gives it. Like SRUM's, these records are of no kind in
# $OtherRecordKinds. That each shows a file of that path was there, and not
# that it ran, is the knowledge base's, inferred.
#   Name       - the source
#   RecordKind - what the outputs call its record
#   SourceKey  - of one in a registry hive, its key, which Source names
#   Via        - what Details says of the value: nothing but the path ties it
#   Fields     - the fields a row can take, Amcache's and the ShimCache's as in
#                $ToolCsvForms, MUICache's as its values' names end
#   Grade, RestsOn - of the rule, for the overview
$FileValueSources = @(
    @{ Name = 'Amcache'; RecordKind = 'Amcache file entry'; SourceKey = ''; Via = 'Amcache, by path only'
       Fields = @('SHA1', 'OriginalFileName'); Grade = 'inferred'; RestsOn = 'knowledge base' }
    @{ Name = 'ShimCache'; RecordKind = 'ShimCache entry'; SourceKey = 'AppCompatCache'; Via = 'ShimCache, by path only'
       Fields = @('LastModifiedTimeUTC'); Grade = 'inferred'; RestsOn = 'knowledge base' }
    @{ Name = 'MUICache'; RecordKind = 'MUICache value'; SourceKey = 'MuiCache'; Via = 'MUICache, by path only'
       Fields = @('FriendlyAppName', 'ApplicationCompany'); Grade = 'inferred'; RestsOn = 'knowledge base' }
)

# The first bytes of a file that Amcache's SHA-1 is of (there, inferred): of a
# larger file it is no hash of the file, and is not given.
$AmcacheHashedBytes = 31457280

# The sources of the programs that no other row names (Invoke-UnnamedProgram),
# in the order Named by gives them. What each shows: the knowledge base,
# inferred. RecentFileCache's times: none is held there.
#   Name       - the source
#   RecordKind - what its record is called; Amcache's makes a row
#   SourceKey  - as in $FileValueSources
#   ByWords    - how the time by which the file was there bounds it: of
#                Amcache and MUICache the last write of the key, of the ShimCache
#                that of the cache's
#   Action, TimeField, Caveat - of Amcache's rows: the kind of action, the field
#                that dates it ($TimeFields), and what every such row says
$ProgramSources = @(
    @{ Name = 'Amcache'; RecordKind = 'Amcache file entry'; SourceKey = ''; ByWords = 'up to'
       Action = 'file recorded in Amcache'; TimeField = 'KeyLastWriteTimestamp'
       Caveat = 'no run shown: the file was there at some time up to this one' }
    @{ Name = 'ShimCache'; RecordKind = 'ShimCache entry'; SourceKey = 'AppCompatCache'; ByWords = 'before'; Action = ''; TimeField = ''; Caveat = '' }
    @{ Name = 'MUICache'; RecordKind = 'MUICache value'; SourceKey = 'MuiCache'; ByWords = 'up to'; Action = ''; TimeField = ''; Caveat = '' }
    @{ Name = 'RecentFileCache'; RecordKind = 'RecentFileCache entry'; SourceKey = ''; ByWords = ''; Action = ''; TimeField = ''; Caveat = '' }
)

# The kinds of action whose rows leave a program that they name one that no row
# names (Get-NamedText): each shows that its file was there, or was pointed to,
# and nothing of a run, which what the programs output has of it can tell.
$ActionsNamingNoProgram = @('file opened', 'new file saved', 'folder opened', 'folders browsed', 'item sent to the Recycle Bin', 'shortcut made')

# What comes of an entry of those sources, each of one: Fate, as the code calls
# it; Words, the run log's; Note, the caveat of a line that is there for its case
# indicator alone, '' where none is.
$ProgramEntryFates = @(
    @{ Fate = 'row'; Words = 'made a row'; Note = 'here for its match alone: a value it matched is on no row' }
    @{ Fate = 'line'; Words = 'in the programs output'; Note = '' }
    @{ Fate = 'named'; Words = 'of a program that a row names'; Note = 'here for its match alone: other records name the program, and a value it matched is on no row' }
    @{ Fate = 'library'; Words = 'a .dll or .sys file'; Note = 'here for its match alone: a .dll or .sys file' }
    @{ Fate = 'no file'; Words = 'no path, or a packaged app''s text'; Note = 'here for its match alone: it gives no file''s path' }
    @{ Fate = 'repeated'; Words = 'the same entry held again'; Note = '' }
)

# The fields that hold the path of the program a row is of, by kind of record:
# the first of them a record has.
$ProgramPathFields = @{
    'Security 4688' = @('NewProcessName'); 'Sysmon 1' = @('Image'); 'Prefetch run' = @('FullPath'); 'BAM value' = @('ValueName')
    'UserAssist value' = @('Program'); 'RecentApps entry' = @('Program', 'AppPath')
    'SRUM use in a period' = @('Program')
}

# Stage 2: 2-cross-references
# What the row of a task's run, or of a task that did not start, takes from the
# task's creation or last change is marked by.
$TaskChangeVia = 'task creation or change'

# Why an update of a task, and the runs after it, are put down to the account that
# its 140 names, as most likely (Find-LikelyChange). {}: the update's time.
$LikelyChangeNotes = @{
    Change = 'the record names the account, and the task''s next run was as another one'
    Run = 'the record of the task''s last change ({}) names the account, and the next run was as another one'
}

# What the row of a service's start takes from the service's installation is
# marked by, and why such a start is not determined (Find-ServiceInstall); {}:
# the time of the change of the start type.
$ServiceInstallVia = 'service installation'
$ServiceNotTied = @{
    NotInstalled = 'no record of the service''s installation is tied to its start'
    StartTypeChanged = 'whether a person''s act was behind the last change of the service''s start type ({}) is not known'
    OrderNotTold = 'the order of the start and the service''s installation or changes cannot be told'
}

# What the start of a program by an autostart entry that is no one user's own is
# put down by (Set-AutostartOrigin): no record says who set the entry.
$AutostartVia = 'autostart entry'

# Why the start of a program by a user's own autostart entry is put down to that
# user as most likely alone (New-AutostartOrigin).
$LikelyAutostartNotes = @{
    Key = 'the log does not show whether the user''s key was read or the machine''s'
    Run = 'the run is the only one of the program between the entry''s two records'
}

# How the start that a service's stop ended stands on the stop's row
# (Add-ServiceStart): our own tie, which gives the row its time and nothing else.
$ServiceStartOfStop = @{ Via = 'the service''s start'; Label = 'Started' }

# What tells what started a program, or on whose account (Find-StartOrigin). The
# names here are ours. Which of the ties the knowledge base holds, and which are
# our own finding, not reviewed: ADR 0011.
# TaskRecords: the records of a task's run that name the process the run started,
# and the fields that give its ID and file: the 200 of an action that is a program,
# and the 129, which alone does for a handler (its 200 names the host it ran in,
# whichever task that was started for). OfAuditAlone: whether it ties only a start
# that a 4688 shows; to a Sysmon 1 by itself the knowledge used has no tie of the
# 129. ActionSeconds: the longest from a program's start to either. ServiceManager: below the Windows folder. HostPrograms: those
# that hold many services, or anything a caller names, so that their path alone
# never tells which service it is. CredentialSeconds: the longest from a logon
# session's 4624 to its first program, for the one who asked for the logon to be
# the one who gave the credentials and had the program started;
# CredentialLogonTypes: the logons that are so asked for, as by runas.
# NetworkLogonTypes: those whose session holds only what the account that logged
# on had started from another host. LogonVia and StartVia: what the record that
# names the account is cited as, the session's 4624 or another program's 4688.
$StartOrigin = @{
    TaskRecords = @(
        @{ Kind = 'TaskScheduler 200'; ProcessId = 'EnginePID'; Program = 'ActionName'; OfAuditAlone = $false }
        @{ Kind = 'TaskScheduler 129'; ProcessId = 'ProcessID'; Program = 'Path'; OfAuditAlone = $true }
    )
    ActionSeconds = 1
    ServiceManager = '\System32\services.exe'
    HostPrograms = @('svchost.exe', 'dllhost.exe')
    CredentialSeconds = 1
    CredentialLogonTypes = @('2', '9')
    NetworkLogonTypes = @('3', '8')
    LogonVia = 'logon of the session'
    StartVia = 'start it is put down by'
}

# The caveats of a start's row by what it is put down by: a service tied to it by
# its program's path alone; and an account whose program had it, or what started
# it, run as another.
$ServicePathAloneCaveat = 'service: tied by the program''s path alone, its command line is not recorded'
$PasswordGiverCaveat = 'account: not the one it ran as; who gave that one''s password is not recorded'

# The caveats of a row by active window that names accounts whose active windows
# are all of a network logon, or all of credentials given for a program
# (Get-OpenWindowAttribution): ' for ' and the first of them follow, with how many
# more, which the overview's count leaves out. ShownBy: Get-WindowShownBy's.
$NetworkLogonAloneCaveat = 'account: only a network logon shown active'
$ProgramCredentialsAloneCaveat = 'account: only credentials given for a program shown active'
$LogonAloneCaveats = @(
    @{ ShownBy = 'network logon'; Caveat = $NetworkLogonAloneCaveat }
    @{ ShownBy = 'credentials for a program'; Caveat = $ProgramCredentialsAloneCaveat }
)

# The logons that credentials given for a program make, by their 4624: nobody
# signed in with them. LogonProcess: its LogonProcessName, whole, its closing
# spaces included. Program: the file name of its ProcessName; '' for any, where
# instead a person's account other than the one that logged on must have asked for
# the logon (SubjectUserSid). So the logons of Windows' setup (OOBE), which are a
# person's first session, are none, nor is a check of one's own password.
$ProgramCredentialLogons = @(
    @{ LogonTypes = @('2'); LogonProcess = 'seclogo'; Program = '' }                 # runas, and what starts a program as it does
    @{ LogonTypes = @('2'); LogonProcess = 'Advapi  '; Program = '' }                # a program that logs an account on itself
    @{ LogonTypes = @('2', '11'); LogonProcess = 'CredPro '; Program = 'consent.exe' } # an elevation prompt
)

# How long before its record the time lies up to which Defender removed its
# history (Defender 1013), and to within how much (the knowledge base's,
# inferred: so in every record read).
$RemovedHistoryAge = [TimeSpan]::FromDays(15)
$RemovedHistoryAgeWithin = [TimeSpan]::FromSeconds(2)

# The caveat of a row that stands later than rows written after it, since the
# clock was then set back (Invoke-SetBackCaveat): ' by ' or ' by at least ' and
# by how much follow, which the overview's count leaves out.
$SetBackCaveat = 'time: written before the host''s clock was set back'
