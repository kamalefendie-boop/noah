const fs=require("node:fs"),path=require("node:path")
const {cell,sheet,copy,crop,join}=require("../squad/land.cjs")
const dir=process.argv[2]
const read=k=>fs.readFileSync(path.join(dir,k+".rgb"))
const save=(k,A)=>fs.writeFileSync(path.join(dir,k+".out"),A.data)
const clamp=v=>Math.max(0,Math.min(v,1))
// В проекции подставляем один рисунок сразу во все листы, где он виден.
// У местных вставок растушёвываем край. Верхний ряд оставляем выше линии кольев.
const layers=[
  ["land_horst",-4224,-2816,4096,1792],["link",-768,-2816,1536,1024],
  ["ridge",384,-2816,3840,1024],["woodland",-3072,-3584,3840,1024],
  ["grove",384,-3584,1536,1024],["land_north",-1920,-2048,3840,1024],
  ["land_east",1536,-2048,2688,4096]
].map(([key,x,y,w,h])=>[key,x,y,sheet(w,h,read(key))])
function fix(k,x0,y0,weight=()=>1){
  const rgb=read(k+"-ink")
  for(const [,left,top,A] of layers){
    const l=Math.max(0,left-x0),r=Math.min(1536,left+A.w-x0)
    const t=Math.max(0,top-y0),b=Math.min(1024,top+A.h-y0)
    for(let j=t;j<b;j++)for(let i=l;i<r;i++){
      const x=x0+i,y=y0+j,p=(x-left+(y-top)*A.w)*3,q=(i+j*1536)*3
      let a=clamp(Math.min(i,j,1535-i,1023-j)/96)*clamp(weight(x,y))
      a=a*a*(3-2*a)
      for(let c=0;c<3;c++)A.data[p+c]=Math.round(A.data[p+c]*(1-a)+rgb[q+c]*a)
    }
  }
}
fix("dig",-1920,-3170)
fix("fen",-3072,-3296)
fix("pit",-768,-2784)
fix("tip",384,-2688,(x,y)=>(x-465)/125)
fix("drag",1440,-2130)
fix("track",2432,-1420)
fix("turf",-1680,-3584,(x,y)=>(-2400+.26*(x+266)-y)/90)
fix("tufts",-528,-3584)
fix("fringe",384,-3584,x=>(x-708)/180)
for(const [k,,,A] of layers)save(k,A)
if(process.argv.includes("--north"))process.exit()
const south=sheet(3840,1024,read("land_south"))
const east=layers.find(([k])=>k=="land_east")[3]
const border=sheet(6144,256)
copy(border,crop(south,0,768,3840,256),0,0)
copy(border,crop(east,0,3840,2688,256),3456,0)
function row(j){
  let A=cell(-1,j)
  for(let i=0;i<=3;i++)A=join(A,cell(i,j),true,384)
  return A
}
const strip=join(row(3),row(4),false,256)
const whole=join(border,strip,false,256,true)
save("ford",crop(whole,0,0,2688,1792))
save("road",crop(whole,2304,0,3840,1792))
