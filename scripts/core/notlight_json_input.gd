# SPDX-License-Identifier: GPL-3.0-or-later
class_name NotLightJsonInput
extends RefCounted

# For untrusted/editor input. JSON.parse_string reports a native ERROR even
# when the caller expects incomplete input. JSON.parse returns an error code.
static func parse(source: String) -> Variant:
	var parser: JSON = JSON.new()
	if parser.parse(source) != OK:
		return null
	return parser.data
