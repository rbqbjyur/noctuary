// SPDX-License-Identifier: 0BSD
// Copyright (C) 2026 by outis
//
// One logon session (New-LogonSession). By 2-logon-sessions/sessions.
namespace HELPER_NAMESPACE {
    using System.Collections.Generic;

    public sealed class LogonSession : FieldsByName<LogonSession> {
        public string LogonId;         // as its first record writes it; compared as a number
        public int BootSpan;           // the boot span the ID names it in; -1 where not established, the session then of one record alone
        public string Account = "";    // "CORP\anna", or "anna" where no record gives the domain; as its end's record writes it, where one does
        public string LogonAccount = ""; // as its 4624 writes it, where that is another name than Account, else ""
        public string Sid = "";        // that account's SID, "" where none of its records gives one
        public string LogonType = "";  // its 4624's LogonType as written, with no 4624 its 4634's; "" where that record gives none
        public LogonSession Twin;      // the logon session of the linked pair's other logon ID, or null
        public string SourceHost = ""; // its LogonRow's OtherSide where ExaminedSide is "destination", else ""
        public KeptRecord Logon;       // its 4624, or null
        public Row LogonRow;           // the row of that logon, one object for both of a linked pair, or null
        public KeptRecord End;         // the 4647 or 4634 that ends it, or null
        public long StartTicks = -1;   // Logon's place; -1 where not StartKnown
        public long EndTicks = -1;     // End's place; -1 where not EndKnown
        public bool StartKnown;
        public bool EndKnown;
        public List<int> LogoffsOfOtherType = new List<int>(); // the Id of each 4634 of the same SID that gives another LogonType than Logon does
        public bool EndNotTold;        // the input holds an end that may be its own, and which one or whether it came after the logon cannot be told
    }
}
