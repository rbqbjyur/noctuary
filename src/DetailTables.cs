// SPDX-License-Identifier: 0BSD
// Copyright (C) 2026 by outis
//
// The tables a row's Details are made by, read once from PowerShell's, which
// noctuary.ps1 and the knowledge file explain: each here holds the fields that
// are looked at. Every name in them is noctuary's own, so one is compared with
// another as it stands.
namespace Noctuary.Helpers {
    using System;
    using System.Collections;
    using System.Collections.Generic;

    public sealed class DetailTables {
        internal sealed class RankedField { public int Rank; public string RecordKind; public string Field; }
        internal sealed class PhraseField { public int Piece; public int FieldPlace; public string RecordKind; public string Field; }
        internal sealed class RequesterField { public string RecordKind; public string Field; }
        internal sealed class FieldRole { public string Field; public string Party; public string Side; public string Form; }
        internal sealed class NoValue { public string Field; public string Value; }
        internal sealed class KindTest { public string Field; public bool IsOneValue; }
        internal sealed class OpenLabel {
            public string RecordKind; public string Field; public string Label; public string WhereField; public string WhereValue; public string[] NotBeside;
        }
        internal sealed class LabelledEnd { public string Action; public string[] EndKinds; public string Label; }

        internal readonly Dictionary<string, List<RankedField>> RankedFields;       // by action
        internal readonly Dictionary<string, List<PhraseField>> PhraseFields;       // by action
        internal readonly Dictionary<string, List<RequesterField>> RequesterFields; // by action
        internal readonly Dictionary<string, List<string>> BroaderActions;          // by the narrower one
        internal readonly Dictionary<string, List<FieldRole>> FieldRoles;           // by kind of record, as the next three
        internal readonly Dictionary<string, List<NoValue>> NoValues;
        internal readonly Dictionary<string, List<string>> TimeFields;
        internal readonly Dictionary<string, List<KindTest>> KindTests;
        internal readonly Dictionary<string, string> LabelOfAction = new Dictionary<string, string>();
        internal readonly List<OpenLabel> OpenLabels;
        internal readonly List<LabelledEnd> LabelledEnds; // of the kinds of action whose end has a label
        internal readonly Dictionary<string, string> FieldLabels;   // by "<kind of record>\n<field>", the kind "" for any
        internal readonly Dictionary<string, string> ValueMeanings; // by "<kind of record>\n<field>\n<value>"
        internal readonly HashSet<string> MessageReferences;        // of "<kind of record>\n<field>"
        internal readonly HashSet<string> LoneSidFields;            // the same
        internal readonly Dictionary<string, string> MessageTexts;  // by %% and the message's number
        internal readonly AccountDomains AccountDomains;           // null where the run has none
        internal readonly AccountNames NameOfSid;                   // that of no session where the run has made none
        internal readonly Dictionary<int, string> LogonTypeOfLogoff; // by the record's Id
        internal readonly string[] ReturnCodeKinds;
        internal readonly string ReturnCodeField;
        internal readonly string[] BugCheckCodeKinds;
        internal readonly string BugCheckCodeField;
        internal readonly int DescriptorValueLength; // the longest value a Descriptor gives whole
        internal readonly Dictionary<string, string> PathFields; // the keys: the fields of a program's path, "<kind of record>\n<field>"

