// SPDX-License-Identifier: 0BSD
// Copyright (C) 2026 by outis
//
// What the steps from records to occurrences share while they are at one kind of
// action (ActionJoiner.cs) or at the records of several (EitherActionJoiner.cs):
// which occurrence each record is in, by which rules, and which are left apart.
namespace Noctuary.Helpers {
    using System;
    using System.Collections;
    using System.Collections.Generic;
    using System.Threading;

    // What every kind of action is joined with.
    internal sealed class JoinSettings {
        public RecordPairing Pairing;
        public string Release;          // the host's, "" where not known
        public int UnknownBootSeconds;  // $UnknownBootSeconds
        public JoinProgress Progress;
    }

    // How far the step is, and whether it is to stop: a record is done once it is
    // in an occurrence of any action, however many take it, or, with none to take
    // it, once the step is.
    internal sealed class JoinProgress {
        private const int RecordsBetweenChecks = 1000;
        private readonly long[] counts; // the records done and their number
        private readonly HashSet<int> done = new HashSet<int>();
        public readonly CancellationToken Stop;

        public JoinProgress(long[] counts, CancellationToken stop) { this.counts = counts; Stop = stop; }

        public void Add(KeptRecord record) {
            if (!done.Add(record.Id) || done.Count % RecordsBetweenChecks != 0) { return; }
            Interlocked.Add(ref counts[0], RecordsBetweenChecks);
            Stop.ThrowIfCancellationRequested();
        }

        public void Finish() { Interlocked.Exchange(ref counts[0], counts[1]); }
    }

    // What a rule would add to an occurrence.
    internal sealed class JoinClaim {
        public Occurrence Occurrence;
        public KeptRecord Record;
        public int RecordId;        // the record's, or that of the first one of those it stands for
        public string SeedAndKind;  // the occurrence's seed and the kind of record it would take
        public long Distance;
        public bool Open;           // a time the rule compares, of either record, has more than one place, so that Distance is the least it can be
        public PairingRule Rule;
    }

    // The occurrences of one kind of action, with what tied them.
    internal sealed class JoinedAction {
        public List<Occurrence> Occurrences;
        public Dictionary<string, int> RuleCounts;  // each rule of the action to the ties it made, 0 where none
        public List<object> Undetermined;           // the records left apart: Hashtable, Record, Rule and Why
        public List<object> Ambiguous;

        public List<object> ShownOccurrences() {
            List<object> shown = new List<object>();
            foreach (Occurrence occurrence in Occurrences) { if (occurrence.Shown) { shown.Add(occurrence); } }
            return shown;
        }
    }

    internal sealed class OccurrenceBuilder {
        public readonly Dictionary<int, object> TraceOf = new Dictionary<int, object>();             // a record's Id to its row of $ActionTraces
        public readonly Dictionary<int, Occurrence> OccurrenceOf = new Dictionary<int, Occurrence>(); // a record's Id to the occurrence it is in
        public readonly HashSet<int> LeftApart = new HashSet<int>();                                 // the Ids of records in doubt: tied to none
        public readonly Dictionary<string, int> RuleCounts = new Dictionary<string, int>();
        public readonly List<object> Undetermined = new List<object>();
        public readonly List<object> Ambiguous = new List<object>();
        private readonly JoinSettings settings;

        public OccurrenceBuilder(JoinSettings settings) { this.settings = settings; }

        public bool IsFree(KeptRecord record) { return !OccurrenceOf.ContainsKey(record.Id) && !LeftApart.Contains(record.Id); }

        public bool AreOfOneOccurrence(List<KeptRecord> records) {
            Occurrence first;
            if (!OccurrenceOf.TryGetValue(records[0].Id, out first)) { return false; }
            return records.TrueForAll(delegate(KeptRecord record) {
                Occurrence occurrence;
                return OccurrenceOf.TryGetValue(record.Id, out occurrence) && occurrence == first;
            });
        }

