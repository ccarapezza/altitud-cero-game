"""Banco de poses de Trueno Uno. Ejecutar en Blender desde la raíz del juego.

--crear arma un archivo nuevo desde el GLB. Sin esa opción exporta las acciones
del .blend abierto, incluidos los retoques hechos en Pose Mode.
"""
import sys
from math import atan2, cos, pi, radians, sin, sqrt
from pathlib import Path

import bpy
from bpy_extras.anim_utils import action_get_channelbag_for_slot
from mathutils import Matrix, Vector

BASE = Path(__file__).resolve().parents[1]
sys.dont_write_bytecode = True
sys.path.insert(0, str(BASE / 'tools'))
from actuacion import DIGITS, GESTURES, IDLE, LOAD, TRANSITIONS, WORK

BLEND = BASE / 'art/animacion/trueno.blend'
SCENE = bpy.context.scene
# Todas las anotaciones usan el espacio del juego. Y arriba, +Z hacia adelante.
B = Matrix.Rotation(pi / 2, 3, 'X')
G = B.transposed()
SIDES = (('l', 1), ('r', -1))
V = Vector


def rotation(x=0, y=0, z=0):
    return (Matrix.Rotation(y, 3, 'Y') @ Matrix.Rotation(x, 3, 'X')
            @ Matrix.Rotation(z, 3, 'Z'))


def rest(name):
    return G @ arm.data.bones[name].head_local


def ik(hinge, tip, target, pole):
    joint = arm.pose.bones[hinge]
    solver = joint.constraints.new('IK')
    solver.target = solver.pole_target = arm
    solver.subtarget, solver.pole_subtarget = target, pole
    solver.chain_count = 2
    solver.use_stretch = False
    solver.iterations = 100
    follow = arm.pose.bones[tip].constraints.new('COPY_ROTATION')
    follow.target, follow.subtarget = arm, target
    # Calibrar el cero del polo sobre la flexión original de la articulación.
    bpy.context.view_layer.update()
    a = joint.parent.head
    axis = (joint.tail - a).normalized()
    goal = B @ rest(hinge) - a
    goal -= axis * axis.dot(goal)
    for _ in range(4):
        now = joint.head - a
        now -= axis * axis.dot(now)
        solver.pole_angle += atan2(axis.dot(now.cross(goal)), now.dot(goal))
        bpy.context.view_layer.update()
    assert (joint.head - B @ rest(hinge)).length < .002, (hinge, joint.head, B @ rest(hinge))


def rig():
    bpy.ops.object.select_all(action='DESELECT')
    arm.select_set(True)
    bpy.context.view_layer.objects.active = arm
    arm.show_in_front = True
    arm.data.display_type = 'STICK'
    deform = arm.data.collections.new('Deformación MPFB')
    controls = arm.data.collections.new('Controles')
    for bone in arm.data.bones:
        deform.assign(bone)
        for other in list(bone.collections):
            if other != deform:
                other.unassign(bone)
    bpy.ops.object.mode_set(mode='EDIT')
    edit = arm.data.edit_bones
    # El GLB importa las colas paralelas. Reconectar sólo las cadenas de IK.
    for side, s in SIDES:
        for chain, control, pole in [
                (('upperarm', 'lowerarm', 'hand'), 'mano', 'codo'),
                (('thigh', 'calf', 'foot'), 'pie', 'rodilla')]:
            a, b, c = (edit[n + '_' + side] for n in chain)
            a.tail = b.head
            b.tail = c.head
            b.use_connect = c.use_connect = True
            v = (c.head - a.head).normalized()
            d = b.head - a.head
            direction = (d - v * v.dot(d)).normalized()
            for name, pos in [(control, c.head), (pole, b.head + .48 * direction)]:
                ctrl = edit.new(name + '_' + side)
                ctrl.use_deform = False
                ctrl.head, ctrl.tail = pos, pos + V((0, 0, .095))
                controls.assign(ctrl)
                ctrl.color.palette = 'THEME04' if s > 0 else 'THEME02'
    bpy.ops.object.mode_set(mode='POSE')
    for side, _ in SIDES:
        for chain in [('calf', 'foot', 'pie', 'rodilla'), ('lowerarm', 'hand', 'mano', 'codo')]:
            ik(*(key + '_' + side for key in chain))
    for name in ['pelvis', 'spine_01', 'spine_02', 'spine_03', 'head', 'neck_01', 'ball_l', 'ball_r']:
        bone = arm.data.bones[name]
        controls.assign(bone)
        bone.color.palette = 'THEME03'
    deform.is_visible = False
    bpy.ops.object.mode_set(mode='OBJECT')


