#!/usr/bin/env python3
"""Rebuilds assets/fonts/Jua-subset.ttf so it holds every character the app's source code uses.

Run it whenever you add new Korean text:
  python3 -m venv /tmp/ftvenv && /tmp/ftvenv/bin/pip install fonttools
  curl -o /tmp/Jua-full.ttf https://fonts.gstatic.com/s/a/a083a3d69c7ef047913364d28dcd22c0f134b9e92800d60c31d065a6f8659b97.ttf
  /tmp/ftvenv/bin/python tools/make_jua_subset.py /tmp/Jua-full.ttf

Text the user types that is not in the subset still works: the full Jua is downloaded
from Google Fonts the first time it is needed (see lib/fonts.dart).
"""
import glob, sys
from fontTools import subset
from fontTools.ttLib import TTFont

full_path = sys.argv[1]
chars = set(chr(i) for i in range(0x20, 0x7F))
for f in glob.glob('lib/**/*.dart', recursive=True):
    chars |= set(open(f, encoding='utf8').read())
chars -= set('\n\r\t')
full = TTFont(full_path)
available = set(chr(c) for c in full.getBestCmap())
keep = sorted(chars & available)
opt = subset.Options()
opt.layout_features = ['kern']
opt.name_IDs = [0, 1, 2, 3, 4, 5, 6]
opt.hinting = False
s = subset.Subsetter(opt)
s.populate(text=''.join(keep))
s.subset(full)
full.save('assets/fonts/Jua-subset.ttf')
print('glyphs:', len(TTFont('assets/fonts/Jua-subset.ttf').getBestCmap()))
