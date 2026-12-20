///|
test "one source split across translations and inverse" {
  let a = "21\n00:00:02,000 --> 00:00:04,000\nA"
  let b = "31\n00:00:02,000 --> 00:00:03,000\nB\n\n34\n00:00:03,100 --> 00:00:04,000\nC"
  let d = inspect_tracks(a, b, 0, 200)
  assert_eq(d.pairs.length(), 1)
  assert_eq(d.pairs[0].kind, "split")
  assert_eq(d.pairs[0].right, [31, 34])
  assert_eq(d.cost, 380)
  let back = inspect_tracks(b, a, 0, 200)
  assert_eq(back.pairs[0].kind, "join")
  assert_eq(back.cost, d.cost)
}

///|
test "known drift, exact tolerance boundary and stale clock" {
  let a = "1\n00:00:01,000 --> 00:00:03,000\nA"
  let b = "3\n00:00:01,250 --> 00:00:03,250\nB"
  assert_false(inspect_tracks(a, b, 0, 250).pairs[0].review)
  assert_true(inspect_tracks(a, b, 0, 249).pairs[0].review)
  let r = inspect_tracks(a, b, 250, 0)
  assert_eq(r.pairs[0].start_delta_ms, Some(0))
  assert_eq(r.target[0].start, 1250)
  assert_eq(r.cost, 0)
  assert_eq(inspect_tracks(b, a, -250, 0).cost, 0)
}

///|
test "no overlap and accidental one-millisecond overlap do not pair" {
  let a = "1\n00:00:01,000 --> 00:00:02,000\nA"
  let b = "2\n00:00:01,999 --> 00:00:03,000\nB"
  assert_eq(inspect_tracks(a, b, 0, 50).pairs.length(), 2)
  assert_eq(inspect_tracks(a, b, -1, 50).cost, 2600)
  assert_eq(inspect_tracks(a, "", 0, 50).pairs[0].kind, "source_only")
  assert_eq(inspect_tracks("", a, 0, 50).pairs[0].kind, "target_only")
}

///|
test "cannot absorb a distant neighbour to hide an omission" {
  let a = "1\n00:00:01,000 --> 00:00:04,000\nx"
  let b = "2\n00:00:01,000 --> 00:00:02,000\ny\n\n3\n00:00:02,501 --> 00:00:04,000\nz"
  assert_eq(inspect_tracks(a, b, 0, 250).pairs.length(), 2)
}

///|
test "no scoring on broken input or missing tracks" {
  let a = "1\n00:00:01,000 --> 00:00:02,000\na"
  let b = "2\n00:00:01,000 --> 00:00:01,000\nx"
  assert_eq(inspect_tracks(a, b, 0, 250).pairs.length(), 0)
  assert_eq(inspect_tracks(a, a, -600001, 250).errors[0].reason, "input_limit")
  assert_eq(inspect_tracks("", "", 0, 250).errors[0].reason, "empty_input")
  assert_true(audit(a, a, 0, 250).contains("one_to_one"))
}
