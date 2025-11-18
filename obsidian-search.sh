#!/bin/bash

DEFAULT_VAULT_NAME="@@DEFAULT_VAULT_NAME@@"
DEFAULT_VAULT_PATH="@@DEFAULT_VAULT_PATH@@"

HELPERS_PATH="$HOME/.local/share/obsidian-search"

# convert the query from fzf into a working fuzzy regex to be passed to rg
_get_fuzzy_regex() {
  local query="$1"
  echo -n "$query" | python3 -c "import re, sys; print('.*?'.join(map(re.escape, sys.stdin.read().strip())))"
}

# perform the filtering for fzf based on the current query
_fzf_rg_search() {
  local query="$1"

  # create a temp file that will hold the search results and their scores so that we can sort them
  local tempfile=$(mktemp)
  trap "rm -f $tempfile" RETURN  # forcibly remove this file when _fzf_rg_search returns

  if [ -z "$query" ]; then
    # no specific query, so just display everything
    # score doesn't really matter here
    fd . -e md "$VAULT_PATH" |
      awk 'BEGIN { OFS=" "; } {print "999999" OFS $0}' >> "$tempfile"

  else

    local fuzzy_regex=$(_get_fuzzy_regex "$query")
    local escaped_query=$(echo "$query" | sed 's/[][\/.^$*]/\\&/g')
    local query_length=${#query}

    # pass 1: literal content matches
    # These are assigned a high score 900000+ in order to dominate any possible fuzzy matches
    # because those which contain the literal string as-is should be prioritised over anything
    # which just happens to match fuzzily. We'll also count how many times the literal string
    # occurs so that those which more matches can be sorted higher.
    rg -i -n --no-require-git --type md "$escaped_query" "$VAULT_PATH" 2>/dev/null |
      python3 "$HELPERS_PATH/score-pass-01.py" --file "$tempfile"

    # pass 2: fuzzy content matches
    # These are assigned a score inversely dependent on the length of the match. That is, those
    # which longer wildcard expansions (more fuzzy) score lower.
    #
    # Let Q = length of query, M = length of match. Then (M - Q) is the length of the wildcards.
    # Score a match as 1000 / (1 + M - Q), which scores 1000 for a literal match
    # (which will be discarded since it'll be dominated by the pass 1 literal scores)
    # and decreases for fuzzier matches.
    rg -i -P --vimgrep -o --no-require-git --type md "$fuzzy_regex" "$VAULT_PATH" 2>/dev/null |
      python3 "$HELPERS_PATH/score-pass-02.py" --query-length "$query_length" --file "$tempfile"

  fi

  # final sort and deduplication
  # this python script writes back to stdout to be captured by fzf
  python3 "$HELPERS_PATH/score-pass-combine.py" --file "$tempfile"

}

# define a function that will be called for fzf's preview of the given file, using rg to highlight
# matches for the current query
_get_preview() {
  local file="$1"
  local query="$2"

  local escaped_query=$(echo "$query" | sed 's/[][\/.^$*]/\\&/g')
  local fuzzy_regex=$(_get_fuzzy_regex "$query")

  # if the query is empty, there's nothing to grep for, so just show the file as-is
  if [ -z "$query" ]; then
    head -n 50 "$file" | ansiwrap | less -R -F
    return
  fi

  local ansi_cyan='\033[96m'
  local ansi_green='\033[92m'
  local ansi_reset='\033[0m'

  local highlight_pattern="$fuzzy_regex"
  local highlight_colour="$ansi_cyan"

  if rg -q -i --no-require-git "$escaped_query" "$file"; then
    highlight_pattern="$escaped_query"
    highlight_colour="$ansi_green"
  fi

  # redirect rg's stderr to /dev/null to suppress any match limit errors
  # this will forcibly ignore those files, but they're unlikely to be relevant anyway
  # rg is absurdly aggressive with its colouring preferences, so override them with perl
   rg -e "$highlight_pattern" -i -P  --context 3 --color=never  -- "$file" |
     perl -pe "s/($highlight_pattern)/$highlight_colour\1$ansi_reset/gi" |
     ansiwrap |
     less -R -F

}

search_obsidian() {
  local query="$1"

  local funclist="_get_fuzzy_regex _fzf_rg_search _get_preview"
  trap "unset -f $funclist" EXIT

  SELECTED_FILEPATH=$(
    _fzf_rg_search "$query" |
      fzf --ansi \
          --disabled \
          --header "Searching for $query" \
          --layout "reverse" \
          --query "$query" \
          --preview-window "right,50%" \
          --bind "change:reload(bash -c '_fzf_rg_search \"\$@\"' _ {q})" \
          --preview "bash -c '_get_preview \"\$1\" \"\$2\"' _ {} {q}"
  )

  if [ -z "$SELECTED_FILEPATH" ]; then
    # fzf was canceled
    exit 0
  fi

  # 4. Construct the Obsidian URI using the selected filepath
  NOTE_TITLE=$(echo "$SELECTED_FILEPATH" | sed "s|^$VAULT_PATH/||" | sed "s|\.md$||")

  ENCODED_PATH=$(
    echo "$NOTE_TITLE" |
      python3 -c "import sys; from urllib.parse import quote; sys.stdout.write(quote(sys.stdin.read().strip()))" |
      sed 's/\%2F/\//g'
  )

  URI="obsidian://open?vault=$VAULT_NAME&file=$ENCODED_PATH"

  echo "Opening $URI:"
  xdg-open "$URI"

  # clean up
  trap - EXIT
  unset -f $funclist
}


_main() {
  # --- argument parsing ---
  local ARGS=("$@")
  SCRIPT_PATH="$(realpath "$0")"
  VAULT_NAME="$DEFAULT_VAULT_NAME"
  VAULT_PATH="$DEFAULT_VAULT_PATH"

  export -f _fzf_rg_search
  export -f _get_fuzzy_regex
  export -f _get_preview

  # define long options for getopt: vault-path and vault-name require an argument (:)
  TEMP=$(getopt -o v:n: --long vault-path:,vault-name: -n 'os' -- "$@")

  if [ $? != 0 ] ; then
    echo "Error: Argument parsing failed" >&2
    exit 1
  fi

  # set positional params ($1, $2, etc.) to the parsed output, separating options from arguments with --
  eval set -- "$TEMP"

  while true; do
    case "$1" in
      -v|--vault-path)
        VAULT_PATH="$2"; shift 2
        ;;
      -n|--vault-name)
        VAULT_NAME="$2"; shift 2
        ;;
      --) # end of options
        shift
        break
        ;;
      *)
        echo "Internal error in argument parsing."
        exit 1
        ;;
    esac
  done

  # the remaining arguments are the search query
  QUERY="$@"

  # --- input validation ---
  if [ -z "$QUERY" ]; then
    echo "Usage: os [OPTIONS] <query>"
    echo "Options:"
    echo "  -v <path> | --vault-path <path>  - specify the root directory (default: $DEFAULT_VAULT_PATH)"
    echo "  -n <name> | --vault-name <name>  - specify the vault name (default: $DEFAULT_VAULT_NAME)"
    exit 1
  fi

  # --- core logic ---
  export VAULT_PATH
  export VAULT_NAME
  search_obsidian "$QUERY"
}

if [[ "${BASH_SOURCE[0]}" == "$0" ]]; then
  _main "$@"
fi
