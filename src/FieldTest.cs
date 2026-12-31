// SPDX-License-Identifier: 0BSD
// Copyright (C) 2026 by outis
//
// One row of $RecordKindTests made ready for many records: whether a record's
// field meets it, as Test-FieldCondition tells it for the steps in PowerShell.
// Texts compare by their characters, exactly or with a capital and its small
// letter alike.
namespace Noctuary.Helpers {
    using System;
    using System.Collections.Generic;
    using System.Net;
    using System.Net.Sockets;
    using System.Text.RegularExpressions;

    public sealed class FieldTest {
        private readonly string field;
        private readonly string test;       // the table's word for it
        private readonly string[] values;
        private readonly StringComparison comparison;
        private readonly HashSet<string> valueSet; // of equals, in and not-in: a list can be of 41 values
        private readonly Regex[] patterns;         // of matches

        public FieldTest(string field, string test, string[] values, bool anyCase) {
            this.field = field;
            this.test = test;
            this.values = values;
            comparison = anyCase ? StringComparison.OrdinalIgnoreCase : StringComparison.Ordinal;
            if (test == "equals" || test == "in" || test == "not-in") {
                valueSet = new HashSet<string>(values, anyCase ? StringComparer.OrdinalIgnoreCase : StringComparer.Ordinal);
            }
            if (test == "matches") {
                RegexOptions options = RegexOptions.CultureInvariant | (anyCase ? RegexOptions.IgnoreCase : RegexOptions.None);
                patterns = Array.ConvertAll(values, delegate(string value) { return new Regex(value, options); });
            }
        }

        internal string Field { get { return this.field; } }

        // fields: a KeptRecord's. A field left out meets not-exists and fails every
        // other test; a repeated field's every text has to meet it.
        public bool IsMetBy(Dictionary<string, object> fields) {
            object held;
            bool isThere = fields.TryGetValue(field, out held);
            if (test == "not-exists") { return !isThere; }
            if (!isThere) { return false; }
            string otherText = null;
            if (test == "equals-field" || test == "not-equals-field") {
                object other;
                otherText = fields.TryGetValue(values[0], out other) ? other as string : null;
                if (otherText == null) { return false; } // left out, or there more than once
            }
            string text = held as string;
            if (text != null) { return IsMetByText(text, otherText); }
            foreach (string one in (string[])held) { if (!IsMetByText(one, otherText)) { return false; } }
            return true;
        }

        private bool IsMetByText(string text, string otherText) {
            switch (test) {
                case "equals":
                case "in": return valueSet.Contains(text);
                case "not-in": return !valueSet.Contains(text);
                case "equals-field": return string.Equals(text, otherText, comparison);
                case "not-equals-field": return !string.Equals(text, otherText, comparison);
                case "starts-with": return Array.Exists(values, delegate(string value) { return text.StartsWith(value, comparison); });
                case "not-starts-with": return !Array.Exists(values, delegate(string value) { return text.StartsWith(value, comparison); });
                case "ends-with": return Array.Exists(values, delegate(string value) { return text.EndsWith(value, comparison); });
                case "not-ends-with": return !Array.Exists(values, delegate(string value) { return text.EndsWith(value, comparison); });
                case "contains": return Array.Exists(values, delegate(string value) { return text.IndexOf(value, comparison) >= 0; });
                case "matches": return Array.Exists(patterns, delegate(Regex pattern) { return pattern.IsMatch(text); });
                case "is-address": return ReadAddress(text) != null;
                case "is-not-address": return ReadAddress(text) == null;
                case "is-not-loopback": {
                    IPAddress address = ReadAddress(text);
                    return address != null && !IPAddress.IsLoopback(address);
                }
                case "is-not-multicast": {
                    IPAddress address = ReadAddress(text);
                    return address != null && !IsMulticast(address);
                }
            }
            throw new InvalidOperationException("no test '" + test + "'");
        }

        // As ConvertTo-IpAddress reads one.
        internal static IPAddress ReadAddress(string text) {
            IPAddress address;
            if (text.IndexOf(':') < 0 && text.Split('.').Length != 4) { return null; }
            if (!IPAddress.TryParse(text, out address)) { return null; }
            return address.IsIPv4MappedToIPv6 ? address.MapToIPv4() : address;
        }

        // IPv4's multicast addresses are 224.0.0.0 to 239.255.255.255.
        private static bool IsMulticast(IPAddress address) {
            if (address.IsIPv6Multicast) { return true; }
            if (address.AddressFamily != AddressFamily.InterNetwork) { return false; }
            byte first = address.GetAddressBytes()[0];
            return first >= 224 && first <= 239;
        }
    }
}
