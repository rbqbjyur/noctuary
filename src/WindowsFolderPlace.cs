// SPDX-License-Identifier: 0BSD
// Copyright (C) 2026 by outis
//
// A noise rule's 'its place in the Windows folder': the program whose path the
// record holds in Field is one the rule lists, in the Windows folder of the
// record's own installation, and the row holds no record of another kind than the
// rule's and RecordKind. What the rule tests with 'contains' is the beginning of a
// path below that folder. A rule for some releases takes no record of Windows.old,
// whose release is not read.
namespace Noctuary.Helpers {
    using System;
    using System.Collections;
    using System.Collections.Generic;

    public sealed class WindowsFolderPlace : NoiseNeed {
        private readonly List<string> rowKinds;
        private readonly HashSet<string> programs = new HashSet<string>(StringComparer.OrdinalIgnoreCase); // below the Windows folder
        private readonly List<string> beginnings = new List<string>(); // below the Windows folder too
        private readonly bool isForReleases;
        private readonly IDictionary places;
        private readonly IDictionary caveats;

        // By installation: places, Get-WindowsPlace's; caveats, what a row says
        // whose Windows folder is on another drive than C:.
        internal WindowsFolderPlace(IDictionary row, IDictionary rule, IDictionary places, IDictionary caveats) : base(row) {
            this.places = places;
            this.caveats = caveats;
            rowKinds = new List<string>(PowerShellValue.ReadTexts(rule["Kinds"]));
            rowKinds.Add(PowerShellValue.ReadText(row["RecordKind"]));
            isForReleases = PowerShellValue.ReadTexts(rule["Releases"]).Length > 0;
            foreach (object clause in PowerShellValue.ReadList(rule["Clauses"])) {
                foreach (object item in PowerShellValue.ReadList(clause)) {
                    IDictionary test = (IDictionary)item;
                    string[] values = PowerShellValue.ReadTexts(test["Values"]);
                    if (PowerShellValue.ReadText(test["Test"]) == "contains") { beginnings.AddRange(values); } else { programs.UnionWith(values); }
                }
            }
        }

        protected override bool IsMet(KeptRecord record, string value, Row row) {
            if (isForReleases && record.Installation != "current") { return false; }
            if (!Array.TrueForAll(row.Records, delegate(object other) { return rowKinds.Contains(RowTimes.ReadRecord(other).Kinds[0]); })) { return false; }
            string below = WindowsPlace.ReadBelow(record, value, PowerShellValue.ReadTable(places[record.Installation]));
            return below != null && (beginnings.Count == 0 ? programs.Contains(below)
                : beginnings.Exists(delegate(string beginning) { return below.StartsWith(beginning, StringComparison.OrdinalIgnoreCase); }));
        }

        internal override string CaveatOn(Row row) { return PowerShellValue.ReadText(caveats[RowTimes.ReadRecord(row.Records[0]).Installation]); }
    }
}
