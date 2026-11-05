import Foundation
import Observation
import AuthenticationServices
import CryptoKit

#if canImport(FirebaseAuth)
import FirebaseAuth
#endif
#if canImport(GoogleSignIn)
import GoogleSignIn
#endif
#if canImport(UIKit)
import UIKit
#endif

/// حالة تسجيل الدخول ومصادر المصادقة (Apple، Google، البريد).
///
/// عند تهيئة Firebase تُستخدم Firebase Auth لكل الطرق ويحصل الحساب على معرّف سحابي
/// تُحفظ به بياناته في Firestore. وبدونه يعمل Apple محلياً، ويبقى البريد تحققاً محلياً،
/// ويعرض Google تعليمات الإعداد.
@Observable
final class AuthModel {
    enum Provider: String, Codable, Equatable {
        case apple
        case google
        case email
        /// دخول دون حساب عبر زر «تخطي»؛ البيانات تبقى على الجهاز فقط.
        case guest
    }

    struct Account: Codable, Equatable {
        var userID: String
        var displayName: String
        var email: String?
        var provider: Provider
        /// معرّف المستخدم في Firebase؛ وجوده يعني أن المزامنة السحابية متاحة لهذا الحساب.
        var firebaseUID: String?
        /// صورة حساب الدخول (من Google عادةً)؛ تُعرض في بطاقة الحساب إن لم تُضَف صورة شخصية محلياً.
        var photoURL: URL?

        init(userID: String, displayName: String, email: String?, provider: Provider, firebaseUID: String? = nil, photoURL: URL? = nil) {
            self.userID = userID
            self.displayName = displayName
            self.email = email
            self.provider = provider
            self.firebaseUID = firebaseUID
            self.photoURL = photoURL
        }

        private enum CodingKeys: String, CodingKey { case userID, displayName, email, provider, firebaseUID, photoURL }

        init(from decoder: any Decoder) throws {
            let container = try decoder.container(keyedBy: CodingKeys.self)
            userID = try container.decode(String.self, forKey: .userID)
            displayName = try container.decode(String.self, forKey: .displayName)
            email = try container.decodeIfPresent(String.self, forKey: .email)
            provider = try container.decode(Provider.self, forKey: .provider)
            firebaseUID = try container.decodeIfPresent(String.self, forKey: .firebaseUID)
            photoURL = try container.decodeIfPresent(URL.self, forKey: .photoURL)
        }
    }

    private(set) var account: Account?
    /// حالة الجلسة السحابية الفعلية، مصدرها Firebase لا الحساب المحفوظ محلياً.
    enum SessionState: Equatable {
        /// لا حساب.
        case signedOut
        /// ضيف بلا سحاب.
        case guest
        /// حساب محلي فقط (Firebase غير مهيأ أو لم يُفعَّل عند الدخول).
        case localOnly
        /// الحساب مسجّل سحابياً لكن جلسة Firebase انتهت أو فُقدت؛ يلزم إعادة الدخول.
        case expired
        /// جلسة سحابية حية.
        case cloud
    }
    private(set) var sessionState: SessionState = .signedOut
    /// هل يحتاج المستخدم لإعادة تسجيل الدخول لاستعادة المزامنة والمشاركة؟
    var needsReauthentication: Bool { sessionState == .expired }
    /// رسالة خطأ تُعرض في نافذة مركزية، وتُمسح بعد الإغلاق.
    var errorMessage: String?

    private(set) var isBusy = false
    /// يصير صحيحاً بعد حذف الحساب؛ يعرض الجذر رسالة الإغلاق (شاشة الإعدادات تختفي بمجرد تسجيل الخروج).
    private(set) var accountWasDeleted = false
    /// يرتفع مرة واحدة بعد إنشاء حساب جديد (بريد أو Google أو Apple) لعرض نافذة الترحيب والشكر.
    var pendingWelcome = false

    var isSignedIn: Bool { account != nil }
    /// هل Firebase مهيأ لتعمل المصادقة والمزامنة سحابياً؟
    var isCloudAvailable: Bool { FirebaseBootstrap.isConfigured }

