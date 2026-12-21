# Summarize nono's audit events (one JSON object per line, on input) as
# one line for the dossier's logs/network, to see what normal looks
# like before we set limits: the requests, the distinct places nono
# refused (skipping clients that just gave up on its TLS interception),
# and, per host, the bytes sent in URL queries, where an agent could
# smuggle data out. Prints nothing if there were no requests.
# nono records an intercepted request as its tunnel's CONNECT, the
# request, and its response (with a status); we count only the request.
[inputs | .. | objects | select(has("decision") and has("target"))
  | select(.status == null)
  | select(.mode != "connect_intercept" or .method != "CONNECT" or (.decision | tostring | test("den"; "i")))]
| select(length > 0)
| (map(select((.decision | tostring | test("den"; "i"))
    and ((.reason // "") | tostring | test("tls handshake") | not))
    | "\(.target):\(.port)") | unique) as $refused
| (map(select(.path | tostring | contains("?")))
    | group_by(.target)
    | map({h: .[0].target, n: (map(.path | sub("^[^?]*\\?"; "") | length) | add)})
    | sort_by(-.n) | map("\(.h) \(.n)")) as $query
| "\($t) \(length) requests; \($refused | length) refused: \($refused | join(" ")); query bytes: \($query | join(", "))"
