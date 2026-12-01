#!/bin/bash
# Fake claude CLI for QuadDriverTests. Echoes every stdin line back as
# {"type":"system","subtype":"fake_stdin","line":<the line>} so tests can assert exactly what the driver wrote,
# answers initialize/interrupt, and plays fixture lines from $FAKE_FIXTURES according to $FAKE_SCENARIO.

fixtures="$FAKE_FIXTURES"
session="5a559fd9-0fe3-4f67-8f37-beab2ee8bfb4"
# A raw U+2028 LINE SEPARATOR: valid inside a JSON string, must not split a line.
LS=$(printf '\342\200\250')
emit() { printf '%s\n' "$1"; }
fixture() { sed -n "${2}p" "$fixtures/$1.jsonl"; }
result() { emit "{\"type\":\"result\",\"subtype\":\"$1\",\"is_error\":false,\"result\":\"$2\",\"session_id\":\"$session\"}"; }
success() { emit "{\"type\":\"control_response\",\"response\":{\"subtype\":\"success\",\"request_id\":\"$1\",\"response\":$2}}"; }

if [ "$1 $2" = "auth status" ]; then
	emit '{"loggedIn":true,"authMethod":"claude.ai","apiProvider":"firstParty"}'
	exit 0
fi

case "$FAKE_SCENARIO" in
	delayed-exit) trap '' TERM ;;
	crash) echo "fatal: something broke" >&2; exit 3 ;;
	args) emit "{\"type\":\"system\",\"subtype\":\"fake_args\",\"cwd\":\"$PWD\",\"args\":\"$*\",\"api_key\":\"${ANTHROPIC_API_KEY:-}\"}" ;;
esac

on_user() {
	emit "{\"type\":\"system\",\"subtype\":\"init\",\"cwd\":\"$PWD\",\"session_id\":\"$session\",\"tools\":[],\"model\":\"fake\"}"
	case "$FAKE_SCENARIO" in
		turn) cat "$fixtures/stream-turn-synthesized.jsonl" ;;
		permission) fixture control-can-use-tool-synthesized 1 ;;
		cancel) fixture control-can-use-tool-synthesized 2; fixture control-can-use-tool-synthesized 3 ;;
		unknown) fixture control-can-use-tool-synthesized 4 ;;
		malformed) emit "this is not json"; emit "{\"type\":\"result\",\"subtype\":\"success\",\"is_error\":false,\"result\":\"a${LS}b\"}" ;;
	esac
}

on_response() {
	case "$1" in
		*'"behavior":"allow"'*) result success allowed ;;
		*'"behavior":"deny"'*) result success denied ;;
		*) result success error-received ;;
	esac
}

while IFS= read -r line; do
	emit "{\"type\":\"system\",\"subtype\":\"fake_stdin\",\"line\":$line}"
	id=$(sed -E 's/.*"request_id":"([^"]*)".*/\1/' <<<"$line")
	case "$line" in
		*'"subtype":"initialize"'*) success "$id" "{\"commands\":[],\"models\":[{\"value\":\"haiku\"}],\"pid\":$$}" ;;
		*'"subtype":"interrupt"'*) success "$id" '{"still_queued":[]}'; result error_during_execution interrupted ;;
		*'"type":"control_request"'*) emit "{\"type\":\"control_response\",\"response\":{\"subtype\":\"error\",\"request_id\":\"$id\",\"error\":\"Unsupported\"}}" ;;
		*'"type":"control_response"'*) on_response "$line" ;;
		*'"type":"user"'*) on_user ;;
	esac
done

# stdin closed: a well-behaved CLI exits; "stubborn" keeps running until terminated.
[ "$FAKE_SCENARIO" = "delayed-exit" ] && sleep 0.5
[ "$FAKE_SCENARIO" = "stubborn" ] && exec sleep 30 </dev/null
exit 0
