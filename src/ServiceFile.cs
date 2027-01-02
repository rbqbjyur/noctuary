// SPDX-License-Identifier: 0BSD
// Copyright (C) 2026 by outis
//
// A noise rule's 'the service's own file': the service that the bytes of a System
// 7036 name is set, in the SYSTEM hive, to run the file Windows sets for it.
namespace Noctuary.Helpers {
    using System;
    using System.Collections;
    using System.Collections.Generic;
    using System.Text;

    public sealed class ServiceFile : NoiseNeed {
        private readonly string[] asSet; // null where the hive does not tell: the rule's own list then decides alone
        private readonly Dictionary<string, string> serviceOf = new Dictionary<string, string>(); // by a record's bytes, as they are met

        // servicesAsSet: $Run.HostFacts'.
        internal ServiceFile(IDictionary row, object servicesAsSet) : base(row) {
            asSet = PowerShellValue.Unwrap(servicesAsSet) == null ? null : PowerShellValue.ReadTexts(servicesAsSet);
        }

        // The services asked for that are not set so.
        public string[] NotAsSet {
            get { return new List<string>(serviceOf.Values).FindAll(delegate(string service) { return !IsAsSet(service); }).ToArray(); }
        }

        private bool IsAsSet(string service) { return IsAmong(asSet, service); }

        internal static bool IsAmong(string[] services, string service) { return Array.Exists(services, delegate(string one) { return PowerShellValue.IsSame(one, service); }); }

        protected override bool IsMet(KeptRecord record, string value, Row row) {
            if (asSet == null) { return true; }
            string service;
            if (!serviceOf.TryGetValue(value, out service)) { serviceOf.Add(value, service = NameIn(value)); }
            return IsAsSet(service);
        }

        // The key name of the service in those bytes, as EvtxECmd writes them:
        // '<key name>/<state>' in UTF-16; "" where they hold no such text.
        public static string NameIn(string bytesText) {
            string said = TextIn(bytesText);
            return said.Substring(0, Math.Max(0, said.LastIndexOf('/')));
        }

        // The state there, by its number: 1 stopped, 4 running; "" as above.
        internal static string StateIn(string bytesText) {
            string said = TextIn(bytesText);
            int slash = said.LastIndexOf('/');
            return slash < 0 ? "" : said.Substring(slash + 1).TrimEnd('\0');
        }

        private static string TextIn(string bytesText) {
            byte[] bytes = ComparedValue.ReadHexBytes(bytesText);
            return bytes == null ? "" : Encoding.Unicode.GetString(bytes);
        }
    }
}
