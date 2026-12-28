// Run with the owner's GTAmo working tree as cwd. Mesh export only, no textures or third-party signage.
import {readFileSync,writeFileSync} from 'node:fs'
import {gunzipSync} from 'node:zlib'
const repo=process.cwd()
const {Vector3,Color}=await import(repo+'/node_modules/three/build/three.module.js')
const {CityIndex}=await import(repo+'/src/world/index.ts')
const {napePreload}=await import(repo+'/src/world/district.ts')
const {gradedRoads}=await import(repo+'/src/world/street.ts')
const city=JSON.parse(gunzipSync(readFileSync('public/macao.json.gz')))
const index=new CityIndex(city),{scenery}=napePreload(index,gradedRoads(city.roads))
const models=[]
for (const [mod,fn,eye] of [['grand-lisboa','createGrandLisboa',[-625,5,-465]],['lisboa-hotel','createLisboaHotel',[-585,6,-470]],['boc-macau','createBocMacau',[-675,3,-455]],['clube-militar','createClubeMilitar',[-630,3,-510]],['president-hotel','createPresidentHotel',[-475,3,-340]]]){
 let obj=await import(repo+'/src/roma/'+mod+'.ts'),m=obj[fn](mod=='president-hotel'||mod=='clube-militar'?scenery.buildings:scenery);
 console.log(mod,m?.name,typeof m?.update)
 if(!m)continue
 m.update(new Vector3(...eye),.4,0);m.updateMatrixWorld(true)
 const p=[],n=[],colors=[],faces=[]
 const v=new Vector3(),color=new Color()

 m.traverseVisible(o=>{
   if(!o.isMesh) return
   const g=o.geometry, a=g.attributes, start=p.length/3
   for(let j=0;j<a.position.count;j++){
     v.fromBufferAttribute(a.position,j).applyMatrix4(o.matrixWorld)
     p.push(v.x,v.y+3,v.z)
     v.fromBufferAttribute(a.normal,j).transformDirection(o.matrixWorld)
     n.push(v.x,v.y,v.z)
     color.fromBufferAttribute(a.color,j).convertLinearToSRGB()
     colors.push(color.r,color.g,color.b,o.material.isMeshBasicMaterial ? .25 : 1)
   }
   const ix=i=>start+(g.index?g.index.getX(i):i)
   for(let i=0;i<(g.index?g.index.count:a.position.count);i+=3)faces.push(ix(i),ix(i+2),ix(i+1))
 })
 models.push({mod,p,n,colors,faces})
}
if(models.length!==5)throw Error('incomplete landmark set')
writeFileSync(process.argv[2],JSON.stringify(models))
