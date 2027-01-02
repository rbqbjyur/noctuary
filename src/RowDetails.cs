// SPDX-License-Identifier: 0BSD
// Copyright (C) 2026 by outis
//
// A row's Details (ADR 0011), the most telling first, each of a field's values
// once.
namespace Noctuary.Helpers {
    using System;
    using System.Collections;
    using System.Collections.Generic;
    using System.Globalization;

    public sealed class RowDetails {
        internal const string PayloadLabel = "EvtxECmd Payload "; // a time label: this, then the field's name

        // The entries found so far, and what each name has given.
        private sealed class DetailList {
            public readonly List<Detail> Entries = new List<Detail>();
            private readonly HashSet<string> said = new HashSet<string>();

            // Whether it is new; from here on that name has given that value.
            public bool Say(string name, string value) { return said.Add(name + "\n" + value); }

            public bool HasSaid(string name, string value) { return said.Contains(name + "\n" + value); }

            // An entry, unless that name has given that value already.
            public void Add(string name, string value, string recordKind) { Add(name, value, recordKind, ""); }

            // One through a cross-reference has its tie in the label.
            public void Add(string name, string value, string recordKind, string via) {
                if (!Say(name, value)) { return; }
                string label = via.Length == 0 ? name : name + " (via " + via + ")";
                Entries.Add(new Detail { Label = label, Value = value, Via = via, Field = name, RecordKind = recordKind });
            }
        }

        // The account that one record's fields of one side give.
        private sealed class Party {
            public bool IsQualified; // its name has its domain with it
            public string DomainField; // the field that names its domain: that of its name where that is qualified; null for none
            public bool IsRepeated; // a field of it is written more than once: it names no one account
            public readonly List<string> Names = new List<string>();
            public readonly List<string> Domains = new List<string>();
            public readonly List<string> Sids = new List<string>();
        }

        private const string OtherFormLabel = "Account in the record";

        private readonly DetailTables tables;
        private readonly ExaminedHost examinedHost;
        private readonly LeadingValues leadingValues;
        private readonly DetailLabels labels;
        private readonly Dictionary<string, KindFacts> factsOfKinds = new Dictionary<string, KindFacts>();

        public RowDetails(DetailTables tables, ExaminedHost examinedHost) {
            this.tables = tables;
            this.examinedHost = examinedHost;
            leadingValues = new LeadingValues(tables, FactsOf);
            labels = new DetailLabels(tables);
        }

        private KindFacts FactsOf(KeptRecord record) {
            string key = record.Kinds.Length == 1 ? record.Kinds[0] : string.Join("\n", record.Kinds);
            KindFacts facts;
            if (!factsOfKinds.TryGetValue(key, out facts)) {
                facts = new KindFacts(tables, record.Kinds);
                factsOfKinds.Add(key, facts);
            }
            return facts;
        }

