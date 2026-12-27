// SPDX-License-Identifier: 0BSD
// Copyright (C) 2026 by outis
//
// The ways each indicator can be met ($IndicatorTests), asked of one record
// again where more than ClauseStore's answer is needed: why an indicator is
// undecided, and whether a match rests on a pattern read across lines.
namespace HELPER_NAMESPACE {
    using System;
    using System.Collections;
    using System.Collections.Generic;

    // Why an indicator is undecided on a record, for one field.
    public sealed class UndecidedReason {
        public const string LeftOut = "left out";
        public const string WrittenEmpty = "written empty";
        public const string PatternNotEnded = "pattern not tested to its end";
        public const string ValueNotReadable = "value of the test not readable";
        public const string FolderNotKnown = "Windows folder not known";

        public string Field;
        public string Why; // one of the above
    }

    public sealed class IndicatorWays {
        private readonly ClauseEvaluator evaluator;
        private readonly Dictionary<string, List<IDictionary>> waysOf = new Dictionary<string, List<IDictionary>>(); // by the indicator's key
        private readonly bool isWindowsFolderKnown;
        private readonly Dictionary<string, ReadyWay[]> readyWays = new Dictionary<string, ReadyWay[]>(); // by kind of record and key, once asked for
        private readonly Dictionary<string, bool> maybeNeverTold = new Dictionary<string, bool>();        // the same

        // ways: Get-IndicatorWay's.
        public IndicatorWays(ClauseEvaluator evaluator, IEnumerable ways, bool isWindowsFolderKnown) {
            this.evaluator = evaluator;
            this.isWindowsFolderKnown = isWindowsFolderKnown;
            foreach (object item in ways) {
                IDictionary way = PowerShellValue.ReadTable(item);
                string indicator = PowerShellValue.ReadText(way["Owner"]);
                List<IDictionary> ofIndicator;
                if (!waysOf.TryGetValue(indicator, out ofIndicator)) { waysOf.Add(indicator, ofIndicator = new List<IDictionary>()); }
                ofIndicator.Add(way);
            }
        }

        // A table's Clauses made ready for a kind of record.
        internal static ReadyTest[][] MakeReady(ClauseEvaluator evaluator, object clauses, string recordKind) {
            return Array.ConvertAll(PowerShellValue.ReadList(clauses), delegate(object clause) {
                return Array.ConvertAll(PowerShellValue.ReadList(clause), delegate(object test) { return evaluator.MakeReady((IDictionary)test, recordKind); });
            });
        }

        // The indicator's ways of being met by that kind of record.
        private ReadyWay[] WaysFor(string recordKind, string indicator) {
            string key = recordKind + "\n" + indicator;
            ReadyWay[] ready;
            if (readyWays.TryGetValue(key, out ready)) { return ready; }
            List<ReadyWay> ofKind = new List<ReadyWay>();
            foreach (IDictionary way in waysOf[indicator]) {
                if (Array.IndexOf(PowerShellValue.ReadTexts(way["Kinds"]), recordKind) < 0) { continue; }
                ofKind.Add(new ReadyWay {
                    LeftOutFails = ClauseEvaluator.ReadLeftOut(PowerShellValue.ReadText(way["LeftOut"])), Clauses = MakeReady(evaluator, way["Clauses"], recordKind)
                });
            }
            ready = ofKind.ToArray();
            readyWays.Add(key, ready);
            return ready;
        }

        // Whether one of an indicator's tests of a kind of record may not be told
        // whatever the record holds: a value of the table that cannot be read, or
        // one that needs the Windows folder, which is not known.
        internal bool MayNeverBeTold(string recordKind, string indicator) {
            string key = recordKind + "\n" + indicator;
            bool may;
            if (maybeNeverTold.TryGetValue(key, out may)) { return may; }
            foreach (ReadyWay way in WaysFor(recordKind, indicator)) {
                foreach (ReadyTest[] clause in way.Clauses) { may = may || Array.Exists(clause, MayNeverBeTold); }
            }
            maybeNeverTold.Add(key, may);
            return may;
        }

