import math
import os
import bpy
from mathutils import Vector

OUT_DIR = os.environ.get("OUT_DIR", os.path.expanduser("~/work/sparkwright-smoke/out"))
RLT_DIR = os.path.join(OUT_DIR, "rlt")
BFB_DIR = os.path.join(OUT_DIR, "bfb")
CACHE_DIR = os.path.join(OUT_DIR, "cache")
os.makedirs(RLT_DIR, exist_ok=True)
os.makedirs(BFB_DIR, exist_ok=True)
os.makedirs(CACHE_DIR, exist_ok=True)

# Clean scene
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene

# Cycles GPU setup (RTX 4090 CUDA)
scene.render.engine = "CYCLES"
prefs = bpy.context.preferences.addons["cycles"].preferences
prefs.compute_device_type = "CUDA"
prefs.get_devices()
for dev in prefs.devices:
    dev.use = (dev.type == "CUDA")
scene.cycles.device = "GPU"
scene.cycles.samples = 24
scene.cycles.use_adaptive_sampling = True
scene.cycles.use_denoising = True
scene.cycles.denoiser = "OPENIMAGEDENOISE"
scene.cycles.volume_bounces = 2
scene.cycles.max_bounces = 4
scene.cycles.diffuse_bounces = 2
scene.cycles.transparent_max_bounces = 8
scene.cycles.volume_step_rate = 0.5
scene.cycles.volume_max_steps = 256

# Resolution & transparent film
scene.render.resolution_x = 256
scene.render.resolution_y = 256
scene.render.resolution_percentage = 100
scene.render.film_transparent = True
scene.render.image_settings.file_format = "PNG"
scene.render.image_settings.color_mode = "RGBA"
scene.render.image_settings.color_depth = "8"
scene.view_settings.view_transform = "Standard"
scene.view_settings.look = "None"
scene.view_settings.exposure = 0.0

# Pure black world so only the 3 RGB directional lights illuminate each pass
world = bpy.data.worlds.new("BlackWorld")
scene.world = world
world.use_nodes = True
bg = world.node_tree.nodes.get("Background")
bg.inputs["Color"].default_value = (0.0, 0.0, 0.0, 1.0)
bg.inputs["Strength"].default_value = 0.0

# Frame range: bake 1..74, render 64 frames (6..69)
START_SIM = 1
END_SIM = 74
RENDER_START = 6
RENDER_COUNT = 64
scene.frame_start = START_SIM
scene.frame_end = END_SIM

# 1. Fluid Domain (generous bounds so smoke never touches domain edges)
bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0.0, 0.0, 2.8))
domain = bpy.context.active_object
domain.name = "SmokeDomain"
domain.scale = (7.2, 7.2, 7.2)
bpy.ops.object.transform_apply(scale=True)

dmod = domain.modifiers.new(name="Fluid", type="FLUID")
dmod.fluid_type = "DOMAIN"
ds = dmod.domain_settings
ds.domain_type = "GAS"
ds.resolution_max = 104
ds.time_scale = 0.85
ds.vorticity = 1.6
ds.alpha = 0.1
ds.beta = 0.55
ds.use_noise = True
ds.noise_scale = 2
ds.noise_strength = 1.6
ds.use_dissolve_smoke = True
ds.dissolve_speed = 22
ds.use_dissolve_smoke_log = True
ds.use_adaptive_domain = False
ds.cache_directory = CACHE_DIR
ds.cache_frame_start = START_SIM
ds.cache_frame_end = END_SIM
ds.cache_type = "ALL"

# Principled Volume material for crisp sculptural smoke
mat = bpy.data.materials.new("SmokeVol")
mat.use_nodes = True
nt = mat.node_tree
nt.nodes.clear()
out = nt.nodes.new("ShaderNodeOutputMaterial")
pv = nt.nodes.new("ShaderNodeVolumePrincipled")
pv.inputs["Color"].default_value = (0.95, 0.95, 0.95, 1.0)
pv.inputs["Density"].default_value = 5.2
pv.inputs["Anisotropy"].default_value = 0.25
nt.links.new(pv.outputs["Volume"], out.inputs["Volume"])
domain.data.materials.append(mat)

# 2. Fluid Emitter (short crisp burst in frames 1..7 so cloud stays nicely framed while curling & dissipating)
bpy.ops.mesh.primitive_uv_sphere_add(radius=0.58, location=(0.0, 0.0, 1.6))
emitter = bpy.context.active_object
emitter.name = "SmokeEmitter"
emitter.hide_render = True

