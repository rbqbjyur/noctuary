// SPDX-License-Identifier: 0BSD
// Copyright (C) 2026 by outis
//
// One output file of EvtxECmd read line by line (Read-EventLogOutput): each line
// counted for the event log it is of, and made a ToolRecord where it is kept.
namespace HELPER_NAMESPACE {
    using System;
    using System.Collections;
    using System.Collections.Generic;
    using System.Globalization;
    using System.IO;
    using System.Text;
    using System.Threading;

    // What the lines of one event log say of it: the fields of its record in
    // $Run.ToolOutputs that have the same names (New-EventLogOutput says what
    // each holds).
    public sealed class EventLogCounts {
        public int Lines;
        public int Kept;
        public int LeftOutByWindow;
        public readonly List<string> Problems = new List<string>();
        public long LiveLines;
        public readonly HashSet<long> LiveNumbers = new HashSet<long>();
        public bool HoldsOtherChannel;
        public long? OtherChannelLiveLine;
        public long? HighestSystemRecordId;
        internal Hashtable File;
        internal bool IsLoose;
    }

    public sealed class EventLogOutputReader : IDisposable {
        private readonly StreamReader file;
        private readonly string outputFile;
        private readonly PlainLineReader lineReader;
        private readonly string timeForm;
        private readonly List<object> records;
        private readonly Dictionary<string, EventLogCounts> countsByPath = new Dictionary<string, EventLogCounts>(StringComparer.Ordinal);
        private bool hasDateWindow;
        private DateTime windowStart = DateTime.MinValue;
        private DateTime windowEnd = DateTime.MaxValue;
        private readonly HashSet<long> eventsLeftOutByWindow = new HashSet<long>();

        public long Lines;        // the lines read; the last one's number
        public long TimesNotRead; // as New-EventLogOutput says, and Unplaced
        public readonly List<string> Unplaced = new List<string>();
        public string OddLine;    // the line ReadToOddLine stopped at

        // path: the file; outputFile: the same from the run folder, for the
        // records; timeForm: the form of a time in it ($ToolTimeForms); records:
        // $Run.EventRecords, where each record kept is added.
        public EventLogOutputReader(string path, string outputFile, PlainLineReader lineReader, string timeForm, List<object> records) {
            file = new StreamReader(path, Encoding.UTF8);
            this.outputFile = outputFile;
            this.lineReader = lineReader;
            this.timeForm = timeForm;
            this.records = records;
        }

        // One of the event logs the output is of, by the path EvtxECmd was given.
        public EventLogCounts AddEventLog(string readPath, Hashtable file, bool isLoose) {
            EventLogCounts counts = new EventLogCounts { File = file, IsLoose = isLoose };
            countsByPath.Add(readPath, counts);
            return counts;
        }

        // The run's date window, a bound null where not given, and the events
        // whose records it leaves out by their TimeCreated ($EventsToRead).
        public void SetDateWindow(DateTime? start, DateTime? end, long[] eventIds) {
            hasDateWindow = true;
            if (start.HasValue) { windowStart = start.Value; }
            if (end.HasValue) { windowEnd = end.Value; }
            eventsLeftOutByWindow.UnionWith(eventIds);
        }

        // Reads on to the next line that is not in the plain form, which the
        // caller reads and hands back by TakeValues or TakeProblem before it
        // calls again. False at the file's end. A stop is seen before each line: no
        // line takes long, since each holds one event record.
        public bool ReadToOddLine(CancellationToken stop) {
            while (true) {
                stop.ThrowIfCancellationRequested();
                OddLine = file.ReadLine();
                if (OddLine == null) { return false; }
                Lines++;
                Hashtable values = lineReader.Read(OddLine);
                if (values == null) { return true; }
                TakeValues(values);
            }
        }

