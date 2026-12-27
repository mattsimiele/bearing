import SwiftUI
import WidgetKit
import UIKit
import CryptoKit
import CommonCrypto
import Security
import EventKit
import LocalAuthentication
import UserNotifications

private let areas = ["Admin","The Curd Nerd","The Wedge","Personal","Work","Unsorted","Both businesses"]
private let periods = ["No repeat","Daily","Weekdays","Weekly","Every 2 weeks","Monthly","Quarterly","Yearly"]
private let cal = Calendar(identifier: .gregorian)
private func stamp(_ date: Date = Date()) -> String {
    let d = cal.dateComponents([.year,.month,.day], from: date)
    return String(format: "%04d-%02d-%02d",d.year!,d.month!,d.day!)
}
private func parseDay(_ value: String?) -> Date {
    let parts = (value ?? "").split(separator: "-").compactMap { Int($0) }
    guard parts.count == 3 else { return Date() }
    return cal.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2], hour: 12)) ?? Date()
}
struct Item: Codable {
    var name: String
    var area = 5
    var list = "Day"
    var date: String?
    var due, done, anchor, id, nextId: String?
    var modified, first: Bool?
    var `repeat`, ref: Int?
    var time: String?
    var minutes: Int?
    var startTime:Date? {
        guard let date, let time, ["Day","Waiting"].contains(list) else {return nil}
        let parts=time.split(separator:":").compactMap{Int($0)}
        guard parts.count==2, (0..<24).contains(parts[0]), (0..<60).contains(parts[1]) else {return nil}
        let start=cal.date(bySettingHour:parts[0],minute:parts[1],second:0,of:parseDay(date))
        guard let start, stamp(start)==date, cal.component(.hour,from:start)==parts[0] else {return nil}
        return start
    }
    var length:Int {min(240,max(1,minutes ?? 30))}
    var google:URL? {
        guard let start=startTime else {return nil}
        let formatter=DateFormatter()
        formatter.locale=Locale(identifier:"en_US_POSIX")
        formatter.timeZone=TimeZone(secondsFromGMT:0)
        formatter.dateFormat="yyyyMMdd'T'HHmmss'Z'"
        let interval=formatter.string(from:start)+"/"+formatter.string(from:start.addingTimeInterval(Double(length)*60))
        var url=URLComponents(string:"https://calendar.google.com/calendar/render")!
        url.queryItems=[URLQueryItem(name:"action",value:"TEMPLATE"),URLQueryItem(name:"text",value:name),URLQueryItem(name:"dates",value:interval)]
        url.percentEncodedQuery=url.percentEncodedQuery?.replacingOccurrences(of:"+",with:"%2B")
        return url.url
    }
    func successor() -> Item? {
        guard let frequency = self.repeat, (1...7).contains(frequency) else { return nil }
        let start = parseDay(date)
        let base = max(start, parseDay(stamp()))
        var next = start
        if frequency < 5 {
            let step = frequency == 4 ? 14 : frequency == 3 ? 7 : 1
            if step == 1 { next = base }
            repeat { next = cal.date(byAdding: .day, value: step, to: next)! }
            while next <= base || (frequency == 2 && [1,7].contains(cal.component(.weekday,from: next)))
        } else {
            let step = [1,3,12][frequency-5]
            var offset = 0
            repeat {
                offset += step
                let first = cal.date(from:cal.dateComponents([.year,.month],from:start))!
                let month = cal.date(byAdding:.month,value:offset,to:first)!
                let last = cal.range(of:.day,in:.month,for:month)!.count
                let target = min(last,cal.component(.day,from:parseDay(anchor ?? date)))
                next = cal.date(byAdding:.day,value:target-1,to:month)!
            } while stamp(next) <= stamp(base)
        }
        var result = self
        result.id = UUID().uuidString
        result.anchor = anchor ?? date
        result.nextId = nil
        result.modified = false
        result.done = nil
        result.date = stamp(next)
        if let due, !due.isEmpty {
            let days = cal.dateComponents([.day],from:start,to:parseDay(due)).day ?? 0
            result.due = stamp(cal.date(byAdding:.day,value:days,to:next)!)
        }
        return result
    }
}
struct Habit: Codable { var name: String; var log: [String:Bool] = [:]; var archived: Bool? }
struct Session: Codable { var i: Int; var start: Double; var end: Double? }
struct Finding: Codable {
    var title, series, body, type, date, why, location, url: String
    var star: Bool?
    enum CodingKeys: String, CodingKey { case title,series,body,type,date,why,location="where",url,star }
}
struct Planner: Codable {
    var tasks = [Item]()
    var habits = ["Clear inbox","Plan tomorrow","10 min walk"].map { Habit(name:$0) }
    var library = [Finding]()
    var sessions = [Session]()
    var notes = [String:String]()
}
extension Planner {
    mutating func capture(_ title:String, area:Int, id:String) -> Bool {
        let name=title.trimmingCharacters(in:.whitespacesAndNewlines)
        guard !name.isEmpty, !tasks.contains(where:{$0.id==id}) else {return false}
        tasks.append(Item(name:name,area:area,date:stamp(),id:id))
        return true
    }

    func todayWork() -> (count:Int, minutes:Int, titles:[String]) {
        let day=stamp()
        let open=tasks.filter{$0.done==nil && ["Day","Waiting"].contains($0.list) && ($0.date ?? "")<=day}
        func rank(_ t:Item) -> String {
            let priority=t.first==true || (!(t.due ?? "").isEmpty && (t.due ?? "")<=day)
            return (priority ? "0":"1")+(t.date==day ? t.time ?? "~" : "~")
        }
        let titles=open.sorted{rank($0)<rank($1)}.prefix(3).map{String(decoding:$0.name.utf8.prefix(160),as:UTF8.self)}
        return (open.count,open.reduce(0){$0+($1.startTime==nil ? 0:$1.length)},titles)
    }

    mutating func complete(_ i:Int) {
        guard tasks[i].done==nil else {return}
        if let next=tasks[i].successor(){tasks[i].nextId=next.id;tasks.append(next)}
        tasks[i].done=stamp()
    }

    mutating func moveToTomorrow(_ i:Int) -> Bool {
        guard tasks[i].done==nil else {return false}
        var item=tasks[i]
        item.date=stamp(cal.date(byAdding:.day,value:1,to:Date())!)
        guard item.startTime != nil else {return false}
        item.modified=true
        tasks[i]=item
        return true
    }
}
struct Reply: Decodable { var rev: Int?; var data: Planner?; var conflict: Bool? }
struct Change: Encodable { let expected: Int; let payload: Planner }
struct AuthFactor: Decodable { let id,status,factor_type:String }
struct AuthUser: Decodable { let factors:[AuthFactor]? }
struct Challenge: Decodable { let id:String }
struct Credentials: Decodable { let user:AuthUser?; let access_token, refresh_token: String; let expires_in: Int }
enum SyncIssue: Error { case invalid, stale, denied, expired, storage }

