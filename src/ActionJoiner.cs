// SPDX-License-Identifier: 0BSD
// Copyright (C) 2026 by outis
//
// From event records to the occurrences of one kind of action (ADR 0012): the
// records it wrote, tied by $JoinRules alone. Where a tie is in doubt none is
// made, and the record left apart is listed. Which two records a rule ties is
// RecordPairing.cs's; whose a record is, where several would take it, is decided
// here. The kinds of record seed in the action's seed order. For each:
//   1. Each of its records not yet in an occurrence starts one; those that an
//      identifier ties are one, the earliest its seed.
//   2. A rule by time or shared values ties to the seed alone, one record of
//      each kind at most. So a Prefetch run near a start's Sysmon 1 but too far
//      from its 4688, the seed, has a row of its own: accepted, as the two events
//      are nearly always milliseconds apart. A kind that only adds to the action
//      is otherwise where its one rule ties it to a kind that seeds after
//      another, as the start of a scheduled task's process (129) to the action's
//      start (200): it ties to that record, the seed or not.
//   3. A rule by an identifier, or by the last record before one in its log,
//      ties to any member, until none adds more.
// A record several would take goes to the nearest.
namespace Noctuary.Helpers {
    using System;
    using System.Collections.Generic;

    internal sealed class ActionJoiner {
        // The records an identifier ties to each other, by one rule.
        private sealed class SeedTie {
            public List<KeptRecord> Records = new List<KeptRecord>();
            public PairingRule Rule;
        }

        // The record nearest to one asked about, null for none.
        private struct NearestPartner {
            public KeptRecord Record;
            public long Distance;
        }

        private readonly JoinSettings settings;
        private readonly OccurrenceBuilder builder;
        private readonly List<PairingRule> memberRules = new List<PairingRule>(); // those that tie to any member
        private readonly List<PairingRule> seedRules = new List<PairingRule>();
        private readonly Dictionary<string, List<KeptRecord>> recordsOfKind = new Dictionary<string, List<KeptRecord>>();
        private readonly HashSet<string> kindsToSeed = new HashSet<string>(); // whose records may still be free
        private readonly Dictionary<string, HashSet<int>> withoutSoleLeft = new Dictionary<string, HashSet<int>>(); // FindWithoutSoleLeft's answers by the rule's name

        private ActionJoiner(List<PairingRule> rules, List<ActionTrace> seedOrder, JoinSettings settings) {
            this.settings = settings;
            builder = new OccurrenceBuilder(settings);
            foreach (PairingRule rule in rules) {
                builder.RuleCounts[rule.Name] = 0;
                bool tiesMember = rule.IsByIdentifier || rule.TakesLast || IsOnlyTieToLaterSeed(rule.LeftKind, rule.RightKind, rules, seedOrder) ||
                    IsOnlyTieToLaterSeed(rule.RightKind, rule.LeftKind, rules, seedOrder);
                (tiesMember ? memberRules : seedRules).Add(rule);
            }
        }

        // Whether kind only adds to the action and one rule alone ties it, to a kind
        // that seeds after another: tied to the seed alone, it would seldom be in a row.
        private static bool IsOnlyTieToLaterSeed(string kind, string otherKind, List<PairingRule> rules, List<ActionTrace> seedOrder) {
            int place = seedOrder.FindIndex(delegate(ActionTrace trace) { return trace.RecordKind == otherKind; });
            ActionTrace own = seedOrder.Find(delegate(ActionTrace trace) { return trace.RecordKind == kind; });
            return place > 0 && own != null && PowerShellValue.ReadText(PowerShellValue.ReadTable(own.Row)["Part"]) == "complementary" &&
                rules.FindAll(delegate(PairingRule rule) { return rule.LeftKind == kind || rule.RightKind == kind; }).Count == 1;
        }

