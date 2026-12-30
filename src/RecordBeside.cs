// SPDX-License-Identifier: 0BSD
// Copyright (C) 2026 by outis
//
// A noise rule's 'a record beside': a record that the row of $NoiseContext
// describes is within its seconds of the rule's own and, where the row asks it,
// holds in RecordField what that one holds in Field, in any case.
namespace Noctuary.Helpers {
    using System;
    using System.Collections;
    using System.Collections.Generic;

    public sealed class RecordBeside : NoiseNeed {
        // Of the records described, in the clock's order, by RecordField's value, ""
        // where the row names none.
        private readonly Dictionary<string, List<long>> placesOf = new Dictionary<string, List<long>>(StringComparer.OrdinalIgnoreCase);
        private readonly long ticksBefore;
        private readonly long ticksAfter;

        internal RecordBeside(IDictionary row, RecordsOfKinds records) : base(row) {
            ticksBefore = PowerShellValue.ReadNumber(row["SecondsBefore"]) * TimeSpan.TicksPerSecond;
            ticksAfter = PowerShellValue.ReadNumber(row["SecondsAfter"]) * TimeSpan.TicksPerSecond;
            string field = PowerShellValue.ReadText(row["RecordField"]);
            foreach (KeptRecord record in records.Meeting(new string[] { PowerShellValue.ReadText(row["RecordKind"]) }, row["Clauses"], row["Clauses"])) {
                if (record.OrderTicks < 0) { continue; } // no place: beside none
                object held = null;
                if (field != "") { record.Fields.TryGetValue(field, out held); }
                string value = PowerShellValue.ReadText(held);
                List<long> places;
                if (!placesOf.TryGetValue(value, out places)) { placesOf.Add(value, places = new List<long>()); }
                places.Add(record.OrderTicks);
            }
        }

        protected override bool IsMet(KeptRecord record, string value, Row row) {
            List<long> places;
            if (!placesOf.TryGetValue(value, out places)) { return false; }
            // The first place from the earliest on, or where it would stand.
            int at = places.BinarySearch(record.OrderTicks - ticksBefore);
            if (at < 0) { at = ~at; }
            return at < places.Count && places[at] <= record.OrderTicks + ticksAfter;
        }
    }
}
