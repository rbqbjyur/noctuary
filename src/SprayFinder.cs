// SPDX-License-Identifier: 0BSD
// Copyright (C) 2026 by outis
//
// The password sprays among refused attempts. One is a set of attempts refused
// from one place, with one value in each of the fields a spray shares, no
// longer apart from one to the next than the pause, for at least so many
// accounts, and for none of them as often as there are accounts: an account
// tried that often is a brute force on it, or its user's own mistakes, and is
// taken out first. What is left once it is out is looked at anew, so that no
// attempt taken out holds others together. A start or stop of the host and a
// clock set back end one; a logon that got in does not.
namespace Noctuary.Helpers {
    using System;
    using System.Collections.Generic;
    using System.Threading;

    internal sealed class SprayFinder {
        private sealed class Attempt {
            public RefusedAttempt Refused;
            public string Account; // its name in capitals
            public string Place;   // AttemptPlaces.Of
            public int Mark;       // its place in the clock's order
            public int Stretch;    // the times the host started or stopped before it
        }

        private sealed class Accepted {
            public AcceptedAttempt Logon;
            public string Account; // its name in capitals
            public int Mark;
            public int Stretch;
        }

        private readonly string accountField;
        private readonly string[] sharedFields;
        private readonly long pauseTicks;
        private readonly int leastAccounts;
        private readonly Dictionary<string, List<Attempt>> attemptsOf = new Dictionary<string, List<Attempt>>(); // by what one spray shares, each in the clock's order
        private readonly Dictionary<string, List<Accepted>> acceptedFrom = new Dictionary<string, List<Accepted>>(); // by installation, place and the shared fields, the same
        private readonly Dictionary<string, int> firstFrom = new Dictionary<string, int>(); // the mark of an account's first such logon from there, by the same with its name
        private int stretch;

        // accountField: AttemptRunFinder's. sharedFields: SpraySameFields of a row of
        // $AttemptRuns. pauseTicks: $SprayPause. leastAccounts: $SprayLeastAccounts.
        public SprayFinder(string accountField, string[] sharedFields, long pauseTicks, int leastAccounts) {
            this.accountField = accountField;
            this.sharedFields = sharedFields;
            this.pauseTicks = pauseTicks;
            this.leastAccounts = leastAccounts;
        }

        // What follows is added in the clock's order, each with its place in it.

        public void AddHostChange() { stretch++; }

        // An attempt that makes a run, from a place that names another host.
        // account: its name in capitals.
        public void AddRefused(RefusedAttempt refused, string account, string place, int mark) {
            string key = KeyOf(refused.Record, place) + "\n" + string.Join("|", refused.Row.Accounts);
            ListOf(attemptsOf, key).Add(new Attempt { Refused = refused, Account = account, Place = place, Mark = mark, Stretch = stretch });
        }

        // A logon that got in from another host. account: as AddRefused's.
        public void AddAccepted(AcceptedAttempt logon, string account, int mark) {
            foreach (string place in new HashSet<string>(logon.Places)) {
                string key = KeyOf(logon.Record, place);
                ListOf(acceptedFrom, key).Add(new Accepted { Logon = logon, Account = account, Mark = mark, Stretch = stretch });
                if (!firstFrom.ContainsKey(key + "\n" + account)) { firstFrom.Add(key + "\n" + account, mark); }
            }
        }

        private string KeyOf(KeptRecord record, string place) {
            return record.Installation + "\n" + place + "\n" + string.Join("\n", Array.ConvertAll(sharedFields, delegate(string name) { return ReadField(record, name); }));
        }

        private static string ReadField(KeptRecord record, string name) {
            object held;
            return record.Fields.TryGetValue(name, out held) ? PowerShellValue.ReadText(held) : "";
        }

        private static List<T> ListOf<T>(Dictionary<string, List<T>> lists, string key) {
            List<T> list;
            if (!lists.TryGetValue(key, out list)) {
                list = new List<T>();
                lists.Add(key, list);
            }
            return list;
        }

