// tcc hello.c -o hello && ./hello      or, without a file: tcc -run hello.c
#include <stdio.h>
#include <sys/utsname.h>

int main(void) {
    struct utsname name;

    uname(&name);
    printf("Hello from C on %s %s!\n", name.sysname, name.version);

    return 0;
}
