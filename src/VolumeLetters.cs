// SPDX-License-Identifier: 0BSD
// Copyright (C) 2026 by outis
//
// Which drive letter the volume behind a device number had at the time of a
// record. A number (\Device\HarddiskVolume<n>) names a volume for one mount
// alone: the letter is that of the last System 98 (Ntfs) that names the number
// from the last start of Windows (System 12, Kernel-General) up to the record's
// time. Of one installation, by its own System log.
namespace Noctuary.Helpers {
    using System;
    using System.Collections;
    using System.Collections.Generic;
    using System.Text;
    using System.Text.RegularExpressions;

    public sealed class VolumeLetters {
        // The records 98 of one device, in the order of time, each at one place of
        // both lists.
        private sealed class Mounts {
            public long[] Places;
            public string[] Letters; // null for a volume with no letter, which a 98 names by its GUID
        }

        private static readonly Regex deviceForm = new Regex(@"\A\\Device\\HarddiskVolume[0-9]+\z", RegexOptions.IgnoreCase | RegexOptions.CultureInvariant);
        private static readonly Regex letterForm = new Regex(@"\A[A-Z]:\z", RegexOptions.IgnoreCase | RegexOptions.CultureInvariant);

        private readonly HostClockPlaces clockPlaces; // null before the host's clock is read
        private readonly long[] starts;               // the places Windows started at, ascending
        private readonly Dictionary<string, Mounts> mountsOf = new Dictionary<string, Mounts>(StringComparer.OrdinalIgnoreCase); // by device name

        // startRecords, mountRecords: the KeptRecords of the kinds Kernel-General 12
        // and Ntfs 98. A place in time is one on the host's clock; before that is
        // read (clockPlaces null), the time as written.
        public VolumeLetters(IList startRecords, IList mountRecords, HostClockPlaces clockPlaces) {
            this.clockPlaces = clockPlaces;
            List<long> startPlaces = new List<long>();
            foreach (object item in startRecords) {
                KeptRecord record = (KeptRecord)PowerShellValue.Unwrap(item);
                long place = PlaceOf(record);
                if (place >= 0) { startPlaces.Add(place - WrittenAfterStart(record)); }
            }
            starts = startPlaces.ToArray();
            Array.Sort(starts);

            Dictionary<string, List<KeptRecord>> recordsOf = new Dictionary<string, List<KeptRecord>>(StringComparer.OrdinalIgnoreCase);
            foreach (object item in mountRecords) {
                KeptRecord record = (KeptRecord)PowerShellValue.Unwrap(item);
                string device = ReadField(record, "DeviceName");
                // A shadow copy's name, and a missing one, give no number.
                if (PlaceOf(record) < 0 || !deviceForm.IsMatch(device)) { continue; }
                if (!recordsOf.ContainsKey(device)) { recordsOf.Add(device, new List<KeptRecord>()); }
                recordsOf[device].Add(record);
            }
            foreach (KeyValuePair<string, List<KeptRecord>> ofDevice in recordsOf) {
                List<KeptRecord> inOrder = ofDevice.Value;
                inOrder.Sort(delegate(KeptRecord one, KeptRecord other) {
                    int order = PlaceOf(one).CompareTo(PlaceOf(other));
                    return order != 0 ? order : one.RecordNumber.CompareTo(other.RecordNumber);
                });
                mountsOf.Add(ofDevice.Key, new Mounts {
                    Places = inOrder.ConvertAll<long>(PlaceOf).ToArray(),
                    Letters = inOrder.ConvertAll<string>(delegate(KeptRecord record) {
                        string name = ReadField(record, "DriveName");
                        return letterForm.IsMatch(name) ? name : null;
                    }).ToArray()
                });
            }
        }

        private static string ReadField(KeptRecord record, string name) {
            object held;
            record.Fields.TryGetValue(name, out held);
            return PowerShellValue.Unwrap(held) as string ?? "";
        }

        // How long after the start that its StartTime gives a record 12 was
        // written: a use's period can begin at that start.
        private static long WrittenAfterStart(KeptRecord record) {
            DateTime? start = PayloadTime.Read(ReadField(record, "StartTime"));
            return start.HasValue ? Math.Max(0, record.Time.Value.Ticks - start.Value.Ticks) : 0;
        }

