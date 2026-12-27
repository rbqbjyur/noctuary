// SPDX-License-Identifier: 0BSD
// Copyright (C) 2026 by outis
//
// Loads a built TLEFileNoctuary.dll by its path, as Timeline Explorer does,
// and checks it: its classes and the header line each matches, its columns,
// rows read from CSVs written here in noctuary's form, the assemblies it
// references, and that its debug information names no folder of the machine
// that built it. Checks the default layouts written for it: their columns and
// the colour each cell gets. How Timeline Explorer shows the rows, or takes a
// layout, is not checked here.
//
//   SelfTest <TLEFileNoctuary.dll> <folder it was built in> <layouts folder> <empty folder>
//
// Prints one line per failed check and a closing line.
// Exit status: 0 every check passed; 1 a check failed; 2 usage.

using System.ComponentModel;
using System.Globalization;
using System.IO.Compression;
using System.Reflection;
using System.Reflection.Metadata;
using System.Reflection.PortableExecutable;
using System.Text;
using System.Xml.Linq;
using ITLEFileSpec;
using Serilog;
using Serilog.Core;
using Serilog.Events;

// ---- what the plugin must be ------------------------------------------------

// Written out from docs/adr/0011, not taken from the plugin's own table. "Noise rule" and its place are provisional.
var expectedFiles = new ExpectedFile[]
{
    new("NoctuaryTimeline",
        "Time (UTC)|Time (host local)|Criticality|Host|Account|Attribution|Tactics|Descriptor|Details|Techniques|" +
        "Indicator match|Caveats|Time label|Source"),
    new("NoctuaryNoise",
        "Time (UTC)|Time (host local)|Criticality|Host|Account|Attribution|Tactics|Descriptor|Details|Techniques|" +
        "Indicator match|Caveats|Time label|Noise rule|Source"),
    new("NoctuaryAccounts",
        "Window|Kind|Account|Logon session|Logon kind|Source host|Start|Start because|End|End because|Duration|" +
        "Caveats|Source"),
    new("NoctuaryAccountsNoise",
        "Window|Kind|Account|Logon session|Logon kind|Source host|Start|Start because|End|End because|Duration|" +
        "Caveats|Noise rule|Source"),
};
string[] timeColumns = ["Time (UTC)", "Start", "End"];
const string overviewHeader = "\"Section\",\"Item\",\"Value\",\"Count\",\"Rests on\"";

// A time cell, and the value and kind the plugin must give it. The last six are in no form noctuary writes.
var timeCells = new (string Cell, string? Value, DateTimeKind Kind)[]
{
    ("2026-01-15T10:20:30.1234567Z", "2026-01-15T10:20:30.1234567", DateTimeKind.Utc),
    ("2026-07-01T23:59:59.0000001", "2026-07-01T23:59:59.0000001", DateTimeKind.Unspecified),
    ("not determined (its zone was not read)", null, default),
    ("", null, default),
    ("2026-01-15T10:20:30.1234567+01:00", null, default),
    ("15/01/2026 10:20", null, default),
    ("not determined", null, default),
    ("not determined (its zone", null, default),
    ("not determined ()", null, default),
    ("not determined (its zone) 2026", null, default),
};
const int unreadTimeCells = 6;

// The other cells of each row: what noctuary may write in one. Only Details holds line breaks.
string[] textCells =
[
    "WKS01, wks01.corp.example (10.0.0.5) > DC01", "", "=1+1", "a \"quoted\" value, with a comma", "%TEMP% !x! ^&",
    "\u00dcbersicht \u65e5\u672c \u240d", " a space at each end ",
];
const string detailsCell = "Logon type: 10\r\nScript:\r\n\tif ($x) { \"y\" }\r\n\r\nlast line";

// What TLEFileTimelines.dll of Timeline Explorer 2026.11.0 references, SHA-256
// 5fb885c1db2fc2d4facf7c20bc7434a8e4a94a18538d587248c54d008bd6432e: Timeline Explorer is known to provide these.
string[] shippedReferences =
[
    "CsvHelper, Version=34.0.0.0, Culture=neutral, PublicKeyToken=8c4959082be5c823",
    "ITLEFileSpec, Version=1.0.0.0, Culture=neutral, PublicKeyToken=null",
    "Serilog, Version=4.4.0.0, Culture=neutral, PublicKeyToken=24c2f752a8e58a10",
    "System.Memory, Version=4.0.2.0, Culture=neutral, PublicKeyToken=cc7b13ffcd2ddd51",
    "netstandard, Version=2.0.0.0, Culture=neutral, PublicKeyToken=cc7b13ffcd2ddd51",
];

