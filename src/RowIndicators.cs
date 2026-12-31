// SPDX-License-Identifier: 0BSD
// Copyright (C) 2026 by outis
//
// What a row's own records give of the indicators, and those taken in from rows
// that folded into it: what is matched, what cannot be told, and why.
namespace Noctuary.Helpers {
    using System;
    using System.Collections;
    using System.Collections.Generic;
    using System.Collections.Specialized;
    using System.Text;

    // Indicators undecided on a row for one field of one kind of its records.
    public sealed class UndecidedField {
        public string RecordKind;
        public string Field;
        public string Why;          // of UndecidedReason, bar a pattern not tested to its end
        public bool HeldByAnother;  // another record of the row holds the field that this one lacks
        public string[] Indicators; // their keys, in order as text
    }

    // A pattern not tested to its end on a value.
    public sealed class UndecidedPattern {
        public string Field;
        public string Indicator;
        public string Value;
    }

    // Shared by every row whose records give the same, so never changed but by
    // IndicatorTester, which adds what it gives each of those rows.
    public sealed class IndicatorResult {
        public string[] Matched;            // the keys of those matched, whatever another record of the row leaves undecided
        public UndecidedField[] Undecided;
        public UndecidedName[] MayName;     // a program's name that is no match, the first field alone of each indicator
        public UndecidedPattern[] TimedOut;
        public string[] AcrossLines;        // of Matched, those that no record matches but by a pattern that may have read across a line break
        public string[] Kinds;              // the kinds of the records that were tested
        // By IndicatorTester:
        public int Rows;                    // the timeline's rows that have it; what follows is null until the first
        internal object[] RowMatches;       // each a RowMatch
        internal object[] RowUntested;      // a row's Untested
        internal string[] RowCaveats;
        internal OtherHostTest[] OtherHostTests; // of Matched
    }

    // Which attempts of a row of several meet what it is matched by, for
    // Add-MeetingAttempt.
    public sealed class MeetingAttempts {
        public Hashtable Attempts; // the row's
        public string Match;
        public int[] Places;
    }

    public sealed class RowIndicators {
        // A record of the row read as one of its kinds. Records that give the same,
        // as those of many attempts do, are one part.
        private sealed class Part {
            public string RecordKind;
            public Dictionary<string, object> Fields;
            public bool IsEvent;
            public FoundIndicators Found; // null where no indicator tests the kind
            public NamedPrograms Names;   // null where no field of the kind can name a program
            public List<int> Places;      // the attempts it is of; null on a row that is not of several
            public bool IsTakenIn;
        }

        // ClauseStore.Find's, or those of it that count.
        private sealed class FoundIndicators {
            public string[] Matched;
            public object[] Undecided; // each a Hashtable, Owner the indicator's key
        }

        // Of the indicators a record taken in gives, those that count.
        private sealed class CountedIndicators {
            public readonly HashSet<string> Keys = new HashSet<string>();
            public readonly List<string> ByAction = new List<string>(); // of them, those that count for the row's kinds of action
        }

        private readonly IDictionary indicators;
        private readonly ClauseStore store;
        private readonly IndicatorWays ways;
        private readonly ProgramNames programNames;
        // A result of the store, which records of the same values share, to its number, which so stands for them.
        private readonly Dictionary<object, int> numberOf = new Dictionary<object, int>();
        private readonly Dictionary<string, IndicatorResult> results = new Dictionary<string, IndicatorResult>(); // by what the parts give

        // indicators: $Indicators by Indicator (Group-TableRow). store: of the ways
        // of ways.
        public RowIndicators(IDictionary indicators, ClauseStore store, IndicatorWays ways, ProgramNames programNames) {
            this.indicators = indicators;
            this.store = store;
            this.ways = ways;
            this.programNames = programNames;
        }

        public int ResultCount { get { return results.Count; } }

        internal IDictionary IndicatorOf(string key) { return (IDictionary)PowerShellValue.ReadList(indicators[key])[0]; }

