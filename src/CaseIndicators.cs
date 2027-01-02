// SPDX-License-Identifier: 0BSD
// Copyright (C) 2026 by outis
//
// The case indicators (ADR 0008) a row meets. A value is met where it equals,
// in any case, a value of one of the row's records, of one taken in from a row
// that folded into it, or one a cross-reference brings; the part of such a value
// after its last \ or /; the host of one that is a web address, its port and a
// user's name before it left out, or a domain that host's name lies in; a domain
// that the name lies in which a field known to hold a host's name has; the
// address of one of a field that holds an address and a port; the name of an
// account a record gives by its SID alone, or that name's last part; or an
// account a definitive attribution gives the row, or its last part.
// A domain account so named is tested by its domain's DNS name too.
namespace Noctuary.Helpers {
    using System;
    using System.Collections;
    using System.Collections.Generic;
    using System.Text.RegularExpressions;
    using System.Threading;

    public sealed class CaseIndicators {
        private const int RowsBetweenChecks = 1000; // for a stop
        private static readonly char[] separators = new char[] { '\\', '/' };

        private readonly string[] values; // each once, in the file's order
        private readonly Dictionary<string, int> placeOf; // a value in any case to its place in values
        private readonly object[] matches; // in that order, the one RowMatch each value gives a row
        private readonly IDictionary rowsOf;
        private readonly IDictionary attemptsOf;
        private readonly Dictionary<string, List<string>> addressAndPortFields; // by kind of record
        private readonly Dictionary<string, List<string>> hostNameFields; // by kind of record
        private readonly Regex addressAndPort; // as HostNaming.cs reads it
        private readonly Regex webAddress; // its host; one that Edge was opened with has a scheme of Edge's before it
        private readonly Dictionary<string, List<string>> loneSidFields = new Dictionary<string, List<string>>(); // by kind of record
        private AccountDomains domains; // null where a name has one form alone
        private AccountNames nameOfSid; // null where only the SID itself is tested

        // set: New-CaseIndicatorSet's, whose Rows and Attempts are counted here.
        // fieldRoles: $FieldRoles by RecordKind (Group-TableRow). patternTimeLimit:
        // in milliseconds.
        public CaseIndicators(IDictionary set, IDictionary fieldRoles, int patternTimeLimit) {
            values = PowerShellValue.ReadTexts(set["List"]);
            placeOf = (Dictionary<string, int>)PowerShellValue.Unwrap(set["Places"]);
            matches = PowerShellValue.ReadList(set["Matches"]);
            rowsOf = PowerShellValue.ReadTable(set["Rows"]);
            attemptsOf = PowerShellValue.ReadTable(set["Attempts"]);
            addressAndPortFields = DetailTables.ReadGroups(fieldRoles, delegate(IDictionary role) {
                return PowerShellValue.ReadText(role["Form"]) == "address and port" ? PowerShellValue.ReadText(role["Field"]) : null;
            });
            hostNameFields = DetailTables.ReadGroups(fieldRoles, delegate(IDictionary role) {
                return PowerShellValue.ReadText(role["Party"]) == "host" && PowerShellValue.ReadText(role["Form"]) == "name" ? PowerShellValue.ReadText(role["Field"]) : null;
            });
            addressAndPort = new Regex(@"^([0-9]{1,3}(?:\.[0-9]{1,3}){3}):[0-9]+\z", RegexOptions.CultureInvariant, TimeSpan.FromMilliseconds(patternTimeLimit));
            webAddress = new Regex(@"^(?:microsoft-edge:)?https?://(?:[^/?#\\\s]*@)?([^/?#\\:@\s]+)", RegexOptions.CultureInvariant | RegexOptions.IgnoreCase, TimeSpan.FromMilliseconds(patternTimeLimit));
        }

        // Has a record that gives an account by its SID alone tested by the account's
        // name too, the one its row shows. fields: Get-LoneSidField's.
        public void TestNamesOfSids(AccountNames names, IEnumerable<string> fields) {
            nameOfSid = names;
            foreach (string field in fields) {
                string[] parts = field.Split('\n');
                List<string> ofKind;
                if (!loneSidFields.TryGetValue(parts[0], out ofKind)) { loneSidFields.Add(parts[0], ofKind = new List<string>()); }
                ofKind.Add(parts[1]);
            }
        }

        // Has an account whose name is in the one form tested by its domain's DNS name too.
        public void TestDnsNames(AccountDomains accountDomains) { domains = accountDomains; }

