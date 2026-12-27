#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
tmp=$(mktemp -d)
trap 'rm -f "$tmp/check.swift" "$tmp/check"; rmdir "$tmp"' EXIT
# Compile the same store with in-memory substitutes for iOS and network services.
cat > "$tmp/check.swift" <<'SWIFT'
import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
enum ScenePhase {case background,active}
enum Policy {case deviceOwnerAuthentication}
struct LAContext {
    static var allowed=true
    func evaluatePolicy(_ policy:Policy,localizedReason:String) async throws -> Bool {Self.allowed}
}
enum DeviceSession {
    static var saved:String?
    static func save(_ token:String)throws{saved=token}
    static func read()throws->String?{saved}
    static func remove()throws{saved=nil}
}
@MainActor struct MockTransport {
    static var offline=false, deny=false, mfa=false, revoked=false, rejectOnce=false
    static var counter=0
    static var refreshes=[String]()
    func data(for request:URLRequest) async throws -> (Data,URLResponse){
        let url=request.url!
        if Self.offline {throw URLError(.notConnectedToInternet)}
        var status=200
        var value:[String:Any]=[:]
        if url.path.hasSuffix("/logout"){status=204}
        else if url.path.hasSuffix("/challenge"){value=["id":"sample"]}
        else if url.path.hasSuffix("/bearing_sync"){
            if Self.deny{status=403}
            else if Self.rejectOnce {Self.rejectOnce=false;status=401}
            else {value=["rev":1]}
        } else {
            if url.query?.contains("grant_type=refresh_token")==true {
                let body=try JSONDecoder().decode([String:String].self,from:request.httpBody!)
                Self.refreshes.append(body["refresh_token"]!)
                if Self.revoked {status=400;value=["error_code":"refresh_token_not_found"]}
            }
            if status==200{
                Self.counter+=1
                value=["access_token":"short","refresh_token":"mock-\(Self.counter)","expires_in":3600]
                if Self.mfa {value["user"]=["factors":[["id":UUID().uuidString,"status":"verified","factor_type":"totp"]]]}
            }
        }
        return (try JSONSerialization.data(withJSONObject:value),HTTPURLResponse(url:url,statusCode:status,httpVersion:nil,headerFields:nil)!)
    }
}
SWIFT
sed -n '/^private let areas =/,/^private enum DeviceSession/{ /^private enum DeviceSession/!p; }' Bearing.swift >> "$tmp/check.swift"
echo '@MainActor final class Store { var planner=Planner()' >> "$tmp/check.swift"
sed -n '/^    @Published var ready =/,/^@main struct BearingApp/{ /^@main struct BearingApp/!p; }' Bearing.swift | sed -e 's/@Published //g' -e 's/private let transport=URLSession.*/private let transport=MockTransport()/' -e 's/URL.documentsDirectory/FileManager.default.temporaryDirectory/' -e 's/sessionModeV1/bearing.session-test-only/' >> "$tmp/check.swift"
cat >> "$tmp/check.swift" <<'SWIFT'
@main struct Tests {
    @MainActor static func main() async {
        UserDefaults.standard.removeObject(forKey:"bearing.session-test-only")
        let first=Store()
        await first.unlock()
        precondition(!first.locked && !first.ready)
        MockTransport.mfa=true
        await first.start(onDevice:false,email:"example",password:"mock")
        precondition(first.factorID != nil && DeviceSession.saved==nil)
        await first.verify("000000")
        precondition(first.ready && first.savedSignIn && DeviceSession.saved=="mock-2")
        let cold=Store()
        cold.phaseChanged(.active)
        for _ in 0..<100 where !cold.ready {try? await Task.sleep(nanoseconds:1_000_000)}
        precondition(cold.ready && cold.savedSignIn && !cold.locked && DeviceSession.saved=="mock-3")
        let next=Store()
        LAContext.allowed=false
        await next.unlock()
        precondition(next.locked && MockTransport.refreshes==["mock-2"])
        LAContext.allowed=true
        MockTransport.offline=true
        await next.unlock()
        precondition(next.locked && DeviceSession.saved=="mock-3")
        MockTransport.offline=false
        next.phaseChanged(.background)
        next.phaseChanged(.active)
        for _ in 0..<100 where !next.ready {try? await Task.sleep(nanoseconds:1_000_000)}
        precondition(next.savedSignIn)
        precondition(next.ready && !next.locked && MockTransport.refreshes==["mock-2","mock-3"] && DeviceSession.saved=="mock-4")
        MockTransport.rejectOnce=true
        await next.refresh()
        precondition(DeviceSession.saved=="mock-5" && MockTransport.refreshes.last=="mock-4")
        let third=Store()
        MockTransport.revoked=true
        await third.unlock()
        precondition(!third.ready && !third.locked && DeviceSession.saved==nil)
        MockTransport.revoked=false;MockTransport.mfa=false
        await third.start(onDevice:false,email:"example",password:"mock")
        precondition(third.ready && DeviceSession.saved != nil)
        MockTransport.deny=true
        await third.refresh()
        precondition(!third.ready && DeviceSession.saved==nil)
        MockTransport.deny=false
        await third.start(onDevice:false,email:"example",password:"mock")
        third.signOut()
        precondition(DeviceSession.saved==nil && !third.ready && !third.savedSignIn)
        let final=Store()
        await final.unlock()
        precondition(!final.ready && !final.locked)
        print("Session restore, MFA, cancelled unlock, retry, rotation, revocation and logout passed.")
    }
}
SWIFT
swiftc -parse-as-library "$tmp/check.swift" -o "$tmp/check"
"$tmp/check"
