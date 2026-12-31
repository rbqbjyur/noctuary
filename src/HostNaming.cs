// SPDX-License-Identifier: 0BSD
// Copyright (C) 2026 by outis
//
// An action that crosses hosts (ADR 0011): which side of it the examined host
// is, and what Host gives for the other side. The examined host's side is what
// the traces of the row's records say. What names the other side is what
// $FieldRoles says of the records' fields, each value as the record gives it.
namespace Noctuary.Helpers {
    using System;
    using System.Collections;
    using System.Collections.Generic;
    using System.Text.RegularExpressions;
    using System.Threading;

    // What is said of one row's hosts. Both sides "" for an action on the
    // examined host alone; OtherSide "?" where the action crosses hosts and
    // nothing names the other side.
    public sealed class NamedHosts {
        public string ExaminedSide = "";
        public string OtherSide = "";
        public string[] Caveats = Empty.Texts;
    }

    public sealed class HostNaming {
        // A row of $FieldRoles whose field names a host, not a port.
        private sealed class HostRole { public string Field; public bool IsSource; public string Form; public string OtherHostIn; }

        // What a row's records name on one side of its action.
        private sealed class NamedSide {
            public readonly List<string> Names = new List<string>();     // as written, each once
            public readonly List<string> Addresses = new List<string>(); // the same
            public bool SaysExaminedHost; // a value of the row's own records says this side is the examined host
            public bool NamesOwnName;     // one gives the examined host's own name
            public bool NamesOtherHost;   // one gives another name, or an address
            public bool GivesAddress;     // one gives an address
        }

        private const int RowsBetweenChecks = 1000; // for a stop, and for the count

        // <IPv4>:<port>, as RdpCoreTS 131 writes its ClientIP on TCP (inferred).
        internal static readonly Regex AddressAndPort = new Regex(@"^([0-9]{1,3}(?:\.[0-9]{1,3}){3}):[0-9]+\z");

        private readonly Dictionary<string, HostRole[]> rolesByKind = new Dictionary<string, HostRole[]>(); // of the kinds that have one
        private readonly HostValues hostValues;
        private readonly string[] heldAddresses; // each held by the examined host at some time
        private readonly bool hasName;
        private readonly bool isClient;
        private readonly bool mayBeController;
        private readonly bool roleIsTold;

        // fieldRoles, specialValues: $FieldRoles and $SpecialValues by RecordKind
        // (Group-TableRow). hostFacts: $Run.HostFacts (Get-HostFactSet).
        public HostNaming(IDictionary fieldRoles, IDictionary specialValues, IDictionary hostFacts) {
            foreach (DictionaryEntry group in fieldRoles) {
                List<HostRole> roles = new List<HostRole>();
                foreach (object item in PowerShellValue.ReadList(group.Value)) {
                    IDictionary row = (IDictionary)item;
                    string form = PowerShellValue.ReadText(row["Form"]);
                    if (PowerShellValue.ReadText(row["Party"]) != "host" || form == "port") { continue; }
                    roles.Add(new HostRole {
                        Field = PowerShellValue.ReadText(row["Field"]), IsSource = PowerShellValue.ReadText(row["Side"]) == "source", Form = form,
                        OtherHostIn = PowerShellValue.ReadText(row["OtherHostIn"])
                    });
                }
                if (roles.Count > 0) { rolesByKind.Add(PowerShellValue.ReadText(group.Key), roles.ToArray()); }
            }
            object name = PowerShellValue.Unwrap(hostFacts["Name"]);
            hasName = name != null;
            hostValues = new HostValues(specialValues, fieldRoles, name);
            heldAddresses = PowerShellValue.ReadTexts(hostFacts["Addresses"]);
            isClient = IsClientRelease(PowerShellValue.ReadText(hostFacts["Release"]));
            string[] hostRoles = PowerShellValue.ReadTexts(hostFacts["Roles"]);
            mayBeController = Array.IndexOf(hostRoles, "domain controller") >= 0;
            roleIsTold = hostRoles.Length == 1;
        }

        // Whether a release, by its name in $ReadableReleases, is a client edition;
        // false for "", not known.
        public static bool IsClientRelease(string release) {
            return release.Length > 0 && !release.StartsWith("Windows Server ", StringComparison.Ordinal);
        }