        // The place in time of a record's own time, -1 for none.
        private long PlaceOf(KeptRecord record) {
            if (!record.Time.HasValue) { return -1; }
            return clockPlaces == null ? record.Time.Value.Ticks : record.OrderTicks;
        }

        // Of another time of a record.
        private long PlaceOf(KeptRecord record, DateTime time) {
            if (time == record.Time) { return PlaceOf(record); }
            if (clockPlaces == null) { return time.Ticks; }
            return record.OrderTicks < 0 ? -1 : clockPlaces.FirstPlaceOf(record, time.Ticks);
        }

        // The place in an ascending list of the last one not after a time, -1 for none.
        private static int LastNotAfter(long[] places, long place) {
            int from = 0;
            int to = places.Length;
            while (from < to) {
                int middle = from + (to - from) / 2;
                if (places[middle] <= place) { from = middle + 1; } else { to = middle; }
            }
            return from - 1;
        }

        // Whether the device had that letter then; null where nothing tells: no
        // start before it in the log, no 98 since that start, or one with no letter.
        private bool? HadLetter(string device, string letter, long place) {
            Mounts mounts;
            if (place < 0 || !mountsOf.TryGetValue(device, out mounts)) { return null; }
            int start = LastNotAfter(starts, place);
            int mount = LastNotAfter(mounts.Places, place);
            if (start < 0 || mount < 0 || mounts.Places[mount] < starts[start] || mounts.Letters[mount] == null) { return null; }
            return IsSameLetter(mounts.Letters[mount], letter);
        }

        private static bool IsSameLetter(string one, string other) { return string.Equals(one, other, StringComparison.OrdinalIgnoreCase); }

        // Whether the device a record names had that letter at the record's time;
        // null where nothing tells. Of a use in a period, at its first and its last
        // time: one no is no, and one yes is yes where the other is not told.
        public bool? HadLetter(KeptRecord record, string device, string letter) {
            if (!record.PeriodStart.HasValue || !record.PeriodEnd.HasValue) { return HadLetter(device, letter, PlaceOf(record)); }
            bool? atFirst = HadLetter(device, letter, PlaceOf(record, record.PeriodStart.Value));
            bool? atLast = HadLetter(device, letter, PlaceOf(record, record.PeriodEnd.Value));
            if (atFirst == false || atLast == false) { return false; }
            return atFirst ?? atLast;
        }

        // The same of the volume of a run by Prefetch, whose file's name has a hash
        // made of the program's path with the volume as its device. path: what
        // follows the volume. Null too for a file whose hash takes in more than the
        // path, and for a device no 98 names.
        public bool? HadLetterByHash(KeptRecord run, string path, string letter) {
            string fileName = PowerShellValue.ReadText(run.File["HostPath"] ?? run.File["StoredName"]);
            foreach (string device in mountsOf.Keys) {
                if (fileName.EndsWith("-" + HashOf(device + path) + ".pf", StringComparison.OrdinalIgnoreCase)) { return HadLetter(run, device, letter); }
            }
            return null;
        }

        // The hash in a Prefetch file's name (Windows Vista and later): 314159,
        // then for each byte of the path, in upper case and UTF-16LE, times 37 plus
        // the byte, kept to 32 bits.
        private static string HashOf(string path) {
            uint hash = 314159;
            foreach (byte one in Encoding.Unicode.GetBytes(path.ToUpperInvariant())) { hash = unchecked(hash * 37 + one); }
            return hash.ToString("X8");
        }

        // Whether any 98 gives the device another letter, or that letter to
        // another device.
        public bool IsPairedOtherwise(string device, string letter) {
            foreach (KeyValuePair<string, Mounts> ofDevice in mountsOf) {
                bool isDevice = string.Equals(ofDevice.Key, device, StringComparison.OrdinalIgnoreCase);
                foreach (string held in ofDevice.Value.Letters) {
                    if (held != null && IsSameLetter(held, letter) != isDevice) { return true; }
                }
            }
            return false;
        }
    }
}
