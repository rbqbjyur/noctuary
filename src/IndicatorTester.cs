// SPDX-License-Identifier: 0BSD
// Copyright (C) 2026 by outis
//
// The step 'testing the indicators' over the rows (Invoke-IndicatorTest): what
// each row gets of the result of its records (RowIndicators.cs), and the sets of
// indicators not tested. The signs of a path or a command line alone and the
// known normal cases are asked in PowerShell, of the few rows given back for it.
namespace Noctuary.Helpers {
    using System;
    using System.Collections;
    using System.Collections.Generic;
    using System.Threading;

    // A test that says a field names another host than the one that wrote the
    // record (Get-OtherHostTest).
    internal sealed class OtherHostTest {
        internal string Indicator;
        internal string[] Kinds;
        internal string Field;
    }

    // A row to be asked in PowerShell for more than its result says.
    public sealed class RowToAsk {
        public Row Row;
        public IndicatorResult Result;
        public bool AsksPath; // it has a record that is no event
        public bool AsksLine; // it has a 400
    }

    public sealed class IndicatorTester {
        private const int RowsBetweenChecks = 1000; // for a stop, and for the count

        private readonly RowIndicators rowIndicators;
        private readonly IndicatorCaveats caveats;
        private readonly Dictionary<string, List<OtherHostTest>> otherHostTests = new Dictionary<string, List<OtherHostTest>>(); // by the indicator's key
        private readonly HostValues hostValues;
        private readonly HashSet<string> withKnownCase;
        private readonly Dictionary<string, RowMatch> matchOf = new Dictionary<string, RowMatch>(); // by the indicator's key
        private readonly Dictionary<string, int> placeOfSet = new Dictionary<string, int>();        // in UntestedSets, by what the set is of

        // $Run.UntestedSets, and the different results of the rows, the first row's first.
        public List<object> UntestedSets { get; private set; }
        public List<IndicatorResult> Results { get; private set; }

        // otherHostTests: Get-OtherHostTest's. withKnownCase: the keys of the
        // indicators that $KnownNormalCases has a case of.
        public IndicatorTester(RowIndicators rowIndicators, IndicatorCaveats caveats, IList otherHostTests, HostValues hostValues, string[] withKnownCase) {
            this.rowIndicators = rowIndicators;
            this.caveats = caveats;
            this.hostValues = hostValues;
            this.withKnownCase = new HashSet<string>(withKnownCase);
            foreach (object item in PowerShellValue.ReadList(otherHostTests)) {
                IDictionary test = (IDictionary)item;
                string indicator = PowerShellValue.ReadText(test["Owner"]);
                List<OtherHostTest> ofIndicator;
                if (!this.otherHostTests.TryGetValue(indicator, out ofIndicator)) { this.otherHostTests.Add(indicator, ofIndicator = new List<OtherHostTest>()); }
                ofIndicator.Add(new OtherHostTest {
                    Indicator = indicator, Kinds = PowerShellValue.ReadTexts(test["Kinds"]), Field = PowerShellValue.ReadText(test["Field"])
                });
            }
            UntestedSets = new List<object>();
            Results = new List<IndicatorResult>();
        }

        // The one match an indicator gives every row that meets it.
        public RowMatch MatchOf(string indicator) {
            RowMatch match;
            if (matchOf.TryGetValue(indicator, out match)) { return match; }
            IDictionary row = rowIndicators.IndicatorOf(indicator);
            match = new RowMatch {
                Name = PowerShellValue.ReadText(row["Title"]), Indicator = indicator, Behaviour = PowerShellValue.ReadText(row["Behaviour"]),
                Criticality = PowerShellValue.ReadText(row["Criticality"]), Techniques = Empty.Texts
            };
            matchOf.Add(indicator, match);
            return match;
        }

        // Writes each row's Matches, Untested and Caveats, of its records' result,
        // and gives back the rows to be asked in PowerShell. meetings: as
        // RowIndicators.Of's. counts: the rows done and their number.
        public List<RowToAsk> TestAll(IList rows, List<object> meetings, long[] counts, CancellationToken stop) {
            counts[1] = rows.Count;
            List<RowToAsk> toAsk = new List<RowToAsk>();
            for (int i = 0; i < rows.Count; i++) {
                Row row = ReadRow(rows[i]);
                IndicatorResult result = rowIndicators.Of(row, meetings);
                if (result.Rows == 0) { AddResult(result); }
                result.Rows++;
                GiveTo(row, result);
                RowToAsk asked = new RowToAsk { Row = row, Result = result };
                foreach (object item in row.Records) {
                    KeptRecord record = RowTimes.ReadRecord(item);
                    if (record.EventId == -1) { asked.AsksPath = true; } else if (record.EventId == 400) { asked.AsksLine = true; }
                }
                if (asked.AsksPath || asked.AsksLine || Array.Exists(result.Matched, withKnownCase.Contains)) { toAsk.Add(asked); }
                if ((i + 1) % RowsBetweenChecks == 0) {
                    Interlocked.Add(ref counts[0], RowsBetweenChecks);
                    stop.ThrowIfCancellationRequested();
                }
            }
            Interlocked.Add(ref counts[0], rows.Count % RowsBetweenChecks);
            CountSetRows();
            return toAsk;
        }

        // Gives a row that is in no output the matches of its records alone.
        public void GiveMatches(Row row, List<object> meetings) { row.Matches = MatchesOf(rowIndicators.Of(row, meetings)); }

