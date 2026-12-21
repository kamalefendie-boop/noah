const fs=require("node:fs"),path=require("node:path")
const dir=process.argv[2]
const read=k=>fs.readFileSync(path.join(dir,k+".rgb"))
const write=(k,b,ext=".out")=>fs.writeFileSync(path.join(dir,k+ext),b)
const checker=require("../squad/cloth.cjs")
let failures=0
const keys=process.argv.length>3?process.argv.slice(3):["work","tree"]
for(const k of keys){
  if(!fs.existsSync(path.join(dir,k+"-ink.rgb"))){console.log("Ожидается",k);failures++;continue}
  const w=1536,h=1024
  const {compare,align}=checker(w,h)
  const base=read(k),ink=k=="tree"?tree():align(base,read(k+"-ink"))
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
function tree(){
  // Первый рисунок сохраняет мелкие ветки, второй точнее передаёт ствол и подвес.
  // Их соединяет тонкая полоса поперёк ствола. Силуэт каркаса ещё не применён.
  const crown=read("crown-ink"),out=read("tree-ink")
  for(let y=0;y<510;y++)for(let x=0;x<1096;x++){
    let p=3*(y*1536+x)
    const t=Math.max(0,Math.min(1,(y-492)/10))
    for(let i=p;i<p+3;i++)out[i]=Math.round(crown[i]*(1-t)+out[i]*t)
  }
  return out
}
