import unittest

from scripts.check_articles import Body
from scripts.check_examples import Exercise


class PracticeCheck(unittest.TestCase):
    def test_supplement_does_not_change_article_length(self):
        intro = '<main><p>Read the article first.</p>'
        lesson = '<div class="practice-check" data-exclude-editorial><p>Exercise</p><details>Answer</details></div>'
        lengths = []
        for supplement in ('', lesson):
            body = Body()
            body.feed(intro + supplement + '<p>Finish the article here.</p></main>')
            lengths.append(body.length())
        self.assertEqual(lengths[0], lengths[1])

    def test_practice_needs_a_boundary(self):
        with self.assertRaisesRegex(ValueError, 'separate text boundary'):
            Exercise().feed('<div class="practice-check">Try again</div>')

    def test_collect_table_digest(self):
        page = Exercise()
        page.feed('<div class="practice-check" data-exclude-editorial>'
                  '<pre data-comparison-sha256="sample">mean(x)</pre></div>')
        self.assertEqual(page.exercises, 1)
        self.assertEqual(page.checksums, ['sample'])
