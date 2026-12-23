# SPDX-License-Identifier: 0BSD
# Copyright (C) 2026 by outis
#
# Functions of noctuary, read by noctuary.ps1; not a script to run.

# Change 1-command-line: the parameters given, the refusals of how the run
# was called, the input's path and the case indicator file checked, and the
# output parent chosen ("Command line and removed behaviours"; ADR 0003,
# 0008). A refusal is thrown, its cause starting with $RefusalPrefix: the
# run is STOPPED (exit 3) before its run folder exists, so the cause goes to
# the console alone.

function Read-CommandLine {
    # The step 'reading the command line'. Keeps the caller's
    # $PSDefaultParameterValues for the run log and clears it for the run;
    # keeps each common parameter given for the run log; refuses a call
    # noctuary does not take; keeps each parameter given in
    # $Run.Arguments and whether the run is a prompted one in $Run.Prompted;
    # checks that the input is there and reads the case indicator file. Where
    # the input leads is checked once the helpers are compiled
    # (Assert-InputLocation), the other parameters' values by the steps that
    # use them ($CommandLineParameters, CheckedBy).
    param([hashtable]$Run, [System.Collections.IDictionary]$BoundParameters)
    Write-ConsoleOpening   # before a prompted run's questions
    $callerDefaults = Get-CallerParameterDefault
    $Run.CallerParameterDefaults = @(Format-ParameterDefault -Defaults $callerDefaults)
    # A variable of the script's own scope hides the caller's from every
    # command the script calls, and leaves the caller's session as it was.
    $script:PSDefaultParameterValues = @{}

    # A common parameter, typed or bound by the caller's defaults, is taken
    # and changes nothing: MAIN sets the preference variables it would set.
    $Run.CommonParameters = @(Format-CommonParameter -Bound $BoundParameters -Parameters $CommandLineParameters)

    $refusals = @(Get-CommandLineRefusal -Given $BoundParameters -Parameters $CommandLineParameters)
    if ($refusals.Count -gt 0) { throw ($RefusalPrefix + ($refusals -join "`n")) }
    $Run.Arguments = ConvertTo-RunArgument -Given $BoundParameters -Parameters $CommandLineParameters
    $Run.Prompted = Test-PromptedRun -Arguments $Run.Arguments -Parameters $CommandLineParameters
    if ($Run.Prompted) {
        # It was given no value to check below.
        Read-PromptedRunInput -Run $Run
        return
    }

    if (-not $Run.Arguments.ContainsKey('InputPath')) {
        throw ("{0}-InputPath is needed:`na run given any other parameter never prompts" -f $RefusalPrefix)
    }
    $Run.InputFullPath = Resolve-InputPath -Text $Run.Arguments['InputPath']

    if ($Run.Arguments.ContainsKey('IndicatorPath')) {
        $indicatorFullPath = Resolve-GivenPath -ParameterName 'IndicatorPath' -Text $Run.Arguments['IndicatorPath']
        $read = Read-CaseIndicatorFile -Path $indicatorFullPath
        $Run.CaseIndicators = $read['Values']
        $Run.CaseIndicatorBytes = $read['Bytes']
    }
}

function Resolve-InputPath {
    # The input's full path from the text given for it, on the command line
    # or as an answer. Refuses one where nothing is.
    param([string]$Text)
    $inputFullPath = Resolve-GivenPath -ParameterName 'InputPath' -Text $Text
    if (-not (Test-Path -LiteralPath $inputFullPath)) {
        throw ("{0}-InputPath {1}:`nnothing there, or it cannot be reached" -f $RefusalPrefix, $inputFullPath)
    }
    return $inputFullPath
}

function Get-CallerParameterDefault {
    # The caller's $PSDefaultParameterValues, read before the script clears
    # it for the run; $null where the caller has none.
    $variable = Get-Variable -Name 'PSDefaultParameterValues' -ErrorAction SilentlyContinue
    if ($null -eq $variable) { return $null }
    return $variable.Value
}

function Format-ParameterDefault {
    # Each entry of a $PSDefaultParameterValues as "<key> = <value>", in
    # the order of the keys, for the run log.
    param([System.Collections.IDictionary]$Defaults)
    if ($null -eq $Defaults) { return }
    foreach ($key in ($Defaults.Keys | Sort-Object)) { '{0} = {1}' -f $key, $Defaults[$key] }
}

