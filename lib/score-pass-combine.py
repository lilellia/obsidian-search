from argparse import ArgumentParser
from operator import itemgetter
from pathlib import Path
import sys

def main():
    parser = ArgumentParser()
    parser.add_argument("--file", type=Path, help="the path to read data from", required=True)
    args = parser.parse_args()

    scores: dict[str, int] = {}

    if not args.file.exists():
        sys.exit(0)

    for line in args.file.read_text().splitlines():
        score, filename = line.split(':', maxsplit=1)
        score = int(score.lstrip('0'))

        scores[filename] = max(scores.get(filename, 0), score)

    for filename, _ in sorted(scores.items(), key=itemgetter(1), reverse=True):
        print(filename.strip())


if __name__ == "__main__":
    main()
