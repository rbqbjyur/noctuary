// SPDX-License-Identifier: 0BSD
// Copyright (C) 2026 by outis
//
// The rows of the occurrences (Invoke-ActionRow): which occurrences make a row,
// which are one action and so one row, and what the row takes from them. When
// its action was is RowTimes.cs's.
namespace HELPER_NAMESPACE {
    using System;
    using System.Collections;
    using System.Collections.Generic;
    using System.Globalization;
    using System.Threading;

    public sealed class RowMaker {
        private const int RowsBetweenChecks = 1000; // for a stop, and for the count

        // What one row takes from the occurrences that are one action.
        private sealed class JoinedAction {
            public string[] Kinds;     // of action, with no narrower kind among them, by Place
            public object[] Records;   // the row's
            public object[] Traces;    // the row's
            public string[] JoinRules; // the names of the rules that tied them, each once
            public string[] Caveats;   // the occurrences', in their order
            public long? PlacedTicks;  // the OrderTicks of the first occurrence written at a later action (-1 where unplaced); null for none
        }

        // A record of several joined occurrences, with the trace taken for it.
        private sealed class JoinedRecord {
            public KeptRecord Record;
            public object Trace;
            public int Rank;  // its trace's place among the row's kinds, after them all for a broader kind's
            public int Class; // 0 the seed, 1 another foundational record, 2 a complementary one
        }

        private readonly Dictionary<string, int> placeOfAction = new Dictionary<string, int>();
        private readonly Dictionary<string, List<string>> broaderActions; // by the narrower one
        private readonly Dictionary<string, string> groupOfAction;
        private readonly Dictionary<int, List<string>> caveatsOfApart = new Dictionary<int, List<string>>(); // by the record's Id

        // Tables, each as Group-TableRow gives it: kindsByName $ActionKinds,
        // broaderByNarrower $BroaderActions. groupOfAction: Get-ActionGroup's.
        // pairsLeftApart: $Run's.
        public RowMaker(IDictionary kindsByName, IDictionary broaderByNarrower, Dictionary<string, string> groupOfAction, IList pairsLeftApart) {
            foreach (DictionaryEntry kind in kindsByName) {
                IDictionary row = (IDictionary)PowerShellValue.ReadList(kind.Value)[0];
                placeOfAction[PowerShellValue.ReadText(kind.Key)] = (int)PowerShellValue.ReadNumber(row["Place"]);
            }
            broaderActions = DetailTables.ReadGroups(broaderByNarrower, delegate(IDictionary row) { return PowerShellValue.ReadText(row["Broader"]); });
            this.groupOfAction = groupOfAction;
            foreach (object given in PowerShellValue.ReadList(pairsLeftApart)) {
                IDictionary pair = (IDictionary)given;
                int id = RowTimes.ReadRecord(pair["Record"]).Id;
                List<string> caveats;
                if (!caveatsOfApart.TryGetValue(id, out caveats)) {
                    caveats = new List<string>();
                    caveatsOfApart.Add(id, caveats);
                }
                caveats.Add("join: may be the same action as another row (" + PowerShellValue.ReadText(pair["Rule"]) + ": " + PowerShellValue.ReadText(pair["Why"]) + ")");
            }
        }

        // The rows of the occurrences the run found ($Run.Occurrences), each with
        // its time. tracesByAction: the held rows of $ActionTraces
        // (Group-TableRow); joinRules: $JoinRules. counts: the rows done and
        // their number.
        public List<object> Make(IList occurrences, IDictionary tracesByAction, IList joinRules, RowTimes times, long[] counts, CancellationToken stop) {
            stop.ThrowIfCancellationRequested();
            List<Occurrence> selected = SelectOccurrences(ReadOccurrences(occurrences), tracesByAction, joinRules);
            return MakeRows(selected, times, counts, stop);
        }

        // The rows of the occurrences given, every one that is Shown, with nothing
        // that rests on a time.
        public List<object> MakeWithoutTimes(IList occurrences) {
            return MakeRows(ReadOccurrences(occurrences), null, new long[2], CancellationToken.None);
        }

