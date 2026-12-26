import{spawn}from'child_process';import{writeFileSync}from'fs';
const srv=spawn('python3',['-m','http.server','8765','--bind','127.0.0.1','-d','proto'],{stdio:'ignore'});
const ch=spawn('/Applications/Google Chrome.app/Contents/MacOS/Google Chrome',['--headless=new','--remote-debugging-port=9333','--user-data-dir=./chr-proto','--window-size=900,420','about:blank'],{stdio:'ignore'});
const zz=ms=>new Promise(r=>setTimeout(r,ms));
try{
let t;for(let i=0;i<40;i++){await zz(300);try{t=(await(await fetch('http://127.0.0.1:9333/json')).json()).find(x=>x.type==='page');if(t)break}catch{}}
const ws=new WebSocket(t.webSocketDebuggerUrl);await new Promise(r=>ws.onopen=r);let id=0;const P=new Map(),errs=[];ws.onmessage=m=>{const d=JSON.parse(m.data);if(d.id){const done=P.get(d.id);P.delete(d.id);if(typeof done==='function')done(d.result||d.error);}else if(d.method==='Runtime.exceptionThrown')errs.push(d.params.exceptionDetails.exception?.description?.slice(0,300));};
const C=(method,params={})=>new Promise(r=>{P.set(++id,r);ws.send(JSON.stringify({id,method,params}))});
const J=async e=>{const r=await C('Runtime.evaluate',{expression:e,awaitPromise:true,returnByValue:true});if(r.exceptionDetails)errs.push(r.exceptionDetails.exception?.description);return r.result?.value};
const view=(w,h)=>C('Emulation.setDeviceMetricsOverride',{width:w,height:h,deviceScaleFactor:1,mobile:false});
const shot=async n=>writeFileSync('ref/'+n+'.png',Buffer.from((await C('Page.captureScreenshot',{format:'png'})).data,'base64'));
await C('Runtime.enable');await C('Page.enable');await view(956,440);await C('Page.navigate',{url:'http://127.0.0.1:8765/'});await zz(3000);
const crawl=await J(`(async()=>{const{S,MAN,btns,link,label,show,nm,size}=__t,un={},bad=[],reach=new Set();
for(const f of['P','T','D']){S.fmt=f;size();for(const n of Object.keys(MAN)){if(!MAN[n].v.some(v=>v[0]===f))continue;await show(n);if(S.now!==n){bad.push(f+' not shown '+n);continue;}
 const all=btns();for(const e of all){const bb=e.getBoundingClientRect();if(link(e,all)&&__t.hit(bb.left+bb.width/2,bb.top+bb.height/2)!==e)(S.cov||={})[f+' '+n]=((S.cov||{})[f+' '+n]||'')+label(e).slice(0,22)+'|';const s=JSON.stringify(S);let t=link(e,all);if(typeof t==='function')t=t();if(!t){const l=label(e);(un[n]||={})[l||'?']=1;}else{t=nm(t);reach.add(t);if(!MAN[t])bad.push(n+' > '+label(e)+' > '+t);else if(!MAN[t].v.some(v=>v[0]===f))bad.push(f+' '+n+' > '+label(e)+' > '+t+' (absent)');}Object.assign(S,JSON.parse(s));}}}
 const cov=S.cov;delete S.cov;return{cov,un:Object.fromEntries(Object.entries(un).map(([k,v])=>[k,Object.keys(v).slice(0,14)])),bad:[...new Set(bad)],unreach:Object.keys(MAN).filter(n=>!reach.has(n))}})()`);
console.log(JSON.stringify(crawl.bad));console.log('COVERED',JSON.stringify(crawl.cov,null,0));console.log('UNREACH',crawl.unreach.join(' '));for(const[k,v]of Object.entries(crawl.un))console.log(k,'::',v.join(' | '));
// real clicks
await J(`localStorage.clear()`);await C('Page.navigate',{url:'http://127.0.0.1:8765/?j#places'});await zz(2500);
const click=async re=>{const r=await J(`(()=>{const e=__t.btns().filter(e=>${re}.test(__t.label(e))).map(e=>{const r=e.getBoundingClientRect();return[r.left+r.width/2,r.top+r.height/2,e]}).filter(([x,y,e])=>1).reverse().sort(()=>0).find(([x,y,e])=>{return __t.hit(x,y)===e});return e&&e.slice(0,2)})()`);if(!r)return console.log('NO',String(re),await J(`JSON.stringify(__t.btns().filter(e=>${re}.test(__t.label(e))).map(e=>{const r=e.getBoundingClientRect(),q=document.elementFromPoint(r.left+r.width/2,r.top+r.height/2);return[r.left|0,r.top|0,r.width|0,r.height|0,q&&q.outerHTML.slice(0,160)]}))`),await J('__t.S.now'));await pt(...r);console.log(String(re),'->',await J('__t.S.now'));};
const pt=async(x,y)=>{for(const type of['mousePressed','mouseReleased'])await C('Input.dispatchMouseEvent',{type,x,y,button:'left',clickCount:1});await zz(500);};

const eb=async s=>{const r=await J(`(()=>{const r=[...document.querySelectorAll('#end button')].find(b=>b.textContent.includes('${s}')).getBoundingClientRect();return[r.left+r.width/2,r.top+r.height/2]})()`);await pt(...r);console.log(s,'->',await J('__t.S.now'));};
const T=[[/^Reprendre/,/^Lecture/,/^Réglages, /,/^Main droite/,/^Reprendre/],'end:seule main',[/voir mes scores/,/^Retour/,/^Reprendre/,/^Lecture/],'end:place se',[/^Choisir un morceau/,/^Jouer$/,/^Retour/,/^Catalogue/,/^Jouer$/,/^Échanger Frère/,/^Retour/],'go:places',[/^Ma série/,/^Fermer/,/^Mon profil/,/badges/,/^Retour/,/^Instrument/,/^Régler le kit/,/^Régler les 2/]];
await pt(1,1);const field=()=>pt(620,230);
for(const s of T){if(String(s).startsWith('go:')){await J(`__t.go('${s.slice(3)}')`);await zz(600);}else if(typeof s==='string'){await field();if(s==='end:seule main')await shot('q3');await eb(s.slice(4));}else for(const x of s){if(String(x)==='/^Main droite/')await zz(200);await click(x);}}
await J(`document.querySelector('#first').click()`);await zz(600);await shot('q1');for(const x of[/^Piano/,/^Jouer Ode/,/^C’est parti/,/^Lecture/])await click(x);await shot('q2');
await view(1500,950);await zz(900);await J(`document.querySelector('#home').click()`);await zz(900);const w=await J(`(()=>{const e=[...document.querySelectorAll('#stage div')].filter(e=>/^Cette semaine/.test(e.textContent.trim())).pop().getBoundingClientRect();return[e.left+9,e.top+9]})()`);await pt(...w);console.log('week ->',await J('__t.S.now'));await click(/^Fermer/);await click(/^Reprendre Gym/);await click(/^Retour$/);await shot('q4');
console.log('errors',errs);ws.close();
}finally{ch.kill();srv.kill();}
