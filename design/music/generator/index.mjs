import fs from 'fs';import {boards,order,ROOT} from './lib.mjs';
import './today.mjs'; await import('./new.mjs');
const notes={};const t=(id,x,y,text,maxW,page)=>notes[id]={x,y,text,kind:'title1',maxW,page};
t('a1',0,-260,'Aujourd’hui dans l’app',4000,'actuel');
t('b1',0,-260,'Refonte « Laque et ivoire »',4000,'refonte');
const hasNew=order.some(o=>boards[o].page==='refonte');
const ordered=[...order.filter(o=>boards[o].page==='refonte'),...order.filter(o=>boards[o].page!=='refonte')];
fs.writeFileSync(ROOT+'/canvas/project/canvas.json',JSON.stringify({v:3,createdOnFiles:{v:1,at:'2026-12-23T11:00:00Z'},title:'Cymbra Music, écrans et refonte',launch:{view:'canvas',page:hasNew?'refonte':'actuel'},pages:[{id:'actuel',name:'Aujourd’hui'},...(hasNew?[{id:'refonte',name:'Refonte'}]:[])],boards,order:ordered,notes,designSystems:[]},null,1));
