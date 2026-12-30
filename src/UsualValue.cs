// SPDX-License-Identifier: 0BSD
// Copyright (C) 2026 by outis
//
// A noise rule's 'the usual value': the record holds in Field what more than half
// of the rule's records do that were written since the same start of Windows,
// which a record of RecordKind begins.
namespace Noctuary.Helpers {
    using System.Collections;
    using System.Collections.Generic;
    using System.Globalization;

    public sealed class UsualValue : NoiseNeed {
        private readonly Dictionary<string, List<long>> startsOfLog = new Dictionary<string, List<long>>(); // the record numbers a start begins at, by LogOf
        private readonly Dictionary<string, string> usualOf = new Dictionary<string, string>();             // by StartOf

        // rule, previousRule: the rule for each installation's Windows folder.
        internal UsualValue(IDictionary row, IDictionary rule, IDictionary previousRule, RecordsOfKinds records) : base(row) {
            foreach (KeptRecord start in records.Of(PowerShellValue.ReadText(row["RecordKind"]))) {
                List<long> numbers;
                if (!startsOfLog.TryGetValue(LogOf(start), out numbers)) { startsOfLog.Add(LogOf(start), numbers = new List<long>()); }
                numbers.Add(start.RecordNumber);
            }
            foreach (List<long> numbers in startsOfLog.Values) { numbers.Sort(); }

            string field = PowerShellValue.ReadText(row["Field"]);
            Dictionary<string, Dictionary<string, int>> countsOf = new Dictionary<string, Dictionary<string, int>>(); // by StartOf, each value to its records
            foreach (KeptRecord record in records.Meeting(PowerShellValue.ReadTexts(rule["Kinds"]), rule["Clauses"], previousRule["Clauses"])) {
                string start = StartOf(record);
                Dictionary<string, int> counts;
                if (!countsOf.TryGetValue(start, out counts)) { countsOf.Add(start, counts = new Dictionary<string, int>()); }
                object held;
                record.Fields.TryGetValue(field, out held);
                string value = PowerShellValue.ReadText(held);
                int count;
                counts.TryGetValue(value, out count);
                counts[value] = count + 1;
            }
            foreach (KeyValuePair<string, Dictionary<string, int>> start in countsOf) {
                int all = 0;
                foreach (int count in start.Value.Values) { all += count; }
                foreach (KeyValuePair<string, int> value in start.Value) { if (2 * value.Value > all) { usualOf.Add(start.Key, value.Key); } }
            }
        }

        private static string LogOf(KeptRecord record) { return PowerShellValue.ReadText(record.File["InputPath"]); }

        // Which start of Windows a record was written in: its log and how many
        // starts come before it there. By record number, never the clock, which a
        // start can set back.
        private string StartOf(KeptRecord record) {
            string log = LogOf(record);
            int before = 0;
            List<long> numbers;
            if (startsOfLog.TryGetValue(log, out numbers)) {
                before = numbers.BinarySearch(record.RecordNumber);
                if (before < 0) { before = ~before; }
            }
            return log + "|" + before.ToString(CultureInfo.InvariantCulture);
        }

        protected override bool IsMet(KeptRecord record, string value, Row row) {
            string usual;
            return usualOf.TryGetValue(StartOf(record), out usual) && usual == value;
        }
    }
}
