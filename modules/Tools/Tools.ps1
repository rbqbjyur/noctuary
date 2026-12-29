# SPDX-License-Identifier: 0BSD
# Copyright (C) 2026 by outis
#
# Functions of noctuary, read by noctuary.ps1; not a script to run.

# Change 1-tools: finding the tools, recording them, and starting them
# (ADR 0009). The tools are looked for in -ToolsFolder alone where it is
# given, else on PATH; no installer's record is read. Each process is started
# directly, never through a shell, its arguments quoted by one function, and
# stopped and recorded on every way out of its step.

# Each tool process's own environment (ADR 0009), on top of noctuary's own:
# each variable set to its value, or removed where the value is $null.
# - Exceptionless__Enabled=false turns off the tools' error reporting client
#   (the knowledge base: EvtxECmd inferred from its code and run
#   with no network row, 2026.11.0 carried to 2026.12.0, extrapolated; RECmd
#   2026.11.0 inferred from its code; the name matched case-sensitively, the
#   value read by Boolean.TryParse; whether outputs differ with it is an
#   open question, and the .NET Framework 4.7.2 builds' behaviour with it is
#   not shown).
# - Exceptionless:Enabled is removed: the client reads that name first and
#   the one above only where no variable has that exact name, so one left in
#   noctuary's environment would mask ours (the knowledge base:
#   EvtxECmd 2026.11.0's code read with its Exceptionless
#   6.2.0's, inferred; for RECmd, which carries the same client version,
#   the order is not stated, and removing the name is a precaution).
# - DOTNET_SYSTEM_GLOBALIZATION_INVARIANT=1, .NET's invariant globalisation
#   mode: what the tools write does not depend on the analysis machine's
#   culture (the knowledge base, inferred from runs under en-US,
#   fi-FI and th-TH, EvtxECmd 2026.12.0 and RECmd 2026.11.0, .NET 10.0.16,
#   no --dt; RECmd's RegFileTime text keeps a form of its own there).
$ToolEnvironment = @{
    'Exceptionless__Enabled'                = 'false'
    'Exceptionless:Enabled'                 = $null
    'DOTNET_SYSTEM_GLOBALIZATION_INVARIANT' = '1'
}

# The tools' vendor, as the subject of their Authenticode signer's
# certificate names it (the knowledge base, run: the program file
# and library of one install each, RECmd 2026.11.0 and EvtxECmd 2026.11.0,
# EvtxECmd's carried to 2026.12.0, extrapolated; the chain and revocation
# were not recorded). A signature not Valid, or by another signer, is a
# warning (ADR 0009), never a stop.
$ToolVendorSignerSubject = 'CN=ZimTech LLC, O=ZimTech LLC, S=Indiana, C=US'

# A tool process is waited on in slices of this length, so that a time limit
# and a stop of the run are acted on while the tool blocks (issue class
# time-limit-unreachable); and its stop is confirmed for at most this long.
$ToolWaitSliceMilliseconds = 200
$ToolStopConfirmMilliseconds = 10000

function Get-ToolLookupFolder {
    # The folders a tool is looked for in, in order. With a tools folder: the
    # folder, then each folder directly inside it (-ToolsSubfolderNames), then
    # each folder directly inside those (-NamesInSubfolders: a subfolder's
    # name to the names of the folders in it), and nothing else; the names in
    # ordinal order, one subfolder's after another's. Otherwise each PATH
    # entry in its order, trimmed; an entry that is not a full path (C:\... or
    # \\server\...) is never looked in, since it would resolve against
    # whatever folder is current. Pure: it reads only its parameters.
    param([string]$ToolsFolder, [string[]]$ToolsSubfolderNames = @(), [hashtable]$NamesInSubfolders = @{}, [string]$PathVariable)
    if ($ToolsFolder) {
        $ToolsFolder
        $names = [string[]]@($ToolsSubfolderNames)
        [System.Array]::Sort($names, [System.StringComparer]::OrdinalIgnoreCase)
        foreach ($name in $names) { [System.IO.Path]::Combine($ToolsFolder, $name) }
        foreach ($name in $names) {
            if (-not $NamesInSubfolders.ContainsKey($name)) { continue }
            $namesInside = [string[]]@($NamesInSubfolders[$name])
            [System.Array]::Sort($namesInside, [System.StringComparer]::OrdinalIgnoreCase)
            foreach ($nameInside in $namesInside) { [System.IO.Path]::Combine($ToolsFolder, $name, $nameInside) }
        }
        return
    }
    foreach ($entry in ("$PathVariable" -split ';')) {
        $folder = $entry.Trim()
        if ($folder -match '^[A-Za-z]:\\' -or $folder -match '^\\\\[^\\]') { $folder }
    }
}

