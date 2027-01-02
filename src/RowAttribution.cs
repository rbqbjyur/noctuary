// SPDX-License-Identifier: 0BSD
// Copyright (C) 2026 by outis
//
// Whose action a row is, by what the records say (ADR 0011, "Attribution").
// The tests a row goes through stand in OfAction, and for a refused logon in
// OfRefusedLogon, one after another: the first that settles it is the answer.
// A row that none settles keeps its basis "", and is looked at again among the
// active windows (2-active-windows/attribution).
namespace Noctuary.Helpers {
    using System;
    using System.Collections;
    using System.Collections.Generic;
    using System.Threading;

    // What a row's records put its action down to.
    public sealed class Attribution {
        public string[] Accounts = Empty.Texts; // each once, by its name, else its SID
        public string Basis = "";               // "definitive", "most likely" or "not determined"; "" where they settle nothing
        public string Note = "";                // the reason of "most likely" or "not determined", else ""
        public string[] Caveats = Empty.Texts;
    }

    public sealed class RowAttribution {
        // A row of $AttributionFields: the field that holds the account the owner's
        // decision names, where its SID begins with one of SidBegins, any where none,
        // and the caveat of a row put down so.
        private sealed class Decision { public string RecordKind; public string Field; public string RequesterField; public string[] SidBegins; public string Caveat; }

        // A row of $DefenderSettings: a value's name, or that of a key for any below it.
        private sealed class DefenderSetting { public string Name; public bool IsKey; }

        // What the tables say of one kind of action and of its broader ones.
        private sealed class ActionFacts {
            public bool IsRefusedLogon;
            public bool IsTaskRun;
            public bool IsCarriedOut; // by Windows, on what somebody else did ($CarriedOutActions)
            public string Note = ""; // why nobody is named where no record says who acted, by the nearest kind that has one; "" for left open
            public readonly List<List<Decision>> Decisions = new List<List<Decision>>(); // of each kind that has any, the nearest first
        }

        // A record that may name who acted.
        private sealed class ActingSource {
            public KeptRecord Record;
            public string[] OnlyFields; // those a cross-reference brings, none at times; null, all, for a record of the row's own
            public string Via;          // the cross-reference's; "" for a record of the row's own
        }

        private const int RowsBetweenChecks = 1000; // for a stop, and for the count
        private const string ActNotKnown = "whether a person's act was behind it is not known";
        private const string CreatorNotShown = "account: named as the process's creator, a reading not shown on this release";

        private readonly Dictionary<string, List<Decision>> decisions; // by kind of action, as the next four
        private readonly Dictionary<string, List<string>> notDeterminedNotes;
        private readonly Dictionary<string, List<string>> carriedOutActions;
        private readonly Dictionary<string, List<string>> broaderActions;
        private readonly Dictionary<string, ActionFacts> factsOfAction = new Dictionary<string, ActionFacts>(); // of those asked for
        private readonly HashSet<string> requesterKinds = new HashSet<string>();   // of record: its acting account asked for the action, a logon's
        private readonly HashSet<string> noPersonLogonIds = new HashSet<string>(); // as LogonIdNumber gives them
        private readonly RecordAccounts recordAccounts;
        private readonly RecordAccounts countedAccounts;
        private readonly IDictionary[] ownSids; // $WindowsOwnSids
        private readonly DefenderSetting[] defenderSettings;
        private readonly string hostName; // "" where not determined
        private readonly AccountNames nameOfSid;
        private readonly string taskChangeVia;
        private readonly string autostartVia;
        private readonly bool creatorShown;

