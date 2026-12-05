# SPDX-License-Identifier: GPL-3.0-or-later
class_name NoteWorkspaceMode
extends RefCounted

const READING: int = 0
const MARKDOWN: int = 1
const HYBRID: int = 2
const GRAPH: int = 3
const MIN_VALUE: int = READING
const MAX_VALUE: int = GRAPH


static func normalize(value: int) -> int:
	return clampi(value, MIN_VALUE, MAX_VALUE)


static func is_rendered(value: int) -> bool:
	return value == READING or value == HYBRID
