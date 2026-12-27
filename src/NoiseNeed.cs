// SPDX-License-Identifier: 0BSD
// Copyright (C) 2026 by outis
//
// What a noise rule asks beyond the values of the record it tests (ADR 0005):
// one class for each word of $NoiseContext's Needs, made by NoiseNeeds.cs. What
// a class looks up in the input's records it looks up as it is made.
namespace HELPER_NAMESPACE {
    using System.Collections;

    public enum NoiseAnswer { NotMet, Met, NotRecorded }

    public abstract class NoiseNeed {
        private readonly string field; // of the rule's record, whose value is asked for; "" for none

        public string Needs { get; private set; } // the table's word for it

        // row: of $NoiseContext.
        internal NoiseNeed(IDictionary row) {
            Needs = PowerShellValue.ReadText(row["Needs"]);
            field = PowerShellValue.ReadText(row["Field"]);
        }

        // Whether a record of the rule's has what it asks: NotRecorded where the
        // record left the field out, wrote it empty or holds it more than once.
        // row: the record's.
        public NoiseAnswer AnswerFor(KeptRecord record, Row row) {
            string value = "";
            if (field != "") {
                object held;
                record.Fields.TryGetValue(field, out held);
                value = PowerShellValue.Unwrap(held) as string;
                if (string.IsNullOrEmpty(value)) { return NoiseAnswer.NotRecorded; }
            }
            return IsMet(record, value, row) ? NoiseAnswer.Met : NoiseAnswer.NotMet;
        }

        // value: the field's, "" where the rule asks for none.
        protected abstract bool IsMet(KeptRecord record, string value, Row row);

        // What a row dropped for it says besides the rule's own caveat, "" for nothing.
        internal virtual string CaveatOn(Row row) { return ""; }
    }
}
