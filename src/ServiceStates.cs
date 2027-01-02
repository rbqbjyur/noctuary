// SPDX-License-Identifier: 0BSD
// Copyright (C) 2026 by outis
//
// What the Service Control Manager wrote of each service's state (System 7036), in
// the order of each log: the start a stop ended, and whether a start was the
// service's first since Windows started. The records' numbers tell the order, never
// their times; a service is told by its key name in the record's bytes, never by the
// name shown.
namespace Noctuary.Helpers {
    using System;
    using System.Collections;
    using System.Collections.Generic;
    using System.Threading;

    public sealed class ServiceStates {
        public const string StateKind = "System 7036";
        private const string WindowsStartKind = "Kernel-General 12";
        private const string Running = "4";
        private const string Stopped = "1";

        // What a log says of one service since the last start of Windows in it.
        private sealed class LastState { public KeptRecord Record; public string State; public bool HasRun; }

        private readonly Dictionary<int, KeptRecord> startOfStop = new Dictionary<int, KeptRecord>();       // by the stop's Id
        private readonly Dictionary<int, KeptRecord> windowsStartOfFirst = new Dictionary<int, KeptRecord>(); // by the Id of a service's first start
        private readonly Dictionary<string, KeptRecord> lastStartOf = new Dictionary<string, KeptRecord>();  // by LogAndService

        // recordsByKind: $Run's, null where no step has made it. A record with no
        // number, or a recovered one, whose number says nothing, is in no order.
        public ServiceStates(IDictionary recordsByKind, CancellationToken stop) {
            RecordsOfKinds records = new RecordsOfKinds(recordsByKind, null, stop);
            Dictionary<string, List<KeptRecord>> byLog = new Dictionary<string, List<KeptRecord>>();
            foreach (string kind in new string[] { StateKind, WindowsStartKind }) {
                foreach (KeptRecord record in records.Of(kind)) {
                    if (record.RecordNumber < 0 || !string.IsNullOrEmpty(record.Recovered)) { continue; }
                    List<KeptRecord> ofLog;
                    if (!byLog.TryGetValue(LogOf(record), out ofLog)) { byLog.Add(LogOf(record), ofLog = new List<KeptRecord>()); }
                    ofLog.Add(record);
                }
            }
            foreach (List<KeptRecord> ofLog in byLog.Values) {
                ofLog.Sort(delegate(KeptRecord one, KeptRecord other) { return one.RecordNumber.CompareTo(other.RecordNumber); });
                ReadLog(ofLog);
            }
        }

        private void ReadLog(List<KeptRecord> inOrder) {
            KeptRecord windowsStart = null;
            Dictionary<string, LastState> lastOf = new Dictionary<string, LastState>(StringComparer.OrdinalIgnoreCase);
            foreach (KeptRecord record in inOrder) {
                if (Array.IndexOf(record.Kinds, WindowsStartKind) >= 0) {
                    windowsStart = record;
                    lastOf.Clear();
                    continue;
                }
                string service, state;
                if (!ReadState(record, out service, out state)) { continue; }
                LastState last;
                if (!lastOf.TryGetValue(service, out last)) { lastOf.Add(service, last = new LastState()); }
                if (state == Stopped && last.State == Running) { startOfStop.Add(record.Id, last.Record); }
                if (state == Running) {
                    if (!last.HasRun && windowsStart != null) { windowsStartOfFirst.Add(record.Id, windowsStart); }
                    last.HasRun = true;
                    lastStartOf[LogAndService(record, service)] = record;
                }
                last.Record = record;
                last.State = state;
            }
        }

        // The start of the run that a stop ended: the service's state before it in the
        // log, where that is running and no start of Windows lies between; else null.
        public KeptRecord StartOf(KeptRecord stop) { return Find(startOfStop, stop); }

        // The start of Windows after which a service's start is its first in the log;
        // null for any other record.
        internal KeptRecord WindowsStartOfFirst(KeptRecord start) { return Find(windowsStartOfFirst, start); }

        // Whether the log has a start of the service after this record of it.
        internal bool IsStartedLater(KeptRecord record) {
            string service, state;
            KeptRecord last;
            return ReadState(record, out service, out state) && lastStartOf.TryGetValue(LogAndService(record, service), out last) &&
                last.RecordNumber > record.RecordNumber;
        }

        private static KeptRecord Find(Dictionary<int, KeptRecord> byId, KeptRecord record) {
            KeptRecord found;
            return byId.TryGetValue(record.Id, out found) ? found : null;
        }

        private static bool ReadState(KeptRecord record, out string service, out string state) {
            object bytes;
            record.Fields.TryGetValue("Binary", out bytes);
            string bytesText = PowerShellValue.Unwrap(bytes) as string ?? "";
            service = ServiceFile.NameIn(bytesText);
            state = ServiceFile.StateIn(bytesText);
            return service != "";
        }

        private static string LogOf(KeptRecord record) { return PowerShellValue.ReadText(record.File["InputPath"]); }

        private static string LogAndService(KeptRecord record, string service) { return LogOf(record) + "\n" + service.ToUpperInvariant(); }
    }
}
