// SPDX-License-Identifier: 0BSD
// Copyright (C) 2026 by outis

using System;
using System.Globalization;
using System.Text.RegularExpressions;
using CsvHelper;

namespace TLEFileNoctuary
{
    /// <summary>
    ///     Reads a time cell as noctuary writes it (docs/adr/0011):
    ///     <list type="bullet">
    ///         <item><c>2026-01-15T10:20:30.1234567Z</c>: UTC</item>
    ///         <item><c>2026-01-15T10:20:30.1234567</c>: a time of unknown zone, kept as written</item>
    ///         <item><c>not determined (reason)</c>, or empty: no time, an empty cell</item>
    ///         <item>anything else: an empty cell, counted in <see cref="UnreadTimes" />, damaged tokens too</item>
    ///     </list>
    /// </summary>
    internal sealed class RowTimeConverter : ICsvConverter<DateTime?>
    {
        private const string UtcForm = "yyyy-MM-dd'T'HH:mm:ss.fffffff'Z'";
        private const string UnknownZoneForm = "yyyy-MM-dd'T'HH:mm:ss.fffffff";
        private static readonly Regex NotDetermined = new Regex(@"\Anot determined \(.+\)\z", RegexOptions.CultureInvariant);

        /// <summary>
        ///     The unread time cells of the file being loaded. CsvHelper creates the converters itself, so the count can't
        ///     be a member of one; a file is read on one thread, and another file may load on another
        /// </summary>
        [ThreadStatic] internal static int UnreadTimes;

        /// <summary>The line of the first of them, numbered as the grid's Line column</summary>
        [ThreadStatic] internal static long FirstUnreadLine;

        public DateTime? Read(CsvReader reader, int index)
        {
            var text = reader.GetString(index);
            if (string.IsNullOrEmpty(text) || NotDetermined.IsMatch(text))
            {
                return null;
            }

            if (DateTime.TryParseExact(text, UtcForm, CultureInfo.InvariantCulture,
                    DateTimeStyles.AssumeUniversal | DateTimeStyles.AdjustToUniversal, out var utc))
            {
                return utc;
            }

            if (DateTime.TryParseExact(text, UnknownZoneForm, CultureInfo.InvariantCulture, DateTimeStyles.None,
                    out var ofUnknownZone))
            {
                return ofUnknownZone;
            }

            if (UnreadTimes == 0)
            {
                FirstUnreadLine = reader.RowNumber;
            }

            UnreadTimes++;
            return null;
        }

        public void Write(CsvWriter writer, DateTime? value) => writer.WriteField(AsWritten(value));

        /// <summary>A time in the form its cell had; empty for none</summary>
        internal static string AsWritten(DateTime? time) =>
            time?.ToString(time.Value.Kind == DateTimeKind.Utc ? UtcForm : UnknownZoneForm,
                CultureInfo.InvariantCulture) ?? string.Empty;
    }
}
