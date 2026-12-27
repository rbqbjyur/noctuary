// SPDX-License-Identifier: 0BSD
// Copyright (C) 2026 by outis
//
// What a row says of the examined host: its name, as a side of what crossed
// hosts too, and a time by its clock, each with why where it is not determined.
namespace HELPER_NAMESPACE {
    using System;
    using System.Collections;

    public sealed class ExaminedHost {
        private readonly string name; // null where not determined
        private readonly string nameReason;
        private readonly HostZone zone; // null where not determined
        private readonly string zoneReason;

        // hostFacts: $Run.HostFacts (Get-HostFactSet).
        public ExaminedHost(IDictionary hostFacts) {
            name = PowerShellValue.Unwrap(hostFacts["Name"]) as string;
            nameReason = PowerShellValue.ReadText(hostFacts["NameReason"]);
            IDictionary zoneRules = PowerShellValue.ReadTable(hostFacts["Zone"]);
            if (zoneRules != null) { zone = new HostZone(zoneRules); }
            zoneReason = PowerShellValue.ReadText(hostFacts["ZoneReason"]);
        }

        // The hosts of a row, the source first: one, or the two sides of a crossing.
        // An examined host with no name is ? as a side, its caveat already on the row.
        public string[] HostsOf(Row row) {
            if (row.ExaminedSide == "") { return new string[] { name ?? "not determined (" + nameReason + ")" }; }
            string other = row.OtherSide ?? "";
            return row.ExaminedSide == "source" ? new string[] { name ?? "?", other } : new string[] { other, name ?? "?" };
        }

        // A time in the host's zone, or why there is none.
        public string LocalTimeOf(DateTime time, bool knownUtc) {
            return FindLocalTime(time, knownUtc) ?? "not determined (" + (
                !knownUtc ? "the time is not known to be UTC" : zone == null ? zoneReason : "no rule of the host's zone was read for this time") + ")";
        }

        // The same, null where there is none.
        public string FindLocalTime(DateTime time, bool knownUtc) { return knownUtc && zone != null ? zone.LocalTimeOf(time) : null; }
    }
}
