/* fast.c: what paint.py would be slow at: noise, cells, scratches, dents, the unwrap filled in, and the margins. gcc -O3 -fopenmp -shared -fPIC */
#include <math.h>
#include <stdint.h>
#include <stdlib.h>
#include <string.h>
#define OMP _Pragma("omp parallel for num_threads(2) schedule(static)")
static inline uint32_t H(int32_t x,int32_t y,int32_t z,uint32_t s){uint32_t h=s*0x9E3779B1u+0x7F4A7C15u;h^=(uint32_t)x*0x85EBCA77u;h=(h<<13)|(h>>19);h*=0xC2B2AE3Du;h^=(uint32_t)y*0x27D4EB2Fu;h=(h<<15)|(h>>17);h*=0x165667B1u;h^=(uint32_t)z*0x9E3779B1u;h^=h>>15;h*=0x85EBCA77u;h^=h>>13;h*=0xC2B2AE3Du;h^=h>>16;return h;}
static inline float G(uint32_t h,float x,float y,float z){h&=15;float u=h<8?x:y,v=h<4?y:(h==12||h==14?x:z);return((h&1)?-u:u)+((h&2)?-v:v);}
static inline float F(float t){return t*t*t*(t*(t*6-15)+10);}
static inline float L(float a,float b,float t){return a+(b-a)*t;}
static float pn(float x,float y,float z,uint32_t s){int X=(int)floorf(x),Y=(int)floorf(y),Z=(int)floorf(z);x-=X;y-=Y;z-=Z;float u=F(x),v=F(y),w=F(z);
 return L(L(L(G(H(X,Y,Z,s),x,y,z),G(H(X+1,Y,Z,s),x-1,y,z),u),L(G(H(X,Y+1,Z,s),x,y-1,z),G(H(X+1,Y+1,Z,s),x-1,y-1,z),u),v),L(L(G(H(X,Y,Z+1,s),x,y,z-1),G(H(X+1,Y,Z+1,s),x-1,y,z-1),u),L(G(H(X,Y+1,Z+1,s),x,y-1,z-1),G(H(X+1,Y+1,Z+1,s),x-1,y-1,z-1),u),v),w);}
void fbm(const float*p,int n,int oct,float lac,float gain,uint32_t seed,float*out){OMP
 for(int i=0;i<n;i++){float a=1,s=0,k=0,f=1;for(int o=0;o<oct;o++){s+=a*pn(p[3*i]*f+17.3f*o,p[3*i+1]*f+5.1f*o,p[3*i+2]*f-9.7f*o,seed+o*101);k+=a*a;a*=gain;f*=lac;}out[i]=s/sqrtf(k)*1.6f;}}
void cells(const float*p,int n,uint32_t seed,float jit,float*f1,float*f2,float*id){OMP
 for(int i=0;i<n;i++){float x=p[3*i],y=p[3*i+1],z=p[3*i+2];int X=(int)floorf(x),Y=(int)floorf(y),Z=(int)floorf(z);float a=1e9,b=1e9;uint32_t k=0;
  for(int c=-1;c<2;c++)for(int d=-1;d<2;d++)for(int e=-1;e<2;e++){uint32_t h=H(X+c,Y+d,Z+e,seed);float u=X+c+.5f+jit*(((h&1023)/1023.f)-.5f)-x,v=Y+d+.5f+jit*((((h>>10)&1023)/1023.f)-.5f)-y,w=Z+e+.5f+jit*((((h>>20)&1023)/1023.f)-.5f)-z;float r=u*u+v*v+w*w;if(r<a){b=a;a=r;k=h;}else if(r<b)b=r;}
  f1[i]=sqrtf(a);f2[i]=sqrtf(b);id[i]=(H((int)(k&0xffff),(int)(k>>16),7,seed)&0xffff)/65535.f;}}
/* S: x0 y0 z0 x1 y1 z1 width depth bow | cut = how deep, who = which one */
void strokes(const float*P,const float*N,int n,const float*S,int m,float*cut,int*who){OMP
 for(int i=0;i<n;i++){float best=0;int w=-1;const float*p=P+3*i,*q=N+3*i;for(int j=0;j<m;j++){const float*s=S+9*j;float dx=s[3]-s[0],dy=s[4]-s[1],dz=s[5]-s[2];float l2=dx*dx+dy*dy+dz*dz;float mx=p[0]-(s[0]+s[3])*.5f,my=p[1]-(s[1]+s[4])*.5f,mz=p[2]-(s[2]+s[5])*.5f;float r=sqrtf(l2)*.5f+.03f;if(mx*mx+my*my+mz*mz>r*r)continue;
   float ax=p[0]-s[0],ay=p[1]-s[1],az=p[2]-s[2];float t=(ax*dx+ay*dy+az*dz)/l2;if(t<=0||t>=1)continue;float nn=mx*q[0]+my*q[1]+mz*q[2];if(fabsf(nn)>.055f)continue;
   float ex=q[1]*dz-q[2]*dy,ey=q[2]*dx-q[0]*dz,ez=q[0]*dy-q[1]*dx;float el=sqrtf(ex*ex+ey*ey+ez*ez)+1e-9f;float d=fabsf((ax*ex+ay*ey+az*ez)/el-s[8]*4*t*(1-t));float ta=4*t*(1-t);ta=sqrtf(sqrtf(ta));float wd=s[6]*ta;if(d>=wd)continue;float c=s[7]*ta*(1-(d/wd)*(d/wd));if(c>best){best=c;w=j;}}
  cut[i]=best;who[i]=w;}}
