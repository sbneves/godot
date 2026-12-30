"""The blocks that the rooms of the roguelite are made of (see run/room.gd). Each scenery has a list of them, such as
moonlight_blocks.py: this turns the list into one picture per block and into the data that the game reads.
Everything is in tiles, from the left end of the block; heights are over the ground where the block begins, which is 0.
Every block begins and ends with at least 3 tiles of flat ground, so any one fits after any other."""
import json
import pix
from pix import *
from stage import Stage

TOP, BOTTOM = -304, 26                    # y of the first row of the pictures, and the row where they end


class Block:
    """ground: from tile, to tile, height. slabs: stone in the air: from, to, height of the top, thickness.
    ledges: jumped through from below: from tile, height, how many (30 px each). thorns: from tile, how many, height.
    coins: on the main way; extra: on the optional ones: tile, height.
    treasure: where the health or upgrade of a room may be, on a hard optional way.
    foes: kind, tile, height, from which difficulty on (0 always; see Run). ambush: waves of the same, where the block may
    lock him in. gates: where its bars fall, if not near its ends.
    Maws and slimes don't leave their floor, so nowhere else may he see it from (test "no step to shoot maws and slimes from").
    late: not in the first room. paint: draws what is behind the path."""

    def __init__(s, name, ground, paint=None, slabs=(), ledges=(), thorns=(), coins=(), extra=(), treasure=None, foes=(), ambush=(), late=False, **more):
        s.name, s.ground, s.paint, s.slabs, s.ledges, s.thorns = name, ground, paint, slabs, ledges, thorns
        s.coins, s.extra, s.treasure, s.foes, s.ambush, s.late, s.more = coins, extra, treasure, foes, ambush, late, more
        s.width = ground[-1][1]
        assert ground[0][:1] == (0,) and all(a[1] == b[0] for a, b in zip(ground, ground[1:])), name
        s.stage = Stage(None, ground, [], BOTTOM, TOP, [(a, b, 2 - h, 2 - h + t) for a, b, h, t in slabs])

    def data(s):
        out = {'name': s.name, 'width': s.width, 'rise': s.ground[-1][2]}
        for key in ('ground', 'slabs', 'ledges', 'thorns', 'coins', 'extra', 'foes', 'ambush'):
            if getattr(s, key): out[key] = [list(x) for x in getattr(s, key)]
        if s.treasure: out['treasure'] = list(s.treasure)
        if s.late: out['late'] = True
        return {**out, **s.more}


def write(blocks, script, maker, out, picture):
    """picture(block) -> the image. Writes the .png of each block and the .gd with the data of all of them."""
    out.mkdir(parents=True, exist_ok=True)
    for id, block in blocks.items():
        pix.canvas(block.width * 16, BOTTOM * 16 - TOP)
        picture(block).save(out / f'{id}.png')
    lines = [f'## Made by tools/scenery/{maker}: change it there. What each thing means is in tools/scenery/blocks.py.',
             f'const TOP := {TOP}  # y of the first row of the pictures, where the height 0 is at y = 32', '', 'const ALL := {']
    for id, block in blocks.items():
        lines.append(f'\t{id} = {{')
        lines += [f'\t\t{key} = {json.dumps(value, ensure_ascii=False)},' for key, value in block.data().items()]
        lines.append('\t},')
    script.write_text('\n'.join(lines + ['}', '']))
