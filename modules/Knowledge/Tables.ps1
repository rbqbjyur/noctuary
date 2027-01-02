# SPDX-License-Identifier: 0BSD
# Copyright (C) 2026 by outis
#
# Functions of noctuary, read by noctuary.ps1; not a script to run.

# The shape of each table the shape check covers (ADR 0007: each table is
# checked at load, the knowledge file's and the rules file's by the
# project's tests alone). Every table of the knowledge file needs one here.
#   Form   - 'hashtable' (the table is one hashtable), 'rows' (an array of
#            hashtables, each a row), 'clause rows' (the same, of the tables
#            that state conditions: the one form a field of the type
#            'clauses' may stand in) or 'strings' (an array of strings, with
#            no Fields)
#   Fields - each field the table or each row must hold, and its type:
#            'string', 'string-or-null', 'integer', 'integer-or-null',
#            'number-or-left-out' (a whole number or a fraction, where the row
#            has the field, which it need not; of a table of rows alone),
#            'boolean', 'string-list' (an array of strings, @() too), 'string-table'
#            (a hashtable of strings to strings, @{} too), 'clauses' (what
#            a record's values must be: Get-TableRowProblem), or
#            'one of: <word>, <word>', a closed list of words, matched with
#            their case: any other word is refused here, at load, so no
#            function that reads one tests for it. No other field is
#            allowed.
# $ExitCodes has no shape: the exit path reads it to report this check's
# failure, so its Pester tests check it instead.
# The grades of a row of stage 2's knowledge tables; 'none' for what the
# knowledge base defines rather than states (a kind of record, a label).
$KnowledgeGradeWords = 'one of: run, research, documented, catalogued, reported, inferred, opinion, assumed, none'
$TableShapes = @{
    KnowledgePointInTime = @{
        Form   = 'hashtable'
        Fields = @{ Commit = 'string'; Build = 'string'; Grading = 'string' }
    }
    KnowledgeGaps = @{
        Form   = 'rows'
        Fields = @{
            Item = 'string'; State = 'string'; Grade = 'string-or-null'
            Scope = 'string'; RestsOn = 'string'; Gap = 'string'
        }
    }
    CommandLineParameters = @{
        Form   = 'rows'
        Fields = @{
            Name = 'string'; Value = 'string'; Run = 'string'; Format = 'string'
            CheckedBy = 'string'
        }
    }
    DisplayRows = @{
        Form   = 'rows'
        Fields = @{ Name = 'string'; Tool = 'string-or-null'; Tells = 'boolean'; Steps = 'string-table' }
    }
    # Change 1-tools
    ToolTable = @{
        Form   = 'rows'
        Fields = @{ Name = 'string'; ProgramFile = 'string'; LibraryFile = 'string'; Reads = 'string'; LastBuild = 'integer-or-null'; PassCounted = 'string' }
    }
    ToolEnvironment = @{
        Form   = 'hashtable'
        Fields = @{
            'Exceptionless__Enabled' = 'string'; 'Exceptionless:Enabled' = 'string-or-null'
            'DOTNET_SYSTEM_GLOBALIZATION_INVARIANT' = 'string'
        }
    }
    # Change 1-intake-forms.
    VelociraptorRootMark = @{ Form = 'strings' }
    LatroManifestColumns = @{ Form = 'strings' }
    LatroHashHeadings = @{ Form = 'strings' }
    LatroOutcomesOfMany = @{ Form = 'strings' }
    KapeCopyLogColumns = @{ Form = 'strings' }
    KapeSkipLogColumns = @{ Form = 'strings' }
    KapeStoredNames = @{
        Form   = 'rows'
        Fields = @{ Stored = 'string'; OnHost = 'string' }
    }
    VelociraptorCollectionRoot = @{
        Form   = 'rows'
        Fields = @{
            Item = 'string'; State = 'string'; Grade = 'string-or-null'
            Scope = 'string'; RestsOn = 'string'
            ResultsFolder = 'string'; UploadsFolder = 'string'; ClientInfo = 'string'
            CollectionContext = 'string'; Requests = 'string'; Log = 'string'
            LogIndex = 'string'; Uploads = 'string'; UploadsIndex = 'string'
            TargetsUploads = 'string'
        }
    }
    # Change 1-staging
    FileRoles = @{
        Form   = 'rows'
        Fields = @{
            Role = 'string'; Artefact = 'string'; Called = 'string'
            Main = 'string-or-null'; BesideBy = 'string-or-null'; NoMain = 'string-or-null'
            ReadByFolder = 'boolean'; AlwaysCopied = 'boolean'; TimesKept = 'boolean'
        }
    }
    FilesToReadRules = @{
        Form   = 'rows'
        Fields = @{ Role = 'string'; Tools = 'string-list'; HostFolder = 'string'; FoldersBelow = 'boolean'; NotBelow = 'string-or-null'; NamePattern = 'string'; BelowWindowsOld = 'boolean' }
    }
    KindsNotRead = @{
        Form   = 'rows'
        Fields = @{ Kind = 'string'; Tool = 'string'; NamePattern = 'string'; HostPattern = 'string' }
    }
    # Change 1-prompts
    MissingToolChoices = @{
        Form   = 'rows'
        Fields = @{ Answer = 'string'; Text = 'string' }
    }
    FreeSpaceChoices = @{
        Form   = 'rows'
        Fields = @{ Answer = 'string'; Text = 'string' }
    }
    # Change 1-tool-output
    ToolOutputKeys = @{
        Form   = 'rows'
        Fields = @{ Tool = 'string'; Key = 'string'; Type = 'string'; Always = 'boolean' }
    }
    EventRecordValues = @{ Form = 'strings' }
    # Change t-judging
    ToolConsoleLines = @{
        Form   = 'rows'
        Fields = @{ Tool = 'string'; Shows = 'string'; Pattern = 'string'; Grade = 'one of: none, logged, note, part, problem'; Text = 'string-or-null' }
    }
    # Change t-shimcache, for t-amcache too
    ParserHiveLines = @{
        Form   = 'rows'
        Fields = @{ Shows = 'string'; Pattern = 'string'; Reading = 'string-or-null' }
    }
    # Change t-csv
    ToolCsvForms = @{
        Form   = 'rows'
        Fields = @{
            Tool = 'string'; Table = 'string'; NamePattern = 'string'; Header = 'string-list'
            Keep = 'string-list'; Times = 'string-table'; NoTime = 'string-list'; JoinBy = 'string-list'
        }
    }
    RecordUses = @{
        Form   = 'rows'
        Fields = @{ Tool = 'string'; Table = 'string'; Columns = 'string-list'; UsedFor = 'string' }
    }
    # Change t-srum
    SrumTables = @{
        Form   = 'rows'
        Fields = @{ Name = 'string'; Id = 'string'; CountLine = 'string-or-null'; Read = 'boolean' }
    }
    ProgramRunFields = @{
        Form   = 'rows'
        Fields = @{ RecordKind = 'string'; Path = 'string'; Sid = 'string-list'; Name = 'string'; Proved = 'boolean' }
    }
    # Change 1-recmd
    HiveKinds = @{
        Form   = 'rows'
        Fields = @{ NamePattern = 'string'; HiveType = 'string'; HoldsRuns = 'boolean' }
    }
    HiveConsoleLines = @{
        Form   = 'rows'
        Fields = @{ Shows = 'string'; Pattern = 'string'; Reading = 'string-or-null'; Caveat = 'string-or-null' }
    }
    HiveValueSources = @{
        Form   = 'hashtable'
        Fields = @{ HiveFile = 'string'; Logs = 'string'; BeforeLogs = 'string'; WithoutLogs = 'string'; NotDetermined = 'string'; Database = 'string' }
    }
    # Change 1-evtx-run
    EventsToRead = @{
        Form   = 'rows'
        Fields = @{ EventId = 'integer'; WindowOnTimeCreated = 'boolean' }
    }
    # Change 1-processing
    EventLogConsoleLines = @{
        Form   = 'rows'
        Fields = @{ Shows = 'string'; Pattern = 'string' }
    }
    # Change 1-verdict
    StatusColours = @{
        Form   = 'hashtable'
        Fields = @{ PASS = 'string'; WARN = 'string'; FAIL = 'string'; STOPPED = 'string'; INFO = 'string' }
    }

    # Stage 2's tables, an anchor a piece in the order the steps run. The
    # fields' meaning is above each table, in the knowledge file or a module.
    # Stage 2: 2-row-values/reading
    ReadableReleases = @{ Form = 'strings' }
    ReleaseBuilds = @{
        Form   = 'rows'
        Fields = @{ Release = 'string'; Build = 'integer' }
    }
    CreatorSubjectReleases = @{ Form = 'strings' }
    RecordKinds = @{
        Form   = 'rows'
        Fields = @{
            Name = 'string'; Provider = 'string'; EventId = 'integer'; FieldsHeld = 'boolean'; Logs = 'string-list'
            Grade = $KnowledgeGradeWords; RestsOn = 'string'
        }
    }
    OtherRecordKinds = @{
        Form   = 'rows'
        Fields = @{ Name = 'string'; Tool = 'string'; Table = 'string'; Grade = $KnowledgeGradeWords; RestsOn = 'string' }
    }
    RecordKindTests = @{
        Form   = 'rows'
        Fields = @{
            RecordKind = 'string'; Field = 'string'
            Test = 'one of: equals, equals-field, not-equals-field, in, not-in, starts-with, not-starts-with, ends-with, not-ends-with, contains, not-exists, is-address, is-not-address, is-not-loopback, is-not-multicast, matches'
            Values = 'string-list'; AnyCase = 'boolean'
            Grade = $KnowledgeGradeWords; RestsOn = 'string'
        }
    }
    EventLogs = @{
        Form   = 'rows'
        Fields = @{ Log = 'string'; File = 'string'; Grade = $KnowledgeGradeWords; RestsOn = 'string' }
    }
    TimeFields = @{
        Form   = 'rows'
        Fields = @{
            RecordKind = 'string'; Field = 'string'
            Verdict = 'one of: shown, interpolated, extrapolated, not held, by its text'; Releases = 'string-list'
            Grade = $KnowledgeGradeWords; RestsOn = 'string'
        }
    }

    # Stage 2: 2-joins/clock

    # Stage 2: 2-joins/pairing
    IdentifierValues = @{
        Form   = 'rows'
        Fields = @{
            Identifier = 'string'; Value = 'string'; Means = 'one of: no value, recurs'
            Grade = $KnowledgeGradeWords; RestsOn = 'string'
        }
    }

    # Stage 2: 2-joins/engine
    ActionTraces = @{
        Form   = 'rows'
        Fields = @{
            Action = 'string'; RecordKind = 'string'; Part = 'one of: foundational, complementary'
            Side = 'one of: local, no domain controller, source, destination, domain controller, domain controller or local, either'
            TimeField = 'string'; SeedPlace = 'integer'; OwnTimePlace = 'integer'; Releases = 'string-list'
            Grade = $KnowledgeGradeWords; RestsOn = 'string'
        }
    }
    JoinRules = @{
        Form   = 'rows'
        Fields = @{
            Name = 'string'; Action = 'string'
            LeftKind = 'string'; LeftField = 'string'; LeftTime = 'string'
            RightKind = 'string'; RightField = 'string'; RightTime = 'string'
            Basis = 'one of: identifier, time, shared values'; Identifier = 'string'
            Compare = 'one of: equal, none, number, next number, account name, program path, address'
            Order = 'one of: left first, right first, any'; Choice = 'one of: nearest, every, last by record number'
            BeforeLeftField = 'string'; NotAcross = 'string'
            WindowSeconds = 'integer'; BeforeSeconds = 'number-or-left-out'; SameBoot = 'boolean'; SameAccount = 'string-list'; AlsoEqual = 'string-list'
            SoleCandidate = 'boolean'; LeftLogReachesBack = 'boolean'; MeasuredAsWritten = 'boolean'
            BothWays = 'boolean'; Candidate = 'boolean'
            ShownOn = 'string-list'; Grade = $KnowledgeGradeWords; RestsOn = 'string'
        }
    }
    WrittenAt = @{
        Form   = 'rows'
        Fields = @{
            Action = 'string'; RecordKind = 'string'; LaterAction = 'string'; WindowSeconds = 'integer'
            Grade = $KnowledgeGradeWords; RestsOn = 'string'
        }
    }
    ActionPeriods = @{
        Form   = 'rows'
        Fields = @{ Action = 'string'; EndKinds = 'string-list'; EndLabel = 'string'; TwoRows = 'boolean' }
    }
    RecordParts = @{
        Form   = 'rows'
        Fields = @{
            RecordKind = 'string'; WholeBy = 'string'; Number = 'string'; Total = 'string'; Joined = 'string'
            Grade = $KnowledgeGradeWords; RestsOn = 'string'
        }
    }

    # Stage 2: 2-joins/rows
    ActionKinds = @{
        Form   = 'rows'
        Fields = @{
            Name = 'string'; Label = 'string'; Place = 'integer'; Grade = $KnowledgeGradeWords; RestsOn = 'string'
        }
    }
    BroaderActions = @{
        Form   = 'rows'
        Fields = @{
            Narrower = 'string'; Broader = 'string'; Grade = $KnowledgeGradeWords; RestsOn = 'string'
        }
    }
    ActionsOfSeveralRecords = @{
        Form   = 'rows'
        Fields = @{
            Action = 'string'; Under = 'string'; RecordKinds = 'string-list'; Grade = $KnowledgeGradeWords; RestsOn = 'string'
        }
    }

    # Stage 2: 2-cross-references
    CrossReferences = @{
        Form   = 'rows'
        Fields = @{
            Name = 'string'
            LeftKind = 'string'; LeftField = 'string'; LeftTime = 'string'
            RightKind = 'string'; RightField = 'string'; RightTime = 'string'
            Basis = 'one of: identifier, time, shared values'; Identifier = 'string'
            Compare = 'one of: equal, none, number, account name'
            Order = 'one of: left first, right first, any'; Choice = 'one of: nearest, every'
            BeforeLeftField = 'string'; NotAcross = 'string'
            WindowSeconds = 'integer'; SameBoot = 'boolean'
            Via = 'string'; Brings = 'string-list'; Grade = $KnowledgeGradeWords; RestsOn = 'string'
        }
    }

    # Stage 2: 2-taken-in
    TakenInRules = @{
        Form   = 'rows'
        Fields = @{
            Name = 'string'; Action = 'string'; RightAction = 'string'
            LeftKind = 'string'; LeftField = 'string'; LeftTime = 'string'
            RightKind = 'string'; RightField = 'string'; RightTime = 'string'
            Basis = 'one of: identifier, time, shared values'; Identifier = 'string'
            Compare = 'string'   # its words are checked by Test-TableReference: one holds a comma
            Order = 'one of: left first, right first, any'; Choice = 'one of: nearest, every'
            WindowSeconds = 'integer'; SameBoot = 'boolean'; Between = 'string-list'
            AlsoEqual = 'string-list'; NotDiffering = 'string-list'; OtherHostIn = 'string'
            WindowsPrograms = 'string-list'; ProgramField = 'string'
            Roles = 'string-list'; Releases = 'string-list'
            First = 'one of: , by time, by record number'; FirstOf = 'string-list'
            Via = 'string'; Brings = 'string-list'; Grade = $KnowledgeGradeWords; RestsOn = 'string'
        }
    }

    # Stage 2: 2-host
    FieldRoles = @{
        Form   = 'rows'
        Fields = @{
            RecordKind = 'string'; Field = 'string'; Party = 'one of: host, account'
            Form = 'one of: name, qualified name, domain, SID, logon ID, address, port, address and port'
            Side = 'one of: source, destination, acting, acted-on, runs-as, linked'; OtherHostIn = 'string'
            Grade = $KnowledgeGradeWords; RestsOn = 'string'
        }
    }
    SpecialValues = @{
        Form   = 'rows'
        Fields = @{
            RecordKind = 'string'; Field = 'string'; Value = 'string'
            Means = 'one of: no value, examined host'; Grade = $KnowledgeGradeWords; RestsOn = 'string'
        }
    }

    # Stage 2: 2-logon-sessions/sessions

    # Stage 2: 2-logon-sessions/accounts
    AttributionFields = @{
        Form   = 'rows'
        Fields = @{
            Action = 'string'; RecordKind = 'string'; Field = 'string'; RequesterField = 'string'; SidBegins = 'string-list'; Caveat = 'string'; DecidedBy = 'string'
        }
    }
    NotDeterminedActions = @{
        Form   = 'rows'
        Fields = @{ Action = 'string'; Note = 'string'; DecidedBy = 'string' }
    }
    CarriedOutActions = @{ Form = 'rows'; Fields = @{ Action = 'string'; DecidedBy = 'string' } }
    NotDeterminedPrograms = @{
        Form   = 'rows'
        Fields = @{ Action = 'string'; RecordKind = 'string'; Path = 'string'; Note = 'string'; DecidedBy = 'string'; UnlessLaunched = 'boolean' }
    }
    GivenAccounts = @{ Form = 'rows'; Fields = @{ Field = 'string'; Form = 'one of: qualified name, SID'; RecordKinds = 'string-list'; DecidedBy = 'string' } }
    ServiceAccountFields = @{ Form = 'strings' }
    UncountedHeaderKinds = @{ Form = 'strings' }
    DefenderSettings = @{
        Form   = 'rows'
        Fields = @{ Test = 'one of: equals, below'; Name = 'string'; Grade = $KnowledgeGradeWords; RestsOn = 'string' }
    }

    # Stage 2: 2-active-windows/windows
    WindowEdges = @{
        Form   = 'rows'
        Fields = @{
            Action = 'string'; Edge = 'one of: opens, closes, bounds'
            Because = 'one of: unlock, lock, resume, sleep, hibernation, reconnect, disconnect, switch back, switch away, shutdown, crash, boot'
            Reaches = 'one of: logon session, host'; LogonIdKind = 'string'; LogonIdField = 'string'
            Grade = $KnowledgeGradeWords; RestsOn = 'string'
        }
    }
    WindowsOwnSids = @{
        Form   = 'rows'
        Fields = @{ Test = 'one of: equals, begins with'; Sid = 'string'; Name = 'string'; Caveat = 'string'; Grade = $KnowledgeGradeWords; RestsOn = 'string' }
    }

    LaterKnowledge = @{ Form = 'rows'; Fields = @{ Commit = 'string'; Of = 'string' } }

    # Stage 2: 2-correlator
    GroupConditions = @{
        Form   = 'rows'
        Fields = @{
            Name = 'string'; Action = 'string'; RecordKind = 'string'; KeyFields = 'string-list'
            AtLeast = 'integer'; WithinSeconds = 'integer'; Criticality = 'string'; Techniques = 'string-list'
        }
    }

    # Stage 2: 2-active-windows/attribution

    # Stage 3: 3-refused-logons
    AttemptRuns = @{
        Form   = 'rows'
        Fields = @{
            Action = 'string'; RecordKind = 'string'; AccountField = 'string'; SameFields = 'string-list'; EndedBy = 'string'; Anonymous = 'string'
            SpraySameFields = 'string-list'
        }
    }
    AttemptLabels = @{ Form = 'rows'; Fields = @{ Action = 'string'; Label = 'string' } }
    FoldedKinds = @{
        Form   = 'rows'
        Fields = @{
            Action = 'string'; RecordKind = 'string'; TextPart = 'string'; SidField = 'string'; NameField = 'string'; KeyFields = 'string-list'
            PauseSeconds = 'integer'
            EndedVia = 'string'; One = 'string'; Several = 'string'; Text = 'string'; SeveralText = 'string'
        }
    }
    OpenValueLabels = @{
        Form   = 'rows'
        Fields = @{ Label = 'string'; Field = 'string'; RecordKind = 'string'; WhereField = 'string'; WhereValue = 'string'; NotBeside = 'string-list' }
    }

    # Stage 2: 5-csv
    TimelineColumns = @{ Form = 'strings' }

    # Stage 2: 2-row-values/order

    # Stage 2: 2-descriptors
    DescriptorPieces = @{
        Form   = 'rows'
        Fields = @{
            Action = 'string'; Piece = 'integer'; InsteadOfLabel = 'boolean'; Text = 'string'
            FieldPlace = 'integer'; RecordKind = 'string'; Field = 'string'; NoValue = 'string-list'
            Grade = $KnowledgeGradeWords; RestsOn = 'string'
        }
    }
    OwnDescriptorPieces = @{
        Form   = 'rows'
        Fields = @{
            Action = 'string'; Piece = 'integer'; InsteadOfLabel = 'boolean'; Text = 'string'
            FieldPlace = 'integer'; RecordKind = 'string'; Field = 'string'; NoValue = 'string-list'
            Grade = $KnowledgeGradeWords; RestsOn = 'string'
        }
    }
    EitherActionRecords = @{
        Form   = 'rows'
        Fields = @{ RecordKind = 'string'; Actions = 'string-list'; Otherwise = 'string'; Grade = $KnowledgeGradeWords; RestsOn = 'string' }
    }
    OwnDetailOrder = @{
        Form   = 'rows'
        Fields = @{ Action = 'string'; RecordKind = 'string'; Fields = 'string-list'; Grade = $KnowledgeGradeWords; RestsOn = 'string' }
    }
    DataParts = @{
        Form   = 'rows'
        Fields = @{ RecordKind = 'string'; Field = 'string'; Names = 'string-list'; After = 'string'; Patterns = 'string-list'; Grade = $KnowledgeGradeWords; RestsOn = 'string' }
    }
    ClockFields = @{
        Form   = 'rows'
        Fields = @{ RecordKind = 'string'; Before = 'string'; After = 'string'; Grade = $KnowledgeGradeWords; RestsOn = 'string' }
    }
    ValueMeanings = @{
        Form   = 'rows'
        Fields = @{ RecordKind = 'string'; Field = 'string'; Value = 'string'; Meaning = 'string'; Grade = $KnowledgeGradeWords; RestsOn = 'string' }
    }
    MessageReferences = @{
        Form   = 'rows'
        Fields = @{ RecordKind = 'string'; Field = 'string'; Grade = $KnowledgeGradeWords; RestsOn = 'string' }
    }
    MessageTexts = @{
        Form   = 'rows'
        Fields = @{ Number = 'integer'; Text = 'string'; Grade = $KnowledgeGradeWords }
    }
    FieldLabels = @{
        Form   = 'rows'
        Fields = @{ Label = 'string'; Field = 'string'; RecordKinds = 'string-list' }
    }
    DetailFields = @{
        Form   = 'rows'
        Fields = @{
            Action = 'string'; RecordKind = 'string'; Field = 'string'; Rank = 'integer'; Grade = $KnowledgeGradeWords; RestsOn = 'string'
        }
    }
    OwnDetailFields = @{
        Form   = 'rows'
        Fields = @{
            Action = 'string'; RecordKind = 'string'; Field = 'string'; Rank = 'integer'; Grade = $KnowledgeGradeWords; RestsOn = 'string'
        }
    }

    # Stage 3's tables, an anchor a piece. The fields' meaning is above each
    # table, in the knowledge file or a module.
    # Stage 3: 3-evaluator/forms
    CriticalityLevels = @{ Form = 'strings' }
    HostRoleWords = @{ Form = 'strings' }
    FileRecordKinds = @{ Form = 'strings' }
    HeaderFields = @{
        Form   = 'rows'
        Fields = @{ RecordKind = 'string'; Value = 'one of: Level, Keywords, Computer, ThreadId, EventRecordId'; Grade = $KnowledgeGradeWords; RestsOn = 'string' }
    }

    # Stage 3: 3-evaluator/tests
    SharedFieldNames = @{
        Form   = 'rows'
        Fields = @{ RecordKind = 'string'; Shared = 'string'; Field = 'string' }
    }
    HexadecimalFields = @{
        Form   = 'rows'
        Fields = @{ RecordKind = 'string'; Field = 'string'; Grade = $KnowledgeGradeWords; RestsOn = 'string' }
    }
    EmptyMeansNotRecorded = @{
        Form   = 'rows'
        Fields = @{ RecordKind = 'string'; Field = 'string'; Grade = $KnowledgeGradeWords; RestsOn = 'string' }
    }

    # Stage 3: 3-evaluator/index (no table)

    # Stage 3: 3-indicators/match
    RulesFile = @{
        Form   = 'hashtable'
        Fields = @{ Name = 'string'; Format = 'integer' }
    }
    RulesFileTables = @{ Form = 'strings' }
    Indicators = @{
        Form   = 'rows'
        Fields = @{
            Indicator = 'string'; Title = 'string'; Behaviour = 'string'; Criticality = 'string'
            Of = 'one of: record, action'; AlsoOn = 'string-list'
            LeftOut = 'one of: fails, unknown'; Rule = 'string'; Grade = $KnowledgeGradeWords; RestsOn = 'string'
        }
    }
    IndicatorTests = @{
        Form   = 'clause rows'
        Fields = @{ Indicator = 'string'; Kinds = 'string-list'; Clauses = 'clauses' }
    }
    ProgramNames = @{
        Form   = 'rows'
        Fields = @{ Indicator = 'string'; Programs = 'string-list' }
    }
    ProgramFields = @{
        Form   = 'clause rows'
        Fields = @{
            RecordKind = 'string'; Field = 'string'; Holds = 'one of: path, name, text, path and host'; Shows = 'one of: match, unknown'; Where = 'clauses'
            Grade = $KnowledgeGradeWords; RestsOn = 'string'
        }
    }
    KnownNormalCases = @{
        Form   = 'clause rows'
        Fields = @{
            Indicator = 'string'; Form = 'string'; Clears = 'boolean'; Kinds = 'string-list'; Clauses = 'clauses'; Caveat = 'string'
            Grade = $KnowledgeGradeWords; RestsOn = 'string'
        }
    }
    DetectionRules = @{
        Form   = 'rows'
        Fields = @{ Rule = 'string'; Set = 'string'; Folder = 'string'; Author = 'string' }
    }
    RuleSets = @{
        Form   = 'rows'
        Fields = @{ Set = 'string'; Words = 'string'; Link = 'string'; Licence = 'string' }
    }
    FieldWords = @{
        Form   = 'rows'
        Fields = @{ Field = 'string'; Words = 'string' }
    }
    IndicatorsLeftOut = @{
        Form   = 'rows'
        Fields = @{ Indicator = 'string'; Why = 'string' }
    }

    # Stage 3: 3-indicators/case-and-order (no table)

    # Stage 3: 3-techniques
    TechniqueTies = @{
        Form   = 'clause rows'
        Fields = @{
            Of = 'one of: record, indicator, action'; Subject = 'string'; Technique = 'string'; Strength = 'string'; Serves = 'string-list'
            Roles = 'string-list'; FromOtherHost = 'boolean'; Kinds = 'string-list'; Clauses = 'clauses'; Grade = $KnowledgeGradeWords; RestsOn = 'string'
        }
    }
    Techniques = @{
        Form   = 'rows'
        Fields = @{ Technique = 'string'; Name = 'string'; Tactics = 'string-list' }
    }
    Tactics = @{
        Form   = 'rows'
        Fields = @{ Tactic = 'string'; Name = 'string'; Place = 'integer' }
    }
    TieStrengths = @{
        Form   = 'rows'
        Fields = @{ Strength = 'string'; Rank = 'integer' }
    }

    # Stage 3: 3-criticality
    ActionLevels = @{
        Form   = 'rows'
        Fields = @{ Action = 'string'; Roles = 'string-list'; Criticality = 'string'; Grade = $KnowledgeGradeWords; RestsOn = 'string' }
    }

    # Stage 3: 3-host-role
    HostRoleTests = @{
        Form   = 'rows'
        Fields = @{
            Statement = 'string'; Roles = 'string-list'; HiveType = 'one of: System, Security'; KeyPath = 'string'; ValueName = 'string'
            Test = 'one of: equals, present, not-empty, empty'; Value = 'string'; Releases = 'string-list'
            Grade = $KnowledgeGradeWords; RestsOn = 'string'
        }
    }

    # Stage 3: 3-noise
    NoiseRules = @{
        Form   = 'clause rows'
        Fields = @{
            Name = 'string'; Kinds = 'string-list'; Roles = 'string-list'; Releases = 'string-list'; Actions = 'string-list'; Clauses = 'clauses'
            Words = 'string'; Caveat = 'string'; Grade = $KnowledgeGradeWords; RestsOn = 'string'
        }
    }
    NoiseContext = @{
        Form   = 'clause rows'
        Fields = @{
            Rule = 'string'; Needs = 'one of: a record beside, the usual value, a dropped logon, the service''s own file, its first start after a start of Windows, its usual run, its place in the Windows folder, a task of a clean install, a dropped start of its engine'; Field = 'string'
            RecordKind = 'string'; RecordField = 'string'
            Clauses = 'clauses'; SecondsBefore = 'integer'; SecondsAfter = 'integer'; Grade = $KnowledgeGradeWords; RestsOn = 'string'
        }
    }
    ServiceFiles = @{
        Form   = 'rows'
        Fields = @{
            Service = 'string'; ImagePath = 'string'; ParametersDll = 'string'; KeyDll = 'string'; Releases = 'string-list'
            Grade = $KnowledgeGradeWords; RestsOn = 'string'
        }
    }
    AutomaticServices = @{
        Form   = 'rows'
        Fields = @{ Service = 'string'; ImagePath = 'string'; ServiceDll = 'string'; Releases = 'string-list'; Grade = $KnowledgeGradeWords; RestsOn = 'string' }
    }
    UsualServiceRuns = @{
        Form   = 'rows'
        Fields = @{ Service = 'string'; ShortestSeconds = 'integer'; LongestSeconds = 'integer'; Grade = $KnowledgeGradeWords; RestsOn = 'string' }
    }
    CleanInstallTasks = @{
        Form   = 'rows'
        Fields = @{ ActionName = 'string'; TaskNames = 'string-list'; Releases = 'string-list'; Grade = $KnowledgeGradeWords; RestsOn = 'string' }
    }

    # Stage 3: 5-csv/one-walk
    NoiseColumns = @{ Form = 'strings' }

    # Stage 3: 5-jsonlines (no table)

    # Stage 3: 4-accounts
    AccountsColumns = @{ Form = 'strings' }
    ProgramsColumns = @{ Form = 'strings' }
    AutostartColumns = @{ Form = 'strings' }
    AutostartNoiseColumns = @{ Form = 'strings' }
    AutostartPlaces = @{
        Form   = 'rows'
        Fields = @{
            Place = 'string'; Hive = 'one of: Software, NtUser, folder'; Fact = 'string'; Key = 'string'; Below = 'one of: none, one key, any key'; ValueNamed = 'string'; StartsAt = 'string'
            Approved = 'string'; ReadsSigns = 'boolean'; SignsLeftOut = 'string-list'; Technique = 'string'; Caveat = 'string'; KeyRead = 'string'; Grade = $KnowledgeGradeWords; RestsOn = 'string'
        }
    }
    PolicyScriptStarts = @{
        Form   = 'rows'
        Fields = @{ Key = 'string'; StartsAt = 'string'; OfUser = 'string'; Grade = $KnowledgeGradeWords; RestsOn = 'string' }
    }
    AutostartTechniques = @{
        Form   = 'rows'
        Fields = @{ Technique = 'string'; Name = 'string' }
    }
    AutostartReleasesRead = @{ Form = 'strings' }
    AutostartStartKinds = @{ Form = 'strings' }
    OrdinaryAutostartEntries = @{
        Form   = 'rows'
        Fields = @{ Place = 'string'; Name = 'string'; Command = 'string'; Releases = 'string-list'; Grade = $KnowledgeGradeWords; RestsOn = 'string' }
    }
    AccountsNoiseColumns = @{ Form = 'strings' }
    LogonTypes = @{
        Form   = 'rows'
        Fields = @{ LogonType = 'string'; Words = 'string'; Grade = $KnowledgeGradeWords; RestsOn = 'string' }
    }

    # The ODS form's (modules\Outputs\Ods.ps1)
    OdsWorkbooks = @{
        Form   = 'rows'
        Fields = @{ Output = 'string'; Title = 'string' }
    }
    OdsSheets = @{
        Form   = 'rows'
        Fields = @{ Output = 'string'; Workbook = 'string'; Name = 'string'; Styled = 'boolean' }
    }
    OdsRowHeights = @{ Form = 'strings' }
    OdsColumnForms = @{
        Form   = 'rows'
        Fields = @{ Outputs = 'string-list'; Name = 'string'; Width = 'integer'; Kind = 'one of: text, time, count, details' }
    }
    OdsFills = @{
        Form   = 'rows'
        Fields = @{ Column = 'string'; Start = 'string'; Fill = 'string' }
    }

    # Stage 3: 5-overview
    OverviewColumns = @{ Form = 'strings' }
    GapConditionWords = @{ Form = 'strings' }
    GapConditionValues = @{
        Form   = 'rows'
        Fields = @{ Word = 'string'; RecordKind = 'string'; Field = 'string' }
    }
    CaveatMeanings = @{
        Form   = 'rows'
        Fields = @{ Holds = 'string'; Means = 'string' }
    }
    GapStatements = @{
        Form   = 'rows'
        Fields = @{ Items = 'string-list'; Met = 'string-list'; Statement = 'string' }
    }
}

