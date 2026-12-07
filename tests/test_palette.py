"""Cross-consumer checks prevent packaged theme assets drifting from shared roles."""
import importlib.machinery
import importlib.util
from pathlib import Path
import unittest

REPO = Path(__file__).resolve().parents[1]


def load_rex_theme_generator():
    path = REPO / 'scripts/generate-rex-themes'
    loader = importlib.machinery.SourceFileLoader('generate_rex_themes', str(path))
    spec = importlib.util.spec_from_loader(loader.name, loader)
    module = importlib.util.module_from_spec(spec)
    loader.exec_module(module)
    return module


class PackagedPalette(unittest.TestCase):
    def test_both_rex_ghostty_themes_match_the_shared_palette(self):
        generator = load_rex_theme_generator()
        palettes = generator.load_palettes()
        for variant, colors in palettes.items():
            with self.subTest(variant=variant):
                path = REPO / f'rex/themes/dotdotdot-rose-pine-{variant}'
                self.assertEqual(path.read_text(), generator.render_ghostty_theme(colors))