def boots():
    obj = bpy.data.objects['Borceguis']
    obj.vertex_groups.clear()
    groups = {p + s: obj.vertex_groups.new(name=p + s) for s, _ in SIDES
              for p in ('calf_', 'foot_', 'ball_')}
    for v in obj.data.vertices:
        x, y, z = G @ (obj.matrix_world @ v.co)
        if y < 0:
            v.co = obj.matrix_world.inverted() @ (B @ V((x, 0, z)))
        side = 'l' if x > 0 else 'r'
        h = rest('foot_' + side).y
        t = min(1, max(0, (y - h * .91) / .11))
        ball = min(1, max(0, (z - rest('ball_' + side).z + .036) / .066))
        for key, w in [('calf_', t), ('foot_', (1 - t)*(1 - ball)), ('ball_', (1 - t)*ball)]:
            if w:
                groups[key + side].add([v.index], w, 'REPLACE')


def studio():
    SCENE.render.fps = 24
    SCENE.frame_start, SCENE.frame_end = 1, 24
    for i, name in enumerate(('Contacto', 'Carga', 'Paso', 'Impulso') * 2):
        SCENE.timeline_markers.new(name + (' I' if i < 4 else ' D'), frame=1 + 3*i)
    for name, p in [('Frente', (0, -5, .91)), ('Perfil', (-5, 0, .91)), ('Tres cuartos', (-3, -4, 1.25))]:
        cam = bpy.data.objects.new(name, bpy.data.cameras.new(name))
        SCENE.collection.objects.link(cam)
        cam.location = p
        cam.data.type, cam.data.ortho_scale = 'ORTHO', 2.08
        cam.rotation_euler = (V((0, 0, .91)) - cam.location).to_track_quat('-Z', 'Y').to_euler()
        SCENE.camera = cam
    SCENE.render.resolution_x, SCENE.render.resolution_y = 600, 760
    for area in bpy.context.screen.areas:
        if area.type == 'VIEW_3D':
            space = area.spaces.active
            space.region_3d.view_perspective = 'CAMERA'
            space.shading.light = 'STUDIO'
            space.shading.color_type = 'TEXTURE'
            space.overlay.show_relationship_lines = False


def key(name, frame, pos=None, rot=None):
    bone = arm.pose.bones[name]
    if pos is not None:
        bone.location = pos - rest(name)
        bone.keyframe_insert('location', frame=frame)
    if rot is not None:
        q = rot.to_quaternion()
        if q.dot(bone.rotation_quaternion) < 0:
            q.negate()
        bone.rotation_quaternion = q
        bone.keyframe_insert('rotation_quaternion', frame=frame)


# Tiempos y proporciones contrastados con las marchas CMU 07_01 a 07_04.
# Largo del paso y distancia de cada talón al eje de avance (metros).
STEP, TRACK, SPLAY = .64, .057, radians(4)

