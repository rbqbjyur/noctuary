// SPDX-License-Identifier: 0BSD
// Copyright (C) 2026 by outis
//
// A rule by which two records are paired, read once from its row: of
// $JoinRules, of $CrossReferences, or of $TakenInRules with what those have and
// it leaves out. The knowledge file explains the fields.
namespace Noctuary.Helpers {
    using System;
    using System.Collections;

    public sealed class PairingRule {
        // One further field on each side that a row of $TakenInRules asks about.
        internal sealed class FieldPair { public string Left; public string Right; public string Compare; }

        internal string Name = "";
        internal string Action = "";
        internal string LeftKind = "";
        internal string LeftField = "";
        internal string LeftTime = "";
        internal string RightKind = "";
        internal string RightField = "";
        internal string RightTime = "";
        internal string Identifier = "";
        internal string Compare = "";
        internal string Order = "";
        internal string BeforeLeftField = "";
        internal string NotAcross = "";
        internal string First = "";
        internal bool TakesNearest;   // Choice: of the records it holds for the nearest alone, else every one
        internal bool TakesLast;      // Choice: each right record goes with the last left one before it in its log, of its shared value where the rule has one, by record number, or with none
        internal long WindowTicks;    // below 0: no limit
        internal long BeforeTicks = -1; // BeforeSeconds: how far the left may be before the right, the closer limit of that side alone; below 0: none, WindowTicks holds on both sides
        internal bool SameBoot;
        internal bool LeftLogReachesBack;
        internal bool MeasuredAsWritten; // RecordPairing.DistanceAsWritten
        internal bool IsByIdentifier; // Basis: an identifier, not time or shared values
        internal bool BothWays;
        internal bool SoleCandidate;
        internal bool IsCandidate;    // Candidate
        internal string[] ShownOn = Empty.Texts;
        internal string[] SameAccount = Empty.Texts;
        internal FieldPair[] AlsoEqual = new FieldPair[0];
        internal FieldPair[] NotDiffering = new FieldPair[0];

        public static PairingRule Read(IDictionary row) {
            return new PairingRule {
                Name = ReadText(row, "Name"),
                Action = ReadText(row, "Action"),
                LeftKind = ReadText(row, "LeftKind"),
                LeftField = ReadText(row, "LeftField"),
                LeftTime = ReadText(row, "LeftTime"),
                RightKind = ReadText(row, "RightKind"),
                RightField = ReadText(row, "RightField"),
                RightTime = ReadText(row, "RightTime"),
                Identifier = ReadText(row, "Identifier"),
                Compare = ReadText(row, "Compare"),
                Order = ReadText(row, "Order"),
                BeforeLeftField = ReadText(row, "BeforeLeftField"),
                NotAcross = ReadText(row, "NotAcross"),
                First = ReadText(row, "First"),
                TakesNearest = ReadText(row, "Choice") == "nearest",
                TakesLast = ReadText(row, "Choice") == "last by record number",
                WindowTicks = PowerShellValue.ReadNumber(row["WindowSeconds"]) * TimeSpan.TicksPerSecond,
                BeforeTicks = row["BeforeSeconds"] == null ? -1 : (long)(PowerShellValue.ReadDecimal(row["BeforeSeconds"]) * TimeSpan.TicksPerSecond),
                SameBoot = PowerShellValue.ReadFlag(row["SameBoot"]),
                LeftLogReachesBack = PowerShellValue.ReadFlag(row["LeftLogReachesBack"]),
                MeasuredAsWritten = PowerShellValue.ReadFlag(row["MeasuredAsWritten"]),
                IsByIdentifier = ReadText(row, "Basis") == "identifier",
                BothWays = PowerShellValue.ReadFlag(row["BothWays"]),
                SoleCandidate = PowerShellValue.ReadFlag(row["SoleCandidate"]),
                IsCandidate = PowerShellValue.ReadFlag(row["Candidate"]),
                ShownOn = PowerShellValue.ReadTexts(row["ShownOn"]),
                SameAccount = PowerShellValue.ReadTexts(row["SameAccount"]),
                AlsoEqual = ReadFieldPairs(row["AlsoEqual"]),
                NotDiffering = ReadFieldPairs(row["NotDiffering"])
            };
        }

        private static string ReadText(IDictionary row, string name) { return PowerShellValue.ReadText(row[name]); }

        // Each "<left field>=<right field>", with "=<compare>" after it where the
        // two are to be equal.
        private static FieldPair[] ReadFieldPairs(object given) {
            return Array.ConvertAll(PowerShellValue.ReadTexts(given), delegate(string pair) {
                string[] parts = pair.Split(new char[] { '=' }, 3);
                return new FieldPair { Left = parts[0], Right = parts[1], Compare = parts.Length > 2 ? parts[2] : "" };
            });
        }

        // Whether the rule ties all records with one value in one field, at any
        // distance and in any order.
        public bool TiesAllOfOneValue { get { return LeftField == RightField && !TakesNearest && Order == "any" && WindowTicks < 0; } }

        // Whether that value is one act's alone: by an identifier that can be used
        // again, such as a logon ID, two records may still be of two acts.
        public bool IsByValueOfOneAct { get { return TiesAllOfOneValue && IsByIdentifier && Identifier == ""; } }

        // Whether both its times are one field of a record that is no event's,
        // read off one clock, so that the distance is taken as written, whatever
        // their zone and also where the clock was set back over them (ADR 0012,
        // "Order and distance"). Not TimeCreated: record numbers and boots say more
        // of an event's; but so too where the rule goes by the record numbers of
        // one log, which tell the order themselves (First, Choice).
        public bool IsOfOneField { get { return First == "by record number" || TakesLast || (LeftTime == RightTime && LeftTime != "TimeCreated"); } }

        // Whether what it compares ends with a boot, as a process ID and a logon ID
        // do, which is all that a rule compares as a number.
        internal bool EndsWithBoot {
            get {
                return Compare == "number" || LeftField.EndsWith("ProcessId", StringComparison.OrdinalIgnoreCase) ||
                    RightField.EndsWith("ProcessId", StringComparison.OrdinalIgnoreCase);
            }
        }
    }
}