enum SessionPolicy {
    static func failure(path:String,status:Int,code:String?) -> SyncIssue {
        if path.hasSuffix("grant_type=refresh_token") {
            let terminal=["invalid_refresh_token","refresh_token_not_found","refresh_token_already_used","session_not_found","session_expired","user_not_found","user_banned","invalid_grant"]
            if (400...403).contains(status), let code, terminal.contains(code) {return .denied}
            if status==401 || status==403 {return .denied}
        }
        if path=="/rest/v1/rpc/bearing_sync" {
            if status==401 {return .expired}
            if status==403 {return .denied}
        }
        return .invalid
    }
}

private enum DeviceSession {
    private static let query:[String:Any]=[
        kSecClass as String:kSecClassGenericPassword,
        kSecAttrService as String:"net.simiele.bearing.session",
        kSecAttrAccount as String:"production",
        kSecAttrSynchronizable as String:false
    ]
    static func read() throws -> String? {
        var request=query
        request[kSecReturnData as String]=true
        request[kSecMatchLimit as String]=kSecMatchLimitOne
        var value:CFTypeRef?
        let status=SecItemCopyMatching(request as CFDictionary,&value)
        if status==errSecItemNotFound { return nil }
        guard status==errSecSuccess,let data=value as? Data,let token=String(data:data,encoding:.utf8),!token.isEmpty else {throw SyncIssue.storage}
        return token
    }
    static func save(_ token:String) throws {
        guard !token.isEmpty else {throw SyncIssue.storage}
        let fields:[String:Any]=[kSecValueData as String:Data(token.utf8),
                                  kSecAttrAccessible as String:kSecAttrAccessibleWhenPasscodeSetThisDeviceOnly]
        var status=SecItemUpdate(query as CFDictionary,fields as CFDictionary)
        if status==errSecItemNotFound {
            status=SecItemAdd(query.merging(fields){_,new in new} as CFDictionary,nil)
        }
        guard status==errSecSuccess else {throw SyncIssue.storage}
    }
    static func remove() throws {
        let status=SecItemDelete(query as CFDictionary)
        guard status==errSecSuccess || status==errSecItemNotFound else {throw SyncIssue.storage}
    }
}

@MainActor final class Store: ObservableObject {
    @Published var captureRequested=false
    @Published var planner = Planner() {
        didSet {
            let work=planner.todayWork()
            let snapshot=Workload(updated:Date(),remaining:work.count,minutes:work.minutes,titles:work.titles)
            if !WidgetCache.write(ready ? snapshot : nil) {message="Could not update the Today widget."}
            WidgetCenter.shared.reloadTimelines(ofKind:"BearingToday")
            if !ready {captureRequested=false}
            updateAlerts()
        }
    }
    private var pending:Task<Void,Never>?
    func updateAlerts() {
        pending?.cancel()
        let previous=pending
        pending=Task { [weak self] in
            await previous?.value
            guard let self, !Task.isCancelled else {return}
            let center=UNUserNotificationCenter.current()
            let ids=(0..<56).map{"scheduled.\($0)"}
            center.removePendingNotificationRequests(withIdentifiers:ids)
            let enabled=UserDefaults.standard.bool(forKey:"taskAlerts")
            let timed=planner.tasks.filter{$0.done==nil && $0.startTime != nil}
            let valid=Set(timed.map{$0.alertKey})
            let requests=await center.pendingNotificationRequests()
            let delivered=await center.deliveredNotifications()
            guard !Task.isCancelled else {return}
            func obsolete(_ request:UNNotificationRequest) -> Bool {
                guard request.content.categoryIdentifier=="bearing.task" else {return false}
                return !enabled || !valid.contains(request.content.userInfo["key"] as? String ?? "")
            }
            center.removePendingNotificationRequests(withIdentifiers:requests.filter(obsolete).map{$0.identifier})
            center.removeDeliveredNotifications(withIdentifiers:delivered.map{$0.request}.filter(obsolete).map{$0.identifier})
            guard enabled else {return}
            let starts=timed.filter{$0.startTime! > Date()}.sorted{$0.startTime! < $1.startTime!}
            let snoozed=requests.filter{$0.identifier.hasPrefix("snooze.") && !obsolete($0)}.count
            for (i,item) in starts.prefix(max(0,ids.count-snoozed)).enumerated() {
                guard !Task.isCancelled,let start=item.startTime else {return}
                let content=UNMutableNotificationContent()
                content.categoryIdentifier="bearing.task"
                content.userInfo=["key":item.alertKey]
                content.title="Bearing"; content.body=UserDefaults.standard.bool(forKey:"showAlertTitles") ? String(item.name.prefix(100)) : "A scheduled task starts now."; content.sound = .default
                let parts=cal.dateComponents([.year,.month,.day,.hour,.minute],from:start)
                let trigger=UNCalendarNotificationTrigger(dateMatching:parts,repeats:false)
                do {try await center.add(UNNotificationRequest(identifier:ids[i],content:content,trigger:trigger))}
                catch {message="Task saved, but alerts could not be scheduled.";return}
            }
        }
    }
    @Published var ready = false
    @Published var busy = false
    @Published var message = ""
    @Published var locked = true
    private var backgrounded=false
    private var shouldUnlock=true
    private var generation=0
    private let modeKey="sessionModeV1"
    private let cloudURL="https://tsrgymgvpnbmtedmezkc.supabase.co"
    private let cloudKey="sb_publishable_WNfYXU5wmUqncxOxLM2_8w_9e0368l2"
    private var savedMode:String? {UserDefaults.standard.string(forKey:modeKey)}
    var savedSignIn:Bool {savedMode=="cloud" && auth != nil}
    private func remember(){
        if local {UserDefaults.standard.set("local",forKey:modeKey);return}
        guard let auth else {return}
        do {
            try DeviceSession.save(auth.refresh_token)
            guard try DeviceSession.read()==auth.refresh_token else {throw SyncIssue.storage}
            UserDefaults.standard.set("cloud",forKey:modeKey)
        } catch {
            UserDefaults.standard.removeObject(forKey:modeKey)
            message="Could not save the session to Keychain. You may need to sign in after restarting."
        }
    }
    private func forget(){
        UserDefaults.standard.removeObject(forKey:modeKey)
        do {try DeviceSession.remove()} catch {message="Could not clear Keychain. Automatic sign-in is disabled."}
        ready=false;auth=nil;factorID=nil;planner=Planner();revision=0
        locked=false
    }
    private func sessionEnded(){
        forget()
        message="Your session ended. Please sign in again."
    }
    func phaseChanged(_ phase:ScenePhase){
        if phase == .background {
            backgrounded=true;generation+=1
            if ready || locked {locked=true;shouldUnlock=true}
        } else if phase == .active {
            backgrounded=false
            if locked && shouldUnlock && !busy {Task{await unlock()}}
        }
    }
    private func finish(_ response:Reply,started:Int){
        revision=response.rev ?? 0
        factorID=nil;ready=true
        planner=response.data ?? Planner()
        locked=backgrounded || started != generation
        if locked {shouldUnlock=true}
    }
    func unlock() async {
        guard locked,!busy,!backgrounded else {return}
        shouldUnlock=false
        guard ready || savedMode != nil else {locked=false;return}
        busy=true
        defer{busy=false}
        let started=generation
        do {
            guard try await LAContext().evaluatePolicy(.deviceOwnerAuthentication,localizedReason:"Unlock Bearing"),
                  started==generation,!backgrounded else {return}
        } catch {return}
        do {
            if !ready {
                if savedMode=="local" {project="";key=""}
                else {
                    project=cloudURL;key=cloudKey
                    if auth==nil {
                        guard let saved=try DeviceSession.read() else {sessionEnded();return}
                        try await renew(saved)
                    }
                }
            }
            let response=try await sync()
            finish(response,started:started)
        } catch SyncIssue.denied {sessionEnded()}
          catch SyncIssue.storage {message="Unlock this iPhone and try again. Your session has not been cleared."}
          catch {message="Could not reconnect. Check your connection, then tap Unlock Bearing to retry."}
    }
    private var project = ""
    private var key = ""
    private var auth: Credentials?
    private var expires = Date.distantPast
    private var revision = 0
    private let file = URL.documentsDirectory.appending(path:"bearing.json")
    var local: Bool { project.isEmpty }