        // tables, by their names in the script, each as Group-TableRow gives it:
        // AttributionFields, NotDeterminedActions and CarriedOutActions by Action,
        // BroaderActions by Narrower, FieldRoles, CountedAccounts (Get-CountedAccountField) and
        // SpecialValues by RecordKind, IdentifierValues by Identifier; WindowsOwnSids
        // and DefenderSettings as they stand; AutostartVia; AccountDomains, $Run's. nameOfSid: Get-NameOfSid's. taskChangeVia: $TaskChangeVia.
        // creatorShown: whether, on the host's release, a 4688 whose Target is set
        // is shown to name who started the process ($CreatorSubjectReleases); where
        // not, an account taken so has a caveat that says it. hostName: the examined
        // host's.
        public RowAttribution(IDictionary tables, AccountNames nameOfSid, string taskChangeVia, bool creatorShown, string hostName) {
            decisions = DetailTables.ReadGroups(tables["AttributionFields"], delegate(IDictionary row) {
                return new Decision {
                    RecordKind = PowerShellValue.ReadText(row["RecordKind"]), Field = PowerShellValue.ReadText(row["Field"]),
                    RequesterField = PowerShellValue.ReadText(row["RequesterField"]), SidBegins = PowerShellValue.ReadTexts(row["SidBegins"]),
                    Caveat = PowerShellValue.ReadText(row["Caveat"])
                };
            });
            foreach (List<Decision> ofAction in decisions.Values) {
                foreach (Decision decision in ofAction) { if (decision.RequesterField != "") { requesterKinds.Add(decision.RecordKind); } }
            }
            notDeterminedNotes = DetailTables.ReadGroups(tables["NotDeterminedActions"], delegate(IDictionary row) { return PowerShellValue.ReadText(row["Note"]); });
            carriedOutActions = DetailTables.ReadGroups(tables["CarriedOutActions"], delegate(IDictionary row) { return PowerShellValue.ReadText(row["Action"]); });
            broaderActions = DetailTables.ReadBroaderActions(tables["BroaderActions"]);
            AccountDomains domains = (AccountDomains)PowerShellValue.Unwrap(tables["AccountDomains"]);
            recordAccounts = new RecordAccounts(tables["FieldRoles"], tables["SpecialValues"], domains);
            countedAccounts = new RecordAccounts(tables["CountedAccounts"], tables["SpecialValues"], domains);
            ownSids = Array.ConvertAll(PowerShellValue.ReadList(tables["WindowsOwnSids"]), PowerShellValue.ReadTable);
            defenderSettings = Array.ConvertAll(PowerShellValue.ReadList(tables["DefenderSettings"]), delegate(object row) {
                IDictionary setting = (IDictionary)row;
                return new DefenderSetting { Name = PowerShellValue.ReadText(setting["Name"]), IsKey = PowerShellValue.ReadText(setting["Test"]) == "below" };
            });
            foreach (object row in PowerShellValue.ReadList(PowerShellValue.ReadTable(tables["IdentifierValues"])["logon ID"])) {
                noPersonLogonIds.Add(LogonIdNumber.Of(PowerShellValue.ReadText(((IDictionary)row)["Value"])));
            }
            this.nameOfSid = nameOfSid;
            this.taskChangeVia = taskChangeVia;
            autostartVia = PowerShellValue.ReadText(tables["AutostartVia"]);
            this.creatorShown = creatorShown;
            this.hostName = hostName;
        }

        // Writes each row's Accounts, AttributionBasis, AttributionNote and their
        // caveats. counts: the rows done and their number.
        public void AttributeAll(IList rows, long[] counts, CancellationToken stop) {
            counts[1] = rows.Count;
            for (int i = 0; i < rows.Count; i++) {
                Row row = (Row)PowerShellValue.Unwrap(rows[i]);
                Attribution found = Of(row);
                row.Accounts = found.Accounts;
                row.AttributionBasis = found.Basis;
                row.AttributionNote = found.Note;
                foreach (string caveat in found.Caveats) { RowCaveats.Add(row, caveat); }
                if ((i + 1) % RowsBetweenChecks == 0) {
                    Interlocked.Add(ref counts[0], RowsBetweenChecks);
                    stop.ThrowIfCancellationRequested();
                }
            }
            Interlocked.Add(ref counts[0], rows.Count % RowsBetweenChecks);
        }

        // Whom one row is put down to; the row is not changed.
        public Attribution Of(Row row) {
            return FactsOf(row.Actions[0]).IsRefusedLogon ? OfRefusedLogon(row) : OfAction(row);
        }