        // What the outputs write as Details. shown: the row as they speak of it
        // (Get-ShownRow), the same object but for a row of several actions, of
        // several files, or of a report of a wake that gives no time of the
        // sleep. Of one of several attempts: how many there were, and in the date
        // window, the first and the last, what all share, then the fields that are
        // not the same in every one. Of several actions alike the same, in the words
        // of their kind, of logons with the longest session, and with the part of
        // their text that the kind names. Of a password spray, after the times, the
        // accounts tried and let in. Of a logon that got in after refused ones:
        // those, at the end; so too the errors of a PowerShell engine.
        public List<Detail> Of(Row row, Row shown) {
            List<Detail> details = OfRecords(shown);
            if (row.RefusedBefore != null) { AddRefused(details, row.RefusedBefore); }
            if (row.EngineErrors != null) { AddEngineErrors(details, row.EngineErrors); }
            Hashtable run = AttemptRunRow.RunOf(row);
            if (run == null) { return details; }
            string one = "attempt", several = "attempts";
            string textPart = "";
            bool haveSessions = false;
            if (row.Repeats != null) {
                IDictionary words = PowerShellValue.ReadTable(run["Kind"]);
                one = PowerShellValue.ReadText(words["One"]);
                several = PowerShellValue.ReadText(words["Several"]);
                textPart = PowerShellValue.ReadText(words["TextPart"]);
                haveSessions = PowerShellValue.ReadText(words["EndedVia"]).Length > 0;
            }
            List<Detail> all = new List<Detail>();
            KeptRecord shared = (KeptRecord)PowerShellValue.Unwrap(run["Shared"]);
            string kind = shared.Kinds[0];
            IDictionary last = PowerShellValue.ReadTable(run["Last"]);
            string number = OutputText.OfCount(PowerShellValue.ReadNumber(run["Count"]));
            string inWindow = AttemptRunRow.TellInWindow(row);
            if (inWindow.Length > 0) { number += " (" + inWindow + ")"; }
            all.Add(new Detail { Label = char.ToUpperInvariant(several[0]) + several.Substring(1), Value = number, RecordKind = kind });
            all.Add(DescribeAttempt("First " + one, row.Time.Value, row.TimeKnownUtc, kind));
            all.Add(DescribeAttempt("Last " + one, ReadTime(last), PowerShellValue.ReadFlag(last["KnownUtc"]), kind));
            if (run["Spray"] != null) { AddSpray(all, PowerShellValue.ReadTable(run["Spray"]), kind); }
            if (haveSessions) { all.Add(new Detail { Label = "Longest session", Value = DescribeLongest(run), RecordKind = kind }); }
            all.AddRange(details);
            if (textPart.Length > 0) { AddOfRecord(all, textPart, shared, textPart, kind); }
            string differing = DescribeDiffering(PowerShellValue.ReadTable(run["Differ"]), kind, row.Repeats != null);
            if (differing.Length > 0) { all.Add(new Detail { Label = "Not the same in every " + one, Value = differing, RecordKind = kind }); }
            return all;
        }

        private static string DescribeLongest(IDictionary repeats) {
            if (repeats["LongestTicks"] == null) { return "not known"; }
            long notKnown = PowerShellValue.ReadNumber(repeats["NotKnown"]);
            return "at most " + LengthInWholeSeconds((long)repeats["LongestTicks"]) + (notKnown == 0 ? "" : ", not known for " + OutputText.OfCount(notKnown));
        }

        private static void AddSpray(List<Detail> details, IDictionary spray, string kind) {
            details.Add(new Detail { Label = "Accounts refused", Value = string.Join(", ", PowerShellValue.ReadTexts(spray["RefusedAccounts"])), RecordKind = kind });
            AddLetIn(details, "Accounts let in", spray["GotIn"], kind);
            AddLetIn(details, "Accounts let in, as before from there", spray["LetInAsBefore"], kind);
        }

        private static void AddLetIn(List<Detail> details, string label, object letIn, string kind) {
            string[] texts = Array.ConvertAll(PowerShellValue.ReadList(letIn), delegate(object one) {
                IDictionary table = PowerShellValue.ReadTable(one);
                return PowerShellValue.ReadText(table["Account"]) + " (" + ReadTimeText(table) + ")";
            });
            if (texts.Length > 0) { details.Add(new Detail { Label = label, Value = string.Join(", ", texts), RecordKind = kind }); }
        }

        private static DateTime ReadTime(IDictionary time) { return (DateTime)PowerShellValue.Unwrap(time["Time"]); }

        // One of the times a row holds, @{ Time; KnownUtc }, as text.
        internal static string ReadTimeText(IDictionary time) { return OutputText.OfTime(ReadTime(time), PowerShellValue.ReadFlag(time["KnownUtc"])); }

        // before: a row's RefusedBefore. A line for the logon's own account, and one
        // for the others, each where there are any.
        private static void AddRefused(List<Detail> details, IDictionary before) {
            string kind = PowerShellValue.ReadText(before["RecordKind"]);
            IDictionary own = PowerShellValue.ReadTable(before["Own"]);
            if (own != null) { details.Add(new Detail { Label = "Refused logons before it", Value = DescribeSpan(own, ""), RecordKind = kind }); }
            IDictionary others = PowerShellValue.ReadTable(before["Others"]);
            if (others == null) { return; }
            long accounts = PowerShellValue.ReadNumber(others["Accounts"]);
            string forAccounts = " for " + OutputText.OfCount(accounts) + (accounts == 1 ? " account" : " accounts");
            details.Add(new Detail { Label = "Refused logons before it for other accounts", Value = DescribeSpan(others, forAccounts), RecordKind = kind });
        }

