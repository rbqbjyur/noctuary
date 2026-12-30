// SPDX-License-Identifier: 0BSD
// Copyright (C) 2026 by outis
//
// What a rule ties to each of the records asked about (RecordPairing.cs), an
// entry a record.
namespace Noctuary.Helpers {
    using System;
    using System.Collections;
    using System.Collections.Generic;

    internal sealed class PairedRecords {
        public readonly List<KeptRecord>[] Partners; // the nearest, or every one, the nearest first; null for none
        public readonly long[] Distances;            // ticks to the nearest partner (of several places, the smallest), -1 with none
        public readonly bool[] Undetermined;         // whether an order or a distance that cannot be told kept a candidate out

        public PairedRecords(int count) {
            Partners = new List<KeptRecord>[count];
            Distances = new long[count];
            for (int i = 0; i < count; i++) { Distances[i] = -1; }
            Undetermined = new bool[count];
        }

        // The same as the steps in PowerShell hold it, @{ Partners; Distances;
        // Undetermined }.
        public Hashtable ToTable() {
            Hashtable table = new Hashtable(StringComparer.OrdinalIgnoreCase);
            table["Partners"] = Array.ConvertAll(Partners, delegate(List<KeptRecord> records) {
                return records == null ? null : (object)records.ConvertAll<object>(delegate(KeptRecord record) { return record; });
            });
            table["Distances"] = Distances;
            table["Undetermined"] = Undetermined;
            return table;
        }
    }
}
