// SPDX-License-Identifier: 0BSD
// Copyright (C) 2026 by outis
//
// Looks at the run's stop while a list is gone through, so that a long pass
// ends soon after a Ctrl+C.
namespace HELPER_NAMESPACE {
    using System.Collections.Generic;
    using System.Threading;

    internal static class StopChecks {
        private const int ItemsBetweenChecks = 1000;

        // The items as they are; throws where the run is to stop, looking before
        // the first and each 1,000 after it.
        internal static IEnumerable<T> Each<T>(IEnumerable<T> items, CancellationToken stop) {
            int done = 0;
            foreach (T item in items) {
                if (done % ItemsBetweenChecks == 0) { stop.ThrowIfCancellationRequested(); }
                yield return item;
                done++;
            }
        }
    }
}
