#include <dlfcn.h>
#include <stdio.h>
#include <string.h>
int main(int c, char **v) {
    FILE *f = fopen(v[1], "r"); char line[2048]; int bad = 0, n = 0;
    while (fgets(line, sizeof line, f)) {
        line[strcspn(line, "\n")] = 0;
        char *tab = strchr(line, '\t'); if (!tab) continue; *tab = 0;
        char path[256]; snprintf(path, sizeof path, "/usr/lib/swift/%s.dylib", line);
        void *h = dlopen(path, RTLD_NOW | RTLD_GLOBAL); n++;
        if (!h) { printf("NOLIB %s\n", line); bad++; continue; }
        if (!dlsym(h, tab + 1)) { printf("MISSING %s %s\n", line, tab + 1); bad++; }
    }
    printf("checked %d, missing %d\n", n, bad);
    return 0;
}
