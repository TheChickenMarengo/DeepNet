class_name SettingsAccess
extends RefCounted
## Finds the Settings autoload at runtime. Scripts use this instead of the
## global name so they also compile when Godot runs a standalone script
## (tools, recordings), where the autoload's name isn't known at compile time.
## Falls back to a detached Settings with default values.

const SETTINGS_SCRIPT := preload("res://scripts/settings.gd")

static var _fallback: Node


static func of(node: Node) -> Node:
	var s := node.get_node_or_null("/root/Settings") if node.is_inside_tree() else null
	if s:
		return s
	if _fallback == null:
		_fallback = SETTINGS_SCRIPT.new()
	return _fallback
