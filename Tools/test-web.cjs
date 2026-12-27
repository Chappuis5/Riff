// Run the course logic without a browser. The desktop smoke test exercises the real DOM.
const { readFileSync }=require('node:fs');
const { runInNewContext }=require('node:vm');
const assert=require('node:assert/strict');
const read=f=>readFileSync(__dirname+'/../Web/'+f,'utf8');
const values=new Map();
const elements=new Map();
const document={
  addEventListener(){},querySelectorAll(){return []},
  getElementById(id){
    if(!elements.has(id))elements.set(id,{querySelectorAll(){return []},setAttribute(){}});
    return elements.get(id);
  }
};
const context={
  assert,document,catalog:JSON.parse(read('catalog.json')),example:JSON.parse(read('Exemple.json')),
  navigator:{},window:{addEventListener(){}},cancelAnimationFrame(){},clearTimeout,
  localStorage:{getItem:k=>values.get(k),setItem:(k,v)=>values.set(k,v)}
};
runInNewContext(['app.js','studio.js','instruments.js'].map(read).join('\n'),context);
runInNewContext('('+check.toString()+')()',context);
function check(){
  assert.equal(personal(example).bars,1);
  assert.throws(()=>personal({...example,bars:4}));
  assert.throws(()=>personal({...example,hits:[...example.hits].reverse()}));
  assert.equal(estimatePitch(new Float32Array(4096),48000),null);
  for(const rate of [44100,48000,96000]){
    for(const midi of [40,45,50,55,59,64,69,72,76]){
      const f=440*2**((midi-69)/12);
      const data=Float32Array.from({length:rate>60000?8192:4096},(_,i)=>
        .15*Math.sin(2*Math.PI*f*i/rate)+.05*Math.sin(4*Math.PI*f*i/rate));
      const detected=estimatePitch(data,rate);
      assert(Math.abs(detected-midi)<.15,'Pitch '+midi+' at '+rate+' = '+detected);
    }
  }
  for(const name of ['electric','acoustic','piano']){
    setInstrument(name);home();
    assert.equal(next().id,0);
    for(const id of [...plan.path,plan.workshop]){
      begin(id);
      assert.equal(scene,'lesson');
      for(let n=0;n<4;n++){
        const d=D.get(round.ids[0]);
        if(!d.answers.length&&!d.together){
          for(const pitch of (d.keys??d.notes.map(at)))hearNote(pitch);
          assert.equal(answer.correct,true);
        }else mark(true);
        advance();
      }
      assert.equal(scene,'finish');
      assert(db.done.includes(id));
      assert.equal(typeof $('exit').onclick,'function');
      $('exit').onclick();
    }
    assert.equal(next(),undefined);
    assert.equal(db.daily[day()],17*catalog.newXP);
  }
  assert.equal(Object.keys(JSON.parse(localStorage.getItem(storageKey)).profiles).length,3);
}
console.log('OK: 3 tracks, 204 drills, persistence, import, tuning and pitch recognition.');
