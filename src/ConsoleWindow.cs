// SPDX-License-Identifier: 0BSD
// Copyright (C) 2026 by outis
//
// This process's own console window. Compiled because nothing in
// PowerShell 5.1 or the .NET Framework reads or sets QuickEdit, counts a
// console's processes or tells whether its window shows; and because a
// Ctrl+C while a .NET call runs is seen by no PowerShell handler before the
// call returns.
namespace Noctuary.Helpers {
    using System;
    using System.Collections.Generic;
    using System.ComponentModel;
    using System.Runtime.InteropServices;
    using System.Threading;

    public static class ConsoleWindow {
        private const int StandardInput = -10;   // STD_INPUT_HANDLE
        private const int StandardOutput = -11;  // STD_OUTPUT_HANDLE
        private const ushort KeyEvent = 1;       // KEY_EVENT
        private const ushort AltKey = 0x12;      // VK_MENU

        // What a Ctrl+C or Ctrl+Break cancels; null while none is watched for.
        private static volatile CancellationTokenSource stop;

        [DllImport("kernel32.dll", SetLastError = true)]
        private static extern IntPtr GetStdHandle(int which);

        [DllImport("kernel32.dll", SetLastError = true)]
        [return: MarshalAs(UnmanagedType.Bool)]
        private static extern bool GetConsoleMode(IntPtr console, out uint mode);

        [DllImport("kernel32.dll", SetLastError = true)]
        [return: MarshalAs(UnmanagedType.Bool)]
        private static extern bool SetConsoleMode(IntPtr console, uint mode);

        [DllImport("kernel32.dll", SetLastError = true)]
        private static extern uint GetConsoleProcessList([Out] uint[] processIds, uint length);

        [DllImport("kernel32.dll")]
        private static extern IntPtr GetConsoleWindow();

        [DllImport("user32.dll")]
        [return: MarshalAs(UnmanagedType.Bool)]
        private static extern bool IsWindowVisible(IntPtr window);

        // The console's input mode. Throws where standard input is no console.
        public static int GetInputMode() {
            uint mode;
            if (!GetConsoleMode(GetStdHandle(StandardInput), out mode)) { throw new Win32Exception(Marshal.GetLastWin32Error()); }
            return (int)mode;
        }

        public static void SetInputMode(int mode) {
            if (!SetConsoleMode(GetStdHandle(StandardInput), (uint)mode)) { throw new Win32Exception(Marshal.GetLastWin32Error()); }
        }

        // The console's output mode. Throws where standard output is no console.
        public static int GetOutputMode() {
            uint mode;
            if (!GetConsoleMode(GetStdHandle(StandardOutput), out mode)) { throw new Win32Exception(Marshal.GetLastWin32Error()); }
            return (int)mode;
        }

        // How many processes are attached to the console, this one included
        // (the whole count, even where the list is too short to hold it).
        public static int CountProcesses() {
            uint[] processIds = new uint[16];
            uint count = GetConsoleProcessList(processIds, (uint)processIds.Length);
            if (count == 0) { throw new Win32Exception(Marshal.GetLastWin32Error()); }
            return (int)count;
        }

        [DllImport("kernel32.dll", CharSet = CharSet.Unicode, SetLastError = true)]
        [return: MarshalAs(UnmanagedType.Bool)]
        private static extern bool WriteConsoleW(IntPtr console, string text, uint length, out uint written, IntPtr reserved);

        // Writes to the console in Unicode, whatever its code page, which
        // Console.Out keeps to: a name outside it would come out as '?'.
        public static void WriteText(string text) {
            while (text.Length > 0) {
                uint written;
                if (!WriteConsoleW(GetStdHandle(StandardOutput), text, (uint)text.Length, out written, IntPtr.Zero)) { throw new Win32Exception(Marshal.GetLastWin32Error()); }
                text = text.Substring((int)written);
            }
        }

        // INPUT_RECORD, with the fields of a KEY_EVENT_RECORD.
        [StructLayout(LayoutKind.Explicit, CharSet = CharSet.Unicode)]
        private struct InputRecord {
            [FieldOffset(0)] public ushort EventType;
            [FieldOffset(4)] public int KeyDown;
            [FieldOffset(8)] public ushort RepeatCount;
            [FieldOffset(10)] public ushort VirtualKeyCode;
            [FieldOffset(14)] public char Character;
            [FieldOffset(16)] public uint ControlKeyState;
        }

        [DllImport("kernel32.dll", CharSet = CharSet.Unicode, SetLastError = true)]
        [return: MarshalAs(UnmanagedType.Bool)]
        private static extern bool ReadConsoleInputW(IntPtr console, [Out] InputRecord[] records, uint length, out uint read);

        [DllImport("kernel32.dll", SetLastError = true)]
        [return: MarshalAs(UnmanagedType.Bool)]
        private static extern bool FlushConsoleInputBuffer(IntPtr console);

        [DllImport("kernel32.dll", SetLastError = true)]
        private static extern uint WaitForSingleObject(IntPtr handle, uint milliseconds);

        // The keys typed since the last call, waited for no longer than given;
        // none is written to the console. A character put in by its Alt code
        // comes with the release of the Alt key.
        public static ConsoleKeyInfo[] ReadKeys(int milliseconds) {
            List<ConsoleKeyInfo> keys = new List<ConsoleKeyInfo>();
            IntPtr console = GetStdHandle(StandardInput);
            if (WaitForSingleObject(console, (uint)milliseconds) != 0) { return keys.ToArray(); }
            InputRecord[] records = new InputRecord[256];
            uint read;
            if (!ReadConsoleInputW(console, records, (uint)records.Length, out read)) { throw new Win32Exception(Marshal.GetLastWin32Error()); }
            for (int i = 0; i < read; i++) {
                InputRecord record = records[i];
                if (record.EventType != KeyEvent) { continue; }
                if (record.KeyDown == 0 && !(record.VirtualKeyCode == AltKey && record.Character != 0)) { continue; }
                for (int j = 0; j < Math.Max(1, (int)record.RepeatCount); j++) {
                    keys.Add(new ConsoleKeyInfo(record.Character, (ConsoleKey)record.VirtualKeyCode, false, false, false));
                }
            }
            return keys.ToArray();
        }

        // Drops what was typed and not yet read.
        public static void DropKeys() {
            if (!FlushConsoleInputBuffer(GetStdHandle(StandardInput))) { throw new Win32Exception(Marshal.GetLastWin32Error()); }
        }

        public static bool IsVisible() { return IsWindowVisible(GetConsoleWindow()); }

        // From here a Ctrl+C or Ctrl+Break cancels the source, then goes on to
        // PowerShell's own handler, which stops the script as without this.
        public static void CancelOnControlC(CancellationTokenSource source) {
            bool watched = stop != null;
            stop = source;
            if (!watched) { Console.CancelKeyPress += CancelStop; }
        }

        public static void LeaveControlC() {
            Console.CancelKeyPress -= CancelStop;
            stop = null;
        }

        private static void CancelStop(object sender, ConsoleCancelEventArgs e) {
            CancellationTokenSource source = stop;
            if (source != null) { source.Cancel(); }
        }
    }
}
