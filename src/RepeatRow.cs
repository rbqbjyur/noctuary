// SPDX-License-Identifier: 0BSD
// Copyright (C) 2026 by outis
//
// The one row of a run of actions alike in everything but the time.
namespace Noctuary.Helpers {
    using System;
    using System.Collections;
    using System.Collections.Generic;
    using System.Collections.Specialized;
    using System.Threading;

    public static class RepeatRow {
        // The first one's row, with every one's records and what each took in, and
        // Repeats: Count, how many; InWindow, with a date window alone, how many of
        // them are in it (Invoke-RepeatFold); Last, the last one's @{ Time; KnownUtc };
        // Shared and Differ, AttemptFields.Share's; Rows, their own rows, which it
        // leaves as they are; Kind, the row of $FoldedKinds; LongestTicks, of sessions
        // the most that one can have lasted, null where none's length is known, and
        // NotKnown, how many have none, both of a kind with EndedVia alone. When the
        // further records of each were written is not told of them all.
        internal static Row Make(List<Row> run, IDictionary kind, string endedVia, AttemptFields attemptFields, string[] windowCaveats, CancellationToken stop) {
            Row row = (Row)run[0].Clone();
            List<object> records = new List<object>();
            List<object> traces = new List<object>();
            List<object> takenIn = new List<object>();
            long? longest = null;
            int notKnown = 0;
            foreach (Row one in run) {
                records.AddRange(one.Records);
                traces.AddRange(one.Traces);
                takenIn.AddRange(one.CrossReferences);
                long? length = LengthOf(one, endedVia);
                if (length == null) { notKnown++; } else if (longest == null || length.Value > longest.Value) { longest = length; }
            }
            OrderedDictionary differ;
            KeptRecord shared = attemptFields.Share(records.ToArray(), out differ, stop);
            row.Records = records.ToArray();
            row.Traces = traces.ToArray();
            row.OtherTimes = Empty.Objects;
            row.CrossReferences = takenIn.ToArray();
            row.Caveats = WithoutWindow(row.Caveats, windowCaveats);
            Row lastRow = run[run.Count - 1];
            Hashtable last = new Hashtable(StringComparer.OrdinalIgnoreCase);
            last["Time"] = lastRow.Time;
            last["KnownUtc"] = lastRow.TimeKnownUtc;
            row.Repeats = new Hashtable(StringComparer.OrdinalIgnoreCase);
            row.Repeats["Count"] = run.Count;
            row.Repeats["Last"] = last;
            row.Repeats["Shared"] = shared;
            row.Repeats["Differ"] = differ;
            row.Repeats["Rows"] = new List<object>(run.ToArray());
            row.Repeats["Kind"] = kind;
            row.Repeats["LongestTicks"] = longest;
            row.Repeats["NotKnown"] = notKnown;
            return row;
        }

        // The most that the session of a row can have lasted, null where its end or
        // the time between them is not known.
        internal static long? LengthOf(Row row, string endedVia) {
            foreach (object given in row.CrossReferences) {
                IDictionary reference = PowerShellValue.ReadTable(given);
                object atMostTicks = PowerShellValue.Unwrap(reference["AtMostTicks"]);
                if (atMostTicks != null && PowerShellValue.ReadText(reference["Via"]) == endedVia) { return (long)atMostTicks; }
            }
            return null;
        }

        // The caveats that do not say how a row's own period lies to the date window.
        internal static string[] WithoutWindow(string[] caveats, string[] windowCaveats) {
            return Array.FindAll(caveats, delegate(string caveat) { return Array.IndexOf(windowCaveats, caveat) < 0; });
        }
    }
}
