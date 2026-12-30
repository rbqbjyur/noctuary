// SPDX-License-Identifier: 0BSD
// Copyright (C) 2026 by outis
//
// What a field's value says of the host it names: no name is looked up, and no
// two forms of a name are read as one.
namespace Noctuary.Helpers {
    using System;
    using System.Collections;
    using System.Collections.Generic;

    public sealed class HostValues {
        private sealed class SpecialValue { public string Field; public string Value; public string Means; }

        // What MeaningOf gives for a value that names no other host.
        public const string MeansNoValue = "no value";
        public const string MeansExaminedHost = "examined host";

        private readonly IDictionary specialValues;
        private readonly Dictionary<string, SpecialValue[]> readValues = new Dictionary<string, SpecialValue[]>(); // by kind of record, once asked for
        private readonly string hostName; // "" where not determined

        // specialValues: $SpecialValues by RecordKind (Group-TableRow), of which
        // only the kinds asked for are read, so that one of these can be made for
        // a single value. hostName: the host facts' Name.
        public HostValues(IDictionary specialValues, object hostName) {
            this.specialValues = specialValues;
            this.hostName = PowerShellValue.ReadText(hostName);
        }

        // MeansNoValue, MeansExaminedHost, or "" for a host under that value. A field written
        // empty names nothing; any other value says something else only where
        // $SpecialValues does so for a kind the record is of. Both are compared as
        // they stand: a value exactly, and a field's name is noctuary's own.
        public string MeaningOf(string[] kinds, string field, string value) {
            if (value.Length == 0) { return MeansNoValue; }
            foreach (string kind in kinds) {
                foreach (SpecialValue special in SpecialValuesOf(kind)) {
                    if (special.Field == field && special.Value == value) { return special.Means; }
                }
            }
            return "";
        }

        private SpecialValue[] SpecialValuesOf(string kind) {
            SpecialValue[] values;
            if (readValues.TryGetValue(kind, out values)) { return values; }
            object[] rows = PowerShellValue.ReadList(specialValues[kind]);
            values = new SpecialValue[rows.Length];
            for (int i = 0; i < rows.Length; i++) {
                IDictionary row = (IDictionary)rows[i];
                values[i] = new SpecialValue {
                    Field = PowerShellValue.ReadText(row["Field"]), Value = PowerShellValue.ReadText(row["Value"]), Means = PowerShellValue.ReadText(row["Means"])
                };
            }
            readValues.Add(kind, values);
            return values;
        }

        // Whether a name is the examined host's own: the host facts' Name, that
        // name as its computer account has it, with a $ after it, or localhost,
        // which every host calls itself (RFC 6761); without case.
        internal bool IsOwnName(string name) {
            if (string.Equals(name, "localhost", StringComparison.OrdinalIgnoreCase)) { return true; }
            if (hostName.Length == 0) { return false; }
            return string.Equals(name, hostName, StringComparison.OrdinalIgnoreCase) || string.Equals(name, hostName + "$", StringComparison.OrdinalIgnoreCase);
        }

        // Whether a record's field names a host other than the examined one: what
        // a role with OtherHostIn holds under.
        public bool NamesOtherHost(KeptRecord record, string field) {
            object held;
            if (!record.Fields.TryGetValue(field, out held)) { return false; }
            foreach (string value in PowerShellValue.ReadTexts(held)) {
                if (MeaningOf(record.Kinds, field, value) == "" && !IsOwnName(value)) { return true; }
            }
            return false;
        }
    }
}
