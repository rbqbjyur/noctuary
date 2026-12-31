// SPDX-License-Identifier: 0BSD
// Copyright (C) 2026 by outis
//
// One record as stage 2 keeps it, an event (EventRecordKinds.cs) or any other
// (New-KeptRecord). All by 2-row-values/reading bar the last three.
namespace Noctuary.Helpers {
    using System;
    using System.Collections;
    using System.Collections.Generic;

    public sealed class KeptRecord : FieldsByName<KeptRecord> {
        public int Id;              // its place in $Run.Records, from 0
        public string[] Kinds;      // every kind it is ($RecordKinds), an event's own first; never empty
        // By ordinal name: a field's name as the event writes it to its text, a
        // string, or a string[] in document order where the event repeats the
        // name; nothing trimmed, cased or converted. No key: the record left the
        // field out. "": written with no text, or null. The names
        // (src\PayloadFields.cs):
        //   TargetUserName          a named Data item of EventData; its own Name attribute gives no field
        //   Data                    the unnamed Data list, one text as the tool joins it
        //   Binary                  EventData's Binary, its hexadecimal text as written
        //   EventXML/User           nested user data, the path below the user data's root;
        //   EventXML/@Name          an attribute, after @
        //   ProcessingErrorData/... what stands in place of the event's own data where it could not be rendered
        //   Header/ProcessId, Header/UserId   two values of the record's header;
        //   Header/Level, Header/Keywords, Header/Computer   more, on the kinds $HeaderFields names
        // A payload "", and one whose EventData is "", have no field.
        // In PowerShell a value is compared by its characters, with .Length and
        // [string]::Equals: -ceq, -cne, -ccontains and -cin follow the culture,
        // which passes over a NUL, a soft hyphen and others.
        // Of a Prefetch run: Get-PrefetchRun. Of a BAM value: Get-BamValue. Of a launch: Add-LaunchRecord.
        // Of a user's Run box key, two of its fields a string[] in the key's own order: Add-RunBoxRecord.
        public Dictionary<string, object> Fields;
        public DateTime? Time;      // of kind Utc: the record's own time, of an event TimeCreated, when it was written; or null
        public string TimeText;     // the same as the tool wrote it, "" where it wrote none
        public string TimeField;    // what the tables call that time
        public string TimeLabel;    // and its time label: the tool and the tool's name for it
        public int EventId;         // -1 for a record that is no event
        public long RecordNumber;   // -1 where the tool gave none, and for a record that is no event
        public Hashtable File;      // the file it is from, its record in $Run.FilesToRead, never a copy
        public string SourceKey;    // of a registry value, the key Source names after the file; "" for any other record
        public string Installation; // "current" or "previous" (Windows.old), its file's; joins go by time, bar what an upgrade ends (Invoke-HostClock)
        public string OutputFile;   // its place in the kept tool output, the file
        public long Line;           // and the line, from 1
        public string Recovered;    // the tool's word for how it was recovered, "" for any other record
        public string Caveat;       // what the record by itself leaves unsettled, for its row; "" for nothing
        public bool Unasked;        // a launch that nobody need have asked for (Test-UnaskedLaunch): whose it was is not determined
        public string TiePath;      // of a Prefetch run, the path a join compares in place of its field's (Get-PrefetchRun); null for any other record
        public string Placement;    // "" with no date window, else Inside, KeptOnMargin, Outside or NoTime,
                                    // by the time of a row made from it alone (Get-RecordPlacement)
        public DateTime? PeriodStart, PeriodEnd; // of a use in a period (New-UseRecord), its whole period; null for any other record
        public bool PeriodKnownUtc; // whether both are held in UTC
        public object[] HeldAt;     // of an event record that several files hold, every place, its own first; else null (ToolRecord's)
        public object[] AlikeIn;    // the other files that hold an event record like it but not the same; else null (ToolRecord's)
        // By 2-joins/engine:
        public int PartOf = -1;     // of a further part of an event written in parts ($RecordParts), its first part's Id
        // By 2-joins/clock:
        public long OrderTicks = -1; // its own time's place on the host's clock; of several, the smallest; -1 with no time
        public int BootSpan = -1;   // the span in which a logon ID names one logon session, -1 where not established
    }
}