        // seedOrder: the action's traces in the order their kinds seed.
        // recordsOf: the records of a kind the action may take. writtenAt: the
        // action's rows of $WrittenAt. laterOccurrences: the occurrences of the
        // actions those name, as far as there are any.
        public static JoinedAction Join(string action, List<ActionTrace> seedOrder, List<PairingRule> rules, Func<string, List<KeptRecord>> recordsOf,
                List<WrittenAtRow> writtenAt, Dictionary<string, List<Occurrence>> laterOccurrences, JoinSettings settings) {
            ActionJoiner joiner = new ActionJoiner(rules, seedOrder, settings);
            List<Occurrence> occurrences = joiner.MakeOccurrences(action, seedOrder, recordsOf);
            OccurrenceBuilder.Complete(occurrences);
            foreach (WrittenAtRow row in writtenAt) {
                List<Occurrence> later;
                if (!laterOccurrences.TryGetValue(row.LaterAction, out later)) { later = null; }
                joiner.PlaceBeforeLaterAction(occurrences, row, later);
            }
            OccurrenceBuilder.PutInOrder(occurrences);
            return new JoinedAction {
                Occurrences = occurrences, RuleCounts = joiner.builder.RuleCounts, Undetermined = joiner.builder.Undetermined, Ambiguous = joiner.builder.Ambiguous
            };
        }

        private List<Occurrence> MakeOccurrences(string action, List<ActionTrace> seedOrder, Func<string, List<KeptRecord>> recordsOf) {
            foreach (ActionTrace trace in seedOrder) {
                List<KeptRecord> ofKind = recordsOf(trace.RecordKind);
                foreach (KeptRecord record in ofKind) { if (!builder.TraceOf.ContainsKey(record.Id)) { builder.TraceOf.Add(record.Id, trace.Row); } }
                recordsOfKind[trace.RecordKind] = ofKind;
                kindsToSeed.Add(trace.RecordKind);
            }
            List<Occurrence> occurrences = new List<Occurrence>();
            foreach (ActionTrace trace in seedOrder) {
                kindsToSeed.Remove(trace.RecordKind);
                List<KeptRecord> members = recordsOfKind[trace.RecordKind].FindAll(delegate(KeptRecord record) { return !builder.OccurrenceOf.ContainsKey(record.Id); });
                if (members.Count == 0) { continue; }
                List<KeptRecord> seeds = StartOccurrences(action, trace, members, occurrences);
                List<JoinClaim> claims = builder.SelectNearestOfSeed(FindClaims(seeds, seedRules));
                members.AddRange(AddClaimed(claims));
                while (members.Count > 0) { members = AddClaimed(FindClaims(members, memberRules)); }
            }
            return occurrences;
        }

        // An occurrence for each of these records of one kind, or for each group of
        // them an identifier ties: the seeds.
        private List<KeptRecord> StartOccurrences(string action, ActionTrace trace, List<KeptRecord> members, List<Occurrence> occurrences) {
            Dictionary<int, SeedTie> ties = FindSeedTies(members, trace.RecordKind);
            List<KeptRecord> seeds = new List<KeptRecord>();
            foreach (KeptRecord record in members) {
                if (builder.OccurrenceOf.ContainsKey(record.Id)) { continue; }
                Occurrence occurrence = builder.Start(action, record, trace.Row);
                occurrences.Add(occurrence);
                seeds.Add(record);
                SeedTie tie;
                if (!ties.TryGetValue(record.Id, out tie)) { continue; }
                foreach (KeptRecord other in tie.Records) { if (other.Id != record.Id) { builder.Add(occurrence, other, tie.Rule); } }
            }
            return seeds;
        }

        // The records of one kind that an identifier ties to each other, by the Id
        // of each. Two fields, such as a linked pair of logons: a tie only where each
        // is the other's nearest, so that it is the same whichever seeds. One field
        // compared with itself, at any distance and in any order, such as a report's
        // ID: every record of the same value.
        private Dictionary<int, SeedTie> FindSeedTies(List<KeptRecord> records, string recordKind) {
            Dictionary<int, SeedTie> ties = new Dictionary<int, SeedTie>();
            foreach (PairingRule rule in memberRules) {
                if (rule.LeftKind != recordKind || rule.RightKind != recordKind) { continue; }
                if (rule.TiesAllOfOneValue) {
                    string[] keys = settings.Pairing.ReadKeys(records, true, rule, false, settings.Progress.Stop);
                    Dictionary<string, SeedTie> tieOfKey = new Dictionary<string, SeedTie>();
                    for (int i = 0; i < keys.Length; i++) {
                        if (keys[i] == null) { continue; }
                        SeedTie tie;
                        if (!tieOfKey.TryGetValue(keys[i], out tie)) { tie = new SeedTie { Rule = rule }; tieOfKey.Add(keys[i], tie); }
                        tie.Records.Add(records[i]);
                        ties[records[i].Id] = tie;
                    }
                    continue;
                }
                NearestPartner[] partners = FindNearestPartners(records, records, rule, true);
                Dictionary<int, KeptRecord> partnerOf = new Dictionary<int, KeptRecord>();
                for (int i = 0; i < partners.Length; i++) { if (partners[i].Record != null) { partnerOf[records[i].Id] = partners[i].Record; } }
                foreach (KeyValuePair<int, KeptRecord> pair in partnerOf) {
                    KeptRecord back;
                    if (!partnerOf.TryGetValue(pair.Value.Id, out back) || back.Id != pair.Key) { continue; }
                    SeedTie tie = new SeedTie { Rule = rule };
                    tie.Records.Add(pair.Value);
                    ties[pair.Key] = tie;
                }
            }
            return ties;
        }

