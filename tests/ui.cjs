// Run from FER-Intent with Node and jsdom 26. No internet access in the page.
const fs=require('node:fs'), assert=require('node:assert/strict');
const {JSDOM,VirtualConsole}=require('jsdom');
const errors=[],vc=new VirtualConsole();vc.on('jsdomError',e=>errors.push(e.message));
const dom=new JSDOM(fs.readFileSync('FER-Intent.html','utf8'),{runScripts:'dangerously',virtualConsole:vc,url:'file:///FER-Intent.html'});
const w=dom.window,$=id=>w.document.getElementById(id);
w.TextDecoder=TextDecoder;
const stats=()=>Array.from($('hud').querySelectorAll('b'),el=>el.textContent).join('/');
async function test(){
  assert.deepEqual(errors,[]);assert.equal(stats(),'?/?/?/?');
  // Independent, per-hit barrier consumption for ordinary additive attacks.
  for(let a=0;a<=12;a++)for(let hits=1;hits<=5;hits++)for(let b=0;b<=7;b++)for(let barrier=0;barrier<=40;barrier++){
    let guard=barrier,loss=0;
    for(const damage of [...Array(hits).fill(a),b]){
      const absorb=Math.min(guard,damage);guard-=absorb;loss+=damage-absorb;
    }
    const estimate=w.compute([{id:1,d:a,n:hits},{id:2,d:b,n:1}],barrier);
    assert.equal(estimate.net,loss);assert.equal(estimate.blocked,barrier-guard);
  }
  assert.equal(w.compute([],0).total,null);
  assert.equal(w.compute([{id:1,d:10,n:2}],null).net,null);
  assert.equal(w.compute([{id:1,d:-1,n:2}],0).net,null);
  $('demo').click(); assert.equal(stats(),'26/10/10/16');
  $('guard').click(); assert.equal(stats(),'26/16/16/10');
  $('unknown').click();assert.equal(stats(),'?/16/?/?');
  $('reset').click();$('bar').value='100';$('bar').oninput();assert.equal(stats(),'26/100/26/0');
  $('demo').click();assert.equal(stats(),'?/?/?/?');
  const log=fs.readFileSync(process.argv[2]||'tests/mock.log','utf8').replaceAll('[FER1]',"[17:00] [Lua] [FER1]");
  const text='D:\\Users\\DO_NOT_EXPORT\\Files\n'+log+'[FER1] S|4\n[FER1] V|MockEnemy|1|IncomingDamage=999\n';
  const l=w.readLog(text);
  assert.equal(l.frames.length,3);
  assert.equal(l.rejected,1);assert.equal(l.build.app,'42');assert.equal(l.build.build,'100');
  assert.equal(w.readLog(log+'[FER1] READY|discovery\n').frames.length,0);
  for(const end of ['E|6|0|0|0','E|5|2|0|0','E|5|1|0','E|5|1|0|bad','E|5|1|0|0|more']){
    const malformed=w.readLog(log+'[FER1] S|5\n[FER1] V|MockEnemy|22|HitCount=1\n[FER1] '+end+'\n');
    assert.equal(malformed.frames.length,3);assert.equal(malformed.rejected,1);
  }
  assert.equal(w.readLog(log.repeat(6)).frames.length,3);
  assert.equal(w.readLog(log+Array.from({length:20},(_,i)=>'[FER1] S|'+(i+4)+'\n[FER1] E|'+(i+4)+'|0|0|0\n').join('')).frames.length,16);
  const buf=Buffer.from('\ufeff'+text,'utf16le');
  await w.load({name:'UE4SS.log',size:buf.length,arrayBuffer:async()=>buf});
  assert.equal($('before').options.length,3);
  $('before').selectedIndex=0;$('after').selectedIndex=1;w.recompare();
  $('diff').click();assert.equal($('rows').children.length,1);assert.ok($('rows').textContent.includes('Barrier'));
  assert.ok(w.report().includes('10 | 16 | 0'));assert.ok(!w.report().includes('DO_NOT_EXPORT'));
  assert.ok(!w.report().includes('999'));assert.ok(w.report().includes('MockPreviewDamage'));
  $('lost').value='8';$('spent').value='10';$('segments').value='3';$('match').click();
  assert.equal($('rows').children.length,1);assert.ok($('rows').textContent.includes('IncomingDamage'));
  assert.ok(w.report().includes('来袭 18'));
  $('segments').value='4';$('match').click();assert.ok($('matchNote').textContent.includes('整除'));
  $('clearMatch').click();assert.equal($('lost').value,'');
  function pick(k,v){$(k).value=v;$(k).onchange();assert.equal($(k).value,v)}
  pick('enemy','MockEnemy');pick('damage','IncomingDamage');pick('hits','HitCount');pick('active','bActive');
  pick('player','MockPlayerStatus');pick('shield','Barrier');$('checked').click();assert.ok(!$('save').disabled);
  const profile=w.makeProfile();assert.ok(profile.includes('confirmed = true'));
  assert.match(profile,/build = "100"/);assert.match(profile,/app = "42"/);
  if(process.argv[3])fs.writeFileSync(process.argv[3],profile);
  pick('hits','IncomingDamage');assert.ok($('save').disabled);assert.throws(()=>w.makeProfile());
  const hist='[FER1] L|1|'+Math.floor(Date.now()/1000)+'|16|1:6:3,2:8:1|END\n';
  assert.equal(w.readLog(hist).live.data.net,10);
  assert.equal(w.readLog(hist.split('|END')[0]).live,null);
  assert.equal(w.readLog(hist+'[FER1] OFF').live,null);
  for(const mode of ['auto','manual']){
    const on='[FER1] ON|'+mode+'\n';
    assert.equal(w.readLog(hist+on).live,null);
    assert.match(w.logMessage(w.readLog(on)),/已开启/);
    assert.equal(w.readLog(on+hist).live.data.net,10);
    assert.equal(w.readLog(on+hist+'[FER1] OFF\n').live,null);
  }
  assert.equal(w.readLog(hist+'[FER1] READY|bound').live,null);
  assert.equal(w.readLog(hist.replace('2:8:1','2:?:?')).live.data.net,null);
  assert.equal(w.readLog(hist.replace('2:8:1','1:8:1')).live.data.net,null);
  assert.equal(w.readLog(hist.replace('16|','?|')).live.data.net,null);
  assert.equal(w.readLog(hist.replace('2:8:1','2:8:0')).live.data.total,null);
  assert.equal(w.readLog(hist.replace('2:8:1','2:8:100')).live.data.total,null);
  const detail='[FER1] D|5|3|32|3:28:2+1+3,5:94:12|END\n';
  const tick='[FER1] L|5|'+Math.floor(Date.now()/1000)+'|0|3:6:1,5:12:1|END\n';
  const observed=w.readLog(detail+tick).live.data;
  assert.equal(observed.round,3);assert.equal(observed.hp,32);assert.equal(observed.net,18);
  assert.equal(observed.rows[0].hp,28);assert.equal(observed.rows[0].parts.join('+'),'2+1+3');
  for(const [shield,absorbed,net] of [[5,5,13],[18,18,0],[21,18,0]]){
    const frame=w.readLog(detail+tick.replace('|0|3:', '|'+shield+'|3:')).live.data;
    assert.deepEqual([frame.shield,frame.blocked,frame.net],[shield,absorbed,net]);
  }
  const partial=w.readLog(detail.replace('5:94:12','5:94:?')+
    tick.replace('|0|3:', '|5|3:').replace('5:12:1','5:?:?')).live.data;
  assert.deepEqual([partial.shield,partial.total,partial.blocked,partial.net],[5,null,null,null]);
  for(const bad of [detail.replace('D|5','D|6'),detail.replace('1+3','1+7'),detail.replace('5:94','4:94'),
    detail.replace('3:28','3:bad'),detail.replace('2+1','2+x'),detail+'[FER1] OFF\n']){
    assert.equal(w.readLog(bad+tick).live.data.rows[0].parts,undefined)
  }
  assert.equal(w.readLog(detail+tick+detail).live,null);
  assert.equal(w.readLog(detail+tick+'[FER1] L|6|1|?|-|END\n').live,null);
  w.eval("mode='live';live=readLog("+JSON.stringify(detail+tick)+").live;renderLive()");
  assert.ok($('hud').textContent.includes('2+1+3 = 6'));assert.ok($('hud').textContent.includes('28 HP'));
  assert.equal(stats(),'18/0/0/18');
  w.eval("mode='live';live=readLog("+JSON.stringify(hist)+").live;renderLive()");
  assert.equal(stats(),'26/16/16/10');w.eval('live.time-=10;renderLive()');assert.equal(stats(),'?/?/?/?');
  const map={objects:{
    '/Script/Test.MockEnemy':{type:'Class',properties:[{name:'PlannedDamage',type:'IntProperty'},{name:'NextAction',type:'StructProperty',struct:'/Script/Test.Next'}],address:'secret',script:'secret'},
    '/Script/Test.Next':{type:'ScriptStruct',properties:[{name:'Hits',type:'IntProperty'},{name:'HitText',type:'StrProperty'}]},
    '/Script/Test.MockEnemy:PreviewDamage':{type:'Function',outer:'/Script/Test.MockEnemy'},
    '/Script/Test.MockEnemy:XXX':{type:'Function',outer:'/Script/Test.MockEnemy'},
    '/Script/Test.BadEnemy':{type:'Class',properties:[{name:'Attack<script>',type:'IntProperty'}]},
  }};
  const candidates=w.inspectMap(map);assert.equal(candidates.length,3);
  w.setInput({frames:[]},candidates);assert.ok(!w.report().includes('secret'));assert.ok(w.report().includes('StructProperty<Next>'));
  assert.ok(!w.report().includes('<script>'));
  pick('probe','MockEnemy');
  const newProbe=w.probeProfile('MockEnemy');assert.match(newProbe,/NextAction.Hits/);assert.doesNotMatch(newProbe,/HitText/);
  assert.match(newProbe,/confirmed = false/);assert.throws(()=>w.probeProfile('MockEnemy;unknown'));
  assert.deepEqual(errors,[]);console.log("HTML log, HUD, comparison, privacy, config export, JMAP, stale-state tests passed.");
}
test().catch(e=>{console.error(e);process.exitCode=1}).finally(()=>w.close());
