/* ray.c: the slow half of make_coats.py: triangles drawn into the unwrap, soft shadow, sharp edges, noise, scratches, stamps. */
#include <math.h>
#include <stdint.h>
#include <stdlib.h>
#include <string.h>
#define OMP _Pragma("omp parallel for num_threads(2) schedule(dynamic,512)")
typedef struct{float lo[3],hi[3];int a,b;}Node; /* b>0: leaf of b triangles from a; b==0: children a, a+1 */
static Node*nd;static int nn,*ix;static float*T;static int nt;
static float cmin(float a,float b){return a<b?a:b;}static float cmax(float a,float b){return a>b?a:b;}
static float*key;static int cmpk(const void*a,const void*b){float x=key[*(const int*)a],y=key[*(const int*)b];return x<y?-1:x>y;}
static void split(int n,int s,int c){Node*q=nd+n;for(int k=0;k<3;k++){q->lo[k]=1e9;q->hi[k]=-1e9;}
 for(int i=s;i<s+c;i++)for(int v=0;v<3;v++)for(int k=0;k<3;k++){float f=T[ix[i]*9+v*3+k];q->lo[k]=cmin(q->lo[k],f);q->hi[k]=cmax(q->hi[k],f);}
 if(c<=4){q->a=s;q->b=c;return;}int ax=0;float w=0;for(int k=0;k<3;k++)if(q->hi[k]-q->lo[k]>w){w=q->hi[k]-q->lo[k];ax=k;}
 for(int i=s;i<s+c;i++){float*t=T+ix[i]*9;key[ix[i]]=t[ax]+t[3+ax]+t[6+ax];}qsort(ix+s,c,sizeof(int),cmpk);int l=nn;nn+=2;q->a=l;q->b=0;split(l,s,c/2);split(l+1,s+c/2,c-c/2);}
void build(const float*tri,int n){free(nd);free(ix);free(T);free(key);T=malloc(n*36);memcpy(T,tri,n*36);nt=n;ix=malloc(n*4);key=malloc(n*4);for(int i=0;i<n;i++)ix[i]=i;nd=malloc(sizeof(Node)*(2*n+2));nn=1;split(0,0,n);}
/* nearest hit, far = how far; back: 1 when met from behind */
static int cast(const float*o,const float*d,float*far,int any,float*nrm){float inv[3];for(int k=0;k<3;k++)inv[k]=1/(fabsf(d[k])<1e-9f?1e-9f:d[k]);int st[64],sp=0,hit=-1;st[sp++]=0;
 while(sp){Node*q=nd+st[--sp];float t0=0,t1=*far;for(int k=0;k<3;k++){float a=(q->lo[k]-o[k])*inv[k],b=(q->hi[k]-o[k])*inv[k];if(a>b){float c=a;a=b;b=c;}t0=cmax(t0,a);t1=cmin(t1,b);}if(t0>t1)continue;
  if(!q->b){st[sp++]=q->a;st[sp++]=q->a+1;continue;}
  for(int i=q->a;i<q->a+q->b;i++){const float*t=T+ix[i]*9;float e[3],f[3],p[3],s[3],r[3];for(int k=0;k<3;k++){e[k]=t[3+k]-t[k];f[k]=t[6+k]-t[k];s[k]=o[k]-t[k];}
   p[0]=d[1]*f[2]-d[2]*f[1];p[1]=d[2]*f[0]-d[0]*f[2];p[2]=d[0]*f[1]-d[1]*f[0];float det=e[0]*p[0]+e[1]*p[1]+e[2]*p[2];if(fabsf(det)<1e-12f)continue;det=1/det;float u=(s[0]*p[0]+s[1]*p[1]+s[2]*p[2])*det;if(u<0||u>1)continue;
   r[0]=s[1]*e[2]-s[2]*e[1];r[1]=s[2]*e[0]-s[0]*e[2];r[2]=s[0]*e[1]-s[1]*e[0];float v=(d[0]*r[0]+d[1]*r[1]+d[2]*r[2])*det;if(v<0||u+v>1)continue;float w=(f[0]*r[0]+f[1]*r[1]+f[2]*r[2])*det;if(w<=0||w>=*far)continue;
   *far=w;hit=ix[i];if(any)return hit;}}
 if(hit>=0&&nrm){const float*t=T+hit*9;float e[3],f[3];for(int k=0;k<3;k++){e[k]=t[3+k]-t[k];f[k]=t[6+k]-t[k];}nrm[0]=e[1]*f[2]-e[2]*f[1];nrm[1]=e[2]*f[0]-e[0]*f[2];nrm[2]=e[0]*f[1]-e[1]*f[0];float l=sqrtf(nrm[0]*nrm[0]+nrm[1]*nrm[1]+nrm[2]*nrm[2])+1e-20f;for(int k=0;k<3;k++)nrm[k]/=l;}
 return hit;}
