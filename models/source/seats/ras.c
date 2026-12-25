#include <math.h>
/* tri: n*9 screen x, y, depth (small = near); col: n*3; out w*h*3 floats, z w*h */
void ras(int n,const float*t,const float*col,int w,int h,float*out,float*z){
 for(int i=0;i<n;i++){const float*q=t+9*i;float x0=q[0],y0=q[1],x1=q[3],y1=q[4],x2=q[6],y2=q[7];
  float d=(x1-x0)*(y2-y0)-(x2-x0)*(y1-y0);if(fabsf(d)<1e-9)continue;
  int a=(int)floorf(fminf(x0,fminf(x1,x2))),b=(int)ceilf(fmaxf(x0,fmaxf(x1,x2))),c=(int)floorf(fminf(y0,fminf(y1,y2))),e=(int)ceilf(fmaxf(y0,fmaxf(y1,y2)));
  if(a<0)a=0;if(c<0)c=0;if(b>w-1)b=w-1;if(e>h-1)e=h-1;
  for(int y=c;y<=e;y++)for(int x=a;x<=b;x++){float px=x+.5f-x0,py=y+.5f-y0;float u=(px*(y2-y0)-(x2-x0)*py)/d,v=((x1-x0)*py-px*(y1-y0))/d;
   if(u<-1e-4||v<-1e-4||u+v>1.0001f)continue;float dd=q[2]+u*(q[5]-q[2])+v*(q[8]-q[2]);int k=y*w+x;if(dd<z[k]){z[k]=dd;out[3*k]=col[3*i];out[3*k+1]=col[3*i+1];out[3*k+2]=col[3*i+2];}}}}
