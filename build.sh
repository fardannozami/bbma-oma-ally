#!/usr/bin/env bash
# Build script for BBMA Oma Ally EA v1 (plan/architecture.md §11, tasks T0.2).
#
#   ./build.sh link            create symlinks MQL5/<Experts|Include|Indicators|Scripts>/BBMA_v1 -> src/
#                              and MQL5/Files/BBMA_v1 -> specs/acceptance/
#   ./build.sh                 compile every .mq5 in src/ ; fails on any error or warning
#   ./build.sh <file.mq5>...   compile only the given files (paths under src/)
#   ./build.sh run <Script> [Period] [Symbol]
#                              start MT5 (demo account), run Scripts/BBMA_v1/<Script> on a chart,
#                              shut MT5 down and print the script's log lines
set -euo pipefail

MT5_DIR="${MT5_DIR:-$HOME/.wine/drive_c/Program Files/HFM Metatrader 5}"
MQL5_DIR="$MT5_DIR/MQL5"
LINK_NAME="BBMA_v1"
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SRC="$ROOT/src"
LOG_DIR="$ROOT/build-logs"
SUBDIRS=(Experts Include Indicators Scripts)

link() {
  # golden cases: MQL5/Files/BBMA_v1 -> specs/acceptance (read by RunGoldenTests.mq5)
  link_one "$MQL5_DIR/Files/$LINK_NAME" "$ROOT/specs/acceptance"
  for d in "${SUBDIRS[@]}"; do
    link_one "$MQL5_DIR/$d/$LINK_NAME" "$SRC/$d"
  done
}

link_one() {
  local target="$1" source="$2"
  if [[ -L "$target" ]]; then
    echo "ok      $target"
  elif [[ -e "$target" ]]; then
    echo "ERROR   $target exists and is not a symlink; refusing to touch it" >&2
    exit 1
  else
    ln -s "$source" "$target"
    echo "linked  $target -> $source"
  fi
}

run_script() {
  local script="$1" period="${2:-M15}" symbol="${3:-XAUUSD}"
  if pgrep -x terminal64.exe >/dev/null; then
    echo "ERROR   MT5 is already running; close it first" >&2
    exit 1
  fi
  local ini="$MT5_DIR/${LINK_NAME}_run.ini"
  printf '[StartUp]\r\nScript=%s\\%s\r\nSymbol=%s\r\nPeriod=%s\r\nShutdownTerminal=1\r\n' \
    "$LINK_NAME" "$script" "$symbol" "$period" > "$ini"
  local log="$MQL5_DIR/logs/$(date +%Y%m%d).log"
  local before=0
  [[ -f "$log" ]] && before=$(stat -c %s "$log")
  (cd "$MT5_DIR" && WINEDEBUG=-all timeout 300 wine terminal64.exe /portable \
    /config:"${LINK_NAME}_run.ini" >/dev/null 2>&1) || true
  # the experts log is UTF-16LE; print only what this run appended
  tail -c +$((before + 1)) "$log" 2>/dev/null | iconv -f utf-16le -t utf-8 | cut -f3- | grep -F "$script"
}

compile_one() {
  local src_file="$1"                                   # e.g. src/Experts/BBMA_EA.mq5
  local rel="${src_file#"$SRC"/}"                       # Experts/BBMA_EA.mq5
  local sub="${rel%%/*}"                                # Experts
  local rest="${rel#*/}"                                # BBMA_EA.mq5
  local win_file="MQL5\\$sub\\$LINK_NAME\\${rest//\//\\}"   # MetaEditor needs a path relative to MT5_DIR
  local win_log="MQL5\\${LINK_NAME}_build.log"                   # and a log inside MT5_DIR
  local log_file="$LOG_DIR/${rel//\//_}.log"

  mkdir -p "$LOG_DIR"
  rm -f "$log_file" "$MQL5_DIR/${LINK_NAME}_build.log"
  (cd "$MT5_DIR" && WINEDEBUG=-all wine MetaEditor64.exe /portable \
    /compile:"$win_file" /log:"$win_log" >/dev/null 2>&1) || true
  [[ -f "$MQL5_DIR/${LINK_NAME}_build.log" ]] && mv "$MQL5_DIR/${LINK_NAME}_build.log" "$log_file"

  if [[ ! -f "$log_file" ]]; then
    echo "FAIL    $rel (no compile log produced)"
    return 1
  fi
  local text result
  text="$(iconv -f utf-16 -t utf-8 "$log_file" 2>/dev/null || cat "$log_file")"
  result="$(grep -o 'Result: [0-9]* errors, [0-9]* warnings' <<<"$text" | tail -1)"
  if [[ "$result" == "Result: 0 errors, 0 warnings" ]]; then
    echo "PASS    $rel"
  else
    echo "FAIL    $rel (${result:-no result line})"
    grep -E ' (error|warning) ' <<<"$text" | sed 's/^/        /' || true
    return 1
  fi
}

compile() {
  local files=("$@")
  if [[ ${#files[@]} -eq 0 ]]; then
    mapfile -t files < <(find "$SRC/Experts" "$SRC/Indicators" "$SRC/Scripts" -name '*.mq5' | sort)
  fi
  local failed=0
  for f in "${files[@]}"; do
    compile_one "$(realpath "$f")" || failed=1
  done
  [[ $failed -eq 0 ]] && echo "BUILD OK" || { echo "BUILD FAILED"; exit 1; }
}

case "${1:-}" in
  link) link ;;
  run)  shift; run_script "$@" ;;
  *)    compile "$@" ;;
esac
