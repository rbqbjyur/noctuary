// SPDX-License-Identifier: 0BSD
// Copyright (C) 2026 by outis
//
// What a field's value says of the host it names: no name is looked up, and no
// two forms of a name are read as one. A loopback address in a field that holds
// an address is the examined host, of whatever kind the record is.
namespace Noctuary.Helpers {
    using System;
    using System.Collections;
    using System.Collections.Generic;
    using System.Net;
    using System.Text.RegularExpressions;

    public sealed class HostValues {
        private sealed class SpecialValue { public string Field; public string Value; public string Means; }

        // What MeaningOf gives for a value that names no other host.
        public const string MeansNoValue = "no value";
        public const string MeansExaminedHost = "examined host";

        private readonly IDictionary specialValues;
        private readonly Dictionary<string, SpecialValue[]> readValues = new Dictionary<string, SpecialValue[]>(); // by kind of record, once asked for
        private readonly IDictionary fieldRoles; // null for none
        private readonly Dictionary<string, string[]> addressFields = new Dictionary<string, string[]>(); // by kind of record, once asked for
        private readonly string hostName; // "" where not determined

        // specialValues: $SpecialValues by RecordKind (Group-TableRow), of which
        // only the kinds asked for are read, so that one of these can be made for
        // a single value. fieldRoles: $FieldRoles by RecordKind, which says what
        // fields hold an address; null where no value asked of is an address.
        // hostName: the host facts' Name.
        public HostValues(IDictionary specialValues, IDictionary fieldRoles, object hostName) {
            this.specialValues = specialValues;
            this.fieldRoles = fieldRoles;
            this.hostName = PowerShellValue.ReadText(hostName);
        }

        // MeansNoValue, MeansExaminedHost, or "" for a host under that value. A field written
        // empty names nothing; any other value says something else only where
        // $SpecialValues does so for a kind the record is of, both compared as
        // they stand (a value exactly, and a field's name is noctuary's own), or
        // where it is a loopback address in a field that holds one.
        public string MeaningOf(string[] kinds, string field, string value) {
            if (value.Length == 0) { return MeansNoValue; }
            foreach (string kind in kinds) {
                foreach (SpecialValue special in SpecialValuesOf(kind)) {
                    if (special.Field == field && special.Value == value) { return special.Means; }
                }
            }
            return IsLoopbackAddress(value) && HoldsAddress(kinds, field) ? MeansExaminedHost : "";
        }

        // 127.0.0.0/8 or ::1, in any spelling, an IPv4 one written as IPv6 too,
        // with or without a port as an "address and port" field writes it.
        private static bool IsLoopbackAddress(string value) {
            Match withPort = HostNaming.AddressAndPort.Match(value);
            IPAddress address = FieldTest.ReadAddress(withPort.Success ? withPort.Groups[1].Value : value);
            return address != null && IPAddress.IsLoopback(address);
        }

        // Whether $FieldRoles has the field hold an address for a kind the record
        // is of. A field that holds a name is not read as an address.
        private bool HoldsAddress(string[] kinds, string field) {
            foreach (string kind in kinds) {
                if (Array.IndexOf(AddressFieldsOf(kind), field) >= 0) { return true; }
            }
            return false;
        }

        private string[] AddressFieldsOf(string kind) {
            string[] fields;
            if (addressFields.TryGetValue(kind, out fields)) { return fields; }
            List<string> found = new List<string>();
            if (fieldRoles != null) {
                foreach (object item in PowerShellValue.ReadList(fieldRoles[kind])) {
                    IDictionary row = (IDictionary)item;
                    string form = PowerShellValue.ReadText(row["Form"]);
                    if (PowerShellValue.ReadText(row["Party"]) == "host" && (form == "address" || form == "address and port")) {
                        found.Add(PowerShellValue.ReadText(row["Field"]));
                    }
                }
            }
            fields = found.ToArray();
            addressFields.Add(kind, fields);
            return fields;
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
