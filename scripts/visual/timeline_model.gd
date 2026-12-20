# SPDX-License-Identifier: GPL-3.0-or-later
class_name NotLightTimelineModel
extends RefCounted

const MAX_EVENTS: int = 64
const MAX_HEX: int = 16000
const COLORS: Array[String] = ["237f52ff", "527b9eff", "b48b2fff", "a37591ff", "648f8dff", "a66b52ff"]
const BLOCK_TYPES: Array[String] = ["text", "chart", "graph", "geometry", "shape", "rich-document", "rich-table"]

static func example() -> Dictionary:
	return normalize({"title":NotLightL10n.text("timeline.example_title"), "tracks":[NotLightL10n.text("timeline.example_track1"),NotLightL10n.text("timeline.example_track2")], "events":[{"time":0,"date":"1","title":NotLightL10n.text("timeline.example_a"),"body":NotLightL10n.text("timeline.example_ab")},{"time":2,"end":5,"date":"3–6","title":NotLightL10n.text("timeline.example_b"),"body":NotLightL10n.text("timeline.example_bb")},{"time":3,"track":1,"date":"4","title":NotLightL10n.text("timeline.example_c"),"body":NotLightL10n.text("timeline.example_cb")},{"time":7,"track":1,"date":"8","title":NotLightL10n.text("timeline.example_d"),"body":NotLightL10n.text("timeline.example_db")}]})

static func number(value: Variant, low: float, high: float, fallback: float) -> float:
	if not (value is float or value is int) or not is_finite(float(value)): return fallback
	return clampf(float(value),low,high)

static func color(value: Variant, fallback: String) -> String:
	return Color.from_string(str(value),Color(fallback)).to_html(true)

static func normalize(raw: Dictionary) -> Dictionary:
	if raw.get("version",1)!=1: return {}
	var events: Variant=raw.get("events",[])
	var tracks: Variant=raw.get("tracks",["Timeline"])
	if not events is Array or events.size()>MAX_EVENTS or not tracks is Array or tracks.is_empty() or tracks.size()>6: return {}
	var orientation: String=str(raw.get("orientation","horizontal"))
	var mode: String=str(raw.get("mode","scroll"))
	var spacing: String=str(raw.get("spacing","even"))
	if orientation not in ["horizontal","vertical"] or mode not in ["scroll","fit"] or spacing not in ["even","chronological"]: return {}
	var clean_tracks: Array[String]=[]
	for track: Variant in tracks:
		if not track is String: return {}
		clean_tracks.append(track.left(48))
	var clean: Array[Dictionary]=[]
	for event: Variant in events:
		if not event is Dictionary: return {}
		var t: Variant=event.get("time",clean.size())
		var end: Variant=event.get("end",t)
		if not (t is int or t is float) or not (end is int or end is float): return {}
		if not is_finite(float(t)) or not is_finite(float(end)) or absf(float(t))>1e9 or absf(float(end))>1e9 or float(end)<float(t): return {}
		var track: int=int(number(event.get("track",0),0,clean_tracks.size()-1,0))
		var blocks: Variant=event.get("blocks",[])
		if not blocks is Array or blocks.size()>3: return {}
		var clean_blocks: Array[Dictionary]=[]
		for block: Variant in blocks:
			if not block is Dictionary: return {}
			var kind: String=str(block.get("kind","text"))
			if not BLOCK_TYPES.has(kind): return {}
			if kind=="text":
				clean_blocks.append({"kind":kind,"text":str(block.get("text", "")).left(240)})
				continue
			if kind in ["rich-document","rich-table"]:
				var source: String=str(block.get("source",""))
				if source.length()>1600 or source.contains("notlight://"): return {}
				var doc: NotLightRichContent=NotLightRichContent.from_source(source)
				if doc==null or (kind=="rich-table" and not doc.is_table()): return {}
				clean_blocks.append({"kind":kind,"source":source})
				continue
			if not block.get("state") is Dictionary: return {}
			var state: Dictionary=NotLightVisualObjects.normalized("notlight."+({"graph":"function_graph","shape":"vector_shape"}.get(kind,kind)),block["state"])
			if state.is_empty(): return {}
			if kind=="graph" and not NotLightFunctionGraph.new().compile(state["expression"]): return {}
			clean_blocks.append({"kind":kind,"state":state})
		clean.append({"time":float(t),"end":float(end),"track":track,"date":str(event.get("date",str(t))).left(72),"title":str(event.get("title", "")).left(100),"body":str(event.get("body", "")).left(520),"color":color(event.get("color",COLORS[track]),COLORS[track]),"blocks":clean_blocks})
	var result: Dictionary={"version":1,"title":str(raw.get("title","Timeline")).left(120),"orientation":orientation,"mode":mode,"spacing":spacing,"tracks":clean_tracks,"events":clean,"card_width":number(raw.get("card_width",260),180,520,260),"card_height":number(raw.get("card_height",180),130,460,180),"gap":number(raw.get("gap",28),12,100,28),"time_scale":number(raw.get("time_scale",1),0.25,4,1),"visible_cards":int(number(raw.get("visible_cards",3),1,6,3)),"viewport_length":number(raw.get("viewport_length",920),320,2600,920),"viewport_cross":number(raw.get("viewport_cross",560),240,1800,560),"axis_color":color(raw.get("axis_color","719c80ff"),"719c80ff"),"show_dates":bool(raw.get("show_dates",true)),"show_periods":bool(raw.get("show_periods",true)),"show_tracks":bool(raw.get("show_tracks",true))}
	return result if JSON.stringify(result).to_utf8_buffer().size()<=120000 else {}

