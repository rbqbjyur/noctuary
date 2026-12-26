// SPDX-License-Identifier: 0BSD
// Copyright (C) 2026 by outis
//
// Where a path leads: Windows' final path for an open file or folder.
// Nothing in PowerShell 5.1 or the .NET Framework gives it, and
// comparing paths as text let a \\?\ path into the Windows folder
// past the check (round 0.2.2). A share's final path is its server's
// name for it, so a share of this machine is traced to its folder by
// the identity Windows gives a file: its volume's serial number, its
// file index and its creation time, the same through a share and on
// the volume (seen on Windows 11, 2026-12-21).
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