        // The row's result. meetings: gets the MeetingAttempts of a row of several,
        // for each matched.
        public IndicatorResult Of(Row row, List<object> meetings) {
            List<Part> parts = new List<Part>();
            Dictionary<string, Part> partOf = new Dictionary<string, Part>();
            StringBuilder key = new StringBuilder();
            for (int i = 0; i < row.Records.Length; i++) { AddParts(parts, partOf, key, row, RowTimes.ReadRecord(row.Records[i]), i, false); }
            foreach (object item in row.CrossReferences) {
                IDictionary reference = PowerShellValue.ReadTable(item);
                if (!PowerShellValue.ReadFlag(reference["TakenIn"])) { continue; }
                int attempt = row.Attempts == null ? -1 : (int)PowerShellValue.ReadNumber(reference["Attempt"]);
                AddParts(parts, partOf, key, row, RowTimes.ReadRecord(reference["Record"]), attempt, true);
            }
            if (row.Attempts != null) {
                foreach (Part part in parts) {
                    foreach (string indicator in MatchedOf(part)) {
                        meetings.Add(new MeetingAttempts { Attempts = row.Attempts, Match = indicator, Places = part.Places.ToArray() });
                    }
                }
            }
            // The records of several attempts are not of one act (ResultOf), which
            // tells where they give more than one part.
            if (row.Attempts != null && parts.Count > 1) { key.Append("\tof attempts"); }
            IndicatorResult result;
            if (!results.TryGetValue(key.ToString(), out result)) {
                result = ResultOf(parts, row.Attempts != null);
                results.Add(key.ToString(), result);
            }
            return result;
        }

        // Adds what one record gives, a part each kind it is, to the parts of its
        // row, and their text to the row's key. place: the attempt it is of, on a
        // row of several. A further part of an event written in parts is not
        // tested: the first holds the text whole.
        private void AddParts(List<Part> parts, Dictionary<string, Part> partOf, StringBuilder key, Row row, KeptRecord record, int place, bool isTakenIn) {
            if (record.PartOf != -1) { return; }
            foreach (string kind in record.Kinds) {
                StringBuilder partKey = new StringBuilder();
                Part part = new Part { RecordKind = kind, Fields = record.Fields, IsEvent = record.EventId != -1, IsTakenIn = isTakenIn };
                if (store.Kinds.ContainsKey(kind)) {
                    Hashtable found = store.Find(kind, record.Fields);
                    int number;
                    if (!numberOf.TryGetValue(found, out number)) {
                        number = numberOf.Count;
                        numberOf.Add(found, number);
                    }
                    partKey.Append(number);
                    part.Found = new FoundIndicators { Matched = PowerShellValue.ReadTexts(found["Matched"]), Undecided = (object[])found["Undecided"] };
                    if (isTakenIn) {
                        // The number is that of what the record gives any row.
                        CountedIndicators counted = CountTakenIn(part.Found.Matched, Array.ConvertAll<object, string>(part.Found.Undecided, OwnerOf), row.Actions);
                        part.Found.Matched = Array.FindAll(part.Found.Matched, counted.Keys.Contains);
                        part.Found.Undecided = Array.FindAll(part.Found.Undecided, delegate(object entry) { return counted.Keys.Contains(OwnerOf(entry)); });
                        partKey.Append("\ttaken in\t").Append(string.Join("\t", counted.ByAction));
                    }
                }
                if (programNames.Reads(kind)) {
                    part.Names = programNames.Find(kind, record.Fields);
                    if (isTakenIn) {
                        CountedIndicators counted = CountTakenIn(part.Names.Matched,
                            Array.ConvertAll<UndecidedName, string>(part.Names.Undecided, delegate(UndecidedName name) { return name.Indicator; }), row.Actions);
                        part.Names.Matched = Array.FindAll(part.Names.Matched, counted.Keys.Contains);
                        part.Names.Undecided = Array.FindAll(part.Names.Undecided, delegate(UndecidedName name) { return counted.Keys.Contains(name.Indicator); });
                    }
                    foreach (string indicator in part.Names.Matched) { partKey.Append("\t+").Append(indicator); }
                    foreach (UndecidedName name in part.Names.Undecided) { partKey.Append("\t?").Append(name.Field).Append('\t').Append(name.Indicator); }
                }
                if (part.Found == null && part.Names == null) { continue; }
                partKey.Append('\n').Append(kind).Append('\n');
                Part same;
                if (partOf.TryGetValue(partKey.ToString(), out same)) {
                    if (same.Places != null) { same.Places.Add(place); }
                    continue;
                }
                if (row.Attempts != null) { part.Places = new List<int> { place }; }
                partOf.Add(partKey.ToString(), part);
                key.Append(partKey);
                parts.Add(part);
            }
        }

