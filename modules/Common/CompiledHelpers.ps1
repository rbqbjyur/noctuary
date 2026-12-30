# SPDX-License-Identifier: 0BSD
# Copyright (C) 2026 by outis
#
# Functions of noctuary, read by noctuary.ps1; not a script to run.

# The C# helpers (ADR 0007): C# 5 source, in-box assemblies only, each added
# only where a measurement showed PowerShell falls short. At the run's start
# every helper not already loaded in this PowerShell process from the same
# source is compiled, all in one Add-Type call, timed; a failure stops the
# run, and there is no PowerShell fallback.
#
# $CompiledHelpers: one row a source, added as a run starts
# (Add-CompiledHelper). ConsoleWindow's stands in noctuary.ps1, since a run
# needs it to end; the others are the files src\<Name>.cs (Read-SourceFile).
#   Name      - the class PowerShell asks for by it (Get-CompiledHelperType).
#   Namespace - of a file of src\: the one they share, which holds the SHA-256
#               of them all, so that they can use each other's classes and a type
#               already loaded is reused only for the same source; they are
#               compiled together or not at all. $null: one of its own, by
#               its Source alone.
#   Source    - C# 5: one namespace block named HELPER_NAMESPACE, which the
#               compile replaces with the hashed name, its using directives
#               inside the block, so that every source joins into one call.
$CompiledHelperNamespaceToken = 'HELPER_NAMESPACE'

function Add-CompiledHelper {
    # Adds rows to $CompiledHelpers.
    param([object[]]$Helpers)
    $script:CompiledHelpers += $Helpers
}

function Get-CompiledHelperNamespace {
    # The namespace of sources compiled together: Noctuary.Helpers.S<the
    # SHA-256 of them, one after another as the files hold them, lower-case
    # hex>. Pure.
    param([string[]]$Sources)
    $sha256 = [System.Security.Cryptography.SHA256]::Create()
    try {
        $digest = $sha256.ComputeHash([System.Text.Encoding]::UTF8.GetBytes(-join $Sources))
    } finally {
        $sha256.Dispose()
    }
    return 'Noctuary.Helpers.S' + (-join ($digest | ForEach-Object { $_.ToString('x2') }))
}

$CompiledHelperTypes = @{} # a class's name to its loaded type (Initialize-CompiledHelper)

function Initialize-CompiledHelper {
    # Compiles, in one Add-Type call, every helper given that is not loaded in
    # this process, each with all it shares a namespace with; puts the classes
    # their names give in $CompiledHelperTypes (a source may hold none of its
    # name, only what the others use); and returns one record a namespace:
    # Names, its helpers'; Namespace; Loaded (already loaded by an earlier run)
    # and Seconds (the one call's time, $null where it was loaded). A compile
    # that fails throws, naming the compiler's first error.
    param([object[]]$Helpers)
    $records = @()
    $sourcesToCompile = @()
    foreach ($helper in $Helpers) {
        $namespace = $helper['Namespace']
        if ($null -ne $namespace) {
            $together = @($CompiledHelpers | Where-Object { $_['Namespace'] -ceq $namespace })
        } else {
            $namespace = Get-CompiledHelperNamespace -Sources $helper['Source']
            $together = @($helper)
        }
        if (@($records | Where-Object { $_.Namespace -ceq $namespace }).Count -gt 0) { continue }
        $names = @($together | ForEach-Object { $_['Name'] })
        $loaded = @($names | Where-Object { $null -ne (($namespace + '.' + $_) -as [type]) }).Count -gt 0
        if (-not $loaded) { $sourcesToCompile += @($together | ForEach-Object { $_['Source'].Replace($CompiledHelperNamespaceToken, $namespace) }) }
        $records += @{ Names = $names; Namespace = $namespace; Loaded = $loaded; Seconds = $null }
    }
    if ($sourcesToCompile.Count -gt 0) {
        $stopwatch = [System.Diagnostics.Stopwatch]::StartNew()
        try {
            Add-Type -TypeDefinition ($sourcesToCompile -join "`n") -Language CSharp -ErrorAction Stop
        } catch {
            throw ("the compiled helpers could not be compiled:`n{0}" -f (Get-ErrorMessage $_.Exception))
        }
        $stopwatch.Stop()
    }
    foreach ($record in $records) {
        if (-not $record.Loaded) { $record.Seconds = $stopwatch.Elapsed.TotalSeconds }
        $found = 0
        foreach ($name in $record.Names) {
            $type = ($record.Namespace + '.' + $name) -as [type]
            if ($null -ne $type) { $CompiledHelperTypes[$name] = $type; $found++ }
        }
        if ($found -eq 0) { throw ("the compiled helpers were compiled, but these are not loaded:`n{0}" -f $record.Namespace) }
    }
    return ,$records
}

function Write-CompiledHelperRecord {
    # One run-log line a namespace: its helper, or how many files of src\,
    # compiled with the one call's time or already loaded in this process by
    # an earlier run; and its name, which holds the source's SHA-256.
    param([object[]]$Records)
    foreach ($record in $Records) {
        if ($record.Loaded) {
            $how = 'already loaded in this process, same source'
        } else {
            $how = 'compiled in one call, {0} s' -f
                $record.Seconds.ToString('0.000', [Globalization.CultureInfo]::InvariantCulture)
        }
        $what = $record.Names[0]
        if ($record.Names.Count -gt 1) { $what = '{0} files of src\' -f $record.Names.Count }
        Write-RunLogField 'Helper' ("{0}: {1}`n{2}" -f $what, $how, $record.Namespace)
    }
}

function Get-CompiledHelperType {
    # The loaded type of the helper of that name in $CompiledHelpers; throws
    # where it has not been compiled (Initialize-CompiledHelper).
    param([string]$Name)
    if (-not $CompiledHelperTypes.ContainsKey($Name)) { throw ('the compiled helper {0} is not loaded' -f $Name) }
    return $CompiledHelperTypes[$Name]
}

function Read-SourceFile {
    # The rows of $CompiledHelpers for the files of C# source the file list
    # names, in its order, all in one namespace (Get-CompiledHelperNamespace).
    param([string]$Folder)
    $helpers = @(foreach ($name in $FileList.Sha256Of.Keys) {
        if ($name -notlike 'src/*') { continue }
        try {
            @{ Name = $name.Substring(4, $name.Length - 7); Namespace = $null; Source = (Read-FileContent -Path (Join-Path $Folder $name) -Sha256 $FileList.Sha256Of[$name]).Text }
        } catch {
            throw ("a file of C# source cannot be used:`n{0}`nfile: {1}`nfolder: {2}`n{3}" -f (Get-ErrorMessage $_.Exception), $name, $Folder, $FilesBelongTogether)
        }
    })
    $namespace = Get-CompiledHelperNamespace -Sources @($helpers | ForEach-Object { $_['Source'] })
    foreach ($helper in $helpers) { $helper['Namespace'] = $namespace }
    return $helpers
}
