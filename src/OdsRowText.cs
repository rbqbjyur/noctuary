// SPDX-License-Identifier: 0BSD
// Copyright (C) 2026 by outis
//
// A row's cells as the text of an ODS sheet's row (functions\Ods.ps1;
// ADR 0007: about 0.03 ms a row, PowerShell's best about 0.30 ms, both
// on 5.1; one real timeline has 180,246 rows).
namespace HELPER_NAMESPACE {
    using System;
    using System.Text;

    // The rows of one ODS sheet as text.
    public sealed class OdsRowText {
        private readonly string[] kinds;
        private readonly string[] textStarts;
        private readonly int charactersPerLine;
        private readonly int mostLines;

        // Each column's kind and the start of its text cell; the characters a
        // line of the details column holds, 0 where every row is one line high;
        // the most lines a row is high.
        public OdsRowText(string[] kinds, string[] textStarts, int charactersPerLine, int mostLines) {
            this.kinds = kinds;
            this.textStarts = textStarts;
            this.charactersPerLine = charactersPerLine;
            this.mostLines = mostLines;
        }

        // A row's cells as one table:table-row, on one line. valueFiles: by the
        // line of Details, the file of the long value it holds, named from the
        // run folder, or ""; null where the row has none. Its name is a link on
        // that line alone, never where the evidence holds the same text.
        public string Of(string[] cells, string[] valueFiles) {
            StringBuilder xml = new StringBuilder(2048);
            int height = 1;
            for (int i = 0; i < cells.Length; i++) {
                string text = cells[i];
                if (text.Length == 0) { xml.Append("<table:table-cell/>"); continue; }
                if (kinds[i] == "time" && IsUtcTime(text)) {
                    // Cut to five digits of a second: Calc rounds what it shows to five.
                    xml.Append("<table:table-cell table:style-name=\"time\" office:value-type=\"date\" office:date-value=\"").Append(text, 0, 25);
                    xml.Append("\"><text:p>").Append(text, 0, 25).Append("Z</text:p></table:table-cell>");
                    continue;
                }
                if (kinds[i] == "count") {
                    xml.Append("<table:table-cell office:value-type=\"float\" office:value=\"").Append(text).Append("\"><text:p>");
                    xml.Append(text).Append("</text:p></table:table-cell>");
                    continue;
                }
                xml.Append(textStarts[i]);
                if (kinds[i] == "details") {
                    int lines = AppendParagraphs(xml, text, valueFiles);
                    if (charactersPerLine > 0) { height = Math.Min(lines, mostLines); }
                } else {
                    AppendText(xml, text, 0, text.Length);
                }
                xml.Append("</text:p></table:table-cell>");
            }
            return "<table:table-row table:style-name=\"lines" + height + "\">" + xml.ToString() + "</table:table-row>";
        }

        // yyyy-MM-ddTHH:mm:ss.fffffffZ, the one form in which a time known to be UTC is written.
        private static bool IsUtcTime(string text) {
            const string form = "0000-00-00T00:00:00.0000000Z";
            if (text.Length != form.Length) { return false; }
            for (int i = 0; i < form.Length; i++) {
                if (form[i] == '0' ? (text[i] < '0' || text[i] > '9') : text[i] != form[i]) { return false; }
            }
            return true;
        }

        // Each line a paragraph. Returns the lines they take in the column, an
        // estimate: Calc wraps by the letters' widths.
        private int AppendParagraphs(StringBuilder xml, string text, string[] valueFiles) {
            int lines = 0;
            int paragraph = 0;
            int start = 0;
            while (true) {
                int end = text.IndexOf('\n', start);
                int stop = end < 0 ? text.Length : end;
                if (end > start && text[end - 1] == '\r') { stop = end - 1; }
                if (start > 0) { xml.Append("</text:p><text:p>"); }
                if (valueFiles != null && paragraph < valueFiles.Length && valueFiles[paragraph].Length > 0) {
                    AppendLinkedLine(xml, text, start, stop, valueFiles[paragraph]);
                } else {
                    AppendText(xml, text, start, stop);
                }
                paragraph++;
                lines++;
                if (charactersPerLine > 0 && stop - start > charactersPerLine) { lines += (stop - start - 1) / charactersPerLine; }
                if (end < 0) { return lines; }
                start = end + 1;
            }
        }

        // The characters from start to before stop, valueFile, the last of its
        // name there, a link to it. The target begins with ../ because Calc
        // takes the workbook itself for the folder a link starts from; the name
        // needs no escaping, being letters, digits and . _ - alone
        // (Get-ValueFileName).
        private static void AppendLinkedLine(StringBuilder xml, string text, int start, int stop, string valueFile) {
            int name = text.LastIndexOf(valueFile, stop - 1, stop - start, StringComparison.Ordinal);
            AppendText(xml, text, start, name);
            xml.Append("<text:a xlink:type=\"simple\" xlink:href=\"../").Append(valueFile.Replace('\\', '/')).Append("\">").Append(valueFile).Append("</text:a>");
            AppendText(xml, text, name + valueFile.Length, stop);
        }

        // The characters from start to before stop, as a paragraph's content. Kept
        // but these: a tab is four spaces, and U+FFFE and U+FFFF, which no XML
        // file can hold, U+FFFD. A reader drops a space at the paragraph's start
        // or end or after another (OpenDocument 1.3, part 3, 6.1.2), so each such
        // run is written as an element with its count.
        private static void AppendText(StringBuilder xml, string text, int start, int stop) {
            int written = start; // the characters before this place are in the text
            for (int i = start; i < stop; i++) {
                char one = text[i];
                if (one != ' ' && one != '&' && one != '<' && one != '>' && one != '\t' && one < '\uFFFE') { continue; }
                int after = i + 1;
                string instead = null;
                if (one == ' ') {
                    while (after < stop && text[after] == ' ') { after++; }
                    if (after - i == 1 && i > start && after < stop) { continue; }
                    instead = "<text:s text:c=\"" + (after - i) + "\"/>";
                } else if (one == '&') { instead = "&amp;"; }
                else if (one == '<') { instead = "&lt;"; }
                else if (one == '>') { instead = "&gt;"; }
                else if (one == '\t') { instead = "<text:s text:c=\"4\"/>"; }
                else { instead = "\uFFFD"; }
                xml.Append(text, written, i - written).Append(instead);
                written = after;
                i = after - 1;
            }
            xml.Append(text, written, stop - written);
        }
    }
}
