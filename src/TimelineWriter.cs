// SPDX-License-Identifier: 0BSD
// Copyright (C) 2026 by outis
//
// Writes the timeline and the noise file (Invoke-TimelineOutput,
// modules\Outputs\Outputs.ps1): every row, in the timeline's order, to the files of
// its kind in each form asked for.
namespace Noctuary.Helpers {
    using System;
    using System.Collections;
    using System.Collections.Generic;
    using System.IO;
    using System.Text;
    using System.Threading;

    public sealed class TimelineWriter {
        // What is made of a row before its lines are.
        private sealed class RowTexts {
            public string[] SourceEntries;
            public string Source;
            public List<Detail> Details; // null once the cell alone is needed
            public string DetailsCell;
        }

        // One of the files, open.
        private sealed class OpenFile {
            public IDictionary File;     // its record (New-OutputFile)
            public StreamWriter Writer;
            public string Form;
            public bool IsNoise;
            public string[] Columns;
            public OdsRowText RowText;   // of a workbook's part file, else null
            public int Rows;
        }

        private const int RowsBetweenChecks = 1000; // for a stop, and for the count

        private readonly RowDetails rowDetails;
        private readonly RowSources rowSources;
        private readonly RowCells rowCells;
        private readonly RowJson rowJson;
        private readonly ValueFiles valueFiles;
        private readonly int calcCellLength;
        private bool withJson;
        private bool withOds;

        // With a workbook, each row whose Details Calc shows only the start of: its
        // time and Source, in the rows' order.
        public readonly List<string> DetailsCalcCuts = new List<string>();

        // calcCellLength: the most characters of a cell that Calc shows.
        public TimelineWriter(DetailTables detailTables, ExaminedHost examinedHost, RowSources rowSources, ValueFiles valueFiles, int calcCellLength) {
            rowDetails = new RowDetails(detailTables, examinedHost);
            this.rowSources = rowSources;
            rowCells = new RowCells(examinedHost);
            rowJson = new RowJson(examinedHost);
            this.valueFiles = valueFiles;
            this.calcCellLength = calcCellLength;
        }

        // rows: Get-WrittenRow's. shownRows and descriptors: Get-ShownRow's of each's
        // action and Get-RowDescriptor's of each. files: Get-RowOutputFile's records, each given
        // its Rows. All files are closed and whole, or all those made are removed and
        // marked so: a part of an output would read as a whole one (ADR 0011).
        // counts: the rows written and their number.
        public void Write(IList rows, object[] shownRows, string[] descriptors, IList files, long[] counts, CancellationToken stop) {
            counts[1] = rows.Count;
            foreach (object file in files) {
                string form = PowerShellValue.ReadText(PowerShellValue.ReadTable(file)["Form"]);
                if (form == "jsonl") { withJson = true; }
                if (form == "ods-part") { withOds = true; }
            }
            RowTexts[] textsOf = new RowTexts[rows.Count]; // of the rows sorted by their texts, until each is written
            int[] order = Sort(rows, shownRows, textsOf, stop);

            List<OpenFile> opened = new List<OpenFile>();
            bool isWhole = false;
            try {
                foreach (object file in files) { opened.Add(Open(PowerShellValue.ReadTable(file))); }
                for (int i = 0; i < order.Length; i++) {
                    int place = order[i];
                    Row row = (Row)PowerShellValue.Unwrap(rows[place]);
                    RowTexts texts = textsOf[place] ?? MakeTexts(row, shownRows[place]);
                    textsOf[place] = null;
                    WriteRow(opened, row, descriptors[place], texts);
                    if ((i + 1) % RowsBetweenChecks == 0) {
                        Interlocked.Add(ref counts[0], RowsBetweenChecks);
                        stop.ThrowIfCancellationRequested();
                    }
                }
                Interlocked.Add(ref counts[0], order.Length % RowsBetweenChecks);
                // Closing writes what is still held: a failure there is the walk's.
                foreach (OpenFile open in opened) {
                    open.Writer.Dispose();
                    open.File["Rows"] = open.Rows;
                }
                isWhole = true;
            } finally {
                if (!isWhole) { foreach (OpenFile open in opened) { Remove(open); } }
            }
        }

