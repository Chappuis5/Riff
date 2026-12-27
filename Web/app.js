'use strict';
const $ = id => document.getElementById(id);
const h = value => String(value).replace(/[&<>"']/g,c=>({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[c]));
const randomize = list => {
  const result = list.slice();
  for(let i = result.length-1; i > 0; i--) {
    const j = Math.floor(Math.random()*(i+1));
    [result[i], result[j]] = [result[j], result[i]];
  }
  return result;
};
const day = (offset=0) => {
  const d = new Date();
  d.setDate(d.getDate()+offset);
  return [d.getFullYear(), d.getMonth()+1, d.getDate()].join('-');
};
const storageKey='riff.web.v2';
function emptyProfile() { return {level:0,clean:[],done:[],due:[],daily:{},runs:{},goal:20,memory:{},timing:{}} }
let library={selected:'electric', custom:[],profiles:{}};
try {
  const saved=localStorage.getItem(storageKey);
  if(saved) library=JSON.parse(saved);
  else {
    const old=JSON.parse(localStorage.getItem('riff.web.v1')||'{}');
    library.selected=old.guitar || 'electric';
    library.custom=old.custom||[];
    delete old.custom;
    library.profiles[library.selected]=old;
  }
} catch {}
let db, plan, D;
function setInstrument(name) {
  library.selected=name;
  plan=catalog.plans[name];
  db=library.profiles[name]=Object.assign(emptyProfile(),library.profiles[name]||{});
  if(!Number.isInteger(db.level)||!catalog.levels[db.level])db.level=0;
  D=new Map(plan.lessons.flatMap(l=>l.ids.map((id,i)=>[id,l.drills[i]])));
}
if(!library||typeof library!=='object'||Array.isArray(library))library={};
if(!library.profiles||typeof library.profiles!=='object'||Array.isArray(library.profiles))library.profiles={};
if(!Object.hasOwn(catalog.plans,library.selected))library.selected='electric';
library.custom=(Array.isArray(library.custom)?library.custom:[]).filter(raw=>{try{personal(raw);return true}catch{return false}});
setInstrument(library.selected);
function save() {
  try { localStorage.setItem(storageKey,JSON.stringify(library)); }
  catch { $('status').textContent = 'Stockage indisponible. Tes progrès restent dans cette session.'; }
}
const piano=()=>library.selected==='piano';
function midnight(add=0){const d=new Date();d.setHours(0,0,0,0);d.setDate(d.getDate()+add);return d.getTime()}
function scheduled(){
  return Object.keys(db.memory).map(Number).filter(n=>db.memory[n].next<=Date.now()&&!db.due.includes(n))
    .sort((a,b)=>db.memory[a].next-db.memory[b].next||a-b);
}
function record(id,independent,review) {
  if(!independent){
    if(!db.due.includes(id)) db.due.push(id);
    delete db.memory[id];return;
  }
  db.due=db.due.filter(n=>n!==id);
  const old=db.memory[id];
  if(old&&(!review||old.next>Date.now()))return;
  const stage=Math.min((old?.stage??-1)+1,catalog.intervals.length-1);
  db.memory[id]={stage,next:midnight(catalog.intervals[stage])};
}
let boardEvent=null,beatEvent=null,ctx, voices=[], timers=[], buffers=new Map();
function stop(reset=true) {
  if(reset){boardEvent=null; beatEvent=null;}
  voices.forEach(v=>{try {v.stop();} catch {}});
  timers.forEach(clearTimeout);
  voices=[]; timers=[];
  document.querySelectorAll('.playing').forEach(el=>el.classList.remove('playing'));
}
function sound(midi,delay=0,seconds=.88,level=.58,target=null) {
  ctx ??= new AudioContext();
  if(ctx.state !== 'running') ctx.resume();
  const data = samples[library.selected];
  const base = Object.keys(data).map(Number).reduce((a,b)=>Math.abs(a-midi)<=Math.abs(b-midi)?a:b);
  const key = library.selected + base;
  if(!buffers.has(key)){
    const bytes=Uint8Array.from(atob(data[base]),c=>c.charCodeAt(0));
    const pcm = new Int16Array(bytes.buffer);
    const buffer=ctx.createBuffer(1,pcm.length,32000);
    const channel=buffer.getChannelData(0);
    for(let i=0;i<pcm.length;i++) channel[i]=pcm[i]/32768;
    buffers.set(key,buffer);
  }
  const src=ctx.createBufferSource(), gain=ctx.createGain(), start=ctx.currentTime+delay+.01;
  src.buffer=buffers.get(key);
  const rate=2**((midi-base)/12);
  seconds = Math.max(.03, Math.min(seconds,src.buffer.duration/rate-.005));
  src.playbackRate.setValueAtTime(rate,start);
  if(target != null){
    src.playbackRate.setValueAtTime(rate,start+seconds*.55);
    src.playbackRate.exponentialRampToValueAtTime(2**((target-base)/12),start+seconds*.9);
  }
  gain.gain.setValueAtTime(0,start);
  gain.gain.linearRampToValueAtTime(level,start+.004);
  gain.gain.setValueAtTime(level,start+seconds*.72);
  gain.gain.linearRampToValueAtTime(0,start+seconds);
  src.connect(gain).connect(ctx.destination); src.start(start);src.stop(start+seconds);
  voices.push(src);
  src.onended=()=>{ voices=voices.filter(v=>v!==src); };
  return {src, gain, base};
}
const view = $('stage');
let revealed=false,played=[],scene='path', round, answer, sub=0, order=[], heard=false, hint=false;
const levelStart=()=>catalog.levelStarts[db.level];
const levelEnd=()=>catalog.levelStarts[db.level+1]??plan.path.length;
const levelAt=i=>catalog.levelStarts.filter(n=>n<=i).length-1;
const levelPath=()=>plan.path.slice(levelStart(),levelEnd());
const next=()=>plan.path.slice(levelStart()).map(i=>plan.lessons[i]).find(l=>!db.done.includes(l.id));
const startChapter=()=>{
  const remaining=levelPath().find(id=>!db.done.includes(id));
  return Math.floor((remaining==null?levelEnd()-1:plan.path.indexOf(remaining))/4);
};
let chapter=startChapter();
const lessonButton = l=>{
  const active = db.done.includes(l.id)||db.runs[l.id]||l.requires==null||db.done.includes(l.requires);
  const done = db.done.includes(l.id);
  return '<button class="lesson" data-lesson="'+l.id+'" '+(active?'':'disabled')+'><span class="node">'+(db.clean.includes(l.id)?'★':done?'✓':plan.path.indexOf(l.id)-levelStart()+1)+'</span><span><strong>'+h(l.title)+'</strong><span class="dim">'+h(l.detail)+'</span></span><span class="go">'+(active?db.runs[l.id]?'Reprendre':done?'Rejouer':'Commencer':'')+'</span></button>';
};
function screen(name){
  stop(); scene=name;
  $('free').className=scene==='free'?'on':'';
  endFree();
  $('path').className=['songs','free'].includes(scene)?'':'on';
  $('songs').className=scene==='songs'?'on':'';
}
function home(){
  screen('path');
  const today=db.daily[day()]||0, xp=Object.values(db.daily).reduce((a,b)=>a+b,0);
  let streak=0,offset=today?0:-1;
  while(db.daily[day(offset--)]>0) streak++;
  const workshop=plan.lessons[plan.workshop];
  const track=levelPath(), maxChapter=levelEnd()/4-1, minChapter=levelStart()/4;
  const levels='<div class="levels" role="group" aria-label="Niveau">'+catalog.levels.map((title,i)=>
    '<button data-level="'+i+'" aria-pressed="'+(db.level===i)+'">'+h(title)+'</button>').join('')+'</div>';
  const due=db.due.length+scheduled().length;
  const goals=catalog.tempoGoals[db.level];
  const pending=goals.filter(g=>(db.timing[g.index]?.best||0)<g.bpm);
  const target=pending[0]??goals[0];
  const allClean=track.every(n=>db.clean.includes(n));
  const tempoText=pending.length?catalog.patterns[target.index].name+' · objectif '+target.bpm+' BPM':
    allClean?'Niveau validé ★':'Tempos cibles atteints';
  const known=Object.values(db.memory).filter(x=>x.stage>=2).length;
  view.innerHTML = '<div class="grid"><section class="scene box"><div class="row"><label>Mon parcours</label><span class="dim">'+track.filter(n=>db.done.includes(n)).length+' / '+track.length+' leçons · ★ '+track.filter(n=>db.clean.includes(n)).length+' sans aide ni erreur</span></div>'+levels+
    '<div class="row"><h1>'+h(plan.chapters[chapter])+'</h1><div><button id="prev" aria-label="Chapitre précédent" '+(chapter>minChapter?'':'disabled')+'>‹</button> '+(chapter+1-minChapter)+' / '+(maxChapter+1-minChapter)+' <button id="next" aria-label="Chapitre suivant" '+(chapter>=maxChapter?'disabled':'')+'>›</button></div></div>'+
    '<div>'+plan.path.slice(chapter*4,chapter*4+4).map(id=>lessonButton(plan.lessons[id])).join('')+'</div><small>4 exercices par leçon · +'+catalog.newXP+' XP à la première réussite</small>'+
    '<details class="routine"><summary>Valider ce niveau</summary><p>Gagne une étoile par leçon en la terminant sans aide ni erreur. Valide aussi chaque tempo deux fois de suite.'+(db.level?' À chaque nouvelle séance, les intervalles et les transpositions changent.':'')+'</p>'+goals.map(g=>'<small>'+((db.timing[g.index]?.best||0)>=g.bpm?'✓ ':'• ')+h(catalog.patterns[g.index].name)+' · '+g.bpm+' BPM · '+catalog.patterns[g.index].required+' %</small>').join('')+'</details>'+
    '<details class="routine"><summary>Ma séance de 10 min</summary><p>2 min · '+(due?'Révise tes rappels du jour.':'Échauffe-toi avec l’atelier.')+'<br>3 min · Travaille la prochaine leçon lentement.<br>2 min · Cherche deux passages réguliers au défi rythme.<br>3 min · Isole une mesure à 60 % dans Morceaux.</p><small>Un acquis correspond à deux rappels espacés réussis sans aide.</small></details></section>'+
    '<aside><section class="box"><div class="row"><h2>Objectif du jour</h2><select aria-label="Objectif du jour" id="goal">'+catalog.goals.map(x=>'<option value="'+x+'" '+(x===db.goal?'selected':'')+'>'+x+' XP</option>').join('')+'</select></div><h1 class="accent">'+today+' / '+db.goal+' XP</h1><div class="bar"><i style="width:'+Math.min(100,today/db.goal*100)+'%"></i></div><div class="row"><b class="orange">'+streak+' jour'+(streak===1?'':'s')+' de suite</b><strong>'+xp+' XP</strong></div></section>'+
    '<section class="box"><label>Atelier</label><h2>'+h(workshop.title)+'</h2><p>'+h(workshop.detail)+'</p><button class="warm" data-lesson="'+workshop.id+'">'+(db.done.includes(workshop.id)?'Rejouer':'Pratiquer')+'</button></section>'+
    '<button id="pulse">Défi rythme · Métronome<small>'+h(tempoText)+'</small></button>'+
    '<section class="box"><h2>Mémoire · '+known+' acquis</h2><p>'+(due?due+' à revoir · erreurs et rappels du jour':'Retrouve les notes sans les indications.')+'</p><button data-lesson="-1" '+(db.done.length||db.due.length?'':'disabled')+'>Réviser · +'+catalog.reviewXP+' XP</button></section></aside></div>';
  view.querySelectorAll('[data-level]').forEach(b=>b.onclick=()=>{
    db.level=Number(b.dataset.level);chapter=startChapter();save();home();
  });
  $('pulse').onclick=()=>rhythm(target.index);
  $('prev').onclick=()=>{chapter--;home()};
  $('next').onclick=()=>{chapter++;home()};
  $('goal').onchange=e=>{db.goal=Number(e.target.value);save();home()};
  document.querySelectorAll('[data-lesson]').forEach(b=>b.onclick=()=>begin(Number(b.dataset.lesson)));
}
function newRun(id,ids){
  const variants={};
  db.lastVariants??={};
  for(const key of ids){
    const n=D.get(key).alternatives?.length;
    if(!n)continue;
    const pool=Array.from({length:n+1},(_,i)=>i).filter(i=>i!==db.lastVariants[key]);
    variants[key]=db.lastVariants[key]=pool[Math.floor(Math.random()*pool.length)];
  }
  return {id,ids,misses:[],size:ids.length,variants};
}
function currentDrill(){
  const key=round.ids[0],base=D.get(key);
  return base.alternatives?.[(round.variants?.[key]??0)-1]??base;
}
function begin(id) {
  const l = plan.lessons[id];
  if(l && !db.done.includes(id) && !db.runs[id] && l.requires!=null && !db.done.includes(l.requires)) return;
  const urgent=[...randomize(db.due),...scheduled()];
  const ids=l?l.ids.slice():urgent.concat(randomize(db.done.flatMap(i=>plan.lessons[i].ids).filter(n=>!urgent.includes(n)))).slice(0,4);
  if (!ids.length) return;
  round=db.runs[id]||newRun(id,ids);
  if(plan.path.includes(id)){
    db.level=levelAt(plan.path.indexOf(id));
    chapter=Math.floor(plan.path.indexOf(id)/4);
  }
  db.runs[id]=round;save();
  screen('lesson'); prepare();
}
function prepare(){
  answer=null; revealed=false; played=[]; sub=0; heard=false; hint=false;
  order=randomize(currentDrill().answers);
  exercise();
}
const at = n=>catalog.tuning[n.string]+n.fret;
const label = n=>catalog.strings[n.string]+' · '+(n.fret?'case '+n.fret:'à vide')+' · '+catalog.scale[at(n)%12];
function neck(active,locked=false,tuning=catalog.tuning){
  let out='<div class="neck">';
  for(let s=0;s<6;s++) for(let f=0;f<=12;f++){
    const on=active.some(n=>n.string===s&&n.fret===f);
    const name=tuning===catalog.tuning?label({string:s,fret:f}):catalog.scale[tuning[s]%12]+' · case '+f;
    out+='<button style="--wire:'+(1+s*.33)+'px" '+(locked?'disabled':'')+' aria-label="'+name+'" data-pos="'+s+','+f+'" class="'+(on?'active':'')+'"><span>'+(on?f:f===0?(tuning[s]===catalog.tuning[s]?catalog.labels[s]:catalog.scale[tuning[s]%12]):'')+'</span></button>';
  }
  return out+Array.from({length:13},(_,i)=>'<b>'+i+'</b>').join('')+'</div>';
}
function enableNeck(pick){
  view.querySelectorAll('[data-pos]').forEach(b=>b.onclick=()=>{
    const [string,fret]=b.dataset.pos.split(',').map(Number); pick({string,fret},b);
  });
}
function exercise(){
  const id=round.ids[0], q=currentDrill(), play=!q.answers.length, listening=!play&&(q.keys??q.notes).length>0;
  const done=round.size-round.ids.length+Number(answer?.correct||0);
  const note=q.notes[sub],covered=play&&(round.id===-1||
    (plan.path.indexOf(round.id)>=catalog.levelStarts[1]&&id===plan.lessons[round.id]?.ids.at(-1)))&&!revealed&&!answer;
  const hidden=covered||q.readStaff&&!revealed&&!answer;
  let out='<div class="row headline"><button class="flat" id="exit">‹ Mon parcours</button><b>'+h(plan.lessons[round.id]?.title||'Révision')+'</b><strong class="accent">'+done+' / '+round.size+'</strong></div>'+
    '<section class="box stage"><label>'+(play?'À toi de jouer':listening?'À l’oreille':'Repères')+'</label><h1>'+h(covered?'Écoute, puis rejoue de mémoire':q.title)+'</h1>';
  if(play&&!piano()&&!covered&&!answer&&plan.path.indexOf(round.id)>=catalog.levelStarts[1])
    out+='<p class="technique">'+h(q.tip)+'</p>';
  if(!piano()&&q.notes.length) out+='<div class="row left"><button class="primary" id="example">'+(heard?'Réécouter':'Écouter')+'</button>'+
    (play?'<div class="steps">'+q.notes.map((n,i)=>'<span class="'+(i===sub?'now':i<sub?'pos':'')+'">'+(covered&&i>=sub?'?':catalog.labels[n.string]+n.fret)+'</span>').join('')+'</div>':'<p>Écoute les notes avant de répondre.</p>')+'</div>';
  if(piano()&&q.keys) out+=pianoDrill(q,hidden,covered);
  if(play && !piano()){
    out+='<div class="row"><b class="accent">'+(covered?'Retrouve la phrase':note?label(note):'Phrase terminée')+'</b>'+(answer?'':'<button id="hint" class="flat">'+(hint?'Masquer l’aide':covered?'Voir les notes':'Montrer la case')+'</button>')+'</div>'+
      neck(answer?.correct?[q.notes.at(-1)]:answer||hint?[note]:[],!!answer)+'<small>Joue les positions dans l’ordre. Le 0 correspond à la corde à vide, tout à gauche.</small>';
  } else if(!play){
    out+='<div class="choices">'+order.map((a,i)=>'<button data-answer="'+i+'" '+(answer||listening&&!heard?'disabled':'')+' class="'+(answer&&a===q.answers[0]?'correct':answer?.value===a?'bad':'')+'">'+h(a)+'</button>').join('')+'</div>';
  }
  const listen=play&&!answer&&!q.together;
  if(listen)out+=micControls();
  else endMic();
  out+='</section>';
  if(answer) out+='<section class="box feedback" aria-live="polite"><div><strong class="'+(answer.correct?'accent':'orange')+'">'+(answer.correct?'Bien joué !':'On va la refaire')+'</strong><p>'+h(q.tip)+'</p></div><button class="primary" id="continue">'+(done===round.size?'Voir le bilan':'Continuer')+'</button></section>';
  view.innerHTML=out;
  if(listen)showInput(n=>{
    if(answer)return;
    const expect=piano()?q.keys[sub]:at(q.notes[sub]);
    if(n===expect){
      if(++sub===(q.keys??q.notes).length)mark(true);
      else {hint=false;exercise()}
    }else mark(false);
  });
  $('exit').onclick=()=>{chapter=startChapter();home()};
  if($('example')) $('example').onclick=()=>{
    stop(); const keys=q.keys??q.notes.map(at);
    keys.forEach((m,i)=>sound(m,q.together?0:.54*i,q.together?1.3:.53,q.together?.35:.58));
    heard=true;exercise()
  };
  if($('hint')) $('hint').onclick=()=>{
    hint=!hint;revealed=true;
    round.helped??=[]; if(!round.helped.includes(id))round.helped.push(id);
    db.runs[round.id]=round;save();exercise()
  };
  if(play&&piano()&&!answer)enableBoard(n=>{
    sound(n,0,1.3,.52);
    if(q.together&&played.includes(n))return;
    if(q.together?!q.keys.includes(n):q.keys[sub]!==n){mark(false);return}
    played.push(n);hint=false;
    if(++sub===q.keys.length)mark(true);else exercise();
  });else boardEvent=null;
  if(play&&!piano()) enableNeck(n=>{
    if(answer)return;
    stop(); sound(at(n));
    const ok=covered ? at(n)===at(note) : n.string===note.string && n.fret===note.fret;
    if(ok && ++sub<q.notes.length){hint=false;exercise();return}
    mark(ok);
  });
  view.querySelectorAll('[data-answer]').forEach(b=>b.onclick=()=>{
    const value=order[Number(b.dataset.answer)];mark(value===q.answers[0],value);
  });
  if($('continue')) $('continue').onclick=advance;
}
function mark(correct,value){
  if(answer) return;
  answer={correct,value};
  if(!correct){
    const id=round.ids[0];
    if(!round.misses.includes(id))round.misses.push(id);
    record(id,false,false);
    db.runs[round.id]=round;save();
  }
  exercise();
}
function advance(){
  stop();
  const id=round.ids.shift();
  if(!answer.correct) round.ids.push(id);
  else record(id,!round.misses.includes(id)&&!round.helped?.includes(id),round.id===-1);
  if(round.ids.length){db.runs[round.id]=round;save();prepare();return}
  const first=round.id>=0&&!db.done.includes(round.id), gain=first?catalog.newXP:catalog.reviewXP;
  if(first)db.done.push(round.id);
  if(round.id>=0&&!round.misses.length&&!round.helped?.length&&!db.clean.includes(round.id))db.clean.push(round.id);
  const today=day();
  db.daily[today]=(db.daily[today]||0)+gain;
  delete db.runs[round.id];save();
  scene='finish';
  const l=plan.lessons[round.id];
  view.innerHTML='<section class="box scene finish"><label>Bravo</label><h1>'+(l?'Leçon':'Révision')+' terminée !</h1><h1 class="accent">+'+gain+' XP</h1><p>'+Math.max(0,round.size-new Set(round.misses.concat(round.helped||[])).size)+' / '+round.size+' sans aide ni erreur</p><div class="row"><button id="exit">Mon parcours</button>'+(l?.song?'<button id="goSong">Ouvrir le morceau</button>':'')+(next()?'<button class="primary" id="again">'+(levelPath().includes(next().id)?'Leçon suivante':'Niveau suivant')+'</button>':'')+'</div></section>';
  $('exit').onclick=()=>{chapter=startChapter();home()};
  if($('again'))$('again').onclick=()=>begin(next().id);
  if($('goSong'))$('goSong').onclick=()=>{songIndex=catalog.songs.findIndex(s=>s.id===l.song);bar=l.bar;songs()};
}

let songIndex=0,bar=0,speed=70;
function personal(r){
  if(r?.format!=='riff.v1'|| typeof r.title!=='string'|| !r.title.trim()||typeof r.artist!=='string'||
    !Number.isInteger(r.bars)||r.bars<1||r.bars>3||!Number.isInteger(r.tempo)||r.tempo<40||r.tempo>220||
    !Array.isArray(r.hits)||r.hits.length>24) throw Error();
  let prev;
  const bars=new Set();
  for(const p of r.hits){
    const t=p.tone;
    if(!Number.isInteger(p.tick)||p.tick<0||p.tick>=r.bars*8||p.tick<=(prev?.tick??-1)||
      !Number.isInteger(t.string)||t.string<0||t.string>5||!Number.isInteger(t.fret)||t.fret<0||t.fret>12||
      typeof p.slide!=='boolean'||t.tuning!=null||p.technique!=null||p.duration!=null||(p.subdivisions??2)!==2||
      (p.slide && (!prev||Math.floor(prev.tick/8)!==Math.floor(p.tick/8)||t.string!==prev.tone.string||
        t.fret===prev.tone.fret||!t.fret||!prev.tone.fret)))throw Error();
    prev=p;bars.add(Math.floor(p.tick/8));
  }
  if(bars.size!==r.bars)throw Error();
  return {title:r.title,artist:r.artist,part:'Personnel',bars:r.bars,bpm:Array(r.bars).fill(r.tempo),tuning:catalog.tuning,
    beat:2,sections:[],hits:r.hits.map((p,i)=>({tick:p.tick,slide:p.slide,tones:[p.tone],duration:(r.hits[i+1]?.tick??r.bars*8)-p.tick}))};
}
function songs(){
  screen('songs');
  const list=catalog.songs.concat(library.custom.map(personal));
  const song=list[songIndex], ticks=song.beat*4;
  const midi=t=>song.tuning[t.string]+t.fret;
  const line=song.hits.filter(e=>Math.floor(e.tick/ticks)===bar && (!piano()||e.tones.length&&!['brush','mute','rest','hold'].includes(e.technique)));
  const section=song.sections.find(s=>s.start<=bar && bar<s.end);
  const seconds=6000/song.bpm[bar]/speed/song.beat;
  const drawTick=(e,i)=>piano()?'<button class="tick pianoTick" data-tick="'+i+'">'+e.tones.map(t=>keyName(midi(t))).join('<br>')+'</button>':'<button data-tick="'+i+'" class="tick" aria-label="Temps '+(1+(e.tick%ticks)/song.beat)+'">'+Array.from({length:6},(_,s)=>{
    const tone=e.tones.find(t=>t.string===s);
    return '<i>'+(tone?(e.technique==='mute'?'×':(e.slide?'↝':'')+tone.fret):'')+'</i>';
  }).join('')+'</button>';
  view.innerHTML='<section class="scene box"><div class="songrow"><select id="song" aria-label="Morceau">'+list.map((s,i)=>'<option value="'+i+'" '+(i===songIndex?'selected':'')+'>'+h(s.title)+' · '+h(piano()?'Piano':s.part)+'</option>').join('')+'</select>'+
    '<select aria-label="Mesure" id="bar">'+song.bpm.map((_,i)=>'<option value="'+i+'" '+(bar===i?'selected':'')+'>Mesure '+(i+1)+'</option>').join('')+'</select>'+
    '<select id="speed" aria-label="Vitesse">'+[40,50,60,70,80,90,100].map(n=>'<option '+(n===speed?'selected':'')+' value="'+n+'">'+n+' %</option>').join('')+'</select>'+
    '<button id="create">Créer un riff</button><button id="import">Importer</button>'+
    (songIndex>=catalog.songs.length?'<button id="export">Exporter</button><button id="remove">Supprimer</button>':'')+
    '<input id="file" type="file" accept=".json,application/json" hidden></div><p role="alert" id="error"></p>'+
    '<h1>'+h(song.title)+'</h1><p>'+(song.artist?h(song.artist)+' · ':'')+h(section?.title??song.part)+' · '+Math.round(song.bpm[bar]*speed/100)+' BPM</p><div class="scroll"><div class="score">'+
    (piano()?'':'<div class="tick">'+song.tuning.map(m=>'<i>'+catalog.scale[m%12]+'</i>').join('')+'</div>')+line.map(drawTick).join('')+'</div></div>'+
    '<div class="row left" style="margin-top:20px"><button id="play" class="primary">Écouter la mesure</button><button id="loop">En boucle</button><button id="stop">Stop</button>'+
    '<button id="previous" '+(bar===0?'disabled':'')+'>←</button><button id="forward" '+(bar===song.bars-1?'disabled':'')+'>→</button><small>Mesure '+(bar+1)+' / '+song.bars+'</small></div></section>'+
    (piano()?'<section class="box" style="margin-top:16px"><h2>Clavier · pas à pas</h2><p id="guide"></p>'+board([],true,true)+'</section>':
    '<section class="box" style="margin-top:16px"><h2>Manche</h2><p>'+h(section?.tip||'Clique sur une colonne pour entendre les notes puis retrouve-les sur le manche.')+'</p>'+
    neck([],false,song.tuning)+'</section>');
  if(piano()){
    let cursor=0;
    const prompt=()=>{ $('guide').textContent=cursor===line.length?(line.length?'Bravo ! Rejoue la mesure ou passe à la suivante.':'Silence · avance à la mesure suivante.'):'Joue '+keyName(midi(line[cursor].tones[0]))+' pour avancer. Sur un accord, vise la première note.';
      show(line[cursor]?.tones.slice(0,1)||[],cursor);
    };
    prompt();
    enableBoard(n=>{
      sound(n,0,1.3,.52);
      if(!line.length)return;
      if(cursor===line.length)cursor=0;
      const expected=midi(line[cursor].tones[0]);
      if(n===expected){cursor++;prompt()}
      else $('guide').textContent='Tu as joué '+keyName(n)+' · cherche '+keyName(expected)+(n>expected?' plus bas.':' plus haut.');
    })
  }
  function show(tones,idx) {
    document.querySelectorAll('.playing,.neck .active,.ivory .active').forEach(el=>el.classList.remove('playing','active'));
    const cell=document.querySelector('[data-tick="'+idx+'"]');
    if(cell) cell.classList.add('playing');
    if(piano()){
      tones.forEach(t=>document.querySelector('[data-pitch="'+midi(t)+'"]')?.classList.add('active'));
      return;
    }
    for(const n of tones) document.querySelector('[data-pos="'+n.string+','+n.fret+'"]')?.classList.add('active');
  }
  function strike(e,i,t,alone) {
    const next=line[i+1];
    e.tones.forEach((tone,k)=>{
      const muted=e.technique==='mute'||e.technique==='brush';
      const glide=!piano()&&!alone&&next?.slide&&next.tones.length===1;
      sound(midi(tone),t+k*.009,muted?.065:alone?.77:Math.min(1.3,seconds*e.duration*.97),
        (muted?.21:.58)/Math.sqrt(e.tones.length),glide?midi(next.tones[0]):null);
    });
    timers.push(setTimeout(()=>show(e.tones,i),t*1000));
  }
  function play(loop){
    stop(false);
    line.forEach((e,i)=>strike(e,i,(e.tick%ticks)*seconds,false));
    if(loop)timers.push(setTimeout(()=>play(true),seconds*ticks*1000));
  }
  view.querySelectorAll('[data-tick]').forEach((b,i)=>b.onclick=()=>{stop(false);strike(line[i],i,0,true)});
  enableNeck(tone=>{show([tone],-1);sound(midi(tone))});
  $('play').onclick=()=>play(false);$('loop').onclick=()=>play(true);
  $('stop').onclick=()=>{stop(false);show([],-1)};
  $('song').onchange=e=>{songIndex=Number(e.target.value);bar=0;songs()};
  $('speed').onchange=e=>{speed=Number(e.target.value);songs()};
  $('bar').onchange=e=>{bar=Number(e.target.value);songs()};
  $('previous').onclick=()=>{bar--;songs()};
  $('forward').onclick=()=>{bar++;songs()};
  $('create').onclick=editRiff;
  if($('export'))$('export').onclick=()=>{
    const raw=library.custom[songIndex-catalog.songs.length];
    const a=document.createElement('a');
    a.href=URL.createObjectURL(new Blob([JSON.stringify(raw,null,2)],{type:'application/json'}));
    a.download='Mon-riff.json';a.click();setTimeout(()=>URL.revokeObjectURL(a.href),1000);
  };
  if($('remove'))$('remove').onclick=()=>{
    if(!confirm('Supprimer ce riff de cet appareil ?'))return;
    library.custom.splice(songIndex-catalog.songs.length,1);save();songIndex=0;bar=0;songs();
  };
  $('import').onclick=()=>$('file').click();
  $('file').onchange=async e=>{
    const f=e.target.files[0]; if(!f)return;
    try {
      if(f.size>512000)throw Error();
      const raw=JSON.parse(await f.text());personal(raw);library.custom.push(raw);save();
      songIndex=catalog.songs.length+library.custom.length-1;bar=0;songs();
    } catch { $('error').textContent='Choisis un export JSON de Riff de 1 à 3 mesures.'; }
  };
}
$('path').onclick=()=>{chapter=startChapter();home()};$('songs').onclick=songs;
$('instrument').value=library.selected;
$('instrument').onchange=e=>{
  stop();setInstrument(e.target.value);save();chapter=startChapter();
  if(scene==='songs') songs();else if(scene==='free') freePlay();else home();
};
