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

        // The clock's stretches (New-ClockMap): each one's bounds and its shift.
        private readonly long[] froms;
        private readonly long[] tos;
        private readonly long[] shifts;
        // All time cut wherever a stretch begins or has ended: where each part
        // starts, ascending, and the one stretch that holds all of it, or -1
        // for none or several. A log can hold thousands of steps, so the few
        // times in no stretch or in several alone are looked up stretch by
        // stretch.
        private readonly long[] partStarts;
        private readonly int[] partStretches;
        private readonly HashSet<string> utcFields;
        private readonly bool writtenKnownUtc;

        // clockMap, utcFields, writtenKnownUtc: the host's clock's Map, UtcFields
        // and WrittenKnownUtc (New-EmptyHostClock).
        public HostClockPlaces(IList clockMap, HashSet<string> utcFields, bool writtenKnownUtc) {
            this.utcFields = utcFields;
            this.writtenKnownUtc = writtenKnownUtc;
            froms = new long[clockMap.Count];
            tos = new long[clockMap.Count];
            shifts = new long[clockMap.Count];
            List<long> edges = new List<long>();
            List<int> changes = new List<int>(); // at each edge, the number from 1 of the stretch that begins there, less than 0 of one that has ended
            for (int i = 0; i < clockMap.Count; i++) {
                IDictionary stretch = (IDictionary)clockMap[i];
                froms[i] = ReadTicks(stretch["From"]);
                tos[i] = ReadTicks(stretch["To"]);
                shifts[i] = ReadTicks(stretch["Shift"]);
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

        private static long ReadTicks(object value) {
            return (long)LanguagePrimitives.ConvertTo(value, typeof(long), CultureInfo.InvariantCulture);
        }

        // PowerShell can hand an object on in a wrapper of its own.
        private static KeptRecord ReadRecord(object given) {
            PSObject wrapped = given as PSObject;
            return (KeptRecord)(wrapped == null ? given : wrapped.BaseObject);
        }

        // Every place of a time, as Get-OrderTicks gives them, which the steps in
        // PowerShell ask for one time.
        public long[] PlacesOf(long ticks) {
            SortedSet<long> places = new SortedSet<long>();
            long nearestDistance = long.MaxValue;
            long nearestBound = 0;
            long nearestPlace = 0;
            for (int i = 0; i < froms.Length; i++) {
                if (ticks >= froms[i] && ticks <= tos[i]) { places.Add(ticks - shifts[i]); }
                foreach (long bound in new long[] { froms[i], tos[i] }) {
                    long distance = Math.Abs(ticks - bound);
                    if (distance < nearestDistance || (distance == nearestDistance && bound < nearestBound)) {
                        nearestDistance = distance;
                        nearestBound = bound;
                        nearestPlace = bound - shifts[i];
                    }
                }
            }
            if (places.Count == 0) { places.Add(nearestPlace); }
            long[] ascending = new long[places.Count];
            places.CopyTo(ascending);
            return ascending;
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

        // The places of each record's own time.
        public WrittenPlaces WrittenPlacesOf(IList records, CancellationToken stop) {
            WrittenPlaces written = new WrittenPlaces { Smallest = new long[records.Count] };
            for (int i = 0; i < records.Count; i++) {
                if (i % RecordsBetweenChecks == 0) { stop.ThrowIfCancellationRequested(); }
                KeptRecord record = ReadRecord(records[i]);
                if (record.Time == null) { written.Smallest[i] = -1; continue; }
                long ticks = record.Time.Value.Ticks;
                int part = Array.BinarySearch(partStarts, ticks);
                // Not found: the complement of the next larger one's index.
                if (part < 0) { part = ~part - 1; }
                int stretch = partStretches[part];
                if (stretch >= 0) { written.Smallest[i] = ticks - shifts[stretch]; continue; }
                long[] places = PlacesOf(ticks);
                written.Smallest[i] = places[0];
                if (places.Length > 1) { written.Several[record.Id] = places; }
            }
            return written;
        }

        // Gives each record its place, of several the first, and its boot span,
        // and puts each kind's records in the clock's order. records: $Run.Records,
        // each at its Id. several, settled, spanStarts, logStart: the host's
        // clock's. A record below Windows.old is in no span; one with several places is
        // in its first's, which Invoke-HostClock then looks at again. counts: the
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
                record.BootSpan = inSpan ? spansBegun : -1;
                foreach (string kind in record.Kinds) { recordsByKind[kind].Add(record); }
                if ((i + 1) % RecordsBetweenChecks == 0) {
                    Interlocked.Add(ref counts[0], RecordsBetweenChecks);
                    stop.ThrowIfCancellationRequested();
                }
            }
            Interlocked.Add(ref counts[0], order.Length % RecordsBetweenChecks);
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
