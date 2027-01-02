// SPDX-License-Identifier: 0BSD
// Copyright (C) 2026 by outis
//
// Which records a rule ties. A clock set back can give a time several places
// (New-EmptyHostClock), and every comparison is made at each: a pair the rule
// holds for at some of them alone is undetermined, never tied. Not so of a rule
// with MeasuredAsWritten, between two times that one stretch of the clock can
// hold.
//
// Candidates are looked up by compared value, then by place, and taken outwards
// from the seed's: never every one for each seed.
namespace Noctuary.Helpers {
    using System;
    using System.Collections;
    using System.Collections.Generic;
    using System.Globalization;
    using System.Threading;

    public sealed class RecordPairing {
        private const int RecordsBetweenChecks = 1000; // for a stop

        private readonly Dictionary<string, List<string>> identifierValues; // by the identifier
        private readonly IDictionary splits;
        private readonly string windowsFolder;
        private readonly IDictionary logFirstTimes;
        private readonly HashSet<string> utcFields;
        internal readonly TimePlaces TimePlaces;

        // identifierValues: $IdentifierValues by Identifier (Group-TableRow).
        // hostClock: New-EmptyHostClock's form. windowsFolder: the host's, "" where
        // not known. logFirstTimes: Get-LogFirstTime's, for LeftLogReachesBack, or
        // null.
        public RecordPairing(IDictionary identifierValues, IDictionary hostClock, int sameActSeconds, string windowsFolder, IDictionary logFirstTimes) {
            this.identifierValues = DetailTables.ReadGroups(identifierValues, delegate(IDictionary row) { return PowerShellValue.ReadText(row["Value"]); });
            splits = PowerShellValue.ReadTable(hostClock["Splits"]);
            this.windowsFolder = windowsFolder ?? "";
            this.logFirstTimes = logFirstTimes;
            utcFields = (HashSet<string>)PowerShellValue.Unwrap(hostClock["UtcFields"]);
            TimePlaces = new TimePlaces(hostClock, sameActSeconds);
        }

        // Find for the steps in PowerShell, which Find-PairedRecord explains.
        public Hashtable Pair(IList seeds, IList candidates, IDictionary rule, bool seedsLeft, int unknownBootSeconds) {
            PairingRule read = PairingRule.Read(rule);
            return Find(ReadRecords(seeds), ReadRecords(candidates), read, seedsLeft, read.TakesNearest, unknownBootSeconds, CancellationToken.None).ToTable();
        }

        private static List<KeptRecord> ReadRecords(IList given) {
            List<KeptRecord> records = new List<KeptRecord>(given.Count);
            foreach (object record in given) { records.Add(RowTimes.ReadRecord(record)); }
            return records;
        }

        // The candidates one rule ties to each seed. seedsLeft: which side of it the
        // seeds are on. takesNearest: the nearest alone, whatever the rule's own
        // Choice. unknownBootSeconds: a rule that compares logon IDs in one boot also
        // ties two records of one file, in no boot span either, whose times as
        // written are no further apart than that; below 0, none. Whatever else the
        // rule says of a tie (BothWays, SoleCandidate, Candidate, ShownOn) is the
        // caller's.
        internal PairedRecords Find(List<KeptRecord> seeds, List<KeptRecord> candidates, PairingRule rule, bool seedsLeft, bool takesNearest,
                int unknownBootSeconds, CancellationToken stop) {
            Search search = new Search(this, seeds, candidates, rule, seedsLeft, takesNearest, unknownBootSeconds, stop);
            PairedRecords paired = new PairedRecords(seeds.Count);
            for (int i = 0; i < seeds.Count; i++) {
                if (i % RecordsBetweenChecks == 0) { stop.ThrowIfCancellationRequested(); }
                search.FindPartners(i, paired);
            }
            return paired;
        }

