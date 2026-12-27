// SPDX-License-Identifier: 0BSD
// Copyright (C) 2026 by outis
//
// The examined host's time zone (New-HostZone), for the one question asked for
// every row: a UTC time in host local time. ConvertTo-HostLocalTime
// (functions\HostFacts.ps1) says where the rules come from and answers the
// same for the steps in PowerShell.
namespace HELPER_NAMESPACE {
    using System;
    using System.Collections;
    using System.Collections.Generic;
    using System.Globalization;

    public sealed class HostZone {
        private sealed class Change {
            public int Month;
            public int DayOfWeek;
            public int Occurrence;     // 1 to 4, or 5 for the month's last
            public TimeSpan TimeOfDay;
        }
        private sealed class Rule {
            public long StandardBias;  // minutes, UTC less local
            public long DaylightBias;
            public Change ToStandard;  // null, both, where there is no daylight time
            public Change ToDaylight;
            public readonly Dictionary<int, Changes> ChangesOfYear = new Dictionary<int, Changes>();
        }
        private sealed class Changes {
            public DateTime ToDaylight; // in UTC
            public DateTime ToStandard;
        }

        private readonly bool daylightOff;
        private readonly bool hasYears;
        private readonly int firstYear;
        private readonly int lastYear;
        private readonly Rule onlyRule;
        private readonly Dictionary<int, Rule> ruleOfYear = new Dictionary<int, Rule>();

        public HostZone(IDictionary zone) {
            daylightOff = PowerShellValue.ReadFlag(zone["DaylightOff"]);
            onlyRule = ReadRule(zone["Rule"]);
            hasYears = PowerShellValue.Unwrap(zone["FirstYear"]) != null;
            if (!hasYears) { return; }
            firstYear = (int)PowerShellValue.ReadNumber(zone["FirstYear"]);
            lastYear = (int)PowerShellValue.ReadNumber(zone["LastYear"]);
            foreach (DictionaryEntry year in PowerShellValue.ReadTable(zone["YearRules"])) {
                ruleOfYear[(int)PowerShellValue.ReadNumber(year.Key)] = ReadRule(year.Value);
            }
        }

        private static Rule ReadRule(object given) {
            IDictionary rule = PowerShellValue.ReadTable(given);
            if (rule == null) { return null; }
            return new Rule {
                StandardBias = PowerShellValue.ReadNumber(rule["StandardBias"]),
                DaylightBias = PowerShellValue.ReadNumber(rule["DaylightBias"]),
                ToStandard = ReadChange(rule["ToStandard"]),
                ToDaylight = ReadChange(rule["ToDaylight"])
            };
        }

        private static Change ReadChange(object given) {
            IDictionary change = PowerShellValue.ReadTable(given);
            if (change == null) { return null; }
            return new Change {
                Month = (int)PowerShellValue.ReadNumber(change["Month"]),
                DayOfWeek = (int)PowerShellValue.ReadNumber(change["DayOfWeek"]),
                Occurrence = (int)PowerShellValue.ReadNumber(change["Occurrence"]),
                TimeOfDay = (TimeSpan)PowerShellValue.Unwrap(change["TimeOfDay"])
            };
        }

        // The time as the outputs write it, with its offset; null where the
        // year's rule was not read, or for a year at the calendar's ends.
        public string LocalTimeOf(DateTime utc) {
            if (utc.Year < 2 || utc.Year > 9998) { return null; }
            // No bias is over 14 hours: the first year the clock can have been in.
            // The old year's rule holds until the host's clock comes to the new one.
            for (int year = utc.AddHours(-14).Year; ; year++) {
                Rule rule = onlyRule;
                if (hasYears) { ruleOfYear.TryGetValue(Math.Max(firstYear, Math.Min(lastYear, year)), out rule); }
                if (rule == null) { return null; }
                long bias = IsDaylightTime(rule, year, utc) ? rule.DaylightBias : rule.StandardBias;
                DateTime local = DateTime.SpecifyKind(utc.AddMinutes(-bias), DateTimeKind.Unspecified);
                if (local.Year > year) { continue; }
                return new DateTimeOffset(local, TimeSpan.FromMinutes(-bias)).ToString("yyyy-MM-dd'T'HH:mm:ss.fffffffzzz", CultureInfo.InvariantCulture);
            }
        }

        // Test-DaylightTime.
        private bool IsDaylightTime(Rule rule, int year, DateTime utc) {
            if (daylightOff || rule.ToDaylight == null) { return false; }
            Changes changes;
            if (!rule.ChangesOfYear.TryGetValue(year, out changes)) {
                changes = new Changes {
                    ToDaylight = TimeOfChange(year, rule.ToDaylight, rule.StandardBias),
                    ToStandard = TimeOfChange(year, rule.ToStandard, rule.DaylightBias)
                };
                rule.ChangesOfYear[year] = changes;
            }
            if (IsYearStart(rule.ToDaylight)) { return utc < changes.ToStandard; }
            if (IsYearStart(rule.ToStandard)) { return utc >= changes.ToDaylight; }
            if (changes.ToDaylight < changes.ToStandard) { return utc >= changes.ToDaylight && utc < changes.ToStandard; }
            return utc >= changes.ToDaylight || utc < changes.ToStandard;
        }

        // Get-ZoneChangeUtc.
        private static DateTime TimeOfChange(int year, Change change, long biasBefore) {
            DateTime firstOfMonth = new DateTime(year, change.Month, 1, 0, 0, 0, DateTimeKind.Utc);
            int day = 1 + (change.DayOfWeek - (int)firstOfMonth.DayOfWeek + 7) % 7 + 7 * (change.Occurrence - 1);
            while (day > DateTime.DaysInMonth(year, change.Month)) { day -= 7; }
            return firstOfMonth.AddDays(day - 1).Add(change.TimeOfDay).AddMinutes(biasBefore);
        }

        // Test-YearStart: a change that is none, but the state a year begins in.
        private static bool IsYearStart(Change change) { return change.Month == 1 && change.Occurrence == 1 && change.TimeOfDay == TimeSpan.Zero; }
    }
}
