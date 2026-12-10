@tool
class_name SwRenderJob
extends RefCounted
## Normalizes a render job from command-line style options or JSON.
##
## Keys (JSON names; command-line flags use the same names with `--`):
##   effect      .vfx path (res:// or absolute) or compiled scene path   (required)
##   out         output directory (absolute)                              (required)
##   camera      three_quarter | top_down | side | gameplay_far           [three_quarter]
##   background  dark | mid | bright | checker_ground                     [dark]
##   duration    seconds to capture          [effect finish time, or duration if looping]
##   radius      framing radius in meters    [effect bounds_radius]
##   size        "WxH" or [w, h]                                         [512x512]
##   fps         capture frame rate                                      [60]
##   frames      write every frame as PNG (bool)                         [true]
##   sheet       write the contact sheet (bool)                          [true]
##   label       sheet title                                             [file name]
##   params      parameter overrides, object or JSON string
##   position    "x,y,z" or [x, y, z]: where the effect is placed        [0,0,0]
##   move_to     "x,y,z" or [x, y, z]: carry the effect there over the capture
##   yaw         degrees around Y
##   solo        layer id: hide every other layer
##   mute        layer ids (array or comma list) to hide
##   pass        rgb | grayscale | overdraw | alpha | diff               [rgb]
##   prewarm     seconds emitters run before capture   [one loop if looping, else 0]

const CAMERAS := ["three_quarter", "top_down", "side", "gameplay_far"]
const BACKGROUNDS := ["dark", "mid", "bright", "checker_ground"]
const PASSES := ["rgb", "grayscale", "overdraw", "alpha", "diff"]


## Returns {job} or {error}.
static func normalize(a: Dictionary) -> Dictionary:
	if not a.has("effect"):
		return {"error": "missing 'effect'"}
	if not a.has("out"):
		return {"error": "missing 'out' (output directory)"}
	var job := {"effect": a.effect, "out_dir": String(a.out)}
	job.fps = int(a.get("fps", 60))
	var camera := String(a.get("camera", "three_quarter"))
	if not camera in CAMERAS:
		return {"error": "unknown camera '%s'; use one of %s" % [camera, ", ".join(CAMERAS)]}
	job.camera = camera
	var bg := String(a.get("background", "dark"))
	if not bg in BACKGROUNDS:
		return {"error": "unknown background '%s'; use one of %s" % [bg, ", ".join(BACKGROUNDS)]}
	job.background = bg
	var pmode := String(a.get("pass", "rgb"))
	if not pmode in PASSES:
		return {"error": "unknown pass '%s'; use one of %s" % [pmode, ", ".join(PASSES)]}
	job["pass"] = pmode
	if a.has("duration"):
		job.duration = float(a.duration)
	if a.has("radius"):
		job.radius = float(a.radius)
	if a.has("prewarm"):
		job.prewarm = float(a.prewarm)
	if a.has("size"):
		var s = a.size
		if s is String:
			var p := String(s).split("x")
			s = [int(p[0]), int(p[1])]
		job.size = s
	job.save_frames = _bool(a.get("frames", true)) and not a.has("no-frames")
	job.sheet = _bool(a.get("sheet", true))
	job.label = String(a.get("label", String(a.effect).get_file()))
	job.yaw = float(a.get("yaw", 0.0))
	for k in ["position", "move_to", "move-to"]:
		if a.has(k):
			job[k.replace("-", "_")] = _vec(a[k])
	if a.has("params"):
		var pj = a.params
		if pj is String:
			pj = JSON.parse_string(pj)
		if not pj is Dictionary:
			return {"error": "params must be a JSON object"}
		job.params = pj
	if a.has("solo"):
		job.solo = String(a.solo)
	if a.has("mute"):
		var m = a.mute
		job.mute = Array(String(m).split(",")) if m is String else m
	return {"job": job}


static func _bool(v: Variant) -> bool:
	if v is String:
		return not (v in ["false", "0", "no"])
	return bool(v)


static func _vec(v: Variant) -> Array:
	if v is String:
		return Array(String(v).split(",")).map(func(x): return float(x))
	return v
