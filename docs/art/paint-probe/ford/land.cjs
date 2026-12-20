const fs=require("node:fs"),path=require("node:path")
const {cell,sheet,copy,crop,join}=require("../squad/land.cjs")
const dir=process.argv[2]
const read=k=>fs.readFileSync(path.join(dir,k+".rgb"))
const save=(k,A)=>fs.writeFileSync(path.join(dir,k+".out"),A.data)
const upper=sheet(6144,1792)
copy(upper,sheet(2688,1792,read("ford")),0,0)
copy(upper,sheet(3840,1792,read("road")),2304,0)
const bank=read("bank-ink")
for(let y=0;y<1024;y++)for(let x=0;x<1536;x++){
  let a=Math.min(1,Math.min(x,y,1535-x,1023-y)/106)
  a=a*a*(3-2*a)
  let p=((y+278)*6144+x+1880)*3,q=(y*1536+x)*3
  for(let c=0;c<3;c++)upper.data[p+c]=Math.round(upper.data[p+c]*(1-a)+bank[q+c]*a)
}
let row=cell(-1,5)
for(let i=0;i<=3;i++)row=join(row,cell(i,5),true,384)
const all=join(upper,row,false,256)
save("ford",crop(all,0,0,2688,2560))
save("road",crop(all,2304,0,3840,2560))