/* the open sky over a point, 0..1. The same directions for every point: no grain in it. */
void sky(const float*P,const float*N,int n,const float*D,int m,float reach,float*out){OMP
 for(int i=0;i<n;i++){float s=0,a=0,o[3];const float*q=N+3*i;for(int k=0;k<3;k++)o[k]=P[3*i+k]+q[k]*.004f;for(int j=0;j<m;j++){const float*d=D+3*j;float c=q[0]*d[0]+q[1]*d[1]+q[2]*d[2];if(c<=.03f)continue;a+=c;float t=reach;if(cast(o,d,&t,0,0)<0)s+=c;else s+=c*(t/reach)*(t/reach)*.9f;}out[i]=a>0?s/a:0;}}
/* how far it is to a sharp edge that sticks out (reach when there is none) */
void edge(const float*P,const float*N,int n,float deep,float reach,int m,float*out){OMP
 for(int i=0;i<n;i++){const float*q=N+3*i;float u[3],v[3],o[3];float l;if(fabsf(q[1])<.9f){u[0]=q[2];u[1]=0;u[2]=-q[0];}else{u[0]=0;u[1]=-q[2];u[2]=q[1];}l=1/sqrtf(u[0]*u[0]+u[1]*u[1]+u[2]*u[2]);for(int k=0;k<3;k++)u[k]*=l;v[0]=q[1]*u[2]-q[2]*u[1];v[1]=q[2]*u[0]-q[0]*u[2];v[2]=q[0]*u[1]-q[1]*u[0];
  for(int k=0;k<3;k++)o[k]=P[3*i+k]-q[k]*deep;float best=reach;for(int j=0;j<m;j++){float a=6.2831853f*j/m,ca=cosf(a),sa=sinf(a),d[3],h[3],nr[3];for(int k=0;k<3;k++)d[k]=u[k]*ca+v[k]*sa;float t=best;if(cast(o,d,&t,0,nr)<0)continue;if(nr[0]*d[0]+nr[1]*d[1]+nr[2]*d[2]<=0)continue;if(nr[0]*q[0]+nr[1]*q[1]+nr[2]*q[2]>.8f)continue;
    for(int k=0;k<3;k++)h[k]=o[k]+d[k]*(t+.002f);float t2=.05f;if(cast(h,nr,&t2,1,0)>=0)continue;best=t;}
  out[i]=best;}}