        // The rows' places in the timeline's order: by time, then Source, then
        // Details, each as its cell's text sorts by UTF-16 code units, so a time of
        // unknown zone (no Z) stands before the same time in UTC, and no time last.
        // Rows alike in all three keep the order given. The texts are made of the
        // rows alone that share a time, the long values whole.
        private int[] Sort(IList rows, object[] shownRows, RowTexts[] textsOf, CancellationToken stop) {
            long[] keys = new long[rows.Count];
            int[] places = new int[rows.Count];
            for (int i = 0; i < keys.Length; i++) {
                Row row = (Row)PowerShellValue.Unwrap(rows[i]);
                places[i] = i;
                keys[i] = row.Time == null ? long.MaxValue : row.Time.Value.Ticks * 2 + (row.TimeKnownUtc ? 1 : 0);
            }
            Array.Sort(keys, places);
            int made = 0;
            int first = 0;
            for (int next = 1; next <= keys.Length; next++) {
                if (next < keys.Length && keys[next] == keys[first]) { continue; }
                if (next - first > 1) {
                    // U+0000 sorts before every other code unit, so a text comes before a
                    // longer one that begins with it; the place, of one width, settles the rest.
                    string[] tied = new string[next - first];
                    int[] tiedPlaces = new int[next - first];
                    for (int i = 0; i < tied.Length; i++) {
                        if (++made % RowsBetweenChecks == 0) { stop.ThrowIfCancellationRequested(); }
                        int place = places[first + i];
                        tiedPlaces[i] = place;
                        RowTexts texts = MakeTexts((Row)PowerShellValue.Unwrap(rows[place]), shownRows[place]);
                        textsOf[place] = texts;
                        tied[i] = texts.Source + "\0" + texts.DetailsCell + "\0" + place.ToString("D10");
                        if (!withJson && !valueFiles.HasLongValue(texts.Details)) { texts.Details = null; }
                    }
                    Array.Sort(tied, tiedPlaces, StringComparer.Ordinal);
                    tiedPlaces.CopyTo(places, first);
                }
                first = next;
            }
            return places;
        }

        private RowTexts MakeTexts(Row row, object shownRow) {
            RowTexts texts = new RowTexts();
            texts.SourceEntries = rowSources.EntriesOf(row);
            texts.Source = string.Join("; ", texts.SourceEntries);
            texts.Details = rowDetails.Of(ActionOf(row), (Row)PowerShellValue.Unwrap(shownRow));
            texts.DetailsCell = RowCells.DetailsCell(texts.Details, null);
            return texts;
        }

        // The row that an action's time is read off: of its last row the first.
        internal static Row ActionOf(Row row) { return row.Part == "last" ? row.OtherRow : row; }

        // A file already there is never written over. UTF-8 without a byte order
        // mark; CSV with a header.
        private static OpenFile Open(IDictionary file) {
            FileStream stream = File.Open(PowerShellValue.ReadText(file["Path"]), FileMode.CreateNew, FileAccess.Write);
            OpenFile open = new OpenFile {
                File = file, Writer = new StreamWriter(stream, new UTF8Encoding(false), 1 << 16), Form = PowerShellValue.ReadText(file["Form"]),
                IsNoise = PowerShellValue.ReadFlag(file["Noise"]), Columns = PowerShellValue.ReadTexts(file["Columns"]),
                RowText = PowerShellValue.Unwrap(file["RowText"]) as OdsRowText
            };
            if (open.Form == "csv") {
                StringBuilder header = new StringBuilder();
                OutputText.AppendCsvLine(header, open.Columns);
                open.Writer.Write(header.ToString());
            }
            return open;
        }

        private void WriteRow(List<OpenFile> opened, Row row, string descriptor, RowTexts texts) {
            string[] valueFileOfLine = null;
            if (texts.Details != null && valueFiles.HasLongValue(texts.Details)) {
                valueFiles.Move(row, texts.Details);
                List<string> filesOfLines = new List<string>();
                texts.DetailsCell = RowCells.DetailsCell(texts.Details, filesOfLines); // the one before held the whole value
                valueFileOfLine = filesOfLines.ToArray();
            }
            string[] cells = rowCells.Of(row, descriptor, texts.DetailsCell, texts.Source);
            if (withOds && IsCutByCalc(texts.DetailsCell)) { DetailsCalcCuts.Add(cells[RowCells.TimePlace] + "  " + texts.Source); }
            bool isNoise = row.DroppedBy != "";
            if (isNoise) {
                // The noise rule stands before Source, the last cell (ADR 0011).
                List<string> withRule = new List<string>(cells);
                withRule.Insert(cells.Length - 1, row.DroppedBy);
                cells = withRule.ToArray();
            }
            foreach (OpenFile open in opened) {
                if (open.IsNoise != isNoise) { continue; }
                StringBuilder line = new StringBuilder();
                if (open.Form == "csv") { OutputText.AppendCsvLine(line, cells); }
                else if (open.Form == "ods-part") { line.Append(open.RowText.Of(cells, valueFileOfLine)).Append('\n'); }
                else {
                    rowJson.Append(line, open.Columns, cells, row, descriptor, texts.Details, texts.SourceEntries);
                    line.Append('\n');
                }
                open.Writer.Write(line.ToString());
                open.Rows++;
            }
        }

        // Whether Calc shows only the start of a cell: a line break is one character
        // there, a tab four spaces, so a cell under a quarter of the limit is whole.
        private bool IsCutByCalc(string cell) {
            return 4 * cell.Length > calcCellLength && cell.Replace("\r\n", "\n").Replace("\t", "    ").Length > calcCellLength;
        }

        // The failure that ends the walk is the one that stands; a file that stays
        // is Remove-RunOutput's to name.
        private static void Remove(OpenFile open) {
            try { open.Writer.Dispose(); } catch (Exception) { }
            try {
                File.Delete(PowerShellValue.ReadText(open.File["Path"]));
                open.File["Removed"] = true;
            } catch (Exception) { }
        }
    }
}
