// SPDX-License-Identifier: 0BSD
// Copyright (C) 2026 by outis

using System;
using System.ComponentModel;
using CsvHelper;
using ITLEFileSpec;

namespace TLEFileNoctuary
{
    // One class for the rows of each file, its properties in the file's column order: Timeline Explorer makes a grid
    // column of each public property, in this order, captioned by DisplayName. The noise files repeat the columns they
    // share, since inherited properties would not keep that order.
    // Time (host local) stays text: Timeline Explorer shifts a typed time with an offset to the viewer's zone.
    // Find searches ToString.

    [CsvRecord]
    public partial class TimelineRow : IFileSpecData
    {
        [DisplayName(Columns.TimeUtc), CsvColumn(Columns.TimeUtc), CsvConverter(typeof(RowTimeConverter))]
        public DateTime? TimeUtc { get; set; }

        [DisplayName(Columns.TimeHostLocal), CsvColumn(Columns.TimeHostLocal)]
        public string TimeHostLocal { get; set; }

        [DisplayName(Columns.Criticality), CsvColumn(Columns.Criticality)]
        public string Criticality { get; set; }

        [DisplayName(Columns.Host), CsvColumn(Columns.Host)]
        public string Host { get; set; }

        [DisplayName(Columns.Account), CsvColumn(Columns.Account)]
        public string Account { get; set; }

        [DisplayName(Columns.Attribution), CsvColumn(Columns.Attribution)]
        public string Attribution { get; set; }

        [DisplayName(Columns.Tactics), CsvColumn(Columns.Tactics)]
        public string Tactics { get; set; }

        [DisplayName(Columns.Descriptor), CsvColumn(Columns.Descriptor)]
        public string Descriptor { get; set; }

        [DisplayName(Columns.Details), CsvColumn(Columns.Details)]
        public string Details { get; set; }

        [DisplayName(Columns.Techniques), CsvColumn(Columns.Techniques)]
        public string Techniques { get; set; }

        [DisplayName(Columns.IndicatorMatch), CsvColumn(Columns.IndicatorMatch)]
        public string IndicatorMatch { get; set; }

        [DisplayName(Columns.Caveats), CsvColumn(Columns.Caveats)]
        public string Caveats { get; set; }

        [DisplayName(Columns.TimeLabel), CsvColumn(Columns.TimeLabel)]
        public string TimeLabel { get; set; }

        [DisplayName(Columns.Source), CsvColumn(Columns.Source)]
        public string Source { get; set; }

        [CsvIgnore] public int Line { get; set; }
        [CsvIgnore] public bool Tag { get; set; }

        public override string ToString() => string.Join(" ",
            RowTimeConverter.AsWritten(TimeUtc), TimeHostLocal, Criticality, Host, Account, Attribution, Tactics,
            Descriptor, Details, Techniques, IndicatorMatch, Caveats, TimeLabel, Source);
    }

    [CsvRecord]
    public partial class NoiseRow : IFileSpecData
    {
        [DisplayName(Columns.TimeUtc), CsvColumn(Columns.TimeUtc), CsvConverter(typeof(RowTimeConverter))]
        public DateTime? TimeUtc { get; set; }

        [DisplayName(Columns.TimeHostLocal), CsvColumn(Columns.TimeHostLocal)]
        public string TimeHostLocal { get; set; }

        [DisplayName(Columns.Criticality), CsvColumn(Columns.Criticality)]
        public string Criticality { get; set; }

        [DisplayName(Columns.Host), CsvColumn(Columns.Host)]
        public string Host { get; set; }

        [DisplayName(Columns.Account), CsvColumn(Columns.Account)]
        public string Account { get; set; }

        [DisplayName(Columns.Attribution), CsvColumn(Columns.Attribution)]
        public string Attribution { get; set; }

        [DisplayName(Columns.Tactics), CsvColumn(Columns.Tactics)]
        public string Tactics { get; set; }

        [DisplayName(Columns.Descriptor), CsvColumn(Columns.Descriptor)]
        public string Descriptor { get; set; }

        [DisplayName(Columns.Details), CsvColumn(Columns.Details)]
        public string Details { get; set; }

        [DisplayName(Columns.Techniques), CsvColumn(Columns.Techniques)]
        public string Techniques { get; set; }

        [DisplayName(Columns.IndicatorMatch), CsvColumn(Columns.IndicatorMatch)]
        public string IndicatorMatch { get; set; }

        [DisplayName(Columns.Caveats), CsvColumn(Columns.Caveats)]
        public string Caveats { get; set; }

        [DisplayName(Columns.TimeLabel), CsvColumn(Columns.TimeLabel)]
        public string TimeLabel { get; set; }

        [DisplayName(Columns.NoiseRule), CsvColumn(Columns.NoiseRule)]
        public string NoiseRule { get; set; }

        [DisplayName(Columns.Source), CsvColumn(Columns.Source)]
        public string Source { get; set; }

