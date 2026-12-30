// SPDX-License-Identifier: 0BSD
// Copyright (C) 2026 by outis
//
// Puts on the row of each logon that got in after refused ones RefusedBefore:
// @{ Own; Others; RecordKind }. Own: those for the logon's own account, @{ Count;
// First; Last }, First and Last each a time, @{ Time; KnownUtc }; Others: those for
// other accounts, with Accounts, for how many; each null for none. With a caveat
// where one of them is outside the date window, one where only the client's
// name ties one to the logon's address, and one where a record names no account:
// that one is in neither, and alone gives the caveat and no RefusedBefore. The row is the logon's own, or the one its
// own folded into, else the first its record stands in, such as a reconnect's. Of
// two such logons on one row the one with the larger number for its own account
// stands, or with as many the larger for others, with its times and caveats. None
// for a logon from an address of the examined host's (OtherSidePlace).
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
                if (!mostOf.TryGetValue(row, out most) || IsMore(one.RefusedBefore, most)) { mostOf[row] = one.RefusedBefore; }
            }
            foreach (KeyValuePair<Row, RefusedBefore> pair in StopChecks.Each(mostOf, stop)) { WriteOne(pair.Key, pair.Value, recordKind); }
        }

        private static bool IsMore(RefusedBefore one, RefusedBefore other) {
            return one.Own.Count != other.Own.Count ? one.Own.Count > other.Own.Count : one.Others.Count > other.Others.Count;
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
            if (before.HasUnnamed) { RowCaveats.Add(row, "account: refused logons before it not counted, their records naming no account"); }
            if (before.Own.Count + before.Others.Count == 0) { return; }
            row.RefusedBefore = new Hashtable(StringComparer.OrdinalIgnoreCase);
            row.RefusedBefore["RecordKind"] = recordKind;
            row.RefusedBefore["Own"] = TableOf(before.Own);
            Hashtable others = TableOf(before.Others);
            if (others != null) { others["Accounts"] = before.OtherAccounts.Count; }
            row.RefusedBefore["Others"] = others;
            if (before.HasOutside) { RowCaveats.Add(row, "record: outside the date window, used for the refused logons before it"); }
            if (before.ByName) { RowCaveats.Add(row, "host: refused logons before it counted by the client's name, their records giving no address"); }
        }

        private static Hashtable TableOf(RefusedSpan span) {
            if (span.Count == 0) { return null; }
            Hashtable table = new Hashtable(StringComparer.OrdinalIgnoreCase);
            table["Count"] = span.Count;
            table["First"] = AttemptRunRow.TimeOf(span.First);
            table["Last"] = AttemptRunRow.TimeOf(span.Last);
            return table;
        }
    }
}