        private void AddAccount(List<string> texts, string name) {
            texts.Add(name);
            string byDnsName = domains == null ? null : domains.ByDnsName(name);
            if (byDnsName != null) { texts.Add(byDnsName); }
        }

        // Has a field that no role names read as one that holds a host's name.
        public void ReadHostName(string recordKind, string field) {
            List<string> ofKind;
            if (!hostNameFields.TryGetValue(recordKind, out ofKind)) { hostNameFields.Add(recordKind, ofKind = new List<string>()); }
            ofKind.Add(field);
        }

        // Puts on each row, after its matches, those of the case indicators it
        // meets, in the file's order, and counts the rows and the attempts they
        // stand for. meetings: as RowIndicators.Of's.
        public void GiveToAll(IList rows, List<object> meetings, CancellationToken stop) {
            int[] rowCounts = new int[values.Length];
            int[] attemptCounts = new int[values.Length];
            for (int i = 0; i < rows.Count; i++) {
                if (i % RowsBetweenChecks == 0) { stop.ThrowIfCancellationRequested(); }
                foreach (KeyValuePair<int, int> met in GiveTo(IndicatorTester.ReadRow(rows[i]), meetings)) {
                    rowCounts[met.Key]++;
                    attemptCounts[met.Key] += met.Value;
                }
            }
            for (int i = 0; i < values.Length; i++) {
                rowsOf[values[i]] = rowCounts[i];
                attemptsOf[values[i]] = attemptCounts[i];
            }
        }

        // The same for one row, not counted: the place of each value it meets, and
        // how many attempts meet it, 1 on a row that is not of several.
        public List<KeyValuePair<int, int>> GiveTo(Row row, List<object> meetings) {
            List<KeyValuePair<int, int>> met = new List<KeyValuePair<int, int>>();
            List<int> attemptOf; // the attempt each source is of, -1 for all of them
            foreach (KeyValuePair<int, SortedSet<int>> value in SourcesMeeting(TextsOf(row, out attemptOf))) {
                int number = 1;
                if (row.Attempts != null) {
                    int[] attempts = AttemptsOf(value.Value, attemptOf, row.Records.Length);
                    meetings.Add(new MeetingAttempts { Attempts = row.Attempts, Match = "case indicator: " + values[value.Key], Places = attempts });
                    number = attempts.Length;
                }
                met.Add(new KeyValuePair<int, int>(value.Key, number));
            }
            if (met.Count == 0) { return met; }
            object[] together = new object[row.Matches.Length + met.Count];
            Array.Copy(row.Matches, together, row.Matches.Length);
            for (int i = 0; i < met.Count; i++) { together[row.Matches.Length + i] = matches[met[i].Key]; }
            row.Matches = together;
            return met;
        }

        // The values, in the file's order, that some texts of no row meet: what the
        // step 'testing the case indicators on the programs' has of one.
        public string[] ValuesMetBy(string[] texts) {
            List<string> met = new List<string>();
            foreach (int place in SourcesMeeting(new List<List<string>> { new List<string>(texts) }).Keys) { met.Add(values[place]); }
            return met.ToArray();
        }

        // Every value the row is tested by, a list a source: its records, those of
        // its cross-references, then its accounts.
        private List<List<string>> TextsOf(Row row, out List<int> attemptOf) {
            List<List<string>> sources = new List<List<string>>();
            attemptOf = new List<int>();
            for (int i = 0; i < row.Records.Length; i++) {
                sources.Add(TextsOf(RowTimes.ReadRecord(row.Records[i]), null, row.OrderTicks));
                attemptOf.Add(i);
            }
            foreach (object item in row.CrossReferences) {
                IDictionary reference = PowerShellValue.ReadTable(item);
                bool isTakenIn = PowerShellValue.ReadFlag(reference["TakenIn"]);
                // A use that a task's run took is read whole, as on its own row.
                bool isWhole = isTakenIn || reference["AsOwnRow"] != null;
                sources.Add(TextsOf(RowTimes.ReadRecord(reference["Record"]), isWhole ? null : PowerShellValue.ReadTexts(reference["Brings"]), row.OrderTicks));
                attemptOf.Add(isTakenIn && row.Attempts != null ? (int)PowerShellValue.ReadNumber(reference["Attempt"]) : -1);
            }
            if (row.AttributionBasis == "definitive" || row.AttributionBasis == "most likely") {
                List<string> accounts = new List<string>();
                foreach (string account in row.Accounts) { AddAccount(accounts, account); }
                sources.Add(accounts);
                attemptOf.Add(-1);
            }
            return sources;
        }

