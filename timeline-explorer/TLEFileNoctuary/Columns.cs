// SPDX-License-Identifier: 0BSD
// Copyright (C) 2026 by outis

using System.Linq;

namespace TLEFileNoctuary
{
    /// <summary>
    ///     The columns of noctuary's CSVs, named and ordered as noctuary writes them (docs/adr/0011). A row class takes
    ///     its names from here, and a file class the header line it matches
    /// </summary>
    internal static class Columns
    {
        // the timeline
        public const string TimeUtc = "Time (UTC)";
        public const string TimeHostLocal = "Time (host local)";
        public const string Criticality = "Criticality";
        public const string Host = "Host";
        public const string Attribution = "Attribution";
        public const string Tactics = "Tactics";
        public const string Descriptor = "Descriptor";
        public const string Details = "Details";
        public const string Techniques = "Techniques";
        public const string IndicatorMatch = "Indicator match";
        public const string TimeLabel = "Time label";

        // the accounts output
        public const string Window = "Window";
        public const string Kind = "Kind";
        public const string LogonSession = "Logon session";
        public const string LogonKind = "Logon kind";
        public const string SourceHost = "Source host";
        public const string Start = "Start";
        public const string StartBecause = "Start because";
        public const string End = "End";
        public const string EndBecause = "End because";
        public const string Duration = "Duration";

        // both
        public const string Account = "Account";
        public const string Caveats = "Caveats";
        public const string Source = "Source";

        // the two noise files' own
        public const string NoiseRule = "Noise rule";

        public static readonly string[] OfTimeline =
        {
            TimeUtc, TimeHostLocal, Criticality, Host, Account, Attribution, Tactics, Descriptor, Details, Techniques,
            IndicatorMatch, Caveats, TimeLabel, Source
        };

        public static readonly string[] OfNoise =
        {
            TimeUtc, TimeHostLocal, Criticality, Host, Account, Attribution, Tactics, Descriptor, Details, Techniques,
            IndicatorMatch, Caveats, TimeLabel, NoiseRule, Source
        };

        public static readonly string[] OfAccounts =
        {
            Window, Kind, Account, LogonSession, LogonKind, SourceHost, Start, StartBecause, End, EndBecause, Duration,
            Caveats, Source
        };

        public static readonly string[] OfAccountsNoise =
        {
            Window, Kind, Account, LogonSession, LogonKind, SourceHost, Start, StartBecause, End, EndBecause, Duration,
            Caveats, NoiseRule, Source
        };

        /// <summary>The header line as noctuary writes it: every name quoted</summary>
        public static string HeaderLine(string[] columns) =>
            string.Join(",", columns.Select(column => "\"" + column + "\""));
    }
}