function Format-CommonParameter {
    # Each common parameter among -Bound (the parameters bound, name to
    # value), for the run log, in name order: -Name for a switch given,
    # -Name:$false for one given as off, else -Name 'value'. Every name
    # bound that is neither a row of -Parameters (rows as
    # $CommandLineParameters) nor the parameter that collects unknown
    # arguments is a common one: the param() block declares nothing else.
    # Pure, bar that parameter's name (CONFIG).
    param([System.Collections.IDictionary]$Bound, [object[]]$Parameters)
    $parameterNames = @($Parameters | ForEach-Object { $_['Name'] })
    foreach ($name in ($Bound.Keys | Sort-Object)) {
        if ($parameterNames -contains $name -or $name -eq $UnknownArgumentParameterName) { continue }
        $value = $Bound[$name]
        if ($value -is [System.Management.Automation.SwitchParameter]) {
            if ($value.IsPresent) { '-' + $name } else { '-{0}:$false' -f $name }
        } else {
            "-{0} '{1}'" -f $name, $value
        }
    }
}

function Get-CommandLineRefusal {
    # Why noctuary refuses a call, one reason a line; nothing where it takes
    # it. -Given: each parameter bound, name to value; a common parameter
    # among them is taken. -Parameters: rows as $CommandLineParameters.
    # Pure, bar the name of the parameter that collects unknown arguments
    # (CONFIG).
    param([System.Collections.IDictionary]$Given, [object[]]$Parameters)
    if ($Given.ContainsKey($UnknownArgumentParameterName)) {
        $quoted = @($Given[$UnknownArgumentParameterName] | ForEach-Object { "'{0}'" -f $_ })
        "arguments noctuary does not take:`n  {0}" -f ($quoted -join ' ')
    }
    $arguments = ConvertTo-RunArgument -Given $Given -Parameters $Parameters
    $noCsvGiven = @($Parameters | Where-Object { $_['Format'] -eq 'no-csv' -and $arguments.ContainsKey($_['Name']) })
    $otherFormats = @($Parameters | Where-Object { $_['Format'] -eq 'other-format' })
    $otherFormatsGiven = @($otherFormats | Where-Object { $arguments.ContainsKey($_['Name']) })
    if ($noCsvGiven.Count -gt 0 -and $otherFormatsGiven.Count -eq 0) {
        "-{0} without {1}:`n  the run would write no output" -f $noCsvGiven[0]['Name'],
            (@($otherFormats | ForEach-Object { '-' + $_['Name'] }) -join ' or ')
    }
}

function ConvertTo-RunArgument {
    # $Run.Arguments from the parameters given: each row of -Parameters
    # given, its name to its text ('text') or to $true ('switch'). A switch
    # given as off (-JsonLines:$false) is left out, as not given. Pure.
    param([System.Collections.IDictionary]$Given, [object[]]$Parameters)
    $arguments = @{}
    foreach ($parameter in $Parameters) {
        $name = $parameter['Name']
        if (-not $Given.ContainsKey($name)) { continue }
        if ($parameter['Value'] -eq 'switch') {
            if ([bool]$Given[$name]) { $arguments[$name] = $true }
        } else {
            $arguments[$name] = [string]$Given[$name]
        }
    }
    return $arguments
}

function Test-PromptedRun {
    # Whether a run is a prompted one: no parameter given bar those that
    # keep it prompted (-Parameters' Run). Pure.
    param([hashtable]$Arguments, [object[]]$Parameters)
    foreach ($parameter in $Parameters) {
        if ($Arguments.ContainsKey($parameter['Name']) -and $parameter['Run'] -ne 'keeps-prompted') { return $false }
    }
    return $true
}

