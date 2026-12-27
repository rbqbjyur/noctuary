// SPDX-License-Identifier: 0BSD
// Copyright (C) 2026 by outis
//
// A noise rule's 'a dropped logon': the logon session whose ID the record holds
// in Field began with a logon that another noise rule dropped.
namespace HELPER_NAMESPACE {
    using System.Collections;
    using System.Collections.Generic;

    public sealed class DroppedLogon : NoiseNeed {
        private HashSet<string> keys = new HashSet<string>(); // LogonSessionFinder.KeyOf's

        internal DroppedLogon(IDictionary row) : base(row) { }

        // Once the logons are dropped. sessions: each a LogonSession; the key of one
        // of no established boot span is no record's.
        internal void Read(object[] sessions) {
            keys = new HashSet<string>();
            foreach (LogonSession session in sessions) {
                if (session.LogonRow == null || session.LogonRow.DroppedBy == "") { continue; }
                string id = LogonIdNumber.Of(session.LogonId);
                if (id != null) { keys.Add(LogonSessionFinder.KeyOf(session.BootSpan, id)); }
            }
        }

        protected override bool IsMet(KeptRecord record, string value, Row row) {
            string id = LogonIdNumber.Of(value);
            return id != null && keys.Contains(LogonSessionFinder.KeyOf(record, id));
        }
    }
}
