# builds proto/ : index.html, packs of screens (format x theme x instrument), fonts
# run from the work folder, after index.mjs
import re,json,glob,os,base64,subprocess
A=json.load(open(os.path.join(os.path.dirname(os.path.abspath(__file__)),'../../approved.json')))['drawings']
OK={x['file'][8:-8] for x in A if not x.get('superseded_by')}  # approved and still current
SKIP={'compte-a-rebours','batterie-compte-a-rebours','systeme'}
F={'P':'mobile','T':'tablette','D':'ordinateur'};os.makedirs('proto',exist_ok=True);used=set();man={}
for f,s in F.items():
    packs={}
    for p in glob.glob(f'canvas/project/Refonte-*-{s}.dc.html'):
        n=os.path.basename(p)[8:-len(f'-{s}.dc.html')];th='dark'
        if n.endswith('-clair'): n=n[:-6];th='light'
        if n in SKIP or os.path.basename(p)[:-8] not in OK: continue
        t=open(p).read();b=t.split('</helmet>')[1].split('</x-dc>')[0].strip();used|={ord(c) for c in b if ord(c)>=0xE000}
        ti=re.sub(r'^\d+\. ','',re.search('<title>(.*?)</title>',t)[1]).split(' · ')[0].replace(', thème clair','')
        packs.setdefault((th,'drums' if 'batterie' in n else 'piano'),{})[n]=b
        man.setdefault(n,{'t':ti,'v':[]})['v'].append(f+('l' if th=='light' else 'd'))
    for (th,i),d in packs.items(): json.dump(d,open(f'proto/{f}-{th}-{i}.json','w'),ensure_ascii=False)
u=','.join('U+%X'%c for c in sorted(used));css=''
for fam,src in(('Bravura','Bravura.otf'),('MIcons','MaterialIcons-Regular.otf')):
    o=f'proto-{fam}.woff2'
    subprocess.run(['uvx','--from','fonttools','--with','brotli','pyftsubset','local/'+src,'--unicodes='+u,'--flavor=woff2','--output-file='+o],check=True)
    css+="@font-face{font-family:'%s';src:url(data:font/woff2;base64,%s) format('woff2')}\n"%(fam,base64.b64encode(open(o,'rb').read()).decode())
h=open(os.path.join(os.path.dirname(os.path.abspath(__file__)),'proto.src.html')).read().replace('/*FONTS*/',css).replace('/*MAN*/{}',json.dumps(man,ensure_ascii=False));open('proto/index.html','w').write(h)
print(len(man),{k:os.path.getsize('proto/'+k)//1024 for k in sorted(os.listdir('proto'))})
