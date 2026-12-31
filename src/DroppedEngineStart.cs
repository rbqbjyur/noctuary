// SPDX-License-Identifier: 0BSD
// Copyright (C) 2026 by outis
//
// A noise rule's 'a dropped start of its engine': of the RecordKind's records of
// the same installation exactly one holds in RecordField what the rule's holds in
// Field, in any letter case, and its row, of an engine that the compatibility
// appraiser started, was dropped by another rule.
namespace Noctuary.Helpers {
    using System;
    using System.Collections;
    using System.Collections.Generic;

    public sealed class DroppedEngineStart : NoiseNeed {
        private const string Start = "compatibility appraiser probe engine started";

        private readonly Dictionary<string, int> startOf = new Dictionary<string, int>(StringComparer.OrdinalIgnoreCase); // KeyOf's to its record's Id, -1 of several
        private readonly HashSet<int> dropped = new HashSet<int>(); // the Ids of the dropped rows' records

        internal DroppedEngineStart(IDictionary row, RecordsOfKinds records) : base(row) {
            string field = PowerShellValue.ReadText(row["RecordField"]);
            foreach (KeptRecord record in records.Of(PowerShellValue.ReadText(row["RecordKind"]))) {
                object held;
                record.Fields.TryGetValue(field, out held);
                string key = KeyOf(record, PowerShellValue.ReadText(held));
                startOf[key] = startOf.ContainsKey(key) ? -1 : record.Id;
            }
        }

        internal static bool IsStart(Row row) { return Array.IndexOf(row.Actions, Start) >= 0; }

        // Those of the rows the date window took out that are such a start's.
        public static object[] StartsAmong(IList rows) {
            return Array.FindAll(PowerShellValue.ReadList(rows), delegate(object row) { return IsStart(IndicatorTester.ReadRow(row)); });
        }

        // Once the starts are dropped.
        internal void Read(IEnumerable rows) {
            foreach (object item in rows) {
                Row row = IndicatorTester.ReadRow(item);
                if (row.DroppedBy == "" || !IsStart(row)) { continue; }
                foreach (object record in row.Records) { dropped.Add(RowTimes.ReadRecord(record).Id); }
            }
        }

        protected override bool IsMet(KeptRecord record, string value, Row row) {
            int start;
            return startOf.TryGetValue(KeyOf(record, value), out start) && dropped.Contains(start);
        }

        private static string KeyOf(KeptRecord record, string value) { return record.Installation + "\n" + value; }
    }
}
