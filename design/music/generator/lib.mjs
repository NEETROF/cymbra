import fs from 'fs';
// work folder: receives the drawings; see README.md
export const ROOT=process.env.CYMBRA_DESIGN_WORK||new URL('./.work',import.meta.url).pathname;
for(const d of ['canvas/project','local'])fs.mkdirSync(`${ROOT}/${d}`,{recursive:true});
export const data=f=>JSON.parse(fs.readFileSync(new URL('./data/'+f,import.meta.url)));
const BR='/_blob/2a9aad700cecb36ffadedab056ee3e70', MI='/_blob/094b2c0b295269339d7f1e7790f78a9b';
export const SYS=`-apple-system, BlinkMacSystemFont, 'SF Pro Text', Inter, Roboto, sans-serif`;
export const boards={}, order=[];
export function page(file,{title,w,h,body,font=SYS,gfonts='',bg,x,y,pg,fg='#DAE2FD'}){
  const head=(b,m)=>`${gfonts?`<link rel="stylesheet" href="${gfonts}">\n`:''}<style>
@font-face{font-family:'Bravura';src:url('${b}') format('opentype')}
@font-face{font-family:'MIcons';src:url('${m}') format('opentype')}
body{margin:0}
a{color:inherit;text-decoration:none}a:hover{color:inherit}
button{font:inherit;color:inherit;border:0;background:none;padding:0;margin:0;cursor:pointer}
button:focus-visible,a:focus-visible{outline:2px solid #7FB2FF;outline-offset:2px}
</style>`;
  const root=`<div style="position: relative; width: ${w}px; height: ${h}px; overflow: hidden; background: ${bg}; color: ${fg}; font-family: ${font.replace(/"/g,"'")}">\n${body}\n</div>`;
  fs.writeFileSync(`${ROOT}/canvas/project/${file}.dc.html`,`<!doctype html>
<html lang="fr">
<head>
<meta charset="utf-8">
<title>${title}</title>
<script src="./support.js"></script>
</head>
<body>
<x-dc>
<helmet>
${head(BR,MI)}
</helmet>
${root}
</x-dc>
<script type="text/x-dc" data-dc-script data-props='{"$preview":{"width":${w},"height":${h}}}'>
class Component extends DCLogic {
renderVals() { return {}; }
}
</script>
</body>
</html>
`);
  fs.writeFileSync(`${ROOT}/local/${file}.html`,`<!doctype html><html lang="fr"><head><meta charset="utf-8"><title>${title}</title>${head('Bravura.otf','MaterialIcons-Regular.otf')}</head><body>${root}</body></html>`);
  boards[file+'.dc.html']={x,y,w,h,title,...(pg?{page:pg}:{})}; order.push(file+'.dc.html');
}
export const n=v=>+(+v).toFixed(2);
// text centred vertically on cy ; a: l|c|r
export function T(x,cy,s,{z=14,w=400,c='#DAE2FD',a='l',ls=0,f='',mw=0,tag='div',it=0,lh,cw=600}={}){
  lh=lh||Math.round(z*1.4);
  const pos=a==='l'?`left: ${n(x)}px`:a==='r'?`left: ${n(x-600)}px; width: 600px; text-align: right`:`left: ${n(x-cw/2)}px; width: ${cw}px; text-align: center`;
  return `<${tag} style="position: absolute; ${pos}; top: ${n(cy-lh/2)}px; margin: 0; font-size: ${z}px; line-height: ${lh}px; font-weight: ${w}; color: ${c}; white-space: ${mw?'normal':'nowrap'};${mw?` width: ${mw}px;`:''}${ls?` letter-spacing: ${ls}px;`:''}${f?` font-family: ${f};`:''}${it?' font-style: italic;':''}">${s}</${tag}>`;
}
export const IC={pco:0xe4ce,pub:0xf2d5,pen:0xf00d,bin:0xe1bb,flg:0xf07b,swap:0xf01fa,search:0xe567,swipe:0xe629,board:0xf158,lib:0xf161,login:0xe3b2,piano:0xe4be,album:0xee67,play:0xe4cb,heart:0xe25b,back:0xe092,backios:0xe094,usb:0xe697,speed:0xe5e0,note:0xe415,audio:0xe0b6,tune:0xe683,pause:0xe47c,rew:0xe259,prev:0xe5be,add:0xe047,rem:0xe516,hour:0xe327,check:0xe156,water:0xe6d2,ar:0xe6b4,right:0xe15f,book:0xf1c2,article:0xe0a2,repeat:0xe51f,cup:0xf01a,eq:0xe2e3,flag:0xf07b,hb:0xe25c,ladd:0xf15f,today:0xe66a,person:0xe491,cloud:0xef62,pianoi:0xe4be,more:0xf720,vol:0xf029a,cc:0xe159,hbr:0xf737,hr:0xf738,lockr:0xf889,openr:0xf887,x:0xf647,folder:0xf091,up:0xf026b,prem:0xf06a1,clock:0xf012b,no:0xef28,gear:0xf36e,globe:0xe4f0,podium:0xf158,fire:0xe392,give:0xe6c6,rate:0xe507,school:0xe559,hist:0xe314,prem2:0xf05ae,lock:0xe3b1,gears:0xf0164,podr:0xf848,close:0xe16a,stars:0xf01d5,cup2:0xe22c,replay:0xe523,minus:0xe518,sync:0xf0207,cloff:0xf64e,clup:0xf651,ok:0xf635};
export const G=(i,z,c,st='')=>`<span aria-hidden="true" style="font-family: MIcons; font-size: ${z}px; line-height: 1; font-weight: 400; letter-spacing: 0; color: ${c};${st}">${String.fromCodePoint(IC[i])}</span>`;
export const I=(cx,cy,z,i,c)=>`<div aria-hidden="true" style="position: absolute; left: ${n(cx-z/2)}px; top: ${n(cy-z/2)}px; width: ${z}px; height: ${z}px; font-family: MIcons; font-size: ${z}px; line-height: 1; color: ${c}">${String.fromCodePoint(IC[i])}</div>`;
export const B=(cx,cy,z,i,c,label,hit=44,st='')=>`<button aria-label="${label}" style="position: absolute; left: ${n(cx-hit/2)}px; top: ${n(cy-hit/2)}px; width: ${hit}px; height: ${hit}px; display: flex; align-items: center; justify-content: center;${st}">${G(i,z,c)}</button>`;
export const R=(x,y,w,h,st,inner='')=>`<div style="position: absolute; left: ${n(x)}px; top: ${n(y)}px; width: ${n(w)}px; height: ${n(h)}px; box-sizing: border-box; ${st}">${inner}</div>`;
export const SVG=(x,y,w,h,inner,vb,label)=>`<svg ${label?`role="img" aria-label="${label}"`:'aria-hidden="true"'} style="position: absolute; left: ${n(x)}px; top: ${n(y)}px; display: block; overflow: hidden" width="${n(w)}" height="${n(h)}" viewBox="${vb||`${n(x)} ${n(y)} ${n(w)} ${n(h)}`}">${inner}</svg>`;
export const BV=(x,y,z,cp,c,a='start')=>`<text x="${n(x)}" y="${n(y)}" font-family="Bravura" font-size="${n(z)}" fill="${c}" text-anchor="${a}">${typeof cp==='string'?cp:String.fromCodePoint(cp)}</text>`;
export const L=(x1,y1,x2,y2,c,w=1,o='')=>`<line x1="${n(x1)}" y1="${n(y1)}" x2="${n(x2)}" y2="${n(y2)}" stroke="${c}" stroke-width="${w}" ${o}/>`;
export const E=(cx,cy,rx,ry,o)=>`<ellipse cx="${n(cx)}" cy="${n(cy)}" rx="${n(rx)}" ry="${n(ry)}" ${o}/>`;
export const RC=(x,y,w,h,o)=>`<rect x="${n(x)}" y="${n(y)}" width="${n(w)}" height="${n(h)}" ${o}/>`;
export const F={D:{w:1440,h:900,n:'Ordinateur'},T:{w:1376,h:1032,n:'Tablette'},P:{w:956,h:440,n:'Mobile'}};
// score engraver working in desktop-capture coordinates ; X,Y map, k scale
export function engraver({X,Y,k,col}){
  const o=[]; const e={o,
    N:(x,y,c,hollow)=>o.push(`<ellipse cx="${n(X(x))}" cy="${n(Y(y))}" rx="${n((hollow?6.8:7.9)*k)}" ry="${n((hollow?4:5.7)*k)}" transform="rotate(-20 ${n(X(x))} ${n(Y(y))})" ${hollow?`fill="none" stroke="${c}" stroke-width="${n(2.4*k)}"`:`fill="${c}"`}/>`),
    V:(x,y1,y2,c=col.stem)=>o.push(L(X(x),Y(y1),X(x),Y(y2),c,n(1.4*k))),
    // beam : over notes [x,y] ; up or down
    M:(ns,by,c,up,t)=>{const s=up?7:-7; const xs=ns.map(a=>X(a[0])+s*k);
      ns.forEach((a,i)=>o.push(L(xs[i],Y(a[1]),xs[i],Y(by),col.stem,n(1.4*k))));
      o.push(RC(xs[0]-.7,Y(by)-3*k,xs.at(-1)-xs[0]+1.4,6*k,`fill="${col.beam}"`));
      ns.forEach(a=>e.N(a[0],a[1],c));
      if(t)o.push(BV((xs[0]+xs.at(-1))/2,Y(t),27*k,0xE883,col.ink,'middle'));},
    led:(x,y)=>o.push(L(X(x)-12*k,Y(y),X(x)+12*k,Y(y),col.line,1)),
    rest:(x,y)=>o.push(BV(X(x),Y(y),48*k,0xE4E5,col.ink,'middle')),
    slur:(x1,y1,x2,y2,h)=>o.push(`<path d="M${n(X(x1))} ${n(Y(y1))} Q${n((X(x1)+X(x2))/2)} ${n((Y(y1)+Y(y2))/2+2*h*k)} ${n(X(x2))} ${n(Y(y2))}" fill="none" stroke="${col.slur||col.ink}" stroke-width="1.4"/>`),
    staff:(x1,x2,y)=>{for(let i=0;i<5;i++)o.push(L(x1,Y(y+12*i),x2,Y(y+12*i),col.line,1));},
    clef:(x,y,t,xk=k)=>o.push(t==='F'?BV(x,Y(y+12),48*k,0xE062,col.ink):BV(x,Y(y+36),48*k,0xE050,col.ink)),
    key4:(x,y,bass)=>[0,18,-6,12].forEach((d,i)=>o.push(BV(x+i*11.6*k,Y(y+d+(bass?12:0)),48*k,0xE262,col.ink))),
    time:(x,y)=>{o.push(BV(x,Y(y+12),48*k,0xE084,col.ink));o.push(BV(x,Y(y+36),48*k,0xE084,col.ink));},
    raw:s=>o.push(s)};
  return e;
}
// the first bars of the Arabesque, shared by today's and the redesigned "choose a passage"
export function arabesqueSystems(e,sys,{BL,AM,dyn,small,clash=true}){
  const {N,V,M,led,rest,slur,o}=e;
  const tr=(by,up)=>clash?(up?by-16:by+9):(up?by-10:by+21);
  if(sys===1){
    rest(131,170); M([[234,164],[268,152],[303,146]],208,BL,0,tr(208,0)); M([[337,140],[371,158],[405,170]],214,BL,0,tr(214,0)); rest(440,170);
    [131,166].forEach(x=>0); led(131,350); M([[131,350],[166,338],[200,320]],276,AM,1,tr(276,1)); rest(234,314);rest(337,314);
    led(509,350); M([[440,326],[474,344],[509,356]],282,AM,1,tr(282,1)); slur(131,350,509,356,-69);
    V(560,146,338,col(e));
    rest(571,170); M([[674,176],[708,164],[742,158]],220,BL,0,tr(220,0)); M([[777,152],[811,170],[846,182]],226,BL,0,tr(226,0)); rest(880,170);
    led(571,350);led(571,362);led(606,350); M([[571,362],[606,350],[640,332]],288,AM,1,tr(288,1)); rest(674,314);rest(777,314);
    led(914,350);led(949,350);led(949,362); M([[880,338],[914,356],[949,368]],294,AM,1,tr(294,1)); slur(571,362,949,368,-69);
    V(1000,146,338,col(e));
    rest(1042,170); [[0,1138,1106,1],[190,1328,1296,2]].forEach(([d,x])=>{V(x+7,164,120);M([[x,164],[1169+d,188],[1201+d,176]],232,BL,0,tr(232,0));});
    V(1240,146,102);V(1226,176,220);N(1233,146,BL);N(1233,176,BL);N(1391,176,BL);slur(1207,180,1227,180,3);
    e.clef(e.X(1003),290,'F');
    [[0,302],[190,308]].forEach(([d,y])=>{V(1036+d,y,y+45); led(1106+d,278);led(1138+d,278); M([[1043+d,y],[1075+d,290],[1106+d,278]],234,AM,1,tr(234,1)); V(1145+d,278,236); N(1138+d,278,AM); slur(1111+d,282,1133+d,282,3);});
  }
  if(sys===2){
    V(113,482,437);V(99,494,540);N(106,482,BL);N(106,494,BL);
    V(212,482,437);M([[205,482],[238,506],[271,494]],550,BL,0,tr(550,0)); V(312,464,419);V(298,494,540);N(305,464,BL);N(305,494,BL);slur(276,498,299,498,3);
    V(411,452,407);led(404,452);M([[404,452],[437,494],[470,482]],538,BL,0,tr(538,0));
    V(99,632,677);led(172,596);led(205,596);M([[106,632],[139,608],[172,596]],552,AM,1,tr(552,1));V(212,596,552);N(205,596,AM);slur(177,600,200,600,3);
    V(298,638,683);led(371,596);led(404,596);led(371,584);led(404,584);M([[305,638],[338,608],[371,584]],540,AM,1,tr(540,1));V(411,584,540);N(404,584,AM);slur(376,588,399,588,3);
    slur(106,632,305,638,-30);slur(205,482,564,452,-52);
    V(520,464,656,col(e));
    led(564,452);V(557,452,497);N(564,452,BL);led(655,452);V(648,452,497);N(655,452,BL,1);
    led(838,452);M([[838,452],[869,458],[900,464]],508,BL,0,tr(508,0));slur(404,452,564,452,7);slur(564,452,900,464,-41);slur(655,452,838,452,7);
    e.clef(e.X(523),608,'G');
    [668,680,692,704,716].forEach(y=>led(564,y));[668,680,692].forEach(y=>led(594,y));[668,680].forEach(y=>led(625,y));led(655,668);
    M([[564,716],[594,692],[625,680]],760,AM,0,tr(760,0));M([[655,668],[686,662],[716,650]],712,AM,0,tr(712,0));M([[747,638],[778,626],[808,620]],682,AM,0,tr(682,0));M([[838,626],[869,632],[900,638]],682,AM,0,tr(682,0));
    V(947,464,656,col(e));
    rest(989,488);M([[1098,470],[1134,464],[1170,482]],526,BL,0,tr(526,0));M([[1206,470],[1243,488],[1278,482]],532,BL,0,tr(532,0));M([[1315,500],[1351,488],[1387,506]],444,BL,1,tr(444,1));
    e.clef(e.X(950),608,'F');led(990,668);
    M([[990,668],[1044,644],[1098,626],[1152,614]],712,AM,0);M([[1206,602],[1260,614],[1315,626],[1369,644]],688,AM,0);slur(990,668,1369,644,-90);
  }
  if(sys===3){
    M([[106,818],[137,830],[168,818]],774,BL,1,tr(774,1));V(206,836,792);N(199,836,BL,1);V(391,842,797);led(384,842);N(384,842,BL);
    V(494,782,975,col(e));
    led(506,842);V(513,848,804);N(506,848,BL);e.raw(BV(e.X(513),e.Y(804),48*e.k,0xE240,e.c.ink));e.raw(BV(e.X(570),e.Y(806),48*e.k,0xE4E6,e.c.ink,'middle'));
    M([[635,788],[678,782],[721,800]],844,BL,0,tr(844,0));M([[764,788],[807,806],[850,800]],850,BL,0,tr(850,0));M([[894,818],[937,806],[980,824]],762,BL,1,tr(762,1));
    slur(635,788,1330,842,-87);V(1040,782,975,col(e));
    M([[1052,818],[1083,830],[1114,818]],774,BL,1,tr(774,1));V(1152,836,792);N(1145,836,BL,1);V(1337,842,797);led(1330,842);N(1330,842,BL);
    led(106,986);M([[106,986],[152,956],[195,944],[238,932]],1030,AM,0);M([[284,914],[330,932],[376,944],[421,956]],1000,AM,0);slur(106,986,421,956,-85);
    led(506,986);M([[506,986],[570,962],[635,944],[700,932]],1030,AM,0);M([[764,920],[829,932],[894,944],[958,962]],1030,AM,0);slur(506,986,958,962,-85);
    led(1052,986);M([[1052,986],[1098,956],[1145,944],[1190,932]],1030,AM,0);M([[1237,914],[1283,932],[1330,944],[1375,956]],1000,AM,0);slur(1052,986,1375,956,-85);
  }
}
const col=e=>e.c.bar;
