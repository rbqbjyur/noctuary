// SPDX-License-Identifier: 0BSD
// Copyright (C) 2026 by outis
//
// What reading the host's clock does with every record (New-HostClock and
// Invoke-HostClock, modules\Host\HostClock.ps1): the places of the times they were
// written at, and each put in the clock's order with its place and its boot
// span. How the steps are read, and which of several places a log's order
// leaves, is PowerShell's.
namespace Noctuary.Helpers {
    using System;
    using System.Collections;
    using System.Collections.Generic;
    using System.Globalization;
    using System.Management.Automation;
    using System.Threading;

    // The places of many records' times.
    public sealed class WrittenPlaces {
        public long[] Smallest;    // an entry a record, -1 for one with no time
        public readonly Dictionary<int, long[]> Several = new Dictionary<int, long[]>(); // a record's Id to all its places, ascending,
                                                                                         // for those with more than one
    }

    public sealed class HostClockPlaces {
        // A record's place in the clock's order: by place, then file, then record
        // number, then as it was read.
        private struct Position : IComparable<Position> {
            public long Place;
            public int FileNumber;
            public long RecordNumber;
            public int Index;
            public int CompareTo(Position other) {
                int order = Place.CompareTo(other.Place);
                if (order == 0) { order = FileNumber.CompareTo(other.FileNumber); }
                if (order == 0) { order = RecordNumber.CompareTo(other.RecordNumber); }
                return order != 0 ? order : Index.CompareTo(other.Index);
            }
        }

        private const int RecordsBetweenChecks = 1000; // for a stop, and for the count

        // The stretches between one clock's steps (New-ClockMap): each one's bounds
        // and its shift.
        private sealed class Stretches {
            public readonly long[] Shifts;
            private readonly long[] froms;
            private readonly long[] tos;
            // All time cut wherever a stretch begins or has ended: where each part
            // starts, ascending, and the one stretch that holds all of it, or -1
            // for none or several. A log can hold thousands of steps, so the few
            // times in no stretch or in several alone are looked up stretch by
            // stretch.
            private readonly long[] partStarts;
            private readonly int[] partStretches;

            public Stretches(IList clockMap) {
                froms = new long[clockMap.Count];
                tos = new long[clockMap.Count];
                Shifts = new long[clockMap.Count];
                List<long> edges = new List<long>();
                List<int> changes = new List<int>(); // at each edge, the number from 1 of the stretch that begins there, less than 0 of one that has ended
                for (int i = 0; i < clockMap.Count; i++) {
                    IDictionary stretch = (IDictionary)PowerShellValue.Unwrap(clockMap[i]);
                    froms[i] = ReadTicks(stretch["From"]);
                    tos[i] = ReadTicks(stretch["To"]);
                    Shifts[i] = ReadTicks(stretch["Shift"]);
                    // Two steps can leave a stretch no time at all.
                    if (froms[i] > tos[i]) { continue; }
                    edges.Add(froms[i]); changes.Add(i + 1);
                    edges.Add(tos[i] + 1); changes.Add(-(i + 1));
                }
                long[] edge = edges.ToArray();
                int[] change = changes.ToArray();
                Array.Sort(edge, change);
                List<long> starts = new List<long>();
                List<int> stretches = new List<int>();
                int open = 0;
                long sum = 0; // of the open stretches' numbers: with one open, its own
                for (int i = 0; i < edge.Length; i++) {
                    open += Math.Sign(change[i]);
                    sum += change[i];
                    if (i + 1 < edge.Length && edge[i + 1] == edge[i]) { continue; }
                    starts.Add(edge[i]);
                    stretches.Add(open == 1 ? (int)sum - 1 : -1);
                }
                partStarts = starts.ToArray();
                partStretches = stretches.ToArray();
            }

