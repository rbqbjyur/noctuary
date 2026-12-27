// SPDX-License-Identifier: 0BSD
// Copyright (C) 2026 by outis
//
// What a tool's record, a kept record, an occurrence, a row, a logon session and
// a match have in common: each is a class whose public fields hold its values,
// each of its own type, for the steps in C#; to a step in PowerShell it is the
// hashtable it was before: $row['Time'] reads the field Time and sets it, and a
// parameter that asks for a [hashtable] takes it. So one step moves to C# at a
// time, and the steps not moved stay as they are. Measured on Windows
// PowerShell 5.1 as well: docs/adr/0007.
namespace HELPER_NAMESPACE {
    using System;
    using System.Collections;
    using System.Collections.Generic;
    using System.Collections.Specialized;
    using System.Globalization;
    using System.Linq.Expressions;
    using System.Management.Automation;
    using System.Management.Automation.Internal;
    using System.Reflection;

    // T: the class itself, whose public fields are the names. Nothing is ever
    // put in the Hashtable it derives from: every way in and out is below.
    public abstract class FieldsByName<T> : Hashtable where T : FieldsByName<T> {
        private sealed class NamedField {
            public string Name;
            public Type ValueType;
            public bool TakesNull;
            public Func<T, object> Read;
            public Action<T, object> Write;
        }
        private static readonly NamedField[] fields = FindFields();
        private static readonly Dictionary<string, NamedField> fieldOf = IndexFields();

        private static NamedField[] FindFields() {
            List<NamedField> found = new List<NamedField>();
            foreach (FieldInfo field in typeof(T).GetFields(BindingFlags.Public | BindingFlags.Instance)) {
                ParameterExpression holder = Expression.Parameter(typeof(T), "holder");
                ParameterExpression value = Expression.Parameter(typeof(object), "value");
                MemberExpression held = Expression.Field(holder, field);
                Type inNullable = Nullable.GetUnderlyingType(field.FieldType);
                found.Add(new NamedField {
                    Name = field.Name,
                    ValueType = inNullable ?? field.FieldType,
                    TakesNull = inNullable != null || !field.FieldType.IsValueType,
                    Read = Expression.Lambda<Func<T, object>>(Expression.Convert(held, typeof(object)), holder).Compile(),
                    Write = Expression.Lambda<Action<T, object>>(Expression.Assign(held, Expression.Convert(value, field.FieldType)), holder, value).Compile()
                });
            }
            return found.ToArray();
        }

        private static Dictionary<string, NamedField> IndexFields() {
            Dictionary<string, NamedField> index = new Dictionary<string, NamedField>(StringComparer.Ordinal);
            foreach (NamedField field in fields) { index.Add(field.Name, field); }
            return index;
        }

        private static NamedField Find(object name) {
            NamedField field;
            string text = name as string;
            return text != null && fieldOf.TryGetValue(text, out field) ? field : null;
        }

        // A value as PowerShell gives it, as the field's type: what is of that
        // type already as it is, anything else as PowerShell's own cast makes it.
        private static object ConvertValue(NamedField field, object value) {
            PSObject wrapped = value as PSObject;
            if (wrapped != null) { value = ReferenceEquals(wrapped, AutomationNull.Value) ? null : wrapped.BaseObject; }
            if (value == null) {
                if (!field.TakesNull) { throw new ArgumentNullException(field.Name); }
                return null;
            }
            if (field.ValueType.IsInstanceOfType(value)) { return value; }
            return LanguagePrimitives.ConvertTo(value, field.ValueType, CultureInfo.InvariantCulture);
        }

        // As a hashtable, a name it does not have reads as null. Setting one
        // throws: no step may add to a form without its class saying so.
        public override object this[object name] {
            get {
                NamedField field = Find(name);
                return field == null ? null : field.Read((T)this);
            }
            set {
                NamedField field = Find(name);
                if (field == null) { throw new ArgumentException(string.Format("{0} has no field '{1}'", typeof(T).Name, name)); }
                field.Write((T)this, ConvertValue(field, value));
            }
        }
        public override bool Contains(object name) { return Find(name) != null; }
        public override bool ContainsKey(object name) { return Find(name) != null; }

        // A copy with the same values: a list in it is the same list.
        public override object Clone() { return MemberwiseClone(); }

        // Every field and its value, in the order the class gives them.
        private OrderedDictionary ReadAll() {
            OrderedDictionary values = new OrderedDictionary(fields.Length);
            foreach (NamedField field in fields) { values.Add(field.Name, field.Read((T)this)); }
            return values;
        }
        public override int Count { get { return fields.Length; } }
        public override ICollection Keys { get { return ReadAll().Keys; } }
        public override ICollection Values { get { return ReadAll().Values; } }
        public override IDictionaryEnumerator GetEnumerator() { return ReadAll().GetEnumerator(); }
        public override void CopyTo(Array array, int index) { ReadAll().CopyTo(array, index); }

        public override bool IsFixedSize { get { return true; } }
        public override void Add(object name, object value) { throw new NotSupportedException(); }
        public override void Remove(object name) { throw new NotSupportedException(); }
        public override void Clear() { throw new NotSupportedException(); }
    }

    // The empty lists an occurrence and a row start with. A step replaces a list,
    // never changes one in place. A list of anything but texts is an object[],
    // as the steps in PowerShell make them: rows of equal values share one, and
    // a field of another array type would be given a copy a row.
    public static class Empty {
        public static readonly string[] Texts = new string[0];
        public static readonly object[] Objects = new object[0];
    }
}
