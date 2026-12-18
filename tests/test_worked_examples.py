import unittest

from scripts.check_examples import check_packages


class PackageCheckTest(unittest.TestCase):
    def setUp(self):
        self.registry = {
            "infercalcR": "https://github.com/CTTIR/infercalcR",
            "yardstick": "",
        }

    def test_namespace_and_import(self):
        check_packages("library(infercalcR)\nyardstick::accuracy_vec(x, y)", self.registry)
        check_packages("library('yardstick')\nx <- spectral_library(cbind(a,b))", self.registry)

    def test_local_package_alone(self):
        with self.assertRaisesRegex(ValueError, "external"):
            check_packages("library(infercalcR)\n# yardstick::accuracy_vec(x, y)", self.registry)

    def test_optional_dependency(self):
        with self.assertRaisesRegex(ValueError, "plotly"):
            check_packages('requireNamespace("plotly", quietly = TRUE)', self.registry)
