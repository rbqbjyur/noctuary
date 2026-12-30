// SPDX-License-Identifier: 0BSD
// Copyright (C) 2026 by outis
//
// One noise rule ($NoiseRules) ready for many rows, and what it did to them. Its
// clauses are the store's (Get-NoiseWay).
namespace Noctuary.Helpers {
    using System;
    using System.Collections;
    using System.Collections.Generic;
    using System.Collections.Specialized;

    public sealed class NoiseRule {
        public readonly string Name;
        internal readonly HashSet<string> Kinds;
        internal readonly HashSet<string> Actions;
        internal readonly bool HoldsForRole;
        internal readonly bool NoFolder;         // where it is undecided, it is not met
        internal readonly string Caveat;         // "" for none
        internal readonly string PreviousCaveat; // on a row of Windows.old
        internal readonly string[] OwnSidFields; // the fields it asks for an account of Windows' own in
        internal readonly NoiseNeed[] Needs;     // what it asks beyond the record's values, any of it enough; empty for nothing

        // By NoiseDropper, each a number of rows: those dropped, and of them those
        // that each caveat was put on; those that would have been but for a match,
        // a value, an action or a context (NoiseDropper's KeptBy).
        public int Rows;
        public readonly OrderedDictionary Caveats = new OrderedDictionary(StringComparer.Ordinal);
        public int KeptByMatch;
        public int KeptForValue;
        public int KeptForAction;
        public int KeptForContext;

        // rule, previousRule: one rule of NoiseNeeds' rules and previousRules;
        // previousRule null with no file of Windows.old. holdsForRole: whether it
        // holds on the host's role (Test-RoleApplies). needs: NoiseNeeds'.
        public NoiseRule(IDictionary rule, IDictionary previousRule, bool holdsForRole, Dictionary<string, List<NoiseNeed>> needs) {
            Name = PowerShellValue.ReadText(rule["Name"]);
            Kinds = new HashSet<string>(PowerShellValue.ReadTexts(rule["Kinds"]));
            Actions = new HashSet<string>(PowerShellValue.ReadTexts(rule["Actions"]));
            HoldsForRole = holdsForRole;
            NoFolder = PowerShellValue.ReadFlag(rule["NoFolder"]);
            Caveat = PowerShellValue.ReadText(rule["Caveat"]);
            PreviousCaveat = previousRule == null ? Caveat : PowerShellValue.ReadText(previousRule["Caveat"]);
            List<string> ownSidFields = new List<string>();
            foreach (object clause in PowerShellValue.ReadList(rule["Clauses"])) {
                foreach (object item in PowerShellValue.ReadList(clause)) {
                    IDictionary test = (IDictionary)item;
                    if (PowerShellValue.ReadText(test["Test"]) == "windows-own-sid") { ownSidFields.Add(PowerShellValue.ReadText(test["Field"])); }
                }
            }
            OwnSidFields = ownSidFields.ToArray();
            Needs = needs.ContainsKey(Name) ? needs[Name].ToArray() : new NoiseNeed[0];
        }

        // Whether a record of the rule's has what it asks; NotRecorded where only a
        // value the record left out could tell. row: the record's.
        internal NoiseAnswer AnswerFor(KeptRecord record, Row row) {
            NoiseAnswer[] answers = Array.ConvertAll<NoiseNeed, NoiseAnswer>(Needs, delegate(NoiseNeed need) { return need.AnswerFor(record, row); });
            if (answers.Length == 0 || Array.IndexOf(answers, NoiseAnswer.Met) >= 0) { return NoiseAnswer.Met; }
            return Array.IndexOf(answers, NoiseAnswer.NotRecorded) >= 0 ? NoiseAnswer.NotRecorded : NoiseAnswer.NotMet;
        }
    }
}
