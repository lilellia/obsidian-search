from argparse import ArgumentParser
from collections import defaultdict
from io import StringIO
from pathlib import Path
import sys

def main():
    parser = ArgumentParser()
    parser.add_argument("--file", type=Path, help="the file to write results to, if not stdin")
    args = parser.parse_args()

    buffer = StringIO()

    if args.file is not None and args.file.exists():
        buffer.write(args.file.read_text())

    lines = sys.stdin.readlines()

    counts: dict[str, int] = defaultdict(int)
    for line in lines:
        filename = line.split(':')[0]
        counts[filename] += 1

    for filename, count in counts.items():
        buffer.write(f'{900000+count:06d}: {filename}\n')

    if args.file:
        args.file.write_text(buffer.getvalue())
    else:
        print(buffer.getvalue())


if __name__ == "__main__":
    main()