        private List<object> MakeRows(List<Occurrence> occurrences, RowTimes times, long[] counts, CancellationToken stop) {
            stop.ThrowIfCancellationRequested();
            Dictionary<int, List<Hashtable>> repeats = FindRepeats(occurrences);
            stop.ThrowIfCancellationRequested();
            List<List<Occurrence>> actions = FindActions(occurrences);
            counts[1] = actions.Count;
            List<object> rows = new List<object>(actions.Count);
            foreach (List<Occurrence> action in actions) {
                JoinedAction joined = action.Count == 1 ? TakeAlone(action[0]) : Join(action);
                Row row = MakeRow(joined, repeats);
                if (times != null) { times.GiveTo(row, joined.PlacedTicks); }
                rows.Add(row);
                if (rows.Count % RowsBetweenChecks == 0) {
                    Interlocked.Add(ref counts[0], RowsBetweenChecks);
                    stop.ThrowIfCancellationRequested();
                }
            }
            Interlocked.Add(ref counts[0], rows.Count % RowsBetweenChecks);
            return rows;
        }

        private static List<Occurrence> ReadOccurrences(IList given) {
            List<Occurrence> occurrences = new List<Occurrence>(given.Count);
            foreach (object one in given) { occurrences.Add((Occurrence)PowerShellValue.Unwrap(one)); }
            return occurrences;
        }

        // The occurrences that may make a row, in the order given: all but those
        // whose every record only adds to another action shown here, tied by an
        // identifier known to be unique to a record that shows it (ADR 0012): a
        // 4672 of SYSTEM is in its logon's row. A tie by time or shared values does
        // not make the two one, so a 6005 beside a start keeps its row, nor does
        // one between two records that both only add.
        private static List<Occurrence> SelectOccurrences(List<Occurrence> occurrences, IDictionary tracesByAction, IList joinRules) {
            Dictionary<string, string> addedKindOf = FindAddedKinds(tracesByAction, joinRules);
            HashSet<int> added = new HashSet<int>(); // the Ids of the records that only add
            foreach (Occurrence occurrence in occurrences) {
                foreach (string rule in occurrence.JoinRules) {
                    string kind;
                    if (!addedKindOf.TryGetValue(rule, out kind)) { continue; }
                    for (int i = 0; i < occurrence.Records.Length; i++) {
                        if (RowTimes.ReadTrace(occurrence.Traces[i], "RecordKind") == kind) { added.Add(RowTimes.ReadRecord(occurrence.Records[i]).Id); }
                    }
                }
            }
            return occurrences.FindAll(delegate(Occurrence occurrence) {
                return Array.Exists(occurrence.Records, delegate(object record) { return !added.Contains(RowTimes.ReadRecord(record).Id); });
            });
        }

        // The name of each rule that ties by such an identifier a record that shows
        // its action to one that only adds to it, to the latter's kind.
        private static Dictionary<string, string> FindAddedKinds(IDictionary tracesByAction, IList joinRules) {
            Dictionary<string, List<string>> showingKinds = DetailTables.ReadGroups(tracesByAction, delegate(IDictionary trace) {
                return PowerShellValue.ReadText(trace["Part"]) == "foundational" ? PowerShellValue.ReadText(trace["RecordKind"]) : null;
            });
            Dictionary<string, string> addedKindOf = new Dictionary<string, string>();
            foreach (object given in PowerShellValue.ReadList(joinRules)) {
                IDictionary rule = (IDictionary)given;
                List<string> showing;
                if (PowerShellValue.ReadText(rule["Basis"]) != "identifier" || PowerShellValue.ReadFlag(rule["Candidate"])) { continue; }
                if (!showingKinds.TryGetValue(PowerShellValue.ReadText(rule["Action"]), out showing)) { continue; }
                string leftKind = PowerShellValue.ReadText(rule["LeftKind"]);
                string rightKind = PowerShellValue.ReadText(rule["RightKind"]);
                bool leftShows = showing.Contains(leftKind);
                if (leftShows == showing.Contains(rightKind)) { continue; }
                addedKindOf[PowerShellValue.ReadText(rule["Name"])] = leftShows ? rightKind : leftKind;
            }
            return addedKindOf;
        }

