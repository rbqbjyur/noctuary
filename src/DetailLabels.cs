// SPDX-License-Identifier: 0BSD
// Copyright (C) 2026 by outis
//
// The last of making a row's Details (RowDetails): what a code means beside
// it, each value's label in noctuary's words, and a value that two fields of one
// label give once.
namespace Noctuary.Helpers {
    using System;
    using System.Collections.Generic;
    using System.Globalization;
    using System.Text.RegularExpressions;

    internal sealed class DetailLabels {
        private const string HeaderSidField = "Header/UserId";
        private static readonly Regex breaksAndTabs = new Regex(@"[\r\n\t]+");
        private static readonly char[] breaks = { '\r', '\n' };
        private readonly DetailTables tables;

        public DetailLabels(DetailTables tables) { this.tables = tables; }

        // details: RowDetails' entries, changed in place. actions, rowTicks: the
        // row's, and its OrderTicks. saysAction: whether its Descriptor says the
        // first action's label, as all but a password spray's do.
        public List<Detail> Apply(List<Detail> details, string[] actions, bool saysAction, KeptRecord[] records, long rowTicks) {
            string said;
            if (!saysAction || !tables.LabelOfAction.TryGetValue(actions[0], out said)) { said = ""; }
            string logonsType = null; // of a 4634, its logon's type where that is another
            foreach (KeptRecord record in records) { if (tables.LogonTypeOfLogoff.TryGetValue(record.Id, out logonsType)) { break; } }
            foreach (Detail detail in details) {
                // A payload time's field is the field's own name from here on, not its time label.
                if (detail.Field.StartsWith(RowDetails.PayloadLabel, StringComparison.Ordinal)) { detail.Field = detail.Field.Substring(RowDetails.PayloadLabel.Length); }
                AddMeaning(detail, said, logonsType, rowTicks);
            }
            foreach (Detail detail in details) { NameHeaderSid(detail, details, rowTicks); }
            Dictionary<string, string> openLabelOf = FindOpenLabels(records);
            string endLabel;
            KeptRecord end = FindEnd(actions, records, out endLabel);
            foreach (Detail detail in details) {
                string label;
                if (!PowerShellValue.IsSame(detail.Field, "EvtxECmd TimeCreated")) { label = FindLabel(detail, records, openLabelOf); }
                else { label = end != null && IsOwnTime(end, detail.Value) ? endLabel : "Record written"; }
                if (string.IsNullOrEmpty(label)) { continue; }
                detail.Label = detail.Via == "" ? label : label + " (via " + detail.Via + ")";
            }
            return DropRepeated(details);
        }

        // A code whose meaning is held has it before it, "<meaning> (<code>)"; the
        // code of a logon type stands alone where said, the action's own label, says both.
        // A return code that is not 0 is followed by the same in hexadecimal, a bug
        // check code that is not 0 has that before it, a reference to a message has
        // that message's text before it, or is followed by the words that the record
        // does not hold it. An account given by its SID alone has its name at the
        // row's time before it.
        private void AddMeaning(Detail detail, string said, string logonsType, long rowTicks) {
            string key = detail.RecordKind + "\n" + detail.Field;
            bool isLogonType = PowerShellValue.IsSame(detail.Field, "LogonType");
            string typeInLogon = "";
            string words;
            if (!string.IsNullOrEmpty(logonsType) && isLogonType && detail.Via == "" && detail.RecordKind == "Security 4634") {
                typeInLogon = "; " + logonsType + " in its logon";
                if (tables.ValueMeanings.TryGetValue("Security 4624\nLogonType\n" + logonsType, out words)) {
                    typeInLogon = "; " + words + " (" + logonsType + ") in its logon";
                }
            }
            if (tables.ValueMeanings.TryGetValue(key + "\n" + detail.Value, out words)) {
                if (isLogonType && said.Contains("(logon type " + detail.Value + ")")) { return; }
                detail.Value = words + " (" + detail.Value + ")";
            } else if (Array.IndexOf(tables.ReturnCodeKinds, detail.RecordKind) >= 0 && PowerShellValue.IsSame(detail.Field, tables.ReturnCodeField)) {
                string hexadecimal = ToHexadecimal(detail.Value);
                if (hexadecimal != "" && hexadecimal != "0x0") { detail.Value += " (" + hexadecimal + ")"; }
            } else if (Array.IndexOf(tables.BugCheckCodeKinds, detail.RecordKind) >= 0 && PowerShellValue.IsSame(detail.Field, tables.BugCheckCodeField)) {
                string hexadecimal = ToHexadecimal(detail.Value);
                if (hexadecimal != "" && hexadecimal != "0x0") { detail.Value = hexadecimal + " (" + detail.Value + ")"; }
            } else if (IsMessageNumber(detail.Value) && tables.MessageReferences.Contains(key)) {
                detail.Value = tables.MessageTexts.TryGetValue(detail.Value, out words) ? words + " (" + detail.Value + ")" : detail.Value + " (message not in the record)";
            } else if (tables.LoneSidFields.Contains(key) && (words = tables.NameOfSid.Find(detail.Value, rowTicks)) != null) {
                detail.Sid = detail.Value;
                detail.Value = words + " (" + detail.Value + ")";
            }
            detail.Value += typeInLogon;
        }