function Find-ToolProgram {
    # Every path in -Folders, in their order, where the tool's program file
    # lies. Which one is used: Get-ToolProgramInOrderOfUse.
    param([hashtable]$Tool, [string[]]$Folders)
    # Path.Combine, not Join-Path, which refuses a drive that is not there; a
    # PATH entry holding a character no path may hold is passed over.
    foreach ($folder in $Folders) {
        try { $candidate = [System.IO.Path]::Combine($folder, $Tool['ProgramFile']) } catch [System.ArgumentException] { continue }
        if ([System.IO.File]::Exists($candidate)) { $candidate }
    }
}

function Select-NeededTool {
    # The tools of -Tools ($ToolTable) an input needs: each that reads one of
    # -Files ($Run.FilesToRead). -Files $null (not known) needs every tool.
    # Pure.
    param([hashtable[]]$Tools, [object[]]$Files)
    $named = @(foreach ($file in $Files) { $file.Tools })
    foreach ($tool in $Tools) {
        if ($null -eq $Files -or $named -contains $tool['Name']) { $tool }
    }
}

function ConvertTo-ToolNameList {
    # -WithoutTool's value as the tools' own names: comma-separated, each
    # one of -Tools' names in any letter case; anything else is refused.
    param([string]$Value, [hashtable[]]$Tools)
    foreach ($item in ($Value -split ',')) {
        $name = $item.Trim()
        $tool = @($Tools | Where-Object { $_['Name'] -ieq $name })
        if ($name -eq '' -or $tool.Count -ne 1) {
            throw ("{0}-WithoutTool takes the names of tools noctuary runs`n({1}), comma-separated;`n'{2}' is not one" -f
                $RefusalPrefix, (@($Tools | ForEach-Object { $_['Name'] }) -join ', '), $name)
        }
        $tool[0]['Name']
    }
}

function Get-MissingToolDecision {
    # What the run does about the tools it needs and has not found: those
    # -WithoutTool names it goes on without; any other stops it; a named
    # tool that is found runs as usual (ADR 0009). Pure.
    param([string[]]$MissingNames, [string[]]$NamedToGoWithout)
    return @{
        GoWithout    = @($MissingNames | Where-Object { $NamedToGoWithout -contains $_ })
        StopFor      = @($MissingNames | Where-Object { $NamedToGoWithout -notcontains $_ })
        NamedButFound = @($NamedToGoWithout | Where-Object { $MissingNames -notcontains $_ })
    }
}

function Get-ToolFileRecord {
    # One program file's SHA-256, Authenticode status and signer.
    param([string]$Path)
    $signature = Get-AuthenticodeSignature -LiteralPath $Path
    $signer = $null
    if ($null -ne $signature.SignerCertificate) { $signer = $signature.SignerCertificate.Subject }
    return @{ Path = $Path; Sha256 = (Get-FileSha256 -Path $Path); SignatureStatus = [string]$signature.Status; Signer = $signer }
}

function Get-ToolSignatureWarning {
    # A Warnings line for each file whose signature is not Valid, or whose
    # signer is not the vendor's. Pure.
    param([hashtable[]]$Files, [string]$VendorSubject)
    foreach ($file in $Files) {
        if ($file['SignatureStatus'] -ne 'Valid') {
            'tool file {0}: its signature is {1}, not Valid' -f $file['Path'], $file['SignatureStatus']
        } elseif (-not [string]::Equals([string]$file['Signer'], $VendorSubject, [StringComparison]::Ordinal)) {
            'tool file {0}: signed by {1}, not by its vendor ({2})' -f $file['Path'], $file['Signer'], $VendorSubject
        }
    }
}