# Cuadro, posición de pelvis (mm), ángulos de pelvis, pecho y cabeza.
# La pelvis recupera altura mientras la rodilla aún está absorbiendo el peso.
BODY = [
    (1,  (-6, -36, -7), (1.4, -4.6, -2.6), (2.6, 3.3, -.6), (1.8, .4, -.3)),
    (2,  (1,  -38, -4), (1.7, -4.7, -1.1), (2.8, 3.9, -.9), (1.9, .6, -.4)),
    (3,  (10, -35,  0), (2.1, -4.3,   .6), (3.1, 4.1, -1.2), (2.1, .9, -.4)),
    (4,  (17, -28,  1), (2.2, -3.7,  2.0), (3.3, 3.5, -1.3), (2.2, 1., -.4)),
    (5,  (22, -20,  1), (2.1, -3.0,  2.4), (3.2, 2.1, -1.2), (2.1, 1., -.3)),
    (7,  (27, -10, -4), (1.5,  -.8,  2.5), (2.7, -.6, -.7), (1.8, .6, 0)),
    (8,  (27,  -9, -8), (1.2,   .4,  2.5), (2.5, -1.8, -.4), (1.7, .3, .1)),
    (9,  (26,  -9,-10), (1.0,  1.8,  2.5), (2.4, -2.3, -.1), (1.6, .2, .1)),
    (10, (22, -12,-12), ( .9,  3.0,  2.5), (2.3, -2.8, .1), (1.5, .1, .2)),
    (11, (17, -19,-12), (1.0,  4.0,  2.6), (2.3, -3.0, .3), (1.6, 0, .2)),
    (12, (11, -30,-10), (1.2,  4.4,  2.6), (2.4, -3.1, .4), (1.7, -.2, .3)),
]
# Fase, avance entre huellas, elevación y desvío (mm), ángulo de ambos
# pies y flexión del antepié libre. El pie trasero conserva la punta dos
# cuadros. En el cruce la bota pasa más cerca del piso que al despegar.
FEET = [
    (0, 0, 0, 0, -16, 16, 16), (1, 0, 0, 0, -7, 27, 27), (2, 0, 0, 0, -1, 42, 42),
    (3, .025, 8, 4, 0, 52, 47), (4, .085, 35, 10, 0, 57, 33),
    (5, .194, 54, 15, 0, 50, 16), (6, .344, 46, 17, 0, 35, 5),
    (7, .505, 28, 18, 0, 17, 1), (8, .659, 24, 17, 1, 4, 0),
    (9, .808, 27, 13, 3, -10, 0), (10, .908, 22, 7, 6, -18, 0),
    (11, .975, 12, 2, 10, -20, 0),
]
# Cuadro desde el contacto, separación y avance de la muñeca respecto al
# hombro (mm), flexión del codo, inclinación, giro y canto de la palma (grados).
ARMS = [(0, 73, -114, 18, 10,  5, -4), (1, 70, -131, 15, 14,  4, -5),
        (3, 70, -110, 14, 11,  1, -6), (5, 82, -39, 17,  6, -1, -3),
        (7, 85,   63, 21,  2, -6,  1), (9, 78, 150, 27, -5, -9,  5),
        (12, 55,  202, 34,-13,-12,  8), (14, 54, 183, 37,-16,-10,  9),
        (16, 60, 134, 34,-12, -5,  6), (19, 78,  38, 25, -2,  1,  1),
        (21, 83, -42, 21,  2,  6, -1), (23, 78, -94, 20,  6,  6, -3)]


def pivot(pitch):
    pin = V((0, -.064, .131)) if pitch > 0 else V((0, -.093, -.049))
    return pin - rotation(pitch) @ pin


def body(frame, offset, hips, chest, head, sign):
    def angles(values):
        return V((radians(values[0]), sign*radians(values[1]), sign*radians(values[2])))
    a, b, c = map(angles, (hips, chest, head))
    parent = rotation(*a)
    key('pelvis', frame, rest('pelvis') + V((sign*offset[0], *offset[1:]))*.001, parent)
    for name, angle in [('spine_01', a.lerp(b, .38)), ('spine_02', a.lerp(b, .71)),
                        ('spine_03', b), ('neck_01', b.lerp(c, .55)), ('head', c)]:
        absolute = rotation(*angle)
        key(name, frame, rot=parent.transposed() @ absolute)
        parent = absolute


def wrist(side, s, angle):
    forward = (rest('middle_01_'+side) - rest('hand_'+side)).normalized()
    across = rest('pinky_01_'+side) - rest('index_01_'+side)
    up = forward.cross(across*s).normalized()
    axes = Matrix((up.cross(forward), up, forward))
    return rotation(1.32 + radians(angle), 0, -s*1.24) @ axes