// The layouts' files, and the fill each cell must get, written out from docs/adr/0011 and the palette the README's legend
// gives, not taken from the program that writes them. null: no fill.
string[] filesWithLayout = ["NoctuaryTimeline", "NoctuaryNoise"];
var cellFills = new (string Property, string Cell, string? Fill)[]
{
    ("Tactics", "TA0043 Reconnaissance", "77AADD"), ("Tactics", "TA0042 Resource Development", "A3C5E8"),
    ("Tactics", "TA0001 Initial Access; TA0003 Persistence", "C6DBF1"), ("Tactics", "TA0002 Execution", "EE8866"),
    ("Tactics", "TA0003 Persistence; TA0001 Initial Access", "F2A288"),
    ("Tactics", "TA0004 Privilege Escalation", "F5BAA6"), ("Tactics", "TA0005 Stealth", "F8CFC2"),
    ("Tactics", "TA0112 Defense Impairment", "FBE2DA"), ("Tactics", "TA0006 Credential Access", "EEDD88"),
    ("Tactics", "TA0007 Discovery", "44BB99"), ("Tactics", "TA0008 Lateral Movement", "BEBADA"),
    ("Tactics", "TA0009 Collection", "93D8C4"), ("Tactics", "TA0011 Command and Control", "DEDCEC"),
    ("Tactics", "TA0010 Exfiltration", "FFAABB"), ("Tactics", "TA0040 Impact", "FFD0DA"),
    ("Tactics", "not stated; TA0003 Persistence; TA0004 Privilege Escalation", "DDDDDD"), ("Tactics", "", null),
    ("Tactics", "not told; TA0003 Persistence; TA0004 Privilege Escalation", "DDDDDD"),
    ("Criticality", "1 critical", "FF6666"), ("Criticality", "2 high", "FF8C8C"),
    ("Criticality", "3 medium", "FFB2B2"), ("Criticality", "4 low", "FFD9D9"),
    ("Criticality", "5 informational", "FFFFFF"), ("Criticality", "6 not stated", "C4C4C4"),
};
const double leastContrast = 7;
// "2026-01-15 10:20:30.1234567 Z" in the grid's font, Consolas 12: 29 characters of 9 pixels, and 10 beside them
const int leastTimeWidth = 29 * 9 + 10;

// ---- the run ----------------------------------------------------------------

if (args.Length != 4 || !File.Exists(args[0]) || !args[1..].All(Directory.Exists))
{
    Console.Error.WriteLine(
        "usage: SelfTest <TLEFileNoctuary.dll> <folder it was built in> <layouts folder> <empty folder>");
    return 2;
}

var pluginPath = Path.GetFullPath(args[0]);
var buildFolder = Path.GetFullPath(args[1]);
var layoutsFolder = Path.GetFullPath(args[2]);
var workFolder = Path.GetFullPath(args[3]);
var checks = 0;
var failures = 0;

var messages = new KeptMessages();
Log.Logger = new LoggerConfiguration().WriteTo.Sink(messages).CreateLogger();

var plugin = Assembly.LoadFrom(pluginPath);
var classes = plugin.GetTypes().Where(type => typeof(IFileSpec).IsAssignableFrom(type))
    .ToDictionary(type => type.FullName!, type => (IFileSpec) Activator.CreateInstance(type)!);

CheckEqual("the IFileSpec classes", string.Join(", ", expectedFiles.Select(file => file.FullClassName).Order()),
    string.Join(", ", classes.Keys.Order()));
CheckEqual("distinct GUIDs", expectedFiles.Length,
    classes.Values.Select(fileClass => Guid.Parse(fileClass.InternalGuid)).Distinct().Count());
CheckEqual("the overview's header: classes matching it", "", ClassesMatching(overviewHeader));

foreach (var file in expectedFiles.Where(file => classes.ContainsKey(file.FullClassName)))
{
    CheckColumns(file);
    CheckRows(file);
    CheckCutFile(file);
}
CheckUnlikelyRows();

CheckEqual("the layouts", string.Join(", ", filesWithLayout.Select(name => $"TLEFileNoctuary.{name}.layout").Order()),
    string.Join(", ", Directory.GetFiles(layoutsFolder).Select(Path.GetFileName).Order()));
