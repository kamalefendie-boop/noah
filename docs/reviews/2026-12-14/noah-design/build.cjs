const fs=require('fs'),src=fs.readFileSync('layout.htm','utf8'),A={};
new Function(src.split('<script>')[1].split('</script>')[0])
for(const key of fs.readdirSync('art'))A[key.slice(0,-4)]='art/'+key
for(const key of ['1152_target','test_click','test_sneak','1152_fight','1920_turn','1152_options','test_journal','1152_cards'])A[key]='../frames/'+key+'.png'
fs.writeFileSync('proof.html',src.replace('__IMAGES__',()=>JSON.stringify(A)))
for(const k of Object.keys(A))A[k]='data:image/png;base64,'+fs.readFileSync(A[k]).toString('base64')
fs.writeFileSync('Noah-UI.html',src.replace('__IMAGES__',()=>JSON.stringify(A)))
