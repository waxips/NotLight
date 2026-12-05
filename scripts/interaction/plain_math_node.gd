# SPDX-License-Identifier: GPL-3.0-or-later
class_name PlainMathNode
extends RefCounted

const PREC_COMPARE: int = 1
const PREC_SUM: int = 2
const PREC_PRODUCT: int = 3
const PREC_POWER: int = 4
const PREC_UNARY: int = 5
const PREC_ATOM: int = 6

var latex: String = ""
var precedence: int = PREC_ATOM
var numeric_atom: bool = false
var math_node: Dictionary = {}


static func make(
	text: String,
	node_precedence: int = PREC_ATOM,
	is_numeric: bool = false,
	semantic_node: Dictionary = {}
) -> PlainMathNode:
	var node: PlainMathNode = PlainMathNode.new()
	node.latex = text
	node.precedence = node_precedence
	node.numeric_atom = is_numeric
	node.math_node = semantic_node.duplicate(true)
	return node


func wrapped_for(parent_precedence: int) -> String:
	if precedence >= parent_precedence:
		return latex
	return "\\left(%s\\right)" % latex
