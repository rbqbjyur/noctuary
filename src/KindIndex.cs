// SPDX-License-Identifier: 0BSD
// Copyright (C) 2026 by outis
//
// The kinds of event record by their event, made by New-KindIndex from
// $RecordKinds and $RecordKindTests.
namespace HELPER_NAMESPACE {
    using System;
    using System.Collections.Generic;
    using System.Globalization;

    // The kinds of one event.
    public sealed class EventKinds {
        private readonly List<string> names = new List<string>();
        private readonly List<FieldTest[]> tests = new List<FieldTest[]>();

        // The event's own kind, which has no test, stands first.
        internal void Add(string name, FieldTest[] testsOfKind) {
            int place = testsOfKind.Length == 0 ? 0 : names.Count;
            names.Insert(place, name);
            tests.Insert(place, testsOfKind);
        }

        public string OwnKind { get { return names[0]; } }

        // Every kind a record of the event with these fields is, the event's own
        // first, then the narrower ones in the table's order.
        public string[] NamesFor(Dictionary<string, object> fields) {
            List<string> found = new List<string>();
            for (int i = 0; i < names.Count; i++) {
                if (Array.TrueForAll(tests[i], delegate(FieldTest test) { return test.IsMetBy(fields); })) { found.Add(names[i]); }
            }
            return found.ToArray();
        }
    }

    public sealed class KindIndex {
        private readonly Dictionary<string, EventKinds> kindsByEvent = new Dictionary<string, EventKinds>(StringComparer.Ordinal);

        private static string EventOf(string provider, int eventId) { return provider + "|" + eventId.ToString(CultureInfo.InvariantCulture); }

        // tests: all that a record has to meet to be of the kind; none for its
        // event's own.
        public void Add(string provider, int eventId, string name, FieldTest[] tests) {
            string key = EventOf(provider, eventId);
            EventKinds kinds;
            if (!kindsByEvent.TryGetValue(key, out kinds)) {
                kinds = new EventKinds();
                kindsByEvent.Add(key, kinds);
            }
            kinds.Add(name, tests);
        }

        // Null for an event no kind is of. provider: "" where the record gives
        // none; it compares exactly.
        public EventKinds Of(string provider, int eventId) {
            EventKinds kinds;
            return kindsByEvent.TryGetValue(EventOf(provider, eventId), out kinds) ? kinds : null;
        }
    }
}
