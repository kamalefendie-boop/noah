// Девять самостоятельных рисунков. На каждом стыке уточняем цвет по общей
// полосе и ищем линию минимальной суммы квадратов разницы RGB.
const fs=require("node:fs"),path=require("node:path")
const dir=process.argv[2],w=1536,h=1024,W=3840,H=2560
const land=Buffer.alloc(3*W*H)
const clip=x=>Math.max(0,Math.min(255,x))
let tile
function pathOf(X,Y,vertical,land2=land,tile2=tile,stride=W,pitch=w,N=vertical?h:w,n=vertical?384:256){
  let prev=new Float64Array(n),next=new Float64Array(n)
  const back=new Int16Array(n*N),out=new Int16Array(N)
  for(let k=0;k<N;k++){
    for(let d=0;d<n;d++){
      let x=vertical?d:k,y=vertical?k:d,p=(y*pitch+x)*3,q=((y+Y)*stride+x+X)*3
      let b=d
      if(d&&prev[d-1]<prev[b])b=d-1
      if(d<n-1&&prev[d+1]<prev[b])b=d+1
      back[k*n+d]=b
      next[d]=prev[b]+(d<5||d>=n-5?1e8:0)
      for(let c=0;c<3;c++)next[d]+=(tile2[p+c]-land2[q+c])**2
    }
    ;[prev,next]=[next,prev]
  }
  let d=prev.indexOf(Math.min(...prev))
  for(let k=N-1;k>=0;k--){out[k]=d;d=back[k*n+d]}
  return out
}

for(const [i,j] of [[1,1],[0,1],[2,1],[1,0],[1,2],[0,0],[2,0],[0,2],[2,2]]){
  const X=i*1152,Y=j*768
  tile=fs.readFileSync(path.join(dir,'soil'+i+j+'-ink.rgb'))
  if(tile.length!==3*w*h)throw Error('Размер кадра')
  // Уже лежащие полосы приводим к левой и верхней стороне только в системе индексов.
  const index=(x,y)=>[(j===0?h-1-y:y),(i===0?w-1-x:x)]
  const local=Buffer.alloc(tile.length),old=Buffer.alloc(tile.length)
  let delta=[0,0,0],n=0
  for(let y=0;y<h;y++)for(let x=0;x<w;x++){
    const [v,u]=index(x,y),p=3*(y*w+x),q=3*((Y+v)*W+X+u),s=3*(v*w+u)
    for(let c=0;c<3;c++){old[p+c]=land[q+c];local[p+c]=tile[s+c]}
    if((i!==1&&x<384)||(j!==1&&y<256)){
      for(let c=0;c<3;c++)delta[c]+=Math.max(-22,Math.min(22,old[p+c]-local[p+c]))
      n++
    }
  }
  delta=delta.map(x=>n?Math.round(x/n):0)
  for(let p=0;p<local.length;p++)local[p]=clip(local[p]+delta[p%3])
  const left=i!==1&&pathOf(0,0,true,old,local,w,w)
  const top=j!==1&&pathOf(0,0,false,old,local,w,w)
  if(left||top)console.log(i,j,delta,left&&index(left[512],512)[1]+X,top&&index(768,top[768])[0]+Y)
  for(let y=0;y<h;y++)for(let x=0;x<w;x++){
    let k=Math.min(left?x-left[y]:10,top?y-top[x]:10)
    if(k<=-5)continue
    const f=Math.min(1,.5+k/10),[v,u]=index(x,y),p=3*(y*w+x),q=3*((Y+v)*W+X+u)
    for(let c=0;c<3;c++)land[q+c]=Math.round(old[p+c]*(1-f)+local[p+c]*f)
  }
}
// Три дополнительные росписи поперёк обрывов колеи и троп.
// Для каждой полосы находим независимые линии входа и выхода.
for(const [id,X,Y] of [[0,0,256],[1,1344,256],[2,0,1280]]){
  const panel=fs.readFileSync(path.join(dir,'join'+id+'-ink.rgb'))
  const upper=pathOf(X,Y+170,false,land,panel.subarray(170*w*3),W,w,w,215)
  const lower=pathOf(X,Y+650,false,land,panel.subarray(650*w*3),W,w,w,190)
  const delta=[0,0,0]
  for(let x=0;x<w;x++)for(const y of [170+upper[x],650+lower[x]]){
    const p=(y*w+x)*3,q=((y+Y)*W+x+X)*3
    for(let c=0;c<3;c++)delta[c]+=Math.max(-16,Math.min(16,land[q+c]-panel[p+c]))/(2*w)
  }
  for(let x=0;x<w;x++)for(let y=170+upper[x];y<650+lower[x];y++){
    const p=(y*w+x)*3,q=((y+Y)*W+x+X)*3
    const f=Math.min(1,X?x/84:1,(w-1-x)/90,(y-170-upper[x])/12,(650+lower[x]-y)/12)
    for(let c=0;c<3;c++)land[q+c]=clip(Math.round(land[q+c]*(1-f)+(panel[p+c]+delta[c])*f))
  }
}
fs.writeFileSync(path.join(dir,'plaza.rgb'),land)
