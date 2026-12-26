import fs from 'fs';
import {data,page,T,I,B,R,SVG,BV,L,E,RC,G,F,engraver,arabesqueSystems,n} from './lib.mjs';
const c={bg:'#0B1326',low:'#060E20',cl:'#131B2E',hi:'#222A3D',on:'#DAE2FD',onv:'#CCC3D8',ol:'#958DA1',olv:'#4A4455',pr:'#D2BBFF',pc:'#7C3AED',te:'#44E2CD',ok:'#4EDEA3',er:'#FFB4AB',BL:'#7FB2FF',AM:'#FFB454'};
const YP={D:0,T:1020,P:2172}; let col=0; const X0=i=>i*1520;
const put=(f,name,i,bg,body)=>page(i===0&&f==='D'?'Main':`${name}-${{D:'ordinateur',T:'tablette',P:'mobile'}[f]}`,{title:`${i+1}. ${LBL[i]} · ${F[f].n}`,w:F[f].w,h:F[f].h,bg,body,x:X0(i),y:YP[f],pg:'actuel'});
const LBL=['Bibliothèque','Lecteur, cascade','Lecteur, portée','Parcours','Choisir un passage','Batterie, cascade','Batterie, portée','Batterie, scène','Bilan de fin de morceau','Catalogue','Profil','Profil, plus bas','Sons'];
const fw={D:600,T:400,P:400};
// ---------- library
const covers=[
 {t:'Ode to Joy (theme)',s:'Ludwig van Beethoven',lv:0,g:['#123A2C','#4EDEA3'],blobs:[[.7,.2,.3],[.62,.78,.28],[.45,.62,.2]],by:.62,a:.05,fr:2,cr:.43},
 {t:'Twinkle, Twinkle, Little Star',s:'Traditional',lv:0,g:['#241645','#47E1BE'],blobs:[[.28,.72,.33],[.35,.9,.36],[.62,.35,.2]],by:.685,a:.05,fr:2,cr:.305},
 {t:'Minuet in G (BWV Anh. 114)',s:'Christian Petzold',lv:1,g:['#3B1E6E','#6875E2'],blobs:[[.93,.45,.3],[.4,.75,.2],[.86,.7,.22]],by:.575,a:.1,fr:3,cr:.376,m:[[.32,.27],[.65,.3]]},
 {t:'Arabesque, L. 66 No. 1 in E Major',s:'Claude Debussy',lv:1,g:['#3A1220','#BE958D'],blobs:[[.6,.3,.33],[.75,.75,.3]],by:.64,a:.1,fr:3,cr:.235,m:[[.29,.38],[.69,.31]]}];
function card(k,x,y,w,clip,ht){const v=covers[k],h=w/1.4545,H=w/.78,q=v.lv,cc=q?c.te:c.ok; let d='';for(let i=0;i<=80;i++){const X=i/80*w;d+=(i?'L':'M')+n(X)+' '+n(h*v.by-h*v.a*(1+.15*q)*Math.cos(2*Math.PI*v.fr*(i/80-v.cr)));}
 const vis=Math.min(H,clip-y);
 return R(x,y,w,vis,`background: ${c.cl}; border-radius: ${vis<H?'18px 18px 0 0':'18px'}; overflow: hidden`,
 SVG(0,0,w,H,`<defs><linearGradient id="g${k}" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="${v.g[0]}"/><stop offset="1" stop-color="${v.g[1]}"/></linearGradient><filter id="b${k}" x="-60%" y="-60%" width="220%" height="220%"><feGaussianBlur stdDeviation="18"/></filter></defs>`+RC(0,0,w,h,`fill="url(#g${k})"`)+v.blobs.map(b=>E(b[0]*w,b[1]*h,b[2]*h*1.1,b[2]*h*1.1,`fill="#fff" fill-opacity=".1" filter="url(#b${k})"`)).join('')+`<path d="${d}" fill="none" stroke="#fff" stroke-opacity="${.16+.05*q}" stroke-width="${2+.4*q}"/>`+(v.m||[]).map(m=>`<text x="${n(m[0]*w)}" y="${n(m[1]*h+7)}" font-size="20" fill="#fff" fill-opacity=".22" text-anchor="middle">♫</text>`).join('')+`<text x="${n(w/2)}" y="${n(h/2+21)}" font-size="60" fill="#fff" fill-opacity=".18" text-anchor="middle">♪</text>`,`0 0 ${n(w)} ${n(H)}`)
 +R(10,10,q?111:83,24,`border-radius: 8px; border: 1px solid ${cc}99; background: ${cc}2E; color: ${cc}; font-size: 10px; font-weight: 800; letter-spacing: 1px; line-height: 22px; text-align: center`,q?'INTERMÉDIAIRE':'DÉBUTANT')
 +B(w-ht,ht,24,'heart',c.er,'Retirer des favoris',40,' background: rgba(0,0,0,.28); border-radius: 50%;')
 +(vis>h+20?`<div style="position: absolute; left: 14px; right: 14px; top: ${n(h+12)}px"><div style="font-size: 16px; line-height: 18.5px; font-weight: 700; letter-spacing: .3px; color: ${c.on}">${v.t}</div><div style="margin-top: 4px; font-size: 13px; letter-spacing: .2px; color: ${c.onv}">${v.s}</div></div>`:''));}
{const P={D:{x0:16,x1:1424,ty:28,bar:110,sw:68,ic:[1147,1187,1227,1267],lg:[1309,1325],cy:138,vr:1420,cd:158,h1:267,g1:286,cw:268.8,h2:661,g2:680,clip:900,z:18},
 T:{x0:16,x1:1360,ty:60,bar:142,sw:96,ic:[1055,1103,1151,1199],lg:[1244,1261],cy:178,vr:1356,cd:206,h1:315.5,g1:334,cw:324,h2:780,g2:798.5,clip:1007,z:18},
 P:{x0:78,x1:878,ty:28,bar:110,sw:64,ic:[573,621,669,717],lg:[762,779],cy:146,vr:874,cd:174.5,h1:283.5,g1:302,cw:256,clip:419,z:18}};
 for(const f in P){const p=P[f],W=F[f].w,ls=f==='D'?0:.3; let b=R(0,0,W,p.bar,`background: ${c.low}`)+T(p.x0,p.ty,'Cymbra — Bibliothèque de partitions',{z:22,tag:'h1',ls:f==='D'?.5:-.3})
 +['search','swipe','board','lib'].map((i,k)=>B(p.ic[k],p.ty,24,i,c.on,['Catalogue','Noter des partitions','Classements','Sons'][k],40)).join('')
 +I(p.lg[0],p.ty,18,'login',c.pc)+T(p.lg[1],p.ty,'Se connecter',{w:fw[f],c:c.pc,ls:.3,tag:'button'})
 +R(p.x0,p.sw,216,32,`border: 1px solid ${c.on}; border-radius: 16px; background: ${c.hi}; overflow: hidden; display: flex; font-size: 14px; font-weight: ${fw[f]}`,
  `<button style="width: 108px; background: ${c.pc}; color: #EDE0FF; display: flex; align-items: center; justify-content: center; gap: 8px; border-right: 1px solid ${c.on}">${G('piano',18,'#EDE0FF')}Piano</button><button style="flex: 1; color: ${c.onv}; display: flex; align-items: center; justify-content: center; gap: 8px">${G('album',18,c.onv)}Batterie</button>`)
 +T(p.x0,p.cy,'Cours',{z:18,w:800,tag:'h2',ls})+T(p.vr,p.cy,'Voir le parcours',{w:fw[f],c:c.te,a:'r',ls})
 +R(p.x0,p.cd,p.x1-p.x0,78,`background: ${c.hi}; border: 1px solid ${c.pr}59; border-radius: 14px`)
 +R(p.x0+15,p.cd+16,46,46,`background: ${c.pr}26; border-radius: 50%`)+I(p.x0+38,p.cd+39,26,'play',c.pr)
 +T(p.x0+73,p.cd+23.5,'La pulsation et le rythme',{z:12,w:600,c:c.onv,ls:ls||.2})+T(p.x0+73,p.cd+40.5,'La noire et la blanche',{z:15,w:700,ls:ls||.2})
 +R(p.x0+73,p.cd+58,p.x1-p.x0-88,6,`background: ${c.bg}; border-radius: 6px; overflow: hidden`,`<div style="width: 16.67%; height: 6px; background: ${c.pr}"></div>`)
 +T(p.x0,p.h1,'Débutant',{z:15,w:800,c:c.pr,ls:.5,tag:'h2'})+card(0,p.x0,p.g1,p.cw,p.clip,f==='D'?24:28)+card(1,p.x0+p.cw+16,p.g1,p.cw,p.clip,f==='D'?24:28)
 +(p.g2?T(p.x0,p.h2,'Intermédiaire',{z:15,w:800,c:c.pr,ls:.5,tag:'h2'})+card(2,p.x0,p.g2,p.cw,p.clip,f==='D'?24:28)+card(3,p.x0+p.cw+16,p.g2,p.cw,p.clip,f==='D'?24:28):'');
 put(f,'Bibliotheque',0,c.bg,b);}}
