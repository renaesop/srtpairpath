///|
fn timed_test_cues(shifts : Array[Int32]) -> Array[Cue] {
  Array::makei(shifts.length(), fn(i) {
    let start = 800000 + i * 4000 + shifts[i]
    { id: i + 1, start, stop: start + 1000 + 100 * i, text: "same", }
  })
}

///|
test "unknown shift is advisory and resists dropped lines and an outlier" {
  let a = timed_test_cues([0, 0, 0, 0, 0])
  let b = timed_test_cues([602, 600, 599, 600, 2230])
  assert_eq(suggest_delay(a, b), Some(600))
  assert_eq(suggest_delay(b, a), Some(-600))
  assert_eq(suggest_delay(a, [b[0], b[1], b[3]]), Some(600))
  assert_eq(suggest_delay(a, a), Some(0))
}

///|
test "no suggestion on repeated durations, an even split, or too few anchors" {
  let a = timed_test_cues([0, 0, 0, 0, 0, 0])
  let b = timed_test_cues([-500, -500, -500, 500, 500, 500])
  assert_eq(suggest_delay(a, b), None)
  assert_eq(suggest_delay(a, [a[0], a[1]]), None)
  assert_eq(suggest_delay(a, [a[0], a[1], a[2], a[2]]), None)
  assert_eq(suggest_delay([a[1], a[1], a[2], a[3]], a), None)
  assert_eq(suggest_delay(a, timed_test_cues([600001, 600001, 600001])), None)
}

///|
test "switching tracks reverses the midpoint for an even number of anchors" {
  let a = timed_test_cues([0, 0, 0, 0])
  let b = timed_test_cues([0, 1, 41, 100])
  assert_eq(suggest_delay(a, b), Some(21))
  assert_eq(suggest_delay(b, a), Some(-21))
  let c = timed_test_cues([17, 17, 18, 19])
  assert_eq(suggest_delay(a, c), Some(17))
  assert_eq(suggest_delay(c, a), Some(-17))
}

///|
test "support uses the exact half-millisecond midpoint before rounding" {
  let a = timed_test_cues([0, 0, 0, 0])
  let b = timed_test_cues([0, 40, 41, 100])
  assert_eq(suggest_delay(a, b), None)
  assert_eq(suggest_delay(b, a), None)
}

///|
test "out-of-range anchors cannot manufacture an in-range majority" {
  let a = timed_test_cues([0, 0, 0, 0, 0, 0, 0])
  let b = timed_test_cues([50, 50, 50, 600001, 600001, 600001, 600001])
  assert_eq(suggest_delay(a, b), None)
  assert_eq(suggest_delay(b, a), None)
  let c = timed_test_cues([
    600000, 600000, 600000, 600000, 600001, 600001, 600001,
  ])
  assert_eq(suggest_delay(a, c), Some(600000))
  assert_eq(suggest_delay(c, a), Some(-600000))
}