        // How far apart, in ticks, a rule with MeasuredAsWritten takes the times of
        // two records to be where the clock was set back over one of them: as they
        // were written, where one stretch between the clock's steps can hold both.
        // -1 for all others, which go by their places.
        internal long DistanceAsWritten(PairingRule rule, KeptRecord left, KeptRecord right) {
            if (!rule.MeasuredAsWritten) { return -1; }
            long[] leftPlaces = TimePlaces.Of(left, rule.LeftTime);
            long[] rightPlaces = TimePlaces.Of(right, rule.RightTime);
            if (leftPlaces.Length == 0 || rightPlaces.Length == 0 || leftPlaces.Length + rightPlaces.Length == 2) { return -1; }
            long apart = WrittenTicks(right, rule.RightTime) - WrittenTicks(left, rule.LeftTime);
            // Two places of one stretch are as far apart as the times written in it.
            foreach (long leftPlace in leftPlaces) {
                if (Array.IndexOf(rightPlaces, leftPlace + apart) >= 0) { return Math.Abs(apart); }
            }
            return -1;
        }

        // Whether the left record's time is written before the right one's.
        private bool IsWrittenFirst(PairingRule rule, KeptRecord left, KeptRecord right) {
            return WrittenTicks(left, rule.LeftTime) < WrittenTicks(right, rule.RightTime);
        }

        // A time that has a place, so that it is there.
        private long WrittenTicks(KeptRecord record, string field) { return RecordTime.Read(record, field, utcFields).Time.Value.Ticks; }

        // The values of an identifier that tie nothing, as written, as numbers and
        // as compare has them.
        private HashSet<string> NothingValuesOf(string identifier, string compare) {
            HashSet<string> nothing = new HashSet<string>();
            List<string> values;
            if (!identifierValues.TryGetValue(identifier, out values)) { return nothing; }
            foreach (string value in values) {
                nothing.Add(value);
                foreach (string way in new string[] { "number", compare }) {
                    string compared = ComparedValue.Read(value, way, "");
                    if (compared != null) { nothing.Add(compared); }
                }
            }
            return nothing;
        }

        // What each record is looked up by: a string, equal for two the rule's
        // values and boot allow to tie; null for one that ties nothing: a field left
        // out, empty or repeated, a value that names nothing or recurs, or, where the
        // rule asks for one boot, no boot span. A process ID or a logon ID ends with
        // its boot, so no upgrade carries it: where the rule asks for no one boot, it
        // ties two records from below Windows.old or two that are not. withoutBoot:
        // a record in no boot span has a key too, one no record of a span has. isLeft:
        // the rule's left side.
        internal string[] ReadKeys(List<KeptRecord> records, bool isLeft, PairingRule rule, bool withoutBoot, CancellationToken stop) {
            string field = isLeft ? rule.LeftField : rule.RightField;
            HashSet<string> nothing = NothingValuesOf(rule.Identifier, rule.Compare);
            Dictionary<string, string> comparedValues = new Dictionary<string, string>(); // each value is read once: a logon ID stands on many records
            string[] keys = new string[records.Count];
            for (int i = 0; i < keys.Length; i++) {
                if (i % RecordsBetweenChecks == 0) { stop.ThrowIfCancellationRequested(); }
                KeptRecord record = records[i];
                if (rule.SameBoot && record.BootSpan == -1 && !withoutBoot) { continue; }
                string compared = "";
                if (rule.Compare != "none") {
                    string value = ReadCompared(record, field, rule);
                    if (value == null) { continue; }
                    if (!comparedValues.TryGetValue(value, out compared)) {
                        compared = ComparedValue.Read(value, rule.Compare, windowsFolder, isLeft);
                        if (NamesNothing(value, compared, nothing)) { compared = null; }
                        comparedValues.Add(value, compared);
                    }
                    if (compared == null) { continue; }
                }
                if (rule.SameBoot) { compared = record.BootSpan.ToString(CultureInfo.InvariantCulture) + "|" + compared; }
                else if (rule.EndsWithBoot) { compared = record.Installation + "|" + compared; }
                keys[i] = compared;
            }
            return keys;
        }

