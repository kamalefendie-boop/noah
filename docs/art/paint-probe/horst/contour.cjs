const fs=require("node:fs"),path=require("node:path")
const dir=process.argv[2]
const read=k=>fs.readFileSync(path.join(dir,k+".rgb"))
const write=(k,b,ext=".out")=>fs.writeFileSync(path.join(dir,k+ext),b)
const clip=x=>Math.round(Math.max(0,Math.min(255,x)))
const w=1536,h=1536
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

// Для совмещения всего рисунка ищем небольшой общий сдвиг.
// Расстояние проверяем до обрезки, в обе стороны, включая верёвки и колья.
function align(base,art){
  const before=mask(base),after=mask(art)
  const offsets=[]
  for(let i=-6;i<=6;i++)for(let j=-6;j<=6;j++)if(i*i+j*j<=36)offsets.push([i*i+j*j,j*w+i])
  offsets.sort((a,b)=>a[0]-b[0])
  const points=[]
  for(let p=0;p<before.length;p++)if(before[p]||after[p]){
    if(before[p]!=after[p]||before[p]!=before[p+1]||before[p]!=before[p+w]||before[p]!=before[p-1]||before[p]!=before[p-w])points.push(p)
  }
  const border=points.filter(p=>before[p]!=before[p+1]||before[p]!=before[p+w]||after[p]!=after[p+1]||after[p]!=after[p+w])
  const seen=new Set(points)
  for(const p of border)for(let y=-3;y<=3;y++)for(let x=-3;x<=3;x++){
    let q=p+w*y+x
    if(q>=0&&q<before.length&&!seen.has(q)){seen.add(q);points.push(q)}
  }
  let best=Infinity,dx=0,dy=0
  for(let j=-3;j<=3;j++)for(let i=-3;i<=3;i++){
    let loss=(i*i+j*j)*20000,s=j*w+i
    for(const p of points){
      let q=p+s
      if(before[p]===after[q])continue
      let inside=before[p],M=inside?after:before,k=inside?q:p
      let d=offsets.find(pair=>M[k+pair[1]])?.[0]
      loss+=d===undefined?1e9:d*d
      if(loss>=best)break
    }
    if(loss<best){best=loss;dx=i;dy=j}
  }
  if(!dx&&!dy)return art
  console.log("Сдвиг",dx,dy)
  const out=Buffer.from(art)
  for(let y=0;y<h;y++){
    let row=Math.max(0,Math.min(h-1,y+dy))
    art.copy(out,(y*w+Math.max(0,-dx))*3,(row*w+Math.max(0,dx))*3,((row+1)*w+Math.min(0,dx))*3)
  }
  return out
}

let failures=0
for(const name of fs.readdirSync(dir).filter(x=>/^(inside|outside)-ink.rgb/.test(x))){
  const k=name.split("-")[0],base=read(k),ink=align(base,read(k+"-ink"))
  // У навеса одни и те же две опоры в обоих состояниях. Ставим вариант
  // с листа среза до проверки силуэта. Оба листа уже в координатах камеры.
  if(k==="outside"){
    const posts=align(read("inside"),read("inside-ink"))
    for(const [x,y0,y1] of [[1217,1097,1344],[943,1228,1436]]){
      for(let y=y0;y<y1;y++){
        const start=3*(y*w+x-(y<1246&&x===943?9:18))
        posts.copy(ink,start,start,3*(y*w+x+18))
      }
    }
  }
  const [m,a,d]=compare(k,base,ink,w,h)
  const debug=Buffer.from(ink)
  for(let p=0;p<m.length;p++){
    let edge=m[p]&&(!m[p+1]||!m[p-1]||!m[p+w]||!m[p-w])
    if(edge)debug.set([40,254,232],3*p)
    if(!m[p]||edge||!a[p]||ink[3*p]<ink[3*p+1])ink.set([30,19,12],3*p)
  }
  write(k,debug,'.check')
  if(d>36){failures++;continue}
  write(k,ink)
}
if(failures)process.exitCode=1
