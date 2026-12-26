// SPDX-License-Identifier: 0BSD
// Copyright (C) 2026 by outis
//
// Stage 3: 5-csv/one-walk. JSON text, written by hand, never
// ConvertTo-Json. A row has about a hundred keys and strings: in
// PowerShell their text took a third of the time a row took to write
// (0.39 of 1.2 ms, measured in PowerShell 7).
namespace HELPER_NAMESPACE {
    using System;
    using System.Collections;
    using System.Collections.Specialized;
    using System.Globalization;
    using System.Management.Automation;
    using System.Text;

    public static class JsonText {
        // A string, a boolean, a whole number, or an array or an ordered
        // dictionary of these and of each other, with no space between them; a
        // dictionary's value can be null too; anything else throws.
        public static string Of(object value) {
            StringBuilder text = new StringBuilder();
            Append(text, value);
            return text.ToString();
        }

        private static void Append(StringBuilder to, object value) {
            PSObject wrapped = value as PSObject;
            if (wrapped != null) { value = wrapped.BaseObject; }
            string text = value as string;
            if (text != null) { AppendString(to, text); return; }
            if (value is int || value is long || value is uint || value is ulong || value is byte || value is sbyte || value is short || value is ushort) {
                to.Append(Convert.ToString(value, CultureInfo.InvariantCulture));
                return;
            }
            if (value is bool) { to.Append((bool)value ? "true" : "false"); return; }
            OrderedDictionary members = value as OrderedDictionary;
            if (members != null) {
                to.Append('{');
                bool first = true;
                foreach (DictionaryEntry member in members) {
                    if (!first) { to.Append(','); }
                    first = false;
                    AppendString(to, Convert.ToString(member.Key, CultureInfo.InvariantCulture));
                    to.Append(':');
                    if (member.Value == null) { to.Append("null"); } else { Append(to, member.Value); }
                }
                to.Append('}');
                return;
            }
            IList items = value as IList;
            if (items == null) {
                throw new ArgumentException("no JSON text is made of a value of this type:\n" + (value == null ? "null" : value.GetType().FullName));
            }
            to.Append('[');
            for (int i = 0; i < items.Count; i++) {
                if (i > 0) { to.Append(','); }
                Append(to, items[i]);
            }
            to.Append(']');
        }

        // Escaped: ", \, a control character below U+0020 and half of a
        // surrogate pair standing alone; nothing else, nothing trimmed.
        private static void AppendString(StringBuilder to, string text) {
            to.Append('"');
            int written = 0; // the characters before this place are in the text
            for (int i = 0; i < text.Length; i++) {
                char one = text[i];
                if (one >= ' ' && one != '"' && one != '\\' && !char.IsSurrogate(one)) { continue; }
                if (char.IsHighSurrogate(one) && i + 1 < text.Length && char.IsLowSurrogate(text[i + 1])) { i++; continue; }
                to.Append(text, written, i - written).Append('\\');
                if (one == '"' || one == '\\') { to.Append(one); }
                else { to.Append('u').Append(((int)one).ToString("x4", CultureInfo.InvariantCulture)); }
                written = i + 1;
            }
            to.Append(text, written, text.Length - written).Append('"');
        }
    }
}