            // The one stretch a time is in, -1 for none or several.
            public int OnlyStretchOf(long ticks) {
                int part = Array.BinarySearch(partStarts, ticks);
                // Not found: the complement of the next larger one's index.
                if (part < 0) { part = ~part - 1; }
                return partStretches[part];
            }

            // Every place of a time, ascending.
            public long[] PlacesOf(long ticks) {
                SortedSet<long> places = new SortedSet<long>();
                long nearestDistance = long.MaxValue;
                long nearestBound = 0;
                long nearestPlace = 0;
                for (int i = 0; i < froms.Length; i++) {
                    if (ticks >= froms[i] && ticks <= tos[i]) { places.Add(ticks - Shifts[i]); }
                    foreach (long bound in new long[] { froms[i], tos[i] }) {
                        long distance = Math.Abs(ticks - bound);
                        if (distance < nearestDistance || (distance == nearestDistance && bound < nearestBound)) {
                            nearestDistance = distance;
                            nearestBound = bound;
                            nearestPlace = bound - Shifts[i];
                        }
                    }
                }
                if (places.Count == 0) { places.Add(nearestPlace); }
                long[] ascending = new long[places.Count];
                places.CopyTo(ascending);
                return ascending;
            }
        }

        // The clock of the installation in Windows.old (New-EmptyHostClock's Previous).
        private sealed class PreviousClock {
            public Stretches Stretches;
            public long[] SpanStarts;
            public long LogStart;
            public long LogEnd;
            public int FirstSpan;
        }

        private readonly Stretches ownStretches;
        private readonly PreviousClock previous; // null for none read
        private readonly HashSet<string> utcFields;
        private readonly bool writtenKnownUtc;

        // Of one clock alone. clockMap, utcFields, writtenKnownUtc: the host's
        // clock's Map, UtcFields and WrittenKnownUtc (New-EmptyHostClock).
        public HostClockPlaces(IList clockMap, HashSet<string> utcFields, bool writtenKnownUtc) {
            this.utcFields = utcFields;
            this.writtenKnownUtc = writtenKnownUtc;
            ownStretches = new Stretches(clockMap);
        }

        // Of the host's clock whole, the earlier installation's with it.
        // hostClock: New-EmptyHostClock's form.
        public HostClockPlaces(IDictionary hostClock)
            : this((IList)PowerShellValue.Unwrap(hostClock["Map"]), (HashSet<string>)PowerShellValue.Unwrap(hostClock["UtcFields"]),
                PowerShellValue.ReadFlag(hostClock["WrittenKnownUtc"])) {
            IDictionary held = (IDictionary)PowerShellValue.Unwrap(hostClock["Previous"]);
            if (held == null) { return; }
            previous = new PreviousClock {
                Stretches = new Stretches((IList)PowerShellValue.Unwrap(held["Map"])),
                SpanStarts = (long[])PowerShellValue.Unwrap(held["SpanStarts"]),
                LogStart = ReadTicks(held["LogStart"]),
                LogEnd = ReadTicks(held["LogEnd"]),
                FirstSpan = (int)LanguagePrimitives.ConvertTo(held["FirstSpan"], typeof(int), CultureInfo.InvariantCulture)
            };
        }

        // Whether a clock was set: where not, every time has one place.
        public bool WasSet { get { return ownStretches.Shifts.Length > 1 || (previous != null && previous.Stretches.Shifts.Length > 1); } }

        // Whether a time of a record is the earlier installation's clock's, as
        // Test-OfPreviousClock says it of one, and why.
        public bool IsOfPreviousClock(KeptRecord record, long ticks) {
            return previous != null && (record.Installation == "previous" || (record.EventId < 0 && ticks <= previous.LogEnd));
        }

        private Stretches StretchesOf(KeptRecord record, long ticks) { return IsOfPreviousClock(record, ticks) ? previous.Stretches : ownStretches; }

        private static long ReadTicks(object value) {
            return (long)LanguagePrimitives.ConvertTo(value, typeof(long), CultureInfo.InvariantCulture);
        }

