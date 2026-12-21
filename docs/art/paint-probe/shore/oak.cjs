const fs=require('node:fs'),path=require('node:path')
const dir=process.argv[2]
const read=k=>fs.readFileSync(path.join(dir,k+'.rgb'))
const w=1536,h=1024, {mask,compare,align}=require('../squad/cloth.cjs')(w,h)
const frame=read('tree'),paint=read('oak2'),body=read('tree-ink')
for(let y=0;y<h;y++)body.copy(paint,3*(y*w+1096),3*(y*w+1096),3*(y+1)*w)
// Два узла после перерисовки толще каркаса. Регистрируем их по
// контрольным точкам коры. Сравнение полных силуэтов идёт до маски.
const registered=Buffer.from(paint)
for(const [cx,rx,points] of [
  [590,68,[[491,0],[505,-11],[514,-24],[521,-24],[530,-17],[540,-7],[549,0]]],
  [690,50,[[636,0],[650,6],[667,6],[680,0]]]
]){
  for(let i=1;i<points.length;i++){
    const [y0,u]=points[i-1],[y1,v]=points[i]
    for(let y=y0;y<y1;y++)for(let x=cx-rx;x<=cx+rx;x++){
      const t=Math.min(1,(rx-Math.abs(x-cx))/(rx-15))
      const q=x+(u+(v-u)*(y-y0)/(y1-y0))*t*t*(3-2*t)
      const j=Math.floor(q),a=q-j
      for(let c=0;c<3;c++){
        const k=3*(y*w+j)+c
        registered[3*(y*w+x)+c]=Math.round(paint[k]*(1-a)+paint[k+3]*a)
      }
    }
  }
}
const art=align(frame,registered)
const [m,a,d]=compare("oak",frame,art,w,h)
const check=Buffer.from(art)
for(let p=0;p<m.length;p++){
  const edge=m[p]&&(!m[p+1]||!m[p-1]||!m[p+w]||!m[p-w])
  if(edge)check.set([40,254,232],3*p)
  if(!m[p]||edge||!a[p]||art[3*p]<art[3*p+1])art.set([30,19,12],3*p)
}
fs.writeFileSync(path.join(dir,'oak.check'),check)
if(d>36)process.exit(1)
fs.writeFileSync(path.join(dir,'tree.out'),art)
