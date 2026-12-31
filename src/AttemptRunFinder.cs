// SPDX-License-Identifier: 0BSD
// Copyright (C) 2026 by outis
//
// The runs of refused attempts. From an address, or a client's name, each
// account with its domain (in any letter case) has a run of its own, so that an
// attempt for another account ends none. It ends where another value of the
// fields that stay the same or whom the row is put down to changes, by an
// attempt that makes no run too where its record names that account and shows
// another value, and at a success from there, whoever it is for. With neither
// to go by, each account and its values have a run of their own, which a
// success of that account on the host itself ends. Every run ends where the
// host started or stopped, where its next attempt is the gap or more after its
// last, and where the clock was set back over its last attempt, so that its
// last is never before its first. An installation of Windows has runs and
// refusals of its own, which a success in the other leaves. The attempts of a
// password spray (SprayFinder.cs) are in no such run, and end none.
namespace Noctuary.Helpers {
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

        // A run not ended, and what its attempts share (IdentityOf).
        private sealed class OpenRun {
            public string Identity;
            public List<RefusedAttempt> Attempts;
        }

        // An attempt refused from a place that names a host.
        private struct Refusal {
            public RefusedAttempt Attempt;
            public string Account; // its name in capitals, null where the record names none
            public int Mark;       // its place in the clock's order
        }

        // What is under way in one installation.
        private sealed class Installation {
            // The runs not ended, by place. One that names a host has a run for each
            // account (AccountOf); what names none, one for each identity.
            public readonly Dictionary<string, Dictionary<string, OpenRun>> Open = new Dictionary<string, Dictionary<string, OpenRun>>();
            public readonly Dictionary<string, List<Refusal>> Refused = new Dictionary<string, List<Refusal>>(); // by place, each in the clock's order
            // The mark of an account's last success, by its name and a place (KeyOf):
            // of those from there, which is its address, or its client's name where it
            // gives none; and of those that name the place at all.
            public readonly Dictionary<string, int> LastFrom = new Dictionary<string, int>();
            public readonly Dictionary<string, int> LastNaming = new Dictionary<string, int>();
        }

        private const int MarksBetweenChecks = 1000; // for a stop

        private readonly string accountField;
        private readonly string[] sameFields;
        private readonly long gapTicks;
        private readonly AttemptPlaces places;
        private readonly AttemptFields attemptFields;
        private readonly Dictionary<string, Installation> installations = new Dictionary<string, Installation>();
        private readonly List<List<RefusedAttempt>> runs = new List<List<RefusedAttempt>>();
        private readonly SprayFinder sprayFinder;
        private readonly HashSet<RefusedAttempt> sprayed = new HashSet<RefusedAttempt>(); // the attempts of Sprays
        private HashSet<string> namedFields; // the first attempt's fields for a name or a domain
        private HashSet<string> noAccountRefused;  // the texts that name none in the first attempt's record
        private HashSet<string> noAccountAccepted; // and in the first success's

        internal List<PasswordSpray> Sprays; // once found (Find)

        // accountField, sameFields: a row's of $AttemptRuns. gapTicks: $RefusedLogonGap.
        internal AttemptRunFinder(string accountField, string[] sameFields, long gapTicks, AttemptPlaces places, AttemptFields attemptFields, SprayFinder sprayFinder) {
            this.accountField = accountField;
            this.sameFields = sameFields;
            this.gapTicks = gapTicks;
            this.places = places;
            this.attemptFields = attemptFields;
            this.sprayFinder = sprayFinder;
        }

        // The runs of attempts, each in the clock's order, and Sprays. countedOnly:
        // attempts that make no run, and count for a success alone. hostChanges: the places
        // the host started or stopped at. Gives each of accepted its RefusedBefore.
        // An attempt made on the examined host itself, or from a host its record
        // does not name, counts for none.
        public List<List<RefusedAttempt>> Find(List<RefusedAttempt> attempts, List<RefusedAttempt> countedOnly, List<AcceptedAttempt> accepted,
                List<long> hostChanges, CancellationToken stop) {
            Mark[] marks = PutInOrder(attempts, countedOnly, accepted, hostChanges, stop);
            FindSprays(marks, stop);
            for (int i = 0; i < marks.Length; i++) {
                if (i % MarksBetweenChecks == 0) { stop.ThrowIfCancellationRequested(); }
                Mark mark = marks[i];
                if (mark.Accepted != null) {
                    AddAccepted(mark.Accepted, i, InstallationOf(mark.Accepted.Record));
                } else if (mark.Refused != null) {
                    AddRefused(mark.Refused, i, mark.MakesRun, InstallationOf(mark.Refused.Record));
                } else {
                    installations.Clear();
                }
            }
            return runs;
        }

