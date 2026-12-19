// Resize frames from the app: [1, cols_hi, cols_lo, rows_hi, rows_lo].
// ConPTY takes a COORD of signed 16-bit SHORTs, so a value above 32767 would
// wrap negative. A bad size is a display problem, not a reason to end the
// shell: such frames are clamped, and a zero size is ignored.
#pragma once
#include <cstdint>

constexpr int kPtyMaxDimension = 32767;

// Fills cols/rows and returns true when the frame names a usable size;
// returns false when the frame should be ignored (zero width or height).
inline bool pty_resize_dims(const uint8_t h[5], int* cols, int* rows) {
  const int c = (int(h[1]) << 8) | int(h[2]);
  const int r = (int(h[3]) << 8) | int(h[4]);
  if (c <= 0 || r <= 0) return false;
  *cols = c > kPtyMaxDimension ? kPtyMaxDimension : c;
  *rows = r > kPtyMaxDimension ? kPtyMaxDimension : r;
  return true;
}
