/* Hello-world PS5 homebrew app (freestanding, static, fake-signed eboot). */

long __syscall(long n, ...) {
    long a1 = 0, a2 = 0, a3 = 0, a4 = 0, a5 = 0, a6 = 0;
    __builtin_va_list ap;
    __builtin_va_start(ap, n);
    a1 = __builtin_va_arg(ap, long);
    a2 = __builtin_va_arg(ap, long);
    a3 = __builtin_va_arg(ap, long);
    a4 = __builtin_va_arg(ap, long);
    a5 = __builtin_va_arg(ap, long);
    a6 = __builtin_va_arg(ap, long);
    __builtin_va_end(ap);

    register long r10 __asm__("r10") = a4;
    register long r8  __asm__("r8")  = a5;
    register long r9  __asm__("r9")  = a6;
    unsigned long ret;
    char iserror;
    __asm__ __volatile__("syscall"
                         : "=a"(ret), "=@ccc"(iserror), "+r"(r10), "+r"(r8), "+r"(r9)
                         : "a"(n), "D"(a1), "S"(a2), "d"(a3)
                         : "rcx", "r11", "memory");
    return iserror ? -ret : ret;
}

typedef struct {
    char useless1[45];
    char message[3075];
} notify_request_t;

int main(void) {
    notify_request_t req = {0};
    const char *msg = "Hello from PS5 homebrew!";
    for (int i = 0; msg[i] && i < (int)sizeof(req.message) - 1; i++)
        req.message[i] = msg[i];
    /* 0x259 = sceKernelSendNotificationRequest */
    return (int)__syscall(0x259, 0, &req, sizeof(req), 0);
}

void _start(void) {
    __syscall(1, main()); /* exit */
    __builtin_trap();
}

void *memset(void *dst, int v, unsigned long n) {
    unsigned char *p = dst;
    while (n--) *p++ = (unsigned char)v;
    return dst;
}
