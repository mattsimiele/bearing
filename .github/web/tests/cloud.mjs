import {JSDOM} from 'jsdom'
import assert from 'node:assert/strict'
import fs from 'node:fs'
let data,rev=0
const html=fs.readFileSync('web/index.html','utf8')
assert(!html.includes('chatgpt.site'))
async function boot(){
 let w=new JSDOM(html,{url:'https://bearing.simiele.net/',runScripts:'dangerously',beforeParse(win){
 Object.assign(win,{TextEncoder,TextDecoder,Response})
 win.fetch=async(url,options)=>{
 const b=JSON.parse(options.body)
 assert.ok(options.headers.apikey.startsWith('sb_publishable_'))
 if(url.includes('/auth/')) return Response.json({access_token:'access',refresh_token:'refresh',expires_in:3600})
 assert.equal(options.headers.Authorization,'Bearer access')
 assert(url.endsWith('/rpc/bearing_sync'))
 if(b.expected===undefined)return Response.json({data,rev})
 if(b.expected!==rev)return Response.json({conflict:true})
 data=b.payload
 return Response.json({rev:++rev})
 }
 }}).window
 w.document.querySelector('#email').value='test@example.org'
 w.document.querySelector('#password').value='local test'
 w.document.querySelector('#signin button').click()
 await new Promise(r=>setTimeout(r,50))
 assert.equal(w.document.querySelector('#gate'),null)
 return w
}
const a=await boot(),b=await boot()
await a.eval("tasks.push({name:'One',area:1});save()")
await b.eval("tasks.push({name:'Two',area:2});save()")
assert(b.eval('locked'))
let c=await boot()
assert.equal(c.eval('tasks[0].name'),'One')
assert.throws(()=>c.eval("checkData({...data,tasks:[{name:'bad',area:1,date:'<script>'}]})"))
assert.throws(()=>c.eval("checkData({...data,library:[{url:'javascript:void(0)'}]})"))
for(const w of [a,b,c])w.close()
console.log('Cloud client, reload, conflict and backup validation passed with simulated API')