# The values that one text of a record (Field: Data, an unnamed one) holds, by our
# own choice: the knowledge base does not settle how EvtxECmd separates them, so a
# text is split only where it parses whole and in one way, and is kept either way
# (Add-DataPart). Names: the pairs <name>=<value> the text holds, in their
# order, the values of the first two standing before them all. After: the name
# of what follows the pairs; there the last pair's value alone stands before
# them. Patterns: the forms the text can have, tried in this order, a group a
# value; a group Rest that takes part says that the text holds more than its
# groups name. An 11707 names the product after a word in the language of
# Windows, so any word is taken there. An 8194 gives the file name of the
# program that asked too, where its path is not quoted; its text is split only
# where it holds the separator once. A 1000 and a 1002 have their values in
# the order of the names later releases of Windows give them (the knowledge
# base, inferred), told by the form of those that have one. After the report's
# ID stand the package and the app's ID in it, both or neither, and last, in a
# 1002 alone, the kind of hang, which one of Windows 10 1507 to 1803 lacks:
# Binary alone gives it there (Add-HangKind). Any other number of values after
# the ID, those of a packaged app's hang on such a release among them, names
# none of them. The three ends such a text can have exclude each other, so that a
# crafted one is not read again for each. Of a text of another form the
# report's ID alone is taken, the one GUID that stands alone in it, none where
# two do; one all zeros is not counted. A 1001's report ID is the GUID with a
# number each side of it that at most a hash or a number and a cabinet's ID
# follow: none where the text does not end so. The event's name is the value
# before the response, known by its English words. The first parameter follows
# the cabinet's ID, and is taken for the events whose first parameter names a
# program, which its version follows, or an app's package by its full name,
# which the app's ID in it follows. Of a failed update or servicing the
# parameter that names who asked is taken (P1, P8 or P10, by the event), where
# it is one that the kinds of record ask for and every value before it has its
# own form: EvtxECmd leaves an empty value out, so a count alone would not tell
# its place. Of a WUDFVerifierFailure, whose reports are folded ($FoldedKinds),
# all the parameters (P1 to P10) are taken as one text: what stands between the
# cabinet's ID and the first path, of an attached file or the report's folder,
# and only where nothing but such paths, a number, the report's ID and what can
# follow it comes after. Of the lines of a PowerShell 4103 the severity and the
# shell's ID say nothing of the pipeline and have no name; where its lines are not
# these, those alone are taken that a rule compares. Of a PowerShell 4100's, those
# that a rule compares, a sign tests or a phrase names.
$DataParts = @(
    @{ RecordKind = 'Windows PowerShell 400'; Field = 'Data'; After = ''; Patterns = @(); Grade = 'none'; RestsOn = 'our own choice'
       Names = @(
           'NewEngineState', 'PreviousEngineState', 'SequenceNumber', 'HostName', 'HostVersion', 'HostId', 'HostApplication',
           'EngineVersion', 'RunspaceId', 'PipelineId', 'CommandName', 'CommandType', 'ScriptName', 'CommandPath', 'CommandLine'
       ) }
    @{ RecordKind = 'Windows PowerShell 403'; Field = 'Data'; After = ''; Patterns = @(); Grade = 'none'; RestsOn = 'our own choice'
       Names = @(
           'NewEngineState', 'PreviousEngineState', 'SequenceNumber', 'HostName', 'HostVersion', 'HostId', 'HostApplication',
           'EngineVersion', 'RunspaceId', 'PipelineId', 'CommandName', 'CommandType', 'ScriptName', 'CommandPath', 'CommandLine'
       ) }
    @{ RecordKind = 'Windows PowerShell 600'; Field = 'Data'; After = ''; Patterns = @(); Grade = 'none'; RestsOn = 'our own choice'
       Names = @(
           'ProviderName', 'NewProviderState', 'SequenceNumber', 'HostName', 'HostVersion', 'HostId', 'HostApplication', 'EngineVersion',
           'RunspaceId', 'PipelineId', 'CommandName', 'CommandType', 'ScriptName', 'CommandPath', 'CommandLine'
       ) }
    @{ RecordKind = 'Windows PowerShell 800'; Field = 'Data'; After = 'CommandInvocations'; Patterns = @(); Grade = 'none'; RestsOn = 'our own choice'
       Names = @(
           'DetailSequence', 'DetailTotal', 'SequenceNumber', 'UserId', 'HostName', 'HostVersion', 'HostId', 'HostApplication',
           'EngineVersion', 'RunspaceId', 'PipelineId', 'ScriptName', 'CommandLine'
       ) }
    @{ RecordKind = 'MsiInstaller 1022'; Field = 'Data'; Names = @(); After = ''; Grade = 'none'; RestsOn = 'our own choice'
       Patterns = @(, '\A(?<Product>(?:[^,]|,(?! ))+), (?<Update>(?:[^,]|,(?! ))+)(?:, \(NULL\))+\z') }
    @{ RecordKind = 'MsiInstaller 1033'; Field = 'Data'; Names = @(); After = ''; Grade = 'none'; RestsOn = 'our own choice'
       Patterns = @(, '\A(?<Product>.+?), (?<Version>\d[\d.]*), (?<Language>\d+), (?<Status>\d+), (?<Manufacturer>(?!,|\(NULL\)).+?)(?:, \(NULL\))*\z') }
    @{ RecordKind = 'MsiInstaller 11707'; Field = 'Data'; Names = @(); After = ''; Grade = 'none'; RestsOn = 'our own choice'
       Patterns = @(, '\A[^:]{1,40}: (?<Product>.+?) -- (?<Message>.+?)(?:, \(NULL\))*\z') }
    @{ RecordKind = 'System Restore 8194'; Field = 'Data'; Names = @(); After = ''; Grade = 'none'; RestsOn = 'our own choice'
       Patterns = @(, '\A(?:(?=(?:(?:(?!\.exe )[^"\\])+\\)*(?<ProcessFileName>(?:(?!\.exe )[^"\\])+(?i:\.exe))(?: |, ))|)(?<CommandLine>(?:[^,]|,(?! ))+), (?<Description>(?:[^,]|,(?! ))+)\z') }
    @{ RecordKind = 'Application Error 1000'; Field = 'Data'; Names = @(); After = ''; Grade = 'inferred'; RestsOn = 'where the text holds each value'
       Patterns = @(
           '\A(?<AppName>.+?), (?<AppVersion>\d+(?:\.\d+){3}), (?<AppTimeStamp>[0-9A-Fa-f]{8}), (?<ModuleName>.+?), (?<ModuleVersion>\d+(?:\.\d+){3}), (?<ModuleTimeStamp>[0-9A-Fa-f]{8}), (?<ExceptionCode>[0-9A-Fa-f]{8}), (?<FaultingOffset>[0-9A-Fa-f]{8}(?:[0-9A-Fa-f]{8})?), (?<ProcessId>[0-9A-Fa-f]+), (?<ProcessCreationTime>[0-9A-Fa-f]{16}), (?<AppPath>.+?), (?<ModulePath>.+?), (?<IntegratorReportId>(?![0-]{36})[0-9A-Fa-f]{8}(?:-[0-9A-Fa-f]{4}){3}-[0-9A-Fa-f]{12})(?:(?<Rest>(?!(?:, (?:[^,]|,(?! ))+){2}\z), .*)|, (?<PackageFullName>(?:[^,]|,(?! ))+), (?<PackageRelativeAppId>(?:[^,]|,(?! ))+))?\z'
           '\A(?<Rest>)(?:.*, )?(?<IntegratorReportId>(?![0-]{36})[0-9A-Fa-f]{8}(?:-[0-9A-Fa-f]{4}){3}-[0-9A-Fa-f]{12})(?:, .*)?\z'
       ) }
    @{ RecordKind = 'Application Hang 1002'; Field = 'Data'; Names = @(); After = ''; Grade = 'inferred'; RestsOn = 'where the text holds each value'
       Patterns = @(
           '\A(?<AppName>.+?), (?<AppVersion>\d+(?:\.\d+){3}), (?<ProcessId>[0-9A-Fa-f]+), (?<StartTime>[0-9A-Fa-f]{16}), (?<TerminationTime>\d+), (?<ExeFileName>.+?), (?<ReportId>(?![0-]{36})[0-9A-Fa-f]{8}(?:-[0-9A-Fa-f]{4}){3}-[0-9A-Fa-f]{12})(?:(?<Rest>(?!(?:(?:, (?:[^,]|,(?! ))+){2})?, (?:[^,]|,(?! ))+\z), .*)|(?:, (?<PackageFullName>(?:[^,]|,(?! ))+), (?<PackageRelativeAppId>(?:[^,]|,(?! ))+))?, (?<HangType>(?:[^,]|,(?! ))+))?\z'
           '\A(?<Rest>)(?:.*, )?(?<ReportId>(?![0-]{36})[0-9A-Fa-f]{8}(?:-[0-9A-Fa-f]{4}){3}-[0-9A-Fa-f]{12})(?:, .*)?\z'
       ) }
    @{ RecordKind = 'Windows Error Reporting 1001'; Field = 'Data'; Names = @(); After = ''; Grade = 'inferred'; RestsOn = 'where the text holds each value'
       Patterns = @(
           '\A(?<Rest>)(?:\d+, ){1,2}(?:(?<EventName>StoreAgent(?:ScanForUpdatesFailure0|DownloadFailure1|InstallFailure1)), Not available, \d+, (?<P1>Update;(?:[^,]|,(?! ))*), [0-9A-Fa-f]{8}|(?<EventName>WindowsUpdateFailure3), Not available, \d+, \d+(?:\.\d+){3}, [0-9A-Fa-f]{8}, [0-9A-Fa-f]{8}(?:-[0-9A-Fa-f]{4}){3}-[0-9A-Fa-f]{12}, \w+, \d+, \d+, [0-9A-Fa-f]+, (?<P8>AutomaticUpdates|UpdateOrchestrator|Update;(?:[^,]|,(?! ))*), \{[0-9A-Fa-f]{8}(?:-[0-9A-Fa-f]{4}){3}-[0-9A-Fa-f]{12}\}|(?<EventName>CbsPackageServicingFailure2), Not available, \d+, \d+(?:\.\d+){3}, [^,]+, \d+(?:\.\d+){3}, [^,]+, [^,]+, [0-9A-Fa-f]{8}, [^,]+, [^,]+, [^,]+, (?<P10>WindowsUpdateAgent|FodHelper\(LanguageFeaturesOnDemand\))(?=, \s*(?:\\\\\?\\)?[A-Za-z]:\\)), (?:.*, \d+, (?<ReportId>[0-9A-Fa-f]{8}(?:-[0-9A-Fa-f]{4}){3}-[0-9A-Fa-f]{12}), \d+(?:, (?:[0-9A-Fa-f]{32}|\d+)(?:, (?:\d+|[0-9A-Fa-f]{8}(?:-[0-9A-Fa-f]{4}){3}-[0-9A-Fa-f]{12}))?)?|.*)\z'
           '\A(?<Rest>)(?:.*?, )?(?:(?<EventName>(?i:APPCRASH|BEX|BEX64|CLR20r3|AppHangB1|RADAR_PRE_LEAK_64|RADAR_PRE_LEAK_WOW64|crashpad_log|SkyDriveClientError|FaultTolerantHeap|MSHTMLLAYOUTHARDASSERT)), Not available, \d+, (?<P1>.+?), (?=\d+(?:\.\d+){3}(?:,? |\z))|(?<EventName>(?i:MoAppCrash|MoAppHang|MoAppHangXProc)), Not available, \d+, (?<P1>[^,_ ]+_\d+(?:\.\d+){3}_[^,_ ]+_[^,_ ]*_[^,_ ]+), (?=praid:))(?:.*, \d+, (?<ReportId>[0-9A-Fa-f]{8}(?:-[0-9A-Fa-f]{4}){3}-[0-9A-Fa-f]{12}), \d+(?:, (?:[0-9A-Fa-f]{32}|\d+)(?:, (?:\d+|[0-9A-Fa-f]{8}(?:-[0-9A-Fa-f]{4}){3}-[0-9A-Fa-f]{12}))?)?|.*)\z'
           '\A(?<Rest>)(?:\d+, ){1,2}(?<EventName>WUDFVerifierFailure), Not available, \d+, (?<Parameters>(?:(?!\\\\\?\\).)+?), (?:(?:\r\n\\\\\?\\[A-Za-z]:\\(?:[^,\r\n]|,(?! ))+)+, (?:\\\\\?\\[A-Za-z]:\\(?:[^,\r\n]|,(?! ))+, )?|\\\\\?\\[A-Za-z]:\\(?:[^,\r\n]|,(?! ))+, )\d+, (?<ReportId>[0-9A-Fa-f]{8}(?:-[0-9A-Fa-f]{4}){3}-[0-9A-Fa-f]{12}), \d+(?:, (?:[0-9A-Fa-f]{32}|\d+)(?:, (?:\d+|[0-9A-Fa-f]{8}(?:-[0-9A-Fa-f]{4}){3}-[0-9A-Fa-f]{12}))?)?\z'
           '\A(?<Rest>)(?:(?:.*?, )?(?<EventName>[^,]+), Not available, (?:.*?, \d+, (?<ReportId>[0-9A-Fa-f]{8}(?:-[0-9A-Fa-f]{4}){3}-[0-9A-Fa-f]{12}), \d+(?:, (?:[0-9A-Fa-f]{32}|\d+)(?:, (?:\d+|[0-9A-Fa-f]{8}(?:-[0-9A-Fa-f]{4}){3}-[0-9A-Fa-f]{12}))?)?|.*?)|.*?, \d+, (?<ReportId>[0-9A-Fa-f]{8}(?:-[0-9A-Fa-f]{4}){3}-[0-9A-Fa-f]{12}), \d+(?:, (?:[0-9A-Fa-f]{32}|\d+)(?:, (?:\d+|[0-9A-Fa-f]{8}(?:-[0-9A-Fa-f]{4}){3}-[0-9A-Fa-f]{12}))?)?)\z'
       ) }
    @{ RecordKind = 'PowerShell 4103'; Field = 'ContextInfo'; Names = @(); After = ''; Grade = 'inferred'; RestsOn = 'where the text holds each value'
       Patterns = @(
           '\A(?!.*(?:, |\r?\n) {8}(?!(?:Host Name|Host Version|Host ID|Host Application|Engine Version|Runspace ID|Pipeline ID|Command Name|Command Type|Script Name|Command Path|Sequence Number|User|Connected User|Shell ID) = )[A-Z][A-Za-z ]* = ) +Severity = [^,\r\n]*(?:, |\r?\n) +Host Name = (?<HostName>.*?)(?:, |\r?\n) +Host Version = (?<HostVersion>.*?)(?:, |\r?\n) +Host ID = (?<HostId>.*?)(?:, |\r?\n) +Host Application = (?<HostApplication>.*?)(?:, |\r?\n) +Engine Version = (?<EngineVersion>.*?)(?:, |\r?\n) +Runspace ID = (?<RunspaceId>[0-9A-Fa-f]{8}(?:-[0-9A-Fa-f]{4}){3}-[0-9A-Fa-f]{12})(?:, |\r?\n) +Pipeline ID = (?<PipelineId>[0-9]+)(?:, |\r?\n) +Command Name = (?<CommandName>.*?)(?:, |\r?\n) +Command Type = (?<CommandType>.*?)(?:, |\r?\n) +Script Name = (?<ScriptName>.*?)(?:, |\r?\n) +Command Path = (?<CommandPath>.*?)(?:, |\r?\n) +Sequence Number = (?<SequenceNumber>[0-9]+)(?:, |\r?\n) +User = (?<UserId>.*?)(?:, |\r?\n) +Connected User = (?<ConnectedUser>.*?)(?:, |\r?\n) +Shell ID = [^,\r\n]*[,\s]*\z'
           '\A(?<Rest>).*(?:, |\r?\n) +Engine Version = [^,\r\n]*(?:, |\r?\n) +Runspace ID = (?<RunspaceId>[0-9A-Fa-f]{8}(?:-[0-9A-Fa-f]{4}){3}-[0-9A-Fa-f]{12})(?:, |\r?\n) +Pipeline ID = (?<PipelineId>[0-9]+)(?:, |\r?\n) +Command Name = .*(?:, |\r?\n) +Sequence Number = (?<SequenceNumber>[0-9]+)(?:, |\r?\n) +User = .*\z'
       ) }
    @{ RecordKind = 'PowerShell 4100'; Field = 'ContextInfo'; Names = @(); After = ''; Grade = 'inferred'; RestsOn = 'where the text holds each value'
       Patterns = @(, '\A(?<Rest>).*(?:, |\r?\n) +Engine Version = [^,\r\n]*(?:, |\r?\n) +Runspace ID = (?<RunspaceId>[0-9A-Fa-f]{8}(?:-[0-9A-Fa-f]{4}){3}-[0-9A-Fa-f]{12})(?:, |\r?\n) +Pipeline ID = [0-9]+(?:, |\r?\n) +Command Name = (?<CommandName>(?:[^,\r\n]|,(?! ))*)(?:, |\r?\n) +Command Type = .*\z') }
    @{ RecordKind = 'PowerShell 4100'; Field = 'Payload'; Names = @(); After = ''; Grade = 'inferred'; RestsOn = 'where the text holds each value'
       Patterns = @(, '\A(?<Rest>).*(?:, |\r?\n)Fully Qualified Error ID = (?<FullyQualifiedErrorId>.+?)(?:(?:, |\r?\n)Recommended Action = .*)?(?:, |\r?\n)\z') }
)

