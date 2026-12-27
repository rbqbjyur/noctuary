// SPDX-License-Identifier: 0BSD
// Copyright (C) 2026 by outis
//
// A program's path as a record writes it: the volume in front, and the path on
// it.
namespace HELPER_NAMESPACE {
    using System;
    using System.Text.RegularExpressions;

    public sealed class ProgramPath {
        // A prefix that names no volume, what names the volume (or Windows' own
        // variable), then the path on it.
        private static readonly Regex writtenForm = new Regex(
            @"\A(?:\\\?\?\\|\\\\\?\\)?(?:(?<windows>%SystemRoot%|%windir%)|(?<drive>[A-Z]:)|(?<device>\\Device\\HarddiskVolume[0-9]+)|" +
            @"(?<shadow>\\Device\\HarddiskVolumeShadowCopy[0-9]+)|(?<id>\\VOLUME\{[^\\{}]+\})|(?<system>SYSVOL))(?<path>\\.+)\z",
            RegexOptions.IgnoreCase | RegexOptions.CultureInvariant | RegexOptions.Singleline);
        private static readonly string[] volumeForms = { "drive", "device", "shadow", "id", "system" };

        public string Form;   // how the volume is named: one of volumeForms
        public string Volume;
        public string Path;   // the rest, from its first backslash on

        // A \??\ or \\?\ in front is dropped, and Windows' own variable is
        // windowsFolder, or Windows' default where that is "". Null with no volume
        // in front: a name alone, an app package, a share.
        public static ProgramPath Read(string value, string windowsFolder) {
            Match match = writtenForm.Match(value);
            if (match.Success && match.Groups["windows"].Success) {
                string folder = PowerShellValue.IsSame(windowsFolder, "") ? @"C:\Windows" : windowsFolder;
                match = writtenForm.Match(folder.TrimEnd('\\') + match.Groups["path"].Value);
            }
            foreach (string form in volumeForms) {
                if (match.Groups[form].Success) { return new ProgramPath { Form = form, Volume = match.Groups[form].Value, Path = match.Groups["path"].Value }; }
            }
            return null;
        }

        // Whether two paths, each with a volume and alike after it, can be on one:
        // named in one form, the names have to be the same; in two, nothing says
        // they differ. A shadow copy is no volume but itself.
        public static bool VolumesAgree(string one, string other, string windowsFolder) {
            ProgramPath onePath = Read(one, windowsFolder);
            ProgramPath otherPath = Read(other, windowsFolder);
            if (onePath.Form == otherPath.Form) { return string.Equals(onePath.Volume, otherPath.Volume, StringComparison.OrdinalIgnoreCase); }
            return onePath.Form != "shadow" && otherPath.Form != "shadow";
        }
    }
}