/* tri: 3 x (P3 N3 U2); img W x H x 9 = P N G; id = piece, -1 = nothing. more: how many texels were drawn by two faces that are far apart */
int raster(const float*t,const int*pid,int nt_,int W,int H,float*img,int*id){int twice=0;for(int k=0;k<nt_;k++){const float*a=t+24*k,*b=a+8,*c=a+16;float ux=a[6]*W-.5f,uy=a[7]*H-.5f,vx=b[6]*W-.5f,vy=b[7]*H-.5f,wx=c[6]*W-.5f,wy=c[7]*H-.5f;float det=(vx-ux)*(wy-uy)-(wx-ux)*(vy-uy);if(fabsf(det)<1e-9f)continue;
  float e[3],f[3],g[3];for(int i=0;i<3;i++){e[i]=b[i]-a[i];f[i]=c[i]-a[i];}g[0]=e[1]*f[2]-e[2]*f[1];g[1]=e[2]*f[0]-e[0]*f[2];g[2]=e[0]*f[1]-e[1]*f[0];float l=1/(sqrtf(g[0]*g[0]+g[1]*g[1]+g[2]*g[2])+1e-20f);for(int i=0;i<3;i++)g[i]*=l;
  float ed=fmaxf(fmaxf(hypotf(vx-ux,vy-uy),hypotf(wx-ux,wy-uy)),hypotf(wx-vx,wy-vy));float eps=.35f*ed/fabsf(det);
  int x0=(int)floorf(cmin(ux,cmin(vx,wx)))-1,x1=(int)ceilf(cmax(ux,cmax(vx,wx)))+1,y0=(int)floorf(cmin(uy,cmin(vy,wy)))-1,y1=(int)ceilf(cmax(uy,cmax(vy,wy)))+1;if(x0<0)x0=0;if(y0<0)y0=0;if(x1>=W)x1=W-1;if(y1>=H)y1=H-1;
  for(int y=y0;y<=y1;y++)for(int x=x0;x<=x1;x++){float q=((x-ux)*(wy-uy)-(wx-ux)*(y-uy))/det,r=((vx-ux)*(y-uy)-(x-ux)*(vy-uy))/det,s=1-q-r;int in=q>=-1e-5f&&r>=-1e-5f&&s>=-1e-5f;if(!in){if(id[y*W+x]!=-1)continue;if(q<-eps||r<-eps||s<-eps)continue;}
   float*o=img+9*(y*W+x);if(in&&id[y*W+x]>=0){float dx=0;for(int i=0;i<3;i++){float p=s*a[i]+q*b[i]+r*c[i];dx+=(p-o[i])*(p-o[i]);}if(dx>4e-4f)twice++;}
   float ln=0;for(int i=0;i<6;i++)o[i]=s*a[i]+q*b[i]+r*c[i];for(int i=3;i<6;i++)ln+=o[i]*o[i];ln=1/(sqrtf(ln)+1e-20f);for(int i=3;i<6;i++)o[i]*=ln;for(int i=0;i<3;i++)o[6+i]=g[i];id[y*W+x]=in?pid[k]:-2-pid[k];}}
 for(int i=0;i<W*H;i++)if(id[i]<-1)id[i]=-2-id[i];return twice;}
/* stamps: S = centre3 right3 up3 normal3 half: which one a texel lies in, and where in it (-1..1) */
void stamps(const float*P,const float*N,int n,const float*S,int m,float thick,int*who,float*uv){OMP
 for(int i=0;i<n;i++){who[i]=-1;for(int j=0;j<m;j++){const float*s=S+13*j,*p=P+3*i,*q=N+3*i;float d[3]={p[0]-s[0],p[1]-s[1],p[2]-s[2]};float h=s[12];if(d[0]*d[0]+d[1]*d[1]+d[2]*d[2]>3*h*h)continue;if(q[0]*s[9]+q[1]*s[10]+q[2]*s[11]<.25f)continue;if(fabsf(d[0]*s[9]+d[1]*s[10]+d[2]*s[11])>thick)continue;
  float u=(d[0]*s[3]+d[1]*s[4]+d[2]*s[5])/h,v=(d[0]*s[6]+d[1]*s[7]+d[2]*s[8])/h;if(fabsf(u)>1||fabsf(v)>1)continue;who[i]=j;uv[2*i]=u;uv[2*i+1]=v;break;}}}