# The host's clock before and after a change, by the record's fields: the row
# value ClockStep is made of the two (Add-ClockStep).
$ClockFields = @(
    @{ RecordKind = 'Kernel-General 1'; Before = 'OldTime'; After = 'NewTime'; Grade = 'none'; RestsOn = 'our own choice' }
    @{ RecordKind = 'Security 4616'; Before = 'PreviousTime'; After = 'NewTime'; Grade = 'none'; RestsOn = 'our own choice' }
)

# The words of Met ($GapStatements) that name no kind of record and no kind of action:
# 'always', and a condition of the run. What holds each, of $Run (a row is one
# of $Run.Rows, on the timeline or in the noise file):
#   'role not determined'    HostFacts.Roles holds more than one role
#   'a server'               HostFacts.Roles holds a role but 'workstation'
#   'loose input'            Intake.Recognised is $false
#   'a Velociraptor collection'  Intake.Layout is 'Velociraptor'
#   'an extracted Velociraptor collection'  the same, and Intake.Packing is
#                            'extracted'
#   'an extracted KAPE collection with no skip log'  Intake.Layout is 'KAPE',
#                            Intake.Packing is 'extracted', and no skip log
#                            stands at its root
#   'a zip name outside ASCII'  Intake.Packing is 'zip' or 'split zip', and a
#                            Path of Intake.Files or Intake.NotRead has a
#                            character above '~' (an entry whose name could not
#                            be read stands in NotRead, with U+FFFD in it)
#   'a cut file'             a file of FilesToRead whose Decision.Cut is $true
#   'a padded file'          one whose Decision.Padded is $true
#   'a hive read'            HiveReadings is not empty
#   'a dirty hive'           a hive reading whose Output.Reading is not 'clean'
#   'a .NET Framework tool'  a tool of Tools whose Build.ClrHeader is 'present'
#   'an event log not passed'  an outcome of FileOutcomes whose File is an event
#                            log and whose Status is not PASS
#   'another host'           a row whose OtherSide is not ''
#   'a network logon from a public address'  a row with a record of its own of
#                            Security 4624 type 3 where IpAddress is not -,
#                            0.0.0.0, ::1 or 127.0.0.1, whose IpAddress is a
#                            public address, as Other hosts tells public from
#                            private
#   'a level not stated for the role'  HostFacts.Roles holds more than one
#                            role, and a row's Criticality is '6 not stated'
#   'attribution by active window'  a row whose AttributionBasis is 'active window'
#   'a name ending in $ by active window'  a row whose AttributionBasis is
#                            'active window', with one of Accounts ending in $
#   'an account not determined'     a row whose AttributionBasis is 'not determined'
#   'an account shown as its SID'   a row with one of Accounts beginning 'S-1-'
#   'a time of unknown zone'  a row whose Time, or one of OtherTimes, is not
#                            known to be UTC
#   'a tactic not stated'    a row whose Tactics holds 'not stated'
#   'a tactic not told'      a row whose Tactics holds 'not told'
#   'a tactic of several'    a row whose Tactics starts with a tactic and has
#                            another after it
#   'several techniques'     a row with more than one of Techniques
#   'a join caveat'          a row with a caveat beginning 'join: rests on' or
#                            'join: not shown on this release'
#   'a record that may repeat'  a row with a caveat beginning
#                            'record: may repeat a record of'
#   'a record taken in'      a row with one of CrossReferences marked TakenIn
#   'a connection with its end'  a row with one of CrossReferences marked
#                            TakenIn that has a Time, a connection's end by its
#                            Via ($ConnectionEndedVia)
#   'a logon session with its end'  the same, a logon session's end
#                            ($LogonSessionEndedVia)
#   'a record on several rows'  one record among the Records of two rows
#   'rows in the noise file' a row whose DroppedBy is not ''
#   'a sign read on an engine start'  EngineSignRows is over 0
#   'a phrase of our own'    a row with a value for a piece of its first kind of
#                            action, the Descriptor's, in $OwnDescriptorPieces,
#                            where $DescriptorPieces has none for that action
#                            and kind of record (Get-HeldKind)
$GapConditionWords = @(
    'always', 'role not determined', 'a server', 'loose input', 'a Velociraptor collection', 'an extracted Velociraptor collection', 'an extracted KAPE collection with no skip log', 'a zip name outside ASCII'
    'a network logon from a public address', 'a level not stated for the role'
    'a cut file', 'a padded file', 'a hive read', 'a dirty hive', 'a .NET Framework tool', 'an event log not passed', 'another host'
    'attribution by active window', 'a name ending in $ by active window', 'an account not determined', 'an account shown as its SID'
    'a time of unknown zone'
    'a tactic not stated', 'a tactic not told', 'a tactic of several', 'several techniques', 'a join caveat', 'a record that may repeat', 'a record taken in'
    'a connection with its end', 'a logon session with its end', 'a record on several rows'
    'rows in the noise file', 'a phrase of our own', 'a sign read on an engine start'
)

