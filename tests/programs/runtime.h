// runtime.h - declarations for runtime.c and a tiny check helper.
#ifndef RUNTIME_H
#define RUNTIME_H
unsigned int __mulsi3(unsigned int a, unsigned int b);
unsigned int __udivsi3(unsigned int n, unsigned int d);
unsigned int __umodsi3(unsigned int n, unsigned int d);
int __divsi3(int a, int b);
int __modsi3(int a, int b);
void *memset(void *dst, int c, unsigned int n);
void *memcpy(void *dst, const void *src, unsigned int n);

// Return check number `n` from main() on the first failed check.
#define CHECK(n, cond) do { if (!(cond)) return (n); } while (0)
#endif
