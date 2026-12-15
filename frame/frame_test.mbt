///|
/// A bitmap of `header` and `pixels`, which its header says start at 14.
fn bitmap(pixels : Array[Byte], kind~ : Byte = b'M') -> Bytes {
  Bytes::from_array(
    [
      b'B', kind, b'\x00', b'\x00', b'\x00', b'\x00', b'\x00', b'\x00', b'\x00',
      b'\x00', b'\x0e', b'\x00', b'\x00', b'\x00', ..pixels,
    ],
  )
}

///|
test "two frames at most one level of 255 apart in any pixel are one version, further apart two" {
  let drawn = bitmap([b'\x00', b'\x80', b'\xff'])
  let same = other => @frame.same_version(drawn, other)
  assert_true(same(drawn))
  assert_true(same(bitmap([b'\x01', b'\x7f', b'\xfe'])))
  assert_false(same(bitmap([b'\x00', b'\x82', b'\xff'])))
  assert_false(same(bitmap([b'\x00', b'\x80', b'\xfd'])))
  // Another size, or another format one level from it.
  assert_false(same(bitmap([b'\x00', b'\x80'])))
  assert_false(same(bitmap([b'\x00', b'\x80', b'\xff'], kind=b'N')))
}
