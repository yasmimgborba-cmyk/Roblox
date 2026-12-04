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
seen = {}
def walk(it, path):
    global changed
    cls = it.get('class'); p = path + '/' + name(it)
    seen[p.strip('/')] = it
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
# New script files in src/ that do not exist in the place yet -> create them.
import uuid
for dp, _, files in os.walk(srcdir):
    for f in files:
        for cls, ext in EXT.items():
            if f.endswith(ext) and not (cls == 'ModuleScript' and (f.endswith('.server.lua') or f.endswith('.client.lua'))):
                rel = os.path.relpath(os.path.join(dp, f), srcdir)[:-len(ext)]
                if rel in seen or os.path.basename(rel).startswith('_'): continue
                parent = seen.get(os.path.dirname(rel))
                if parent is None: print('NO PARENT for', rel); continue
                item = ET.SubElement(parent, 'Item', {'class': cls, 'referent': 'RBX' + uuid.uuid4().hex.upper()})
                pr = ET.SubElement(item, 'Properties')
                ET.SubElement(pr, 'string', {'name': 'Name'}).text = os.path.basename(rel)
                ET.SubElement(pr, 'ProtectedString', {'name': 'Source'}).text = open(os.path.join(dp, f)).read()
                seen[rel] = item; print('created', cls, rel)
tree.write(out, encoding='utf-8', xml_declaration=False)