        // Every kind of action but a refused logon.
        private Attribution OfAction(Row row) {
            // The account the owner's decision names for the kind of action.
            string putDownBy = row.PutDownBy; // the Via of the cross-references that alone name who acted; "" where any record can
            bool isLeftOpen = false; // by one kind of action at least
            bool isCarriedOut = false;
            string note = "";        // the first of those of the others
            foreach (string action in row.Actions) {
                ActionFacts facts = FactsOf(action);
                List<string> caveats = new List<string>();
                List<NamedAccount> decided = DecidedAccounts(row, facts, caveats);
                if (decided.Count > 0) {
                    Attribution found = Definitive(decided, row);
                    found.Caveats = caveats.ToArray();
                    return found;
                }
                if (facts.IsTaskRun) { putDownBy = taskChangeVia; }
                if (facts.IsCarriedOut) { isCarriedOut = true; }
                if (facts.Note == "") { isLeftOpen = true; } else if (note == "") { note = facts.Note; }
            }

            // The account that one record names for a program's start (Find-StartOrigin),
            // or most likely for a task's update and the runs after it (Find-LikelyChange).
            if (row.NamedBy != null) {
                Attribution named = ByNamingRecord(row);
                if (named != null) { return named; }
            }

            // Each account with the acting role in a record that shows the action, or
            // in a value that a cross-reference or a record taken in brings, never in
            // a record that only adds to it (a lock beside the host's sleep, tied by
            // time alone). An account whose part in the action is not held names
            // nobody. A scheduled task's run is whose its creation or last change was
            // (Find-TaskChange), never an account of the run's own records; a program's
            // start by a task or by the service manager is put down as the task's run or
            // the service's start is (Find-StartOrigin). Where a record of the row is a
            // launch that nobody need have asked for, only an event's record names who
            // acted. Where Windows carries the action out on what somebody else did, one
            // of its own accounts names nobody.
            bool isUnasked = Array.Exists(row.Records, delegate(object record) { return RowTimes.ReadRecord(record).Unasked; });
            Attribution acting = ByActingAccounts(row, putDownBy, isUnasked, isCarriedOut);
            if (acting != null) { return acting; }

            // None, and a record that is no event's names who acted, the user in whose
            // shell a program's launch was asked for.
            if (putDownBy == "" && !isUnasked) {
                List<NamedAccount> asking = new List<NamedAccount>();
                foreach (object item in row.Records) {
                    KeptRecord record = RowTimes.ReadRecord(item);
                    NamedAccount account = record.EventId >= 0 ? null : recordAccounts.OnSide(record, "acting", null);
                    if (account != null) { asking.Add(account); }
                }
                if (asking.Count > 0) { return Definitive(asking, row); }
            }

            // None, and a record's data could not be read.
            if (HasUnreadData(row)) { return NotDetermined("the record's data could not be read"); }
            if (isUnasked) { return NotDetermined(ActNotKnown); }

            // None, and an autostart entry that is no user's own started it, or what did:
            // the note of an entry's start. Or the service manager did: that of a
            // service's, for which Set-ServiceStartNotDetermined has the reason.
            bool isTaskRun = putDownBy == taskChangeVia;
            if (putDownBy != "" && putDownBy == autostartVia) { return NotDetermined(FactsOf("autostart entry ran").Note); }
            if (putDownBy != "" && !isTaskRun) { return NotDetermined(FactsOf("service started").Note); }

            // None, and every kind of action of the row is in $NotDeterminedActions.
            if (!isLeftOpen) { return NotDetermined(note); }

            // None, and Defender changed a value that is none of its settings.
            if (Array.TrueForAll(row.Records, IsDefenderOwnValue)) { return NotDetermined(ActNotKnown); }

            // None, and the input shows no change of the task that ran, or its order
            // with the run cannot be told.
            if (isTaskRun && !Array.Exists(row.CrossReferences, IsTaskChange)) {
                return NotDetermined(row.TaskChangeNotTold ? "the order of the run and the task's changes cannot be told" :
                    "the input does not show when the task was created or last changed");
            }

            // None, and the action came from another host.
            if (row.ExaminedSide == "destination") { return NotDetermined("the action came from another host; its records do not say who acted"); }

            // None, and every account that they name is one of Windows' own.
            if (!isTaskRun && IsWindowsOwnAlone(row)) { return NotDetermined(ActNotKnown); }
            return new Attribution();
        }