        // PowerShell can hand an object on in a wrapper of its own.
        private static KeptRecord ReadRecord(object given) {
            PSObject wrapped = given as PSObject;
            return (KeptRecord)(wrapped == null ? given : wrapped.BaseObject);
        }

        // Every place of a time on the current installation's clock, as
        // Get-OrderTicks gives them, which the steps in PowerShell ask for one time.
        public long[] PlacesOf(long ticks) { return ownStretches.PlacesOf(ticks); }

        // Every place of a time of a record, on the clock it was read off.
        public long[] PlacesOf(KeptRecord record, long ticks) { return StretchesOf(record, ticks).PlacesOf(ticks); }

        // The first of them, which is most often the only one.
        public long FirstPlaceOf(KeptRecord record, long ticks) {
            Stretches stretches = StretchesOf(record, ticks);
            int stretch = stretches.OnlyStretchOf(ticks);
            return stretch >= 0 ? ticks - stretches.Shifts[stretch] : stretches.PlacesOf(ticks)[0];
        }

        // Whether a record's own time has a place on the clock, as
        // Test-PlacedByOwnTime says it of one record, and why. TimeField is a name
        // of noctuary's own tables, so it is compared as it is.
        public bool HasPlace(KeptRecord record) {
            if (record.TimeField == "TimeCreated") { return true; }
            return writtenKnownUtc && utcFields.Contains(record.Kinds[0] + "|" + record.TimeField);
        }

        // The records whose own time has a place, each once, whatever kinds it has.
        public List<object> RecordsWithPlace(Dictionary<string, List<object>> recordsByKind, CancellationToken stop) {
            List<object> found = new List<object>();
            HashSet<int> seen = new HashSet<int>();
            foreach (List<object> records in recordsByKind.Values) {
                for (int i = 0; i < records.Count; i++) {
                    if (i % RecordsBetweenChecks == 0) { stop.ThrowIfCancellationRequested(); }
                    KeptRecord record = ReadRecord(records[i]);
                    if (seen.Add(record.Id) && HasPlace(record)) { found.Add(record); }
                }
            }
            return found;
        }

        // Those of the records whose own time is of the one installation's clock.
        // records: RecordsWithPlace's. A record with no time is of neither.
        public List<object> OfClock(IList records, bool ofPrevious, CancellationToken stop) {
            List<object> found = new List<object>();
            for (int i = 0; i < records.Count; i++) {
                if (i % RecordsBetweenChecks == 0) { stop.ThrowIfCancellationRequested(); }
                KeptRecord record = ReadRecord(records[i]);
                if (record.Time != null && IsOfPreviousClock(record, record.Time.Value.Ticks) == ofPrevious) { found.Add(record); }
            }
            return found;
        }

        // The places of each record's own time.
        public WrittenPlaces WrittenPlacesOf(IList records, CancellationToken stop) {
            WrittenPlaces written = new WrittenPlaces { Smallest = new long[records.Count] };
            for (int i = 0; i < records.Count; i++) {
                if (i % RecordsBetweenChecks == 0) { stop.ThrowIfCancellationRequested(); }
                KeptRecord record = ReadRecord(records[i]);
                if (record.Time == null) { written.Smallest[i] = -1; continue; }
                long ticks = record.Time.Value.Ticks;
                Stretches stretches = StretchesOf(record, ticks);
                int stretch = stretches.OnlyStretchOf(ticks);
                if (stretch >= 0) { written.Smallest[i] = ticks - stretches.Shifts[stretch]; continue; }
                long[] places = stretches.PlacesOf(ticks);
                written.Smallest[i] = places[0];
                if (places.Length > 1) { written.Several[record.Id] = places; }
            }
            return written;
        }

