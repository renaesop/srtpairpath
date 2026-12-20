///|
/// Record each duration once. Repeated durations cannot identify a cue.
fn unique_durations(track : Array[Cue]) -> Map[Int32, Int32] {
  let starts : Map[Int32, Int32] = Map([])
  for cue in track {
    let duration = cue.stop - cue.start
    starts[duration] = if starts.contains(duration) { -1 } else { cue.start }
  }
  starts
}

///|
/// Estimate a constant target delay from unique equal-duration pairs.
/// Demand a strict majority with at least three supporting anchors in an
/// 80 ms band. Votes may come from either side of missing cues.
pub fn suggest_delay(source : Array[Cue], target : Array[Cue]) -> Int32? {
  let left = unique_durations(source)
  let right = unique_durations(target)
  let votes : Array[Int32] = []
  for duration, start in left {
    if start >= 0 {
      if right.get(duration) is Some(t) && t >= 0 {
        let shift = t - start
        if shift.abs() <= 600000 {
          votes.push(shift)
        }
      }
    }
  }
  if votes.length() < 3 {
    return None
  }
  votes.sort()
  let median = votes[votes.length() / 2]
  let mut support = 0
  for shift in votes {
    if (shift - median).abs() <= 40 {
      support += 1
    }
  }
  if support >= 3 && 2 * support > votes.length() {
    Some(median)
  } else {
    None
  }
}
