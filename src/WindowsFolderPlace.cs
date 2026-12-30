// SPDX-License-Identifier: 0BSD
// Copyright (C) 2026 by outis
//
// A noise rule's 'its place in the Windows folder': the program whose path the
// record holds in Field is one the rule lists, in the Windows folder of the
// record's own installation, and the row holds no record of another kind than the
// rule's and RecordKind.
namespace Noctuary.Helpers {
    using System;
    using System.Collections;
    using System.Collections.Generic;

    public sealed class WindowsFolderPlace : NoiseNeed {
        private readonly List<string> rowKinds;
        private readonly HashSet<string> programs = new HashSet<string>(StringComparer.OrdinalIgnoreCase); // below the Windows folder
        private readonly IDictionary places;
        private readonly IDictionary caveats;

        // By installation: places, Get-WindowsPlace's; caveats, what a row says
        // whose Windows folder is on another drive than C:.
        internal WindowsFolderPlace(IDictionary row, IDictionary rule, IDictionary places, IDictionary caveats) : base(row) {
            this.places = places;
            this.caveats = caveats;
            rowKinds = new List<string>(PowerShellValue.ReadTexts(rule["Kinds"]));
            rowKinds.Add(PowerShellValue.ReadText(row["RecordKind"]));
            foreach (object clause in PowerShellValue.ReadList(rule["Clauses"])) {
                foreach (object test in PowerShellValue.ReadList(clause)) { programs.UnionWith(PowerShellValue.ReadTexts(((IDictionary)test)["Values"])); }
            }
        }

        protected override bool IsMet(KeptRecord record, string value, Row row) {
            return Array.TrueForAll(row.Records, delegate(object other) { return rowKinds.Contains(RowTimes.ReadRecord(other).Kinds[0]); }) &&
                WindowsPlace.Holds(value, programs, PowerShellValue.ReadTable(places[record.Installation]));
        }

        internal override string CaveatOn(Row row) { return PowerShellValue.ReadText(caveats[RowTimes.ReadRecord(row.Records[0]).Installation]); }
    }
}
