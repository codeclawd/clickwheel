#include <notify.h>
#include <stdio.h>
int main(int c,char**v){if(c<2){fprintf(stderr,"usage: cwpost <name>\n");return 2;}return notify_post(v[1]);}
