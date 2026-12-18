import tempfile
import unittest
from pathlib import Path

from scripts.check_examples import check_grid


class CompletionTests(unittest.TestCase):
    def setUp(self):
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.file = Path(folder.name) / "retention.csv"
        self.header = "Target,Loss,Groups,Minimum,MeanPlan,MeanChance,JointPlan,JointChance\n"
        self.rows = [f"0.8,{n/100},1,1,1,{1-n/100},2,0.98\n" for n in range(31)]
        self.grid = [[[80, 1, 1, [[1, 1-n/100, 2, 0.98] for n in range(31)]]]]
        self.file.write_text(self.header + "".join(self.rows))

    def test_equal(self):
        check_grid(self.file, self.grid)

    def test_wrong_value(self):
        self.grid[0][0][3][12][0] = 8
        with self.assertRaisesRegex(ValueError, "differ"):
            check_grid(self.file, self.grid)

    def test_missing_stop(self):
        del self.rows[19]
        self.file.write_text(self.header + "".join(self.rows))
        with self.assertRaisesRegex(ValueError, "unordered"):
            check_grid(self.file, self.grid)