def fingers(frame, side, sign, relax):
    # Cierre progresivo hasta el meñique. El pulgar descansa contra el índice.
    axes = wrist(side, sign, 0).transposed() @ rotation(1.32, 0, -sign*1.24)
    x, y, z = axes.col
    def turn(axis, angle):
        return Matrix.Rotation(angle, 3, axis)
    key('thumb_01_'+side, frame, rot=turn(z, -.36*sign) @ turn(y, .18*sign) @ turn(x, -.085))
    key('thumb_02_'+side, frame, rot=turn(y, .24*sign))
    key('thumb_03_'+side, frame, rot=turn(x, .1))
    for i, digit in enumerate(('index', 'middle', 'ring', 'pinky')):
        spread = (.04, -.105, -.25, -.29)[i]
        base = (-.075, -.105, -.145, -.18)[i]
        middle = (.51, .59, .70, .8)[i] + relax
        tip = (.16, .24, .29, .32)[i] + .4*relax
        key(digit+'_01_'+side, frame, rot=turn(y, spread*sign) @ turn(x, base))
        key(digit+'_02_'+side, frame, rot=turn(x, middle))
        key(digit+'_03_'+side, frame, rot=turn(x, tip))


def free_fingers(frame, side, sign, t):
    # El antebrazo cambia de sentido antes que las falanges. Los cuatro
    # dedos forman un arco, cada uno con su propio retardo y amplitud.
    axes = wrist(side, sign, 0).transposed() @ rotation(1.32, 0, -sign*1.24)
    x, y, z = axes.col
    def bend(axis, angle):
        return Matrix.Rotation(angle, 3, axis)
    def lag(delay):
        return sin((t-delay)*pi/12)
    key('thumb_01_'+side, frame, rot=bend(z, sign*(-.45+.052*lag(4))) @
        bend(y, sign*(.24+.068*lag(2))) @ bend(x, -.12+.071*lag(3)))
    key('thumb_02_'+side, frame, rot=bend(y, sign*(.24+.08*lag(3.5))))
    key('thumb_03_'+side, frame, rot=bend(x, .17+.052*lag(4.3)))
    for i, digit in enumerate(('index', 'middle', 'ring', 'pinky')):
        delay = 2.2 + i*.52
        spread = (.026,-.094,-.204,-.235)[i] + (.023-i*.016)*lag(delay)
        base = (.088,.07,.094,.11)[i] + .105*lag(delay)
        curl = (.43,.55,.65,.72)[i] + (.125+.012*i)*lag(delay+.82)
        tip = (.21,.26,.30,.31)[i] + .083*lag(delay+1.4)
        key(digit+'_01_'+side, frame, rot=bend(y, spread*sign) @ bend(x, base))
        key(digit+'_02_'+side, frame, rot=bend(x, curl))
        key(digit+'_03_'+side, frame, rot=bend(x, tip))


def curves(action):
    return action_get_channelbag_for_slot(action, action.slots[0]).fcurves


def walk():
    action = bpy.data.actions.new('Marcha')
    arm.animation_data_create().action = action
    action.use_fake_user = True
    for offset, sign in [(0, 1), (12, -1), (24, 1)]:
        for row in BODY:
            if row[0] + offset <= 25:
                body(row[0] + offset, *row[1:], sign)
        for t, travel, lift, wide, plant, swing, toe in FEET:
            frame = 1 + offset + t
            if frame > 25:
                break
            for side, s in SIDES:
                free = s != sign
                pitch = radians(swing if free else plant)
                z = STEP*((2*travel-.5 if free else .5) - t/12)
                pos = V((s*(TRACK + (wide*.001 if free else 0)),
                         rest('foot_'+side).y + (lift*.001 if free else 0), z))
                heading = rotation(0, s*SPLAY)
                key('pie_'+side, frame, pos + heading @ pivot(pitch), heading @ rotation(pitch))
                # La punta sólo queda apoyada durante el impulso.
                bend = radians(toe) if free else max(0, pitch)
                key('ball_'+side, frame, rot=rotation(-bend))
                key('rodilla_'+side, frame, V((s*.154, .45, .77)))
    for fc in curves(action):
        fc.modifiers.new('CYCLES')
    for side, s in SIDES:
        arm_length = sum((rest(a+'_'+side)-rest(b+'_'+side)).length
                         for a,b in [('upperarm','lowerarm'), ('lowerarm','hand')])
        for t, x, z, elbow, angle, yaw, bank in ARMS:
            f = 1 + ((t + (12 if s < 0 else 0)) % 24)
            frames = [1, 25] if f == 1 else [f]
            for frame in frames:
                SCENE.frame_set(frame)
                shoulder = G @ arm.pose.bones['upperarm_'+side].head
                span = arm_length * cos(.5*radians(elbow))
                y = -sqrt(span**2 - (x*x+z*z)*1e-6)
                palm = rotation(0, s*radians(yaw), s*radians(bank)) @ wrist(side, s, angle)
                key('mano_'+side, frame, shoulder + V((s*x*.001, y, z*.001)), palm)
                free_fingers(frame, side, s, t)
                key('codo_'+side, frame, shoulder + V((s*.23, -.29, -.72)))
    for fc in curves(action):
        if not fc.modifiers:
            fc.modifiers.new('CYCLES')
    block = action.copy()
    block.name = 'Poses'
    block.use_fake_user = True
    for fc in curves(block):
        keys = [(f, fc.evaluate(f)) for f in range(1, 26, 3)]
        fc.keyframe_points.clear()
        for f, val in keys:
            fc.keyframe_points.insert(f, val).interpolation = 'CONSTANT'
        fc.update()
    return action