        // An occurrence of one record, its seed.
        public Occurrence Start(string action, KeptRecord record, object trace) {
            Occurrence occurrence = new Occurrence { Action = action, Records = new object[] { record }, Traces = new object[] { trace } };
            Take(occurrence, record);
            return occurrence;
        }

        private void Take(Occurrence occurrence, KeptRecord record) {
            OccurrenceOf[record.Id] = occurrence;
            settings.Progress.Add(record);
        }

        // Puts one record in an occurrence by one rule, with the caveats that rule
        // brings, once a rule.
        public void Add(Occurrence occurrence, KeptRecord record, PairingRule rule) {
            occurrence.Records = Append(occurrence.Records, record);
            occurrence.Traces = Append(occurrence.Traces, TraceOf[record.Id]);
            Take(occurrence, record);
            RuleCounts[rule.Name]++;
            if (Array.IndexOf(occurrence.JoinRules, rule.Name) >= 0) { return; }
            occurrence.JoinRules = Append(occurrence.JoinRules, rule.Name);
            if (rule.IsCandidate) { occurrence.Caveats = Append(occurrence.Caveats, "join: rests on an identifier not known to be unique (" + rule.Name + ")"); }
            if (rule.ShownOn.Length > 0 && Array.IndexOf(rule.ShownOn, settings.Release) < 0) {
                occurrence.Caveats = Append(occurrence.Caveats, "join: not shown on this release (" + rule.Name + ")");
            }
        }

        private static T[] Append<T>(T[] list, T one) {
            T[] longer = new T[list.Length + 1];
            Array.Copy(list, longer, list.Length);
            longer[list.Length] = one;
            return longer;
        }

        // Lists a record in doubt, once a rule, and keeps it from any later tie.
        public void LeaveApart(KeptRecord record, PairingRule rule, bool isAmbiguous) {
            LeaveApart(record, rule, isAmbiguous, isAmbiguous ? "two records equally near" : "its order or distance cannot be told");
        }
        public void LeaveApart(KeptRecord record, PairingRule rule, bool isAmbiguous, string why) {
            LeftApart.Add(record.Id);
            Hashtable entry = new Hashtable(StringComparer.OrdinalIgnoreCase);
            entry["Record"] = record;
            entry["Rule"] = rule.Name;
            entry["Why"] = why;
            (isAmbiguous ? Ambiguous : Undetermined).Add(entry);
        }

        // The one record of each kind that a seed ties, and the one occurrence each
        // record goes to: SelectNearest's two ways.
        public List<JoinClaim> SelectNearestOfSeed(List<JoinClaim> claims) {
            return SelectNearest(claims, delegate(JoinClaim claim) { return claim.SeedAndKind; }, delegate(JoinClaim claim) { return (KeptRecord)claim.Occurrence.Records[0]; });
        }
        public List<JoinClaim> SelectNearestOfRecord(List<JoinClaim> claims) {
            return SelectNearest(claims, delegate(JoinClaim claim) { return claim.RecordId; }, delegate(JoinClaim claim) { return claim.Record; });
        }

