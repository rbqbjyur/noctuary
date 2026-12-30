// SPDX-License-Identifier: 0BSD
// Copyright (C) 2026 by outis
//
// Whether a program's path lies in the Windows folder of one installation.
namespace Noctuary.Helpers {
    using System;
    using System.Collections;
    using System.Collections.Generic;

    public static class WindowsPlace {
        // Whether a path as a record gives it is one of the programs (paths below
        // the Windows folder) in that folder, on its volume. No where the place, or
        // its volume, is not known. place: Get-WindowsPlace's, or null.
        public static bool Holds(string path, HashSet<string> programs, IDictionary place) {
            if (place == null) { return false; }
            string drive = PowerShellValue.ReadText(place["Drive"]);
            string folder = PowerShellValue.ReadText(place["Folder"]);
            ProgramPath program = ProgramPath.Read(path, drive + folder);
            if (program == null) { return false; }
            bool isOnVolume = program.Form == "drive" ? PowerShellValue.IsSameInAnyCase(program.Volume, drive)
                : ((HashSet<string>)PowerShellValue.Unwrap(place["Volumes"])).Contains(program.Volume);
            return isOnVolume && program.Path.StartsWith(folder, StringComparison.OrdinalIgnoreCase) && programs.Contains(program.Path.Substring(folder.Length));
        }
    }
}
