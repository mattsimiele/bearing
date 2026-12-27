#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
tmp=$(mktemp -d)
trap 'rm -f "$tmp/main.swift" "$tmp/run"; rmdir "$tmp"' EXIT
echo 'import Foundation' > "$tmp/main.swift"
sed -n '/^private let areas =/,/^enum SyncIssue:/p' Bearing.swift >> "$tmp/main.swift"
cat >> "$tmp/main.swift" <<'SWIFT'
let source = #"{"tasks":[{"name":"Payroll","list":"Day","date":"2099-01-31","due":"2099-02-01","time":"09:15","minutes":45,"area":6,"repeat":5}],"habits":[{"name":"Read","log":{"2099-01-31":true}}],"library":[{"title":"Study","series":"PNT","body":"Result","date":"2099-01-01","where":"p. 2","type":"Notes","url":"","why":""}],"sessions":[{"i":1,"start":1000}],"notes":{}}"#
let planner = try JSONDecoder().decode(Planner.self,from:Data(source.utf8))
let feb = planner.tasks[0].successor()!
precondition(feb.date=="2099-02-28" && feb.due=="2099-03-01")
precondition(feb.successor()?.date=="2099-03-31")
precondition(feb.time=="09:15" && feb.length==45 && feb.google != nil)
let data = try JSONEncoder().encode(planner)
let roundTrip = try JSONDecoder().decode(Planner.self,from:data)
precondition(roundTrip.tasks[0].area==6 && roundTrip.library[0].location=="p. 2")
precondition(roundTrip.habits[0].log["2099-01-31"]==true && roundTrip.sessions[0].end==nil)
print("Planner data, recurring tasks and deadline checks passed.")
SWIFT
swiftc "$tmp/main.swift" -o "$tmp/run"
"$tmp/run"
