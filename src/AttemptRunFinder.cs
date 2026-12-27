// SPDX-License-Identifier: 0BSD
// Copyright (C) 2026 by outis
//
// The runs of refused attempts. A run from an address, or a client's name, ends
// where the account, a value of the fields that stay the same (a name or a
// domain in any letter case) or whom the row is put down to changes, by an
// attempt that makes no run too where its record shows another, and at a
// success from there, whoever it is for. With neither to go by, each account
// and its values have a run of their own, which a success of that account on
// the host itself ends. Every run ends where the host started or stopped, where
// its next attempt is the gap or more after its last, and where the clock was
// set back over its last attempt, so that its last is never before its first.
// An installation of Windows has runs and refusals of its own, which a success
// in the other leaves.
namespace HELPER_NAMESPACE {
    using System;
    using System.Collections.Generic;
    using System.Threading;

    public sealed class AttemptRunFinder {
        // One thing on the clock: a start or stop of the host, where it holds
        // neither attempt.
        private sealed class Mark : IComparable<Mark> {
            public long OrderTicks;
            public int Id = -1; // its record's, in the order they were read; so a start or stop comes first at its place
            public AcceptedAttempt Accepted;
            public RefusedAttempt Refused;
            public bool MakesRun;

            public int CompareTo(Mark other) {
                int byPlace = OrderTicks.CompareTo(other.OrderTicks);
                return byPlace != 0 ? byPlace : Id.CompareTo(other.Id);
            }
        }

        // What is under way in one installation.
        private sealed class Installation {
            // The runs not ended: a place to its identities, each to its run. A place
            // that names a host has one; what names none, one for each identity.
            public readonly Dictionary<string, Dictionary<string, List<RefusedAttempt>>> Open = new Dictionary<string, Dictionary<string, List<RefusedAttempt>>>();
            public readonly Dictionary<string, RefusedBefore> Refused = new Dictionary<string, RefusedBefore>(); // by place
        }

        private const int MarksBetweenChecks = 1000; // for a stop

        private readonly string accountField;
        private readonly string[] sameFields;
        private readonly long gapTicks;
        private readonly AttemptPlaces places;
        private readonly AttemptFields attemptFields;
        private readonly Dictionary<string, Installation> installations = new Dictionary<string, Installation>();
        private readonly List<List<RefusedAttempt>> runs = new List<List<RefusedAttempt>>();
        private HashSet<string> namedFields; // the first attempt's fields for a name or a domain

        // accountField, sameFields: a row's of $AttemptRuns. gapTicks: $RefusedLogonGap.
        internal AttemptRunFinder(string accountField, string[] sameFields, long gapTicks, AttemptPlaces places, AttemptFields attemptFields) {
            this.accountField = accountField;
            this.sameFields = sameFields;
            this.gapTicks = gapTicks;
            this.places = places;
            this.attemptFields = attemptFields;
        }

        // The runs of attempts, each in the clock's order. countedOnly: attempts
        // that make no run, and count for a success alone. hostChanges: the places
        // the host started or stopped at. Gives each of accepted its RefusedBefore.
        // An attempt made on the examined host itself, or from a host its record
        // does not name, counts for none.
        public List<List<RefusedAttempt>> Find(List<RefusedAttempt> attempts, List<RefusedAttempt> countedOnly, List<AcceptedAttempt> accepted,
                List<long> hostChanges, CancellationToken stop) {
            Mark[] marks = PutInOrder(attempts, countedOnly, accepted, hostChanges, stop);
            for (int i = 0; i < marks.Length; i++) {
                if (i % MarksBetweenChecks == 0) { stop.ThrowIfCancellationRequested(); }
                Mark mark = marks[i];
                if (mark.Accepted != null) {
                    AddAccepted(mark.Accepted, InstallationOf(mark.Accepted.Record));
                } else if (mark.Refused != null) {
                    AddRefused(mark.Refused, mark.MakesRun, InstallationOf(mark.Refused.Record));
                } else {
                    installations.Clear();
                }
            }
            return runs;
        }

        private static Mark[] PutInOrder(List<RefusedAttempt> attempts, List<RefusedAttempt> countedOnly, List<AcceptedAttempt> accepted,
                List<long> hostChanges, CancellationToken stop) {
            List<Mark> marks = new List<Mark>(attempts.Count + countedOnly.Count + accepted.Count + hostChanges.Count);
            foreach (long ticks in hostChanges) { marks.Add(new Mark { OrderTicks = ticks }); }
            foreach (AcceptedAttempt one in StopChecks.Each(accepted, stop)) { marks.Add(new Mark { OrderTicks = one.Record.OrderTicks, Id = one.Record.Id, Accepted = one }); }
            foreach (RefusedAttempt one in StopChecks.Each(attempts, stop)) { marks.Add(new Mark { OrderTicks = one.OrderTicks, Id = one.Record.Id, Refused = one, MakesRun = true }); }
            foreach (RefusedAttempt one in StopChecks.Each(countedOnly, stop)) { marks.Add(new Mark { OrderTicks = one.OrderTicks, Id = one.Record.Id, Refused = one }); }
            Mark[] inOrder = marks.ToArray();
            Array.Sort(inOrder);
            return inOrder;
        }

