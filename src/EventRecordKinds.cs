// SPDX-License-Identifier: 0BSD
// Copyright (C) 2026 by outis
//
// What the step 'giving the records their kinds' (Invoke-RecordKind) does with
// every event record the reader handed on: a KeptRecord made of it with its
// payload's fields, its kinds and its placement in the date window, and the
// reader's let go; one of no kind a run reads, or of one that makes no row in this
// build, is counted.
namespace Noctuary.Helpers {
    using System;
    using System.Collections;
    using System.Collections.Generic;
    using System.Management.Automation;
    using System.Threading;

    public sealed class EventRecordKinds {
        private const int RecordsBetweenChecks = 1000; // for a stop, and for the count

        // Set before the first call.
        public KindIndex Kinds;
        public KindIndex PreviousKinds;                     // of a record of Windows.old; null where the input holds no file of it
        public HashSet<string> KindsWithMadeValues;         // the events' own kinds of which PowerShell makes a value from others of the record
        public HashSet<string> KindsWithNoRow = new HashSet<string>(); // the events' own kinds whose records are counted and not kept ($KindsWithNoRow)
        public Dictionary<string, string[]> HeaderValues;   // a kind to the values of the header kept with its fields ($HeaderFields)
        public Dictionary<string, HashSet<string>> PayloadTimes; // an event's own kind to its fields that hold a time

        // The record GiveToMadeValues stopped at, and its event's own kind.
        public KeptRecord InHand;
        public string OwnKind;
        // The reader's record whose payload is being read: not null after an
        // exception only where the payload was the cause.
        public ToolRecord PayloadInHand;
        // The records of no kind and those of KindsWithNoRow, and the ticks of
        // the first and last TimeCreated of both, -1 for none.
        public int NoKindRecords;
        public int NoRowRecords;
        public long NoKindFirst = -1;
        public long NoKindLast = -1;

        private readonly IList handedOn;
        private readonly Func<string, object> parsePayload;
        private readonly List<object> records;
        private readonly Dictionary<string, List<object>> recordsByKind;
        private readonly Dictionary<string, int> timesNotRead;
        private int next;                // the place in handedOn of the record to read next
        private int counted;             // how many of them the run's progress has
        private Hashtable valuesInHand;  // the tool's, of the record in hand
        private EventKinds kindsInHand;  // its event's
        // The date window (SetDateWindow).
        private bool hasDateWindow;
        private DateTime? start;
        private DateTime? end;
        private DateTime? marginStart;
        private DateTime? marginEnd;
        private Dictionary<string, string> placingFields;
        private HashSet<string> utcFields;

        // handedOn: $Run.EventRecords, a copy left out null. serializer:
        // New-PayloadSerializer's, in an assembly this one does not reference,
        // so its method is called by name. records, recordsByKind,
        // timesNotRead: $Run's of these names, written here.
        public EventRecordKinds(IList handedOn, object serializer, List<object> records, Dictionary<string, List<object>> recordsByKind,
                Dictionary<string, int> timesNotRead) {
            this.handedOn = handedOn;
            parsePayload = (Func<string, object>)Delegate.CreateDelegate(typeof(Func<string, object>), PowerShellValue.Unwrap(serializer), "DeserializeObject");
            this.records = records;
            this.recordsByKind = recordsByKind;
            this.timesNotRead = timesNotRead;
        }

        // The run's date window (New-DateWindow), a bound null where not given.
        // placingFields: a kind to the field its row is dated by
        // (Get-PlacingField). utcFields: Get-UtcField's.
        public void SetDateWindow(DateTime? start, DateTime? end, DateTime? marginStart, DateTime? marginEnd,
                Dictionary<string, string> placingFields, HashSet<string> utcFields) {
            hasDateWindow = true;
            this.start = start;
            this.end = end;
            this.marginStart = marginStart;
            this.marginEnd = marginEnd;
            this.placingFields = placingFields;
            this.utcFields = utcFields;
        }

        // Goes on to the next record of KindsWithMadeValues, whose fields the
        // caller adds to before it calls again: a kind can be told by a value made
        // of others. False once every record is done.
        public bool GiveToMadeValues(long[] counts, CancellationToken stop) {
            counts[1] = handedOn.Count;
            if (InHand != null) { PutUnderKinds(); }
            while (true) {
                if (next % RecordsBetweenChecks == 0 || next == handedOn.Count) {
                    Interlocked.Add(ref counts[0], next - counted);
                    counted = next;
                    stop.ThrowIfCancellationRequested();
                }
                if (next == handedOn.Count) { return false; }
                ToolRecord read = (ToolRecord)PowerShellValue.Unwrap(handedOn[next]);
                handedOn[next] = null;
                next++;
                if (read == null || !TakeInHand(read)) { continue; }
                if (KindsWithMadeValues.Contains(OwnKind)) { return true; }
                PutUnderKinds();
            }
        }

