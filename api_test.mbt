///|
test "external callers can inspect both tracks and browse unmatched pairs" {
  let a = "99\n00:00:00,250 --> 00:00:01,750\nBonjour"
  let report = @srtpairpath.inspect_tracks(a, "", 0, 0)
  assert_eq(report.errors.length(), 0)
  assert_eq(report.source[0].text, "Bonjour")
  assert_eq(report.source[0].stop, 1750)
  assert_eq(report.pairs[0].left[0], 99)
  assert_true(report.pairs[0].review)
  assert_eq(report.pairs[0].start_delta_ms, None)
  assert_eq(@srtpairpath.inspect_tracks("bad", a, 0, 0).errors[0].line, 1)
}