        // What the rules would add to the occurrences these members are in, only of
        // records in no occurrence and not left apart. A rule that ties every record
        // is asked the other way round, each free record for its nearest member,
        // which finds the same records and the distance of each.
        private List<JoinClaim> FindClaims(List<KeptRecord> members, List<PairingRule> rules) {
            List<JoinClaim> claims = new List<JoinClaim>();
            foreach (PairingRule rule in rules) {
                AddClaims(claims, members, rule, true);
                // One that holds both ways is asked on both sides at once; one with
                // TakesLast by the right records alone.
                if (!rule.BothWays && !rule.TakesLast) { AddClaims(claims, members, rule, false); }
            }
            return claims;
        }

        private void AddClaims(List<JoinClaim> claims, List<KeptRecord> members, PairingRule rule, bool membersLeft) {
            string memberKind = membersLeft ? rule.LeftKind : rule.RightKind;
            string otherKind = membersLeft ? rule.RightKind : rule.LeftKind;
            // A kind not to seed any more has every record in an occurrence.
            if (!kindsToSeed.Contains(otherKind)) { return; }
            List<KeptRecord> ofKind = members.FindAll(delegate(KeptRecord member) { return Array.IndexOf(member.Kinds, memberKind) >= 0; });
            if (ofKind.Count == 0) { return; }
            bool membersAsk = rule.TakesNearest;
            List<KeptRecord> askers = membersAsk ? ofKind : recordsOfKind[otherKind].FindAll(builder.IsFree);
            // Which left record is the last one, only all of them tell.
            List<KeptRecord> candidates = membersAsk ? recordsOfKind[otherKind] : rule.TakesLast ? recordsOfKind[memberKind] : ofKind;
            NearestPartner[] partners = FindNearestPartners(askers, candidates, rule, membersAsk == membersLeft);
            for (int i = 0; i < partners.Length; i++) {
                if (partners[i].Record == null) { continue; }
                KeptRecord member = membersAsk ? askers[i] : partners[i].Record;
                KeptRecord record = membersAsk ? partners[i].Record : askers[i];
                Occurrence occurrence;
                if (!builder.IsFree(record) || !builder.OccurrenceOf.TryGetValue(member.Id, out occurrence)) { continue; }
                claims.Add(new JoinClaim {
                    Occurrence = occurrence, Record = record, RecordId = record.Id, Distance = partners[i].Distance, Rule = rule,
                    SeedAndKind = ((KeptRecord)occurrence.Records[0]).Id + "|" + otherKind,
                    Open = IsOpen(member, record, rule, membersLeft)
                });
            }
        }

        // Whether the distance of a tie is open. Of one in no boot, or by a rule of
        // one field, it is by the times as written, so it is known, and so it is where
        // DistanceAsWritten gives it; and a clock never set gives every time one place.
        private bool IsOpen(KeptRecord member, KeptRecord record, PairingRule rule, bool membersLeft) {
            if (!settings.Pairing.TimePlaces.ClockWasSet || rule.IsOfOneField || (rule.SameBoot && record.BootSpan == -1)) { return false; }
            if (settings.Pairing.DistanceAsWritten(rule, membersLeft ? member : record, membersLeft ? record : member) >= 0) { return false; }
            return settings.Pairing.TimePlaces.Of(member, membersLeft ? rule.LeftTime : rule.RightTime).Length > 1 ||
                settings.Pairing.TimePlaces.Of(record, membersLeft ? rule.RightTime : rule.LeftTime).Length > 1;
        }