foreach (var file in expectedFiles.Where(file => filesWithLayout.Contains(file.ClassName)))
{
    CheckLayout(file);
}

CheckEqual("referenced assemblies", string.Join("\n", shippedReferences),
    string.Join("\n", plugin.GetReferencedAssemblies().Select(name => name.FullName).Order(StringComparer.Ordinal)));
CheckNoFolderOfThisMachine();

Console.WriteLine($"SelfTest: {plugin.GetName().Name} {plugin.GetName().Version}: {checks} checks, {failures} failed");
return failures == 0 ? 0 : 1;

// ---- the checks -------------------------------------------------------------

// The grid's columns: the file's own in order, captioned by their names, only the time columns typed; then Line and Tag
void CheckColumns(ExpectedFile file)
{
    var rowClass = classes[file.FullClassName].DataList.GetType().GetGenericArguments()[0];
    var expected = file.Columns
        .Select(column => $"{column}: {(timeColumns.Contains(column) ? typeof(DateTime?) : typeof(string))}")
        .Append($"(Line): {typeof(int)}").Append($"(Tag): {typeof(bool)}");
    var actual = rowClass.GetProperties().Select(property =>
        $"{property.GetCustomAttribute<DisplayNameAttribute>()?.DisplayName ?? $"({property.Name})"}: {property.PropertyType}");
    CheckEqual($"{file.ClassName}: grid columns", string.Join("\n", expected), string.Join("\n", actual));
}

// One row for each time cell: every cell read as written, whatever column it is in
void CheckRows(ExpectedFile file)
{
    var rows = timeCells.Select((time, row) => file.Columns.Select((column, place) =>
        timeColumns.Contains(column) ? time.Cell
        : column == "Details" ? detailsCell
        : textCells[(row + place) % textCells.Length]).ToArray()).ToList();
    var path = Path.Combine(workFolder, $"{file.ClassName}.csv");
    File.WriteAllText(path, CsvText([file.Columns, .. rows]), new UTF8Encoding(false));

    var headerLine = File.ReadLines(path).First();
    CheckEqual($"{file.ClassName}: classes matching its header", file.FullClassName, ClassesMatching(headerLine));

    var fileClass = classes[file.FullClassName];
    fileClass.TaggedLines.Add(2);
    messages.Texts.Clear();
    fileClass.ProcessFile(path);

    CheckEqual($"{file.ClassName}: rows", rows.Count, fileClass.DataList.Count);
    for (var row = 0; row < Math.Min(rows.Count, fileClass.DataList.Count); row++)
    {
        var loaded = (IFileSpecData) fileClass.DataList[row]!;
        var where = $"{file.ClassName}, row {row + 1}";
        CheckEqual($"{where}: Line and Tag", (row + 1, row + 1 == 2), (loaded.Line, loaded.Tag));

        var properties = loaded.GetType().GetProperties();
        var searched = new List<string>();
        for (var place = 0; place < file.Columns.Length; place++)
        {
            var column = file.Columns[place];
            var value = properties[place].GetValue(loaded);
            if (!timeColumns.Contains(column))
            {
                CheckEqual($"{where}: {column}", rows[row][place], value);
                searched.Add(rows[row][place]);
                continue;
            }

            var (cell, expectedValue, expectedKind) = timeCells[row];
            var time = (DateTime?) value;
            CheckEqual($"{where}: {column} from \"{cell}\"", (expectedValue, expectedKind),
                (time?.ToString("yyyy-MM-dd'T'HH:mm:ss.fffffff", CultureInfo.InvariantCulture), time?.Kind ?? default));
            searched.Add(expectedValue == null ? "" : cell);
        }

        CheckEqual($"{where}: the text Find searches", string.Join(" ", searched), loaded.ToString());
    }

    var unreadHere = unreadTimeCells * file.Columns.Count(timeColumns.Contains);
    CheckEqual($"{file.ClassName}: messages",
        $"Warning: \"{path}\": {unreadHere} time cells are not in a form noctuary writes and are shown empty, the first on line 5",
        string.Join("\n", messages.Texts));

    // the same object loads a second file: the first one's rows and count are gone
    File.WriteAllText(path, CsvText([file.Columns, rows[0]]), new UTF8Encoding(false));
    messages.Texts.Clear();
    fileClass.ProcessFile(path);
    CheckEqual($"{file.ClassName}: rows and messages of a second file", (1, 0),
        (fileClass.DataList.Count, messages.Texts.Count));
}

