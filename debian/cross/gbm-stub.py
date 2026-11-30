#!/usr/bin/env python3
"""GBM without a device: every function gbm.h declares, as C returning
NULL or 0 (gbm_create_device answers NULL), for gl-provider.sh and
gl-provider-arm64.sh.

    gbm-stub.py GBM_H OUT.c
"""
import re, sys
h = open(sys.argv[1]).read()
h = re.sub(r'/\*.*?\*/', '', h, flags=re.S)
out = ['#include <gbm.h>', '#include <stddef.h>']
for m in re.finditer(r'\n([A-Za-z_][\w \*]*?[\s\*])(gbm_\w+)\s*\(([^;{]*?)\)\s*;', h):
    ret, name, args = m.group(1).strip(), m.group(2), m.group(3).strip()
    if 'typedef' in ret:
        continue
    # parameters stay as gbm.h writes them (an unnamed one is fine in C23)
    named = [args or 'void']
    body = ('' if ret == 'void' else 'return NULL;' if '*' in ret
            else f'{ret} r = {{0}}; return r;' if ret.split()[0] in ('union', 'struct') else 'return 0;')
    out.append(f'{ret} {name}({", ".join(named) or "void"}) {{ {body} }}')
open(sys.argv[2], 'w').write('\n'.join(out) + '\n')
