// SPDX-License-Identifier: 0BSD
// Copyright (C) 2026 by outis
//
// Drops the rows a noise rule covers (ADR 0005): their DroppedBy, and a caveat
// where the rule's knowledge is not settled.
namespace Noctuary.Helpers {
    using System;
    using System.Collections;
    using System.Collections.Generic;
    using System.Threading;

    public sealed class NoiseDropper {
        // A record of a row, read as one of its kinds.
        private sealed class TestedRecord {
            public KeptRecord Record;
            public string Kind;
            public string Action; // the one it shows on the row
            public int[] Results; // by the rule's place: 1 its clauses are met, 0 not, -1 a value they test is not recorded
        }

        // Why a row stays whose records meet a rule's clauses, or leave them undecided.
        private enum KeptBy {
            Nothing,
            Action,  // the row also shows a kind of action the rule does not name
            Value,   // a value the rule tests is not recorded
            Context, // what the rule asks beyond the record's own values is not met
            Match    // the row has an indicator match, of whatever level
        }

        // The rule that drops a row, KeptBy then Nothing; else the first that would
        // have, and why it does not; Rule null where there is neither.
        private sealed class Verdict { public NoiseRule Rule; public KeptBy KeptBy; }

        private const int RowsBetweenChecks = 1000; // for a stop, and for the count

        private readonly NoiseRule[] rules;
        private readonly Dictionary<string, int> placeOfRule = new Dictionary<string, int>(); // in rules
        private readonly ClauseStore store;
        private readonly ClauseStore previousStore;
        private readonly NarrowerKinds narrowerKinds;
        private readonly ClauseEvaluator evaluator;

        // rules: those that hold on the host's release, each a NoiseRule, in the
        // table's order. store: of Get-NoiseWay's; previousStore: that for the
        // records of Windows.old, null with no file of one.
        public NoiseDropper(IList rules, ClauseStore store, ClauseStore previousStore, NarrowerKinds narrowerKinds, ClauseEvaluator evaluator) {
            this.rules = Array.ConvertAll<object, NoiseRule>(PowerShellValue.ReadList(rules), delegate(object rule) { return (NoiseRule)rule; });
            for (int i = 0; i < this.rules.Length; i++) { placeOfRule.Add(this.rules[i].Name, i); }
            this.store = store;
            this.previousStore = previousStore ?? store;
            this.narrowerKinds = narrowerKinds;
            this.evaluator = evaluator;
        }

        // sessions: $Run.LogonSessions. rowsOutside: $Run.RowsOutside. counts: the
        // rows done and their number. The rules on a dropped logon or start come
        // last, over the rows that are left, once those are dropped; that pass is
        // not counted.
        public void DropAll(IList rows, IList sessions, IList rowsOutside, long[] counts, CancellationToken stop) {
            counts[1] = rows.Count;
            NoiseRule[] first = Array.FindAll(rules, delegate(NoiseRule rule) { return !IsOnDropped(rule); });
            NoiseRule[] onDropped = Array.FindAll(rules, IsOnDropped);
            for (int i = 0; i < rows.Count; i++) {
                DropRow(IndicatorTester.ReadRow(rows[i]), first);
                if ((i + 1) % RowsBetweenChecks == 0) {
                    Interlocked.Add(ref counts[0], RowsBetweenChecks);
                    stop.ThrowIfCancellationRequested();
                }
            }
            Interlocked.Add(ref counts[0], rows.Count % RowsBetweenChecks);
            if (onDropped.Length == 0) { return; }

            // A row that the date window took out is in no output and no count; what
            // goes with it is.
            object[] logonSessions = PowerShellValue.ReadList(sessions);
            foreach (LogonSession session in StopChecks.Each(logonSessions, stop)) {
                if (session.LogonRow != null && session.LogonRow.Placement == "Outside") { MarkOutside(session.LogonRow, first); }
            }
            object[] outside = PowerShellValue.ReadList(rowsOutside);
            foreach (object row in outside) { MarkOutside(IndicatorTester.ReadRow(row), first); }
            foreach (NoiseRule rule in onDropped) {
                foreach (NoiseNeed need in rule.Needs) {
                    DroppedEngineStart ofStart = need as DroppedEngineStart;
                    if (ofStart == null) { ((DroppedLogon)need).Read(logonSessions); continue; }
                    ofStart.Read(rows);
                    ofStart.Read(outside);
                }
            }
            foreach (object row in StopChecks.Each((IEnumerable<object>)rows, stop)) { DropRow(IndicatorTester.ReadRow(row), onDropped); }
        }

        private static bool IsOnDropped(NoiseRule rule) { return rule.Needs.Length > 0 && (rule.Needs[0] is DroppedLogon || rule.Needs[0] is DroppedEngineStart); }

        private void MarkOutside(Row row, NoiseRule[] first) {
            Verdict verdict = VerdictOn(row, first);
            if (verdict.Rule != null && verdict.KeptBy == KeptBy.Nothing) { row.DroppedBy = verdict.Rule.Name; }
        }

        // A logon that got in after refused ones is never noise, whatever
        // its form.
        private void DropRow(Row row, NoiseRule[] rulesToTry) {
            if (row.RefusedBefore != null || row.DroppedBy != "") { return; }
            Verdict verdict = VerdictOn(row, rulesToTry);
            NoiseRule rule = verdict.Rule;
            if (rule == null) { return; }
            switch (verdict.KeptBy) {
                case KeptBy.Action: rule.KeptForAction++; return;
                case KeptBy.Value: rule.KeptForValue++; return;
                case KeptBy.Context: rule.KeptForContext++; return;
                case KeptBy.Match: rule.KeptByMatch++; return;
            }
            row.DroppedBy = rule.Name;
            rule.Rows++;
            string caveat = CaveatOn(row, rule);
            if (caveat == "") { return; }
            RowCaveats.Add(row, caveat);
            rule.Caveats[caveat] = rule.Caveats.Contains(caveat) ? (int)rule.Caveats[caveat] + 1 : 1;
        }

