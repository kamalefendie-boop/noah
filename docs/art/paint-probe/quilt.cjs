// Монтаж земли из трёх рисунков по натурным кадрам игрового пола.
// node docs/art/paint-probe/quilt.cjs ../east399/raw
const fs = require('node:fs'), path = require('node:path')
const dir = process.argv[2]
const read = name => fs.readFileSync(path.join(dir,name+'.rgb'))
const mud=read('floor22-ink'), short=read('short'), bank=read('floor24-ink')
const w=1536,h=1024,W=7296,H=4864,land=Buffer.alloc(W*H*3),tile=Buffer.alloc(w*h*3)
const clamp=x=>Math.max(0,Math.min(1,x))
const mix=(a,b,t)=>a+(b-a)*t
const items=require('../../../scenes/levels/camp/camp_layout.json').items
const marks=items.filter(o=>/^(cart_[123]|cheval_[12])$/.test(o.id)).map(o=>({
  x:o.world[0],z:o.world[1],c:Math.cos(o.rot_deg*Math.PI/180),s:Math.sin(o.rot_deg*Math.PI/180),
  spike:o.id.startsWith('cheval'), pivot:o.id==='cart_3' ? .13*Math.sin(3) : -.63
}))
// Случайные фрагменты без отражений. Ближние и дальние полосы не меняют масштаб.
let state=399
const random=limit=>Math.floor(((state=Math.imul(state,1664525)+1013904223>>>0)/4294967296)*limit)
const A=3200
function patches(src,x0,y0,width,height,side,overlap){
  const canvas=Buffer.alloc(3*A*A),piece=Buffer.alloc(3*side*side)
  for(let y=0;y<A-overlap;y+=side-overlap)for(let x=0;x<A-overlap;x+=side-overlap){
    let sx=x0+random(width-side+1),sy=y0+random(height-side+1)
    for(let j=0;j<side;j++){
      let p=3*((sy+j)*w+sx)
      src.copy(piece,j*side*3,p,p+3*side)
    }
    const cw=Math.min(A-x,side),ch=Math.min(A-y,side)
    let v=x&&pathOf(x,y,true,canvas,piece,A,side,ch,overlap)
    let u=y&&pathOf(x,y,false,canvas,piece,A,side,cw,overlap)
    for(let j=0;j<ch;j++)for(let i=0;i<cw;i++){
      if((x&&i<v[j])||(y&&j<u[i]))continue
      let p=(j*side+i)*3,q=((y+j)*A+x+i)*3
      for(let k=0;k<3;k++)canvas[q+k]=piece[p+k]
    }
  }
  return canvas
}
const soil=patches(mud,0,0,w,h,480,94)
const turf=patches(short,0,420,w,604,370,75)
const grit=patches(bank,0,240,158,135,128,29)
function paint(i,j,X,Y){
  const raw=read('floor'+i+j),seed=i*17+j*73
  // Веса с шага 16 пикселей, чтобы не копировать пряди исходной травы.
  const cells=new Float32Array(97*65*3)
  for(let y=0;y<h;y+=16)for(let x=0;x<w;x+=16){
    let r=0,g=0,b=0
    for(let a=0;a<16;a+=2)for(let d=0;d<16;d+=2){
      let p=3*((y+a)*w+x+d)
      r+=raw[p]/64;g+=raw[p+1]/64;b+=raw[p+2]/64
    }
    let t=3*(y/16*97+x/16)
    cells[t]=clamp((17-r+g)/7)*clamp((g-b-19)/7)
    cells[t+1]=Math.max(clamp((r-80)/16),clamp((16-g+b)/9))
    cells[t+2]=clamp((r-g-21)/5)
  }
  for(let y=0;y<h;y++)for(let x=0;x<w;x++){
    const a=Math.min(95,(x+8)>>4),b=Math.min(63,(y+8)>>4), m=(b*97+a)*3
    const u=a===95?0:(x+8)%16/16,v=b===63?0:(y+8)%16/16
    const weight=k=>mix(mix(cells[m+k],cells[m+k+3],u),mix(cells[m+k+291],cells[m+k+294],u),v)
    const U=x+X-3648,V=y+Y-2432
    const wx=94+U/226.27417+V/173.3351,wz=91-U/226.27417+V/173.3351
    const p=(y*w+x)*3
    const r=3*((y+(seed*79)%(A-h))*A+x+(seed*157)%(A-w))
    const s=3*((y+(seed*37)%(A-h))*A+x+(seed*291)%(A-w))
    const beach=r
    const fleck=(turf[s]-76)/85
    let bare=0,gain=1
    if(wx>93&&wx<102)for(const o of marks){
      let dz=wz-o.z,dx=wx-o.x
      if(Math.abs(dz)>3.8||Math.abs(dx)>3.5)continue
      if(o.spike){
        bare=Math.max(bare,clamp(2-Math.hypot(dx/.49,dz/1.1)+fleck*.37))
        continue
      }
      const along=dx*o.c+dz*o.s,across=dz*o.c-dx*o.s
      let span=clamp((3.35-Math.abs(along))*.92)
      let track=Math.abs(Math.abs(across+.032*Math.sin(along*4)+fleck*.031)-.79)
      bare=Math.max(bare,span*clamp(1.8-Math.abs(across)+fleck*.26))
      gain*=1+span*(.18*clamp(1-Math.abs(track-.091)*29)-.44*clamp(1.5-track*18))
      for(let side=-1;side<=1;side+=2){
        const d=Math.min(Math.hypot(along+1.22,across-side*.79),
          Math.hypot(along-1.22-side*.79*Math.sin(o.pivot),across-side*.79*Math.cos(o.pivot)))
        gain*=1-.52*clamp(1.36-d*5+fleck*.33)
        bare=Math.max(bare,clamp(1.75-d*3))
      }
    }
    const grass=clamp(weight(0)+fleck*.17)*(1-bare)
    const dry=weight(2)*(1-bare), sand=weight(1)
    for(let c=0;c<3;c++){
      let stubble=turf[s+c]*[.84,.985,.73][c]
      let dirt=mix(soil[r+c]*1.16,turf[s+c],.13+dry*.64)
      tile[p+c]=Math.min(255,gain*mix(mix(dirt,stubble,grass),grit[beach+c],sand))
    }
  }
}
// Путь минимальной суммы квадратов отклонений RGB по полосе перекрытия.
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
for(let j=0;j<6;j++)for(let i=0;i<6;i++){
  const X=i*1152,Y=j*768
  paint(i,j,X,Y)
  let shift=[0,0,0],count=0
  for(let y=0;y<h;y+=4)for(let x=0;x<w;x+=4)if((i&&x<384)||(j&&y<256)){
    count++
    for(let c=0;c<3;c++)shift[c]+=land[((Y+y)*W+X+x)*3+c]-tile[(y*w+x)*3+c]
  }
  if(count)for(let p=0;p<tile.length;p++)tile[p]=Math.min(255,Math.max(0,tile[p]+Math.round(shift[p%3]/count)))
  const left=i&&pathOf(X,Y,true),top=j&&pathOf(X,Y,false)
  if(i===3&&j===3)console.log('Контроль стыка',X+left[512],Y+512)
  for(let y=0;y<h;y++)for(let x=0;x<w;x++){
    let f=clamp(.5+Math.min(i?x-left[y]:10,j?y-top[x]:10)/6)
    let q=((Y+y)*W+X+x)*3,p=(y*w+x)*3
    for(let c=0;c<3;c++)land[q+c]=mix(land[q+c],tile[p+c],f)
  }
}
fs.writeFileSync(path.join(dir,'land.rgb'),land)
