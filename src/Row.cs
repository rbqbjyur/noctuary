// SPDX-License-Identifier: 0BSD
// Copyright (C) 2026 by outis
//
// One row of the timeline (New-Row).
namespace Noctuary.Helpers {
    using System;
    using System.Collections;

    public sealed class Row : FieldsByName<Row> {
        // By 2-joins/rows:
        public string[] Actions;       // its kinds of action, none with a narrower one here, by Place; the first names the row; never empty
        public object[] Records;       // its event records, each a KeptRecord, foundational first, the seed first of them;
                                       // never empty
        public object[] Traces;        // for each of Records its row of $ActionTraces, the first of Actions' that has one
        public string[] JoinRules = Empty.Texts; // the names of the rules that tied it, each once
        public DateTime? Time;         // the row's time, or null; of kind Utc where TimeKnownUtc, else Unspecified
        public bool TimeKnownUtc;
        public string TimeLabel = "";  // "EvtxECmd TimeCreated", "EvtxECmd Payload StartTime"; never "" once written
        public string TimeNote = "";   // why Time is null, else ""
        public object[] OtherTimes = Empty.Objects; // of @{ Time; KnownUtc; Label }: the records' other times, for Details
        public long OrderTicks = -1;   // Time's place on the host's clock; of an action written later that action's; -1 for none
        public string Placement = "";  // "" until the step 'applying the date window', and after it with no date window or no Time;
                                       // else Inside, KeptOnMargin or, on a row it takes out, Outside
        // By 2-cross-references:
        public object[] CrossReferences = Empty.Objects; // of @{ Record; RecordKind; Via; Brings }: the records of other actions it
                                       // takes values from; Via string, Brings string[]; of one that brings its time, a process's
                                       // exit or start among them, Label string and Time (Get-RecordTime's form) too;
                                       // and with TakenIn = true the records of rows that folded into it (Invoke-TakenInRow), Attempt
                                       // int too on a run of refused logons: the place of the attempt that took it in;
                                       // and with AsOwnRow, a Row, a use that a task's run took: the row it would have been
        public bool TaskChangeNotTold; // a change of the row's task may have come before it, which was the last not told; read
                                       // of a task's run, and of a start that one made, alone
        public string PutDownBy = "";  // of a program's start that a task or the service manager made, or a start of theirs, the Via of
                                       // the cross-references that alone say whose it is (Find-StartOrigin); "" for any other row
        public Hashtable NamedBy;      // of a program's start put down to the account that one record names, @{ Record; Field }, the
                                       // row's own or a cited one (Find-StartOrigin), and of a task's update, or a run or start
                                       // after it, that its 140 most likely names who made, with Likely, why, as of a user's
                                       // autostart entry that is most likely alone; else null
        // By 2-host:
        public string ExaminedSide = ""; // "source" or "destination"; "" where the action does not cross hosts
        public string OtherSide = "";  // the other host as Host gives it, "?" where not named, "" where ExaminedSide is ""
        // By 2-logon-sessions/accounts, then, where it left AttributionBasis "", by 2-active-windows/attribution:
        public string[] Accounts = Empty.Texts; // the accounts the action is put down to
        public string AttributionBasis = ""; // "definitive", "most likely", "active window" or "not determined"; never "" when written
        public string AttributionNote = "";  // the reason of "most likely" or "not determined", without its brackets, else ""
        public string[] ActiveWindows = Empty.Texts; // the active windows' names, W1 on
        // By 3-indicators/match and 2-correlator, then put in order by 3-indicators/case-and-order:
        public object[] Matches = Empty.Objects; // each a RowMatch, the strongest first
        // By 3-indicators/match:
        public string[] NormalCases = Empty.Texts; // the rows of $KnownNormalCases that its signs hold, "<indicator>\n<form>"
        public object[] Untested = Empty.Objects; // of @{ RecordKind; Field; Count; Set }: the fields for which, most often left out,
                                       // indicators were not tested, how many, and their set in $Run.UntestedSets, "U1" on
        // By 3-techniques:
        public string[] Techniques = Empty.Texts; // the cell's parts, "T1021.001 Remote Services: Remote Desktop Protocol"
        public string[] Tactics = Empty.Texts;    // the cell's parts, "TA0008 Lateral Movement"
        // By 3-criticality:
        public string Criticality = "6 not stated"; // one of $CriticalityLevels
        // By 3-noise:
        public string DroppedBy = "";  // the noise rule that sends it to the noise file, else ""
        // By every step, through Add-RowCaveat alone:
        public string[] Caveats = Empty.Texts;
        // By 2-refused-logons, on two kinds of row, never both on one:
        public Hashtable Attempts;     // of one of several attempts (AttemptRunRow.cs), else null
        public Hashtable RefusedBefore; // of a logon that got in after refused ones (RefusedBeforeRows.cs), else null
        // By 2-taken-in (Add-EngineErrorPair):
        public Hashtable EngineErrors; // of a PowerShell engine with errors, @{ RecordKind; Count; Blocked; First; Last; FirstRecord }: how many,
                                       // of them the scripts an antivirus blocked, two times @{ Time; KnownUtc }, and the first one's record,
                                       // null where the row is the first error's own; else null
        // By the step 'folding the repeated actions':
        public Hashtable Repeats;      // of one of several actions alike in everything but the time (RepeatRow.cs), else null
        // By the step 'folding the files recorded in Amcache' (New-RecordedFileRow):
        public object FilesTogether;   // of the one row of several files a KeptRecord that tells of them all, else null
        // By the step 'pairing the first and last rows' (Invoke-RowPair):
        public string Part = "";       // of an action with two ends "first" or "last", or "only" where its end is not recorded, "end" where that alone is; else ""
        public Row OtherRow;           // of a first row the last one and the other way round, else null; $Run.Rows holds the first alone
        public long LastedTicks = -1;  // on both, from the one to the other by the host's clock; -1 for not told
        public bool OutsideWindow;     // of one of the two that the date window leaves out
    }
}
