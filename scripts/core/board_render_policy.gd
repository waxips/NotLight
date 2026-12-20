# SPDX-License-Identifier: GPL-3.0-or-later
class_name BoardRenderPolicy
extends RefCounted

enum LodLevel {
	FULL,
	MEDIUM,
	LOW,
	PLACEHOLDER,
}

enum ConnectorQuality {
	ECO,
	BALANCED,
	HIGH,
	ULTRA,
}

const DEFAULT_WORLD_MARGIN: float = 240.0
const LOD_HYSTERESIS_RATIO: float = 0.08

var world_margin: float = DEFAULT_WORLD_MARGIN
# Overscan scales the existing per-category world-space margins.
var overscan_scale: float = 1.65
var view_refresh_delay: float = 0.10
var moving_rebuilds_per_frame: int = 1
var moving_render_budget_usec: int = 1800
var idle_render_budget_usec: int = 5200
var coverage_retention_ratio: float = 2.2
var max_visible_text_blocks: int = 12000
var max_visible_text_previews: int = 2400
var max_visible_connectors: int = 4000
var max_visible_connector_segments: int = 120000
var max_text_lines_per_block: int = 14
var max_visible_images: int = 1200
var max_visible_videos: int = 240
var max_visible_audios: int = 480
var max_visible_pdf_pages: int = 300
var max_visible_formulas: int = 1200
var max_visible_note_portals: int = 2400
var max_visible_stroke_segments: int = 160000
# Drawing quality is intentionally independent from object count. It controls
# how densely pointer samples are retained and how much spray detail is built.
var stroke_lod_full_zoom: float = 0.96
var stroke_lod_medium_zoom: float = 0.48
var stroke_lod_low_zoom: float = 0.18
var stroke_lod_detail: float = 1.0
var stroke_smoothing_steps: int = 3
var stroke_input_spacing_scale: float = 1.0
var spray_density: float = 0.85
var max_spray_particles_per_stroke: int = 1400
var spray_preview_particles: int = 110
var max_rebuilds_per_frame: int = 5
var max_image_uploads_per_frame: int = 3
var max_pdf_uploads_per_frame: int = 2
var max_texture_memory_mb: int = 512
# Text has an independent semantic LOD curve. This lets users keep text readable
# farther out without forcing every other board primitive into the same LOD.
var text_lod_full_zoom: float = 0.70
var text_lod_medium_zoom: float = 0.28
var text_lod_low_zoom: float = 0.10
# Connector quality is independent from connector count. HIGH/ULTRA enable a
# connected-polyline near-field path where joins and arrowheads remain crisp.
var connector_quality: ConnectorQuality = ConnectorQuality.HIGH
var connector_closeup_zoom: float = 1.35
var connector_curve_pixel_step: float = 5.0


func lod_for_zoom(zoom: float) -> LodLevel:
	return _lod_for_thresholds(zoom, 0.70, 0.28, 0.10)


func lod_for_zoom_hysteretic(zoom: float, previous_lod: int) -> LodLevel:
	return _lod_for_thresholds_hysteretic(zoom, previous_lod, 0.70, 0.28, 0.10)


func stroke_lod_for_zoom_hysteretic(zoom: float, previous_lod: int) -> LodLevel:
	return _lod_for_thresholds_hysteretic(zoom, previous_lod, stroke_lod_full_zoom, stroke_lod_medium_zoom, stroke_lod_low_zoom)


func text_lod_for_zoom(zoom: float) -> LodLevel:
	return _lod_for_thresholds(zoom, text_lod_full_zoom, text_lod_medium_zoom, text_lod_low_zoom)


func text_lod_for_zoom_hysteretic(zoom: float, previous_lod: int) -> LodLevel:
	return _lod_for_thresholds_hysteretic(
		zoom,
		previous_lod,
		text_lod_full_zoom,
		text_lod_medium_zoom,
		text_lod_low_zoom
	)


func set_text_lod_thresholds(full_zoom: float, medium_zoom: float, low_zoom: float) -> void:
	var full_value: float = clampf(full_zoom, 0.12, 8.0)
	var medium_value: float = clampf(medium_zoom, 0.06, full_value)
	var low_value: float = clampf(low_zoom, 0.02, medium_value)
	text_lod_full_zoom = full_value
	text_lod_medium_zoom = medium_value
	text_lod_low_zoom = low_value