        // Writes each row's ExaminedSide, OtherSide and their caveats. counts: the
        // rows done and their number.
        public void NameAll(IList rows, long[] counts, CancellationToken stop) {
            counts[1] = rows.Count;
            for (int i = 0; i < rows.Count; i++) {
                Row row = (Row)PowerShellValue.Unwrap(rows[i]);
                NamedHosts named = Of(row);
                row.ExaminedSide = named.ExaminedSide;
                row.OtherSide = named.OtherSide;
                foreach (string caveat in named.Caveats) { RowCaveats.Add(row, caveat); }
                if ((i + 1) % RowsBetweenChecks == 0) {
                    Interlocked.Add(ref counts[0], RowsBetweenChecks);
                    stop.ThrowIfCancellationRequested();
                }
            }
            Interlocked.Add(ref counts[0], rows.Count % RowsBetweenChecks);
        }

        // The hosts of a row, by its Traces, Records and CrossReferences alone.
        public NamedHosts Of(Row row) {
            // The foundational records' traces: a side one states, the first in the
            // row's order, else "either". A domain controller stands as the
            // destination of the host that asked it. A client edition can never be
            // one: local. "domain controller or local" is told by the host's role
            // alone.
            string statedSide = "";
            bool isEitherSide = false;
            bool roleNotTold = false; // whether a record's side waits on a role that is not told
            foreach (object item in row.Traces) {
                IDictionary trace = PowerShellValue.ReadTable(item);
                string side = PowerShellValue.ReadText(trace["Side"]);
                if (PowerShellValue.ReadText(trace["Part"]) != "foundational" || side == "local" || side == "no domain controller") { continue; }
                if (side == "either") { isEitherSide = true; continue; }
                if (isClient && side.StartsWith("domain controller", StringComparison.Ordinal)) { continue; }
                if (side == "domain controller or local") {
                    if (!mayBeController) { continue; }
                    if (!roleIsTold) { roleNotTold = true; continue; }
                    side = "domain controller";
                }
                if (statedSide == "") { statedSide = side == "domain controller" ? "destination" : side; }
            }
            if (statedSide == "" && !isEitherSide) {
                return OnOneHost(!roleNotTold ? null :
                    "host: not determined whether the examined host is a domain controller, so not whether the group is a domain's or its own");
            }
            return NameSides(statedSide, row.Records, row.CrossReferences);
        }

        // The hosts of a record's action where the record stands alone and says
        // no side.
        public NamedHosts OfRecord(KeptRecord record) { return NameSides("", new object[] { record }, Empty.Objects); }

        // caveat: null for none.
        private static NamedHosts OnOneHost(string caveat) {
            NamedHosts named = new NamedHosts();
            if (caveat != null) { named.Caveats = new string[] { caveat }; }
            return named;
        }