        internal static Row ReadRow(object given) { return (Row)PowerShellValue.Unwrap(given); }

        private object[] MatchesOf(IndicatorResult result) { return Array.ConvertAll<string, object>(result.Matched, MatchOf); }

        // What a result gives every row that has it.
        private void AddResult(IndicatorResult result) {
            Results.Add(result);
            result.RowMatches = MatchesOf(result);
            result.RowUntested = Array.ConvertAll<UndecidedField, object>(result.Undecided, delegate(UndecidedField entry) {
                Hashtable untested = new Hashtable(StringComparer.OrdinalIgnoreCase);
                untested["RecordKind"] = entry.RecordKind;
                untested["Field"] = entry.Field;
                untested["Count"] = entry.Indicators.Length;
                untested["Set"] = "U" + (PlaceOfSet(entry) + 1);
                return untested;
            });
            result.RowCaveats = caveats.Of(result, delegate(string indicator) { return MatchOf(indicator).Name; });
            List<OtherHostTest> tests = new List<OtherHostTest>();
            foreach (string indicator in result.Matched) {
                List<OtherHostTest> ofIndicator;
                if (otherHostTests.TryGetValue(indicator, out ofIndicator)) { tests.AddRange(ofIndicator); }
            }
            result.OtherHostTests = tests.ToArray();
        }

        private void GiveTo(Row row, IndicatorResult result) {
            if (result.RowMatches.Length > 0) { row.Matches = result.RowMatches; }
            foreach (OtherHostTest test in result.OtherHostTests) {
                if (NamesOtherHost(row, test)) { continue; }
                row.Matches = Array.FindAll(row.Matches, delegate(object match) { return ((RowMatch)match).Indicator != test.Indicator; });
            }
            if (result.RowUntested.Length > 0) { row.Untested = result.RowUntested; }
            foreach (string caveat in result.RowCaveats) { RowCaveats.Add(row, caveat); }
        }

        // Whether a record of the row names, in the test's field, a host that is not
        // the examined one by the host facts' name either: its Computer is often its
        // full name, and the field can hold the short one, or its computer
        // account's.
        private bool NamesOtherHost(Row row, OtherHostTest test) {
            foreach (object item in row.Records) {
                KeptRecord record = RowTimes.ReadRecord(item);
                if (Array.Exists(record.Kinds, delegate(string kind) { return Array.IndexOf(test.Kinds, kind) >= 0; }) &&
                    hostValues.NamesOtherHost(record, test.Field)) { return true; }
            }
            return false;
        }

        // The place in UntestedSets of the set of exactly those indicators, not
        // tested for that field of that kind of record and for that reason: a new
        // one, with no row yet, where there is none.
        private int PlaceOfSet(UndecidedField entry) {
            string key = entry.RecordKind + "\n" + entry.Field + "\n" + entry.Why + "\n" + string.Join("\n", entry.Indicators);
            int place;
            if (placeOfSet.TryGetValue(key, out place)) { return place; }
            place = UntestedSets.Count;
            placeOfSet.Add(key, place);
            Hashtable set = new Hashtable(StringComparer.OrdinalIgnoreCase);
            set["Name"] = "U" + (place + 1);
            set["RecordKind"] = entry.RecordKind;
            set["Field"] = entry.Field;
            set["Why"] = entry.Why;
            set["Indicators"] = entry.Indicators;
            set["Rows"] = 0;
            UntestedSets.Add(set);
            return place;
        }

        // A row is in a set once: a result names each field of a kind once a reason.
        private void CountSetRows() {
            int[] rows = new int[UntestedSets.Count];
            foreach (IndicatorResult result in Results) {
                foreach (UndecidedField entry in result.Undecided) { rows[PlaceOfSet(entry)] += result.Rows; }
            }
            for (int i = 0; i < rows.Length; i++) { ((Hashtable)UntestedSets[i])["Rows"] = rows[i]; }
        }

        // Puts the caveat on each row whose process start has a parent that was not
        // recorded. noParent: the values of a Sysmon 1's ParentImage that name none.
        public static void AddUnnamedParents(IList rows, string[] noParent, CancellationToken stop) {
            for (int i = 0; i < rows.Count; i++) {
                if (i % RowsBetweenChecks == 0) { stop.ThrowIfCancellationRequested(); }
                Row row = ReadRow(rows[i]);
                if (HasUnnamedParent(row, noParent)) { RowCaveats.Add(row, "parent name not recorded"); }
            }
        }

        // A Sysmon 1 whose ParentImage names none, and no 4688 beside it that names
        // one.
        public static bool HasUnnamedParent(Row row, string[] noParent) {
            bool isUnnamed = false;
            foreach (object item in row.Records) {
                KeptRecord record = RowTimes.ReadRecord(item);
                object parent;
                if (Array.IndexOf(record.Kinds, "Sysmon 1") >= 0) {
                    record.Fields.TryGetValue("ParentImage", out parent);
                    string image = PowerShellValue.Unwrap(parent) as string;
                    if (image != null && Array.IndexOf(noParent, image) >= 0) { isUnnamed = true; }
                } else if (record.Fields.TryGetValue("ParentProcessName", out parent) && PowerShellValue.ReadText(parent).Length > 0) {
                    return false;
                }
            }
            return isUnnamed;
        }

        public static int CountWithMatch(IList rows) {
            int count = 0;
            foreach (object item in rows) { if (ReadRow(item).Matches.Length > 0) { count++; } }
            return count;
        }
    }
}
