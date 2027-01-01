// Diagnostic runs only. Count the body reads made by the game, after its shell adapter.
document.addEventListener('DOMContentLoaded',()=>{
 const stats=window.__r39read=[]
 const actual=window.fetch
 window.fetch=async function(input,init){
    const response=await actual.call(window,input,init)
    const url=new URL(input instanceof Request ? input.url:input,location.href)
    if(!url.pathname.includes('/packs/')||!url.pathname.endsWith('.pck')||!response.body)return response
    const entry={file:url.pathname.split('/').pop(),first:null,last:null,sizes:[],time:[]}
    stats.push(entry)
    const stream=response.body,open=stream.getReader
    stream.getReader=function(...params) {
       const handle=open.apply(this,params)
       const read=handle.read
       handle.read=async function(...args) {
          const data=await read.apply(this,args)
          const t=Math.round(performance.now())
          if(entry.first===null)entry.first=t
          entry.last=t
          if(!data.done){
            entry.sizes.push(data.value.byteLength)
            entry.time.push(t)
          }
          return data
       }
       return handle
    }
    return response
 }
},{once:true})
