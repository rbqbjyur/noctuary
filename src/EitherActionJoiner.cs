// SPDX-License-Identifier: 0BSD
// Copyright (C) 2026 by outis
//
// Which action a record is of, where its kind is at several without saying
// which ($EitherActionRecords). The occurrences of those Actions are made
// without any such record; the records of the kinds with one Otherwise are
// joined with one another as that action, and each occurrence of it then chooses
// among those of Actions as a whole. One in none stays as it is.
namespace Noctuary.Helpers {
    using System;
    using System.Collections;
    using System.Collections.Generic;

    // A row of $EitherActionRecords.
    internal sealed class EitherActionRow {
        public string RecordKind;
        public string[] Actions;
        public string Otherwise;
    }

    internal sealed class EitherActionJoiner {
        private readonly JoinSettings settings;
        private readonly Dictionary<string, List<ActionTrace>> traces; // by action
        private readonly Dictionary<string, List<PairingRule>> rules;  // by action
        private readonly Dictionary<string, JoinedAction> joined;      // the actions made so far
        private readonly string otherwise;
        private readonly OccurrenceBuilder builder;
        private readonly Dictionary<int, Occurrence> choosing = new Dictionary<int, Occurrence>(); // a record's Id to the occurrence of Otherwise it is in
        private readonly Dictionary<string, ActionTrace> traceOf = new Dictionary<string, ActionTrace>(); // by kind of record and action

        private EitherActionJoiner(string otherwise, Dictionary<string, JoinedAction> joined, Dictionary<string, List<ActionTrace>> traces,
                Dictionary<string, List<PairingRule>> rules, JoinSettings settings) {
            this.otherwise = otherwise;
            this.joined = joined;
            this.traces = traces;
            this.rules = rules;
            this.settings = settings;
            builder = new OccurrenceBuilder(settings);
            foreach (Occurrence occurrence in joined[otherwise].Occurrences) { foreach (KeptRecord record in occurrence.Records) { choosing[record.Id] = occurrence; } }
        }

        // Puts each occurrence of Otherwise, which the rows have in common, in the
        // one it chooses of the occurrences of their Actions, and takes it out of its
        // own; those left apart are listed with Otherwise. One chooses, of all those
        // that a rule by time or shared values ties any of its records to, the
        // nearest; equally near to two, neither. One that several choose keeps the
        // nearest. The kinds are on the right side of their rules. joined: as made
        // without these kinds, bar Otherwise. recordsOf: every record of a kind.
        public static void Join(List<EitherActionRow> rows, Dictionary<string, JoinedAction> joined, Func<string, List<KeptRecord>> recordsOf,
                Dictionary<string, List<ActionTrace>> traces, Dictionary<string, List<PairingRule>> rules, JoinSettings settings) {
            EitherActionJoiner joiner = new EitherActionJoiner(rows[0].Otherwise, joined, traces, rules, settings);
            List<PairingRule> rowRules = new List<PairingRule>();
            List<JoinClaim> claims = new List<JoinClaim>();
            foreach (EitherActionRow row in rows) { claims.AddRange(joiner.FindClaims(row, recordsOf(row.RecordKind), rowRules)); }
            joiner.TakeChosen(joiner.ClaimsOfWholeOccurrences(claims));
            foreach (string action in rows[0].Actions) { OccurrenceBuilder.PutInOrder(joined[action].Occurrences); }
            foreach (PairingRule rule in rowRules) { joined[rule.Action].RuleCounts[rule.Name] = joiner.builder.RuleCounts[rule.Name]; }
            joined[joiner.otherwise].Undetermined.AddRange(joiner.builder.Undetermined);
            joined[joiner.otherwise].Ambiguous.AddRange(joiner.builder.Ambiguous);
        }

