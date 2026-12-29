// Optional browser integration check. A private headless test profile runs
// only the local HTML. The log picker is supplied by the test, PiP is native.
const assert=require('node:assert/strict');
const fs=require('node:fs');
const path=require('node:path');
const {pathToFileURL}=require('node:url');
const {chromium}=require('playwright');

async function run(){
  const browser=await chromium.launch({channel:process.env.FER_BROWSER||'chrome',headless:true});
  try{
    const page=await browser.newPage({viewport:{width:1250,height:925}});
    const errors=[],requests=[];
    page.on('pageerror',e=>errors.push(e.message));
    page.on('request',r=>{if(!r.url().startsWith('file:'))requests.push(r.url())});
    await page.goto(pathToFileURL(path.resolve('FER-Intent.html')).href);
    const stats=()=>page.locator('#hud .stats b').allTextContents();
    const check=async(expected)=>assert.deepEqual(await stats(),expected);
    await check(['?','?','?','?']);
    await page.locator('#file').setInputFiles(path.resolve('.local/mock.log'));
    await page.waitForFunction(()=>document.querySelector('#before').options.length===3);
    await page.locator('#demo').click();
    await check(['26','10','10','16']);
    await page.locator('#guard').click();
    await check(['26','16','16','10']);
    fs.mkdirSync('.local/render',{recursive:true});
    await page.screenshot({path:'.local/render/desktop.png'});
    for(const width of [360,430,768,1100]){
      await page.setViewportSize({width,height:800});
      assert.ok(await page.evaluate(()=>document.documentElement.scrollWidth<=innerWidth),'overflow '+width);
    }
    await page.setViewportSize({width:1200,height:850});
    const pip=await page.evaluate(()=>Boolean(window.documentPictureInPicture));
    if(pip){
      await page.locator('#pip').click();
      await page.waitForFunction(()=>window.documentPictureInPicture.window?.document.body.querySelector('#hud .stats b'));
    }
    // Browser file permissions remain untouched. Supply a changing File for
    // each call to getFile(), including truncation and a temporary read error.
    await page.evaluate(()=>{
      window.fixture='[FER1] READY|bound\n[FER1] BUILD|42|100\n[FER1] L|1|'+Math.floor(Date.now()/1000)+'|4|2:6:2,3:10:1|END\n';
      window.showOpenFilePicker=async()=>[{getFile:async()=>{
        if(window.fixture===null)throw Error('test read failure');
        return new File([window.fixture],'test.log',{type:'text/plain'});
      }}];
    });
    await page.locator('#watch').click();
    const waitForHUD=async values=>page.waitForFunction(expected=>{
      const stats=document=>Array.from(document.querySelectorAll('#hud .stats b'),n=>n.textContent).join('/');
      const mini=window.documentPictureInPicture?.window;
      return stats(document)===expected&&(!mini||stats(mini.document)===expected);
    },values.join('/'),{timeout:6000});
    await waitForHUD(['22','4','4','18']);
    if(pip)assert.ok(await page.evaluate(()=>Boolean(window.documentPictureInPicture.window)));
    const frame=async(shield,rows,age=0)=>page.evaluate(([shield,rows,age])=>{
      window.fixture='[FER1] L|2|'+(Math.floor(Date.now()/1000)-age)+'|'+shield+'|'+rows+'|END\n';
    },[shield,rows,age]);
    await frame('29','2:6:2,3:10:1');await waitForHUD(['22','29','22','0']);
    await frame('?','2:6:2');await waitForHUD(['12','?','?','?']);
    await frame('3','2:6:2,3:?:?');await waitForHUD(['?','3','?','?']);
    assert.deepEqual(await page.locator('#hud .row strong').allTextContents(),['6 × 2 = 12','?']);
    await frame('4','2:6:2',7);await waitForHUD(['?','?','?','?']);
    await frame('4','2:6:2');await waitForHUD(['12','4','4','8']);
    await page.evaluate(()=>{window.fixture=null});await waitForHUD(['?','?','?','?']);
    await frame('0','2:5:1');await waitForHUD(['5','0','0','5']);
    await page.evaluate(()=>{window.fixture+='[FER1] OFF\n'});await waitForHUD(['?','?','?','?']);
    await page.locator('#watch').click();
    if(pip)await page.locator('#pip').click();
    assert.deepEqual(errors,[]);assert.deepEqual(requests,[]);
    console.log(JSON.stringify({browser:browser.version(),localImport:true,layout:true,fixtureFollowing:true,nativeDocumentPiP:pip,networkRequests:requests.length}));
  }finally{await browser.close()}
}
run().catch(e=>{console.error(e);process.exitCode=1});
