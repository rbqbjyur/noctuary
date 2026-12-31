// SPDX-License-Identifier: 0BSD
// Copyright (C) 2026 by outis
//
// The values that say most of a row's actions, which its Details begin with
// (RowDetails, step 1).
namespace Noctuary.Helpers {
    using System;
    using System.Collections.Generic;
    using System.Text;

    // A group is one rank or one piece of the phrase, whose fields carry one value.
    internal struct LeadingValue {
        public int Group;
        public KeptRecord Record;
        public string Field;
        public string Value;
    }

    internal sealed class LeadingValues {
        // One field to give, in its order.
        private sealed class Place {
            public string RecordKind;
            public string Field;
            public bool BeginsGroup;
            public bool IsLast;      // ranked from 90 on: given after every action's others
            public bool IsLogonId;
        }

        private static readonly char[] separators = new char[] { '\\', '/' };
        private readonly DetailTables tables;
        private readonly Func<KeptRecord, KindFacts> factsOf;
        private readonly Dictionary<string, Place[]> placesOf = new Dictionary<string, Place[]>();

        public LeadingValues(DetailTables tables, Func<KeptRecord, KindFacts> factsOf) {
            this.tables = tables;
            this.factsOf = factsOf;
        }

        // Of each of the row's actions in turn, its ranked fields or its nearest
        // broader action's, or with none those of its phrase; after every
        // action's, those ranked from 90 on (our own choice: Binary, a header's, a
        // logon's privileges); where none but those last and a logon ID gives a
        // value, every field of the row's records, in the records' order; then a
        // value of its phrase that the Descriptor cuts, or a path there that it
        // gives as the file's name.
        public List<LeadingValue> Of(string[] actions, KeptRecord[] records) {
            List<LeadingValue> leading = new List<LeadingValue>();
            List<LeadingValue> last = new List<LeadingValue>();
            bool isGiven = false; // one of them gives a value
            int group = 0;
            HashSet<string> seen = new HashSet<string>();
            foreach (string action in actions) {
                foreach (Place place in PlacesOf(action, records)) {
                    if (place.BeginsGroup) { group++; }
                    seen.Clear();
                    foreach (KeptRecord record in records) {
                        object held;
                        if (Array.IndexOf(record.Kinds, place.RecordKind) < 0 || !record.Fields.TryGetValue(place.Field, out held)) { continue; }
                        FieldFacts facts = factsOf(record).Of(place.Field);
                        if (facts.IsUnnamedData && record.Fields.ContainsKey("DataAllNamed")) { continue; }
                        foreach (string value in PowerShellValue.ReadTexts(held)) {
                            if (!seen.Add(value)) { continue; }
                            (place.IsLast ? last : leading).Add(new LeadingValue { Group = group, Record = record, Field = place.Field, Value = value });
                            if (!place.IsLast && !place.IsLogonId && facts.Says(value)) { isGiven = true; }
                        }
                    }
                }
            }
            leading.AddRange(last);
            if (!isGiven) {
                leading.Clear();
                foreach (KeptRecord record in records) { AddEveryField(leading, record, ref group); }
            }
            AddShortenedValues(leading, actions[0], records, ref group);
            return leading;
        }

        private void AddEveryField(List<LeadingValue> leading, KeptRecord record, ref int group) {
            KindFacts kindFacts = factsOf(record);
            foreach (KeyValuePair<string, object> field in record.Fields) {
                FieldFacts facts = kindFacts.Of(field.Key);
                if (facts.IsNotOfAction || (facts.IsUnnamedData && record.Fields.ContainsKey("DataAllNamed"))) { continue; }
                foreach (string value in PowerShellValue.ReadTexts(field.Value)) {
                    group++;
                    leading.Add(new LeadingValue { Group = group, Record = record, Field = field.Key, Value = value });
                }
            }
        }

        private void AddShortenedValues(List<LeadingValue> leading, string action, KeptRecord[] records, ref int group) {
            List<DetailTables.PhraseField> phraseFields;
            if (!tables.PhraseFields.TryGetValue(action, out phraseFields)) { return; }
            foreach (DetailTables.PhraseField field in phraseFields) {
                bool holdsPath = tables.PathFields.ContainsKey(field.RecordKind + "\n" + field.Field);
                foreach (KeptRecord record in records) {
                    object held;
                    if (Array.IndexOf(record.Kinds, field.RecordKind) < 0 || !record.Fields.TryGetValue(field.Field, out held)) { continue; }
                    foreach (string value in PowerShellValue.ReadTexts(held)) {
                        if (value.Length <= tables.DescriptorValueLength && !(holdsPath && value.IndexOfAny(separators) >= 0)) { continue; }
                        group++;
                        leading.Add(new LeadingValue { Group = group, Record = record, Field = field.Field, Value = value });
                    }
                }
            }
        }

