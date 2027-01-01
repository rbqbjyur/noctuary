// SPDX-License-Identifier: 0BSD
// Copyright (C) 2026 by outis
//
// The accounts a record names, by what $FieldRoles says of its fields: each
// side of an action has one account, given in up to four fields.
namespace Noctuary.Helpers {
    using System;
    using System.Collections.Generic;

    public sealed class NamedAccount {
        public string Name; // "CORP\anna", in the one form of a domain account; "anna" where the record gives no domain; "" where it gives the SID alone
        public string Sid;  // "" where it gives none
    }

    public sealed class RecordAccounts {
        private readonly Dictionary<string, List<DetailTables.FieldRole>> fieldRoles; // by kind of record, as the next
        private readonly Dictionary<string, List<DetailTables.NoValue>> noValues;
        // A user principal name: its part before the @ can be another than the
        // account's name, so it is never split.
        public const string PrincipalNameField = "UserPrincipalName";

        private readonly AccountDomains domains; // null where names stay as the records write them

        // $FieldRoles and $SpecialValues by RecordKind (Group-TableRow). domains:
        // $Run.AccountDomains, or null.
        public RecordAccounts(object fieldRoles, object specialValues, AccountDomains domains) {
            this.domains = domains;
            this.fieldRoles = DetailTables.ReadFieldRoles(fieldRoles);
            noValues = DetailTables.ReadNoValues(specialValues);
        }

        // The account on one side (acting, acted-on), or null for none.
        // onlyFields: the fields that may be read, null for all.
        public NamedAccount OnSide(KeptRecord record, string side, string[] onlyFields) { return Read(record, side, null, onlyFields); }

        // Each account a record gives, whatever its part; onlyFields as above. Of
        // side "given" are those whose part is not held (Get-CountedAccountField).
        public IEnumerable<NamedAccount> OnEverySide(KeptRecord record, string[] onlyFields) {
            foreach (string side in new string[] { "acting", "acted-on", "runs-as", "given" }) {
                NamedAccount account = Read(record, side, null, onlyFields);
                if (account != null) { yield return account; }
            }
        }

        // The account a record gives in one field, a name, or null for none. Its
        // domain and SID are those of the side the field has. Of a field that
        // holds a SID, Name is that SID too.
        public NamedAccount InField(KeptRecord record, string field) {
            string side = "";
            foreach (string kind in record.Kinds) {
                List<DetailTables.FieldRole> roles;
                if (!fieldRoles.TryGetValue(kind, out roles)) { continue; }
                foreach (DetailTables.FieldRole role in roles) { if (role.Field == field && role.Party == "account") { side = role.Side; } }
            }
            return Read(record, side, field, null);
        }

        // nameField: the field the name is taken from, whatever its role; null for
        // the fields whose role is a name's.
        private NamedAccount Read(KeptRecord record, string side, string nameField, string[] onlyFields) {
            string name = nameField == null ? "" : ValueOf(record, nameField);
            string qualifiedName = "";
            bool isPrincipalName = false;
            string domain = "";
            string sid = "";
            foreach (string kind in record.Kinds) {
                List<DetailTables.FieldRole> roles;
                if (!fieldRoles.TryGetValue(kind, out roles)) { continue; }
                foreach (DetailTables.FieldRole role in roles) {
                    if (role.Party != "account" || role.Side != side) { continue; }
                    if (onlyFields != null && Array.IndexOf(onlyFields, role.Field) < 0) { continue; }
                    switch (role.Form) {
                        case "name": if (nameField == null && name.Length == 0) { name = ValueOf(record, role.Field); } break;
                        case "qualified name": if (nameField == null && qualifiedName.Length == 0) { qualifiedName = ValueOf(record, role.Field); isPrincipalName = role.Field == PrincipalNameField; } break;
                        case "domain": if (domain.Length == 0) { domain = ValueOf(record, role.Field); } break;
                        case "SID": if (sid.Length == 0) { sid = ValueOf(record, role.Field); } break;
                    }
                }
            }
            // The name with its own domain goes before a user principal name.
            string oneForm = domains == null ? null : domains.NameOf(record, name, domain, sid);
            if (oneForm == null && name.Length == 0 && !isPrincipalName && domains != null) { oneForm = domains.NameOf(qualifiedName, sid); }
            if (name.Length > 0 && domain.Length > 0) { name = domain + "\\" + name; }
            if (qualifiedName.Length > 0) { name = qualifiedName; }
            if (oneForm != null) { name = oneForm; }
            return name.Length == 0 && sid.Length == 0 ? null : new NamedAccount { Name = name, Sid = sid };
        }

        // A record's value of one field, "" where it has none: the field left out,
        // written empty or repeated, or a value that means none. A "-" is not taken
        // for an account's name, domain or SID, whatever the field: what it means is
        // held for some fields only ($SpecialValues). The value itself stays in
        // Details.
        public string ValueOf(KeptRecord record, string field) {
            object held;
            if (!record.Fields.TryGetValue(field, out held)) { return ""; }
            string value = PowerShellValue.Unwrap(held) as string;
            if (value == null || value == "-") { return ""; }
            foreach (string kind in record.Kinds) {
                List<DetailTables.NoValue> ofKind;
                if (!noValues.TryGetValue(kind, out ofKind)) { continue; }
                foreach (DetailTables.NoValue nothing in ofKind) { if (nothing.Field == field && nothing.Value == value) { return ""; } }
            }
            return value;
        }
    }
}
