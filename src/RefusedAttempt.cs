// SPDX-License-Identifier: 0BSD
// Copyright (C) 2026 by outis
//
// One attempt that was refused, a row's, as the runs of attempts are found by it.
namespace HELPER_NAMESPACE {
    using System;

    public sealed class RefusedAttempt {
        public readonly Row Row;
        public readonly KeptRecord Record; // the row's first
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
    }
}