function Resolve-GivenPath {
    # A path given on the command line as a full file-system path, resolved
    # by PowerShell against its current location, never as a wildcard.
    # Refuses text that is empty or no file-system path.
    param([string]$ParameterName, [string]$Text)
    if ([string]::IsNullOrWhiteSpace($Text)) {
        throw ('{0}-{1} was given no value' -f $RefusalPrefix, $ParameterName)
    }
    $provider = $null
    $drive = $null
    try {
        $fullPath = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($Text, [ref]$provider, [ref]$drive)
    } catch {
        throw ("{0}-{1} '{2}'`nis not a path: {3}" -f $RefusalPrefix, $ParameterName, $Text, (Get-ErrorMessage $_.Exception))
    }
    if ($provider.Name -ne 'FileSystem') {
        throw ("{0}-{1} '{2}'`nis not a file-system path" -f $RefusalPrefix, $ParameterName, $Text)
    }
    return $fullPath
}

function ConvertTo-ComparablePath {
    # A full path in the form Test-PathInside compares: backslashes, and no
    # separator at its end.
    param([string]$Path)
    return $Path.Replace('/', '\').TrimEnd('\')
}

function Get-FinalPath {
    # The final path of a file or folder that is there (the FinalPath
    # helper): \Device\<volume>\..., one text for one place, whatever
    # junction, link, short name, \\?\ form, drive mapping or share of this
    # machine -Path, a full path, goes through. Throws where it cannot be
    # read, and where it is a share of this machine that cannot be traced to
    # its folder. Another server's is \Device\Mup\<server>\<share>\...:
    # two names of one server give two (Get-OutputFinalPath).
    param([string]$Path)
    return (Get-CompiledHelperType -Name 'FinalPath')::Of((ConvertTo-ExtendedLengthPath $Path))
}

function Get-FinalPathToCreate {
    # The final path a folder has, or would have once made: that of the
    # nearest folder above it that is there, then the names not there yet,
    # which can lead nowhere else. Throws where nothing above is there, or
    # where one cannot be opened for any other reason.
    param([string]$Path)
    $notThere = @(2, 3)   # ERROR_FILE_NOT_FOUND, ERROR_PATH_NOT_FOUND
    $existing = $Path
    $finalPath = $null
    while ($null -eq $finalPath) {
        try {
            $finalPath = Get-FinalPath -Path $existing
        } catch {
            $cause = $_.Exception.GetBaseException()
            if ($cause -isnot [System.ComponentModel.Win32Exception] -or $notThere -notcontains $cause.NativeErrorCode) { throw }
            $above = [System.IO.Path]::GetDirectoryName($existing)
            if ([string]::IsNullOrEmpty($above)) { throw }
            $existing = $above
        }
    }
    $namesNotThere = $Path.Substring($existing.Length).Trim('\')
    if ($namesNotThere -eq '') { return $finalPath }
    return $finalPath.TrimEnd('\') + '\' + $namesNotThere
}

function Get-OutputFinalPath {
    # The final path of a folder to write to (Get-FinalPathToCreate), to
    # compare with -InputFinalPath, the input's (or $null). Where both are on
    # another server, whose folder can be reached by two names or shares, and
    # -Path or a folder above it is the input by its identity, it is given as
    # a place inside -InputFinalPath. Throws as Get-FinalPathToCreate does.
    param([string]$Path, [string]$InputFinalPath)
    $networkPrefix = '\Device\Mup\'
    $finalPath = Get-FinalPathToCreate -Path $Path
    foreach ($place in @($finalPath, $InputFinalPath)) {
        if (-not $place.StartsWith($networkPrefix, [StringComparison]::OrdinalIgnoreCase)) { return $finalPath }
    }
    $helper = Get-CompiledHelperType -Name 'FinalPath'
    $inputIdentity = $helper::IdentityOf('\\?\UNC\' + $InputFinalPath.Substring($networkPrefix.Length))
    if ($null -eq $inputIdentity) { return $finalPath }
    # A folder not there, or closed to this account, is not the input, which
    # was opened just above.
    $notTheInput = @(2, 3, 5)   # ERROR_FILE_NOT_FOUND, ERROR_PATH_NOT_FOUND, ERROR_ACCESS_DENIED
    $names = $finalPath.Substring($networkPrefix.Length).TrimEnd('\').Split('\')
    for ($count = $names.Count; $count -ge 2; $count--) {   # down to <server>\<share>
        try {
            $identity = $helper::IdentityOf('\\?\UNC\' + ($names[0..($count - 1)] -join '\'))
        } catch {
            $cause = $_.Exception.GetBaseException()
            if ($cause -isnot [System.ComponentModel.Win32Exception] -or $notTheInput -notcontains $cause.NativeErrorCode) { throw }
            continue
        }
        if ($identity -eq $inputIdentity) {
            $namesBelow = @($names | Select-Object -Skip $count)
            return ((@($InputFinalPath.TrimEnd('\')) + $namesBelow) -join '\')
        }
    }
    return $finalPath
}

function Test-PathInside {
    # Whether -Path is -Folder or inside it, both final paths (Get-FinalPath,
    # Get-OutputFinalPath), compared without regard to case. Pure.
    param([string]$Path, [string]$Folder)
    $comparablePath = ConvertTo-ComparablePath $Path
    $comparableFolder = ConvertTo-ComparablePath $Folder
    return ($comparablePath.Equals($comparableFolder, [StringComparison]::OrdinalIgnoreCase) -or
        $comparablePath.StartsWith($comparableFolder + '\', [StringComparison]::OrdinalIgnoreCase))
}

function Get-InputLocationRefusal {
    # Why an input is refused for where it leads: inside the analysis
    # machine's Windows folder, to its system volume's root, or somewhere
    # that cannot be read. $null where none of these. Every path full.
    param([string]$InputPath, [string]$WindowsFolder, [string]$SystemVolumeRoot)
    try {
        $inputFinalPath = Get-FinalPath -Path $InputPath
    } catch {
        return ("-InputPath {0}:`nwhere it leads could not be read:`n{1}" -f $InputPath, (Get-ErrorMessage $_.Exception))
    }
    if (Test-PathInside -Path $inputFinalPath -Folder (Get-FinalPath -Path $WindowsFolder)) {
        return ("-InputPath {0}`nis inside the Windows folder {1}" -f $InputPath, $WindowsFolder)
    }
    if ((ConvertTo-ComparablePath $inputFinalPath).Equals((ConvertTo-ComparablePath (Get-FinalPath -Path $SystemVolumeRoot)),
            [StringComparison]::OrdinalIgnoreCase)) {
        return ("-InputPath {0}`nis the system volume's root" -f $InputPath)
    }
    return $null
}

function Assert-InputLocation {
    # The step 'checking where the input leads': refuses an input inside
    # this machine's Windows folder, or its system volume's root. After the
    # helpers are compiled, which it needs.
    param([string]$InputPath)
    $refusal = Get-InputLocationRefusal -InputPath $InputPath -WindowsFolder ([Environment]::GetFolderPath('Windows')) `
        -SystemVolumeRoot ([System.IO.Path]::GetPathRoot([Environment]::SystemDirectory))
    if ($null -ne $refusal) { throw ($RefusalPrefix + $refusal) }
}

function Select-OutputParent {
    # The default output parent: the first of -Candidates (rows @{ Name;
    # Path; FinalPath; Problem }, in order; Path $null where the candidate
    # has no file-system folder; FinalPath $null, and Problem why, where it
    # could not be read) whose run folder would sit neither inside
    # -InputFolder (the input where it is a folder, else $null) nor inside
    # -WindowsFolder, both final paths. Returns @{ Path; Skipped }: Path
    # $null where none can be used; Skipped, "<name> <path>: <why>" for each
    # candidate passed over. Pure.
    param([object[]]$Candidates, [string]$InputFolder, [string]$WindowsFolder)
    $skipped = @()
    foreach ($candidate in $Candidates) {
        $path = $candidate['Path']
        if ([string]::IsNullOrEmpty($path)) {
            $skipped += ('{0}: not a file-system folder' -f $candidate['Name'])
        } elseif ($null -eq $candidate['FinalPath']) {
            $skipped += ("{0} {1}:`n  where it leads could not be read: {2}" -f $candidate['Name'], $path, $candidate['Problem'])
        } elseif (-not [string]::IsNullOrEmpty($InputFolder) -and (Test-PathInside -Path $candidate['FinalPath'] -Folder $InputFolder)) {
            $skipped += ("{0} {1}:`n  the run folder would sit inside the input" -f $candidate['Name'], $path)
        } elseif (Test-PathInside -Path $candidate['FinalPath'] -Folder $WindowsFolder) {
            $skipped += ("{0} {1}:`n  the run folder would sit inside the Windows folder" -f $candidate['Name'], $path)
        } else {
            return @{ Path = $path; Skipped = $skipped }
        }
    }
    return @{ Path = $null; Skipped = $skipped }
}

function Get-OutputParent {
    # The step 'choosing the output parent'. A given -OutputPath is used as
    # given, created where it does not exist, and refused where its run
    # folder would sit inside the input (by their final paths, read before
    # anything is created), where it is a file or where it cannot be
    # created. Otherwise the default: the current directory, the
    # script's folder, then %TEMP%, by Select-OutputParent, each skipped
    # one kept in $Run.OutputParentsSkipped. A folder that cannot be written
    # stops the run when the run folder is created in it.
    param([hashtable]$Run)
    $inputFolder = $null
    if (Test-Path -LiteralPath $Run.InputFullPath -PathType Container) { $inputFolder = Get-FinalPath -Path $Run.InputFullPath }
    if ($Run.Arguments.ContainsKey('OutputPath')) {
        $givenPath = Resolve-GivenPath -ParameterName 'OutputPath' -Text $Run.Arguments['OutputPath']
        try {
            # Normalised once (a trailing dot or space goes), so that the
            # path checked is the path used.
            $outputParent = [System.IO.Path]::GetFullPath($givenPath)
            $outputFinalPath = Get-OutputFinalPath -Path $outputParent -InputFinalPath $inputFolder
        } catch {
            throw ("{0}-OutputPath {1}:`nwhere it leads could not be read:`n{2}" -f $RefusalPrefix, $givenPath, (Get-ErrorMessage $_.Exception))
        }
        if ($null -ne $inputFolder -and (Test-PathInside -Path $outputFinalPath -Folder $inputFolder)) {
            throw ("{0}-OutputPath {1}:`nthe run folder would sit inside the input" -f $RefusalPrefix, $outputParent)
        }
        if (Test-Path -LiteralPath $outputParent -PathType Leaf) {
            throw ("{0}-OutputPath {1}`nis a file" -f $RefusalPrefix, $outputParent)
        }
        if (-not (Test-Path -LiteralPath $outputParent -PathType Container)) {
            try {
                $null = [System.IO.Directory]::CreateDirectory($outputParent)
            } catch {
                throw ("{0}-OutputPath {1}`ncannot be created:`n{2}" -f $RefusalPrefix, $outputParent, (Get-ErrorMessage $_.Exception))
            }
        }
        return $outputParent
    }
    $location = Get-Location
    $currentDirectory = $null
    if ($location.Provider.Name -eq 'FileSystem') { $currentDirectory = [System.IO.Path]::GetFullPath($location.ProviderPath) }
    $temporaryFolder = $null
    if (-not [string]::IsNullOrEmpty($env:TEMP)) { $temporaryFolder = [System.IO.Path]::GetFullPath($env:TEMP) }
    $candidates = @(
        @{ Name = 'the current directory'; Path = $currentDirectory }
        @{ Name = 'the script''s folder'; Path = [System.IO.Path]::GetDirectoryName($Run.ScriptPath) }
        @{ Name = '%TEMP%'; Path = $temporaryFolder }
    )
    foreach ($candidate in $candidates) {
        $candidate['FinalPath'] = $null
        if ([string]::IsNullOrEmpty($candidate['Path'])) { continue }
        try {
            $candidate['FinalPath'] = Get-OutputFinalPath -Path $candidate['Path'] -InputFinalPath $inputFolder
        } catch {
            $candidate['Problem'] = Get-ErrorMessage $_.Exception
        }
    }
    $choice = Select-OutputParent -Candidates $candidates -InputFolder $inputFolder `
        -WindowsFolder (Get-FinalPath -Path ([Environment]::GetFolderPath('Windows')))
    $Run.OutputParentsSkipped = @($choice['Skipped'])
    if ($null -eq $choice['Path']) {
        throw ((@('{0}no output parent can be used; give -OutputPath:' -f $RefusalPrefix) + $choice['Skipped']) -join "`n")
    }
    return $choice['Path']
}

function Read-CaseIndicatorFile {
    # The case indicators in the file -IndicatorPath names (ADR 0008), and
    # the bytes they were read from, for the run folder's copy: @{ Values;
    # Bytes }. Refuses a file that is not there, cannot be read, is not UTF-8
    # or holds a line with a control character.
    param([string]$Path)
    if (-not (Test-Path -LiteralPath $Path -PathType Leaf)) {
        throw ("{0}-IndicatorPath {1}:`nno such file" -f $RefusalPrefix, $Path)
    }
    # Strict: a byte sequence that is not UTF-8 throws, never becomes U+FFFD.
    $strictUtf8 = New-Object System.Text.UTF8Encoding -ArgumentList $false, $true
    try {
        $bytes = [System.IO.File]::ReadAllBytes($Path)
        $text = $strictUtf8.GetString($bytes)
    } catch [System.Text.DecoderFallbackException] {
        # Each line decoded alone, up to the first that fails: in UTF-8 the byte
        # 0A is never part of another character, and ISO 8859-1 has a character
        # a byte. Not by the exception's Index, which .NET Framework gives as
        # the bytes' place less their number.
        $byteAsCharacter = [System.Text.Encoding]::GetEncoding(28591)
        $lineNumber = 0
        foreach ($line in $byteAsCharacter.GetString($bytes).Split([char]10)) {
            $lineNumber++
            try { $null = $strictUtf8.GetString($byteAsCharacter.GetBytes($line)) } catch { $notUtf8 = $_.Exception.GetBaseException(); break }
        }
        throw ("{0}-IndicatorPath {1}`ncannot be read as UTF-8:`nline {2} holds the bytes {3}" -f
            $RefusalPrefix, $Path, $lineNumber, [BitConverter]::ToString($notUtf8.BytesUnknown).Replace('-', ' '))
    } catch {
        throw ("{0}-IndicatorPath {1}`ncannot be read as UTF-8:`n{2}" -f $RefusalPrefix, $Path, (Get-ErrorMessage $_.Exception))
    }
    $indicators = ConvertFrom-CaseIndicatorText -Text $text
    $problems = @($indicators['Problems'])
    if ($problems.Count -gt 0) {
        $shown = @($problems | Select-Object -First $CaseIndicatorProblemsShown)
        if ($problems.Count -gt $shown.Count) { $shown += ('and {0} more lines' -f ($problems.Count - $shown.Count)) }
        throw ((@('{0}-IndicatorPath {1}:' -f $RefusalPrefix, $Path) + $shown) -join "`n")
    }
    return @{ Values = $indicators['Values']; Bytes = $bytes }
}

function ConvertFrom-CaseIndicatorText {
    # The case indicators in a case indicator file's text (ADR 0008): one
    # literal value per line, lines ending CRLF or LF, a leading BOM not
    # part of the first; blank lines and lines starting # skipped. Returns
    # @{ Values; Problems }: Problems names each line holding a control
    # character (a tab or a lone CR among them) by its number and the
    # character's code. Pure.
    param([string]$Text)
    if ($Text.Length -gt 0 -and $Text[0] -eq [char]0xFEFF) { $Text = $Text.Substring(1) }
    # Lists, and no pipeline a line: a file can hold tens of thousands.
    $values = [System.Collections.Generic.List[string]]::new()
    $problems = [System.Collections.Generic.List[string]]::new()
    # What [char]::IsControl takes.
    $controlCharacters = [char[]]@(@(0..31) + @(127..159))
    $lineNumber = 0
    foreach ($line in ($Text -split '\r?\n')) {
        $lineNumber++
        $at = $line.IndexOfAny($controlCharacters)
        if ($at -ge 0) {
            $problems.Add(('line {0} holds the control character U+{1:X4}' -f $lineNumber, [int]$line[$at]))
        } elseif (-not [string]::IsNullOrWhiteSpace($line) -and -not $line.StartsWith('#', [StringComparison]::Ordinal)) {
            $values.Add($line)
        }
    }
    return @{ Values = $values.ToArray(); Problems = $problems.ToArray() }
}