        public List<PasswordSpray> Find(CancellationToken stop) {
            List<PasswordSpray> sprays = new List<PasswordSpray>();
            foreach (List<Attempt> together in attemptsOf.Values) {
                Stack<List<Attempt>> toLookAt = new Stack<List<Attempt>>(SplitAtPauses(together));
                while (toLookAt.Count > 0) {
                    stop.ThrowIfCancellationRequested();
                    List<Attempt> group = toLookAt.Pop();
                    HashSet<string> accounts = AccountsTriedSeldom(group);
                    if (accounts.Count < leastAccounts) { continue; }
                    List<Attempt> left = group.FindAll(delegate(Attempt one) { return accounts.Contains(one.Account); });
                    if (left.Count == group.Count) { sprays.Add(MakeSpray(group)); continue; }
                    foreach (List<Attempt> part in SplitAtPauses(left)) { toLookAt.Push(part); }
                }
            }
            return sprays;
        }

        private List<List<Attempt>> SplitAtPauses(List<Attempt> attempts) {
            List<List<Attempt>> groups = new List<List<Attempt>>();
            Attempt before = null;
            foreach (Attempt one in attempts) {
                if (before == null || !IsWithinPause(before, one.Refused.Time.Value, one.Stretch)) { groups.Add(new List<Attempt>()); }
                groups[groups.Count - 1].Add(one);
                before = one;
            }
            return groups;
        }

        // Whether a later time is no more than the pause after an attempt, and
        // neither a start or stop of the host nor a clock set back lies between.
        private bool IsWithinPause(Attempt before, DateTime later, int stretchOfLater) {
            long pause = later.Ticks - before.Refused.Time.Value.Ticks;
            return stretchOfLater == before.Stretch && pause >= 0 && pause <= pauseTicks;
        }

        // The accounts of a group without each that has as many attempts as there
        // are accounts, or more, the most first and the number of accounts then one
        // less.
        private static HashSet<string> AccountsTriedSeldom(List<Attempt> group) {
            Dictionary<string, int> attemptsFor = new Dictionary<string, int>();
            foreach (Attempt one in group) {
                int number;
                attemptsFor.TryGetValue(one.Account, out number);
                attemptsFor[one.Account] = number + 1;
            }
            List<KeyValuePair<string, int>> byNumber = new List<KeyValuePair<string, int>>(attemptsFor);
            byNumber.Sort(delegate(KeyValuePair<string, int> one, KeyValuePair<string, int> other) { return other.Value.CompareTo(one.Value); });
            int takenOut = 0;
            while (takenOut < byNumber.Count && byNumber[takenOut].Value >= byNumber.Count - takenOut) { takenOut++; }
            HashSet<string> accounts = new HashSet<string>();
            for (int i = takenOut; i < byNumber.Count; i++) { accounts.Add(byNumber[i].Key); }
            return accounts;
        }

        private PasswordSpray MakeSpray(List<Attempt> group) {
            PasswordSpray spray = new PasswordSpray(sharedFields);
            HashSet<string> refused = new HashSet<string>();
            foreach (Attempt one in group) {
                spray.Attempts.Add(one.Refused);
                if (refused.Add(one.Account)) { spray.RefusedAccounts.Add(ReadField(one.Refused.Record, accountField)); }
            }
            AddLetIn(spray, group[0], group[group.Count - 1], refused);
            return spray;
        }

        // The accounts let in from its place, by such a logon as it tried, from its
        // first attempt on to the pause after its last: one that got in can be the
        // last tried.
        private void AddLetIn(PasswordSpray spray, Attempt first, Attempt last, HashSet<string> refused) {
            string key = KeyOf(first.Refused.Record, first.Place);
            List<Accepted> logons;
            if (!acceptedFrom.TryGetValue(key, out logons)) { return; }
            HashSet<string> told = new HashSet<string>();
            foreach (Accepted one in logons) {
                KeptRecord record = one.Logon.Record;
                if (one.Mark < first.Mark || record.Time == null) { continue; }
                if (one.Mark > last.Mark && !IsWithinPause(last, record.Time.Value, one.Stretch)) { break; }
                bool isFirstFromThere = firstFrom[key + "\n" + one.Account] > first.Mark;
                if ((!isFirstFromThere && !refused.Contains(one.Account)) || !told.Add(one.Account)) { continue; }
                (isFirstFromThere ? spray.GotIn : spray.LetInAsBefore).Add(new PasswordSpray.LetIn { Account = one.Logon.Account, Record = record });
            }
        }
    }
}
