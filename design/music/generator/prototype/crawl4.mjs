// Real clicks on the flows added by the last drawings. Usage: node crawl4.mjs <0..3>
import{spawn}from'child_process';import{writeFileSync}from'fs';
const N=+process.argv[2]||0,HP=8770+N,CP=9340+N;
const srv=spawn('python3',['-m','http.server',String(HP),'--bind','127.0.0.1','-d','proto'],{stdio:'ignore'});
const ch=spawn('/Applications/Google Chrome.app/Contents/MacOS/Google Chrome',['--headless=new','--remote-debugging-port='+CP,'--user-data-dir=./chr-proto'+N,'about:blank'],{stdio:'ignore'});
const zz=ms=>new Promise(r=>setTimeout(r,ms));
try{
let t;for(let i=0;i<40;i++){await zz(300);try{t=(await(await fetch(`http://127.0.0.1:${CP}/json`)).json()).find(x=>x.type==='page');if(t)break}catch{}}
const ws=new WebSocket(t.webSocketDebuggerUrl);await new Promise(r=>ws.onopen=r);let id=0;const P=new Map(),errs=[];
ws.onmessage=m=>{const d=JSON.parse(m.data);if(d.id){const done=P.get(d.id);P.delete(d.id);if(typeof done==='function')done(d.result||d.error);}else if(d.method==='Runtime.exceptionThrown')errs.push(d.params.exceptionDetails.exception?.description?.slice(0,300));};
const C=(method,params={})=>new Promise(r=>{P.set(++id,r);ws.send(JSON.stringify({id,method,params}))});
const J=async e=>{const r=await C('Runtime.evaluate',{expression:e,awaitPromise:true,returnByValue:true});if(r.exceptionDetails)errs.push(r.exceptionDetails.exception?.description);return r.result?.value};
const pt=async(x,y)=>{for(const type of['mousePressed','mouseReleased'])await C('Input.dispatchMouseEvent',{type,x,y,button:'left',clickCount:1});await zz(420);};
const click=async re=>{const r=await J(`(()=>{const e=__t.btns().filter(e=>${re}.test(__t.label(e))).map(e=>{const r=e.getBoundingClientRect();return[r.left+r.width/2,r.top+r.height/2,e]}).reverse().find(([x,y,e])=>__t.hit(x,y)===e);return e&&e.slice(0,2)})()`);
 if(!r)return console.log('  NO',String(re),'on',await J('__t.S.now'));await pt(...r);console.log('  '+re,'->',await J('__t.S.now'));};
const first=async()=>{await J(`document.querySelector('#first').click()`);await zz(500);};
const go=async n=>{await J(`__t.go('${n}')`);await zz(400);};
const end=async(n,s)=>{await go(n);const w=await J('[innerWidth/2,innerHeight*.5]');await pt(...w);const r=await J(`(()=>{const b=[...document.querySelectorAll('#end button')].find(b=>b.textContent.includes('${s}'));if(!b)return;const r=b.getBoundingClientRect();return[r.left+r.width/2,r.top+r.height/2]})()`);if(!r)return console.log('  NO end',s);await pt(...r);console.log('  end',s,'->',await J('__t.S.now'));};
await C('Runtime.enable');await C('Page.enable');
const[w,h]=[[1500,950],[956,440],[1180,900],[1500,950]][N];await C('Emulation.setDeviceMetricsOverride',{width:w,height:h,deviceScaleFactor:1,mobile:false});
await C('Page.navigate',{url:`http://127.0.0.1:${HP}/?j#places`});await zz(2500);
const S=[
async()=>{await first();for(const x of[/^Piano$/,/^Jouer Ode/,/^C’est parti/,/^Retour$/,/^Jouer Menuet/,/^Suivant/,/^Suivant/,/^Suivant/,/^Suivant/,/^Terminer/,/^Retour$/,/^Catalogue/,/^Jouer Menuet/,/^Retour$/,/^Mon profil|^Se connecter/])await click(x);
 await go('catalogue-sans-compte');await click(/^J’ai déjà/);await click(/avec Google/);},
async()=>{await go('profil');for(const x of[/^Réglages$/,/^Mon compte$/,/^Confidentialité$/,/^À propos$/,/^Licences/,/^Logiciels/,/^Retour/,/^Retour/,/^Apparence$/,/^Clair$/,/^Sombre$/])await click(x);
 await go('aide');await click(/^La relancer/);await click(/^Passer la visite/);await go('micro-choix');await click(/^Régler le micro/);},
async()=>{await go('catalogue');for(const x of[/^Signaler/,/^Envoyer/,/^Mes partitions/,/^Concert de juin/,/^Favoris/,/^Toutes/,/^Concert de juin/,/^Gérer/,/^Renommer Concert/,/^Annuler/,/^Fermer/,/^Ranger/,/^Annuler/,/^Proposer au/,/^Annuler/,/^Retirer/,/^Annuler/,/^Communauté/,/^Saison en cours/,/^Saison du 2/,/^Sons/,/^Ajouter un son/,/^Annuler|^Fermer/])await click(x);},
async()=>{for(const s of['99 %','97 %','95 %','deux scores','sans compte'])await end('lecteur',s);await click(/^Plus tard/);await go('revoir-retard');for(let i=0;i<5;i++)await click(/^Erreur suivante/);
 await go('places');await click(/^Batterie$/);await click(/^Communauté/);console.log('  rail',await J('__t.btns().slice(0,8).map(__t.label).join()'));writeFileSync('ref/rail.png',Buffer.from((await C('Page.captureScreenshot',{format:'png'})).data,'base64'));
 await click(/^Mon profil/);console.log('  rail',await J('__t.btns().slice(0,8).map(__t.label).join()'));writeFileSync('ref/rail2.png',Buffer.from((await C('Page.captureScreenshot',{format:'png'})).data,'base64'));await click(/^Jouer$/);
 for(const s of['99 %','97 %, aucun','97 %, à 80','81 %','sans compte'])await end('batterie-scene',s);await go('batterie-revoir-retard');await click(/^Erreur suivante/);await click(/^Erreur suivante/);}];
console.log('scenario',N);await S[N]();
// every Discord button answers, in this format
for(const n of['places','accueil-sans-compte','classements-saison','classements-invite','classements-vide','aide','aide-recherche','batterie-accueil','batterie-classements-saison']){await go(n);await J("document.querySelector('#say').textContent=''");await click(/Discord$|^Rejoindre$/);if(!/Discord/.test(await J("document.querySelector('#say').textContent")))console.log('  NO Discord on',n);}
console.log('errors',errs);ws.close();
}finally{ch.kill();srv.kill();}
