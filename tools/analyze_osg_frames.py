#!/usr/bin/env python3
"""Summarize an OpenMW OPENMW_OSG_STATS_FILE export. Times in the input are seconds."""
import argparse
from collections import defaultdict
import json
import math
import re
import statistics


HEADER = re.compile(r"^Stats (.*?) FrameNumber (\d+)$")
OSG_TIMERS = {
    "Update traversal time taken", "Rendering traversals time taken",
    "Cull traversal time taken", "Draw traversal time taken", "GPU draw time taken",
}
BUDGET_MS = 1000 / 60


def relevant(label):
    if label in OSG_TIMERS or label in {"Reference time", "Frame duration"}:
        return True
    key = label.lower()
    return key.startswith(("lua", "physics", "mechanics")) and "_time_taken" in key


def read_frames(lines):
    frames = defaultdict(dict)
    last_frame = {}
    source = None
    for line in lines:
        line = line.strip()
        if line.startswith("Stats "):
            header = HEADER.fullmatch(line)
            if not header:
                raise ValueError(f"unrecognized OSG frame header: {line}")
            stream, number = header.groups()
            number = int(number)
            if number < last_frame.get(stream, -1):
                raise ValueError("frame number restarted; supply one OpenMW run per file")
            last_frame[stream] = number
            blocks = frames[number]
            ordinal = 1
            while (stream, ordinal) in blocks:
                ordinal += 1
            source = blocks[(stream, ordinal)] = {}
        elif source is not None:
            label, sep, raw = line.rpartition("\t")
            if sep and relevant(label):
                value = float(raw)
                if math.isfinite(value):
                    source[label] = value
    return frames


def summarize(samples):
    samples = sorted(samples)
    # Linear interpolation at (N-1)*p, including a one-frame window.
    def percentile(p):
        rank = (len(samples) - 1) * p
        low = math.floor(rank)
        return samples[low] + (samples[math.ceil(rank)] - samples[low]) * (rank - low)

    return {
        "samples": len(samples), "mean_ms": statistics.fmean(samples),
        "median_ms": statistics.median(samples), "p95_ms": percentile(.95),
        "p99_ms": percentile(.99), "worst_ms": samples[-1],
    }


def analyze(lines, start=None, end=None):
    if any(v is not None and not math.isfinite(v) for v in (start, end)):
        raise ValueError("window bounds must be finite reference times")
    if start is not None and end is not None and start >= end:
        raise ValueError("--end must be greater than --start")
    frames = read_frames(lines)
    durations = []
    timings = defaultdict(list)
    selected = 0
    timed = 0
    worst_frame = None
    worst_duration = -1
    for number, blocks in frames.items():
        clocks = [block for block in blocks.values() if "Reference time" in block]
        if not clocks:
            continue
        if len(clocks) != 1:
            raise ValueError(f"frame {number} has multiple reference clocks")
        clock = clocks[0]
        reference = clock["Reference time"]
        timed += 1
        if (start is not None and reference < start) or (end is not None and reference >= end):
            continue
        selected += 1
        duration = clock.get("Frame duration", 0) * 1000
        if duration <= 0:
            continue
        durations.append(duration)
        if duration > worst_duration:
            worst_duration = duration
            worst_frame = {"frame": number, "reference_s": reference}
        for (stream, ordinal), block in blocks.items():
            for name, value in block.items():
                if name not in {"Reference time", "Frame duration"} and value >= 0:
                    timings[(stream, ordinal, name)].append(1000 * value)
    if not durations:
        raise ValueError("no positive Frame duration with Reference time in this window; enable frame_rate capture")
    over = sum(ms > BUDGET_MS for ms in durations)
    return {
        "trace_frames": len(frames), "frames_without_reference": len(frames) - timed,
        "window_s": {"start_inclusive": start, "end_exclusive": end}, "window_frames": selected,
        "frames_without_positive_duration": selected - len(durations), "frame": summarize(durations),
        "average_fps": 1000 * len(durations) / math.fsum(durations),
        "frame_budget_ms": BUDGET_MS, "over_budget_frames": over, "over_budget_fraction": over / len(durations),
        "worst_frame": worst_frame,
        "timers": [
            {"stream": stream, "occurrence": ordinal, "timer": name, **summarize(values)}
            for (stream, ordinal, name), values in sorted(timings.items())
        ],
    }


def main():
    parser = argparse.ArgumentParser(description=__doc__, epilog=(
        "The 60 FPS budget is exactly 1000/60 ms. Native decimal rounding can move a "
        "borderline frame across this threshold. GPU timings require a GPU timer in the trace."
    ))
    parser.add_argument("trace", help="native OSG statistics text file from one game run")
    parser.add_argument("--start", type=float, help="first included Reference time (seconds)")
    parser.add_argument("--end", type=float, help="first excluded Reference time (seconds)")
    args = parser.parse_args()
    try:
        with open(args.trace, encoding="utf-8") as lines:
            result = analyze(lines, args.start, args.end)
    except (OSError, ValueError) as error:
        parser.exit(1, f"{parser.prog}: {error}\n")
    print(json.dumps(result, indent=2, allow_nan=False))


if __name__ == "__main__":
    main()