        // The records that may repeat a record of another file: a record's Id to
        // the files, other than its own, that hold one of its event's own kind,
        // record number and time as written, or one like it by its EventRecordID
        // (AlikeIn), whatever the number in its header. A record with no number or
        // no time is compared with none.
        private static Dictionary<int, List<Hashtable>> FindRepeats(List<Occurrence> occurrences) {
            Dictionary<int, List<Hashtable>> repeats = new Dictionary<int, List<Hashtable>>();
            Dictionary<string, List<KeptRecord>> alikeByKey = new Dictionary<string, List<KeptRecord>>();
            foreach (Occurrence occurrence in occurrences) {
                foreach (object given in occurrence.Records) {
                    KeptRecord record = RowTimes.ReadRecord(given);
                    if (record.AlikeIn != null) {
                        repeats[record.Id] = new List<Hashtable>(Array.ConvertAll(record.AlikeIn, delegate(object file) { return (Hashtable)PowerShellValue.Unwrap(file); }));
                    }
                    if (record.RecordNumber < 0 || record.TimeText.Length == 0) { continue; }
                    string key = record.Kinds[0] + "\n" + record.RecordNumber.ToString(CultureInfo.InvariantCulture) + "\n" + record.TimeText;
                    List<KeptRecord> alike;
                    if (!alikeByKey.TryGetValue(key, out alike)) {
                        alike = new List<KeptRecord>(1);
                        alikeByKey.Add(key, alike);
                    }
                    // A record in several occurrences is one record.
                    if (!alike.Contains(record)) { alike.Add(record); }
                }
            }
            foreach (List<KeptRecord> alike in alikeByKey.Values) {
                foreach (KeptRecord record in alike) {
                    foreach (KeptRecord other in alike) {
                        if (ReferenceEquals(other.File, record.File)) { continue; }
                        List<Hashtable> files;
                        if (!repeats.TryGetValue(record.Id, out files)) {
                            files = new List<Hashtable>();
                            repeats.Add(record.Id, files);
                        }
                        if (!files.Contains(other.File)) { files.Add(other.File); }
                    }
                }
            }
            return repeats;
        }

        // The Shown occurrences, those that are one action together, each list in
        // the order given and the lists by their first. Occurrences of one group of
        // kinds that share a foundational record are one action, one row (ADR
        // 0012); a complementary record unites none.
        private List<List<Occurrence>> FindActions(List<Occurrence> occurrences) {
            List<int>[] together = new List<int>[occurrences.Count]; // of each, the places of all in its action: one list, shared by them
            Dictionary<string, int> firstHolder = new Dictionary<string, int>(); // "<group>\n<a foundational record's Id>" to the first that holds it
            for (int i = 0; i < occurrences.Count; i++) {
                Occurrence occurrence = occurrences[i];
                if (!occurrence.Shown) { continue; }
                together[i] = new List<int>(1) { i };
                string group;
                if (!groupOfAction.TryGetValue(occurrence.Action, out group)) { group = occurrence.Action; }
                for (int j = 0; j < occurrence.Records.Length; j++) {
                    if (!IsFoundational(occurrence.Traces[j])) { continue; }
                    string key = group + "\n" + RowTimes.ReadRecord(occurrence.Records[j]).Id.ToString(CultureInfo.InvariantCulture);
                    int holder;
                    if (!firstHolder.TryGetValue(key, out holder)) {
                        firstHolder.Add(key, i);
                        continue;
                    }
                    List<int> mine = together[i];
                    List<int> theirs = together[holder];
                    if (ReferenceEquals(mine, theirs)) { continue; }
                    theirs.AddRange(mine);
                    foreach (int place in mine) { together[place] = theirs; }
                }
            }
            List<List<Occurrence>> actions = new List<List<Occurrence>>();
            for (int i = 0; i < together.Length; i++) {
                if (together[i] == null) { continue; }
                List<int> places = together[i];
                foreach (int place in places) { together[place] = null; }
                places.Sort();
                actions.Add(places.ConvertAll(delegate(int place) { return occurrences[place]; }));
            }
            return actions;
        }

        private static bool IsFoundational(object trace) { return RowTimes.ReadTrace(trace, "Part") == "foundational"; }

        private static JoinedAction TakeAlone(Occurrence occurrence) {
            return new JoinedAction {
                Kinds = new string[] { occurrence.Action }, Records = occurrence.Records, Traces = occurrence.Traces,
                JoinRules = occurrence.JoinRules, Caveats = occurrence.Caveats, PlacedTicks = PlacedTicksOf(occurrence)
            };
        }

        private static long? PlacedTicksOf(Occurrence occurrence) { return occurrence.WrittenLater ? occurrence.OrderTicks : (long?)null; }

