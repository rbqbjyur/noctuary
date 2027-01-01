// SPDX-License-Identifier: 0BSD
// Copyright (C) 2026 by outis
//
// The one form of a domain account's name (ADR 0011). Windows writes one domain
// by its DNS name in some records and by its short name in others: each account
// of it is given as "CORP\anna", the short name in capitals. What ties the two
// names is the domain's part of an account's SID (S-1-5-21-a-b-c, inferred),
// never that the one begins as the other.
namespace Noctuary.Helpers {
    using System;
    using System.Collections;
    using System.Collections.Generic;
    using System.Threading;

    public sealed class AccountDomains {
        private sealed class Domain { public string Sid; public string DnsName; public string ShortName; }

        // The two fields of one kind of record that give one account's domain and SID.
        private sealed class Fields { public string Domain; public string Sid; }

        private const int RecordsBetweenChecks = 1000; // for a stop
        private const string RefusedLogonKind = "Security 4625"; // its account can be one that is not there
        private const string SystemSid = "S-1-5-18"; // with it stands the host's computer account, whose own SID is another

        private readonly Dictionary<string, Domain> domainOfSid = new Dictionary<string, Domain>(StringComparer.OrdinalIgnoreCase);
        private readonly Dictionary<string, Domain> domainOfName = new Dictionary<string, Domain>(StringComparer.OrdinalIgnoreCase); // by either name; null for a name that two SIDs have

        // hostDomain: the host fact of its domain (Get-HostDomainFact), or null; what
        // it says of the host's own domain goes before the records. hostName: the
        // examined host's. recordsByKind: $Run.RecordsByKind. fieldRoles: $FieldRoles
        // by RecordKind (Group-TableRow).
        public AccountDomains(IDictionary hostDomain, string hostName, IDictionary recordsByKind, IDictionary fieldRoles, CancellationToken stop) {
            if (hostDomain != null) {
                Tie(PowerShellValue.ReadText(hostDomain["Sid"]), PowerShellValue.ReadText(hostDomain["DnsName"]), PowerShellValue.ReadText(hostDomain["ShortName"]));
            }
            HashSet<string> notDomains = new HashSet<string>(StringComparer.OrdinalIgnoreCase) { "", "-", "MicrosoftAccount" };
            AddHostNames(notDomains, hostName);
            Dictionary<string, HashSet<string>> namesOfSid = ReadNames(recordsByKind, DetailTables.ReadFieldRoles(fieldRoles), notDomains, stop);
            foreach (KeyValuePair<string, HashSet<string>> given in namesOfSid) {
                List<string> dnsNames = new List<string>();
                List<string> shortNames = new List<string>();
                foreach (string name in given.Value) { if (!notDomains.Contains(name)) { (name.IndexOf('.') >= 0 ? dnsNames : shortNames).Add(name); } }
                if (dnsNames.Count == 1 && shortNames.Count == 1) { Tie(given.Key, dnsNames[0], shortNames[0]); }
            }
            // A tied name that stands beside another SID too, tied or not.
            foreach (KeyValuePair<string, HashSet<string>> given in namesOfSid) {
                foreach (string name in given.Value) {
                    Domain domain;
                    if (domainOfName.TryGetValue(name, out domain) && domain != null && !PowerShellValue.IsSameInAnyCase(domain.Sid, given.Key)) { domainOfName[name] = null; }
                }
            }
        }

        // The names that records give beside an account's SID, by the domain's part
        // of it. hostNames: takes the names of the hosts that wrote them.
        private static Dictionary<string, HashSet<string>> ReadNames(IDictionary recordsByKind, Dictionary<string, List<DetailTables.FieldRole>> fieldRoles,
                HashSet<string> hostNames, CancellationToken stop) {
            Dictionary<string, HashSet<string>> namesOfSid = new Dictionary<string, HashSet<string>>(StringComparer.OrdinalIgnoreCase);
            HashSet<string> computers = new HashSet<string>();
            foreach (KeyValuePair<string, List<DetailTables.FieldRole>> kind in fieldRoles) {
                if (kind.Key == RefusedLogonKind || !recordsByKind.Contains(kind.Key)) { continue; }
                // TargetDomainName goes with TargetUserSid or TargetSid, never with a
                // 4768's ServiceSid, which is on the same side.
                List<Fields> pairs = new List<Fields>();
                foreach (DetailTables.FieldRole domain in kind.Value) {
                    if (domain.Party != "account" || domain.Form != "domain" || !domain.Field.EndsWith("DomainName", StringComparison.Ordinal)) { continue; }
                    string start = domain.Field.Substring(0, domain.Field.Length - "DomainName".Length);
                    foreach (DetailTables.FieldRole sid in kind.Value) {
                        if (sid.Party == "account" && sid.Form == "SID" && (sid.Field == start + "UserSid" || sid.Field == start + "Sid")) { pairs.Add(new Fields { Domain = domain.Field, Sid = sid.Field }); }
                    }
                }
                if (pairs.Count == 0) { continue; }
                int number = 0;
                foreach (object item in (IList)PowerShellValue.Unwrap(recordsByKind[kind.Key])) {
                    if (number++ % RecordsBetweenChecks == 0) { stop.ThrowIfCancellationRequested(); }
                    KeptRecord record = RowTimes.ReadRecord(item);
                    string computer = ReadText(record, "Header/Computer");
                    if (computers.Add(computer)) { AddHostNames(hostNames, computer); }
                    foreach (Fields fields in pairs) {
                        string domainSid = DomainPartOf(ReadText(record, fields.Sid));
                        if (domainSid == null) { continue; }
                        HashSet<string> names;
                        if (!namesOfSid.TryGetValue(domainSid, out names)) { namesOfSid.Add(domainSid, names = new HashSet<string>(StringComparer.OrdinalIgnoreCase)); }
                        names.Add(ReadText(record, fields.Domain));
                    }
                }
            }
            return namesOfSid;
        }