        private static bool NamesNothing(string value, string compared, HashSet<string> nothing) {
            if (nothing.Count == 0) { return false; }
            string number = ComparedValue.Read(value, "number", "");
            return nothing.Contains(value) || (number != null && nothing.Contains(number)) || (compared != null && nothing.Contains(compared));
        }

        // The one text a record holds under a name, null for none.
        private static string ReadField(KeptRecord record, string field) {
            object held;
            return record.Fields.TryGetValue(field, out held) ? PowerShellValue.Unwrap(held) as string : null;
        }

        // What a rule compares of a record: the text under the field's name, or, as
        // a program's path, the one the record is tied by where it has one.
        private static string ReadCompared(KeptRecord record, string field, PairingRule rule) {
            return rule.Compare == "program path" && record.TiePath != null ? record.TiePath : ReadField(record, field);
        }

        // The SID a record gives of the account its process ran as, in a field of
        // the records of one kind; "" for one that gives none, S-1-0-0 (nobody)
        // included.
        internal static string ReadAccountRunAs(KeptRecord record, string recordKind, string field) {
            if (Array.IndexOf(record.Kinds, recordKind) < 0) { return ""; }
            string sid = ReadField(record, field);
            return sid == null || sid == "S-1-0-0" ? "" : sid;
        }

        // The records of one key among the candidates, an entry a place of each,
        // ascending.
        private sealed class CandidatePlaces {
            public readonly List<long> Places = new List<long>();
            public readonly List<int> Owners = new List<int>(); // beside each place the candidate
        }

        // A place of a candidate and one of the seed's the rule holds at.
        private struct FoundPair {
            public int Candidate;
            public int SeedPlace;  // from 0
            public long Distance;
            public int Ways;       // how many places of its BeforeLeftField it holds by, 1 with none
            public int WaysNeeded; // the ways there are in all, which its pairs' Ways add up to where the candidate ties
        }

        // A candidate the rule holds for at one place or more.
        private sealed class FoundCandidate {
            public KeptRecord Record;
            public int Ways;
            public int WaysNeeded;
            public long NumbersApart;            // how far off in the seed's own log, -1 where the numbers do not tell
            public long Smallest = long.MaxValue;
            public long[] Nearest;               // the last two by the seed's place; long.MaxValue where not found from there
            public long[] Farthest;
        }

        // One rule asked of many seeds.
        private sealed class Search {
            private readonly RecordPairing pairing;
            private readonly PairingRule rule;
            private readonly List<KeptRecord> seeds;
            private readonly List<KeptRecord> candidates;
            private readonly bool seedsLeft;
            private readonly bool takesNearest;
            private readonly CancellationToken stop;
            private int candidatesTried; // since the search began, over all seeds
            private readonly bool partnerAfter;  // whether a partner has to come after the seed, or before it; neither: either way
            private readonly bool partnerBefore;
            private readonly bool tiesWithoutBoot;
            private readonly long windowWithoutBoot;
            private readonly long[] splits = new long[0]; // the places a tie does not cross
            private readonly string[] seedKeys;
            private readonly long[][] seedPlaces;
            private readonly long[][] candidatePlaces;
            private readonly long[][] limits;    // of the left records, the places of the field the right one's time must be before; null for none
            private readonly Dictionary<string, CandidatePlaces> placesByKey = new Dictionary<string, CandidatePlaces>();
            private readonly Dictionary<int, List<long>> leftNumbers = new Dictionary<int, List<long>>(); // of a rule with TakesLast, by a left record's Id: those of its file and key, ascending