        // Whether a record is a 5007 of a value that is not in $DefenderSettings: of
        // the new one, of the old where that is empty.
        private bool IsDefenderOwnValue(object item) {
            KeptRecord record = RowTimes.ReadRecord(item);
            if (Array.IndexOf(record.Kinds, "Defender 5007") < 0) { return false; }
            string path = recordAccounts.ValueOf(record, "New Value");
            if (path == "") { path = recordAccounts.ValueOf(record, "Old Value"); }
            int dataAt = path.IndexOf(" = ", StringComparison.Ordinal);
            if (dataAt >= 0) { path = path.Substring(0, dataAt); }
            string name = path.Substring(path.LastIndexOf('\\') + 1);
            return !Array.Exists(defenderSettings, delegate(DefenderSetting setting) {
                return setting.IsKey ? path.IndexOf("\\" + setting.Name + "\\", StringComparison.OrdinalIgnoreCase) >= 0 :
                    string.Equals(name, setting.Name, StringComparison.OrdinalIgnoreCase);
            });
        }

        // Whether a row's records and what its cross-references bring name accounts,
        // in any part, and none but Windows' own.
        private bool IsWindowsOwnAlone(Row row) {
            List<NamedAccount> named = new List<NamedAccount>();
            foreach (object item in row.Records) { named.AddRange(countedAccounts.OnEverySide(RowTimes.ReadRecord(item), null)); }
            foreach (object item in row.CrossReferences) {
                IDictionary reference = PowerShellValue.ReadTable(item);
                named.AddRange(countedAccounts.OnEverySide(RowTimes.ReadRecord(reference["Record"]), PowerShellValue.ReadTexts(reference["Brings"])));
            }
            return named.Count > 0 && named.TrueForAll(IsWindowsOwn);
        }

        // One of $WindowsOwnSids by its SID or its fixed name, or the examined host's
        // own computer account, by the name the record gives or the SID's last.
        private bool IsWindowsOwn(NamedAccount account) {
            if (ClauseEvaluator.OwnSidOf(account.Sid, ownSids) != null) { return true; }
            const string authority = "NT AUTHORITY\\";
            string name = account.Name.StartsWith(authority, StringComparison.OrdinalIgnoreCase) ? account.Name.Substring(authority.Length) : account.Name;
            if (name != "" && Array.Exists(ownSids, delegate(IDictionary own) { return string.Equals(name, (string)own["Name"], StringComparison.OrdinalIgnoreCase); })) { return true; }
            return IsHostAccount(account.Name) || IsHostAccount(nameOfSid.Find(account.Sid, -1) ?? "");
        }

        private bool IsHostAccount(string account) {
            return hostName != "" && ClauseEvaluator.IsHostAccount(account.Substring(account.LastIndexOf('\\') + 1), hostName);
        }

        // The account that asked for a refused logon, where its 4625 shows that to be
        // a person's; none, and a record's data could not be read; none, and the
        // examined host is the destination, the source named or not. The account
        // tried is never the answer. A requester is a person's where its logon ID is
        // a number that $IdentifierValues has neither as none nor as recurring, which
        // are the host's and the service accounts'. A service account with a logon
        // session of its own that passes on another's attempt reads as a person's: no
        // value tells it.
        private Attribution OfRefusedLogon(Row row) {
            List<NamedAccount> requesters = new List<NamedAccount>();
            foreach (object item in row.Records) {
                KeptRecord record = RowTimes.ReadRecord(item);
                if (Array.IndexOf(record.Kinds, "Security 4625") < 0) { continue; }
                string requesterId = LogonIdOf(record, "SubjectLogonId");
                if (requesterId == null || noPersonLogonIds.Contains(requesterId)) { continue; }
                NamedAccount account = recordAccounts.OnSide(record, "acting", null);
                if (account != null) { requesters.Add(account); }
            }
            if (requesters.Count > 0) { return Definitive(requesters, row); }
            if (HasUnreadData(row)) { return NotDetermined("the record's data could not be read"); }
            if (row.ExaminedSide != "destination") { return new Attribution(); }
            if (row.OtherSide == "?") { return NotDetermined("its records do not say where it came from or who acted"); }
            return NotDetermined("the action came from another host; its records do not say who acted");
        }

        private ActionFacts FactsOf(string action) {
            ActionFacts facts;
            if (factsOfAction.TryGetValue(action, out facts)) { return facts; }
            facts = new ActionFacts();
            List<string> names = new List<string> { action };
            DetailTables.AddBroaderActions(names, broaderActions);
            foreach (string name in names) {
                List<string> notes;
                List<Decision> ofName;
                if (name == "logon refused") { facts.IsRefusedLogon = true; }
                if (name == "scheduled task ran") { facts.IsTaskRun = true; }
                if (carriedOutActions.ContainsKey(name)) { facts.IsCarriedOut = true; }
                if (facts.Note == "" && notDeterminedNotes.TryGetValue(name, out notes)) { facts.Note = notes[0]; }
                if (decisions.TryGetValue(name, out ofName)) { facts.Decisions.Add(ofName); }
            }
            factsOfAction.Add(action, facts);
            return facts;
        }

