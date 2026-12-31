// SPDX-License-Identifier: 0BSD
// Copyright (C) 2026 by outis
//
// A field's value as a rule compares it ($JoinRules' Compare).
namespace Noctuary.Helpers {
    using System;
    using System.Globalization;
    using System.Net;
    using System.Text;
    using System.Text.RegularExpressions;

    public static class ComparedValue {
        private static readonly Regex hexDigits = new Regex(@"\A[0-9A-Fa-f-]+\z", RegexOptions.IgnoreCase);
        private static readonly Regex hexBytes = new Regex(@"\A[0-9A-F]{2}(-[0-9A-F]{2})*\z", RegexOptions.IgnoreCase);
        // An IP address, with or without a port after it: 203.0.113.7:64481,
        // [2001:db8::7]:64481.
        private static readonly Regex addressV4 = new Regex(@"\A([0-9]{1,3}(?:\.[0-9]{1,3}){3})(?::[0-9]+)?\z");
        private static readonly Regex addressV6 = new Regex(@"\A(?:\[([0-9A-Fa-f:.%]*:[0-9A-Fa-f:.%]*)\](?::[0-9]+)?|([0-9A-Fa-f:.%]*:[0-9A-Fa-f:.%]*))\z");
        private const int GuidLength = 38; // characters, braces included, a byte each

        // Two values tie where these are the same, case and all. Null: it ties
        // nothing, as "" never does, nor, as a number, what is none. A program's
        // path is what follows its volume: whether the volumes agree is asked of
        // each pair (ProgramPath.cs). "hex, any case": hexadecimal digits and
        // hyphens alone, braces round them aside. "leading GUID": the GUID in
        // braces that the bytes begin with, which EvtxECmd writes as pairs joined
        // by hyphens. "address": an IP address, a port after it aside, however it is
        // written. "next number": the right side's number as digits 0 to 9 write it,
        // the left side's and 1. windowsFolder: ProgramPath's.
        public static string Read(string value, string compare, string windowsFolder, bool isLeft = false) {
            string compared = "";
            switch (compare) {
                case "equal": compared = value; break;
                case "account name": compared = value.Substring(value.LastIndexOf('\\') + 1).ToUpperInvariant(); break;
                case "program path":
                    ProgramPath program = ProgramPath.Read(value, windowsFolder);
                    if (program != null) { compared = program.Path.ToUpperInvariant(); }
                    break;
                case "number": compared = ReadNumber(value); break;
                case "next number":
                    long number;
                    if (long.TryParse(value, NumberStyles.None, CultureInfo.InvariantCulture, out number)) {
                        compared = ((ulong)number + (isLeft ? 1UL : 0UL)).ToString(CultureInfo.InvariantCulture);
                    }
                    break;
                case "hex, any case":
                    string digits = value.TrimStart('{').TrimEnd('}');
                    if (hexDigits.IsMatch(digits)) { compared = digits.ToUpperInvariant(); }
                    break;
                case "leading GUID": compared = ReadLeadingGuid(value); break;
                case "address": compared = ReadAddress(value); break;
            }
            return compared.Length == 0 ? null : compared;
        }

        // One that begins 0x is hexadecimal, any other decimal.
        private static string ReadNumber(string value) {
            bool isHexadecimal = value.StartsWith("0x", StringComparison.OrdinalIgnoreCase);
            ulong number;
            return ulong.TryParse(isHexadecimal ? value.Substring(2) : value, isHexadecimal ? NumberStyles.AllowHexSpecifier : NumberStyles.None,
                CultureInfo.InvariantCulture, out number) ? number.ToString(CultureInfo.InvariantCulture) : "";
        }

        private static string ReadAddress(string value) {
            Match match = addressV4.Match(value);
            if (!match.Success) { match = addressV6.Match(value); }
            if (!match.Success) { return ""; }
            IPAddress address;
            return IPAddress.TryParse(match.Groups[1].Success ? match.Groups[1].Value : match.Groups[2].Value, out address) ? address.ToString() : "";
        }

        private static string ReadLeadingGuid(string value) {
            byte[] bytes = ReadHexBytes(value);
            if (bytes == null || bytes.Length < GuidLength) { return ""; }
            Guid guid;
            return Guid.TryParseExact(Encoding.ASCII.GetString(bytes, 0, GuidLength), "B", out guid) ? guid.ToString("B").ToUpperInvariant() : "";
        }

        // The bytes that a text writes as pairs joined by hyphens; null where it
        // is no such text.
        internal static byte[] ReadHexBytes(string value) {
            if (!hexBytes.IsMatch(value)) { return null; }
            return Array.ConvertAll<string, byte>(value.Split('-'), delegate(string pair) { return Convert.ToByte(pair, 16); });
        }
    }
}