            public Search(RecordPairing pairing, List<KeptRecord> seeds, List<KeptRecord> candidates, PairingRule rule, bool seedsLeft, bool takesNearest,
                    int unknownBootSeconds, CancellationToken stop) {
                this.pairing = pairing;
                this.rule = rule;
                this.seeds = seeds;
                this.candidates = candidates;
                this.seedsLeft = seedsLeft;
                this.takesNearest = takesNearest;
                this.stop = stop;
                partnerAfter = rule.Order != "any" && seedsLeft == (rule.Order == "left first");
                partnerBefore = rule.Order != "any" && !partnerAfter;
                tiesWithoutBoot = unknownBootSeconds >= 0 && rule.SameBoot && rule.Identifier == "logon ID";
                windowWithoutBoot = unknownBootSeconds * TimeSpan.TicksPerSecond;
                if (rule.WindowTicks >= 0 && rule.WindowTicks < windowWithoutBoot) { windowWithoutBoot = rule.WindowTicks; }
                if (rule.NotAcross != "") {
                    if (!pairing.splits.Contains(rule.NotAcross)) {
                        throw new ArgumentException(string.Format("rule '{0}': no times held of '{1}'", rule.Name, rule.NotAcross));
                    }
                    splits = (long[])PowerShellValue.Unwrap(pairing.splits[rule.NotAcross]);
                }
                seedKeys = pairing.ReadKeys(seeds, seedsLeft, rule, tiesWithoutBoot, stop);
                seedPlaces = ReadPlaces(seeds, seedsLeft ? rule.LeftTime : rule.RightTime);
                candidatePlaces = ReadPlaces(candidates, seedsLeft ? rule.RightTime : rule.LeftTime);
                if (rule.BeforeLeftField != "") { limits = pairing.ReadPlaces(seedsLeft ? seeds : candidates, rule.BeforeLeftField, stop); }
                string[] candidateKeys = pairing.ReadKeys(candidates, !seedsLeft, rule, tiesWithoutBoot, stop);
                if (rule.TakesLast) { IndexLeftNumbers(seedsLeft ? seeds : candidates, seedsLeft ? seedKeys : candidateKeys); }
                IndexCandidates(candidateKeys);
            }

            // The places of the time the rule measures by. As it was written where
            // the rule is of one field, also where that time has no place, and, where
            // the rule ties without a boot, of a record in no boot span.
            private long[][] ReadPlaces(List<KeptRecord> records, string field) {
                long[][] places = pairing.ReadPlaces(records, field, stop);
                for (int i = 0; i < places.Length; i++) {
                    if (i % RecordsBetweenChecks == 0) { stop.ThrowIfCancellationRequested(); }
                    KeptRecord record = records[i];
                    if (field != record.TimeField || record.Time == null) { continue; }
                    if (rule.IsOfOneField || (tiesWithoutBoot && record.BootSpan == -1 && record.OrderTicks >= 0)) {
                        places[i] = new long[] { record.Time.Value.Ticks };
                    }
                }
                return places;
            }

            // Two left records are of one row of numbers where their file and their key
            // are the same: the last of one process is not the last of another.
            private void IndexLeftNumbers(List<KeptRecord> lefts, string[] keys) {
                Dictionary<Hashtable, Dictionary<string, List<long>>> byFile = new Dictionary<Hashtable, Dictionary<string, List<long>>>();
                for (int i = 0; i < lefts.Count; i++) {
                    if (keys[i] == null || !NumberTells(lefts[i])) { continue; }
                    Dictionary<string, List<long>> ofFile;
                    if (!byFile.TryGetValue(lefts[i].File, out ofFile)) { ofFile = new Dictionary<string, List<long>>(); byFile.Add(lefts[i].File, ofFile); }
                    List<long> ofKey;
                    if (!ofFile.TryGetValue(keys[i], out ofKey)) { ofKey = new List<long>(); ofFile.Add(keys[i], ofKey); }
                    ofKey.Add(lefts[i].RecordNumber);
                    leftNumbers[lefts[i].Id] = ofKey;
                }
                foreach (Dictionary<string, List<long>> ofFile in byFile.Values) {
                    foreach (List<long> ofKey in ofFile.Values) { ofKey.Sort(); }
                }
            }

            // Whether a record's number says where in its log it was written: not a
            // recovered one's.
            private static bool NumberTells(KeptRecord record) { return record.RecordNumber >= 0 && record.Recovered == ""; }