function Read-ToolArgument {
    # The step 'checking the tools arguments', before the run folder is
    # made: refuses a -ToolsFolder that names no folder and a -WithoutTool
    # naming a tool noctuary does not run, and keeps both in $Run.
    param([hashtable]$Run)
    if ($Run.Arguments.ContainsKey('ToolsFolder')) {
        $item = $null
        if ($Run.Arguments['ToolsFolder']) { $item = Get-Item -LiteralPath $Run.Arguments['ToolsFolder'] -ErrorAction SilentlyContinue }
        if ($null -eq $item -or -not $item.PSIsContainer -or $item.PSProvider.Name -ne 'FileSystem') {
            throw ("{0}-ToolsFolder names no folder:`n{1}" -f $RefusalPrefix, $Run.Arguments['ToolsFolder'])
        }
        $Run.ToolsFolder = $item.FullName
    }
    if ($Run.Arguments.ContainsKey('WithoutTool')) {
        $Run.ToolsNamedToGoWithout = @(ConvertTo-ToolNameList -Value $Run.Arguments['WithoutTool'] -Tools $ToolTable)
    }
}

function Find-RunTool {
    # The step 'finding the tools': finds each tool the input needs, records
    # each in run.log, and stops the run (a throw) for one it lacks unless
    # the analyst chose to go on without it.
    param([hashtable]$Run, [object[]]$Files)
    $toolsFolder = $Run.ToolsFolder
    $namedToGoWithout = @($Run.ToolsNamedToGoWithout)

    $needed = @(Select-NeededTool -Tools $ToolTable -Files $Files)
    $found = @{}
    $lookedIn = @(Get-RunToolLookupFolder -ToolsFolder $toolsFolder)
    $placeLookedIn = 'the folders on PATH'   # as a prompted run's question names it
    while ($true) {
        foreach ($tool in $needed) {
            if ($found.ContainsKey($tool['Name'])) { continue }
            $candidates = @(Find-ToolProgram -Tool $tool -Folders $lookedIn)
            if ($candidates.Count -gt 0) { $found[$tool['Name']] = $candidates }
        }
        $missing = @($needed | Where-Object { -not $found.ContainsKey($_['Name']) } | ForEach-Object { $_['Name'] })
        if ($missing.Count -eq 0 -or -not $Run.Prompted) { break }
        $choice = Read-MissingToolChoice -Run $Run -MissingNames $missing -PlaceLookedIn $placeLookedIn
        if ($choice['Choice'] -eq 'continue') { $namedToGoWithout += $missing; break }
        if ($choice['Choice'] -ne 'folder') { break }
        $lookedIn = @(Get-RunToolLookupFolder -ToolsFolder $choice['Folder'])
        $placeLookedIn = $choice['Folder']
    }

    $decision = Get-MissingToolDecision -MissingNames $missing -NamedToGoWithout $namedToGoWithout
    if ($decision.StopFor.Count -gt 0) {
        throw ((@("a tool the input needs was not found: {0}`nlooked in:" -f ($decision.StopFor -join ', ')) + $lookedIn +
            @('-ToolsFolder gives the folder holding it;', '-WithoutTool <name> goes on without it')) -join "`n")
    }
    foreach ($name in $decision.NamedButFound) { Write-RunLogField 'Tool' ('{0}: named by -WithoutTool, but found: run as usual' -f $name) }
    $Run.ToolsGoneWithout = $decision.GoWithout
    foreach ($name in $decision.GoWithout) { Write-RunLogField 'Tool' ('{0}: not found; not run, at the analyst''s request' -f $name) }

    foreach ($tool in $needed) {
        if (-not $found.ContainsKey($tool['Name'])) { continue }
        $record = Get-ToolRecord -Tool $tool -Candidates $found[$tool['Name']]
        $Run.Tools[$tool['Name']] = $record
        $warnings = @(Get-ToolSignatureWarning -Files $record.Files -VendorSubject $ToolVendorSignerSubject)
        $Run.ToolWarnings += $warnings
        Write-RunLogField 'Tool' ((@(Format-ToolRecord -Name $tool['Name'] -Record $record) + $warnings) -join "`n")
    }
    Write-RunLogField 'Tools run with' ((@($ToolEnvironment.Keys | Sort-Object | ForEach-Object {
        if ($null -eq $ToolEnvironment[$_]) { '{0} removed' -f $_ } else { '{0}={1}' -f $_, $ToolEnvironment[$_] }
    })) -join "`n")
}

