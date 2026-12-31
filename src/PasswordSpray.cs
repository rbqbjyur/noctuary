// SPDX-License-Identifier: 0BSD
// Copyright (C) 2026 by outis
//
// One password spray: refused attempts for many accounts from one place, few for
// each (SprayFinder), and the accounts let in from there meanwhile.
namespace Noctuary.Helpers {
    using System;
    using System.Collections;
    using System.Collections.Generic;

    internal sealed class PasswordSpray {
        // An account let in, by the first such logon.
        public sealed class LetIn { public string Account; public KeptRecord Record; }

        public readonly List<RefusedAttempt> Attempts = new List<RefusedAttempt>(); // in the clock's order
        public readonly List<string> RefusedAccounts = new List<string>(); // each once, as its first attempt's record writes it, in that order
        public readonly List<LetIn> GotIn = new List<LetIn>(); // those never let in from there before the spray began
        // Of RefusedAccounts those let in meanwhile and from there before it too: the
        // records do not tell its user from the spray.
        public readonly List<LetIn> LetInAsBefore = new List<LetIn>();

        private readonly string[] sharedFields;

        // sharedFields: SprayFinder's.
        public PasswordSpray(string[] sharedFields) { this.sharedFields = sharedFields; }

        // Those refused and those that got in, each once.
        public int CountTried() {
            HashSet<string> tried = new HashSet<string>(StringComparer.OrdinalIgnoreCase);
            tried.UnionWith(RefusedAccounts);
            foreach (LetIn one in GotIn) { tried.Add(one.Account); }
            return tried.Count;
        }

        // Puts on the row of its attempts, in Attempts, Spray: @{ Tried;
        // SharedFields; RefusedAccounts; GotIn; LetInAsBefore }, the last two of
        // @{ Account; Time; KnownUtc }.
        public void WriteTo(Row row) {
            Hashtable spray = new Hashtable(StringComparer.OrdinalIgnoreCase);
            spray["Tried"] = CountTried();
            spray["SharedFields"] = sharedFields;
            spray["RefusedAccounts"] = RefusedAccounts.ToArray();
            spray["GotIn"] = TablesOf(GotIn, row);
            spray["LetInAsBefore"] = TablesOf(LetInAsBefore, row);
            row.Attempts["Spray"] = spray;
        }

        private static object[] TablesOf(List<LetIn> letIn, Row row) {
            object[] tables = new object[letIn.Count];
            for (int i = 0; i < tables.Length; i++) {
                KeptRecord record = letIn[i].Record;
                Hashtable table = new Hashtable(StringComparer.OrdinalIgnoreCase);
                table["Account"] = letIn[i].Account;
                table["Time"] = record.Time;
                table["KnownUtc"] = row.TimeKnownUtc; // both are times of the Security log
                tables[i] = table;
                if (record.Placement == "Outside") { RowCaveats.Add(row, "record: outside the date window, used for the accounts let in"); }
            }
            return tables;
        }
    }
}
