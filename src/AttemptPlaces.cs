// SPDX-License-Identifier: 0BSD
// Copyright (C) 2026 by outis
//
// Where an attempt came from, as text to compare one attempt's with another's.
namespace HELPER_NAMESPACE {
    using System.Collections.Generic;
    using System.Text.RegularExpressions;

    public sealed class AttemptPlaces {
        // Another host that no record names.
        public const string NotNamed = "?";
        private static readonly Regex nameBeforeAddresses = new Regex(@"^(.+) \([^()]*\)\z");

        private readonly Dictionary<string, List<DetailTables.FieldRole>> fieldRoles;
        private readonly HostNaming hostNaming;
        private readonly HostValues hostValues;
        private readonly Dictionary<string, string> placeOfSide = new Dictionary<string, string>(); // of the sides asked for

        internal AttemptPlaces(Dictionary<string, List<DetailTables.FieldRole>> fieldRoles, HostNaming hostNaming, HostValues hostValues) {
            this.fieldRoles = fieldRoles;
            this.hostNaming = hostNaming;
            this.hostValues = hostValues;
        }

        // The addresses in the Host cell's text of the other side, else its
        // client's name without case; on the examined host itself the address the
        // record gives for it (loopback), "" for none; NotNamed from a host the
        // record does not name.
        public string Of(KeptRecord record, string otherSide) {
            if (otherSide.Length == 0) { return OwnAddress(record); }
            string place;
            if (!placeOfSide.TryGetValue(otherSide, out place)) {
                place = string.Join(" ", new OtherSidePlace(otherSide, Empty.Texts).Keys);
                placeOfSide.Add(otherSide, place);
            }
            return place;
        }

        private string OwnAddress(KeptRecord record) {
            foreach (string kind in record.Kinds) {
                List<DetailTables.FieldRole> roles;
                if (!fieldRoles.TryGetValue(kind, out roles)) { continue; }
                foreach (DetailTables.FieldRole role in roles) {
                    object held;
                    if (role.Form != "address" || role.Side != "source" || !record.Fields.TryGetValue(role.Field, out held)) { continue; }
                    string value = PowerShellValue.ReadText(held);
                    if (hostValues.MeaningOf(record.Kinds, role.Field, value) == HostValues.MeansExaminedHost) { return value; }
                }
            }
            return "";
        }

        // The other side of the record of an attempt alone, as the Host cell gives
        // it: "" for one made on the examined host itself.
        private string OtherSideOf(KeptRecord record) {
            NamedHosts named = hostNaming.OfRecord(record);
            return named.ExaminedSide == "destination" ? named.OtherSide : "";
        }

        // An attempt that succeeded, with the places it names. account, isAnonymous:
        // AcceptedAttempt's.
        public AcceptedAttempt Accept(KeptRecord record, string account, bool isAnonymous) {
            string otherSide = OtherSideOf(record);
            AcceptedAttempt accepted = new AcceptedAttempt { Record = record, OnHost = otherSide.Length == 0, Account = account, IsAnonymous = isAnonymous };
            string place = Of(record, otherSide);
            if (place.Length > 0) { accepted.Places.Add(place); }
            Match name = nameBeforeAddresses.Match(otherSide);
            if (name.Success) { accepted.Places.Add(name.Groups[1].Value.ToUpperInvariant()); }
            return accepted;
        }
    }
}
