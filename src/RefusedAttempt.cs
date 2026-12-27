// SPDX-License-Identifier: 0BSD
// Copyright (C) 2026 by outis
//
// One attempt that was refused, as the runs of attempts are found by it: a
// row's, or that of a record outside the date window, which has no row.
namespace HELPER_NAMESPACE {
    using System;

    public sealed class RefusedAttempt {
        public readonly Row Row;          // null for a record outside the date window
        public readonly KeptRecord Record; // of a row its first
        public readonly string OtherSide; // as the Host cell gives it, "" for one made on the examined host itself
        public readonly long OrderTicks;  // its place on the host's clock
        public readonly DateTime? Time;
        public readonly bool TimeKnownUtc;

        public RefusedAttempt(Row row) {
            Row = row;
            Record = RowTimes.ReadRecord(row.Records[0]);
            OtherSide = row.OtherSide;
            OrderTicks = row.OrderTicks;
            Time = row.Time;
            TimeKnownUtc = row.TimeKnownUtc;
        }

        // timeKnownUtc: whether the time an event was written is known to be UTC.
        public RefusedAttempt(KeptRecord record, string otherSide, bool timeKnownUtc) {
            Record = record;
            OtherSide = otherSide;
            OrderTicks = record.OrderTicks;
            Time = record.Time;
            TimeKnownUtc = timeKnownUtc;
        }
    }
}
