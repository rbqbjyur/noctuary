// SPDX-License-Identifier: 0BSD
// Copyright (C) 2026 by outis
//
// Writes Timeline Explorer's default layouts for noctuary's timeline and its
// noise file: a width for every column, none hidden, and the colours of the
// Tactics and Criticality cells (docs/adr/0011, "Colour"). The two accounts
// outputs have no layout: Timeline Explorer fits their columns itself.
//
//   Layouts <folder>
//
// Writes <namespace>.<class>.layout for each, the name Timeline Explorer looks
// for in its Layouts\Default. A layout holds only what it sets: the options
// it leaves out stay as Timeline Explorer has them.
// Exit status: 0 written; 2 usage.

using System.Xml.Linq;

// ---- what the layouts set ---------------------------------------------------

// The grid's columns by the plugin's property names, in the file's order. The widths are for the grid's font, Consolas 12
// unless the analyst chose another: 9 pixels a character and 10 beside them. Time (UTC) has room for its full form, 29
// characters, Descriptor and Details the most; a limit on Details keeps the columns after it within reach.
Column[] timelineColumns =
[
    new("TimeUtc", 280), new("TimeHostLocal", 310), new("Criticality", 150), new("Host", 200), new("Account", 200),
    new("Attribution", 220), new("Tactics", 260), new("Descriptor", 520), new("Details", 700), new("Techniques", 300),
    new("IndicatorMatch", 240), new("Caveats", 300), new("TimeLabel", 160), new("Source", 240), new("Line", 64),
    new("Tag", 55),
];
var beforeSource = Array.FindIndex(timelineColumns, column => column.Property == "Source");
Column[] noiseColumns = [.. timelineColumns[..beforeSource], new("NoiseRule", 240), .. timelineColumns[beforeSource..]];

// A cell's colour is chosen by how its text starts: Tactics gives first the tactic that colours it, by its ID, or says
// that it is not stated or not told; Criticality its order digit.
CellRule[] rules =
[
    // getting in
    new("reconnaissance", "Tactics", "TA0043", "119, 170, 221"),
    new("resource-development", "Tactics", "TA0042", "163, 197, 232"),
    new("initial-access", "Tactics", "TA0001", "198, 219, 241"),
    // the foothold
    new("execution", "Tactics", "TA0002", "238, 136, 102"),
    new("persistence", "Tactics", "TA0003", "242, 162, 136"),
    new("privilege-escalation", "Tactics", "TA0004", "245, 186, 166"),
    new("stealth", "Tactics", "TA0005", "248, 207, 194"),
    new("defense-impairment", "Tactics", "TA0112", "251, 226, 218"),
    // credentials
    new("credential-access", "Tactics", "TA0006", "238, 221, 136"),
    // discovery and collection
    new("discovery", "Tactics", "TA0007", "68, 187, 153"),
    new("collection", "Tactics", "TA0009", "147, 216, 196"),
    // movement and control
    new("lateral-movement", "Tactics", "TA0008", "190, 186, 218"),
    new("command-and-control", "Tactics", "TA0011", "222, 220, 236"),
    // the end goal
    new("exfiltration", "Tactics", "TA0010", "255, 170, 187"),
    new("impact", "Tactics", "TA0040", "255, 208, 218"),
    new("tactic-not-stated", "Tactics", "not stated", "221, 221, 221"),
    new("tactic-not-told", "Tactics", "not told", "221, 221, 221"),

    new("critical", "Criticality", "1 ", "255, 102, 102"),
    new("high", "Criticality", "2 ", "255, 140, 140"),
    new("medium", "Criticality", "3 ", "255, 178, 178"),
    new("low", "Criticality", "4 ", "255, 217, 217"),
    new("informational", "Criticality", "5 ", "255, 255, 255"),
    new("criticality-not-stated", "Criticality", "6 ", "196, 196, 196"),
];

// ---- the run ----------------------------------------------------------------

if (args.Length != 1 || !Directory.Exists(args[0]))
{
    Console.Error.WriteLine("usage: Layouts <folder>");
    return 2;
}

Layout(timelineColumns).Save(Path.Combine(args[0], "TLEFileNoctuary.NoctuaryTimeline.layout"));
Layout(noiseColumns).Save(Path.Combine(args[0], "TLEFileNoctuary.NoctuaryNoise.layout"));
return 0;

// ---- the form Timeline Explorer reads ---------------------------------------

XDocument Layout(Column[] columns) => new(new XElement("XtraSerializer",
    new XAttribute("version", "1.0"), new XAttribute("application", "View"),
    Property("#LayoutVersion"),
    // the widths below are at 100 % scaling
    Property("#LayoutScaleFactor", "@1,Width=1@1,Height=1"),
    List("Columns", columns.Select((column, place) => new[]
    {
        Property("Name", $"col{column.Property}"),
        Property("VisibleIndex", place),
        Property("Visible", "true"),
        Property("Width", column.Width),
    })),
    List("FormatRules", rules.Select(FormatRule))));

// noctuary-<name>, never Format<n>: a file does not load where a rule of the analyst's own has the same name
XElement[] FormatRule(CellRule rule) =>
[
    Property("ColumnName", $"col{rule.Property}"),
    Property("Name", $"noctuary-{rule.Name}"),
    Property("Enabled", "true"),
    Property("RuleType", "#FormatConditionRuleExpression"),
    Group("Rule",
        Property("Expression", $"StartsWith([{rule.Property}], '{rule.Start}')"),
        Group("Appearance",
            Group("Options", Property("UseForeColor", "true"), Property("UseBackColor", "true")),
            Property("ForeColor", "Black"),
            Property("BackColor", rule.BackColour))),
];

XElement Property(string name, params object[] content) =>
    new("property", new XAttribute("name", name), content);

XElement Group(string name, params XElement[] properties) => new("property", new XAttribute("name", name),
    new XAttribute("isnull", "true"), new XAttribute("iskey", "true"), properties);

XElement List(string name, IEnumerable<XElement[]> items)
{
    var groups = items.Select((properties, place) => Group($"Item{place + 1}", properties)).ToArray();
    return new XElement("property", new XAttribute("name", name), new XAttribute("iskey", "true"),
        new XAttribute("value", groups.Length), groups);
}

/// <summary>A column of the grid, by the property of the plugin's row class, and its width in pixels</summary>
internal sealed record Column(string Property, int Width);

/// <summary>The fill of a cell of one column whose text starts so, black text on it</summary>
internal sealed record CellRule(string Name, string Property, string Start, string BackColour);
