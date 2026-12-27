const keyName=m=>catalog.scale[m%12]+(Math.floor(m/12)-1);
const sharp=m=>[1,3,6,8,10].includes(m%12);
const keyCodes=['KeyZ','KeyS','KeyX','KeyD','KeyC','KeyV','KeyG','KeyB','KeyH','KeyN','KeyJ','KeyM',
                'KeyQ','Digit2','KeyW','Digit3','KeyE','KeyR','Digit5','KeyT','Digit6','KeyY','Digit7','KeyU','KeyI'];
function board(lit=[],names=true,wide=false){
  const first=wide?36:48, last=wide?84:72, count=wide?29:15;
  let white=0,out='<div class="scroll"><div class="ivory '+(wide?'wide':'')+'">';
  for(let n=first;n<=last;n++){
    const black=sharp(n);
    const left=(white-(black?.31:0))*100/count;
    const mark=names||n===60?keyName(n):'Touche '+(n-first+1);
    out+='<button aria-label="'+mark+'" data-pitch="'+n+'" style="left:'+left+'%;width:'+((black?.62:1)*100/count)+'%" class="'+(black?'sharp':'natural')+(lit.includes(n)?' active':'')+'"><small>'+h(catalog.shortcuts[n-48]||'')+'</small>'+(black?'':names||n===60?'<b>'+keyName(n)+'</b>':'')+'</button>';
    if(!black)white++;
  }
  return out+'</div></div>';
}
function enableBoard(fn) {
  boardEvent=n=>{
    const button=view.querySelector('[data-pitch="'+n+'"]');
    if(!button)return;
    fn(n);
    const flashed=view.querySelector('[data-pitch="'+n+'"]');
    if(flashed){flashed.classList.add('flash');timers.push(setTimeout(()=>flashed.classList.remove('flash'),160))}
  };
  view.querySelectorAll('[data-pitch]').forEach(button=>{
    button.onpointerdown=e=>{if(e.button===0)boardEvent?.(Number(button.dataset.pitch))};
    button.onclick=e=>{if(e.detail===0)boardEvent?.(Number(button.dataset.pitch))};
  });
}
document.addEventListener('keydown',e=>{
  if(e.metaKey||e.ctrlKey||e.altKey||e.target.matches('input,select,textarea'))return;
  if(e.code==='Space'&&beatEvent){e.preventDefault();if(!e.repeat)beatEvent();return}
  const i=keyCodes.indexOf(e.code);
  if(boardEvent&&i>=0){
    e.preventDefault();if(!e.repeat)boardEvent(i+48);
  }
});
function staff(keys,index){
  let out='<svg class="staff" role="img" aria-label="Hauteurs en clés de sol et de fa" viewBox="0 0 640 132">';
  for(let j=0;j<2;j++){
    const y=16+j*60;
    for(let i=0;i<5;i++)out+='<path stroke="#9797a2" d="M56 '+(y+i*10)+'h575"/>';
    out+='<text x="12" y="'+(y+24)+'" fill="white" font-size="13">'+(j?'Fa':'Sol')+'</text><text x="63" y="'+(y+32)+'" fill="white" font-size="40">'+(j?'𝄢':'𝄞')+'</text>';
  }
  keys.forEach((key,i)=>{
    const x=103+(i+.5)*518/keys.length;
    const y=66-((Math.floor(key/12)-5)*7+[0,0,1,1,2,3,3,4,4,5,5,6][key%12])*5;
    const tint=i<index?'#81dbb0':i===index?'#ff895a':'#fff';
    if(key===60)out+='<path stroke="white" d="M'+(x-12)+' 66h24"/>';
    out+='<ellipse cx="'+x+'" cy="'+y+'" rx="7" ry="5" fill="'+tint+'"/><path stroke="'+tint+'" stroke-width="2" d="M'+(x+6)+' '+y+'v-25"/>';
  });
  return out+'</svg>';
}
function pianoDrill(q,hidden,covered) {
  const keys=q.keys;
  let out='<div class="row left"><button class="primary" id="example">'+(heard?'Réécouter':'Écouter')+'</button>';
  if(q.answers.length)return out+'<p>Écoute avant de choisir.</p></div>';
  out+='<div class="steps">'+keys.map((n,i)=>{
    const done=q.together?played.includes(n):i<sub;
    return '<span class="'+(done?'pos':i===sub||q.together?'now':'')+'">'+(hidden&&!done?'?':keyName(n))+'</span>'
  }).join('')+'</div></div>';
  if(q.readStaff&&!covered)out+=staff(keys,sub);
  const target=q.together?keys:[keys[sub]];
  out+='<div class="row"><b>'+(covered?'Retrouve les touches du modèle':h(q.fingers||''))+'</b>'+
       (answer?'':'<button id="hint" class="flat">'+(hint?'Masquer l’aide':hidden?'Voir les notes':'Montrer la touche')+'</button>')+'</div>';
  out+=board(hint||answer&&!answer.correct?target:q.together?played:played.slice(-1),!hidden);
  return out+'<p>'+(hidden?'Retrouve les notes sans les étiquettes.':h(q.tip))+'</p><small>Sur AZERTY, A joue le do central. Le pouce vaut 1. '+(q.together?'Joue les touches ensemble ou une à une.':'')+'</small>';
}
// Scheduling and scoring share the Web Audio clock. The display is never used as a clock.
function pulseTrial(p,bpm){
  const beat=60/bpm, unit=beat/p.divisions, size=p.beats*p.divisions;
  const slots=[...p.slots,...p.slots.map(x=>x+size)], hits=new Map();
  const window=Math.min(p.required>=95 ? .050 : p.required===90 ? .085 : .145,unit*.46);
  let extra=0;
  function strike(t){
    if(t< -unit/2||t>=2*p.beats*beat)return;
    const slot=slots.reduce((a,b)=>Math.abs(a*unit-t)<=Math.abs(b*unit-t)?a:b);
    const delta=t-slot*unit;
    if(Math.abs(delta)>=unit/2||hits.has(slot)){extra++;return}
    hits.set(slot,delta);return slot;
  }
  const ok=slot=>Math.abs(hits.get(slot))<=window;
  function result(rec){
    const count=slots.filter(ok).length, percent=Math.floor(100*count/(slots.length+extra));
    const wins=(rec.next===bpm?rec.consecutive:0)+1;
    const up=percent>=p.required&&wins>=2;
    const timing={next:Math.max(40,Math.min(200,bpm+(up?5:percent<70?-5:0))),last:percent,
      best:up?Math.max(bpm,rec.best):rec.best,consecutive:up||percent<p.required?0:wins};
    const deltas=[...hits.values()];
    const average=deltas.length?Math.round(deltas.reduce((a,b)=>a+Math.abs(b),0)*1000/deltas.length):null;
    const bias=deltas.length?Math.round(deltas.reduce((a,b)=>a+b,0)*1000/deltas.length):null;
    return {count,percent,extra,average,bias,up,timing};
  }
  return {beat,unit,slots,size,ok,strike,result,window};
}
function rhythm(index,result='',tempo){
  screen('pulse');
  const p=catalog.patterns[index],rec=db.timing[index]||{next:60,best:0,consecutive:0};
  const {slots,size}=pulseTrial(p,rec.next);
  const target=catalog.tempoGoals[db.level].find(g=>g.index===index);
  const label=i=>i%p.divisions===0?Math.floor(i%size/p.divisions)+1:
    ({2:['','et'],3:['','tri','let'],4:['','e','et','a'],5:['','2','3','4','5']})[p.divisions][i%p.divisions];
  view.innerHTML='<div class="row headline"><button class="flat" id="exit">‹ Mon parcours</button><label>Défi rythme</label></div>'+
    '<section class="scene box"><div class="row"><h1>'+h(p.name)+'</h1><select id="pattern" aria-label="Figure">'+catalog.patterns.map((v,i)=>'<option value="'+i+'" '+(index===i?'selected':'')+'>'+h(v.name)+'</option>').join('')+'</select></div>'+
    '<div class="row"><p>'+h(p.cue)+'</p><select aria-label="Tempo" id="bpm">'+Array.from({length:33},(_,j)=>40+5*j).map(x=>'<option value="'+x+'" '+(x===(tempo??rec.next)?'selected':'')+'>'+x+' BPM</option>').join('')+'</select></div>'+
    '<div class="pulsegrid" style="--slots:'+size+'">'+Array.from({length:size*2},(_,i)=>'<div id="slot'+i+'">'+label(i)+'<br>'+(slots.includes(i)?'●':'–')+'</div>').join('')+'</div>'+
    '<h2 id="report" class="accent" aria-live="polite">'+(result||'Attends les 4 clics puis joue chaque point.')+'</h2><button id="tap" disabled>Tape ici ou appuie sur Espace</button>'+
    '<div class="row"><span class="dim">Record · '+(rec.best?rec.best+' BPM':'à établir')+'</span><div class="row"><button id="demo">Écouter le modèle</button><button class="primary" id="start">Commencer</button></div></div>'+
    '<small>'+(target?'Objectif du niveau · '+target.bpm+' BPM. ':'')+'Deux passages à '+p.required+' % ou plus au même tempo valident le record. Sous 70 %, le prochain essai ralentit.</small></section>';
  $('exit').onclick=home;
  $('pattern').onchange=e=>rhythm(Number(e.target.value));
  $('demo').onclick=()=>run(true);
  $('start').onclick=()=>run(false);
  function run(demo){
    stop();
    ctx??=new AudioContext();if(ctx.state!=='running')ctx.resume();
    const bpm=Number($('bpm').value), trial=pulseTrial(p,bpm), {beat,unit}=trial;
    const start=ctx.currentTime+.12+beat*4;
    $('pattern').disabled=$('bpm').disabled=$('demo').disabled=true;
    $('start').textContent='Arrêter';$('start').onclick=()=>rhythm(index,'',bpm);
    for(let i=-4;i<p.beats*(p.gap?1:2);i++){
      const osc=ctx.createOscillator(),gain=ctx.createGain(),t=start+i*beat;
      osc.frequency.value=(i===-4||i>=0&&i%p.beats===0)?1520:1040;
      gain.gain.setValueAtTime(.17,t);
      gain.gain.exponentialRampToValueAtTime(.0001,t+.055);
      osc.connect(gain).connect(ctx.destination);osc.start(t);osc.stop(t+.06);voices.push(osc);
      if(i<0)timers.push(setTimeout(()=>$('report').textContent='Décompte · '+(5+i),1000*(t-ctx.currentTime)));
    }
    for(let i=0;i<2*size;i++){
      const delay=start+unit*i-ctx.currentTime;
      const tile=$('slot'+i);
      tile.classList.remove('good','bad');
      if(demo&&slots.includes(i))sound(piano()?60:40,delay,unit*.8,.66);
      timers.push(setTimeout(()=>{
        $('slot'+(i-1))?.classList.remove('current');
        // In the gap bar both click and visual metronome disappear.
        if(!p.gap||i<size||demo)tile.classList.add('current');
        $('report').textContent=demo?'Écoute':p.gap&&i>=size?'Garde la pulsation':'À toi !';
      },1000*delay));
    }
    if(!demo){
      $('tap').disabled=false;
      beatEvent=()=>{
        const slot=trial.strike(ctx.currentTime-start);
        if(slot!=null&&(!p.gap||slot<size))$('slot'+slot).classList.add(trial.ok(slot)?'good':'bad');
      };
      $('tap').onpointerdown=beatEvent;
      $('tap').onclick=e=>{if(e.detail===0)beatEvent?.()};
    }
    timers.push(setTimeout(()=>{
      if(demo){rhythm(index,'',bpm);return}
      const {count,percent,extra,average,bias,up,timing}=trial.result(rec);
      db.timing[index]=timing;save();
      let summary=percent+' % · '+count+'/'+slots.length+' en place · '+extra+' en trop · '+bpm+' BPM';
      if(average!=null)summary+='<br>Écart moyen '+average+' ms'+(Math.abs(bias)>15?' · '+Math.abs(bias)+' ms '+(bias>0?'en retard':'en avance'):'');
      if(up)summary+='<br>Tempo validé !';
      else if(timing.consecutive)summary+='<br>Encore un passage au même tempo.';
      rhythm(index,summary);
      for(const slot of slots)$('slot'+slot).classList.add(trial.ok(slot)?'good':'bad');
    },1000*(start+beat*p.beats*2-ctx.currentTime)));
  }
}
