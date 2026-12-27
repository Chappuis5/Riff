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
function rhythm(index,result=''){
  screen('pulse');
  const p=catalog.patterns[index],rec=db.timing[index]||{next:60,best:0,consecutive:0};
  const slots=[...p.slots,...p.slots.map(x=>x+8)];
  view.innerHTML='<div class="row headline"><button class="flat" id="exit">‹ Mon parcours</button><label>Défi rythme</label></div>'+
    '<section class="scene box"><div class="row"><h1>'+p.name+'</h1><select id="pattern" aria-label="Figure">'+catalog.patterns.map((v,i)=>'<option value="'+i+'" '+(index===i?'selected':'')+'>'+v.name+'</option>').join('')+'</select></div>'+
    '<div class="row"><p>'+p.cue+'</p><select aria-label="Tempo" id="bpm">'+Array.from({length:17},(_,j)=>40+5*j).map(x=>'<option value="'+x+'" '+(x===rec.next?'selected':'')+'>'+x+' BPM</option>').join('')+'</select></div>'+
    '<div class="pulsegrid">'+Array.from({length:16},(_,i)=>'<div id="slot'+i+'">'+(i%2?'et':(i%8)/2+1)+'<br>'+(slots.includes(i)?'●':'–')+'</div>').join('')+'</div>'+
    '<h2 id="report" class="accent" aria-live="polite">'+(result||'Attends les 4 clics puis joue chaque point.')+'</h2><button id="tap" disabled>Tape ici ou appuie sur Espace</button>'+
    '<div class="row"><span class="dim">Record · '+(rec.best?rec.best+' BPM':'à établir')+'</span><div class="row"><button id="demo">Écouter le modèle</button><button class="primary" id="start">Commencer</button></div></div>'+
    '<small>Deux passages à 85 % ou plus au même tempo valident le record. Sous 70 %, le prochain essai ralentit.</small></section>';
  $('exit').onclick=home;
  $('pattern').onchange=e=>rhythm(Number(e.target.value));
  $('demo').onclick=()=>run(true);
  $('start').onclick=()=>run(false);
  function run(demo){
    stop();
    ctx??=new AudioContext();if(ctx.state!=='running')ctx.resume();
    const bpm=Number($('bpm').value),beat=60/bpm;
    const start=ctx.currentTime+.12+beat*4;
    const hits=new Map();
    let extra=0;
    $('pattern').disabled=$('bpm').disabled=$('demo').disabled=true;
    $('start').textContent='Arrêter';$('start').onclick=()=>rhythm(index);
    for(let i=-4;i<8;i++){
      const osc=ctx.createOscillator(),gain=ctx.createGain(),t=start+i*beat;
      osc.frequency.value=i%4?1040:1520;
      gain.gain.setValueAtTime(.17,t);
      gain.gain.exponentialRampToValueAtTime(.0001,t+.055);
      osc.connect(gain).connect(ctx.destination);osc.start(t);osc.stop(t+.06);voices.push(osc);
      if(i<0)timers.push(setTimeout(()=>$('report').textContent='Décompte · '+(5+i),1000*(t-ctx.currentTime)));
    }
    for(let i=0;i<16;i++){
      const delay=start+beat*i/2-ctx.currentTime;
      if(demo&&slots.includes(i))sound(piano()?60:40,delay,beat*.4,.66);
      timers.push(setTimeout(()=>{
        $('slot'+(i-1))?.classList.remove('current');
        $('slot'+i).classList.add('current');
        $('report').textContent=demo?'Écoute':'À toi !';
      },1000*delay));
    }
    if(!demo){
      $('tap').disabled=false;
      beatEvent=()=>{
        const t=ctx.currentTime-start;
        if(t < -beat/4 || t>=8*beat)return;
        const slot=slots.reduce((a,b)=>Math.abs(a*beat/2-t)<=Math.abs(b*beat/2-t)?a:b);
        const delta=t-slot*beat/2;
        if(Math.abs(delta)>=beat/4||hits.has(slot)){extra++;return}
        hits.set(slot,delta);
        $('slot'+slot).classList.add(Math.abs(delta)<=Math.min(.145,beat*.23)?'good':'bad');
      };
      $('tap').onpointerdown=beatEvent;
      $('tap').onclick=e=>{if(e.detail===0)beatEvent?.()};
    }
    timers.push(setTimeout(()=>{
      if(demo){rhythm(index);return}
      const count=[...hits.values()].filter(x=>Math.abs(x)<=Math.min(.145,beat*.23)).length;
      const percent=Math.floor(100*count/(slots.length+extra));
      const wins=(rec.next===bpm?rec.consecutive:0)+1;
      const up=percent>=85&&wins>=2;
      db.timing[index]={next:Math.max(40,Math.min(120,bpm+(up?5:percent<70?-5:0))),last:percent,
        best:up?Math.max(bpm,rec.best):rec.best,consecutive:up||percent<85?0:wins};
      save();
      rhythm(index,percent+' % · '+count+'/'+slots.length+' en place · '+extra+' en trop · '+bpm+' BPM');
      for(const slot of slots)$('slot'+slot).classList.add(Math.abs(hits.get(slot))<=Math.min(.145,beat*.23)?'good':'bad');
    },1000*(start+beat*8-ctx.currentTime)));
  }
}