function Get-SubfolderName {
    # The names of the folders directly inside a folder, hidden ones too; a
    # folder that cannot be listed is thrown.
    param([string]$Folder)
    Get-ChildItem -LiteralPath $Folder -Directory -Force -ErrorAction Stop | ForEach-Object { $_.Name }
}

function Get-RunToolLookupFolder {
    # Get-ToolLookupFolder for this machine: the tools folder's subfolders
    # and the folders inside those listed, or the process's PATH read. A
    # tools folder that cannot be listed stops the run. A subfolder that
    # cannot be is itself still looked in; run.log names it, since a tool in
    # a folder inside it is not found.
    param([string]$ToolsFolder)
    if ($ToolsFolder) {
        $names = @(Get-SubfolderName -Folder $ToolsFolder)
        $namesInSubfolders = @{}
        foreach ($name in $names) {
            $subfolder = [System.IO.Path]::Combine($ToolsFolder, $name)
            try {
                $namesInSubfolders[$name] = @(Get-SubfolderName -Folder $subfolder)
            } catch {
                Write-RunLogField 'Not listed' ("{0}: a folder in the tools folder that could not be listed;`na tool in a folder inside it is not found: {1}" -f
                    $subfolder, (Get-ErrorMessage $_.Exception))
            }
        }
        return @(Get-ToolLookupFolder -ToolsFolder $ToolsFolder -ToolsSubfolderNames $names -NamesInSubfolders $namesInSubfolders)
    }
    return @(Get-ToolLookupFolder -PathVariable ([System.Environment]::GetEnvironmentVariable('PATH')))
}

function Test-ClrHeader {
    # Whether a Windows program, given as a seekable stream, has a CLR header:
    # an entry that is not all zero in its data directory 14 (Microsoft, "PE
    # Format": the file offsets and sizes below). Throws where the stream is
    # not such a program or ends too soon. Reads only the stream, and leaves
    # it open.
    param([System.IO.Stream]$Stream)
    $reader = New-Object System.IO.BinaryReader -ArgumentList $Stream
    $null = $Stream.Seek(0x3C, [System.IO.SeekOrigin]::Begin)
    $signatureOffset = [long]$reader.ReadUInt32()
    $null = $Stream.Seek($signatureOffset, [System.IO.SeekOrigin]::Begin)
    if ($reader.ReadUInt32() -ne 0x00004550) { throw 'no PE signature' }   # 'PE' and two NULs
    $null = $Stream.Seek($signatureOffset + 20, [System.IO.SeekOrigin]::Begin)
    $optionalHeaderSize = $reader.ReadUInt16()
    $optionalHeaderOffset = $signatureOffset + 24
    $null = $Stream.Seek($optionalHeaderOffset, [System.IO.SeekOrigin]::Begin)
    switch ($reader.ReadUInt16()) {
        0x10B { $directoriesOffset = 96 }    # PE32
        0x20B { $directoriesOffset = 112 }   # PE32+
        default { throw 'an optional header that is neither PE32 nor PE32+' }
    }
    $null = $Stream.Seek($optionalHeaderOffset + $directoriesOffset - 4, [System.IO.SeekOrigin]::Begin)
    if ($reader.ReadUInt32() -le 14) { return $false }   # the number of directories: no entry 14
    $entryOffset = $directoriesOffset + 14 * 8
    if ($optionalHeaderSize -lt $entryOffset + 8) { throw 'data directory 14 is outside the optional header' }
    $null = $Stream.Seek($optionalHeaderOffset + $entryOffset, [System.IO.SeekOrigin]::Begin)
    return ($reader.ReadUInt64() -ne 0)   # its address and size, four bytes each
}

