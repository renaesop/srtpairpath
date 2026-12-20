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
