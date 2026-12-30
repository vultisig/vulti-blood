// How often the page starts, in a browser that nothing drives: node web-demo/plain.cjs web-demo/page <firefox> <times>. The page reports to this server by itself.
const http=require('http'),fs=require('fs'),path=require('path'),{spawn}=require('child_process'),os=require('os')
const [,,HERE,FF,N]=process.argv,T={'.js':'text/javascript','.wasm':'application/wasm','.html':'text/html','.css':'text/css'}
const PROBE=`(async()=>{const n=+(new URLSearchParams(location.search).get('n')||0),t=performance.now();let ok=false;while(performance.now()-t<9000){if(window.demo?.ready){ok=true;break}await new Promise(r=>setTimeout(r,20))}
let info='-';if(!ok)info=await Promise.race([demo.ask('info').then(()=>'answers',e=>'fails '+e.message),new Promise(r=>setTimeout(()=>r('silent'),3000))]);
await fetch('/report?n='+n+'&ok='+ok+'&ms='+Math.round(performance.now()-t)+'&worker='+info);location.href='/index.html?n='+(n+1)})()`
let good=0,bad=0,ff
const done=()=>{console.log(good,'good',bad,'bad');ff.kill('SIGKILL');process.exit()}
const s=http.createServer((q,r)=>{const u=new URL(q.url,'http://x');if(u.pathname==='/report'){const p=u.searchParams;p.get('ok')==='true'?good++:(bad++,console.log(q.url));r.end();if(+p.get('n')+1>=N)done();return}
if(u.pathname==='/probe.js'){r.setHeader('content-type','text/javascript');return r.end(PROBE)}
const f=path.join(HERE,u.pathname);if(!fs.existsSync(f)){r.statusCode=404;return r.end()}r.setHeader('content-type',T[path.extname(f)]||'text/plain');let b=fs.readFileSync(f);if(u.pathname==='/index.html')b=Buffer.from(String(b).replace('</body>','<script src="/probe.js"></script></body>').replace(/$/,String(b).includes('</body>')?'':'<script src="/probe.js"></script>'));r.end(b)})
s.listen(0,'127.0.0.1',()=>{const prof=fs.mkdtempSync(path.join(os.tmpdir(),'ffp'));fs.writeFileSync(prof+'/user.js',['app.update.enabled','datareporting.policy.dataSubmissionEnabled','app.normandy.enabled','browser.shell.checkDefaultBrowser'].map(k=>`user_pref("${k}", false);`).join('\n'))
ff=spawn(FF,['--headless','--no-remote','--profile',prof,`http://127.0.0.1:${s.address().port}/index.html?n=0`],{stdio:'ignore'})})
setTimeout(()=>{console.log('time');done()},105000)