            // Whether the left record is the last of all the left ones of its key before
            // the right one in its log.
            private bool IsLastBefore(KeptRecord left, KeptRecord right) {
                if (!ReferenceEquals(left.File, right.File) || !NumberTells(left) || !NumberTells(right)) { return false; }
                List<long> ofKey = leftNumbers[left.Id];
                int next = ofKey.BinarySearch(right.RecordNumber);
                if (next < 0) { next = ~next; }
                return next > 0 && ofKey[next - 1] == left.RecordNumber;
            }

            // Every place of every candidate, sorted once, then shared out by key, so
            // that each key's are in order.
            private void IndexCandidates(string[] keys) {
                List<long> places = new List<long>();
                List<int> owners = new List<int>();
                for (int i = 0; i < keys.Length; i++) {
                    if (i % RecordsBetweenChecks == 0) { stop.ThrowIfCancellationRequested(); }
                    if (keys[i] == null || candidatePlaces[i] == null) { continue; }
                    foreach (long place in candidatePlaces[i]) { places.Add(place); owners.Add(i); }
                }
                long[] sortedPlaces = places.ToArray();
                int[] sortedOwners = owners.ToArray();
                Array.Sort(sortedPlaces, sortedOwners);
                for (int i = 0; i < sortedPlaces.Length; i++) {
                    if (i % RecordsBetweenChecks == 0) { stop.ThrowIfCancellationRequested(); }
                    CandidatePlaces ofKey;
                    string key = keys[sortedOwners[i]];
                    if (!placesByKey.TryGetValue(key, out ofKey)) {
                        ofKey = new CandidatePlaces();
                        placesByKey.Add(key, ofKey);
                    }
                    ofKey.Places.Add(sortedPlaces[i]);
                    ofKey.Owners.Add(sortedOwners[i]);
                }
            }

            public void FindPartners(int seedIndex, PairedRecords paired) {
                CandidatePlaces ofKey;
                if (seedKeys[seedIndex] == null || seedPlaces[seedIndex] == null || !placesByKey.TryGetValue(seedKeys[seedIndex], out ofKey)) { return; }
                List<FoundPair> found = new List<FoundPair>();
                for (int at = 0; at < seedPlaces[seedIndex].Length; at++) { FindAround(seedIndex, at, ofKey, found); }
                if (rule.MeasuredAsWritten) { found = MeasureAsWritten(seedIndex, found); }
                if (found.Count == 0) { return; }
                if (found.Count == 1 && found[0].Ways == found[0].WaysNeeded) {
                    paired.Partners[seedIndex] = new List<KeptRecord>(1) { candidates[found[0].Candidate] };
                    paired.Distances[seedIndex] = found[0].Distance;
                    return;
                }
                Select(seedIndex, found, paired);
            }

            // Adds what the rule holds for from one place of a seed, outwards from it,
            // the nearer side first.
            private void FindAround(int seedIndex, int at, CandidatePlaces ofKey, List<FoundPair> found) {
                KeptRecord seed = seeds[seedIndex];
                long seedPlace = seedPlaces[seedIndex][at];
                // Its key ties it to records in no boot span alone.
                bool withoutBoot = tiesWithoutBoot && seed.BootSpan == -1;
                long from; // where a partner may be, both ends in
                long to;
                FindReach(seedPlace, withoutBoot ? windowWithoutBoot : rule.WindowTicks, out from, out to);
                List<long> places = ofKey.Places;
                int after = places.BinarySearch(seedPlace);
                if (after < 0) { after = ~after; }
                int before = after - 1;
                long farEnough = long.MaxValue;
                while (true) {
                    bool canGoOn = after < places.Count && places[after] <= to;
                    bool canGoBack = before >= 0 && places[before] >= from;
                    if (!canGoOn && !canGoBack) { return; }
                    bool goesOn = canGoOn && (!canGoBack || places[after] - seedPlace <= seedPlace - places[before]);
                    int taken = goesOn ? after++ : before--;
                    long place = places[taken];
                    int owner = ofKey.Owners[taken];
                    long distance = Math.Abs(place - seedPlace);
                    if (distance > farEnough) { return; }
                    if (++candidatesTried % RecordsBetweenChecks == 0) { stop.ThrowIfCancellationRequested(); }
                    if (!CanPair(seed, candidates[owner], distance, withoutBoot)) { continue; }
                    int ways = 1;
                    int waysNeeded = seedPlaces[seedIndex].Length * candidatePlaces[owner].Length;
                    if (limits != null) {
                        long[] limitPlaces = limits[seedsLeft ? seedIndex : owner];
                        if (limitPlaces == null) { continue; }
                        long rightPlace = seedsLeft ? place : seedPlace;
                        ways = 0;
                        foreach (long limit in limitPlaces) { if (rightPlace < limit) { ways++; } }
                        if (ways == 0) { continue; }
                        waysNeeded *= limitPlaces.Length;
                    }
                    found.Add(new FoundPair { Candidate = owner, SeedPlace = at, Distance = distance, Ways = ways, WaysNeeded = waysNeeded });
                    // The nearest is found where it can be read one way alone; what is
                    // as near is still looked at.
                    if (waysNeeded == 1 && takesNearest) { farEnough = distance; }
                }
            }

