// SPDX-License-Identifier: 0BSD
// Copyright (C) 2026 by outis
//
// An event's own fields by name, from the parsed JSON of the Payload the tool
// writes: the names are in KeptRecord.cs, at Fields. A name met more than once
// keeps every text, in document order; nothing is trimmed, cased or converted.
// Forms of EvtxECmd 2026.10.2 and 2026.11.0, carried to 2026.12.0.
namespace HELPER_NAMESPACE {
    using System;
    using System.Collections;
    using System.Collections.Generic;

    public static class PayloadFields {
        // parsed: as New-PayloadSerializer's object gives it, an object's members
        // as a Dictionary<string, object>, an array as an object[] or an ArrayList.
        public static Dictionary<string, object> Of(object parsed) {
            Dictionary<string, object> fields = new Dictionary<string, object>();
            IEnumerable sections = parsed as IEnumerable;
            if (sections == null) { throw NoObject(); }
            foreach (object one in sections) {
                if (!(one is KeyValuePair<string, object>)) { throw NoObject(); }
                KeyValuePair<string, object> section = (KeyValuePair<string, object>)one;
                bool isEventData = PowerShellValue.IsSame(section.Key, "EventData");
                Dictionary<string, object> members = section.Value as Dictionary<string, object>;
                // The event's own data is named without the section; anything else in
                // its place (ProcessingErrorData) with it.
                if (members != null && isEventData) { AddEventData(fields, members); }
                else if (members != null && PowerShellValue.IsSame(section.Key, "UserData")) {
                    foreach (KeyValuePair<string, object> member in members) { AddNode(fields, member.Key, member.Value); }
                } else if (!(isEventData && section.Value as string == "")) { AddNode(fields, section.Key, section.Value); }
            }
            return fields;
        }

        private static FormatException NoObject() { return new FormatException("its JSON is no object"); }

        private static void AddEventData(Dictionary<string, object> fields, Dictionary<string, object> members) {
            foreach (KeyValuePair<string, object> member in members) {
                // The template's name, no field of the event.
                if (PowerShellValue.IsSame(member.Key, "@Name")) { continue; }
                // A list of named items, or one alone. The unnamed Data is one text.
                bool isItems = PowerShellValue.IsSame(member.Key, "Data") || PowerShellValue.IsSame(member.Key, "ComplexData");
                if (!isItems || member.Value is string) { AddNode(fields, member.Key, member.Value); continue; }
                IList items = member.Value as IList;
                if (items == null) { AddItem(fields, member.Key, member.Value); continue; }
                foreach (object item in items) { AddItem(fields, member.Key, item); }
            }
        }

        private static void AddItem(Dictionary<string, object> fields, string path, object item) {
            Dictionary<string, object> members = item as Dictionary<string, object>;
            object name = null;
            if (members != null) { members.TryGetValue("@Name", out name); }
            if (name == null) { AddNode(fields, path, item); return; }
            object text;
            members.TryGetValue("#text", out text);
            AddText(fields, PowerShellValue.ReadText(name), text);
        }

        // One node under its path. A text is the path's own, null as "". An
        // object's elements and attributes (@) are named below the path and its
        // #text is the path's own; one with attributes alone is written empty.
        // Each entry of an array is met under the same path.
        private static void AddNode(Dictionary<string, object> fields, string path, object node) {
            Dictionary<string, object> members = node as Dictionary<string, object>;
            if (members != null) {
                bool attributesAlone = true;
                foreach (KeyValuePair<string, object> member in members) {
                    if (!member.Key.StartsWith("@", StringComparison.Ordinal)) { attributesAlone = false; }
                    if (PowerShellValue.IsSame(member.Key, "#text")) { AddText(fields, path, member.Value); }
                    else { AddNode(fields, path + "/" + member.Key, member.Value); }
                }
                if (attributesAlone) { AddText(fields, path, ""); }
                return;
            }
            IList entries = node as IList;
            if (entries == null) { AddText(fields, path, node); return; }
            foreach (object entry in entries) { AddNode(fields, path, entry); }
        }

        // Puts one text under a field's name, after any already there.
        private static void AddText(Dictionary<string, object> fields, string name, object value) {
            string text = PowerShellValue.ReadText(value);
            object held;
            if (!fields.TryGetValue(name, out held)) { fields.Add(name, text); return; }
            string[] before = held as string[] ?? new string[] { (string)held };
            string[] all = new string[before.Length + 1];
            before.CopyTo(all, 0);
            all[before.Length] = text;
            fields[name] = all;
        }
    }
}
