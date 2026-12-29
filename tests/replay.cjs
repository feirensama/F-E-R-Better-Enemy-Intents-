// Compare real pre-action records and a separate, time-stamped HP trace.
// Never evaluate input. Only complete, unshielded, nonlethal rounds qualify.
// Usage: node tests/replay.cjs <FER-Intent.log> <local vital trace>
const fs=require('node:fs');
const assert=require('node:assert/strict');
const {JSDOM}=require('jsdom');
const read=p=>fs.readFileSync(p,'utf8');
const latest=(s,k)=>{
  const at=s.lastIndexOf(k);
  assert.ok(at>=0,'session marker missing');
  return s.slice(at);
};
const log=latest(read(process.argv[2]),'[FER1] READY|');
const trace=latest(read(process.argv[3]),' session Lua ');
const dom=new JSDOM(read('FER-Intent.html'),{runScripts:'dangerously'});
try{
  const parse=dom.window.readLog;
  const session=parse(log);
  assert.equal(session.boot,'bound');
  assert.equal(session.build.app,'4379410');
  assert.equal(session.build.build,'26911277');
  console.log('Snapshots:',session.frames.map(f=>[f.id,f.count,f.errors,f.cut]),'Rejected:',session.rejected);
  assert.equal(session.rejected,0);
  for(const f of session.frames)assert.equal(f.errors,0);
  // OFF clears the reader, but must not discard already resolved rounds.
  // Parse each uninterrupted interval independently in chronological order.
  const all=[];
  for(const interval of log.split(/\[FER1\] (?:OFF|ERROR|UNBOUND)\b/)){
    let prev='';
    for(const line of interval.split(/\r?\n/)){
      const m=line.match(/\[FER1\] L\|(\d+)\|(\d+)\|/);
      if(m)all.push({seq:Number(m[1]),stamp:Number(m[2]),data:parse(prev+'\n'+line).live?.data});
      if(line.includes('[FER1] '))prev=line;
    }
  }
  const states=[...trace.matchAll(/^(\d+) vital \d+ round=(\d+) stage=(\d+) control=(\d+) player=(true|false) HP=(\d+) Block=(\d+) Barrier=(\d+)\s*$/gm)]
    .map(m=>({stamp:+m[1],turn:+m[2],stage:+m[3],hp:+m[6],block:+m[7],barrier:+m[8]}));
  let checked=0;
  for(let i=1;i<states.length;i++){
    const start=states[i];
    if(start.stage!==7||states[i-1].stage!==6||states[i-1].turn!==start.turn)continue;
    const stop=states.findIndex((s,j)=>j>i&&(s.turn!==start.turn||s.stage===0));
    if(stop<0)continue;
    const changes=states.slice(i,stop+1);
    const after=changes.at(-1);
    const before=all.findLast(f=>f.stamp<=start.stamp&&f.stamp>=start.stamp-3&&f.data?.round===start.turn);
    if(!before||before.data.hp!==start.hp||!changes.some(s=>s.stage===9))continue;
    const d=before.data;
    const loss=changes.slice(1).map((s,j)=>changes[j].hp-s.hp).filter(Boolean);
    console.log('Round',start.turn,'frame',before.seq,'incoming',d.total,'HP',start.hp,'->',after.hp,'losses',loss.join('+'));
    if(d.net==null||!after.hp||d.shield!==0||changes.some(s=>s.block||s.barrier)||loss.some(x=>x<0))continue;
    assert.equal(start.hp-after.hp,d.net);
    const hits=Array.from(d.rows).flatMap(r=>Array.from(r.parts));
    const sorted=a=>a.toSorted((x,y)=>x-y).join(',');
    if(loss.length===hits.length)assert.equal(sorted(loss),sorted(hits));
    const enemyPhase=all.filter(f=>f.stamp>start.stamp&&f.stamp<after.stamp);
    assert.ok(enemyPhase.length>0&&enemyPhase.every(f=>!f.data),'stale forecast during action');
    checked++;
  }
  assert.ok(checked>0,'No eligible complete ordinary attacks');
  console.log('Complete unshielded rounds verified:',checked);
}finally{dom.window.close()}
