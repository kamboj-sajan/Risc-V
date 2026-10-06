// bubble_sort.c - sort 32 signed ints (negatives, duplicates, extremes) and
// self-check against the hand-sorted expected array.
#include "runtime.h"

#define N 32
int data[N] = {
    17, -3, 99, 0, 42, -100, 7, 7, 2147483647, -2147483647 - 1, 13, 5, -1, 64, 31, 8,
    1000, -999, 2, 2, 55, -55, 123456, -123456, 3, 1, 0, 88, -7, 19, 77, 4};
const int expected[N] = {
    -2147483647 - 1, -123456, -999, -100, -55, -7, -3, -1, 0, 0, 1, 2, 2, 3, 4, 5,
    7, 7, 8, 13, 17, 19, 31, 42, 55, 64, 77, 88, 99, 1000, 123456, 2147483647};

__attribute__((noinline)) static void bubble_sort(int *a, int n) {
  for (int i = 0; i < n - 1; i++) {
    int swapped = 0;
    for (int j = 0; j < n - 1 - i; j++) {
      if (a[j] > a[j + 1]) {
        int t = a[j];
        a[j] = a[j + 1];
        a[j + 1] = t;
        swapped = 1;
      }
    }
    if (!swapped) break;
  }
}

int main(void) {
  bubble_sort(data, N);
  for (int i = 0; i < N; i++) CHECK(i + 1, data[i] == expected[i]);
  for (int i = 0; i < N - 1; i++) CHECK(100 + i, data[i] <= data[i + 1]);
  return 0;
}