    @Published var factorID:String?
    private let transport=URLSession(configuration:.ephemeral,delegate:NoRedirect(),delegateQueue:nil)
    private func post<T: Decodable>(_ path:String, _ bytes:Data, as type:T.Type) async throws -> T {
        guard let url = URL(string:project + path) else { throw SyncIssue.invalid }
        var request = URLRequest(url:url, cachePolicy:.reloadIgnoringLocalCacheData)
        request.httpMethod = "POST"
        request.httpBody = bytes
        request.setValue(key,forHTTPHeaderField:"apikey")
        request.setValue("application/json",forHTTPHeaderField:"Content-Type")
        if !path.hasPrefix("/auth/v1/token"), let auth {
            request.setValue("Bearer " + auth.access_token,forHTTPHeaderField:"Authorization")
        }
        let (response,info) = try await transport.data(for:request)
        guard let status=(info as? HTTPURLResponse)?.statusCode else {throw SyncIssue.invalid}
        if status != 200 {
            let json=try? JSONSerialization.jsonObject(with:response) as? [String:Any]
            throw SessionPolicy.failure(path:path,status:status,code:(json?["error_code"] as? String) ?? (json?["error"] as? String))
        }
        return try JSONDecoder().decode(T.self,from:response)
    }
    private func token(_ body:[String:String], kind:String) async throws {
        auth = try await post("/auth/v1/token?grant_type="+kind,JSONEncoder().encode(body),as:Credentials.self)
        expires = Date().addingTimeInterval(Double(auth!.expires_in)-60)
    }
    private func renew(_ saved:String) async throws {
        try await token(["refresh_token":saved],kind:"refresh_token")
        // Supabase rotates refresh tokens. Save the replacement before another request.
        remember()
    }
    private func sync(_ update:Planner? = nil) async throws -> Reply {
        if local {
            if let update {
                try JSONEncoder().encode(update).write(to:file,options:[.atomic,.completeFileProtection])
                return Reply(rev:revision+1)
            }
            let current = FileManager.default.fileExists(atPath:file.path) ? try JSONDecoder().decode(Planner.self,from:Data(contentsOf:file)) : Planner()
            return Reply(rev:0,data:current)
        }
        guard let current=auth else {throw SyncIssue.denied}
        if Date() >= expires {try await renew(current.refresh_token)}
        var body = Data("{}".utf8)
        if let update { body = try JSONEncoder().encode(Change(expected:revision,payload:update)) }
        let response:Reply
        do {response=try await post("/rest/v1/rpc/bearing_sync",body,as:Reply.self)}
        catch SyncIssue.expired {
            guard let fresh=auth else {throw SyncIssue.denied}
            try await renew(fresh.refresh_token)
            do {response=try await post("/rest/v1/rpc/bearing_sync",body,as:Reply.self)}
            catch SyncIssue.expired {throw SyncIssue.denied}
        }
        if response.conflict == true { throw SyncIssue.stale }
        guard response.rev != nil else { throw SyncIssue.invalid }
        return response
    }
    func start(onDevice:Bool,email:String,password:String) async {
        guard !busy else { return }
        busy=true
        let started=generation
        defer { busy=false }
        do {
            guard try await LAContext().evaluatePolicy(.deviceOwnerAuthentication,localizedReason:"Unlock Bearing") else { return }
            auth=nil;factorID=nil
            project=onDevice ? "" : cloudURL
            key=onDevice ? "" : cloudKey
            if !local {
                guard project.range(of:"^https://[a-z0-9-]+[.]supabase[.]co$", options:.regularExpression) != nil, key.hasPrefix("sb_publishable_") else { throw SyncIssue.invalid }
                try await token(["email":email,"password":password],kind:"password")
                if let factor=auth?.user?.factors?.first(where:{$0.status=="verified" && $0.factor_type=="totp"}) {
                    factorID=factor.id
                    return
                }
            }
            let response=try await sync()
            remember();finish(response,started:started)
        } catch { message="Check device authentication, settings and account access." }
    }
    func verify(_ code:String) async {
        let started=generation
        guard !busy, let id=factorID, UUID(uuidString:id) != nil else {return}
        busy=true
        defer {busy=false}
        do {
            let path="/auth/v1/factors/"+id
            let challenge=try await post(path+"/challenge",Data("{}".utf8),as:Challenge.self)
            let body=try JSONEncoder().encode(["challenge_id":challenge.id,"code":code])
            let result=try await post(path+"/verify",body,as:Credentials.self)
            auth=result;expires=Date().addingTimeInterval(Double(result.expires_in)-60)
            let response=try await sync()
            remember();finish(response,started:started)
        } catch {message="Verification failed. Try a fresh code or sign in again."}
    }
    func refresh() async {
        guard ready,!busy,!locked,!local else { return }
        busy=true
        defer { busy=false }
        do {
            let result=try await sync()
            if let value=result.data { planner=value;revision=result.rev ?? revision }
        } catch SyncIssue.denied {sessionEnded()}
        catch { message="Could not sync. Check connection or sign in again." }
    }
    func commit(_ value:Planner) async -> Bool {
        guard ready,!busy,!locked else { return false }
        busy=true
        defer { busy=false }
        do {
            let result=try await sync(value)
            revision=result.rev ?? revision
            planner=value
            return true
        } catch SyncIssue.denied {sessionEnded()}
        catch SyncIssue.stale { message="Changed on another device. Refresh before retrying." }
        catch { message="Save unconfirmed. Refresh before retrying." }
        return false
    }
    func change(_ fn:(inout Planner)->Void){
        guard !busy else {return}
        var copy=planner
        fn(&copy)
        Task { _ = await commit(copy) }
    }
    func toggle(_ index:Int){
        var copy=planner
        var item=copy.tasks[index]
        if item.done != nil {
            if let id=item.nextId,let j=copy.tasks.firstIndex(where:{$0.id==id}) {
                if copy.tasks[j].done != nil || copy.tasks[j].modified == true { message="Review the later occurrence first.";return }
                copy.tasks.remove(at:j)
            }
            item.nextId=nil;item.done=nil
            copy.tasks[index]=item
        } else {
            copy.complete(index)
        }
        Task { _ = await commit(copy) }
    }
    func signOut(){
        guard !busy else {return}
        let old=auth
        forget()
        if let old, !local, let url=URL(string:project+"/auth/v1/logout?scope=local") {
            busy=true
            Task {
                defer {busy=false}
                do {
                    var request=URLRequest(url:url,timeoutInterval:12)
                    request.httpMethod="POST"
                    request.setValue(key,forHTTPHeaderField:"apikey")
                    request.setValue("Bearer "+old.access_token,forHTTPHeaderField:"Authorization")
                    let (_,response)=try await transport.data(for:request)
                    guard let status=(response as? HTTPURLResponse)?.statusCode,(200...299).contains(status) else {throw SyncIssue.invalid}
                } catch {message="Signed out locally. Server revocation could not be confirmed."}
            }
        }
    }
}

