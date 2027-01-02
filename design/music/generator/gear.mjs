// The settings wheel, always at hand: beside the account at the bottom of the menu, and at the top of the
// home on a phone. Applied to the finished drawing, so that the screens drawn over another one get it too.
import {F,G,B} from './lib.mjs';
const flex='display: flex; align-items: center;';
export function withGear(f,t,b){
 if(f!=='P'){const h=F[f].h,w=(f==='D'?216:200)-28,T=f==='T';
  return b.replace(new RegExp(`(<button style="position: absolute; left: 14px; top: ${h-88}px; )width: ${w}px; height: 48px; ${flex} gap: 12px; padding: 0 14px;([^"]*?)font-size: 15px([^"]*">(?:<span[^>]*>[^<]*</span>)?(?:Mon profil|Se connecter)</button>)(?!<button aria-label="Réglages)`,'g'),
   (_,a,c,d)=>`${a}width: ${w-50}px; height: 48px; ${flex} gap: ${T?6:8}px; padding: 0 0 0 ${!T?10:d.includes('Mon profil')?8:2}px; white-space: nowrap;${c}font-size: ${T?14:15}px${d}`+B(14+w-22,h-64,24,'gears',t.tx,'Réglages'));}
 // a signed-in home: the streak and the profile, then what stands before them
 const at=(s,x)=>s.replace(`left: ${x}px`,`left: ${x-44}px`);
 return b.replace(/(<button aria-label="Ma série : \d+ jours?" style="position: absolute; )left: 782px; top: 4px([\s\S]*?<\/button>)(<button aria-label="Mon profil" style="position: absolute; )left: 848px; top: 4px([^"]*">)(<span style="[^"]*">)<span[\s\S]*?<\/span><\/span><\/button>/g,
   (_,a,c,d,e,s)=>`${a}left: 738px; top: 4px${c}${d}left: 804px; top: 4px${e}${s}${G('person',20,t.tx)}</span></button><button aria-label="Réglages" style="position: absolute; left: 848px; top: 4px${e}${s}${G('gears',20,t.tx)}</span></button>`)
  .replace(/<button aria-label="Rejoindre le Discord" style="position: absolute; left: 676px; top: 4px/g,m=>b.includes('aria-label="Ma série')?at(m,676):m);
}
