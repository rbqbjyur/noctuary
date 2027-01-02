// SPDX-License-Identifier: 0BSD
// Copyright (C) 2026 by outis
//
// The rows of one kind of action ($FoldedKinds) that are alike in everything but
// the time, folded (Invoke-RepeatFold): those that follow one another are one
// row, in the place of the first. Every step that gives a row something has run,
// so what the rows are alike in is compared, not foretold. A run ends where the
// host started or stopped, where the next action is the kind's pause or more
// after the last, by their times or with what the clock was set back by in
// between, and where its time is before the last's, so that a run's last is never
// before its first. A row that differs is in a run of its own, and what cannot be
// in one is left as it is; neither ends any.
namespace Noctuary.Helpers {
    using System;
    using System.Collections;
    using System.Collections.Generic;
    using System.Net;
    using System.Text;
    using System.Threading;

    public sealed class RepeatFolder {
        private readonly IDictionary kind; // a row of $FoldedKinds
        private readonly string action;
        private readonly string recordKind;
        private readonly string textPart;
        private readonly string sidField;
        private readonly string nameField;
        private readonly string[] keyFields;
        private readonly string endedVia;
        private readonly long pauseTicks;
        private readonly string hostName;
        private readonly HashSet<string> computerSids;
        private readonly AttemptFields attemptFields;

        public int Several;         // the rows of several
        public List<object> OfKind; // and every row of the kind, those among them, once folded

        // fieldRoles, specialValues: $FieldRoles and $SpecialValues by RecordKind
        // (Group-TableRow). hostName: the examined host's, "" where not known.
        // computerSids: $Run.ComputerAccountSids.
        public RepeatFolder(IDictionary foldedKind, IDictionary fieldRoles, IDictionary specialValues, string hostName, HashSet<string> computerSids) {
            kind = foldedKind;
            action = PowerShellValue.ReadText(kind["Action"]);
            recordKind = PowerShellValue.ReadText(kind["RecordKind"]);
            textPart = PowerShellValue.ReadText(kind["TextPart"]);
            sidField = PowerShellValue.ReadText(kind["SidField"]);
            nameField = PowerShellValue.ReadText(kind["NameField"]);
            keyFields = PowerShellValue.ReadTexts(kind["KeyFields"]);
            endedVia = PowerShellValue.ReadText(kind["EndedVia"]);
            pauseTicks = PowerShellValue.ReadNumber(kind["PauseSeconds"]) * TimeSpan.TicksPerSecond;
            this.hostName = hostName;
            this.computerSids = computerSids;
            attemptFields = new AttemptFields(DetailTables.ReadFieldRoles(fieldRoles), DetailTables.ReadNoValues(specialValues));
        }

        // Whether a row is of the kind: its action, by a record that has the part of a
        // text that the kind names, and where it names an account, by one that the
        // records show, or a sign, to be another host's computer account
        // (Get-ComputerAccountSid). Its name is asked only whether it is the examined
        // host's own, which cannot be told where the host's is not known.
        public bool IsOfKind(Row row) {
            if (row.Actions[0] != action) { return false; }
            KeptRecord record = RowTimes.ReadRecord(row.Records[0]);
            if (Array.IndexOf(record.Kinds, recordKind) < 0) { return false; }
            if (textPart.Length > 0 && !record.Fields.ContainsKey(textPart)) { return false; }
            if (sidField.Length == 0) { return true; }
            return hostName.Length > 0 && computerSids.Contains(ReadField(record, sidField))
                && !ClauseEvaluator.IsHostAccount(ReadField(record, nameField), hostName);
        }

        // The rows with every run folded, or null where none has several actions.
        // runningPeriods: $Run.RunningPeriods. windowCaveats: $PeriodCaveats' words,
        // told anew of the run.
        public List<object> Fold(IList rows, object[] runningPeriods, string[] windowCaveats, CancellationToken stop) {
            List<Row> candidates = new List<Row>();
            List<object> ofKind = new List<object>();
            foreach (object given in StopChecks.Each(ReadRows(rows), stop)) {
                Row row = (Row)given;
                if (!IsOfKind(row)) { continue; }
                ofKind.Add(row);
                if (CanRepeat(row)) { candidates.Add(row); }
            }

            Dictionary<Row, Row> inPlaceOf = new Dictionary<Row, Row>(); // a row, by reference, to the one in its place; null for none
            foreach (List<Row> run in FindRuns(candidates, AttemptRunFolder.HostChangesOf(runningPeriods), windowCaveats, stop)) {
                if (run.Count == 1) { continue; }
                Several++;
                foreach (Row row in run) { inPlaceOf[row] = null; }
                inPlaceOf[run[0]] = RepeatRow.Make(run, kind, endedVia, attemptFields, windowCaveats, stop);
            }
            OfKind = AttemptRunFolder.PutInPlace(ofKind, inPlaceOf, stop);
            return Several == 0 ? null : AttemptRunFolder.PutInPlace(rows, inPlaceOf, stop);
        }

        private static IEnumerable<object> ReadRows(IList rows) { foreach (object row in rows) { yield return PowerShellValue.Unwrap(row); } }

