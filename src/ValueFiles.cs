// SPDX-License-Identifier: 0BSD
// Copyright (C) 2026 by outis
//
// The long values of Details: each goes to a text file of its own in the run
// folder's values\, and its field names the file (ADR 0011).
namespace HELPER_NAMESPACE {
    using System;
    using System.Collections.Generic;
    using System.Globalization;
    using System.IO;
    using System.Text;

    // One of the files.
    public sealed class ValueFile {
        public string FileName;
        public int Bytes;         // as written
        public Exception Failure; // why it could not be written, else null
    }

    public sealed class ValueFiles {
        private readonly string folder;
        private readonly int longValueLength;
        private readonly int labelLength;
        private readonly Dictionary<string, ValueFile> fileOfValue = new Dictionary<string, ValueFile>();
        private readonly HashSet<string> names = new HashSet<string>(StringComparer.OrdinalIgnoreCase);
        public readonly List<ValueFile> Files = new List<ValueFile>(); // in the order they were written

        // folder: made with the first file, so it is there only where Files has one.
        // A value over longValueLength characters is a long one; a file's name has
        // no more than labelLength of its label.
        public ValueFiles(string folder, int longValueLength, int labelLength) {
            this.folder = folder;
            this.longValueLength = longValueLength;
            this.labelLength = labelLength;
        }

        public bool HasLongValue(List<Detail> details) {
            return details.Exists(delegate(Detail detail) { return detail.Value.Length > longValueLength; });
        }

        // Puts each long value of a row's Details in a file: its entry's Value
        // becomes its length and the file, and nothing of the value stays, since a
        // start of it could be taken for the whole. A value met before has its file
        // already, named for its first row, so the rows are to come in the order
        // they are written in.
        public void Move(Row row, List<Detail> details) {
            foreach (Detail detail in details) {
                string value = detail.Value;
                if (value.Length <= longValueLength) { continue; }
                ValueFile file;
                if (!fileOfValue.TryGetValue(value, out file)) {
                    file = Write(value, BaseNameOf(row, detail.Label));
                    fileOfValue.Add(value, file);
                }
                detail.File = @"values\" + file.FileName;
                detail.Length = value.Length;
                detail.Value = "(" + OutputText.OfCount(value.Length) + " characters, whole in " + detail.File + ")";
            }
        }

        // The name of a value's file without its number and .txt: the row's time,
        // with no Z where it is not known to be UTC, and the field's label, every
        // run of anything but A to Z, a to z and digits a hyphen. No value of the
        // evidence names a file.
        public string BaseNameOf(Row row, string label) {
            string stamp = "no-time";
            if (row.Time != null) { stamp = OutputText.OfTime(row.Time.Value, row.TimeKnownUtc).Replace("-", "").Replace(":", ""); }
            StringBuilder part = new StringBuilder();
            foreach (char one in label) {
                if ((one >= 'A' && one <= 'Z') || (one >= 'a' && one <= 'z') || (one >= '0' && one <= '9')) { part.Append(one); }
                else if (part.Length == 0 || part[part.Length - 1] != '-') { part.Append('-'); }
            }
            string labelPart = part.ToString(0, Math.Min(part.Length, labelLength)).Trim('-');
            return stamp + "_" + (labelPart == "" ? "value" : labelPart);
        }

        // UTF-8 without a byte order mark, nothing added. A file already there is
        // never written over. One that cannot be written stops no run: an antivirus
        // product can refuse a value that is an attacker's script, and
        // Invoke-ValueFileCheck tells it.
        private ValueFile Write(string value, string baseName) {
            string name = baseName + ".txt";
            for (int number = 2; !names.Add(name); number++) { name = baseName + "_" + number.ToString(CultureInfo.InvariantCulture) + ".txt"; }
            byte[] bytes = new UTF8Encoding(false).GetBytes(value);
            ValueFile file = new ValueFile { FileName = name, Bytes = bytes.Length };
            Files.Add(file);
            if (Files.Count == 1) { Directory.CreateDirectory(folder); }
            try {
                using (FileStream stream = File.Open(folder + Path.DirectorySeparatorChar + name, FileMode.CreateNew, FileAccess.Write, FileShare.Read)) {
                    stream.Write(bytes, 0, bytes.Length);
                }
            } catch (IOException failure) { file.Failure = failure; }
            catch (UnauthorizedAccessException failure) { file.Failure = failure; }
            return file;
        }
    }
}
