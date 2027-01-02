// SPDX-License-Identifier: 0BSD
// Copyright (C) 2026 by outis
//
// What the noise rules ask beyond a record's own values, by the rule's name, made
// of the rows of $NoiseContext: a new word of Needs is a class of its own and a
// line here. Any of the rows of one rule is enough.
namespace Noctuary.Helpers {
    using System;
    using System.Collections;
    using System.Collections.Generic;
    using System.Threading;

    public static class NoiseNeeds {
        // context: $NoiseContext. rules, previousRules: Get-HostNoiseRule's for the
        // host's Windows folder and for that of Windows.old, null with no file of
        // one. recordsByKind: $Run's. servicesAsSet, automaticServicesAsSet:
        // $Run.HostFacts'. usualRuns: $UsualServiceRuns. windowsPlaces,
        // driveCaveats: WindowsFolderPlace's. cleanInstallTasks, taskChangeVia:
        // CleanInstallTask's.
        public static Dictionary<string, List<NoiseNeed>> Read(IList context, IList rules, IList previousRules, IDictionary recordsByKind, ClauseEvaluator evaluator,
                object servicesAsSet, object automaticServicesAsSet, IList usualRuns, IDictionary windowsPlaces, IDictionary driveCaveats,
                IDictionary cleanInstallTasks, string taskChangeVia, CancellationToken stop) {
            Dictionary<string, IDictionary> ruleOf = ByName(rules);
            Dictionary<string, IDictionary> previousRuleOf = previousRules == null ? ruleOf : ByName(previousRules);
            RecordsOfKinds records = new RecordsOfKinds(recordsByKind, evaluator, stop);
            ServiceStates states = new ServiceStates(recordsByKind, stop);
            Dictionary<string, List<NoiseNeed>> needs = new Dictionary<string, List<NoiseNeed>>();
            foreach (object item in PowerShellValue.ReadList(context)) {
                IDictionary row = (IDictionary)item;
                string name = PowerShellValue.ReadText(row["Rule"]);
                NoiseNeed need;
                switch (PowerShellValue.ReadText(row["Needs"])) {
                    case "a record beside": need = new RecordBeside(row, ruleOf[name], records); break;
                    case "the usual value": need = new UsualValue(row, ruleOf[name], previousRuleOf[name], records); break;
                    case "a dropped logon": need = new DroppedLogon(row); break;
                    case "a dropped start of its engine": need = new DroppedEngineStart(row, records); break;
                    case "the service's own file": need = new ServiceFile(row, servicesAsSet); break;
                    case "its first start after a start of Windows": need = new FirstServiceStart(row, automaticServicesAsSet, states); break;
                    case "its usual run": need = new UsualServiceRun(row, usualRuns, servicesAsSet, states); break;
                    case "its place in the Windows folder": need = new WindowsFolderPlace(row, ruleOf[name], windowsPlaces, driveCaveats); break;
                    case "a task of a clean install": need = new CleanInstallTask(row, cleanInstallTasks, taskChangeVia, evaluator); break;
                    default: throw new ArgumentException("a noise rule cannot ask for '" + PowerShellValue.ReadText(row["Needs"]) + "'");
                }
                if (!needs.ContainsKey(name)) { needs.Add(name, new List<NoiseNeed>()); }
                needs[name].Add(need);
                if (needs[name][0].Needs != need.Needs) { throw new ArgumentException("the noise rule '" + name + "' asks for different things"); }
            }
            return needs;
        }

        private static Dictionary<string, IDictionary> ByName(IList rules) {
            Dictionary<string, IDictionary> byName = new Dictionary<string, IDictionary>();
            foreach (object item in PowerShellValue.ReadList(rules)) {
                IDictionary rule = (IDictionary)item;
                byName.Add(PowerShellValue.ReadText(rule["Name"]), rule);
            }
            return byName;
        }
    }
}