/* D: x y z, long axis x y z, radius, stretch, depth | out: how far down; rim: 0..1 near the edge */
void dents(const float*P,const float*N,int n,const float*D,int m,float*out,float*rim){OMP
 for(int i=0;i<n;i++){float s=0,e=0;const float*p=P+3*i,*q=N+3*i;for(int j=0;j<m;j++){const float*d=D+9*j;float x=p[0]-d[0],y=p[1]-d[1],z=p[2]-d[2];float R=d[6]*d[7]*1.5f;if(x*x+y*y+z*z>R*R)continue;float nn=x*q[0]+y*q[1]+z*q[2];if(fabsf(nn)>.04f)continue;x-=nn*q[0];y-=nn*q[1];z-=nn*q[2];float a=x*d[3]+y*d[4]+z*d[5];float b2=x*x+y*y+z*z-a*a;float r=sqrtf(a*a/(d[7]*d[7])+(b2>0?b2:0))/d[6];if(r<1){float c=1-r*r;s+=d[8]*c*c;}if(r>.7f&&r<1.35f){float k=1-fabsf(r-1)/.33f;if(k>e)e=k;}}out[i]=s;rim[i]=e;}}
/* fill the unwrap. tri: per triangle 3 x (P3 N3 M2 U2). img: H x W x 14 = P N M T B */
void raster(const float*t,const int*pid,int nt,int W,int Hh,float*img,int*id){for(int k=0;k<nt;k++){const float*a=t+30*k,*b=a+10,*c=a+20;float ux=a[8]*W-.5f,uy=a[9]*Hh-.5f,vx=b[8]*W-.5f,vy=b[9]*Hh-.5f,wx=c[8]*W-.5f,wy=c[9]*Hh-.5f;float det=(vx-ux)*(wy-uy)-(wx-ux)*(vy-uy);if(fabsf(det)<1e-9f)continue;
  float T[3],B[3];for(int i=0;i<3;i++){float e=b[i]-a[i],f=c[i]-a[i];T[i]=(e*(wy-uy)-f*(vy-uy))/det;B[i]=(f*(vx-ux)-e*(wx-ux))/det;}
  int x0=(int)floorf(fminf(ux,fminf(vx,wx)))-1,x1=(int)ceilf(fmaxf(ux,fmaxf(vx,wx)))+1,y0=(int)floorf(fminf(uy,fminf(vy,wy)))-1,y1=(int)ceilf(fmaxf(uy,fmaxf(vy,wy)))+1;if(x0<0)x0=0;if(y0<0)y0=0;if(x1>W-1)x1=W-1;if(y1>Hh-1)y1=Hh-1;
  float l1=hypotf(vx-ux,vy-uy),l2=hypotf(wx-vx,wy-vy),l3=hypotf(ux-wx,uy-wy),ad=fabsf(det);float e1=.55f*l2/ad,e2=.55f*l3/ad,e3=.55f*l1/ad;
  for(int y=y0;y<=y1;y++)for(int x=x0;x<=x1;x++){float s=((x-ux)*(wy-uy)-(wx-ux)*(y-uy))/det,r=((vx-ux)*(y-uy)-(x-ux)*(vy-uy))/det,q=1-s-r;int in=(q>=-1e-6f&&s>=-1e-6f&&r>=-1e-6f);if(!in&&!(q>-e1&&s>-e2&&r>-e3))continue;int o=y*W+x;if(id[o]>0&&!(in&&id[o]>=1048576))continue;id[o]=pid[k]+(in?0:1048576);float*g=img+14*o;for(int i=0;i<8;i++)g[i]=q*a[i]+s*b[i]+r*c[i];for(int i=0;i<3;i++){g[8+i]=T[i];g[11+i]=B[i];}}}
 for(int i=0;i<W*Hh;i++)if(id[i]>=1048576)id[i]-=1048576;}
