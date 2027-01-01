// SPDX-License-Identifier: 0BSD
// Copyright (C) 2026 by outis
//
// The logon sessions of a run (Get-LogonSession and Invoke-LogonSession,
// modules\Rows\LogonSessions.ps1): one for each logon ID of a 4624 in one boot
// span, so a linked pair is two, each the other's Twin; and one, with no known
// start, for a logon ID that only an end or a change of state names. A record
// in no established boot span is one of its own, with no Twin, and with no End
// unless it is itself an end. Which end is a logon's own is Find-PairedRecord's:
// PowerShell calls it between Read and GiveEnds.
namespace Noctuary.Helpers {
    using System;
    using System.Collections;
    using System.Collections.Generic;
    using System.Globalization;
    using System.Threading;

    public sealed class LogonSessionFinder {
        // A kind of record that names a logon session: the field of its logon ID,
        // of its account's name, domain and SID (null for none), and whether it
        // ends one.
        private sealed class Naming { public string Kind; public string Id; public string Name; public string Domain; public string Sid; public bool Ends; }

        private const int ItemsBetweenChecks = 1000; // for a stop, and for the count
        private const string LogonKind = "Security 4624";
        private const string LogoffKind = "Security 4634";
        private const string AskedLogoffKind = "Security 4647";

        // The logon first.
        private static readonly Naming[] namings = {
            NameTarget(LogonKind, false), NameTarget(AskedLogoffKind, true), NameTarget(LogoffKind, true),
            NameTarget("Security 4800", false), NameTarget("Security 4801", false),
            NameReconnected("Security 4778"), NameReconnected("Security 4779")
        };
        private static readonly Naming endNaming = NameTarget(LogoffKind, true); // a 4647's fields are the same
        // A logon tied to one of these has a logon ID of its own that opens no
        // logon session, whatever record names it later (inferred: each seen to
        // end within a second).
        private static readonly string[] actionsWithSuchLogon = { "session unlocked", "remote desktop session reconnected", "console session switched back to" };

        // Each logon's 4624, and every record that ends a session, for the pairing.
        public readonly List<object> Logons = new List<object>();
        public readonly List<object> Ends = new List<object>();

        private readonly HashSet<string> noSessionIds = new HashSet<string>(); // as numbers
        private readonly Dictionary<string, LogonSession> sessionOfKey = new Dictionary<string, LogonSession>(); // by KeyOf
        private readonly Dictionary<string, string> linkedKeys = new Dictionary<string, string>(); // a logon's key to that of the one its 4624 links to
        private readonly List<LogonSession> logonSessions = new List<LogonSession>(); // each of Logons', in their order
        private readonly List<LogonSession> withNoStart = new List<LogonSession>();
        private readonly AccountDomains domains; // null where names stay as the records write them

        // identifierValues: $IdentifierValues by Identifier (Group-TableRow), of
        // which a logon ID's name no one logon session: none (0x0), or one that
        // comes back at each boot (0x3e4, 0x3e5, 0x3e7; inferred). domains:
        // $Run.AccountDomains, or null.
        public LogonSessionFinder(IDictionary identifierValues, AccountDomains domains) {
            this.domains = domains;
            foreach (object row in PowerShellValue.ReadList(identifierValues["logon ID"])) {
                noSessionIds.Add(LogonIdNumber.Of(PowerShellValue.ReadText(((IDictionary)row)["Value"])));
            }
        }

        private static Naming NameTarget(string kind, bool ends) {
            return new Naming { Kind = kind, Id = "TargetLogonId", Name = "TargetUserName", Domain = "TargetDomainName", Sid = "TargetUserSid", Ends = ends };
        }

        private static Naming NameReconnected(string kind) {
            return new Naming { Kind = kind, Id = "LogonID", Name = "AccountName", Domain = "AccountDomain" };
        }

        // What the records of one logon session share: '<boot span>|<logon ID>',
        // the ID as a number. Where no boot span is established a logon ID ties
        // nothing, so the record's Id goes on it and no other record has the key.
        public static string KeyOf(KeptRecord record, string id) {
            string key = KeyOf(record.BootSpan, id);
            return record.BootSpan < 0 ? key + "|" + record.Id.ToString(CultureInfo.InvariantCulture) : key;
        }

        // That of a session, or of a record whose boot span is established.
        internal static string KeyOf(int bootSpan, string id) { return bootSpan.ToString(CultureInfo.InvariantCulture) + "|" + id; }

