// SPDX-License-Identifier: 0BSD
// Copyright (C) 2026 by outis
//
// The time a payload's field holds, as Get-RecordTime reads it for the steps in
// PowerShell, which says what each form is and where it was seen.
namespace Noctuary.Helpers {
    using System;
    using System.Globalization;
    using System.Text.RegularExpressions;

    public static class PayloadTime {
        private static readonly string[] forms = { "yyyy-MM-dd HH:mm:ss.fffffff", "yyyy-MM-dd'T'HH:mm:ss.fff'Z'", "yyyy-MM-dd HH:mm:ss.fff" };
        // Where Windows' file times begin: Defender writes it for a detection it
        // gives no time of (the knowledge base, inferred).
        private const string NoTimeText = "1601-01-01T00:00:00.000Z";
        private const int BytesTextLength = 191; // 64 bytes, two digits each, a hyphen between two
        private static readonly Regex bytesText = new Regex(@"\A[0-9A-F]{2}(?:-[0-9A-F]{2}){63}\z", RegexOptions.IgnoreCase | RegexOptions.CultureInvariant);

        // held: what the record's Fields hold under the name, null for nothing.
        // Null where that is no one text, or is in none of the forms. Its kind says
        // nothing: whether it is UTC is the tables'.
        public static DateTime? Read(object held) {
            string text = held as string;
            if (text == null || text == NoTimeText) { return null; }
            if (text.Length == BytesTextLength && bytesText.IsMatch(text)) { text = SecondSystemTime(text); }
            DateTime time;
            if (DateTime.TryParseExact(text, forms, CultureInfo.InvariantCulture, DateTimeStyles.None, out time)) { return time; }
            return null;
        }

        // Whether the text says that no time is given: no time, and none that could
        // not be read.
        public static bool SaysNoTime(object held) { return (held as string) == NoTimeText; }

        // The second of two Windows SYSTEMTIMEs as a text of the last form: year,
        // month, day of the week, day, hour, minute, second and millisecond, the
        // low byte of each first.
        private static string SecondSystemTime(string text) {
            string[] bytes = text.Split('-');
            object[] parts = new object[8];
            for (int i = 0; i < parts.Length; i++) { parts[i] = Convert.ToInt32(bytes[16 + 2 * i + 1] + bytes[16 + 2 * i], 16); }
            return string.Format(CultureInfo.InvariantCulture, "{0:d4}-{1:d2}-{3:d2} {4:d2}:{5:d2}:{6:d2}.{7:d3}", parts);
        }
    }
}