        private void FindSprays(Mark[] marks, CancellationToken stop) {
            for (int i = 0; i < marks.Length; i++) {
                if (i % MarksBetweenChecks == 0) { stop.ThrowIfCancellationRequested(); }
                Mark mark = marks[i];
                if (mark.Accepted != null) {
                    string account = NameOf(mark.Accepted.Record, ref noAccountAccepted);
                    if (!mark.Accepted.OnHost && !mark.Accepted.IsAnonymous && account != null) { sprayFinder.AddAccepted(mark.Accepted, account, i); }
                } else if (mark.Refused != null) {
                    string place = places.Of(mark.Refused.Record, mark.Refused.OtherSide);
                    string account = NameOf(mark.Refused.Record, ref noAccountRefused);
                    if (mark.MakesRun && NamesAnotherHost(mark.Refused, place) && account != null) { sprayFinder.AddRefused(mark.Refused, account, place, i); }
                } else {
                    sprayFinder.AddHostChange();
                }
            }
            Sprays = sprayFinder.Find(stop);
            foreach (PasswordSpray spray in Sprays) { sprayed.UnionWith(spray.Attempts); }
        }

        private static bool NamesAnotherHost(RefusedAttempt attempt, string place) {
            return place.Length > 0 && place != AttemptPlaces.NotNamed && attempt.OtherSide.Length > 0;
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

        private static void AddAccepted(AcceptedAttempt accepted, int mark, Installation installation) {
            foreach (string place in accepted.Places) { installation.Open.Remove(place); }
            if (accepted.OnHost) { installation.Open.Remove(PlaceOfAccount(accepted.Account)); }
            if (!accepted.IsAnonymous && accepted.Places.Count > 0) { CountBefore(accepted, mark, installation); }
        }

        // Counts for a success the attempts refused from its places since its
        // account's last success from there. An account is told by its name alone: a
        // refused attempt's record gives the domain as the client sent it, often none.
        private static void CountBefore(AcceptedAttempt accepted, int mark, Installation installation) {
            string account = accepted.Account.ToUpperInvariant();
            int last = -1;
            foreach (string place in accepted.Places) { last = Math.Max(last, MarkOf(installation.LastFrom, KeyOf(account, place))); }
            installation.LastFrom[KeyOf(account, accepted.Places[0])] = mark;
            foreach (string place in accepted.Places) {
                int since = Math.Max(last, MarkOf(installation.LastNaming, KeyOf(account, place)));
                installation.LastNaming[KeyOf(account, place)] = mark;
                List<Refusal> refusals;
                if (!installation.Refused.TryGetValue(place, out refusals)) { continue; }
                for (int i = refusals.Count - 1; i >= 0 && refusals[i].Mark > since; i--) {
                    if (accepted.RefusedBefore == null) { accepted.RefusedBefore = new RefusedBefore(); }
                    accepted.RefusedBefore.Add(refusals[i].Attempt, refusals[i].Account, account, place != accepted.Places[0]);
                }
            }
        }

        private static string KeyOf(string account, string place) { return account + "\n" + place; }

        private static int MarkOf(Dictionary<string, int> marks, string key) {
            int mark;
            return marks.TryGetValue(key, out mark) ? mark : -1;
        }

        private void AddRefused(RefusedAttempt attempt, int mark, bool makesRun, Installation installation) {
            string place = places.Of(attempt.Record, attempt.OtherSide);
            bool isNamed = place.Length > 0 && place != AttemptPlaces.NotNamed;
            if (NamesAnotherHost(attempt, place)) { KeepForSuccess(attempt, mark, place, installation); }
            if (!makesRun) {
                if (isNamed) { EndRunOfItsAccount(attempt.Record, place, installation); }
                return;
            }
            if (sprayed.Contains(attempt)) { return; }
            string account = ReadField(attempt.Record, accountField);
            string identity = IdentityOf(attempt, account, place);
            string openPlace = isNamed ? place : PlaceOfAccount(account);
            Dictionary<string, OpenRun> open;
            if (!installation.Open.TryGetValue(openPlace, out open)) {
                open = new Dictionary<string, OpenRun>();
                installation.Open.Add(openPlace, open);
            }
            string key = isNamed ? AccountOf(attempt.Record) : identity;
            OpenRun run;
            if (open.TryGetValue(key, out run) && run.Identity == identity) {
                long pause = attempt.Time.Value.Ticks - run.Attempts[run.Attempts.Count - 1].Time.Value.Ticks;
                if (pause >= 0 && pause < gapTicks) { run.Attempts.Add(attempt); return; }
            }
            run = new OpenRun { Identity = identity, Attempts = new List<RefusedAttempt> { attempt } };
            open[key] = run;
            runs.Add(run.Attempts);
        }

        private void KeepForSuccess(RefusedAttempt attempt, int mark, string place, Installation installation) {
            List<Refusal> refusals;
            if (!installation.Refused.TryGetValue(place, out refusals)) {
                refusals = new List<Refusal>();
                installation.Refused.Add(place, refusals);
            }
            refusals.Add(new Refusal { Attempt = attempt, Account = NameOf(attempt.Record, ref noAccountRefused), Mark = mark });
        }

        // The account a record names, by its name alone, in capitals; null where it
        // names none. noAccount: the texts that do, null until they are asked for.
        private string NameOf(KeptRecord record, ref HashSet<string> noAccount) {
            if (noAccount == null) { noAccount = attemptFields.NoValuesOf(record.Kinds, accountField); }
            object held;
            record.Fields.TryGetValue(accountField, out held);
            string account = PowerShellValue.ReadText(held);
            return noAccount.Contains(account) ? null : account.ToUpperInvariant();
        }

        // An attempt that makes no run ends its account's from its place where it
        // shows another value of the fields that stay the same.
        private void EndRunOfItsAccount(KeptRecord record, string place, Installation installation) {
            Dictionary<string, OpenRun> open;
            if (!installation.Open.TryGetValue(place, out open)) { return; }
            string account = AccountOf(record);
            OpenRun run;
            if (account == null || !open.TryGetValue(account, out run)) { return; }
            KeptRecord first = run.Attempts[0].Record;
            if (Array.Exists(sameFields, delegate(string name) { return IsAnother(record.Fields, first, name); })) { open.Remove(account); }
        }

        private static bool IsAnother(Dictionary<string, object> fields, KeptRecord first, string name) {
            object held;
            return fields.TryGetValue(name, out held) && !string.Equals(PowerShellValue.ReadText(held), ReadField(first, name), StringComparison.OrdinalIgnoreCase);
        }

        // Whether a field of an attempt's record holds a name or a domain.
        private bool IsNamed(KeptRecord record, string name) {
            if (namedFields == null) { namedFields = attemptFields.OfForm(record.Kinds, "name", "domain"); }
            return namedFields.Contains(name);
        }

        // The account a record names, with its domain, in no letter case; null where
        // it leaves out either.
        private string AccountOf(KeptRecord record) {
            object held;
            if (!record.Fields.TryGetValue(accountField, out held)) { return null; }
            string account = PowerShellValue.ReadText(held);
            foreach (string name in sameFields) {
                if (!IsNamed(record, name)) { continue; }
                if (!record.Fields.TryGetValue(name, out held)) { return null; }
                account += "\n" + PowerShellValue.ReadText(held);
            }
            return account.ToUpperInvariant();
        }

        // What the attempts of one run share: the kind of action is told by the
        // logon type, the attribution's basis by the place and the accounts.
        private string IdentityOf(RefusedAttempt attempt, string account, string place) {
            List<string> parts = new List<string> { account.ToUpperInvariant(), place };
            foreach (string name in sameFields) {
                string value = ReadField(attempt.Record, name);
                parts.Add(IsNamed(attempt.Record, name) ? value.ToUpperInvariant() : value);
            }
            parts.Add(string.Join("|", attempt.Row.Accounts));
            return string.Join("\n", parts);
        }

        // Of a record that makes a run, whose every such field is one text.
        private static string ReadField(KeptRecord record, string name) { return (string)PowerShellValue.Unwrap(record.Fields[name]); }
    }
}
