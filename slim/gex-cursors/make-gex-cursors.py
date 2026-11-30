#!/usr/bin/env python3
"""The `gex` Xcursor theme: every cursor a marker the gex compositor shows as
the browser's own cursor of that name (gex runtime/src/host/cursors.js).

    make-gex-cursors.py ROOT

writes ROOT/usr/share/icons/gex/{index.theme,cursors/*} and
ROOT/usr/share/gex/cursors/default (the theme again, as `default`, for a
program that asks for the default theme with XCURSOR_PATH starting there).

Each cursor is one 16x16 image per nominal size, opaque black and white in an
8x8 grid of 2-pixel cells: a checkerboard border, the wp_cursor_shape_v1
shape in binary in row 1 and its complement in row 2, a fixed pattern below
(gex runtime/src/host/cursors.js markerShape). Black and white so it survives
libXcursor's two-colour core cursors. Every other name is a symlink to its
shape's file, as a real theme's aliases are.
"""
import os, struct, sys

# wp_cursor_shape_device_v1.shape (version 2), named as CSS names them.
SHAPES = ['default', 'context-menu', 'help', 'pointer', 'progress', 'wait', 'cell',
          'crosshair', 'text', 'vertical-text', 'alias', 'copy', 'move', 'no-drop',
          'not-allowed', 'grab', 'grabbing', 'e-resize', 'n-resize', 'ne-resize',
          'nw-resize', 's-resize', 'se-resize', 'sw-resize', 'w-resize', 'ew-resize',
          'ns-resize', 'nesw-resize', 'nwse-resize', 'col-resize', 'row-resize',
          'all-scroll', 'zoom-in', 'zoom-out']

# Every other name a toolkit asks for: X's cursor font, the freedesktop and
# Qt names, and the hashes Qt and GTK 2 ask for (DMZ's and Adwaita's links).
ALIASES = {
    'default': 'left_ptr arrow top_left_arrow right_ptr draft_large draft_small center_ptr up_arrow X_cursor',
    'context-menu': '',
    'help': 'question_arrow left_ptr_help whats_this d9ce0ab605698f320427677b458ad60b 5c6cd98b3f3ebcb1f9c7f1c204630408',
    'pointer': 'hand hand1 hand2 pointing_hand 9d800788f1b08800ae810202380a0822 e29285e634086352946a0e7090d73106',
    'progress': 'left_ptr_watch half-busy 08e8e1c95fe2fc01f976f1e063a24ccd 3ecb610c1bf2410f44200f48c40d3599 00000000000000020006000e7e9ffc3f',
    'wait': 'watch clock busy',
    'cell': 'plus',
    'crosshair': 'cross tcross cross_reverse diamond_cross dotbox dot_box_mask draped_box icon target color-picker pencil',
    'text': 'xterm ibeam',
    'vertical-text': '',
    'alias': 'link dnd-link 3085a0e285430894940527032f8b26df 640fb0e74195791501fd1ed57b41487f a2a266d0498c3104214a47bd64ab0fc8',
    'copy': 'dnd-copy dnd-ask 1081e37283d90000800003c07f3ef6bf 6407b0e94181790501fd1e167b474872 b66166c04f8c3109214a4fbd64a50fc8',
    'move': 'dnd-move fleur size_all all-resize 4498f0e0c1937ffe01fd06f973665830 9081237383d90e509aa00f00170e968f',
    'no-drop': 'dnd-none dnd-no-drop',
    'not-allowed': 'crossed_circle circle forbidden pirate 03b6e0fcb3499374a867c041f52298f0',
    'grab': 'openhand',
    'grabbing': 'closedhand',
    'e-resize': 'right_side sb_right_arrow right_tee',
    'n-resize': 'top_side sb_up_arrow top_tee',
    'ne-resize': 'top_right_corner ur_angle',
    'nw-resize': 'top_left_corner ul_angle',
    's-resize': 'bottom_side sb_down_arrow bottom_tee',
    'se-resize': 'bottom_right_corner lr_angle',
    'sw-resize': 'bottom_left_corner ll_angle',
    'w-resize': 'left_side sb_left_arrow left_tee',
    'ew-resize': 'h_double_arrow sb_h_double_arrow size_hor 028006030e0e7ebffc7f7070c0600140 14fef782d02440884392942c11205230',
    'ns-resize': 'v_double_arrow sb_v_double_arrow double_arrow size_ver 00008160000006810000408080010102 2870a09082c103050810ffdffffe0204',
    'nesw-resize': 'fd_double_arrow size_bdiag fcf1c3c7cd4491d801f1e1c78f100000',
    'nwse-resize': 'bd_double_arrow size_fdiag c7088f0f3e6c8088236ef8e1e3e70000',
    'col-resize': 'split_h',
    'row-resize': 'split_v',
    'all-scroll': '',
    'zoom-in': '',
    'zoom-out': '',
}

