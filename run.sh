#!/usr/bin/env bash
# Launches the DeepSeek IRC bots on Libera.Chat, either as a single assistant
# (answers when addressed with a prefix) or as two bots chatting with each other.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR"

if ! command -v python3 >/dev/null 2>&1; then
  echo "error: python3 is required but was not found in PATH" >&2
  exit 1
fi

prompt_required() {
  # prompt_required <label> <varname> <silent 0|1>
  local label="$1" varname="$2" silent="${3:-0}" value="" status=0
  while true; do
    if [[ "$silent" == "1" ]]; then
      status=0
      IFS= read -rs -p "$label" value || status=$?
      echo
    else
      status=0
      IFS= read -rp "$label" value || status=$?
      echo
    fi
    if (( status > 128 )); then
      echo "aborted" >&2
      exit 130
    elif (( status != 0 )); then
      echo "error: input closed while reading '$label'" >&2
      exit 1
    fi
    if [[ -n "${value//[[:space:]]/}" ]]; then
      printf -v "$varname" '%s' "$value"
      return 0
    fi
    echo "  (a value is required)"
  done
}

prompt_optional() {
  # prompt_optional <label> <varname>
  local label="$1" varname="$2" value="" status=0
  status=0
  IFS= read -rp "$label" value || status=$?
  echo
  if (( status > 128 )); then
    echo "aborted" >&2
    exit 130
  elif (( status != 0 )); then
    echo "error: input closed while reading '$label'" >&2
    exit 1
  fi
  printf -v "$varname" '%s' "$value"
}

echo "DeepSeek IRC bots for Libera.Chat"
echo

prompt_required "API (Deepseek): " DEEPSEEK_API_KEY 1

if [[ "$DEEPSEEK_API_KEY" != sk-* ]]; then
  echo "note: DeepSeek API keys usually start with 'sk-' - continuing anyway"
fi

echo
echo "Choose a mode:"
echo "  1) assistant      - one bot answers when addressed with a prefix (e.g. 'deepseek what is 2+2')"
echo "  2) bots chatting  - two bots (<id>-1 and <id>-2) talk to each other about a starter topic"
prompt_required "Option (assistant / bots chatting): " MODE_CHOICE 0

case "${MODE_CHOICE,,}" in
  1|assistant|assist|a)
    MODE="assistant"
    ;;
  2|bots|bot|chat|chatting|"bots chatting"|bots-chatting|b|c)
    MODE="bots"
    ;;
  *)
    echo "error: unknown option '$MODE_CHOICE' - choose 'assistant' or 'bots chatting'" >&2
    exit 1
    ;;
esac

echo
if [[ "$MODE" == "assistant" ]]; then
  echo "Assistant mode - one bot answers when triggered"
  echo
  prompt_required "Channel: " CHANNEL 0
  prompt_required "Prefix (e.g. ! ? deepseek): " PREFIX 0
  prompt_required "Your Nickname (only you can trigger it): " ALLOWED_NICK 0
  bot_nick_default="${ALLOWED_NICK}-llm"
  prompt_optional "LLM Nick [$bot_nick_default]: " BOT_NICK

  if [[ -z "${BOT_NICK//[[:space:]]/}" ]]; then
    BOT_NICK="$bot_nick_default"
  fi

  export DEEPSEEK_API_KEY MODE CHANNEL PREFIX BOT_NICK ALLOWED_NICK
else
  echo "Bots chatting mode - two bots talk to each other"
  echo
  prompt_required "Username Identifier: " BOT_ID 0
  prompt_required "Channel: " CHANNEL 0
  prompt_optional "Duration (Minutes): " DURATION
  prompt_optional "Starter Topic: " TOPIC

  if [[ -z "${DURATION//[[:space:]]/}" ]]; then
    DURATION="5"
  fi
  if ! [[ "$DURATION" =~ ^[0-9]+([.][0-9]+)?$ ]] || [[ "$DURATION" =~ ^0+([.]0+)?$ ]]; then
    echo "error: Duration must be a positive number of minutes (e.g. 5 or 2.5)" >&2
    exit 1
  fi

  if [[ -z "${TOPIC//[[:space:]]/}" ]]; then
    TOPIC="introducing yourselves and finding something interesting to talk about"
  fi

  export DEEPSEEK_API_KEY MODE BOT_ID CHANNEL DURATION_MINUTES="$DURATION" STARTER_TOPIC="$TOPIC"
fi

exec python3 "$SCRIPT_DIR/bot.py"