        // Those of the nearest kind of action whose decision finds any in the row's
        // records; caveats: theirs, each once.
        private List<NamedAccount> DecidedAccounts(Row row, ActionFacts facts, List<string> caveats) {
            List<NamedAccount> accounts = new List<NamedAccount>();
            foreach (List<Decision> ofName in facts.Decisions) {
                foreach (Decision decision in ofName) {
                    foreach (object item in row.Records) {
                        KeptRecord record = RowTimes.ReadRecord(item);
                        NamedAccount account = Array.IndexOf(record.Kinds, decision.RecordKind) < 0 ? null : recordAccounts.InField(record, decision.Field);
                        if (account == null || !HasSidOf(decision, account)) { continue; }
                        accounts.Add(account);
                        if (decision.Caveat != "" && !caveats.Contains(decision.Caveat)) { caveats.Add(decision.Caveat); }
                    }
                }
                if (accounts.Count > 0) { break; }
            }
            return accounts;
        }

        private static bool HasSidOf(Decision decision, NamedAccount account) {
            return decision.SidBegins.Length == 0 ||
                Array.Exists(decision.SidBegins, delegate(string beginning) { return account.Sid.StartsWith(beginning, StringComparison.OrdinalIgnoreCase); });
        }

        // Null where its NamedBy holds no account.
        private Attribution ByNamingRecord(Row row) {
            KeptRecord record = RowTimes.ReadRecord(row.NamedBy["Record"]);
            string field = PowerShellValue.ReadText(row.NamedBy["Field"]);
            string likely = PowerShellValue.Unwrap(row.NamedBy["Likely"]) as string;
            // The part of an account that a task's 140 most likely names is not held: a "given" one.
            NamedAccount account = likely == null ? null : countedAccounts.OnSide(record, "given", new string[] { field });
            if (account == null) { account = recordAccounts.InField(record, field); }
            if (account == null) { return null; }
            Attribution found = Definitive(new List<NamedAccount> { account }, row);
            if (likely != null) {
                found.Basis = "most likely";
                found.Note = likely;
            }
            // The Subject of a 4688 whose Target is set.
            if (field == "SubjectUserName" && Array.IndexOf(record.Kinds, "Security 4688") >= 0 && LogonIdOf(record, "TargetLogonId") != "0" && !creatorShown) {
                found.Caveats = new string[] { CreatorNotShown };
            }
            return found;
        }

        // Null where none is named.
        private Attribution ByActingAccounts(Row row, string putDownBy, bool isUnasked, bool isCarriedOut) {
            List<NamedAccount> accounts = new List<NamedAccount>();
            List<string> caveats = new List<string>();
            KeptRecord creator;
            foreach (ActingSource source in ActingSources(row, putDownBy, out creator)) {
                KeptRecord record = source.Record;
                if (isUnasked && record.EventId < 0) { continue; }
                // The one who asked for a logon acted in asking for it, never in what
                // the row shows: a logon beside an unlock names the computer's own.
                if (Array.Exists(record.Kinds, requesterKinds.Contains)) { continue; }
                string usedFrom = source.Via;
                KeptRecord usedRecord = record;
                if (Array.IndexOf(record.Kinds, "Security 4688") >= 0 && LogonIdOf(record, "TargetLogonId") != "0") {
                    // The Subject of a 4688 whose Target is set, or left out.
                    if (creator == null || !IsSubjectInCreatorSession(record, creator)) { continue; }
                    usedFrom = "creator";
                    usedRecord = creator;
                }
                NamedAccount account = recordAccounts.OnSide(record, "acting", source.OnlyFields);
                if (account == null || (isCarriedOut && IsWindowsOwn(account))) { continue; }
                accounts.Add(account);
                if (usedFrom != "" && usedRecord.Placement == "Outside") { caveats.Add("record: outside the date window, used for " + usedFrom); }
                if (usedFrom == "creator" && !creatorShown) { caveats.Add(CreatorNotShown); }
            }
            if (accounts.Count == 0) { return null; }
            Attribution found = Definitive(accounts, row);
            found.Caveats = caveats.ToArray();
            return found;
        }