        // Every tie of one kind's records to an occurrence of the row's Actions. An
        // occurrence stands where any of its event records does, one with no event
        // where its seed does; one that names another account its program ran as is
        // none of the record's.
        private List<JoinClaim> FindClaims(EitherActionRow row, List<KeptRecord> records, List<PairingRule> rowRules) {
            List<PairingRule> ofKind = new List<PairingRule>();
            foreach (string action in row.Actions) {
                foreach (ActionTrace trace in TableOf(traces, action)) { if (trace.RecordKind == row.RecordKind) { traceOf[row.RecordKind + "\n" + action] = trace; } }
                foreach (PairingRule rule in TableOf(rules, action)) {
                    if (rule.IsByIdentifier || (rule.LeftKind != row.RecordKind && rule.RightKind != row.RecordKind)) { continue; }
                    ofKind.Add(rule);
                    builder.RuleCounts[rule.Name] = 0;
                }
            }
            rowRules.AddRange(ofKind);

            List<KeptRecord> members = new List<KeptRecord>();
            Dictionary<int, string> sidOfMember = new Dictionary<int, string>();
            foreach (string action in row.Actions) {
                foreach (Occurrence occurrence in joined[action].Occurrences) {
                    string sid = ReadAccountRunAs(occurrence.Records, ofKind, true);
                    foreach (KeptRecord record in occurrence.Records) {
                        if (record.EventId < 0 && !ReferenceEquals(record, occurrence.Records[0])) { continue; }
                        members.Add(record);
                        sidOfMember[record.Id] = sid;
                        builder.OccurrenceOf[record.Id] = occurrence;
                    }
                }
            }
            Dictionary<string, List<KeptRecord>> recordsOfSid = new Dictionary<string, List<KeptRecord>>(StringComparer.OrdinalIgnoreCase);
            foreach (KeptRecord record in records) {
                if (!choosing.ContainsKey(record.Id)) { continue; } // in no occurrence of Otherwise
                string sid = ReadAccountRunAs(new object[] { record }, ofKind, false);
                List<KeptRecord> ofSid;
                if (!recordsOfSid.TryGetValue(sid, out ofSid)) { ofSid = new List<KeptRecord>(); recordsOfSid.Add(sid, ofSid); }
                ofSid.Add(record);
            }
            List<JoinClaim> claims = new List<JoinClaim>();
            foreach (KeyValuePair<string, List<KeptRecord>> ofSid in recordsOfSid) {
                List<KeptRecord> agreeing = members.FindAll(delegate(KeptRecord member) {
                    string sid = sidOfMember[member.Id];
                    return ofSid.Key.Length == 0 || sid.Length == 0 || PowerShellValue.IsSameInAnyCase(sid, ofSid.Key);
                });
                claims.AddRange(FindEveryClaim(ofSid.Value, agreeing, ofKind));
            }
            return claims;
        }

        private static List<T> TableOf<T>(Dictionary<string, List<T>> table, string action) {
            List<T> rows;
            return table.TryGetValue(action, out rows) ? rows : new List<T>();
        }

        // The SID of the account a program ran as, by the first of the records, all of
        // one occurrence, that gives one in a field the rules compare (SameAccount),
        // "" where none does. isLeft: the side of the rules the records are on.
        private static string ReadAccountRunAs(object[] records, List<PairingRule> rules, bool isLeft) {
            int at = isLeft ? 0 : 2;
            foreach (PairingRule rule in rules) {
                if (rule.SameAccount.Length == 0) { continue; }
                foreach (KeptRecord record in records) {
                    string sid = RecordPairing.ReadAccountRunAs(record, rule.SameAccount[at], rule.SameAccount[at + 1]);
                    if (sid.Length > 0) { return sid; }
                }
            }
            return "";
        }

        // Every tie of the records, on the right side of the rules, to a record of an
        // occurrence. A record with a tie that cannot be told is
        // listed, and has none once ClaimsOfWholeOccurrences has seen to it.
        private List<JoinClaim> FindEveryClaim(List<KeptRecord> records, List<KeptRecord> members, List<PairingRule> ofKind) {
            List<JoinClaim> claims = new List<JoinClaim>();
            foreach (PairingRule rule in ofKind) {
                List<KeptRecord> candidates = members.FindAll(delegate(KeptRecord member) { return Array.IndexOf(member.Kinds, rule.LeftKind) >= 0; });
                if (candidates.Count == 0) { continue; }
                PairedRecords paired = settings.Pairing.Find(records, candidates, rule, false, false, -1, settings.Progress.Stop);
                for (int i = 0; i < records.Count; i++) {
                    if (paired.Undetermined[i]) { builder.LeaveApart(records[i], rule, false); }
                    if (paired.Partners[i] == null) { continue; }
                    long[] places = settings.Pairing.TimePlaces.Of(records[i], rule.RightTime);
                    foreach (KeptRecord partner in paired.Partners[i]) {
                        long[] partnerPlaces = settings.Pairing.TimePlaces.Of(partner, rule.LeftTime);
                        long asWritten = settings.Pairing.DistanceAsWritten(rule, partner, records[i]);
                        claims.Add(new JoinClaim {
                            Occurrence = builder.OccurrenceOf[partner.Id], Record = records[i], RecordId = records[i].Id, Rule = rule,
                            Distance = asWritten >= 0 ? asWritten : LeastDistance(places, partnerPlaces),
                            Open = asWritten < 0 && (places.Length > 1 || partnerPlaces.Length > 1)
                        });
                    }
                }
            }
            return claims;
        }

