// Восемь участков вдоль открытого края. Общая полоса с западным соседом — 384 px.
const fs=require("node:fs"),path=require("node:path")
const {cell,sheet,crop,join}=require("../squad/land.cjs")
const dir=process.argv[2]
const read=k=>fs.readFileSync(path.join(dir,k+".rgb"))
const save=(k,A)=>fs.writeFileSync(path.join(dir,k+".out"),A.data)
let col=cell(4,-2)
for(let y=-1;y<=5;y++)col=join(col,cell(4,y),false,256)
const seam=join(sheet(384,6400,read("border")),col,true,384,true)
save("brush",crop(seam,0,0,1536,3328))
save("meadow",crop(seam,0,3072,1536,3328))
