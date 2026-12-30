// SPDX-License-Identifier: 0BSD
// Copyright (C) 2026 by outis
//
// One attempt that succeeded, and the refused ones before it.
namespace Noctuary.Helpers {
    using System.Collections.Generic;

    // How many refused attempts, the first and the last on the host's clock.
    public sealed class RefusedSpan {
        public int Count; // 0: no First and no Last
        public RefusedAttempt First;
        public RefusedAttempt Last;

        // Of two at one place on the clock the one added first is the later one.
        public void Add(RefusedAttempt attempt) {
            Count++;
            if (First == null || attempt.OrderTicks <= First.OrderTicks) { First = attempt; }
            if (Last == null || attempt.OrderTicks > Last.OrderTicks) { Last = attempt; }
        }
    }

    // The attempts refused from the places of a success since the last success of
    // its account from there and the last start or stop of the host.
    public sealed class RefusedBefore {
        public readonly RefusedSpan Own = new RefusedSpan();    // for the account that succeeded
        public readonly RefusedSpan Others = new RefusedSpan(); // for any other
        public readonly HashSet<string> OtherAccounts = new HashSet<string>(); // the names of those others, in capitals
        public bool HasUnnamed; // the record of one names no account: it is in neither
        public bool HasOutside; // one in them is outside the date window
        public bool ByName;     // the success gives an address, and one in them the client's name alone

        // attempt: one refused, for the account of that name (null for none named);
        // own: the account that succeeded. byName: only its client's name ties it.
        public void Add(RefusedAttempt attempt, string account, string own, bool byName) {
            if (account == null) { HasUnnamed = true; return; }
            HasOutside |= attempt.Record.Placement == "Outside";
            ByName |= byName;
            if (account == own) { Own.Add(attempt); return; }
            Others.Add(attempt);
            OtherAccounts.Add(account);
        }
    }

    public sealed class AcceptedAttempt {
        public KeptRecord Record;
        public readonly List<string> Places = new List<string>(); // each place it names (AttemptPlaces.Of), its address and its client's name apart
        public bool OnHost;       // it came from the examined host itself, so that it ends the runs of its account that give no place
        public string Account;
        public bool IsAnonymous;  // it accepted no account, and is no logon that got in
        public RefusedBefore RefusedBefore; // null for none, and where IsAnonymous
    }
}
