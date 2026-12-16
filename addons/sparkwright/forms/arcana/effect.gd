extends "spells.gd"
## Drop into a 3D scene. The local origin is the floor under the effect.
signal finished
@export_enum(
	"Cinder Crown",
	"Glacier Choir",
	"Plasma Bloom",
	"Fault Line",
	"Tidal Bell",
	"Starfall",
	"Event Horizon",
	"Ember Seraph",
	"Moon Lotus",
	"Sun Gate",
	"Stormroot",
	"Sands of Time",
	"Prism Aegis",
	"Mirror Passage",
	"Twin Comets",
	"Crosscut",
	"Wind Spire",
	"Koi Lanterns",
	"Briar Snare",
	"Solar Prominence",
	"Quicksilver",
	"Faraday Cage",
	"Lava Fountain",
	"Glass Break",
	"Verdant Pulse",
	"Polar Veil",
	"Gravity Lens",
	"Storm Relay",
	"Blade Mandala",
	"Astral Collapse"
) var spell:int=0
@export var looping:=false
@export var autoplay:=true
@export_range(.05,4.,.05) var playback_speed:=1.
var elapsed:=0.
var playing:=false

func _ready():
	super()
	playing=autoplay

func play(id:int=spell):
	spell=clampi(id,0,NAMES.size()-1)
	elapsed=0.
	playing=true

func seek(seconds:float):
	elapsed=clampf(seconds,0.,3.)
	var camera:=get_viewport().get_camera_3d()
	draw_spell(spell,elapsed,camera)

func _process(delta:float):
	if not playing:return
	var at:=elapsed+delta*playback_speed
	if at>=3.:
		if looping:
			at=fposmod(at,3.)
		else:
			playing=false
			seek(3.)
			finished.emit()
			return
	seek(at)
