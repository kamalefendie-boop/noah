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
// Влажные и сухие места задают лишь крупные изменения тона.
// Несколько проходов усреднения убирают весь штрих нижнего разрешения.
const wash=fs.readFileSync(path.join(dir,'damp-ink.rgb'))
if(wash.length!==w*h*3)throw Error("Размер заливки")
let broad=Float32Array.from({length:w*h},(_,p)=>wash[3*p])
function blur(input,rows,n,stride,step,radius){
  const output=new Float32Array(input.length)
  for(let y=0;y<rows;y++){
    const at=i=>input[y*stride+Math.min(n-1,Math.max(0,i))*step]
    let sum=0
    for(let i=-radius;i<=radius;i++)sum+=at(i)
    for(let x=0;x<n;x++){
      output[y*stride+x*step]=sum/(2*radius+1)
      sum+=at(x+radius+1)-at(x-radius)
    }
  }
  return output
}
for(let r of [9,11,13])broad=blur(blur(broad,h,w,w,1,r),w,h,1,w,r)
const mix=(a,b,t)=>a+(b-a)*t
for(let y=0;y<H;y++)for(let x=0;x<W;x++){
  const u=Math.max(0,(x+.5)*w/W-.5),v=Math.max(0,(y+.5)*h/H-.5)
  const i=Math.min(w-2,Math.floor(u)),j=Math.min(h-2,Math.floor(v))
  const q=w*j+i,p=3*(W*y+x)
  const shade=mix(mix(broad[q],broad[q+1],u-i),mix(broad[q+w],broad[q+w+1],u-i),v-j)
  const wet=Math.max(-1,Math.min(1,(69-shade)/48))
  const light=1.02-.26*wet
  // Для оливы берём только уже окрашенную художником короткую траву.
  const olive=Math.max(0,Math.min(1,(2*land[p+1]-land[p]-land[p+2]-2)/12))
  land[p]=clip(Math.round(land[p]*(light-.14*olive)))
  land[p+1]=clip(Math.round(land[p+1]*(light+.10+.07*olive)))
  land[p+2]=clip(Math.round(land[p+2]*(light+.19+.04*wet)))
}
// Две росписи поперёк стыка у стойки и щепы. По обе стороны выбираем
// шов с минимальной разницей, сохраняя отпечатки ног и края травы.
for(const id of [0,1]){
  const panel=fs.readFileSync(path.join(dir,'west'+id+'-ink.rgb'))
  const X=384,Y=id*768
  const cut=start=>pathOf(X+start,Y,true,land,panel.subarray(3*start),W,w,h,260)
  const left=cut(220), right=cut(940)
  for(let y=0;y<h;y++){
    const a=220+left[y], b=940+right[y]
    const edge=Math.min(1,(h-y-1)/100,id?y/130:1)
    for(let x=a;x<b;x++){
      const t=edge*Math.min(1,(x-a)/18,(b-x)/18)
      const p=3*(y*w+x), q=3*((Y+y)*W+X+x)
      for(let c=0;c<3;c++)land[q+c]=Math.round(mix(land[q+c],panel[p+c],t))
    }
  }
}
// Сохраняем палитру согласованной земли и приглушаем зелень до оливы.
for(let p=0;p<land.length;p+=3){
  const r=land[p],g=land[p+1],b=land[p+2]
  const green=Math.max(0,Math.min(1,(g-r+8)/24))
  land[p]=clip(Math.round(.91*r-4+green*g*.17))
  land[p+1]=clip(Math.round(.85*g-2-green*g*.04))
  land[p+2]=clip(Math.round(.85*b-1))
}
fs.writeFileSync(path.join(dir,'plaza.rgb'),land)
