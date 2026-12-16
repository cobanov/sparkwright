"""blender -b -P tools/human_forms.py -- /path/to/night-striker.glb"""
import sys
from pathlib import Path
from math import sqrt
import bpy
from mathutils import Quaternion

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent))
import element_forms as forms
from element_forms import V, orient, two_bone

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=str(Path(sys.argv[-1]).resolve()))
scene = bpy.context.scene
scene.render.fps = 60
scene.frame_start, scene.frame_end = 0, 240
rig = next(o for o in scene.objects if o.type == 'ARMATURE')
bones = rig.pose.bones
rest = {b.name: b.head_local.copy() for b in rig.data.bones}
# Fit a training suit to the source skin in bind space.
mesh = bpy.data.objects['SuperHero_Male'].data
# Pack bind coordinates into UV2 so fabric borders stay smooth under skinning.
while len(mesh.uv_layers)>1:
    mesh.uv_layers.remove(mesh.uv_layers[-1])
uv = mesh.uv_layers.new(name="Suit")
for loop in mesh.loops:
    x, _, z = mesh.vertices[loop.vertex_index].co
    uv.data[loop.index].uv = (.5+.5*x, 1-.5*z)


def pose(hip, yaw, torso, feet, hands, lift, twist, kick, style, active):
    # World rotations relative to bind, converted to local bone channels below.
    hips = yaw @ orient(0,0,.35*twist)
    goals = [yaw @ (p*.91) + V((0,0,.77*lift-.006)) for p in feet]
    hip.z = (hip.z-.77*lift)*.91 + .77*lift - .021
    hip.x *= .91
    hip.y *= .91
    for side, goal in zip(('r','l'),goals):
        diff = goal-hip-hips@(rest['thigh_'+side]-rest['pelvis'])
        if goal.z < .18:
            hip.z = min(hip.z,goal.z-.022+sqrt(max(.1,.882**2-diff.x**2-diff.y**2)))
    rot = {'root':Quaternion(), 'pelvis':hips, 'spine_01':hips.slerp(torso,.38),
           'spine_02':hips.slerp(torso,.74), 'spine_03':torso,
           'neck_01':torso.slerp(yaw,.47), 'Head':torso.slerp(yaw,.76)}
    pos = {'pelvis':hip}
    def locate(n):
        if n not in pos:
            p = bones[n].parent.name
            pos[n] = locate(p) + rot[p] @ (rest[n]-rest[p])
        return pos[n]

    def solve(a,b,c,goal,pole,frame):
        start = locate(a)
        u,v = rest[b]-rest[a],rest[c]-rest[b]
        mid,end = two_bone(start,goal,pole,u.length,v.length)
        for n,src,dst in [(a,u,mid-start),(b,v,end-mid)]:
            rot[n] = (frame@src).rotation_difference(dst) @ frame

    for i,(side,s) in enumerate([('r',-1),('l',1)]):
        suf = '_'+side
        solve('thigh'+suf,'calf'+suf,'foot'+suf,goals[i],yaw@V((s*.48,-1,.11)),yaw)
        snapping = (style=='fire' and i==0) or (style=='air' and i==1)
        rot['foot'+suf] = yaw @ orient(-.71*kick if snapping else .16*lift,0,s*.16)
        rot['clavicle'+suf] = torso
        arm = 'upperarm'+suf
        frame = yaw @ orient(0,0,.31*twist)
        target = locate(arm) + frame @ (hands[i]*.68)
        solve(arm,'lowerarm'+suf,'hand'+suf,target,frame@V((s*.7,.78,-.68)),frame)
        for finger in ['index','middle','ring','pinky']:
            for j in range(1,4):
                n = finger+'_0'+str(j)+suf
                if n in bones:
                    curl = .27 + (.89 if style=='fire' else .05)*active
                    rot[n] = rot.get(bones[n].parent.name,rot['lowerarm'+suf]) @ orient(0,s*curl,0)
    for n,q in rot.items():
        b = bones[n]
        if n=='root':
            continue
        parent = b.parent
        while parent.name not in rot:
            parent = parent.parent
        bind = b.bone.matrix_local.to_quaternion()
        local = bind.inverted() @ rot[parent.name].inverted() @ q @ bind
        if local.dot(b.rotation_quaternion)<0:
            local.negate()
        b.rotation_quaternion = local
        b.keyframe_insert(data_path='rotation_quaternion')
        if n=='pelvis':
            b.location = bind.inverted() @ (hip-rest[n])
            b.keyframe_insert(data_path='location')


rig.animation_data_create()
for style in ['fire','water','air','earth']:
    forms.style = style
    action = bpy.data.actions.new(style)
    action.use_fake_user = True
    rig.animation_data.action = action
    for frame in range(241):
        scene.frame_set(frame)
        forms.perform(frame/60,pose)
bpy.ops.export_scene.gltf(filepath=str(forms.out/'human.glb'), export_format='GLB',
                          export_animation_mode='ACTIONS',export_frame_range=True,
                          export_force_sampling=True,export_optimize_animation_size=True)
