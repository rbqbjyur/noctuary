// SPDX-License-Identifier: 0BSD
// Copyright (C) 2026 by outis
//
// One attempt that succeeded, and the refused ones directly before it.
namespace HELPER_NAMESPACE {
    using System.Collections.Generic;

    // The attempts refused from one place since the last success from there and
    // the last start or stop of the host, whoever they were for.
    public sealed class RefusedBefore {
        public int Count;
        public RefusedAttempt First;
        public RefusedAttempt Last;
        public bool HasOutside; // one is outside the date window
        public bool ByName;     // the success gives an address, and one of them the client's name alone
    }

    public sealed class AcceptedAttempt {
        public KeptRecord Record;
        public readonly List<string> Places = new List<string>(); // each place it names (AttemptPlaces.Of), its address and its client's name apart
        public bool OnHost;       // it came from the examined host itself, so that it ends the runs of its account that give no place
        public string Account;
        public bool IsAnonymous;  // it accepted no account, and is no logon that got in after refused ones
        public RefusedBefore RefusedBefore; // null for none, and where IsAnonymous
    }
}
