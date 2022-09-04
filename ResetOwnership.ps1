#Requires -RunAsAdministrator
<#
.SYNOPSIS
    Takes ownership of all files and folders under a target path and grants
    BUILTIN\Administrators full control.

.PARAMETER Target
    Root path to process. Defaults to "S:\".

.PARAMETER LogPath
    Optional path to write a log file. If omitted, logs go to the console only.

.PARAMETER WhatIf
    Show what would be changed without making any modifications.

.EXAMPLE
    .\Set-AdminOwnership.ps1 -Target "D:\SharedData" -LogPath "C:\Logs\acl-fix.log"
#>
[CmdletBinding(SupportsShouldProcess)]
param (
    [string] $Target  = 'S:\',
    [string] $LogPath = ''
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Continue'   # keep going on non-terminating errors

#region Logging helper
function Write-Log {
    param([string]$Message, [ValidateSet('INFO','WARN','ERROR')] [string]$Level = 'INFO')
    $line = "[{0}] [{1}] {2}" -f (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'), $Level, $Message
    switch ($Level) {
        'WARN'  { Write-Warning $Message }
        'ERROR' { Write-Error   $Message }
        default { Write-Host    $line }
    }
    if ($LogPath) { $line | Out-File -FilePath $LogPath -Append -Encoding UTF8 }
}
#endregion

#region Privilege elevation via P/Invoke
$privilegeCode = @"
using System;
using System.Runtime.InteropServices;

public class TokenManipulator {
    [DllImport("advapi32.dll", ExactSpelling = true, SetLastError = true)]
    internal static extern bool AdjustTokenPrivileges(
        IntPtr htok, bool disall, ref TokPriv1Luid newst, int len, IntPtr prev, IntPtr relen);

    [DllImport("kernel32.dll", ExactSpelling = true)]
    internal static extern IntPtr GetCurrentProcess();

    [DllImport("advapi32.dll", ExactSpelling = true, SetLastError = true)]
    internal static extern bool OpenProcessToken(IntPtr h, int acc, ref IntPtr phtok);

    [DllImport("advapi32.dll", SetLastError = true)]
    internal static extern bool LookupPrivilegeValue(string host, string name, ref long pluid);

    [StructLayout(LayoutKind.Sequential, Pack = 1)]
    internal struct TokPriv1Luid {
        public int  Count;
        public long Luid;
        public int  Attr;
    }

    private const int SE_PRIVILEGE_DISABLED = 0x00000000;
    private const int SE_PRIVILEGE_ENABLED  = 0x00000002;
    private const int TOKEN_QUERY            = 0x00000008;
    private const int TOKEN_ADJUST_PRIVILEGES = 0x00000020;

    private static bool SetPrivilege(string privilege, int attribute) {
        TokPriv1Luid tp;
        IntPtr htok  = IntPtr.Zero;
        IntPtr hproc = GetCurrentProcess();
        OpenProcessToken(hproc, TOKEN_ADJUST_PRIVILEGES | TOKEN_QUERY, ref htok);
        tp.Count = 1; tp.Luid = 0; tp.Attr = attribute;
        LookupPrivilegeValue(null, privilege, ref tp.Luid);
        return AdjustTokenPrivileges(htok, false, ref tp, 0, IntPtr.Zero, IntPtr.Zero);
    }

    public static bool AddPrivilege(string privilege)    => SetPrivilege(privilege, SE_PRIVILEGE_ENABLED);
    public static bool RemovePrivilege(string privilege) => SetPrivilege(privilege, SE_PRIVILEGE_DISABLED);
}
"@

# Only compile if not already loaded (safe to re-run in the same session)
if (-not ([System.Management.Automation.PSTypeName]'TokenManipulator').Type) {
    Add-Type $privilegeCode
}

Write-Log "Enabling required privileges..."
[void][TokenManipulator]::AddPrivilege("SeRestorePrivilege")
[void][TokenManipulator]::AddPrivilege("SeBackupPrivilege")
[void][TokenManipulator]::AddPrivilege("SeTakeOwnershipPrivilege")
#endregion

#region Build ACL objects in memory — no temp files needed
$builtinAdmins = [System.Security.Principal.NTAccount]'BUILTIN\Administrators'

# Folder ACL: Administrators owner + FullControl, inherited by children
$folderAcl = New-Object System.Security.AccessControl.DirectorySecurity
$folderAcl.SetOwner($builtinAdmins)
$folderAcl.SetAccessRule(
    (New-Object System.Security.AccessControl.FileSystemAccessRule(
        $builtinAdmins,
        [System.Security.AccessControl.FileSystemRights]::FullControl,
        ([System.Security.AccessControl.InheritanceFlags]::ContainerInherit -bor
         [System.Security.AccessControl.InheritanceFlags]::ObjectInherit),
        [System.Security.AccessControl.PropagationFlags]::None,
        [System.Security.AccessControl.AccessControlType]::Allow
    ))
)

# File ACL: Administrators owner + FullControl (no inheritance flags on files)
$fileAcl = New-Object System.Security.AccessControl.FileSecurity
$fileAcl.SetOwner($builtinAdmins)
$fileAcl.SetAccessRule(
    (New-Object System.Security.AccessControl.FileSystemAccessRule(
        $builtinAdmins,
        [System.Security.AccessControl.FileSystemRights]::FullControl,
        [System.Security.AccessControl.AccessControlType]::Allow
    ))
)
#endregion

#region Validate target
if (-not (Test-Path -LiteralPath $Target)) {
    Write-Log "Target path '$Target' does not exist. Aborting." -Level ERROR
    exit 1
}
#endregion

#region Helper: apply ACL to a single item
function Set-AdminAcl {
    param(
        [System.IO.FileSystemInfo] $Item,
        [System.Security.AccessControl.FileSystemSecurity] $Acl
    )
    try {
        if ($PSCmdlet.ShouldProcess($Item.FullName, 'Set owner + FullControl for Administrators')) {
            $Item.SetAccessControl($Acl)
        }
    }
    catch {
        Write-Log "FAILED: $($Item.FullName) — $_" -Level WARN
    }
}
#endregion

#region Process root folder itself
Write-Log "Processing root: $Target"
$rootInfo = Get-Item -LiteralPath $Target -Force
Set-AdminAcl -Item $rootInfo -Acl $folderAcl
#endregion

#region Enumerate all children (hidden + system items included via -Force)
Write-Log "Enumerating children of $Target ..."
$allItems = Get-ChildItem -LiteralPath $Target -Recurse -Force -ErrorAction SilentlyContinue

$folders = $allItems | Where-Object { $_.PSIsContainer }
$files   = $allItems | Where-Object { -not $_.PSIsContainer }

Write-Log "Found $($folders.Count) folder(s) and $($files.Count) file(s)."
#endregion

#region Process folders
$i = 0
foreach ($folder in $folders) {
    $i++
    Write-Progress -Activity "Resetting folder ACLs" `
                   -Status "$i / $($folders.Count): $($folder.Name)" `
                   -PercentComplete ([int](($i / [Math]::Max($folders.Count,1)) * 100))
    Set-AdminAcl -Item $folder -Acl $folderAcl
}
Write-Progress -Activity "Resetting folder ACLs" -Completed
#endregion

#region Process files
$i = 0
foreach ($file in $files) {
    $i++
    Write-Progress -Activity "Resetting file ACLs" `
                   -Status "$i / $($files.Count): $($file.Name)" `
                   -PercentComplete ([int](($i / [Math]::Max($files.Count,1)) * 100))
    Set-AdminAcl -Item $file -Acl $fileAcl
}
Write-Progress -Activity "Resetting file ACLs" -Completed
#endregion

Write-Log "Done. Processed $($folders.Count) folder(s) and $($files.Count) file(s) under '$Target'."