            // The pairs found, a candidate that goes by its time as written
            // (DistanceAsWritten) with that one distance from every place of the
            // seed, and left out where it is over the window, or the rule's limit for
            // a left record before its right one.
            private List<FoundPair> MeasureAsWritten(int seedIndex, List<FoundPair> found) {
                List<FoundPair> measured = new List<FoundPair>();
                HashSet<int> done = new HashSet<int>();
                int seedPlaceCount = seedPlaces[seedIndex].Length;
                foreach (FoundPair pair in found) {
                    KeptRecord candidate = candidates[pair.Candidate];
                    KeptRecord left = seedsLeft ? seeds[seedIndex] : candidate;
                    KeptRecord right = seedsLeft ? candidate : seeds[seedIndex];
                    long distance = pairing.DistanceAsWritten(rule, left, right);
                    if (distance < 0) { measured.Add(pair); continue; }
                    if (!done.Add(pair.Candidate) || (rule.WindowTicks >= 0 && distance > rule.WindowTicks)) { continue; }
                    if (rule.BeforeTicks >= 0 && distance > rule.BeforeTicks && pairing.IsWrittenFirst(rule, left, right)) { continue; }
                    for (int at = 0; at < seedPlaceCount; at++) {
                        measured.Add(new FoundPair { Candidate = pair.Candidate, SeedPlace = at, Distance = distance, Ways = 1, WaysNeeded = seedPlaceCount });
                    }
                }
                return measured;
            }

            private void FindReach(long seedPlace, long window, out long from, out long to) {
                from = window < 0 ? long.MinValue : seedPlace - window;
                to = window < 0 ? long.MaxValue : seedPlace + window;
                if (partnerAfter) { from = seedPlace; }
                if (partnerBefore) { to = seedPlace; }
                if (rule.BeforeTicks >= 0) {
                    if (seedsLeft) { to = Math.Min(to, seedPlace + rule.BeforeTicks); } else { from = Math.Max(from, seedPlace - rule.BeforeTicks); }
                }
                if (splits.Length == 0) { return; }
                // Not past the nearest split on either side; one at the seed's own
                // place splits nothing.
                int next = Array.BinarySearch(splits, seedPlace);
                if (next < 0) { next = ~next; }
                int last = next - 1;
                while (last >= 0 && splits[last] == seedPlace) { last--; }
                while (next < splits.Length && splits[next] == seedPlace) { next++; }
                if (last >= 0 && splits[last] > from) { from = splits[last]; }
                if (next < splits.Length && splits[next] < to) { to = splits[next]; }
            }

