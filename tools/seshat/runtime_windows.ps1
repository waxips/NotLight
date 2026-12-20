# SPDX-License-Identifier: GPL-3.0-or-later
# Shared readiness/recognition functions. No downloads or side effects on import.
function Test-NotLightSeshatFiles([string]$RuntimeRoot) {
    try {
        foreach ($name in @('seshat.exe','Config\CONFIG','SampleMathExps\exp.scgink','LICENSE','.NOTLIGHT_SESHAT_RUNTIME.json')) {
            $path = Join-Path $RuntimeRoot $name
            if (-not (Test-Path -LiteralPath $path -PathType Leaf) -or (Get-Item -LiteralPath $path).Length -eq 0) { return $false }
        }
        $info = Get-Content -LiteralPath (Join-Path $RuntimeRoot '.NOTLIGHT_SESHAT_RUNTIME.json') -Raw | ConvertFrom-Json
        if ($info.schema -ne 'notlight.seshat-local-runtime' -or $info.schema_version -ne 2 -or $info.requested_revision -ne '84c677cf3b916646ea122003236b5ca96039ff2a' -or $info.resolved_commit -ne '84c677cf3b916646ea122003236b5ca96039ff2a' -or $info.source_archive_sha256 -ne '08d0415aa4a9616e736689f566c7e54cecbe2628ab4541bcadebd0ee8e983f4e') { return $false }
        $count = 0
        foreach ($line in Get-Content -LiteralPath (Join-Path $RuntimeRoot 'Config\CONFIG')) {
            if ($line.TrimStart().StartsWith('#')) { continue }
            foreach ($match in [regex]::Matches($line, 'Config/[^\s]+')) {
                $path = Join-Path $RuntimeRoot $match.Value
                if (-not (Test-Path -LiteralPath $path -PathType Leaf) -or (Get-Item -LiteralPath $path).Length -eq 0) { return $false }
                $count++
            }
        }
        return ($count -gt 0)
    } catch { return $false }
}

function Invoke-NotLightSeshatRecognition([string]$RuntimeRoot, [string]$InputPath, [int]$TimeoutMs = 25000) {
    # Use relative ASCII resource/input paths and a Unicode-aware Windows process
    # working directory. Seshat's old fscanf-based parser cannot read spaces in
    # absolute CONFIG resource tokens; its narrow CRT also need not open Unicode paths.
    $RuntimeRoot = [IO.Path]::GetFullPath($RuntimeRoot)
    $fullInput = [IO.Path]::GetFullPath($InputPath)
    $relative = $null
    $prefix = $RuntimeRoot.TrimEnd([char[]]'\/') + [IO.Path]::DirectorySeparatorChar
    if ($fullInput.StartsWith($prefix, [StringComparison]::OrdinalIgnoreCase)) {
        $candidate = $fullInput.Substring($prefix.Length).Replace('\','/')
        if ($candidate -match '^[A-Za-z0-9_./-]+\.scgink$') { $relative = $candidate }
    }
    $inputCopy = $null
    if ($relative) { $inputName = $relative }
    else {
        $inputName = '.notlight-ink-' + [Guid]::NewGuid().ToString('N') + '.scgink'
        $inputCopy = Join-Path $RuntimeRoot $inputName
    }
    $process = New-Object System.Diagnostics.Process
    try {
        if ($inputCopy) { Copy-Item -LiteralPath $fullInput -Destination $inputCopy -ErrorAction Stop }
        $start = New-Object System.Diagnostics.ProcessStartInfo
        $start.FileName = Join-Path $RuntimeRoot 'seshat.exe'
        $start.WorkingDirectory = $RuntimeRoot
        $start.Arguments = '-c Config/CONFIG -i ' + $inputName
        $start.UseShellExecute = $false
        $start.CreateNoWindow = $true
        $start.RedirectStandardOutput = $true
        $start.RedirectStandardError = $true
        $process.StartInfo = $start
        if (-not $process.Start()) { throw 'Could not start Seshat.' }
        $stdout = $process.StandardOutput.ReadToEndAsync()
        $stderr = $process.StandardError.ReadToEndAsync()
        if (-not $process.WaitForExit($TimeoutMs)) { $process.Kill(); $process.WaitForExit(); throw 'Seshat recognition timed out.' }
        return [pscustomobject]@{ ExitCode = $process.ExitCode; Stdout = $stdout.Result; Stderr = $stderr.Result }
    } finally {
        $process.Dispose()
        if ($inputCopy) { Remove-Item -LiteralPath $inputCopy -Force -ErrorAction SilentlyContinue }
    }
}

function Test-NotLightSeshatRuntime([string]$RuntimeRoot) {
    if (-not (Test-NotLightSeshatFiles $RuntimeRoot)) { return $false }
    try {
        $result = Invoke-NotLightSeshatRecognition $RuntimeRoot (Join-Path $RuntimeRoot 'SampleMathExps\exp.scgink') 60000
        $last = @($result.Stdout -split '\r?\n' | Where-Object { $_.Trim() } | Select-Object -Last 1)
        $latex = ([string]($last -join '')) -replace '\s',''
        if ($result.ExitCode -eq 0 -and $latex -in @('(x+y)^{2}','(y+x)^{2}')) { return $true }
        Write-Warning "Seshat smoke failed (exit $($result.ExitCode)): $latex $($result.Stderr)"
    } catch { Write-Warning "Seshat smoke failed: $_" }
    return $false
}
