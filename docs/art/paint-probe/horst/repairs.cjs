// Ремонтные вставки с нарисованного листа. Затрагивают только середину ткани.
const fs=require("node:fs"),path=require("node:path")
const dir=process.argv[2],read=k=>fs.readFileSync(path.join(dir,k))
const cloth=read("cloth-ink.rgb")
const centers=[[512,321],[624,309],[485,510],[575,264],[425,362],[630,382],[572,371]]
// x,y на уменьшенном до 512 листе, охват, скат сохраняется при входе.
const clean=[
 [[54,75,18],[105,103,14],[115,32,14,1]],
 [[210,44,18],[295,104,16,1],[308,61,15,1],[214,132,14]],
 [[399,104,21],[478,114,20]],
 [[37,269,16],[115,218,16,1],[139,292,11,1]],
 [],
 [[381,268,16],[430,193,15,1],[477,249,16,1]],
 [[66,441,17],[130,360,15,1],[138,427,10,1]]
]
// x,y, наклон по шву, кусок ткани, длина, ширина, дальний скат.
const sewn=[
 [[424,293,-.82,1,.61,.94],[602,368,-.80,0,.37,.67]],
 [],
 [[415,559,1.45,0,.64,1.2],[634,565,1.46,2,.47,.86]],
 [[429,303,-.68,2,.60,.82],[721,265,.56,1,.34,.65,1]],
 [],
 [[491,400,-.78,1,.47,.58]],
 [[507,416,-.69,0,.81,.9],[730,370,.55,2,.45,.83,1]]
]
const clamp=v=>Math.min(1,Math.max(0,v))
const ids=[1,2,3,4,5,7,8]
for(let n=0;n<ids.length;n++)for(const type of ["shell","room"]){
  const k=type+ids[n],room=type==="room",b=read("../squad/"+k+".out")
  function dab(x,y,u,v,a){
    const p=(Math.round(x)+1280*Math.round(y))*3,q=3*(Math.round(u)+1536*Math.round(v))
    if((b[p]===30&&b[p+1]===19&&b[p+2]===12)||a<=0)return
    for(let c=0;c<3;c++)b[p+c]=Math.round(b[p+c]*(1-a)+cloth[q+c]*a)
  }
  for(const [x,y,r,far] of clean[n]){
    if(room&&!far)continue
    let u=x*3,v=y*3
    let X=centers[n][0]-256+u%512,Y=centers[n][1]-256+v%512
    for(let j=-4*r;j<=4*r;j++)for(let i=-4*r;i<=4*r;i++)
      dab(X+i,Y+j,u+i,v+j,clamp((4*r-Math.hypot(i,j))/r))
  }
  for(const [x,y,angle,m,s,t,far] of sewn[n]){
    if(room&&!far)continue
    let co=Math.cos(angle),si=Math.sin(angle)
    for(let j=-126;j<=126;j++)for(let i=-126;i<=126;i++){
      const u=(i*co+j*si)/s,v=(j*co-i*si)/t
      const a=clamp((136-Math.abs(u))/19)*clamp((39-Math.abs(v))/13)
      if(a)dab(x+i,y+j,512*m+196+.78*u+.626*v,1348-.626*u+.78*v,a)
    }
  }
  // Налёт со стороны очага на третьей и сырая зелень на подоле пятой.
  if(!room&&(n===2||n===4))for(let y=0;y<1024;y++)for(let x=0;x<1280;x++){
    let p=3*(1280*y+x),w=b[p]
    if(w<=32||n===4&&(x<238||x>1050))continue
    let smoke=n===2
    let amount=smoke?clamp((770-x)/520)*clamp((y-310)/255):clamp((y-.4*x-367+Math.sin(x*.041)*27+Math.sin(x*.022)*19)/114)
    amount*=.88+.09*Math.sin(x*.119+y*.061)+.16*Math.sin(.63*x-.7*y)
    let tint=smoke?[.54,.56,.58]:[.64,.84,.54]
    for(let c=0;c<3;c++)b[p+c]=Math.round(b[p+c]*(1+(tint[c]-1)*amount))
  }
  if(!b.equals(read("../squad/"+k+".out")))fs.writeFileSync(path.join(dir,k+".out"),b)
}