SIZES = [16, 24, 32, 36, 48, 64, 72, 96]
GRID = 8
CELL = 2
W = H = GRID * CELL


def cell(x, y, shape):
    """Whether a marker cell is black (cursors.js markerCell)."""
    last = GRID - 1
    if x == 0 or y == 0 or x == last or y == last:
        return (x + y) % 2 == 0
    bit = (shape >> (6 - x)) & 1
    if y == 1:
        return bit == 1
    if y == 2:
        return bit == 0
    return (x * 3 + y * 5) % 7 < 3


def xcursor(shape):
    """An Xcursor file: one W x H marker image per nominal size."""
    px = b''.join(struct.pack('<I', 0xff000000 if cell(x // CELL, y // CELL, shape) else 0xffffffff)
                  for y in range(H) for x in range(W))
    header = 16
    toc = 12 * len(SIZES)
    chunk = 36 + len(px)
    out = struct.pack('<4sIII', b'Xcur', header, 0x10000, len(SIZES))
    for i, size in enumerate(SIZES):
        out += struct.pack('<III', 0xfffd0002, size, header + toc + i * chunk)
    for size in SIZES:
        # header, type, nominal size, version, width, height, hotspot, delay
        out += struct.pack('<IIIIIIIII', 36, 0xfffd0002, size, 1, W, H, 0, 0, 0) + px
    return out


def main(root):
    theme = os.path.join(root, 'usr/share/icons/gex')
    cur = os.path.join(theme, 'cursors')
    os.makedirs(cur, exist_ok=True)
    with open(os.path.join(theme, 'index.theme'), 'w') as f:
        f.write('[Icon Theme]\nName=gex\nComment=The browser\'s own cursors, by name (the gex compositor shows each as the CSS cursor it names)\n')
    names = set()
    for i, name in enumerate(SHAPES):
        with open(os.path.join(cur, name), 'wb') as f:
            f.write(xcursor(i + 1))
        names.add(name)
        for alias in ALIASES[name].split():
            assert alias not in names, alias
            names.add(alias)
            p = os.path.join(cur, alias)
            if os.path.lexists(p):
                os.remove(p)
            os.symlink(name, p)
    # The theme as `default` too, in a directory of its own that XCURSOR_PATH
    # names first: GTK 3 with no cursor theme set asks for `default`.
    d = os.path.join(root, 'usr/share/gex/cursors/default')
    os.makedirs(d, exist_ok=True)
    link = os.path.join(d, 'cursors')
    if os.path.lexists(link):
        os.remove(link)
    os.symlink('/usr/share/icons/gex/cursors', link)
    with open(os.path.join(d, 'index.theme'), 'w') as f:
        f.write('[Icon Theme]\nName=default\nInherits=gex\n')
    print(f'{len(SHAPES)} cursors, {len(names) - len(SHAPES)} aliases')


if __name__ == '__main__':
    main(sys.argv[1])