@main struct BearingApp: App {
    @UIApplicationDelegateAdaptor(NotificationDelegate.self) private var notificationDelegate
    @StateObject private var store=Store()
    @State private var confirmSignOut=false
    @Environment(\.scenePhase) private var phase
    private var pendingAction:AlertAction? {
        guard phase == .active,store.ready,!store.locked,!store.busy else {return nil}
        return notificationDelegate.actions.first
    }
    var body: some Scene {
        WindowGroup {
            Group {
                if store.locked {
                    VStack(spacing:20){
                        if store.busy {ProgressView("Opening Bearing…")}
                        else {
                            Button("Unlock Bearing",systemImage:"lock"){Task{await store.unlock()}}
                            Button("Sign out on this iPhone",role:.destructive){confirmSignOut=true}
                                .confirmationDialog("Forget this sign-in?",isPresented:$confirmSignOut,titleVisibility:.visible){
                                    Button("Sign out",role:.destructive){store.signOut()}
                                    Button("Cancel",role:.cancel){}
                                }
                        }
                    }
                } else if store.ready { Home() }
                else { Login() }
            }
            .environmentObject(store)
            .preferredColorScheme(.dark)
            .tint(Color(red:0.58,green:0.78,blue:1))
            .privacySensitive()
            .onChange(of:store.ready){_,ready in
                if !ready {notificationDelegate.actions.removeAll()}
            }
            .onChange(of:pendingAction,initial:true){_,action in
                guard let action else {return}
                notificationDelegate.actions.removeFirst()
                let matches=store.planner.tasks.indices.filter{
                    let item=store.planner.tasks[$0]
                    return item.done==nil && item.alertKey==action.key
                }
                guard matches.count==1,let i=matches.first else {
                    store.message="Task changed or duplicated. Check your list before updating."
                    return
                }
                var value=store.planner
                if action.action=="complete" {value.complete(i)}
                else if !value.moveToTomorrow(i) {store.message="Choose a valid time in the task editor.";return}
                Task { _ = await store.commit(value) }
            }
            .onOpenURL { url in
                if url.scheme=="bearing" && url.host=="capture" {store.captureRequested=true}
            }
            .onChange(of:phase,initial:true){_,next in store.phaseChanged(next)}
            .alert("Bearing",isPresented:Binding(get:{!store.message.isEmpty},set:{if !$0 {store.message=""}})) { Button("OK"){} } message:{Text(store.message)}
        }
    }
}
private var bearingVersion:String {
    let info=Bundle.main.infoDictionary
    let version=info?["CFBundleShortVersionString"] as? String ?? "unknown"
    let build=info?["CFBundleVersion"] as? String ?? "unknown"
    return "Bearing "+version+" ("+build+")"
}
struct Login: View {
    @EnvironmentObject var store:Store
    @AppStorage("email") var email=""
    @State private var password=""
    @State private var code=""
    var body: some View {
        NavigationStack {
            Form {
                if store.factorID != nil {
                    Section("Authenticator") {
                        SecureField("Six-digit code",text:$code).keyboardType(.numberPad).textContentType(.oneTimeCode)
                        Button("Verify"){let value=code;code="";Task{await store.verify(value)}}.disabled(code.count != 6)
                        Button("Cancel"){code="";store.signOut()}
                    }
                } else {
                Section("Sync with the web") {
                    TextField("Email",text:$email).keyboardType(.emailAddress).textInputAutocapitalization(.never)
                    SecureField("Password",text:$password).textContentType(.password)
                    Text("Stay signed in on this iPhone. Face ID or your device passcode protects Bearing.").font(.footnote)
                    Button("Sign in"){ Task { await store.start(onDevice:false,email:email,password:password);password="" } }.disabled(email.isEmpty || password.isEmpty)
                }
                Section {
                    Button("Open on this iPhone only"){ Task { await store.start(onDevice:true,email:"",password:"") } }
                    Text("Local data stays separate from cloud data. Export before deleting the app.").font(.footnote)
                }
                }
                Text(bearingVersion).font(.footnote).foregroundStyle(.secondary)
            }.disabled(store.busy).navigationTitle("Bearing")
        }
    }
}
struct EditID: Identifiable { let id:Int }
struct Home: View {
    @EnvironmentObject var store:Store
    @State private var adding=false
    @State private var editing: EditID?
    @State private var addFinding=false
    @State private var reminders=false
    @State private var filter=0
    @State private var list="Today"
    @State private var search=""
    @State private var habit=""
    @State private var exportURL:URL?
    @State private var passphrase=""
    @State private var confirmPass=""
    var items:[Int] {
        store.planner.tasks.indices.filter { i in
            let t=store.planner.tasks[i]
            let match=filter==0 || t.area==filter || t.area==6
            if !match {return false}
            if list=="Today" {return t.done==stamp() || (t.done==nil && ["Day","Waiting"].contains(t.list) && (t.date ?? "")<=stamp())}
            if list=="Upcoming" {return t.done==nil && ["Day","Waiting"].contains(t.list) && (t.date ?? "")>stamp()}
            return t.list==list && t.done==nil
        }.sorted {
            sortKey(store.planner.tasks[$0]) < sortKey(store.planner.tasks[$1])
        }
    }
    private func sortKey(_ task:Item)->String {
        let day=task.date ?? ""
        let time=day<stamp() ? "~" : (task.time ?? "~")
        return (list=="Today" ? "" : day)+time
    }
    @Environment(\.openURL) private var openURL
    private func calendarActions(_ task:Item,i:Int)->some View {
        Group {
            Button("Edit") { editing=EditID(id:i) }.tint(.blue)
            if task.done==nil, (task.date ?? "")>=stamp(), let url=task.google {
                Button("Google Calendar"){openURL(url)}.tint(.indigo)
            }
        }
    }
    var body: some View {
        TabView {
            NavigationStack {
                List {
                    QuickCapture(area:filter==0 ? 5:filter)
                    Picker("Business",selection:$filter){
                        Text("All").tag(0);Text(areas[1]).tag(1);Text(areas[2]).tag(2)
                    }.pickerStyle(.segmented)
                    Picker("Show",selection:$list){
                        ForEach(["Today","Inbox","Upcoming","Waiting","Later"],id:\.self){Text($0)}
                    }
                    if list=="Today" {
                        let left=items.filter{store.planner.tasks[$0].done == nil}.count
                        Section("Daily briefing") {
                            Text("\(left) left today · \(items.count-left) completed")
                            Text("Unfinished work carries over tomorrow.").font(.caption).foregroundStyle(.secondary)
                        }
                    }
                    if list=="Today" { DayEvents() }
                    if items.isEmpty { Text("All clear").foregroundStyle(.secondary) }
                    ForEach(["First up","Tasks","Completed"],id:\.self){ section in
                        let ids=items.filter{i in
                            let t=store.planner.tasks[i]
                            let priority=t.first==true || (!(t.due ?? "").isEmpty && (t.due ?? "")<=stamp())
                            return section==(t.done != nil ? "Completed" : priority ? "First up":"Tasks")
                        }
                        if !ids.isEmpty {
                            Section(section){
                                ForEach(ids,id:\.self){i in
                                    let task=store.planner.tasks[i]
                                    Button {store.toggle(i)} label:{
                                        HStack {
                                            Image(systemName:task.done==nil ? "square":"checkmark.square.fill")
                                            VStack(alignment:.leading){
                                                Text(task.name).foregroundStyle(.primary).strikethrough(task.done != nil)
                                                if let due=task.due,!due.isEmpty {Text("Due "+due).font(.caption).foregroundStyle(.orange)}
                                                if let start=task.startTime {
                                                    Text(start.formatted(date:.omitted,time:.shortened)+" · \(task.length) min"+((task.date ?? "")<stamp() && task.done==nil ? " · Missed time":"")).font(.caption)
                                                }
                                                Text((areas.indices.contains(task.area) ? areas[task.area] : "Other")+" · "+(task.date ?? task.list)).foregroundStyle(.secondary).font(.caption)
                                            }
                                        }
                                    }.swipeActions(allowsFullSwipe:false) {
                                        calendarActions(task,i:i)
                                    }
                                }
                            }
                        }
                    }
                }.navigationTitle("Bearing").refreshable{await store.refresh()}
                .toolbar {
                    ToolbarItem(placement:.topBarLeading){Button("Briefings",systemImage:"bell"){ reminders=true }}
                    ToolbarItem(placement:.topBarTrailing){Button("Add",systemImage:"plus.circle.fill"){adding=true}}
                }
            }.tabItem{Label("Tasks",systemImage:"checklist")}
            routines.tabItem{Label("Habits",systemImage:"calendar")}
            radar.tabItem{Label("Radar",systemImage:"magnifyingglass")}
            settings.tabItem{Label("Account",systemImage:"person.crop.circle")}
        }
        .disabled(store.busy)
        .sheet(isPresented:$store.captureRequested){
            NavigationStack {
                Form { QuickCapture(area:5,modal:true) }
                    .navigationTitle("Quick add")
                    .toolbar{Button("Cancel"){store.captureRequested=false}}
            }.presentationDetents([.medium])
        }
        .sheet(isPresented:$adding){ Capture() }
        .sheet(item:$editing){ value in Capture(index:value.id,existing:store.planner.tasks[value.id]) }
        .sheet(isPresented:$addFinding){ NewFinding() }
        .sheet(isPresented:$reminders){ Reminders() }
    }
    var routines:some View {
        NavigationStack {
            List {
                Section("Business timers"){
                    ForEach(0..<2,id:\.self){i in
                        let running=store.planner.sessions.first{$0.i==i && $0.end==nil}
                        HStack{
                            Text(areas[i+1]);Spacer()
                            if let running { Text(Date(timeIntervalSince1970:running.start/1000),style:.timer).monospacedDigit() }
                            Button(running==nil ? "Start":"Stop"){
                                store.change { p in
                                    let now=(Date().timeIntervalSince1970*1000).rounded()
                                    for j in p.sessions.indices where p.sessions[j].end==nil {p.sessions[j].end=now}
                                    if running==nil {p.sessions.append(Session(i:i,start:now))}
                                }
                            }
                        }
                    }
                }
                Section("Today"){
                    ForEach(store.planner.habits.indices,id:\.self){i in
                        let h=store.planner.habits[i]
                        if h.archived != true {
                            Button(h.name,systemImage:h.log[stamp()]==true ? "checkmark.circle.fill":"circle"){
                                store.change{$0.habits[i].log[stamp()]=h.log[stamp()] != true}
                            }
                        }
                    }
                    HStack {
                        TextField("New habit",text:$habit)
                        Button("Add"){let value=habit;store.change{$0.habits.append(Habit(name:value))};habit=""}.disabled(habit.trimmingCharacters(in:.whitespaces).isEmpty)
                    }
                }
            }.navigationTitle("Habits").refreshable{await store.refresh()}
        }
    }
    var radar:some View {
        NavigationStack {
            List {
                ForEach(store.planner.library.indices.reversed(),id:\.self){i in
                    let x=store.planner.library[i]
                    if search.isEmpty || [x.title,x.body,x.series,x.location,x.why,x.type,x.date,x.url].joined(separator:" ").localizedCaseInsensitiveContains(search){
                        DisclosureGroup(x.title){
                            Text(x.series+" · "+x.date).font(.caption)
                            Text(x.body).textSelection(.enabled)
                            Text(x.why);Text(x.location)
                            if let link=URL(string:x.url),link.scheme=="https" {Link("Open source",destination:link)}
                            Button(x.star==true ? "Unsave":"Save"){store.change{$0.library[i].star=x.star != true}}
                        }
                    }
                }
                if store.planner.library.isEmpty {Text("Use + to save a research finding.")}
            }.searchable(text:$search).navigationTitle("Research").toolbar{Button("Save finding",systemImage:"plus"){addFinding=true}}.refreshable{await store.refresh()}
        }
    }
    private func clearExport(){
        if let url=exportURL {try? FileManager.default.removeItem(at:url)}
        exportURL=nil
    }
    var settings:some View {
        NavigationStack {
            List {
                Section {
                    Text(store.local ? "On this iPhone only":"Connected to Supabase")
                    if !store.local {
                        Label(store.savedSignIn ? "Sign-in saved on this iPhone" : "Sign-in not saved",systemImage:store.savedSignIn ? "lock.fill":"exclamationmark.triangle")
                    }
                } footer: { Text(bearingVersion) }
                Section("Encrypted backup") {
                    Text("Use a separate passphrase of at least 12 characters. Store it safely. Restore through Bearing on the web.").font(.footnote)
                    SecureField("Backup passphrase",text:$passphrase)
                    SecureField("Repeat passphrase",text:$confirmPass)
                    Button("Encrypt backup"){
                        do {
                            clearExport()
                            let url=FileManager.default.temporaryDirectory.appendingPathComponent("Bearing-"+UUID().uuidString+".bearing")
                            try sealBackup(store.planner,password:passphrase).write(to:url,options:[.atomic,.completeFileProtection])
                            exportURL=url;passphrase="";confirmPass=""
                        } catch {store.message="Backup failed."}
                    }.disabled(passphrase.count<12 || passphrase != confirmPass)
                    if let url=exportURL { ShareLink(item:url);Button("Remove temporary file"){clearExport()} }
                }
                Button("Sign out",role:.destructive){store.signOut()}
            }.navigationTitle("Account").onDisappear{clearExport();passphrase="";confirmPass=""}
        }
    }
}
struct QuickCapture: View {
    @EnvironmentObject var store:Store
    let area:Int
    var modal=false
    @State private var title=""
    @State private var draftID=UUID().uuidString
    @FocusState private var focused:Bool