        // statedSide: the examined host's, "" where the action can be on either.
        private NamedHosts NameSides(string statedSide, object[] records, object[] crossReferences) {
            NamedSide source = new NamedSide();
            NamedSide destination = new NamedSide();
            foreach (object record in records) { AddValues(source, destination, (KeptRecord)PowerShellValue.Unwrap(record), null); }
            foreach (object item in crossReferences) {
                IDictionary reference = PowerShellValue.ReadTable(item);
                AddValues(source, destination, (KeptRecord)PowerShellValue.Unwrap(reference["Record"]), PowerShellValue.ReadTexts(reference["Brings"]));
            }

            string examinedSide = "";
            bool ownNameAlone = false;     // the examined host's own name is all that names the other side
            string decidingAddress = null; // the address in the host facts that alone says which side it is
            if (statedSide != "") {
                NamedSide stated = statedSide == "destination" ? source : destination;
                if (!stated.SaysExaminedHost) {
                    ownNameAlone = stated.NamesOwnName && !stated.NamesOtherHost;
                    if (!ownNameAlone) { examinedSide = statedSide; }
                }
            } else if (source.GivesAddress && destination.GivesAddress && !source.SaysExaminedHost && !destination.SaysExaminedHost) {
                // Either, an address on each side, as a packet's two ends: only the
                // examined host's own addresses can say which end it is. It held them
                // at some time, not necessarily then, so the row says what decided.
                string atSource = source.Addresses.Find(IsHeldAddress);
                string atDestination = destination.Addresses.Find(IsHeldAddress);
                if ((atSource != null) == (atDestination != null)) {
                    return OnOneHost("host: the record gives an address on each side and not which is the examined host's");
                }
                examinedSide = atSource != null ? "source" : "destination";
                decidingAddress = atSource ?? atDestination;
            } else if (source.NamesOtherHost && !source.SaysExaminedHost) {
                // Either: the side whose values name another host is the other one.
                // Where both do, the source is taken: the destination's names can be
                // the recording host's own in a form not known to be its own.
                examinedSide = "destination";
            } else if (destination.NamesOtherHost && !destination.SaysExaminedHost) {
                examinedSide = "source";
            } else {
                // The source's name alone: Windows writes the recording host's own
                // name as a destination's (a 4624's WorkstationName for logon types 2
                // by User32, 7, 10 and 11: inferred, client Windows 11 25H2 and Server
                // 2022), so that one shows no other side.
                ownNameAlone = source.NamesOwnName && !source.NamesOtherHost && !source.SaysExaminedHost;
            }
            if (ownNameAlone) { return OnOneHost("host: the other side is named only by the examined host's own name; taken as the examined host"); }
            if (examinedSide == "") { return OnOneHost(null); }

            string otherSideName = examinedSide == "source" ? "destination" : "source";
            NamedSide other = examinedSide == "source" ? destination : source;
            List<string> caveats = new List<string>();
            List<string> parts = new List<string>();
            if (other.Names.Count > 0) { parts.Add(string.Join(", ", other.Names)); }
            if (other.Addresses.Count > 0) { parts.Add("(" + string.Join(", ", other.Addresses) + ")"); }
            string otherSide = string.Join(" ", parts);
            if (otherSide.Length == 0) {
                otherSide = "?";
                caveats.Add("host: the " + otherSideName + " is not named by the record");
            }
            if (decidingAddress != null) { caveats.Add("host: the examined host is taken to be the side of " + decidingAddress + ", which it held at some time"); }
            // One caveat a row, naming the first such address; a field for a host's
            // name can hold one too.
            string held = other.Addresses.Find(IsHeldAddress) ?? other.Names.Find(IsHeldAddress);
            if (held != null) { caveats.Add("host: the examined host held " + held + " at some time; that side may be the examined host"); }
            if (!hasName) { caveats.Add("host: the examined host's name was not determined"); }
            return new NamedHosts { ExaminedSide = examinedSide, OtherSide = otherSide, Caveats = caveats.ToArray() };
        }

        // As -contains compares: both are the evidence's.
        private bool IsHeldAddress(string text) {
            foreach (string address in heldAddresses) { if (PowerShellValue.IsSameInAnyCase(address, text)) { return true; } }
            return false;
        }

        // Puts what one record's host fields name on the side each field's role
        // gives. brings: the fields a cross-reference takes from the record, null
        // for a record of the row's own. A cross-referenced value adds a name or an
        // address and nothing else: it makes no action cross hosts, and takes no
        // crossing away.
        private void AddValues(NamedSide source, NamedSide destination, KeptRecord record, string[] brings) {
            foreach (string kind in record.Kinds) {
                HostRole[] roles;
                if (!rolesByKind.TryGetValue(kind, out roles)) { continue; }
                foreach (HostRole role in roles) {
                    object held;
                    if (!record.Fields.TryGetValue(role.Field, out held)) { continue; }
                    if (brings != null && Array.IndexOf(brings, role.Field) < 0) { continue; }
                    if (role.OtherHostIn != "" && !hostValues.NamesOtherHost(record, role.OtherHostIn)) { continue; }
                    NamedSide side = role.IsSource ? source : destination;
                    foreach (string value in PowerShellValue.ReadTexts(held)) {
                        string meaning = hostValues.MeaningOf(record.Kinds, role.Field, value);
                        if (meaning == HostValues.MeansNoValue) { continue; }
                        if (meaning == HostValues.MeansExaminedHost) {
                            if (brings == null) { side.SaysExaminedHost = true; }
                            continue;
                        }
                        string written = value;
                        if (role.Form == "address and port") {
                            // Any other form stays whole.
                            Match address = AddressAndPort.Match(value);
                            if (address.Success) { written = address.Groups[1].Value; }
                        }
                        if (brings == null) {
                            if (role.Form == "name" && hostValues.IsOwnName(value)) { side.NamesOwnName = true; } else { side.NamesOtherHost = true; }
                            if (role.Form != "name") { side.GivesAddress = true; }
                        }
                        List<string> list = role.Form == "name" ? side.Names : side.Addresses;
                        if (!list.Contains(written)) { list.Add(written); }
                    }
                }
            }
        }
    }
}
