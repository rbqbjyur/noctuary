// SPDX-License-Identifier: 0BSD
// Copyright (C) 2026 by outis
//
// What a row says of one indicator, case indicator or condition over several
// actions that it met (New-Match). One object a run for each, shared by every
// row that has it, so never changed after: the first of a row's matches is
// replaced by a copy with its Addition.
namespace HELPER_NAMESPACE {
    public sealed class RowMatch : FieldsByName<RowMatch> {
        public string Name;          // what the cell shows: an indicator's title, "case indicator: <value>", a condition's name
        public string Indicator;     // its key in $Indicators, since a title can stand on several; "" for the other two
        public string Behaviour;     // what the knowledge base says it is a sign of, "" where it states nothing; a condition's
                                     // own name; "" for a case indicator
        public string Addition = ""; // what it adds to the row's Descriptor, by 3-indicators/case-and-order: on a row's first
                                     // match alone
        public string Criticality;   // one of $CriticalityLevels
        public string[] Techniques;  // a condition's own, by ID; empty for an indicator, whose ties are found by Indicator
        public bool OfLaunch;        // a sign of a start met by the path of a launch asked for or by a command typed in the
                                     // Run box, which may never have started: its Name and Addition say so, and it shows no technique
    }
}
