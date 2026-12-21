const fs=require("node:fs"),path=require("node:path")
const {cell,sheet,copy,crop,join}=require("../squad/land.cjs")
const dir=process.argv[2]
const read=k=>fs.readFileSync(path.join(dir,k+".rgb"))
const save=(k,A)=>fs.writeFileSync(path.join(dir,k+".out"),A.data)
const hill=sheet(4096,1792,read("land_horst"))
const plaza=sheet(3840,2560,read("plaza"))
const band=sheet(3840,1024,read("land_north"))
const east=sheet(2688,4096,read("land_east"))
const clamp=v=>Math.max(0,Math.min(v,1))
// В общей полосе листов берём один и тот же рисунок и маску.
function fix(A,left,top,k,x0,y0,weight){
  let rgb=read(k+"-ink")
  for(let j=0;j<1024;j++)for(let i=0;i<1536;i++){
    const x=x0+i,y=y0+j,u=x-left,v=y-top
    if(u<0||u>=A.w||v<0||v>=A.h)continue
    let a=clamp(Math.min(i,j,1535-i,1023-j)/84)*clamp(weight(x,y))
    if(a<=0)continue
    const p=(u+v*A.w)*3,q=(i+j*1536)*3
    for(let c=0;c<3;c++)A.data[p+c]=Math.round(A.data[p+c]*(1-a)+rgb[q+c]*a)
  }
}
for(const [A,x,y] of [[hill,-4224,-2816],[plaza,-1920,-1280],[band,-1920,-2048]]){
  fix(A,x,y,"entrance",-1380,-1580,(u,v)=>Math.min((u+1310)/190,(60-u)/310,(-v-581)/130))
}
fix(plaza,-1920,-1280,"short",-1220,-54,(x,y)=>.81*clamp((790-y)/105)*clamp((y-82)/100)*clamp((245-Math.abs(x+y-120))/103))
save("land_horst",hill)
save("plaza",plaza)
save("land_north",band)
const under=sheet(4992,256)
copy(under,crop(band,1152,0,2688,256),0,0)
copy(under,crop(east,0,0,2688,256),2304,0)
let row=sheet(1536,1024,read("../horst/land_0_-3-ink"))
for(let i=1;i<=3;i++)row=join(row,cell(i,-3),true,384)
row=join(row,under,false,256,true)
const main=crop(hill,3456,0,640,1024)
const final=join(main,row,true,640,true)


const edge=sheet(4992,256)
copy(edge,crop(hill,1152,0,2944,256),0,0)
copy(edge,crop(final,0,0,2688,256),2304,0)
let top=cell(-2,-4)
for(let i=-1;i<=1;i++)top=join(top,cell(i,-4),true,384)
top=join(top,edge,false,256,true)

// У распиленных брёвен и за частоколом проверяем и внутренние углы четырёх перекрытий.
const upper=sheet(4992,2560)
copy(upper,crop(band,1152,0,2688,1024),0,1536)
copy(upper,crop(east,0,0,2688,1024),2304,1536)
copy(upper,final,0,768)
copy(upper,crop(top,2304,0,2688,1024),0,0)
save("turn",crop(upper,448,384,1536,1024))
save("cutting",crop(upper,1896,1376,1536,1024))
if(fs.existsSync(path.join(dir,"turn-ink.rgb"))&&fs.existsSync(path.join(dir,"cutting-ink.rgb"))){
  for(const [A,x,y] of [[top,-3072,-3584],[final,-768,-2816],[hill,-4224,-2816]]){
    fix(A,x,y,"turn",-320,-3200,()=>1)
  }
  for(const [A,x,y] of [[final,-768,-2816],[east,1536,-2048],[band,-1920,-2048]]){
    fix(A,x,y,"cutting",1128,-2208,()=>1)
  }
  save("land_horst",hill)
  save("land_north",band)
  save("land_east",east)
}
save("link",crop(final,0,0,1536,1024))
save("ridge",crop(final,1152,0,3840,1024))
save("woodland",crop(top,0,0,3840,1024))
save("grove",crop(top,3456,0,1536,1024))