static inline uint32_t H(int32_t x,int32_t y,int32_t z,uint32_t s){uint32_t h=s*0x9E3779B1u+0x7F4A7C15u;h^=(uint32_t)x*0x85EBCA77u;h=(h<<13)|(h>>19);h*=0xC2B2AE3Du;h^=(uint32_t)y*0x27D4EB2Fu;h=(h<<15)|(h>>17);h*=0x165667B1u;h^=(uint32_t)z*0x9E3779B1u;h^=h>>15;h*=0x85EBCA77u;h^=h>>13;h*=0xC2B2AE3Du;h^=h>>16;return h;}
static inline float G(uint32_t h,float x,float y,float z){h&=15;float u=h<8?x:y,v=h<4?y:(h==12||h==14?x:z);return((h&1)?-u:u)+((h&2)?-v:v);}
static inline float F(float t){return t*t*t*(t*(t*6-15)+10);}
static inline float L(float a,float b,float t){return a+(b-a)*t;}
static float pn(float x,float y,float z,uint32_t s){int X=(int)floorf(x),Y=(int)floorf(y),Z=(int)floorf(z);x-=X;y-=Y;z-=Z;float u=F(x),v=F(y),w=F(z);
 return L(L(L(G(H(X,Y,Z,s),x,y,z),G(H(X+1,Y,Z,s),x-1,y,z),u),L(G(H(X,Y+1,Z,s),x,y-1,z),G(H(X+1,Y+1,Z,s),x-1,y-1,z),u),v),L(L(G(H(X,Y,Z+1,s),x,y,z-1),G(H(X+1,Y,Z+1,s),x-1,y,z-1),u),L(G(H(X,Y+1,Z+1,s),x,y-1,z-1),G(H(X+1,Y+1,Z+1,s),x-1,y-1,z-1),u),v),w);}
void fbm(const float*p,int n,int oct,float lac,float gain,uint32_t seed,float*out){OMP
 for(int i=0;i<n;i++){float a=1,s=0,k=0,f=1;for(int o=0;o<oct;o++){s+=a*pn(p[3*i]*f+17.3f*o,p[3*i+1]*f+5.1f*o,p[3*i+2]*f-9.7f*o,seed+o*101);k+=a*a;a*=gain;f*=lac;}out[i]=s/sqrtf(k)*1.6f;}}
void strokes(const float*P,const float*N,int n,const float*S,int m,float*cut,int*who){OMP
 for(int i=0;i<n;i++){float best=0;int w=-1;const float*p=P+3*i,*q=N+3*i;for(int j=0;j<m;j++){const float*s=S+9*j;float dx=s[3]-s[0],dy=s[4]-s[1],dz=s[5]-s[2];float l2=dx*dx+dy*dy+dz*dz;float mx=p[0]-(s[0]+s[3])*.5f,my=p[1]-(s[1]+s[4])*.5f,mz=p[2]-(s[2]+s[5])*.5f;float r=sqrtf(l2)*.5f+.03f;if(mx*mx+my*my+mz*mz>r*r)continue;
   float ax=p[0]-s[0],ay=p[1]-s[1],az=p[2]-s[2];float t=(ax*dx+ay*dy+az*dz)/l2;if(t<=0||t>=1)continue;float nn=mx*q[0]+my*q[1]+mz*q[2];if(fabsf(nn)>.055f)continue;
   float ex=q[1]*dz-q[2]*dy,ey=q[2]*dx-q[0]*dz,ez=q[0]*dy-q[1]*dx;float el=sqrtf(ex*ex+ey*ey+ez*ez)+1e-9f;float d=fabsf((ax*ex+ay*ey+az*ez)/el-s[8]*4*t*(1-t));float ta=4*t*(1-t);ta=sqrtf(sqrtf(ta));float wd=s[6]*ta;if(d>=wd)continue;float c=s[7]*ta*(1-(d/wd)*(d/wd));if(c>best){best=c;w=j;}}
  cut[i]=best;who[i]=w;}}
/* the two nearest of m places to every point: how far, and which */
void nearest2(const float*Q,int n,const float*A,int m,float*d,int*who){OMP
 for(int i=0;i<n;i++){const float*q=Q+3*i;float a=1e18f,b=1e18f;int x=0,y=0;for(int j=0;j<m;j++){const float*p=A+3*j;float u=q[0]-p[0],v=q[1]-p[1],w=q[2]-p[2],r=u*u+v*v+w*w;if(r<b){if(r<a){b=a;y=x;a=r;x=j;}else{b=r;y=j;}}}
  d[2*i]=sqrtf(a);d[2*i+1]=sqrtf(b);who[2*i]=x;who[2*i+1]=y;}}
