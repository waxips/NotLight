from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]


def read(path: str) -> str:
    return (ROOT / path).read_text(encoding="utf-8")


def function_block(source: str, signature: str) -> str:
    return source.split(signature, 1)[1].split("\n\nfunc ", 1)[0]


def test_layout_warmup_runs_on_real_frames_and_can_refresh_each_frame() -> None:
    warmup = read("scripts/ui/control_layout_warmup.gd")

    assert "const DEFAULT_FRAME_COUNT: int = 2" in warmup
    assert "tree.process_frame.connect(" in warmup
    assert "CONNECT_ONE_SHOT" in warmup
    assert "frame_callback: Callable" in warmup
    assert "frame_callback.call()" in warmup
    assert "call_deferred" not in warmup


def test_layout_refresh_invalidates_minimum_sizes_bottom_up_and_queues_containers() -> None:
    warmup = read("scripts/ui/control_layout_warmup.gd")
    refresh = function_block(warmup, "static func refresh_layout_tree(root: Node) -> void:")

    assert "for child: Node in root.get_children():" in refresh
    assert "ControlLayoutWarmup.refresh_layout_tree(child)" in refresh
    assert "control.update_minimum_size()" in refresh
    assert "container.queue_sort()" in refresh


def test_handwriting_shell_seeds_geometry_before_generated_content_and_warms_transparently() -> None:
    shell = read("scripts/ui/adaptive_modal_workspace_shell.gd")
    ready = function_block(shell, "func _ready() -> void:")
    present = function_block(shell, "func present() -> void:")
    stabilize = function_block(shell, "func _stabilize_pending_present_layout() -> void:")

    assert "_build_shell()" in ready
    assert ready.index("_build_shell()") < ready.index("_update_geometry()")
    assert "panel.visible = true" in present
    assert "panel.modulate.a = 0.0" in present
    assert "panel.visible = false" not in present
    assert "_stabilize_pending_present_layout" in present
    assert "ControlLayoutWarmup.refresh_layout_tree(panel)" in stabilize
    assert stabilize.count("_update_geometry()") >= 2


def test_latex_reference_is_layout_visible_but_user_invisible_until_first_layout_settles() -> None:
    panel = read("scripts/ui/formula_latex_reference_panel.gd")
    ready = function_block(panel, "func _ready() -> void:")
    prepare = function_block(panel, "func _prepare_open() -> void:")
    stabilize = function_block(panel, "func _stabilize_pending_open_layout() -> void:")

    assert "_apply_mode_layout()" in ready
    assert "visible = true" in prepare
    assert "modulate.a = 0.0" in prepare
    assert "\n\tvisible = false" not in prepare
    assert "ControlLayoutWarmup.refresh_layout_tree(self)" in stabilize
    assert stabilize.count("_apply_mode_layout()") >= 2
    assert "return visible or _open_pending" in panel


def test_formula_editor_settings_and_formula_paste_use_same_real_layout_warmup() -> None:
    editor = read("scripts/ui/formula_editor_panel.gd")
    settings = read("scripts/ui/settings_dialog.gd")
    paste = read("scripts/ui/possible_formula_paste_dialog.gd")

    for source, begin_signature, refresh_target in (
        (editor, "func _begin_editor_layout_warmup() -> void:", "self"),
        (settings, "func _begin_dialog_layout_warmup() -> void:", "_modal_panel"),
        (paste, "func _begin_dialog_layout_warmup() -> void:", "_card"),
    ):
        begin = function_block(source, begin_signature)
        assert "visible = true" in begin
        assert "modulate.a = 0.0" in begin
        assert "ControlLayoutWarmup.DEFAULT_FRAME_COUNT" in begin
        assert "visible = false" not in begin
        assert f"ControlLayoutWarmup.refresh_layout_tree({refresh_target})" in source

    assert 'call_deferred("_fit_card_to_viewport")' in paste


def test_all_target_geometries_remain_explicitly_viewport_bounded() -> None:
    shell = read("scripts/ui/adaptive_modal_workspace_shell.gd")
    editor = read("scripts/ui/formula_editor_panel.gd")
    settings = read("scripts/ui/settings_dialog.gd")
    paste = read("scripts/ui/possible_formula_paste_dialog.gd")
    companion = read("scripts/ui/companion_panel_layout.gd")

    assert "minf(size.y - VIEWPORT_MARGIN * 2.0, ratio_extent.y)" in shell
    assert "viewport_size.y - VIEWPORT_MARGIN * 2.0" in editor
    assert "size.y - 36.0" in settings
    assert "viewport_size.y - VIEWPORT_MARGIN * 2.0" in paste
    assert "minf(workspace_preferred.y, minf(available_height, ratio_height))" in companion


def test_godot_44_only_layout_api_is_used() -> None:
    warmup = read("scripts/ui/control_layout_warmup.gd")
    guarded = "\n".join(
        read(path)
        for path in (
            "scripts/ui/adaptive_modal_workspace_shell.gd",
            "scripts/ui/formula_latex_reference_panel.gd",
            "scripts/ui/formula_editor_panel.gd",
            "scripts/ui/settings_dialog.gd",
            "scripts/ui/possible_formula_paste_dialog.gd",
        )
    )

    # custom_maximum_size was added after Godot 4.4 and must not leak into this fix.
    assert "custom_maximum_size" not in warmup
    assert "custom_maximum_size" not in guarded
    assert "update_minimum_size()" in warmup
    assert "queue_sort()" in warmup