function Get-ToolProgramBuild {
    # What a tool's program file shows of its build: ClrHeader 'none',
    # 'present' or 'not determined', the last with the Cause. The .NET 10
    # build's exe has no CLR header, the .NET Framework 4.7.2 build's has one;
    # a .dll or runtimeconfig.json beside the exe does not tell them apart
    # (the knowledge base, inferred from the vendor's zips of
    # EvtxECmd 2026.12.0 and RECmd 2026.11.0, not run).
    param([string]$Path)
    try {
        $stream = [System.IO.File]::Open($Path, [System.IO.FileMode]::Open, [System.IO.FileAccess]::Read, [System.IO.FileShare]::Read)
        try { $hasClrHeader = Test-ClrHeader -Stream $stream } finally { $stream.Dispose() }
    } catch {
        return @{ Path = $Path; ClrHeader = 'not determined'; Cause = Get-ErrorMessage $_.Exception }
    }
    if ($hasClrHeader) { return @{ Path = $Path; ClrHeader = 'present'; Cause = $null } }
    return @{ Path = $Path; ClrHeader = 'none'; Cause = $null }
}

function Get-ToolProgramInOrderOfUse {
    # A tool's program files (Get-ToolProgramBuild's), the one to use first:
    # those without a CLR header (the newest .NET build: ADR 0009), then
    # those with one, then those whose build is not determined, each group in
    # the lookup's order. Of several without one, which is the newest is not
    # determined: the first found is used. Pure.
    param([hashtable[]]$Programs)
    foreach ($clrHeader in @('none', 'present', 'not determined')) {
        $Programs | Where-Object { $_['ClrHeader'] -eq $clrHeader }
    }
}

function Get-ToolRecord {
    # What the run log records of a tool: its path and build, the versions
    # its file states, each program file's SHA-256 and signature, and any
    # other candidate found but not used. A build not determined goes to
    # run.log here, before the file is read again: that read can stop the run.
    param([hashtable]$Tool, [string[]]$Candidates)
    $programs = @(Get-ToolProgramInOrderOfUse -Programs @($Candidates | ForEach-Object { Get-ToolProgramBuild -Path $_ }))
    $programPath = $programs[0]['Path']
    if ($programs[0]['ClrHeader'] -eq 'not determined') {
        Write-RunLogField 'Tool' ("{0}: {1}`nbuild: {2}" -f $Tool['Name'], $programPath, (Format-ToolProgramBuild -Program $programs[0]))
    }
    $versionInfo = [System.Diagnostics.FileVersionInfo]::GetVersionInfo($programPath)
    $files = @(Get-ToolFileRecord -Path $programPath)
    $libraryPath = [System.IO.Path]::Combine([System.IO.Path]::GetDirectoryName($programPath), $Tool['LibraryFile'])
    if ([System.IO.File]::Exists($libraryPath)) { $files += Get-ToolFileRecord -Path $libraryPath }
    return @{
        Path = $programPath; Build = $programs[0]
        FileVersion = $versionInfo.FileVersion; ProductVersion = $versionInfo.ProductVersion
        Files = $files; LibraryFound = [System.IO.File]::Exists($libraryPath)
        OtherCandidates = @($programs | Select-Object -Skip 1)
    }
}

function Format-ToolRecord {
    # The run log's lines for one tool; a build not determined is already
    # there (Get-ToolRecord).
    param([string]$Name, [hashtable]$Record)
    '{0}: {1}' -f $Name, $Record.Path
    if ($Record.Build['ClrHeader'] -ne 'not determined') { 'build: {0}' -f (Format-ToolProgramBuild -Program $Record.Build) }
    'file version {0}; product version {1}' -f (Format-StatedValue $Record.FileVersion), (Format-StatedValue $Record.ProductVersion)
    foreach ($file in $Record.Files) {
        '{0}: SHA-256 {1}; signature {2}; signer {3}' -f (Split-Path -Leaf $file['Path']), $file['Sha256'],
            $file['SignatureStatus'], (Format-StatedValue $file['Signer'])
    }
    if (-not $Record.LibraryFound) { 'no program library beside it' }
    foreach ($other in $Record.OtherCandidates) { 'also found, not used: {0} ({1})' -f $other['Path'], (Format-ToolProgramBuild -Program $other) }
}

function Format-ToolProgramBuild {
    # What Get-ToolProgramBuild found, in the run log's words.
    param([hashtable]$Program)
    switch ($Program['ClrHeader']) {
        'none' { return 'no CLR header, as the .NET 10 build' }
        'present' { return 'a CLR header, as the .NET Framework 4.7.2 build' }
    }
    return ('not determined, its header could not be read: {0}' -f $Program['Cause'])
}

function Format-StatedValue {
    param([string]$Value)
    if ($Value) { return $Value }
    return 'not stated'
}

