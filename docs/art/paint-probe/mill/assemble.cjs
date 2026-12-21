const fs=require("node:fs"),path=require("node:path")
const dir=process.argv[2]
const read=k=>fs.readFileSync(path.join(dir,k+".rgb"))
const write=(k,b,ext=".out")=>fs.writeFileSync(path.join(dir,k+ext),b)
const clip=x=>Math.round(Math.max(0,Math.min(255,x)))
const w=1536,h=1024
function mask(buf){
  const out=new Uint8Array(buf.length/3)
  for(let i=0,p=0;i<out.length;i++,p+=3){
    const r=buf[p],g=buf[p+1],b=buf[p+2]
    out[i]=+(g-r<8||g-r>32||Math.abs(g-151)>22||Math.abs(b-146)>24)
  }
  return out
}
function compare(k,base,art,W,H){
  const m=mask(base),a=mask(art),near=[]
  for(let y=-20;y<=20;y++)for(let x=-20;x<=20;x++)if(x*x+y*y<=400)near.push([x*x+y*y,x,y])
  near.sort((a,b)=>a[0]-b[0])
  let max=0,out=0,inside=0,xm=0,ym=0
  for(let p=0;p<m.length;p++){
    if(m[p]===a[p])continue
    let x=p%W,y=(p/W)|0,other=m[p]?a:m
    let d=near.find(([,dx,dy])=>x+dx>=0&&x+dx<W&&y+dy>=0&&y+dy<H&&other[p+dy*W+dx])?.[0]??441
    if(d>max){max=d;xm=x;ym=y}
    if(d>36){if(m[p])inside++;else out++}
  }
  console.log(k,Math.sqrt(max).toFixed(2),xm,ym,'вне допуска +',out,'-',inside)
  return [m,a,max]
}

const pathOf=require("./seam.cjs")
const blend=(a,b,t)=>clip(a+(b-a)*Math.max(0,Math.min(1,t)))
function plate(k,W=w,H=h){
  const base=read(k),ink=read(k+"-ink")
  if(k==="mill_drive"){
    const burr=read("burr-ink")
    for(let y=680;y<940;y++)burr.copy(ink,(y*W+1190)*3,(y*W+1190)*3,(y*W+1480)*3)
  }
  if(base.length!==W*H*3||ink.length!==base.length)throw Error(k+" размер")
  const [m,a,d]=compare(k,base,ink,W,H)
  if(d>36)throw Error("Проверить рисунок "+k)
  const debug=Buffer.from(ink)
  for(let i=0;i<m.length;i++){
    const x=i%W,y=(i/W)|0
    const edge=m[i]&&((x&&!m[i-1])||(x<W-1&&!m[i+1])||(y&&!m[i-W])||(y<H-1&&!m[i+W]))
    if(edge)debug.set([40,254,232],3*i)
    // Убираем бирюзовый фон, в том числе из мипов вдоль узких частей.
    if(!m[i]||!a[i]||edge||ink[3*i]<ink[3*i+1])ink.set([32,21,14],3*i)
  }
  write(k,debug,'.check')
  return ink
}
// Поправка по цвету на перекрытии. Чёрный контур при этом остаётся чёрным.
function match(A,B,X,Y,W,V,n,m){
  let sum=[0,0,0],count=0
  for(let y=0;y<m;y++)for(let x=0;x<n;x++){
    let p=((Y+y)*W+X+x)*3,q=(y*V+x)*3
    if(A[p]<38||B[q]<38)continue
    for(let i=0;i<3;i++)sum[i]+=Math.max(-20,Math.min(20,A[p+i]-B[q+i]))
    count++
  }
  if(count<100)return
  sum=sum.map(x=>Math.max(-8,Math.min(8,x/count)))
  for(let p=0;p<B.length;p+=3){
    const t=Math.min(1,Math.max(0,(B[p]-34)/30))
    for(let i=0;i<3;i++)B[p+i]=clip(B[p+i]+sum[i]*t)
  }
}
function join(kind){
  const ground=kind==='bank',dx=ground?1152:1344,W=dx+w,H=2560
  const all=Buffer.alloc(3*W*H)
  for(let j=0;j<3;j++){
    const sample=i=>ground?read(kind+i+j+'-ink'):plate(kind+i+j)
    const A=sample(0),B=sample(1)
    match(A,B,dx,0,w,w,w-dx,h)
    const v=pathOf(dx,0,true,A,B,w,w,h,w-dx)
    const row=Buffer.alloc(3*W*h)
    for(let y=0;y<h;y++){
      A.copy(row,y*W*3,y*w*3,(y+1)*w*3)
      for(let x=0;x<w;x++){
        const p=(y*W+dx+x)*3,q=(y*w+x)*3
        for(let i=0;i<3;i++)row[p+i]=blend(row[p+i],B[q+i],.5+(x-v[y])/10)
      }
    }
    const Y=j*768
    if(j){
      match(all,row,0,Y,W,W,W,256)
      const u=pathOf(0,Y,false,all,row,W,W,W,256)
      for(let y=0;y<256;y++)for(let x=0;x<W;x++){
        let p=((Y+y)*W+x)*3,q=(y*W+x)*3
        for(let i=0;i<3;i++)row[q+i]=blend(all[p+i],row[q+i],.5+(y-u[x])/10)
      }
    }
    row.copy(all,Y*W*3)
  }
  if(ground){
    const edge=read("edge"),X=W-384
    const seam=pathOf(X,0,true,all,edge,W,384,H,384)
    for(let y=0;y<H;y++)for(let x=0;x<384;x++){
      const p=((y*W)+X+x)*3,q=(y*384+x)*3
      for(let c=0;c<3;c++)all[p+c]=blend(all[p+c],edge[q+c],.5+(x-seam[y])/30)
    }
  }
  if(!ground)return write('mill_'+kind,all)
  write("unpatched",all,".rgb")
  // Продлеваем полосу перекрытия на 384 пикселя, чтобы затоптанный
  // участок вокруг котла целиком лежал на листе берега.
  if(process.argv.includes("--guide"))return
  const final=Buffer.alloc(3072*H*3),plaza=read('plaza'),floor=read('cookfloor-ink')
  for(let y=0;y<H;y++){
    all.copy(final,y*3072*3,y*W*3,(y+1)*W*3)
    plaza.copy(final,(y*3072+W)*3,(y*768+384)*3,(y+1)*768*3)
  }
  for(let y=0;y<h;y++)for(let x=0;x<w;x++){
    let p=((y+1152)*3072+1536+x)*3,q=(y*w+x)*3
    let edge=Math.min(x,w-1-x,y,h-1-y)
    let t=Math.max(0,Math.min(1,(edge-22)/148))
    t=t*t*(3-2*t)
    for(let i=0;i<3;i++)final[p+i]=blend(final[p+i],floor[q+i]*.84,t)
  }
  write('bank',final)
}
for(const k of ['kitchen_shell','kitchen_inside'])write(k,plate(k,1728,1152))
write('mill_drive',plate('mill_drive'))
for(const k of ['shell','inside','bank'])join(k)
