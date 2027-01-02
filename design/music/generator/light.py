# Light versions made after the dark ones (document "light" of approved.json).
# usage: light.py <light work folder>, from the repo root, after two runs of new.mjs: one normal,
# in CYMBRA_DESIGN_WORK, and one with CYMBRA_LIGHT=1, in the folder given here.
# Copies each drawing of the light run next to the others, under its light name and title.
import json,os,re,sys
O=os.environ.get('CYMBRA_DESIGN_WORK','design/music/generator/.work')+'/';L=sys.argv[1]+'/';n=0
for x in json.load(open('design/music/approved.json'))['drawings']:
    # the light windows over the player are kept in another document, for want of room
    if x['document']!='light' and '-quitter-' not in x['file']: continue
    k=x['file'][8:-8];src=next((s for s in (k.replace('-clair',''),k) if os.path.exists(f'{L}canvas/project/{s}.dc.html')),None)
    if not src and '-clair' not in k: continue  # a dark drawing kept in that document for want of room
    for d,e in (('canvas/project/','.dc.html'),('local/','.html')):
        s=re.sub('<title>.*?</title>',lambda m:f"<title>{x['title']}</title>",open(L+d+src+e).read(),count=1);open(O+d+k+e,'w').write(s)
    n+=1
print(n)