function ConvertTo-ToolArgumentLine {
    # The command line a tool is given, each argument quoted for the
    # parsing Windows programs use (CommandLineToArgvW's): an argument with a
    # space, a tab or a double quote, or an empty one, in double quotes, a
    # double quote inside escaped and the backslashes before it or at the
    # end doubled. No shell parses it, so % ! ^ & mean nothing in it. Pure.
    param([string[]]$Arguments)
    $quoted = foreach ($argument in $Arguments) {
        if ($argument -and $argument -notmatch '[\s"]') {
            $argument
        } else {
            '"' + (($argument -replace '(\\*)"', '$1$1\"') -replace '(\\+)$', '$1$1') + '"'
        }
    }
    return (@($quoted) -join ' ')
}

function New-ToolStartInfo {
    # How a tool process is started: directly (no shell), with no window of
    # its own console (so a Ctrl+C reaches noctuary alone, which stops it),
    # its standard output and error to pipes, and $ToolEnvironment over
    # noctuary's own environment.
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '',
        Justification = 'Makes an object in memory; starts nothing.')]
    param([string]$ProgramPath, [string]$ArgumentLine, [string]$WorkingFolder)
    $startInfo = New-Object System.Diagnostics.ProcessStartInfo
    $startInfo.FileName = $ProgramPath
    $startInfo.Arguments = $ArgumentLine
    $startInfo.WorkingDirectory = $WorkingFolder
    $startInfo.UseShellExecute = $false
    $startInfo.CreateNoWindow = $true
    $startInfo.RedirectStandardOutput = $true
    $startInfo.RedirectStandardError = $true
    foreach ($name in $ToolEnvironment.Keys) {
        if ($null -eq $ToolEnvironment[$name]) {
            $startInfo.EnvironmentVariables.Remove($name)
        } else {
            $startInfo.EnvironmentVariables[$name] = $ToolEnvironment[$name]
        }
    }
    return $startInfo
}

