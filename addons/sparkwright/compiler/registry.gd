@tool
class_name SwRegistry
extends RefCounted
## Layer-type registry (ADR 0008). Core registers the closed set; third parties
## register `vendor:type` builders from their own addon:
##   SwRegistry.register_layer("acme:lightning", preload("res://addons/acme/lightning.gd"))
## A builder script provides `static func build(layer, ctx) -> Node` and
## `static func timeline(layer, node, ctx) -> void`.

const CORE := {
	"form": preload("res://addons/sparkwright/compiler/builders/form_builder.gd"),
	"particles": preload("res://addons/sparkwright/compiler/builders/particles_builder.gd"),
	"mesh": preload("res://addons/sparkwright/compiler/builders/mesh_builder.gd"),
	"light": preload("res://addons/sparkwright/compiler/builders/light_builder.gd"),
	"beam": preload("res://addons/sparkwright/compiler/builders/beam_builder.gd"),
	"trail": preload("res://addons/sparkwright/compiler/builders/trail_builder.gd"),
	"decal": preload("res://addons/sparkwright/compiler/builders/decal_builder.gd"),
	"shake": preload("res://addons/sparkwright/compiler/builders/shake_builder.gd"),
	"cue": preload("res://addons/sparkwright/compiler/builders/cue_builder.gd"),
}

static var _vendor := {}


static func register_layer(type: String, builder: Script) -> Error:
	if not ":" in type:
		push_error("Sparkwright: third-party layer types must be namespaced as vendor:type, got '%s'" % type)
		return ERR_INVALID_PARAMETER
	_vendor[type] = builder
	return OK


static func unregister_layer(type: String) -> void:
	_vendor.erase(type)


static func builder(type: String) -> Script:
	if CORE.has(type):
		return CORE[type]
	return _vendor.get(type)


static func types() -> Array:
	var out := CORE.keys()
	out.append_array(_vendor.keys())
	return out
