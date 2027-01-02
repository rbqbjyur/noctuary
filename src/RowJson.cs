// SPDX-License-Identifier: 0BSD
// Copyright (C) 2026 by outis
//
// A row as a line of JSON Lines (ADR 0011): by column the exact value, no
// control picture in it, several values as an array, of one or none too, else
// the CSV's cell; then what only this form holds.
namespace Noctuary.Helpers {
    using System.Collections;
    using System.Collections.Generic;
    using System.Globalization;
    using System.Text;

    public sealed class RowJson {
        private readonly ExaminedHost examinedHost;

        public RowJson(ExaminedHost examinedHost) { this.examinedHost = examinedHost; }

        // columns: the file's, one a cell. sources: the entries of Source.
        public void Append(StringBuilder to, string[] columns, string[] cells, Row row, string descriptor, List<Detail> details, string[] sources) {
            for (int i = 0; i < columns.Length; i++) {
                AppendName(to, i == 0 ? '{' : ',', columns[i]);
                switch (columns[i]) {
                    case "Host": AppendTexts(to, examinedHost.HostsOf(row)); break;
                    case "Account": AppendTexts(to, row.Accounts); break;
                    case "Tactics": AppendTexts(to, row.Tactics); break;
                    case "Descriptor": JsonText.AppendString(to, descriptor); break;
                    case "Details": AppendDetails(to, details); break;
                    case "Techniques": AppendTexts(to, row.Techniques); break;
                    case "Indicator match": AppendTexts(to, RowCells.IndicatorsOf(row)); break;
                    case "Caveats": AppendTexts(to, row.Caveats); break;
                    case "Source": AppendTexts(to, sources); break;
                    default: JsonText.AppendString(to, cells[i]); break;
                }
            }
            if (row.OtherRow != null) {
                AppendText(to, ',', "Row", row.Part);
                AppendText(to, ',', "Other row", OutputText.OfTime(row.OtherRow.Time.Value, row.OtherRow.TimeKnownUtc));
            }
            if (row.Untested.Length > 0) { AppendUntested(to, row.Untested); }
            if (row.Attempts != null) {
                AppendSpan(to, "Attempts", row.Attempts, OutputText.OfTime(TimelineWriter.ActionOf(row).Time.Value, TimelineWriter.ActionOf(row).TimeKnownUtc));
                if (row.Attempts["Spray"] != null) { AppendSpray(to, PowerShellValue.ReadTable(row.Attempts["Spray"])); }
            }
            if (row.Repeats != null) { AppendSpan(to, "Repeats", row.Repeats, OutputText.OfTime(TimelineWriter.ActionOf(row).Time.Value, TimelineWriter.ActionOf(row).TimeKnownUtc)); }
            if (row.RefusedBefore != null) {
                AppendRefused(to, "Refused before", PowerShellValue.ReadTable(row.RefusedBefore["Own"]));
                AppendRefused(to, "Refused before for other accounts", PowerShellValue.ReadTable(row.RefusedBefore["Others"]));
            }
            if (row.EngineErrors != null) { AppendSpan(to, "Errors in the engine", row.EngineErrors, RowDetails.ReadTimeText(PowerShellValue.ReadTable(row.EngineErrors["First"]))); }
            AppendRecords(to, row);
            to.Append('}');
        }

        private static void AppendName(StringBuilder to, char before, string name) {
            to.Append(before);
            JsonText.AppendString(to, name);
            to.Append(':');
        }

        private static void AppendText(StringBuilder to, char before, string name, string value) {
            AppendName(to, before, name);
            JsonText.AppendString(to, value);
        }

        private static void AppendNumber(StringBuilder to, char before, string name, long value) {
            AppendName(to, before, name);
            to.Append(value.ToString(CultureInfo.InvariantCulture));
        }

        private static void AppendTexts(StringBuilder to, string[] texts) {
            to.Append('[');
            for (int i = 0; i < texts.Length; i++) {
                if (i > 0) { to.Append(','); }
                JsonText.AppendString(to, texts[i]);
            }
            to.Append(']');
        }

        // In the cell's order.
        private static void AppendDetails(StringBuilder to, List<Detail> details) {
            to.Append('[');
            bool isFirst = true;
            foreach (RowCells.Form form in new RowCells.Form[] { RowCells.Form.OneLine, RowCells.Form.Short, RowCells.Form.Long }) {
                foreach (Detail detail in details) {
                    if (RowCells.FormOf(detail.Value) != form) { continue; }
                    if (!isFirst) { to.Append(','); }
                    isFirst = false;
                    AppendText(to, '{', "label", detail.Label);
                    AppendText(to, ',', "value", detail.Value);
                    AppendText(to, ',', "record", detail.RecordKind);
                    AppendText(to, ',', "field", detail.Field);
                    if (detail.File != null) {
                        AppendText(to, ',', "file", detail.File);
                        AppendNumber(to, ',', "length", detail.Length);
                    }
                    to.Append('}');
                }
            }
            to.Append(']');
        }