    func save() {
        guard !store.busy else {return}
        var value=store.planner
        guard value.capture(title,area:area,id:draftID) else {return}
        Task {
            if await store.commit(value) {
                title=""
                draftID=UUID().uuidString
                if modal {store.captureRequested=false}
            }
        }
    }

    var body:some View {
        HStack {
            TextField("Quick add for today",text:$title)
                .focused($focused).submitLabel(.done).onSubmit{save()}
            Button(action:save){Image(systemName:"arrow.up.circle.fill").font(.title2)}
                .buttonStyle(.borderless).accessibilityLabel("Save for today")
                .disabled(title.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty || store.busy)
        }.disabled(store.busy).onAppear{if modal {focused=true}}
    }
}

struct Capture: View {
    @EnvironmentObject var store:Store
    @Environment(\.dismiss) var dismiss
    @State var title=""
    @State var area=5
    @State var frequency=0
    @State var first=false
    @State var list="Day"
    @State var date=Date()
    @State var hasDeadline=false
    @State var deadline=Date()
    @State var timed=false
    @State var clock=Date()
    @State var length=30
    let index:Int?
    init(index:Int?=nil,existing:Item?=nil){
        self.index=index
        if let existing {
            _title=State(initialValue:existing.name)
            _area=State(initialValue:existing.area)
            _list=State(initialValue:existing.list)
            _date=State(initialValue:parseDay(existing.date))
            _hasDeadline=State(initialValue:!(existing.due ?? "").isEmpty)
            _deadline=State(initialValue:parseDay(existing.due))
            _timed=State(initialValue:existing.time != nil)
            _clock=State(initialValue:existing.startTime ?? Date())
            _length=State(initialValue:existing.length)
            _frequency=State(initialValue:existing.repeat ?? 0)
            _first=State(initialValue:existing.first ?? false)
        }
    }
    var body:some View {
        NavigationStack {
            Form{
                TextField("What needs doing?",text:$title)
                Picker("Area",selection:$area){ForEach(areas.indices,id:\.self){Text(areas[$0]).tag($0)}}
                Picker("List",selection:$list){ForEach(["Day","Inbox","Waiting","Later"],id:\.self){Text($0)}}
                DatePicker("Date",selection:$date,displayedComponents:.date)
                if list=="Day" || list=="Waiting" {
                    Toggle("Schedule a time",isOn:$timed)
                    if timed {
                        DatePicker("Start",selection:$clock,displayedComponents:.hourAndMinute)
                        Picker("Duration",selection:$length){
                            ForEach([15,30,45,60,90,120,180,240],id:\.self){Text("\($0) min").tag($0)}
                        }
                        Text("After saving, swipe left on the task to draft a Google Calendar event. Later edits won’t sync.").font(.footnote)
                    }
                }
                Toggle("Fixed deadline",isOn:$hasDeadline)
                if hasDeadline {DatePicker("Due",selection:$deadline,displayedComponents:.date)}
                Picker("Repeat",selection:$frequency){ForEach(periods.indices,id:\.self){Text(periods[$0]).tag($0)}}
                Toggle("First up",isOn:$first)
                Button("Save task"){
                    var p=store.planner
                    var item=Item(name:title,area:area,list:list,date:stamp(date))
                    if let index {
                        item=p.tasks[index]
                        if item.date != stamp(date) || item.repeat != frequency { item.anchor=stamp(date) }
                        item.name=title;item.area=area;item.list=list;item.date=stamp(date);item.modified=true
                    }
                    item.first=first;item.repeat=frequency
                    item.due=hasDeadline ? stamp(deadline) : nil
                    let useTime=timed && (list=="Day" || list=="Waiting")
                    item.time=useTime ? String(format:"%02d:%02d",cal.component(.hour,from:clock),cal.component(.minute,from:clock)) : nil
                    item.minutes=useTime ? length : nil
                    if useTime && item.startTime==nil {store.message="Choose a valid local time.";return}
                    if let index {p.tasks[index]=item} else {item.id=UUID().uuidString;p.tasks.append(item)}
                    Task{if await store.commit(p){dismiss()}}
                }.disabled(title.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty || store.busy)
            }.navigationTitle(index==nil ? "New task":"Edit task").toolbar{Button("Cancel"){dismiss()}}
        }
    }
}
extension Item {
    // Include occurrence and schedule so a stale alert cannot mutate a moved task.
    var alertKey:String {
        let fields=[id ?? "",name,String(area),list,date ?? "",time ?? "",due ?? "",String(self.repeat ?? 0)]
        let bytes=(try? JSONEncoder().encode(fields)) ?? Data()
        return Data(SHA256.hash(data:bytes)).base64EncodedString()
    }
}

