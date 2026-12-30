// SPDX-License-Identifier: 0BSD
// Copyright (C) 2026 by outis
//
// When a row's action was.
namespace Noctuary.Helpers {
    using System;
    using System.Collections;
    using System.Collections.Generic;

    public sealed class RowTimes {
        private sealed class OwnTimeField { public int Place; public string RecordKind; public string Field; }

        // A time found, and the record and field it is of.
        private sealed class Dating { public RecordTime Read; public KeptRecord Record; public string Field; }

        // When a row's action was.
        private sealed class RowTime {
            public Dating Dated;       // by the seed's TimeField where nothing gives a time
            public bool AsWritten;     // the time is when the record was written because no field gives the action's own
            public long OrderTicks;    // the row's
            public object[] Others;    // the row's OtherTimes
            public string Note;        // the row's TimeNote
        }

        private readonly Dictionary<string, List<OwnTimeField>> ownTimeFields = new Dictionary<string, List<OwnTimeField>>(); // by action, by Place
        private readonly Dictionary<string, List<string>> broaderActions; // by the narrower one
        private readonly Dictionary<string, List<string>> timeFields;     // by kind of record
        private readonly HashSet<string> utcFields;
        private readonly TimePlaces timePlaces;

        // Tables, each as Group-TableRow gives it: tracesByAction the held rows of
        // $ActionTraces, broaderByNarrower $BroaderActions, timeFieldsByKind
        // $TimeFields. utcFields: Get-UtcField's. sameActSeconds: $SameActSeconds.
        public RowTimes(IDictionary tracesByAction, IDictionary broaderByNarrower, IDictionary timeFieldsByKind, HashSet<string> utcFields,
                IDictionary hostClock, int sameActSeconds) {
            foreach (KeyValuePair<string, List<OwnTimeField>> action in DetailTables.ReadGroups(tracesByAction, ReadOwnTimeField)) {
                if (action.Value.Count == 0) { continue; }
                action.Value.Sort(delegate(OwnTimeField one, OwnTimeField other) { return one.Place.CompareTo(other.Place); });
                ownTimeFields.Add(action.Key, action.Value);
            }
            broaderActions = DetailTables.ReadGroups(broaderByNarrower, delegate(IDictionary row) { return PowerShellValue.ReadText(row["Broader"]); });
            timeFields = DetailTables.ReadGroups(timeFieldsByKind, delegate(IDictionary row) { return PowerShellValue.ReadText(row["Field"]); });
            this.utcFields = utcFields;
            timePlaces = new TimePlaces(hostClock, sameActSeconds);
        }

        private static OwnTimeField ReadOwnTimeField(IDictionary trace) {
            int place = (int)PowerShellValue.ReadNumber(trace["OwnTimePlace"]);
            if (place <= 0) { return null; }
            return new OwnTimeField { Place = place, RecordKind = PowerShellValue.ReadText(trace["RecordKind"]), Field = PowerShellValue.ReadText(trace["TimeField"]) };
        }

        // The time of a row for the steps in PowerShell, @{ Time; KnownUtc; Label;
        // Note; OrderTicks; Others; DatedBy; AsWritten }: DatedBy the record the
        // time is of, the seed where there is none.
        public Hashtable Of(Row row, long? placedTicks) {
            RowTime found = Find(row, placedTicks);
            Hashtable time = found.Dated.Read.ToTable();
            time["Note"] = found.Note;
            time["OrderTicks"] = found.OrderTicks;
            time["Others"] = found.Others;
            time["DatedBy"] = found.Dated.Record;
            time["AsWritten"] = found.AsWritten;
            return time;
        }

        // Gives a row its time and the caveats that rest on it.
        // placedTicks: the place of an action written at a later one, -1 where
        // unplaced; null for any other.
        internal void GiveTo(Row row, long? placedTicks) {
            RowTime found = Find(row, placedTicks);
            RecordTime time = found.Dated.Read;
            row.Time = time.Time;
            row.TimeKnownUtc = time.KnownUtc;
            row.TimeLabel = time.Label;
            row.TimeNote = found.Note;
            row.OtherTimes = found.Others;
            row.OrderTicks = found.OrderTicks;

            if (found.AsWritten) {
                RowCaveats.Add(row, "time: when the record was written; " +
                    (placedTicks == null ? "the action's own time is not recorded" : "the action came before this time"));
            }
            if (time.Time != null && !time.KnownUtc) { RowCaveats.Add(row, "time: of unknown zone (" + time.Label + ")"); }
        }