        private static long LeastDistance(long[] places, long[] otherPlaces) {
            long least = long.MaxValue;
            foreach (long place in places) { foreach (long other in otherPlaces) { least = Math.Min(least, Math.Abs(place - other)); } }
            return least;
        }

        // A claim stands for the whole occurrence its record is in, by the Id of its
        // first record; none stands where one of its records is in doubt.
        private List<JoinClaim> ClaimsOfWholeOccurrences(List<JoinClaim> claims) {
            List<JoinClaim> whole = new List<JoinClaim>();
            foreach (JoinClaim claim in claims) {
                object[] records = choosing[claim.RecordId].Records;
                if (Array.Exists(records, delegate(object record) { return builder.LeftApart.Contains(((KeptRecord)record).Id); })) { continue; }
                claim.RecordId = ((KeptRecord)records[0]).Id;
                claim.SeedAndKind = ((KeptRecord)claim.Occurrence.Records[0]).Id + "|" + otherwise;
                whole.Add(claim);
            }
            return whole;
        }

        // Moves each occurrence of Otherwise that has one nearest there.
        private void TakeChosen(List<JoinClaim> claims) {
            // The rules that made the occurrences that choose, for the records that go with the one that is claimed.
            Dictionary<string, PairingRule> ownRules = new Dictionary<string, PairingRule>();
            foreach (PairingRule rule in TableOf(rules, otherwise)) { ownRules[rule.Name] = rule; builder.RuleCounts[rule.Name] = 0; }
            HashSet<Occurrence> moved = new HashSet<Occurrence>();
            List<Occurrence> changed = new List<Occurrence>();
            foreach (JoinClaim claim in builder.SelectNearestOfSeed(builder.SelectNearestOfRecord(claims))) {
                Occurrence chooser = choosing[claim.RecordId];
                foreach (KeptRecord record in chooser.Records) {
                    builder.TraceOf[record.Id] = TraceIn(claim.Occurrence.Action, record.Kinds[0]);
                    builder.Add(claim.Occurrence, record, ReferenceEquals(record, claim.Record) ? claim.Rule : RuleOf(record, chooser, ownRules, claim.Rule));
                }
                moved.Add(chooser);
                changed.Add(claim.Occurrence);
            }
            // Their places may have moved, by less than a rule's window.
            OccurrenceBuilder.Complete(changed);
            joined[otherwise].Occurrences.RemoveAll(moved.Contains);
        }

        // The rule that brings a record along: of those that made its occurrence the
        // first for its kind, or the last; the claim's where none did.
        private static PairingRule RuleOf(KeptRecord record, Occurrence chooser, Dictionary<string, PairingRule> ownRules, PairingRule ofClaim) {
            PairingRule rule = ofClaim;
            foreach (string name in chooser.JoinRules) {
                rule = ownRules[name];
                if (rule.LeftKind == record.Kinds[0] || rule.RightKind == record.Kinds[0]) { break; }
            }
            return rule;
        }

        // The trace a record of a kind is of an action. One of a kind that is no trace
        // of the chosen action itself, as a shortcut's value of a start, goes along as
        // one that only adds to it.
        private object TraceIn(string action, string recordKind) {
            ActionTrace trace;
            if (traceOf.TryGetValue(recordKind + "\n" + action, out trace)) { return trace.Row; }
            Hashtable row = (Hashtable)((Hashtable)traces[otherwise].Find(delegate(ActionTrace one) { return one.RecordKind == recordKind; }).Row).Clone();
            row["Action"] = action;
            row["Part"] = "complementary";
            row["OwnTimePlace"] = 0;
            return row;
        }
    }
}
