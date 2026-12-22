// SPDX-License-Identifier: 0BSD
// Copyright (C) 2026 by outis

using System;
using System.Collections.Generic;
using System.ComponentModel;
using System.Text;
using CsvHelper;
using ITLEFileSpec;
using Serilog;
using TLEFilePlugins.Shared;

namespace TLEFileNoctuary
{
    // One class for each of noctuary's CSVs that holds rows; the overview opens with Timeline Explorer's generic plugin.
    // Timeline Explorer picks the class whose ExpectedHeaders holds a file's first line. It names a layout after the
    // class, so renaming one loses an analyst's saved layout. A release that adds a column adds its header line to the
    // class and keeps the earlier ones; the column's property is then [CsvColumn(..., Optional = true)].

    /// <summary>&lt;host&gt;_timeline.csv</summary>
    public class NoctuaryTimeline : NoctuaryFile<TimelineRow>, IFileSpec
    {
        public NoctuaryTimeline() : base(Columns.OfTimeline)
        {
        }

        public string FileDescription => "noctuary timeline, as noctuary 2.0.0 writes it";
        public string InternalGuid => "4db97603-e182-4581-bf80-82a4deae83ea";
    }

    /// <summary>&lt;host&gt;_noise.csv: the rows noise rules dropped from the timeline</summary>
    public class NoctuaryNoise : NoctuaryFile<NoiseRow>, IFileSpec
    {
        public NoctuaryNoise() : base(Columns.OfNoise)
        {
        }

        public string FileDescription => "noctuary noise file, as noctuary 2.0.0 writes it";
        public string InternalGuid => "301fa44c-2b34-47fe-9809-b1c41da6ac78";
    }

    /// <summary>&lt;host&gt;_accounts.csv</summary>
    public class NoctuaryAccounts : NoctuaryFile<AccountsRow>, IFileSpec
    {
        public NoctuaryAccounts() : base(Columns.OfAccounts)
        {
        }

        public string FileDescription => "noctuary accounts output, as noctuary 2.0.0 writes it";
        public string InternalGuid => "e44ca307-ede4-49e7-bbf0-d0cb97f89c63";
    }

    /// <summary>&lt;host&gt;_accounts-noise.csv: the active windows whose logon row a noise rule dropped</summary>
    public class NoctuaryAccountsNoise : NoctuaryFile<AccountsNoiseRow>, IFileSpec
    {
        public NoctuaryAccountsNoise() : base(Columns.OfAccountsNoise)
        {
        }

        public string FileDescription => "noctuary accounts noise file, as noctuary 2.0.0 writes it";
        public string InternalGuid => "2ff3f0a3-4be7-4844-b0b6-083a6f5624d1";
    }

    /// <summary>
    ///     What the four classes share. Not itself an IFileSpec: Timeline Explorer creates every IFileSpec type it finds
    /// </summary>
    public abstract class NoctuaryFile<TRow> where TRow : IFileSpecData
    {
        private static readonly Encoding StrictUtf8 = new UTF8Encoding(false, throwOnInvalidBytes: true);
        private readonly int _columnCount;

        protected NoctuaryFile(string[] columns)
        {
            _columnCount = columns.Length;
            ExpectedHeaders = new HashSet<string>(StringComparer.OrdinalIgnoreCase) {Columns.HeaderLine(columns)};
        }

        public string Author => "outis";
        public HashSet<string> ExpectedHeaders { get; }
        public IBindingList DataList { get; } = new BindingList<TRow>();
        public List<int> TaggedLines { get; set; } = new List<int>();

        /// <summary>
        ///     Loads the file's rows into DataList. What the grid can't show as the file has it goes to Timeline Explorer's
        ///     Messages
        /// </summary>
        public void ProcessFile(string filename)
        {
            RowTimeConverter.UnreadTimes = 0;

            // CsvHelper counts the header as record 1, the grid's Line column the first row as 1
            var options = CsvLoader.Options.With(
                (nameof(CsvReaderOptions.OnMalformedRecord), (Action<CsvMalformedRecord>) (record => Log.Warning(
                    "{File}: line {Line} is damaged ({Reason}); its cells may not be as written",
                    filename, record.RecordNumber - 1, record.Reason))),
                // CsvHelper hands each row to this before reading its cells; no row is ever skipped
                (nameof(CsvReaderOptions.ShouldSkipRecord), (CsvShouldSkipRecord) (row =>
                {
                    ReportUnlikelyRow(filename, row);
                    return false;
                })));
            CsvLoader.Load<TRow>(filename, DataList, TaggedLines, options);

            if (RowTimeConverter.UnreadTimes > 0)
            {
                Log.Warning("{File}: {Count} time cells are not in a form noctuary writes and are shown empty, the first on line {Line}",
                    filename, RowTimeConverter.UnreadTimes, RowTimeConverter.FirstUnreadLine);
            }
        }

        /// <summary>What CsvHelper reads without a word though the grid then differs from the file</summary>
        private void ReportUnlikelyRow(string filename, CsvRow row)
        {
            if (row.FieldCount != _columnCount)
            {
                Log.Warning("{File}: line {Line} has {Cells} cells, the header {Columns}; cells may be missing or in the wrong columns",
                    filename, row.RowNumber, row.FieldCount, _columnCount);
            }

            try
            {
                StrictUtf8.GetCharCount(row.RawRecord.ToArray());
            }
            catch (DecoderFallbackException)
            {
                Log.Warning("{File}: line {Line} holds bytes that are not UTF-8, shown as U+FFFD", filename, row.RowNumber);
            }
        }
    }
}
