import sys, os, xml.etree.ElementTree as ET
t=ET.parse(sys.argv[1]); out=sys.argv[2]
os.makedirs(out,exist_ok=True)
tree=open(os.path.join(out,'_tree.txt'),'w')
def name(it):
    for p in it.find('Properties'):
        if p.get('name')=='Name': return p.text or ''
    return ''
def walk(it,path,depth):
    cls=it.get('class'); n=name(it); p=path+'/'+n
    tree.write('  '*depth+f'{n} [{cls}]\n')
    if cls in('Script','LocalScript','ModuleScript'):
        src=''
        for pr in it.find('Properties'):
            if pr.get('name')=='Source': src=pr.text or ''
        fp=os.path.join(out,p.strip('/')+{'Script':'.server.lua','LocalScript':'.client.lua','ModuleScript':'.lua'}[cls])
        os.makedirs(os.path.dirname(fp),exist_ok=True); open(fp,'w').write(src)
    for c in it.findall('Item'): walk(c,p,depth+1)
for it in t.getroot().findall('Item'): walk(it,'',0)
