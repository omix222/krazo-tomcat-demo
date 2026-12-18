#!/bin/bash
# Builds the WAR, unpacks Tomcat 12 to target/tomcat, deploys, checks over HTTP, stops Tomcat.
#   ./verify.sh          build, check, stop
#   ./verify.sh --keep   leave Tomcat running afterwards, to try it in a browser
# PORT=18080 by default. Needs JDK 21+ and Maven; touches nothing outside this folder and ~/.m2.
cd "$(dirname "$0")" || exit 1
PORT="${PORT:-18080}"
BASE="http://localhost:$PORT/krazo-demo/mvc"
OUT=target/verify
PASS=0; FAIL=0

ok()   { PASS=$((PASS+1)); echo "  PASS  $1"; }
ng()   { FAIL=$((FAIL+1)); echo "  FAIL  $1"; }
# check <label> <expected status> <actual status> [<file> <text that must appear>]
check() {
  if [ "$2" != "$3" ]; then ng "$1 (expected HTTP $2, got $3)"; return; fi
  if [ -n "$5" ] && ! grep -qF -- "$5" "$4"; then ng "$1 (HTTP $3, but \"$5\" is missing, see $4)"; return; fi
  ok "$1 (HTTP $3)"
}
get() { curl -s -m 30 -b "$OUT/jar" -c "$OUT/jar" -o "$1" -w '%{http_code}' "${@:2}"; }

JAVA_BIN="${JAVA_HOME:+$JAVA_HOME/bin/}java"
MAJOR=$("$JAVA_BIN" -version 2>&1 | sed -n 's/.*version "\([0-9]*\).*/\1/p' | head -1)
if [ "${MAJOR:-0}" -lt 21 ]; then echo "JDK 21+ is required (found: ${MAJOR:-none})"; exit 1; fi
if curl -s -o /dev/null -m 2 "http://localhost:$PORT/"; then echo "Port $PORT is in use. Try PORT=18081 $0"; exit 1; fi

echo "== Build (the first run downloads Krazo, Tomcat and Maven plugins)"
mvn -B -q -U clean package || { echo "Build failed"; exit 1; }
mkdir -p "$OUT"

export CATALINA_HOME="$PWD/target/tomcat"
export CATALINA_BASE="$CATALINA_HOME"
# The checks read the log, so keep it in English on any system locale
export CATALINA_OPTS="-Duser.language=en -Duser.country=US $CATALINA_OPTS"
chmod +x "$CATALINA_HOME"/bin/*.sh
rm -rf "$CATALINA_HOME"/webapps/*
cp target/krazo-demo.war "$CATALINA_HOME/webapps/"
sed -e "s/port=\"8080\"/port=\"$PORT\"/" -e 's/<Server port="8005"/<Server port="-1"/' \
    "$CATALINA_HOME/conf/server.xml" > "$OUT/server.xml" && cp "$OUT/server.xml" "$CATALINA_HOME/conf/server.xml"

echo "== Versions"
"$JAVA_BIN" -cp "$CATALINA_HOME/lib/catalina.jar:$CATALINA_HOME/bin/tomcat-juli.jar" \
    org.apache.catalina.util.ServerInfo 2>/dev/null | grep -E '^(Server version|Server built|JVM Version)'
unzip -l target/krazo-demo.war | grep -oE '(krazo|jakarta\.mvc|jersey-(server|container-servlet)|weld-servlet|hibernate-validator)[^/ ]*\.jar' | sort | sed 's/^/  /'

echo "== Start Tomcat on port $PORT"
"$CATALINA_HOME/bin/catalina.sh" run > "$OUT/tomcat.log" 2>&1 &
TOMCAT_PID=$!
stop() { kill "$TOMCAT_PID" 2>/dev/null; wait "$TOMCAT_PID" 2>/dev/null; }
trap stop EXIT
for _ in $(seq 1 90); do
  grep -q 'Server startup in' "$OUT/tomcat.log" && break
  kill -0 "$TOMCAT_PID" 2>/dev/null || { echo "Tomcat exited, see $OUT/tomcat.log"; tail -30 "$OUT/tomcat.log"; exit 1; }
  sleep 1
done

echo "== Checks"
s=$(get "$OUT/1.html" "$BASE/hello?name=Duke")
check "Controller + Models + JSP view" 200 "$s" "$OUT/1.html" "Hello, Duke!"
check "Runs on Tomcat 12" 200 "$s" "$OUT/1.html" "Apache Tomcat/12"
check "mvc.uri() builds links" 200 "$s" "$OUT/1.html" 'href="/krazo-demo/mvc/tasks"'

s=$(get "$OUT/2.html" "$BASE/hello?name=%3Cscript%3E")
check "mvc.encoders escapes HTML" 200 "$s" "$OUT/2.html" "Hello, &lt;script&gt;!"

s=$(get "$OUT/3.html" "$BASE/tasks")
check "Form view + JSTL" 200 "$s" "$OUT/3.html" "<h1>Tasks</h1>"
FIELD=$(sed -n 's/.*type="hidden" name="\([^"]*\)".*/\1/p' "$OUT/3.html")
TOKEN=$(sed -n 's/.*type="hidden".*value="\([^"]*\)".*/\1/p' "$OUT/3.html")
if [ -n "$FIELD" ] && [ -n "$TOKEN" ]; then ok "CSRF token is rendered"; else ng "CSRF token is rendered"; fi

s=$(get "$OUT/4.html" --data-urlencode "title=no token" "$BASE/tasks")
check "POST without CSRF token is rejected" 403 "$s"

s=$(get "$OUT/5.html" --data-urlencode "$FIELD=$TOKEN" --data-urlencode "title=" "$BASE/tasks")
check "Validation error reaches BindingResult" 400 "$s" "$OUT/5.html" "title is required"

s=$(get "$OUT/6.html" -D "$OUT/6.headers" --data-urlencode "$FIELD=$TOKEN" --data-urlencode "title=牛乳を買う" "$BASE/tasks")
check "Valid POST redirects (PRG)" 303 "$s"
LOCATION=$(tr -d '\r' < "$OUT/6.headers" | sed -n 's/^[Ll]ocation: //p')
case "$LOCATION" in /*) LOCATION="http://localhost:$PORT$LOCATION";; esac

s=$(get "$OUT/7.html" "$LOCATION")
check "@RedirectScoped bean survives the redirect" 200 "$s" "$OUT/7.html" 'id="flash">Added: 牛乳を買う<'
check "UTF-8 form data is stored and listed" 200 "$s" "$OUT/7.html" "<li>牛乳を買う</li>"

s=$(get "$OUT/8.html" "$BASE/tasks")
if [ "$s" = 200 ] && ! grep -q 'id="flash"' "$OUT/8.html"; then ok "@RedirectScoped bean is gone on the next request"; else ng "@RedirectScoped bean is gone on the next request (HTTP $s)"; fi

if grep -q 'SEVERE' "$OUT/tomcat.log"; then ng "No SEVERE entries in the Tomcat log"; grep -m5 SEVERE "$OUT/tomcat.log"; else ok "No SEVERE entries in the Tomcat log"; fi

echo "== Result: $PASS passed, $FAIL failed   (log: $OUT/tomcat.log)"
if [ "$1" = "--keep" ]; then
  echo "Tomcat is running: $BASE/hello   Press Ctrl+C to stop."
  wait "$TOMCAT_PID"
fi
[ "$FAIL" -eq 0 ]
