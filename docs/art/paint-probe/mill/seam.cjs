// Динамический поиск шва минимальной разницы на полосе перекрытия.
module.exports=function pathOf(X,Y,vertical,land2,tile2,stride,pitch,N,n){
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
