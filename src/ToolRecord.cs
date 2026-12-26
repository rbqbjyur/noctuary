// SPDX-License-Identifier: 0BSD
// Copyright (C) 2026 by outis
//
// One record a tool wrote, as every later step reads it (New-ToolRecord).
namespace HELPER_NAMESPACE {
    using System;
    using System.Collections;

    public sealed class ToolRecord : FieldsByName<ToolRecord> {
        public string Tool;            // the tool that wrote it
        public Hashtable File;         // the file it is from: its record in $Run.FilesToRead
        public string OutputFile;      // its place in the tool output: the file, from the run folder,
        public long Line;              // and the line, from 1
        public Hashtable AlsoAt;       // its place in the other reading of a dirty hive, @{ OutputFile; Line }, where that holds it too, else null
        public string ValueSource;     // a registry value's: which reading of its hive holds it (change 1-recmd); null for an event record
        // the tool's keys to their values, as written; a key the tool left out is not in it. new: a Hashtable has Values of its own
        public new Hashtable Values;
        public string TimeText;        // the record's own time as the tool wrote it, or null
        public DateTime? TimeUtc;      // the same as a time; null where none was written, or not in the form tested
        public string WindowPlacement; // "Inside" or "Outside" the date window by that time, "NoTime" where it has none; null with no date window,
                                       // and for PECmd's
        // By Join-RepeatedEventRecord, of an event record alone; null for any other:
        public object[] HeldAt;        // every place it is held at (New-HeldPlace), its own first, where several files hold the same record
        public object[] AlikeIn;       // the other files that hold a record like it but not the same (Get-AlikeFile)
    }
}
