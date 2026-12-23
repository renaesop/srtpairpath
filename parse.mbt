///|
/// A source segment with its original identifier and interval in milliseconds.
#derive(ToJson)
pub struct Cue {
  id : Int32
  start : Int32
  stop : Int32
  text : String
}

///|
/// A parse error with a 1-based line number, or line zero for a global limit.
#derive(ToJson)
pub struct Problem {
  track : String
  line : Int32
  reason : String
}

///|
priv struct Track {
  cues : Array[Cue]
  errors : Array[Problem]
}

///|
/// Parse bounded ASCII digits. Restrict the length before multiplication.
fn digits(s : StringView) -> Int32 {
  if s.length() == 0 || s.length() > 8 {
    return -1
  }
  let mut n = 0
  for i in 0..<s.length() {
    let d = s[i].to_int() - 48
    if d < 0 || d > 9 {
      return -1
    }
    n = n * 10 + d
  }
  n
}

///|
fn clock_ms(s : StringView) -> Int32 {
  if s.length() != 12 ||
    s[2].to_int() != 58 ||
    s[5].to_int() != 58 ||
    (s[8].to_int() != 44 && s[8].to_int() != 46) {
    return -1
  }
  let h = digits(s[0:2])
  let m = digits(s[3:5])
  let sec = digits(s[6:8])
  let ms = digits(s[9:])
  if h < 0 || m < 0 || m >= 60 || sec < 0 || sec >= 60 || ms < 0 {
    return -1
  }
  ((h * 60 + m) * 60 + sec) * 1000 + ms
}

///|
fn read_track(raw : String, track : String) -> Track {
  let cues : Array[Cue] = []
  let errors : Array[Problem] = []
  let clean = raw
    .replace_all(old="\r\n", new="\n")
    .replace_all(old="\r", new="\n")
  let base = match clean.strip_prefix("\u{feff}") {
    Some(s) => s.to_owned()
    None => clean
  }
  let lines = base.split("\n").collect()
  let mut i = 0
  let used : Map[Int32, Bool] = Map([])
  while i < lines.length() {
    if lines[i].trim().length() == 0 {
      i += 1
      continue
    }
    let first = i
    while i < lines.length() && lines[i].trim().length() != 0 {
      i += 1
    }
    let id = digits(lines[first].trim())
    if id < 0 || used.contains(id) {
      errors.push({ track, line: first + 1, reason: "invalid_or_duplicate_id", })
      continue
    }
    if i - first < 3 {
      errors.push({ track, line: first + 1, reason: "incomplete_block", })
      continue
    }
    let times = lines[first + 1].split("-->").collect()
    let start = if times.length() == 2 { clock_ms(times[0].trim()) } else { -1 }
    let stop = if times.length() == 2 { clock_ms(times[1].trim()) } else { -1 }
    if start < 0 || stop <= start {
      errors.push({ track, line: first + 2, reason: "invalid_interval", })
      continue
    }
    if cues.length() > 0 && start < cues[cues.length() - 1].start {
      errors.push({ track, line: first + 2, reason: "non_monotone_start", })
      continue
    }
    let text = StringBuilder()
    let mut arrow_line = 0
    for j in (first + 2)..<i {
      if j > first + 2 {
        text.write_char('\n')
      }
      if lines[j].contains("-->") {
        arrow_line = j + 1
        break
      }
      text.write_stringview(lines[j])
    }
    if arrow_line > 0 {
      errors.push({
        track,
        line: arrow_line,
        reason: "unexpected_arrow_in_text",
      })
      continue
    }
    used[id] = true
    cues.push({ id, start, stop, text: text.to_string(), })
  }
  { cues, errors, }
}
