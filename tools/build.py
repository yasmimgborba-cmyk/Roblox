"""Rebuild the place: original .rbxlx + edited scripts in src/ + structural patches.
usage: python3 tools/build.py original.rbxlx src/ out.rbxlx"""
import sys, os, copy, xml.etree.ElementTree as ET
inp, srcdir, out = sys.argv[1:4]
tree = ET.parse(inp); root = tree.getroot()
EXT = {'Script': '.server.lua', 'LocalScript': '.client.lua', 'ModuleScript': '.lua'}
def props(it): return it.find('Properties')
def name(it):
    for p in props(it):
        if p.get('name') == 'Name': return p.text or ''
    return ''
def child(it, n): return next((c for c in it.findall('Item') if name(c) == n), None)
changed = 0
def walk(it, path):
    global changed
    cls = it.get('class'); p = path + '/' + name(it)
    if cls in EXT:
        f = os.path.join(srcdir, p.strip('/') + EXT[cls])
        if os.path.exists(f):
            new = open(f).read()
            for pr in props(it):
                if pr.get('name') == 'Source' and (pr.text or '') != new:
                    pr.text = new; changed += 1
    for c in it.findall('Item'): walk(c, p)
for it in root.findall('Item'): walk(it, '')
print('scripts updated:', changed)
tree.write(out, encoding='utf-8', xml_declaration=False)
