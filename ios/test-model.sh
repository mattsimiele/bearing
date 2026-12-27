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
var sampleDay=Planner()
precondition(!sampleDay.capture("   ",area:1,id:"a"))
precondition(sampleDay.capture("  Payroll  ",area:1,id:"a"))
precondition(!sampleDay.capture("Duplicate",area:2,id:"a"))
precondition(sampleDay.tasks[0].name=="Payroll" && sampleDay.tasks[0].area==1)
sampleDay.tasks[0].time="12:00"
sampleDay.tasks[0].minutes=45
sampleDay.tasks[0].repeat=1
sampleDay.tasks.append(Item(name:"Old",date:"2001-01-01"))
sampleDay.tasks.append(Item(name:"Later",list:"Inbox"))
let workload=sampleDay.todayWork()
precondition(workload.count==2 && workload.minutes==45 && workload.titles==["Payroll","Old"])
var moved=sampleDay
precondition(moved.moveToTomorrow(0))
precondition(moved.tasks[0].time=="12:00" && moved.todayWork().count==1)
sampleDay.complete(0)
sampleDay.complete(0)
precondition(sampleDay.tasks.count==4 && sampleDay.tasks[0].nextId==sampleDay.tasks[3].id)
precondition(sampleDay.todayWork().count==1 && sampleDay.todayWork().minutes==0)
print("Quick capture, workload, rescheduling and repeat completion passed.")
print("Planner data, recurring tasks and deadline checks passed.")
SWIFT
if [[ "$(uname -s)" == Darwin ]] && command -v node >/dev/null; then
  printf 'import CryptoKit\nimport CommonCrypto\nimport Security\n' >> "$tmp/main.swift"
  sed -n '/^private func sealBackup/,$p' Bearing.swift >> "$tmp/main.swift"
  cat >> "$tmp/main.swift" <<'SWIFT'
let sample = try sealBackup(planner,password:"backup test phrase")
print(sample.base64EncodedString())
SWIFT
fi
swiftc "$tmp/main.swift" -o "$tmp/run"
if [[ "$(uname -s)" == Darwin ]] && command -v node >/dev/null; then
  "$tmp/run" | tail -1 | node -e '
    const c=require("node:crypto"), b=Buffer.from(require("node:fs").readFileSync(0,"utf8").trim(),"base64")
    const assert=require("node:assert/strict")
    assert.equal(b.subarray(0,8).toString(),"BEARING1")
    const key=c.pbkdf2Sync("backup test phrase",b.subarray(8,24),600000,32,"sha256")
    const dec=c.createDecipheriv("aes-256-gcm",key,b.subarray(24,36))
    dec.setAuthTag(b.subarray(-16))
    const record=JSON.parse(Buffer.concat([dec.update(b.subarray(36,-16)),dec.final()]))
    assert.equal(record.tasks[0].name,"Payroll")
    console.log("Swift backup opened with web format")
  '
else
  "$tmp/run"
fi
