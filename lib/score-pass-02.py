from argparse import ArgumentParser
from collections import defaultdict
from pathlib import Path
from io import StringIO
import sys


def main():
    parser = ArgumentParser()
    parser.add_argument("-q", "--query-length", type=int, required=True, help="the length of the literal query")
    parser.add_argument("--file", type=Path, help="the file to write to, if not stdin")
    args = parser.parse_args()

    buffer = StringIO()
    if args.file and args.file.exists():
        buffer.write(args.file.read_text())

    scores: dict[str, int] = defaultdict(int)
    for line in sys.stdin.readlines():
        filename, _, _, match = line.split(':', maxsplit=3)
        scores[filename] += 1000 / (1 + len(match) - args.query_length)

    for filename, score in scores.items():
        buffer.write(f'{score:06.0f}: {filename}\n')

    if args.file:
        args.file.write_text(buffer.getvalue())
    else:
        print(buffer.getvalue())

if __name__ == "__main__":
    main()
