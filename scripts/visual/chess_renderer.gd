# SPDX-License-Identifier: GPL-3.0-or-later
class_name NotLightChessRenderer
extends RefCounted

const BOARD: Texture2D = preload("res://assets/chess/walnut.webp")
const PIECES: Dictionary = {
	"P":preload("res://assets/chess/wp.png"),"N":preload("res://assets/chess/wn.png"),"B":preload("res://assets/chess/wb.png"),"R":preload("res://assets/chess/wr.png"),"Q":preload("res://assets/chess/wq.png"),"K":preload("res://assets/chess/wk.png"),
	"p":preload("res://assets/chess/bp.png"),"n":preload("res://assets/chess/bn.png"),"b":preload("res://assets/chess/bb.png"),"r":preload("res://assets/chess/br.png"),"q":preload("res://assets/chess/bq.png"),"k":preload("res://assets/chess/bk.png"),
}

# Center the complete square board + coordinate gutter + header as a unit.
# Layout scales continuously and never crops the board on non-square objects.
static func card_layout(rect: Rect2, coordinates: bool) -> Dictionary:
	var side: float=minf(rect.size.x,rect.size.y)
	var detailed: bool=side>=145.0
	var pad: float=side*0.028
	var gutter: float=side*0.043 if detailed and coordinates else 0.0
	var header: float=maxf(16.0,side*0.064) if detailed else 0.0
	var board_size: float=minf(rect.size.x-pad*2.0-gutter,rect.size.y-pad*2.0-gutter-header)
	if board_size<=0.0: return {}
	var total: Vector2=Vector2(board_size+gutter,board_size+header+gutter)
	var origin: Vector2=rect.get_center()-total*0.5
	var board: Rect2=Rect2(origin+Vector2(gutter,header),Vector2.ONE*board_size)
	return {"board":board,"header":header,"gutter":gutter,"detailed":detailed}

static func draw(canvas: CanvasItem, rect: Rect2, raw: Dictionary) -> void:
	var state: Dictionary=NotLightChessModel.normalize(raw)
	if state.is_empty() or minf(rect.size.x,rect.size.y)<4: return
	var layout: Dictionary=card_layout(rect,bool(state["coordinates"]))
	if layout.is_empty(): return
	var fen: PackedStringArray=str(state["fen"]).split(" ")
	var pieces: PackedStringArray=NotLightChessModel.squares(fen[0])
	var area: Rect2=layout["board"]
	var side: float=minf(rect.size.x,rect.size.y)
	var header: float=layout["header"]
	var gutter: float=layout["gutter"]
	var ink: Color=NotLightTheme.semantic_color("text")
	var muted: Color=NotLightTheme.semantic_color("text_muted")
	NotLightVisualRenderer.rounded_card(canvas,rect,NotLightTheme.semantic_color("surface"),Color(NotLightTheme.semantic_color("border_strong"),0.58),minf(18.0,side*0.026))
	var rim: float=maxf(0.35,area.size.x*0.0016)
	canvas.draw_rect(area.grow(rim),Color("513927"),true)
	canvas.draw_texture_rect(BOARD,area,false)
	var flip: bool=state["orientation"]=="black"
	var cell: float=area.size.x/8.0
	for i: int in range(64):
		var piece: String=pieces[63-i if flip else i]
		if piece.is_empty(): continue
		var offset: Vector2=Vector2(i%8,floori(float(i)/8.0))*cell
		var target: Rect2=Rect2(area.position+offset+Vector2.ONE*cell*0.005,Vector2.ONE*cell*0.99)
		canvas.draw_texture_rect(PIECES[piece],target,false)
	if not bool(layout["detailed"]): return
	var font: Font=ThemeDB.fallback_font
	# A quiet, board-aligned caption, rather than a separate status widget.
	var fs: int=clampi(roundi(cell*0.20),8,30)
	var label: String=NotLightL10n.text("chess.white" if fen[1]=="w" else "chess.black")
	var baseline: float=area.position.y-header*0.53+(font.get_ascent(fs)-font.get_descent(fs))*0.5
	canvas.draw_string(font,Vector2(area.position.x,baseline),label,HORIZONTAL_ALIGNMENT_LEFT,area.size.x,fs,ink)
	if gutter>0.0:
		var coordinate_size: int=clampi(roundi(cell*0.16),7,28)
		for i: int in range(8):
			var file: String="abcdefgh"[7-i if flip else i]
			var rank: String=str(i+1 if flip else 8-i)
			canvas.draw_string(font,Vector2(area.position.x+i*cell,area.end.y+gutter*0.77),file,HORIZONTAL_ALIGNMENT_CENTER,cell,coordinate_size,muted)
			canvas.draw_string(font,Vector2(area.position.x-gutter,area.position.y+(i+0.5)*cell+coordinate_size*0.32),rank,HORIZONTAL_ALIGNMENT_CENTER,gutter,coordinate_size,muted)
