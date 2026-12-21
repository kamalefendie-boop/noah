const fs=require("node:fs"),path=require("node:path")
const dir=process.argv[2]
const read=k=>fs.readFileSync(path.join(dir,k+".rgb"))
const write=(k,b,ext=".out")=>fs.writeFileSync(path.join(dir,k+ext),b)
const checker=require("../squad/cloth.cjs")
const {sheet,join,copy}=require("../squad/land.cjs")
let halves=[],failures=0
for(const k of ["healer","ward","wall0","wall1","timber","trail_chevals"]){
  if(!fs.existsSync(path.join(dir,k+"-ink.rgb"))){console.log("Ожидается",k);failures++;continue}
  const w=k=="healer"||k=="ward"?1280:1536,h=1024
  const {compare,align}=checker(w,h)
  const base=read(k),ink=align(base,read(k+"-ink"))
  const [m,a,d]=compare(k,base,ink,w,h)
  const debug=Buffer.from(ink)
  for(let p=0;p<m.length;p++){
    let edge=m[p]&&((p%w<w-1&&!m[p+1])||(p%w&&!m[p-1])||!m[p+w]||!m[p-w])
    if(edge)debug.set([40,254,232],3*p)
    if(!m[p]||edge||!a[p]||ink[3*p]<ink[3*p+1])ink.set([30,19,12],3*p)
  }
  write(k,debug,'.check')
  if(d>36){failures++;continue}
  if(k.startsWith("wall"))halves.push(sheet(w,h,ink))
  else write(k,ink)
}
if(halves.length==2){
  const pair=halves.map((half,i)=>{
    const panel=sheet(1536,1152,Buffer.alloc(1536*1152*3,Buffer.from([30,19,12])))
    copy(panel,half,0,128*i)
    return panel
  })
  write("wall",join(pair[0],pair[1],true,384,true).data)
}
if(failures)process.exitCode=1
