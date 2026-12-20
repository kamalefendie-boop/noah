// Сначала собираем полосы над и под площадью, потом примыкающий к ним восток.
// В общую часть каждого следующего листа попадает уже готовый край соседа.
const fs=require("node:fs"),path=require("node:path")
const seam=require("../mill/seam.cjs")
const dir=process.argv[2]
const read=k=>fs.readFileSync(path.join(dir,k+".rgb"))
const save=(k,A)=>fs.writeFileSync(path.join(dir,'land_'+k+".out"),A.data)
const sheet=(w,h,data=Buffer.alloc(w*h*3))=>{
  if(data.length!==w*h*3)throw Error('Размер '+w+' × '+h)
  return {w,h,data}
}
const cell=(i,j)=>sheet(1536,1024,read("land_"+i+"_"+j+"-ink"))
function copy(A,B,x,y){
  for(let row=0;row<B.h;row++)
    B.data.copy(A.data,3*(A.w*(row+y)+x),3*row*B.w,3*(row+1)*B.w)
}
function crop(A,x,y,w,h){
  const B=sheet(w,h)
  for(let row=0;row<h;row++)
    A.data.copy(B.data,3*row*w,3*((row+y)*A.w+x),3*((row+y)*A.w+x+w))
  return B
}
function join(A,B,vertical,n,keep=false){
  const x=vertical?A.w-n:0,y=vertical?0:A.h-n
  const C=sheet(x+B.w,y+B.h)
  copy(C,A,0,0)
  const N=vertical?A.h:A.w
  const delta=[0,0,0]
  if(!keep){
    for(let i=0;i<N;i++)for(let j=0;j<n;j++){
      const u=vertical?j:i,v=vertical?i:j
      const p=3*((v+y)*A.w+u+x),q=3*(v*B.w+u)
      for(let c=0;c<3;c++)delta[c]+=Math.max(-24,Math.min(24,A.data[p+c]-B.data[q+c]))
    }
    const gain=delta.map(a=>Math.max(.82,Math.min(1.17,1+a/(n*N*60))))
    for(let p=0;p<B.data.length;p++)B.data[p]=Math.min(255,Math.round(B.data[p]*gain[p%3]))
  }
  const route=seam(x,y,vertical,A.data,B.data,A.w,B.w,N,n)
  copy(C,B,x,y)
  for(let i=0;i<N;i++)for(let j=0;j<n;j++){
    const u=vertical?j:i,v=vertical?i:j
    const p=3*((v+y)*A.w+u+x),q=3*((v+y)*C.w+u+x)
    const t=Math.max(0,Math.min(1,.5+(j-route[i])/12))
    for(let c=0;c<3;c++)C.data[q+c]=Math.round(A.data[p+c]*(1-t)+C.data[q+c]*t)
  }
  return C
}
module.exports={sheet,crop,join,copy,cell}
if(require.main===module){
const plaza=sheet(3840,2560,read('plaza'))
const bank=sheet(3072,2560,read('bank'))
copy(plaza,crop(bank,2304,0,768,2560),0,0)
const row=j=>join(join(cell(-1,j),cell(0,j),true,384),cell(1,j),true,384)
const north=join(row(-2),crop(plaza,0,0,3840,256),false,256,true)
const south=join(crop(plaza,0,2304,3840,256),row(2),false,256,true)
save("north",north)
save("south",south)
const base=sheet(3840,4096)
copy(base,plaza,0,768)
copy(base,north,0,0)
copy(base,south,0,3072)
let east
for(let j=-2;j<=2;j++){
  const band=join(cell(2,j),cell(3,j),true,384)
  east=east?join(east,band,false,256):band
}
save('east',join(crop(base,3456,0,384,4096),east,true,384,true))


}
