import {JSDOM} from 'jsdom'
import fs from 'node:fs'
import assert from 'node:assert/strict'
const home='https://bearing.simiele.net/'
const html=fs.readFileSync('web/index.html','utf8')
let challenge,updated=false
const wait=()=>new Promise(r=>setTimeout(r,60))
async function boot(suffix='',pending=null){
 const w=new JSDOM(html,{url:home+suffix,runScripts:'dangerously',beforeParse(win){
  Object.defineProperty(win,'crypto',{value:crypto})
  Object.assign(win,{TextEncoder,TextDecoder,Response})
  if(pending)for(const [k,v] of Object.entries(pending))win.localStorage.setItem(k,v)
  win.fetch=async(url,opts)=>{
   if(!opts.body)return Response.json({})
   const b=JSON.parse(opts.body)
   if(url.includes('/recover?')){
    assert.equal(new URL(url).searchParams.get('redirect_to'),home)
    challenge=b.code_challenge
    return Response.json({})
   }
   if(url.includes('grant_type=pkce')){
    assert.equal(b.auth_code,'sample')
    assert.equal(Buffer.from(await crypto.subtle.digest('SHA-256',new TextEncoder().encode(b.code_verifier))).toString('base64url'),challenge)
    return Response.json({access_token:'test'})
   }
   if(opts.headers.Authorization!=='Bearer test')return Response.json({},{status:403})
   if(url.endsWith('/bearing_sync'))return Response.json({rev:0})
   if(url.endsWith('/user')&&opts.method==='PUT'&&b.password==='test-only-password')updated=true
   return Response.json({})
  }
 }}).window
 await wait()
 return w
}
let a=await boot()
a.document.querySelector('#email').value='owner@example.org'
a.document.querySelector('#recovery').click()
await wait()
assert(challenge)
let b=await boot('?code=sample',a.localStorage)
assert.equal(b.location.href,home)
assert.equal(b.document.querySelector('#again').hidden,false)
b.document.querySelector('#password').value='test-only-password'
b.document.querySelector('#again').value='mismatch-test'
b.document.querySelector('#signin button').click()
await wait()
assert(!updated)
b.document.querySelector('#again').value='test-only-password'
b.document.querySelector('#signin button').click()
await wait()
assert(updated)
for(const suffix of ['?code=expired','#type=recovery&access_token=wrong','#error=expired']){
 const w=await boot(suffix)
 assert(w.document.querySelector('#loginError').textContent)
 assert.equal(w.location.href,home)
 assert(w.document.querySelector('#again').hidden)
 w.close()
}
a.close();b.close()
console.log('Password setup, redirect, invalid owner, expiry, mismatch and reset passed with simulated Supabase')