        // Of the claims alike in their key, the nearest. Where two are equally near,
        // none: the seed, or the record, is ambiguous. Nor where the nearest is Open
        // and has a rival: that one may be the nearer, so it is undetermined. The
        // claim that lost gets nothing else in its place.
        private List<JoinClaim> SelectNearest<T>(List<JoinClaim> claims, Func<JoinClaim, T> keyOf, Func<JoinClaim, KeptRecord> inDoubt) {
            Dictionary<T, JoinClaim> nearest = new Dictionary<T, JoinClaim>();
            HashSet<T> equal = new HashSet<T>();
            HashSet<T> withRival = new HashSet<T>();
            List<T> keys = new List<T>();
            foreach (JoinClaim claim in claims) {
                T key = keyOf(claim);
                JoinClaim other;
                if (!nearest.TryGetValue(key, out other)) {
                    keys.Add(key);
                    nearest.Add(key, claim);
                    continue;
                }
                // Two rules, or two members, can claim one record for one occurrence.
                bool isSame = claim.RecordId == other.RecordId && ReferenceEquals(claim.Occurrence, other.Occurrence);
                if (!isSame) { withRival.Add(key); }
                if (claim.Distance < other.Distance) {
                    nearest[key] = claim;
                    equal.Remove(key);
                } else if (claim.Distance == other.Distance && !isSame) {
                    equal.Add(key);
                }
            }
            List<JoinClaim> selected = new List<JoinClaim>();
            foreach (T key in keys) {
                JoinClaim claim = nearest[key];
                bool isOpen = claim.Open && withRival.Contains(key);
                if (!isOpen && !equal.Contains(key)) { selected.Add(claim); continue; }
                LeaveApart(inDoubt(claim), claim.Rule, !isOpen);
            }
            return selected;
        }

        // Once the occurrences have all their records: puts those after the seed in
        // order, the foundational first, each part by OrderTicks, then Id, and says
        // whether each is shown and where it is placed.
        public static void Complete(List<Occurrence> occurrences) {
            foreach (Occurrence occurrence in occurrences) {
                if (occurrence.Records.Length > 2) { PutRecordsInOrder(occurrence); }
                foreach (object trace in occurrence.Traces) { if (IsFoundational(trace)) { occurrence.Shown = true; } }
                foreach (KeptRecord record in occurrence.Records) {
                    if (record.OrderTicks != -1 && (occurrence.OrderTicks == -1 || record.OrderTicks < occurrence.OrderTicks)) { occurrence.OrderTicks = record.OrderTicks; }
                }
            }
        }

        private static bool IsFoundational(object trace) { return RowTimes.ReadTrace(trace, "Part") == "foundational"; }

        private static void PutRecordsInOrder(Occurrence occurrence) {
            object[] records = (object[])occurrence.Records.Clone();
            object[] traces = (object[])occurrence.Traces.Clone();
            int[] order = new int[records.Length - 1]; // the places after the seed's
            for (int i = 0; i < order.Length; i++) { order[i] = i + 1; }
            Array.Sort(order, delegate(int one, int other) {
                int byPart = IsFoundational(traces[other]).CompareTo(IsFoundational(traces[one]));
                if (byPart != 0) { return byPart; }
                KeptRecord oneRecord = (KeptRecord)records[one];
                KeptRecord otherRecord = (KeptRecord)records[other];
                int byPlace = oneRecord.OrderTicks.CompareTo(otherRecord.OrderTicks);
                return byPlace != 0 ? byPlace : oneRecord.Id.CompareTo(otherRecord.Id);
            });
            object[] sortedRecords = (object[])records.Clone();
            object[] sortedTraces = (object[])traces.Clone();
            for (int i = 0; i < order.Length; i++) {
                sortedRecords[i + 1] = records[order[i]];
                sortedTraces[i + 1] = traces[order[i]];
            }
            occurrence.Records = sortedRecords;
            occurrence.Traces = sortedTraces;
        }

        // By OrderTicks, then their seeds' Id. Those that are by OrderTicks as they
        // are stay so, those of one place in the order they were found.
        public static void PutInOrder(List<Occurrence> occurrences) {
            bool isInOrder = true;
            for (int i = 1; i < occurrences.Count && isInOrder; i++) { isInOrder = occurrences[i].OrderTicks >= occurrences[i - 1].OrderTicks; }
            if (isInOrder) { return; }
            occurrences.Sort(delegate(Occurrence one, Occurrence other) {
                int byPlace = one.OrderTicks.CompareTo(other.OrderTicks);
                return byPlace != 0 ? byPlace : ((KeptRecord)one.Records[0]).Id.CompareTo(((KeptRecord)other.Records[0]).Id);
            });
        }
    }
}
