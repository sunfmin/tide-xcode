///|
test "two frames at most one level of 255 apart in any pixel are one version, further apart two" {
  let shade = (v : Int32) => {
    picture((0, 128, 255), [((3, 1, 1, 1), (v, 128, 255))], w=5, h=3)
  }
  let drawn = shade(0)
  let same = other => @review.one_version(drawn, other)
  assert_true(same(drawn))
  assert_true(same(shade(1)))
  assert_false(same(shade(2)))
  assert_false(same(picture((0, 128, 253), [], w=5, h=3)))
  // Another size, or another format, of the same pixels.
  assert_false(
    same(picture((0, 128, 255), [((3, 1, 1, 1), (0, 128, 255))], w=4, h=3)),
  )
  assert_false(
    same(
      picture((0, 128, 255), [((3, 1, 1, 1), (0, 128, 255))], w=5, h=3, bits=32),
    ),
  )
  // What is no bitmap is one version of nothing, itself neither.
  assert_false(@review.one_version(b"\x89PNG", b"\x89PNG"))
}

///|
test "two frames whose pixels are alike are one version, whatever their rows' padding holds or the order of their rows" {
  // 5 pixels of 3 bytes are 15 of a row's 16: `sips` leaves the 16th
  // unwritten, and it differs from one run to the next.
  let drawn = picture((0, 128, 255), [((3, 1, 1, 1), (9, 9, 9))], w=5, h=3)
  let padded = picture(
    (0, 128, 255),
    [((3, 1, 1, 1), (9, 9, 9))],
    w=5,
    h=3,
    pad=b'\x80',
  )
  assert_true(@review.one_version(drawn, padded))
  let bottom_up = picture(
    (0, 128, 255),
    [((3, 1, 1, 1), (9, 9, 9))],
    w=5,
    h=3,
    bottom_up=true,
  )
  assert_true(@review.one_version(drawn, bottom_up))
}
