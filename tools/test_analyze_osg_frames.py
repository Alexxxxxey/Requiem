import io
import unittest

from analyze_osg_frames import analyze


def block(stream, frame, attributes):
    return f"Stats {stream} FrameNumber {frame}\n" + "".join(
        f"    {label}\t{value}\n" for label, value in attributes.items()
    )


class FrameStatsTest(unittest.TestCase):
    def test_multiple_cameras_and_window(self):
        trace = []
        for frame, duration in enumerate((0, .010, .030, .050)):
            trace.append(block("Viewer", frame, {
                "Reference time": frame, "Frame duration": duration, "Frame rate": 999,
                "lua_time_taken": .005, "physicsworker_time_taken0": .002,
                "physicsworker_time_begin0": 100,
            }))
            trace.append(block("Camera", frame, {"Cull traversal time taken": .004}))
            trace.append(block("Camera", frame, {"Cull traversal time taken": .003, "GPU draw time taken": .009}))
        trace_lines = "".join(trace).splitlines()
        stats = analyze(trace_lines, 1, 3)
        self.assertEqual((stats["trace_frames"], stats["window_frames"]), (4, 2))
        self.assertEqual(stats["average_fps"], 50)
        self.assertEqual(stats["over_budget_fraction"], .5)
        self.assertEqual(stats["frame"]["median_ms"], 20)
        self.assertEqual(stats["frame"]["p95_ms"], 29)
        self.assertAlmostEqual(stats["frame"]["p99_ms"], 29.8)
        self.assertEqual(stats["worst_frame"], {"frame": 2, "reference_s": 2})
        timers = {(x["stream"], x["occurrence"], x["timer"]): x["mean_ms"] for x in stats["timers"]}
        self.assertEqual(timers, {
            ("Viewer", 1, "lua_time_taken"): 5, ("Viewer", 1, "physicsworker_time_taken0"): 2,
            ("Camera", 1, "Cull traversal time taken"): 4, ("Camera", 2, "Cull traversal time taken"): 3,
            ("Camera", 2, "GPU draw time taken"): 9,
        })
        self.assertEqual(analyze(trace_lines)["frames_without_positive_duration"], 1)

    def test_absent_gpu_and_incomplete_rows(self):
        trace = block("Viewer", 1, {"Reference time": 0, "Frame duration": .021})
        partial = block("Camera", 2, {"Draw traversal time taken": .003})
        stats = analyze(io.StringIO(trace + partial))
        self.assertEqual(stats["frames_without_reference"], 1)
        self.assertEqual(stats["timers"], [])
        self.assertEqual(stats["frame"]["p99_ms"], 21)
        with self.assertRaisesRegex(ValueError, "no positive"):
            analyze(io.StringIO(partial))
        with self.assertRaisesRegex(ValueError, "window"):
            analyze(io.StringIO(trace), 1, 2)

    def test_native_rounded_sixty_fps_duration(self):
        trace = block("Viewer", 1, {"Reference time": 1.0, "Frame duration": .0166667})
        self.assertEqual(analyze(io.StringIO(trace))["over_budget_frames"], 1)


if __name__ == "__main__":
    unittest.main()
