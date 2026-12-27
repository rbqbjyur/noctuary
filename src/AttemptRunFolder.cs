// SPDX-License-Identifier: 0BSD
// Copyright (C) 2026 by outis
//
// The rows of refused attempts, folded (Invoke-RefusedLogonRun): of the rows of
// one kind of attempt ($AttemptRuns), every run of several is one row, in the
// place of its first. A row that is not one attempt by one record that holds
// the account and the reason, whatever that attempt took in, or that has no
// place on the clock, is left as it is. A logon that got in directly after
// refused ones gets their number, for which those outside the date window count
// too.
namespace HELPER_NAMESPACE {
    using System;
    using System.Collections;
    using System.Collections.Generic;
    using System.Net;
    using System.Threading;

    public sealed class AttemptRunFolder {
        private const int ItemsBetweenChecks = 1000; // for a stop, and for the count

        // A row of $AttemptRuns.
        private readonly string action;
        private readonly string refusedKind;
        private readonly string acceptedKind;
        private readonly string anonymousKind;
        private readonly string accountField;
        private readonly string[] sameFields;

        private readonly Dictionary<string, List<string>> broaderActions;
        private readonly HostNaming hostNaming;
        private readonly AttemptPlaces places;
        private readonly AttemptFields attemptFields;
        private readonly AttemptRunFinder finder;
        private readonly string[] heldAddresses; // the examined host's
        private readonly Dictionary<string, bool> isOfAction = new Dictionary<string, bool>(); // a kind of action to whether it is one of the attempts'

        public int Seen;    // the rows that show such an attempt
        public int Folded;  // those of them that are in a run of several
        public int Several; // and the rows of those runs

        // attemptRun: a row of $AttemptRuns. fieldRoles, specialValues, broaderActions:
        // $FieldRoles and $SpecialValues by RecordKind and $BroaderActions by
        // Narrower (Group-TableRow). hostFacts: $Run.HostFacts. gap: $RefusedLogonGap.
        public AttemptRunFolder(IDictionary attemptRun, IDictionary fieldRoles, IDictionary specialValues, IDictionary broaderActions,
                IDictionary hostFacts, TimeSpan gap) {
            action = PowerShellValue.ReadText(attemptRun["Action"]);
            refusedKind = PowerShellValue.ReadText(attemptRun["RecordKind"]);
            acceptedKind = PowerShellValue.ReadText(attemptRun["EndedBy"]);
            anonymousKind = PowerShellValue.ReadText(attemptRun["Anonymous"]);
            accountField = PowerShellValue.ReadText(attemptRun["AccountField"]);
            sameFields = PowerShellValue.ReadTexts(attemptRun["SameFields"]);
            this.broaderActions = DetailTables.ReadBroaderActions(broaderActions);
            Dictionary<string, List<DetailTables.FieldRole>> roles = DetailTables.ReadFieldRoles(fieldRoles);
            hostNaming = new HostNaming(fieldRoles, specialValues, hostFacts);
            places = new AttemptPlaces(roles, hostNaming, new HostValues(specialValues, null));
            attemptFields = new AttemptFields(roles, DetailTables.ReadNoValues(specialValues));
            finder = new AttemptRunFinder(accountField, sameFields, gap.Ticks, places, attemptFields);
            List<string> held = new List<string>();
            foreach (string text in PowerShellValue.ReadTexts(hostFacts["Addresses"])) {
                IPAddress address = FieldTest.ReadAddress(text);
                if (address != null) { held.Add(address.ToString()); }
            }
            heldAddresses = held.ToArray();
        }

        // The rows with every run folded, or null where none has several attempts.
        // recordsByKind: $Run.RecordsByKind, null in a run that read none.
        // runningPeriods: $Run.RunningPeriods. timeKnownUtc: whether the time an
        // event was written is known to be UTC. counts: the rows done and their
        // number.
        public List<object> Fold(IList rows, Dictionary<string, List<object>> recordsByKind, object[] runningPeriods, bool timeKnownUtc,
                long[] counts, CancellationToken stop) {
            List<RefusedAttempt> attempts = new List<RefusedAttempt>();
            List<RefusedAttempt> countedOnly = ReadOutside(RecordsOf(recordsByKind, refusedKind), timeKnownUtc, stop);
            ReadRows(rows, attempts, countedOnly, counts, stop);
            List<AcceptedAttempt> accepted = ReadAccepted(RecordsOf(recordsByKind, acceptedKind), stop);
            List<List<RefusedAttempt>> runs = finder.Find(attempts, countedOnly, accepted, HostChangesOf(runningPeriods), stop);
            RefusedBeforeRows.Write(rows, accepted, heldAddresses, refusedKind, stop);

            Dictionary<Row, Row> inPlaceOf = new Dictionary<Row, Row>(); // a row, by reference, to the one in its place; null for none
            foreach (List<RefusedAttempt> run in StopChecks.Each(runs, stop)) {
                if (run.Count == 1) { continue; }
                Several++;
                foreach (RefusedAttempt attempt in StopChecks.Each(run, stop)) { inPlaceOf[attempt.Row] = null; }
                inPlaceOf[run[0].Row] = AttemptRunRow.Make(run, attemptFields, hostNaming, stop);
            }
            Folded = inPlaceOf.Count;
            return Several == 0 ? null : PutInPlace(rows, inPlaceOf, stop);
        }