        private static string OwnerOf(object entry) { return (string)((Hashtable)entry)["Owner"]; }

        // Of a record taken in from a row that folded into this one, only those
        // indicators count that are a sign of a record ($Indicators' Of), or whose
        // AlsoOn names a kind of the row's actions. A sign of an action tells of
        // the row's own act, which such a record does not show.
        private CountedIndicators CountTakenIn(string[] matched, string[] undecided, string[] actions) {
            CountedIndicators counted = new CountedIndicators();
            foreach (string[] given in new string[][] { matched, undecided }) {
                foreach (string key in given) {
                    if (counted.Keys.Contains(key)) { continue; }
                    IDictionary indicator = IndicatorOf(key);
                    if (PowerShellValue.ReadText(indicator["Of"]) == "record") { counted.Keys.Add(key); continue; }
                    if (Array.Exists(PowerShellValue.ReadTexts(indicator["AlsoOn"]), delegate(string action) { return Array.IndexOf(actions, action) >= 0; })) {
                        counted.Keys.Add(key);
                        counted.ByAction.Add(key);
                    }
                }
            }
            return counted;
        }

        private static List<string> MatchedOf(Part part) {
            List<string> matched = new List<string>();
            if (part.Found != null) { matched.AddRange(part.Found.Matched); }
            if (part.Names != null) { matched.AddRange(part.Names.Matched); }
            return matched;
        }

        // An indicator is not untested for a field one record lacks where another
        // of the row's own records tests it on that field: the two are of one act.
        // The attempts of a row of several are not, and a record taken in is of
        // another: each of these counts by itself.
        private IndicatorResult ResultOf(List<Part> parts, bool isOfAttempts) {
            List<string> matched = new List<string>();
            HashSet<string> isMatched = new HashSet<string>();
            List<string> kinds = new List<string>();
            HashSet<string> withinLines = new HashSet<string>();
            foreach (Part part in parts) {
                if (!kinds.Contains(part.RecordKind)) { kinds.Add(part.RecordKind); }
                foreach (string indicator in MatchedOf(part)) { if (isMatched.Add(indicator)) { matched.Add(indicator); } }
                withinLines.UnionWith(MatchedWithinLines(part));
            }

            OrderedDictionary undecidedOf = new OrderedDictionary(StringComparer.Ordinal); // a field, its kind of record and why, to a HashSet of the keys
            List<UndecidedField> undecided = new List<UndecidedField>();
            List<UndecidedPattern> timedOut = new List<UndecidedPattern>();
            List<UndecidedName> mayName = new List<UndecidedName>();
            HashSet<string> isNamed = new HashSet<string>();
            foreach (Part part in parts) {
                if (part.Found != null) {
                    foreach (Hashtable entry in part.Found.Undecided) {
                        string indicator = OwnerOf(entry);
                        if (isMatched.Contains(indicator)) { continue; }
                        foreach (UndecidedReason reason in ReasonsOf(part, indicator, entry)) {
                            if (reason.Why == UndecidedReason.PatternNotEnded) {
                                timedOut.Add(new UndecidedPattern {
                                    Field = reason.Field, Indicator = indicator, Value = string.Join("\n", PowerShellValue.ReadTexts(part.Fields[reason.Field]))
                                });
                                continue;
                            }
                            bool isHeldByAnother = false;
                            if (!isOfAttempts && !part.IsTakenIn && (reason.Why == UndecidedReason.LeftOut || reason.Why == UndecidedReason.WrittenEmpty)) {
                                if (IsTestedOnAnother(parts, part, reason.Field, indicator)) { continue; }
                                isHeldByAnother = IsHeld(parts, part.RecordKind, reason.Field);
                            }
                            string key = part.RecordKind + "\n" + reason.Field + "\n" + reason.Why;
                            HashSet<string> ofField = (HashSet<string>)undecidedOf[key];
                            if (ofField == null) {
                                ofField = new HashSet<string>();
                                undecidedOf.Add(key, ofField);
                                undecided.Add(new UndecidedField { RecordKind = part.RecordKind, Field = reason.Field, Why = reason.Why, HeldByAnother = isHeldByAnother });
                            }
                            ofField.Add(indicator);
                        }
                    }
                }
                if (part.Names == null) { continue; }
                foreach (UndecidedName name in part.Names.Undecided) {
                    if (!isMatched.Contains(name.Indicator) && isNamed.Add(name.Indicator)) { mayName.Add(name); }
                }
            }
            for (int i = 0; i < undecided.Count; i++) {
                undecided[i].Indicators = new List<string>((HashSet<string>)undecidedOf[i]).ToArray();
                Array.Sort(undecided[i].Indicators, StringComparer.Ordinal);
            }
            return new IndicatorResult {
                Matched = matched.ToArray(), Undecided = undecided.ToArray(), MayName = mayName.ToArray(), TimedOut = timedOut.ToArray(),
                AcrossLines = matched.FindAll(delegate(string indicator) { return !withinLines.Contains(indicator); }).ToArray(), Kinds = kinds.ToArray()
            };
        }

