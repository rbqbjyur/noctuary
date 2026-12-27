// SPDX-License-Identifier: 0BSD
// Copyright (C) 2026 by outis
//
// Every record of the input by its kinds ($Run.RecordsByKind), those outside the
// date window too, for what a noise rule asks of other records.
namespace HELPER_NAMESPACE {
    using System.Collections;
    using System.Collections.Generic;
    using System.Threading;

    internal sealed class RecordsOfKinds {
        private readonly IDictionary recordsByKind; // null where no step has made it
        private readonly ClauseEvaluator evaluator;
        private readonly CancellationToken stop;

        internal RecordsOfKinds(IDictionary recordsByKind, ClauseEvaluator evaluator, CancellationToken stop) {
            this.recordsByKind = recordsByKind;
            this.evaluator = evaluator;
            this.stop = stop;
        }

        // Those of one kind, in the clock's order.
        internal IEnumerable<KeptRecord> Of(string kind) {
            if (recordsByKind == null || !recordsByKind.Contains(kind)) { yield break; }
            foreach (object record in StopChecks.Each((IEnumerable<object>)PowerShellValue.Unwrap(recordsByKind[kind]), stop)) { yield return RowTimes.ReadRecord(record); }
        }

        // Those of the kinds that meet the clauses, kind by kind, one of
        // Windows.old previousClauses; a field left out meets nothing.
        internal List<KeptRecord> Meeting(string[] kinds, object clauses, object previousClauses) {
            ClauseStore store = StoreOf(kinds, clauses);
            ClauseStore previousStore = ReferenceEquals(clauses, previousClauses) ? store : StoreOf(kinds, previousClauses);
            List<KeptRecord> meeting = new List<KeptRecord>();
            foreach (string kind in kinds) {
                foreach (KeptRecord record in Of(kind)) {
                    ClauseStore ofRecord = record.Installation == "previous" ? previousStore : store;
                    if (((object[])ofRecord.Find(kind, record.Fields)["Matched"]).Length > 0) { meeting.Add(record); }
                }
            }
            return meeting;
        }

        private ClauseStore StoreOf(string[] kinds, object clauses) {
            Hashtable way = new Hashtable();
            way["Owner"] = "";
            way["Kinds"] = kinds;
            way["Clauses"] = PowerShellValue.ReadList(clauses);
            way["LeftOut"] = "fails";
            return evaluator.NewStore(new object[] { way }, new HashSet<string>(kinds));
        }
    }
}
