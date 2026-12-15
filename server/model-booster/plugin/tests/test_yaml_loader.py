"""The dashboard's 3.14 runtime has ruamel.yaml but no PyYAML; the loader must work with either."""
import builtins
import unittest

from model_booster import runtime

DOC = """model:
  default: claude-opus-5-5[1m]
  provider: claude-subscription-directsdk-experimental
agent:
  reasoning_overrides:
    gpt-6.1-sol-900k: high
"""


def _has(mod):
    try:
        __import__(mod)
    except ImportError:
        return False
    return True


@unittest.skipUnless(_has("yaml") and _has("ruamel.yaml"), "needs both PyYAML and ruamel.yaml")
class LoaderTests(unittest.TestCase):
    def test_pyyaml_and_ruamel_agree(self):
        with_pyyaml = runtime._yaml_load(DOC)
        real_import = builtins.__import__

        def no_pyyaml(name, *a, **k):
            if name == "yaml":
                raise ImportError("no PyYAML here")
            return real_import(name, *a, **k)

        builtins.__import__ = no_pyyaml
        try:
            with_ruamel = runtime._yaml_load(DOC)
        finally:
            builtins.__import__ = real_import
        self.assertEqual(with_pyyaml, with_ruamel)
        self.assertEqual(with_ruamel["model"]["default"], "claude-opus-5-5[1m]")
        self.assertIsInstance(with_ruamel["agent"]["reasoning_overrides"], dict)


if __name__ == "__main__":
    unittest.main()