// A file cut inside a cell loads as far as it goes, and a message names the line as the grid does
void CheckCutFile(ExpectedFile file)
{
    var row = file.Columns.Select(column => timeColumns.Contains(column) ? timeCells[0].Cell : "text").ToArray();
    var text = CsvText([file.Columns, row, row]);
    var path = Path.Combine(workFolder, $"{file.ClassName}-cut.csv");
    File.WriteAllText(path, text[..^5], new UTF8Encoding(false));

    messages.Texts.Clear();
    var fileClass = classes[file.FullClassName];
    fileClass.ProcessFile(path);
    CheckEqual($"{file.ClassName}: rows of a cut file", 2, fileClass.DataList.Count);
    CheckEqual($"{file.ClassName}: messages of a cut file, up to the reason",
        $"Warning: \"{path}\": line 2 is damaged", string.Join("\n", messages.Texts).Split(" (")[0]);
}

// Rows noctuary never writes, as an edited or damaged file may hold: each loads, and what the grid can't show as the
// file has it is one message; what it can, none. Each file is a timeline: good, <the row>, last.
void CheckUnlikelyRows()
{
    const string time = "\"2026-01-15T10:20:30.1234567Z\"";
    const string damaged = "; cells may be missing or in the wrong columns";
    var good = time + string.Concat(Enumerable.Repeat(",\"good\"", 13));
    var twelve = time + string.Concat(Enumerable.Repeat(",\"x\"", 11));
    var cases = new (string Name, string Row, string Sources, string[] Messages)[]
    {
        ("a cell too many", twelve + ",\"x\",\"x\",\"extra\"", "good|x|good", ["line 2 has 15 cells, the header 14" + damaged]),
        ("a cell too few", twelve + ",\"x\"", "good||good", ["line 2 has 13 cells, the header 14" + damaged]),
        ("a blank line", "", "good|good", []),
        ("a blank last line", good, "good|good", []),
        ("spaces around a cell", twelve + ",\"x\",\"  a  \"", "good|  a  |good", []),
        ("spaces around an unquoted cell", twelve + ",\"x\",  a  ", "good|  a  |good", []),
        ("a NUL", twelve + ",\"x\",\"a\0b\"", "good|a\0b|good", []),
        ("U+FFFD as written", twelve + ",\"x\",\"a\ufffdb\"", "good|a\ufffdb|good", []),
        // \u00ff stands for the byte FF, which UTF-8 never holds
        ("a byte that is not UTF-8", twelve + ",\"x\",\"a\u00ffb\"", "good|a\ufffdb|good",
            ["line 2 holds bytes that are not UTF-8, shown as U+FFFD"]),
        ("two damaged rows", twelve + "\r\n" + good + ",\"extra\"", "good||good|good",
            ["line 2 has 12 cells, the header 14" + damaged, "line 3 has 15 cells, the header 14" + damaged]),
    };

    var fileClass = classes["TLEFileNoctuary.NoctuaryTimeline"];
    var header = CsvText([expectedFiles[0].Columns]);
    foreach (var (name, row, sources, expectedMessages) in cases)
    {
        var path = Path.Combine(workFolder, "unlikely.csv");
        var text = header + good + "\r\n" + row + "\r\n" + (name == "a blank last line" ? "" : good) + "\r\n";
        File.WriteAllBytes(path, text.SelectMany(character =>
            character == '\u00ff' ? [0xFF] : Encoding.UTF8.GetBytes([character])).ToArray());

        messages.Texts.Clear();
        fileClass.ProcessFile(path);
        CheckEqual($"{name}: the Source cells", sources, string.Join("|",
            fileClass.DataList.Cast<object>().Select(loaded => loaded.GetType().GetProperty("Source")!.GetValue(loaded))));
        CheckEqual($"{name}: messages",
            string.Join("\n", expectedMessages.Select(message => $"Warning: \"{path}\": {message}")),
            string.Join("\n", messages.Texts));
    }
}

