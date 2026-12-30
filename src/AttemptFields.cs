// SPDX-License-Identifier: 0BSD
// Copyright (C) 2026 by outis
//
// What the attempts of a run have in common, by their records.
namespace Noctuary.Helpers {
    using System;
    using System.Collections;
    using System.Collections.Generic;
    using System.Collections.Specialized;
    using System.Net;
    using System.Threading;

    public sealed class AttemptFields {
        // The values of one field over the records.
        private sealed class FieldValues { public string Name; public HashSet<string> Texts; public int HeldBy; }

        private const int RecordsBetweenChecks = 1000; // for a stop

        private readonly Dictionary<string, List<DetailTables.FieldRole>> fieldRoles;
        private readonly Dictionary<string, List<DetailTables.NoValue>> noValues;

        internal AttemptFields(Dictionary<string, List<DetailTables.FieldRole>> fieldRoles, Dictionary<string, List<DetailTables.NoValue>> noValues) {
            this.fieldRoles = fieldRoles;
            this.noValues = noValues;
        }

        // The fields of a record of those kinds that hold what one of the forms
        // names ($FieldRoles' Form).
        internal HashSet<string> OfForm(IEnumerable<string> kinds, params string[] forms) {
            HashSet<string> fields = new HashSet<string>();
            foreach (string kind in kinds) {
                List<DetailTables.FieldRole> roles;
                if (!fieldRoles.TryGetValue(kind, out roles)) { continue; }
                foreach (DetailTables.FieldRole role in roles) { if (Array.IndexOf(forms, role.Form) >= 0) { fields.Add(role.Field); } }
            }
            return fields;
        }

        // The first record, with the kinds all are of and the fields that have one
        // value in all, names and domains compared without case, an address however
        // it is written, and each written as the first has it; the records are not
        // changed. differ: each other field to @{ Values; LeftOut }, how many values
        // it has and whether a record gives none: "", "-" and what $SpecialValues
        // holds as none are no value.
        public KeptRecord Share(object[] records, out OrderedDictionary differ, CancellationToken stop) {
            KeptRecord first = RowTimes.ReadRecord(records[0]);
            List<string> kinds = new List<string>(first.Kinds);
            HashSet<string> addressFields = OfForm(kinds, "address");
            List<FieldValues> fields = ReadValues(records, kinds, OfForm(kinds, "name", "domain"), stop);

            KeptRecord shared = (KeptRecord)first.Clone();
            shared.Kinds = kinds.ToArray();
            shared.Fields = new Dictionary<string, object>();
            differ = new OrderedDictionary(StringComparer.Ordinal);
            foreach (FieldValues field in fields) {
                HashSet<string> texts = field.Texts;
                if (texts.Count > 1 && addressFields.Contains(field.Name)) { texts = AsAddresses(texts); }
                bool leftOut = field.HeldBy < records.Length;
                if (texts.Count == 1 && !leftOut) { shared.Fields.Add(field.Name, first.Fields[field.Name]); continue; }
                int number = texts.Count;
                foreach (string nothing in NoValuesOf(kinds, field.Name)) { if (texts.Contains(nothing)) { number--; leftOut = true; } }
                Hashtable differing = new Hashtable(StringComparer.OrdinalIgnoreCase);
                differing["Values"] = number;
                differing["LeftOut"] = leftOut;
                differ.Add(field.Name, differing);
            }
            return shared;
        }

        // Each field any of the records holds, as they come. Leaves of kinds those
        // that every record is of. withoutCase: the fields whose values are so
        // compared.
        private static List<FieldValues> ReadValues(object[] records, List<string> kinds, HashSet<string> withoutCase, CancellationToken stop) {
            List<FieldValues> fields = new List<FieldValues>();
            Dictionary<string, FieldValues> fieldOfName = new Dictionary<string, FieldValues>();
            for (int i = 0; i < records.Length; i++) {
                if (i % RecordsBetweenChecks == 0) { stop.ThrowIfCancellationRequested(); }
                KeptRecord record = RowTimes.ReadRecord(records[i]);
                kinds.RemoveAll(delegate(string kind) { return Array.IndexOf(record.Kinds, kind) < 0; });
                foreach (KeyValuePair<string, object> held in record.Fields) {
                    FieldValues field;
                    if (!fieldOfName.TryGetValue(held.Key, out field)) {
                        StringComparer comparer = withoutCase.Contains(held.Key) ? StringComparer.OrdinalIgnoreCase : StringComparer.Ordinal;
                        field = new FieldValues { Name = held.Key, Texts = new HashSet<string>(comparer) };
                        fieldOfName.Add(held.Key, field);
                        fields.Add(field);
                    }
                    field.Texts.Add(string.Join("\n", PowerShellValue.ReadTexts(held.Value)));
                    field.HeldBy++;
                }
            }
            return fields;
        }

        private static HashSet<string> AsAddresses(HashSet<string> texts) {
            HashSet<string> addresses = new HashSet<string>();
            foreach (string text in texts) {
                IPAddress address = FieldTest.ReadAddress(text);
                addresses.Add(address == null ? text : address.ToString());
            }
            return addresses;
        }

        internal HashSet<string> NoValuesOf(IEnumerable<string> kinds, string field) {
            HashSet<string> nothing = new HashSet<string> { "", "-" };
            foreach (string kind in kinds) {
                List<DetailTables.NoValue> ofKind;
                if (!noValues.TryGetValue(kind, out ofKind)) { continue; }
                foreach (DetailTables.NoValue one in ofKind) { if (one.Field == field) { nothing.Add(one.Value); } }
            }
            return nothing;
        }
    }
}
