// SPDX-License-Identifier: 0BSD
// Copyright (C) 2026 by outis
//
// Where the lines of another host stand, from the Host cell's text of it,
// "KALI (203.0.113.50)". Not public here: RFC 1918, RFC 4193, link-local,
// multicast and the unspecified address.
namespace Noctuary.Helpers {
    using System;
    using System.Collections.Generic;
    using System.Net;
    using System.Text.RegularExpressions;

    public sealed class OtherSidePlace {
        private static readonly Regex addressList = new Regex(@"\(([^()]*)\)\z");

        public readonly List<string> Keys; // its addresses, whatever name is before them, a loopback one and a held one only
                                           // where it has no other; without an address its text, without case
        public readonly int Place = 1;     // 0 with a public address, 2 with none but loopback and held ones, else 1
        public readonly bool IsLocal;      // it has an address and none is public
        public readonly bool IsHeld;       // one is the examined host's

        // held: the examined host's addresses, as FieldTest.ReadAddress gives them.
        public OtherSidePlace(string otherSide, string[] held) {
            Match list = addressList.Match(otherSide);
            string[] texts = list.Success ? list.Groups[1].Value.Split(new string[] { ", " }, StringSplitOptions.None) : new string[] { otherSide };
            List<string> keys = new List<string>();
            List<string> ownKeys = new List<string>(); // loopback and held
            bool hasPublic = false;
            foreach (string text in texts) {
                IPAddress address = FieldTest.ReadAddress(text);
                if (address == null) { continue; }
                string key = address.ToString();
                if (IPAddress.IsLoopback(address)) { ownKeys.Add(key); continue; }
                if (Array.IndexOf(held, key) >= 0) { IsHeld = true; ownKeys.Add(key); continue; }
                keys.Add(key);
                if (!IsPrivate(address)) { hasPublic = true; }
            }
            if (hasPublic) { Place = 0; } else if (keys.Count == 0 && ownKeys.Count > 0) { Place = 2; }
            IsLocal = keys.Count + ownKeys.Count > 0 && !hasPublic;
            Keys = keys.Count > 0 ? keys : ownKeys;
            if (Keys.Count == 0) { Keys.Add(otherSide.ToUpperInvariant()); }
        }

        private static bool IsPrivate(IPAddress address) {
            byte[] bytes = address.GetAddressBytes();
            if (bytes.Length == 4) {
                return bytes[0] == 10 || (bytes[0] == 172 && (bytes[1] & 0xF0) == 16) || (bytes[0] == 192 && bytes[1] == 168) ||
                    (bytes[0] == 169 && bytes[1] == 254) || bytes[0] >= 224 || address.Equals(IPAddress.Any);
            }
            return (bytes[0] & 0xFE) == 0xFC || address.IsIPv6LinkLocal || address.IsIPv6Multicast || address.Equals(IPAddress.IPv6Any);
        }
    }
}
