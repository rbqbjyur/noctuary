// SPDX-License-Identifier: 0BSD
// Copyright (C) 2026 by outis
//
// The places of a record's times on the host's clock, as Get-RecordPlace and
// Get-WrittenPlaceOf give them to the steps in PowerShell, which say what has a
// place and which of several is taken.
namespace Noctuary.Helpers {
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
        private readonly List<IList> clockMaps = new List<IList>(); // New-ClockMap's, of either installation

        // Whether the host's clock was set, by either installation's System log:
        // where never, every time has one place.
        public readonly bool ClockWasSet;

        // hostClock: New-EmptyHostClock's form. sameActSeconds: $SameActSeconds.
        public TimePlaces(IDictionary hostClock, int sameActSeconds) {
            utcFields = (HashSet<string>)PowerShellValue.Unwrap(hostClock["UtcFields"]);
            writtenKnownUtc = PowerShellValue.ReadFlag(hostClock["WrittenKnownUtc"]);
            clockPlaces = new HostClockPlaces(hostClock);
            several = (Dictionary<int, long[]>)PowerShellValue.Unwrap(hostClock["Several"]);
            settled = (Dictionary<int, long>)PowerShellValue.Unwrap(hostClock["Settled"]);
            sameActTicks = sameActSeconds * TimeSpan.TicksPerSecond;
            ClockWasSet = clockPlaces.WasSet;
            clockMaps.Add((IList)PowerShellValue.Unwrap(hostClock["Map"]));
            IDictionary previous = (IDictionary)PowerShellValue.Unwrap(hostClock["Previous"]);
            if (previous != null) { clockMaps.Add((IList)PowerShellValue.Unwrap(previous["Map"])); }
        }

        // How long it was from one place to a later one, in ticks, -1 where that
        // cannot be told. Places leave out every change to the clock. One forward
        // from the hardware clock, as at a return from sleep, is time that passed
        // while the clock stood still, and is counted. Of any other one forward by a
        // minute or more the record does not tell whether the clock was slow or had
        // stood still, and over a stop of Windows places are at no distance. An end
        // at the very place of such a change can be on either side of it: a time the
        // clock passed over, as SRUM's whole minutes can be, has the nearest place.
        public long TimePassed(long from, long to) {
            if (to < from) { return -1; }
            long passed = to - from;
            foreach (IList map in clockMaps) {
                for (int i = 1; i < map.Count; i++) {
                    IDictionary stretch = (IDictionary)PowerShellValue.Unwrap(map[i]);
                    long shift = (long)PowerShellValue.Unwrap(stretch["Shift"]);
                    long place = (long)PowerShellValue.Unwrap(stretch["From"]) - shift;
                    if (place < from || place > to) { continue; }
                    if (PowerShellValue.ReadFlag(stretch["OverStop"])) { return -1; }
                    long forward = shift - (long)PowerShellValue.Unwrap(((IDictionary)PowerShellValue.Unwrap(map[i - 1]))["Shift"]);
                    if (forward <= 0) { continue; }
                    bool isHardwareClock = PowerShellValue.ReadFlag(stretch["HardwareClock"]);
                    if (forward >= TimeSpan.TicksPerMinute && (!isHardwareClock || place == from || place == to)) { return -1; }
                    if (isHardwareClock) { passed += forward; }
                }
            }
            return passed;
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
            long[] places = clockPlaces.PlacesOf(record, time.Value.Ticks);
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
            return several.TryGetValue(record.Id, out places) ? places : clockPlaces.PlacesOf(record, record.Time.Value.Ticks);
        }
    }
}
