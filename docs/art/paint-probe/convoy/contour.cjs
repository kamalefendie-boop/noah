const fs=require("node:fs"),path=require("node:path")
const dir=process.argv[2]
const read=k=>fs.readFileSync(path.join(dir,k+".rgb"))
const write=(k,b,ext=".out")=>fs.writeFileSync(path.join(dir,k+ext),b)
const checker=require("../squad/cloth.cjs")
let failures=0
const keys=process.argv.length>3?process.argv.slice(3):["cart_2","cart_4","cart_5","convoy_tent_1","sivy_tent","sivy_tent_in","convoy_tent_1_in","convoy_tent_2_in","drivers_tent_in"]
for(const k of keys){
  if(!fs.existsSync(path.join(dir,k+"-ink.rgb"))){console.log("Ожидается",k);failures++;continue}
  const w=k.startsWith("sivy")?1536:1280,h=1024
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
  write(k,ink)
}
if(failures)process.exitCode=1