// Every column of the grid once, shown, in its order, with a width; and each cell's fill from one rule alone
void CheckLayout(ExpectedFile file)
{
    var path = Path.Combine(layoutsFolder, $"{file.FullClassName}.layout");
    if (!File.Exists(path) || !classes.TryGetValue(file.FullClassName, out var fileClass))
    {
        return; // failed above
    }

    var layout = XDocument.Load(path).Root!;
    var gridColumns = fileClass.DataList.GetType().GetGenericArguments()[0].GetProperties();
    var columns = Items(layout, "Columns");
    CheckEqual($"{file.ClassName}: the layout's columns",
        string.Join("\n", gridColumns.Select((property, place) => $"col{property.Name} {place} true")),
        string.Join("\n", columns.Select(column =>
            $"{Value(column, "Name")} {Value(column, "VisibleIndex")} {Value(column, "Visible")}")));
    CheckEqual($"{file.ClassName}: the two widest columns", "colDetails, colDescriptor", string.Join(", ",
        columns.OrderByDescending(column => int.Parse(Value(column, "Width")!)).Take(2).Select(column => Value(column, "Name"))));

    CheckEqual($"{file.ClassName}: Time (UTC) has room for its full form", true,
        int.Parse(Value(columns[0], "Width")!) >= leastTimeWidth);

    CheckEqual($"{file.ClassName}: columns too narrow to read", "", string.Join(", ",
        columns.Where(column => int.Parse(Value(column, "Width")!) < 55).Select(column => Value(column, "Name"))));

    var rules = Items(layout, "FormatRules");
    var names = rules.Select(rule => Value(rule, "Name")!).ToArray();
    CheckEqual($"{file.ClassName}: rules named noctuary-<name>, each once", names.Length,
        names.Where(name => name.StartsWith("noctuary-", StringComparison.Ordinal)).Distinct().Count());
    CheckEqual($"{file.ClassName}: rules for a whole row", 0, rules.Count(rule => Value(rule, "ApplyToRow") == "true"));

    var used = new HashSet<string>();
    foreach (var (property, cell, fill) in cellFills)
    {
        var matching = rules.Where(rule => Value(rule, "ColumnName") == $"col{property}" &&
            cell.StartsWith(StartTested(rule, property), StringComparison.Ordinal)).ToArray();
        CheckEqual($"{file.ClassName}: fill of the {property} cell \"{cell}\"", fill ?? "",
            string.Join(", ", matching.Select(Fill)));
        used.UnionWith(matching.Select(rule => Value(rule, "Name")!));
    }

    CheckEqual($"{file.ClassName}: rules no cell above uses", "", string.Join(", ", names.Except(used)));
    CheckEqual($"{file.ClassName}: fills under {leastContrast}:1 against black text", "", string.Join(", ",
        rules.Select(Fill).Where(fill => ContrastWithBlack(fill) < leastContrast)));
    CheckEqual($"{file.ClassName}: rules not switched on, or not black text on their fill", "", string.Join(", ",
        rules.Where(rule => Value(rule, "Enabled") != "true"
                || Value(rule, "RuleType") != "#FormatConditionRuleExpression"
                || Value(rule, "Rule", "Appearance", "Options", "UseForeColor") != "true"
                || Value(rule, "Rule", "Appearance", "Options", "UseBackColor") != "true"
                || Value(rule, "Rule", "Appearance", "ForeColor") != "Black")
            .Select(rule => Value(rule, "Name"))));
}

