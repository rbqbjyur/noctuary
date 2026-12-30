// SPDX-License-Identifier: 0BSD
// Copyright (C) 2026 by outis
//
// Puts on the row of each logon that got in directly after refused ones
// RefusedBefore: @{ Count; First; Last; RecordKind }, First and Last each a
// time, @{ Time; KnownUtc }; with a caveat where one of them is outside the
// date window, and one where only the client's name ties one to the logon's
// address. The row is the logon's own, or the one its own folded into, else the
// first its record stands in, such as a reconnect's. Of two such logons on one
// row the larger number stands, with its times and caveats. None for a logon
// from an address of the examined host's (OtherSidePlace).
namespace Noctuary.Helpers {
    using System;
    using System.Collections;
    using System.Collections.Generic;
    using System.Threading;

    internal sealed class RefusedBeforeRows {
        // The row found for a logon's record.
        private sealed class Found { public Row Row; public bool IsOwn; }

        private const int RowsBetweenChecks = 1000; // for a stop

        private readonly Dictionary<int, Found> foundOf = new Dictionary<int, Found>(); // by the Id of the logon's record

        // held: the examined host's addresses. recordKind: the refused attempts'.
        public static void Write(IList rows, List<AcceptedAttempt> accepted, string[] held, string recordKind, CancellationToken stop) {
            List<AcceptedAttempt> after = new List<AcceptedAttempt>();
            foreach (AcceptedAttempt one in StopChecks.Each(accepted, stop)) { if (one.RefusedBefore != null) { after.Add(one); } }
            if (after.Count > 0) { new RefusedBeforeRows().WriteAll(rows, after, held, recordKind, stop); }
        }

        private void WriteAll(IList rows, List<AcceptedAttempt> after, string[] held, string recordKind, CancellationToken stop) {
            foreach (AcceptedAttempt one in StopChecks.Each(after, stop)) { foundOf[one.Record.Id] = new Found(); }
            for (int i = 0; i < rows.Count; i++) {
                if (i % RowsBetweenChecks == 0) { stop.ThrowIfCancellationRequested(); }
                Row row = (Row)PowerShellValue.Unwrap(rows[i]);
                if (row.OtherSide.Length > 0) { FindIn(row); }
            }

            Dictionary<Row, RefusedBefore> mostOf = new Dictionary<Row, RefusedBefore>(); // by reference
            foreach (AcceptedAttempt one in StopChecks.Each(after, stop)) {
                Row row = foundOf[one.Record.Id].Row;
                if (row == null || new OtherSidePlace(row.OtherSide, held).IsHeld) { continue; }
                RefusedBefore most;
                if (!mostOf.TryGetValue(row, out most) || one.RefusedBefore.Count > most.Count) { mostOf[row] = one.RefusedBefore; }
            }
            foreach (KeyValuePair<Row, RefusedBefore> pair in StopChecks.Each(mostOf, stop)) { WriteOne(pair.Key, pair.Value, recordKind); }
        }

        private void FindIn(Row row) {
            for (int i = 0; i < row.Records.Length; i++) {
                Found found;
                if (!foundOf.TryGetValue(RowTimes.ReadRecord(row.Records[i]).Id, out found) || found.IsOwn) { continue; }
                found.IsOwn = RowTimes.ReadTrace(row.Traces[i], "Part") == "foundational";
                if (found.IsOwn || found.Row == null) { found.Row = row; }
            }
            foreach (object given in row.CrossReferences) {
                IDictionary reference = PowerShellValue.ReadTable(given);
                Found found;
                if (!PowerShellValue.ReadFlag(reference["TakenIn"]) || !foundOf.TryGetValue(RowTimes.ReadRecord(reference["Record"]).Id, out found)) { continue; }
                found.IsOwn = true;
                found.Row = row;
            }
        }

        private static void WriteOne(Row row, RefusedBefore before, string recordKind) {
            row.RefusedBefore = new Hashtable(StringComparer.OrdinalIgnoreCase);
            row.RefusedBefore["Count"] = before.Count;
            row.RefusedBefore["RecordKind"] = recordKind;
            row.RefusedBefore["First"] = AttemptRunRow.TimeOf(before.First);
            row.RefusedBefore["Last"] = AttemptRunRow.TimeOf(before.Last);
            if (before.HasOutside) { RowCaveats.Add(row, "record: outside the date window, used for the refused logons before it"); }
            if (before.ByName) { RowCaveats.Add(row, "host: refused logons before it counted by the client's name, their records giving no address"); }
        }
    }
}
