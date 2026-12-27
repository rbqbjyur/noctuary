// SPDX-License-Identifier: 0BSD
// Copyright (C) 2026 by outis
//
// One time of a record, as Get-RecordTime reads it for the steps in
// PowerShell: its own (TimeField), or a field of its payload under its event's
// own kind.
namespace HELPER_NAMESPACE {
    using System;
    using System.Collections;
    using System.Collections.Generic;

    public sealed class RecordTime {
        public DateTime? Time; // of kind Utc where KnownUtc, else Unspecified; null where the field gives none
        public bool KnownUtc;
        public string Label;   // the row's time label: the tool and the tool's name for the time

        // utcFields: Get-UtcField's. It alone says what is UTC: a time's text never does.
        public static RecordTime Read(KeptRecord record, string field, HashSet<string> utcFields) {
            RecordTime read = new RecordTime();
            string key = record.Kinds[0] + "|" + field;
            if (field == record.TimeField) {
                if (field == "TimeCreated") { key = "|TimeCreated"; } // held for every event at once
                read.Label = record.TimeLabel;
                read.Time = record.Time;
            } else {
                read.Label = RowDetails.PayloadLabel + field;
                object held;
                if (record.Fields.TryGetValue(field, out held)) { read.Time = PayloadTime.Read(PowerShellValue.Unwrap(held)); }
            }
            if (read.Time == null) { return read; }
            read.KnownUtc = utcFields.Contains(key);
            read.Time = DateTime.SpecifyKind(read.Time.Value, read.KnownUtc ? DateTimeKind.Utc : DateTimeKind.Unspecified);
            return read;
        }

        // The same as the steps in PowerShell hold it, @{ Time; KnownUtc; Label }.
        public Hashtable ToTable() {
            Hashtable table = new Hashtable(StringComparer.OrdinalIgnoreCase);
            table["Time"] = Time;
            table["KnownUtc"] = KnownUtc;
            table["Label"] = Label;
            return table;
        }
    }
}
