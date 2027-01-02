// SPDX-License-Identifier: 0BSD
// Copyright (C) 2026 by outis
//
// Values as PowerShell hands them on, read the way its own steps read them:
// one can stand in a wrapper of PowerShell's own, and a field's value is a
// text or a list of texts.
namespace Noctuary.Helpers {
    using System;
    using System.Collections;
    using System.Collections.Generic;
    using System.Globalization;
    using System.Management.Automation;
    using System.Management.Automation.Internal;

    public static class PowerShellValue {
        public static object Unwrap(object value) {
            PSObject wrapped = value as PSObject;
            if (wrapped == null) { return value; }
            // What a function that returned nothing leaves in a variable is $null to PowerShell.
            return ReferenceEquals(wrapped, AutomationNull.Value) ? null : wrapped.BaseObject;
        }

        // [string]$value: '' of $null, a list's texts with a space between them.
        public static string ReadText(object value) {
            value = Unwrap(value);
            if (value == null) { return ""; }
            return value as string ?? (string)LanguagePrimitives.ConvertTo(value, typeof(string), CultureInfo.InvariantCulture);
        }

        // The texts foreach ($text in $value) goes over: none of $null.
        public static string[] ReadTexts(object value) {
            value = Unwrap(value);
            if (value == null) { return Empty.Texts; }
            string text = value as string;
            if (text != null) { return new string[] { text }; }
            string[] texts = value as string[];
            if (texts != null && Array.IndexOf(texts, null) < 0) { return texts; }
            object[] items = ReadList(value);
            texts = new string[items.Length];
            for (int i = 0; i < items.Length; i++) { texts[i] = ReadText(items[i]); }
            return texts;
        }

        // What foreach ($item in $value) goes over, each without its wrapper.
        public static object[] ReadList(object value) {
            value = Unwrap(value);
            if (value == null) { return Empty.Objects; }
            IList list = value as IList;
            if (list == null) { return new object[] { value }; }
            object[] items = new object[list.Count];
            for (int i = 0; i < items.Length; i++) { items[i] = Unwrap(list[i]); }
            return items;
        }

        public static IDictionary ReadTable(object value) { return (IDictionary)Unwrap(value); }

        public static long ReadNumber(object value) {
            return (long)LanguagePrimitives.ConvertTo(Unwrap(value), typeof(long), CultureInfo.InvariantCulture);
        }

        // A number with a fraction, 0.1 as just that.
        public static decimal ReadDecimal(object value) {
            return (decimal)LanguagePrimitives.ConvertTo(Unwrap(value), typeof(decimal), CultureInfo.InvariantCulture);
        }

        public static bool ReadFlag(object value) { return LanguagePrimitives.IsTrue(Unwrap(value)); }

        // -ceq of two texts. It passes over characters with no weight, a NUL and
        // a soft hyphen among them, so it is for a name that can be the
        // evidence's, and never for a value.
        public static bool IsSame(string one, string other) {
            return string.Compare(one, other, CultureInfo.InvariantCulture, CompareOptions.None) == 0;
        }

        // -ieq of two texts.
        public static bool IsSameInAnyCase(string one, string other) {
            return string.Compare(one, other, CultureInfo.InvariantCulture, CompareOptions.IgnoreCase) == 0;
        }
    }
}
