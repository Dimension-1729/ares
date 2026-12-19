// Plain C++ check of the resize-frame rule shared by the Windows ConPTY
// helper. Builds anywhere: c++ -std=c++17 pty_resize_test.cc && ./a.out
#include <cstdio>
#include <cstdlib>

#include "pty_resize.h"

static int failures = 0;
static void expect(bool ok, const char* what) {
  if (!ok) { std::fprintf(stderr, "FAIL: %s\n", what); ++failures; }
}

int main() {
  int c = -1, r = -1;
  const uint8_t normal[5] = {1, 0, 120, 0, 40};
  expect(pty_resize_dims(normal, &c, &r) && c == 120 && r == 40, "120x40 passes through");

  const uint8_t huge[5] = {1, 0xFF, 0xFF, 0x80, 0x00};  // 65535 x 32768
  expect(pty_resize_dims(huge, &c, &r), "an oversized frame is kept, not refused");
  expect(c == kPtyMaxDimension && r == kPtyMaxDimension, "an oversized frame is clamped to 32767");
  expect(short(c) > 0 && short(r) > 0, "the clamped size stays positive as a SHORT");

  const uint8_t edge[5] = {1, 0x7F, 0xFF, 0x7F, 0xFF};  // 32767 x 32767
  expect(pty_resize_dims(edge, &c, &r) && c == 32767 && r == 32767, "32767 is accepted as is");

  const uint8_t zero_cols[5] = {1, 0, 0, 0, 40};
  const uint8_t zero_rows[5] = {1, 0, 80, 0, 0};
  expect(!pty_resize_dims(zero_cols, &c, &r), "zero columns are ignored");
  expect(!pty_resize_dims(zero_rows, &c, &r), "zero rows are ignored");

  if (failures == 0) std::puts("pty_resize_test: all passed");
  return failures == 0 ? EXIT_SUCCESS : EXIT_FAILURE;
}
