#include <math.h>
#include <stdint.h>
// t: n*9 float; id: n int32; out[H*W] int32 (-1 empty)
void ras(const float*t,const int32_t*id,long n,float lo,float hi,float res,int W,int H,int32_t*out){
 float st=res*.8f;
 for(long i=0;i<n;i++){const float*a=t+9*i,*b=a+3,*c=a+6;
  float ymin=fminf(a[1],fminf(b[1],c[1])),ymax=fmaxf(a[1],fmaxf(b[1],c[1])); if(ymax<lo||ymin>hi)continue;
  float e=0;for(int k=0;k<3;k++){}
  float l1=sqrtf(powf(b[0]-a[0],2)+powf(b[1]-a[1],2)+powf(b[2]-a[2],2)),l2=sqrtf(powf(c[0]-a[0],2)+powf(c[1]-a[1],2)+powf(c[2]-a[2],2)),l3=sqrtf(powf(c[0]-b[0],2)+powf(c[1]-b[1],2)+powf(c[2]-b[2],2));
  float m=fmaxf(l1,fmaxf(l2,l3)); int N=(int)ceilf(m/st)+1; if(N>2000)N=2000;
  for(int u=0;u<=N;u++)for(int v=0;v<=N-u;v++){float p=(float)u/N,q=(float)v/N; float y=a[1]+(b[1]-a[1])*p+(c[1]-a[1])*q; if(y<lo||y>hi)continue;
   int x=(int)floorf((a[0]+(b[0]-a[0])*p+(c[0]-a[0])*q)/res),z=(int)floorf((a[2]+(b[2]-a[2])*p+(c[2]-a[2])*q)/res); if(x<0||z<0||x>=W||z>=H)continue; out[z*W+x]=id[i];}
 }}
