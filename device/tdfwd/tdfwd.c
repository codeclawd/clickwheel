// tdfwd: Clickwheel's tapedeck forwarder for the SE (iOS 13, userspace tailscaled).
// tailscaled runs with --tun=userspace-networking, so the phone has no tailnet route, only a SOCKS5
// proxy on 127.0.0.1:1055. URLSession and AVPlayer can't use it. This listens on 127.0.0.1:<listen-port>
// and relays each connection through the proxy to the first upstream that answers, so the app works on
// any network.
//
// usage: tdfwd <listen-port> <ipv4:port> [<ipv4:port> ...]
// Upstreams are tried in order; the one that last worked is tried first next time.
// Example: tdfwd 4540 <relay-tailnet-ip>:4540 <tapedeck-tailnet-ip>:4540
//   (first a always-on relay node that forwards to tapedeck over the home LAN,
//    then the tapedeck host itself as a fallback).
#include <arpa/inet.h>
#include <netinet/in.h>
#include <netinet/tcp.h>
#include <poll.h>
#include <pthread.h>
#include <signal.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/socket.h>
#include <unistd.h>

#define MAXUP 4
static struct in_addr up_ip[MAXUP];
static uint16_t up_port[MAXUP];
static int n_up = 0;
static volatile int last_good = 0;

static int readn(int fd, uint8_t *b, int n) {
    for (int got = 0; got < n;) { ssize_t r = read(fd, b + got, n - got); if (r <= 0) return -1; got += (int)r; }
    return 0;
}

/// SOCKS5 CONNECT to upstream i through tailscaled. `wait` bounds the whole handshake (seconds).
static int socks_connect(int i, int wait) {
    int s = socket(AF_INET, SOCK_STREAM, 0);
    if (s < 0) return -1;
    struct timeval tv = {wait, 0};
    setsockopt(s, SOL_SOCKET, SO_RCVTIMEO, &tv, sizeof tv);
    struct sockaddr_in a = {0}; a.sin_family = AF_INET; a.sin_port = htons(1055); inet_pton(AF_INET, "127.0.0.1", &a.sin_addr);
    if (connect(s, (struct sockaddr *)&a, sizeof a) < 0) { close(s); return -1; }
    uint8_t hello[3] = {5, 1, 0}, rep[10];
    if (write(s, hello, 3) != 3 || readn(s, rep, 2) < 0 || rep[1] != 0) { close(s); return -1; }
    uint8_t req[10] = {5, 1, 0, 1};
    memcpy(req + 4, &up_ip[i], 4); req[8] = up_port[i] >> 8; req[9] = up_port[i] & 255;
    if (write(s, req, 10) != 10 || readn(s, rep, 10) < 0 || rep[1] != 0) { close(s); return -1; }
    struct timeval none = {0, 0};
    setsockopt(s, SOL_SOCKET, SO_RCVTIMEO, &none, sizeof none);
    int one = 1;
    setsockopt(s, IPPROTO_TCP, TCP_NODELAY, &one, sizeof one);
    return s;
}

static int connect_any(void) {
    int first = last_good;
    for (int k = 0; k < n_up; k++) {
        int i = (first + k) % n_up;
        int s = socks_connect(i, k == n_up - 1 ? 15 : 6);   // the last chance gets longer (a relay path can be slow to open)
        if (s >= 0) { last_good = i; return s; }
    }
    return -1;
}

static void *relay(void *arg) {
    int c = (int)(intptr_t)arg;
    int u = connect_any();
    if (u < 0) { close(c); return NULL; }
    struct pollfd p[2] = {{c, POLLIN, 0}, {u, POLLIN, 0}};
    uint8_t buf[65536];
    for (;;) {
        if (poll(p, 2, -1) < 0) break;
        int done = 0;
        for (int i = 0; i < 2 && !done; i++) {
            if (!(p[i].revents & (POLLIN | POLLHUP | POLLERR))) continue;
            ssize_t r = read(p[i].fd, buf, sizeof buf);
            if (r <= 0) { done = 1; break; }
            int to = p[1 - i].fd;
            for (ssize_t w = 0; w < r;) { ssize_t k = write(to, buf + w, r - w); if (k <= 0) { done = 1; break; } w += k; }
        }
        if (done) break;
    }
    close(c); close(u);
    return NULL;
}

int main(int argc, char **argv) {
    signal(SIGPIPE, SIG_IGN);
    if (argc < 3) { fprintf(stderr, "usage: tdfwd <listen-port> <ipv4:port> [<ipv4:port> ...]\n"); return 2; }
    for (int i = 2; i < argc && n_up < MAXUP; i++) {
        char host[64]; strncpy(host, argv[i], sizeof host - 1); host[sizeof host - 1] = 0;
        char *colon = strrchr(host, ':');
        if (!colon) { fprintf(stderr, "tdfwd: %s needs :port\n", argv[i]); return 2; }
        *colon = 0;
        if (inet_pton(AF_INET, host, &up_ip[n_up]) != 1) { fprintf(stderr, "tdfwd: bad address %s\n", host); return 2; }
        up_port[n_up++] = (uint16_t)atoi(colon + 1);
    }
    int l = socket(AF_INET, SOCK_STREAM, 0), one = 1;
    setsockopt(l, SOL_SOCKET, SO_REUSEADDR, &one, sizeof one);
    struct sockaddr_in a = {0}; a.sin_family = AF_INET; a.sin_port = htons((uint16_t)atoi(argv[1])); inet_pton(AF_INET, "127.0.0.1", &a.sin_addr);
    if (bind(l, (struct sockaddr *)&a, sizeof a) < 0 || listen(l, 32) < 0) { perror("tdfwd bind"); return 1; }
    for (;;) {
        int c = accept(l, NULL, NULL);
        if (c < 0) continue;
        setsockopt(c, IPPROTO_TCP, TCP_NODELAY, &one, sizeof one);
        pthread_t t; pthread_attr_t at; pthread_attr_init(&at); pthread_attr_setdetachstate(&at, PTHREAD_CREATE_DETACHED);
        pthread_attr_setstacksize(&at, 256 * 1024);
        if (pthread_create(&t, &at, relay, (void *)(intptr_t)c) != 0) close(c);
    }
}
