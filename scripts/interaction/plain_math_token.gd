# SPDX-License-Identifier: GPL-3.0-or-later
class_name PlainMathToken
extends RefCounted

enum Kind {
	NUMBER,
	IDENTIFIER,
	PLUS,
	MINUS,
	STAR,
	SLASH,
	POWER,
	LPAREN,
	RPAREN,
	COMMA,
	SEMICOLON,
	EQUAL,
	LT,
	GT,
	LE,
	GE,
	NE,
	AND,
	OR,
	SQRT,
	BANG,
	EOF,
}

var kind: Kind = Kind.EOF
var text: String = ""


static func make(token_kind: Kind, token_text: String = "") -> PlainMathToken:
	var token: PlainMathToken = PlainMathToken.new()
	token.kind = token_kind
	token.text = token_text
	return token