        // errors: a row's EngineErrors. How many and when, those blocked among them;
        // then of the first its text and the command it came from.
        private static void AddEngineErrors(List<Detail> details, IDictionary errors) {
            string kind = PowerShellValue.ReadText(errors["RecordKind"]);
            long blocked = PowerShellValue.ReadNumber(errors["Blocked"]);
            string ofThem = blocked == 0 ? "" : " (an antivirus blocked " + OutputText.OfCount(blocked) + (blocked == 1 ? " script)" : " scripts)");
            details.Add(new Detail { Label = "Errors in the engine", Value = DescribeSpan(errors, ofThem), RecordKind = kind });
            KeptRecord first = (KeptRecord)PowerShellValue.Unwrap(errors["FirstRecord"]);
            if (first == null) { return; }
            AddOfRecord(details, "First error", first, "Payload", kind);
            AddOfRecord(details, "Command of the first error", first, "CommandName", kind);
        }

        private static void AddOfRecord(List<Detail> details, string label, KeptRecord record, string field, string kind) {
            object held;
            if (!record.Fields.TryGetValue(field, out held)) { return; }
            string value = PowerShellValue.ReadText(held);
            if (value.Length > 0) { details.Add(new Detail { Label = label, Value = value, Field = field, RecordKind = kind }); }
        }

        private static string DescribeSpan(IDictionary span, string afterCount) {
            long count = PowerShellValue.ReadNumber(span["Count"]);
            string value = OutputText.OfCount(count) + afterCount;
            string first = ReadTimeText(PowerShellValue.ReadTable(span["First"]));
            return count == 1 ? value + ", at " + first : value + ", first " + first + ", last " + ReadTimeText(PowerShellValue.ReadTable(span["Last"]));
        }

        private Detail DescribeAttempt(string label, DateTime time, bool knownUtc, string kind) {
            string text = OutputText.OfTime(time, knownUtc);
            string local = examinedHost.FindLocalTime(time, knownUtc);
            if (local != null) { text += " (host local " + local + ")"; }
            return new Detail { Label = label, Value = text, Field = "TimeCreated", RecordKind = kind };
        }

        // The fields that are not the same in every attempt, by how many values each
        // has: those Details gives of such a record, which are those with a label.
        // withUnlabelled: the others too, by their own names, as of actions told as
        // alike in everything but the time.
        private string DescribeDiffering(IDictionary differ, string kind, bool withUnlabelled) {
            List<string> fields = new List<string>();
            foreach (DictionaryEntry field in differ) {
                IDictionary held = PowerShellValue.ReadTable(field.Value);
                long values = PowerShellValue.ReadNumber(held["Values"]);
                string name = PowerShellValue.ReadText(field.Key), label;
                if (values == 0) { continue; }
                if (!tables.FieldLabels.TryGetValue(kind + "\n" + name, out label)) {
                    if (!withUnlabelled) { continue; }
                    label = name;
                }
                string number = values == 1 ? "1 value" : OutputText.OfCount(values) + " values";
                if (PowerShellValue.ReadFlag(held["LeftOut"])) { number += ", not recorded in some"; }
                fields.Add(label + " (" + number + ")");
            }
            return string.Join(", ", fields);
        }

        // The Details of the row's records, of a password spray what they share first:
        //   1. the values that say most of its actions (LeadingValues);
        //   2. the account that requested the action, of the action or a broader one;
        //   3. the row's other times, and each record's own that cannot be read;
        //   4. what its cross-references bring, and the time of one that has a Label;
        //   5. what is left that names a host, a port or an account not in Account;
        // then each with its label, and with its meaning where that is held
        // (DetailLabels). A value that says nothing is left out.
        private List<Detail> OfRecords(Row row) {
            KeptRecord[] records = new KeptRecord[row.Records.Length];
            for (int i = 0; i < records.Length; i++) { records[i] = (KeptRecord)PowerShellValue.Unwrap(row.Records[i]); }
            DetailList details = new DetailList();
            bool isSpray = row.Attempts != null && row.Attempts["Spray"] != null;
            if (isSpray) { AddShared(details, PowerShellValue.ReadTable(row.Attempts["Spray"]), records[0]); }
            AddLeading(details, row, records);
            AddRequester(details, row, records);
            AddTimes(details, row, records);
            foreach (object reference in row.CrossReferences) { AddBrought(details, PowerShellValue.ReadTable(reference)); }
            foreach (KeptRecord record in records) { AddHostsAndAccounts(details, record, row); }
            return labels.Apply(details.Entries, row.Actions, !isSpray, records, row.OrderTicks);
        }

