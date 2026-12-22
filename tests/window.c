/* Synthetic WoW window for a display isolated from the real game. */
#include <stdio.h>
#include <stdlib.h>
#ifdef _WIN32
#include <windows.h>
#else
#include <X11/Xlib.h>
#include <unistd.h>
#include <X11/Xutil.h>
#endif
int main(int argc,char **argv){
 char *pixels=malloc(288*96*4);
 FILE *f=argc==2?fopen(argv[1],"rb"):NULL;
 if(!f || fread(pixels,1,288*96*4,f)!=288*96*4)return 2;
 fclose(f);
#ifdef _WIN32
 HWND w=CreateWindowA("STATIC","World of Warcraft",WS_OVERLAPPEDWINDOW|WS_VISIBLE,100,100,640,420,0,0,0,0);
 SetForegroundWindow(w); SetFocus(w);
 BITMAPINFO b={0};b.bmiHeader.biSize=40;b.bmiHeader.biWidth=288;b.bmiHeader.biHeight=-96;b.bmiHeader.biBitCount=32;b.bmiHeader.biPlanes=1;
 for(int i=0;i<200;i++){
  MSG m;while(PeekMessage(&m,0,0,0,PM_REMOVE)){TranslateMessage(&m);DispatchMessage(&m);}
  HDC dc=GetDC(w);SetDIBitsToDevice(dc,0,0,288,96,0,0,0,96,pixels,&b,DIB_RGB_COLORS);ReleaseDC(w,dc);Sleep(50);
 }
#else
 Display *d=XOpenDisplay(0);
 if(!d)return 3;
 int s=DefaultScreen(d);
 Window w=XCreateSimpleWindow(d,RootWindow(d,s),10,10,650,450,0,0,0);
 XClassHint ch={"wow.exe","wow.exe"};
 XSetClassHint(d,w,&ch);XStoreName(d,w,"World of Warcraft");XMapWindow(d,w);
 XImage *img=XCreateImage(d,DefaultVisual(d,s),24,ZPixmap,0,pixels,288,96,32,0);
 XPutImage(d,w,DefaultGC(d,s),img,0,0,0,0,288,96);
 XSync(d,False);
 sleep(10);
#endif
 return 0;
}