function Invoke-ToolProcess {
    # Runs one tool process and returns its record, which is in $Run.ToolRuns
    # from before the start: Outcome 'not started' (Error says why; nothing
    # thrown), 'exited' (ExitCode), 'stopped' (noctuary stopped it:
    # StopCause 'time limit' or 'the run stopping'), or 'stop not confirmed'.
    # Its standard output and error are copied, byte for byte, to two new
    # files (ConsoleComplete $true where both copies finished). It waits in
    # slices: -TimeLimitSeconds (0: none) and -BetweenWaits, run after each
    # slice, act while the tool blocks. Whatever ends the wait (the limit, an
    # error, a throw from -BetweenWaits, the run stopped by Ctrl+C), finally
    # stops a tool still running and records its outcome; a throw goes on to
    # the caller. The callers are 1-evtx-run's and 1-recmd's.
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSAvoidUsingEmptyCatchBlock', '',
        Justification = 'Each is in the finally that ends the tool: what it meets is judged by the lines after it.')]
    param(
        [hashtable]$Run, [string]$ToolName, [string]$ProgramPath, [string[]]$Arguments,
        [string]$WorkingFolder, [string]$StandardOutputPath, [string]$StandardErrorPath,
        [int]$TimeLimitSeconds = 0, [scriptblock]$BetweenWaits = $null
    )
    $record = @{
        Tool = $ToolName; ProgramPath = $ProgramPath; ArgumentLine = (ConvertTo-ToolArgumentLine -Arguments $Arguments)
        StandardOutputPath = $StandardOutputPath; StandardErrorPath = $StandardErrorPath
        Outcome = 'not started'; StopCause = $null; ExitCode = $null; ProcessId = $null
        StartedUtc = $null; EndedUtc = $null; ConsoleComplete = $null; Error = $null
    }
    $Run.ToolRuns += $record
    Write-RunLogField 'Tool started' ('{0}: "{1}" {2}' -f $ToolName, $ProgramPath, $record.ArgumentLine)
    $process = $null
    $outputFile = $null
    $errorFile = $null
    $copies = @()
    $stopCause = 'the run stopping'
    $closed = $false
    try {
        # The console files opened inside the block whose finally closes
        # them: one left open keeps the working folder from being removed.
        try {
            # Shared for reading: -BetweenWaits may look at what is there by then.
            $outputFile = [System.IO.File]::Open($StandardOutputPath, [System.IO.FileMode]::CreateNew, [System.IO.FileAccess]::Write, [System.IO.FileShare]::Read)
            $errorFile = [System.IO.File]::Open($StandardErrorPath, [System.IO.FileMode]::CreateNew, [System.IO.FileAccess]::Write)
            $process = New-Object System.Diagnostics.Process
            $process.StartInfo = New-ToolStartInfo -ProgramPath $ProgramPath -ArgumentLine $record.ArgumentLine -WorkingFolder $WorkingFolder
        } catch {
            $record.Error = Get-ErrorMessage $_.Exception
            return $record
        }
        # Start() inside the block whose finally stops and records the tool,
        # so that a stop of the run landing just after it is still acted on.
        try {
            $null = $process.Start()
        } catch {
            $record.Error = Get-ErrorMessage $_.Exception
            return $record
        }
        $record.StartedUtc = [DateTime]::UtcNow
        $record.Outcome = 'running'
        $record.ProcessId = $process.Id
        $copies = @($process.StandardOutput.BaseStream.CopyToAsync($outputFile), $process.StandardError.BaseStream.CopyToAsync($errorFile))
        $elapsed = [System.Diagnostics.Stopwatch]::StartNew()
        while (-not $process.WaitForExit($ToolWaitSliceMilliseconds)) {
            if ($TimeLimitSeconds -gt 0 -and $elapsed.Elapsed.TotalSeconds -ge $TimeLimitSeconds) { $stopCause = 'time limit'; break }
            if ($null -ne $BetweenWaits) { $null = & $BetweenWaits }
        }
    } catch {
        $record.Error = Get-ErrorMessage $_.Exception
        throw
    } finally {
        # A finally entered by a stop of the run is run whole, but one already
        # running when the stop lands is cut short, at its next command or
        # loop turn at the latest (run: a console file left open, and the
        # working folder with it). So all of the closing is done again, in a
        # finally that the stop then enters.
        try {
            Close-ToolRun -Record $record -Process $process -Copies $copies -StopCause $stopCause -ConsoleFiles @($outputFile, $errorFile)
            $closed = $true
        } finally {
            if (-not $closed) {
                Close-ToolRun -Record $record -Process $process -Copies $copies -StopCause $stopCause -ConsoleFiles @($outputFile, $errorFile)
            }
        }
    }
    return $record
}

function New-ConsoleLineCount {
    # A count of the lines that match -Pattern in a tool's console file while
    # the tool writes it (Update-ConsoleLineCount). For the run's progress
    # alone: what a tool did is judged from its whole console, once it ended.
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '',
        Justification = 'Makes a hashtable in memory; changes nothing outside it.')]
    param([string]$Path, [string]$Pattern)
    return @{
        Path     = $Path
        Pattern  = [regex]::new($Pattern)
        Count    = 0
        Position = [long]0  # the bytes of the file looked at
        LastLine = ''       # its last line so far, not known to be whole
        GivenUp  = $false   # the file could not be read: no more is counted
    }
}

function Update-ConsoleLineCount {
    # Counts the lines written since the last look. Never throws: it is run by
    # Invoke-ToolProcess's -BetweenWaits, where a throw would stop the tool,
    # and no run fails for its progress. Read as Latin-1, a character a byte,
    # so that no character is cut in two: -Pattern looks at ASCII alone.
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '',
        Justification = 'Sets fields of a hashtable in memory; changes nothing outside it.')]
    param([hashtable]$LineCount)
    if ($LineCount.GivenUp) { return }
    try {
        $file = [System.IO.File]::Open($LineCount.Path, [System.IO.FileMode]::Open, [System.IO.FileAccess]::Read, [System.IO.FileShare]::ReadWrite)
        try {
            $bytes = New-Object byte[] ($file.Length - $LineCount.Position)
            $file.Position = $LineCount.Position
            $bytesRead = $file.Read($bytes, 0, $bytes.Length)
        } finally {
            $file.Dispose()
        }
        $LineCount.Position += $bytesRead
        $lines = ($LineCount.LastLine + [System.Text.Encoding]::GetEncoding(28591).GetString($bytes, 0, $bytesRead)).Split("`n")
        $LineCount.LastLine = $lines[$lines.Length - 1]
        for ($i = 0; $i -lt $lines.Length - 1; $i++) {
            if ($LineCount.Pattern.IsMatch($lines[$i].TrimEnd("`r"))) { $LineCount.Count++ }
        }
    } catch {
        $LineCount.GivenUp = $true
    }
}