// ---------- player chrome
const PL={D:{hx:0,hw:1440,ht:0,hh:67,bk:36,cy:33.5,tx:72,ty:25.5,sy:46.5,tz:18,sz:12,ax:0,aw:1342,k:1,rail:[1346,323,90,322],rc:1391,ry:[358,412,452,508,538,568,616],pr:26,bot:900},
 T:{hx:0,hw:1376,ht:32,hh:104,bk:40,cy:68,tx:80,ty:59,sy:81,tz:18,sz:11.8,ax:0,aw:1278,k:1,rail:[1282,375,90,362],rc:1327,ry:[410,468,516,580,614,648,704],pr:26,bot:1007},
 P:{hx:62,hw:832,ht:0,hh:60.5,bk:96,cy:30,tx:128,ty:22.5,sy:41,tz:15.5,sz:11,ax:62,aw:778,k:.857,rail:[844,105,46,291],rc:867,ry:[132,176,216,264,294,324,368],pr:19,bot:440}};
const CH={D:[[754,106],[868,115],[991,109],1126,1169,[1195,229]],T:[[726,98],[831,107],[945,101],1074,1121,[1148,212]],P:[[510,58],[574,43],[623,89],736,777,[801,83]]};
const CG={D:[[754,94],[855,103],[965,103],1091,1130,[1152,272]],T:[[726,87],[820,95],[921,96],1041,1083,[1108,252]],P:[[510,51],[567,39],[611,83],715,752,[773,111]]};
function chrome(f,{title,sel,acc,x,tempo,drums}){const p=PL[f],q=(drums?CG:CH)[f],ph=f==='P',ls=f==='D'?.1:.45,small=drums?(f==='D'?11.5:f==='T'?10.5:9):(f==='D'?12.3:f==='T'?11.2:10.5),hh=drums&&f!=='D'?22:ph?24:29;
 const segs=ph?(drums?['ar','water','note']:['water','note']):(drums?['Scène','Cascade','Portée','Partition']:['Cascade','Portée','Partition']);const names=drums?['Scène','Cascade','Portée']:['Cascade','Portée'];
 const box=(a,h,st,i,g=6)=>R(a[0],p.cy-h/2,a[1],h,st+`; display: flex; align-items: center; justify-content: center; gap: ${g}px; font-size: ${small}px; font-weight: ${fw[f]}; letter-spacing: ${ls/2}px; white-space: nowrap; color: ${f==='D'?c.on:'#C3C6DE'}`,i);
 const [rx,ry,rw,rh]=p.rail,Y=p.ry;
 return R(p.hx,p.ht,p.hw,p.hh-p.ht+.5,`background: ${c.low}; border-bottom: 1px solid ${c.olv}`)+B(p.bk,p.cy,24,'back',c.on,'Retour',40)
 +T(p.tx,p.ty,'Cymbra Music',{z:p.tz,w:800,c:c.pr,ls:ls+.2,tag:'h1'})+T(p.tx,p.sy,'Lecture en cours : '+title,{z:p.sz,w:f==='D'?500:400,c:f==='D'?c.on:c.onv,ls})
 +box(q[0],hh,`border: 1.5px solid ${c.pr}; border-radius: 16px; background: linear-gradient(90deg, #4C4568 ${acc}%, #2A3047 ${acc}%); padding: 0 6px`,`<span style="width: 7px; height: 7px; border-radius: 50%; background: ${c.pr}"></span><span style="flex: 1; text-align: center; font-weight: ${f==='D'?700:500}; color: ${c.on}; font-size: ${small+(ph?.5:1)}px">${acc}%</span>${ph?'':`<span style="font-size: ${small-1.5}px; color: ${c.pr}">×${x}</span>`}`)
 +box(q[1],hh+(ph?1:4),`border: 1px solid ${c.ok}99; border-radius: 8px; background: ${c.hi}`,`<span style="width: 8px; height: 8px; border-radius: 50%; background: ${c.ok}; box-shadow: 0 0 6px ${c.ok}B3"></span>${G('usb',ph?12:14,c.ok)}${ph?'':'Connecté'}`)
 +box(q[2],hh+(ph?3:4),`border-radius: 8px; background: ${c.hi}`,`${G('speed',ph?12:15,c.onv)}Tempo : ${tempo}`)
 +B(q[3],p.cy,drums||ph?18:21,'audio',c.on,'Métronome et son',36)+B(q[4],p.cy,drums||ph?18:21,'tune',c.on,'Réglages',36)
 +box(q[5],hh,`border: 1px solid ${c.on}; border-radius: 16px; background: ${c.hi}; overflow: hidden; `,segs.map((s,i)=>`<button ${ph?`aria-label="${names[i]}"`:''} style="flex: 1 1 0; min-width: 0; height: 100%; ${i<segs.length-1?`border-right: 1px solid ${c.on}; `:''}${i===sel?`background: ${c.pc}; color: #060E20`:`color: ${c.on}`}">${ph?G(s,14,i===sel?'#060E20':c.on):s}</button>`).join(''),0)
 +R(rx,ry,rw,rh,`background: ${c.hi}; border: 1px solid ${c.olv}; border-radius: ${rw/2}px`)
 +R(p.rc-p.pr,Y[0]-p.pr,p.pr*2,p.pr*2,`background: ${c.pc}; border-radius: 50%`)+B(p.rc,Y[0],ph?22:28,'pause','#fff','Pause')
 +B(p.rc,Y[1],22,'rew',c.on,'Reculer',36)+B(p.rc,Y[2],20,'prev',c.on,'Revenir au début',36)+B(p.rc,Y[3],22,'add',c.onv,'Accélérer',34)
 +T(p.rc,Y[4],ph?'100%':'100% SPD',{z:14,w:f==='D'?700:500,a:'c',ls:.3})+B(p.rc,Y[5],22,'rem',c.onv,'Ralentir',34)
 +(ph?B(p.rc,Y[6],22,'hour',c.te,'Mode attente',40):I(p.rc-21,Y[6],17,'hour',c.te)+T(p.rc-4,Y[6],'Wait',{z:14,w:fw[f],c:c.te,ls:.3}));}
// keyboard
function keyboard(f,active){const p=PL[f],y=f==='D'?750:f==='T'?855:333.5,h=(f==='D'?900:f==='T'?1007:440)-y,ww=p.aw/43,s=[]; const ph=f==='P';
 s.push(RC(p.ax,y-5,p.aw,5,`fill="${c.hi}"`)+RC(p.ax,y-5,active.prog*p.aw,4,`fill="${c.te}"`));
 for(let i=0;i<43;i++)s.push(`<path d="M${n(p.ax+i*ww)} ${n(y)}h${n(ww)}v${n(h-3)}q0 3 -3 3h${n(-(ww-6))}q-3 0 -3 -3z" fill="#fff" stroke="#E2E8F0" stroke-width="1"/>`);
 const gl=`<filter id="kg" x="-100%" y="-40%" width="300%" height="180%"><feGaussianBlur stdDeviation="9"/></filter>`;
 const ax=p.ax+active.i*ww;
 if(!active.black)s.push(gl,RC(ax-2,y+4,ww+4,h,`fill="${c.AM}" fill-opacity=".75" filter="url(#kg)"`),RC(ax,y,ww,h,`fill="#FFCB87"`));
 for(let o=0;o<6;o++)[1,2,4,5,6].forEach(b=>{const on=active.black&&o*7+b===active.i,bx=p.ax+(o*7+b)*ww-ww*.3;
  if(on)s.push(gl,RC(bx-3,y,ww*.6+6,h*.62+4,`fill="${c.BL}" filter="url(#kg)"`));
  s.push(`<path d="M${n(bx)} ${n(y)}h${n(ww*.6)}v${n(h*.62-3)}q0 3 -3 3h${n(-(ww*.6-6))}q-3 0 -3 -3z" fill="${on?c.BL:'#1E293B'}"/>`);});
 for(let o=0;o<7;o++){const x=p.ax+o*7*ww+ww/2; s.push(`<text x="${n(x)}" y="${n(y+h-(ph?3.5:5))}" font-size="${ph?6.5:9.5}" font-weight="600" fill="${o===3?c.pc:'#64748B'}" text-anchor="middle">Do${o+1}</text>`); if(o===3)s.push(E(x,y+h-(ph?14:18),2,2,`fill="${c.pc}"`));}
 const lx=active.black?ax:ax+ww/2;
 s.push(active.black||ph?`<text transform="translate(${n(lx+(ph?4:5))} ${n(active.black?y+h*(ph?.52:.54):y+h-12)}) rotate(-90)" font-size="${ph?(active.black?9:15):14}" font-weight="800" fill="#060E20">${active.l}</text>`:`<text x="${n(lx)}" y="${n(y+h-26)}" font-size="16" font-weight="800" fill="#060E20" text-anchor="middle">${active.l}</text>`);
 // last hit ring
 const r=ph?16:17.5,hx=p.ax+active.ring*ww+ww/2,hy=y-(ph?6:7);
 return SVG(p.ax,y-34,p.aw,h+34,`<defs><clipPath id="rg">${RC(p.ax,y-40,p.aw,35,'')}</clipPath></defs><g clip-path="url(#rg)">${E(hx,hy,r,r,`fill="none" stroke="${c.ok}" stroke-opacity=".45" stroke-width="2"`)}${E(hx,hy+1,r/2,r/2,`fill="${c.ok}" fill-opacity=".2"`)}</g>`+s.join(''),null,'Clavier de piano');}
// cascade
for(const f of ['D','T','P']){const p=PL[f],ww=p.aw/43,ph=f==='P',bot=f==='D'?745:f==='T'?851:329,st=f==='D'?50.1:f==='T'?55.6:19.95,h=f==='D'?47:f==='T'?52.5:17; const s=[`<defs><filter id="gl" x="-120%" y="-60%" width="340%" height="220%"><feGaussianBlur stdDeviation="8"/></filter></defs>`];
 const seq=[[19,0,'#FCCF97'],[22,1,0],[25,1,0],[26,0,1],[29,1,1],[30,1,1],[30,0,1],[27,0,1],[26,1,1],[23,0,0],[20,0,0],[19,1,0],[18,1,0],[18,1,0],[19,0,0]];
 const row=[0,1,2,3,4,5,6,7,8,9,10,11,12,13,13.03];
 seq.forEach(([i,bl,k],j)=>{const w=bl?ww*.5:ww*.76,x=p.ax+(bl?i:i+.5)*ww-w/2,yb=bot-row[j]*st-(j?.7:0),cc=typeof k==='string'?k:k?c.BL:c.AM,base=j?({1:'#6FA0EE',0:'#EFA94E'})[k]:'#F0C38E';
  s.push(RC(x-1,yb-h+2,w+2,h,`rx="4" fill="${cc}" fill-opacity=".7" filter="url(#gl)"`),RC(x,yb-h,w,h,`rx="${ph?4:3.5}" fill="${base}" stroke="#0B1326" stroke-width="1.6"`),RC(x+1.5,yb-4,w-3,3,`rx="1.5" fill="#fff" fill-opacity=".6"`));});
 put(f,'Lecteur-cascade',1,c.bg,SVG(p.ax,p.hh,p.aw,bot+1-p.hh,s.join(''),null,'Notes qui tombent vers le clavier')+keyboard(f,{i:19,l:'La',ring:20,prog:.009})+chrome(f,{title:'Arabesque No. 1 in E Major',sel:0,acc:{D:98,T:93,P:91}[f],x:12,tempo:90}));}
// staff
for(const f of ['D','T','P']){const p=PL[f],k=p.k,ph=f==='P';
 const X=f==='D'?x=>x:f==='T'?x=>319.5+(x-335.5)*.952:x=>256.5+(x-335)*.5125, Y=f==='D'?y=>y:f==='T'?y=>y+71.5:y=>113+(y-310)*.857;
 const cl={ink:c.onv,stem:'#A89FB6',beam:'#9F96AF',line:'#7C778B',bar:'#7C778B',slur:'#8C8599'}; const e=engraver({X,Y,k,col:cl}); const q=x=>f==='P'?62+x*k:x; const {N,V,M,led,rest,slur,o}=e;
 const xs=f==='D'?[48,1294]:f==='T'?[48,1230]:[110,791];
 [310,454].forEach(y=>{e.staff(xs[0],xs[1],y);e.clef(q(6),y,'G');e.key4(q(39),y);e.time(q(91),y);});
 o.push(`<g clip-path="url(#cs)">`);rest(121,334);
 if(ph){led(175,514);M([[175,514],[229,496]],456,c.AM,1);}else{led(121,514);led(121,526);led(175,514);M([[122,526],[175,514],[229,496]],456,c.AM,1);}
 o.push('</g>');
 const pl=X(335.5);o.push(E(pl,Y(328),15*k,15*k,`fill="${c.BL}" fill-opacity=".8" filter="url(#gl)"`));
 M([[282,340],[335,328],[388,322]],381,c.BL,0);M([[442,316],[495,334],[548,346]],387,c.BL,0);rest(601,334);rest(281,478);rest(441,478);
 led(655,514);led(708,514);led(708,526);M([[601,502],[655,520],[708,532]],462,c.AM,1);
 V(746,310,502,cl.bar);rest(761,334);
 [[0,466],[320,472]].forEach(([d,y])=>{V(754+d,y,y+41,c.AM);led(868+d,442);led(921+d,442);M([[761+d,y],[815+d,454],[868+d,442]],402,c.AM,1);V(928+d,442,402,c.AM);N(921+d,442,c.AM);slur(875+d,448,914+d,448,7);
  V(928+d,328,288,c.BL);});
 M([[921,328],[974,352],[1027,340]],393,c.BL,0);V(1088,310,270,c.BL);V(1074,340,381,c.BL);N(1081,310,c.BL);N(1081,340,c.BL);slur(1034,335,1074,335,-7);
 M([[1240,328],[1294,352],[1347,340]],393,c.BL,0);if(!ph)slur(1247,335,1347,342,6);else{slur(1247,335,1390,333,6);o.push(L(791,Y(310),791,Y(502),cl.bar,1.2));}
 o.push(L(pl,Y(292),pl,Y(520),'#44E2CD',2),`<ellipse cx="${n(pl)}" cy="${n(Y(328))}" rx="${n(7.9*k)}" ry="${n(5.7*k)}" transform="rotate(-20 ${n(pl)} ${n(Y(328))})" fill="#C3DAFF"/>`);
 const top=p.hh,bot=f==='D'?745:f==='T'?851:329;
 put(f,'Lecteur-portee',2,c.bg,SVG(p.ax,top,p.aw,bot-top,`<defs><filter id="gl" x="-120%" y="-120%" width="340%" height="340%"><feGaussianBlur stdDeviation="7"/></filter><clipPath id="cs">${RC(ph?166:121.5,0,900,900,'')}</clipPath></defs>`+RC(p.ax,top,p.aw,bot-top,`fill="${c.cl}"`)+o.join(''),null,'Portée de piano qui défile')+keyboard(f,{i:29,black:1,l:'Do♯',ring:26,prog:.012})+chrome(f,{title:'Arabesque No. 1 in E Major',sel:1,acc:{D:97,T:92,P:91}[f],x:16,tempo:90}));}
// path
{const U=[['La portée et tes premières notes',0xE050,6,['Le piano et le do central','La portée','La clé de sol','Do, ré, mi','Fa et sol','Bilan : tes cinq premières notes']],['La pulsation et le rythme',0xE1D5,1,['La pulsation','La noire et la blanche','La ronde et la mesure','Les silences','La mesure à trois temps','Bilan : le rythme']],['Toute la clé de sol',0xE062,0,['La et si']]];
 const P={D:{x0:16,x1:1424,bar:56,ty:28,bk:28,clip:900},T:{x0:16,x1:1360,bar:88,ty:60,bk:28,clip:1007},P:{x0:78,x1:878,bar:56,ty:28,bk:90,clip:419}};
 for(const f in P){const p=P[f],ls=f==='D'?0:.5;let y=p.bar+12,b='';
 U.forEach(([t,g,d,ls_],u)=>{y+=12;if(y>p.clip)return;const X=p.x0,W=p.x1-p.x0,ok=d===6,gx=u===1?36:45;
  b+=R(X,y,W,66,`background: ${c.hi}; border: 1px solid ${ok?c.ok+'99':c.onv+'26'}; border-radius: 12px`)+SVG(X+10,y,40,66,BV(5,u===2?34:u===1?38:39,26,g,c.pr),'0 0 40 66')
  +T(X+gx,y+25.5,t,{z:15,w:800,ls:ls||.1,tag:'h2'})+R(X+gx,y+42,W-gx-48,9,`background: ${c.bg}; border-radius: 6px; overflow: hidden`,`<div style="width: ${d/6*100}%; height: 9px; background: ${ok?c.ok:c.pr}"></div>`)+T(p.x1-15.5,y+33.5,`${d}/6`,{z:12,w:700,c:c.onv,a:'r',ls:ls/2});
  y+=74; ls_.forEach((s,i)=>{if(y+6>p.clip-3)return;const nx=u===1&&i===1,dn=i<d,x=X+12+28*(i%4<2?i%4:3-i%4),cy=y+26;
   b+=R(x,cy-20,40,40,`border-radius: 50%; background: ${dn?c.ok:nx?c.pr:c.hi}${nx?`; box-shadow: 0 0 14px ${c.pr}80`:''}`)+I(x+20,cy,20,dn?'check':nx?'play':'note',dn||nx?c.low:c.onv+'99')+T(x+52,cy,s,{z:14,w:nx?800:600,c:dn||nx?c.on:c.onv,ls,tag:'button'});y+=52;});});
 b=R(0,0,F[f].w,p.clip,'overflow: hidden',b)+R(0,0,F[f].w,p.bar,`background: ${c.low}`)+B(p.bk,p.ty,22,'backios',c.on,'Retour',44)+T(F[f].w/2,p.ty,'Parcours',{z:22,a:'c',tag:'h1',ls:f==='D'?0:-.4});
 put(f,'Parcours',3,c.bg,b);}}
// passage
for(const f of ['D','T','P']){const W=F[f].w,k=f==='P'?.857:1; const cl={ink:c.on,stem:c.on,beam:c.on,line:'#8E93AC',bar:'#A9ADC4'}; let o='';
 const Y=f==='D'?y=>y:f==='T'?y=>y+31:y=>132+(y-146)*.857;
 for(const s of [1,2,3]){const x0=s===1?131:106,X=f==='D'?x=>x:f==='T'?x=>x0+(x-x0)*.951:x=>(s===1?111:89)+(x-x0)*.6465; const e=engraver({X,Y,k,col:cl});e.X=X;e.Y=Y;e.k=k;e.c=cl; const t=s===1?146:s===2?464:782;
  e.staff(0,W,t);e.staff(0,W,t+144);e.raw(RC(0,Y(t),3*k,Y(t+192)-Y(t),`fill="${cl.line}"`));e.V(s===1?1439:1439,t,t+192,cl.bar);
  [0,1].forEach(j=>{const F_=j&&s>1;e.clef(4*k,t+144*j,F_?'F':'G');e.key4(35*k,t+144*j,F_);if(s===1)e.time(86*k,t+144*j);});
  arabesqueSystems(e,s,{BL:c.BL,AM:c.AM}); o+=e.o.join('');
  const it=(x,y,t_)=>o+=`<text x="${n(X(x))}" y="${n(Y(y))}" font-size="13" font-style="italic" fill="${c.onv}">${t_}</text>`, dy=(x,y,t_)=>o+=BV(X(x),Y(y),38*k,t_,'#44E2CD');
  if(s===1){it(131,137,'Andantino con moto');dy(131,221,0xE520);} if(s===2){it(838,455,'78');it(869,455,'68');it(900,455,'58');it(930,440,'98');it(930,455,'rit.');it(990,455,'a tempo');dy(104,539,0xE52C);dy(562,539,0xE52D);dy(835,539,0xE522);dy(989,539,0xE52B);}}
 const ty=f==='T'?60:28,l=f==='P'?62:0,r=f==='P'?W-62-8:W-8,hb=f==='T'?88:56;
 put(f,'Choisir-un-passage',4,c.cl,SVG(0,hb,W,F[f].h-hb,o,null,'Partition de l’Arabesque')+B(l+28,ty,22,'backios',c.on,'Retour')+T(l+72,ty,'Choisir un passage',{z:22,tag:'h1',ls:f==='D'?0:-.3})
 +T(r-127,ty,'Toute la pièce',{z:14,w:fw[f],c:c.pc,a:'r',ls:.2,tag:'button'})+R(r-(f==='D'?111:110),ty-(f==='D'?16:20),f==='D'?111:110,f==='D'?32:40,`background: ${c.on}1F; border-radius: 20px`)+T(r-55,ty,'Travailler',{z:14,w:fw[f],c:c.on+'61',a:'c',ls:.2}));}
// ---------- drums
const CY='#5BC8FF',SN='#7B6BFF',CR='#B04FE8',KK='#FFA742';
const KIT={cascade:{D:{c:[656,93,24,692],s:[700,77.5,20,40,668],k:[782,148,23,45,862],st:785},T:{c:[742,101,26,781],s:[789,84.5,22,43,756],k:[879.5,141,24.5,49,963],st:883},P:{c:[326,39,10,347],s:[344,33,9,17,323],k:[378,86,9.5,19,418],st:380}},
 staff:{D:{c:[662,93,24,698],s:[706,77.5,20,40,674],k:[787.5,148,23,45,867],st:790},T:{c:[769,93,24,804],s:[813,77,20,40,780],k:[894.5,141,22.5,45,973],st:897},P:{c:[329,40,10,351],s:[348,33.5,9,17,327],k:[383,86,9.5,19,423],st:384}},
 stage:{D:{c:[628,105,27,667],s:[677.5,87,22.5,44,643],k:[770,148,26,51,858],st:773},T:{c:[713,114,29,754],s:[767,94.5,24,48,730],k:[867,141,28,55,962],st:871},P:{c:[313,44.5,11.5,336],s:[334,37,9.5,19,312],k:[373,86,11,21,417],st:374}}};
function kit(f,m){const p=PL[f],K=KIT[m][f],X=v=>p.ax+v*p.aw,z=f==='P'?12.5:12.5; let s='';
 const cym=(x,cc,t)=>{const [y,rx,ry,ly]=K.c;s+=E(x,y,rx*1.15,ry*2,`fill="${cc}" fill-opacity=".13" filter="url(#kb)"`)+E(x,y,rx,ry,`fill="${cc}" fill-opacity=".09" stroke="${cc}" stroke-width="2.4"`)+L(x,y,x,K.st,cc,1.4,'stroke-opacity=".5"')+`<text x="${n(x)}" y="${n(ly+4.5)}" font-size="${z}" font-weight="600" fill="${cc}" text-anchor="middle" letter-spacing=".2">${t}</text>`;};
 const drum=(x,[y,rx,ry,h,ly],cc,fl,ft,t)=>{s+=`<path d="M${n(x-rx)} ${y}v${h}a${rx} ${ry} 0 0 0 ${2*rx} 0v${-h}" fill="${fl}" stroke="${cc}" stroke-width="2.2"/>`+E(x,y,rx,ry,`fill="${ft}" stroke="${cc}" stroke-width="1.8"`)+`<text x="${n(x)}" y="${n(ly+4.5)}" font-size="${z}" font-weight="600" fill="${cc}" text-anchor="middle" letter-spacing=".2">${t}</text>`;};
 cym(X(.1759),CY,'Charley');cym(X(.7578),CR,'Crash');drum(X(.3078),K.s,SN,'#1D1838','#2E2759','Caisse claire');drum(X(.5),K.k,KK,'#30211F','#533823','Grosse caisse');
 return `<defs><filter id="kb" x="-60%" y="-120%" width="220%" height="340%"><feGaussianBlur stdDeviation="14"/></filter></defs>`+s;}
const strip=(f,y,v)=>{const p=PL[f];return RC(p.ax,y,p.aw,5,`fill="${c.hi}"`)+RC(p.ax,y,p.aw*v,5,`fill="#44E2CD"`);};
for(const f of ['D','T','P']){const p=PL[f],X=v=>p.ax+v*p.aw,hit={D:613.5,T:696,P:308}[f],st={D:54.6,T:59.2,P:24.7}[f],rx={D:27.5,T:29.5,P:12.5}[f],ry={D:18.5,T:20,P:8.8}[f],kt=f==='P'?7:6.5,W=p.aw;
 let s=`<defs><filter id="lg" x="-300%" y="-5%" width="700%" height="110%"><feGaussianBlur stdDeviation="16"/></filter><filter id="hl" x="-5%" y="-800%" width="110%" height="1700%"><feGaussianBlur stdDeviation="6"/></filter></defs>`;
 s+=RC(X(.1759)-rx,p.hh-20,rx*2,hit-p.hh+20,`fill="${CY}" fill-opacity=".32" filter="url(#lg)"`);
 [[.1759,CY],[.3078,SN],[.7578,CR]].forEach(([v,cc])=>s+=L(X(v),p.hh,X(v),hit,cc,1.6,'stroke-opacity=".38"'));
 [0,2,4,6,8,10].forEach(i=>i%2===0&&[2,4,8,10].includes(i)&&(s+=L(X(.12),hit-i*st,X(.88),hit-i*st,'#fff',1,'stroke-opacity=".25"')));
 [2,3].forEach(i=>s+=RC(p.ax,hit-i*st-kt+.5,W,kt,`rx="3" fill="#AF7736"`)); s+=RC(p.ax,hit-6*st-kt,W,kt,`rx="3" fill="#AF7736"`)+L(p.ax,hit-6*st+.5,X(1),hit-6*st+.5,'#E8DCEB',1.6)+`<text x="${n(p.ax+(f==='P'?12:12))}" y="${n(hit-6*st-8)}" font-size="12.5" fill="#958DA1" font-weight="600">3</text>`;
 s+=RC(p.ax,hit-5,W,10,`fill="${c.pr}" fill-opacity=".45" filter="url(#hl)"`)+L(p.ax,hit,X(1),hit,'#F0E8FA',2);
 [[.1759,CY],[.3078,SN],[.7578,CR]].forEach(([v,cc])=>s+=L(X(v)-W*.075,hit,X(v)+W*.075,hit,cc,4,'stroke-linecap="round" stroke-opacity=".85"'));
 for(let i=0;i<=10;i++)s+=i===5?E(X(.1759),hit-i*st,rx,ry,`fill="${CY}" fill-opacity=".12" stroke="${CY}" stroke-width="2"`):E(X(.1759),hit-i*st,rx,ry,`fill="${CY}"`);
 [0,4,8].forEach(i=>s+=E(X(.3078),hit-i*st,rx*1.4,ry*1.6,`fill="${SN}" fill-opacity=".45" filter="url(#kb)"`)+E(X(.3078),hit-i*st,rx,ry,`fill="${SN}"`));
 const end=f==='T'?1007:p.bot; put(f,'Batterie-cascade',5,c.bg,SVG(p.ax,p.hh,W,end-p.hh,s+kit(f,'cascade')+strip(f,end-5,.156),null,'Cascade de batterie et kit')+chrome(f,{title:'Groove ouvert',sel:1,acc:{D:94,T:93,P:93}[f],x:16,tempo:100,drums:1}));
 // staff
 {const P={D:{x:335,d:71.9,t:317.5,sp:12,l:[60,1294],b0:-3,b1:13,cx:5,tx:39,bar:[464,1039],sb:615,r:.2185},T:{x:319.5,d:68.3,t:389.5,sp:12,l:[60,1230],b0:-3,b1:13,cx:5,tx:39,bar:[441,987],sb:722,r:.2185},P:{x:256.4,d:34.1,t:163.2,sp:10.2,l:[108,791],b0:-4,b1:15,cx:67,tx:96,bar:[312,585],sb:306,r:.2185}}[f];
 let q=RC(p.ax,p.hh,p.aw,P.sb-p.hh,`fill="${c.cl}"`);const y=i=>P.t+P.sp*i,z=P.sp*4,ln='#7C778B';
 for(let i=0;i<5;i++)q+=L(P.l[0],y(i),P.l[1],y(i),ln,1); P.bar.forEach(x=>q+=L(x,y(0),x,y(4),'#A9A2B5',1));
 q+=RC(P.cx,y(1),P.sp*.68,P.sp*2,`fill="${c.onv}"`)+RC(P.cx+P.sp*.95,y(1),P.sp*.68,P.sp*2,`fill="${c.onv}"`)+BV(P.tx,y(1),z,0xE084,c.onv)+BV(P.tx,y(3),z,0xE084,c.onv);
 q+=`<g clip-path="url(#dc)">`;
 for(let k=P.b0;k<=P.b1;k++){const x=P.x+k*P.d,w=P.sp*.58,hy=y(-.5),now=k===0,cc=now?'#BDD6FF':c.BL;
  if(now)q+=RC(x-9,y(-2.5),18,P.sp*4.5,`fill="${c.BL}" fill-opacity=".9" filter="url(#hb)"`);
  q+=L(x-w,hy-w*.8,x+w,hy+w*.8,cc,2)+L(x-w,hy+w*.8,x+w,hy-w*.8,cc,2)+L(x+w,hy,x+w,y(-4),cc,1.5)+BV(x+w-.6,y(-4),z,0xE240,cc);
  if(k===1)q+=E(x,y(-2.1),P.sp*.37,P.sp*.37,`fill="none" stroke="${cc}" stroke-width="2"`);
  const nh=(yy,a)=>`<ellipse cx="${n(x)}" cy="${n(yy)}" rx="${n(P.sp*.64)}" ry="${n(P.sp*.46)}" transform="rotate(-20 ${n(x)} ${n(yy)})" fill="${a}"/>`;
  if(k%4===0){q+=BV(x,y(2.9),z,0xE4E5,c.onv,'middle')+nh(y(1.5),now?'#BDD6FF':c.BL);if(now)q+=L(x,y(-1.4),x,y(5.4),'#44E2CD',2,'stroke-opacity=".75"');}
  if([-2,-1,2,6,7,10,14,15].includes(k))q+=nh(y(3.5),c.AM)+L(x-w,y(3.6),x-w,y(6.9),c.AM,1.5)+BV(x-w-.7,y(6.9),z,0xE241,c.AM);
  if([3,11].includes(k))q+=BV(x,y(2.8),z,0xE4E6,c.onv,'middle');}
 q+='</g>';
 put(f,'Batterie-portee',6,c.bg,SVG(p.ax,p.hh,W,end-p.hh,`<defs><filter id="hb" x="-300%" y="-60%" width="700%" height="220%"><feGaussianBlur stdDeviation="8"/></filter><clipPath id="dc">${RC(f==='P'?122:0,0,1400,1000,'')}</clipPath></defs>`+q+strip(f,P.sb,P.r)+kit(f,'staff'),null,'Portée de batterie et kit')+chrome(f,{title:'Groove ouvert',sel:2,acc:{D:93,T:92,P:92}[f],x:23,tempo:100,drums:1}));}
 // stage
 {const P={D:{h:580,t:167,w:1121},T:{h:661,t:212,w:1067},P:{h:293,t:106,w:652}}[f],k=(P.h-P.t)/413,cx=X(.5),yy=y=>P.h-(580-y)*k,ww=y=>P.w*(1-(580-y)*1.754e-3),at=(v,y)=>cx+v*ww(y)/2;
 const la={a:-.7754,b:-.4594,c:.6182}; let q=`<defs><linearGradient id="sg" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#120E24"/><stop offset=".5" stop-color="#0A0817"/><stop offset="1" stop-color="#080611"/></linearGradient><linearGradient id="hw" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#fff" stop-opacity=".09"/><stop offset="1" stop-color="#fff" stop-opacity=".02"/></linearGradient><linearGradient id="dy" x1="0" x2="1"><stop offset="0" stop-color="#5BC8FF" stop-opacity=".62"/><stop offset=".5" stop-color="#5BC8FF"/><stop offset="1" stop-color="#5BC8FF" stop-opacity=".62"/></linearGradient><linearGradient id="ds" x1="0" x2="1"><stop offset="0" stop-color="#7B6BFF" stop-opacity=".7"/><stop offset=".5" stop-color="#7B6BFF"/><stop offset="1" stop-color="#7B6BFF" stop-opacity=".7"/></linearGradient><filter id="og" x="-5%" y="-900%" width="110%" height="1900%"><feGaussianBlur stdDeviation="7"/></filter></defs>`;
 q+=RC(p.ax,p.hh,W,end-p.hh,'fill="url(#sg)"')+`<path d="M${n(at(-1,580))} ${P.h}L${n(at(-1,167))} ${P.t}H${n(at(1,167))}L${n(at(1,580))} ${P.h}z" fill="url(#hw)"/>`;
 [386,232].forEach(y=>q+=L(at(-.72,y),yy(y),at(.72,y),yy(y),'#fff',1,'stroke-opacity=".28"'));
 [[la.a,CY],[la.b,SN],[la.c,'#C061FF']].forEach(([v,cc])=>q+=L(at(v,580),P.h,at(v,167),P.t,cc,2.4,'stroke-opacity=".9"'));
 [180,194,290,463,580].forEach(y=>{const u=ww(y)/P.w,t=Math.max(1.8,5*u*(f==='P'?.85:1));q+=RC(at(-1,y),yy(y)-t,ww(y),t*2,`fill="${KK}" fill-opacity=".55" filter="url(#og)"`)+L(at(-1,y),yy(y),at(1,y),yy(y),y===290?'#FFC680':KK,n(t),'stroke-linecap="round"');});
 q+=`<text x="${n(at(-1,290)-8)}" y="${n(yy(290)+3.5)}" font-size="10" fill="#958DA1" text-anchor="middle">4</text>`;
 const dk={D:[66,28,33],T:[71.5,30,37],P:[30,13,14]}[f];
 const disc=(v,y,g,top,cc)=>{const u=ww(y)/P.w,r=dk[0]*u,b=dk[1]*u,h=dk[2]*u,x=at(v,y),Y=yy(y)-h;q+=E(x,Y+h/2,r*1.25,b*2,`fill="${cc}" fill-opacity=".22" filter="url(#kb)"`)+`<path d="M${n(x-r)} ${n(Y)}v${n(h)}a${n(r)} ${n(b)} 0 0 0 ${n(2*r)} 0v${n(-h)}z" fill="url(#${g})" fill-opacity=".85"/>`+E(x,Y,r,b,`fill="${top}"`);};
 [167,180,194,211,232,257,290,331,386,463,580].forEach(y=>{disc(la.a,y,'dy','#A5E0FF',CY);if([167,232,386].includes(y))disc(la.b,y,'ds','#B5AAFF',SN);});
 put(f,'Batterie-scene',7,c.bg,SVG(p.ax,p.hh,W,end-p.hh,q+kit(f,'stage')+strip(f,end-5,.3125),null,'Scène de batterie en perspective')+chrome(f,{title:'Groove ouvert',sel:0,acc:{D:93,T:92,P:92}[f],x:32,tempo:100,drums:1}));}
}

// end-of-piece summary, from a render of the app's own dialog
for(const f of ['D','T','P']){const p=PL[f],ph=f==='P',W=F[f].w,HH=F[f].h,dx={D:510,T:478,P:268}[f],dy={D:145,T:211,P:16}[f],dh=ph?387:610,cx=dx+210,q=(y)=>dy+y;
 let d=B(cx+170,q(28),24,'close',c.on,'Fermer',40)+T(cx,q(57.5),'Minuet in G (BWV Anh. 114) · Deux mains',{z:13,c:c.onv,a:'c',ls:.25})+T(cx,q(93.5),'91%',{z:44,w:500,c:c.pr,a:'c',ls:.25,lh:53})+T(cx,q(128.5),'Synchro globale',{z:12,c:c.ol,a:'c',ls:.25})
 +R(cx-54.4,q(145),108.7,29,`border-radius: 15px; background: ${c.pr}26; display: flex; align-items: center; justify-content: center; gap: 6px; font-size: 13px; font-weight: 700; color: ${c.pr}; letter-spacing: .25px`,G('stars',15,c.pr)+'+25 points');
 const cut=ph?88-27:88;d+=R(dx+20,q(190),380,cut,`background: ${c.bg}; border-radius: ${ph?'10px 10px 0 0':'10px'}; overflow: hidden`,T(190,16,'Tempo',{z:11,c:c.ol,a:'c',ls:.25})+T(190,37,'91%',{z:18,w:500,c:c.BL,a:'c',ls:.25})+T(190,57,'jeu libre',{z:10,c:c.ol,a:'c',ls:.25})+T(190,72,'15 ms en retard',{z:11,w:500,c:c.BL,a:'c',ls:.25}));
 if(!ph){[['Timing',.876,c.te],['Notes justes',.966,c.ok],['Tenue',.906,c.AM]].forEach(([s,v,k],i)=>{const y=q(306.5+25*i);d+=T(dx+20,y,s,{z:12,c:c.onv,ls:.25})+R(dx+116,y-3.5,284,7,`background: ${c.bg}; border-radius: 5px; overflow: hidden`,R(0,0,284*v,7,`background: ${k}; border-radius: 5px`));});
  d+=R(dx+20,q(377),380,20,`display: flex; justify-content: space-between; align-items: center; font-size: 12px; color: ${c.onv}`,['119 parfaites','78 décalées','7 manquées','Record ×121'].map(s=>`<span>${s}</span>`).join(''))
  +T(cx,q(415.5),'Jeu libre · Rang n°12 sur 48 · Record 88%',{z:12,c:c.onv,a:'c',ls:.25})+R(cx-85,q(430),170,40,`display: flex; align-items: center; justify-content: center; gap: 8px; font-size: 14px; font-weight: 500; color: ${c.pc}`,G('cup2',18,c.pc)+'Voir le classement');}
 const a=ph?271:494,btn=(y,s,st)=>`<button style="position: absolute; left: ${dx+20}px; top: ${q(y)}px; width: 380px; height: 40px; box-sizing: border-box; border-radius: 20px; font-size: 14px; font-weight: 500; letter-spacing: .1px; ${st}">${s}</button>`;
 d+=btn(a,'Revoir les erreurs',`background: ${c.pc}; color: #EDE0FF`)+btn(a+56,'Réessayer',`border: 1px solid ${c.on}; color: ${c.pc}`);
 put(f,'Bilan',8,c.bg,keyboard(f,{i:-9,black:1,l:'',ring:-9,prog:1})+chrome(f,{title:'Minuet in G (BWV Anh. 114)',sel:0,acc:91,x:12,tempo:90})+R(0,0,W,HH,'background: rgba(0,0,0,.54)')+R(dx,dy,420,dh,`background: ${c.cl}; border-radius: 16px`)+d);}

// catalogue ("Hub de partitions"): port of the app's own cover painter, seeded with its real random draws
{const RNG=data('rng.json'),GR=[['#3B1E6E','#7C3AED'],['#0B3D4A','#03C6B2'],['#10233F','#5B9DFF'],['#4A1D3F','#E05299'],['#123A2C','#4EDEA3'],['#3A2A12','#FFB454'],['#241645','#44E2CD'],['#3A1220','#FF6B6B']],LV=[c.ok,c.te,c.er];
 const lerp=(a,b,t)=>'#'+[1,3,5].map(i=>Math.round(parseInt(a.slice(i,i+2),16)*(1-t)+parseInt(b.slice(i,i+2),16)*t).toString(16).padStart(2,'0')).join('');
 const H=[['Für Elise, WoO 59','Ludwig van Beethoven',1,16,72,940,67,'3/8',0,1,0,'via Mutopia'],['Gymnopédie No. 1','Erik Satie',1,4,72,420,48,'3/4',2,1,0,'via Mutopia'],['Frère Jacques','Traditional',0,8,100,64,21,'4/4',0,0,-1,'Proposé par @lucie'],['Prelude in E minor, Op. 28 No. 4','Frédéric Chopin',2,16,60,610,41,'4/4',1,1,0,'via MuseTrainer'],['Sonatina, Op. 36 No. 1','Muzio Clementi',1,8,132,780,43,'4/4',0,1,-1,'via Mutopia'],['Jesu, Joy of Man’s Desiring','Johann Sebastian Bach',1,8,80,860,41,'9/8',1,0,-1,'via PDMX'],['Minuet in G (BWV Anh. 114)','Christian Petzold',1,8,110,204,37,'3/4',1,1,12,'via MuseTrainer'],['Prelude in C major, BWV 846','Johann Sebastian Bach',1,16,66,549,45,'4/4',0,1,-1,'via OpenScore'],['Étude, Op. 299 No. 1','Carl Czerny',1,16,100,500,50,'4/4',0,0,-1,'via PDMX'],['Étude, Op. 299 No. 2','Carl Czerny',1,16,100,500,50,'4/4',0,0,-1,'via PDMX']];
 const hub=(i,x,y,w,bot)=>{const [t,s,lv,mv,bpm,nc,amb,ts,key,pv,rk,src]=H[i],q=RNG[i]||{g:i===8?3:4,r:RNG[i-8].r.slice().reverse()},r=q.r;let j=0;const h=w*11/16,g=GR[q.g],id='h'+i,o=[];
  for(let k=0;k<4;k++){const cx=r[j++]*w,cy=r[j++]*h,rad=h*(.18+r[j++]*.22);o.push(E(cx,cy,rad,rad,`fill="#fff" fill-opacity="${n(.05+r[j++]*.06)}" filter="url(#b${id})"`));}
  const by=h*(.55+r[j++]*.18),fr=Math.min(8,Math.max(1.5,bpm/40)),am=h*Math.min(.13,Math.max(.04,.04+amb/520))*(1+.15*lv),ph=r[j++]*Math.PI*2;
  const wv=(a,f,p,op,sw)=>{let d=`M0 ${n(by)}`;for(let X=0;X<=w;X+=6)d+=`L${X} ${n(by+Math.sin(X/w*Math.PI*2*f+p)*a)}`;o.push(`<path d="${d}" fill="none" stroke="#fff" stroke-opacity="${n(op)}" stroke-width="${n(sw)}"/>`);};
  wv(am,fr,ph,.16+.05*lv,2+.4*lv);if(lv>1||nc>220)wv(am*.55,fr*2,ph+1,.11+.03*lv,1.3);if(lv>1)wv(am*.3,fr*3,ph+2.2,.09,1);
  const ng=mv<8?0:Math.round(Math.min(4,Math.max(1,nc/160)));for(let k=0;k<ng;k++){const u=ng===1?.5:(k+.5)/ng,X=w*(.14+.72*u)+(r[j++]-.5)*w*.05,Y=by-am-h*(.12+r[j++]*.1),z=14+r[j++]*5,op=.18+r[j++]*.08;o.push(`<text x="${n(X)}" y="${n(Y+z*.35)}" font-size="${n(z)}" fill="#fff" fill-opacity="${n(op)}" text-anchor="middle">${mv>=16?'♬':'♫'}</text>`);}
  o.push(`<text x="${n(w-10)}" y="${n(h-11)}" font-size="11" font-weight="700" fill="#fff" fill-opacity=".28" text-anchor="end">${ts}${key?'  '+'♯'.repeat(key):''}</text><text x="${n(w/2)}" y="${n(h/2+21)}" font-size="60" fill="#fff" fill-opacity=".18" text-anchor="middle">${mv<=4?'♩':mv===8?'♪':'♬'}</text>`);
  const cc=LV[lv],H_=Math.min(w/.78,bot-y),pill=(st,inner)=>`<div style="position: absolute; ${st}; height: 24px; box-sizing: border-box; padding: 0 8px; border-radius: 10px; background: rgba(0,0,0,.5); display: flex; align-items: center; gap: 4px; font-size: 11px; font-weight: 600; color: ${c.on}">${inner}</div>`;
  let b=SVG(0,0,w,h,`<defs><linearGradient id="g${id}" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="${g[0]}"/><stop offset="1" stop-color="${lerp(g[1],cc,.35)}"/></linearGradient><filter id="b${id}" x="-80%" y="-80%" width="260%" height="260%"><feGaussianBlur stdDeviation="18"/></filter></defs>`+RC(0,0,w,h,`fill="url(#g${id})"`)+o.join(''),`0 0 ${n(w)} ${n(h)}`)
  +`<div style="position: absolute; left: 10px; top: 10px; height: 24px; box-sizing: border-box; padding: 0 10px; border-radius: 8px; border: 1px solid ${cc}99; background: ${cc}38; color: ${cc}; font-size: 10px; line-height: 22px; font-weight: 800; letter-spacing: .5px">${['DÉBUTANT','INTERMÉDIAIRE','AVANCÉ'][lv]}</div>`
  +B(w-76,28,24,'flag',c.on,'Signaler',44)+B(w-28,28,24,i===6?'heart':'hb',i===6?c.er:c.on,i===6?'Retirer de ma bibliothèque':'Ajouter à ma bibliothèque',44)
  +(i===6?pill('right: 48px; top: 12px',G('cc',12,c.pr)+'<span style="font-size: 10px">Ouvert aujourd’hui</span>'):'')+(pv?pill(`left: 10px; top: ${n(h-32)}px`,G('play',14,c.on)+'Extrait'):'')+(rk>=0?pill(`right: 8px; top: ${n(h-32)}px`,G('cup2',15,'#F4C542')+(rk?`<span style="color: #fff; font-size: 12px; font-weight: 700">#${rk}</span>`:'')):'');
  if(H_>h+14)b+=T(14,h+21,t,{z:16,w:700,c:c.on,ls:.1})+T(14,h+43.5,s,{z:13,c:c.onv,ls:.25})+[['pianoi','Piano'],['cloud',src]].map(([ic,u],k)=>I(20,h+65+20*k,12,ic,c.ol)+T(30,h+65+20*k,u,{z:11,c:c.ol,ls:.25})).join('');
  return R(x,y,w,H_,`background: ${c.cl}; border-radius: ${H_<w/.78-1?'18px 18px 0 0':'18px'}; overflow: hidden`,b);};
 for(const f of ['D','T','P']){const t0=f==='T'?32:0,l=f==='P'?78:16,r={D:1424,T:1360,P:878}[f],W=F[f].w,N={D:5,T:4,P:3}[f],w=(r-l-16*(N-1))/N,bot={D:900,T:1012,P:419}[f],y0=t0+197;
  let b=R(0,0,W,t0+56,`background: ${c.low}`)+B(l+12,t0+28,24,'backios',c.on,'Retour',44)+T(l+56,t0+28,'Hub de partitions',{z:22,tag:'h1'})+B(r-60,t0+28,24,'ladd',c.on,'Contribuer une partition',44)+R(r-32,t0+8,40,40,'background: #03C6B2; border-radius: 50%')+B(r-12,t0+28,24,'tune',c.on,'Filtres avancés',44)
  +R(l,t0+60,r-l,48,'background: #171F33; border-radius: 24px')+I(l+24,t0+84,18,'search',c.ol)+T(l+52,t0+84,'Titre ou compositeur',{z:16,ls:.4})
  +R(l,t0+119,145,38,`border: 1px solid ${c.on}; border-radius: 8px`)+I(l+19,t0+138,18,'person',c.onv)+T(l+37,t0+138,'Mes partitions',{z:14,w:500,ls:.1})+T(r,t0+138,'1248 partitions',{z:13,c:c.onv,a:'r'})
  +I(l+8,t0+180.5,16,'today',c.onv)+T(l+22,t0+180.5,'2 ouvertures gratuites restantes · réinitialisé dans 6h 12min',{z:12,c:c.onv,ls:.2});
  for(let i=0;i<Math.min(10,N*(f==='P'?1:2));i++){const y=y0+(i/N|0)*(w/.78+16);if(y<bot)b+=hub(i,l+(i%N)*(w+16),y,w,bot);}
  put(f,'Catalogue',9,c.bg,b);}}

// profil, as laid out by the real screen (positions measured on a render of the app itself)
{const ACT=data('act.json'),BD=data('badges.json'),pc=c.pc,hi=c.hi;
 const lerp=(a,b,t)=>'#'+[1,3,5].map(i=>Math.round(parseInt(a.slice(i,i+2),16)*(1-t)+parseInt(b.slice(i,i+2),16)*t).toString(16).padStart(2,'0')).join('');
 const FAM=[['play','Jeu','pianoi'],['consistency','Régularité','fire'],['ranking','Classement','cup2'],['contribution','Contribution','give'],['curation','Curation','rate'],['learning','Apprentissage','school']];
 const tiles=f=>{const o=[],m={};BD.filter(b=>b.family===f).forEach(b=>{const k=b.track||b.key;if(!m[k]){m[k]=[];o.push(m[k]);}m[k].push(b);});return o.map(r=>{const e=r.filter(b=>b.earned).at(-1),nx=r.find(b=>!b.earned);return{l:(e||r[0]).label,e:!!e,nx};});};
 const prof=(f,off,name,idx)=>{const p=f==='P',W=F[f].w,H=F[f].h,t0=f==='T'?32:0,l=p?78:16,r=p?878:W-16,w=r-l,bot=H-(p?21:f==='T'?20:0),x1=p?18:0,x2=p?33:0,x3=p?51:0;
  let b='';const y=v=>v-56-off,on=(v,h=30)=>v-56-off<bot-t0-56&&v+h-56-off>0,t=(x,v,s,o)=>{if(on(v-12))b+=T(x,y(v),s,o);},box=(v,h,st,inner='')=>{if(on(v,h))b+=R(l,y(v),w,h,st,inner);},ic=(x,v,z,i,col)=>{if(on(v-z/2,z))b+=I(x,y(v),z,i,col);};
  if(on(72,56))b+=R(l,y(72),56,56,`background: ${pc}; border-radius: 50%`)+I(l+28,y(100),24,'person','#EDE0FF');
  t(l+72,90,'Camille',{z:22,c:c.on});t(l+72,114,'@camille',{z:14,c:c.on,ls:.25});
  if(on(80,40))b+=`<button style="position: absolute; left: ${n(r-97.6)}px; top: ${n(y(80))}px; width: 97.6px; height: 40px; border: 1px solid ${c.on}; border-radius: 20px; box-sizing: border-box; display: flex; align-items: center; gap: 8px; padding-left: 15px; color: ${pc}; font-size: 14px; font-weight: 500">${G('lock',18,pc)}Privé</button>`;
  const hint=(v,i,a,s,h)=>{box(v,h,`background: ${hi}; border: 1px solid ${c.ok}80; border-radius: 12px`);ic(l+25,v+23,20,i,c.ok);t(l+47,v+23,a,{z:14,w:700,c:c.on});if(on(v+36))b+=T(l+47,y(v+46),s,{z:13,c:c.onv,ls:.2,lh:18,mw:p?744:0});t(r-21,v+h-33,'C’est compris',{z:14,w:500,c:pc,a:'r'});};
  hint(140,'globe','Profil public ou privé','Votre profil est privé par défaut. Le rendre public affiche votre pseudo et votre activité de jeu auprès des autres joueurs ; vous pouvez revenir en arrière à tout moment.',112+x1);
  t(l,292+x1,'Partager les statistiques d’usage',{z:16,c:c.on,ls:.5});if(on(276+x1))b+=R(r-56,y(276.5+x1),51,31,'background: #30D158; border-radius: 16px',R(22,2,27,27,'background: #fff; border-radius: 50%'));
  const hy=344+x1;let g='';const D=Object.fromEntries(ACT.map(a=>[a[0],a]));for(let k=0;k<53;k++)for(let d=0;d<7;d++){const ago=(52-k)*7+2-d,a=ago>=0?D[ago]:null;g+=RC(k*15+.25,d*15+.25,11.5,11.5,`rx="2" stroke="${c.on}" stroke-opacity=".06" stroke-width=".5" fill="${a?lerp(c.ok,pc,a[2]/100):'#1F2840'}"${a?` fill-opacity="${n(.45+.55*Math.min(6,a[1])/6)}"`:''}`);}
  if(on(hy,105))b+=SVG(l,y(hy),795,105,g,'0 0 795 105','Activité de la dernière année');
  t(l,471+x1,'63 morceaux joués',{z:14,c:c.on,ls:.25});t(l,517+x1,'Classement global',{z:16,w:500,c:c.on,ls:.15});t(l,546.5+x1,'Jeu libre',{z:13,c:c.onv,ls:.25});t(r-74,546.5+x1,'Rang n°34 sur 212',{z:13,w:600,c:c.on,a:'r',ls:.25});t(r,546.5+x1,'486.0 pts',{z:13,w:600,c:c.pr,a:'r',ls:.25});
  t(l,p?595:569.5,'Mode Attente',{z:13,c:c.onv,ls:.25});if(on(561+x1,34))b+=p?R(478,y(578),400,34,`font-size: 12px; line-height: 17px; color: ${c.onv}; text-align: right; letter-spacing: .25px`,'Pas encore de classement global cette saison — jouez un morceau du catalogue pour y entrer.'):T(l+w/2+521.8+(f==='T'?0:0),y(569.5),'Pas encore de classement global cette saison — jouez un morceau du catalogue pour y entrer.',{z:12,c:c.onv,a:'r',ls:.25});
  ic(l+21,611+x2,18,'podium',pc);t(l+38,611+x2,'Voir les classements globaux',{z:14,w:500,c:pc,ls:.1});
  hint(659+x2,'cup','Points, badges et récompenses','Noter des partitions vous rapporte des points. Les points font monter votre niveau de curateur, débloquent des badges et s’échangent contre des récompenses, comme des sons de piano supplémentaires.',112+x1);
  const z=x3,sec=(v,s)=>t(l,v,s,{z:15,w:800,c:c.pr,ls:.5}),card=(v,h,x=4)=>{if(on(v,h))b+=R(l+x,y(v+x),w-2*x,h-2*x,`background: ${hi}; border-radius: 12px; box-shadow: 0 1px 2px #0008`);};
  sec(793.5+z,'Curateur');card(812+z,146);ic(l+38,851.5+z,28,'prem2',c.pr);t(l+62,851.5+z,'Niveau 3',{z:22,w:800,c:c.on});t(r-24,851.5+z,'420 pts',{z:16,w:700,c:c.pr,a:'r'});t(l+24,879.5+z,'Points cumulés',{z:12,c:c.onv,ls:.25});if(on(902+z))b+=R(l+24,y(902+z),w-48,9,`background: ${c.bg}; border-radius: 6px; overflow: hidden`,R(0,0,(w-48)*.2,9,`background: ${c.pr}`));t(l+24,925.5+z,'420 / 700 avant le niveau suivant',{z:12,c:c.onv,ls:.25});
  card(974+z,88);t(l+24,1009.5+z,'140 pts',{z:20,w:800,c:c.on});t(l+24,1032.5+z,'Solde disponible',{z:12,c:c.onv,ls:.25});if(on(998+z,40))b+=`<button style="position: absolute; left: ${n(r-250.5)}px; top: ${n(y(998+z))}px; width: 230.5px; height: 40px; border-radius: 20px; background: ${pc}; color: #EDE0FF; display: flex; align-items: center; gap: 8px; padding-left: 16px; font-size: 14px; font-weight: 500; white-space: nowrap">${G('lib',18,'#EDE0FF')}Boutique de récompenses</button>`;
  sec(1096.5+z,'Vos statistiques');[['4','Notes'],['20','Points de couverture'],['50%','Concordance']].forEach(([a,s],i)=>{const sw=(w-16)/3,sx=l+i*(sw+8);if(on(1115+z,77))b+=R(sx,y(1115+z),sw,77,`background: ${hi}; border-radius: 12px`)+T(sx+sw/2,y(1143.5+z),a,{z:20,w:800,c:c.pr,a:'c'})+T(sx+sw/2,y(1170+z),s,{z:11,c:c.onv,a:'c',ls:.25});});
  card(1208+z,56,0);ic(l+28,1236+z,24,'hist',c.onv);t(l+56,1236+z,'Activité récente',{z:16,w:700,c:c.on,ls:.5});ic(r-28,1236+z,24,'right',c.onv);sec(1298.5+z,'Réussites');
  const nc=Math.ceil((w+10)/190),tw=(w-10*(nc-1))/nc,th=tw/1.05;let v=1325+z;
  FAM.forEach(([k,s,i])=>{const q=tiles(k);ic(l+8,v+9.5,16,i,c.onv);t(l+22,v+9.5,s,{z:13,w:700,c:c.on,ls:.25});t(r,v+9.5,`${q.filter(a=>a.e).length}/${q.length}`,{z:12,c:c.onv,a:'r',ls:.25});
   q.forEach((a,j)=>{const x=l+j*(tw+10),yy=v+27;if(!on(yy,th))return;const two=p&&a.l.length>20,ch=two?93:a.nx?83:75,cy=(th-ch)/2,col=a.e?c.pr:c.ol;
    b+=R(x,y(yy),tw,th,`background: ${hi}; border-radius: 12px; border: 1px solid ${a.e?c.pr+'80':'transparent'}`)+I(x+tw/2,y(yy+cy+14),28,i,col)+(a.e?'':I(x+tw/2+13,y(yy+cy+23),14,'lock',c.ol));
    b+=two?R(x+11,y(yy+cy+36),tw-22,36,`text-align: center; font-size: 12.5px; line-height: 18px; font-weight: 700; color: ${c.on}`,a.l):T(x+tw/2,y(yy+cy+45),a.l,{z:12.5,w:700,c:a.e?c.on:c.onv,a:'c',ls:.25});
    b+=a.nx?R(x+11,y(yy+cy+60),tw-22,5,`background: ${c.bg}; border-radius: 4px; overflow: hidden`,R(0,0,(tw-22)*a.nx.value/a.nx.threshold,5,`background: ${c.pr}`))+T(x+tw/2,y(yy+cy+75.5),`${a.nx.value}/${a.nx.threshold}`,{z:10.5,c:c.onv,a:'c',ls:.25}):T(x+tw/2,y(yy+cy+(two?85.5:67.5)),'Obtenu',{z:10.5,c:c.onv,a:'c',ls:.25});});v+=th+43;});
  put(f,name,idx,c.bg,R(0,t0+56,W,bot-t0-56,'overflow: hidden',b)+T(W/2,t0+28,'Profil',{z:22,c:c.on,a:'c',tag:'h1'}));};
 for(const f of ['D','T','P']){prof(f,0,'Profil',10);prof(f,f==='P'?1267:1216,'Profil-suite',11);}}

// sons, as laid out by the real screen (positions measured on a render of the app itself)
{const L_=[['Upright Piano KW',132.4,0,'CC0 1.0'],['Standard Kit',93.4,1,'MIT'],['Salamander Grand Piano',187.4,0,'CC-BY-3.0 · Alexander Holm',120],['Piano feutré',92.2,0,'CC0-1.0'],['Clavecin',64.1,0,'CC0-1.0',80,'@leo'],['Piano électrique',122.7,0,'CC0-1.0',200],['Orgue de chapelle',136,0,'CC0-1.0',250,'',1],['Batterie jazz',94.2,1,'CC0-1.0'],['',0,0,'']];
 for(const f of ['D','T','P']){const p=f==='P',W=F[f].w,t0=f==='T'?32:0,l=p?62:0,r=p?894:W,bot={D:900,T:1012,P:419}[f],pc=c.pc;let b='';
  const pill=(x,y,s,d)=>R(x,y,d?58.1:46.4,23,`background: ${d?'#4EDEA326':'#CCC3D826'}; border-radius: 8px; ${'display: flex; align-items: center; justify-content: center'}; font-size: 11px; font-weight: 600; letter-spacing: .4px; color: ${d?'#4EDEA3':c.onv}`,s);
  const card=(y,h)=>R(l+12,y+4,r-l-24,h-8,`background: ${c.hi}; border-radius: 12px; box-shadow: 0 0 0 1px #0006`);
  b+=R(l+16,68,r-l-32,56,`background: ${c.hi}; border-radius: 12px`)+I(l+40,96,24,'search',c.ol)+T(l+68,96,'Rechercher un son…',{z:16,c:c.on,ls:.5})+T(l+20,159.5,'Mes sons d’instruments',{z:16,w:700,c:c.on,ls:.25})
  +card(179,64)+I(l+40,211,24,'pco',c.onv)+T(l+68,211,'Piano de la maison',{z:16,c:c.on,ls:.5})+pill(l+220.4,199.5,'Piano',0)+B(r-156,211,24,'pub',c.onv,'Proposer au catalogue',44)+B(r-108,211,24,'pen',c.onv,'Renommer',44)+B(r-60,211,24,'bin',c.onv,'Supprimer',44)+T(l+20,270.5,'Catalogue',{z:16,w:700,c:c.on,ls:.25});
  let y=290;for(const [s,w,d,lic,cost,by,pr] of L_){if(!s||y>bot-t0)break;const h=by?82:80,m=y+h/2,a=by?634-610:32;b+=card(y,h)+I(l+40,m,24,'pco',c.onv)+T(l+68,y+a-(by?0:.1),s,{z:16,c:c.on,ls:.5})+pill(l+68+w+8,y+a-11.5,d?'Batterie':'Piano',d)+T(l+68,y+(by?44.5:52.4),lic,{z:12,c:c.onv,ls:.4})+(by?T(l+68,y+61.5,'Proposé par '+by,{z:12,c:c.onv,ls:.25,it:1}):'');
   if(!cost)b+=B(r-60,m,24,'flg',c.onv,'Signaler',44);else if(pr)b+=T(r-229.4,m,cost+' pts',{z:12.5,w:700,c:c.pr,a:'r',ls:.25})+I(r-201,m,16,'prem2',pc)+T(r-185,m,'Inclus dans Premium',{z:14,w:500,c:pc,ls:.1});
   else b+=T(r-172.8,m,cost+' pts',{z:12.5,w:700,c:c.pr,a:'r',ls:.25})+`<button style="position: absolute; left: ${n(r-164.6)}px; top: ${m-20}px; width: 128.6px; height: 40px; border-radius: 20px; background: ${pc}; color: #EDE0FF; display: flex; align-items: center; gap: 8px; padding-left: 16px; font-size: 14px; font-weight: 500; letter-spacing: .1px">${G('prem2',16,'#EDE0FF')}Débloquer</button>`;y+=h;}
  put(f,'Sons',12,c.bg,R(0,t0,W,bot-t0,'overflow: hidden',b)+R(0,0,W,t0+56,`background: ${c.low}`)+B(l+28,t0+28,24,'backios',c.on,'Retour',44)+T(l+72,t0+28,'Hub de sons d’instruments',{z:22,c:c.on,tag:'h1'})+B(r-32,t0+28,24,'ladd',c.on,'Ajouter',44));}}