        // The SID in a record's header has its account's name at the row's time before
        // it, where the Details do not name that account yet.
        private void NameHeaderSid(Detail detail, List<Detail> details, long rowTicks) {
            if (detail.Field != HeaderSidField) { return; }
            string name = tables.NameOfSid.Find(detail.Value, rowTicks);
            if (name == null || HasAccount(details, detail.Value, name)) { return; }
            detail.Sid = detail.Value;
            detail.Value = name + " (" + detail.Value + ")";
        }

        // Whether the Details name the account of that SID: by that name, before the
        // SID elsewhere, or as the record that gives the SID names it, which for
        // SYSTEM's can be the computer's account.
        private bool HasAccount(List<Detail> details, string sid, string name) {
            foreach (Detail detail in details) {
                if (detail.Sid == sid) { return true; }
                DetailTables.FieldRole role = FindAccountRole(detail);
                if (role == null) { continue; }
                if (IsName(role) && PowerShellValue.IsSameInAnyCase(detail.Value, name)) { return true; }
                if (role.Form != "SID" || detail.Value != sid) { continue; }
                foreach (Detail other in details) {
                    if (other.RecordKind != detail.RecordKind || other.Via != detail.Via) { continue; }
                    DetailTables.FieldRole beside = FindAccountRole(other);
                    if (beside != null && beside.Side == role.Side && IsName(beside)) { return true; }
                }
            }
            return false;
        }

        private static bool IsName(DetailTables.FieldRole role) { return role.Form == "name" || role.Form == "qualified name"; }

        // What a value's field says of an account, null for a field that names none.
        private DetailTables.FieldRole FindAccountRole(Detail detail) {
            List<DetailTables.FieldRole> roles;
            if (!tables.FieldRoles.TryGetValue(detail.RecordKind, out roles)) { return null; }
            return roles.Find(delegate(DetailTables.FieldRole role) { return role.Party == "account" && role.Field == detail.Field; });
        }

        // ConvertTo-HexadecimalCode.
        internal static string ToHexadecimal(string value) {
            uint number;
            if (value.Length > 10 || !HasDigitsFrom(value, 0) || !uint.TryParse(value, NumberStyles.None, CultureInfo.InvariantCulture, out number)) { return ""; }
            return "0x" + number.ToString("X", CultureInfo.InvariantCulture);
        }

        // Whether a text is %% and a number.
        private static bool IsMessageNumber(string value) { return value.StartsWith("%%", StringComparison.Ordinal) && HasDigitsFrom(value, 2); }

        // Whether a text is digits, one or more, from that place on.
        private static bool HasDigitsFrom(string value, int start) {
            for (int i = start; i < value.Length; i++) { if (value[i] < '0' || value[i] > '9') { return false; } }
            return value.Length > start;
        }

        // The labels that say what a record leaves open, by "<kind of record>\n<field>";
        // null for none. No event has one.
        private Dictionary<string, string> FindOpenLabels(KeptRecord[] records) {
            Dictionary<string, string> labelOf = null;
            foreach (KeptRecord record in records) {
                if (record.EventId >= 0) { continue; }
                foreach (DetailTables.OpenLabel open in tables.OpenLabels) {
                    if (Array.IndexOf(record.Kinds, open.RecordKind) < 0) { continue; }
                    object held;
                    record.Fields.TryGetValue(open.WhereField, out held);
                    if (PowerShellValue.ReadText(held) != open.WhereValue || HoldsKindOf(records, open.NotBeside)) { continue; }
                    if (labelOf == null) { labelOf = new Dictionary<string, string>(); }
                    labelOf[open.RecordKind + "\n" + open.Field] = open.Label;
                }
            }
            return labelOf;
        }

