// SPDX-License-Identifier: 0BSD
// Copyright (C) 2026 by outis
//
// What a row says of the indicators that could not be tested on it, or that it
// may match by no more than how its record was written out.
namespace Noctuary.Helpers {
    using System;
    using System.Collections;
    using System.Collections.Generic;
    using System.Collections.Specialized;

    public sealed class IndicatorCaveats {
        // Indicators untested for one field's words and reason, whatever kinds of
        // record hold it.
        private sealed class UntestedFor {
            public UndecidedField First;
            public readonly HashSet<string> Indicators = new HashSet<string>();
        }

        private readonly IDictionary fieldWords;

        // fieldWords: $FieldWords by Field (Group-TableRow).
        public IndicatorCaveats(IDictionary fieldWords) { this.fieldWords = fieldWords; }

        // A field in the words of a caveat, else its name.
        private string WordsOf(string field) {
            object[] rows = PowerShellValue.ReadList(fieldWords[field]);
            return rows.Length == 0 ? field : PowerShellValue.ReadText(((IDictionary)rows[0])["Words"]);
        }

        // The caveat of a row on which that many indicators were not tested for one
        // field. why: of UndecidedReason, bar FolderNotKnown, which no row says.
        // lackingKind: the kind of the record that lacks a field another record of
        // the row holds, which is then named; "" where none holds it.
        public string OfUntested(string field, int count, string why, string lackingKind) {
            if (lackingKind.Length > 0) { return "no " + WordsOf(field) + " in " + lackingKind + ": indicators not tested (" + count + ")"; }
            string said = " not recorded: indicators not tested (";
            if (why == UndecidedReason.HostNotKnown) { said = ": the host's name or addresses are not known, indicators not tested ("; }
            if (why == UndecidedReason.ValueNotReadable) { said = ": a value it is tested for cannot be read, indicators not tested ("; }
            return WordsOf(field) + said + count + ")";
        }

        // The caveats of a row with that result: one for each field's words, with
        // how many different indicators it leaves untested, bar those for a folder
        // of the host that is not known, which is said once, in the Warnings (the
        // ordinary start of a program of Windows is such a row); then one for each field
        // with a program's name that is no match, or a pattern not tested to its
        // end, with the titles; and one, whatever their number, for the matches
        // that may rest on a pattern read across lines, with theirs. titleOf: an
        // indicator's key to its title.
        internal string[] Of(IndicatorResult result, Converter<string, string> titleOf) {
            List<string> caveats = new List<string>();
            OrderedDictionary untested = new OrderedDictionary(StringComparer.Ordinal); // of UntestedFor
            foreach (UndecidedField entry in result.Undecided) {
                if (entry.Why == UndecidedReason.FolderNotKnown) { continue; }
                // Told apart by the caveat's own words, its number aside.
                string said = OfUntested(entry.Field, 0, entry.Why, LackingKind(entry));
                if (!untested.Contains(said)) { untested.Add(said, new UntestedFor { First = entry }); }
                ((UntestedFor)untested[said]).Indicators.UnionWith(entry.Indicators);
            }
            foreach (UntestedFor one in untested.Values) {
                caveats.Add(OfUntested(one.First.Field, one.Indicators.Count, one.First.Why, LackingKind(one.First)));
            }

            OrderedDictionary titles = new OrderedDictionary(StringComparer.Ordinal); // what is said to a SortedSet of the titles
            foreach (UndecidedName name in result.MayName) {
                AddTitle(titles, WordsOf(name.Field) + (name.Holds == "text" ? ": a program's name stands in its text, indicators not tested"
                    : ": may name the program that acted, indicators not tested"), titleOf(name.Indicator));
            }
            foreach (UndecidedPattern pattern in result.TimedOut) {
                AddTitle(titles, WordsOf(pattern.Field) + ": a pattern was not tested to its end", titleOf(pattern.Indicator));
            }
            foreach (string indicator in result.AcrossLines) {
                AddTitle(titles, "a pattern may have read across lines: EvtxECmd writes a line break as \", \"", titleOf(indicator));
            }
            foreach (DictionaryEntry one in titles) { caveats.Add((string)one.Key + " (" + string.Join(", ", (SortedSet<string>)one.Value) + ")"); }
            return caveats.ToArray();
        }

        private static string LackingKind(UndecidedField entry) { return entry.HeldByAnother ? entry.RecordKind : ""; }

        private static void AddTitle(OrderedDictionary titles, string said, string title) {
            if (!titles.Contains(said)) { titles.Add(said, new SortedSet<string>(StringComparer.Ordinal)); }
            ((SortedSet<string>)titles[said]).Add(title);
        }
    }
}
