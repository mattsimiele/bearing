import assert from 'node:assert/strict'
import {readFileSync} from 'node:fs'
import {createHash} from 'node:crypto'
import {JSDOM,VirtualConsole} from 'jsdom'
const html=readFileSync('web/index.html','utf8')
const policy=html.match(/script-src ([^;]+)/)[1]
assert(!policy.includes('unsafe-'))
assert(!/\son(?:click|input|change|submit)=["']/.test(html))
for(const [,code] of html.matchAll(/<script>([\s\S]*?)<\/script>/g))
 assert(policy.includes("'sha256-"+createHash('sha256').update(code).digest('base64')+"'"))
const factor={factor_type:'totp',status:'verified',id:'11111111-2222-3333-4444-555555555555'}
const wait=()=>new Promise(r=>setTimeout(r,35))
for(const mode of ['challenge','cancel','enroll']){
 const calls=[]
 const w=new JSDOM(html,{virtualConsole:new VirtualConsole(),url:'https://bearing.simiele.net/',runScripts:'dangerously',beforeParse(win){
  Object.defineProperty(win,'crypto',{value:crypto})
  Object.assign(win,{TextEncoder,TextDecoder,Response,AbortSignal,confirm:()=>true,alert:()=>{}})
  win.HTMLDialogElement.prototype.showModal=function(){this.open=true}
  win.HTMLDialogElement.prototype.close=function(){this.dispatchEvent(new win.Event('close'))}
  win.fetch=async(url,opts)=>{
   const path=new URL(url).pathname
   calls.push(path+new URL(url).search)
   const auth=opts.headers.Authorization
   const session={expires_in:3600,access_token:'first',refresh_token:'mock',user:{factors:mode==='enroll'?[]:[factor]}}
   if(path.endsWith('/token'))return Response.json(session)
   if(path.endsWith('/bearing_sync')){
    assert.equal(auth,mode==='enroll'?'Bearer first':'Bearer second')
    return Response.json({rev:0})
   }
   if(path.endsWith('/factors'))return Response.json({...factor,totp:{secret:'TEST'}})
   if(path.endsWith('/challenge'))return Response.json({id:'challenge'})
   if(path.endsWith('/verify')){
    assert.equal(JSON.parse(opts.body).challenge_id,'challenge')
    return Response.json({...session,access_token:'second'})
   }
   if(path.endsWith('/logout'))return new Response(null,{status:204})
   throw Error('Unexpected request')
  }
 }}).window
 const q=s=>w.document.querySelector(s)
 q('#email').value='owner@example.org';q('#password').value='mock password';q('#signin button').click()
 await wait()
 if(mode==='enroll'){q('#mfa').click();await wait()}
 else assert(!calls.includes('/rest/v1/rpc/bearing_sync'))
 if(mode==='cancel'){
  q('dialog button[type=button]').click();await wait()
  assert(q('#gate'));assert(!calls.includes('/rest/v1/rpc/bearing_sync'))
 }else{
  q('dialog input').value='123456';q('dialog .primary').click();await wait()
  assert(!q('#gate'));assert(q('#mfa').disabled)
  assert.equal(w.eval('session.access'),'second')
  assert(!JSON.stringify(w.localStorage).includes('second'))
  const other=[...w.document.querySelectorAll('footer button')].find(b=>b.textContent==='Sign out other sessions')
  other.click();await wait()
  assert(calls.includes('/auth/v1/logout?scope=others'))
  assert.equal(w.eval('session.access'),'second')
  w.eval('lastInput=Date.now()-901000;idleCheck()');await wait()
  assert(w.document.body.hidden);assert.equal(w.eval('session'),null)
 }
 assert(calls.includes('/auth/v1/logout?scope=local'));w.close()
}
console.log('CSP hashes, simulated MFA setup, challenge, cancellation and idle revocation passed')
const testWindow=new JSDOM(html,{url:'https://bearing.simiele.net/',runScripts:'dangerously',beforeParse(w){
 Object.defineProperty(w,'crypto',{value:crypto})
 Object.assign(w,{TextEncoder,TextDecoder,Response})
}}).window
try{
 const pass='temporary backup testing'
 const input=await testWindow.sealBackup({tasks:[]},pass)
 assert.equal(JSON.stringify(await testWindow.openBackup(input,pass)),'{"tasks":[]}')
 await assert.rejects(testWindow.openBackup(input,pass+'!'))
 input[input.length-1]^=1
 await assert.rejects(testWindow.openBackup(input,pass))
}finally{testWindow.close()}
console.log('Encrypted backup round trip and tamper rejection passed')