# Layout is in canonical world units. Chronological coordinates are proportional
# to time; overlapping cards are placed in additional rows, never shifted in time.
static func layout(state: Dictionary) -> Dictionary:
	var vertical: bool=state.get("orientation")=="vertical"
	var cw: float=state.get("card_width",260.0)
	var ch: float=state.get("card_height",180.0)
	# One common event-card size, automatically enlarged to keep all blocks visible.
	# The outer viewport stays fixed in scroll mode; fit mode expands on its axis.
	for e: Dictionary in state.get("events",[]):
		var chars_per_line: int=maxi(12,int((cw-24)/10.0))
		var line_count: int=0
		for paragraph: String in str(e.get("body","")).split("\n"):
			line_count+=maxi(1,ceili(float(paragraph.length())/chars_per_line)+1)
		var block_count: int=e.get("blocks",[]).size()
		var title_lines: int = maxi(1, ceili(float(str(e.get("title", "")).length()) / chars_per_line))
		ch=maxf(ch,50+20*title_lines+18*line_count+block_count*145)
	var main: float=ch if vertical else cw
	var cross: float=cw if vertical else ch
	var gap: float=state.get("gap",28.0)
	var step: float=main+gap
	var events: Array=state.get("events",[]).duplicate()
	if state.get("spacing")=="chronological":
		# Stable insertion sort preserves explicit order for simultaneous events.
		for i: int in range(1,events.size()):
			var j: int=i
			while j>0 and float(events[j]["time"])<float(events[j-1]["time"]):
				var temp: Dictionary=events[j]; events[j]=events[j-1]; events[j-1]=temp; j-=1
	var lo: float=0.0
	var hi: float=1.0
	if not events.is_empty():
		lo=events[0]["time"]; hi=lo
		for e: Dictionary in events:
			lo=minf(lo,e["time"]); hi=maxf(hi,e["end"])
	var span: float=maxf(0.000001,hi-lo)
	var chrono: bool=state.get("spacing")=="chronological"
	var length: float=step*maxi(1,events.size()-1)*float(state.get("time_scale",1.0))
	var placements: Array[Dictionary]=[]
	var cross_offset: float=0.0
	var main_end: float=main
	var lanes: Array[Dictionary]=[]
	for track: int in range(state.get("tracks",["Timeline"]).size()):
		var occupied: Array[float]=[]
		for i: int in range(events.size()):
			var e: Dictionary=events[i]
			if e["track"]!=track: continue
			var x: float=(float(e["time"])-lo)/span*length if chrono else i*step
			var finish: float=(float(e["end"])-lo)/span*length if chrono else x+(float(e["end"])-float(e["time"]))/span*length
			var row: int=0
			while row<occupied.size() and occupied[row]>x: row+=1
			var until: float=maxf(x+main,finish)+gap
			if row==occupied.size(): occupied.append(until)
			else: occupied[row]=until
			placements.append({"event":e,"main":x,"end":finish,"cross":cross_offset+30+row*(cross+gap),"index":i})
			main_end=maxf(main_end,until-gap)
		var lane_size: float=30+maxi(1,occupied.size())*(cross+gap)
		lanes.append({"name":state["tracks"][track],"cross":cross_offset,"size":lane_size})
		cross_offset+=lane_size
	var window: float=step*float(state.get("visible_cards",3))-gap if state.get("mode")=="scroll" else main_end
	var main_size: float=window+(68 if vertical else 32)
	var cross_size: float=cross_offset+62
	return {"placements":placements,"lanes":lanes,"main":main,"cross":cross,"length":main_end,"window":window,"step":step,"vertical":vertical,"size":Vector2(cross_size,main_size) if vertical else Vector2(main_size,cross_size)}

static func extent(state: Dictionary) -> Vector2:
	if state.get("mode")=="scroll":
		var length: float=state.get("viewport_length",920.0)
		var cross: float=state.get("viewport_cross",560.0)
		return Vector2(cross,length) if state.get("orientation")=="vertical" else Vector2(length,cross)
	return layout(state)["size"]

static func token(state: Dictionary) -> String:
	var clean: Dictionary=normalize(state)
	if clean.is_empty(): return ""
	var hex: String=JSON.stringify(clean).to_utf8_buffer().hex_encode()
	return "![timeline](notlight://timeline/"+hex+")" if hex.length()<=MAX_HEX else ""

static func from_token(hex: String) -> Dictionary:
	if hex.is_empty() or hex.length()>MAX_HEX or hex.length()%2!=0: return {}
	for i: int in range(hex.length()):
		if not "0123456789abcdef".contains(hex.substr(i,1)): return {}
	var raw: Variant=NotLightJsonInput.parse(hex.hex_decode().get_string_from_utf8())
	return normalize(raw) if raw is Dictionary else {}
