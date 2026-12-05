from pathlib import Path
import json

ROOT = Path(__file__).resolve().parents[1]


def read(path: str) -> str:
    return (ROOT / path).read_text(encoding="utf-8")


def test_seshat_windows_setup_is_explicit_source_build_with_provenance() -> None:
    script = read("tools/seshat/install_windows.ps1")
    launcher = read("INSTALL_SESHAT_WINDOWS.bat")
    docs = read("tools/seshat/README.md")

    assert "https://api.github.com/repos/falvaro/seshat/commits/$Revision" in script
    assert "https://github.com/falvaro/seshat/archive/$resolvedRevision.zip" in script
    assert "source_archive_sha256" in script
    assert "resolved_commit" in script
    assert ".NOTLIGHT_SESHAT_RUNTIME.json" in script
    assert "mingw-w64-ucrt-x86_64-gcc" in script
    assert "mingw-w64-ucrt-x86_64-boost" not in script
    assert "boost_1_54_0.tar.bz2" in script
    assert "archives.boost.io/release/1.54.0" in script
    assert "mingw-w64-ucrt-x86_64-xerces-c" not in script
    assert "Convert-SeshatSourceToNotLightScgInkOnly" in script
    assert 'LINK="-lm"' in script
    assert "./seshat.exe -c Config/CONFIG -i SampleMathExps/exp.scgink" in script
    assert 'Join-Path $ProjectRoot "tools\\runtimes\\seshat"' in script
    assert 'Join-Path $ProjectRoot "tools\\toolchains\\msys64"' in script
    assert "https://api.github.com/repos/msys2/msys2-installer/releases?per_page=20" in script
    assert "https://api.github.com/repos/msys2/msys2-installer/releases/latest" not in script
    assert "nightly_x86_64" in script
    assert "^msys2-base-x86_64-\\d{8}\\.sfx\\.exe$" in script
    assert "https://repo.msys2.org/distrib/x86_64/" in script
    assert "https://repo.msys2.org/distrib/msys2-x86_64-latest.sfx.exe" in script
    assert "published-sha256-verified" in script
    assert 'Join-Path $Root "msys2_shell.cmd"' in script
    assert "Initialize-MsysWindowsEtc" in script
    assert 'System32\\drivers\\etc' in script
    assert '@("hosts", "protocol", "services", "networks")' in script
    assert '@("-defterm", "-no-start", "-ucrt64", $scriptPosixPath)' in script
    assert '$env:MSYSTEM = "UCRT64"' in script
    assert '$env:CHERE_INVOKING = "yes"' in script
    assert 'Invoke-Native $bash @("-lc"' not in script
    assert "-KeepToolchain" in script
    assert "Removing the MSYS2 build toolchain after the successful smoke-tested build" in script
    assert "Recommended free space during the one-time build: about 3 GB" in script
    assert "function Update-Msys2System" in script
    assert "pacman --noconfirm -Syuu" in script
    assert 'Get-Command "winget.exe"' not in script
    assert '"install", "--id", "MSYS2.MSYS2"' not in script
    assert "C:\\Users\\Public" not in script
    assert "install_windows.ps1" in launcher
    assert "tools\\runtimes\\seshat" in launcher
    assert "tools\\toolchains\\msys64" in launcher
    assert "explicit install-time network action" in docs
    assert "project-local" in docs


def test_handwriting_runtime_stays_network_free_even_with_separate_setup_script() -> None:
    runtime_files = [
        "scripts/handwriting/seshat_handwritten_math_provider.gd",
        "scripts/handwriting/seshat_runtime_config.gd",
        "scripts/handwriting/handwritten_formula_overlay.gd",
    ]
    runtime = "\n".join(read(path).lower() for path in runtime_files)
    for forbidden in ("httprequest", "github.com", "invoke-webrequest", "winget", "pacman"):
        assert forbidden not in runtime


def test_handwriting_uses_existing_pen_edit_glyph_not_pan_hand_glyph() -> None:
    actions = {item["id"]: item for item in json.loads(read("config/pie/actions.json"))["actions"]}
    formula_editor = read("scripts/ui/formula_editor_panel.gd")
    board = read("scripts/ui/board_screen.gd")

    assert actions["board.create_handwritten_formula"]["icon"] == "res://assets/icons/edit.svg"
    assert 'handwriting_button.icon = load("res://assets/icons/edit.svg")' in formula_editor
    # The Board pan tool intentionally remains a hand; only handwriting changes glyph.
    assert '_hand_button.icon = load("res://assets/icons/hand.svg")' in board


def test_spatial_move_warps_pointer_to_selected_object_and_uses_viewport_coordinates() -> None:
    board_view = read("scripts/board/native_board_view.gd")
    overlay = read("scripts/ui/board_spatial_move_overlay.gd")
    board_screen = read("scripts/ui/board_screen.gd")

    spatial = board_view.split("func begin_spatial_move", 1)[1].split("func update_spatial_move_pointer", 1)[0]
    assert "_runtime.selection.primary_id" in spatial
    assert "get_entity_bounds(primary_id).get_center()" in spatial
    assert "get_global_transform_with_canvas() * local_screen" in spatial
    assert "viewport.warp_mouse(viewport_position)" in spatial
    assert "get_global_transform_with_canvas() * local_position" in overlay
    assert "make_canvas_position_local(viewport_position)" in board_screen


def test_spatial_move_owns_space_for_binary_commit_cancel_pie() -> None:
    board_screen = read("scripts/ui/board_screen.gd")
    overlay = read("scripts/ui/board_spatial_move_overlay.gd")
    primitive = read("scripts/interaction/gesture_decision_pie.gd")

    availability = board_screen.split("func is_global_interaction_available", 1)[1].split("func build_interaction_context", 1)[0]
    assert "_board_spatial_move_overlay.is_open()" in availability
    assert "return false" in availability
    assert "GestureDecisionPie.new()" in overlay
    assert "_decision_pie.handle_input(event)" in overlay
    assert "matches_decision_trigger" in primitive
    assert "Choice.CONFIRM" in primitive and "Choice.CANCEL" in primitive