        private static List<object> RecordsOf(Dictionary<string, List<object>> recordsByKind, string kind) {
            List<object> records;
            return recordsByKind != null && recordsByKind.TryGetValue(kind, out records) ? records : new List<object>();
        }

        // The attempts outside the date window, which have no row in the timeline.
        private List<RefusedAttempt> ReadOutside(List<object> records, bool timeKnownUtc, CancellationToken stop) {
            List<RefusedAttempt> outside = new List<RefusedAttempt>();
            for (int i = 0; i < records.Count; i++) {
                if (i % ItemsBetweenChecks == 0) { stop.ThrowIfCancellationRequested(); }
                KeptRecord record = RowTimes.ReadRecord(records[i]);
                if (record.Placement != "Outside" || record.OrderTicks < 0) { continue; }
                outside.Add(new RefusedAttempt(record, places.OtherSideOf(record), timeKnownUtc));
            }
            return outside;
        }

        // Shares out the rows of such attempts: those that can be in a run, and
        // those that only count.
        private void ReadRows(IList rows, List<RefusedAttempt> attempts, List<RefusedAttempt> countedOnly, long[] counts, CancellationToken stop) {
            counts[1] += rows.Count;
            for (int i = 0; i < rows.Count; i++) {
                Row row = (Row)PowerShellValue.Unwrap(rows[i]);
                if (ShowsAttempt(row)) {
                    Seen++;
                    if (row.OrderTicks >= 0) { (IsWhole(row) ? attempts : countedOnly).Add(new RefusedAttempt(row)); }
                }
                if ((i + 1) % ItemsBetweenChecks == 0) {
                    Interlocked.Add(ref counts[0], ItemsBetweenChecks);
                    stop.ThrowIfCancellationRequested();
                }
            }
            Interlocked.Add(ref counts[0], rows.Count % ItemsBetweenChecks);
        }

        private bool ShowsAttempt(Row row) {
            if (Array.IndexOf(RowTimes.ReadRecord(row.Records[0]).Kinds, refusedKind) < 0) { return false; }
            bool isAttempt;
            if (!isOfAction.TryGetValue(row.Actions[0], out isAttempt)) {
                List<string> actions = new List<string> { row.Actions[0] };
                DetailTables.AddBroaderActions(actions, broaderActions);
                isAttempt = actions.Contains(action);
                isOfAction.Add(row.Actions[0], isAttempt);
            }
            return isAttempt;
        }

        private bool IsWhole(Row row) {
            if (row.Records.Length != 1 || row.OtherTimes.Length != 0) { return false; }
            foreach (object reference in row.CrossReferences) {
                if (!PowerShellValue.ReadFlag(PowerShellValue.ReadTable(reference)["TakenIn"])) { return false; }
            }
            KeptRecord record = RowTimes.ReadRecord(row.Records[0]);
            return HoldsOneText(record, accountField) && Array.TrueForAll(sameFields, delegate(string name) { return HoldsOneText(record, name); });
        }

        private static bool HoldsOneText(KeptRecord record, string name) {
            object held;
            return record.Fields.TryGetValue(name, out held) && PowerShellValue.Unwrap(held) is string;
        }

        private List<AcceptedAttempt> ReadAccepted(List<object> records, CancellationToken stop) {
            List<AcceptedAttempt> accepted = new List<AcceptedAttempt>();
            for (int i = 0; i < records.Count; i++) {
                if (i % ItemsBetweenChecks == 0) { stop.ThrowIfCancellationRequested(); }
                KeptRecord record = RowTimes.ReadRecord(records[i]);
                if (record.OrderTicks < 0) { continue; }
                object account;
                record.Fields.TryGetValue(accountField, out account);
                accepted.Add(places.Accept(record, PowerShellValue.ReadText(account), Array.IndexOf(record.Kinds, anonymousKind) >= 0));
            }
            return accepted;
        }

        // The places the host started or stopped at.
        private static List<long> HostChangesOf(object[] runningPeriods) {
            List<long> changes = new List<long>();
            foreach (object given in PowerShellValue.ReadList(runningPeriods)) {
                IDictionary period = PowerShellValue.ReadTable(given);
                changes.Add(PowerShellValue.ReadNumber(period["StartTicks"]));
                if (PowerShellValue.ReadFlag(period["EndKnown"])) { changes.Add(PowerShellValue.ReadNumber(period["EndTicks"])); }
            }
            return changes;
        }

        private static List<object> PutInPlace(IList rows, Dictionary<Row, Row> inPlaceOf, CancellationToken stop) {
            List<object> kept = new List<object>(rows.Count);
            for (int i = 0; i < rows.Count; i++) {
                if (i % ItemsBetweenChecks == 0) { stop.ThrowIfCancellationRequested(); }
                object given = rows[i];
                Row inPlace;
                if (!inPlaceOf.TryGetValue((Row)PowerShellValue.Unwrap(given), out inPlace)) { kept.Add(given); } else if (inPlace != null) { kept.Add(inPlace); }
            }
            return kept;
        }
    }
}