        // tables: by the names Invoke-TimelineOutput gives them, those it groups
        // (Group-TableRow) by the text named above.
        public DetailTables(IDictionary tables) {
            RankedFields = ReadGroups(tables["DetailFields"], delegate(IDictionary row) {
                return new RankedField { Rank = ReadInt(row, "Rank"), RecordKind = Read(row, "RecordKind"), Field = Read(row, "Field") };
            });
            PhraseFields = ReadGroups(tables["Pieces"], delegate(IDictionary row) {
                return new PhraseField {
                    Piece = ReadInt(row, "Piece"), FieldPlace = ReadInt(row, "FieldPlace"), RecordKind = Read(row, "RecordKind"), Field = Read(row, "Field")
                };
            });
            RequesterFields = ReadGroups(tables["AttributionFields"], delegate(IDictionary row) {
                return new RequesterField { RecordKind = Read(row, "RecordKind"), Field = Read(row, "RequesterField") };
            });
            BroaderActions = ReadBroaderActions(tables["BroaderActions"]);
            FieldRoles = ReadFieldRoles(tables["FieldRoles"]);
            NoValues = ReadNoValues(tables["SpecialValues"]);
            TimeFields = ReadGroups(tables["TimeFields"], delegate(IDictionary row) { return Read(row, "Field"); });
            KindTests = ReadGroups(tables["KindTests"], delegate(IDictionary row) {
                return new KindTest { Field = Read(row, "Field"), IsOneValue = Read(row, "Test") == "equals" && PowerShellValue.ReadList(row["Values"]).Length == 1 };
            });
            foreach (KeyValuePair<string, List<string>> action in ReadGroups(tables["ActionKinds"], delegate(IDictionary row) { return Read(row, "Label"); })) {
                LabelOfAction[action.Key] = action.Value[0];
            }
            OpenLabels = ReadRows(tables["OpenValueLabels"], delegate(IDictionary row) {
                return new OpenLabel {
                    RecordKind = Read(row, "RecordKind"), Field = Read(row, "Field"), Label = Read(row, "Label"), WhereField = Read(row, "WhereField"),
                    WhereValue = Read(row, "WhereValue"), NotBeside = PowerShellValue.ReadTexts(row["NotBeside"])
                };
            });
            LabelledEnds = ReadRows(tables["ActionPeriods"], delegate(IDictionary row) {
                string label = Read(row, "EndLabel");
                return label == "" ? null : new LabelledEnd { Action = Read(row, "Action"), EndKinds = PowerShellValue.ReadTexts(row["EndKinds"]), Label = label };
            });
            FieldLabels = (Dictionary<string, string>)PowerShellValue.Unwrap(tables["FieldLabels"]);
            ValueMeanings = (Dictionary<string, string>)PowerShellValue.Unwrap(tables["ValueMeanings"]);
            MessageReferences = (HashSet<string>)PowerShellValue.Unwrap(tables["MessageReferences"]);
            MessageTexts = (Dictionary<string, string>)PowerShellValue.Unwrap(tables["MessageTexts"]);
            LoneSidFields = (HashSet<string>)PowerShellValue.Unwrap(tables["LoneSidFields"]);
            AccountDomains = (AccountDomains)PowerShellValue.Unwrap(tables["AccountDomains"]);
            NameOfSid = (AccountNames)PowerShellValue.Unwrap(tables["NameOfSid"]) ?? new AccountNames(Empty.Objects);
            LogonTypeOfLogoff = (Dictionary<int, string>)PowerShellValue.Unwrap(tables["LogonTypeOfLogoff"]);
            IDictionary returnCode = PowerShellValue.ReadTable(tables["ReturnCode"]);
            ReturnCodeKinds = PowerShellValue.ReadTexts(returnCode["RecordKinds"]);
            ReturnCodeField = Read(returnCode, "Field");
            IDictionary bugCheckCode = PowerShellValue.ReadTable(tables["BugCheckCode"]);
            BugCheckCodeKinds = PowerShellValue.ReadTexts(bugCheckCode["RecordKinds"]);
            BugCheckCodeField = Read(bugCheckCode, "Field");
            DescriptorValueLength = ReadInt(tables, "DescriptorValueLength");
            PathFields = (Dictionary<string, string>)PowerShellValue.Unwrap(tables["PathFields"]);
        }

        // Three of them for a step that reads no others.
        internal static Dictionary<string, List<string>> ReadBroaderActions(object groups) {
            return ReadGroups(groups, delegate(IDictionary row) { return Read(row, "Broader"); });
        }
        internal static Dictionary<string, List<FieldRole>> ReadFieldRoles(object groups) {
            return ReadGroups(groups, delegate(IDictionary row) {
                return new FieldRole { Field = Read(row, "Field"), Party = Read(row, "Party"), Side = Read(row, "Side"), Form = Read(row, "Form") };
            });
        }
        internal static Dictionary<string, List<NoValue>> ReadNoValues(object groups) {
            return ReadGroups(groups, delegate(IDictionary row) {
                return Read(row, "Means") != "no value" ? null : new NoValue { Field = Read(row, "Field"), Value = Read(row, "Value") };
            });
        }

        private static string Read(IDictionary row, string name) { return PowerShellValue.ReadText(row[name]); }
        private static int ReadInt(IDictionary row, string name) { return (int)PowerShellValue.ReadNumber(row[name]); }

        // Each row as read, without those read makes null of.
        private static List<T> ReadRows<T>(object rows, Func<IDictionary, T> read) where T : class {
            List<T> found = new List<T>();
            foreach (object row in PowerShellValue.ReadList(rows)) {
                T made = read((IDictionary)row);
                if (made != null) { found.Add(made); }
            }
            return found;
        }

        // A table Group-TableRow gives, each row as read, without those read makes
        // null of.
        internal static Dictionary<string, List<T>> ReadGroups<T>(object groups, Func<IDictionary, T> read) where T : class {
            Dictionary<string, List<T>> found = new Dictionary<string, List<T>>();
            foreach (DictionaryEntry group in PowerShellValue.ReadTable(groups)) { found.Add(PowerShellValue.ReadText(group.Key), ReadRows(group.Value, read)); }
            return found;
        }

        // One kind of action and every broader one, the nearest first, for the steps
        // in PowerShell (Get-ActionAndBroader).
        public static List<object> ActionAndBroader(string action, object broaderActions) {
            List<string> actions = new List<string> { action };
            AddBroaderActions(actions, ReadBroaderActions(broaderActions));
            return new List<object>(actions);
        }

        // Adds every broader kind of those actions after them, the nearest first.
        internal void AddBroaderActions(List<string> actions) { AddBroaderActions(actions, BroaderActions); }
        internal static void AddBroaderActions(List<string> actions, Dictionary<string, List<string>> broaderActions) {
            for (int i = 0; i < actions.Count; i++) {
                List<string> broader;
                if (!broaderActions.TryGetValue(actions[i], out broader)) { continue; }
                foreach (string action in broader) { if (!actions.Contains(action)) { actions.Add(action); } }
            }
        }
    }
}
