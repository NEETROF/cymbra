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
// real clicks
await J(`localStorage.clear()`);await C('Page.navigate',{url:'http://127.0.0.1:8765/?j#places'});await zz(2500);
const click=async re=>{const r=await J(`(()=>{const e=__t.btns().filter(e=>${re}.test(__t.label(e))).map(e=>{const r=e.getBoundingClientRect();return[r.left+r.width/2,r.top+r.height/2,e]}).filter(([x,y,e])=>1).reverse().sort(()=>0).find(([x,y,e])=>{return __t.hit(x,y)===e});return e&&e.slice(0,2)})()`);if(!r)return console.log('NO',String(re),await J(`JSON.stringify(__t.btns().filter(e=>${re}.test(__t.label(e))).map(e=>{const r=e.getBoundingClientRect(),q=document.elementFromPoint(r.left+r.width/2,r.top+r.height/2);return[r.left|0,r.top|0,r.width|0,r.height|0,q&&q.outerHTML.slice(0,160)]}))`),await J('__t.S.now'));await pt(...r);console.log(String(re),'->',await J('__t.S.now'));};
const pt=async(x,y)=>{for(const type of['mousePressed','mouseReleased'])await C('Input.dispatchMouseEvent',{type,x,y,button:'left',clickCount:1});await zz(500);};

const eb=async s=>{const r=await J(`(()=>{const r=[...document.querySelectorAll('#end button')].find(b=>b.textContent.includes('${s}')).getBoundingClientRect();return[r.left+r.width/2,r.top+r.height/2]})()`);await pt(...r);console.log(s,'->',await J('__t.S.now'));};

const other=async()=>{const r=await J(`(()=>{const e=[...document.querySelectorAll('.other')].map(e=>e.getBoundingClientRect()).find(r=>r.width);return e&&[e.left+e.width/2,e.top+e.height/2]})()`);if(!r)return console.log('NO other');await pt(...r);};
await click(/^Reprendre/);await click(/^Lecture/);await pt(620,230);await shot('q1');
let k=0;for(const x of['place se','maîtrisé','retravailler','seule main','badge','niveau','sans compte']){await eb(x);await shot('b'+k++);if(/badge|niveau/.test(x)){await zz(2600);console.log('  puis',await J('__t.S.now'));}await other();}
await shot('q2');await eb('Retourner');await J(`__t.go('batterie-scene')`);await zz(600);await pt(480,120);await eb('partie');await other();await eb('place se');await click(/^Fermer/);await J(`__t.go('batterie-bilan')`);await zz(500);
await view(1180,900);await zz(900);await shot('q3');await other();await shot('q4');
console.log('errors',errs);ws.close();
}finally{ch.kill();srv.kill();}