# Los gestos se ensayan sobre apoyos de referencia. Godot conserva las
# marcas del decorado, el contacto de las yemas y la mano ocupada de Dos.
def table(side, sign):
    anchor = V((sign*.185, 1.099, .385))
    neutral = V((.04, -.15 if sign > 0 else .38, -sign*.17))
    axes = rotation(1.32, 0, -sign*1.24).transposed() @ wrist(side, sign, 0)
    return anchor, neutral, axes


def still(title, table_pose):
    action = bpy.data.actions.new(title)
    action.use_fake_user = True
    arm.animation_data.action = action
    for side, s in SIDES:
        key('pie_'+side, 1, rest('foot_'+side), rotation())
        key('ball_'+side, 1, rot=rotation())
        key('rodilla_'+side, 1, V((s*.17, .46, .67)))
        key('codo_'+side, 1, V((s*.63, .84, -.2)))
        fingers(1, side, s, -.44 if table_pose else 0)


def gesture_fingers(side, sign, poses):
    # El índice conduce. Los demás nudillos llegan escalonados y la última
    # falange termina de cerrar después de la base, en el mismo arco.
    axes = table(side, sign)[2].transposed()
    x, y, z = axes.col
    def turn(axis, angle):
        return Matrix.Rotation(angle, 3, axis)
    for t, curl, point, open_thumb in [(0, .18, .05, .33), *poses, (45, .18, .05, .33)]:
        key('thumb_01_'+side, t+1.6, rot=turn(z, sign*(-.36-.32*open_thumb)) @
            turn(y, sign*(.38-.18*open_thumb)) @ turn(x, -.09-.14*curl))
        key('thumb_02_'+side, t+2.1, rot=turn(y, sign*(.13+.25*curl)))
        key('thumb_03_'+side, t+2.5, rot=turn(x, .09+.17*curl))
        for i, name in enumerate(('index', 'middle', 'ring', 'pinky')):
            f = t+1+.36*i
            fan = (.045, -.10, -.22, -.25)[i] + (.13, -.02, -.085, -.17)[i]*open_thumb*(1-curl)
            base = (-.20, -.23, -.255, -.32)[i]+(.35, .5, .59, .7)[i]*curl
            mid = .045+(.68,.98,1.07,1.13)[i]*curl
            tip = .03+(.22,.37,.43,.5)[i]*curl
            if i == 0:
                base += point*(-.25-base)
                mid += point*(.035-mid)
                tip += point*(-.02-tip)
            key(name+'_01_'+side, f, rot=turn(y, fan*sign) @ turn(x, base))
            key(name+'_02_'+side, f+.53, rot=turn(x, mid))
            key(name+'_03_'+side, f+1.09, rot=turn(x, tip))


def phrase(title, tracks):
    still(title, True)
    for t, bend, twist, tilt in [(0, 0, 0, 0), *tracks['pecho'], (48, 0, 0, 0)]:
        body(t+1, (0, 0, 0), (0, 0, 0), (12+bend, twist, tilt), (15+bend, twist*.3, tilt*.3), 1)
    for side, s in SIDES:
        anchor, neutral, axes = table(side, s)
        finger_poses = DIGITS.get(title.lower(), {}).get(side)
        if finger_poses:
            gesture_fingers(side, s, finger_poses)
        keys = [(0, *IDLE), *tracks.get(side, []), (48, *IDLE)]
        for t, x, y, z, rx, ry, rz in keys:
            delta = V((x, y, z))*.001
            palm = neutral + V(tuple(map(radians, (rx, ry, rz))))
            key('mano_'+side, t+1, anchor+delta, rotation(*palm) @ axes)