        // Puts each claimed record in the occurrence nearest to it: the records added.
        private List<KeptRecord> AddClaimed(List<JoinClaim> claims) {
            List<KeptRecord> added = new List<KeptRecord>();
            foreach (JoinClaim claim in builder.SelectNearestOfRecord(claims)) {
                builder.Add(claim.Occurrence, claim.Record, claim.Rule);
                added.Add(claim.Record);
            }
            return added;
        }

        // For each asker, on its side of the rule, the nearest of the candidates it
        // ties. One whose partner is in doubt has none, and is left apart: ambiguous
        // where two records are equally near, else undetermined. By a value that
        // one act alone has, one whose partners are all of one occurrence is that
        // one's, whichever of them is the nearest. Of a rule with SoleCandidate,
        // a right record that several left ones could be tied to has none either.
        private NearestPartner[] FindNearestPartners(List<KeptRecord> askers, List<KeptRecord> candidates, PairingRule rule, bool askersLeft) {
            HashSet<int> without = rule.SoleCandidate ? FindWithoutSoleLeft(rule) : new HashSet<int>();
            List<KeptRecord> allowed = candidates;
            if (askersLeft && without.Count > 0) { allowed = candidates.FindAll(delegate(KeptRecord candidate) { return !without.Contains(candidate.Id); }); }
            PairedRecords paired = rule.BothWays ? PairBothWays(askers, allowed, rule) : Pair(askers, allowed, rule, askersLeft, true);
            NearestPartner[] partners = new NearestPartner[askers.Count];
            List<KeptRecord> inDoubt = new List<KeptRecord>();
            List<int> placesInDoubt = new List<int>(); // beside each its place among the askers
            for (int i = 0; i < partners.Length; i++) {
                if (!askersLeft && without.Contains(askers[i].Id)) { continue; }
                if (paired.Undetermined[i]) { inDoubt.Add(askers[i]); placesInDoubt.Add(i); }
                else if (paired.Partners[i] != null) { partners[i] = new NearestPartner { Record = paired.Partners[i][0], Distance = paired.Distances[i] }; }
            }
            if (inDoubt.Count > 0) {
                // Asked for every partner, only what cannot be told is undetermined.
                PairedRecords every = Pair(inDoubt, allowed, rule, askersLeft, false);
                for (int i = 0; i < inDoubt.Count; i++) {
                    if (!rule.IsByValueOfOneAct || every.Undetermined[i] || !builder.AreOfOneOccurrence(every.Partners[i])) {
                        builder.LeaveApart(inDoubt[i], rule, !every.Undetermined[i]);
                        continue;
                    }
                    PairedRecords one = Pair(inDoubt.GetRange(i, 1), every.Partners[i].GetRange(0, 1), rule, askersLeft, true);
                    partners[placesInDoubt[i]] = new NearestPartner { Record = one.Partners[0][0], Distance = one.Distances[0] };
                }
            }
            return partners;
        }

        private PairedRecords Pair(List<KeptRecord> seeds, List<KeptRecord> candidates, PairingRule rule, bool seedsLeft, bool takesNearest) {
            return settings.Pairing.Find(seeds, candidates, rule, seedsLeft, takesNearest, settings.UnknownBootSeconds, settings.Progress.Stop);
        }

        // The Ids of the right records of a rule with SoleCandidate that it ties to
        // nothing. The rule allows two left records or more for them, one in an
        // occurrence already among them, or whether it allows one cannot be told.
        // Each is left apart and listed, once for the rule.
        private HashSet<int> FindWithoutSoleLeft(PairingRule rule) {
            HashSet<int> ids;
            if (withoutSoleLeft.TryGetValue(rule.Name, out ids)) { return ids; }
            ids = new HashSet<int>();
            withoutSoleLeft.Add(rule.Name, ids);
            List<KeptRecord> rights = recordsOfKind[rule.RightKind];
            PairedRecords every = Pair(rights, recordsOfKind[rule.LeftKind], rule, false, false);
            for (int i = 0; i < rights.Count; i++) {
                bool isSeveral = every.Partners[i] != null && every.Partners[i].Count > 1;
                if (!isSeveral && !every.Undetermined[i]) { continue; }
                ids.Add(rights[i].Id);
                if (isSeveral) { builder.LeaveApart(rights[i], rule, true, "more than one record it may belong to"); } else { builder.LeaveApart(rights[i], rule, false); }
            }
            return ids;
        }