struct AlertAction:Equatable {
    let key:String
    let action:String
}

final class NotificationDelegate: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate, ObservableObject {
    @Published var actions=[AlertAction]()

    func userNotificationCenter(_ center:UNUserNotificationCenter,didReceive response:UNNotificationResponse,
                                withCompletionHandler completionHandler:@escaping ()->Void) {
        let content=response.notification.request.content
        let action=response.actionIdentifier
        guard content.categoryIdentifier=="bearing.task",let key=content.userInfo["key"] as? String,
              UserDefaults.standard.bool(forKey:"taskAlerts") else {completionHandler();return}
        if action=="snooze" {
            let trigger=UNTimeIntervalNotificationTrigger(timeInterval:900,repeats:false)
            center.add(UNNotificationRequest(identifier:"snooze."+key,content:content,trigger:trigger)){ error in
                if error != nil {
                    let failure=UNMutableNotificationContent()
                    failure.title="Bearing";failure.body="Could not snooze. Open Bearing to check your task."
                    center.add(UNNotificationRequest(identifier:"snoozeError",content:failure,trigger:nil)){_ in completionHandler()}
                } else {completionHandler()}
            }
        } else {
            DispatchQueue.main.async {
                if ["complete","tomorrow"].contains(action) {self.actions.append(AlertAction(key:key,action:action))}
                completionHandler()
            }
        }
    }

