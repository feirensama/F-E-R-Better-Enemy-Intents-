// End-to-end read of the *current* local log. Run during a steady player
// turn. The page's picker is replaced by a test handle scoped to this one
// log. Timestamps, row values and the native PiP window are left intact.
const fs=require('node:fs');
const path=require('node:path');
const {pathToFileURL}=require('node:url');
const assert=require('node:assert/strict');
const {chromium}=require('playwright');

async function run(){
  const log=path.resolve(process.argv[2]||'FER-Intent.log');
  assert.match(path.basename(log),/^(FER-Intent|UE4SS)\.log$/i);
  const expected=process.argv[3];
  const browser=await chromium.launch({channel:process.env.FER_BROWSER||'chrome',headless:true});
  try{
    const errors=[],requests=[];
    const page=await browser.newPage({viewport:{width:1250,height:910}});
    page.on('pageerror',e=>errors.push(e.message));
    page.on('request',r=>{if(!r.url().startsWith('file:'))requests.push(r.url())});
    await page.exposeFunction('readCurrentTail',()=>{
      const fd=fs.openSync(log,'r');
      try{
        const size=fs.fstatSync(fd).size;
        const tail=Buffer.alloc(Math.min(size,131072));
        fs.readSync(fd,tail,0,tail.length,size-tail.length);
        return tail.toString('utf8');
      }finally{fs.closeSync(fd)}
    });
    await page.goto(pathToFileURL(path.resolve('FER-Intent.html')).href);
    await page.evaluate(()=>{
      window.showOpenFilePicker=async()=>[{getFile:async()=>new File([await window.readCurrentTail()],"FER-Intent.log")}];
    });
    await page.locator('#watch').click();
    await page.locator('#pip').click();
    await page.waitForFunction(expected=>{
      const s=d=>[...d.querySelectorAll('#hud .stats b')].map(n=>n.textContent).join('/');
      const pip=window.documentPictureInPicture?.window;
      return pip&&s(document)===s(pip.document)&&(expected?s(document)===expected:document.querySelector('#hud .row'));
    },expected,{timeout:6500});
    const result=await page.evaluate(()=>{
      const hud=d=>d.getElementById('hud').innerText;
      return {main:hud(document),pip:hud(window.documentPictureInPicture.window.document)};
    });
    assert.equal(result.main.replace(/\s/g,''),result.pip.replace(/\s/g,''));
    assert.deepEqual(errors,[]);assert.deepEqual(requests,[]);
    console.log(browser.version(),JSON.stringify(result));
    fs.mkdirSync('.local/render',{recursive:true});
    await page.locator('#hud').screenshot({path:'.local/render/live-hud.png'});
    await page.locator('#watch').click();
    await page.locator('#pip').click();
  }finally{await browser.close()}
}
run().catch(e=>{console.error(e);process.exitCode=1});