func _lod_for_thresholds(zoom: float, full_zoom: float, medium_zoom: float, low_zoom: float) -> LodLevel:
	if zoom >= full_zoom:
		return LodLevel.FULL
	if zoom >= medium_zoom:
		return LodLevel.MEDIUM
	if zoom >= low_zoom:
		return LodLevel.LOW
	return LodLevel.PLACEHOLDER


func _lod_for_thresholds_hysteretic(
	zoom: float,
	previous_lod: int,
	full_zoom: float,
	medium_zoom: float,
	low_zoom: float
) -> LodLevel:
	var candidate: LodLevel = _lod_for_thresholds(zoom, full_zoom, medium_zoom, low_zoom)
	if previous_lod < int(LodLevel.FULL) or previous_lod > int(LodLevel.PLACEHOLDER):
		return candidate
	if int(candidate) == previous_lod:
		return candidate
	var enter_scale: float = 1.0 + LOD_HYSTERESIS_RATIO
	var leave_scale: float = 1.0 - LOD_HYSTERESIS_RATIO
	match previous_lod:
		LodLevel.FULL:
			return candidate if zoom < full_zoom * leave_scale else LodLevel.FULL
		LodLevel.MEDIUM:
			if zoom >= full_zoom * enter_scale or zoom < medium_zoom * leave_scale:
				return candidate
			return LodLevel.MEDIUM
		LodLevel.LOW:
			if zoom >= medium_zoom * enter_scale or zoom < low_zoom * leave_scale:
				return candidate
			return LodLevel.LOW
		_:
			return candidate if zoom >= low_zoom * enter_scale else LodLevel.PLACEHOLDER


func visible_world_rect(camera_position: Vector2, viewport_size: Vector2, zoom: float) -> Rect2:
	var safe_zoom: float = maxf(zoom, 0.001)
	var world_size: Vector2 = viewport_size / safe_zoom
	return Rect2(camera_position - world_size * 0.5, world_size).grow(world_margin / safe_zoom)


func serialize() -> Dictionary:
	return {
		"world_margin": world_margin,
		"max_visible_text_blocks": max_visible_text_blocks,
		"max_visible_text_previews": max_visible_text_previews,
		"max_text_lines_per_block": max_text_lines_per_block,
		"max_visible_connectors": max_visible_connectors,
		"max_visible_connector_segments": max_visible_connector_segments,
		"max_visible_images": max_visible_images,
		"max_visible_videos": max_visible_videos,
		"max_visible_audios": max_visible_audios,
		"max_visible_pdf_pages": max_visible_pdf_pages,
		"max_visible_formulas": max_visible_formulas,
		"max_visible_note_portals": max_visible_note_portals,
		"max_visible_stroke_segments": max_visible_stroke_segments,
		"stroke_lod_full_zoom": stroke_lod_full_zoom,
		"stroke_lod_medium_zoom": stroke_lod_medium_zoom,
		"stroke_lod_low_zoom": stroke_lod_low_zoom,
		"stroke_lod_detail": stroke_lod_detail,
		"stroke_smoothing_steps": stroke_smoothing_steps,
		"stroke_input_spacing_scale": stroke_input_spacing_scale,
		"spray_density": spray_density,
		"max_spray_particles_per_stroke": max_spray_particles_per_stroke,
		"spray_preview_particles": spray_preview_particles,
		"max_rebuilds_per_frame": max_rebuilds_per_frame,
		"max_image_uploads_per_frame": max_image_uploads_per_frame,
		"max_pdf_uploads_per_frame": max_pdf_uploads_per_frame,
		"max_texture_memory_mb": max_texture_memory_mb,
		"text_lod_full_zoom": text_lod_full_zoom,
		"text_lod_medium_zoom": text_lod_medium_zoom,
		"text_lod_low_zoom": text_lod_low_zoom,
		"connector_quality": int(connector_quality),
		"connector_closeup_zoom": connector_closeup_zoom,
		"connector_curve_pixel_step": connector_curve_pixel_step,
	}
