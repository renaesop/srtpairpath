# SrtPairPath

An offline, timing-only alignment library and reviewer for two SRT tracks, written in MoonBit. Inspect one-to-many cuts, gaps and timing drift without uploading or retiming the original files. The bundled UI is in Simplified Chinese. The CLI emits JSON or TSV.

一份字幕把一句拆成两条，另一份多出一行，逐行对照就会一直错位。SrtPairPath 沿两条时间轴寻找总代价最低的配对路径。它保留原序号，指出拆分、合并、未配对和时间偏移，供人工复核。它不判断译文内容是否正确。

## Quick start · 本地运行

Use a recent MoonBit toolchain and Node.js 22 or newer. Tested with moon 0.1.20261207 and Node.js 24.20.0. The core uses the standard library. No application dependencies or API key.

```sh
moon build --target js --release
node tools/build-web.mjs
node srtpairpath.mjs examples/harbor.en.srt examples/harbor.zh.srt
node srtpairpath.mjs --markers examples/harbor.en.srt examples/harbor.zh.srt > review.tsv
```

直接打开生成的 `dist/srtpairpath.html`。选择原文和译文两个文件，点击「只看待复核」。浏览器在本地运行，重置或关闭页面会清除已载入的轨道。文件名和内容均不需要交给服务器。完整 JSON 保留原文和译文，请谨慎分享。TSV 清单只保留问题类型、编号和时间，便于交给时间轴编辑。

For the sample, expect five groups, four flagged at the default 250 ms tolerance. Increase tolerance to 500 ms and only three groups remain flagged. Open the JSON to inspect the original cue text. Numbers in the TSV always refer to the source files.

| Source IDs | Target IDs | Finding |
| --- | --- | --- |
| 1 | 11 | Starts 20 ms later, ends 10 ms later, within tolerance |
| 2 | 12, 13 | Split across two cues |
| 3 | — | Check whether the line “Wait!” is missing |
| 4, 5 | 14 | Two cues condensed into one |
| 6 | 15 | Starts 400 ms later and ends 390 ms later |

## Interface

```text
node srtpairpath.mjs [--markers] source.srt target.srt [target-delay-ms] [tolerance-ms]
```

A positive delay means the target runs late. A 450 ms setting subtracts 450 ms from target times during alignment only. Reported times on the individual cues remain original. Start and end deltas describe the residual difference after correction. Tolerance affects the review flag only. Defaults are 0 and 250 ms. The CLI exits with code 2 for invalid input. Parse errors include the track and 1-based line, with 0 for global errors. Marker mode suppresses invalid partial output.

MoonBit callers can import the package from a local checkout in their workspace. The generated [public interface](pkg.generated.mbti) and [consumer test](api_test.mbt) show the exposed types.

```mbt
let report = @srtpairpath.inspect_tracks(source_text, target_text, 0, 250)
if report.errors.is_empty() {
  for pair in report.pairs {
    if pair.review {
      println(pair.kind)
    }
  }
}
```

- `inspect_tracks` returns an Audit with parsed tracks, errors, ordered pairs, cost and optional clock suggestion. Errors suppress alignment. Each valid cue ID is consumed exactly once.
- `suggest_delay` matches cue durations that are unique on both sides. At least three matches and a strict majority of all matches must lie within 40 ms of the median shift. A shift outside the allowed delay range still counts in the vote. For an even number of matches the median is the mean of the middle two shifts. The estimator checks support before rounding toward zero, so exchanging the tracks reverses the sign of the suggested correction. A median beyond ±600,000 ms produces no suggestion. With few anchors or different edits the estimate can be absent or wrong. The UI waits for an explicit click to use it.
- `audit` is the JSON bridge exported to JavaScript. Both interfaces use the same MoonBit parser and aligner. The front ends add the requested tolerance to the report.

## Alignment and boundaries

Each cell in the dynamic program represents two prefixes. The algorithm considers steps of sizes (1,1), (1,2), (2,1), (1,0) and (0,1), in that tie order. Matched steps cost the absolute start and end deltas in ms, plus 380 for a split or join. A gap costs 1300. A match must overlap at least half of the shorter interval. A grouped step also requires consecutive, non-overlapping pieces separated by at most 500 ms, each meeting the overlap rule. Backtracking recovers a monotone path. Time and storage for alignment are O(nm). The chosen cost is a heuristic, not a measure of translation quality.

Use numbered UTF-8 SRT blocks separated by blank lines. IDs must be unique and contain one to eight decimal digits. Use two-digit hours and three-digit milliseconds. Both comma and period separators work. Start times must be nondecreasing. Text containing the time arrow is rejected as a possible missing separator. A single empty track is allowed. There is no support for WebVTT, markup rendering, text similarity, crossing matches, variable frame rate correction or groups larger than two.

The browser and CLI limit each input to 8,000,000 bytes. The core limits each track to 2,000,000 UTF-16 units and 4,000 cues, with at most 4,000,000 cells including the zero row and column. The delay range is ±600,000 ms and tolerance is 0–60,000 ms. Split long films at a common scene boundary.

## Verification

```sh
sh tools/verify.sh
# Optional browser checks in a Python virtual environment
python3 -m pip install playwright
python3 -m playwright install chromium
sh tools/verify.sh --browser
```

The suite checks both JS and Wasm GC, then compares the JavaScript build against a separate exhaustive enumerator for 1,000 deterministic small inputs. It checks full paths, an identical 1,600-cue pair and rejection of oversized matrices. Browser checks cover two viewport widths, invalid data, literal HTML-like subtitles, paging, delay suggestions, offline operation and agreement with CLI downloads. To use an existing Chromium binary set CHROME_BIN. To keep test reports and screenshots set CHECK_OUTPUT to a directory outside the checkout.

## License and authorship

[MIT](LICENSE). The implementation, sample dialogue, tests and documentation were developed with OpenAI Codex assistance. The fixture is synthetic. No private subtitle files are included.