        // Gives each record its place, of several the first, and its boot span,
        // and puts each kind's records in the clock's order. records: $Run.Records,
        // each at its Id. several, settled, spanStarts, logStart: the host's
        // clock's. A record below Windows.old is in none of these spans, but in one
        // of its own installation's (SpanOfPrevious); one with several places is in
        // its first's, which Invoke-HostClock then looks at again. counts: the
        // records done and their number. A stop can leave the lists half filled:
        // the run ends with it.
        public void PutInOrder(IList records, Dictionary<string, List<object>> recordsByKind, Dictionary<int, long[]> several, Dictionary<int, long> settled,
                long[] spanStarts, long logStart, long[] counts, CancellationToken stop) {
            counts[1] = records.Count;
            long[] places = WrittenPlacesOf(records, stop).Smallest;
            foreach (KeyValuePair<int, long[]> entry in several) { places[entry.Key] = entry.Value[0]; }
            foreach (KeyValuePair<int, long> entry in settled) { places[entry.Key] = entry.Value; }

            Dictionary<Hashtable, int> fileNumbers = new Dictionary<Hashtable, int>(); // each file's, in the order the files were read
            Position[] order = new Position[records.Count];
            for (int i = 0; i < order.Length; i++) {
                KeptRecord record = ReadRecord(records[i]);
                int fileNumber;
                if (!fileNumbers.TryGetValue(record.File, out fileNumber)) {
                    fileNumber = fileNumbers.Count;
                    fileNumbers.Add(record.File, fileNumber);
                }
                order[i] = new Position { Place = HasPlace(record) ? places[i] : -1, FileNumber = fileNumber, RecordNumber = record.RecordNumber, Index = i };
            }
            Array.Sort(order);

            foreach (List<object> list in recordsByKind.Values) { list.Clear(); }
            int spansBegun = 0;
            for (int i = 0; i < order.Length; i++) {
                KeptRecord record = ReadRecord(records[order[i].Index]);
                long place = order[i].Place;
                while (spansBegun < spanStarts.Length && spanStarts[spansBegun] <= place) { spansBegun++; }
                // The number of a place's span as Get-BootSpan gives it.
                bool inSpan = place >= 0 && logStart >= 0 && place >= logStart && record.Installation != "previous";
                record.OrderTicks = place;
                record.BootSpan = inSpan ? spansBegun : SpanOfPrevious(record, place);
                foreach (string kind in record.Kinds) { recordsByKind[kind].Add(record); }
                if ((i + 1) % RecordsBetweenChecks == 0) {
                    Interlocked.Add(ref counts[0], RecordsBetweenChecks);
                    stop.ThrowIfCancellationRequested();
                }
            }
            Interlocked.Add(ref counts[0], order.Length % RecordsBetweenChecks);
        }

        // The number of the earlier installation's boot span a record is in, -1 for
        // none: from its System log's first record to its last. An event of the
        // current installation is in none, however early its time.
        private int SpanOfPrevious(KeptRecord record, long place) {
            if (previous == null || (record.Installation != "previous" && record.EventId >= 0)) { return -1; }
            if (place < previous.LogStart || place > previous.LogEnd) { return -1; }
            int at = Array.BinarySearch(previous.SpanStarts, place);
            // Not found: the complement of the next larger one's index.
            return previous.FirstSpan + (at < 0 ? ~at : at + 1);
        }

        // Of each file with a record written after a place, the earliest time, in
        // ticks, that one of them has. records: $Run.Records, with their places.
        public static Dictionary<Hashtable, long> EarliestTimesAfter(IList records, long place) {
            Dictionary<Hashtable, long> earliest = new Dictionary<Hashtable, long>();
            foreach (object given in records) {
                KeptRecord record = ReadRecord(given);
                if (record.OrderTicks <= place) { continue; }
                long ticks = record.Time.Value.Ticks;
                long soFar;
                if (!earliest.TryGetValue(record.File, out soFar) || ticks < soFar) { earliest[record.File] = ticks; }
            }
            return earliest;
        }
    }
}
