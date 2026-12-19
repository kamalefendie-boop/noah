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
// Влажные и сухие участки нарисованы по всему собранному полю.
// Общая заливка меняет только тон, основной штрих остаётся в 160 пикселях на метр.
const wash=fs.readFileSync(path.join(dir,'damp-ink.rgb'))
if(wash.length!==w*h*3)throw Error("Размер заливки")
// Подавляем мелкий штрих заливки, чтобы он не дублировал штрих квадратов.
const broad=Buffer.from(wash)
for(let y=2;y<h-2;y++)for(let x=2;x<w-2;x++){
  let sum=0
  for(let j=-2;j<=2;j++)for(let i=-2;i<=2;i++)sum+=wash[3*((y+j)*w+x+i)]
  const p=3*(y*w+x)
  broad[p]=Math.round(.32*wash[p]+.68*sum/25)
}
const mix=(a,b,t)=>a+(b-a)*t
for(let y=0;y<H;y++)for(let x=0;x<W;x++){
  const u=Math.max(0,(x+.5)*w/W-.5),v=Math.max(0,(y+.5)*h/H-.5)
  const i=Math.min(w-2,Math.floor(u)),j=Math.min(h-2,Math.floor(v))
  const q=3*(w*j+i),p=3*(W*y+x)
  const shade=mix(mix(broad[q],broad[q+3],u-i),mix(broad[q+3*w],broad[q+3*w+3],u-i),v-j)
  const wet=Math.max(-1,Math.min(1,(69-shade)/56))
  const contrast=Math.max(.22,Math.min(1,(107-land[p])/38))
  const light=1.00-.84*wet*contrast
  land[p]=clip(Math.round(land[p]*light))
  land[p+1]=clip(Math.round(land[p+1]*(light+.04+.07*wet)))
  land[p+2]=clip(Math.round(land[p+2]*(light+.09+.05*wet)))
}
fs.writeFileSync(path.join(dir,'plaza.rgb'),land)
