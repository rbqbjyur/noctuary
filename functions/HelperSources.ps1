# SPDX-License-Identifier: 0BSD
# Copyright (C) 2026 by outis
#
# Functions of noctuary, read by noctuary.ps1; not a script to run.

# The C# source of the compiled helpers, bar ConsoleWindow's: a run needs that
# one to end, so it stands in noctuary.ps1, with what each field here means
# (CompiledHelpers). A helper only one file's functions use may stand in that
# file, added in the same way.
$CompiledHelpers += @(
    @{
        # The zip parts of one split zip read as one seekable stream, with
        # nothing joined on disk (ADR 0007: a PowerShell class could not be
        # made to serve; compiled, a 4.25 GiB split zip was read in 15.952 s).
        Name   = 'ZipPartStream'
        Source = @'
namespace HELPER_NAMESPACE {
    using System;
    using System.IO;

    // The zip parts, in order, as one read-only stream that seeks.
    public sealed class ZipPartStream : Stream {
        private readonly FileStream[] parts;
        private readonly long[] starts;
        private readonly long length;
        private long position;

        // Each part opened for reading, others allowed to read only; the
        // stream's length is the parts' lengths at open, added up.
        public ZipPartStream(string[] paths) {
            if (paths == null || paths.Length == 0) { throw new ArgumentException("no zip part given"); }
            parts = new FileStream[paths.Length];
            starts = new long[paths.Length];
            long offset = 0;
            try {
                for (int i = 0; i < paths.Length; i++) {
                    parts[i] = new FileStream(paths[i], FileMode.Open, FileAccess.Read, FileShare.Read);
                    starts[i] = offset;
                    offset += parts[i].Length;
                }
            } catch {
                CloseParts();
                throw;
            }
            length = offset;
        }

        public override bool CanRead { get { return true; } }
        public override bool CanSeek { get { return true; } }
        public override bool CanWrite { get { return false; } }
        public override long Length { get { return length; } }
        public override long Position {
            get { return position; }
            set {
                if (value < 0) { throw new ArgumentOutOfRangeException("value"); }
                position = value;
            }
        }

        public override void Flush() { }
        public override void SetLength(long value) { throw new NotSupportedException("a read-only stream"); }
        public override void Write(byte[] buffer, int offset, int count) { throw new NotSupportedException("a read-only stream"); }

        public override long Seek(long offset, SeekOrigin origin) {
            long target;
            if (origin == SeekOrigin.Begin) { target = offset; }
            else if (origin == SeekOrigin.Current) { target = position + offset; }
            else { target = length + offset; }
            if (target < 0) { throw new IOException("a seek before the stream's start"); }
            position = target;
            return target;
        }

        // Reads across the parts' boundaries until count bytes or the end,
        // never past a part's length at open (a part grown since is read
        // only as far as it was). A part that ends before that length throws.
        public override int Read(byte[] buffer, int offset, int count) {
            if (buffer == null) { throw new ArgumentNullException("buffer"); }
            if (offset < 0 || count < 0 || offset + count > buffer.Length) { throw new ArgumentOutOfRangeException("count"); }
            int total = 0;
            while (count > 0 && position < length) {
                int index = PartAt(position);
                FileStream part = parts[index];
                long partEnd = (index + 1 < parts.Length) ? starts[index + 1] : length;
                int wanted = (int)Math.Min((long)count, partEnd - position);
                part.Position = position - starts[index];
                int read = part.Read(buffer, offset, wanted);
                if (read <= 0) { throw new EndOfStreamException("zip part " + (index + 1) + " ended before its length"); }
                position += read;
                offset += read;
                count -= read;
                total += read;
            }
            return total;
        }

        private int PartAt(long at) {
            for (int i = parts.Length - 1; i >= 0; i--) {
                if (at >= starts[i]) { return i; }
            }
            return 0;
        }

        private void CloseParts() {
            foreach (FileStream part in parts) {
                if (part != null) { part.Dispose(); }
            }
        }

        protected override void Dispose(bool disposing) {
            if (disposing) { CloseParts(); }
            base.Dispose(disposing);
        }
    }
}
'@
    }
    @{
        # Where a path leads: Windows' final path for an open file or folder.
        # Nothing in PowerShell 5.1 or the .NET Framework gives it, and
        # comparing paths as text let a \\?\ path into the Windows folder
        # past the check (round 0.2.2). A share's final path is its server's
        # name for it, so a share of this machine is traced to its folder by
        # the identity Windows gives a file: its volume's serial number, its
        # file index and its creation time, the same through a share and on
        # the volume (seen on Windows 11, 2026-12-21).
        Name   = 'FinalPath'
        Source = @'
namespace HELPER_NAMESPACE {
    using System;
    using System.Collections.Generic;
    using System.ComponentModel;
    using System.IO;
    using System.Runtime.InteropServices;
    using System.Text;
    using Microsoft.Win32.SafeHandles;

    public static class FinalPath {
        private const uint NoAccess = 0;                       // the name only: no content, no attribute read
        private const uint ShareReadWriteDelete = 0x7;
        private const uint OpenExisting = 3;
        private const uint FlagBackupSemantics = 0x02000000;   // needed to open a folder
        private const uint VolumeNameNt = 0x2;                 // \Device\<volume>\..., with or without a drive letter
        private const int LongestPath = 32768;                 // Windows' longest path, its closing NUL included
        private const string NetworkPrefix = @"\Device\Mup\";   // a network path's final path, whatever its server
        private const int NoMoreFiles = 18;                    // ERROR_NO_MORE_FILES: the last volume was the one before
        private const uint FailCriticalErrors = 0x1;           // no dialogue for a drive with no medium in it

        [StructLayout(LayoutKind.Sequential)]
        private struct FileInformation {                       // BY_HANDLE_FILE_INFORMATION
            public uint Attributes;
            public uint CreatedLow;
            public uint CreatedHigh;
            public uint AccessedLow;
            public uint AccessedHigh;
            public uint WrittenLow;
            public uint WrittenHigh;
            public uint VolumeSerial;
            public uint SizeHigh;
            public uint SizeLow;
            public uint Links;
            public uint IndexHigh;
            public uint IndexLow;
        }

        [StructLayout(LayoutKind.Sequential)]
        private struct FileIdDescriptor {                      // FILE_ID_DESCRIPTOR, its union 16 bytes long
            public uint Size;
            public int Type;                                   // 0: a 64-bit file index
            public ulong Index;
            public ulong Unused;
        }

        [DllImport("kernel32.dll", CharSet = CharSet.Unicode, SetLastError = true, EntryPoint = "CreateFileW")]
        private static extern SafeFileHandle CreateFile(string name, uint access, uint share, IntPtr security,
            uint disposition, uint flags, IntPtr template);

        [DllImport("kernel32.dll", CharSet = CharSet.Unicode, SetLastError = true, EntryPoint = "GetFinalPathNameByHandleW")]
        private static extern uint GetFinalPathNameByHandle(SafeFileHandle file, StringBuilder path, uint length, uint flags);

        [DllImport("kernel32.dll", SetLastError = true)]
        private static extern bool GetFileInformationByHandle(SafeFileHandle file, out FileInformation information);

        [DllImport("kernel32.dll", SetLastError = true)]
        private static extern SafeFileHandle OpenFileById(SafeFileHandle onVolume, ref FileIdDescriptor id, uint access,
            uint share, IntPtr security, uint flags);

        [DllImport("kernel32.dll", CharSet = CharSet.Unicode, SetLastError = true, EntryPoint = "GetVolumeInformationW")]
        private static extern bool GetVolumeInformation(string root, IntPtr label, uint labelLength, out uint serial,
            out uint longestName, out uint flags, IntPtr fileSystem, uint fileSystemLength);

        [DllImport("kernel32.dll", CharSet = CharSet.Unicode, SetLastError = true, EntryPoint = "FindFirstVolumeW")]
        private static extern IntPtr FindFirstVolume(StringBuilder root, uint length);

        [DllImport("kernel32.dll", CharSet = CharSet.Unicode, SetLastError = true, EntryPoint = "FindNextVolumeW")]
        private static extern bool FindNextVolume(IntPtr search, StringBuilder root, uint length);

        [DllImport("kernel32.dll")]
        private static extern bool FindVolumeClose(IntPtr search);

        [DllImport("kernel32.dll")]
        private static extern bool SetThreadErrorMode(uint mode, out uint previousMode);

        // The final path of the file or folder at path, every junction, link
        // and drive mapping followed, and a share of this machine traced to
        // its folder. Throws Win32Exception where it cannot be opened or has
        // no such path, IOException where it is on a volume of this machine
        // but cannot be traced there.
        public static string Of(string path) {
            using (SafeFileHandle file = Open(path)) {
                string finalPath = NameOf(file);
                if (!finalPath.StartsWith(NetworkPrefix, StringComparison.OrdinalIgnoreCase)) { return finalPath; }
                return OnThisMachine(file) ?? finalPath;
            }
        }

        // The identity of the file or folder at path as one text, the same
        // whatever path it was opened by; null where its server gives none.
        // Throws Win32Exception where it cannot be opened.
        public static string IdentityOf(string path) {
            using (SafeFileHandle file = Open(path)) {
                FileInformation information;
                if (!GetFileInformationByHandle(file, out information) || !HasIndex(information)) { return null; }
                return Identity(information);
            }
        }

        private static SafeFileHandle Open(string path) {
            SafeFileHandle file = CreateFile(path, NoAccess, ShareReadWriteDelete, IntPtr.Zero,
                OpenExisting, FlagBackupSemantics, IntPtr.Zero);
            if (file.IsInvalid) { throw new Win32Exception(Marshal.GetLastWin32Error()); }
            return file;
        }

        private static string NameOf(SafeFileHandle file) {
            StringBuilder finalPath = new StringBuilder(LongestPath);
            uint length = GetFinalPathNameByHandle(file, finalPath, (uint)finalPath.Capacity, VolumeNameNt);
            if (length == 0) { throw new Win32Exception(Marshal.GetLastWin32Error()); }
            if (length >= finalPath.Capacity) { throw new InvalidOperationException("a final path longer than Windows allows"); }
            return finalPath.ToString();
        }

        private static bool HasIndex(FileInformation information) {
            return information.IndexHigh != 0 || information.IndexLow != 0;
        }

        private static string Identity(FileInformation information) {
            return String.Format("{0:x8} {1:x8}{2:x8} {3:x8}{4:x8}", information.VolumeSerial,
                information.IndexHigh, information.IndexLow, information.CreatedHigh, information.CreatedLow);
        }

        // The final path on this machine of a file opened through a network
        // path: that of the file of the same identity on a volume here with
        // its volume's serial number. Null where there is none, so that the
        // file is another machine's. Throws IOException where a volume has
        // the number and cannot say, or two hold such a file (a volume and
        // its copy).
        private static string OnThisMachine(SafeFileHandle file) {
            FileInformation wanted;
            if (!GetFileInformationByHandle(file, out wanted) || !HasIndex(wanted)) { return null; }
            FileIdDescriptor id = new FileIdDescriptor();
            id.Size = (uint)Marshal.SizeOf(typeof(FileIdDescriptor));
            id.Index = ((ulong)wanted.IndexHigh << 32) | wanted.IndexLow;
            string traced = null;
            foreach (string root in VolumesWithSerial(wanted.VolumeSerial)) {
                using (SafeFileHandle volume = Open(root))
                using (SafeFileHandle found = OpenFileById(volume, ref id, NoAccess, ShareReadWriteDelete, IntPtr.Zero, FlagBackupSemantics)) {
                    if (found.IsInvalid) {
                        int error = Marshal.GetLastWin32Error();
                        if (error == 2 || error == 3 || error == 87) { continue; }   // no file of that index
                        throw new IOException("it is on a volume of this machine that cannot open a folder by its index (Windows error " +
                            error + "): give its path on this machine, not a share's");
                    }
                    FileInformation information;
                    if (!GetFileInformationByHandle(found, out information)) { throw new Win32Exception(Marshal.GetLastWin32Error()); }
                    if (Identity(information) != Identity(wanted)) { continue; }
                    if (traced != null) {
                        throw new IOException("two volumes of this machine hold it, one a copy of the other: give its path on this machine, not a share's");
                    }
                    traced = NameOf(found);
                }
            }
            return traced;
        }

        // The roots (\\?\Volume{...}\) of this machine's volumes that have
        // the serial number; one that gives none (no medium, no file system)
        // is passed over: nothing is shared from it.
        private static List<string> VolumesWithSerial(uint wanted) {
            List<string> roots = new List<string>();
            StringBuilder root = new StringBuilder(64);        // 49 characters and a NUL
            uint previousMode;
            SetThreadErrorMode(FailCriticalErrors, out previousMode);
            try {
                IntPtr search = FindFirstVolume(root, (uint)root.Capacity);
                if (search == new IntPtr(-1)) { throw new Win32Exception(Marshal.GetLastWin32Error()); }
                try {
                    do {
                        uint serial, longestName, flags;
                        if (GetVolumeInformation(root.ToString(), IntPtr.Zero, 0, out serial, out longestName, out flags, IntPtr.Zero, 0) &&
                                serial == wanted) {
                            roots.Add(root.ToString());
                        }
                    } while (FindNextVolume(search, root, (uint)root.Capacity));
                    int error = Marshal.GetLastWin32Error();
                    if (error != NoMoreFiles) { throw new Win32Exception(error); }
                } finally {
                    FindVolumeClose(search);
                }
            } finally {
                SetThreadErrorMode(previousMode, out previousMode);
            }
            return roots;
        }
    }
}
'@
    }
    @{
        # Change 1-staging: a stream read through it, with the CRC-32 (the
        # zip format's: reflected polynomial 0xEDB88320) of what was read.
        # Compiled because it works byte by byte over every entry extracted.
        Name   = 'Crc32Stream'
        Source = @'
namespace HELPER_NAMESPACE {
    using System;
    using System.IO;

    // Reads another stream forward, unchanged; does not own it.
    public sealed class Crc32Stream : Stream {
        private static readonly uint[] Table = MakeTable();
        private readonly Stream source;
        private uint register = 0xFFFFFFFF;

        public Crc32Stream(Stream source) {
            if (source == null) { throw new ArgumentNullException("source"); }
            this.source = source;
        }

        // The CRC-32 of the bytes read so far.
        public uint Crc32 { get { return ~register; } }

        private static uint[] MakeTable() {
            uint[] table = new uint[256];
            for (uint i = 0; i < 256; i++) {
                uint value = i;
                for (int bit = 0; bit < 8; bit++) {
                    value = ((value & 1) != 0) ? (value >> 1) ^ 0xEDB88320 : value >> 1;
                }
                table[i] = value;
            }
            return table;
        }

        public override int Read(byte[] buffer, int offset, int count) {
            int read = source.Read(buffer, offset, count);
            for (int i = offset; i < offset + read; i++) {
                register = Table[(register ^ buffer[i]) & 0xFF] ^ (register >> 8);
            }
            return read;
        }

        public override bool CanRead { get { return true; } }
        public override bool CanSeek { get { return false; } }
        public override bool CanWrite { get { return false; } }
        public override long Length { get { throw new NotSupportedException("a forward-only stream"); } }
        public override long Position {
            get { throw new NotSupportedException("a forward-only stream"); }
            set { throw new NotSupportedException("a forward-only stream"); }
        }
        public override void Flush() { }
        public override long Seek(long offset, SeekOrigin origin) { throw new NotSupportedException("a forward-only stream"); }
        public override void SetLength(long value) { throw new NotSupportedException("a read-only stream"); }
        public override void Write(byte[] buffer, int offset, int count) { throw new NotSupportedException("a read-only stream"); }
    }
}
'@
    }
    @{
        # Stage 3: 3-evaluator/tests and 3-evaluator/index. What every test of
        # Clauses gives of a record, and which of thousands of ways are worth
        # testing on it. In PowerShell 5.1 one process start took about 20 ms,
        # and making the tests ready 11 to 12 s of a run's start (measured
        # 2026-12-22).
        # It reads no table of the script, writes nothing but the count of
        # patterns timed out that it is given, and starts no thread.
        Name   = 'ClauseEvaluator'
        Source = @'
namespace HELPER_NAMESPACE {
    using System;
    using System.Collections;
    using System.Collections.Generic;
    using System.Globalization;
    using System.Net;
    using System.Net.Sockets;
    using System.Text;
    using System.Text.RegularExpressions;

    // What one test gives of one record, before its not- is read.
    internal enum Answer : byte { NotAsked, Holds, DoesNotHold, CannotTell, TimedOut, LeftOut }

    // A test of Clauses made ready for one kind of record.
    public sealed class ReadyTest {
        internal ReadyTest(ClauseEvaluator evaluator) { Evaluator = evaluator; }

        public ClauseEvaluator Evaluator { get; private set; }
        // Its place among the evaluator's tests: tests that ask the same share one.
        public int Number { get; internal set; }
        public string Field { get; internal set; }        // as the tool output has it
        public string OtherField { get; internal set; }   // the field equals-field and ends-with-field name, else null
        public string Word { get; internal set; }         // without its not-
        public bool Not { get; internal set; }
        public bool Exact { get; internal set; }
        public bool Dashes { get; internal set; }
        public bool Hexadecimal { get; internal set; }
        public bool OtherHexadecimal { get; internal set; }
        public bool EmptyMeansLeftOut { get; internal set; }
        public bool OtherEmptyMeansLeftOut { get; internal set; }
        // As they are compared: Escaped read, dashes made one, numbers without
        // the zeros after 0x. A value that cannot be read is not among them.
        public string[] Values { get; internal set; }
        // An empty value on a hexadecimal field: where no other value holds,
        // or contains-all finds every other, the test cannot be told.
        public bool HasUnreadableValue { get; internal set; }
        internal ReadyPattern[] Patterns;
        internal ReadyNetwork[] Networks;
    }

    internal sealed class ReadyPattern {
        internal string Text;          // as the table has it: what a time-out is counted under
        internal bool RootNotKnown;    // it needs the Windows folder, which is not known
        internal Regex Built;          // on first use
        internal Regex[] Literals;     // with it: the texts every match holds, in their order
    }

    internal sealed class ReadyNetwork {
        internal byte[] Address;
        internal int Bits;
    }

    // One way made ready for one kind of record.
    internal sealed class ReadyWay {
        internal int Number;           // its place among the kind's ways
        internal int OwnerNumber;      // its owner's place among the kind's owners
        internal bool LeftOutFails;
        internal ReadyTest[][] Clauses;
    }

    // What clauses give of a record: 1, 0 or -1; for -1, why.
    internal sealed class Outcome {
        internal static readonly Outcome Holds = new Outcome { Result = 1 };
        internal static readonly Outcome DoesNotHold = new Outcome { Result = 0 };
        internal int Result;
        internal readonly List<string> LeftOut = new List<string>();
        internal bool TimedOut;
        internal int EntryNumber = -1; // of its entry in the kind's undecided ones, once it has one
    }

    public sealed class ClauseEvaluator {
        internal const string SystemRootMark = "{SystemRoot}";
        private readonly Dictionary<string, string> sharedFieldNames;
        private readonly HashSet<string> hexadecimalFields;
        private readonly HashSet<string> emptyFields;
        private readonly IDictionary[] ownSids;
        private readonly string systemRoot;
        private readonly string hostName;
        private readonly byte[][] hostAddresses;
        private readonly TimeSpan patternTimeLimit;
        private readonly int patternTimeOutsAllowed;
        private readonly Dictionary<string, int> timedOut;
        // By a pattern's text, the values it ran past the limit on.
        private readonly Dictionary<string, HashSet<string>> valuesTimedOut = new Dictionary<string, HashSet<string>>(StringComparer.Ordinal);
        private readonly Dictionary<string, ReadyTest> testsByContent = new Dictionary<string, ReadyTest>(StringComparer.Ordinal);

        // sharedFieldNames, hexadecimalFields and emptyFields are keyed by
        // FieldKey. systemRoot: null or empty where it is not known. timedOut:
        // each pattern to how many values it ran past the limit on, written here.
        // hostName: null or empty where it is not known. hostAddresses: those
        // the examined host held; a text that is no address is none.
        public ClauseEvaluator(Dictionary<string, string> sharedFieldNames, HashSet<string> hexadecimalFields, HashSet<string> emptyFields,
                IEnumerable ownSids, string systemRoot, int patternTimeLimit, int patternTimeOutsAllowed, Dictionary<string, int> timedOut,
                string hostName, string[] hostAddresses) {
            this.sharedFieldNames = sharedFieldNames;
            this.hexadecimalFields = hexadecimalFields;
            this.emptyFields = emptyFields;
            List<IDictionary> rows = new List<IDictionary>();
            foreach (object row in ownSids) { rows.Add((IDictionary)row); }
            this.ownSids = rows.ToArray();
            this.systemRoot = systemRoot;
            this.hostName = hostName;
            List<byte[]> held = new List<byte[]>();
            foreach (string text in hostAddresses) {
                byte[] address = ReadAddress(text);
                if (address != null) { held.Add(address); }
            }
            this.hostAddresses = held.ToArray();
            this.patternTimeLimit = TimeSpan.FromMilliseconds(patternTimeLimit);
            this.patternTimeOutsAllowed = patternTimeOutsAllowed;
            this.timedOut = timedOut;
        }

        internal int TestCount { get { return testsByContent.Count; } }

        // A field of a kind of record, as the three lookups are keyed.
        public static string FieldKey(string recordKind, string field) { return recordKind + "\n" + field; }

        // \uXXXX in a text read as the character it stands for.
        public static string ReadEscaped(string text) {
            return Regex.Replace(text, @"\\u([0-9A-Fa-f]{4})", delegate(Match escape) {
                return ((char)int.Parse(escape.Groups[1].Value, NumberStyles.HexNumber, CultureInfo.InvariantCulture)).ToString();
            }, RegexOptions.CultureInvariant);
        }

        // The hyphen, the slash, the en dash, the em dash and the horizontal
        // bar as one character.
        internal static string WithOneDash(string text) {
            return text.Replace('/', '-').Replace('\u2013', '-').Replace('\u2014', '-').Replace('\u2015', '-');
        }

        // A number written after 0x without the zeros before it, zero as 0x0;
        // any other text as it is.
        internal static string WithoutLeadingZeros(string text) {
            if (text.Length < 3 || !text.StartsWith("0x", StringComparison.OrdinalIgnoreCase)) { return text; }
            for (int i = 2; i < text.Length; i++) { if (!Uri.IsHexDigit(text[i])) { return text; } }
            string digits = text.Substring(2).TrimStart('0');
            return "0x" + (digits.Length == 0 ? "0" : digits);
        }

        // An address, read whole, as its bytes, an IPv4 one in an IPv6 one as
        // the IPv4 one; null for any other text, one with a port among them.
        internal static byte[] ReadAddress(string text) {
            IPAddress address;
            if (text.IndexOf('[') >= 0 || !IPAddress.TryParse(text, out address)) { return null; }
            if (address.AddressFamily == AddressFamily.InterNetwork) {
                // .NET also takes 1 for 0.0.0.1.
                return address.ToString() == text ? address.GetAddressBytes() : null;
            }
            return (address.IsIPv4MappedToIPv6 ? address.MapToIPv4() : address).GetAddressBytes();
        }

        private static ReadyNetwork ReadNetwork(string text) {
            int slash = text.IndexOf('/');
            byte[] address = slash < 0 ? null : ReadAddress(text.Substring(0, slash));
            int bits;
            if (address == null || !int.TryParse(text.Substring(slash + 1), NumberStyles.None, CultureInfo.InvariantCulture, out bits) || bits > address.Length * 8) {
                throw new ArgumentException("no network '" + text + "'");
            }
            return new ReadyNetwork { Address = address, Bits = bits };
        }

        internal static bool IsInNetwork(byte[] address, ReadyNetwork network) {
            if (address.Length != network.Address.Length) { return false; }
            for (int i = 0, bits = network.Bits; bits > 0; i++, bits -= 8) {
                int mask = bits >= 8 ? 255 : 256 - (1 << (8 - bits));
                if ((address[i] & mask) != (network.Address[i] & mask)) { return false; }
            }
            return true;
        }

        // The texts a record holds of a field; null where it left the field
        // out. A row's Fields hold a text, or a list of them.
        internal static string[] TextsOf(IDictionary fields, string field) {
            object held = fields[field];
            if (held == null) { return fields.Contains(field) ? new string[] { "" } : null; }
            string text = held as string;
            if (text != null) { return new string[] { text }; }
            string[] texts = held as string[];
            if (texts != null) { return texts; }
            IList list = held as IList;
            if (list == null) { throw new ArgumentException("the field '" + field + "' holds neither a text nor a list of texts: " + held.GetType().FullName); }
            texts = new string[list.Count];
            for (int i = 0; i < texts.Length; i++) { texts[i] = (string)list[i]; }
            return texts;
        }

        // The same, with a field written empty taken as left out where that is
        // what it means.
        internal static string[] TestedTexts(IDictionary fields, string field, bool emptyMeansLeftOut) {
            string[] texts = TextsOf(fields, field);
            if (texts == null || !emptyMeansLeftOut) { return texts; }
            foreach (string text in texts) { if (text.Length > 0) { return texts; } }
            return null;
        }

        // A text with its length before it, so that two texts in a row are
        // never read as two others.
        internal static void AppendText(StringBuilder to, string text) {
            to.Append(text.Length.ToString(CultureInfo.InvariantCulture)).Append(':').Append(text);
        }

        // Which of the fields a record holds, and every text of each.
        public static string ValueKey(IDictionary fields, string[] reads) {
            StringBuilder key = new StringBuilder();
            foreach (string field in reads) {
                string[] texts = TextsOf(fields, field);
                if (texts == null) { key.Append('-'); continue; }
                key.Append(texts.Length.ToString(CultureInfo.InvariantCulture)).Append('=');
                foreach (string text in texts) { AppendText(key, text); }
            }
            return key.ToString();
        }

        // 'fails' or 'unknown': how a test reads a field the record left out.
        internal static bool ReadLeftOut(string leftOut) {
            if (leftOut == "fails") { return true; }
            if (leftOut == "unknown") { return false; }
            throw new ArgumentException("a field left out is read as 'fails' or 'unknown', not '" + leftOut + "'");
        }

        private static bool IsSet(IDictionary test, string key) {
            object value = test[key];
            return value != null && (bool)value;
        }

        // One test of a table's Clauses made ready for a kind of record.
        public ReadyTest MakeReady(IDictionary test, string recordKind) {
            string word = (string)test["Test"];
            bool not = word.StartsWith("not-", StringComparison.Ordinal);
            if (not) { word = word.Substring(4); }
            List<string> values = new List<string>();
            foreach (object value in (IEnumerable)test["Values"]) { values.Add((string)value); }
            if (IsSet(test, "Escaped")) { for (int i = 0; i < values.Count; i++) { values[i] = ReadEscaped(values[i]); } }

            ReadyTest ready = new ReadyTest(this) { Word = word, Not = not, Exact = IsSet(test, "Exact"), Dashes = IsSet(test, "Dashes") };
            ready.Field = OwnName(recordKind, (string)test["Field"]);
            ready.Hexadecimal = hexadecimalFields.Contains(FieldKey(recordKind, ready.Field));
            ready.EmptyMeansLeftOut = emptyFields.Contains(FieldKey(recordKind, ready.Field));
            if (word == "equals-field" || word == "ends-with-field") {
                ready.OtherField = OwnName(recordKind, values[0]);
                ready.OtherHexadecimal = hexadecimalFields.Contains(FieldKey(recordKind, ready.OtherField));
                ready.OtherEmptyMeansLeftOut = emptyFields.Contains(FieldKey(recordKind, ready.OtherField));
            }

            bool comparesText = ready.OtherField != null || word == "equals" || word == "starts-with" || word == "ends-with" || word == "contains" || word == "contains-all";
            if (!comparesText && (ready.Dashes || IsSet(test, "Escaped"))) { throw new ArgumentException("'" + word + "' takes no Dashes and no Escaped"); }

            StringBuilder content = new StringBuilder();
            AppendText(content, ready.Field);
            AppendText(content, word);
            foreach (bool part in new bool[] { not, ready.Exact, ready.Dashes, ready.Hexadecimal, ready.EmptyMeansLeftOut, ready.OtherHexadecimal, ready.OtherEmptyMeansLeftOut }) {
                content.Append(part ? '1' : '0');
            }
            if (ready.OtherField != null) { AppendText(content, ready.OtherField); }
            else { foreach (string value in values) { AppendText(content, value); } }
            ReadyTest known;
            if (testsByContent.TryGetValue(content.ToString(), out known)) { return known; }

            switch (word) {
                case "equals": case "starts-with": case "ends-with": case "contains": case "contains-all":
                    List<string> compared = new List<string>();
                    foreach (string value in values) {
                        if (ready.Hexadecimal && value.Length == 0) { ready.HasUnreadableValue = true; continue; }
                        compared.Add(AsCompared(value, ready.Hexadecimal, ready.Dashes));
                    }
                    ready.Values = compared.ToArray();
                    break;
                case "matches":
                    ready.Patterns = new ReadyPattern[values.Count];
                    for (int i = 0; i < values.Count; i++) {
                        ready.Patterns[i] = new ReadyPattern { Text = values[i], RootNotKnown = string.IsNullOrEmpty(systemRoot) && values[i].Contains(SystemRootMark) };
                    }
                    ready.Values = values.ToArray();
                    break;
                case "in-network":
                    ready.Networks = new ReadyNetwork[values.Count];
                    for (int i = 0; i < values.Count; i++) { ready.Networks[i] = ReadNetwork(values[i]); }
                    ready.Values = values.ToArray();
                    break;
                case "exists": case "windows-own-sid": case "examined-host-account": case "examined-host-address": case "equals-field": case "ends-with-field":
                    ready.Values = new string[0];
                    break;
                default:
                    throw new ArgumentException("no test '" + word + "'");
            }
            ready.Number = testsByContent.Count;
            testsByContent.Add(content.ToString(), ready);
            return ready;
        }

        private string OwnName(string recordKind, string field) {
            string own;
            return sharedFieldNames.TryGetValue(FieldKey(recordKind, field), out own) ? own : field;
        }

        internal static string AsCompared(string text, bool hexadecimal, bool dashes) {
            if (hexadecimal) { text = WithoutLeadingZeros(text); }
            return dashes ? WithOneDash(text) : text;
        }

        public string[] TestedValue(ReadyTest test, IDictionary fields) {
            return TestedTexts(fields, test.Field, test.EmptyMeansLeftOut);
        }

        // What one test gives of a record: 1 holds, 0 does not, -1 cannot be told.
        public int ResultOfTest(ReadyTest test, IDictionary fields, string leftOut) {
            return new RecordAnswers(this, fields).ResultOf(test, ReadLeftOut(leftOut));
        }

        // What clauses, each a list of ready tests, give of a record.
        public Hashtable ResultOfClauses(object[] clauses, IDictionary fields, string leftOut) {
            ReadyTest[][] ready = new ReadyTest[clauses.Length][];
            for (int i = 0; i < clauses.Length; i++) {
                IList clause = (IList)clauses[i];
                ready[i] = new ReadyTest[clause.Count];
                for (int j = 0; j < clause.Count; j++) { ready[i][j] = (ReadyTest)clause[j]; }
            }
            Outcome outcome = new RecordAnswers(this, fields).OutcomeOf(ready, ReadLeftOut(leftOut));
            Hashtable result = new Hashtable(StringComparer.OrdinalIgnoreCase);
            result["Result"] = outcome.Result;
            result["LeftOut"] = outcome.LeftOut.ToArray();
            result["TimedOut"] = outcome.TimedOut;
            return result;
        }

        public ClauseStore NewStore(IEnumerable ways, HashSet<string> recordKinds) { return new ClauseStore(this, ways, recordKinds); }

        internal bool IsOwnSid(string sid) {
            foreach (IDictionary row in ownSids) {
                string own = (string)row["Sid"];
                if ((string)row["Test"] == "equals" ? sid == own : sid.StartsWith(own, StringComparison.Ordinal)) { return true; }
            }
            return false;
        }

        // The examined host's own computer account: the first 15 characters of
        // its name and a $.
        internal Answer IsHostAccount(string name) {
            if (string.IsNullOrEmpty(hostName)) { return Answer.CannotTell; }
            string shortName = hostName.Length > 15 ? hostName.Substring(0, 15) : hostName;
            return string.Equals(name, shortName + "$", StringComparison.OrdinalIgnoreCase) ? Answer.Holds : Answer.DoesNotHold;
        }

        // An address the examined host held. Where none of its family is
        // known, whether it held this one cannot be told.
        internal Answer IsHostAddress(string text) {
            byte[] address = ReadAddress(text);
            if (address == null) { return Answer.DoesNotHold; }
            Answer answer = Answer.CannotTell;
            foreach (byte[] held in hostAddresses) {
                if (held.Length != address.Length) { continue; }
                if (IsInNetwork(address, new ReadyNetwork { Address = held, Bits = held.Length * 8 })) { return Answer.Holds; }
                answer = Answer.DoesNotHold;
            }
            return answer;
        }

        // Whether a value holds a pattern's texts, one after another: where
        // not, the pattern cannot match, and is spared a try at every place
        // its beginning stands, each to the value's end (set[^\n]*&& on a long
        // script with no && in it). A text is looked for by a pattern of its
        // own with the same options, so a letter is taken as the pattern
        // takes it.
        private static bool HoldsLiterals(ReadyPattern pattern, string value) {
            int from = 0;
            foreach (Regex literal in pattern.Literals) {
                Match found = literal.Match(value, from);
                if (!found.Success) { return false; }
                from = found.Index + found.Length;
            }
            return true;
        }

        // The texts every match of a pattern holds, in their order and apart:
        // its plain characters outside any group or set, none of which may be
        // missing. None for a pattern with anything in it that is not read
        // here: the pattern is then tried alone.
        public static string[] LiteralsOf(string pattern) {
            string[] none = new string[0];
            List<string> literals = new List<string>();
            StringBuilder literal = new StringBuilder();
            int place = 0;
            while (place < pattern.Length) {
                char one = pattern[place];
                bool plain = false;
                if (one == '(') {
                    place = EndOfGroup(pattern, place);
                } else if (one == '[') {
                    place = EndOfSet(pattern, place);
                } else if (one == '\\') {
                    int start = place;
                    place = EndOfEscape(pattern, start);
                    if (place == start + 6) { one = (char)int.Parse(pattern.Substring(start + 2, 4), NumberStyles.HexNumber, CultureInfo.InvariantCulture); plain = true; }
                    else if (place > 0) { one = pattern[start + 1]; plain = !char.IsLetter(one); }
                } else if ("|)*+?{".IndexOf(one) >= 0) {
                    return none;
                } else {
                    plain = ".^$".IndexOf(one) < 0;
                    place++;
                }
                if (place < 0) { return none; }

                Match repeat = repeats.Match(pattern, place);
                if (!repeat.Success && place < pattern.Length && "*+?{".IndexOf(pattern[place]) >= 0) { return none; }
                place += repeat.Length;
                bool mayBeMissing = repeat.Success && (repeat.Value[0] == '*' || repeat.Value[0] == '?' || (repeat.Groups[1].Success && repeat.Groups[1].Value.Trim('0').Length == 0));
                if (plain && !mayBeMissing) { literal.Append(one); }
                if ((!plain || repeat.Success) && literal.Length > 0) {
                    literals.Add(literal.ToString());
                    literal.Length = 0;
                }
            }
            if (literal.Length > 0) { literals.Add(literal.ToString()); }
            return literals.ToArray();
        }

        // A repeat, from the place a search begins at.
        private static readonly Regex repeats = new Regex(@"\G(?:[*+?]|\{([0-9]+)(?:,[0-9]*)?\})\??", RegexOptions.CultureInvariant);

        // The place after what begins at a place, each -1 where it is not
        // plainly one: an escaped sign, \uXXXX, or an anchor or a set of one
        // letter; a set with no other in it; a group with no name or options.
        private static int EndOfEscape(string pattern, int place) {
            if (place + 1 >= pattern.Length) { return -1; }
            char escaped = pattern[place + 1];
            if (escaped == 'u') {
                if (place + 6 > pattern.Length) { return -1; }
                for (int i = place + 2; i < place + 6; i++) { if (!Uri.IsHexDigit(pattern[i])) { return -1; } }
                return place + 6;
            }
            bool isSign = escaped < 128 && !char.IsLetterOrDigit(escaped) && escaped != '_';
            return isSign || "AzZbBdDwWsS".IndexOf(escaped) >= 0 ? place + 2 : -1;
        }

        private static int EndOfSet(string pattern, int place) {
            place++;
            if (place < pattern.Length && pattern[place] == '^') { place++; }
            // First in a set, ] is one of its characters.
            for (int first = place; place >= 0 && place < pattern.Length; ) {
                if (pattern[place] == ']' && place > first) { return place + 1; }
                if (pattern[place] == '[') { return -1; }
                place = pattern[place] == '\\' ? EndOfEscape(pattern, place) : place + 1;
            }
            return -1;
        }

        private static int EndOfGroup(string pattern, int place) {
            place++;
            if (place < pattern.Length && pattern[place] == '?') {
                place++;
                if (place < pattern.Length && pattern[place] == '<') { place++; }
                if (place >= pattern.Length || ":=!".IndexOf(pattern[place]) < 0) { return -1; }
                place++;
            }
            while (place >= 0 && place < pattern.Length) {
                switch (pattern[place]) {
                    case ')': return place + 1;
                    case '(': place = EndOfGroup(pattern, place); break;
                    case '[': place = EndOfSet(pattern, place); break;
                    case '\\': place = EndOfEscape(pattern, place); break;
                    default: place++; break;
                }
            }
            return -1;
        }

        // One pattern on one value. A value it ran past the limit on is not
        // tried again, whatever test or record has it; and after as many values
        // as are allowed the pattern is tried no more.
        internal Answer AnswerOfPattern(ReadyPattern pattern, string value, bool exact) {
            if (pattern.RootNotKnown) { return Answer.CannotTell; }
            int timesOut;
            timedOut.TryGetValue(pattern.Text, out timesOut);
            if (timesOut >= patternTimeOutsAllowed || (timesOut > 0 && valuesTimedOut[pattern.Text].Contains(value))) { return Answer.TimedOut; }
            if (pattern.Built == null) {
                string text = string.IsNullOrEmpty(systemRoot) ? pattern.Text : pattern.Text.Replace(SystemRootMark, Regex.Escape(systemRoot));
                RegexOptions options = RegexOptions.CultureInvariant;
                if (!exact) { options |= RegexOptions.IgnoreCase; }
                pattern.Built = new Regex(text, options, patternTimeLimit);
                pattern.Literals = Array.ConvertAll(LiteralsOf(text), delegate(string literal) { return new Regex(Regex.Escape(literal), options, patternTimeLimit); });
            }
            try {
                return HoldsLiterals(pattern, value) && pattern.Built.IsMatch(value) ? Answer.Holds : Answer.DoesNotHold;
            } catch (RegexMatchTimeoutException) {
                if (timesOut == 0) { valuesTimedOut.Add(pattern.Text, new HashSet<string>(StringComparer.Ordinal)); }
                valuesTimedOut[pattern.Text].Add(value);
                timedOut[pattern.Text] = timesOut + 1;
                return Answer.TimedOut;
            }
        }
    }

    // One record as the tests read it, each test answered once.
    internal sealed class RecordAnswers {
        private readonly ClauseEvaluator evaluator;
        private readonly IDictionary fields;
        private readonly Answer[] answers;

        internal RecordAnswers(ClauseEvaluator evaluator, IDictionary fields) {
            this.evaluator = evaluator;
            this.fields = fields;
            answers = new Answer[evaluator.TestCount];
        }

        internal Answer AnswerOf(ReadyTest test) {
            Answer answer = answers[test.Number];
            if (answer == Answer.NotAsked) {
                answer = Ask(test);
                answers[test.Number] = answer;
            }
            return answer;
        }

        internal int ResultOf(ReadyTest test, bool leftOutFails) {
            switch (AnswerOf(test)) {
                case Answer.Holds: return test.Not ? 0 : 1;
                case Answer.DoesNotHold: return test.Not ? 1 : 0;
                case Answer.LeftOut: return test.Not && leftOutFails ? 1 : -1;
                default: return -1;
            }
        }

        // A clause: 1 where a test is, else -1 where one is, else 0.
        internal int ResultOf(ReadyTest[] clause, bool leftOutFails) {
            int result = 0;
            foreach (ReadyTest test in clause) {
                int one = ResultOf(test, leftOutFails);
                if (one == 1) { return 1; }
                if (one == -1) { result = -1; }
            }
            return result;
        }

        // Clauses: 0 where one is, else -1 where one is, else 1.
        internal int ResultOf(ReadyTest[][] clauses, bool leftOutFails) {
            int result = 1;
            foreach (ReadyTest[] clause in clauses) {
                int one = ResultOf(clause, leftOutFails);
                if (one == 0) { return 0; }
                if (one == -1) { result = -1; }
            }
            return result;
        }

        internal Outcome OutcomeOf(ReadyTest[][] clauses, bool leftOutFails) {
            int result = ResultOf(clauses, leftOutFails);
            if (result != -1) { return result == 1 ? Outcome.Holds : Outcome.DoesNotHold; }
            Outcome outcome = new Outcome { Result = result };
            foreach (ReadyTest[] clause in clauses) {
                if (ResultOf(clause, leftOutFails) != -1) { continue; }
                foreach (ReadyTest test in clause) {
                    Answer answer = AnswerOf(test);
                    if (answer == Answer.TimedOut) { outcome.TimedOut = true; }
                    if (answer != Answer.LeftOut) { continue; }
                    AddWhereLeftOut(outcome.LeftOut, test.Field, test.EmptyMeansLeftOut);
                    if (test.OtherField != null) { AddWhereLeftOut(outcome.LeftOut, test.OtherField, test.OtherEmptyMeansLeftOut); }
                }
            }
            return outcome;
        }

        private void AddWhereLeftOut(List<string> to, string field, bool emptyMeansLeftOut) {
            if (!to.Contains(field) && ClauseEvaluator.TestedTexts(fields, field, emptyMeansLeftOut) == null) { to.Add(field); }
        }

        private Answer Ask(ReadyTest test) {
            string[] texts = ClauseEvaluator.TestedTexts(fields, test.Field, test.EmptyMeansLeftOut);
            if (test.Word == "exists") { return texts != null ? Answer.Holds : Answer.DoesNotHold; }
            if (texts == null) { return Answer.LeftOut; }
            string[] values = test.Values;
            string word = test.Word;
            if (test.OtherField != null) {
                string[] others = ClauseEvaluator.TestedTexts(fields, test.OtherField, test.OtherEmptyMeansLeftOut);
                if (others == null) { return Answer.LeftOut; }
                values = new string[others.Length];
                for (int i = 0; i < others.Length; i++) { values[i] = ClauseEvaluator.AsCompared(others[i], test.OtherHexadecimal, test.Dashes); }
                word = word.Substring(0, word.Length - "-field".Length);
            }
            // One of several texts that holds is enough; one that cannot be
            // told counts only where none does.
            Answer answer = Answer.DoesNotHold;
            foreach (string text in texts) {
                Answer one = AskOfText(test, word, values, text);
                if (one == Answer.Holds) { return Answer.Holds; }
                if (one != Answer.DoesNotHold && answer != Answer.TimedOut) { answer = one; }
            }
            return answer;
        }

        private Answer AskOfText(ReadyTest test, string word, string[] values, string text) {
            if (word == "matches") {
                Answer answer = Answer.DoesNotHold;
                foreach (ReadyPattern pattern in test.Patterns) {
                    Answer one = evaluator.AnswerOfPattern(pattern, text, test.Exact);
                    if (one == Answer.Holds) { return Answer.Holds; }
                    if (one != Answer.DoesNotHold && answer != Answer.TimedOut) { answer = one; }
                }
                return answer;
            }
            if (word == "examined-host-account") { return evaluator.IsHostAccount(text); }
            if (word == "examined-host-address") { return evaluator.IsHostAddress(text); }
            bool holds = false;
            if (word == "windows-own-sid") {
                holds = evaluator.IsOwnSid(text);
            } else if (word == "in-network") {
                byte[] address = ClauseEvaluator.ReadAddress(text);
                foreach (ReadyNetwork network in test.Networks) { holds = holds || (address != null && ClauseEvaluator.IsInNetwork(address, network)); }
            } else {
                text = ClauseEvaluator.AsCompared(text, test.Hexadecimal, test.Dashes);
                holds = Compare(word, text, values, test.Exact ? StringComparison.Ordinal : StringComparison.OrdinalIgnoreCase);
                // The value that cannot be read could still hold, or, of all, not.
                if (test.HasUnreadableValue && holds == (word == "contains-all")) { return Answer.CannotTell; }
            }
            return holds ? Answer.Holds : Answer.DoesNotHold;
        }

        private static bool Compare(string word, string text, string[] values, StringComparison comparison) {
            switch (word) {
                case "equals": foreach (string value in values) { if (string.Equals(text, value, comparison)) { return true; } } return false;
                case "starts-with": foreach (string value in values) { if (text.StartsWith(value, comparison)) { return true; } } return false;
                case "ends-with": foreach (string value in values) { if (text.EndsWith(value, comparison)) { return true; } } return false;
                case "contains": foreach (string value in values) { if (text.IndexOf(value, comparison) >= 0) { return true; } } return false;
                case "contains-all": foreach (string value in values) { if (text.IndexOf(value, comparison) < 0) { return false; } } return true;
                default: throw new ArgumentException("no comparison '" + word + "'");
            }
        }
    }

    // Ways grouped by kind of record, and what each different record gave.
    public sealed class ClauseStore {
        private static readonly Hashtable nothingFound = NewResult(new object[0], new object[0]);

        // Of the kinds the run holds, those with a way.
        public Dictionary<string, ReadyWays> Kinds { get; private set; }

        internal ClauseStore(ClauseEvaluator evaluator, IEnumerable ways, HashSet<string> recordKinds) {
            Kinds = new Dictionary<string, ReadyWays>(StringComparer.Ordinal);
            foreach (object given in ways) {
                IDictionary way = (IDictionary)given;
                foreach (object kind in (IEnumerable)way["Kinds"]) {
                    string recordKind = (string)kind;
                    if (!recordKinds.Contains(recordKind)) { continue; }
                    ReadyWays ofKind;
                    if (!Kinds.TryGetValue(recordKind, out ofKind)) {
                        ofKind = new ReadyWays(evaluator, recordKind);
                        Kinds.Add(recordKind, ofKind);
                    }
                    ofKind.Add(way["Owner"], (IEnumerable)way["Clauses"], (string)way["LeftOut"]);
                }
            }
            foreach (ReadyWays ofKind in Kinds.Values) { ofKind.Complete(); }
        }

        // The owners whose ways the record matches, and those undecided. One
        // object for all records of the same values, never to be changed.
        public Hashtable Find(string recordKind, IDictionary fields) {
            ReadyWays ofKind;
            return Kinds.TryGetValue(recordKind, out ofKind) ? ofKind.Find(fields) : nothingFound;
        }

        internal static Hashtable NewResult(object[] matched, object[] undecided) {
            Hashtable result = new Hashtable(StringComparer.OrdinalIgnoreCase);
            result["Matched"] = matched;
            result["Undecided"] = undecided;
            return result;
        }
    }

    // A field the ways of one kind of record read.
    internal sealed class FieldRead {
        internal bool Hexadecimal;
        internal bool EmptyMeansLeftOut;
        // The different values the ways' tests name for it.
        internal readonly HashSet<string> ValuesNamed = new HashSet<string>(StringComparer.OrdinalIgnoreCase);
    }

    // The ways of one kind of record.
    public sealed class ReadyWays {
        internal readonly ClauseEvaluator Evaluator;
        internal readonly List<ReadyWay> Ways = new List<ReadyWay>();
        internal readonly Dictionary<string, FieldRead> FieldsRead = new Dictionary<string, FieldRead>(StringComparer.Ordinal);
        private readonly List<object> owners = new List<object>();
        private readonly Dictionary<object, int> ownerNumbers = new Dictionary<object, int>();
        private readonly List<string> reads = new List<string>();
        private readonly Dictionary<string, ClauseIndex> indexes = new Dictionary<string, ClauseIndex>(StringComparer.Ordinal);
        private readonly Dictionary<string, Hashtable> found = new Dictionary<string, Hashtable>(StringComparer.Ordinal);
        // Each different entry, and each different list of them, once: a host
        // that writes no command lines leaves hundreds undecided on a record.
        private readonly List<Hashtable> undecidedEntries = new List<Hashtable>();
        private readonly Dictionary<string, int> entryNumbers = new Dictionary<string, int>(StringComparer.Ordinal);
        private readonly Dictionary<string, object[]> undecidedLists = new Dictionary<string, object[]>(StringComparer.Ordinal);

        public string RecordKind { get; private set; }
        public int Count { get { return Ways.Count; } }
        // The fields the ways read, in the one order of the keys.
        public string[] Reads { get; private set; }
        public int RecordsTested { get; private set; }     // the others' result was remembered
        public int ResultsRemembered { get { return found.Count; } }
        public int IndexesMade { get { return indexes.Count; } }

        internal ReadyWays(ClauseEvaluator evaluator, string recordKind) { Evaluator = evaluator; RecordKind = recordKind; }

        internal void Add(object owner, IEnumerable clauses, string leftOut) {
            ReadyWay way = new ReadyWay { Number = Ways.Count, LeftOutFails = ClauseEvaluator.ReadLeftOut(leftOut) };
            if (!ownerNumbers.TryGetValue(owner, out way.OwnerNumber)) {
                way.OwnerNumber = owners.Count;
                ownerNumbers.Add(owner, way.OwnerNumber);
                owners.Add(owner);
            }
            List<ReadyTest[]> ready = new List<ReadyTest[]>();
            foreach (object clause in clauses) {
                List<ReadyTest> tests = new List<ReadyTest>();
                foreach (object test in (IEnumerable)clause) {
                    ReadyTest one = Evaluator.MakeReady((IDictionary)test, RecordKind);
                    tests.Add(one);
                    AddRead(one.Field, one.Hexadecimal, one.EmptyMeansLeftOut);
                    if (one.OtherField != null) { AddRead(one.OtherField, one.OtherHexadecimal, one.OtherEmptyMeansLeftOut); }
                    FieldsRead[one.Field].ValuesNamed.UnionWith(one.Values);
                }
                ready.Add(tests.ToArray());
            }
            way.Clauses = ready.ToArray();
            Ways.Add(way);
        }

        private void AddRead(string field, bool hexadecimal, bool emptyMeansLeftOut) {
            if (FieldsRead.ContainsKey(field)) { return; }
            FieldsRead.Add(field, new FieldRead { Hexadecimal = hexadecimal, EmptyMeansLeftOut = emptyMeansLeftOut });
            reads.Add(field);
        }

        internal void Complete() { Reads = reads.ToArray(); }

        public ClauseIndex NewIndex(string[] held) { return new ClauseIndex(this, held); }

        internal Hashtable Find(IDictionary fields) {
            string key = ClauseEvaluator.ValueKey(fields, Reads);
            Hashtable result;
            if (found.TryGetValue(key, out result)) { return result; }
            result = Test(fields);
            found.Add(key, result);
            RecordsTested++;
            return result;
        }

        private ClauseIndex IndexFor(IDictionary fields) {
            List<string> held = new List<string>();
            StringBuilder key = new StringBuilder();
            foreach (string field in Reads) {
                bool isHeld = ClauseEvaluator.TestedTexts(fields, field, FieldsRead[field].EmptyMeansLeftOut) != null;
                key.Append(isHeld ? '1' : '0');
                if (isHeld) { held.Add(field); }
            }
            ClauseIndex index;
            if (!indexes.TryGetValue(key.ToString(), out index)) {
                index = NewIndex(held.ToArray());
                indexes.Add(key.ToString(), index);
            }
            return index;
        }

        private Hashtable Test(IDictionary fields) {
            RecordAnswers record = new RecordAnswers(Evaluator, fields);
            ClauseIndex index = IndexFor(fields);
            bool[] matched = new bool[owners.Count];
            Outcome[] undecided = new Outcome[owners.Count];
            foreach (int number in index.WaysWorthTesting(fields, record)) {
                ReadyWay way = Ways[number];
                if (matched[way.OwnerNumber]) { continue; }
                Outcome outcome = index.Settled[number] ?? record.OutcomeOf(way.Clauses, way.LeftOutFails);
                if (outcome.Result == 1) { matched[way.OwnerNumber] = true; }
                if (outcome.Result == -1) {
                    Outcome earlier = undecided[way.OwnerNumber];
                    undecided[way.OwnerNumber] = earlier == null ? outcome : Together(earlier, outcome);
                }
            }
            List<object> ownersMatched = new List<object>();
            List<int> entries = new List<int>();
            for (int i = 0; i < owners.Count; i++) {
                if (matched[i]) { ownersMatched.Add(owners[i]); }
                else if (undecided[i] != null) { entries.Add(EntryNumberOf(i, undecided[i])); }
            }
            return ClauseStore.NewResult(ownersMatched.ToArray(), UndecidedList(entries));
        }

        // Two undecided ways of one owner: the fields of both.
        private static Outcome Together(Outcome one, Outcome other) {
            Outcome both = new Outcome { Result = -1, TimedOut = one.TimedOut || other.TimedOut };
            both.LeftOut.AddRange(one.LeftOut);
            foreach (string field in other.LeftOut) { if (!both.LeftOut.Contains(field)) { both.LeftOut.Add(field); } }
            return both;
        }

        private int EntryNumberOf(int owner, Outcome outcome) {
            if (outcome.EntryNumber >= 0) { return outcome.EntryNumber; }
            StringBuilder content = new StringBuilder(outcome.TimedOut ? "1" : "0");
            foreach (string field in outcome.LeftOut) { ClauseEvaluator.AppendText(content, field); }
            content.Append('|').Append(owner.ToString(CultureInfo.InvariantCulture));
            int number;
            if (!entryNumbers.TryGetValue(content.ToString(), out number)) {
                Hashtable entry = new Hashtable(StringComparer.OrdinalIgnoreCase);
                entry["Owner"] = owners[owner];
                entry["Fields"] = outcome.LeftOut.ToArray();
                entry["TimedOut"] = outcome.TimedOut;
                number = undecidedEntries.Count;
                undecidedEntries.Add(entry);
                entryNumbers.Add(content.ToString(), number);
            }
            outcome.EntryNumber = number;
            return number;
        }

        private object[] UndecidedList(List<int> entries) {
            StringBuilder content = new StringBuilder();
            foreach (int number in entries) { content.Append(number.ToString(CultureInfo.InvariantCulture)).Append(' '); }
            object[] list;
            if (!undecidedLists.TryGetValue(content.ToString(), out list)) {
                list = new object[entries.Count];
                for (int i = 0; i < list.Length; i++) { list[i] = undecidedEntries[entries[i]]; }
                undecidedLists.Add(content.ToString(), list);
            }
            return list;
        }
    }

    // A test that a way cannot match or be undecided without, unless it
    // holds or cannot be told, and the ways it leads to.
    internal sealed class Lead {
        internal ReadyTest Test;
        internal List<int> Ways = new List<int>();
        internal RecordAnswers LastAskedOf;
    }

    // The leads that rest on one field.
    internal sealed class FieldLeads {
        internal readonly Dictionary<string, List<int>> WholeValues = new Dictionary<string, List<int>>(StringComparer.OrdinalIgnoreCase);
        internal readonly Dictionary<string, List<int>> LastParts = new Dictionary<string, List<int>>(StringComparer.OrdinalIgnoreCase);
        internal readonly Dictionary<long, List<Lead>> ThreeCharacters = new Dictionary<long, List<Lead>>();
        internal readonly Dictionary<string, List<Lead>> ShortValues = new Dictionary<string, List<Lead>>(StringComparer.Ordinal);   // of fewer than three
        internal readonly Dictionary<int, Lead> Others = new Dictionary<int, Lead>();    // by the test's number
    }

    // For one kind of record and one set of fields held, the ways worth
    // testing on a record's values. It leaves out none that could match or be
    // undecided; the test of each way it gives decides. Its lookups take every
    // dash and either letter case as one, which can only give a way too many.
    public sealed class ClauseIndex {
        // A field for which the kind's ways name fewer different values leads
        // only where no other does: most records hold one of them.
        private const int FewValues = 20;
        private const int NoLead = int.MaxValue;

        private readonly ReadyWays ways;
        private readonly HashSet<string> held;
        private readonly Dictionary<string, FieldLeads> leadsByField = new Dictionary<string, FieldLeads>(StringComparer.Ordinal);
        private readonly List<int> always = new List<int>();

        // The outcome of a way none of whose tests reads a field held: the
        // same for every record of the set. Null for the others.
        internal readonly Outcome[] Settled;

        public int SettledCount { get; private set; }
        public int DeniedCount { get; private set; }       // a clause on fields not held says no
        public int AlwaysTestedCount { get { return always.Count - SettledCount; } }

        internal ClauseIndex(ReadyWays ways, string[] held) {
            this.ways = ways;
            this.held = new HashSet<string>(held, StringComparer.Ordinal);
            Settled = new Outcome[ways.Ways.Count];
            // What a test on a field not held gives hangs on no value.
            Dictionary<string, object> anyValues = new Dictionary<string, object>(StringComparer.Ordinal);
            foreach (string field in held) { anyValues[field] = "any"; }
            RecordAnswers anyRecord = new RecordAnswers(ways.Evaluator, anyValues);

            List<Lead> byThreeCharacters = new List<Lead>();
            foreach (ReadyWay way in ways.Ways) {
                bool settled = true;
                bool denied = false;
                foreach (ReadyTest[] clause in way.Clauses) {
                    if (!Array.TrueForAll(clause, IsOnFieldNotHeld)) { settled = false; }
                    else if (anyRecord.ResultOf(clause, way.LeftOutFails) == 0) { denied = true; }
                }
                if (denied) { DeniedCount++; continue; }
                if (settled) {
                    Settled[way.Number] = anyRecord.OutcomeOf(way.Clauses, way.LeftOutFails);
                    SettledCount++;
                    always.Add(way.Number);
                    continue;
                }
                ReadyTest[] leading = null;
                int leadingRank = NoLead;
                foreach (ReadyTest[] clause in way.Clauses) {
                    int rank = 0;
                    foreach (ReadyTest test in clause) { rank = Math.Max(rank, RankOf(test)); }
                    if (rank < leadingRank) { leadingRank = rank; leading = clause; }
                }
                if (leading == null) { always.Add(way.Number); continue; }
                foreach (ReadyTest test in leading) { AddLead(test, way.Number, byThreeCharacters); }
            }
            PlaceByThreeCharacters(byThreeCharacters);
        }

        private bool IsOnFieldNotHeld(ReadyTest test) {
            return !held.Contains(test.Field) || (test.OtherField != null && !held.Contains(test.OtherField));
        }

        // How well a test leads, the least the best.
        private int RankOf(ReadyTest test) {
            if (test.Not || test.Word == "exists" || IsOnFieldNotHeld(test)) { return NoLead; }
            int rank;
            switch (test.Word) {
                case "equals": rank = 0; break;
                case "ends-with": rank = HasLastParts(test) ? 1 : 4; break;
                case "starts-with": rank = 2; break;
                case "contains-all": rank = 3; break;
                case "contains": rank = 4; break;
                default: rank = 5; break;
            }
            return ways.FieldsRead[test.Field].ValuesNamed.Count < FewValues ? rank + 10 : rank;
        }

        private static bool HasLastParts(ReadyTest test) {
            foreach (string value in test.Values) { if (value.IndexOf('\\') < 0) { return false; } }
            return true;
        }

        private static string LastPart(string text) { return text.Substring(text.LastIndexOf('\\') + 1); }

        private void AddLead(ReadyTest test, int way, List<Lead> byThreeCharacters) {
            FieldLeads leads;
            if (!leadsByField.TryGetValue(test.Field, out leads)) { leadsByField[test.Field] = leads = new FieldLeads(); }
            if (test.Word == "equals" && !test.HasUnreadableValue) {
                foreach (string value in test.Values) { AddTo(leads.WholeValues, ClauseEvaluator.WithOneDash(value), way); }
                return;
            }
            if (test.Word == "ends-with" && !test.HasUnreadableValue && HasLastParts(test)) {
                foreach (string value in test.Values) { AddTo(leads.LastParts, ClauseEvaluator.WithOneDash(LastPart(value)), way); }
                return;
            }
            Lead lead;
            if (!leads.Others.TryGetValue(test.Number, out lead)) {
                lead = new Lead { Test = test };
                leads.Others.Add(test.Number, lead);
                if (IsFoundByCharacters(test)) { byThreeCharacters.Add(lead); }
            }
            lead.Ways.Add(way);
        }

        private static void AddTo<TKey, TItem>(Dictionary<TKey, List<TItem>> lists, TKey key, TItem item) {
            List<TItem> list;
            if (!lists.TryGetValue(key, out list)) { lists[key] = list = new List<TItem>(); }
            list.Add(item);
        }

        // Whether every text the test holds for has one of its values in it,
        // or, where all must be there, one of three characters or more.
        private static bool IsFoundByCharacters(ReadyTest test) {
            if (test.HasUnreadableValue) { return false; }
            if (test.Word == "contains-all") { return Array.Exists(test.Values, IsLongEnough); }
            return test.Word == "contains" || test.Word == "starts-with" || test.Word == "ends-with";
        }

        private static bool IsLongEnough(string value) { return value.Length >= 3; }

        private static string Folded(string text) { return ClauseEvaluator.WithOneDash(text).ToUpperInvariant(); }

        private static long ThreeAt(string folded, int place) {
            return ((long)folded[place] << 32) | ((long)folded[place + 1] << 16) | folded[place + 2];
        }

        // Each lead under the three characters of its values that the fewest
        // others hold, so that a text is read once, not once for every test.
        private void PlaceByThreeCharacters(List<Lead> leads) {
            Dictionary<long, int> uses = new Dictionary<long, int>();
            foreach (Lead lead in leads) {
                foreach (string value in lead.Test.Values) {
                    string folded = Folded(value);
                    for (int i = 0; i + 3 <= folded.Length; i++) {
                        int count;
                        uses.TryGetValue(ThreeAt(folded, i), out count);
                        uses[ThreeAt(folded, i)] = count + 1;
                    }
                }
            }
            foreach (Lead lead in leads) {
                FieldLeads ofField = leadsByField[lead.Test.Field];
                ofField.Others.Remove(lead.Test.Number);
                bool allValues = lead.Test.Word == "contains-all";
                long rarest = 0;
                int rarestUses = int.MaxValue;
                foreach (string value in lead.Test.Values) {
                    string folded = Folded(value);
                    if (!allValues) { rarestUses = int.MaxValue; }
                    for (int i = 0; i + 3 <= folded.Length; i++) {
                        long three = ThreeAt(folded, i);
                        if (uses[three] < rarestUses) { rarest = three; rarestUses = uses[three]; }
                    }
                    if (allValues) { continue; }
                    if (IsLongEnough(value)) { AddTo(ofField.ThreeCharacters, rarest, lead); }
                    else { AddTo(ofField.ShortValues, folded, lead); }
                }
                if (allValues) { AddTo(ofField.ThreeCharacters, rarest, lead); }
            }
        }

        // The numbers of the ways worth testing, in the ways' order.
        internal List<int> WaysWorthTesting(IDictionary fields, RecordAnswers record) {
            HashSet<int> numbers = new HashSet<int>(always);
            foreach (KeyValuePair<string, FieldLeads> leads in leadsByField) {
                bool hexadecimal = ways.FieldsRead[leads.Key].Hexadecimal;
                foreach (string text in ClauseEvaluator.TextsOf(fields, leads.Key)) {
                    string compared = ClauseEvaluator.AsCompared(text, hexadecimal, true);
                    List<int> led;
                    if (leads.Value.WholeValues.TryGetValue(compared, out led)) { numbers.UnionWith(led); }
                    if (leads.Value.LastParts.TryGetValue(LastPart(compared), out led)) { numbers.UnionWith(led); }
                    if (leads.Value.ThreeCharacters.Count == 0 && leads.Value.ShortValues.Count == 0) { continue; }
                    string folded = compared.ToUpperInvariant();
                    foreach (KeyValuePair<string, List<Lead>> value in leads.Value.ShortValues) {
                        if (folded.IndexOf(value.Key, StringComparison.Ordinal) < 0) { continue; }
                        foreach (Lead lead in value.Value) { AddWhereNotDenied(numbers, lead, record); }
                    }
                    for (int i = 0; i + 3 <= folded.Length; i++) {
                        List<Lead> found;
                        if (!leads.Value.ThreeCharacters.TryGetValue(ThreeAt(folded, i), out found)) { continue; }
                        foreach (Lead lead in found) { AddWhereNotDenied(numbers, lead, record); }
                    }
                }
                foreach (Lead lead in leads.Value.Others.Values) { AddWhereNotDenied(numbers, lead, record); }
            }
            List<int> inOrder = new List<int>(numbers);
            inOrder.Sort();
            return inOrder;
        }

        private static void AddWhereNotDenied(HashSet<int> numbers, Lead lead, RecordAnswers record) {
            if (lead.LastAskedOf == record) { return; }
            lead.LastAskedOf = record;
            if (record.AnswerOf(lead.Test) != Answer.DoesNotHold) { numbers.UnionWith(lead.Ways); }
        }
    }
}
'@
    }
    @{
        # Stage 3: 5-csv/one-walk. JSON text, written by hand, never
        # ConvertTo-Json. A row has about a hundred keys and strings: in
        # PowerShell their text took a third of the time a row took to write
        # (0.39 of 1.2 ms, measured in PowerShell 7).
        Name   = 'JsonText'
        Source = @'
namespace HELPER_NAMESPACE {
    using System;
    using System.Collections;
    using System.Collections.Specialized;
    using System.Globalization;
    using System.Management.Automation;
    using System.Text;

    public static class JsonText {
        // A string, a boolean, a whole number, or an array or an ordered
        // dictionary of these and of each other, with no space between them; a
        // dictionary's value can be null too; anything else throws.
        public static string Of(object value) {
            StringBuilder text = new StringBuilder();
            Append(text, value);
            return text.ToString();
        }

        private static void Append(StringBuilder to, object value) {
            PSObject wrapped = value as PSObject;
            if (wrapped != null) { value = wrapped.BaseObject; }
            string text = value as string;
            if (text != null) { AppendString(to, text); return; }
            if (value is int || value is long || value is uint || value is ulong || value is byte || value is sbyte || value is short || value is ushort) {
                to.Append(Convert.ToString(value, CultureInfo.InvariantCulture));
                return;
            }
            if (value is bool) { to.Append((bool)value ? "true" : "false"); return; }
            OrderedDictionary members = value as OrderedDictionary;
            if (members != null) {
                to.Append('{');
                bool first = true;
                foreach (DictionaryEntry member in members) {
                    if (!first) { to.Append(','); }
                    first = false;
                    AppendString(to, Convert.ToString(member.Key, CultureInfo.InvariantCulture));
                    to.Append(':');
                    if (member.Value == null) { to.Append("null"); } else { Append(to, member.Value); }
                }
                to.Append('}');
                return;
            }
            IList items = value as IList;
            if (items == null) {
                throw new ArgumentException("no JSON text is made of a value of this type:\n" + (value == null ? "null" : value.GetType().FullName));
            }
            to.Append('[');
            for (int i = 0; i < items.Count; i++) {
                if (i > 0) { to.Append(','); }
                Append(to, items[i]);
            }
            to.Append(']');
        }

        // Escaped: ", \, a control character below U+0020 and half of a
        // surrogate pair standing alone; nothing else, nothing trimmed.
        private static void AppendString(StringBuilder to, string text) {
            to.Append('"');
            int written = 0; // the characters before this place are in the text
            for (int i = 0; i < text.Length; i++) {
                char one = text[i];
                if (one >= ' ' && one != '"' && one != '\\' && !char.IsSurrogate(one)) { continue; }
                if (char.IsHighSurrogate(one) && i + 1 < text.Length && char.IsLowSurrogate(text[i + 1])) { i++; continue; }
                to.Append(text, written, i - written).Append('\\');
                if (one == '"' || one == '\\') { to.Append(one); }
                else { to.Append('u').Append(((int)one).ToString("x4", CultureInfo.InvariantCulture)); }
                written = i + 1;
            }
            to.Append(text, written, text.Length - written).Append('"');
        }
    }
}
'@
    }
    @{
        # A row's cells as the text of an ODS sheet's row (functions\Ods.ps1;
        # ADR 0007: about 0.03 ms a row, PowerShell's best about 0.30 ms, both
        # on 5.1; one real timeline has 180,246 rows).
        Name   = 'OdsRowText'
        Source = @'
namespace HELPER_NAMESPACE {
    using System;
    using System.Text;

    // The rows of one ODS sheet as text.
    public sealed class OdsRowText {
        private readonly string[] kinds;
        private readonly string[] textStarts;
        private readonly int charactersPerLine;
        private readonly int mostLines;

        // Each column's kind and the start of its text cell; the characters a
        // line of the details column holds, 0 where every row is one line high;
        // the most lines a row is high.
        public OdsRowText(string[] kinds, string[] textStarts, int charactersPerLine, int mostLines) {
            this.kinds = kinds;
            this.textStarts = textStarts;
            this.charactersPerLine = charactersPerLine;
            this.mostLines = mostLines;
        }

        // A row's cells as one table:table-row, on one line. valueFiles: by the
        // line of Details, the file of the long value it holds, named from the
        // run folder, or ""; null where the row has none. Its name is a link on
        // that line alone, never where the evidence holds the same text.
        public string Of(string[] cells, string[] valueFiles) {
            StringBuilder xml = new StringBuilder(2048);
            int height = 1;
            for (int i = 0; i < cells.Length; i++) {
                string text = cells[i];
                if (text.Length == 0) { xml.Append("<table:table-cell/>"); continue; }
                if (kinds[i] == "time" && IsUtcTime(text)) {
                    // Cut to five digits of a second: Calc rounds what it shows to five.
                    xml.Append("<table:table-cell table:style-name=\"time\" office:value-type=\"date\" office:date-value=\"").Append(text, 0, 25);
                    xml.Append("\"><text:p>").Append(text, 0, 25).Append("Z</text:p></table:table-cell>");
                    continue;
                }
                if (kinds[i] == "count") {
                    xml.Append("<table:table-cell office:value-type=\"float\" office:value=\"").Append(text).Append("\"><text:p>");
                    xml.Append(text).Append("</text:p></table:table-cell>");
                    continue;
                }
                xml.Append(textStarts[i]);
                if (kinds[i] == "details") {
                    int lines = AppendParagraphs(xml, text, valueFiles);
                    if (charactersPerLine > 0) { height = Math.Min(lines, mostLines); }
                } else {
                    AppendText(xml, text, 0, text.Length);
                }
                xml.Append("</text:p></table:table-cell>");
            }
            return "<table:table-row table:style-name=\"lines" + height + "\">" + xml.ToString() + "</table:table-row>";
        }

        // yyyy-MM-ddTHH:mm:ss.fffffffZ, the one form in which a time known to be UTC is written.
        private static bool IsUtcTime(string text) {
            const string form = "0000-00-00T00:00:00.0000000Z";
            if (text.Length != form.Length) { return false; }
            for (int i = 0; i < form.Length; i++) {
                if (form[i] == '0' ? (text[i] < '0' || text[i] > '9') : text[i] != form[i]) { return false; }
            }
            return true;
        }

        // Each line a paragraph. Returns the lines they take in the column, an
        // estimate: Calc wraps by the letters' widths.
        private int AppendParagraphs(StringBuilder xml, string text, string[] valueFiles) {
            int lines = 0;
            int paragraph = 0;
            int start = 0;
            while (true) {
                int end = text.IndexOf('\n', start);
                int stop = end < 0 ? text.Length : end;
                if (end > start && text[end - 1] == '\r') { stop = end - 1; }
                if (start > 0) { xml.Append("</text:p><text:p>"); }
                if (valueFiles != null && paragraph < valueFiles.Length && valueFiles[paragraph].Length > 0) {
                    AppendLinkedLine(xml, text, start, stop, valueFiles[paragraph]);
                } else {
                    AppendText(xml, text, start, stop);
                }
                paragraph++;
                lines++;
                if (charactersPerLine > 0 && stop - start > charactersPerLine) { lines += (stop - start - 1) / charactersPerLine; }
                if (end < 0) { return lines; }
                start = end + 1;
            }
        }

        // The characters from start to before stop, valueFile, the last of its
        // name there, a link to it. The target begins with ../ because Calc
        // takes the workbook itself for the folder a link starts from; the name
        // needs no escaping, being letters, digits and . _ - alone
        // (Get-ValueFileName).
        private static void AppendLinkedLine(StringBuilder xml, string text, int start, int stop, string valueFile) {
            int name = text.LastIndexOf(valueFile, stop - 1, stop - start, StringComparison.Ordinal);
            AppendText(xml, text, start, name);
            xml.Append("<text:a xlink:type=\"simple\" xlink:href=\"../").Append(valueFile.Replace('\\', '/')).Append("\">").Append(valueFile).Append("</text:a>");
            AppendText(xml, text, name + valueFile.Length, stop);
        }

        // The characters from start to before stop, as a paragraph's content. Kept
        // but these: a tab is four spaces, and U+FFFE and U+FFFF, which no XML
        // file can hold, U+FFFD. A reader drops a space at the paragraph's start
        // or end or after another (OpenDocument 1.3, part 3, 6.1.2), so each such
        // run is written as an element with its count.
        private static void AppendText(StringBuilder xml, string text, int start, int stop) {
            int written = start; // the characters before this place are in the text
            for (int i = start; i < stop; i++) {
                char one = text[i];
                if (one != ' ' && one != '&' && one != '<' && one != '>' && one != '\t' && one < '\uFFFE') { continue; }
                int after = i + 1;
                string instead = null;
                if (one == ' ') {
                    while (after < stop && text[after] == ' ') { after++; }
                    if (after - i == 1 && i > start && after < stop) { continue; }
                    instead = "<text:s text:c=\"" + (after - i) + "\"/>";
                } else if (one == '&') { instead = "&amp;"; }
                else if (one == '<') { instead = "&lt;"; }
                else if (one == '>') { instead = "&gt;"; }
                else if (one == '\t') { instead = "<text:s text:c=\"4\"/>"; }
                else { instead = "\uFFFD"; }
                xml.Append(text, written, i - written).Append(instead);
                written = after;
                i = after - 1;
            }
            xml.Append(text, written, stop - written);
        }
    }
}
'@
    }
)