        private Verdict VerdictOn(Row row, NoiseRule[] rulesToTry) {
            Verdict verdict = new Verdict();
            List<TestedRecord> tested = ReadTested(row);
            foreach (NoiseRule rule in rulesToTry) {
                // A row that shows none of the rule's actions is of another form,
                // whatever its records meet: the rule keeps nothing there.
                if (!Array.Exists(row.Actions, rule.Actions.Contains)) { continue; }
                List<TestedRecord> ofRule = tested.FindAll(delegate(TestedRecord one) { return rule.Kinds.Contains(one.Kind); });
                int place = placeOfRule[rule.Name];
                if (ofRule.Count == 0 || ofRule.Exists(delegate(TestedRecord one) { return one.Results[place] == 0; })) { continue; }
                bool isUndecided = ofRule.Exists(delegate(TestedRecord one) { return one.Results[place] == -1; });
                if ((isUndecided && rule.NoFolder) || !rule.HoldsForRole) { continue; }
                KeptBy keptBy = WhyKept(row, rule, ofRule, isUndecided);
                if (keptBy == KeptBy.Nothing) { return new Verdict { Rule = rule }; }
                if (verdict.Rule == null) { verdict = new Verdict { Rule = rule, KeptBy = keptBy }; }
            }
            return verdict;
        }

        private KeptBy WhyKept(Row row, NoiseRule rule, List<TestedRecord> ofRule, bool isUndecided) {
            // A record that by itself shows another kind of action speaks against the
            // rule's, unless it only leaves out what would tell.
            if (ofRule.Exists(delegate(TestedRecord one) { return !rule.Actions.Contains(one.Action) && !narrowerKinds.MayShow(one.Record, rule.Actions); }) ||
                !Array.TrueForAll(row.Actions, rule.Actions.Contains)) { return KeptBy.Action; }
            if (isUndecided) { return KeptBy.Value; }
            bool isRecorded = true;
            foreach (TestedRecord one in ofRule) {
                NoiseAnswer answer = rule.AnswerFor(one.Record, row);
                if (answer == NoiseAnswer.NotMet) { return KeptBy.Context; }
                if (answer == NoiseAnswer.NotRecorded) { isRecorded = false; }
            }
            if (!isRecorded) { return KeptBy.Value; }
            return row.Matches.Length > 0 ? KeptBy.Match : KeptBy.Nothing;
        }

        // A further part of an event written in parts is not tested.
        private List<TestedRecord> ReadTested(Row row) {
            List<TestedRecord> tested = new List<TestedRecord>();
            for (int i = 0; i < row.Records.Length; i++) {
                KeptRecord record = RowTimes.ReadRecord(row.Records[i]);
                if (record.PartOf != -1) { continue; }
                ClauseStore ofRecord = record.Installation == "previous" ? previousStore : store;
                foreach (string kind in record.Kinds) {
                    tested.Add(new TestedRecord {
                        Record = record, Kind = kind, Action = RowTimes.ReadTrace(row.Traces[i], "Action"), Results = ResultsOf(ofRecord.Find(kind, record.Fields))
                    });
                }
            }
            return tested;
        }

        // The store has the rules that hold on another release alone too.
        private int[] ResultsOf(Hashtable found) {
            int[] results = new int[rules.Length];
            int place;
            foreach (object owner in (object[])found["Matched"]) { if (placeOfRule.TryGetValue((string)owner, out place)) { results[place] = 1; } }
            foreach (Hashtable entry in (object[])found["Undecided"]) { if (placeOfRule.TryGetValue((string)entry["Owner"], out place)) { results[place] = -1; } }
            return results;
        }

        // What a dropped row says of the knowledge its rule rests on: the rule's own
        // caveat, that of the kind of SID the row was told to be one of Windows' own
        // accounts by, and that of what the rule asks beyond the record's values; ""
        // where all of it is settled.
        private string CaveatOn(Row row, NoiseRule rule) {
            List<string> caveats = new List<string>();
            string ofRule = RowTimes.ReadRecord(row.Records[0]).Installation == "previous" ? rule.PreviousCaveat : rule.Caveat;
            if (ofRule != "") { caveats.Add(ofRule); }
            foreach (string field in rule.OwnSidFields) {
                foreach (object item in row.Records) {
                    KeptRecord record = RowTimes.ReadRecord(item);
                    object sid;
                    if (record.PartOf != -1 || !record.Fields.TryGetValue(field, out sid)) { continue; }
                    IDictionary own = evaluator.OwnSidOf(PowerShellValue.ReadText(sid));
                    string ofSid = own == null ? "" : PowerShellValue.ReadText(own["Caveat"]);
                    if (ofSid != "" && !caveats.Contains(ofSid)) { caveats.Add(ofSid); }
                }
            }
            foreach (NoiseNeed need in rule.Needs) {
                string ofNeed = need.CaveatOn(row);
                if (ofNeed != "" && !caveats.Contains(ofNeed)) { caveats.Add(ofNeed); }
            }
            return caveats.Count == 0 ? "" : "noise rule: " + string.Join("; ", caveats);
        }
    }
}
