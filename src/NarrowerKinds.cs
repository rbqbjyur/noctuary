// SPDX-License-Identifier: 0BSD
// Copyright (C) 2026 by outis
//
// The kinds of record narrower than an event's own that show each kind of action,
// with the tests that tell them: whether a record may show an action, though it
// was not given such a kind.
namespace Noctuary.Helpers {
    using System;
    using System.Collections;
    using System.Collections.Generic;

    public sealed class NarrowerKinds {
        private sealed class NarrowerKind {
            public string Name;
            public FieldTest[] Tests;
            public FieldTest[] PreviousTests; // of a record of Windows.old
        }

        private readonly Dictionary<string, List<NarrowerKind>> kindsOfAction = new Dictionary<string, List<NarrowerKind>>();

        // traces: $ActionTraces. tests, previousTests: Get-HostKindTest's for each
        // installation's Windows folder, by RecordKind; previousTests null with no
        // file of Windows.old.
        public NarrowerKinds(IList traces, IDictionary tests, IDictionary previousTests) {
            Dictionary<string, NarrowerKind> kindOf = new Dictionary<string, NarrowerKind>();
            foreach (object trace in PowerShellValue.ReadList(traces)) {
                string name = RowTimes.ReadTrace(trace, "RecordKind");
                if (!tests.Contains(name)) { continue; }
                NarrowerKind kind;
                if (!kindOf.TryGetValue(name, out kind)) {
                    kind = new NarrowerKind { Name = name, Tests = ReadTests(tests[name]) };
                    kind.PreviousTests = previousTests == null ? kind.Tests : ReadTests(previousTests[name]);
                    kindOf.Add(name, kind);
                }
                string action = RowTimes.ReadTrace(trace, "Action");
                List<NarrowerKind> ofAction;
                if (!kindsOfAction.TryGetValue(action, out ofAction)) { kindsOfAction.Add(action, ofAction = new List<NarrowerKind>()); }
                ofAction.Add(kind);
            }
        }

        private static FieldTest[] ReadTests(object rows) {
            return Array.ConvertAll<object, FieldTest>(PowerShellValue.ReadList(rows), delegate(object item) {
                IDictionary row = (IDictionary)item;
                return new FieldTest(PowerShellValue.ReadText(row["Field"]), PowerShellValue.ReadText(row["Test"]), PowerShellValue.ReadTexts(row["Values"]),
                    PowerShellValue.ReadFlag(row["AnyCase"]));
            });
        }

        // Whether nothing the record holds speaks against its showing one of the
        // actions: some kind that shows it asks for no value the record has
        // otherwise. One it left out leaves that open.
        internal bool MayShow(KeptRecord record, IEnumerable<string> actions) {
            string start = record.Kinds[0] + " where ";
            foreach (string action in actions) {
                List<NarrowerKind> ofAction;
                if (!kindsOfAction.TryGetValue(action, out ofAction)) { continue; }
                foreach (NarrowerKind kind in ofAction) {
                    if (!kind.Name.StartsWith(start, StringComparison.Ordinal)) { continue; }
                    FieldTest[] tests = record.Installation == "previous" ? kind.PreviousTests : kind.Tests;
                    if (Array.TrueForAll(tests, delegate(FieldTest test) { return !record.Fields.ContainsKey(test.Field) || test.IsMetBy(record.Fields); })) { return true; }
                }
            }
            return false;
        }
    }
}