        // Those of the rows the date window took out that are a logon's, or that
        // a logon's record folded into. rowsOutside: $Run.RowsOutside.
        public static List<object> LogonRowsOf(IList rowsOutside, CancellationToken stop) {
            List<object> ofLogons = new List<object>();
            for (int n = 0; n < rowsOutside.Count; n++) {
                if (n % ItemsBetweenChecks == 0) { stop.ThrowIfCancellationRequested(); }
                Dictionary<int, object> rowOfLogon = new Dictionary<int, object>();
                AddRowOfLogon(rowOfLogon, (Row)PowerShellValue.Unwrap(rowsOutside[n]));
                if (rowOfLogon.Count > 0) { ofLogons.Add(rowsOutside[n]); }
            }
            return ofLogons;
        }

        private static bool ShowsLogon(KeptRecord record, object trace) {
            return Array.IndexOf(record.Kinds, LogonKind) >= 0 && RowTimes.ReadTrace(trace, "Part") == "foundational";
        }

        // Names the hosts of those rows, for their sessions alone.
        public static void NameHosts(IEnumerable<object> rows, HostNaming hostNaming, CancellationToken stop) {
            foreach (object given in StopChecks.Each(rows, stop)) {
                Row row = (Row)PowerShellValue.Unwrap(given);
                NamedHosts named = hostNaming.Of(row);
                row.ExaminedSide = named.ExaminedSide;
                row.OtherSide = named.OtherSide;
            }
        }

        // A 4624's Id to the row of its logon: the one it shows an action in alone,
        // or that such a row folded into, not one it only adds to (an unlock). The
        // Ids of other records that folded into a row are in it too, never asked for.
        // rows: $Run.Rows, which win over outside: those of LogonRowsOf. counts:
        // the rows done and their number.
        public static Dictionary<int, object> RowsOfLogons(IList rows, IList outside, long[] counts, CancellationToken stop) {
            counts[1] = rows.Count + outside.Count;
            Dictionary<int, object> rowOfLogon = new Dictionary<int, object>();
            int done = 0;
            foreach (IList list in new IList[] { outside, rows }) {
                foreach (object given in list) {
                    AddRowOfLogon(rowOfLogon, (Row)PowerShellValue.Unwrap(given));
                    done++;
                    if (done % ItemsBetweenChecks == 0) {
                        Interlocked.Add(ref counts[0], ItemsBetweenChecks);
                        stop.ThrowIfCancellationRequested();
                    }
                }
            }
            Interlocked.Add(ref counts[0], done % ItemsBetweenChecks);
            return rowOfLogon;
        }

        private static void AddRowOfLogon(Dictionary<int, object> rowOfLogon, Row row) {
            for (int i = 0; i < row.Records.Length; i++) {
                KeptRecord record = RowTimes.ReadRecord(row.Records[i]);
                if (ShowsLogon(record, row.Traces[i])) { rowOfLogon[record.Id] = row; }
            }
            foreach (object given in row.CrossReferences) {
                IDictionary reference = PowerShellValue.ReadTable(given);
                if (!PowerShellValue.ReadFlag(reference["TakenIn"])) { continue; }
                KeptRecord record = RowTimes.ReadRecord(reference["Record"]);
                if (!rowOfLogon.ContainsKey(record.Id)) { rowOfLogon.Add(record.Id, row); }
            }
        }

        // Makes the sessions of the records, all but which end is a logon's own.
        // recordsByKind: $Run.RecordsByKind, each kind's in the clock's order.
        public void Read(Dictionary<string, List<object>> recordsByKind, Dictionary<string, List<object>> occurrences, CancellationToken stop) {
            HashSet<string> barredKeys = FindBarredKeys(occurrences, stop);
            foreach (Naming naming in namings) {
                List<object> records;
                if (!recordsByKind.TryGetValue(naming.Kind, out records)) { continue; }
                for (int i = 0; i < records.Count; i++) {
                    if (i % ItemsBetweenChecks == 0) { stop.ThrowIfCancellationRequested(); }
                    AddRecord(RowTimes.ReadRecord(records[i]), naming, barredKeys);
                }
            }
            // A linked pair: each 4624's linked logon ID is the other's logon ID, in
            // one boot (inferred).
            foreach (KeyValuePair<string, string> link in StopChecks.Each(linkedKeys, stop)) {
                string back;
                if (linkedKeys.TryGetValue(link.Value, out back) && back == link.Key) { sessionOfKey[link.Key].Twin = sessionOfKey[link.Value]; }
            }
        }

