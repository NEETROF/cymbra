# usage: approve.py <names file> ; run from the repo root, after refreshing listing.json, listing.drums.json and listing.more.json
import json,hashlib,os,sys
S=os.environ.get('CYMBRA_DESIGN_WORK','design/music/generator/.work')+'/'
A='design/music/approved.json';a=json.load(open(A));idx={x['file']:x for x in a['drawings']}
L={'piano':json.load(open(S+'listing.json')),'drums':json.load(open(S+'listing.drums.json')),'more':json.load(open(S+'listing.more.json'))};C={'piano':json.load(open(S+'out/canvas.piano.json')),'drums':json.load(open(S+'b/canvas.json')),'more':json.load(open(S+'more/project/canvas.json'))}
M={x['path'] for x in L['more']['files']}
for l in open(sys.argv[1]):
    k=l.strip()+'.dc.html';f='project/'+k;doc='more' if f in M else 'drums' if 'batterie' in k else 'piano';on={x['path']:x.get('sha256') for x in L[doc]['files']}
    b=open(S+('more/project/' if doc=='more' else 'up/')+k,'rb').read();h=hashlib.sha256(b).hexdigest();assert on[f]==h,f
    open('design/music/'+f,'wb').write(b);q=C[doc]['boards'][k];e={'file':f,'title':q['title'],**{x:q[x] for x in('page','x','y','w','h')},'sha256':h,'document':doc}
    if f in idx: idx[f].update(e)
    else: a['drawings'].append(e)
for n,l in L.items():
    assert a['documents'][n]['id']==l['slug'];a['documents'][n]['version']=l['version']
open(A,'w').write(json.dumps(a,ensure_ascii=False,indent=2)+'\n');print(len(a['drawings']))
