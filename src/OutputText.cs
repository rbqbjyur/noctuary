// SPDX-License-Identifier: 0BSD
// Copyright (C) 2026 by outis
//
// One text as the outputs write it: a time, a count, a cell, a CSV line. The
// steps not moved here have the same in PowerShell, named at each.
namespace HELPER_NAMESPACE {
    using System;
    using System.Globalization;
    using System.Text;

    public static class OutputText {
        // ConvertTo-TimeText, digit by digit: DateTime.ToString takes several times as long.
        public static string OfTime(DateTime time, bool knownUtc) {
            char[] text = "0000-00-00T00:00:00.0000000Z".ToCharArray(0, knownUtc ? 28 : 27);
            WriteDigits(text, 0, 4, time.Year);
            WriteDigits(text, 5, 2, time.Month);
            WriteDigits(text, 8, 2, time.Day);
            WriteDigits(text, 11, 2, time.Hour);
            WriteDigits(text, 14, 2, time.Minute);
            WriteDigits(text, 17, 2, time.Second);
            WriteDigits(text, 20, 7, (int)(time.Ticks % TimeSpan.TicksPerSecond));
            return new string(text);
        }

        private static void WriteDigits(char[] text, int start, int width, int number) {
            for (int i = start + width - 1; i >= start; i--) {
                text[i] = (char)('0' + number % 10);
                number /= 10;
            }
        }

        // Whether a text is one OfTime gives.
        public static bool IsTime(string text) {
            const string form = "0000-00-00T00:00:00.0000000";
            if (text.Length != form.Length && !(text.Length == form.Length + 1 && text[form.Length] == 'Z')) { return false; }
            for (int i = 0; i < form.Length; i++) {
                // A digit of any script, as \d takes it.
                if (form[i] == '0' ? !char.IsDigit(text[i]) : text[i] != form[i]) { return false; }
            }
            return true;
        }

        // Format-Count.
        public static string OfCount(long count) { return count.ToString("#,0", CultureInfo.InvariantCulture); }

        // Whether a text holds a character below U+0020, a tab among them.
        public static bool HasControl(string text) {
            for (int i = 0; i < text.Length; i++) { if (text[i] < ' ') { return true; } }
            return false;
        }

        // ConvertTo-CellText.
        public static string OfCell(string text, bool keepLineBreaks) {
            if (!HasControl(text)) { return text; }
            StringBuilder cell = new StringBuilder(text.Length + 16);
            for (int i = 0; i < text.Length; i++) {
                char one = text[i];
                if (one >= ' ' || one == '\t') { cell.Append(one); continue; }
                if (keepLineBreaks) {
                    if (one == '\r' && i + 1 < text.Length && text[i + 1] == '\n') { i++; one = '\n'; }
                    if (one == '\n') { cell.Append("\r\n"); continue; }
                }
                cell.Append((char)(0x2400 + one));
            }
            return cell.ToString();
        }

        // A text without the line breaks that end it, each a LF or a CR LF.
        public static string WithoutLastBreaks(string text) {
            int end = text.Length;
            while (end > 0 && text[end - 1] == '\n') {
                end--;
                if (end > 0 && text[end - 1] == '\r') { end--; }
            }
            return text.Substring(0, end);
        }

        public static int CountLines(string text) {
            int lines = 1;
            for (int i = 0; i < text.Length; i++) { if (text[i] == '\n') { lines++; } }
            return lines;
        }

        // Format-CsvLine, with the line's end.
        public static void AppendCsvLine(StringBuilder to, string[] cells) {
            for (int i = 0; i < cells.Length; i++) { to.Append(i == 0 ? "\"" : ",\"").Append(cells[i].Replace("\"", "\"\"")).Append('"'); }
            to.Append("\r\n");
        }
    }
}