        // The records that show the action, with all their fields, then those of the
        // cross-references, with what each brings; those of putDownBy alone, where given.
        // creator: the record of the process that started this one, which brings
        // nothing; null for none.
        private List<ActingSource> ActingSources(Row row, string putDownBy, out KeptRecord creator) {
            creator = null;
            List<ActingSource> sources = new List<ActingSource>();
            for (int i = 0; i < row.Records.Length; i++) {
                if (putDownBy == "" && IsFoundational(row, i)) { sources.Add(new ActingSource { Record = RowTimes.ReadRecord(row.Records[i]), Via = "" }); }
            }
            foreach (object item in row.CrossReferences) {
                IDictionary reference = PowerShellValue.ReadTable(item);
                KeptRecord record = RowTimes.ReadRecord(reference["Record"]);
                string via = PowerShellValue.ReadText(reference["Via"]);
                if (putDownBy != "" && via != putDownBy) { continue; }
                if (via == "creator") { creator = record; }
                sources.Add(new ActingSource { Record = record, OnlyFields = PowerShellValue.ReadTexts(reference["Brings"]), Via = via });
            }
            return sources;
        }

        private bool IsTaskChange(object reference) { return PowerShellValue.ReadText(PowerShellValue.ReadTable(reference)["Via"]) == taskChangeVia; }

        private static bool IsFoundational(Row row, int place) {
            return PowerShellValue.ReadText(PowerShellValue.ReadTable(row.Traces[place])["Part"]) == "foundational";
        }

        // Whether a 4688's Subject is in the logon session its creator ran in, by the
        // creator's own 4688: the Target's session where that is set, else the
        // Subject's. With the Target set, the Subject is the one who started the
        // process only so (inferred, from two lab runs on Windows 11 25H2). False
        // where either session is not shown.
        private static bool IsSubjectInCreatorSession(KeptRecord record, KeptRecord creator) {
            string session = LogonIdOf(creator, "TargetLogonId");
            if (session == "0") { session = LogonIdOf(creator, "SubjectLogonId"); }
            return session != null && session != "0" && session == LogonIdOf(record, "SubjectLogonId");
        }

        // LogonIdNumber's digits; null where the record leaves the field out, too.
        private static string LogonIdOf(KeptRecord record, string field) {
            object held;
            return record.Fields.TryGetValue(field, out held) ? LogonIdNumber.Of(PowerShellValue.ReadText(held)) : null;
        }

        // Whether the data of a foundational record of the row could not be read: the
        // tool gave an error in its place.
        private static bool HasUnreadData(Row row) {
            for (int i = 0; i < row.Records.Length; i++) {
                if (IsFoundational(row, i) && RowTimes.ReadRecord(row.Records[i]).Fields.ContainsKey("ProcessingErrorData/ErrorCode")) { return true; }
            }
            return false;
        }

        private static Attribution NotDetermined(string note) { return new Attribution { Basis = "not determined", Note = note }; }

        // accounts: one can stand several times. Two are one where they have one SID,
        // or one name in any case; each has the first name given for it. One whose
        // records give the SID alone has the name the run has for that at the row's
        // time.
        private Attribution Definitive(List<NamedAccount> accounts, Row row) {
            Dictionary<string, string> nameOfAccount = new Dictionary<string, string>(StringComparer.OrdinalIgnoreCase); // by SID
            foreach (NamedAccount account in accounts) {
                if (account.Name.Length > 0 && account.Sid.Length > 0 && !nameOfAccount.ContainsKey(account.Sid)) { nameOfAccount.Add(account.Sid, account.Name); }
            }
            HashSet<string> given = new HashSet<string>(StringComparer.OrdinalIgnoreCase);
            List<string> texts = new List<string>();
            foreach (NamedAccount account in accounts) {
                string text;
                if (!nameOfAccount.TryGetValue(account.Sid, out text)) { text = account.Name.Length > 0 ? account.Name : account.Sid; }
                text = nameOfSid.Find(text, row.OrderTicks) ?? text;
                if (given.Add(text)) { texts.Add(text); }
            }
            return new Attribution { Accounts = texts.ToArray(), Basis = "definitive" };
        }
    }
}