function Invoke-KnowledgeFileReading {
    # Fills the tables of the knowledge file, in noctuary's own folder, each
    # with the rows of $HandHeldTables after its own.
    param([string]$Folder)
    $script:KnowledgeTables = Read-ScriptFile -Folder $Folder -Name $KnowledgeFileName -What 'the knowledge file'
    . $KnowledgeTables   # into this function's scope
    foreach ($name in (Get-KnowledgeTableName)) {
        $table = (Get-Variable -Name $name -Scope 0).Value
        if ($HandHeldTables.ContainsKey($name)) { $table = [object[]]($table + $HandHeldTables[$name]) }
        Set-Variable -Name $name -Scope Script -Value $table
    }
}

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

function Invoke-HiveBatchFileReading {
    # Takes in noctuary's batch file for RECmd, in its own folder.
    param([string]$Folder)
    $script:HiveBatchFile = Read-HiveBatchFile -Folder $Folder
}

function Read-HiveBatchFile {
    # @{ Bytes; Entries } of the batch file for RECmd ($HiveBatchFile). It is
    # read once, and is used only where its SHA-256 is the file list's. Throws
    # where it cannot be used, naming the file, its folder and what was found.
    param([string]$Folder)
    try {
        $bytes = (Read-FileByte -Path (Join-Path $Folder $HiveBatchFileName) -Sha256 $FileList.Sha256Of[$HiveBatchFileName]).Bytes
        return @{ Bytes = $bytes; Entries = @(ConvertFrom-HiveBatchText -Text ([System.Text.Encoding]::UTF8.GetString($bytes))) }
    } catch {
        throw ("the batch file for RECmd cannot be used:`n{0}`nfile: {1}`nfolder: {2}`n{3}" -f
            (Get-ErrorMessage $_.Exception), $HiveBatchFileName, $Folder, $FilesBelongTogether)
    }
}