        // What a password spray's attempts share: its Descriptor does not say it, as
        // that of any other refused logon does.
        private static void AddShared(DetailList details, IDictionary spray, KeptRecord record) {
            foreach (string field in PowerShellValue.ReadTexts(spray["SharedFields"])) {
                object held;
                if (record.Fields.TryGetValue(field, out held)) { details.Add(field, PowerShellValue.ReadText(held), record.Kinds[0]); }
            }
        }

        // Step 1. A time stands under its time label in the timeline's form; one
        // whose text gives no time, as its text under that label.
        private void AddLeading(DetailList details, Row row, KeptRecord[] records) {
            Dictionary<string, List<string>> times = ReadTimesOf(row);
            HashSet<string> inGroup = new HashSet<string>();
            foreach (LeadingValue leading in leadingValues.Of(row.Actions, records)) {
                FieldFacts facts = FactsOf(leading.Record).Of(leading.Field);
                if (!facts.Says(leading.Value)) { continue; }
                if (!inGroup.Add(leading.Group.ToString(CultureInfo.InvariantCulture) + "\n" + leading.Value)) {
                    // Given by the group's other field: not left over for step 5.
                    details.Say(leading.Field, leading.Value);
                    continue;
                }
                string label = PayloadLabel + leading.Field;
                string recordKind = leading.Record.Kinds[0];
                List<string> texts;
                if (!times.TryGetValue(label, out texts)) {
                    // A field that holds a time is labelled as one all the same.
                    details.Add(facts.HoldsTime ? label : leading.Field, leading.Value, recordKind);
                    continue;
                }
                foreach (string text in texts) { details.Add(label, text, recordKind); }
                // A second record's text of that field that gives no time is not lost.
                if (!GivesTime(leading.Record, leading.Field)) { details.Add(label, leading.Value, recordKind); }
            }
        }

        // The row's times as they are written, by time label, those of a field alone.
        private static Dictionary<string, List<string>> ReadTimesOf(Row row) {
            Dictionary<string, List<string>> times = new Dictionary<string, List<string>>();
            if (row.Time != null) { AddTimeOf(times, row.TimeLabel, OutputText.OfTime(row.Time.Value, row.TimeKnownUtc)); }
            foreach (object given in row.OtherTimes) {
                IDictionary time = PowerShellValue.ReadTable(given);
                if (PowerShellValue.Unwrap(time["Time"]) != null) { AddTimeOf(times, PowerShellValue.ReadText(time["Label"]), ReadTimeText(time)); }
            }
            return times;
        }

        private static void AddTimeOf(Dictionary<string, List<string>> times, string label, string text) {
            if (label == "EvtxECmd TimeCreated") { return; }
            List<string> texts;
            if (!times.TryGetValue(label, out texts)) { texts = new List<string>(); times.Add(label, texts); }
            texts.Add(text);
        }

        // Whether a field of a record gives a time, as Get-RecordTime reads it.
        internal static bool GivesTime(KeptRecord record, string field) {
            if (PowerShellValue.IsSame(field, record.TimeField)) { return record.Time != null; }
            object held;
            record.Fields.TryGetValue(field, out held);
            return PayloadTime.Read(PowerShellValue.Unwrap(held)).HasValue;
        }

