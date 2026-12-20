# SPDX-License-Identifier: GPL-3.0-or-later
class_name NotLightChessModel
extends RefCounted

const START_FEN: String = "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1"

static func example() -> Dictionary:
	return {"version":1,"fen":START_FEN,"orientation":"white","coordinates":true}

# FEN is a diagram transport, not a legality checker. Accept composed positions
# without both kings, but reject malformed ranks, symbols and metadata.
static func normalize(value: Dictionary) -> Dictionary:
	if not value.get("fen") is String: return {}
	var fen: String = str(value["fen"]).strip_edges().replace("\t"," ")
	if fen.length() > 160 or fen.contains("\n") or fen.contains("\r"): return {}
	var parts: PackedStringArray = fen.split(" ",false)
	if parts.size() != 6: return {}
	if squares(parts[0]).size() != 64: return {}
	if parts[1] not in ["w","b"]: return {}
	if parts[2] != "-":
		var canonical: String = ""
		for c: String in ["K","Q","k","q"]:
			if parts[2].contains(c): canonical += c
		if canonical != parts[2]: return {}
	if parts[3] != "-" and (parts[3].length() != 2 or not "abcdefgh".contains(parts[3][0]) or parts[3][1] not in ["3","6"]): return {}
	for i: int in [4,5]:
		if parts[i].is_empty() or parts[i].length() > 9: return {}
		for c: String in parts[i]:
			if not "0123456789".contains(c): return {}
	if parts[5].to_int() < 1: return {}
	return {"version":1,"fen":" ".join(parts),"orientation":"black" if value.get("orientation","white") == "black" else "white","coordinates":bool(value.get("coordinates",true))}

static func squares(placement: String) -> PackedStringArray:
	var result: PackedStringArray = []
	var ranks: PackedStringArray = placement.split("/")
	if ranks.size() != 8: return []
	for rank: String in ranks:
		var count: int = 0
		var previous_digit: bool = false
		for c: String in rank:
			if "12345678".contains(c):
				if previous_digit: return []
				for i: int in range(c.to_int()): result.append("")
				count += c.to_int()
				previous_digit = true
			elif "PNBRQKpnbrqk".contains(c):
				result.append(c)
				count += 1
				previous_digit = false
			else: return []
			if count > 8: return []
		if count != 8: return []
	return result

static func clipboard(state: Dictionary) -> String:
	var clean: Dictionary = normalize(state)
	return JSON.stringify({"schema":"notlight.object","version":1,"module_id":"notlight.native.chess","state":clean}) if not clean.is_empty() else ""

# Perspective changes only: preserve the position, side to move and metadata.
static func flipped(raw: Dictionary) -> Dictionary:
	var state: Dictionary = normalize(raw)
	if not state.is_empty(): state["orientation"] = "white" if state["orientation"] == "black" else "black"
	return state
