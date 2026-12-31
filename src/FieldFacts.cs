// SPDX-License-Identifier: 0BSD
// Copyright (C) 2026 by outis
//
// What the tables say of the fields of a record, by its kinds. The name of a
// field can be the evidence's, which PowerShell's -ceq compares by the culture;
// so each name is looked up in the tables once, and what was found is kept.
namespace Noctuary.Helpers {
    using System.Collections.Generic;

    // One field of the records of one set of kinds.
    internal sealed class FieldFacts {
        public string[] NoValues;    // the values that say nothing
        public bool HoldsTime;       // it holds a time ($TimeFields)
        public bool IsNotOfAction;   // Details gives it on no row where nothing says what to give, nor as a host's
        public bool IsUnnamedData;   // the one text of a record's values, those without names

        // Whether a value of the field says anything.
        public bool Says(string value) {
            if (value.Length == 0) { return false; }
            for (int i = 0; i < NoValues.Length; i++) { if (NoValues[i] == value) { return false; } }
            return true;
        }
    }

    // The fields of the records of one set of kinds.
    internal sealed class KindFacts {
        public List<DetailTables.FieldRole> Roles = new List<DetailTables.FieldRole>(); // one a field: the last kind's that has one for it
        private readonly DetailTables tables;
        private readonly string[] kinds;
        private readonly Dictionary<string, FieldFacts> fields = new Dictionary<string, FieldFacts>();

        public KindFacts(DetailTables tables, string[] kinds) {
            this.tables = tables;
            this.kinds = kinds;
            foreach (string kind in kinds) {
                List<DetailTables.FieldRole> roles;
                if (!tables.FieldRoles.TryGetValue(kind, out roles)) { continue; }
                foreach (DetailTables.FieldRole role in roles) {
                    int held = Roles.FindIndex(delegate(DetailTables.FieldRole one) { return one.Field == role.Field; });
                    if (held < 0) { Roles.Add(role); } else { Roles[held] = role; }
                }
            }
        }

        public FieldFacts Of(string name) {
            FieldFacts facts;
            if (fields.TryGetValue(name, out facts)) { return facts; }
            List<string> noValues = new List<string>();
            foreach (string kind in kinds) {
                List<DetailTables.NoValue> rows;
                if (!tables.NoValues.TryGetValue(kind, out rows)) { continue; }
                foreach (DetailTables.NoValue row in rows) { if (PowerShellValue.IsSame(row.Field, name)) { noValues.Add(row.Value); } }
            }
            facts = new FieldFacts {
                NoValues = noValues.ToArray(),
                // A clock step is one of two of the record's fields; Header/Computer
                // is the host that wrote the record, no value of the action's; OtherServer
                // is taken from another of its fields (Set-SmbServer).
                IsNotOfAction = PowerShellValue.IsSame(name, "ClockStep") || PowerShellValue.IsSame(name, "Header/Computer") || PowerShellValue.IsSame(name, "OtherServer"),
                IsUnnamedData = PowerShellValue.IsSame(name, "Data") || PowerShellValue.IsSame(name, "ContextInfo")
            };
            List<string> times;
            if (tables.TimeFields.TryGetValue(kinds[0], out times)) {
                foreach (string field in times) { if (PowerShellValue.IsSame(field, name)) { facts.HoldsTime = true; } }
            }
            fields.Add(name, facts);
            return facts;
        }
    }
}
