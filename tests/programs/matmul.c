// matmul.c - 8x8 signed integer matrix multiply (uses __mulsi3) checked
// against `expected`, which was computed on the host with Python when this
// file was generated (A[i][j] = (8i+j)*3-97, B[i][j] = ((i+1)(j+2) mod 23)-11),
// i.e. independently of both the ISS and the RTL.  Also checks A*I == A.
#include "runtime.h"

#define N 8
int A[N][N] = {
    {-97, -94, -91, -88, -85, -82, -79, -76},
    {-73, -70, -67, -64, -61, -58, -55, -52},
    {-49, -46, -43, -40, -37, -34, -31, -28},
    {-25, -22, -19, -16, -13, -10, -7, -4},
    {-1, 2, 5, 8, 11, 14, 17, 20},
    {23, 26, 29, 32, 35, 38, 41, 44},
    {47, 50, 53, 56, 59, 62, 65, 68},
    {71, 74, 77, 80, 83, 86, 89, 92}};
int B[N][N] = {
    {-9, -8, -7, -6, -5, -4, -3, -2},
    {-7, -5, -3, -1, 1, 3, 5, 7},
    {-5, -2, 1, 4, 7, 10, -10, -7},
    {-3, 1, 5, 9, -10, -6, -2, 2},
    {-1, 4, 9, -9, -4, 1, 6, 11},
    {1, 7, -10, -4, 2, 8, -9, -3},
    {3, 10, -6, 1, 8, -8, -1, 6},
    {5, -10, -2, 6, -9, -1, 7, -8}};
static const int expected[N][N] = {
    {1636, 396, 1111, 78, 862, -309, 682, -558},
    {1252, 324, 799, 78, 622, -237, 514, -414},
    {868, 252, 487, 78, 382, -165, 346, -270},
    {484, 180, 175, 78, 142, -93, 178, -126},
    {100, 108, -137, 78, -98, -21, 10, 18},
    {-284, 36, -449, 78, -338, 51, -158, 162},
    {-668, -36, -761, 78, -578, 123, -326, 306},
    {-1052, -108, -1073, 78, -818, 195, -494, 450}};
int C[N][N];
int I[N][N];

__attribute__((noinline)) static void matmul(int a[N][N], int b[N][N], int c[N][N]) {
  for (int i = 0; i < N; i++)
    for (int j = 0; j < N; j++) {
      int acc = 0;
      for (int k = 0; k < N; k++) acc += a[i][k] * b[k][j];
      c[i][j] = acc;
    }
}

int main(void) {
  matmul(A, B, C);
  for (int i = 0; i < N; i++)
    for (int j = 0; j < N; j++) CHECK(1 + i * N + j, C[i][j] == expected[i][j]);
  for (int i = 0; i < N; i++) I[i][i] = 1;          // I is in .bss (zeroed by crt0)
  matmul(A, I, C);
  for (int i = 0; i < N; i++)
    for (int j = 0; j < N; j++) CHECK(100 + i * N + j, C[i][j] == A[i][j]);
  return 0;
}