def dialogue():
    result = {'pecho': angles(global_rotation('spine_03')) - V((radians(12), 0, 0))}
    for side, s in SIDES:
        anchor, neutral, axes = table(side, s)
        name = 'mano_'+side
        result[name] = G @ arm.pose.bones[name].head - anchor
        result['palma_'+side] = angles(global_rotation(name) @ axes.transposed()) - neutral
    return result


def transition(title, rows):
    still(title, False)
    for side, s in SIDES:
        key('mano_'+side, 1, V((s*.284, .989, .088)), wrist(side, s, 0))
    for t, x, y, z, hx, hy, hz in rows:
        body(t+1, (0, 0, 0), (0, 0, 0), (x+3, y, z), (hx+3, hy, hz), 1)


def rotation_offset():
    base = V((radians(3), 0, 0))
    return {'pecho': angles(global_rotation('spine_03')) - base,
            'cabeza': angles(global_rotation('head')) - base}


def carry_anchor(side, sign):
    # Punto de contacto con la copa en coordenadas del torso.
    shell = V((sign*.286, (G @ arm.pose.bones['spine_03'].head).y-.043, .227))
    grip = rotation(.28, 0, -sign*1.99)
    if side == 'l':
        radial = V((-.104, .1765, .0145))
        yaw = atan2(1, -.07)
    else:
        radial = V((.105, .1785, .014))
        yaw = -1.63
    hand = grip @ rotation(0, -yaw) @ radial
    axes = table(side, sign)[2]
    return shell, hand, grip @ rotation(.082, 0, -.075*sign) @ axes


def helmet(side, sign):
    action = bpy.data.actions['Marcha'].copy()
    action.name = 'Casco_'+side
    action.use_fake_user = True
    arm.animation_data.action = action
    fcurves = curves(action)
    for fc in list(fcurves):
        if '"mano_'+side+'"' in fc.data_path or '"codo_'+side+'"' in fc.data_path:
            fcurves.remove(fc)
    for step, dx, dy, dz, rx, ry, rz in LOAD:
        frame = 1 + ((step + (12 if sign < 0 else 0)) % 24)
        SCENE.frame_set(frame)
        shell, radius, palm = carry_anchor(side, sign)
        rot = rotation(radians(rx), sign*radians(ry), sign*radians(rz))
        delta = V((sign*dx, dy, dz))*.001
        key('mano_'+side, frame, shell + delta + rot @ radius, rot @ palm)
        key('codo_'+side, frame, V((sign*.69, 1, -.32)))
    for fc in fcurves:
        if not fc.modifiers:
            # Cerrar el ciclo también cuando el casco cambia de lado.
            if fc.keyframe_points[0].co.x != 1:
                last = fc.keyframe_points[-1].co
                first = fc.keyframe_points[0].co
                center = last.y + (first.y-last.y)*(25-last.x)/(24+first.x-last.x)
                fc.keyframe_points.insert(1, center)
            fc.keyframe_points.insert(25, fc.keyframe_points[0].co.y)
            fc.modifiers.new('CYCLES')


def load_offset(side, sign):
    shell, radius, palm = carry_anchor(side, sign)
    name = 'mano_'+side
    rot = global_rotation(name) @ palm.transposed()
    return {'centro': G @ arm.pose.bones[name].head - shell - rot @ radius, 'giro': angles(rot)}


def workplace(title, task):
    still(title, False)
    for t, x, y, z, hx, hy, hz in task['body'] + [(96, *task['body'][0][1:])]:
        body(t+1, (0, 0, 0), (0, 0, 0), (x, y, z), (hx, hy, hz), 1)
    for side, s in SIDES:
        axes = table(side, s)[2]
        angle = -1.04 if title == 'Escalera' else .01
        for t, x, y, z in task[side] + [(96, *task[side][0][1:])]:
            key('mano_'+side, t+1, V((x, y, z))*.001, rotation(angle, 0, -.16*s) @ axes)
    for fc in curves(arm.animation_data.action):
        if len(fc.keyframe_points) > 1:
            fc.modifiers.new('CYCLES')


