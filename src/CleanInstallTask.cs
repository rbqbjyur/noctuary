// SPDX-License-Identifier: 0BSD
// Copyright (C) 2026 by outis
//
// A noise rule's 'a task of a clean install': the task the record names has, on
// clean installs of Windows, the action the record holds in Field, and the input
// does not show that somebody made it what it was at the run, or asked for the run
// to be stopped.
namespace Noctuary.Helpers {
    using System;
    using System.Collections;
    using System.Collections.Generic;

    public sealed class CleanInstallTask : NoiseNeed {
        private readonly Dictionary<string, HashSet<string>> pairs = new Dictionary<string, HashSet<string>>(); // by installation
        private readonly string stopAskedFor; // the kind of record that says so
        private readonly string taskChangeVia;
        private readonly ClauseEvaluator evaluator;

        // tasks: by installation, the rows of $CleanInstallTasks that count there.
        // taskChangeVia: $TaskChangeVia.
        internal CleanInstallTask(IDictionary row, IDictionary tasks, string taskChangeVia, ClauseEvaluator evaluator) : base(row) {
            stopAskedFor = PowerShellValue.ReadText(row["RecordKind"]);
            this.taskChangeVia = taskChangeVia;
            this.evaluator = evaluator;
            foreach (string installation in tasks.Keys) {
                HashSet<string> ofOne = new HashSet<string>(StringComparer.OrdinalIgnoreCase);
                foreach (object item in PowerShellValue.ReadList(tasks[installation])) {
                    IDictionary task = PowerShellValue.ReadTable(item);
                    foreach (string path in PowerShellValue.ReadTexts(task["TaskNames"])) { ofOne.Add(PairOf(path, PowerShellValue.ReadText(task["ActionName"]))); }
                }
                pairs.Add(installation, ofOne);
            }
        }

        private static string PairOf(string path, string action) { return path + "\n" + action; }

        protected override bool IsMet(KeptRecord record, string value, Row row) {
            object path;
            return record.Fields.TryGetValue("TaskName", out path) && pairs[record.Installation].Contains(PairOf(PowerShellValue.Unwrap(path) as string, value)) &&
                !row.TaskChangeNotTold && !Array.Exists(row.CrossReferences, IsSomebodysChange) && !Array.Exists(row.Records, IsStopAskedFor);
        }

        // Whoever it names: the record gives a name and no SID, and Windows' own
        // accounts are told by SID alone.
        private bool IsStopAskedFor(object given) { return Array.IndexOf(RowTimes.ReadRecord(given).Kinds, stopAskedFor) >= 0; }

        // Of the row's cross-references: the task's creation, whoever made it, or a
        // change whose record names an account that is not Windows' own, or most likely
        // names who made it (Find-LikelyChange). An update that names nobody is Windows' as a matter of course (ADR 0011).
        private bool IsSomebodysChange(object given) {
            IDictionary reference = PowerShellValue.ReadTable(given);
            if (PowerShellValue.ReadText(reference["Via"]) != taskChangeVia) { return false; }
            if (!PowerShellValue.ReadFlag(reference["UpdateAlone"])) { return true; }
            if (PowerShellValue.Unwrap(reference["NamedBy"]) != null) { return true; }
            if (PowerShellValue.ReadTexts(reference["Brings"]).Length == 0) { return false; }
            object sid;
            RowTimes.ReadRecord(reference["Record"]).Fields.TryGetValue("SubjectUserSid", out sid);
            return !evaluator.IsOwnSid(PowerShellValue.Unwrap(sid) as string ?? "");
        }
    }
}