        // When a row's action was, by the first of these its records give: a field
        // of the own-time order of its kinds of action, then of the nearest broader
        // kind; the seed's dating field; when the seed was written (ADR 0012).
        private RowTime Find(Row row, long? placedTicks) {
            RowTime found = new RowTime { Dated = FindOwnTime(row), Note = "" };
            if (found.Dated == null) {
                KeptRecord seed = ReadRecord(row.Records[0]);
                string seedField = ReadTrace(row.Traces[0], "TimeField");
                if (seedField != "") { found.Dated = DateBy(seed, seedField); }
                if (found.Dated == null || found.Dated.Read.Time == null) {
                    found.Dated = DateBy(seed, seed.TimeField);
                    found.AsWritten = found.Dated.Read.Time != null;
                }
            }
            if (found.Dated.Read.Time == null) { found.Note = "the record's time cannot be read"; }
            if (placedTicks != null) { found.OrderTicks = placedTicks.Value; }
            else { found.OrderTicks = found.Dated.Read.Time == null ? -1 : FirstPlaceOf(found.Dated.Record, found.Dated.Field); }
            found.Others = FindOthers(row, found.Dated);
            return found;
        }

        private Dating DateBy(KeptRecord record, string field) {
            return new Dating { Read = RecordTime.Read(record, field, utcFields), Record = record, Field = field };
        }

        // The first time the row's records hold in the own-time order, null for
        // none. A field whose text gives no time is passed over.
        private Dating FindOwnTime(Row row) {
            List<string> actions = new List<string>(row.Actions);
            DetailTables.AddBroaderActions(actions, broaderActions);
            foreach (string action in actions) {
                List<OwnTimeField> ranked;
                if (!ownTimeFields.TryGetValue(action, out ranked)) { continue; }
                foreach (OwnTimeField ownTime in ranked) {
                    foreach (object given in row.Records) {
                        KeptRecord record = ReadRecord(given);
                        if (Array.IndexOf(record.Kinds, ownTime.RecordKind) < 0) { continue; }
                        Dating dated = DateBy(record, ownTime.Field);
                        if (dated.Read.Time != null) { return dated; }
                    }
                }
            }
            return null;
        }

        // The place of one time of a record on the host's clock, of several the
        // smallest, -1 for none.
        public long FirstPlaceOf(KeptRecord record, string field) {
            if (field == record.TimeField) { return record.OrderTicks; }
            long[] places = timePlaces.Of(record, field);
            return places.Length == 0 ? -1 : places[0];
        }

        // Every other time of the records, each value once a label, known to be UTC
        // where it is so in any of them; bar when the further parts of an event
        // written in parts were.
        private object[] FindOthers(Row row, Dating dated) {
            List<object> others = new List<object>();
            Dictionary<string, int> listed = new Dictionary<string, int>(); // "<label>|<ticks>" to its place in others, -1 for the row's own time
            if (dated.Read.Time != null) { listed.Add(dated.Read.Label + "|" + dated.Read.Time.Value.Ticks, -1); }
            foreach (object given in row.Records) {
                KeptRecord record = ReadRecord(given);
                if (record.PartOf != -1) { continue; }
                foreach (string field in TimeFieldsOf(record)) {
                    RecordTime read = RecordTime.Read(record, field, utcFields);
                    if (read.Time == null) { continue; }
                    string key = read.Label + "|" + read.Time.Value.Ticks;
                    int place;
                    if (!listed.TryGetValue(key, out place)) {
                        listed.Add(key, others.Count);
                        others.Add(read.ToTable());
                    } else if (place >= 0 && read.KnownUtc) { others[place] = read.ToTable(); }
                }
            }
            return others.Count == 0 ? Empty.Objects : others.ToArray();
        }

        // The fields that hold a time of the record, its own first, each once.
        private List<string> TimeFieldsOf(KeptRecord record) {
            List<string> fields = new List<string> { record.TimeField };
            List<string> ofKind;
            if (!timeFields.TryGetValue(record.Kinds[0], out ofKind)) { return fields; }
            foreach (string field in ofKind) { if (record.Fields.ContainsKey(field) && !fields.Contains(field)) { fields.Add(field); } }
            return fields;
        }

        internal static KeptRecord ReadRecord(object given) { return (KeptRecord)PowerShellValue.Unwrap(given); }

        // One field of a row of $ActionTraces.
        internal static string ReadTrace(object trace, string field) { return PowerShellValue.ReadText(PowerShellValue.ReadTable(trace)[field]); }
    }
}
