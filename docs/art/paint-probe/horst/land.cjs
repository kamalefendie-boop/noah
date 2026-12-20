// Места правок заданы в координатах экрана камеры, начало в центре площади.
const {sheet,crop,join,copy,cell}=require("../squad/land.cjs")
const fs=require("node:fs"),path=require("node:path")
const dir=process.argv[2]
const read=k=>fs.readFileSync(path.join(dir,k))
const save=(k,A)=>fs.writeFileSync(path.join(dir,k+".out"),A.data)
const base=sheet(6144,4096)
copy(base,sheet(3840,2560,read("../squad/plaza.rgb")),0,768)
copy(base,sheet(3840,1024,read("../squad/land_north.out")),0,0)
copy(base,sheet(3840,1024,read("../squad/land_south.out")),0,3072)
copy(base,sheet(2688,4096,read("../squad/land_east.out")),3456,0)
const clamp=v=>Math.max(0,Math.min(1,v))
function blend(k,x0,y0,weight){
  const rgb=read(k+"-ink.rgb")
  for(let j=0;j<1024;j++)for(let i=0;i<1536;i++){
    const x=x0+i,y=y0+j
    const a=clamp(Math.min(i,j,1535-i,1023-j)/58)*clamp(weight(x,y))
    if(a<=0)continue
    const u=((y+2048)*base.w+x+1920)*3,v=(j*1536+i)*3
    for(let c=0;c<3;c++)base.data[u+c]=Math.round(base.data[u+c]*(1-a)+rgb[v+c]*a)
  }
}
// Прямые выходы в сторону скамьи. Потёртые концы колеи затухают под тенью.
blend("south",-1150,80,(x,y)=>Math.min((y-112)/84,(380-x)/110))
blend("spur",-80,120,(x,y)=>Math.min((x-30)/220,(y-155)/115,(1170-x)/190))
blend("north",160,-1420,(x,y)=>Math.min((x-490)/145,(-y-520)/130))
blend("east",290,-700,(x,y)=>Math.min((x-650)/130,(280-y)/90))
blend("approach",-810,705,(x,y)=>Math.min((y-729)/125,(x+735)/82,(418-x)/168))
const feet=[[1283,-1085],[425,-907],[1467,-256],[2622,-457],[2099,304],[731,1068],[-526,621],[-582,-1140]]
const straw=read("thresholds-ink.rgb")
const litter=read("litter-ink.rgb")
const flow=[[19,25],[8,37],[-20,4],[-16,-30],[-30,-17],[-23,-24],[-6,-27],[7,12]]
for(let n=0;n<feet.length;n++){
  const x=feet[n][0]+flow[n][0],y=feet[n][1]+flow[n][1]
  const u=(n%4)*384+192,v=(n>>2)*512+256
  for(let j=-102;j<=102;j++)for(let i=-135;i<=135;i++){
    let p=3*((2048+y+j)*base.w+x+1920+i)
    const q=3*((v+Math.round(j*1.35))*1536+u+Math.round(i*1.28))
    const r=Math.hypot(i/129,j/95)
    const t=clamp((1-r)*3.1+(straw[q]-60)*.002)
    if(!t)continue
    for(let c=0;c<3;c++){
      const dx=Math.round(i*(1.3+.16*(n%3))+j*.28),dy=Math.round(j*1.76-i*(n%2?.28:-.24))
      const q2=3*((v+dy+(n<4?45:-26))*1536+u+dx)
      const strength=clamp((litter[q2]-66)/55)*clamp((146-Math.abs(dx))*.05)*(.45+.09*(n%4))
      let color=straw[q+c]*(.83+clamp((straw[q]-69)/37)*.53)
      color=color*(1-strength)+litter[q2+c]*strength
      base.data[p+c]=Math.round(base.data[p+c]*(1-t)+Math.min(255,color)*t)
    }
  }
}
save('plaza',crop(base,0,768,3840,2560))
save('land_east',crop(base,3456,0,2688,4096))
save('land_north',crop(base,0,0,3840,1024))
save('land_south',crop(base,0,3072,3840,1024))
// Лист слева над мельницей и верхний ряд с четвертью перекрытия.
const bank=sheet(3072,2560,read("bank.rgb"))
const middle=join(cell(-3,-2),cell(-2,-2),true,384)
const left=join(middle,crop(bank,0,0,2688,256),false,256,true)
const low=join(left,crop(base,0,0,1792,1024),true,384,true)
let row=cell(-3,-3)
for(let i=-2;i<=0;i++)row=join(row,cell(i,-3),true,384)
const land=join(crop(row,0,0,4096,1024),low,false,256,true)
save("land_horst",land)
