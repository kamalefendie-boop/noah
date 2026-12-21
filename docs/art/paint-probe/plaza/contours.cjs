// Наложение масок на рисунок до обрезки, отдельно для каждой детали.
const fs=require("node:fs"), path=require("node:path")
const dir=process.argv[2],w=1536,h=1024
const read=k=>fs.readFileSync(path.join(dir,k+".rgb"))
const write=(k,data)=>fs.writeFileSync(path.join(dir,k+".rgba"),data)
function mask(buf){
  let out=new Uint8Array(w*h)
  for(let p=0;p<w*h;p++){
    let r=buf[3*p],g=buf[3*p+1],b=buf[3*p+2]
    // Серое железо отличается от зелёного фона даже при близкой яркости.
    out[p]=+(g-r<9||g-r>30||Math.abs(g-151)>19||Math.abs(b-146)>20)
  }
  return out
}
const parts=[
  [['Северная колода',0,0,1000,325],['Очаг',300,325,730,700],['Правая колода',730,325,1030,860],['Левая колода',0,600,300,890],['Левая опора',300,700,730,890],['Вертел',1030,0,w,h]],
  [['Стойка',0,0,890,h],['Дрова',890,0,w,h]]
]
const near=[]
for(let i=-12;i<=12;i++)for(let j=-12;j<=12;j++)if(i*i+j*j<=144)near.push([i*i+j*j,i+j*w])
near.sort((a,b)=>a[0]-b[0])
for(let sheet=0;sheet<2;sheet++){
  const id="props"+sheet,base=read(id),source=read(id+"b-ink"),m=mask(base)
  // После перерисовки совмещаем целые группы до проверки, без изменения масштаба.
  // Стойка (+1,+2), поленница (0,+2), обе в свободных полях атласа.
  let ink=Buffer.from(source)
  // Оба очага целиком, большой на два пикселя вниз, малый на один.
  if(sheet===0)for(let y=325;y<700;y++){
    source.copy(ink,3*(y*w+310),3*((y-2)*w+310),3*((y-2)*w+730))
    source.copy(ink,3*(y*w+1030),3*((y-1)*w+1030),3*y*w)
  }
  if(sheet===1)for(let y=2;y<h;y++){
    source.copy(ink,3*(y*w+1),3*((y-2)*w),3*((y-2)*w+889))
    source.copy(ink,3*(y*w+890),3*((y-2)*w+890),3*((y-1)*w))
  }
  const a=mask(ink)
  const result=Buffer.alloc(w*h*4),check=Buffer.alloc(w*h*4)
  for(let p=0;p<w*h;p++){
    const edge=m[p]&&(!m[p-1]||!m[p+1]||!m[p-w]||!m[p+w])
    for(let c=0;c<3;c++){
      check[4*p+c]=edge?[12,240,225][c]:ink[3*p+c]
      if(m[p])result[4*p+c]=edge||!a[p]?[29,19,11][c]:ink[3*p+c]
    }
    check[4*p+3]=255
    result[4*p+3]=m[p]*255
  }
  for(let [name,x0,y0,x1,y1] of parts[sheet]){
    let out=0,inside=0,max=0,xm=0,ym=0
    for(let y=y0;y<y1;y++)for(let x=x0;x<x1;x++){
      let p=x+y*w
      if(m[p]===a[p])continue
      const other=m[p]?a:m
      let d=near.find(pair=>other[p+pair[1]])?.[0]??169
      if(d>max){max=d;xm=x;ym=y}
      if(d>36){
        if(m[p])inside++;else out++
        check.set([255,0,0,255],p*4)
      }
    }
    console.log(name,Math.sqrt(max).toFixed(2),xm,ym,"снаружи",out,"внутри",inside)
  }
  for(let p=0;p<a.length;p++){
    if(a[p]===m[p])continue
    const other=m[p]?a:m
    if(!near.some(([d,offset])=>d<=36&&other[p+offset]))throw Error("Вне допуска "+p)
  }
  write("plate"+sheet,result)
  write("check"+sheet,check)
}