        private Installation InstallationOf(KeptRecord record) {
            Installation installation;
            if (!installations.TryGetValue(record.Installation, out installation)) {
                installation = new Installation();
                installations.Add(record.Installation, installation);
            }
            return installation;
        }

        private static string PlaceOfAccount(string account) { return "\n" + account.ToUpperInvariant(); }

        private static void AddAccepted(AcceptedAttempt accepted, Installation installation) {
            foreach (string place in accepted.Places) {
                installation.Open.Remove(place);
                RefusedBefore since;
                if (accepted.IsAnonymous || !installation.Refused.TryGetValue(place, out since)) { continue; }
                installation.Refused.Remove(place);
                since.ByName = place != accepted.Places[0];
                RefusedBefore before = accepted.RefusedBefore;
                if (before == null) { accepted.RefusedBefore = since; continue; }
                // By its address and by its client's name.
                before.Count += since.Count;
                before.HasOutside |= since.HasOutside;
                before.ByName = true;
                if (since.First.OrderTicks < before.First.OrderTicks) { before.First = since.First; }
                if (since.Last.OrderTicks > before.Last.OrderTicks) { before.Last = since.Last; }
            }
            if (accepted.OnHost) { installation.Open.Remove(PlaceOfAccount(accepted.Account)); }
        }

        private void AddRefused(RefusedAttempt attempt, bool makesRun, Installation installation) {
            string place = places.Of(attempt.Record, attempt.OtherSide);
            bool isNamed = place.Length > 0 && place != AttemptPlaces.NotNamed;
            if (isNamed && attempt.OtherSide.Length > 0) { CountForSuccess(attempt, place, installation); }
            if (!makesRun) {
                if (isNamed) { EndRunOfAnother(attempt.Record.Fields, place, installation); }
                return;
            }
            string account = ReadField(attempt.Record, accountField);
            string identity = IdentityOf(attempt, account, place);
            string openPlace = isNamed ? place : PlaceOfAccount(account);
            Dictionary<string, List<RefusedAttempt>> open;
            if (!installation.Open.TryGetValue(openPlace, out open)) {
                open = new Dictionary<string, List<RefusedAttempt>>();
                installation.Open.Add(openPlace, open);
            }
            List<RefusedAttempt> run;
            if (open.TryGetValue(identity, out run)) {
                long pause = attempt.Time.Value.Ticks - run[run.Count - 1].Time.Value.Ticks;
                if (pause >= 0 && pause < gapTicks) { run.Add(attempt); return; }
            }
            if (isNamed) { open.Clear(); }
            run = new List<RefusedAttempt>();
            run.Add(attempt);
            open[identity] = run;
            runs.Add(run);
        }

        private static void CountForSuccess(RefusedAttempt attempt, string place, Installation installation) {
            RefusedBefore since;
            if (!installation.Refused.TryGetValue(place, out since)) {
                since = new RefusedBefore { First = attempt };
                installation.Refused.Add(place, since);
            }
            since.Count++;
            if (attempt.Record.Placement == "Outside") { since.HasOutside = true; }
            since.Last = attempt;
        }

        // An attempt that makes no run ends the one from its place where it shows
        // the account or a reason to be another.
        private void EndRunOfAnother(Dictionary<string, object> fields, string place, Installation installation) {
            Dictionary<string, List<RefusedAttempt>> open;
            if (!installation.Open.TryGetValue(place, out open)) { return; }
            KeptRecord first = new List<List<RefusedAttempt>>(open.Values)[0][0].Record;
            bool isAnother = IsAnother(fields, first, accountField);
            foreach (string name in sameFields) { isAnother |= IsAnother(fields, first, name); }
            if (isAnother) { installation.Open.Remove(place); }
        }

        private static bool IsAnother(Dictionary<string, object> fields, KeptRecord first, string name) {
            object held;
            return fields.TryGetValue(name, out held) && !string.Equals(PowerShellValue.ReadText(held), ReadField(first, name), StringComparison.OrdinalIgnoreCase);
        }

        // What the attempts of one run share: the kind of action is told by the
        // logon type, the attribution's basis by the place and the accounts.
        private string IdentityOf(RefusedAttempt attempt, string account, string place) {
            if (namedFields == null) { namedFields = attemptFields.OfForm(attempt.Record.Kinds, "name", "domain"); }
            List<string> parts = new List<string> { account.ToUpperInvariant(), place };
            foreach (string name in sameFields) {
                string value = ReadField(attempt.Record, name);
                parts.Add(namedFields.Contains(name) ? value.ToUpperInvariant() : value);
            }
            parts.Add(string.Join("|", attempt.Row.Accounts));
            return string.Join("\n", parts);
        }

        // Of a record that makes a run, whose every such field is one text.
        private static string ReadField(KeptRecord record, string name) { return (string)PowerShellValue.Unwrap(record.Fields[name]); }
    }
}