        // A host's name as records give it for the domain of its own accounts: the
        // whole, up to its first dot, and the first 15 characters of that.
        private static void AddHostNames(HashSet<string> names, string computer) {
            if (string.IsNullOrEmpty(computer)) { return; }
            string name = computer.Split('.')[0];
            names.Add(computer);
            names.Add(name);
            if (name.Length > 15) { names.Add(name.Substring(0, 15)); }
        }

        private static string ReadText(KeptRecord record, string field) {
            object held;
            return record.Fields.TryGetValue(field, out held) ? PowerShellValue.Unwrap(held) as string ?? "" : "";
        }

        // Ties a domain's two names, unless its SID has them already.
        private void Tie(string sid, string dnsName, string shortName) {
            if (sid == "" || dnsName == "" || shortName == "" || domainOfSid.ContainsKey(sid)) { return; }
            Domain domain = new Domain { Sid = sid, DnsName = dnsName, ShortName = shortName.ToUpperInvariant() };
            domainOfSid.Add(sid, domain);
            foreach (string name in new HashSet<string>(StringComparer.OrdinalIgnoreCase) { dnsName, shortName }) {
                domainOfName[name] = domainOfName.ContainsKey(name) ? null : domain;
            }
        }

        // The domain's part of an account's SID, null for any other SID.
        private static string DomainPartOf(string sid) {
            return sid.StartsWith("S-1-5-21-", StringComparison.OrdinalIgnoreCase) && sid.Split('-').Length == 8 ? sid.Substring(0, sid.LastIndexOf('-')) : null;
        }

        // Whether accounts of a domain have the one form: not where its short name is
        // another domain's too, since two accounts would then stand under one name.
        private bool HasOneForm(Domain domain) {
            return domain != null && domainOfName[domain.ShortName] == domain;
        }

        // Each domain whose accounts have the one form, as run.log has it.
        public string[] Tied {
            get {
                List<string> texts = new List<string>();
                foreach (Domain domain in domainOfSid.Values) { if (HasOneForm(domain)) { texts.Add(domain.ShortName + " for " + domain.DnsName + " (" + domain.Sid + ")"); } }
                texts.Sort(StringComparer.Ordinal);
                return texts.ToArray();
            }
        }

        // An account's name in the one form; null where it has none and stays as the
        // record writes it: a refused logon's, one of a domain with no tie or with
        // the short name of another, or one whose SID is not of the domain that its record names. sid: "" for none.
        public string NameOf(KeptRecord record, string name, string domain, string sid) {
            return Array.IndexOf(record.Kinds, RefusedLogonKind) >= 0 ? null : NameOf(name, domain, sid);
        }

        private string NameOf(string name, string domain, string sid) {
            if (name == "" || domain == "") { return null; }
            Domain found;
            if (sid == "" || sid == SystemSid) {
                domainOfName.TryGetValue(domain, out found);
            } else {
                string domainSid = DomainPartOf(sid);
                if (domainSid == null || !domainOfSid.TryGetValue(domainSid, out found)) { return null; }
                if (!PowerShellValue.IsSameInAnyCase(domain, found.DnsName) && !PowerShellValue.IsSameInAnyCase(domain, found.ShortName)) { return null; }
            }
            return !HasOneForm(found) ? null : found.ShortName + "\\" + name;
        }

        // The same of a name written with its domain: "corp\anna", or "anna@CORP.EXAMPLE"
        // as Kerberos writes it. No refused logon has a field of one.
        public string NameOf(string qualifiedName, string sid) {
            int cut = qualifiedName.IndexOf('\\');
            if (cut >= 0) { return NameOf(qualifiedName.Substring(cut + 1), qualifiedName.Substring(0, cut), sid); }
            cut = qualifiedName.LastIndexOf('@');
            return cut < 0 ? null : NameOf(qualifiedName.Substring(0, cut), qualifiedName.Substring(cut + 1), sid);
        }

        // "corp.example\anna" for "CORP\anna": a name in the one form by its domain's
        // other name, null for any other name.
        public string ByDnsName(string name) {
            int cut = name.IndexOf('\\');
            Domain domain;
            if (cut < 0 || !domainOfName.TryGetValue(name.Substring(0, cut), out domain) || domain == null) { return null; }
            return string.Equals(name.Substring(0, cut), domain.ShortName, StringComparison.Ordinal) ? domain.DnsName + name.Substring(cut) : null;
        }
    }
}
