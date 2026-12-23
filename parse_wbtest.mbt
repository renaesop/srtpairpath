///|
test "timecodes are millisecond-exact" {
  assert_eq(clock_ms("01:02:03,004"), 3723004)
  assert_eq(clock_ms("00:00:03.070"), 3070)
  assert_eq(clock_ms("00:60:03,000"), -1)
  assert_eq(clock_ms("00:00:01,10x"), -1)
  assert_eq(clock_ms("00:00:01,1"), -1)
}

///|
test "BOM CRLF non-Latin and multi-line" {
  let out = read_track(
    "\u{feff}7\r\n00:00:01,000 --> 00:00:02,000\r\n渡船⛴\r\n夜航\r\n", "A",
  )
  assert_eq(out.errors.length(), 0)
  assert_eq(out.cues[0].id, 7)
  assert_eq(out.cues[0].text, "渡船⛴\n夜航")
}

///|
test "invalid input pinpoints line without changing times" {
  let out = read_track(
    "1\n00:00:08,100 --> 00:00:07,000\nold\n\n2\n00:00:07,100 --> 00:00:08,000\nnew\n\n2\n00:00:08,100 --> 00:00:09,000\ndup",
    "B",
  )
  assert_eq(out.errors.length(), 2)
  assert_eq(out.errors[0].line, 2)
  assert_eq(out.errors[1].line, 9)
  assert_eq(out.cues.length(), 1)
}

///|
test "no silent merge on missing separator or out-of-order blocks" {
  let x = read_track(
    "7\n00:00:01,000 --> 00:00:02,000\na\n8\n00:00:03,000 --> 00:00:04,000\nb", "A",
  )
  assert_eq(x.errors[0].reason, "unexpected_arrow_in_text")
  assert_eq(x.errors[0].line, 5)
  let y = read_track(
    "7\n00:00:05,000 --> 00:00:06,000\na\n\n8\n00:00:03,000 --> 00:00:04,000\nb",
    "A",
  )
  assert_eq(y.errors[0].reason, "non_monotone_start")
}

///|
test "first extra arrow reports its own physical line in the second block" {
  let report = read_track(
    "\u{feff}1\r\n00:00:00,010 --> 00:00:00,050\r\n船\r\n\r\n2\r\n00:00:01,000 --> 00:00:02,000\r\n岸\r\n灯\r\n3\r\n00:00:03,000 --> 00:00:04,000\r\na --> b",
    "target",
  )
  assert_eq(report.cues.length(), 1)
  assert_eq(report.errors.length(), 1)
  assert_eq(report.errors[0].track, "target")
  assert_eq(report.errors[0].line, 10)
  assert_eq(report.errors[0].reason, "unexpected_arrow_in_text")
}

///|
test "literal arrows at the start of subtitle text and after bare CR" {
  let a = read_track("1\r00:00:01.000 --> 00:00:02.000\ra --> b", "A")
  assert_eq(a.errors[0].line, 3)
  let b = read_track("1\r00:00:01.000 --> 00:00:02.000\rnormal\ra --> b", "A")
  assert_eq(b.errors[0].line, 4)
}
