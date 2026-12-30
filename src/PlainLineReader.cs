// SPDX-License-Identifier: 0BSD
// Copyright (C) 2026 by outis
//
// One line of a tool's JSON, read where it is in the plain form the tools
// write: one object, nothing before, between or after its parts; each key one
// of those tested, once, none of those always there missing; each value a text,
// a whole number, true or false, as its key has it; in a text no escape but
// \" \\ \b \f \n \r \t and \uXXXX, that none of half a surrogate pair. Any
// other line is left to PowerShell's reader (ConvertFrom-ToolOutputLine), which
// alone says what is wrong with a line. So no line is read otherwise than by
// that reader, only sooner: it takes most of its time in .NET's own parser.
namespace Noctuary.Helpers {
    using System;
    using System.Collections;
    using System.Collections.Generic;

    public sealed class PlainLineReader {
        private sealed class Key {
            public string Name;
            public string Type;       // as $ToolOutputKeys names it
            public bool AlwaysThere;
            public long LastLine;     // the number of the line it was last met in
            public Key Next;          // the key that came after it the last time
            // Its value the last time it had another than the time before: where
            // it is written, quotes included, and what it was read as. Most
            // values are the line before's (the computer, the channel, the
            // file): they are read once and shared, not made again a line.
            public string WrittenIn = "";
            public int Start;
            public int Length = -1;
            public object Value;
        }

        private readonly Key[] keys;
        private readonly Key beforeFirst = new Key(); // stands before a line's first key
        private readonly int alwaysThereCount;
        private char[] unescaped = new char[0];
        private readonly Key[] met;   // the keys of the line in hand, in its order
        private readonly object[] metValues;
        private long lineNumber;
        private int at;               // the place in the line in hand

        // typeByKey, alwaysThere: New-ToolLineReader's.
        public PlainLineReader(Dictionary<string, string> typeByKey, List<string> alwaysThere) {
            List<Key> found = new List<Key>();
            foreach (KeyValuePair<string, string> key in typeByKey) {
                found.Add(new Key { Name = key.Key, Type = key.Value, AlwaysThere = alwaysThere.Contains(key.Key) });
            }
            keys = found.ToArray();
            alwaysThereCount = alwaysThere.Count;
            met = new Key[keys.Length];
            metValues = new object[keys.Length];
        }

        // The line's keys to their values, by exact name, or null where the line
        // is not in the plain form.
        public Hashtable Read(string line) {
            lineNumber++;
            int last = line.Length - 1; // the place of the object's end
            if (last < 1 || line[0] != '{' || line[last] != '}') { return null; }
            int count = 0;
            int alwaysThereMet = 0;
            at = 1;
            Key key = beforeFirst;
            while (true) {
                key = ReadKey(key, line, last);
                if (key == null || key.LastLine == lineNumber) { return null; }
                key.LastLine = lineNumber;
                if (key.AlwaysThere) { alwaysThereMet++; }
                if (!ReadValue(key, line, last)) { return null; }
                met[count] = key;
                metValues[count] = key.Value;
                count++;
                if (at == last) { break; }
                at++; // the comma: ReadValue ends before one, or at the end
            }
            if (alwaysThereMet != alwaysThereCount) { return null; }
            Hashtable values = new Hashtable(count, StringComparer.Ordinal);
            for (int i = 0; i < count; i++) { values.Add(met[i].Name, metValues[i]); }
            return values;
        }

        // The key written at this place, "name":, the place then after it; null
        // where none of those tested is. The one that came after -before- the
        // last time is tried first: a tool writes its keys in one order.
        private Key ReadKey(Key before, string line, int last) {
            if (line[at] != '"') { return null; }
            if (before.Next != null && IsKeyHere(before.Next, line, last)) { return before.Next; }
            foreach (Key key in keys) {
                if (!IsKeyHere(key, line, last)) { continue; }
                before.Next = key;
                return key;
            }
            return null;
        }

        private bool IsKeyHere(Key key, string line, int last) {
            int end = at + 1 + key.Name.Length;
            if (end + 1 >= last || line[end] != '"' || line[end + 1] != ':') { return false; }
            if (string.CompareOrdinal(line, at + 1, key.Name, 0, key.Name.Length) != 0) { return false; }
            at = end + 2;
            return true;
        }

