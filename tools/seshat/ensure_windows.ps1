# SPDX-License-Identifier: GPL-3.0-or-later
param([switch]$Offline, [switch]$Force, [switch]$TemporaryWorkspace)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'runtime_windows.ps1')
$root = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..\..'))
$runtime = Join-Path $root 'tools\runtimes\seshat'
if (-not $Force -and (Test-NotLightSeshatRuntime $runtime)) {
    Write-Host "Reusing smoke-tested Seshat: $runtime"
    return
}
if ($Offline) { throw 'Offline: Seshat runtime missing or failed recognition smoke test.' }
if (-not $TemporaryWorkspace -and $root -notmatch '[^\x21-\x7e]' -and $root -match '^[A-Za-z]:\\' -and $root.Length -lt 100) {
    # Existing developer location is already MSYS2-compatible. Keep its caches.
    $repair = @('-AcceptToolchainInstall')
    if ($Force -or (Test-Path -LiteralPath $runtime)) { $repair += '-Force' }
    & powershell.exe -NoProfile -NonInteractive -ExecutionPolicy Bypass -File (Join-Path $PSScriptRoot 'install_windows.ps1') @repair
    if ($LASTEXITCODE -ne 0) { throw 'Seshat local build failed. See tools/seshat/install-latest.log.' }
    if (-not (Test-NotLightSeshatRuntime $runtime)) { throw 'Installed Seshat failed independent Windows recognition smoke test.' }
    return
}
# MSYS2 officially requires a short ASCII real path (no spaces, no subst or
# symlinks). Build in a private temporary directory, then install the portable
# runtime into the actual package. Do not move or rename the user's package.
$workspace = $null
$parents = @([IO.Path]::GetPathRoot($root), $env:LOCALAPPDATA, $env:TEMP, $env:ProgramData)
foreach ($parent in $parents) {
    if (-not $parent -or $parent -match '[^\x21-\x7e]' -or $parent -notmatch '^[A-Za-z]:\\' -or $parent.Length -gt 65) { continue }
    if (-not (Test-Path -LiteralPath $parent -PathType Container)) { continue }
    try {
        if ((Get-Item -LiteralPath $parent -Force).Attributes -band [IO.FileAttributes]::ReparsePoint) { continue }
        $drive = [IO.DriveInfo]::new([IO.Path]::GetPathRoot($parent))
        if ($drive.DriveType -ne [IO.DriveType]::Fixed -or $drive.DriveFormat -ne 'NTFS' -or $drive.AvailableFreeSpace -lt 3GB) { continue }
        $candidate = Join-Path $parent ('nl-seshat-' + [Guid]::NewGuid().ToString('N').Substring(0,12))
        New-Item -ItemType Directory -Path $candidate -ErrorAction Stop | Out-Null
        $workspace = $candidate
        # Restrict this build directory to the current user, SYSTEM, administrators.
        $acl = Get-Acl -LiteralPath $workspace
        $acl.SetAccessRuleProtection($true,$false)
        foreach ($sid in @([Security.Principal.WindowsIdentity]::GetCurrent().User.Value,'S-1-5-18','S-1-5-32-544')) {
            $identity = [Security.Principal.SecurityIdentifier]::new($sid)
            $inherit = [Security.AccessControl.InheritanceFlags]::ContainerInherit -bor [Security.AccessControl.InheritanceFlags]::ObjectInherit
            $rule = [Security.AccessControl.FileSystemAccessRule]::new($identity, [Security.AccessControl.FileSystemRights]::FullControl, $inherit, [Security.AccessControl.PropagationFlags]::None, [Security.AccessControl.AccessControlType]::Allow)
            $acl.AddAccessRule($rule)
        }
        Set-Acl -LiteralPath $workspace -AclObject $acl
        break
    } catch {
        if ($workspace) { Remove-Item -LiteralPath $workspace -Recurse -Force -ErrorAction SilentlyContinue; $workspace = $null }
    }
}
if (-not $workspace) { throw 'No writable short ASCII NTFS build directory with 3 GiB free was found. Extract NotLight to a short path such as D:\NotLight and retry.' }
$stage = Join-Path (Split-Path -Parent $runtime) ('.seshat-stage-' + [Guid]::NewGuid().ToString('N'))
$backup = Join-Path (Split-Path -Parent $runtime) ('.seshat-backup-' + [Guid]::NewGuid().ToString('N'))
try {
    Write-Host "Preparing Seshat in temporary compiler workspace: $workspace"
    $scriptDir = Join-Path $workspace 'tools\seshat'
    New-Item -ItemType Directory -Path $scriptDir -Force | Out-Null
    $installer = Join-Path $scriptDir 'install_windows.ps1'
    Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'install_windows.ps1') -Destination $installer
    Push-Location -LiteralPath $workspace
    try {
        & powershell.exe -NoProfile -NonInteractive -ExecutionPolicy Bypass -File $installer -AcceptToolchainInstall
        if ($LASTEXITCODE -ne 0) { throw 'Seshat temporary workspace build failed.' }
    } finally { Pop-Location }
    $built = Join-Path $workspace 'tools\runtimes\seshat'
    New-Item -ItemType Directory -Path (Split-Path -Parent $runtime) -Force | Out-Null
    Copy-Item -LiteralPath $built -Destination $stage -Recurse -Force
    if (-not (Test-NotLightSeshatRuntime $stage)) { throw 'Seshat failed recognition in the final package path.' }
    if (Test-Path -LiteralPath $runtime) { Move-Item -LiteralPath $runtime -Destination $backup }
    try { Move-Item -LiteralPath $stage -Destination $runtime }
    catch { if (Test-Path -LiteralPath $backup) { Move-Item -LiteralPath $backup -Destination $runtime }; throw }
    if (Test-Path -LiteralPath $backup) { Remove-Item -LiteralPath $backup -Recurse -Force }
    Write-Host "Seshat is ready: $runtime"
} finally {
    $log = Join-Path $workspace 'tools\seshat\install-latest.log'
    if (Test-Path -LiteralPath $log) { Copy-Item -LiteralPath $log -Destination (Join-Path $PSScriptRoot 'install-latest.log') -Force -ErrorAction SilentlyContinue }
    if (Test-Path -LiteralPath $stage) { Remove-Item -LiteralPath $stage -Recurse -Force -ErrorAction SilentlyContinue }
    Remove-Item -LiteralPath $workspace -Recurse -Force -ErrorAction SilentlyContinue
}