        // Step 2.
        private void AddRequester(DetailList details, Row row, KeptRecord[] records) {
            List<string> actions = new List<string>(row.Actions);
            tables.AddBroaderActions(actions);
            foreach (string action in actions) {
                List<DetailTables.RequesterField> fields;
                if (!tables.RequesterFields.TryGetValue(action, out fields)) { continue; }
                foreach (DetailTables.RequesterField field in fields) {
                    if (field.Field.Length == 0) { continue; }
                    HashSet<string> seen = new HashSet<string>();
                    foreach (KeptRecord record in records) {
                        object held;
                        if (Array.IndexOf(record.Kinds, field.RecordKind) < 0 || !record.Fields.TryGetValue(field.Field, out held)) { continue; }
                        foreach (string value in PowerShellValue.ReadTexts(held)) {
                            if (seen.Add(value) && FactsOf(record).Of(field.Field).Says(value)) { details.Add(field.Field, value, record.Kinds[0]); }
                        }
                    }
                }
            }
        }

        // Step 3.
        private static void AddTimes(DetailList details, Row row, KeptRecord[] records) {
            foreach (object given in row.OtherTimes) {
                IDictionary time = PowerShellValue.ReadTable(given);
                if (PowerShellValue.Unwrap(time["Time"]) != null) { details.Add(PowerShellValue.ReadText(time["Label"]), ReadTimeText(time), ""); }
            }
            foreach (KeptRecord record in records) {
                if (record.Time == null && !string.IsNullOrEmpty(record.TimeText)) { details.Add(record.TimeLabel, record.TimeText, ""); }
            }
        }

        // Step 4, of one cross-reference.
        private void AddBrought(DetailList details, IDictionary reference) {
            KeptRecord record = (KeptRecord)PowerShellValue.Unwrap(reference["Record"]);
            foreach (string name in PowerShellValue.ReadTexts(reference["Brings"])) {
                object held;
                if (!record.Fields.TryGetValue(name, out held)) { continue; }
                foreach (string value in PowerShellValue.ReadTexts(held)) {
                    if (FactsOf(record).Of(name).Says(value)) { details.Add(name, value, record.Kinds[0], PowerShellValue.ReadText(reference["Via"])); }
                }
            }
            if (PowerShellValue.Unwrap(reference["Label"]) == null) { return; }
            string time = ReadTimeText(PowerShellValue.ReadTable(reference["Time"]));
            object atMostTicks = PowerShellValue.Unwrap(reference["AtMostTicks"]);
            if (atMostTicks != null) { time += " (at most " + LengthInWholeSeconds((long)atMostTicks) + ")"; }
            details.Entries.Add(new Detail { Label = PowerShellValue.ReadText(reference["Label"]), Value = time, RecordKind = record.Kinds[0] });
        }

        // d.hh:mm:ss, as the accounts output has it, a part of a second counted as a
        // whole one, and none as one: what the length is at most.
        private static string LengthInWholeSeconds(long ticks) {
            return TimeSpan.FromTicks(WholeSeconds(ticks) * TimeSpan.TicksPerSecond).ToString(@"d\.hh\:mm\:ss", CultureInfo.InvariantCulture);
        }

        internal static long WholeSeconds(long ticks) { return Math.Max(1, (ticks + TimeSpan.TicksPerSecond - 1) / TimeSpan.TicksPerSecond); }

