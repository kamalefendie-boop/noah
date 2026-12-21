const fs=require('node:fs'),path=require('node:path')
const dir=process.argv[2]
const read=k=>fs.readFileSync(path.join(dir,k+'.rgb'))
const w=1536,h=1024, {mask,compare}=require('../squad/cloth.cjs')(w,h)
const frame=read('tree'),paint=read('oak4'),rope=read('tree-ink')
compare('oak4 исходник',frame,paint,w,h)
// Привязываем концы сколов. Для плавного перехода затухание идёт по эллипсу.
const pins=[
  [551,104,70,62,-16,-14],[574,157,49,65,-10,0],[591,211,51,73,-12,0],[610,273,66,73,-6,0],
  [413,301,37,35,-2,2],[772,329,50,43,0,-6],
  [592,516,60,48,-18,0],[578,542,42,37,-3,0],
  [507,601,48,62,-8,-8],[500,649,48,68,-7,0],
  [526,713,61,73,-12,0],[531,748,53,45,-6,0],[543,824,54,49,-7,0],[468,805,23,17,-2,0],
]
const art=Buffer.alloc(paint.length)
for(let y=0;y<h;y++)for(let x=0;x<w;x++){
  let u=x,v=y
  for(const [cx,cy,rx,ry,dx,dy] of pins){
    let t=Math.max(0,1-Math.hypot((x-cx)/rx,(y-cy)/ry))
    t=t*t*(3-2*t)
    u+=t*dx;v+=t*dy
  }
  const i=Math.floor(u),j=Math.floor(v),a=u-i,b=v-j
  for(let c=0;c<3;c++){
    const p=3*(j*w+i)+c
    const l=paint[p]*(1-a)+paint[p+3]*a
    const r=paint[p+3*w]*(1-a)+paint[p+3*w+3]*a
    art[3*(y*w+x)+c]=(a||b)?Math.round(l*(1-b)+r*b):paint[p]
  }
}
const [m,a,d]=compare("oak4",frame,art,w,h)
const check=Buffer.from(art)
for(let p=0;p<m.length;p++){
  const edge=m[p]&&(!m[p+1]||!m[p-1]||!m[p+w]||!m[p-w])
  if(edge)check.set([40,254,232],3*p)
  if(!m[p]||edge||!a[p]||art[3*p]<art[3*p+1])art.set([19,12,8],3*p)
}
fs.writeFileSync(path.join(dir,'oak.check'),check)
if(d>36)process.exit(1)
// Верёвка оставлена из предыдущего атласа. Область старой фигуры не нужна.
const binding=mask(rope)
for(let y=395;y<639;y++)for(let x=1127;x<1185;x++){
  const src=Math.min(y,587)*w+x
  if(binding[src])rope.copy(art,3*(y*w+x),3*src,3*src+3)
}
fs.writeFileSync(path.join(dir,'tree.out'),art)