function Close-ToolRun {
    # Ends what Invoke-ToolProcess started: stops the tool where it still
    # runs, records its outcome, closes its console files and its Process
    # object, whichever there are, and writes its "Tool ended" line. Run
    # again after being cut short at any point, it does what was left.
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSAvoidUsingEmptyCatchBlock', '',
        Justification = 'What each meets is judged by the lines after it, or, of a console file or the Process object, is only that it was closed.')]
    param([hashtable]$Record, [System.Diagnostics.Process]$Process, [object[]]$Copies, [string]$StopCause, [object[]]$ConsoleFiles)
    if ($Record.Outcome -in @('not started', 'running')) {
        # .NET calls first, so that the outcome is kept however the step ends.
        # Whether a process was started is asked of the Process object, never
        # of a flag set after Start(), which a stop of the run could land
        # before. get_Id() throws where none was; the property Id would not:
        # PowerShell 5.1 gives $null for a property whose getter throws.
        $started = $true
        try { $null = $Process.get_Id() } catch { $started = $false }
        $stopped = $null -ne $Record.StopCause   # by a closing cut short
        if ($started -and -not $Process.HasExited) {
            $Record.StopCause = $StopCause
            try {
                $Process.Kill()
                $stopped = $true
            } catch [System.InvalidOperationException] {
                # it exited between the test and the kill: confirmed below
            } catch {
                $Record.Error = (@($Record.Error, (Get-ErrorMessage $_.Exception)) | Where-Object { $_ }) -join '; '
            }
            $null = $Process.WaitForExit($ToolStopConfirmMilliseconds)
        }
        if ($started -and -not $Process.HasExited) {
            $Record.Outcome = 'stop not confirmed'
        } elseif ($started) {
            $Record.ExitCode = $Process.ExitCode
            $Record.EndedUtc = $Process.ExitTime.ToUniversalTime()
            $Record.ConsoleComplete = $false
            if ($Copies.Count -eq 2) {
                try { $Record.ConsoleComplete = [System.Threading.Tasks.Task]::WaitAll([System.Threading.Tasks.Task[]]$Copies, $ToolStopConfirmMilliseconds) } catch [System.AggregateException] { }
            }
            # The outcome last: with it set, none of this is done again.
            if ($stopped) { $Record.Outcome = 'stopped' } else { $Record.StopCause = $null; $Record.Outcome = 'exited' }
        } elseif ($null -eq $Record.Error) {
            $Record.Error = $StopCause
        }
    }
    foreach ($resource in @($ConsoleFiles) + $Process) { try { $resource.Dispose() } catch { } }
    if ($Record.Outcome -eq 'not started') { $ending = '{0}: not started: {1}' -f $Record.Tool, $Record.Error } else { $ending = Format-ToolRunOutcome -Record $Record }
    # Written in one go, and not where a closing cut short had just written it.
    $ending = @(Format-FieldLine -Label 'Tool ended' -Value $ending) -join "`r`n"
    if (-not [System.IO.File]::ReadAllText($script:RunLogPath).EndsWith($ending + "`r`n", [StringComparison]::Ordinal)) { Write-RunLogLine $ending }
}

function Format-ToolRunOutcome {
    # The run log's line for how a tool process ended. Pure.
    param([hashtable]$Record)
    $line = '{0} (process {1}): {2}' -f $Record.Tool, $Record.ProcessId, $Record.Outcome
    if ($null -ne $Record.StopCause) { $line += ' by noctuary ({0})' -f $Record.StopCause }
    if ($null -ne $Record.ExitCode) { $line += '; exit code {0}' -f $Record.ExitCode }
    if ($null -ne $Record.EndedUtc) { $line += '; ended ' + (Format-UtcTime $Record.EndedUtc) }
    if ($Record.ConsoleComplete -eq $false) { $line += '; its console not copied whole' }
    if ($null -ne $Record.Error) { $line += '; ' + $Record.Error }
    return $line
}