        // The values of the line just read, which is of the form tested.
        public void TakeValues(Hashtable values) {
            EventLogCounts counts;
            if (!countsByPath.TryGetValue((string)values["SourceFile"], out counts)) {
                AddUnplaced("its SourceFile is no file EvtxECmd was given");
                return;
            }
            counts.Lines++;
            if (!values.ContainsKey("Recovered") && !(bool)values["HiddenRecord"]) {
                counts.LiveLines++;
                counts.LiveNumbers.Add(Convert.ToInt64(values["RecordNumber"], CultureInfo.InvariantCulture));
                if (counts.IsLoose) { AddLooseLogRecord(counts, (string)values["Channel"], (string)values["EventRecordId"]); }
            }
            ToolRecord record = new ToolRecord {
                Tool = "EvtxECmd", File = counts.File, OutputFile = outputFile, Line = Lines, Values = values, TimeText = (string)values["TimeCreated"]
            };
            record.TimeUtc = ReadTime(record.TimeText);
            if (hasDateWindow) {
                record.WindowPlacement = PlaceInWindow(record.TimeUtc);
                if (record.WindowPlacement == "Outside" && eventsLeftOutByWindow.Contains(Convert.ToInt64(values["EventId"], CultureInfo.InvariantCulture))) {
                    counts.LeftOutByWindow++;
                    return;
                }
            }
            if (record.TimeText != null && record.TimeUtc == null) { TimesNotRead++; }
            counts.Kept++;
            records.Add(record);
        }

        // Why the line just read is not of the form tested, and the file it
        // names, as far as either can be told.
        public void TakeProblem(string problem, string sourceFile) {
            EventLogCounts counts;
            if (sourceFile == null || !countsByPath.TryGetValue(sourceFile, out counts)) { AddUnplaced(problem); return; }
            counts.Lines++;
            counts.Problems.Add(AtThisLine(problem));
        }

        private void AddUnplaced(string why) { Unplaced.Add(AtThisLine(why)); }

        private string AtThisLine(string text) { return Lines.ToString(CultureInfo.InvariantCulture) + ": " + text; }

        // As ConvertFrom-ToolTimeText reads it: to the tick, of kind Utc; null for
        // a text of another form.
        private DateTime? ReadTime(string text) {
            DateTime time;
            if (DateTime.TryParseExact(text, timeForm, CultureInfo.InvariantCulture, DateTimeStyles.AssumeUniversal | DateTimeStyles.AdjustToUniversal, out time)) { return time; }
            return null;
        }

        // As Get-DateWindowPlacement places a time known to be UTC.
        private string PlaceInWindow(DateTime? time) {
            if (!time.HasValue) { return "NoTime"; }
            return time.Value < windowStart || time.Value > windowEnd ? "Outside" : "Inside";
        }

        // What one live record of a loose log tells Find-LooseSystemLog, whatever
        // the date window. One that names no channel tells nothing. LiveLines
        // counts this record already.
        private static void AddLooseLogRecord(EventLogCounts counts, string channel, string eventRecordId) {
            if (channel == null || EqualsInPowerShell(channel, "")) { return; }
            if (!EqualsInPowerShell(channel, "System")) {
                if (!counts.HoldsOtherChannel) {
                    counts.OtherChannelLiveLine = counts.LiveLines;
                    counts.HoldsOtherChannel = true;
                }
                return;
            }
            long number; // 0 of a text that is no number
            long.TryParse(eventRecordId, NumberStyles.None, CultureInfo.InvariantCulture, out number);
            if (counts.HighestSystemRecordId == null || number > counts.HighestSystemRecordId) { counts.HighestSystemRecordId = number; }
        }

        // As PowerShell's -eq compares two texts, which passes over a NUL and other
        // characters with no weight of their own.
        private static bool EqualsInPowerShell(string one, string other) {
            return string.Compare(one, other, CultureInfo.InvariantCulture, CompareOptions.IgnoreCase) == 0;
        }

        public void Dispose() { file.Dispose(); }
    }
}
