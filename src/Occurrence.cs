// SPDX-License-Identifier: 0BSD
// Copyright (C) 2026 by outis
//
// One action found: its records, before it is a row (New-Occurrence). By
// 2-joins/engine.
namespace HELPER_NAMESPACE {
    using System.Collections;

    public sealed class Occurrence : FieldsByName<Occurrence> {
        public string Action;          // the kind of action ($ActionKinds)
        public object[] Records;       // its event records, each a KeptRecord, foundational first, the seed first of them;
                                       // never empty
        public object[] Traces;        // for each of Records the row of $ActionTraces it was taken by
        public bool Shown;             // whether it holds a foundational record; one that does not makes no row
        public long OrderTicks = -1;   // the smallest OrderTicks of its records; of one written later its place
                                       // just before that later action, -1 where unplaced
        public bool WrittenLater;      // whether it was written at a later action ($WrittenAt), so that OrderTicks is that place
        public string[] JoinRules = Empty.Texts; // the names of the rules that tied it, each once
        public string[] Caveats = Empty.Texts;   // what its ties leave unsettled, for its row
        // By 2-active-windows/windows, on its own copies:
        public Hashtable OwnTime;      // the time of a row made from it alone (Get-RowTime); null on any other
    }
}
