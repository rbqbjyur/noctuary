// SPDX-License-Identifier: 0BSD
// Copyright (C) 2026 by outis
//
// The name of the account a SID is of, at a time (Get-NameOfSid makes it): an
// account has another name once it or its host is renamed, and a record that gives
// the SID alone does not say which one it had. A logon session gives the name it
// had from then on, until a later one gives another.
namespace Noctuary.Helpers {
    using System;
    using System.Collections;
    using System.Collections.Generic;

    public sealed class AccountNames {
        private sealed class Given { public long Ticks; public string Name; }

        private readonly Dictionary<string, string> nameAtAnyTime = new Dictionary<string, string>(StringComparer.OrdinalIgnoreCase);
        // By SID, each name with the place it is first given at, by place; two after
        // each other are never the same.
        private readonly Dictionary<string, List<Given>> givenNames = new Dictionary<string, List<Given>>(StringComparer.OrdinalIgnoreCase);

        // sessions: $Run.LogonSessions. The name of one with no time counts only for a
        // SID that no session with a time names, the first of them.
        public AccountNames(IEnumerable sessions) {
            Dictionary<string, string> undated = new Dictionary<string, string>(StringComparer.OrdinalIgnoreCase);
            foreach (object given in sessions) {
                LogonSession session = (LogonSession)PowerShellValue.Unwrap(given);
                if (session.Sid.Length == 0 || session.Account.Length == 0) { continue; }
                if (session.StartTicks >= 0) { Add(session, session.StartTicks); }
                if (session.EndTicks >= 0) { Add(session, session.EndTicks); }
                if (session.StartTicks < 0 && session.EndTicks < 0 && !undated.ContainsKey(session.Sid)) { undated.Add(session.Sid, session.Account); }
            }
            foreach (List<Given> names in givenNames.Values) { KeepChanges(names); }
            foreach (KeyValuePair<string, string> one in undated) { AddAtAnyTime(one.Key, one.Value); }
        }

        private void Add(LogonSession session, long ticks) {
            List<Given> names;
            if (!givenNames.TryGetValue(session.Sid, out names)) {
                names = new List<Given>();
                givenNames.Add(session.Sid, names);
            }
            names.Add(new Given { Ticks = ticks, Name = session.Account });
        }

        // Two names of one place: by their characters, so that a run gives the same each time.
        private static void KeepChanges(List<Given> names) {
            names.Sort(delegate(Given one, Given other) {
                int byPlace = one.Ticks.CompareTo(other.Ticks);
                return byPlace != 0 ? byPlace : string.CompareOrdinal(one.Name, other.Name);
            });
            int kept = 1;
            for (int i = 1; i < names.Count; i++) {
                if (!string.Equals(names[i].Name, names[kept - 1].Name, StringComparison.OrdinalIgnoreCase)) { names[kept++] = names[i]; }
            }
            names.RemoveRange(kept, names.Count - kept);
        }

        // Gives a SID that has none so far one name for all times.
        public void AddAtAnyTime(string sid, string name) {
            if (!givenNames.ContainsKey(sid) && !nameAtAnyTime.ContainsKey(sid)) { nameAtAnyTime.Add(sid, name); }
        }

        // Gives a SID one name for all times, whatever a session says.
        public void SetAtAnyTime(string sid, string name) {
            givenNames.Remove(sid);
            nameAtAnyTime[sid] = name;
        }

        // The last name given up to a place on the host's clock, else the first after
        // it; with no place (-1), the last. Null for a SID that nothing names.
        public string Find(string sid, long ticks) {
            string name;
            if (nameAtAnyTime.TryGetValue(sid, out name)) { return name; }
            List<Given> names;
            if (!givenNames.TryGetValue(sid, out names)) { return null; }
            if (ticks < 0) { return names[names.Count - 1].Name; }
            name = names[0].Name;
            foreach (Given given in names) {
                if (given.Ticks > ticks) { break; }
                name = given.Name;
            }
            return name;
        }
    }
}