    private let storageKey = "jorah.account"
    private let defaults: UserDefaults
    /// القيمة العشوائية الخام لطلب Apple الحالي، تُرسل مشفّرة إلى Apple وخاماً إلى Firebase.
    private var currentAppleNonce: String?

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        if let data = defaults.data(forKey: storageKey),
           let saved = try? JSONDecoder().decode(Account.self, from: data) {
            account = saved
        }
        reconcileWithCloudSession()
        observeCloudSession()
    }

    /// مراقبة جلسة Firebase لحظياً: أي تغيير (دخول، خروج، انتهاء الرمز) ينعكس فوراً على الحساب وحالة الجلسة،
    /// فلا تبقى الشاشة «كأنها خارج الجلسة» بينما المستخدم مسجّل، ولا العكس.
    private func observeCloudSession() {
        #if canImport(FirebaseAuth)
        guard isCloudAvailable else {
            refreshSessionState()
            return
        }
        _ = Auth.auth().addStateDidChangeListener { [weak self] _, _ in
            Task { @MainActor in
                guard let self else { return }
                self.reconcileWithCloudSession()
                await self.restoreCloudSessionIfNeeded()
            }
        }
        #else
        refreshSessionState()
        #endif
    }

    /// يحدّث حالة الجلسة من الحساب المحفوظ وجلسة Firebase الحالية.
    func refreshSessionState() {
        guard let account else {
            sessionState = .signedOut
            return
        }
        if account.provider == .guest {
            sessionState = .guest
            return
        }
        #if canImport(FirebaseAuth)
        guard isCloudAvailable else {
            sessionState = .localOnly
            return
        }
        if let user = Auth.auth().currentUser, user.uid == account.firebaseUID {
            sessionState = .cloud
        } else if account.firebaseUID != nil {
            sessionState = .expired
        } else {
            sessionState = .localOnly
        }
        #else
        sessionState = .localOnly
        #endif
    }

    /// إن كان الحساب سحابياً لكن جلسة Firebase مفقودة: يحاول استعادة جلسة Google صامتاً، وإلا يعلّم الحاجة لإعادة الدخول.
    func restoreCloudSessionIfNeeded() async {
        refreshSessionState()
        guard sessionState == .expired || (sessionState == .localOnly && account?.provider == .google) else { return }
        #if canImport(GoogleSignIn) && canImport(FirebaseAuth)
        guard isCloudAvailable, account?.provider == .google else { return }
        do {
            let user = try await GIDSignIn.sharedInstance.restorePreviousSignIn()
            guard let idToken = user.idToken?.tokenString else { return }
            let credential = GoogleAuthProvider.credential(withIDToken: idToken, accessToken: user.accessToken.tokenString)
            _ = try await Auth.auth().signIn(with: credential)
            reconcileWithCloudSession()
            refreshSessionState()
        } catch {
            refreshSessionState()
        }
        #endif
    }

    /// إعادة تسجيل الدخول بنفس المزود: Google صامتاً أو بنافذته، وغيره بالعودة إلى شاشة الدخول مع بقاء البيانات محلياً.
    func reauthenticate() {
        guard let account else { return }
        switch account.provider {
        case .google:
            Task {
                await restoreCloudSessionIfNeeded()
                if sessionState != .cloud { signInWithGoogle() }
            }
        case .apple, .email:
            signOut(keepLocalData: true)
        case .guest:
            break
        }
    }


    /// يطابق الحساب المحفوظ محلياً مع جلسة Firebase الفعلية: إن كان المستخدم مسجّلاً سحابياً بينما الحساب المحلي
    /// «ضيف» أو فارغ أو بلا معرّف سحابي، يُعتمد الحساب الحقيقي حتى لا تعرض الإعدادات «غير مسجّل» أو «ضيف» خطأً.
    func reconcileWithCloudSession() {
        #if canImport(FirebaseAuth)
        guard isCloudAvailable, let user = Auth.auth().currentUser else { return }
        // الحساب المحفوظ قبل دعم الصورة والبريد يُكمَل من Firebase دون تغيير هويته.
        if let saved = account, saved.firebaseUID == user.uid, saved.provider != .guest {
            var refreshed = saved
            if refreshed.photoURL == nil, let photoURL = user.photoURL { refreshed.photoURL = photoURL }
            if refreshed.email?.isEmpty != false, let email = user.email { refreshed.email = email }
            if refreshed != saved { save(refreshed) }
            return
        }
        let needsUpdate = account == nil || account?.provider == .guest || account?.firebaseUID != user.uid
        guard needsUpdate else { return }

        let providerID = user.providerData.first?.providerID ?? ""
        let provider: Provider = providerID.contains("google") ? .google : (providerID.contains("apple") ? .apple : .email)
        let fallbackName = user.email?.split(separator: "@").first.map(String.init) ?? "مستخدم جرعة"
        let name = user.displayName?.isEmpty == false ? user.displayName! : (account?.provider == .guest ? fallbackName : (account?.displayName ?? fallbackName))
        let prefix = provider == .google ? "google" : (provider == .apple ? "apple" : "email")
        save(Account(userID: "\(prefix):\(provider == .email ? (user.email ?? user.uid) : user.uid)", displayName: name, email: user.email ?? account?.email, provider: provider, firebaseUID: user.uid, photoURL: user.photoURL ?? account?.photoURL))
        #endif
    }


    // MARK: - Apple

    /// يضبط طلب Apple: النطاقات المطلوبة وقيمة nonce لربط الهوية بـ Firebase.
    func prepareAppleRequest(_ request: ASAuthorizationAppleIDRequest) {
        request.requestedScopes = [.fullName, .email]
        let nonce = Self.randomNonce()
        currentAppleNonce = nonce
        request.nonce = Self.sha256(nonce)
    }

    func handleAppleAuthorization(_ result: Result<ASAuthorization, any Error>) {
        switch result {
        case .success(let authorization):
            guard let credential = authorization.credential as? ASAuthorizationAppleIDCredential else {
                errorMessage = "تعذر قراءة بيانات حساب Apple."
                return
            }
            // Apple ترسل الاسم في أول تسجيل فقط، فنحتفظ بالاسم السابق إن وُجد.
            let formattedName = credential.fullName.flatMap { PersonNameComponentsFormatter().string(from: $0) }?
                .trimmingCharacters(in: .whitespaces)
            let name = (formattedName?.isEmpty == false ? formattedName : nil)
                ?? account?.displayName
                ?? "مستخدم جرعة"
            let localAccount = Account(
                userID: credential.user,
                displayName: name,
                email: (credential.email?.isEmpty == false ? credential.email : nil) ?? account?.email,
                provider: .apple
            )
            save(localAccount)
            linkAppleWithFirebase(credential: credential, fullName: credential.fullName, baseAccount: localAccount)

        case .failure(let error):
            let nsError = error as NSError
            // الإلغاء من المستخدم ليس خطأً يستحق رسالة.
            if nsError.domain == ASAuthorizationError.errorDomain,
               nsError.code == ASAuthorizationError.canceled.rawValue {
                return
            }
            errorMessage = "تعذر تسجيل الدخول عبر Apple. تأكد من تسجيل الدخول إلى iCloud على الجهاز ثم أعد المحاولة."
        }
    }

    /// يبادل رمز Apple بهوية Firebase ليحصل الحساب على معرّف سحابي.
    private func linkAppleWithFirebase(credential: ASAuthorizationAppleIDCredential, fullName: PersonNameComponents?, baseAccount: Account) {
        #if canImport(FirebaseAuth)
        guard isCloudAvailable,
              let nonce = currentAppleNonce,
              let tokenData = credential.identityToken,
              let token = String(data: tokenData, encoding: .utf8) else { return }
        let firebaseCredential = OAuthProvider.appleCredential(withIDToken: token, rawNonce: nonce, fullName: fullName)
        Task { @MainActor [weak self] in
            guard let self else { return }
            isBusy = true
            defer { isBusy = false }
            do {
                let result = try await Auth.auth().signIn(with: firebaseCredential)
                var cloudAccount = baseAccount
                cloudAccount.firebaseUID = result.user.uid
                // Apple لا يُرسل البريد إلا في أول تفويض؛ Firebase يحتفظ به بعدها على حساب هذا
                // المعرّف، فنستعيده منه إن غاب محلياً (مثلاً بعد حذف التطبيق وإعادة تثبيته).
                if cloudAccount.email?.isEmpty != false { cloudAccount.email = result.user.email }
                save(cloudAccount)
                if result.additionalUserInfo?.isNewUser == true { pendingWelcome = true }
            } catch {
                // الدخول المحلي نجح؛ نكتفي بتسجيل أن السحاب غير متاح لهذا الحساب.
                errorMessage = "تم الدخول، لكن تعذر تفعيل المزامنة السحابية: \(error.localizedDescription)"
            }
        }
        #endif
    }

    // MARK: - Google

    /// تسجيل الدخول عبر Google ثم Firebase. يتطلب حزمة GoogleSignIn وملف الإعدادات.
    func signInWithGoogle() {
        #if canImport(GoogleSignIn) && canImport(FirebaseAuth)
        guard isCloudAvailable else {
            errorMessage = "تسجيل الدخول عبر Google يحتاج ملف GoogleService-Info.plist داخل المشروع. راجع دليل الإعداد FIREBASE_SETUP.md."
            return
        }
        guard let clientID = FirebaseBootstrap.googleClientID else {
            // الملف موجود لكنه نُزّل قبل تفعيل مزود Google، فلا يحتوي CLIENT_ID.
            errorMessage = "ملف GoogleService-Info.plist الحالي لا يحتوي معرّف عميل Google. فعّل Google في Firebase ← Authentication ثم أعد تنزيل الملف واستبدله في المشروع."
            return
        }
        #if canImport(UIKit)
        guard let presenter = Self.topViewController() else {
            errorMessage = "تعذر عرض نافذة Google. أعد المحاولة."
            return
        }
        GIDSignIn.sharedInstance.configuration = GIDConfiguration(clientID: clientID)
        Task { @MainActor [weak self] in
            guard let self else { return }
            isBusy = true
            defer { isBusy = false }
            do {
                let result = try await GIDSignIn.sharedInstance.signIn(withPresenting: presenter)
                guard let idToken = result.user.idToken?.tokenString else {
                    errorMessage = "لم يُستلم رمز الهوية من Google."
                    return
                }
                let credential = GoogleAuthProvider.credential(withIDToken: idToken, accessToken: result.user.accessToken.tokenString)
                let authResult = try await Auth.auth().signIn(with: credential)
                let googleName = result.user.profile?.name
                let firebaseName = authResult.user.displayName
                let name = (googleName?.isEmpty == false ? googleName : nil)
                    ?? (firebaseName?.isEmpty == false ? firebaseName : nil)
                    ?? "مستخدم جرعة"
                save(Account(
                    userID: "google:\(authResult.user.uid)",
                    displayName: name,
                    email: result.user.profile?.email ?? authResult.user.email,
                    provider: .google,
                    firebaseUID: authResult.user.uid,
                    photoURL: result.user.profile?.imageURL(withDimension: 200) ?? authResult.user.photoURL
                ))
                if authResult.additionalUserInfo?.isNewUser == true { pendingWelcome = true }
            } catch {
                let nsError = error as NSError
                // إلغاء المستخدم (GIDSignInError.canceled = -5) لا يستحق رسالة.
                if nsError.domain == "com.google.GIDSignIn", nsError.code == -5 { return }
                errorMessage = "تعذر تسجيل الدخول عبر Google: \(error.localizedDescription)"
            }
        }
        #else
        errorMessage = "تسجيل الدخول عبر Google متاح على iPhone وiPad فقط."
        #endif
        #else
        errorMessage = "تسجيل الدخول عبر Google يتطلب إضافة حزمتي Firebase وGoogleSignIn إلى المشروع. راجع دليل الإعداد FIREBASE_SETUP.md."
        #endif
    }

    // MARK: - البريد وكلمة المرور

    func signIn(email: String, password: String) async {
        guard let validEmail = validatedEmail(email) else { return }
        guard password.count >= 6 else {
            errorMessage = "كلمة المرور يجب ألا تقل عن ٦ أحرف."
            return
        }
        #if canImport(FirebaseAuth)
        if isCloudAvailable {
            isBusy = true
            defer { isBusy = false }
            do {
                let result = try await Auth.auth().signIn(withEmail: validEmail, password: password)
                let name = result.user.displayName ?? validEmail.split(separator: "@").first.map(String.init) ?? "مستخدم جرعة"
                save(Account(userID: "email:\(validEmail)", displayName: name, email: validEmail, provider: .email, firebaseUID: result.user.uid))
            } catch {
                errorMessage = Self.arabicMessage(for: error)
            }
            return
        }
        #endif
        let name = validEmail.split(separator: "@").first.map(String.init) ?? "مستخدم جرعة"
        save(Account(userID: "email:\(validEmail)", displayName: name, email: validEmail, provider: .email))
    }

    func register(name: String, email: String, password: String, confirmation: String) async {
        let trimmedName = name.trimmingCharacters(in: .whitespaces)
        guard !trimmedName.isEmpty else {
            errorMessage = "يرجى كتابة الاسم."
            return
        }
        guard let validEmail = validatedEmail(email) else { return }
        guard password.count >= 6 else {
            errorMessage = "كلمة المرور يجب ألا تقل عن ٦ أحرف."
            return
        }
        guard password == confirmation else {
            errorMessage = "كلمتا المرور غير متطابقتين."
            return
        }
        #if canImport(FirebaseAuth)
        if isCloudAvailable {
            isBusy = true
            defer { isBusy = false }
            do {
                let result = try await Auth.auth().createUser(withEmail: validEmail, password: password)
                let change = result.user.createProfileChangeRequest()
                change.displayName = trimmedName
                try? await change.commitChanges()
                save(Account(userID: "email:\(validEmail)", displayName: trimmedName, email: validEmail, provider: .email, firebaseUID: result.user.uid))
                pendingWelcome = true
            } catch {
                errorMessage = Self.arabicMessage(for: error)
            }
            return
        }
        #endif
        save(Account(userID: "email:\(validEmail)", displayName: trimmedName, email: validEmail, provider: .email))
        pendingWelcome = true
    }

    /// المتابعة كضيف من زر «تخطي» في شاشة الدخول؛ تُنهى أي جلسة سحابية قائمة حتى لا تتعارض مع وضع الضيف.
    func continueAsGuest() {
        #if canImport(FirebaseAuth)
        if isCloudAvailable { try? Auth.auth().signOut() }
        #endif
        save(Account(userID: "guest", displayName: "ضيف", email: nil, provider: .guest))
    }


    /// يرسل رابط إعادة التعيين عبر Firebase إن كان مهيأً، ويعيد ما إذا كان البريد صالحاً.
    func requestPasswordReset(email: String) async -> Bool {
        guard let validEmail = validatedEmail(email) else { return false }
        #if canImport(FirebaseAuth)
        if isCloudAvailable {
            do {
                try await Auth.auth().sendPasswordReset(withEmail: validEmail)
            } catch {
                errorMessage = Self.arabicMessage(for: error)
                return false
            }
        }
        #endif
        return true
    }

    /// - Parameter keepLocalData: عند إعادة المصادقة فقط؛ الخروج العادي لا يمسّ البيانات المحلية أصلاً.
    func signOut(keepLocalData: Bool = false) {
        account = nil
        sessionState = .signedOut
        defaults.removeObject(forKey: storageKey)

        #if canImport(FirebaseAuth)
        try? Auth.auth().signOut()
        #endif
        #if canImport(GoogleSignIn)
        GIDSignIn.sharedInstance.signOut()
        #endif
    }

    // MARK: - حذف الحساب

    /// أخطاء حذف الحساب التي تحتاج تدخلاً من المستخدم.
    enum DeletionError: LocalizedError {
        case needsPassword
        case needsAppleConfirmation
        case cancelled

        var errorDescription: String? {
            switch self {
            case .needsPassword: "أدخل كلمة المرور لتأكيد الحذف."
            case .needsAppleConfirmation: "أكّد هويتك عبر Apple لإتمام الحذف."
            case .cancelled: nil
            }
        }
    }

    /// يحذف الحساب نهائياً: يعيد التحقق من الهوية، يمسح البيانات السحابية، يحذف مستخدم Firebase، ثم يمسح الجهاز.
    ///
    /// إعادة التحقق تسبق أي حذف حتى لا يبقى حساب بلا بيانات إن رفضت Firebase الحذف لقِدم الجلسة.
    /// - Parameters:
    ///   - password: كلمة المرور لحسابات البريد.
    ///   - apple: تفويض Apple جديد لحسابات Apple.
    ///   - followedPatientUIDs: مرضى كان هذا الحساب شريك رعاية لهم، لإزالته من متابعيهم.
    /// - Returns: `true` عند اكتمال الحذف؛ وإلا تُضبط `errorMessage` ويبقى كل شيء كما هو.
    @discardableResult
    func deleteAccount(password: String? = nil, apple: ASAuthorization? = nil, followedPatientUIDs: [String] = []) async -> Bool {
        guard let account else { return false }
        isBusy = true
        defer { isBusy = false }

        #if canImport(FirebaseAuth)
        if account.provider != .guest, isCloudAvailable, let user = Auth.auth().currentUser {
            do {
                let appleCode = try await reauthenticateForDeletion(user: user, account: account, password: password, apple: apple)
                try await AccountDataEraser.eraseCloudData(uid: user.uid, followedPatientUIDs: followedPatientUIDs)
                // Apple تشترط إلغاء رمز الوصول عند حذف حساب سجّل بها.
                if let appleCode { try? await Auth.auth().revokeToken(withAuthorizationCode: appleCode) }
                try await user.delete()
            } catch DeletionError.cancelled {
                return false
            } catch let error as DeletionError {
                errorMessage = error.errorDescription
                return false
            } catch {
                errorMessage = "تعذّر حذف الحساب: \(Self.arabicMessage(for: error))"
                return false
            }
        }
        #endif

        AccountDataEraser.eraseLocalData()
        signOut()
        accountWasDeleted = true
        return true
    }

    #if canImport(FirebaseAuth)
    /// يعيد تحقق المستخدم بطريقة دخوله، ويعيد رمز تفويض Apple (إن وُجد) لإلغائه لاحقاً.
    private func reauthenticateForDeletion(user: User, account: Account, password: String?, apple: ASAuthorization?) async throws -> String? {
        switch account.provider {
        case .email:
            guard let email = account.email ?? user.email, let password, !password.isEmpty else { throw DeletionError.needsPassword }
            try await user.reauthenticate(with: EmailAuthProvider.credential(withEmail: email, password: password))
            return nil

        case .apple:
            guard let apple,
                  let credential = apple.credential as? ASAuthorizationAppleIDCredential,
                  let nonce = currentAppleNonce,
                  let tokenData = credential.identityToken,
                  let token = String(data: tokenData, encoding: .utf8) else { throw DeletionError.needsAppleConfirmation }
            try await user.reauthenticate(with: OAuthProvider.appleCredential(withIDToken: token, rawNonce: nonce, fullName: nil))
            return credential.authorizationCode.flatMap { String(data: $0, encoding: .utf8) }

        case .google:
            #if canImport(GoogleSignIn) && canImport(UIKit)
            guard let clientID = FirebaseBootstrap.googleClientID, let presenter = Self.topViewController() else { throw DeletionError.cancelled }
            GIDSignIn.sharedInstance.configuration = GIDConfiguration(clientID: clientID)
            do {
                let result = try await GIDSignIn.sharedInstance.signIn(withPresenting: presenter)
                guard let idToken = result.user.idToken?.tokenString else { throw DeletionError.cancelled }
                try await user.reauthenticate(with: GoogleAuthProvider.credential(withIDToken: idToken, accessToken: result.user.accessToken.tokenString))
            } catch {
                // إلغاء المستخدم نافذة Google (GIDSignInError.canceled = -5) ليس خطأً.
                let nsError = error as NSError
                if nsError.domain == "com.google.GIDSignIn", nsError.code == -5 { throw DeletionError.cancelled }
                throw error
            }
            return nil
            #else
            throw DeletionError.cancelled
            #endif

        case .guest:
            return nil
        }
    }
    #endif

    // MARK: - مساعدات

    private func validatedEmail(_ raw: String) -> String? {
        let email = raw.trimmingCharacters(in: .whitespaces).lowercased()
        let parts = email.split(separator: "@")
        guard parts.count == 2, parts[1].contains(".") else {
            errorMessage = "يرجى إدخال بريد إلكتروني صحيح."
            return nil
        }
        return email
    }

    private func save(_ newAccount: Account) {
        var newAccount = newAccount
        // بعض مزوّدي الدخول (خاصة Google) قد يعيدون اسماً فارغاً وليس nil، فلا يلتقطه `??`؛
        // هذا الحارس يمنع ظهور الاسم فارغاً تماماً في كل شاشة تعرضه.
        if newAccount.displayName.trimmingCharacters(in: .whitespaces).isEmpty {
            newAccount.displayName = "مستخدم جرعة"
        }
        account = newAccount
        if let data = try? JSONEncoder().encode(newAccount) {
            defaults.set(data, forKey: storageKey)
        }
        refreshSessionState()

    }

    private static func randomNonce(length: Int = 32) -> String {
        let charset = Array("0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz-._")
        return String((0..<length).map { _ in charset[Int.random(in: 0..<charset.count)] })
    }

    private static func sha256(_ input: String) -> String {
        SHA256.hash(data: Data(input.utf8)).map { String(format: "%02x", $0) }.joined()
    }

    #if canImport(UIKit)
    /// أعلى متحكم عرض ظاهر، لعرض نافذة Google فوقه.
    private static func topViewController() -> UIViewController? {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        guard let window = scenes.flatMap(\.windows).first(where: \.isKeyWindow) else { return nil }
        var top = window.rootViewController
        while let presented = top?.presentedViewController { top = presented }
        return top
    }
    #endif

    #if canImport(FirebaseAuth)
    /// رسائل عربية لأشهر أخطاء Firebase Auth.
    private static func arabicMessage(for error: any Error) -> String {
        // المقارنة بالقيمة الخام تعمل مع إصدارات Firebase 10 و11 على السواء.
        switch (error as NSError).code {
        case AuthErrorCode.wrongPassword.rawValue, AuthErrorCode.invalidCredential.rawValue:
            return "كلمة المرور غير صحيحة."
        case AuthErrorCode.userNotFound.rawValue:
            return "لا يوجد حساب بهذا البريد. اختر «إنشاء حساب جديد»."
        case AuthErrorCode.emailAlreadyInUse.rawValue:
            return "هذا البريد مسجّل مسبقاً. اختر «تسجيل الدخول»."
        case AuthErrorCode.weakPassword.rawValue:
            return "كلمة المرور ضعيفة، استخدم ٦ أحرف فأكثر."
        case AuthErrorCode.invalidEmail.rawValue:
            return "صيغة البريد الإلكتروني غير صحيحة."
        case AuthErrorCode.networkError.rawValue:
            return "لا يوجد اتصال بالإنترنت."
        case AuthErrorCode.tooManyRequests.rawValue:
            return "محاولات كثيرة، انتظر قليلاً ثم أعد المحاولة."
        default:
            return error.localizedDescription
        }
    }
    #endif
}