def task_controls():
    return {'pecho': angles(global_rotation('spine_03')), 'cabeza': angles(global_rotation('head')),
            'mano_l': G @ arm.pose.bones['mano_l'].head, 'mano_r': G @ arm.pose.bones['mano_r'].head}


def build():
    global arm, SCENE
    bpy.ops.wm.read_factory_settings(use_empty=True)
    SCENE = bpy.context.scene
    bpy.ops.import_scene.gltf(filepath=str(BASE / 'assets/models/tripulacion/uno.glb'))
    arm = next(o for o in bpy.data.objects if o.type == 'ARMATURE')
    for obj in list(bpy.data.objects):
        if obj.name in ('Chaleco', 'Casco', 'Guantes', 'Mascara', 'Visor', 'Icosphere',
                        'Proteccion', 'MangaIzquierda', 'MangaDerecha', 'Pecho'):
            bpy.data.objects.remove(obj, do_unlink=True)
    # El color de las mechas lo decide un shader en el juego.
    for name in ('Cabello', 'Mechones'):
        mat = bpy.data.materials.new(name + ' de ensayo')
        mat.diffuse_color = (.041, .024, .016, 1)
        bpy.data.objects[name].data.materials[0] = mat
    boots()
    rig()
    studio()
    action = walk()
    for side, sign in SIDES:
        helmet(side, sign)
    for title, tracks in GESTURES.items():
        phrase(title.capitalize(), tracks)
    for title, task in WORK.items():
        workplace(title.capitalize(), task)
    for title, tracks in TRANSITIONS.items():
        transition(title.capitalize(), tracks)
    arm.animation_data.action = action
    SCENE.frame_set(1)
    bpy.ops.object.mode_set(mode='POSE')
    bpy.ops.pose.select_all(action='DESELECT')
    arm.data.bones.active = arm.data.bones['pie_l']


def angles(matrix):
    # Orden YXZ de Basis.from_euler en Godot.
    return V(matrix.to_euler('ZXY'))


def global_rotation(name):
    pose = arm.pose.bones[name]
    return G @ pose.matrix.to_3x3() @ pose.bone.matrix_local.to_3x3().transposed() @ B


def controls():
    channels = {'cadera': arm.pose.bones['pelvis'].location.copy(),
                'cintura': angles(global_rotation('pelvis')),
                'pecho': angles(global_rotation('spine_03')),
                'cabeza': angles(global_rotation('head'))}
    for side, s in SIDES:
        tip, hand = 'pie_'+side, 'mano_'+side
        position = G @ arm.pose.bones[tip].head
        pitch = angles(global_rotation(tip)).x
        pos = position - rotation(0, angles(global_rotation(tip)).y) @ pivot(pitch)
        pos.y -= rest('foot_'+side).y
        channels[tip] = pos
        channels['apoyo_'+side] = V((pitch, arm.pose.bones['ball_'+side].rotation_quaternion.to_euler().x,
                                      angles(global_rotation(tip)).y))
        channels[hand] = G @ (arm.pose.bones[hand].head - arm.pose.bones['upperarm_'+side].head)
        channels['palma_'+side] = angles(global_rotation(hand) @ wrist(side, s, 0).transposed())
    return channels


def bake(sides=None):
    # El GLB tiene bases de reposo identidad. Quitar la reorientación de las
    # colas de Blender antes de obtener la rotación relativa al padre.
    tracks = {}
    for b in arm.pose.bones:
        if not b.bone.use_deform or b.name == 'Root':
            continue
        if sides is not None and (b.name[-1] not in sides or
                                  b.name.split('_')[0] not in ('thumb', 'index', 'middle', 'ring', 'pinky')):
            continue
        rot = global_rotation(b.parent.name).transposed() @ global_rotation(b.name)
        tracks[b.name] = rot.to_quaternion()
    if sides is None:
        tracks['pos'] = G @ (arm.pose.bones['pelvis'].head - arm.pose.bones['Root'].head)
    return tracks


