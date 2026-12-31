// SPDX-License-Identifier: 0BSD
// Copyright (C) 2026 by outis
//
// Whether a program's path lies in the Windows folder of one installation.
namespace Noctuary.Helpers {
    using System;
    using System.Collections;
    using System.Collections.Generic;

    public static class WindowsPlace {
        // Whether the volume that a record's path names is Windows' own: the one
        // test, for every reader. form, volume: ProgramPath's of the path; place:
        // Get-WindowsPlace's of the record's installation. A device number is told
        // by the System log's 98 at the record's own time; where none tells it, and
        // of any other name, by the names the place holds. Null where two volumes
        // could be it; no where the place holds nothing on it.
        public static bool? HasVolume(KeptRecord record, string form, string volume, IDictionary place) {
            string drive = PowerShellValue.ReadText(place["Drive"]);
            if (form == "drive") { return PowerShellValue.IsSameInAnyCase(volume, drive); }
            VolumeLetters letters = (VolumeLetters)PowerShellValue.Unwrap(place["Letters"]);
            if (form == "device" && letters != null) {
                bool? told = letters.HadLetter(record, volume, drive);
                if (told.HasValue) { return told; }
            }
            if (((HashSet<string>)PowerShellValue.Unwrap(place["Volumes"])).Contains(volume)) { return true; }
            HashSet<string> otherIds = (HashSet<string>)PowerShellValue.Unwrap(place["OtherIds"]);
            if (otherIds != null && otherIds.Contains(volume)) { return false; }
            if (Array.IndexOf(PowerShellValue.ReadTexts(place["UnknownForms"]), form) >= 0) { return null; }
            return false;
        }

        // Whether a record's path is one of the programs (paths below the Windows
        // folder) in that folder, on its volume. No where the place, or its volume,
        // is not known. place: Get-WindowsPlace's, or null.
        public static bool Holds(KeptRecord record, string path, HashSet<string> programs, IDictionary place) {
            string below = ReadBelow(record, path, place);
            return below != null && programs.Contains(below);
        }

        // What a record's path has below that folder, from its first backslash on;
        // null where it is not in it, or that is not known.
        internal static string ReadBelow(KeptRecord record, string path, IDictionary place) {
            if (place == null) { return null; }
            string folder = PowerShellValue.ReadText(place["Folder"]);
            ProgramPath program = ProgramPath.Read(path, PowerShellValue.ReadText(place["Drive"]) + folder);
            if (program == null || !program.Path.StartsWith(folder, StringComparison.OrdinalIgnoreCase)) { return null; }
            return HasVolume(record, program.Form, program.Volume, place) == true ? program.Path.Substring(folder.Length) : null;
        }
    }
}