        // The fields of an action, worked out once: of one with none of its own
        // ranked, once for each set of kinds of record its rows hold.
        private Place[] PlacesOf(string action, KeptRecord[] records) {
            Place[] places;
            if (placesOf.TryGetValue(action, out places)) { return places; }
            string key = action;
            List<DetailTables.RankedField> ranked;
            if (!tables.RankedFields.TryGetValue(action, out ranked)) {
                List<string> kinds = new List<string>();
                StringBuilder kindsText = new StringBuilder(action);
                foreach (KeptRecord record in records) {
                    foreach (string kind in record.Kinds) { if (!kinds.Contains(kind)) { kinds.Add(kind); kindsText.Append('\n').Append(kind); } }
                }
                key = kindsText.ToString();
                if (placesOf.TryGetValue(key, out places)) { return places; }
                ranked = FindBroaderRank(action, kinds);
            }

            // A field in the place of another of the same rank and place replaces it.
            SortedDictionary<int, Place> byOrder = new SortedDictionary<int, Place>();
            List<DetailTables.PhraseField> phraseFields;
            if (ranked.Count > 0) {
                for (int i = 0; i < ranked.Count; i++) { byOrder[10000 * ranked[i].Rank + i + 1] = NewPlace(ranked[i].RecordKind, ranked[i].Field); }
            } else if (tables.PhraseFields.TryGetValue(action, out phraseFields)) {
                foreach (DetailTables.PhraseField field in phraseFields) { byOrder[10000 * field.Piece + field.FieldPlace] = NewPlace(field.RecordKind, field.Field); }
            }
            int rank = -1;
            foreach (KeyValuePair<int, Place> entry in byOrder) {
                entry.Value.BeginsGroup = entry.Key / 10000 != rank;
                entry.Value.IsLast = entry.Key >= 900000;
                rank = entry.Key / 10000;
            }
            places = new Place[byOrder.Count];
            byOrder.Values.CopyTo(places, 0);
            placesOf.Add(key, places);
            return places;
        }

        private Place NewPlace(string recordKind, string field) {
            Place place = new Place { RecordKind = recordKind, Field = field };
            List<DetailTables.FieldRole> roles;
            if (tables.FieldRoles.TryGetValue(recordKind, out roles)) {
                foreach (DetailTables.FieldRole role in roles) { if (role.Field == field && role.Form == "logon ID") { place.IsLogonId = true; } }
            }
            return place;
        }

        // The ranked fields of an action's nearest broader kind that ranks a field
        // of a kind of record the row holds, without those that name an account:
        // step 5 gives those of an account not in Account; and without a field
        // whose one value makes the record of its kind: the action says it. One
        // ranked from 90 on, by our own choice, stays: no action says it.
        private List<DetailTables.RankedField> FindBroaderRank(string action, List<string> kinds) {
            HashSet<string> saidByAction = new HashSet<string>();
            foreach (string kind in kinds) {
                List<DetailTables.KindTest> tests;
                if (!tables.KindTests.TryGetValue(kind, out tests)) { continue; }
                foreach (DetailTables.KindTest test in tests) { if (test.IsOneValue) { saidByAction.Add(test.Field); } }
            }
            List<string> actions = new List<string> { action };
            tables.AddBroaderActions(actions);
            List<DetailTables.RankedField> ranked = new List<DetailTables.RankedField>();
            foreach (string broader in actions) {
                List<DetailTables.RankedField> fields;
                if (!tables.RankedFields.TryGetValue(broader, out fields)) { continue; }
                foreach (DetailTables.RankedField field in fields) {
                    if (!kinds.Contains(field.RecordKind) || (field.Rank < 90 && saidByAction.Contains(field.Field))) { continue; }
                    if (!NamesAccount(field)) { ranked.Add(field); }
                }
                if (ranked.Count > 0) { break; }
            }
            return ranked;
        }

        private bool NamesAccount(DetailTables.RankedField field) {
            List<DetailTables.FieldRole> roles;
            if (!tables.FieldRoles.TryGetValue(field.RecordKind, out roles)) { return false; }
            return roles.Exists(delegate(DetailTables.FieldRole role) { return role.Field == field.Field && role.Party == "account" && role.Form != "logon ID"; });
        }
    }
}