        // Whether a part of one of the row's own records holds, under the name its
        // kind has for it, a field that a record of another kind lacks. Only a
        // field its kind's ways read counts: the row's key, by which results are
        // shared, tells those values apart.
        private bool Holds(Part part, string recordKind, string field) {
            if (part.IsTakenIn || part.Found == null) { return false; }
            string name = ways.NameIn(part.RecordKind, recordKind, field);
            return Array.IndexOf(store.Kinds[part.RecordKind].Reads, name) >= 0 &&
                ClauseEvaluator.TestedTexts(part.Fields, name, true) != null;
        }

        private bool IsHeld(List<Part> parts, string recordKind, string field) {
            return parts.Exists(delegate(Part part) { return Holds(part, recordKind, field); });
        }

        // Whether another of the row's own records holds the field that a part
        // lacks, and tests the indicator on it to an answer.
        private bool IsTestedOnAnother(List<Part> parts, Part lacking, string field, string indicator) {
            return parts.Exists(delegate(Part other) {
                return Holds(other, lacking.RecordKind, field) &&
                    ways.Reads(other.RecordKind, indicator, ways.NameIn(other.RecordKind, lacking.RecordKind, field)) &&
                    !Array.Exists(other.Found.Undecided, delegate(object entry) { return OwnerOf(entry) == indicator; });
            });
        }

        // Of the indicators a part matches, those it matches with no pattern
        // reading across a line break.
        private List<string> MatchedWithinLines(Part part) {
            List<string> within = new List<string>();
            if (part.Names != null) { within.AddRange(part.Names.Matched); }
            if (part.Found == null || part.Found.Matched.Length == 0) { return within; }
            Dictionary<string, object> onLines = part.IsEvent ? IndicatorWays.ReadOnLines(part.Fields) : null;
            foreach (string indicator in part.Found.Matched) {
                if (onLines == null || ways.IsMetWithinLines(part.RecordKind, indicator, part.Fields, onLines)) { within.Add(indicator); }
            }
            return within;
        }

        // Why an indicator is undecided on a part. entry: ClauseStore's of it.
        private List<UndecidedReason> ReasonsOf(Part part, string indicator, Hashtable entry) {
            List<UndecidedReason> reasons = new List<UndecidedReason>();
            foreach (string field in (string[])entry["Fields"]) {
                reasons.Add(new UndecidedReason { Field = field, Why = part.Fields.ContainsKey(field) ? UndecidedReason.WrittenEmpty : UndecidedReason.LeftOut });
            }
            if ((bool)entry["TimedOut"] || reasons.Count == 0 || ways.MayStayUntold(part.RecordKind, indicator)) {
                reasons.AddRange(ways.ReasonsBesideLeftOut(part.RecordKind, indicator, part.Fields));
            }
            return reasons;
        }
    }
}
