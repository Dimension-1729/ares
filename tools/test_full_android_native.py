"""Run native Kotlin regressions with exactly the full profile's matching flags."""
import base64
from pathlib import Path
import subprocess
from tools.build_full_android_candidate import ROOT, build_configuration, prepare_dependencies


def main():
    import argparse
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--runtime-cache',type=Path,required=True)
    args=parser.parse_args()
    prepare_dependencies(root=ROOT)
    env, command=build_configuration(proof=True,cache=args.runtime_cache)
    definitions=','.join(base64.b64encode(arg.split('=',1)[1].encode()).decode()
                         for arg in command if arg.startswith('--dart-define='))
    subprocess.run(['./gradlew',':app:testDebugUnitTest',':local-runtime-android:testDebugUnitTest',
                    '-Pdart-defines='+definitions,'--no-daemon','--max-workers=2'],
                   cwd=ROOT/'android',env=env,check=True)

if __name__=='__main__': main()