void dilate(float*img,int ch,uint8_t*mask,int W,int Hh,int it){uint8_t*m2=malloc(W*Hh);for(int k=0;k<it;k++){memcpy(m2,mask,W*Hh);for(int y=0;y<Hh;y++)for(int x=0;x<W;x++){int o=y*W+x;if(mask[o])continue;int c=0;float s[8]={0};for(int j=-1;j<2;j++)for(int i=-1;i<2;i++){int X=x+i,Y=y+j;if(X<0||Y<0||X>=W||Y>=Hh)continue;int q=Y*W+X;if(!mask[q])continue;c++;for(int h=0;h<ch;h++)s[h]+=img[q*ch+h];}if(c){for(int h=0;h<ch;h++)img[o*ch+h]=s[h]/c;m2[o]=1;}}memcpy(mask,m2,W*Hh);}free(m2);}
/* how far (a, b) is from a closed line of k points; minus inside */
void outline(const float*p,int n,const float*l,int k,float*out){OMP
 for(int i=0;i<n;i++){float x=p[2*i],y=p[2*i+1],b=1e9;int in=0;for(int j=0;j<k;j++){int h=(j+1)%k;float ax=l[2*j],ay=l[2*j+1],bx=l[2*h],by=l[2*h+1];float dx=bx-ax,dy=by-ay;float t=((x-ax)*dx+(y-ay)*dy)/(dx*dx+dy*dy+1e-12f);t=t<0?0:t>1?1:t;float ex=x-ax-t*dx,ey=y-ay-t*dy;float d=ex*ex+ey*ey;if(d<b)b=d;if((ay>y)!=(by>y)&&x<(bx-ax)*(y-ay)/(by-ay)+ax)in=!in;}out[i]=in?-sqrtf(b):sqrtf(b);}}

/* packing by true shape. mask: cells within r of the triangles (2 x 3 numbers each, in cells) */
static inline float sg(float px,float py,float ax,float ay,float bx,float by){float dx=bx-ax,dy=by-ay,l=dx*dx+dy*dy,t=l>0?((px-ax)*dx+(py-ay)*dy)/l:0;t=t<0?0:t>1?1:t;dx=px-ax-t*dx;dy=py-ay-t*dy;return dx*dx+dy*dy;}
void mask(const float*t,int nt,float r,int w,int h,int words,uint64_t*out){memset(out,0,(size_t)words*h*8);for(int k=0;k<nt;k++){const float*a=t+6*k;float x0=fminf(a[0],fminf(a[2],a[4]))-r,x1=fmaxf(a[0],fmaxf(a[2],a[4]))+r,y0=fminf(a[1],fminf(a[3],a[5]))-r,y1=fmaxf(a[1],fmaxf(a[3],a[5]))+r;int i0=x0<0?0:(int)x0,i1=x1>w-1?w-1:(int)x1,j0=y0<0?0:(int)y0,j1=y1>h-1?h-1:(int)y1;
  float d=(a[2]-a[0])*(a[5]-a[1])-(a[4]-a[0])*(a[3]-a[1]);for(int j=j0;j<=j1;j++)for(int i=i0;i<=i1;i++){float x=i+.5f,y=j+.5f;float s=((x-a[0])*(a[5]-a[1])-(a[4]-a[0])*(y-a[1]))/(fabsf(d)>1e-12f?d:1e-12f),q=((a[2]-a[0])*(y-a[1])-(x-a[0])*(a[3]-a[1]))/(fabsf(d)>1e-12f?d:1e-12f);
   int in=s>=0&&q>=0&&s+q<=1;if(!in){float e=sg(x,y,a[0],a[1],a[2],a[3]),f=sg(x,y,a[2],a[3],a[4],a[5]),g=sg(x,y,a[4],a[5],a[0],a[1]);in=fminf(e,fminf(f,g))<r*r;}if(in)out[(size_t)j*words+(i>>6)]|=1ull<<(i&63);}}}
/* the lowest, then leftmost place for a mask among what is taken (ow words a row, one to spare). 0: there is none below `top` */
int place(const uint64_t*m,int mw,int mh,int mo,const uint64_t*occ,int W,int H,int ow,int top,int*bx,int*by){if(top>H)top=H;for(int y=0;y+mh<=top;y++)for(int x=0;x+mw<=W;x++){int s=x&63,o=x>>6,ok=1;for(int r=0;r<mh&&ok;r++){const uint64_t*a=m+(size_t)r*mo,*b=occ+(size_t)(y+r)*ow+o;uint64_t c=0;for(int i=0;i<mo;i++){uint64_t v=(a[i]<<s)|c;c=s?a[i]>>(64-s):0;if(v&b[i]){ok=0;break;}}if(ok&&c&&(c&b[mo]))ok=0;}if(ok){*bx=x;*by=y;return 1;}}return 0;}
void take(const uint64_t*m,int mh,int mo,uint64_t*occ,int ow,int x,int y){int s=x&63,o=x>>6;for(int r=0;r<mh;r++){const uint64_t*a=m+(size_t)r*mo;uint64_t*b=occ+(size_t)(y+r)*ow+o,c=0;for(int i=0;i<mo;i++){b[i]|=(a[i]<<s)|c;c=s?a[i]>>(64-s):0;}if(c)b[mo]|=c;}}
