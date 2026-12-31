// The browser is killed (SIGKILL, the whole process group) while the app saves a login; then opened again on the same profile.
//   node storm.cjs FOLDER ENTRY ROUNDS SEED     every login that the page called kept has to be there; the one in flight may be.
const {serve,app,pw,fs}=require('./few.cjs'),{execSync}=require('child_process'),[,,DIR,ENTRY,N,SEED]=process.argv
let x=+SEED*7919+1;const rnd=n=>(x=(x*1103515245+12345)%2147483648)%n
;(async()=>{const s=await serve(DIR,ENTRY),prof=fs.mkdtempSync(require('os').tmpdir()+'/storm-');let bad=0,lost=0,inflight=0,kills=0,sure=[],maybe=[]
const open=async()=>{const c=await pw.chromium.launchPersistentContext(prof,{viewport:{width:1280,height:860},reducedMotion:'reduce',args:['--user-tag='+prof]}),p=c.pages()[0]||await c.newPage();p.on('pageerror',e=>console.log('page error',e.message));await p.goto(s.url);const a=app(p);await a.ready();return{c,p,a}}
const kill=()=>{const me=execSync(`pgrep -f -- '--user-data-dir=${prof}' || true`).toString().trim().split('\n').filter(q=>q&&+q!==process.pid);for(const q of me)try{process.kill(+q,'SIGKILL')}catch{}}
try{let{c,p,a}=await open();await a.make('Storm');await a.login('site000.example');await a.until('laptop','site000.example');await p.waitForTimeout(6000);console.log('kept says:',await a.kept(),await a.text('laptop').then(t=>t.slice(0,150)));await p.waitForFunction(()=>document.getElementById('kept').textContent==='Kept in this browser.',null,{timeout:20000});sure.push('site000.example')
await c.close();
for(let i=1;i<=+N;i++){({c,p,a}=await open());if(!await p.evaluate(()=>demo.all.laptop.vault)){bad++;console.log('round',i,'NO VAULT',await a.text('laptop'));break}
 if(await p.isVisible('#phones')&&!await p.isVisible('#phone'))await p.click('#phones')
 await a.unlock('Storm');await p.waitForTimeout(600)
 const n=await a.entries('laptop'),m=await a.entries('phone'),ok=[sure.length,sure.length+maybe.length].includes(n)
 // By name, too: search is a list of rows, so each sure one is looked for in the list's own text, by scrolling none: few logins.
 const t=await a.text('laptop'),gone=sure.slice(-6).filter(q=>!t.includes(q))
 if(!ok||n!==m){bad++;console.log('round',i,'entries',n,m,'sure',sure.length,'maybe',maybe.length)}
 if(n<sure.length)lost++
 if(maybe.length&&n>sure.length){sure.push(maybe[0]);inflight++}maybe=[]
 const name=`site${String(i).padStart(3,'0')}.example`,wait=rnd(260);maybe=[name]
 // Killed so many ms after Save is pressed; every fourth waits for the page to say that it is kept.
 await a.act('laptop','Add','Login');await a.type('laptop','Site',name);await a.type('laptop','Username','ada');await a.type('laptop','Password','Made-up 1!')
 if(i%4===0){await a.act('laptop','Save');await a.until('laptop',name);await p.waitForFunction(()=>document.getElementById('kept').textContent==='Writing…',null,{timeout:300}).catch(()=>{});await p.waitForFunction(()=>document.getElementById('kept').textContent==='Kept in this browser.');await p.waitForTimeout(350);await p.waitForFunction(()=>document.getElementById('kept').textContent==='Kept in this browser.');sure.push(name);maybe=[]}
 else{p.evaluate(async()=>{const x=demo.all.laptop,m=x.tree().nodes.find(m=>m.text==='Save'&&!(m.flags&8));await x.act(m.id,false)}).catch(()=>{});await new Promise(r=>setTimeout(r,wait))}
 kill();kills++;await c.close().catch(()=>{});await new Promise(r=>setTimeout(r,300));for(const f of['SingletonLock','SingletonSocket','SingletonCookie'])fs.rmSync(prof+'/'+f,{force:true})
 console.log('round',i,maybe.length?`killed after ${wait} ms`:'killed after it was kept','| had',n,gone.length?'gone from the list: '+gone:'')
}
if(!bad){({c,p,a}=await open());await a.unlock('Storm');await p.waitForTimeout(500);const n=await a.entries('laptop');if(n<sure.length||n>sure.length+maybe.length){bad++;console.log('at the end',n,sure.length)}await a.login('last.example');await a.until('phone','last.example');console.log('at the end',n,'and a new login goes to the phone');await c.close()}
}catch(e){bad++;console.log('FAIL',e.message.slice(0,900))}
kill();fs.rmSync(prof,{recursive:true,force:true,maxRetries:9,retryDelay:200});s.close();console.log(`${kills} kills, ${inflight} of those in flight were there, ${lost} lost, ${bad} bad`);process.exit(bad?1:0)})()
