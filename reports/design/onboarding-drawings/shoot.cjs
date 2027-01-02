const http=require('http'),fs=require('fs'),path=require('path'),pw=require('playwright')
const HERE=process.argv[2],OUT=process.argv[3],T={'.js':'text/javascript','.wasm':'application/wasm','.html':'text/html','.css':'text/css','.json':'application/json'}
const srv=http.createServer((q,r)=>{const f=path.join(HERE,q.url.split('?')[0]);if(!fs.existsSync(f)){r.statusCode=404;return r.end()}r.setHeader('content-type',T[path.extname(f)]||'application/octet-stream');r.end(fs.readFileSync(f))})
const P=[7,9,12,64,65,66,69,73]
;(async()=>{await new Promise(y=>srv.listen(0,'127.0.0.1',y))
const b=await pw.chromium.launch()
for(const d of (process.argv[4]||'phone,laptop').split(',')){
 const p=await b.newPage({viewport:{width:1400,height:1000},deviceScaleFactor:2});p.on('pageerror',e=>console.log('page',e.message))
 await p.goto(`http://127.0.0.1:${srv.address().port}/index.html`);await p.waitForFunction(()=>window.demo?.ready,null,{timeout:120000});await p.waitForTimeout(1200)
 const spot=x=>p.evaluate(([d,x,P])=>{const e=demo.all[d],n=e.tree().nodes.filter(n=>n.text&&!(n.flags&8)&&(P.includes(n.role)||[0,8,72].includes(n.role)));const m=n.find(q=>q.text===x)||n.find(q=>q.text.startsWith(x));if(!m)return null;const c=document.querySelector(`#${d} .screen`);const r0=e.screen.getBoundingClientRect(),z=r0.width/e.width;return [r0.x+(m.x+m.w/2)*z,r0.y+(m.y+m.h/2)*z]},[d,x,P])
 const text=()=>p.evaluate(d=>demo.all[d].tree().screen+' | '+demo.all[d].tree().nodes.map(n=>n.text).filter(Boolean).join(' · '),d)
 const click=async(x,most=60000)=>{const end=Date.now()+most;for(;;){let s=await spot(x);if(s){if(s[1]>980||s[1]<20){await p.evaluate(y=>scrollBy(0,y-500),s[1]);await p.waitForTimeout(300);s=await spot(x)}await p.mouse.click(s[0],s[1]);await p.waitForTimeout(700);return}if(Date.now()>end)throw Error(`no ${x}: ${(await text()).slice(0,600)}`);await p.waitForTimeout(150)}}
 const until=async(x,most=240000)=>{const end=Date.now()+most;while(!(await text()).includes(x)){if(Date.now()>end)throw Error(`never ${x}: ${(await text()).slice(0,600)}`);await p.waitForTimeout(200)}}
 const shot=async n=>{await p.mouse.move(5,5);await p.waitForTimeout(900);await p.locator(`#${d} .screen`).screenshot({path:path.join(OUT,`${d}-${n}.png`)});console.log(d,n,(await text()).slice(0,140))}
 const save=async x=>{await click(x);const w=p.locator(`#${d} .chooser button`).first();await p.waitForTimeout(800);console.log('chooser',await p.locator(`#${d} .chooser`).allInnerTexts())
   if(await w.count())await p.locator(`#${d} .chooser button`,{hasText:/save|shelf|keep/i}).first().click().catch(()=>{});await p.waitForTimeout(800)}
 try{
  await click('Add vault');await click('This computer and a picture key').catch(async()=>{console.log(await text())});await click('Continue')
  for(const f of ['Vault name','Vault name again']){await click(f);await p.keyboard.type('Solo');await p.waitForTimeout(300)}
  await click('Create vault');await until('Or pick one');await p.waitForTimeout(6000);await shot('01-pick')
  await click('Coast picture 2');await until('Save to Files');await shot('02-made')
  await save('Save to Files');await shot('03-one');await save('Save a second copy');await shot('04-two')
  await click('Next');await shot('05-words')
  await click('Use my own instead');await shot('06-own')
  await click('Save backup');await shot('07-saved')
  await click('Done');await shot('10-restore');await click('Choose backup');await shot('11-picture');await click('Choose image');await shot('12-name')
  await click('Continue');await shot('13-same');await click('Use the passphrase');await shot('14-enter');await click('Open');await shot('15-wrong');await click('Open');await shot('16-lost');await click('Back');await shot('20-still')
 }catch(e){console.log('FAIL',d,e.message);await p.screenshot({path:path.join(OUT,d+'-failed.png')})}
 await p.close()}
await b.close();process.exit(0)})()
