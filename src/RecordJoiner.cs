// SPDX-License-Identifier: 0BSD
// Copyright (C) 2026 by outis
//
// The step 'joining the records': every kind of action's occurrences, from the
// tables and the run's records.
namespace HELPER_NAMESPACE {
    using System;
    using System.Collections;
    using System.Collections.Generic;
    using System.Globalization;
    using System.Text.RegularExpressions;
    using System.Threading;

    // A row of $ActionTraces.
    internal sealed class ActionTrace {
        public object Row; // the row itself, which an occurrence's Traces hold
        public string RecordKind;
        public long SeedPlace;
    }

    // A row of $WrittenAt.
    internal sealed class WrittenAtRow {
        public string Action;
        public string RecordKind;
        public string LaterAction;
        public long WindowTicks;
    }

    // What the step gives the run, whose fields of these names say what each holds.
    public sealed class JoinedRecords {
        public readonly List<object> Occurrences = new List<object>();
        public readonly Dictionary<string, List<object>> SpanOccurrences = new Dictionary<string, List<object>>();
        public readonly Dictionary<string, int> JoinRuleCounts = new Dictionary<string, int>();
        public readonly List<object> PairsLeftApart = new List<object>();
    }

    public sealed class RecordJoiner {
        private static readonly Regex afterEventId = new Regex(@"(?<= \d+) .*\z");

        private readonly Dictionary<string, List<object>> recordsByKind;
        private readonly Dictionary<string, List<ActionTrace>> traces; // by action, in the order their kinds seed
        private readonly Dictionary<string, List<PairingRule>> rules;  // by action
        private readonly List<WrittenAtRow> writtenAt = new List<WrittenAtRow>();
        private readonly JoinSettings settings;

        // recordsByKind: the run's. Tables: tracesByAction the held rows of
        // $ActionTraces and rulesByAction $JoinRules (Group-TableRow), writtenAt
        // $WrittenAt. release: the host's, "" where not known. unknownBootSeconds:
        // $UnknownBootSeconds.
        public RecordJoiner(Dictionary<string, List<object>> recordsByKind, IDictionary tracesByAction, IDictionary rulesByAction, IList writtenAt,
                RecordPairing pairing, string release, int unknownBootSeconds) {
            this.recordsByKind = recordsByKind;
            settings = new JoinSettings { Pairing = pairing, Release = release ?? "", UnknownBootSeconds = unknownBootSeconds };
            rules = DetailTables.ReadGroups(rulesByAction, PairingRule.Read);
            traces = DetailTables.ReadGroups(tracesByAction, delegate(IDictionary row) {
                return new ActionTrace { Row = row, RecordKind = PowerShellValue.ReadText(row["RecordKind"]), SeedPlace = PowerShellValue.ReadNumber(row["SeedPlace"]) };
            });
            foreach (List<ActionTrace> ofAction in traces.Values) { ofAction.Sort(CompareSeedOrder); }
            foreach (object given in writtenAt) {
                IDictionary row = PowerShellValue.ReadTable(given);
                this.writtenAt.Add(new WrittenAtRow {
                    Action = PowerShellValue.ReadText(row["Action"]), RecordKind = PowerShellValue.ReadText(row["RecordKind"]),
                    LaterAction = PowerShellValue.ReadText(row["LaterAction"]), WindowTicks = PowerShellValue.ReadNumber(row["WindowSeconds"]) * TimeSpan.TicksPerSecond
                });
            }
        }

        // A kind of record with no place in the seed order (0) seeds last; of one
        // event's kinds the narrower first, whose trace says more of the record.
        private static int CompareSeedOrder(ActionTrace one, ActionTrace other) {
            int order = (one.SeedPlace == 0).CompareTo(other.SeedPlace == 0);
            if (order == 0) { order = one.SeedPlace.CompareTo(other.SeedPlace); }
            if (order == 0) { order = CompareText(afterEventId.Replace(one.RecordKind, ""), afterEventId.Replace(other.RecordKind, "")); }
            if (order == 0) { order = other.RecordKind.Length.CompareTo(one.RecordKind.Length); }
            return order != 0 ? order : CompareText(one.RecordKind, other.RecordKind);
        }
        private static int CompareText(string one, string other) { return string.Compare(one, other, CultureInfo.CurrentCulture, CompareOptions.IgnoreCase); }

