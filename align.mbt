///|
/// One step along the monotone path. Gaps have no time deltas.
#derive(ToJson)
pub struct Pair {
  kind : String
  left : Array[Int32]
  right : Array[Int32]
  start_delta_ms : Int32?
  end_delta_ms : Int32?
  review : Bool
}

///|
/// All parsed segments and the review path. Check errors before using pairs.
#derive(ToJson)
pub struct Audit {
  source : Array[Cue]
  target : Array[Cue]
  errors : Array[Problem]
  pairs : Array[Pair]
  offset_ms : Int32
  cost : Int32
  suggested_delay_ms : Int32?
}

///|
/// Touching intervals and tiny slivers are poor evidence of a match.
/// Require half of the shorter interval to lie inside the longer one.
fn substantial(s : Int32, e : Int32, t : Int32, u : Int32) -> Bool {
  let l = if s > t { s } else { t }
  let r = if e < u { e } else { u }
  let length = if e - s < u - t { e - s } else { u - t }
  2 * (r - l) >= length
}

///|
/// A group can join only adjacent, non-overlapping fragments. Both
/// fragments must intersect the longer cue after the clock correction.
fn inside(first : Cue, last : Cue, start : Int32, stop : Int32) -> Bool {
  last.start >= first.stop &&
  last.start - first.stop <= 500 &&
  substantial(first.start, first.stop, start, stop) &&
  substantial(last.start, last.stop, start, stop)
}

///|
/// Global minimum-cost path. Rows advance time in the source, columns in
/// the target. Never drop unmatched lines. Ties keep the first candidate.
fn align(
  a : Array[Cue],
  b : Array[Cue],
  offset : Int32,
  limit_ms : Int32,
) -> (Int32, Array[Pair]) {
  let w = b.length() + 1
  let h = a.length() + 1
  let cost = Array::make(w * h, 0)
  let direction = Array::make(w * h, 0)
  for i in 0..<h {
    for j in 0..<w {
      if i == 0 && j == 0 {
        continue
      }
      let k = i * w + j
      let mut best = 1000000000
      let mut op = 0
      if i > 0 && j > 0 {
        let x = a[i - 1]
        let y = b[j - 1]
        let ys = y.start - offset
        let ye = y.stop - offset
        if substantial(x.start, x.stop, ys, ye) {
          let tail = (ye - x.stop).abs()
          best = cost[k - w - 1] + (ys - x.start).abs() + tail
          op = 11
          if j > 1 && inside(b[j - 2], y, x.start + offset, x.stop + offset) {
            let alt = cost[k - w - 2] +
              380 +
              (b[j - 2].start - offset - x.start).abs() +
              tail
            if alt < best {
              best = alt
              op = 12
            }
          }
          if i > 1 && inside(a[i - 2], x, ys, ye) {
            let alt = cost[k - 2 * w - 1] +
              380 +
              (ys - a[i - 2].start).abs() +
              tail
            if alt < best {
              best = alt
              op = 21
            }
          }
        }
      }
      if i > 0 && cost[k - w] + 1300 < best {
        best = cost[k - w] + 1300
        op = 10
      }
      if j > 0 && cost[k - 1] + 1300 < best {
        best = cost[k - 1] + 1300
        op = 1
      }
      cost[k] = best
      direction[k] = op
    }
  }
  let mut i = a.length()
  let mut j = b.length()
  let reverse : Array[Pair] = []
  while i > 0 || j > 0 {
    let op = direction[i * w + j]
    let p = i - op / 10
    let q = j - op % 10
    let left = Array::makei(i - p, fn(t) { a[p + t].id })
    let right = Array::makei(j - q, fn(t) { b[q + t].id })
    let kind = match op {
      11 => "one_to_one"
      12 => "split"
      21 => "join"
      10 => "source_only"
      _ => "target_only"
    }
    if p == i || q == j {
      reverse.push({
        kind,
        left,
        right,
        start_delta_ms: None,
        end_delta_ms: None,
        review: true,
      })
    } else {
      let ds = b[q].start - offset - a[p].start
      let de = b[j - 1].stop - offset - a[i - 1].stop
      reverse.push({
        kind,
        left,
        right,
        start_delta_ms: Some(ds),
        end_delta_ms: Some(de),
        review: op != 11 || ds.abs() > limit_ms || de.abs() > limit_ms,
      })
    }
    i = p
    j = q
  }
  let pairs = Array::makei(reverse.length(), fn(t) {
    reverse[reverse.length() - 1 - t]
  })
  (cost[w * h - 1], pairs)
}

///|
/// Compare raw SRT tracks. Positive offset means target lags behind source.
/// A tolerance limits warnings but does not change the optimal path.
pub fn inspect_tracks(
  left : String,
  right : String,
  offset_ms : Int32,
  tolerance_ms : Int32,
) -> Audit {
  if left.length() > 2000000 ||
    right.length() > 2000000 ||
    offset_ms < -600000 ||
    offset_ms > 600000 ||
    tolerance_ms < 0 ||
    tolerance_ms > 60000 {
    return {
      source: [],
      target: [],
      errors: [{ track: "both", line: 0, reason: "input_limit", }],
      pairs: [],
      offset_ms,
      cost: 0,
      suggested_delay_ms: None,
    }
  }
  let a = read_track(left, "source")
  let b = read_track(right, "target")
  let source = a.cues
  let target = b.cues
  let errors = a.errors + b.errors
  if source.length() == 0 && target.length() == 0 && errors.length() == 0 {
    errors.push({ track: "both", line: 0, reason: "empty_input", })
  }
  if source.length() > 4000 ||
    target.length() > 4000 ||
    (source.length() + 1) * (target.length() + 1) > 4000000 {
    errors.push({ track: "both", line: 0, reason: "matrix_limit", })
  }
  if errors.length() > 0 {
    return {
      source,
      target,
      errors,
      pairs: [],
      offset_ms,
      cost: 0,
      suggested_delay_ms: None,
    }
  }
  let (cost, pairs) = align(source, target, offset_ms, tolerance_ms)
  {
    source,
    target,
    errors,
    pairs,
    offset_ms,
    cost,
    suggested_delay_ms: suggest_delay(source, target),
  }
}

///|
/// Positive offset means the second track runs late. Neither track is changed.
#export_name("audit")
pub fn audit(
  left : String,
  right : String,
  offset_ms : Int32,
  tolerance_ms : Int32,
) -> String {
  Json(inspect_tracks(left, right, offset_ms, tolerance_ms)).stringify()
}
