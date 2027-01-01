import unittest
from score_events import score


class EventChecks(unittest.TestCase):
    def test_duplicate_and_order(self):
        result = score([("a", 1), ("a", 2)], [("a", 2.1), ("a", 1), ("a", 1.1)], .2)
        self.assertEqual((result["hits"], result["extras"], result["misses"]), (2, 1, 0))

    def test_clip_and_type(self):
        result = score([(("a","L"), 2)], [(("b","L"), 2), (("a","R"), 2)], .5)
        self.assertEqual(result["hits"], 0)
        self.assertEqual(result["misses"], 1)

    def test_empty(self):
        self.assertIsNone(score([], [], .5)["recall"])
        with self.assertRaises(ValueError):
            score([], [], -1)


if __name__ == "__main__":
    unittest.main()