    func application(_ application: UIApplication, didFinishLaunchingWithOptions options: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        UNUserNotificationCenter.current().delegate = self
        let actions=[
            UNNotificationAction(identifier:"complete",title:"Complete",options:[.authenticationRequired,.foreground]),
            UNNotificationAction(identifier:"snooze",title:"Snooze 15 min",options:[.authenticationRequired]),
            UNNotificationAction(identifier:"tomorrow",title:"Tomorrow, same time",options:[.authenticationRequired,.foreground])
        ]
        let category=UNNotificationCategory(identifier:"bearing.task",actions:actions,intentIdentifiers:[],options:[])
        UNUserNotificationCenter.current().setNotificationCategories([category])
        return true
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification,
                                withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        completionHandler([.banner, .list, .sound])
    }
}

struct Reminders: View {
    @EnvironmentObject var store:Store
    @AppStorage("showAlertTitles") private var showAlertTitles=false
    @AppStorage("taskAlerts") private var taskAlerts=false
    @AppStorage("morning") private var morning = 480
    @AppStorage("evening") private var evening = 1200
    @State private var status = ""
    @State private var scheduled = [String: Date]()
    @State private var blocked = false
    @State private var working = false
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var phase
    private let ids = ["daily.am", "daily.pm"]
    private let testID = "bearing.test"
    private let center = UNUserNotificationCenter.current()

    func time(_ minutes: Binding<Int>) -> Binding<Date> {
        Binding(get: {
            let m = minutes.wrappedValue
            return Calendar.current.date(bySettingHour: m/60, minute: m%60, second: 0, of: Date()) ?? Date()
        }, set: { d in
            minutes.wrappedValue = Calendar.current.component(.hour, from: d)*60 + Calendar.current.component(.minute, from: d)
        })
    }

    private func checkSchedule() async {
        let settings = await center.notificationSettings()
        blocked = settings.authorizationStatus == .denied
        let requests = await center.pendingNotificationRequests()
        var next = [String:Date]()
        for request in requests where ids.contains(request.identifier) {
            if let trigger = request.trigger as? UNCalendarNotificationTrigger {
                next[request.identifier] = trigger.nextTriggerDate()
            }
        }
        scheduled = next
    }

    private func schedule(test: Bool) async {
        working = true
        status = ""
        defer { working = false }
        do {
            if try await center.requestAuthorization(options: [.alert,.sound]) {
                if test {
                    let message = UNMutableNotificationContent()
                    message.title = "Bearing"
                    message.body = "Your test notification arrived."
                    message.sound = .default
                    let trigger = UNTimeIntervalNotificationTrigger(timeInterval:10, repeats:false)
                    try await center.add(UNNotificationRequest(identifier:testID, content:message, trigger:trigger))
                    status = "Test scheduled in 10 seconds. Focus or Scheduled Summary can delay alerts."
                } else {
                    for (i,m) in [morning,evening].enumerated() {
                        let message = UNMutableNotificationContent()
                        message.title = i == 0 ? "Morning briefing" : "Evening review"
                        message.body = i == 0 ? "Open Bearing to see your priorities." : "Review what’s done and what carries over."
                        message.sound = .default
                        let trigger = UNCalendarNotificationTrigger(dateMatching: DateComponents(hour:m/60, minute:m%60), repeats:true)
                        try await center.add(UNNotificationRequest(identifier:ids[i], content:message, trigger:trigger))
                    }
                    status = "Check your next reminders below."
                }
            }
        } catch { status = error.localizedDescription }
        await checkSchedule()
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Timed tasks") {
                    Toggle("Notify at start",isOn:$taskAlerts)
                        .onChange(of:taskAlerts) { _,enabled in
                            Task {
                                if enabled {
                                    let allowed=try? await center.requestAuthorization(options:[.alert,.sound])
                                    if allowed != true {taskAlerts=false}
                                    await checkSchedule()
                                }
                                store.updateAlerts()
                            }
                        }
                    if taskAlerts {
                        Toggle("Show task names in new alerts",isOn:$showAlertTitles)
                            .onChange(of:showAlertTitles){_,_ in store.updateAlerts()}
                    }
                    Text("Hold an alert to complete, snooze 15 minutes or move to tomorrow. Up to 56 starts and snoozes are scheduled locally. Refresh after web edits.").font(.footnote)
                }
                Section("Daily reminders") {
                    DatePicker("Morning",selection:time($morning),displayedComponents:.hourAndMinute)
                    DatePicker("Evening",selection:time($evening),displayedComponents:.hourAndMinute)
                    Button("Save daily reminders") { Task { await schedule(test:false) } }
                        .disabled(working || blocked || morning == evening)
                    if morning == evening { Text("Choose two different times.") }
                    Text("Times follow your iPhone’s local time. Task details stay off your lock screen.").font(.footnote)
                }
                Section("Notifications") {
                    if blocked {
                        Text("Notifications are off for Bearing.")
                        Button("Open Settings") {
                            if let url = URL(string:UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
                        }
                    } else {
                        Button("Send test in 10 seconds") { Task { await schedule(test:true) } }
                            .disabled(working)
                    }
                    if !status.isEmpty { Text(status).font(.footnote) }
                }
                Section("Next scheduled alerts") {
                    ForEach(ids, id:\.self) { id in
                        LabeledContent(id == ids[0] ? "Morning" : "Evening") {
                            if let next = scheduled[id] {
                                Text(next.formatted(date:.abbreviated,time:.shortened))
                            } else { Text("Off") }
                        }
                    }
                    Button("Turn off reminders",role:.destructive) {
                        center.removePendingNotificationRequests(withIdentifiers:ids+[testID])
                        scheduled.removeAll()
                        status = "Reminders turned off."
                    }.disabled(working)
                }
            }.navigationTitle("Briefings").toolbar { Button("Done") { dismiss() } }
             .task { await checkSchedule() }
             .onChange(of:phase) { _,value in if value == .active { Task { await checkSchedule() } } }
        }
    }
}

