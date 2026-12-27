// Input stays on the device. Stop the hardware when leaving its exercise.
let micStream, micFrame, generation=0, hearNote=null, lastPitch=null;
function endMic(){
  ++generation;
  cancelAnimationFrame(micFrame);
  micStream?.getTracks().forEach(t=>t.stop());
  micStream=null; lastPitch=null;
}
function estimatePitch(data,rate){
  // YIN cumulative mean normalized difference. Compare equal-length windows.
  const stride=Math.max(1,Math.floor(rate/12000)), sr=rate/stride;
  const n=Math.floor(data.length/stride), max=Math.min(n>>1,Math.ceil(sr/70));
  let energy=0;
  for(let i=0;i<n;i++)energy+=data[i*stride]**2;
  if(energy/n<0.00006)return null;
  let sum=0;
  const scores=new Float32Array(max+1);
  scores[0]=1;
  for(let lag=1;lag<=max;lag++){
    let diff=0;
    for(let i=0;i<n-max;i++){
      const d=data[i*stride]-data[(i+lag)*stride];
      diff+=d*d;
    }
    sum+=diff;
    scores[lag]=sum ? diff*lag/sum : 1;
    const k=lag-1;
    if(k<sr/1150||scores[k]>.16||scores[k]>scores[lag]||scores[k]>scores[k-1])continue;
    const a=scores[k-1],b=scores[k],c=scores[lag];
    const refined=k+.5*(a-c)/(a-2*b+c||1);
    const note=69+12*Math.log2(sr/refined/440);
    return Number.isFinite(note) ? note : null;
  }
  return null;
}
function showInput(onNote) {
  hearNote=onNote;
  const btn=$('listen');
  if(!btn)return;
  btn.setAttribute('aria-pressed',String(!!micStream));
  btn.textContent=micStream?'Couper le micro':'Jouer au micro';
  btn.onclick=async ()=>{
    if(micStream){endMic();$('heard').textContent='Micro coupé.';showInput(onNote);return}
    const request=++generation;
    btn.disabled=true;
    try{
      ctx??=new AudioContext();
      await ctx.resume();
      const stream=await navigator.mediaDevices.getUserMedia({audio:{autoGainControl:false,noiseSuppression:false,echoCancellation:false}});
      if(request!==generation||!btn.isConnected){stream.getTracks().forEach(t=>t.stop());return}
      micStream=stream;
      const source=ctx.createMediaStreamSource(stream), analyser=ctx.createAnalyser();
      analyser.fftSize=ctx.sampleRate>60000?8192:4096;
      source.connect(analyser);
      const data=new Float32Array(analyser.fftSize);
      let before=0, previous=null,stable=0;
      function listen(now){
        if(!micStream||request!==generation)return;
        micFrame=requestAnimationFrame(listen);
        if(now-before<45||voices.length)return;
        before=now;
        analyser.getFloatTimeDomainData(data);
        const pitch=estimatePitch(data,ctx.sampleRate);
        if(pitch===null){stable=0;lastPitch=null;return}
        const key=Math.round(pitch);
        stable=key===previous?stable+1:1;
        previous=key;
        if(stable<3||!$('heard'))return;
        const cents=Math.round((pitch-key)*100);
        $('heard').textContent=keyName(key)+' · '+(cents>0?'+':'')+cents+' cents';
        if(key!==lastPitch&&Math.abs(cents)<40){lastPitch=key;hearNote?.(key)}
      }
      showInput(onNote);
      $('heard').textContent='Joue une note à la fois. Marque une pause entre deux notes identiques.';
      micFrame=requestAnimationFrame(listen);
    }catch{
      if(request!==generation)return;
      endMic();
      if(btn.isConnected)$('heard').textContent='Micro indisponible. Vérifie les autorisations ou joue à l’écran.';
    }finally{btn.disabled=false}
  };
}
const micControls=()=>navigator.mediaDevices?.getUserMedia
  ? '<div class="row left inputRow"><button id="listen"></button><small id="heard">Une note à la fois · écoute locale</small></div>':'';
