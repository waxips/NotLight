# SPDX-License-Identifier: GPL-3.0-or-later
# Shared Windows PowerShell 5.1-safe native process helpers for NotLight Formula OCR.
#
# IMPORTANT: Do not replace these helpers with PowerShell's native call operator for
# Python/Paddle processes. Windows PowerShell 5.1 can promote native stderr records to
# NativeCommandError under $ErrorActionPreference = "Stop", and its legacy argument
# marshalling can also damage quoted arguments. System.Diagnostics.Process keeps the
# child process boundary explicit: arguments are quoted once, stdout/stderr are handled
# as raw process streams, and success is determined only from Process.ExitCode.

Set-StrictMode -Version Latest

function ConvertTo-NotLightWindowsProcessArgument {
    param([AllowNull()][string]$Value)

    if ($null -eq $Value -or $Value.Length -eq 0) {
        return '""'
    }
    if ($Value -notmatch '[\s"]') {
        return $Value
    }

    # Quote according to the Windows C runtime / CommandLineToArgvW-compatible rules
    # used by CPython. Backslashes are doubled only when they precede a quote or the
    # closing quote. This keeps paths with spaces and trailing backslashes lossless.
    $builder = New-Object System.Text.StringBuilder
    [void]$builder.Append([char]34)
    $backslashCount = 0

    for ($index = 0; $index -lt $Value.Length; $index++) {
        $character = $Value[$index]
        if ([int][char]$character -eq 92) {
            $backslashCount += 1
            continue
        }
        if ([int][char]$character -eq 34) {
            for ($copy = 0; $copy -lt (($backslashCount * 2) + 1); $copy++) {
                [void]$builder.Append([char]92)
            }
            [void]$builder.Append([char]34)
            $backslashCount = 0
            continue
        }
        for ($copy = 0; $copy -lt $backslashCount; $copy++) {
            [void]$builder.Append([char]92)
        }
        $backslashCount = 0
        [void]$builder.Append($character)
    }

    for ($copy = 0; $copy -lt ($backslashCount * 2); $copy++) {
        [void]$builder.Append([char]92)
    }
    [void]$builder.Append([char]34)
    return $builder.ToString()
}


function ConvertTo-NotLightWindowsProcessArguments {
    param([Parameter(Mandatory = $true)][string[]]$Arguments)

    $quoted = @()
    foreach ($argument in $Arguments) {
        $quoted += (ConvertTo-NotLightWindowsProcessArgument -Value ([string]$argument))
    }
    return ($quoted -join ' ')
}


function New-NotLightProcessStartInfo {
    param(
        [Parameter(Mandatory = $true)][string]$Executable,
        [Parameter(Mandatory = $true)][string[]]$Arguments,
        [bool]$CaptureOutput = $false,
        [string]$WorkingDirectory = ''
    )

    if (-not (Test-Path -LiteralPath $Executable -PathType Leaf)) {
        throw "Native executable does not exist: $Executable"
    }

    $info = New-Object System.Diagnostics.ProcessStartInfo
    $info.FileName = [System.IO.Path]::GetFullPath($Executable)
    $info.Arguments = ConvertTo-NotLightWindowsProcessArguments -Arguments $Arguments
    $info.UseShellExecute = $false
    $info.CreateNoWindow = $false
    $info.RedirectStandardInput = $false
    $info.RedirectStandardOutput = $CaptureOutput
    $info.RedirectStandardError = $CaptureOutput
    if (-not [string]::IsNullOrWhiteSpace($WorkingDirectory)) {
        $info.WorkingDirectory = [System.IO.Path]::GetFullPath($WorkingDirectory)
    }
    return $info
}


function Invoke-NotLightNativeCaptured {
    param(
        [Parameter(Mandatory = $true)][string]$Executable,
        [Parameter(Mandatory = $true)][string[]]$Arguments,
        [string]$WorkingDirectory = ''
    )

    $process = New-Object System.Diagnostics.Process
    try {
        $process.StartInfo = New-NotLightProcessStartInfo -Executable $Executable -Arguments $Arguments -CaptureOutput $true -WorkingDirectory $WorkingDirectory
        if (-not $process.Start()) {
            throw "Failed to start native process: $Executable"
        }

        # Read both redirected streams asynchronously before waiting. Reading one stream
        # synchronously while the other fills its OS pipe can deadlock a verbose process.
        $stdoutTask = $process.StandardOutput.ReadToEndAsync()
        $stderrTask = $process.StandardError.ReadToEndAsync()
        $process.WaitForExit()
        $stdoutText = [string]$stdoutTask.Result
        $stderrText = [string]$stderrTask.Result
        $exitCode = [int]$process.ExitCode

        $stdoutLines = @()
        if (-not [string]::IsNullOrEmpty($stdoutText)) {
            $stdoutLines = @($stdoutText -split "`r?`n")
        }
        $stdoutNormalized = $stdoutText.TrimEnd([char[]]@([char]13, [char]10))
        $stderrNormalized = $stderrText.TrimEnd([char[]]@([char]13, [char]10))
        $combined = $stdoutNormalized
        if (-not [string]::IsNullOrWhiteSpace($stderrNormalized)) {
            if (-not [string]::IsNullOrWhiteSpace($combined)) {
                $combined += [Environment]::NewLine
            }
            $combined += $stderrNormalized
        }

        return [PSCustomObject]@{
            ExitCode = $exitCode
            Lines = $stdoutLines
            Stdout = $stdoutNormalized
            Stderr = $stderrNormalized
            Text = $combined
        }
    }
    finally {
        if ($null -ne $process) {
            $process.Dispose()
        }
    }
}


function Invoke-NotLightNativePassthrough {
    param(
        [Parameter(Mandatory = $true)][string]$Executable,
        [Parameter(Mandatory = $true)][string[]]$Arguments,
        [string]$WorkingDirectory = ''
    )

    $process = New-Object System.Diagnostics.Process
    try {
        # stdout/stderr are inherited directly by the child process. PowerShell never
        # parses them and therefore cannot turn normal native stderr into an exception.
        $process.StartInfo = New-NotLightProcessStartInfo -Executable $Executable -Arguments $Arguments -CaptureOutput $false -WorkingDirectory $WorkingDirectory
        if (-not $process.Start()) {
            throw "Failed to start native process: $Executable"
        }
        $process.WaitForExit()
        return [int]$process.ExitCode
    }
    finally {
        if ($null -ne $process) {
            $process.Dispose()
        }
    }
}