struct NewFinding: View {
    @EnvironmentObject var store:Store
    @Environment(\.dismiss) var dismiss
    @State var title=""
    @State var series="PNT Weekly Radar"
    @State var notes=""
    @State var link=""
    var body:some View {
        NavigationStack {
            Form {
                TextField("Collection",text:$series)
                TextField("Title",text:$title)
                TextField("Source URL (https)",text:$link).textInputAutocapitalization(.never).keyboardType(.URL)
                TextField("Notes",text:$notes,axis:.vertical)
                Button("Save finding"){
                    var p=store.planner
                    p.library.append(Finding(title:title,series:series,body:notes,type:"Notes",date:stamp(),why:"",location:"",url:link))
                    Task{ if await store.commit(p){dismiss()} }
                }.disabled(title.isEmpty || notes.isEmpty || (!link.isEmpty && !link.hasPrefix("https://")) || store.busy)
            }.navigationTitle("New finding").toolbar{Button("Cancel"){dismiss()}}
        }
    }
}

struct DayEvents: View {
    @State private var source=EKEventStore()
    @AppStorage("agendaSource") private var selection=""
    @State private var calendars:[EKCalendar]=[]
    @State private var events:[EKEvent]=[]
    @State private var note=""
    @State private var choosing=false
    private func reload() {
        events=[]
        guard EKEventStore.authorizationStatus(for:.event) == .fullAccess else {calendars=[];return}
        calendars=source.calendars(for:.event)
        guard let chosen=calendars.first(where:{$0.calendarIdentifier==selection}) else {return}
        let start=cal.startOfDay(for:Date())
        let query=source.predicateForEvents(withStart:start,end:cal.date(byAdding:.day,value:1,to:start)!,calendars:[chosen])
        events=source.events(matching:query).sorted{$0.startDate < $1.startDate}
    }
    var body:some View {
        Section("Calendar · Today") {
            if selection.isEmpty && !choosing {
                Button("Show a Google or Apple calendar") {
                    Task {
                        if (try? await source.requestFullAccessToEvents()) == true {
                            note="";choosing=true;reload()
                        } else {note="Allow Full Access in Settings → Privacy & Security → Calendars."}
                    }
                }
                Text(note.isEmpty ? "Uses accounts in Apple Calendar. Apple requires full access to read events. Bearing only displays them on this phone." : note).font(.caption)
            } else {
                Picker("Calendar",selection:$selection){
                    Text("Off").tag("")
                    ForEach(calendars,id:\.calendarIdentifier){Text($0.source.title+" · "+$0.title).tag($0.calendarIdentifier)}
                }
                if !selection.isEmpty {
                    if !calendars.contains(where:{$0.calendarIdentifier==selection}) {Text("Calendar unavailable. Check access in Settings.")}
                    else if events.isEmpty {Text("No events today")}
                    ForEach(events.indices,id:\.self){i in
                        let event=events[i]
                        VStack(alignment:.leading){
                            Text(event.title ?? "Busy")
                            Text(event.isAllDay ? "All day" : event.startDate.formatted(date:.omitted,time:.shortened)+" – "+event.endDate.formatted(date:.omitted,time:.shortened)).font(.caption).foregroundStyle(.secondary)
                        }
                    }
                }
                Button("Hide calendar"){selection="";choosing=false;events=[]}
            }
        }.onAppear{if !selection.isEmpty {reload()}}
        .onChange(of:selection){_,_ in reload()}
        .onReceive(NotificationCenter.default.publisher(for:.EKEventStoreChanged)){_ in if !selection.isEmpty {reload()}}
    }
}

final class NoRedirect:NSObject,URLSessionTaskDelegate {
    func urlSession(_ session:URLSession,task:URLSessionTask,willPerformHTTPRedirection response:HTTPURLResponse,newRequest request:URLRequest,completionHandler:@escaping (URLRequest?)->Void){completionHandler(nil)}
}
private func sealBackup(_ planner:Planner,password:String)throws->Data {
    var salt=[UInt8](repeating:0,count:16)
    guard SecRandomCopyBytes(kSecRandomDefault,16,&salt)==errSecSuccess else {throw SyncIssue.invalid}
    var key=[UInt8](repeating:0,count:32)
    let phrase=password.precomposedStringWithCanonicalMapping
    let status=phrase.withCString { ptr in
        CCKeyDerivationPBKDF(CCPBKDFAlgorithm(kCCPBKDF2),ptr,phrase.utf8.count,salt,16,CCPseudoRandomAlgorithm(kCCPRFHmacAlgSHA256),600000,&key,32)
    }
    guard status==kCCSuccess else {throw SyncIssue.invalid}
    let sealed=try AES.GCM.seal(JSONEncoder().encode(planner),using:SymmetricKey(data:key))
    guard let combined=sealed.combined else {throw SyncIssue.invalid}
    return Data("BEARING1".utf8)+Data(salt)+combined
}