        // Each record once, with the trace of the first of the kinds that traces
        // it, else of a broader kind: the foundational ones, the first
        // occurrence's seed first, then the complementary ones, each by OrderTicks,
        // then Id.
        private JoinedAction Join(List<Occurrence> occurrences) {
            string[] kinds = FindNarrowestKinds(occurrences);
            List<JoinedRecord> records = new List<JoinedRecord>();
            Dictionary<int, JoinedRecord> recordOfId = new Dictionary<int, JoinedRecord>();
            List<string> joinRules = new List<string>();
            List<string> caveats = new List<string>();
            long? placedTicks = null;
            foreach (Occurrence occurrence in occurrences) {
                int rank = Array.IndexOf(kinds, occurrence.Action);
                if (rank < 0) { rank = kinds.Length; }
                for (int i = 0; i < occurrence.Records.Length; i++) {
                    KeptRecord record = RowTimes.ReadRecord(occurrence.Records[i]);
                    JoinedRecord joined;
                    if (!recordOfId.TryGetValue(record.Id, out joined)) {
                        joined = new JoinedRecord { Record = record, Trace = occurrence.Traces[i], Rank = rank };
                        recordOfId.Add(record.Id, joined);
                        records.Add(joined);
                    } else if (rank < joined.Rank) {
                        joined.Trace = occurrence.Traces[i];
                        joined.Rank = rank;
                    }
                }
                foreach (string rule in occurrence.JoinRules) { if (!joinRules.Contains(rule)) { joinRules.Add(rule); } }
                caveats.AddRange(occurrence.Caveats);
                if (placedTicks == null) { placedTicks = PlacedTicksOf(occurrence); }
            }

            KeptRecord seed = RowTimes.ReadRecord(occurrences[0].Records[0]);
            foreach (JoinedRecord joined in records) { joined.Class = !IsFoundational(joined.Trace) ? 2 : ReferenceEquals(joined.Record, seed) ? 0 : 1; }
            records.Sort(delegate(JoinedRecord one, JoinedRecord other) {
                int order = one.Class.CompareTo(other.Class);
                if (order == 0) { order = one.Record.OrderTicks.CompareTo(other.Record.OrderTicks); }
                return order != 0 ? order : one.Record.Id.CompareTo(other.Record.Id);
            });
            return new JoinedAction {
                Kinds = kinds,
                Records = records.ConvertAll(delegate(JoinedRecord joined) { return (object)joined.Record; }).ToArray(),
                Traces = records.ConvertAll(delegate(JoinedRecord joined) { return joined.Trace; }).ToArray(),
                JoinRules = joinRules.ToArray(), Caveats = caveats.ToArray(), PlacedTicks = placedTicks
            };
        }

        // The occurrences' kinds of action, each once, with no narrower kind among
        // them, by Place.
        private string[] FindNarrowestKinds(List<Occurrence> occurrences) {
            HashSet<string> broaderThanOne = new HashSet<string>();
            foreach (Occurrence occurrence in occurrences) {
                List<string> withBroader = new List<string> { occurrence.Action };
                DetailTables.AddBroaderActions(withBroader, broaderActions);
                for (int i = 1; i < withBroader.Count; i++) { broaderThanOne.Add(withBroader[i]); }
            }
            List<string> narrowest = new List<string>();
            foreach (Occurrence occurrence in occurrences) {
                if (!broaderThanOne.Contains(occurrence.Action) && !narrowest.Contains(occurrence.Action)) { narrowest.Add(occurrence.Action); }
            }
            string[] kinds = narrowest.ToArray();
            Array.Sort(Array.ConvertAll(kinds, delegate(string kind) { return placeOfAction[kind]; }), kinds);
            return kinds;
        }

        // The row, with every caveat that rests on its records; those on its time
        // are RowTimes.cs's.
        private Row MakeRow(JoinedAction action, Dictionary<int, List<Hashtable>> repeats) {
            Row row = new Row { Actions = action.Kinds, Records = action.Records, Traces = action.Traces };
            if (action.JoinRules.Length > 0) { row.JoinRules = action.JoinRules; }
            foreach (string caveat in action.Caveats) { RowCaveats.Add(row, caveat); }
            foreach (object given in action.Records) {
                KeptRecord record = RowTimes.ReadRecord(given);
                List<string> ofApart;
                if (caveatsOfApart.TryGetValue(record.Id, out ofApart)) { foreach (string caveat in ofApart) { RowCaveats.Add(row, caveat); } }
                if (record.Caveat.Length > 0) { RowCaveats.Add(row, record.Caveat); }
                // The tool's word, not noctuary's own.
                if (!PowerShellValue.IsSame(record.Recovered, "")) { RowCaveats.Add(row, "record: recovered (" + record.Recovered + ")"); }
                List<Hashtable> files;
                if (!repeats.TryGetValue(record.Id, out files)) { continue; }
                foreach (Hashtable file in files) { RowCaveats.Add(row, "record: may repeat a record of " + PowerShellValue.ReadText(file["InputPath"])); }
            }
            return row;
        }
    }
}