const chords=[
  ['Em',[0,2,2,0,0,0]],['Am',[-1,0,2,2,1,0]],['C',[-1,3,2,0,1,0]],['G',[3,2,0,0,0,3]],
  ['D',[-1,-1,0,2,3,2]],['E',[0,2,2,1,0,0]],['A',[-1,0,2,2,2,0]],['Dm',[-1,-1,0,2,3,1]]
];
const stringVoices=new Map();
let activeChord=-1;
function endFree(){
  endMic(); hearNote=null; activeChord=-1; stringVoices.clear();
}
function strikeString(string,fret,delay=0,slide=false,volume=.58){
  const pitch=catalog.tuning[string]+fret, old=stringVoices.get(string);
  if(slide&&old&&voices.includes(old.src)){
    const r=old.src.playbackRate;
    r.cancelScheduledValues(ctx.currentTime);
    r.setValueAtTime(r.value,ctx.currentTime);
    r.exponentialRampToValueAtTime(2**((pitch-old.base)/12),ctx.currentTime+.073);
  }else{
    if(old&&voices.includes(old.src)){
      const now=ctx.currentTime+delay;
      old.gain.gain.cancelScheduledValues(now);
      old.gain.gain.setTargetAtTime(0,now,.009);
      old.src.stop(now+.05);
    }
    stringVoices.set(string,sound(pitch,delay,1.35,volume));
  }
  const b=view.querySelector('[data-pos="'+string+','+fret+'"]');
  b?.animate([{background:'#ff895a'},{background:'#ff895a00'}],{duration:380,delay:delay*1000});
  $('noteName').textContent=keyName(pitch);
}
function strum(up=false){
  if(activeChord<0) return;
  const [name,shape]=chords[activeChord];
  const order=[0,1,2,3,4,5];
  if(up)order.reverse();
  let time=0;
  for(const s of order)if(shape[s]>=0){strikeString(5-s,shape[s],time,false,.32);time+=.022}
  $('noteName').textContent=name;
}
function selectChord(i){
  activeChord=i;
  view.querySelectorAll('[data-chord]').forEach(b=>b.setAttribute('aria-pressed',String(Number(b.dataset.chord)===i)));
  view.querySelectorAll('[data-pos]').forEach(b=>{
    const [s,f]=b.dataset.pos.split(',').map(Number);
    const on=chords[i]?.[1][5-s]===f;
    b.classList.toggle('active',on);
    b.firstElementChild.textContent=on?f:f===0?catalog.labels[s]:'';
  });
  $('down').disabled=$('up').disabled=i<0;
  if(i>=0)strum();
}
function setupStrings(){
  const area=view.querySelector('.neck'), pointers=new Map();
  function move(e){
    if(!pointers.has(e.pointerId))return;
    const cell=document.elementFromPoint(e.clientX,e.clientY)?.closest('[data-pos]');
    if(!cell)return;
    const [s,f]=cell.dataset.pos.split(',').map(Number), prev=pointers.get(e.pointerId);
    if(prev?.s===s&&(prev.f===f||activeChord>=0))return;
    const step=prev&&s!==prev.s?Math.sign(s-prev.s):1;
    let delay=0;
    for(let i=prev&&s!==prev.s?prev.s+step:s; ;i+=step){
      const fret=activeChord<0?f:chords[activeChord][1][5-i];
      if(fret>=0)strikeString(i,fret,delay,prev?.s===s,(prev?.s!==s ? .38 : .58));
      if(i===s)break;
      delay+=.009;
    }
    pointers.set(e.pointerId,{s,f});
  }
  area.onpointerdown=e=>{
    if(e.button||!e.target.closest('[data-pos]'))return;
    area.setPointerCapture(e.pointerId);pointers.set(e.pointerId,null);move(e);
  };
  area.onpointermove=move;
  area.onlostpointercapture=e=>pointers.delete(e.pointerId);
  area.onclick=e=>{
    const b=e.target.closest('[data-pos]');
    if(b&&e.detail===0){
      const [s,f]=b.dataset.pos.split(',').map(Number);
      strikeString(s,f);
    }
  };
  view.querySelectorAll('[data-chord]').forEach(b=>b.onclick=()=>selectChord(+b.dataset.chord));
  $('down').onclick=()=>strum();$('up').onclick=()=>strum(true);
}
function freePlay(){
  screen('free');
  const controls='<div class="row left chordRow"><button data-chord="-1" aria-pressed="true">Notes libres</button>'+
    chords.map(([name],i)=>'<button data-chord="'+i+'"><kbd>'+(i+1)+'</kbd> '+name+'</button>').join('')+'</div>';
  view.innerHTML='<section class="scene box jam"><div class="row"><label>Jeu libre</label><strong class="accent" id="noteName">—</strong></div>'+
    '<h1>'+({piano:'Piano droit',acoustic:'Guitare acoustique',electric:'Guitare électrique'})[library.selected]+'</h1>'+
    (piano()?'<p>Joue sur les touches du clavier ou clique sur le piano. Tu peux plaquer plusieurs notes ensemble.</p>'+board([],true,true):
      '<p>Glisse le long d’une corde ou traverse plusieurs cordes. Les touches 1 à 8 sélectionnent et jouent un accord.</p>'+
      controls+neck([])+'<div class="row left"><button id="down" disabled>↓ Gratter</button><button id="up" disabled>↑ Remonter</button><small>Flèches ↓ ↑ pour gratter · Échap pour les notes libres</small></div>')+
    micControls()+'</section>';
  if(piano())enableBoard(n=>{sound(n,0,1.4,.48);$('noteName').textContent=keyName(n)});
  else setupStrings();
  showInput(n=>{$('noteName').textContent=keyName(n)});
}
document.addEventListener('keydown',e=>{
  if(scene!=='free'||piano()||e.metaKey||e.ctrlKey||e.altKey||e.target.matches('input,select,textarea'))return;
  if(/^Digit[1-8]$/.test(e.code)){e.preventDefault();if(!e.repeat)selectChord(+e.code.slice(-1)-1)}
  if(e.code==='Escape')selectChord(-1);
  if(['ArrowDown','ArrowUp'].includes(e.code)){e.preventDefault();if(!e.repeat)strum(e.code==='ArrowUp')}
});
// Same riff.v1 format as the macOS editor. The three instruments share one library.
function editRiff(){
  screen('editor');
  const hits=new Map();
  let selected=0;
  view.innerHTML='<section class="scene box editor"><div class="row"><h1>Créer un riff</h1><button id="cancel">Annuler</button></div>'+
    '<div class="row left"><input id="title" aria-label="Titre" maxlength="90" value="Mon riff">'+
    '<label>Tempo <input id="tempo" type="number" min="40" max="220" value="80"> BPM</label>'+
    '<select aria-label="Durée" id="bars"><option value="1">1 mesure</option><option value="2">2 mesures</option><option value="3">3 mesures</option></select></div>'+
    '<p>Sélectionne une croche, puis saisis la note sur le manche. Laisse la case vide pour prolonger la note précédente.</p>'+
    '<div id="grid"></div><div class="row left"><button id="erase">Effacer la note</button><button id="glide">Glissé</button></div><div id="editorBoard"></div>'+
    '<div class="row"><p role="alert" id="problem"></p><button class="primary" id="save">Enregistrer</button></div></section>';
  const total=()=>Number($('bars').value)*8;
  function canSlide(i){
    const t=hits.get(i)?.tone;
    if(!t?.fret)return false;
    for(let n=i-1;n>=Math.floor(i/8)*8;n--){
      const prev=hits.get(n)?.tone;
      if(prev)return prev.string===t.string&&prev.fret>0&&prev.fret!==t.fret;
    }
    return false;
  }
  function draw(){
    selected=Math.min(total()-1,selected);
    for(const [i,p] of hits)if(!canSlide(i))p.slide=false;
    const here=hits.get(selected);
    $('erase').disabled=!here;
    $('glide').disabled=!canSlide(selected);
    $('glide').setAttribute('aria-pressed',String(!!here?.slide));
    $('grid').innerHTML=Array.from({length:total()},(_,i)=>{
      const p=hits.get(i);
      return '<button aria-pressed="'+(selected===i)+'" data-slot="'+i+'"><small>'+(i%2?'et':(i%8)/2+1)+'</small>'+
        (p?(p.slide?'↝':'')+(piano()?keyName(at(p.tone)):catalog.labels[p.tone.string]+p.tone.fret):'·')+'</button>';
    }).join('');
    view.querySelectorAll('[data-slot]').forEach(b=>b.onclick=()=>{
      selected=+b.dataset.slot;
      if(hits.has(selected))sound(at(hits.get(selected).tone));
      draw();
    });
    $('editorBoard').innerHTML=neck(here?[here.tone]:[]);
    enableNeck(tone=>{
      hits.set(selected,{tick:selected,tone,slide:false}); sound(at(tone));
      selected=Math.min(selected+1,total()-1);draw();
    });
  }
  $('bars').onchange=draw;
  $('cancel').onclick=songs;
  $('erase').onclick=()=>{hits.delete(selected);draw()};
  $('glide').onclick=()=>{const p=hits.get(selected);if(p&&canSlide(selected))p.slide=!p.slide;draw()};
  $('save').onclick=()=>{
    const raw={format:'riff.v1',title:$('title').value.trim(),artist:'',tempo:+$('tempo').value,bars:total()/8,
               hits:[...hits.values()].filter(p=>p.tick<total()).sort((a,b)=>a.tick-b.tick)};
    try {personal(raw)} catch {
      $('problem').textContent='Ajoute un titre et au moins une note par mesure. Le tempo est compris entre 40 et 220 BPM.';return;
    }
    library.custom.push(raw); save();
    songIndex=catalog.songs.length+library.custom.length-1;bar=0;songs();
  };
  draw();
}
window.addEventListener('pagehide',endMic);
$('free').onclick=freePlay;
home();
