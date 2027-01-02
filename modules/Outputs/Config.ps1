# SPDX-License-Identifier: 0BSD
# Copyright (C) 2026 by outis
#
# Tables and settings of noctuary, read by noctuary.ps1; not a script to run.

# What rests on the knowledge base at a later commit than
# $KnowledgePointInTime: the run log and the overview name each (ADR 0006).
# Commit; Of: what rests on it. None now.
$LaterKnowledge = @()

# A value of Details over this many characters goes to a text file of its own
# in the run folder's values\ (src\ValueFiles.cs).
$LongValueLength = 1000

# The most characters of a cell that Calc shows; it holds them all.
$OdsShownCharacters = 32767

# The words of the two rows of an action with two ends (Get-RowDescriptor): for
# each part, first and last, and end, that of the one row of an action of which
# the records show the end alone:
#   Texts  - the texts of its phrase that read otherwise there, the label or a
#            piece's, each to its text on that row, '' where it is left out
#   End    - what stands at the phrase's end, before the words on a match
#   Length - how the time from the one to the other is given, {} the length
#            (Format-ActionLength); nothing where the host's clock does not tell it
#   AtMost - whether the last row's time is one by which the action had ended,
#            so that the length is the longest it can have been
# <time> is the other row's time, <length> that length. The words of several
# refused logons are Get-RowDescriptor's.
$TwoRowPhrases = @(
    @{ Action = 'scheduled task ran'
       first = @{ Length = ' ({})'; AtMost = $false; End = ', ended <time><length>'
                  Texts = @{ 'A scheduled task ran' = 'A scheduled task started'; 'Scheduled task {} ran' = 'Scheduled task {} started' } }
       last  = @{ Length = ' ({})'; AtMost = $false; End = ', started <time><length>'
                  Texts = @{ 'A scheduled task ran' = 'A scheduled task ended'; 'Scheduled task {} ran' = 'Scheduled task {} ended'
                             ' as {}' = ''; ': {}' = ''; ', ended by Task Scheduler' = ' by Task Scheduler' } }
       end   = @{ Length = ''; AtMost = $false; End = ', start not recorded'; Texts = @{} } }
    @{ Action = 'remote interactive logon'
       first = @{ Length = ' (at most {})'; AtMost = $true; End = ', ended by <time><length>'; Texts = @{} }
       last  = @{ Length = ' (at most {})'; AtMost = $true; End = ' had ended by this time, connected since <time><length>'
                  Texts = @{ 'An account logged on remotely by Remote Desktop (logon type 10)' = 'A Remote Desktop connection'
                             'Account {} logged on remotely by Remote Desktop (logon type 10)' = 'Remote Desktop connection of {}' } } }
    @{ Action = 'remote desktop session reconnected'
       first = @{ Length = ' (at most {})'; AtMost = $true; End = ', ended by <time><length>'; Texts = @{} }
       last  = @{ Length = ' (at most {})'; AtMost = $true; End = ' had ended by this time, connected since <time><length>'
                  Texts = @{ 'A remote desktop session was reconnected' = 'A Remote Desktop connection'
                             'The remote desktop session of {} was reconnected' = 'Remote Desktop connection of {}' } } }
    @{ Action = 'program used in a period'
       first = @{ Length = ' (over {})'; AtMost = $false; End = ''
                  Texts = @{ '{} was used in the period to this time' = '{} was in use by this time, last recorded <time><length>' } }
       last  = @{ Length = ' (over {})'; AtMost = $false; End = ''
                  Texts = @{ '{} was used in the period to this time' = '{} was last recorded in use, first recorded <time><length>' } } }
    @{ Action = 'USB disk connected'
       first = @{ Length = ' ({})'; AtMost = $false; End = ', until <time><length>'; Texts = @{} }
       last  = @{ Length = ' ({})'; AtMost = $false; End = ', connected since <time><length>'
                  Texts = @{ 'USB disk {} connected' = 'USB disk {} removed'; ', first time on record' = '' } }
       end   = @{ Length = ''; AtMost = $false; End = ', connection not recorded'; Texts = @{ 'USB disk {} connected' = 'USB disk {} removed' } } }
    # Since when is not known, so no length is told.
    @{ Action = 'USB disk there at a start of Windows'
       first = @{ Length = ''; AtMost = $false; End = ', until <time>'; Texts = @{} }
       last  = @{ Length = ''; AtMost = $false; End = ', already connected when Windows started at <time>'
                  Texts = @{ 'USB disk {} was already connected when Windows started' = 'USB disk {} removed'; ', first time on record' = '' } } }
)

# Stage 2: 2-descriptors
# The most characters of one value a Descriptor takes; Details has it whole.
# Of one over $LongValueLength it takes none, only its length.
$DescriptorValueLength = 300

# The fields of a phrase that hold a program's path beside those of
# $ProgramFields (Get-ProgramPathField): SRUM's text, which can have a group of
# services after the path, and the path of a file that Amcache recorded.
$OtherPathFields = @(
    @{ RecordKind = 'SRUM use in a period'; Field = 'ExeInfo' }
    @{ RecordKind = 'Amcache file entry'; Field = 'FullPath' }
)

# The return code of a task's action, and the error of a run that failed or of a
# task that did not start, a decimal number in its record: the Descriptor gives
# it in hexadecimal, as Windows' own lists of codes do, and Details both ways
# (ConvertTo-HexadecimalCode). Never a meaning: a program's
# own exit status can be the same number. By the records' kinds and field.
$ReturnCode = @{ RecordKinds = @('TaskScheduler 101', 'TaskScheduler 103', 'TaskScheduler 201', 'TaskScheduler 202', 'TaskScheduler 203'); Field = 'ResultCode' }

# Of the two records of a PowerShell pipeline the one whose pieces the Descriptor
# has alone where both have some: what the other holds, cut off, says less than
# its script and command.
$PipelinePhrase = @{ Action = 'PowerShell pipeline executed'; RecordKind = 'Windows PowerShell 800' }

# A bug check code, a decimal number in its record: Details and the Descriptor
# give it in hexadecimal, as Windows' own lists of codes do, with the number as
# recorded after it. 0 reads the same either way and stays.
$BugCheckCode = @{ RecordKinds = @('Kernel-Power 41'); Field = 'BugcheckCode' }
