# SPDX-License-Identifier: GPL-3.0-or-later
class_name ResourceReferenceFormatter
extends RefCounted

static func markdown_embed(hash_sha256: String, caption: String = "") -> String:
	var clean_hash: String = hash_sha256.strip_edges().to_lower()
	if clean_hash.is_empty():
		return ""
	return NoteResourceEmbed.syntax_for_hash(clean_hash, caption.strip_edges())