        [CsvIgnore] public int Line { get; set; }
        [CsvIgnore] public bool Tag { get; set; }

        public override string ToString() => string.Join(" ",
            RowTimeConverter.AsWritten(TimeUtc), TimeHostLocal, Criticality, Host, Account, Attribution, Tactics,
            Descriptor, Details, Techniques, IndicatorMatch, Caveats, TimeLabel, NoiseRule, Source);
    }

    [CsvRecord]
    public partial class AccountsRow : IFileSpecData
    {
        [DisplayName(Columns.Window), CsvColumn(Columns.Window)]
        public string Window { get; set; }

        [DisplayName(Columns.Kind), CsvColumn(Columns.Kind)]
        public string Kind { get; set; }

        [DisplayName(Columns.Account), CsvColumn(Columns.Account)]
        public string Account { get; set; }

        [DisplayName(Columns.LogonSession), CsvColumn(Columns.LogonSession)]
        public string LogonSession { get; set; }

        [DisplayName(Columns.LogonKind), CsvColumn(Columns.LogonKind)]
        public string LogonKind { get; set; }

        [DisplayName(Columns.SourceHost), CsvColumn(Columns.SourceHost)]
        public string SourceHost { get; set; }

        [DisplayName(Columns.Start), CsvColumn(Columns.Start), CsvConverter(typeof(RowTimeConverter))]
        public DateTime? Start { get; set; }

        [DisplayName(Columns.StartBecause), CsvColumn(Columns.StartBecause)]
        public string StartBecause { get; set; }

        [DisplayName(Columns.End), CsvColumn(Columns.End), CsvConverter(typeof(RowTimeConverter))]
        public DateTime? End { get; set; }

        [DisplayName(Columns.EndBecause), CsvColumn(Columns.EndBecause)]
        public string EndBecause { get; set; }

        [DisplayName(Columns.Duration), CsvColumn(Columns.Duration)]
        public string Duration { get; set; }

        [DisplayName(Columns.Caveats), CsvColumn(Columns.Caveats)]
        public string Caveats { get; set; }

        [DisplayName(Columns.Source), CsvColumn(Columns.Source)]
        public string Source { get; set; }

        [CsvIgnore] public int Line { get; set; }
        [CsvIgnore] public bool Tag { get; set; }

        public override string ToString() => string.Join(" ",
            Window, Kind, Account, LogonSession, LogonKind, SourceHost, RowTimeConverter.AsWritten(Start),
            StartBecause, RowTimeConverter.AsWritten(End), EndBecause, Duration, Caveats, Source);
    }

    [CsvRecord]
    public partial class AccountsNoiseRow : IFileSpecData
    {
        [DisplayName(Columns.Window), CsvColumn(Columns.Window)]
        public string Window { get; set; }

        [DisplayName(Columns.Kind), CsvColumn(Columns.Kind)]
        public string Kind { get; set; }

        [DisplayName(Columns.Account), CsvColumn(Columns.Account)]
        public string Account { get; set; }

        [DisplayName(Columns.LogonSession), CsvColumn(Columns.LogonSession)]
        public string LogonSession { get; set; }

        [DisplayName(Columns.LogonKind), CsvColumn(Columns.LogonKind)]
        public string LogonKind { get; set; }

        [DisplayName(Columns.SourceHost), CsvColumn(Columns.SourceHost)]
        public string SourceHost { get; set; }

        [DisplayName(Columns.Start), CsvColumn(Columns.Start), CsvConverter(typeof(RowTimeConverter))]
        public DateTime? Start { get; set; }

        [DisplayName(Columns.StartBecause), CsvColumn(Columns.StartBecause)]
        public string StartBecause { get; set; }

        [DisplayName(Columns.End), CsvColumn(Columns.End), CsvConverter(typeof(RowTimeConverter))]
        public DateTime? End { get; set; }

        [DisplayName(Columns.EndBecause), CsvColumn(Columns.EndBecause)]
        public string EndBecause { get; set; }

        [DisplayName(Columns.Duration), CsvColumn(Columns.Duration)]
        public string Duration { get; set; }

        [DisplayName(Columns.Caveats), CsvColumn(Columns.Caveats)]
        public string Caveats { get; set; }

        [DisplayName(Columns.NoiseRule), CsvColumn(Columns.NoiseRule)]
        public string NoiseRule { get; set; }

        [DisplayName(Columns.Source), CsvColumn(Columns.Source)]
        public string Source { get; set; }

        [CsvIgnore] public int Line { get; set; }
        [CsvIgnore] public bool Tag { get; set; }

        public override string ToString() => string.Join(" ",
            Window, Kind, Account, LogonSession, LogonKind, SourceHost, RowTimeConverter.AsWritten(Start),
            StartBecause, RowTimeConverter.AsWritten(End), EndBecause, Duration, Caveats, NoiseRule, Source);
    }
}