        private static HashSet<string> FindBarredKeys(Dictionary<string, List<object>> occurrences, CancellationToken stop) {
            HashSet<string> barredKeys = new HashSet<string>();
            foreach (string action in actionsWithSuchLogon) {
                List<object> ofAction;
                if (!occurrences.TryGetValue(action, out ofAction)) { continue; }
                foreach (object occurrence in StopChecks.Each(ofAction, stop)) {
                    foreach (object given in ((Occurrence)PowerShellValue.Unwrap(occurrence)).Records) {
                        KeptRecord record = RowTimes.ReadRecord(given);
                        object id;
                        if (Array.IndexOf(record.Kinds, LogonKind) < 0 || !record.Fields.TryGetValue("TargetLogonId", out id)) { continue; }
                        barredKeys.Add(KeyOf(record, LogonIdNumber.Of(PowerShellValue.ReadText(id))));
                    }
                }
            }
            return barredKeys;
        }

        private void AddRecord(KeptRecord record, Naming naming, HashSet<string> barredKeys) {
            object writtenId;
            if (!record.Fields.TryGetValue(naming.Id, out writtenId)) { return; }
            string id = LogonIdNumber.Of(PowerShellValue.ReadText(writtenId));
            if (id == null || noSessionIds.Contains(id)) { return; }
            if (naming.Ends) { Ends.Add(record); }
            string key = KeyOf(record, id);
            if (barredKeys.Contains(key)) { return; }
            LogonSession session;
            if (!sessionOfKey.TryGetValue(key, out session)) {
                session = new LogonSession { LogonId = PowerShellValue.ReadText(writtenId), BootSpan = record.BootSpan };
                sessionOfKey.Add(key, session);
                if (naming.Kind == LogonKind) { OpenWithLogon(session, key, record); } else { withNoStart.Add(session); }
            } else if (session.Logon != null && record.OrderTicks < session.Logon.OrderTicks) {
                // A second 4624 of one logon ID in one span is the same logon. A
                // record before the logon is not its session's.
                return;
            }

            string logonType = ReadOneText(record, "LogonType");
            string sid = naming.Sid == null ? null : ReadOneText(record, naming.Sid);
            if (session.Logon == null) {
                // With no known start, its end is the first that names it; a
                // logon's own is paired. Its logon type is its 4634's: no other
                // record that names a logon session gives one.
                if (naming.Ends && (session.End == null || record.OrderTicks < session.End.OrderTicks)) { session.End = record; }
                if (session.LogonType.Length == 0 && logonType != null) { session.LogonType = logonType; }
            } else if (naming.Kind == LogoffKind && GivesOtherType(session, logonType, sid)) {
                session.LogoffsOfOtherType.Add(record.Id);
            }
            // The SID, alone: of the first of its records read that gives one.
            if (session.Sid.Length == 0 && sid != null) { session.Sid = sid; }
            if (session.Account.Length == 0) { session.Account = ReadAccount(record, naming); }
        }

        private void OpenWithLogon(LogonSession session, string key, KeptRecord logon) {
            session.Logon = logon;
            session.LogonType = ReadOneText(logon, "LogonType") ?? "";
            logonSessions.Add(session);
            Logons.Add(logon);
            object linkedId;
            if (logon.BootSpan >= 0 && logon.Fields.TryGetValue("TargetLinkedLogonId", out linkedId)) {
                linkedKeys.Add(key, KeyOf(logon, LogonIdNumber.Of(PowerShellValue.ReadText(linkedId))));
            }
        }

        // Windows can write another logon type at the logoff than at the logon.
        private static bool GivesOtherType(LogonSession session, string logonType, string sid) {
            if (session.LogonType.Length == 0 || string.IsNullOrEmpty(logonType) || logonType == session.LogonType || string.IsNullOrEmpty(sid)) { return false; }
            return sid == ReadOneText(session.Logon, "TargetUserSid");
        }

        // The account a record names, in the one form of a domain account's name, ""
        // for none. "-" is taken for no name and no
        // domain in every one of these fields, though what it means is held for
        // some of them only; the value itself stays in Details. A name or a domain
        // the event repeats names no account.
        private string ReadAccount(KeptRecord record, Naming naming) {
            string name = ReadOneText(record, naming.Name);
            string domain = record.Fields.ContainsKey(naming.Domain) ? ReadOneText(record, naming.Domain) : "";
            if (string.IsNullOrEmpty(name) || name == "-" || domain == null) { return ""; }
            if (domain.Length == 0 || domain == "-") { return name; }
            string sid = naming.Sid == null ? "" : ReadOneText(record, naming.Sid) ?? "";
            return (domains == null ? null : domains.NameOf(record, name, domain, sid)) ?? domain + "\\" + name;
        }

        // A field's text; null where the record left it out or repeats it.
        private static string ReadOneText(KeptRecord record, string field) {
            object held;
            return record.Fields.TryGetValue(field, out held) ? PowerShellValue.Unwrap(held) as string : null;
        }