        // The nearest candidate each asker is tied to on both sides of a rule with
        // BothWays. One nearer that is tied on one side alone is no partner, and
        // hides none.
        private PairedRecords PairBothWays(List<KeptRecord> askers, List<KeptRecord> candidates, PairingRule rule) {
            PairedRecords onLeft = Pair(askers, candidates, rule, true, false);
            PairedRecords onRight = Pair(askers, candidates, rule, false, false);
            PairedRecords paired = new PairedRecords(askers.Count);
            for (int i = 0; i < askers.Count; i++) {
                List<KeptRecord> lefts = onLeft.Partners[i];
                List<KeptRecord> rights = onRight.Partners[i];
                if ((lefts == null && !onLeft.Undetermined[i]) || (rights == null && !onRight.Undetermined[i])) { continue; }
                if (onLeft.Undetermined[i] || onRight.Undetermined[i]) { paired.Undetermined[i] = true; continue; }
                List<KeptRecord> onBoth = lefts.FindAll(rights.Contains);
                if (onBoth.Count == 0) { continue; }
                if (lefts.Count == 1) {
                    paired.Partners[i] = onBoth;
                    paired.Distances[i] = onLeft.Distances[i];
                    continue;
                }
                // IDs used again within a boot, so seldom enough to ask one by one.
                PairedRecords nearest = Pair(askers.GetRange(i, 1), onBoth, rule, true, true);
                paired.Partners[i] = nearest.Partners[0];
                paired.Distances[i] = nearest.Distances[0];
                paired.Undetermined[i] = nearest.Undetermined[0];
            }
            return paired;
        }

        // Places each occurrence whose seed is written only at a later action just
        // before the one it was written at, the nearest before its earliest record
        // within the window; -1 where there is none, or the clock's steps leave open
        // which.
        private void PlaceBeforeLaterAction(List<Occurrence> occurrences, WrittenAtRow row, List<Occurrence> laterOccurrences) {
            List<Occurrence> placed = occurrences.FindAll(delegate(Occurrence occurrence) { return RowTimes.ReadTrace(occurrence.Traces[0], "RecordKind") == row.RecordKind; });
            foreach (Occurrence occurrence in placed) {
                occurrence.WrittenLater = true;
                occurrence.OrderTicks = -1;
            }
            if (placed.Count == 0 || laterOccurrences == null) { return; }
            Dictionary<int, long> placeOf = new Dictionary<int, long>(); // a later action's earliest record's Id to the action's place
            List<KeptRecord> candidates = new List<KeptRecord>();
            foreach (Occurrence later in laterOccurrences) {
                KeptRecord record = EarliestRecordOf(later);
                candidates.Add(record);
                placeOf[record.Id] = EarliestPlaceOf(later);
            }
            // A tie by time alone.
            PairingRule rule = new PairingRule {
                Name = "written at a later action", LeftTime = "TimeCreated", RightTime = "TimeCreated", Compare = "none", Order = "right first",
                TakesNearest = true, WindowTicks = row.WindowTicks
            };
            PairedRecords paired = settings.Pairing.Find(placed.ConvertAll<KeptRecord>(EarliestRecordOf), candidates, rule, true, true, -1, settings.Progress.Stop);
            for (int i = 0; i < placed.Count; i++) {
                if (paired.Partners[i] != null) { placed[i].OrderTicks = placeOf[paired.Partners[i][0].Id] - 1; }
            }
        }

        // The record an occurrence was first written by: the first of its records
        // with the smallest OrderTicks; one with no time only where all are.
        private static KeptRecord EarliestRecordOf(Occurrence occurrence) {
            KeptRecord earliest = null;
            foreach (KeptRecord record in occurrence.Records) {
                if (earliest == null || (record.OrderTicks != -1 && (earliest.OrderTicks == -1 || record.OrderTicks < earliest.OrderTicks))) { earliest = record; }
            }
            return earliest;
        }

        // The first place an action's records give it: by when one was written, or by
        // the field that dates one, such as a start's own time, which lies before its
        // record was written.
        private long EarliestPlaceOf(Occurrence occurrence) {
            long earliest = occurrence.OrderTicks;
            for (int i = 0; i < occurrence.Records.Length; i++) {
                KeptRecord record = (KeptRecord)occurrence.Records[i];
                string field = RowTimes.ReadTrace(occurrence.Traces[i], "TimeField");
                if (field == "" || field == record.TimeField) { continue; }
                foreach (long place in settings.Pairing.TimePlaces.Of(record, field)) { earliest = Math.Min(earliest, place); }
            }
            return earliest;
        }
    }
}