            // Whether all else the rule asks lets the two be a pair at places this far
            // apart.
            private bool CanPair(KeptRecord seed, KeptRecord candidate, long distance, bool withoutBoot) {
                if (candidate.Id == seed.Id) { return false; }
                bool isOneFile = ReferenceEquals(candidate.File, seed.File);
                if (withoutBoot && !isOneFile) { return false; }
                KeptRecord left = seedsLeft ? seed : candidate;
                KeptRecord right = seedsLeft ? candidate : seed;
                if (rule.Compare == "program path" &&
                    !ProgramPath.VolumesAgree(ReadCompared(left, rule.LeftField, rule), ReadCompared(right, rule.RightField, rule), pairing.windowsFolder)) { return false; }
                if (rule.SameAccount.Length > 0 && !AccountsAgree(left, right)) { return false; }
                if (rule.LeftLogReachesBack && !LogReachesBack(left, right)) { return false; }
                if (!AlsoAgree(left, right)) { return false; }
                if (rule.TakesLast && !IsLastBefore(left, right)) { return false; }
                if (distance != 0 || !(partnerAfter || partnerBefore)) { return true; }
                // At one place only one log's record numbers tell the order.
                if (!isOneFile || candidate.RecordNumber < 0 || seed.RecordNumber < 0) { return false; }
                return partnerAfter ? candidate.RecordNumber > seed.RecordNumber : candidate.RecordNumber < seed.RecordNumber;
            }

            // Whether the two can be of one process by the account it ran as: not
            // where both give one and they differ.
            private bool AccountsAgree(KeptRecord left, KeptRecord right) {
                string leftSid = ReadAccountRunAs(left, rule.SameAccount[0], rule.SameAccount[1]);
                string rightSid = ReadAccountRunAs(right, rule.SameAccount[2], rule.SameAccount[3]);
                return leftSid.Length == 0 || rightSid.Length == 0 || string.Equals(leftSid, rightSid, StringComparison.OrdinalIgnoreCase);
            }

            // Whether the left record's log begins before the right one was written:
            // one from before it may be of a left record the log no longer holds. Not
            // where the log's first time is not known.
            private bool LogReachesBack(KeptRecord left, KeptRecord right) {
                if (pairing.logFirstTimes == null || right.Time == null) { return false; }
                object first = PowerShellValue.Unwrap(pairing.logFirstTimes[PowerShellValue.ReadText(left.File["InputPath"])]);
                return first != null && right.Time.Value > (DateTime)first;
            }

            // Whether the further fields the rule names let the two be a pair: not
            // where two of AlsoEqual are not equal, one without a value among them, or
            // are program paths on two volumes, nor where both of NotDiffering name
            // something and differ, case aside. "-" is what Windows writes for no name.
            private bool AlsoAgree(KeptRecord left, KeptRecord right) {
                foreach (PairingRule.FieldPair fields in rule.AlsoEqual) {
                    string leftText = ReadField(left, fields.Left);
                    string rightText = ReadField(right, fields.Right);
                    if (leftText == null || rightText == null) { return false; }
                    string compared = ComparedValue.Read(leftText, fields.Compare, pairing.windowsFolder);
                    if (compared == null || compared != ComparedValue.Read(rightText, fields.Compare, pairing.windowsFolder)) { return false; }
                    if (fields.Compare == "program path" && !ProgramPath.VolumesAgree(leftText, rightText, pairing.windowsFolder)) { return false; }
                }
                foreach (PairingRule.FieldPair fields in rule.NotDiffering) {
                    string leftText = ReadField(left, fields.Left);
                    string rightText = ReadField(right, fields.Right);
                    if (NamesSomething(leftText) && NamesSomething(rightText) && !string.Equals(leftText, rightText, StringComparison.OrdinalIgnoreCase)) { return false; }
                }
                return true;
            }

            private static bool NamesSomething(string text) { return !string.IsNullOrEmpty(text) && text != "-"; }

