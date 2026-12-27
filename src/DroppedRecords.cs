// SPDX-License-Identifier: 0BSD
// Copyright (C) 2026 by outis
//
// The records whose every row a noise rule dropped; one taken in from a row that
// folded into another is a record of that one too.
namespace HELPER_NAMESPACE {
    using System;
    using System.Collections;
    using System.Collections.Generic;
    using System.Collections.Specialized;
    using System.Threading;

    public sealed class DroppedRecords {
        private sealed class Dropped { public int RulePlace; public string OutputFile; }

        public int Count { get; private set; }
        // Each rule's name to an ordered dictionary, each tool output's file to the
        // records from it that are counted under the rule, 0 too.
        public Dictionary<string, OrderedDictionary> ByRule { get; private set; }

        // ruleNames: every rule's, in the table's order: a record is counted under
        // the first that dropped a row of it. outputs: the tool outputs' files.
        public DroppedRecords(IList rows, string[] ruleNames, string[] outputs, CancellationToken stop) {
            ByRule = new Dictionary<string, OrderedDictionary>();
            foreach (string name in ruleNames) {
                OrderedDictionary byOutput = new OrderedDictionary(StringComparer.Ordinal);
                foreach (string output in outputs) { byOutput[output] = 0; }
                ByRule.Add(name, byOutput);
            }

            Dictionary<int, Dropped> droppedOf = new Dictionary<int, Dropped>(); // by the record's Id
            foreach (object item in StopChecks.Each((IEnumerable<object>)rows, stop)) {
                Row row = IndicatorTester.ReadRow(item);
                if (row.DroppedBy == "") { continue; }
                int place = Array.IndexOf(ruleNames, row.DroppedBy);
                foreach (KeptRecord record in RecordsOf(row)) {
                    Dropped dropped;
                    if (!droppedOf.TryGetValue(record.Id, out dropped)) { droppedOf.Add(record.Id, new Dropped { RulePlace = place, OutputFile = record.OutputFile }); }
                    else if (place < dropped.RulePlace) { dropped.RulePlace = place; }
                }
            }
            foreach (object item in StopChecks.Each((IEnumerable<object>)rows, stop)) {
                Row row = IndicatorTester.ReadRow(item);
                if (row.DroppedBy != "") { continue; }
                foreach (KeptRecord record in RecordsOf(row)) { droppedOf.Remove(record.Id); }
            }
            foreach (Dropped dropped in droppedOf.Values) {
                OrderedDictionary byOutput = ByRule[ruleNames[dropped.RulePlace]];
                byOutput[dropped.OutputFile] = byOutput.Contains(dropped.OutputFile) ? (int)byOutput[dropped.OutputFile] + 1 : 1;
            }
            Count = droppedOf.Count;
        }

        // Its own, then those taken in.
        private static IEnumerable<KeptRecord> RecordsOf(Row row) {
            foreach (object record in row.Records) { yield return RowTimes.ReadRecord(record); }
            foreach (object item in row.CrossReferences) {
                IDictionary reference = PowerShellValue.ReadTable(item);
                if (PowerShellValue.ReadFlag(reference["TakenIn"])) { yield return RowTimes.ReadRecord(reference["Record"]); }
            }
        }
    }
}