        // brings: the fields a cross-reference takes from the record, null for all.
        // rowTicks: the row's place in time, for an account's name at it.
        private List<string> TextsOf(KeptRecord record, string[] brings, long rowTicks) {
            List<string> texts = new List<string>();
            foreach (KeyValuePair<string, object> field in record.Fields) {
                // The host that wrote the record is no value of the action's.
                if (brings == null ? field.Key != "Header/Computer" : Array.IndexOf(brings, field.Key) >= 0) { texts.AddRange(PowerShellValue.ReadTexts(field.Value)); }
            }
            foreach (string kind in record.Kinds) {
                List<string> fields;
                if (loneSidFields.TryGetValue(kind, out fields)) {
                    foreach (string field in fields) {
                        object held;
                        if ((brings != null && Array.IndexOf(brings, field) < 0) || !record.Fields.TryGetValue(field, out held)) { continue; }
                        foreach (string sid in PowerShellValue.ReadTexts(held)) {
                            string name = nameOfSid.Find(sid, rowTicks);
                            if (name != null) { AddAccount(texts, name); }
                        }
                    }
                }
                if (hostNameFields.TryGetValue(kind, out fields)) {
                    foreach (string field in fields) {
                        object held;
                        if ((brings != null && Array.IndexOf(brings, field) < 0) || !record.Fields.TryGetValue(field, out held)) { continue; }
                        foreach (string name in PowerShellValue.ReadTexts(held)) { texts.AddRange(DomainsOf(name)); }
                    }
                }
                if (!addressAndPortFields.TryGetValue(kind, out fields)) { continue; }
                foreach (string field in fields) {
                    object held;
                    if ((brings != null && Array.IndexOf(brings, field) < 0) || !record.Fields.TryGetValue(field, out held)) { continue; }
                    foreach (string value in PowerShellValue.ReadTexts(held)) {
                        Match address = addressAndPort.Match(value);
                        if (address.Success) { texts.Add(address.Groups[1].Value); }
                    }
                }
            }
            return texts;
        }

        // A value's place to the sources that meet it.
        private SortedDictionary<int, SortedSet<int>> SourcesMeeting(List<List<string>> sources) {
            SortedDictionary<int, SortedSet<int>> meeting = new SortedDictionary<int, SortedSet<int>>();
            for (int i = 0; i < sources.Count; i++) {
                foreach (string text in sources[i]) {
                    AddSource(meeting, text, i);
                    int cut = text.LastIndexOfAny(separators);
                    if (cut >= 0) { AddSource(meeting, text.Substring(cut + 1), i); }
                    Match address = webAddress.Match(text);
                    if (!address.Success) { continue; }
                    string host = address.Groups[1].Value;
                    AddSource(meeting, host, i);
                    foreach (string domain in DomainsOf(host)) { AddSource(meeting, domain, i); }
                }
            }
            return meeting;
        }

        // Each domain of two labels or more that a host's name lies in; an IPv4
        // address, whose last label begins with a digit, lies in none.
        private static List<string> DomainsOf(string host) {
            List<string> found = new List<string>();
            int last = host.LastIndexOf('.');
            if (last < 0 || (last < host.Length - 1 && char.IsDigit(host[last + 1]))) { return found; }
            for (int dot = host.IndexOf('.'); dot < last; dot = host.IndexOf('.', dot + 1)) { found.Add(host.Substring(dot + 1)); }
            return found;
        }

        private void AddSource(SortedDictionary<int, SortedSet<int>> meeting, string text, int source) {
            int place;
            if (!placeOf.TryGetValue(text, out place)) { return; }
            SortedSet<int> sources;
            if (!meeting.TryGetValue(place, out sources)) { meeting.Add(place, sources = new SortedSet<int>()); }
            sources.Add(source);
        }

        // The attempts the sources are of, the lowest first: all, for what is not of
        // one attempt's record, its own or taken in.
        private static int[] AttemptsOf(SortedSet<int> sources, List<int> attemptOf, int attemptCount) {
            SortedSet<int> attempts = new SortedSet<int>();
            foreach (int source in sources) {
                if (attemptOf[source] >= 0) { attempts.Add(attemptOf[source]); continue; }
                for (int i = 0; i < attemptCount; i++) { attempts.Add(i); }
            }
            return new List<int>(attempts).ToArray();
        }
    }
}
