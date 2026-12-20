# SPDX-License-Identifier: GPL-3.0-or-later
class_name NotLightTimelineRenderer
extends RefCounted

static func point(main: float,cross: float,vertical: bool) -> Vector2:
	return Vector2(cross,main) if vertical else Vector2(main,cross)

static func lines(text: String,width: float,font_size: int,limit: int) -> Array[String]:
	var font: Font=ThemeDB.fallback_font
	var result: Array[String]=[]
	var line: String=""
	for paragraph: String in text.split("\n"):
		for word: String in paragraph.split(" ",false):
			var next: String=word if line.is_empty() else line+" "+word
			if not line.is_empty() and font.get_string_size(next,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x>width:
				result.append(line); line=word
			else: line=next
		if not line.is_empty(): result.append(line); line=""
	if result.size()>limit:
		result.resize(limit); result[limit-1]+="…"
	return result

static func draw(canvas: CanvasItem,rect: Rect2,state: Dictionary,offset: float=0.0,prepared: Dictionary={}) -> void:
	var fg: Color=NotLightTheme.semantic_color("text")
	var muted: Color=NotLightTheme.semantic_color("text_muted")
	var surface: Color=NotLightTheme.semantic_color("surface")
	var border: Color=NotLightTheme.semantic_color("border_strong")
	NotLightVisualRenderer.rounded_card(canvas,rect,surface,border,minf(12,rect.size.y*0.04))
	if state.is_empty() or rect.size.x<32 or rect.size.y<28: return
	var plan: Dictionary=prepared if not prepared.is_empty() else NotLightTimelineModel.layout(state)
	var vertical: bool=plan["vertical"]
	var logical: Vector2=plan["size"]
	var u: float=minf(rect.size.x/logical.x,rect.size.y/logical.y)
	if u<0.015: return
	var origin: Vector2=rect.position+(rect.size-logical*u)*0.5
	var fs: int=clampi(roundi(14*u),5,90)
	var title_size: int=clampi(roundi(20*u),6,100)
	var axis: Color=Color(state["axis_color"])
	var maximum: float=maxf(0.0,float(plan["length"])-float(plan["window"]))
	offset=clampf(offset,0,maximum)
	NotLightChartRenderer.label(canvas,origin+Vector2(12,24)*u,state["title"],title_size,fg,logical.x*u-24*u,HORIZONTAL_ALIGNMENT_LEFT)
	# Vertical layout reserves an extra header strip by shifting the main axis.
	var base: Vector2=origin+(Vector2(16,42) if vertical else Vector2(16,36))*u
	# The layout includes 62 cross-axis units; vertical header is accounted for below.
	var window: float=plan["window"]
	for lane: Dictionary in plan["lanes"]:
		var c: float=float(lane["cross"])+24
		canvas.draw_line(base+point(0,c,vertical)*u,base+point(window,c,vertical)*u,axis,maxf(0.6,1.5*u),true)
		if state["show_tracks"]:
			if vertical: NotLightChartRenderer.label(canvas,base+Vector2(c+5,-7)*u,lane["name"],fs,muted,100*u,HORIZONTAL_ALIGNMENT_LEFT)
			else: NotLightChartRenderer.label(canvas,base+Vector2(0,c-7)*u,lane["name"],fs,muted,window*u,HORIZONTAL_ALIGNMENT_LEFT)
	for item: Dictionary in plan["placements"]:
		var e: Dictionary=item["event"]
		var a: float=float(item["main"])-offset
		var c: float=item["cross"]
		var color: Color=Color(e["color"])
		if state["show_periods"] and float(item["end"])>float(item["main"]):
			var p0: float=maxf(0,a)
			var p1: float=minf(window,float(item["end"])-offset)
			if p1>p0: canvas.draw_line(base+point(p0,c-7,vertical)*u,base+point(p1,c-7,vertical)*u,color,maxf(1,5*u),true)
		# Whole-card viewport: no half-hidden text or visual objects at the edges.
		if a< -0.01 or a+float(plan["main"])>window+0.01: continue
		canvas.draw_circle(base+point(a+5,c-7,vertical)*u,maxf(1,3*u),color)
		var pos: Vector2=base+point(a,c,vertical)*u
		var size: Vector2=point(plan["main"],plan["cross"],vertical)*u
		var card: Rect2=Rect2(pos,size)
		NotLightVisualRenderer.rounded_card(canvas,card,surface.lerp(color,0.055),border,7*u)
		canvas.draw_rect(Rect2(pos+Vector2(3,8)*u,Vector2(3,maxf(1,size.y/u-16))*u),color)
		if 14*u < 5.0:
			continue
		var cursor: float=15*u
		var w: float=size.x-24*u
		if state["show_dates"]:
			NotLightChartRenderer.label(canvas,pos+Vector2(12*u,cursor),e["date"],fs,color,w,HORIZONTAL_ALIGNMENT_LEFT); cursor+=20*u
		var heading_size: int = clampi(roundi(16*u),5,100)
		for heading: String in lines(e["title"], w, heading_size, 3):
			NotLightChartRenderer.label(canvas,pos+Vector2(12*u,cursor),heading,heading_size,fg,w,HORIZONTAL_ALIGNMENT_LEFT)
			cursor += 20*u
		var blocks: Array=e["blocks"]
		var body_limit: int=maxi(1,int((size.y-cursor-14*u-blocks.size()*120*u)/(18*u)))
		for line: String in lines(e["body"],w,fs,body_limit):
			NotLightChartRenderer.label(canvas,pos+Vector2(12*u,cursor),line,fs,muted,w,HORIZONTAL_ALIGNMENT_LEFT); cursor+=18*u
		if not blocks.is_empty():
			var available: float=maxf(0,size.y-cursor-12*u)
			var bh: float=available/blocks.size()
			for block: Dictionary in blocks:
				if bh<18*u: break
				var br: Rect2=Rect2(pos+Vector2(12*u,cursor),Vector2(w,bh-4*u))
				_draw_block(canvas,br,block,u,fg)
				cursor+=bh
	if maximum>0:
		var track_start: Vector2=origin+Vector2(12,logical.y-5)*u
		var track_end: Vector2=origin+Vector2(logical.x-12,logical.y-5)*u
		canvas.draw_line(track_start,track_end,Color(border,0.65),maxf(1,2*u),true)
		var fraction: float=window/(maximum+window)
		var t: float=offset/(maximum+window)
		canvas.draw_line(track_start.lerp(track_end,t),track_start.lerp(track_end,minf(1,t+fraction)),axis,maxf(2,3*u),true)
		var footer: Vector2=origin+Vector2(12,logical.y-9)*u
		NotLightChartRenderer.label(canvas,footer,"%d%%  ·  %s"%[roundi(offset/maximum*100),NotLightL10n.text("timeline.scroll_hint")],fs,muted,(logical.x-24)*u,HORIZONTAL_ALIGNMENT_RIGHT)

# Per-canvas cache: retained cards own their prepared nested content; preview
# canvases have independent caches. Bounded even when editing many events.
const BLOCK_CACHE_KEY: StringName = &"notlight_timeline_blocks"
const MAX_PREPARED_BLOCKS: int = 192

static func prepare_block(canvas: CanvasItem, block: Dictionary) -> Dictionary:
	var kind: String = block["kind"]
	if kind not in ["rich-document", "rich-table", "graph", "geometry"]:
		return {}
	var cache: Dictionary = canvas.get_meta(BLOCK_CACHE_KEY, {})
	var key: String = JSON.stringify(block)
	if cache.has(key):
		return cache[key]
	var prepared: Dictionary = {}
	var state: Dictionary = block.get("state", {})
	match kind:
		"rich-document", "rich-table":
			var doc: NotLightRichContent = NotLightRichContent.from_source(block["source"])
			if doc != null:
				var rich_script: Variant = load("res://scripts/rich/rich_content_layout.gd")
				var rich: RefCounted = rich_script.new()
				rich.call("build", doc, 460)
				prepared["rich"] = rich
		"graph":
			var graph: NotLightFunctionGraph = NotLightFunctionGraph.new()
			if graph.build(state):
				prepared["graph"] = graph
		"geometry":
			var pts: Dictionary = NotLightGeometryModel.resolve(state)
			prepared = {"points": pts, "area": NotLightGeometryRenderer.bounds(state, pts)}
	if cache.size() >= MAX_PREPARED_BLOCKS:
		cache.erase(cache.keys()[0])
	cache[key] = prepared
	canvas.set_meta(BLOCK_CACHE_KEY, cache)
	return prepared

static func _draw_block(canvas: CanvasItem,rect: Rect2,block: Dictionary,u: float,fg: Color) -> void:
	var state: Dictionary=block.get("state",{})
	match block["kind"]:
		"text":
			var fs: int=clampi(roundi(13*u),5,90)
			var y: float=fs
			for line: String in lines(block["text"],rect.size.x,fs,maxi(1,int(rect.size.y/(18*u)))):
				NotLightChartRenderer.label(canvas,rect.position+Vector2(0,y),line,fs,fg,rect.size.x,HORIZONTAL_ALIGNMENT_LEFT); y+=18*u
		"rich-document", "rich-table":
			var prepared: Dictionary = prepare_block(canvas, block)
			var rich: RefCounted = prepared.get("rich") as RefCounted
			if rich != null:
				rich.call("draw_on", canvas, rect)
		"chart": NotLightChartRenderer.draw(canvas,rect,state)
		"graph":
			var graph: NotLightFunctionGraph = prepare_block(canvas, block).get("graph") as NotLightFunctionGraph
			if graph != null: NotLightVisualRenderer.draw_graph(canvas,rect,state,graph)
		"geometry":
			var prepared: Dictionary = prepare_block(canvas, block)
			NotLightGeometryRenderer.draw(canvas,rect,state,prepared["points"],prepared["area"])
		"shape": NotLightVisualRenderer.draw_shape(canvas,rect,state,NotLightVisualRenderer.shape_vertices(state,rect.size),u)
