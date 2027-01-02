// SPDX-License-Identifier: 0BSD
// Copyright (C) 2026 by outis
//
// A noise rule's 'its usual run': the record shows the stop of a service that had
// run, in the same log and the same start of Windows, as long as $UsualServiceRuns
// says it runs before it ends by itself; the log has a later start of it; and the
// host's SYSTEM hive has it set to run the file Windows sets for it. Not met with no
// hive that tells, nor by a record of Windows.old, whose release is not read.
namespace Noctuary.Helpers {
    using System;
    using System.Collections;

    public sealed class UsualServiceRun : NoiseNeed {
        private readonly string[] asSet; // the services the hive has so
        private readonly object[] usualRuns;
        private readonly ServiceStates states;

        // usualRuns: $UsualServiceRuns. servicesAsSet: $Run.HostFacts'.
        internal UsualServiceRun(IDictionary row, IList usualRuns, object servicesAsSet, ServiceStates states) : base(row) {
            asSet = PowerShellValue.ReadTexts(servicesAsSet);
            this.usualRuns = PowerShellValue.ReadList(usualRuns);
            this.states = states;
        }

        protected override bool IsMet(KeptRecord record, string value, Row row) {
            string service = ServiceFile.NameIn(value);
            if (record.Installation != "current" || !ServiceFile.IsAmong(asSet, service)) { return false; }
            KeptRecord start = states.StartOf(record);
            if (start == null || start.OrderTicks < 0 || record.OrderTicks < 0 || !states.IsStartedLater(record)) { return false; }
            long ran = record.OrderTicks - start.OrderTicks;
            return Array.Exists(usualRuns, delegate(object item) {
                IDictionary usual = (IDictionary)PowerShellValue.Unwrap(item);
                return PowerShellValue.IsSame(PowerShellValue.ReadText(usual["Service"]), service) &&
                    ran >= PowerShellValue.ReadNumber(usual["ShortestSeconds"]) * TimeSpan.TicksPerSecond &&
                    ran <= PowerShellValue.ReadNumber(usual["LongestSeconds"]) * TimeSpan.TicksPerSecond;
            });
        }
    }
}
