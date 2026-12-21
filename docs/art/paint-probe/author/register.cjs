// Регистрация краёв по ближайшим контурам без обрезки по целевой маске.
// На каждом шаге смещения усредняются на сетке. Цвет переносится один раз.
const fs=require('node:fs'),path=require('node:path')
const dir=process.argv[2]
const read=k=>fs.readFileSync(path.join(dir,k+'.rgb'))
const save=(name,data)=>fs.writeFileSync(path.join(dir,name),data)
const clip=(a,b,x)=>Math.min(b,Math.max(a,x))
const sizes={roof:[2880,2560],kitchen:[1728,1152],horst:[1536,1536],sivy:[1536,1024],room:[1536,1024]}
function brown(art,w,h){
  // Старая роспись снята на тёмной подложке. Тёмные внутренние штрихи
  // оставляем внутри объекта, отделяем только связный с краем фон.
  const a=new Uint8Array(w*h).fill(1),stack=[0]
  a[0]=0
  while(stack.length){
    const p=stack.pop()
    for(const q of [p-1,p+1,p-w,p+w]){
      if(!a[q])continue
      const i=3*q
      if(Math.abs(art[i]-28)<9&&Math.abs(art[i+1]-18)<9&&Math.abs(art[i+2]-12)<8){
        a[q]=0;stack.push(q)
      }
    }
  }
  return a
}
// Узкие внутренние просветы стропил прорезаны в 3D и не входят во внешний контур.
function envelope(m){
  const outside=new Uint8Array(m.length),stack=[0]
  while(stack.length){
    const p=stack.pop()
    for(const q of [p-1,p+1,p-2880,p+2880])if(m[q]===0&&!outside[q]){
      outside[q]=1;stack.push(q)
    }
  }
  return outside.map(x=>1-x)
}
function boundary(m,w){
  const edge=[]
  for(let p=0;p<m.length;p++)if(m[p]&&(!m[p+1]||!m[p-1]||!m[p-w]||!m[p+w]))edge.push(p)
  return edge
}
function distance(edge,w,n){
  const q=new Int32Array(n).fill(-1),d=new Uint16Array(n).fill(65535)
  for(const p of edge){q[p]=p;d[p]=0}
  function relax(p,b,c){if(d[b]+c<d[p]){d[p]=d[b]+c;q[p]=q[b]}}
  for(let p=0;p<n;p++){
    relax(p,p-1,5);relax(p,p-w,5);relax(p,p-w-1,7);relax(p,p-w+1,7)
  }
  for(let p=n-1;p>=0;p--){
    relax(p,p+1,5);relax(p,p+w,5);relax(p,p+w+1,7);relax(p,p+w-1,7)
  }
  return q
}
function sample(f,p,w,u,v){
  return (f[p]*(1-u)+f[p+1]*u)*(1-v)+(f[p+w]*(1-u)+f[p+w+1]*u)*v
}
function register(k,w,h){
  const {mask,compare}=require('../squad/cloth.cjs')(w,h)
  const base=read(k),art=read(k+'-ink'),dark=k==='roof'||k==='kitchen'
  const raw=mask(base),m=k==='roof'?envelope(raw):raw,a=dark?brown(art,w,h):mask(art),n=w*h
  if(k==='roof')for(let p=0;p<n;p++)if(m[p]&&!raw[p])base[3*p+1]=0
  const dx=new Float32Array(n),dy=new Float32Array(n)
  const be=boundary(m,w),nearest=distance(be,w,n),current=new Uint8Array(n)
  function project(){
    for(let p=0;p<n;p++){
      const x=p%w+Math.round(dx[p]),y=(p/w|0)+Math.round(dy[p])
      current[p]=a[y*w+x]||0
    }
  }
  if(k==='horst'){
    // Угол сундука, верхний обруч и нижняя кромка ящика.
    for(let y=935;y<1450;y++)for(let x=650;x<1390;x++){
      const p=y*w+x
      const tie=(u,v,r,t)=>Math.exp(-((x-u)**2/r**2+(y-v)**2/t**2))
      dy[p]=46*tie(882,1227,76,108)+51*tie(1152,1128,78,99)
      dx[p]=-11*tie(853,1272,120,128)
    }
  }
  // Дальний край кровли сохранил обломанные стропила исходной геометрии.
  if(k==='roof'){
    const axis=p=>Math.round(p%w+.76*(p/w|0))
    const depth=p=>(p/w|0)-.76*(p%w)
    const profile=b=>{
      const curve=new Float32Array(w+h).fill(5000)
      for(const p of boundary(b,w))curve[axis(p)]=Math.min(curve[axis(p)],depth(p))
      for(let i=1100;i<3950;i++)if(curve[i]>0)curve[i]=curve[i-1]
      return curve
    }
    const A=profile(a),B=profile(m)
    for(let p=0;p<n;p++){
      const i=axis(p)
      if(i<1230||i>3840)continue
      const scale=clip(0,1,(i-1230)/60)*clip(0,1,(3840-i)/50)
      const off=clip(-100,100,A[i]-B[i])*scale*clip(0,1,1-Math.abs(depth(p)-B[i])/240)/1.5776
      dx[p]=-.76*off;dy[p]=off
    }
  }
  for(const step of [36,26,20,16,13,10,8,7,6,5,4,4,3,3,2]){
    project()
    const ae=boundary(current,w),near=distance(ae,w,n)
    const stride=Math.ceil(w/step)+3,count=(Math.ceil(h/step)+3)*stride
    const sx=new Float32Array(count),sy=new Float32Array(count),num=new Float32Array(count)
    function add(p,b,sign){
      const x=p%w,y=p/w|0,du=(b%w-x)*sign,dv=((b/w|0)-y)*sign
      const len=Math.hypot(du,dv),weight=Math.min(1,step*1.35/(len+.01))
      const i=x/step|0,j=y/step|0
      for(let yy=j;yy<=j+2;yy++)for(let xx=i;xx<=i+2;xx++){
        const s=yy*stride+xx,r=(xx-1-x/step)**2+(yy-1-y/step)**2,t=Math.exp(-1.3*r)
        sx[s]+=du*t*weight;sy[s]+=dv*t*weight;num[s]+=t
      }
    }
    for(const p of be)add(p,near[p],1)
    for(const p of ae)add(p,nearest[p],-1)
    for(let j=0;j<count;j++){
      const wt=.91/(num[j]+.1)
      sx[j]*=wt;sy[j]*=wt
    }
    for(let p=0;p<n;p++){
      const u=p%w/step+1,v=(p/w|0)/step+1
      const g=(v|0)*stride+(u|0)
      if(!num[g]&&!num[g+1]&&!num[g+stride]&&!num[g+stride+1])continue
      dx[p]+=sample(sx,g,stride,u%1,v%1)
      dy[p]+=sample(sy,g,stride,u%1,v%1)
    }
  }
  if(k==='roof'){
    // В просветах между концами дранки один луч может пересечь край
    // ската трижды. Привязываем поперечные срезы по нормали досок.
    const outside=distance(boundary(a,w),w,n)
    for(let pass=0;pass<3;pass++)for(let y=20;y<1350;y++)for(let x=1220;x<2820;x++){
      const p=y*w+x,b=nearest[p]
      const dist=Math.hypot(x-b%w,y-(b/w|0))
      if(dist>48)continue
      const u=Math.round(x+dx[p]),v=Math.round(y+dy[p]),s=v*w+u
      const q=outside[s],da=Math.hypot(u-q%w,v-(q/w|0))
      const weight=clip(0,1,(48-dist)/35)*(pass===0?1:clip(0,1,(26-dist)/13))
      const off=clip(-65,65,(a[s]?da:-da)-(m[p]?dist:-dist))*weight
      dx[p]+=.606*off
      dy[p]-=.796*off
    }
  }
  project()
  const check=Buffer.alloc(3*n),paint=dark?read(k+'-old'):Buffer.alloc(3*n)
  const fore=[70,45,20],bg=[132,151,146]
  const test=Buffer.alloc(n*3)
  for(let p=0;p<n;p++){
    test.set(current[p]?fore:bg,p*3)
    const u=clip(0,w-1.0001,p%w+dx[p]),v=clip(0,h-1.0001,(p/w|0)+dy[p]),i=((v|0)*w+(u|0))*3
    for(let c=0;c<3;c++){
      const j=i+c,l=art[j]*(1-u%1)+art[j+3]*(u%1),r=art[j+3*w]*(1-u%1)+art[j+3*w+3]*(u%1)
      check[3*p+c]=Math.round(l*(1-v%1)+r*(v%1))
    }
    if(dark&&(!raw[p]||base[p*3]<188))continue
    // Сохраняем выступающие концы настоящих стропил за последним рядом
    // дранки. Стык под свесом, тёмный торец доски и полоса тени под ним.
    if(k==='roof' && p%w>1020){
      const x=p%w,y=p/w|0
      const t=y-.764*x+735-2.2*Math.sin(x*.067)-1.4*Math.cos(x*.139)
      // До первой открытой балки новый ряд доходит до самого края.
      // Дальше он обрывается вдоль волокон последней дощечки.
      const endBoard=x+.84*t-1742
      // На рваном краю один и тот же ряд пересекает несколько выступов.
      // У самого свеса берём волокна чуть глубже на доске без изгиба.
      if(x>1190 && t<0 && endBoard<=0 && current[p]){
        const edge=nearest[p],dist=Math.hypot(x-edge%w,y-(edge/w|0))
        const weight=clip(0,1,(x-1190)/160)*clip(0,1,-t/45)
        const inset=Math.round(Math.max(0,-t)*.24)
        const ink=.28+.72*clip(0,1,dist/10)
        for(let c=0;c<3;c++){
          const j=3*p+c
          paint[j]=Math.round((1-weight)*check[j]+weight*ink*art[j+3*w*inset])
        }
        continue
      }
      const fade=clip(0,1,endBoard/7)
      if(t<90 && fade>0){
        const end=clip(0,1,(t+4)/6),shade=1-.78*Math.exp(-Math.abs(t+5)/13)
        const joint=1-.68*Math.exp(-Math.abs(endBoard-5)/6)*clip(0,1,(24-t)/24)
        for(let c=0;c<3;c++){
          const j=3*p+c,under=paint[j]*shade,above=check[j]*(.97-.80*Math.exp(-Math.abs(t-3)/3)+.17*Math.exp(-Math.abs(t-10)/3))
          paint[j]=Math.round(clip(0,255,(1-fade)*check[j]+fade*((1-end)*under+end*above)*joint))
        }
        continue
      }
    }
    if(!current[p]||!m[p]||(!dark&&check[3*p]<check[3*p+1]))paint.set([27,17,11],3*p)
    else for(let c=0;c<3;c++)paint[3*p+c]=check[3*p+c]
  }
  const [,,d]=compare(k,base,test,w,h)
  for(const p of be)check.set([40,254,232],3*p)
  save(k+'.check',check)
  if(d>36){process.exitCode=1;return}
  save(k+'.out',paint)
}
for(const [k,[w,h]] of Object.entries(sizes))if(process.argv.length===3||process.argv.includes(k))register(k,w,h)
if(fs.existsSync(path.join(dir,'verge-ink.rgb')))save('verge.out',read('verge-ink'))