        private bool MayNeverBeTold(ReadyTest test) {
            return test.HasUnreadableValue ||
                (!isWindowsFolderKnown && Array.Exists(test.Values, delegate(string value) { return value.Contains(ClauseEvaluator.SystemRootMark); }));
        }

        // Why an indicator is undecided on a record for another reason than a field
        // left out: one for each test that the record's value could not be put to.
        internal List<UndecidedReason> ReasonsBesideLeftOut(string recordKind, string indicator, IDictionary fields) {
            List<UndecidedReason> reasons = new List<UndecidedReason>();
            ReadyWay[] ways = WaysFor(recordKind, indicator);
            RecordAnswers record = new RecordAnswers(evaluator, fields);
            foreach (ReadyWay way in ways) {
                if (record.ResultOf(way.Clauses, way.LeftOutFails) != -1) { continue; }
                foreach (ReadyTest[] clause in way.Clauses) {
                    if (record.ResultOf(clause, way.LeftOutFails) != -1) { continue; }
                    foreach (ReadyTest test in clause) {
                        if (record.ResultOf(test, way.LeftOutFails) != -1) { continue; }
                        Answer answer = record.AnswerOf(test);
                        if (answer == Answer.LeftOut) { continue; }
                        reasons.Add(new UndecidedReason {
                            Field = test.Field,
                            Why = answer == Answer.TimedOut ? UndecidedReason.PatternNotEnded
                                : test.HasUnreadableValue ? UndecidedReason.ValueNotReadable : UndecidedReason.FolderNotKnown
                        });
                    }
                }
            }
            return reasons;
        }

        // A record's fields with each comma and space in a text read as the line
        // break it may have been, or null where no text has one. EvtxECmd writes a
        // run of line breaks and tabs in a value that is one text so (the knowledge
        // base at 2473a56c, runs of 2026.12.0). Data is left as it is: its texts
        // keep their line breaks, and are joined by a comma and a space.
        internal static Dictionary<string, object> ReadOnLines(Dictionary<string, object> fields) {
            Dictionary<string, object> onLines = new Dictionary<string, object>(StringComparer.Ordinal);
            bool isOther = false;
            foreach (KeyValuePair<string, object> field in fields) {
                onLines[field.Key] = field.Value;
                if (field.Key == "Data") { continue; }
                string[] texts = PowerShellValue.ReadTexts(field.Value);
                if (!Array.Exists(texts, delegate(string text) { return text.Contains(", "); })) { continue; }
                isOther = true;
                onLines[field.Key] = Array.ConvertAll(texts, delegate(string text) { return text.Replace(", ", "\n"); });
            }
            return isOther ? onLines : null;
        }

        // Whether an indicator that matches a record does so with no pattern
        // reading across a line break: whether one of its ways still holds where
        // its patterns are put to onLines (ReadOnLines) and its other tests to
        // fields. An exclusion (not-matches) is not looked at: it is put to fields
        // too.
        internal bool IsMetWithinLines(string recordKind, string indicator, IDictionary fields, IDictionary onLines) {
            ReadyWay[] ways = WaysFor(recordKind, indicator);
            RecordAnswers asWritten = new RecordAnswers(evaluator, fields);
            RecordAnswers withLines = new RecordAnswers(evaluator, onLines);
            foreach (ReadyWay way in ways) {
                if (Array.TrueForAll(way.Clauses, delegate(ReadyTest[] clause) {
                    return Array.Exists(clause, delegate(ReadyTest test) {
                        RecordAnswers record = test.Word == "matches" && !test.Not ? withLines : asWritten;
                        return record.ResultOf(test, way.LeftOutFails) == 1;
                    });
                })) { return true; }
            }
            return false;
        }
    }
}
