"""Check that this computer's Python can install the course's packages.

Run it any time:   python check_setup.py
It only looks. It never installs or changes anything.
"""
import platform
import sys
import sysconfig

OLDEST = (3, 11)
NEWEST = (3, 14)


def find_problems(version, is_64bit, platform_tag):
    """Return a list of plain-words problems. An empty list means all good."""
    problems = []
    if version < OLDEST:
        problems.append("This Python is too old for the course.")
    elif version > NEWEST:
        problems.append("This Python is too new: some packages (like pandas for "
                        "Chapter 04) have no ready-made version for it yet.")
    if not is_64bit:
        problems.append("This is 32-bit Python. The course needs 64-bit.")
    if platform_tag == "win-arm64":
        problems.append("This is the ARM version of Python. On Windows, Chapter 04 "
                        "needs the 64-bit Intel/AMD (x64) version. It runs fine on ARM PCs.")
    return problems


def main():
    print("Python:  " + platform.python_version())
    print("Program: " + sys.executable)
    toolbox_on = sys.prefix != sys.base_prefix
    print("Toolbox (venv): " + ("on" if toolbox_on else "off (fine in Chapter 01)"))

    problems = find_problems(sys.version_info[:2], sys.maxsize > 2**32,
                             sysconfig.get_platform())
    if problems:
        print("\nNOT READY")
        for problem in problems:
            print(" - " + problem)
        print("\nFix: install 64-bit Python 3.13 (Chapter 01, Step 1). Then delete the "
              "chapter's venv folder and make it again with Python 3.13.")
        return 1
    print("\nREADY: this Python works for the course.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