        // False for a record of no kind, or of one that makes no row.
        private bool TakeInHand(ToolRecord read) {
            Hashtable values = read.Values;
            string provider = PowerShellValue.ReadText(values["Provider"]);
            int eventId = LanguagePrimitives.ConvertTo<int>(values["EventId"]);
            EventKinds kinds = Kinds.Of(provider, eventId);
            // The payload of neither is read.
            if (kinds == null) { NoKindRecords++; CountTime(read.TimeUtc); return false; }
            if (KindsWithNoRow.Contains(kinds.OwnKind)) { NoRowRecords++; CountTime(read.TimeUtc); return false; }
            if (PreviousKinds != null && PowerShellValue.ReadText(read.File["Installation"]) == "previous") { kinds = PreviousKinds.Of(provider, eventId); }

            Dictionary<string, object> fields = ReadPayload(read);
            // EvtxECmd's --json writes 0 for a record that holds none, as for a real 0.
            if (values.ContainsKey("ProcessId")) {
                string processId = PowerShellValue.ReadText(values["ProcessId"]);
                if (!PowerShellValue.IsSame(processId, "0")) { fields["Header/ProcessId"] = processId; }
            }
            if (values.ContainsKey("UserId")) { fields["Header/UserId"] = PowerShellValue.ReadText(values["UserId"]); }
            // The fields New-KeptRecord gives an event.
            InHand = new KeptRecord {
                Id = records.Count, Fields = fields, Time = read.TimeUtc, TimeText = read.TimeText ?? "",
                TimeField = "TimeCreated", TimeLabel = "EvtxECmd TimeCreated", EventId = eventId,
                RecordNumber = values.ContainsKey("RecordNumber") ? LanguagePrimitives.ConvertTo<long>(values["RecordNumber"]) : -1,
                File = read.File, SourceKey = "", Installation = PowerShellValue.ReadText(read.File["Installation"]) == "previous" ? "previous" : "current",
                OutputFile = read.OutputFile ?? "", Line = read.Line, Recovered = PowerShellValue.ReadText(values["Recovered"]),
                Caveat = "", Placement = "", HeldAt = read.HeldAt, AlikeIn = read.AlikeIn
            };
            valuesInHand = values;
            kindsInHand = kinds;
            OwnKind = kinds.OwnKind;
            return true;
        }

        private void CountTime(DateTime? time) {
            if (!time.HasValue) { return; }
            long ticks = time.Value.Ticks;
            if (NoKindFirst < 0 || ticks < NoKindFirst) { NoKindFirst = ticks; }
            if (ticks > NoKindLast) { NoKindLast = ticks; }
        }

        private Dictionary<string, object> ReadPayload(ToolRecord read) {
            string payload = PowerShellValue.ReadText(read.Values["Payload"]);
            if (payload.Length == 0) { return new Dictionary<string, object>(); }
            PayloadInHand = read;
            Dictionary<string, object> fields = PayloadFields.Of(parsePayload(payload));
            PayloadInHand = null;
            return fields;
        }

        // The record in hand, its fields whole, put with the others.
        private void PutUnderKinds() {
            KeptRecord record = InHand;
            Dictionary<string, object> fields = record.Fields;
            record.Kinds = kindsInHand.NamesFor(fields);
            if (hasDateWindow) { record.Placement = PlacementOf(record); }
            records.Add(record);
            foreach (string kind in record.Kinds) {
                List<object> ofKind;
                if (!recordsByKind.TryGetValue(kind, out ofKind)) {
                    ofKind = new List<object>();
                    recordsByKind.Add(kind, ofKind);
                }
                ofKind.Add(record);
                string[] kept;
                if (!HeaderValues.TryGetValue(kind, out kept)) { continue; }
                foreach (string name in kept) {
                    if (valuesInHand.ContainsKey(name)) { fields["Header/" + name] = PowerShellValue.ReadText(valuesInHand[name]); }
                }
            }
            CountTimesNotRead(fields);
            InHand = null;
            valuesInHand = null;
        }

        private void CountTimesNotRead(Dictionary<string, object> fields) {
            HashSet<string> timeFields;
            if (!PayloadTimes.TryGetValue(OwnKind, out timeFields)) { return; }
            foreach (string field in timeFields) {
                object held;
                if (!fields.TryGetValue(field, out held) || PayloadTime.Read(held).HasValue || PayloadTime.SaysNoTime(held)) { continue; }
                string name = OwnKind + " " + field;
                int before;
                timesNotRead.TryGetValue(name, out before);
                timesNotRead[name] = before + 1;
            }
        }

        // As Get-RecordPlacement places a record, and Get-DateWindowPlacement a time.
        private string PlacementOf(KeptRecord record) {
            string field = null;
            foreach (string kind in record.Kinds) {
                string ofKind;
                if (placingFields.TryGetValue(kind, out ofKind)) { field = ofKind; }
            }
            DateTime? time = null;
            string key = null;
            if (field != null && field != record.TimeField) {
                object held;
                record.Fields.TryGetValue(field, out held);
                time = PayloadTime.Read(held);
                key = record.Kinds[0] + "|" + field;
            }
            if (!time.HasValue) {
                time = record.Time;
                key = "|TimeCreated"; // held for every event at once
            }
            if (!time.HasValue) { return "NoTime"; }
            bool isKnownUtc = utcFields.Contains(key);
            // A bound that is null limits nothing.
            if (time.Value < (isKnownUtc ? start : marginStart) || time.Value > (isKnownUtc ? end : marginEnd)) { return "Outside"; }
            return isKnownUtc ? "Inside" : "KeptOnMargin";
        }
    }
}
