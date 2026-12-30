// SPDX-License-Identifier: 0BSD
// Copyright (C) 2026 by outis
//
// The indicators that are a program's name ($ProgramNames), looked for in the
// fields that can hold one ($ProgramFields).
namespace Noctuary.Helpers {
    using System;
    using System.Collections;
    using System.Collections.Generic;
    using System.Text.RegularExpressions;

    // A program's name in a field that does not show a match.
    public sealed class UndecidedName {
        public string Field;
        public string Indicator; // its key
        public string Holds;     // of $ProgramFields, "text" for a name in a text
    }

    public sealed class NamedPrograms {
        public string[] Matched;          // the keys of the indicators a field shows to be met
        public UndecidedName[] Undecided; // those in a text last, since another field says more
    }

    public sealed class ProgramNames {
        // A row of $ProgramFields.
        private sealed class SearchedField {
            public string Field;
            public string Holds;
            public bool ShowsMatch;
            public ReadyTest[][] Where; // empty for a field that always counts
        }

        private sealed class FoundName { public string Name; public string Holds; public bool ShowsMatch; }

        private readonly Dictionary<string, List<string>> indicatorsOf = new Dictionary<string, List<string>>(StringComparer.OrdinalIgnoreCase); // by a program's name
        private readonly Regex anyName; // one of the names standing by itself in a text, never as part of a longer name; null with no name
        private readonly IDictionary programFields;
        private readonly Dictionary<string, SearchedField[]> fieldsOf = new Dictionary<string, SearchedField[]>(); // by kind of record, once asked for
        private readonly ClauseEvaluator evaluator;
        private readonly Regex hostAfterProgram;
        private readonly Regex notInFileName;

        // programNames: $ProgramNames, of which the indicators of leftOut are not
        // looked for. programFields: $ProgramFields by RecordKind (Group-TableRow).
        // patternTimeLimit: in milliseconds. hostAfterProgram, notInFileName:
        // $HostAfterProgram and $NotInFileName.
        public ProgramNames(IList programNames, HashSet<string> leftOut, IDictionary programFields, ClauseEvaluator evaluator,
                int patternTimeLimit, string hostAfterProgram, string notInFileName) {
            List<string> patterns = new List<string>();
            foreach (object item in PowerShellValue.ReadList(programNames)) {
                IDictionary row = (IDictionary)item;
                string indicator = PowerShellValue.ReadText(row["Indicator"]);
                if (leftOut.Contains(indicator)) { continue; }
                foreach (string name in PowerShellValue.ReadTexts(row["Programs"])) {
                    List<string> indicators;
                    if (!indicatorsOf.TryGetValue(name, out indicators)) {
                        indicators = new List<string>();
                        indicatorsOf.Add(name, indicators);
                        patterns.Add(Regex.Escape(name));
                    }
                    indicators.Add(indicator);
                }
            }
            if (patterns.Count > 0) {
                // A full stop after the name ends a sentence, or begins an extension.
                anyName = new Regex("(?<![A-Za-z0-9_.-])(?:" + string.Join("|", patterns) + @")(?![A-Za-z0-9_-]|\.[A-Za-z0-9])",
                    RegexOptions.IgnoreCase | RegexOptions.CultureInvariant, TimeSpan.FromMilliseconds(patternTimeLimit));
            }
            this.programFields = programFields;
            this.evaluator = evaluator;
            this.hostAfterProgram = new Regex(hostAfterProgram);
            this.notInFileName = new Regex(notInFileName);
        }

        public bool Reads(string recordKind) { return programFields.Contains(recordKind); }

        // The indicators a record names, read as one of its kinds. A field left
        // out names nothing. One that names a program and cannot show that it ran,
        // or whose Where cannot be told, leaves the indicator undecided.
        public NamedPrograms Find(string recordKind, Dictionary<string, object> fields) {
            List<string> matched = new List<string>();
            List<UndecidedName> byField = new List<UndecidedName>();
            List<UndecidedName> inText = new List<UndecidedName>();
            foreach (SearchedField searched in FieldsOf(recordKind)) {
                object held;
                if (!fields.TryGetValue(searched.Field, out held)) { continue; }
                List<FoundName> found = new List<FoundName>();
                foreach (string value in PowerShellValue.ReadTexts(held)) { AddNames(found, searched, value); }
                if (found.Count == 0) { continue; }
                int result = searched.Where.Length == 0 ? 1 : new RecordAnswers(evaluator, fields).ResultOf(searched.Where, false);
                if (result == 0) { continue; }
                foreach (FoundName one in found) {
                    foreach (string indicator in indicatorsOf[one.Name]) {
                        if (result == 1 && one.ShowsMatch) { matched.Add(indicator); continue; }
                        (one.Holds == "text" ? inText : byField).Add(new UndecidedName { Field = searched.Field, Indicator = indicator, Holds = one.Holds });
                    }
                }
            }
            byField.AddRange(inText);
            return new NamedPrograms { Matched = matched.ToArray(), Undecided = byField.ToArray() };
        }

        private SearchedField[] FieldsOf(string recordKind) {
            SearchedField[] fields;
            if (fieldsOf.TryGetValue(recordKind, out fields)) { return fields; }
            object[] rows = PowerShellValue.ReadList(programFields[recordKind]);
            fields = new SearchedField[rows.Length];
            for (int i = 0; i < rows.Length; i++) {
                IDictionary row = (IDictionary)rows[i];
                fields[i] = new SearchedField {
                    Field = PowerShellValue.ReadText(row["Field"]), Holds = PowerShellValue.ReadText(row["Holds"]), ShowsMatch = PowerShellValue.ReadText(row["Shows"]) == "match",
                    Where = IndicatorWays.MakeReady(evaluator, row["Where"], recordKind)
                };
            }
            fieldsOf.Add(recordKind, fields);
            return fields;
        }

        // The names one value of a field holds. Of a path and host, the computer's
        // name in brackets is taken off first; a program's name that is then not
        // the file's, but has other text beside it, is one in a text, and shows no
        // match.
        private void AddNames(List<FoundName> found, SearchedField searched, string value) {
            bool isPathAndHost = searched.Holds == "path and host";
            string text = isPathAndHost ? hostAfterProgram.Replace(value, "") : value;
            if (searched.Holds != "text") {
                string name = searched.Holds == "name" ? text : text.Substring(text.LastIndexOf('\\') + 1);
                if (indicatorsOf.ContainsKey(name)) {
                    found.Add(new FoundName { Name = name, Holds = searched.Holds, ShowsMatch = searched.ShowsMatch });
                    return;
                }
                if (!isPathAndHost) { return; }
            }
            if (anyName == null) { return; }
            foreach (Match match in anyName.Matches(text)) {
                if (isPathAndHost) {
                    // A folder's name, or the end of a longer file name.
                    int end = match.Index + match.Length;
                    if (end < text.Length ? text[end] == '\\' : !notInFileName.IsMatch(text.Substring(0, match.Index))) { continue; }
                }
                found.Add(new FoundName { Name = match.Value, Holds = "text", ShowsMatch = !isPathAndHost && searched.ShowsMatch });
            }
        }
    }
}
