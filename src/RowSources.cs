// SPDX-License-Identifier: 0BSD
// Copyright (C) 2026 by outis
//
// What Source says of a row (ADR 0011): each file, with an event's ID or a
// registry value's key, that the row rests on. Get-RowSource
// (modules\Rows\Rows.ps1) gives the same for the steps in PowerShell, and says
// where the usual places are from.
namespace HELPER_NAMESPACE {
    using System;
    using System.Collections;
    using System.Collections.Generic;
    using System.Globalization;

    public sealed class RowSources {
        private readonly Dictionary<string, int> fileNames;
        // By a file's record, the name it is given by: a hashtable is its own key,
        // by reference. A file with a registry value's key has another usual place.
        private readonly Dictionary<Hashtable, string> nameOf = new Dictionary<Hashtable, string>();
        private readonly Dictionary<Hashtable, string> nameOfHive = new Dictionary<Hashtable, string>();

        // fileNames: how many files of the input have each name (Get-FileNameCount).
        public RowSources(Dictionary<string, int> fileNames) { this.fileNames = fileNames; }

        // The entries, each once, in the order of the row's records, then of those it
        // takes values from. The cell joins them by "; ", which a path can hold too.
        public string[] EntriesOf(Row row) {
            List<string> entries = new List<string>();
            foreach (RecordPlace place in RecordPlace.FindAll(row)) {
                string entry = NameOf(place);
                if (place.EventId >= 0) { entry += " [" + place.EventId.ToString(CultureInfo.InvariantCulture) + "]"; }
                else if (place.SourceKey.Length > 0) { entry += " [" + place.SourceKey + "]"; }
                if (!entries.Contains(entry)) { entries.Add(entry); }
            }
            return entries.ToArray();
        }

        // A file by its name where one file of the input has it and it sits in its
        // usual place, on any drive letter, else by its path on the host; with no
        // such path by its name.
        private string NameOf(RecordPlace place) {
            Dictionary<Hashtable, string> names = place.SourceKey.Length > 0 ? nameOfHive : nameOf;
            string name;
            if (names.TryGetValue(place.File, out name)) { return name; }
            string path = PowerShellValue.Unwrap(place.File["HostPath"]) as string;
            name = path ?? PowerShellValue.ReadText(place.File["StoredName"]);
            name = name.Substring(name.LastIndexOfAny(new char[] { '\\', '/' }) + 1);
            if (path != null) {
                string usualFolder = @":\Windows\System32\winevt\logs\";
                switch (PowerShellValue.ReadText(place.File["Role"])) {
                    case "Prefetch file": usualFolder = @":\Windows\Prefetch\"; break;
                    case "SRUM database": usualFolder = @":\Windows\System32\sru\"; break;
                    case "Amcache hive": usualFolder = @":\Windows\AppCompat\Programs\"; break;
                    default: if (place.SourceKey.Length > 0) { usualFolder = @":\Windows\System32\config\"; } break;
                }
                int alike;
                if (!fileNames.TryGetValue(name, out alike) || alike != 1 || !string.Equals(path.Substring(1), usualFolder + name, StringComparison.OrdinalIgnoreCase)) {
                    name = path;
                }
            }
            names.Add(place.File, name);
            return name;
        }
    }
}