        // Step 5, of one record. The account fields of one record and side are one
        // account; a party that Account gives is left out.
        private void AddHostsAndAccounts(DetailList details, KeptRecord record, Row row) {
            KindFacts facts = FactsOf(record);
            Dictionary<string, DetailTables.FieldRole> roles = new Dictionary<string, DetailTables.FieldRole>();
            Dictionary<string, List<string>> telling = new Dictionary<string, List<string>>(); // by field, its values that say something
            Dictionary<string, Party> parties = new Dictionary<string, Party>(); // by side
            foreach (DetailTables.FieldRole role in facts.Roles) {
                object held;
                if (!record.Fields.TryGetValue(role.Field, out held)) { continue; }
                roles.Add(role.Field, role);
                List<string> values = new List<string>();
                foreach (string value in PowerShellValue.ReadTexts(held)) { if (facts.Of(role.Field).Says(value)) { values.Add(value); } }
                telling.Add(role.Field, values);
                if (role.Party != "account") { continue; }
                Party party;
                if (!parties.TryGetValue(role.Side, out party)) { party = new Party(); parties.Add(role.Side, party); }
                if (role.Form == "logon ID") { continue; }
                if (!(PowerShellValue.Unwrap(held) is string)) { party.IsRepeated = true; }
                bool isQualified = role.Form == "qualified name" && role.Field != RecordAccounts.PrincipalNameField;
                if (isQualified) { party.IsQualified = true; }
                if (isQualified || (role.Form == "domain" && !party.IsQualified)) { party.DomainField = role.Field; }
                (role.Form == "domain" ? party.Domains : role.Form == "SID" ? party.Sids : party.Names).AddRange(values);
            }
            if (roles.Count == 0) { return; }

            // Account gives the one who acted by name where a record of the input names
            // it, though this one, no event's, gives the SID alone.
            Party acting;
            if (record.EventId < 0 && parties.TryGetValue("acting", out acting) && acting.Names.Count == 0 && acting.Sids.Count == 1) {
                string name = tables.NameOfSid.Find(acting.Sids[0], row.OrderTicks);
                if (name != null) { acting.Names.Add(name); }
            }
            HashSet<string> saidSides = new HashSet<string>();
            foreach (KeyValuePair<string, Party> side in parties) {
                if (IsAccountSaid(row.Accounts, side.Value) || AddOtherForm(details, record, row.Accounts, side.Value)) { saidSides.Add(side.Key); }
            }

            // Never Fields.Keys: a dictionary keeps the object that makes.
            foreach (KeyValuePair<string, object> field in record.Fields) {
                DetailTables.FieldRole role;
                if (!roles.TryGetValue(field.Key, out role) || facts.Of(field.Key).IsNotOfAction || (role.Party == "account" && saidSides.Contains(role.Side))) { continue; }
                foreach (string value in telling[field.Key]) { details.Add(field.Key, value, record.Kinds[0]); }
            }
        }

        // Whether Account gives a party in the one form of a domain account's name
        // alone; the name as the record writes it is then an entry, where the
        // Details do not have its domain yet.
        private bool AddOtherForm(DetailList details, KeptRecord record, string[] accounts, Party party) {
            if (tables.AccountDomains == null || party.IsRepeated || party.Names.Count != 1 || party.Domains.Count > 1 || party.Sids.Count > 1) { return false; }
            string name = party.Names[0];
            string domain = party.Domains.Count == 0 ? "" : party.Domains[0];
            string sid = party.Sids.Count == 0 ? "" : party.Sids[0];
            string oneForm = party.IsQualified ? tables.AccountDomains.NameOf(name, sid) : tables.AccountDomains.NameOf(record, name, domain, sid);
            if (oneForm == null || !Array.Exists(accounts, delegate(string account) { return PowerShellValue.IsSameInAnyCase(account, oneForm); })) { return false; }
            string written = party.IsQualified ? name : domain + "\\" + name;
            if (!details.HasSaid(party.DomainField, party.IsQualified ? name : domain) && details.Say(OtherFormLabel, written)) { details.Entries.Add(new Detail { Label = OtherFormLabel, Value = written, RecordKind = record.Kinds[0] }); }
            return true;
        }

        // Whether a party is among a row's accounts: its name, or with no name its
        // SID. A name with a domain is not the same name of another domain. Several
        // names, domains or SIDs may be of several accounts, so they are never
        // said. Without case, as account names compare.
        private static bool IsAccountSaid(string[] accounts, Party party) {
            if (party.IsRepeated || party.Names.Count > 1 || party.Domains.Count > 1 || party.Sids.Count > 1) { return false; }
            if (party.Names.Count == 0) {
                return party.Sids.Count == 1 && Array.Exists(accounts, delegate(string account) { return PowerShellValue.IsSameInAnyCase(account, party.Sids[0]); });
            }
            string name = party.Names[0];
            foreach (string account in accounts) {
                if (PowerShellValue.IsSameInAnyCase(account, name)) { return true; }
                if (party.Domains.Count == 1) {
                    if (PowerShellValue.IsSameInAnyCase(account, party.Domains[0] + "\\" + name)) { return true; }
                } else if (account.EndsWith("\\" + name, StringComparison.OrdinalIgnoreCase)) { return true; }
            }
            return false;
        }
    }
}