        // The fields for which indicators were not tested; the titles of their set
        // are in the overview.
        private static void AppendUntested(StringBuilder to, object[] untested) {
            AppendName(to, ',', "Indicators not tested");
            for (int i = 0; i < untested.Length; i++) {
                IDictionary field = PowerShellValue.ReadTable(untested[i]);
                to.Append(i == 0 ? '[' : ',');
                AppendText(to, '{', "record", PowerShellValue.ReadText(field["RecordKind"]));
                AppendText(to, ',', "field", PowerShellValue.ReadText(field["Field"]));
                AppendNumber(to, ',', "count", PowerShellValue.ReadNumber(field["Count"]));
                AppendText(to, ',', "set", PowerShellValue.ReadText(field["Set"]));
                to.Append('}');
            }
            to.Append(']');
        }

        private static void AppendRefused(StringBuilder to, string name, IDictionary span) {
            if (span != null) { AppendSpan(to, name, span, RowDetails.ReadTimeText(PowerShellValue.ReadTable(span["First"]))); }
        }

        // span: a row's Attempts, Repeats or EngineErrors, or Own or Others of its RefusedBefore.
        private static void AppendSpan(StringBuilder to, string name, IDictionary span, string first) {
            AppendName(to, ',', name);
            AppendNumber(to, '{', "count", PowerShellValue.ReadNumber(span["Count"]));
            if (span["InWindow"] != null) { AppendNumber(to, ',', "in date window", PowerShellValue.ReadNumber(span["InWindow"])); }
            if (span["Blocked"] != null) { AppendNumber(to, ',', "blocked", PowerShellValue.ReadNumber(span["Blocked"])); }
            if (span["Accounts"] != null) { AppendNumber(to, ',', "accounts", PowerShellValue.ReadNumber(span["Accounts"])); }
            AppendText(to, ',', "first", first);
            AppendText(to, ',', "last", RowDetails.ReadTimeText(PowerShellValue.ReadTable(span["Last"])));
            if (span["LongestTicks"] != null) { AppendNumber(to, ',', "longest session", RowDetails.WholeSeconds((long)span["LongestTicks"])); }
            to.Append('}');
        }

        // spray: PasswordSpray.WriteTo's.
        private static void AppendSpray(StringBuilder to, IDictionary spray) {
            AppendName(to, ',', "Accounts tried");
            AppendNumber(to, '{', "count", PowerShellValue.ReadNumber(spray["Tried"]));
            AppendName(to, ',', "refused");
            AppendTexts(to, PowerShellValue.ReadTexts(spray["RefusedAccounts"]));
            AppendLetIn(to, "let in", spray["GotIn"]);
            AppendLetIn(to, "let in, as before from there", spray["LetInAsBefore"]);
            to.Append('}');
        }

        private static void AppendLetIn(StringBuilder to, string name, object letIn) {
            AppendName(to, ',', name);
            to.Append('[');
            object[] items = PowerShellValue.ReadList(letIn);
            for (int i = 0; i < items.Length; i++) {
                IDictionary table = PowerShellValue.ReadTable(items[i]);
                if (i > 0) { to.Append(','); }
                AppendText(to, '{', "account", PowerShellValue.ReadText(table["Account"]));
                AppendText(to, ',', "time", RowDetails.ReadTimeText(table));
                to.Append('}');
            }
            to.Append(']');
        }

        // Each place in the tool output once, the row's own first.
        private static void AppendRecords(StringBuilder to, Row row) {
            AppendName(to, ',', "Records");
            to.Append('[');
            HashSet<string> seen = new HashSet<string>();
            foreach (RecordPlace place in RecordPlace.FindAll(row)) {
                if (!seen.Add(place.Line.ToString(CultureInfo.InvariantCulture) + " " + place.OutputFile)) { continue; }
                if (seen.Count > 1) { to.Append(','); }
                AppendText(to, '{', "file", place.OutputFile);
                AppendNumber(to, ',', "line", place.Line);
                if (place.IsTakenIn) { AppendName(to, ',', "taken in"); to.Append("true"); }
                if (place.IsCrossReferenced) { AppendName(to, ',', "cross-referenced"); to.Append("true"); }
                to.Append('}');
            }
            to.Append(']');
        }
    }
}
