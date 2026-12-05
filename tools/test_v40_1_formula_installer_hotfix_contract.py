from __future__ import annotations

from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]


def read(path: str) -> str:
    return (ROOT / path).read_text(encoding="utf-8")


def test_huggingface_model_url_does_not_create_name_question_download_variable() -> None:
    downloader = read("tools/paddle_formula/windows/DOWNLOAD_MODEL.ps1")
    assert 'Set-StrictMode -Version Latest' in downloader
    assert '$name?download' not in downloader
    assert (
        '$url = "https://huggingface.co/PaddlePaddle/{0}/resolve/{1}/{2}?download=true" '
        '-f $modelName, $revision, $name'
    ) in downloader


def test_model_downloader_retries_transient_network_failures_atomically() -> None:
    downloader = read("tools/paddle_formula/windows/DOWNLOAD_MODEL.ps1")
    assert "function Invoke-VerifiedDownload" in downloader
    assert '$part = $Destination + ".part"' in downloader
    assert "for ($attempt = 1; $attempt -le $Attempts; $attempt++)" in downloader
    assert "Move-Item -Force -LiteralPath $part -Destination $Destination" in downloader
    assert "Remove-Item -LiteralPath $part -Force -ErrorAction SilentlyContinue" in downloader


def test_model_downloader_supports_windows_powershell_tls12() -> None:
    downloader = read("tools/paddle_formula/windows/DOWNLOAD_MODEL.ps1")
    assert "$PSVersionTable.PSVersion.Major -lt 6" in downloader
    assert "[Net.SecurityProtocolType]::Tls12" in downloader