        // Whether nothing but times would be lost of a row in a run: records of the
        // kind alone, when each was written, and what it took in of its session's end.
        // A logon after refused ones, which says so, and a session that lasted longer
        // than the pause stand apart. So does a row with a record that has no value in
        // a key field, or another than the first: what is not known is not the same.
        private bool CanRepeat(Row row) {
            if (row.Time == null || row.OrderTicks < 0 || row.RefusedBefore != null) { return false; }
            KeptRecord first = RowTimes.ReadRecord(row.Records[0]);
            foreach (object given in row.Records) {
                KeptRecord record = RowTimes.ReadRecord(given);
                if (Array.IndexOf(record.Kinds, recordKind) < 0) { return false; }
                foreach (string field in keyFields) {
                    string value = ReadField(record, field);
                    if (value != ReadField(first, field) || attemptFields.NoValuesOf(record.Kinds, field).Contains(value)) { return false; }
                }
            }
            foreach (object given in row.OtherTimes) { if (PowerShellValue.ReadText(PowerShellValue.ReadTable(given)["Label"]) != row.TimeLabel) { return false; } }
            foreach (object given in row.CrossReferences) {
                IDictionary reference = PowerShellValue.ReadTable(given);
                if (!PowerShellValue.ReadFlag(reference["TakenIn"]) || PowerShellValue.ReadText(reference["Via"]) != endedVia) { return false; }
            }
            long? length = RepeatRow.LengthOf(row, endedVia);
            return length == null || length.Value <= pauseTicks;
        }

        // Each in the clock's order.
        private List<List<Row>> FindRuns(List<Row> rows, List<long> hostChanges, string[] windowCaveats, CancellationToken stop) {
            List<List<Row>> runs = new List<List<Row>>();
            rows.Sort(CompareByClock);
            hostChanges.Sort();
            int nextChange = 0;
            Dictionary<string, List<Row>> open = new Dictionary<string, List<Row>>(); // the runs not ended, by what their rows are alike in
            foreach (Row row in StopChecks.Each(rows, stop)) {
                // A start or stop at a row's own place comes before it.
                while (nextChange < hostChanges.Count && hostChanges[nextChange] <= row.OrderTicks) { open.Clear(); nextChange++; }
                string key = KeyOf(row, windowCaveats);
                List<Row> run;
                if (open.TryGetValue(key, out run)) {
                    Row last = run[run.Count - 1];
                    long pause = row.Time.Value.Ticks - last.Time.Value.Ticks;
                    // Places leave out every change to the clock: with it set back, more than the times tell.
                    if (pause >= 0 && Math.Max(pause, row.OrderTicks - last.OrderTicks) < pauseTicks) { run.Add(row); continue; }
                }
                run = new List<Row> { row };
                open[key] = run;
                runs.Add(run);
            }
            return runs;
        }

        private static int CompareByClock(Row left, Row right) {
            int byPlace = left.OrderTicks.CompareTo(right.OrderTicks);
            return byPlace != 0 ? byPlace : RowTimes.ReadRecord(left.Records[0]).Id.CompareTo(RowTimes.ReadRecord(right.Records[0]).Id);
        }

        // What the rows of one run are alike in: all that is shown of one, bar its
        // time, its own values and how its period lies to the date window.
        private string KeyOf(Row row, string[] windowCaveats) {
            KeptRecord record = RowTimes.ReadRecord(row.Records[0]);
            HashSet<string> addressFields = attemptFields.OfForm(record.Kinds, "address");
            StringBuilder key = new StringBuilder();
            foreach (string field in keyFields) {
                string value = ReadField(record, field);
                IPAddress address = addressFields.Contains(field) ? FieldTest.ReadAddress(value) : null; // the same one however it is written
                Add(key, address == null ? value : address.ToString());
            }
            Add(key, row.Actions);
            Add(key, record.Installation);
            Add(key, row.TimeLabel, row.TimeKnownUtc ? "UTC" : "");
            Add(key, row.ExaminedSide, row.OtherSide);
            Add(key, row.Accounts);
            Add(key, row.AttributionBasis, row.AttributionNote);
            Add(key, row.ActiveWindows);
            Add(key, Array.ConvertAll(row.Matches, delegate(object given) {
                RowMatch match = (RowMatch)PowerShellValue.Unwrap(given);
                return match.Name + "\t" + match.Indicator + "\t" + match.Addition;
            }));
            Add(key, Array.ConvertAll(row.Untested, delegate(object given) { return PowerShellValue.ReadText(PowerShellValue.ReadTable(given)["Set"]); }));
            Add(key, row.Techniques);
            Add(key, row.Tactics);
            Add(key, row.Criticality, row.DroppedBy);
            Add(key, RepeatRow.WithoutWindow(row.Caveats, windowCaveats));
            return key.ToString();
        }

        private static void Add(StringBuilder key, params string[] values) { key.Append(string.Join("\n", values)).Append('\0'); }

        private static string ReadField(KeptRecord record, string name) {
            object held;
            record.Fields.TryGetValue(name, out held);
            return string.Join("\n", PowerShellValue.ReadTexts(held));
        }
    }
}