        // The record that shows when one of those actions ended, the latest written of
        // its end's kinds (as Get-RowPeriod has it), and that time's label; null for
        // none, or where that action's end has no label of its own.
        private KeptRecord FindEnd(string[] actions, KeptRecord[] records, out string label) {
            KeptRecord end = null;
            label = null;
            foreach (DetailTables.LabelledEnd labelled in tables.LabelledEnds) {
                if (Array.IndexOf(actions, labelled.Action) < 0) { continue; }
                foreach (KeptRecord record in records) {
                    if (record.Time == null || (end != null && record.Time <= end.Time) || !HoldsKindOf(new[] { record }, labelled.EndKinds)) { continue; }
                    end = record;
                    label = labelled.Label;
                }
            }
            return end;
        }

        private static bool HoldsKindOf(KeptRecord[] records, string[] kinds) {
            foreach (KeptRecord record in records) {
                foreach (string kind in record.Kinds) { if (Array.IndexOf(kinds, kind) >= 0) { return true; } }
            }
            return false;
        }

        // The label of a value's field, null or "" for none; not of when a record was written.
        private string FindLabel(Detail detail, KeptRecord[] records, Dictionary<string, string> openLabelOf) {
            string label = null;
            if (detail.RecordKind != "") {
                string key = detail.RecordKind + "\n" + detail.Field;
                if (openLabelOf == null || !openLabelOf.TryGetValue(key, out label)) { tables.FieldLabels.TryGetValue(key, out label); }
            } else {
                // One of the row's other times does not say of which record.
                foreach (KeptRecord record in records) {
                    // The own time of a record that is no event: of two kinds one
                    // tool's column can give, the one with this time.
                    if (PowerShellValue.IsSame(record.TimeLabel, detail.Field) && IsOwnTime(record, detail.Value) &&
                            tables.FieldLabels.TryGetValue(record.Kinds[0] + "\n" + record.TimeField, out label)) { break; }
                    if (record.Fields.ContainsKey(detail.Field) && tables.FieldLabels.TryGetValue(record.Kinds[0] + "\n" + detail.Field, out label)) { break; }
                }
            }
            if (string.IsNullOrEmpty(label)) { tables.FieldLabels.TryGetValue("\n" + detail.Field, out label); } // of any kind
            return label;
        }

        // Whether a time in the timeline's form, or as its tool wrote it, is the record's own.
        private static bool IsOwnTime(KeptRecord record, string text) {
            if (record.Time == null) { return record.TimeText == text; }
            return OutputText.OfTime(record.Time.Value, false) == text.TrimEnd('Z');
        }

        // Each value of a label once, where it stood first. A SID that one record
        // gives alone and another with its account's name stands with the name; one
        // time, known as UTC by one record and of unknown zone in another, as UTC.
        private static List<Detail> DropRepeated(List<Detail> details) {
            List<Detail> kept = new List<Detail>(details.Count);
            HashSet<string> shown = new HashSet<string>();
            foreach (Detail detail in details) {
                string recorded = detail.Sid ?? detail.Value;
                if (!shown.Add(detail.Label + "\n" + recorded)) {
                    if (detail.Sid != null) { ReplaceValue(kept, detail.Label, recorded, detail.Value); }
                    continue;
                }
                if (OutputText.IsTime(detail.Value)) {
                    if (!detail.Value.EndsWith("Z", StringComparison.Ordinal)) {
                        if (shown.Contains(detail.Label + "\n" + detail.Value + "Z")) { continue; }
                    } else if (shown.Contains(detail.Label + "\n" + detail.Value.TrimEnd('Z'))) {
                        ReplaceValue(kept, detail.Label, detail.Value.TrimEnd('Z'), detail.Value);
                        continue;
                    }
                }
                kept.Add(detail);
            }
            DropAsToolWrote(kept);
            return kept;
        }

        // One text that two records give under one label, in one of them as EvtxECmd
        // writes it, each run of line breaks and tabs as one ', ': once, with its
        // breaks. A text's last break may be lost before it comes here. What goes has
        // no break inside it, so nothing goes for a text that goes itself.
        private static void DropAsToolWrote(List<Detail> details) {
            foreach (Detail one in details.ToArray()) {
                string broken = one.Value.TrimEnd(breaks);
                if (broken.IndexOfAny(breaks) < 0) { continue; }
                string written = breaksAndTabs.Replace(broken, ", ");
                details.RemoveAll(delegate(Detail held) {
                    if (held == one || !PowerShellValue.IsSame(held.Label, one.Label)) { return false; }
                    string text = held.Value.TrimEnd(breaks);
                    return text == written || text == written + ", ";
                });
            }
        }

        // A label can be a field's name as the evidence gives it.
        private static void ReplaceValue(List<Detail> details, string label, string value, string instead) {
            foreach (Detail detail in details) { if (PowerShellValue.IsSame(detail.Label, label) && detail.Value == value) { detail.Value = instead; } }
        }
    }
}