        // One kind of action alone: @{ Occurrences; RuleCounts; Undetermined;
        // Ambiguous }, for a test. laterOccurrences: by the names of $WrittenAt's
        // later actions. A record outside the date window is taken only with
        // includesOutside.
        public Hashtable JoinOne(string action, IDictionary laterOccurrences, bool includesOutside) {
            Dictionary<string, List<Occurrence>> later = new Dictionary<string, List<Occurrence>>();
            foreach (DictionaryEntry entry in laterOccurrences) {
                later.Add((string)entry.Key, new List<object>((IEnumerable<object>)entry.Value).ConvertAll<Occurrence>(delegate(object one) { return (Occurrence)PowerShellValue.Unwrap(one); }));
            }
            settings.Progress = new JoinProgress(new long[2], CancellationToken.None);
            JoinedAction joined = JoinAction(action, null, later, includesOutside);
            Hashtable table = new Hashtable(StringComparer.OrdinalIgnoreCase);
            table["Occurrences"] = joined.Occurrences.ConvertAll<object>(delegate(Occurrence occurrence) { return occurrence; });
            table["RuleCounts"] = joined.RuleCounts;
            table["Undetermined"] = joined.Undetermined;
            table["Ambiguous"] = joined.Ambiguous;
            return table;
        }

        // Each kind of action's occurrences in the date window, those of the
        // spanActions over all records, and what each join rule tied and left apart.
        // actions: the kinds of action, in the timeline's order. eitherActionRecords:
        // $EitherActionRecords. The actions others are written at go first, over all
        // records, since a start outside the window places a crash inside it.
        // counts: the records done and their number.
        public JoinedRecords Join(IList actions, IList eitherActionRecords, HashSet<string> spanActions, bool hasDateWindow, long[] counts, CancellationToken stop) {
            counts[1] = CountRecords();
            settings.Progress = new JoinProgress(counts, stop);
            Dictionary<string, List<Occurrence>> later = new Dictionary<string, List<Occurrence>>();
            Dictionary<string, JoinedAction> overAllRecords = new Dictionary<string, JoinedAction>();
            foreach (WrittenAtRow row in writtenAt) {
                if (overAllRecords.ContainsKey(row.LaterAction)) { continue; }
                JoinedAction ofLater = JoinAction(row.LaterAction, null, later, true);
                overAllRecords.Add(row.LaterAction, ofLater);
                later.Add(row.LaterAction, ofLater.Occurrences.FindAll(delegate(Occurrence occurrence) { return occurrence.Shown; }));
            }
            Dictionary<string, JoinedAction> ofEither = JoinEitherActions(eitherActionRecords, later);
            JoinedRecords joined = new JoinedRecords();
            foreach (object given in actions) {
                stop.ThrowIfCancellationRequested();
                string action = PowerShellValue.ReadText(given);
                JoinedAction found;
                // With no date window no record is outside it, and one call serves both.
                if ((hasDateWindow || !overAllRecords.TryGetValue(action, out found)) && !ofEither.TryGetValue(action, out found)) {
                    found = JoinAction(action, null, later, false);
                }
                foreach (Occurrence occurrence in found.Occurrences) { joined.Occurrences.Add(occurrence); }
                foreach (KeyValuePair<string, int> count in found.RuleCounts) { joined.JoinRuleCounts[count.Key] = count.Value; }
                joined.PairsLeftApart.AddRange(found.Undetermined);
                joined.PairsLeftApart.AddRange(found.Ambiguous);
                if (!spanActions.Contains(action)) { continue; }
                if (hasDateWindow && !overAllRecords.TryGetValue(action, out found)) {
                    found = JoinAction(action, null, later, true);
                    overAllRecords.Add(action, found);
                }
                List<object> shown = found.ShownOccurrences();
                if (shown.Count > 0) { joined.SpanOccurrences[action] = shown; }
            }
            settings.Progress.Finish();
            return joined;
        }

        // The records of every kind some action has a trace of, each once.
        private int CountRecords() {
            HashSet<string> kinds = new HashSet<string>();
            foreach (List<ActionTrace> ofAction in traces.Values) { foreach (ActionTrace trace in ofAction) { kinds.Add(trace.RecordKind); } }
            HashSet<int> ids = new HashSet<int>();
            foreach (string kind in kinds) { foreach (KeptRecord record in ReadRecords(kind, true)) { ids.Add(record.Id); } }
            return ids.Count;
        }

