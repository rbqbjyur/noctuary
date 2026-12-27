// SPDX-License-Identifier: 0BSD
// Copyright (C) 2026 by outis
//
// One entry of a row's Details: a value under its label (RowDetails).
namespace HELPER_NAMESPACE {
    public sealed class Detail {
        public string Label;           // noctuary's own words, else the field's name as the record gives it
        public string Value;
        public string Via = "";        // the tie to the other action's record it is taken from, else ""
        public string Field = "";      // the field's name, "" for what no one field gives
        public string RecordKind = ""; // the kind of record that gives it, "" where that is not said
        public string Sid;             // the SID alone where Value has its account's name before it, else null
        // Of a long value (ValueFiles), whose Value then says where it is:
        public string File;            // its file, from the run folder, else null
        public int Length;             // and its characters
    }
}
