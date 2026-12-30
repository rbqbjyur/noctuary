// SPDX-License-Identifier: 0BSD
// Copyright (C) 2026 by outis
//
// Where a record of a row was read from: what Source and JSON Lines' Records
// say of it.
namespace Noctuary.Helpers {
    using System.Collections;
    using System.Collections.Generic;

    internal sealed class RecordPlace {
        public Hashtable File;         // its record in $Run.FilesToRead
        public int EventId;            // -1 for a record that is no event
        public string SourceKey;       // a registry value's key, else ""
        public string OutputFile;      // the tool output, from the run folder,
        public long Line;              // and the line in it, from 1
        public bool IsCrossReferenced; // the row only takes values from it
        public bool IsTakenIn;         // it stood on a row that folded into this one; never both

        // Every place of a row's records, its own first, then those of its
        // CrossReferences; of an event record that several files hold (HeldAt),
        // each of them, the one it was kept from first.
        public static List<RecordPlace> FindAll(Row row) {
            List<RecordPlace> places = new List<RecordPlace>(row.Records.Length + row.CrossReferences.Length);
            foreach (object record in row.Records) { AddPlaces(places, record, false, false); }
            foreach (object item in row.CrossReferences) {
                IDictionary reference = PowerShellValue.ReadTable(item);
                bool isTakenIn = PowerShellValue.ReadFlag(reference["TakenIn"]);
                AddPlaces(places, reference["Record"], !isTakenIn, isTakenIn);
            }
            return places;
        }

        private static void AddPlaces(List<RecordPlace> places, object given, bool isCrossReferenced, bool isTakenIn) {
            KeptRecord record = (KeptRecord)PowerShellValue.Unwrap(given);
            if (record.HeldAt == null) {
                places.Add(new RecordPlace {
                    File = record.File, EventId = record.EventId, SourceKey = record.SourceKey ?? "", OutputFile = record.OutputFile, Line = record.Line,
                    IsCrossReferenced = isCrossReferenced, IsTakenIn = isTakenIn
                });
                return;
            }
            foreach (object held in record.HeldAt) {
                IDictionary place = PowerShellValue.ReadTable(held); // New-HeldPlace's
                places.Add(new RecordPlace {
                    File = (Hashtable)PowerShellValue.Unwrap(place["File"]), EventId = (int)PowerShellValue.ReadNumber(place["EventId"]),
                    SourceKey = PowerShellValue.ReadText(place["SourceKey"]), OutputFile = PowerShellValue.ReadText(place["OutputFile"]),
                    Line = PowerShellValue.ReadNumber(place["Line"]), IsCrossReferenced = isCrossReferenced, IsTakenIn = isTakenIn
                });
            }
        }
    }
}