        // withoutKinds: the kinds of record the action does without, null for none.
        private JoinedAction JoinAction(string action, HashSet<string> withoutKinds, Dictionary<string, List<Occurrence>> later, bool includesOutside) {
            List<ActionTrace> seedOrder;
            if (!traces.TryGetValue(action, out seedOrder)) { seedOrder = new List<ActionTrace>(); }
            List<PairingRule> ofAction;
            if (!rules.TryGetValue(action, out ofAction)) { ofAction = new List<PairingRule>(); }
            return ActionJoiner.Join(action, seedOrder, ofAction, delegate(string kind) {
                return withoutKinds != null && withoutKinds.Contains(kind) ? new List<KeptRecord>() : ReadRecords(kind, includesOutside);
            }, writtenAt.FindAll(delegate(WrittenAtRow row) { return row.Action == action; }), later, settings);
        }

        private List<KeptRecord> ReadRecords(string kind, bool includesOutside) {
            List<KeptRecord> records = new List<KeptRecord>();
            List<object> given;
            if (!recordsByKind.TryGetValue(kind, out given)) { return records; }
            foreach (object one in given) {
                KeptRecord record = RowTimes.ReadRecord(one);
                if (includesOutside || record.Placement != "Outside") { records.Add(record); }
            }
            return records;
        }

        // The occurrences of the kinds of action that some kinds of record are at
        // without saying which; empty where no such record was read.
        private Dictionary<string, JoinedAction> JoinEitherActions(IList eitherActionRecords, Dictionary<string, List<Occurrence>> later) {
            List<EitherActionRow> rows = new List<EitherActionRow>(); // those whose kind was read
            HashSet<string> kinds = new HashSet<string>();
            foreach (object given in eitherActionRecords) {
                IDictionary row = PowerShellValue.ReadTable(given);
                string kind = PowerShellValue.ReadText(row["RecordKind"]);
                if (!recordsByKind.ContainsKey(kind)) { continue; }
                rows.Add(new EitherActionRow { RecordKind = kind, Actions = PowerShellValue.ReadTexts(row["Actions"]), Otherwise = PowerShellValue.ReadText(row["Otherwise"]) });
                kinds.Add(kind);
            }
            Dictionary<string, JoinedAction> joined = new Dictionary<string, JoinedAction>();
            foreach (EitherActionRow row in rows) {
                foreach (string action in row.Actions) { if (!joined.ContainsKey(action)) { joined.Add(action, JoinAction(action, kinds, later, false)); } }
            }
            foreach (EitherActionRow row in rows) {
                if (joined.ContainsKey(row.Otherwise)) { continue; }
                joined.Add(row.Otherwise, JoinAction(row.Otherwise, null, later, false));
                EitherActionJoiner.Join(rows.FindAll(delegate(EitherActionRow one) { return one.Otherwise == row.Otherwise; }), joined,
                    delegate(string kind) { return ReadRecords(kind, true); }, traces, rules, settings);
            }
            return joined;
        }

        // Puts the other parts of an event (Join-RecordPart's: the first part's Id to
        // @{ Others; Caveat }) in every occurrence that has its first part: directly
        // after it, by the same row of $ActionTraces, with their caveat.
        public static void AddParts(IList occurrences, IDictionary parts) {
            foreach (object given in occurrences) {
                Occurrence occurrence = (Occurrence)PowerShellValue.Unwrap(given);
                // From the last on, so that a place still to come stays the same.
                for (int i = occurrence.Records.Length - 1; i >= 0; i--) {
                    object found = parts[((KeptRecord)occurrence.Records[i]).Id];
                    if (found == null) { continue; }
                    IDictionary part = PowerShellValue.ReadTable(found);
                    object[] others = Array.ConvertAll(PowerShellValue.ReadList(part["Others"]), PowerShellValue.Unwrap);
                    object[] sameTrace = Array.ConvertAll(others, delegate(object other) { return occurrence.Traces[i]; });
                    occurrence.Records = InsertAfter(occurrence.Records, i, others);
                    occurrence.Traces = InsertAfter(occurrence.Traces, i, sameTrace);
                    string caveat = PowerShellValue.ReadText(part["Caveat"]);
                    if (caveat != "") { occurrence.Caveats = new List<string>(occurrence.Caveats) { caveat }.ToArray(); }
                }
            }
        }

        private static object[] InsertAfter(object[] list, int place, object[] added) {
            List<object> longer = new List<object>(list);
            longer.InsertRange(place + 1, added);
            return longer.ToArray();
        }
    }
}
