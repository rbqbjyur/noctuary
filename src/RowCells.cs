// SPDX-License-Identifier: 0BSD
// Copyright (C) 2026 by outis
//
// A row's cells as the CSV holds them (ADR 0011).
namespace Noctuary.Helpers {
    using System.Collections.Generic;
    using System.Text;

    public sealed class RowCells {
        internal const int TimePlace = 0;
        internal const int DetailsPlace = 8;
        private readonly ExaminedHost examinedHost;

        public RowCells(ExaminedHost examinedHost) { this.examinedHost = examinedHost; }

        // In $TimelineColumns' order, one line a cell bar Details. source: the
        // entries of Source, joined.
        public string[] Of(Row row, string descriptor, string detailsCell, string source) {
            string time = "not determined (" + row.TimeNote + ")";
            string localTime = time;
            if (row.Time != null) {
                time = OutputText.OfTime(row.Time.Value, row.TimeKnownUtc);
                localTime = examinedHost.LocalTimeOf(row.Time.Value, row.TimeKnownUtc);
            }
            string attribution = row.AttributionBasis;
            if (attribution == "active window") { attribution += " (" + string.Join("; ", row.ActiveWindows) + ")"; }
            else if (attribution == "most likely" || attribution == "not determined") { attribution += " (" + row.AttributionNote + ")"; }
            string[] cells = {
                time, localTime, row.Criticality, string.Join(" > ", examinedHost.HostsOf(row)), string.Join("; ", row.Accounts), attribution,
                string.Join("; ", row.Tactics), descriptor, "", string.Join("; ", row.Techniques), string.Join("; ", IndicatorsOf(row)),
                string.Join("; ", row.Caveats), row.TimeLabel, source
            };
            for (int i = 0; i < cells.Length; i++) { cells[i] = OutputText.OfCell(cells[i] ?? "", false); }
            // Details last, its line breaks its own.
            cells[DetailsPlace] = detailsCell;
            return cells;
        }

        // What a row matches, a title once: two indicators can have one.
        public static string[] IndicatorsOf(Row row) {
            if (row.Matches.Length == 0) { return Empty.Texts; }
            List<string> names = new List<string>();
            foreach (object match in row.Matches) {
                string name = ((RowMatch)PowerShellValue.Unwrap(match)).Name;
                if (!names.Contains(name)) { names.Add(name); }
            }
            return names.ToArray();
        }

        // How a value stands in Details: on its label's line, or below the label
        // with those under five lines before the longer ones. The line breaks that
        // end it add no line.
        internal enum Form { OneLine, Short, Long }

        internal static Form FormOf(string value) {
            if (value.IndexOf('\n') < 0) { return Form.OneLine; }
            int lines = OutputText.CountLines(OutputText.WithoutLastBreaks(value));
            return lines == 1 ? Form.OneLine : lines < 5 ? Form.Short : Form.Long;
        }

        // The Details cell: "Label: value" each on its line; below them each value of
        // several lines, a blank line between two such values. valueFiles, where not
        // null, is given for each value of one line, and so by the cell's lines from
        // its first, the file of a long value, else "".
        public static string DetailsCell(List<Detail> details, List<string> valueFiles) {
            StringBuilder cell = new StringBuilder();
            foreach (Detail detail in details) {
                if (FormOf(detail.Value) != Form.OneLine) { continue; }
                if (cell.Length > 0) { cell.Append("\r\n"); }
                cell.Append(OutputText.OfCell(detail.Label, false)).Append(": ").Append(OutputText.OfCell(OutputText.WithoutLastBreaks(detail.Value), true));
                if (valueFiles != null) { valueFiles.Add(detail.File ?? ""); }
            }
            bool isFirst = true;
            foreach (Form form in new Form[] { Form.Short, Form.Long }) {
                foreach (Detail detail in details) {
                    if (FormOf(detail.Value) != form) { continue; }
                    if (cell.Length > 0) { cell.Append(isFirst ? "\r\n" : "\r\n\r\n"); }
                    isFirst = false;
                    cell.Append(OutputText.OfCell(detail.Label, false)).Append(":\r\n").Append(OutputText.OfCell(OutputText.WithoutLastBreaks(detail.Value), true));
                }
            }
            return cell.ToString();
        }
    }
}