            // The partners of one seed, of the candidates its rule holds for at one
            // place or more.
            private void Select(int seedIndex, List<FoundPair> found, PairedRecords paired) {
                List<FoundCandidate> all = GatherCandidates(seedIndex, found);
                List<FoundCandidate> tied = all.FindAll(delegate(FoundCandidate candidate) { return candidate.Ways == candidate.WaysNeeded; });
                tied.Sort(CompareByDistance);
                if (!takesNearest) {
                    paired.Undetermined[seedIndex] = tied.Count < all.Count;
                } else {
                    paired.Undetermined[seedIndex] = tied.Count == 0 || !IsNearest(tied[0], all);
                    if (paired.Undetermined[seedIndex]) { return; }
                    tied.RemoveRange(1, tied.Count - 1);
                }
                if (tied.Count == 0) { return; }
                paired.Partners[seedIndex] = tied.ConvertAll<KeptRecord>(delegate(FoundCandidate candidate) { return candidate.Record; });
                paired.Distances[seedIndex] = tied[0].Smallest;
            }

            private static int CompareByDistance(FoundCandidate one, FoundCandidate other) {
                int order = one.Smallest.CompareTo(other.Smallest);
                if (order == 0) { order = one.NumbersApart.CompareTo(other.NumbersApart); }
                return order != 0 ? order : one.Record.Id.CompareTo(other.Record.Id);
            }

            private List<FoundCandidate> GatherCandidates(int seedIndex, List<FoundPair> found) {
                KeptRecord seed = seeds[seedIndex];
                int seedPlaceCount = seedPlaces[seedIndex].Length;
                Dictionary<int, FoundCandidate> byCandidate = new Dictionary<int, FoundCandidate>();
                foreach (FoundPair pair in found) {
                    FoundCandidate candidate;
                    if (!byCandidate.TryGetValue(pair.Candidate, out candidate)) {
                        KeptRecord record = candidates[pair.Candidate];
                        bool numbersTell = ReferenceEquals(record.File, seed.File) && record.RecordNumber >= 0 && seed.RecordNumber >= 0;
                        candidate = new FoundCandidate {
                            Record = record, WaysNeeded = pair.WaysNeeded, NumbersApart = numbersTell ? Math.Abs(record.RecordNumber - seed.RecordNumber) : -1,
                            Nearest = new long[seedPlaceCount], Farthest = new long[seedPlaceCount]
                        };
                        for (int at = 0; at < seedPlaceCount; at++) { candidate.Nearest[at] = long.MaxValue; }
                        byCandidate.Add(pair.Candidate, candidate);
                    }
                    candidate.Ways += pair.Ways;
                    candidate.Smallest = Math.Min(candidate.Smallest, pair.Distance);
                    candidate.Nearest[pair.SeedPlace] = Math.Min(candidate.Nearest[pair.SeedPlace], pair.Distance);
                    candidate.Farthest[pair.SeedPlace] = pair.Distance; // found outwards, so the last is the farthest
                }
                return new List<FoundCandidate>(byCandidate.Values);
            }

            // Whether one is nearer than every other from each place of the seed, or as
            // near and nearer by record number.
            private static bool IsNearest(FoundCandidate nearest, List<FoundCandidate> all) {
                foreach (FoundCandidate other in all) {
                    if (ReferenceEquals(other, nearest)) { continue; }
                    bool isNearerByNumber = nearest.NumbersApart >= 0 && nearest.NumbersApart < other.NumbersApart;
                    for (int at = 0; at < nearest.Farthest.Length; at++) {
                        if (nearest.Farthest[at] > other.Nearest[at] || (nearest.Farthest[at] == other.Nearest[at] && !isNearerByNumber)) { return false; }
                    }
                }
                return true;
            }
        }

        // The places of one time of each record, null for a time with no place,
        // which nothing is ordered against.
        internal long[][] ReadPlaces(List<KeptRecord> records, string field, CancellationToken stop) {
            long[][] placesOfEach = new long[records.Count][];
            for (int i = 0; i < placesOfEach.Length; i++) {
                if (i % RecordsBetweenChecks == 0) { stop.ThrowIfCancellationRequested(); }
                long[] places = TimePlaces.Of(records[i], field);
                if (places.Length > 0) { placesOfEach[i] = places; }
            }
            return placesOfEach;
        }
    }
}