        // The value written at this place into the key, the place then after it,
        // at a comma or the object's end; false where it is not in the plain form.
        private bool ReadValue(Key key, string line, int last) {
            if (key.Length > 0 && IsValueEnd(line, at + key.Length, last)
                && string.CompareOrdinal(line, at, key.WrittenIn, key.Start, key.Length) == 0) {
                at += key.Length;
                return true;
            }
            int start = at;
            object value = null;
            if (key.Type == "text") { value = ReadText(line, last); }
            else if (key.Type == "number") { value = ReadNumber(line, last); }
            else if (key.Type == "true-or-false") { value = ReadTrueOrFalse(line); }
            if (value == null || !IsValueEnd(line, at, last)) { return false; }
            key.WrittenIn = line;
            key.Start = start;
            key.Length = at - start;
            key.Value = value;
            return true;
        }

        private static bool IsValueEnd(string line, int place, int last) {
            return place == last || (place < last && line[place] == ',');
        }

        private string ReadText(string line, int last) {
            if (line[at] != '"') { return null; }
            int start = at + 1;
            int end = start;
            while (end < last && line[end] != '"' && line[end] != '\\') {
                if (line[end] < ' ') { return null; }
                end++;
            }
            if (line[end] == '\\') { return ReadEscapedText(line, start, end, last); }
            if (end == last) { return null; }
            at = end + 1;
            return line.Substring(start, end - start);
        }

        // The same of a text with an escape in it, the first at that place.
        private string ReadEscapedText(string line, int start, int firstEscape, int last) {
            if (unescaped.Length < line.Length) { unescaped = new char[line.Length]; } // a text is never longer than its line
            int length = firstEscape - start;
            line.CopyTo(start, unescaped, 0, length);
            for (int i = firstEscape; i < last; i++) {
                char one = line[i];
                if (one == '"') {
                    at = i + 1;
                    return new string(unescaped, 0, length);
                }
                if (one < ' ') { return null; }
                if (one == '\\') {
                    i++;
                    switch (line[i]) {
                        case '"': case '\\': one = line[i]; break;
                        case 'b': one = '\b'; break;
                        case 'f': one = '\f'; break;
                        case 'n': one = '\n'; break;
                        case 'r': one = '\r'; break;
                        case 't': one = '\t'; break;
                        case 'u':
                            int code = ReadFourHexDigits(line, i + 1, last);
                            if (code < 0 || char.IsSurrogate((char)code)) { return null; }
                            one = (char)code;
                            i += 4;
                            break;
                        default: return null;
                    }
                }
                unescaped[length] = one;
                length++;
            }
            return null;
        }

        // -1 where they are not there.
        private static int ReadFourHexDigits(string line, int start, int end) {
            if (start + 4 > end) { return -1; }
            int code = 0;
            for (int i = start; i < start + 4; i++) {
                char one = line[i];
                int digit = one >= '0' && one <= '9' ? one - '0' : one >= 'a' && one <= 'f' ? one - 'a' + 10 : one >= 'A' && one <= 'F' ? one - 'A' + 10 : -1;
                if (digit < 0) { return -1; }
                code = code * 16 + digit;
            }
            return code;
        }

        // A whole number of up to 18 digits, as an int where it is one, else a
        // long, which is what .NET's parser gives.
        private object ReadNumber(string line, int last) {
            bool negative = line[at] == '-';
            int start = negative ? at + 1 : at;
            int end = start;
            long number = 0;
            for (; end < last && line[end] >= '0' && line[end] <= '9' && end - start < 19; end++) { number = number * 10 + (line[end] - '0'); }
            int digits = end - start;
            if (digits == 0 || digits > 18 || (line[start] == '0' && (digits > 1 || negative))) { return null; }
            at = end;
            if (negative) { number = -number; }
            if (number >= int.MinValue && number <= int.MaxValue) { return (int)number; }
            return number;
        }

        private object ReadTrueOrFalse(string line) {
            foreach (string word in new string[] { "false", "true" }) {
                if (string.CompareOrdinal(line, at, word, 0, word.Length) != 0) { continue; }
                at += word.Length;
                return word == "true";
            }
            return null;
        }
    }
}
