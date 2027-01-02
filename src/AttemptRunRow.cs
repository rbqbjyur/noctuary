// SPDX-License-Identifier: 0BSD
// Copyright (C) 2026 by outis
//
// The one row of a run of several attempts.
namespace Noctuary.Helpers {
    using System;
    using System.Collections;
    using System.Collections.Generic;
    using System.Collections.Specialized;
    using System.Threading;

    public static class AttemptRunRow {
        private const int AttemptsBetweenChecks = 1000; // for a stop

        // The first attempt's row, with every attempt's records and caveats, and
        // Attempts: Count, how many; InWindow, with a date window alone, how many of
        // them are in it or on its margin; Last, the last one's @{ Time; KnownUtc };
        // Shared and Differ, AttemptFields.Share's; Rows, the attempts' own rows,
        // which it leaves as they are; MetBy, empty here (Add-MeetingAttempt). Each
        // record an attempt took in is on the run's row, its entry of
        // CrossReferences a copy with Attempt, the attempt's place in Rows, in their
        // order. The other side is what all name. Of a password spray Spray too
        // (PasswordSpray.WriteTo).
        internal static Row Make(List<RefusedAttempt> run, AttemptFields attemptFields, HostNaming hostNaming, CancellationToken stop) {
            Row first = run[0].Row;
            Row row = (Row)first.Clone();
            object[] records = new object[run.Count];
            object[] traces = new object[run.Count];
            List<object> rows = new List<object>(run.Count);
            List<string> caveats = new List<string>();
            List<object> takenIn = new List<object>();
            bool isOneSide = true;
            int inWindow = 0;
            for (int i = 0; i < run.Count; i++) {
                if (i % AttemptsBetweenChecks == 0) { stop.ThrowIfCancellationRequested(); }
                Row attempt = run[i].Row;
                records[i] = attempt.Records[0];
                traces[i] = attempt.Traces[0];
                rows.Add(attempt);
                foreach (string caveat in attempt.Caveats) { if (!caveats.Contains(caveat)) { caveats.Add(caveat); } }
                // An attempt has no other entry: AttemptRunFolder.IsWhole.
                foreach (object given in attempt.CrossReferences) {
                    Hashtable entry = (Hashtable)((Hashtable)PowerShellValue.Unwrap(given)).Clone();
                    entry["Attempt"] = i;
                    takenIn.Add(entry);
                }
                if (attempt.Placement != "Outside") { inWindow++; }
                if (attempt.OtherSide != first.OtherSide) { isOneSide = false; }
            }
            OrderedDictionary differ;
            KeptRecord shared = attemptFields.Share(records, out differ, stop);
            row.Records = records;
            row.Traces = traces;
            row.CrossReferences = takenIn.ToArray();
            row.Caveats = caveats.ToArray();
            row.Attempts = new Hashtable(StringComparer.OrdinalIgnoreCase);
            row.Attempts["Count"] = run.Count;
            if (first.Placement.Length > 0) { row.Attempts["InWindow"] = inWindow; }
            row.Attempts["Last"] = TimeOf(run[run.Count - 1]);
            row.Attempts["Shared"] = shared;
            row.Attempts["Differ"] = differ;
            row.Attempts["Rows"] = rows;
            row.Attempts["MetBy"] = new Dictionary<string, object>();
            if (!isOneSide) { row.OtherSide = hostNaming.Of(Shown(row)).OtherSide; }
            return row;
        }

        // What a row that stands for several says of them, its Attempts or its
        // Repeats: Count and Last among them, and in both alike; null for any other.
        public static Hashtable RunOf(Row row) { return row.Attempts ?? row.Repeats; }

        // Of a row of several, one whose only record is what all of them hold, so
        // that no one's own value is given for every one, the end of its session among
        // them.
        public static Row Shown(Row row) {
            Row shown = (Row)row.Clone();
            shown.Records = new object[] { RunOf(row)["Shared"] };
            shown.Traces = new object[] { row.Traces[0] };
            if (row.Repeats != null) { shown.CrossReferences = Empty.Objects; }
            return shown;
        }

        // Of a row of several how many are in the date window, "4,623 of
        // them in the date window"; of a spray, whose Descriptor speaks of accounts,
        // "12 of the refused logons in the date window"; "" where all are, or there
        // is none.
        public static string TellInWindow(Row row) {
            Hashtable run = RunOf(row);
            if (run["InWindow"] == null) { return ""; }
            long inWindow = PowerShellValue.ReadNumber(run["InWindow"]);
            if (inWindow == PowerShellValue.ReadNumber(run["Count"])) { return ""; }
            return (inWindow == 0 ? "none" : OutputText.OfCount(inWindow)) + (run["Spray"] == null ? " of them" : " of the refused logons") + " in the date window";
        }

        // An attempt's time, as a row's Attempts and RefusedBefore hold one:
        // @{ Time; KnownUtc }.
        internal static Hashtable TimeOf(RefusedAttempt attempt) {
            Hashtable time = new Hashtable(StringComparer.OrdinalIgnoreCase);
            time["Time"] = attempt.Time;
            time["KnownUtc"] = attempt.TimeKnownUtc;
            return time;
        }
    }
}
