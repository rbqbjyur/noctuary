# SPDX-License-Identifier: 0BSD
# Copyright (C) 2026 by outis
#
# Functions of noctuary, read by noctuary.ps1; not a script to run.

# The C# helpers (ADR 0007): the classes of noctuary-helpers.dll, each added
# only where a measurement showed PowerShell falls short. The DLL is built
# from src\ (build\Build-Helpers.ps1), checked by noctuary.ps1 as every file
# that is loaded by its path, and loaded as a run starts; there is no
# PowerShell fallback.

$CompiledHelperTypes = @{} # a class's name to its type (Import-CompiledHelper)

function Import-CompiledHelper {
    # Loads the DLL by its path and puts its classes in $CompiledHelperTypes.
    # Returns whether an earlier run in this process had loaded it: .NET holds
    # one DLL of a name in a process, until PowerShell closes. Throws where
    # that one is not the file list's, by the SHA-256 the run that loaded it
    # left with the process.
    param([string]$Folder)
    $process = [System.AppDomain]::CurrentDomain
    $assemblyName = [System.IO.Path]::GetFileNameWithoutExtension($HelpersFileName)
    $loadedBefore = @($process.GetAssemblies() | Where-Object { $_.GetName().Name -ceq $assemblyName })
    if ($loadedBefore.Count -eq 0) {
        try {
            # Not Add-Type: .NET Framework refuses its way of loading a file from a
            # share outside the Local Intranet zone, such as one named by its
            # address. "Unsafe" is that check left out; noctuary.ps1 has already
            # checked the file against the file list, and for the internet mark.
            $types = [System.Reflection.Assembly]::UnsafeLoadFrom((Join-Path $Folder $HelpersFileName)).GetTypes()
        } catch {
            throw ("the helpers' DLL could not be loaded:`n{0}`nfile: {1}`nfolder: {2}" -f (Get-ErrorMessage $_.Exception), $HelpersFileName, $Folder)
        }
        $process.SetData($HelpersFileName, $FileList.Sha256Of[$HelpersFileName])
    } elseif ($process.GetData($HelpersFileName) -cne $FileList.Sha256Of[$HelpersFileName]) {
        throw ("this PowerShell has the helpers' DLL of another build loaded:`n{0}`nopen a new PowerShell window and run noctuary there" -f $loadedBefore[0].Location)
    } else {
        $types = $loadedBefore[0].GetTypes()
    }
    foreach ($type in $types) { if ($type.IsPublic) { $CompiledHelperTypes[$type.Name] = $type } }
    return ($loadedBefore.Count -gt 0)
}

function Get-CompiledHelperType {
    # The class of that name; throws where the DLL is not loaded or has none.
    param([string]$Name)
    if (-not $CompiledHelperTypes.ContainsKey($Name)) { throw ('the compiled helper {0} is not loaded' -f $Name) }
    return $CompiledHelperTypes[$Name]
}