        // Gives each logon its end: the nearest following 4647 or 4634 of its logon
        // ID in its boot span (inferred for the 4647, reported for the 4634); not
        // every logon has one. partners, undetermined: Find-PairedRecord's for
        // Logons.
        public void GiveEnds(object[] partners, bool[] undetermined, CancellationToken stop) {
            for (int i = 0; i < logonSessions.Count; i++) {
                if (i % ItemsBetweenChecks == 0) { stop.ThrowIfCancellationRequested(); }
                object[] paired = PowerShellValue.ReadList(partners[i]);
                if (paired.Length > 0) { logonSessions[i].End = (KeptRecord)paired[0]; } else { logonSessions[i].EndNotTold = undetermined[i]; }
            }
            // A 4647 ends both sessions of a linked pair, a 4634 the one it names.
            foreach (LogonSession session in StopChecks.Each(logonSessions, stop)) {
                KeptRecord end = session.End;
                LogonSession twin = session.Twin;
                if (end == null || twin == null || Array.IndexOf(end.Kinds, AskedLogoffKind) < 0) { continue; }
                if (twin.End == null || end.OrderTicks < twin.End.OrderTicks) { twin.End = end; }
            }
        }

        // Gives each logon's session the name its account has on this host. A 4624
        // can write another one, by how the account logged on: a Microsoft account's
        // address, a domain by its DNS name where nothing ties that to the short one.
        // The record of the session's end writes the one that the host's other records have, so that is taken; for a session
        // with no such record, the one that the last session before it with the same
        // SID and the same name in its 4624 ended with, else the first after it.
        private void GiveNamesOnHost(CancellationToken stop) {
            Dictionary<string, string> lastOf = new Dictionary<string, string>(StringComparer.OrdinalIgnoreCase); // by SID and the 4624's name
            Dictionary<string, string> firstOf = new Dictionary<string, string>(StringComparer.OrdinalIgnoreCase);
            List<LogonSession> beforeAny = new List<LogonSession>();
            foreach (LogonSession session in StopChecks.Each(logonSessions, stop)) {
                if (session.Account.Length == 0 || session.Sid.Length == 0) { continue; }
                string key = session.Sid + "\n" + session.Account;
                string name = "";
                object endSid;
                if (session.End != null && session.End.Fields.TryGetValue(endNaming.Sid, out endSid) &&
                        string.Equals(PowerShellValue.Unwrap(endSid) as string, session.Sid, StringComparison.OrdinalIgnoreCase)) {
                    name = ReadAccount(session.End, endNaming);
                }
                if (name.Length > 0) {
                    lastOf[key] = name;
                    if (!firstOf.ContainsKey(key)) { firstOf.Add(key, name); }
                } else if (!lastOf.TryGetValue(key, out name)) { beforeAny.Add(session); continue; }
                Rename(session, name);
            }
            foreach (LogonSession session in beforeAny) {
                string name;
                if (firstOf.TryGetValue(session.Sid + "\n" + session.Account, out name)) { Rename(session, name); }
            }
        }

        private static void Rename(LogonSession session, string name) {
            if (string.Equals(session.Account, name, StringComparison.OrdinalIgnoreCase)) { return; }
            session.LogonAccount = session.Account;
            session.Account = name;
        }

        // The sessions, by StartTicks: those with no known start first, the logons'
        // in the clock's order. rowOfLogon: RowsOfLogons'.
        public List<object> Finish(Dictionary<int, object> rowOfLogon, CancellationToken stop) {
            GiveNamesOnHost(stop);
            foreach (LogonSession session in StopChecks.Each(logonSessions, stop)) {
                session.StartTicks = session.Logon.OrderTicks;
                session.StartKnown = session.StartTicks >= 0;
                object row;
                if (!rowOfLogon.TryGetValue(session.Logon.Id, out row)) { continue; }
                session.LogonRow = (Row)PowerShellValue.Unwrap(row);
                if (session.LogonRow.ExaminedSide == "destination") { session.SourceHost = session.LogonRow.OtherSide; }
            }
            List<object> sessions = new List<object>(withNoStart.Count + logonSessions.Count);
            sessions.AddRange(withNoStart);
            sessions.AddRange(logonSessions);
            foreach (LogonSession session in StopChecks.Each(sessions, stop)) {
                if (session.End == null) { continue; }
                session.EndNotTold = false;
                session.EndTicks = session.End.OrderTicks;
                session.EndKnown = session.EndTicks >= 0;
            }
            return sessions;
        }
    }
}
