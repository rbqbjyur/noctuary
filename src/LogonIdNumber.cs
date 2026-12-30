// SPDX-License-Identifier: 0BSD
// Copyright (C) 2026 by outis
//
// A logon ID as it is compared: ConvertTo-ComparedValue's 'number', for the
// steps in C#.
namespace Noctuary.Helpers {
    using System;
    using System.Globalization;

    public static class LogonIdNumber {
        // The decimal digits of what a text writes, hexadecimal where it begins 0x;
        // null where it is no number.
        public static string Of(string text) {
            bool isHexadecimal = text.StartsWith("0x", StringComparison.OrdinalIgnoreCase);
            ulong number;
            if (!ulong.TryParse(isHexadecimal ? text.Substring(2) : text, isHexadecimal ? NumberStyles.AllowHexSpecifier : NumberStyles.None,
                    CultureInfo.InvariantCulture, out number)) { return null; }
            return number.ToString(CultureInfo.InvariantCulture);
        }
    }
}