// The debug information holds source paths and the generated sources' text, compressed: no search of the DLL finds them
void CheckNoFolderOfThisMachine()
{
    var bytes = File.ReadAllBytes(pluginPath);
    var texts = new List<(string Where, string Text)>
    {
        ("the DLL, as UTF-8", Encoding.UTF8.GetString(bytes)),
        ("the DLL, as UTF-16", Encoding.Unicode.GetString(bytes)),
        ("the DLL, as UTF-16 from its second byte", Encoding.Unicode.GetString(bytes, 1, bytes.Length - 1)),
    };

    using var file = new PEReader(File.OpenRead(pluginPath));
    var embedded = file.ReadDebugDirectory()
        .Single(entry => entry.Type == DebugDirectoryEntryType.EmbeddedPortablePdb);
    using var provider = file.ReadEmbeddedPortablePdbDebugDirectoryData(embedded);
    var debugInformation = provider.GetMetadataReader();
    foreach (var handle in debugInformation.Documents)
    {
        var name = debugInformation.GetString(debugInformation.GetDocument(handle).Name);
        CheckEqual($"source path {name} starts with", "/_/", name[..Math.Min(3, name.Length)]);
        texts.Add(($"source path {name}", name));
    }

    // an embedded source is its length in four bytes, 0 for one stored as it is, then its text
    var embeddedSource = new Guid("0E8A571B-6926-466E-B4AD-8AB04611F5FE");
    foreach (var handle in debugInformation.CustomDebugInformation)
    {
        var entry = debugInformation.GetCustomDebugInformation(handle);
        var blob = debugInformation.GetBlobBytes(entry.Value);
        if (debugInformation.GetGuid(entry.Kind) == embeddedSource && BitConverter.ToInt32(blob, 0) != 0)
        {
            using var inflated = new DeflateStream(new MemoryStream(blob, 4, blob.Length - 4), CompressionMode.Decompress);
            texts.Add(("an embedded source", new StreamReader(inflated).ReadToEnd()));
        }
        else
        {
            texts.Add(("the debug information", Encoding.UTF8.GetString(blob)));
        }
    }

    var folders = new[] {buildFolder, Environment.GetFolderPath(Environment.SpecialFolder.UserProfile)};
    foreach (var (where, text) in texts)
    {
        CheckEqual($"{where}: folders of this machine", "", string.Join(", ",
            folders.Where(folder => folder.Length > 1 && text.Contains(folder, StringComparison.OrdinalIgnoreCase))));
    }
}

// ---- helpers ----------------------------------------------------------------

XElement? Child(XElement? parent, string name) =>
    parent?.Elements("property").SingleOrDefault(property => property.Attribute("name")!.Value == name);

string? Value(XElement parent, params string[] names) => names.Aggregate((XElement?) parent, Child)?.Value;

// a list's items, its count as its value attribute says
XElement[] Items(XElement layout, string list)
{
    var element = Child(layout, list)!;
    var items = element.Elements("property").ToArray();
    CheckEqual($"the count of {list}", element.Attribute("value")!.Value, $"{items.Length}");
    return items;
}

// the text a rule's cell must start with, from the one form of expression the layouts use
string StartTested(XElement rule, string property)
{
    var expression = Value(rule, "Rule", "Expression")!;
    var opening = $"StartsWith([{property}], '";
    return expression.StartsWith(opening, StringComparison.Ordinal) && expression.EndsWith("')", StringComparison.Ordinal)
        ? expression[opening.Length..^2]
        : throw new InvalidDataException($"a rule tests {expression}");
}

string Fill(XElement rule) => string.Concat(
    Value(rule, "Rule", "Appearance", "BackColor")!.Split(", ").Select(channel => $"{byte.Parse(channel):X2}"));

// WCAG 2.2's contrast ratio
double ContrastWithBlack(string fill)
{
    var channels = Convert.FromHexString(fill).Select(value => value / 255.0)
        .Select(value => value <= 0.04045 ? value / 12.92 : Math.Pow((value + 0.055) / 1.055, 2.4)).ToArray();
    return (0.2126 * channels[0] + 0.7152 * channels[1] + 0.0722 * channels[2] + 0.05) / 0.05;
}

string ClassesMatching(string headerLine) => string.Join(", ",
    classes.Where(entry => entry.Value.ExpectedHeaders.Contains(headerLine)).Select(entry => entry.Key));

string CsvText(IEnumerable<string[]> records) => string.Concat(records.Select(cells =>
    string.Join(",", cells.Select(cell => $"\"{cell.Replace("\"", "\"\"")}\"")) + "\r\n"));

void CheckEqual<T>(string what, T expected, T actual)
{
    checks++;
    if (!EqualityComparer<T>.Default.Equals(expected, actual))
    {
        failures++;
        Console.WriteLine($"FAIL {what}: expected [{expected}], got [{actual}]");
    }
}

/// <summary>One of noctuary's CSVs: the class that must match it and its column names, joined by |</summary>
internal sealed record ExpectedFile(string ClassName, string ColumnNames)
{
    public string FullClassName => $"TLEFileNoctuary.{ClassName}";
    public string[] Columns => ColumnNames.Split('|');
}

/// <summary>Keeps what the plugin logs, which Timeline Explorer shows in its Messages</summary>
internal sealed class KeptMessages : ILogEventSink
{
    public List<string> Texts { get; } = [];

    public void Emit(LogEvent logEvent) =>
        Texts.Add($"{logEvent.Level}: {logEvent.RenderMessage(CultureInfo.InvariantCulture)}");
}