def read_action(name, sample, end):
    action = bpy.data.actions[name]
    arm.animation_data.action = action
    data = {}
    for f in range(1, end + 1):
        SCENE.frame_set(f)
        for name, value in sample().items():
            track = data.setdefault(name, [])
            if len(value) == 4 and track and value.dot(track[-1]) < 0:
                value.negate()
            track.append(value)
    return data


def number(x):
    return str(round(x, 6)) if abs(x) > .0000005 else '0'


def write_library(animations, file, baked=False):
    # Formato de texto nativo. Las poses de control se pueden muestrear sin
    # AnimationPlayer. "marcha" también funciona sola sobre el Skeleton3D.
    lines = ['[gd_resource type="AnimationLibrary" format=3]', '']
    for key, (tracks, loop) in animations.items():
        frames = len(next(iter(tracks.values())))
        lines.extend([f'[sub_resource type="Animation" id="{key}"]', f'resource_name = "{key}"',
                      'length = ' + number((frames - 1)/24), 'step = 0.041666667',
                      f'loop_mode = {int(loop)}'])
        for i, (bone, values) in enumerate(tracks.items()):
            prefix = f'tracks/{i}/'
            kind = ('position_3d' if bone == 'pos' else 'rotation_3d') if baked else 'value'
            path = ('Skeleton3D:' + ('pelvis' if bone == 'pos' else bone)) if baked else bone + ':position'
            lines.extend([prefix + f'type = "{kind}"', prefix + f'path = NodePath("{path}")',
                          prefix + 'interp = 1', prefix + 'loop_wrap = false'])
            if all((v-values[0]).magnitude < .000001 for v in values):
                values = values[:1]
            if baked:
                flat = []
                for j, v in enumerate(values):
                    flat.extend([j/24, 1, *v[1:], v[0]] if len(v) == 4 else [j/24, 1, *v])
                lines.append(prefix + 'keys = PackedFloat32Array(' + ', '.join(map(number, flat)) + ')')
            else:
                times = ', '.join(number(j/24) for j in range(len(values)))
                transitions = ', '.join('1' for v in values)
                vectors = ', '.join('Vector3(' + ', '.join(map(number, v)) + ')' for v in values)
                lines.extend([prefix + 'keys = {', f'"times": PackedFloat32Array({times}),',
                              f'"transitions": PackedFloat32Array({transitions}),',
                              '"update": 0,', f'"values": [{vectors}]', '}'])
        lines.append('')
    lines.extend(['[resource]', '_data = {', ',\n'.join(f'&"{k}": SubResource("{k}")'
                                                       for k in animations), '}', ''])
    target = BASE / 'data/personal/animaciones' / file
    target.write_text('\n'.join(lines), encoding='utf-8')


if __name__ == '__main__':
    if '--crear' in sys.argv:
        build()
        bpy.ops.file.pack_all()
        bpy.context.preferences.filepaths.save_version = 0
        bpy.ops.wm.save_as_mainfile(filepath=str(BLEND), compress=True)
    else:
        arm = bpy.data.objects['Armature']
    actions = {'marcha': (read_action('Marcha', bake, 25), True),
               'paso': (read_action('Marcha', controls, 25), True)}
    for title in GESTURES:
        actions[title] = (read_action(title.capitalize(), dialogue, 49), False)
    for title in WORK:
        actions[title] = (read_action(title.capitalize(), task_controls, 97), True)
    for title in TRANSITIONS:
        actions[title] = (read_action(title.capitalize(), rotation_offset, 25), False)
    for side, sign in SIDES:
        actions['casco_'+side] = (read_action('Casco_'+side, lambda: load_offset(side, sign), 25), True)
    for key, (tracks, loop) in actions.items():
        if loop:
            for name, track in tracks.items():
                assert (track[-1] - track[0]).magnitude < .0005, (key, name, track[0], track[-1])
    fingers_by_cue = {title: (read_action(title.capitalize(), lambda: bake(sides), 49), False)
                      for title, sides in DIGITS.items()}
    write_library(fingers_by_cue, 'manos.tres', baked=True)
    write_library({'marcha': actions.pop('marcha')}, 'marcha.tres', baked=True)
    write_library(actions, 'hangar.tres')
    SCENE.frame_set(1)