emod = emitter.modifiers.new(name="Fluid", type="FLUID")
emod.fluid_type = "FLOW"
fs = emod.flow_settings
fs.flow_type = "SMOKE"
fs.flow_behavior = "INFLOW"
fs.density = 2.4
fs.temperature = 1.2
fs.surface_distance = 1.0
fs.use_initial_velocity = True
fs.velocity_normal = 1.35
fs.velocity_coord = (0.0, 0.0, 1.25)
fs.use_inflow = True
fs.keyframe_insert("use_inflow", frame=1)
fs.keyframe_insert("use_inflow", frame=7)
fs.use_inflow = False
fs.keyframe_insert("use_inflow", frame=8)

# Slight wobble on emitter for asymmetric cauliflower lobes
emitter.location = (0.0, 0.0, 1.6)
emitter.keyframe_insert("location", frame=1)
emitter.location = (0.20, -0.10, 1.72)
emitter.keyframe_insert("location", frame=4)
emitter.location = (-0.16, 0.12, 1.66)
emitter.keyframe_insert("location", frame=7)

# 3. Turbulence force field for rich swirling billows
bpy.ops.object.effector_add(type="TURBULENCE", location=(0.0, 0.0, 2.5))
turb = bpy.context.active_object
turb.field.strength = 4.5
turb.field.size = 0.75
turb.field.flow = 0.4
turb.field.seed = 42

# 4. Orthographic Camera looking along +Y
cam_data = bpy.data.cameras.new("OrthoCam")
cam_data.type = "ORTHO"
cam_data.ortho_scale = 6.2
cam = bpy.data.objects.new("OrthoCam", cam_data)
scene.collection.objects.link(cam)
cam.location = (0.0, -9.5, 2.75)
cam.rotation_euler = (math.pi / 2.0, 0.0, 0.0)
scene.camera = cam

# 5. Helper to build directional Sun lights from exact world directions
def make_sun(name, from_dir, color, energy=2.4):
    ld = bpy.data.lights.new(name, type="SUN")
    ld.color = color
    ld.energy = energy
    ld.angle = math.radians(18.0)  # slight softness so lobes blend smoothly
    obj = bpy.data.objects.new(name, ld)
    scene.collection.objects.link(obj)
    # Default sun shines along -Z; point -Z toward -from_dir so light comes FROM from_dir
    d = Vector(from_dir).normalized()
    obj.rotation_euler = (-d).to_track_quat("-Z", "Y").to_euler()
    return obj

# Pass 1 lights (RLT): R = +X (Right), G = -X (Left), B = +Z (Top)
l_right = make_sun("Sun_Right", (1, 0, 0), (1, 0, 0), 2.8)
l_left  = make_sun("Sun_Left",  (-1, 0, 0), (0, 1, 0), 2.8)
l_top   = make_sun("Sun_Top",   (0, 0, 1), (0, 0, 1), 2.8)

# Pass 2 lights (BFBo): R = +Y (Back, behind smoke), G = -Y (Front, camera side), B = -Z (Bottom)
l_back   = make_sun("Sun_Back",   (0, 1, 0), (1, 0, 0), 3.2)
l_front  = make_sun("Sun_Front",  (0, -1, 0), (0, 1, 0), 2.8)
l_bottom = make_sun("Sun_Bottom", (0, 0, -1), (0, 0, 1), 2.8)

rlt_lights = [l_right, l_left, l_top]
bfb_lights = [l_back, l_front, l_bottom]

def set_pass(which):
    for l in rlt_lights:
        l.hide_render = (which != "RLT")
    for l in bfb_lights:
        l.hide_render = (which != "BFB")

# Bake Mantaflow simulation
print("=== Baking Mantaflow smoke simulation (res=112, 74 frames) ===", flush=True)
bpy.context.view_layer.objects.active = domain
domain.select_set(True)
bpy.ops.fluid.bake_all()
print("=== Fluid bake complete! Rendering 64 frames x 2 passes on RTX 4090 ===", flush=True)

for idx in range(RENDER_COUNT):
    f = RENDER_START + idx
    scene.frame_set(f)

    set_pass("RLT")
    scene.render.filepath = os.path.join(RLT_DIR, f"frame_{idx:03d}.png")
    bpy.ops.render.render(write_still=True)

    set_pass("BFB")
    scene.render.filepath = os.path.join(BFB_DIR, f"frame_{idx:03d}.png")
    bpy.ops.render.render(write_still=True)

    if (idx + 1) % 8 == 0 or idx == 0:
        print(f"Rendered {idx + 1}/{RENDER_COUNT} (sim frame {f})", flush=True)

print("=== ALL RENDERS COMPLETE ===", flush=True)
