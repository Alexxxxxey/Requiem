"""Export the shield phase and independent carry sockets for third-person rigs."""
from build_female_locomotion_pack import compose
from build_ground_carry import BODIES, ROOT, bank_for
from build_offhand_throw_animation import skeleton_socket
from build_right_hip_transfer import hip_mount, portion
from build_shield_transfer import BACK, HAND, HELD
from build_surface_swim import animation_keys, encode_sequence, local_matrix, sample, tracks
from one_handed_draw import ONE_HAND_SHEATH


def build(folder):
    source = bank_for(folder / 'requiem_shield_transfer.kf')
    channels, keys = tracks(source), animation_keys(source)
    clips = []
    for posture, prefix in [('', 'requiemsword'), ('kneel', 'rqcrouch')]:
        for phase in ('take', 'stow', 'swap'):
            draw = phase == 'take'
            action = ('drawarmed' if posture else 'draw') if draw else 'sheath'
            base = prefix + action + 'shield: '
            first, last = (keys[base + mark] for mark in
                           (('blade end', 'stop') if draw else ('start', 'blade end')))
            arm = {name: track for name, track in channels.items()
                   if name.startswith('Bip01 L ') and any(part in name for part in
                   ('Clavicle', 'UpperArm', 'Forearm', 'Hand', 'Finger')) or name == HELD}
            rows = portion(arm, first, last)
            rows['RqShieldInTransit'] = rows[HELD]
            if phase == 'swap':
                # The engine already equipped the new shield; conceal it while
                # the old one travels on the parallel hand socket.
                rotation, position, scale = rows[HELD]
                rows[HELD] = [rotation, position, [(t, (.00001,), ()) for t, _, _ in scale]]
            name = 'rqshieldonly' + phase + posture
            clips.append(encode_sequence(rows, [(0., name + ': start'), (last-first, name + ': stop')]))
    (folder / 'requiem_shield_only.kf').write_bytes(compose(clips, .1))
    (folder / 'requiem_shield_only.yaml').write_bytes((folder / 'requiem_sword_draw.yaml').read_bytes())

    # Keep the individual bind poses in separate banks. OpenMW applies every
    # track in a bank even when a group only uses a short range of its keys.
    rest = bank_for(folder / 'requiem_shield_mount_rest.kf')
    rest_channels, rest_keys = tracks(rest), animation_keys(rest)
    duration = rest_keys['rqshieldmountrest: stop']
    for bone, suffix in ((HELD, 'hand'), (BACK, 'back')):
        group = 'rqshield' + suffix + 'rest'
        rows = portion({bone: rest_channels[bone]}, 0., duration)
        path = folder / ('requiem_shield_' + suffix + '_rest.kf')
        path.write_bytes(encode_sequence(rows, [(0., group + ': start'), (duration, group + ': stop')]))
        path.with_suffix('.yaml').write_bytes((folder / 'requiem_shield_mount_rest.yaml').read_bytes())

    dagger = ONE_HAND_SHEATH.copy()
    dagger[:3, 3] += [-4, 5, 1]
    mounts = {'Club': hip_mount('club'), 'Sword': ONE_HAND_SHEATH, 'Dagger': dagger, 'Axe': hip_mount('axe'), 'Mace': hip_mount('mace')}
    for name, frame in mounts.items():
        transform = (*frame[:3, 3], *frame[:3, :3].flat, 1.)
        write_socket(folder, 'RqFavorite' + name, 'Bip01 Pelvis', transform)
    identity = (0, 0, 0, 1, 0, 0, 0, 1, 0, 0, 0, 1, 1)
    write_socket(folder, 'RqShieldInTransit', HAND, identity)
    # The stock back attachment also moves during the combined sword/shield
    # animation. A favorite must stay against the back independently of it.
    mount = local_matrix(sample(channels['Bip01 AttachShield'], keys['requiemsworddrawshield: start']))
    write_socket(folder, 'RqFavoriteShield', 'Bip01 Spine2', (*mount[:3, 3], *mount[:3, :3].flat, 1.))


def write_socket(folder, name, parent, transform):
    data = skeleton_socket(name + 'Root', parent, name, transform)
    (folder / (name.lower() + '.nif')).write_bytes(data)


if __name__ == '__main__':
    for rig in BODIES:
        build(ROOT / 'Animations' / rig)
