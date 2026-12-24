#include <math.h>
#include <string.h>
#include <stdlib.h>
typedef float f;
/* depth and barycentrics of triangles, seen through a matrix (3x4 rows: x, y, depth). persp: divide by depth */
void raster(const f*V,const int*F,int nf,const f*M,int persp,int W,int H,f sx,f sy,int cull,f*Z,int*T,f*B){
 for(int i=0;i<W*H;i++){Z[i]=1e30f;T[i]=-1;}
 for(int t=0;t<nf;t++){f p[3][3];int bad=0;for(int k=0;k<3;k++){const f*v=V+3*F[3*t+k];for(int r=0;r<3;r++)p[k][r]=M[4*r]*v[0]+M[4*r+1]*v[1]+M[4*r+2]*v[2]+M[4*r+3];if(persp){if(p[k][2]<.05f)bad=1;else{p[k][0]/=p[k][2];p[k][1]/=p[k][2];}}p[k][0]=W*.5f+p[k][0]*sx;p[k][1]=H*.5f-p[k][1]*sy;}
  if(bad)continue;f d=(p[1][0]-p[0][0])*(p[2][1]-p[0][1])-(p[2][0]-p[0][0])*(p[1][1]-p[0][1]);if(fabsf(d)<1e-9f)continue;if(cull&&d>0)continue; /* seen from behind */
  int x0=floorf(fminf(p[0][0],fminf(p[1][0],p[2][0]))),x1=ceilf(fmaxf(p[0][0],fmaxf(p[1][0],p[2][0])));int y0=floorf(fminf(p[0][1],fminf(p[1][1],p[2][1]))),y1=ceilf(fmaxf(p[0][1],fmaxf(p[1][1],p[2][1])));if(x0<0)x0=0;if(y0<0)y0=0;if(x1>W)x1=W;if(y1>H)y1=H;
  for(int y=y0;y<y1;y++)for(int x=x0;x<x1;x++){f X=x+.5f,Y=y+.5f;f b=((X-p[0][0])*(p[2][1]-p[0][1])-(p[2][0]-p[0][0])*(Y-p[0][1]))/d,c=((p[1][0]-p[0][0])*(Y-p[0][1])-(X-p[0][0])*(p[1][1]-p[0][1]))/d,a=1-b-c;if(a<0||b<0||c<0)continue;f z;if(persp){f w=a/p[0][2]+b/p[1][2]+c/p[2][2];z=1/w;b=b/p[1][2]*z;c=c/p[2][2]*z;a=1-b-c;}else z=a*p[0][2]+b*p[1][2]+c*p[2][2];int i=y*W+x;if(z<Z[i]){Z[i]=z;T[i]=t;B[2*i]=b;B[2*i+1]=c;}}}}
