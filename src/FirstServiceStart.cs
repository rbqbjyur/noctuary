// SPDX-License-Identifier: 0BSD
// Copyright (C) 2026 by outis
//
// A noise rule's 'its first start after a start of Windows': the record shows the
// service's first start since Windows started, within the row's seconds, and the
// host's SYSTEM hive has the service as clean installs of the release start it. Not
// met with no hive that tells, nor by a record of Windows.old, whose release is not
// read.
namespace Noctuary.Helpers {
    using System;
    using System.Collections;

    public sealed class FirstServiceStart : NoiseNeed {
        private readonly string[] automatic; // the services the hive has so
        private readonly ServiceStates states;
        private readonly long ticksBefore;

        // automaticServicesAsSet: $Run.HostFacts'.
        internal FirstServiceStart(IDictionary row, object automaticServicesAsSet, ServiceStates states) : base(row) {
            automatic = PowerShellValue.ReadTexts(automaticServicesAsSet);
            this.states = states;
            ticksBefore = PowerShellValue.ReadNumber(row["SecondsBefore"]) * TimeSpan.TicksPerSecond;
        }

        protected override bool IsMet(KeptRecord record, string value, Row row) {
            // A key has one name in any letters, and the records of a host can write
            // it in other ones than clean installs do.
            string service = ServiceFile.NameIn(value);
            bool isAsSet = Array.Exists(automatic, delegate(string one) { return PowerShellValue.IsSameInAnyCase(one, service); });
            if (record.Installation != "current" || !isAsSet) { return false; }
            KeptRecord windowsStart = states.WindowsStartOfFirst(record);
            if (windowsStart == null || windowsStart.OrderTicks < 0 || record.OrderTicks < 0) { return false; }
            long after = record.OrderTicks - windowsStart.OrderTicks;
            return after >= 0 && after <= ticksBefore;
        }
    }
}