function ConvertFrom-HiveBatchText {
    # The entries in a batch file's text, a row each: HiveType, Fact, KeyPath,
    # ValueName ($null where the entry has none), Recursive, ByPlugin, whether
    # RECmd's plugin for the key reads it, and AsTime, whether RECmd writes its
    # bytes as a time. Only the one
    # form noctuary's own file is written in is read, as its comments say it,
    # and no other YAML: anything else throws. Pure.
    param([string]$Text)
    $withoutComments = $Text -replace '(?m)^ *#.*\n', ''
    $head = [regex]::Match($withoutComments, "\ADescription: '[^'\n]*'\nAuthor: '[^'\n]*'\nVersion: '[^'\n]*'\nId: '[^'\n]*'\nKeys:\n")
    if (-not $head.Success) { throw 'its first lines are not in the form noctuary reads' }
    $quoted = "'(?<{0}>([^'\n]|'')*)'\n"
    $form = [regex]('\G    -\n        Description: ' + ($quoted -f 'fact') + "        HiveType: '(?<hive>[A-Za-z]+)'\n        Category: '\k<fact>'\n" +
        '        KeyPath: ' + ($quoted -f 'key') + '(        ValueName: ' + ($quoted -f 'value') + ')?' +
        '        Recursive: (?<recursive>true|false)\n        DisablePlugin: (?<disabled>true|false)\n        IncludeBinary: true\n(?<time>        BinaryConvert: FILETIME\n)?')
    $number = 0
    $at = $head.Length
    while ($at -lt $withoutComments.Length) {
        $number++
        $entry = $form.Match($withoutComments, $at)
        if (-not $entry.Success) { throw ('entry {0} is not in the form noctuary reads' -f $number) }
        $valueName = $null
        if ($entry.Groups['value'].Success) { $valueName = $entry.Groups['value'].Value.Replace("''", "'") }
        @{ HiveType = $entry.Groups['hive'].Value; Fact = $entry.Groups['fact'].Value.Replace("''", "'"); KeyPath = $entry.Groups['key'].Value.Replace("''", "'")
            ValueName = $valueName; Recursive = $entry.Groups['recursive'].Value -ceq 'true'; ByPlugin = $entry.Groups['disabled'].Value -ceq 'false'
            AsTime = $entry.Groups['time'].Success }
        $at += $entry.Length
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
    # -Modules: noctuary's, as loaded, whose own tables are among them.
    param([string[]]$LeftOut = @(), [object[]]$Modules = @())
    $tables = Get-ShapeCheckedTable -Shapes $TableShapes -Modules $Modules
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
    param([hashtable]$Shapes, [object[]]$Modules = @())
    $tableNames = @{}
    foreach ($tableName in (Get-KnowledgeTableName)) { $tableNames[$tableName] = $true }
    foreach ($tableName in $Shapes.Keys) { $tableNames[$tableName] = $true }
    $tables = @{}
    foreach ($tableName in $tableNames.Keys) {
        # This module's own, or one it imports (or a test's, that dot-sourced
        # the script); else the module's that holds it. The PSVariable is
        # taken, not its value, so that an array is not unrolled.
        $variable = Get-Variable -Name $tableName -ErrorAction SilentlyContinue
        foreach ($module in $Modules) {
            if ($null -ne $variable) { break }
            $variable = $module.SessionState.PSVariable.Get($tableName)
        }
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
        elseif ('string', 'string-or-null', 'integer', 'integer-or-null', 'number-or-left-out', 'boolean', 'string-list', 'string-table' -ccontains $Fields[$name]) { $Fields[$name] }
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
                if ($types[$i] -ceq 'number-or-left-out') { continue }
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
            elseif ($type -ceq 'number-or-left-out') { $right = $value -is [double] -or $value -is [int] -or $value -is [long] }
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

function Group-TableRow {
    # A table's rows by the text of one field, in the table's order: the form
    # in which a function called once a row or a record takes a table, so
    # that it never walks one. Dictionary[string, List[object]], ordinal; a
    # value no row has is no key. Pure.
    param([object[]]$Rows, [string]$Field)
    $groups = [System.Collections.Generic.Dictionary[string, System.Collections.Generic.List[object]]]::new()
    foreach ($row in $Rows) {
        $key = [string]$row[$Field]
        if (-not $groups.ContainsKey($key)) { $groups[$key] = [System.Collections.Generic.List[object]]::new() }
        $groups[$key].Add($row)
    }
    return $groups
}

function Test-TableReference {
    # Whether the tables of stages 2 and 3 hold together: every name one
    # takes from another is defined there, and no row says what a step could
    # only answer by silently tying or dating nothing. -Tables: each table's
    # name to its value, all in their shapes (Assert-TableShape). A
    # List[object] of problems, each naming the table, the row and the name,
    # of stage 3's tables the table and the name, of what a filter leaves out
    # the tool and its table (Get-RecordUseGap); empty where all hold. Names
    # compare with their case. Pure.
    param([hashtable]$Tables)
    $problems = New-Object 'System.Collections.Generic.List[object]'

    # No two rows of one table alike in these fields.
    $uniqueFields = @(
        @('EventsToRead', 'EventId'), @('RecordKinds', 'Name'), @('OtherRecordKinds', 'Name'), @('EventLogs', 'Log'), @('EventLogs', 'File'),
        @('ActionKinds', 'Name'), @('ActionKinds', 'Place'),
        @('BroaderActions', 'Narrower', 'Broader'), @('ActionsOfSeveralRecords', 'Action'), @('ActionTraces', 'Action', 'RecordKind'), @('JoinRules', 'Name'),
        @('WrittenAt', 'Action', 'RecordKind'), @('EitherActionRecords', 'RecordKind'), @('RecordParts', 'RecordKind'), @('CrossReferences', 'Name'), @('TakenInRules', 'Name'), @('TimeFields', 'RecordKind', 'Field', 'Verdict'),
        @('IdentifierValues', 'Identifier', 'Value'), @('SpecialValues', 'RecordKind', 'Field', 'Value'),
        @('DescriptorPieces', 'Action', 'Piece', 'FieldPlace'), @('GroupConditions', 'Name'),
        @('OwnDescriptorPieces', 'Action', 'Piece', 'FieldPlace'), @('OwnDetailOrder', 'Action', 'RecordKind'), @('DataParts', 'RecordKind', 'Field'),
        @('ClockFields', 'RecordKind'), @('ValueMeanings', 'RecordKind', 'Field', 'Value'), @('MessageReferences', 'RecordKind', 'Field'), @('MessageTexts', 'Number')
    )
    foreach ($unique in $uniqueFields) {
        $tableName = $unique[0]
        $seen = New-Object 'System.Collections.Generic.HashSet[string]'
        $rowNumber = 0
        foreach ($row in $Tables[$tableName]) {
            $rowNumber++
            $values = @(foreach ($field in $unique[1..($unique.Count - 1)]) { $row[$field] })
            if (-not $seen.Add($values -join "`n")) {
                $problems.Add(('table {0} row {1}: a second row of {2}' -f $tableName, $rowNumber, ($values -join ', ')))
            }
        }
    }

    # The names each table defines.
    $defined = @{}
    foreach ($what in @('record kind', 'own record kind', 'event log', 'kind of action', 'event ID', 'identifier', 'release', 'trace', 'time field')) {
        $defined[$what] = New-Object 'System.Collections.Generic.HashSet[string]'
    }
    foreach ($row in $Tables['RecordKinds']) { $null = $defined['record kind'].Add($row['Name']) }
    foreach ($row in $Tables['EventLogs']) { $null = $defined['event log'].Add($row['Log']) }
    foreach ($row in $Tables['ActionKinds']) { $null = $defined['kind of action'].Add($row['Name']) }
    foreach ($row in $Tables['EventsToRead']) { $null = $defined['event ID'].Add([string]$row['EventId']) }
    foreach ($row in $Tables['IdentifierValues']) { $null = $defined['identifier'].Add($row['Identifier']) }
    foreach ($row in $Tables['ActionTraces']) { $null = $defined['trace'].Add($row['Action'] + '|' + $row['RecordKind']) }
    foreach ($row in $Tables['TimeFields']) { $null = $defined['time field'].Add($row['RecordKind'] + '|' + $row['Field']) }
    foreach ($release in $Tables['ReadableReleases']) { $null = $defined['release'].Add($release) }

    # Each event has one kind of its own, the one with no test.
    $testedKinds = New-Object 'System.Collections.Generic.HashSet[string]'
    foreach ($row in $Tables['RecordKindTests']) { $null = $testedKinds.Add($row['RecordKind']) }
    $ownKinds = New-Object 'System.Collections.Generic.Dictionary[string, string]'
    $ownKindOf = New-Object 'System.Collections.Generic.Dictionary[string, string]'
    $rowNumber = 0
    foreach ($row in $Tables['RecordKinds']) {
        $rowNumber++
        $eventName = '{0} {1}' -f $row['Provider'], $row['EventId']
        if ($row['Provider'] -ceq '') { $problems.Add(('table RecordKinds row {0}: ''{1}'' has no provider' -f $rowNumber, $row['Name'])) }
        if ($testedKinds.Contains($row['Name'])) { continue }
        if ($ownKinds.ContainsKey($eventName)) {
            $problems.Add(('table RecordKinds row {0}: ''{1}'' and ''{2}'' are both {3} with no test' -f $rowNumber, $ownKinds[$eventName], $row['Name'], $eventName))
        } else {
            $ownKinds[$eventName] = $row['Name']
            $null = $defined['own record kind'].Add($row['Name'])
        }
    }
    $rowNumber = 0
    foreach ($row in $Tables['RecordKinds']) {
        $rowNumber++
        $eventName = '{0} {1}' -f $row['Provider'], $row['EventId']
        if ($ownKinds.ContainsKey($eventName)) {
            $ownKindOf[$row['Name']] = $ownKinds[$eventName]
        } else {
            $problems.Add(('table RecordKinds row {0}: no kind of {1} without a test' -f $rowNumber, $eventName))
        }
    }

    # A kind of record that is no event's is its own, whatever its tests.
    $rowNumber = 0
    foreach ($row in $Tables['OtherRecordKinds']) {
        $rowNumber++
        if (-not $defined['record kind'].Add($row['Name']) -and $ownKindOf.ContainsKey($row['Name'])) {
            $problems.Add(('table OtherRecordKinds row {0}: ''{1}'' is an event''s kind of record too' -f $rowNumber, $row['Name']))
            continue
        }
        $null = $defined['own record kind'].Add($row['Name'])
        $ownKindOf[$row['Name']] = $row['Name']
    }

    # Table, field, what the field names, and whether '' (no name) is allowed.
    $references = @(
        @('RecordKinds', 'EventId', 'event ID', $false), @('RecordKinds', 'Logs', 'event log', $false),
        @('RecordKindTests', 'RecordKind', 'record kind', $false),
        @('BroaderActions', 'Narrower', 'kind of action', $false), @('BroaderActions', 'Broader', 'kind of action', $false),
        @('ActionsOfSeveralRecords', 'Action', 'kind of action', $false), @('ActionsOfSeveralRecords', 'Under', 'kind of action', $false),
        @('ActionsOfSeveralRecords', 'RecordKinds', 'record kind', $false),
        @('ActionTraces', 'Action', 'kind of action', $false), @('ActionTraces', 'RecordKind', 'record kind', $false),
        @('ActionTraces', 'Releases', 'release', $false),
        @('JoinRules', 'Action', 'kind of action', $false), @('JoinRules', 'NotAcross', 'kind of action', $true),
        @('JoinRules', 'LeftKind', 'record kind', $false), @('JoinRules', 'RightKind', 'record kind', $false),
        @('JoinRules', 'Identifier', 'identifier', $true), @('JoinRules', 'ShownOn', 'release', $false),
        @('WrittenAt', 'LaterAction', 'kind of action', $false),
        @('EitherActionRecords', 'RecordKind', 'record kind', $false), @('EitherActionRecords', 'Actions', 'kind of action', $false),
        @('EitherActionRecords', 'Otherwise', 'kind of action', $false),
        @('RecordParts', 'RecordKind', 'record kind', $false),
        @('CrossReferences', 'LeftKind', 'record kind', $false), @('CrossReferences', 'RightKind', 'record kind', $false),
        @('CrossReferences', 'Identifier', 'identifier', $true), @('CrossReferences', 'NotAcross', 'kind of action', $true),
        @('TakenInRules', 'Action', 'kind of action', $false), @('TakenInRules', 'RightAction', 'kind of action', $false),
        @('TakenInRules', 'LeftKind', 'record kind', $false), @('TakenInRules', 'RightKind', 'record kind', $false),
        @('TakenInRules', 'FirstOf', 'record kind', $false), @('TakenInRules', 'Between', 'record kind', $false), @('TakenInRules', 'Identifier', 'identifier', $true), @('TakenInRules', 'Releases', 'release', $false),
        @('TimeFields', 'Releases', 'release', $false), @('ReleaseBuilds', 'Release', 'release', $false),
        @('FieldRoles', 'RecordKind', 'record kind', $false), @('SpecialValues', 'RecordKind', 'record kind', $false),
        @('AttributionFields', 'Action', 'kind of action', $false), @('AttributionFields', 'RecordKind', 'record kind', $false),
        @('NotDeterminedActions', 'Action', 'kind of action', $false), @('CarriedOutActions', 'Action', 'kind of action', $false),
        @('NotDeterminedPrograms', 'Action', 'kind of action', $false), @('NotDeterminedPrograms', 'RecordKind', 'record kind', $false),
        @('WindowEdges', 'Action', 'kind of action', $false), @('WindowEdges', 'LogonIdKind', 'record kind', $true),
        @('GroupConditions', 'Action', 'kind of action', $false), @('GroupConditions', 'RecordKind', 'record kind', $false),
        @('DescriptorPieces', 'Action', 'kind of action', $false), @('DescriptorPieces', 'RecordKind', 'record kind', $false),
        @('DetailFields', 'Action', 'kind of action', $false), @('DetailFields', 'RecordKind', 'record kind', $false),
        @('OwnDetailFields', 'Action', 'kind of action', $false), @('OwnDetailFields', 'RecordKind', 'record kind', $false),
        @('OwnDescriptorPieces', 'Action', 'kind of action', $false), @('OwnDescriptorPieces', 'RecordKind', 'record kind', $false),
        @('OwnDetailOrder', 'Action', 'kind of action', $false), @('OwnDetailOrder', 'RecordKind', 'record kind', $false),
        @('DataParts', 'RecordKind', 'own record kind', $false), @('ClockFields', 'RecordKind', 'own record kind', $false),
        @('ValueMeanings', 'RecordKind', 'record kind', $false), @('MessageReferences', 'RecordKind', 'record kind', $false),
        @('AttemptRuns', 'Action', 'kind of action', $false), @('AttemptRuns', 'RecordKind', 'record kind', $false), @('AttemptRuns', 'EndedBy', 'record kind', $false),
        @('AttemptRuns', 'Anonymous', 'record kind', $false),
        @('AttemptLabels', 'Action', 'kind of action', $false),
        @('FoldedKinds', 'Action', 'kind of action', $false), @('FoldedKinds', 'RecordKind', 'record kind', $false),
        @('OpenValueLabels', 'RecordKind', 'record kind', $false), @('OpenValueLabels', 'NotBeside', 'record kind', $false)
    )
    foreach ($reference in $references) {
        $tableName, $field, $what, $emptyAllowed = $reference
        $rowNumber = 0
        foreach ($row in $Tables[$tableName]) {
            $rowNumber++
            foreach ($name in $row[$field]) {
                if ($emptyAllowed -and $name -ceq '') { continue }
                if (-not $defined[$what].Contains([string]$name)) {
                    $problems.Add(('table {0} row {1} field {2}: no {3} ''{4}'' is defined' -f $tableName, $rowNumber, $field, $what, $name))
                }
            }
        }
    }

    # Each event has a log it is written to, and each log an event: a log
    # left out of $EventLogs would be a log not read, with nothing to say so.
    $logsNamed = New-Object 'System.Collections.Generic.HashSet[string]'
    $rowNumber = 0
    foreach ($row in $Tables['RecordKinds']) {
        $rowNumber++
        if (-not $row['Logs']) { $problems.Add(('table RecordKinds row {0}: ''{1}'' has no log' -f $rowNumber, $row['Name'])) }
        foreach ($log in $row['Logs']) { $null = $logsNamed.Add($log) }
    }
    foreach ($row in $Tables['EventLogs']) {
        if (-not $logsNamed.Contains($row['Log'])) { $problems.Add(('table EventLogs: no event of ''{0}'' is read' -f $row['Log'])) }
    }

    # A time a table compares or dates by has its zone, or 'not held', in
    # $TimeFields: under the event's own kind, TimeCreated under ''.
    $timeReferences = @(
        @('ActionTraces', 'RecordKind', 'TimeField', $true),
        @('JoinRules', 'LeftKind', 'LeftTime', $false), @('JoinRules', 'RightKind', 'RightTime', $false),
        @('JoinRules', 'LeftKind', 'BeforeLeftField', $true),
        @('CrossReferences', 'LeftKind', 'LeftTime', $false), @('CrossReferences', 'RightKind', 'RightTime', $false),
        @('CrossReferences', 'LeftKind', 'BeforeLeftField', $true),
        @('TakenInRules', 'LeftKind', 'LeftTime', $false), @('TakenInRules', 'RightKind', 'RightTime', $false)
    )
    foreach ($reference in $timeReferences) {
        $tableName, $kindField, $field, $emptyAllowed = $reference
        $rowNumber = 0
        foreach ($row in $Tables[$tableName]) {
            $rowNumber++
            $name = $row[$field]
            if ($emptyAllowed -and $name -ceq '') { continue }
            $ownKind = ''
            # A kind not defined is named above.
            if ($name -cne 'TimeCreated' -and -not $ownKindOf.TryGetValue($row[$kindField], [ref]$ownKind)) { continue }
            if (-not $defined['time field'].Contains($ownKind + '|' + $name)) {
                $problems.Add(('table {0} row {1} field {2}: no time field ''{3}'' of ''{4}'' is defined' -f $tableName, $rowNumber, $field, $name, $ownKind))
            }
        }
    }
    $rowNumber = 0
    foreach ($row in $Tables['TimeFields']) {
        $rowNumber++
        $kindHolds = $defined['own record kind'].Contains($row['RecordKind'])
        if ($row['Field'] -ceq 'TimeCreated') { $kindHolds = $row['RecordKind'] -ceq '' }
        if (-not $kindHolds) {
            $problems.Add(('table TimeFields row {0} field RecordKind: ''{1}'' is not the own kind of {2}''s event' -f $rowNumber, $row['RecordKind'], $row['Field']))
        }
        if (($row['Verdict'] -cin 'not held', 'by its text') -ne ($row['Releases'].Count -eq 0)) {
            $problems.Add(('table TimeFields row {0} field Releases: releases go with every verdict but ''not held'' and ''by its text''' -f $rowNumber))
        }
    }

    # What each row says must agree in itself.
    $rowNumber = 0
    foreach ($row in $Tables['RecordKindTests']) {
        $rowNumber++
        if (($row['Test'] -clike 'is-*' -or $row['Test'] -ceq 'not-exists') -ne ($row['Values'].Count -eq 0)) {
            $problems.Add(('table RecordKindTests row {0} field Values: ''{1}'' has the wrong number of values' -f $rowNumber, $row['Test']))
        }
        if ($row['Test'] -cin 'equals-field', 'not-equals-field' -and $row['Values'].Count -gt 1) {
            $problems.Add(('table RecordKindTests row {0} field Values: ''{1}'' names one field' -f $rowNumber, $row['Test']))
        }
    }
    foreach ($tableName in @('JoinRules', 'CrossReferences', 'TakenInRules')) {
        $rowNumber = 0
        foreach ($row in $Tables[$tableName]) {
            $rowNumber++
            $where = 'table {0} row {1} (''{2}'')' -f $tableName, $rowNumber, $row['Name']
            # A tie with no stated window groups nothing, bar one by an identifier.
            if ($row['WindowSeconds'] -lt 0 -and ($row['WindowSeconds'] -ne -1 -or $row['Basis'] -cne 'identifier')) {
                $problems.Add(('{0} field WindowSeconds: no window is stated' -f $where))
            }
            $noFields = ([int]($row['LeftField'] -ceq '')) + ([int]($row['RightField'] -ceq ''))
            $comparesNone = $row['Compare'] -ceq 'none'
            if ($comparesNone -ne ($row['Basis'] -ceq 'time') -or $noFields -ne $(if ($comparesNone) { 2 } else { 0 })) {
                $problems.Add(('{0}: Basis ''{1}'', Compare ''{2}'' and its two fields do not go together' -f $where, $row['Basis'], $row['Compare']))
            }
            if ($tableName -cne 'CrossReferences') {
                foreach ($pair in $row['AlsoEqual']) {
                    if ($pair -cnotmatch '\A[^=]+=[^=]+=(equal|number|account name|program path|hex, any case)\z') {
                        $problems.Add(('{0} field AlsoEqual: ''{1}'' is not two fields and how they compare' -f $where, $pair))
                    }
                }
            }
            if ($tableName -ceq 'TakenInRules') {
                if (@('equal', 'none', 'number', 'account name', 'hex, any case', 'leading GUID') -cnotcontains $row['Compare']) {
                    $problems.Add(('{0} field Compare: ''{1}'' is no way to compare' -f $where, $row['Compare']))
                }
                if ($row['Between'].Count -ne 0 -and ($row['Between'].Count -ne 2 -or $row['Basis'] -cne 'time')) {
                    $problems.Add(('{0} field Between: two kinds of record, of a rule by time, or none' -f $where))
                }
                if (($row['First'] -ceq '') -ne ($row['FirstOf'].Count -eq 0)) { $problems.Add(('{0}: First and FirstOf go together' -f $where)) }
                if (($row['ProgramField'] -ceq '') -ne ($row['WindowsPrograms'].Count -eq 0)) { $problems.Add(('{0}: WindowsPrograms and ProgramField go together' -f $where)) }
                foreach ($pair in $row['NotDiffering']) {
                    if ($pair -cnotmatch '\A[^=]+=[^=]+\z') { $problems.Add(('{0} field NotDiffering: ''{1}'' is not two fields' -f $where, $pair)) }
                }
            }
            if ($tableName -cne 'JoinRules') { continue }
            if ($row.ContainsKey('BeforeSeconds') -and ($row['Order'] -cne 'any' -or $row['BeforeSeconds'] -lt 0 -or $row['BeforeSeconds'] -gt $row['WindowSeconds'])) {
                $problems.Add(('{0} field BeforeSeconds: from 0 to WindowSeconds, with no order' -f $where))
            }
            if ($row['MeasuredAsWritten'] -and ($row['Order'] -cne 'any' -or $row['BeforeLeftField'] -cne '' -or $row['NotAcross'] -cne '')) {
                $problems.Add(('{0} field MeasuredAsWritten: goes with no order, BeforeLeftField or NotAcross' -f $where))
            }
            $sameAccount = $row['SameAccount']
            if ($sameAccount.Count -ne 0 -and $sameAccount.Count -ne 4) {
                $problems.Add(('{0} field SameAccount: a kind of record and a field expected for each side' -f $where))
            } elseif ($sameAccount.Count -eq 4) {
                foreach ($kind in @($sameAccount[0], $sameAccount[2])) {
                    if (-not $defined['record kind'].Contains($kind)) { $problems.Add(('{0} field SameAccount: no record kind ''{1}'' is defined' -f $where, $kind)) }
                }
            }
            foreach ($kind in @($row['LeftKind'], $row['RightKind'])) {
                if (-not $defined['trace'].Contains($row['Action'] + '|' + $kind)) {
                    $problems.Add(('{0}: ''{1}'' has no trace of ''{2}''' -f $where, $row['Action'], $kind))
                }
            }
        }
    }
    $writtenLater = @(foreach ($row in $Tables['WrittenAt']) { $row['Action'] })
    $rowNumber = 0
    foreach ($row in $Tables['WrittenAt']) {
        $rowNumber++
        if (-not $defined['trace'].Contains($row['Action'] + '|' + $row['RecordKind'])) {
            $problems.Add(('table WrittenAt row {0}: ''{1}'' has no trace of ''{2}''' -f $rowNumber, $row['Action'], $row['RecordKind']))
        }
        if ($writtenLater -ccontains $row['LaterAction']) {
            $problems.Add(('table WrittenAt row {0} field LaterAction: ''{1}'' is itself written later' -f $rowNumber, $row['LaterAction']))
        }
    }
    # A field that names another host is one with such a role itself, on the
    # row's kind of record or the event's own, which every such record is too.
    $hostFields = New-Object 'System.Collections.Generic.HashSet[string]'
    foreach ($row in $Tables['FieldRoles']) {
        if ($row['Party'] -ceq 'host') { $null = $hostFields.Add($row['RecordKind'] + '|' + $row['Field']) }
    }
    $partyForms = @{ host = @('name', 'address', 'port', 'address and port'); account = @('name', 'qualified name', 'domain', 'SID', 'logon ID') }
    $partySides = @{ host = @('source', 'destination'); account = @('acting', 'acted-on', 'runs-as', 'linked') }
    $rowNumber = 0
    foreach ($row in $Tables['FieldRoles']) {
        $rowNumber++
        $ownKind = ''
        $null = $ownKindOf.TryGetValue($row['RecordKind'], [ref]$ownKind)
        if ($row['OtherHostIn'] -cne '' -and -not $hostFields.Contains($row['RecordKind'] + '|' + $row['OtherHostIn']) -and
            -not $hostFields.Contains($ownKind + '|' + $row['OtherHostIn'])) {
            $problems.Add(('table FieldRoles row {0} field OtherHostIn: ''{1}'' of ''{2}'' names no host' -f $rowNumber, $row['OtherHostIn'], $row['RecordKind']))
        }
        if ($partyForms[$row['Party']] -cnotcontains $row['Form'] -or $partySides[$row['Party']] -cnotcontains $row['Side']) {
            $problems.Add(('table FieldRoles row {0}: no {1} has the form ''{2}'' and the side ''{3}''' -f $rowNumber, $row['Party'], $row['Form'], $row['Side']))
        }
    }
    $rowNumber = 0
    foreach ($row in $Tables['WindowEdges']) {
        $rowNumber++
        $named = ([int]($row['LogonIdKind'] -cne '')) + ([int]($row['LogonIdField'] -cne ''))
        if ($named -ne $(if ($row['Reaches'] -ceq 'logon session') { 2 } else { 0 })) {
            $problems.Add(('table WindowEdges row {0}: a logon ID goes with ''logon session'' and with nothing else' -f $rowNumber))
        }
    }
    foreach ($tableName in 'DescriptorPieces', 'OwnDescriptorPieces') {
        $pieceTexts = New-Object 'System.Collections.Generic.Dictionary[string, string]'
        $rowNumber = 0
        foreach ($row in $Tables[$tableName]) {
            $rowNumber++
            # A phrase of our own can be the same whatever the record holds.
            $places = ($row['Text'].Length - $row['Text'].Replace('{}', '').Length) / 2
            $allowed = 'one {}'
            if ($tableName -ceq 'OwnDescriptorPieces') { $allowed = 'one {} or none' }
            if ($places -gt 1 -or ($places -eq 0 -and $allowed -ceq 'one {}')) {
                $problems.Add(('table {0} row {1} field Text: {2} expected in ''{3}''' -f $tableName, $rowNumber, $allowed, $row['Text']))
            }
            $piece = '{0}, piece {1}' -f $row['Action'], $row['Piece']
            $said = '{0}|{1}' -f $row['InsteadOfLabel'], $row['Text']
            if (-not $pieceTexts.ContainsKey($piece)) { $pieceTexts[$piece] = $said }
            if ($pieceTexts[$piece] -cne $said) {
                $problems.Add(('table {0} row {1}: {2} has two texts' -f $tableName, $rowNumber, $piece))
            }
        }
    }

    # Stage 3: 3-evaluator/forms. What each table defines, once each: the
    # table, its field, and what its names are.
    foreach ($defines in @(
            @('Indicators', 'Indicator', 'indicator'), @('DetectionRules', 'Rule', 'detection rule'), @('RuleSets', 'Set', 'rule set'),
            @('Techniques', 'Technique', 'technique'), @('Tactics', 'Tactic', 'tactic'), @('TieStrengths', 'Strength', 'strength'),
            @('NoiseRules', 'Name', 'noise rule'), @('GapStatements', 'Items', 'gap with a statement')
        )) {
        $tableName, $field, $what = $defines
        $defined[$what] = New-Object 'System.Collections.Generic.HashSet[string]'
        foreach ($row in $Tables[$tableName]) {
            foreach ($name in $row[$field]) {
                if (-not $defined[$what].Add($name)) { $problems.Add(('table {0}: ''{1}'' is given twice' -f $tableName, $name)) }
            }
        }
    }
    foreach ($what in 'level', 'role', 'knowledge gap', 'condition of the run') { $defined[$what] = New-Object 'System.Collections.Generic.HashSet[string]' }
    foreach ($level in $Tables['CriticalityLevels']) { $null = $defined['level'].Add($level) }
    foreach ($role in $Tables['HostRoleWords']) { $null = $defined['role'].Add($role) }
    foreach ($word in $Tables['GapConditionWords']) { $null = $defined['condition of the run'].Add($word) }
    foreach ($row in $Tables['KnowledgeGaps']) { $null = $defined['knowledge gap'].Add($row['Item']) }
    $defined['kind of record'] = $defined['record kind']
    $defined['kind of record tested'] = New-Object 'System.Collections.Generic.HashSet[string]'
    foreach ($name in @($defined['kind of record']) + $Tables['FileRecordKinds']) { $null = $defined['kind of record tested'].Add($name) }
    $metBy = 'kind of record, kind of action or condition of the run'
    $defined[$metBy] = New-Object 'System.Collections.Generic.HashSet[string]'
    foreach ($name in @($defined['kind of record']) + @($defined['kind of action']) + $Tables['GapConditionWords']) { $null = $defined[$metBy].Add($name) }

    # Table, field, what the field names, and the one word that names nothing.
    # A name not defined is said once a table.
    foreach ($reference in @(
            @('IndicatorTests', 'Indicator', 'indicator', $null), @('ProgramNames', 'Indicator', 'indicator', $null),
            @('IndicatorsLeftOut', 'Indicator', 'indicator', $null), @('KnownNormalCases', 'Indicator', 'indicator', $null),
            @('Indicators', 'Rule', 'detection rule', ''), @('DetectionRules', 'Set', 'rule set', $null),
            @('TechniqueTies', 'Technique', 'technique', $null), @('GroupConditions', 'Techniques', 'technique', $null),
            @('TechniqueTies', 'Serves', 'tactic', 'none'), @('Techniques', 'Tactics', 'tactic', $null),
            @('TechniqueTies', 'Strength', 'strength', $null),
            @('Indicators', 'AlsoOn', 'kind of action', $null), @('Indicators', 'Criticality', 'level', $null), @('GroupConditions', 'Criticality', 'level', $null), @('ActionLevels', 'Criticality', 'level', $null),
            @('TechniqueTies', 'Roles', 'role', $null), @('ActionLevels', 'Roles', 'role', $null), @('TakenInRules', 'Roles', 'role', $null),
            @('HostRoleTests', 'Roles', 'role', $null), @('NoiseRules', 'Roles', 'role', $null), @('NoiseRules', 'Releases', 'release', $null),
            @('HostRoleTests', 'Releases', 'release', $null),
            @('ActionLevels', 'Action', 'kind of action', $null), @('NoiseRules', 'Actions', 'kind of action', $null),
            @('IndicatorTests', 'Kinds', 'kind of record tested', $null), @('ProgramFields', 'RecordKind', 'kind of record', $null),
            @('KnownNormalCases', 'Kinds', 'kind of record', $null),
            @('SharedFieldNames', 'RecordKind', 'kind of record', $null), @('HexadecimalFields', 'RecordKind', 'kind of record', $null),
            @('EmptyMeansNotRecorded', 'RecordKind', 'kind of record', $null), @('HeaderFields', 'RecordKind', 'kind of record', $null),
            @('NoiseRules', 'Kinds', 'kind of record', $null), @('NoiseContext', 'Rule', 'noise rule', $null), @('NoiseContext', 'RecordKind', 'kind of record', ''),
            @('GapStatements', 'Items', 'knowledge gap', $null), @('GapStatements', 'Met', $metBy, $null),
            @('GapConditionValues', 'Word', 'condition of the run', $null), @('GapConditionValues', 'RecordKind', 'kind of record', $null)
        )) {
        $tableName, $field, $what, $nothing = $reference
        $said = New-Object 'System.Collections.Generic.HashSet[string]'
        foreach ($row in $Tables[$tableName]) {
            foreach ($name in $row[$field]) {
                if ($defined[$what].Contains($name) -or $name -ceq $nothing) { continue }
                if ($said.Add($name)) { $problems.Add(('table {0}: no {1} ''{2}''' -f $tableName, $what, $name)) }
            }
        }
    }
    # The kinds of record each indicator is tested on: no tie could hold on
    # another.
    $testedOn = New-Object 'System.Collections.Generic.HashSet[string]'
    foreach ($row in $Tables['IndicatorTests']) { foreach ($kind in $row['Kinds']) { $null = $testedOn.Add($row['Indicator'] + "`n" + $kind) } }
    foreach ($row in $Tables['TechniqueTies']) {
        $what = 'kind of record'
        if ($row['Of'] -ceq 'action') { $what = 'kind of action' }
        if ($row['Of'] -ceq 'indicator') {
            $what = 'indicator'
            if ($row['Roles'].Count -gt 0) { $problems.Add(('table TechniqueTies: a role for the indicator ''{0}''' -f $row['Subject'])) }
            if (($row['Clauses'].Count -gt 0) -ne ($row['Kinds'].Count -gt 0)) {
                $problems.Add(('table TechniqueTies: Clauses without Kinds, or Kinds without Clauses, for the indicator ''{0}''' -f $row['Subject']))
            } else {
                foreach ($kind in $row['Kinds']) {
                    if (-not $testedOn.Contains($row['Subject'] + "`n" + $kind)) { $problems.Add(('table TechniqueTies: the indicator ''{0}'' is not tested on ''{1}''' -f $row['Subject'], $kind)) }
                }
            }
        }
        if (-not $defined[$what].Contains($row['Subject'])) { $problems.Add(('table TechniqueTies: no {0} ''{1}''' -f $what, $row['Subject'])) }
    }
    # An action has one level a role; a row with no role is of every one.
    $rated = New-Object 'System.Collections.Generic.HashSet[string]'
    foreach ($row in $Tables['ActionLevels']) {
        $roles = $row['Roles']
        if ($roles.Count -eq 0) { $roles = $Tables['HostRoleWords'] }
        foreach ($role in $roles) {
            if (-not $rated.Add($row['Action'] + "`n" + $role)) {
                $problems.Add(('table ActionLevels: two levels for ''{0}'' on a {1}' -f $row['Action'], $role))
                break
            }
        }
    }
    foreach ($row in $Tables['NoiseRules']) {
        if ($row['Grade'] -cin @('inferred', 'opinion') -and $row['Caveat'] -ceq '') { $problems.Add(('table NoiseRules: no caveat for ''{0}''' -f $row['Name'])) }
    }
    foreach ($row in $Tables['NoiseContext']) {
        # Which of Field, RecordKind and RecordField each word of Needs reads.
        $given = @($row['Field'], $row['RecordKind'], $row['RecordField'] | ForEach-Object { [int]($_ -cne '') }) -join ''
        $read = @{ 'a record beside' = @('010', '111'); 'the usual value' = @('110'); 'a dropped logon' = @('100'); 'the service''s own file' = @('100')
            'its first start after a start of Windows' = @('100'); 'its usual run' = @('100')
            'its place in the Windows folder' = @('100', '110'); 'a task of a clean install' = @('110'); 'a dropped start of its engine' = @('111') }
        if ($read[$row['Needs']] -cnotcontains $given) {
            $problems.Add(('table NoiseContext: ''{0}'' of ''{1}'': a Field, a RecordKind or a RecordField missing, or given where it says nothing' -f $row['Needs'], $row['Rule']))
        }
    }

    # That a table is whole: each line came with the piece that landed it.
    # Stage 3: 3-indicators-table. Every one of $Indicators has a row in
    # $IndicatorTests or $ProgramNames, or in $IndicatorsLeftOut.
    $testedIndicators = New-Object 'System.Collections.Generic.HashSet[string]'
    foreach ($tableName in 'IndicatorTests', 'ProgramNames', 'IndicatorsLeftOut') {
        foreach ($row in $Tables[$tableName]) { $null = $testedIndicators.Add($row['Indicator']) }
    }
    foreach ($row in $Tables['Indicators']) {
        if (-not $testedIndicators.Contains($row['Indicator'])) { $problems.Add(('table IndicatorTests: no test for ''{0}''' -f $row['Indicator'])) }
    }
    # Stage 3: 3-noise-table. Every one of $ActionKinds has a row in
    # $ActionLevels.
    $levelledActions = New-Object 'System.Collections.Generic.HashSet[string]'
    foreach ($row in $Tables['ActionLevels']) { $null = $levelledActions.Add($row['Action']) }
    foreach ($row in $Tables['ActionKinds']) {
        if (-not $levelledActions.Contains($row['Name'])) { $problems.Add(('table ActionLevels: no level for ''{0}''' -f $row['Name'])) }
    }
    # Stage 3: 5-overview/gaps. Every item of $KnowledgeGaps is in a row of
    # $GapStatements.
    foreach ($row in $Tables['KnowledgeGaps']) {
        if (-not $defined['gap with a statement'].Contains($row['Item'])) {
            $problems.Add(('table GapStatements: no statement for the knowledge gap ''{0}''' -f $row['Item']))
        }
    }
    # What is done with what the tools wrote, against the filters that let it
    # through.
    foreach ($gap in (Get-RecordUseGap -Uses $Tables['RecordUses'] -CsvForms $Tables['ToolCsvForms'] -BatchEntries $Tables['HiveBatchEntries'])) { $problems.Add($gap) }
    return ,$problems
}

function Get-RecordUseGap {
    # What -Uses ($RecordUses) names and noctuary's own filters leave out: a
    # table no row of -CsvForms ($ToolCsvForms) reads, or a fact no entry of
    # -BatchEntries (the batch file's) asks RECmd for; and a column that a
    # form of its table does not keep. One text a gap, in the order of -Uses.
    # Names compare with their case. Pure.
    param([object[]]$Uses, [object[]]$CsvForms, [object[]]$BatchEntries)
    foreach ($use in $Uses) {
        $what = '{0} {1}' -f $use['Tool'], $use['Table']
        if ($use['Tool'] -ceq 'RECmd') {
            $filters = @($BatchEntries | Where-Object { $_['Fact'] -ceq $use['Table'] })
            $columns = @()   # RECmd's JSON is read whole
        } else {
            $filters = @($CsvForms | Where-Object { $_['Tool'] -ceq $use['Tool'] -and $_['Table'] -ceq $use['Table'] })
            $columns = $use['Columns']
        }
        if ($filters.Count -eq 0) {
            '{0}: used for {1}, and no filter lets it through' -f $what, $use['UsedFor']
            continue
        }
        foreach ($column in $columns) {
            if (@($filters | Where-Object { $_['Keep'] -cnotcontains $column }).Count -gt 0) {
                '{0}: column {1} used for {2}, and not kept' -f $what, $column, $use['UsedFor']
            }
        }
    }
}

function Assert-TableReference {
    # Throws, naming every problem, unless the tables of stages 2 and 3 hold
    # together (Test-TableReference). Called once their shapes have been
    # checked, the rules file's by the project's tests (Assert-TableShape).
    $problems = Test-TableReference -Tables @{
        EventsToRead = $EventsToRead; ReadableReleases = $ReadableReleases; ReleaseBuilds = $ReleaseBuilds
        RecordKinds = $RecordKinds; OtherRecordKinds = $OtherRecordKinds; RecordKindTests = $RecordKindTests; EventLogs = $EventLogs; TimeFields = $TimeFields
        IdentifierValues = $IdentifierValues; ActionTraces = $ActionTraces; JoinRules = $JoinRules; WrittenAt = $WrittenAt
        EitherActionRecords = $EitherActionRecords; RecordParts = $RecordParts
        ActionKinds = $ActionKinds; BroaderActions = $BroaderActions; ActionsOfSeveralRecords = $ActionsOfSeveralRecords; CrossReferences = $CrossReferences; TakenInRules = $TakenInRules
        FieldRoles = $FieldRoles; SpecialValues = $SpecialValues; AttributionFields = $AttributionFields; NotDeterminedActions = $NotDeterminedActions; NotDeterminedPrograms = $NotDeterminedPrograms
        CarriedOutActions = $CarriedOutActions
        WindowEdges = $WindowEdges; GroupConditions = $GroupConditions
        DescriptorPieces = $DescriptorPieces; DetailFields = $DetailFields; OwnDetailFields = $OwnDetailFields
        OwnDescriptorPieces = $OwnDescriptorPieces; OwnDetailOrder = $OwnDetailOrder; DataParts = $DataParts; ClockFields = $ClockFields
        ValueMeanings = $ValueMeanings; MessageReferences = $MessageReferences; MessageTexts = $MessageTexts
        AttemptRuns = $AttemptRuns; AttemptLabels = $AttemptLabels; FoldedKinds = $FoldedKinds; OpenValueLabels = $OpenValueLabels
        # Stage 3: 3-evaluator/forms
        CriticalityLevels = $CriticalityLevels; HostRoleWords = $HostRoleWords; FileRecordKinds = $FileRecordKinds; KnowledgeGaps = $KnowledgeGaps
        Indicators = $Indicators; IndicatorTests = $IndicatorTests; ProgramNames = $ProgramNames; IndicatorsLeftOut = $IndicatorsLeftOut
        DetectionRules = $DetectionRules; RuleSets = $RuleSets
        ProgramFields = $ProgramFields; SharedFieldNames = $SharedFieldNames; HexadecimalFields = $HexadecimalFields
        KnownNormalCases = $KnownNormalCases; EmptyMeansNotRecorded = $EmptyMeansNotRecorded; HeaderFields = $HeaderFields
        TechniqueTies = $TechniqueTies; Techniques = $Techniques; Tactics = $Tactics; TieStrengths = $TieStrengths
        ActionLevels = $ActionLevels; HostRoleTests = $HostRoleTests; NoiseRules = $NoiseRules; NoiseContext = $NoiseContext; GapStatements = $GapStatements
        GapConditionWords = $GapConditionWords; GapConditionValues = $GapConditionValues
        # Change t-csv
        RecordUses = $RecordUses; ToolCsvForms = $ToolCsvForms; HiveBatchEntries = $HiveBatchFile['Entries']
    }
    if ($problems.Count -gt 0) {
        throw ("the tables do not hold together:`n" + ($problems.ToArray() -join "`n"))
    }
}
