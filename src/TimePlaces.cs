// SPDX-License-Identifier: 0BSD
// Copyright (C) 2026 by outis
//
// The places of a record's times on the host's clock, as Get-RecordPlace and
// Get-WrittenPlaceOf give them to the steps in PowerShell, which say what has a
// place and which of several is taken.
namespace HELPER_NAMESPACE {
    using System;
    using System.Collections;
    using System.Collections.Generic;

    public sealed class TimePlaces {
        private static readonly long[] none = new long[0];
        private readonly HostClockPlaces clockPlaces;
        private readonly HashSet<string> utcFields;
        private readonly bool writtenKnownUtc;
        private readonly Dictionary<int, long[]> several;
        private readonly Dictionary<int, long> settled;
        private readonly long sameActTicks;

        // Whether the host's clock was set: where never, every time has one place.
        public readonly bool ClockWasSet;

        // hostClock: New-EmptyHostClock's form. sameActSeconds: $SameActSeconds.
        public TimePlaces(IDictionary hostClock, int sameActSeconds) {
            IList map = (IList)PowerShellValue.Unwrap(hostClock["Map"]);
            utcFields = (HashSet<string>)PowerShellValue.Unwrap(hostClock["UtcFields"]);
            writtenKnownUtc = PowerShellValue.ReadFlag(hostClock["WrittenKnownUtc"]);
            clockPlaces = new HostClockPlaces(map, utcFields, writtenKnownUtc);
            several = (Dictionary<int, long[]>)PowerShellValue.Unwrap(hostClock["Several"]);
            settled = (Dictionary<int, long>)PowerShellValue.Unwrap(hostClock["Settled"]);
            sameActTicks = sameActSeconds * TimeSpan.TicksPerSecond;
            ClockWasSet = map.Count > 1;
        }

        // Every place of one time of a record, ascending, empty for none.
        public long[] Of(KeptRecord record, string field) {
            if (field == record.TimeField) {
                long[] own;
                if (several.TryGetValue(record.Id, out own)) { return own; }
                return record.OrderTicks < 0 ? none : new long[] { record.OrderTicks };
            }
            if (!writtenKnownUtc || !utcFields.Contains(record.Kinds[0] + "|" + field)) { return none; }
            DateTime? time = RecordTime.Read(record, field, utcFields).Time;
            if (time == null) { return none; }
            long[] places = clockPlaces.PlacesOf(time.Value.Ticks);
            if (places.Length == 1) { return places; }
            long[] written = WrittenAt(record);
            if (written.Length != 1) { return places; }
            long[] near = Array.FindAll(places, delegate(long place) { return Math.Abs(place - written[0]) <= sameActTicks; });
            return near.Length == 1 ? near : places;
        }

        // Every place one record was written at.
        private long[] WrittenAt(KeptRecord record) {
            if (record.Time == null || !clockPlaces.HasPlace(record)) { return none; }
            long settledPlace;
            if (settled.TryGetValue(record.Id, out settledPlace)) { return new long[] { settledPlace }; }
            long[] places;
            return several.TryGetValue(record.Id, out places) ? places : clockPlaces.PlacesOf(record.Time.Value.Ticks);
        }
    }
}
