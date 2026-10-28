import Foundation
import AuthenticationServices
import CryptoKit

#if canImport(FirebaseAuth)
import FirebaseAuth
#endif
#if canImport(FirebaseFirestore)
import FirebaseFirestore
#endif
#if canImport(GoogleSignIn)
import GoogleSignIn
#endif
#if canImport(UIKit)
import UIKit
#endif

/// حذف الحساب نهائياً (مطلب App Store لكل تطبيق يسمح بإنشاء حساب):
/// 1. مسح كل مستندات `users/{uid}` ومجموعاتها الفرعية من Firestore.
/// 2. فك الارتباط مع المرضى الذين يتابعهم هذا الحساب (مستندا followers/companions لدى الطرف الآخر).
/// 3. حذف المستخدم من Firebase Auth، مع إعادة المصادقة إن طلبها Firebase (`requiresRecentLogin`).
/// 4. مسح البيانات المحلية ثم تسجيل الخروج (يقوم بهما `AuthModel.deleteAccount`).
///
/// النظير في أندرويد: `mobile/src/lib/accountDeletion.ts`.
enum AccountDeletionService {
    /// المجموعات الفرعية تحت `users/{uid}` كما تعرّفها `firestore.rules`.
    static let userSubcollections = ["data", "location", "locationAlerts", "symptomAlerts", "health", "care", "careFeed", "followers", "companions"]

    enum DeletionError: LocalizedError {
        case notSignedIn
        case cloudUnavailable
        case reauthenticationCancelled
        case missingPassword

        var errorDescription: String? {
            switch self {
            case .notSignedIn: "لا توجد جلسة سحابية لهذا الحساب. سجّل الدخول مجدداً ثم أعد المحاولة."
            case .cloudUnavailable: "حذف الحساب يحتاج اتصالاً بخدمة السحاب."
            case .reauthenticationCancelled: "أُلغي التحقق من الهوية؛ لم يُحذف الحساب."
            case .missingPassword: "أدخل كلمة المرور لتأكيد هويتك."
            }
        }
    }

    #if canImport(FirebaseAuth) && canImport(FirebaseFirestore)
    /// يحذف بيانات المستخدم ثم حسابه. تُستدعى على MainActor لأن إعادة المصادقة تعرض واجهة.
    /// - Parameters:
    ///   - linkedPatientUIDs: المرضى الذين يتابعهم هذا الحساب كشريك رعاية، لحذف ربطه لديهم.
    ///   - password: كلمة المرور لحسابات البريد (تُطلب مسبقاً حتى لا تنقطع العملية في منتصفها).
    @MainActor
    static func deleteAccount(linkedPatientUIDs: [String], password: String?) async throws {
        guard FirebaseBootstrap.isConfigured else { throw DeletionError.cloudUnavailable }
        guard let user = Auth.auth().currentUser else { throw DeletionError.notSignedIn }
        let uid = user.uid
        let db = Firestore.firestore()

        // حسابات البريد تُعاد مصادقتها أولاً: إن كانت كلمة المرور خاطئة نتوقف قبل مسح أي بيانات.
        if user.providerData.contains(where: { $0.providerID == EmailAuthProviderID }) {
            guard let password, !password.isEmpty else { throw DeletionError.missingPassword }
            guard let email = user.email else { throw DeletionError.notSignedIn }
            try await user.reauthenticate(with: EmailAuthProvider.credential(withEmail: email, password: password))
        }

        try await wipeFirestoreData(db: db, uid: uid, linkedPatientUIDs: linkedPatientUIDs)

        do {
            try await user.delete()
        } catch {
            guard (error as NSError).code == AuthErrorCode.requiresRecentLogin.rawValue else { throw error }
            try await reauthenticate(user: user, password: password)
            try await user.delete()
        }
    }

    /// يمسح كل ما كتبه المستخدم في Firestore وما يربطه بشركاء الرعاية.
    private static func wipeFirestoreData(db: Firestore, uid: String, linkedPatientUIDs: [String]) async throws {
        var pending: [DocumentReference] = []
        for name in userSubcollections {
            let snapshot = try await db.collection("users/\(uid)/\(name)").getDocuments()
            pending.append(contentsOf: snapshot.documents.map(\.reference))
        }
        // الربط لدى الطرف الآخر: مستندا المتابعة والموقع المرافق في حساب كل مريض يتابعه هذا الحساب.
        for patientUID in Set(linkedPatientUIDs) where patientUID != uid {
            pending.append(db.document("users/\(patientUID)/followers/\(uid)"))
            pending.append(db.document("users/\(patientUID)/companions/\(uid)"))
        }
        // دفعات Firestore محدودة بـ 500 عملية.
        for chunk in stride(from: 0, to: pending.count, by: 400).map({ Array(pending[$0..<min($0 + 400, pending.count)]) }) {
            let batch = db.batch()
            chunk.forEach { batch.deleteDocument($0) }
            try await batch.commit()
        }
    }

    /// إعادة المصادقة بنفس المزوّد الذي دخل به المستخدم.
    @MainActor
    private static func reauthenticate(user: User, password: String?) async throws {
        let providers = user.providerData.map(\.providerID)
        if providers.contains(EmailAuthProviderID) {
            guard let password, !password.isEmpty else { throw DeletionError.missingPassword }
            guard let email = user.email else { throw DeletionError.notSignedIn }
            try await user.reauthenticate(with: EmailAuthProvider.credential(withEmail: email, password: password))
            return
        }
        if providers.contains(GoogleAuthProviderID) {
            try await user.reauthenticate(with: googleCredential())
            return
        }
        if providers.contains("apple.com") {
            try await user.reauthenticate(with: AppleReauthenticator().credential())
            return
        }
        throw DeletionError.reauthenticationCancelled
    }

    @MainActor
    private static func googleCredential() async throws -> AuthCredential {
        #if canImport(GoogleSignIn) && canImport(UIKit)
        guard let clientID = FirebaseBootstrap.googleClientID, let presenter = topViewController() else {
            throw DeletionError.reauthenticationCancelled
        }
        GIDSignIn.sharedInstance.configuration = GIDConfiguration(clientID: clientID)
        do {
            let result = try await GIDSignIn.sharedInstance.signIn(withPresenting: presenter)
            guard let idToken = result.user.idToken?.tokenString else { throw DeletionError.reauthenticationCancelled }
            return GoogleAuthProvider.credential(withIDToken: idToken, accessToken: result.user.accessToken.tokenString)
        } catch {
            let nsError = error as NSError
            if nsError.domain == "com.google.GIDSignIn", nsError.code == -5 { throw DeletionError.reauthenticationCancelled }
            throw error
        }
        #else
        throw DeletionError.reauthenticationCancelled
        #endif
    }

    #if canImport(UIKit)
    private static func topViewController() -> UIViewController? {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        guard let window = scenes.flatMap(\.windows).first(where: \.isKeyWindow) ?? scenes.first?.windows.first,
              var top = window.rootViewController else { return nil }
        while let presented = top.presentedViewController { top = presented }
        return top
    }
    #endif
    #endif
}

#if canImport(FirebaseAuth)
/// يعرض نافذة «تسجيل الدخول عبر Apple» ويعيد هوية Firebase الموافقة لها، لإعادة المصادقة قبل الحذف.
@MainActor
private final class AppleReauthenticator: NSObject, ASAuthorizationControllerDelegate, ASAuthorizationControllerPresentationContextProviding {
    private var continuation: CheckedContinuation<AuthCredential, any Error>?
    private var nonce = ""
    /// يُبقي الكائن حياً حتى ينتهي التفويض (الـ controller لا يحتفظ بالمفوَّض).
    private var retainedSelf: AppleReauthenticator?

    func credential() async throws -> AuthCredential {
        nonce = Self.randomNonce()
        let request = ASAuthorizationAppleIDProvider().createRequest()
        request.requestedScopes = []
        request.nonce = Self.sha256(nonce)
        let controller = ASAuthorizationController(authorizationRequests: [request])
        controller.delegate = self
        controller.presentationContextProvider = self
        retainedSelf = self
        return try await withCheckedThrowingContinuation { continuation in
            self.continuation = continuation
            controller.performRequests()
        }
    }

    func authorizationController(controller: ASAuthorizationController, didCompleteWithAuthorization authorization: ASAuthorization) {
        defer { retainedSelf = nil }
        guard let credential = authorization.credential as? ASAuthorizationAppleIDCredential,
              let tokenData = credential.identityToken,
              let token = String(data: tokenData, encoding: .utf8) else {
            continuation?.resume(throwing: AccountDeletionService.DeletionError.reauthenticationCancelled)
            return
        }
        continuation?.resume(returning: OAuthProvider.appleCredential(withIDToken: token, rawNonce: nonce, fullName: nil))
        continuation = nil
    }

    func authorizationController(controller: ASAuthorizationController, didCompleteWithError error: any Error) {
        defer { retainedSelf = nil }
        let nsError = error as NSError
        if nsError.domain == ASAuthorizationError.errorDomain, nsError.code == ASAuthorizationError.canceled.rawValue {
            continuation?.resume(throwing: AccountDeletionService.DeletionError.reauthenticationCancelled)
        } else {
            continuation?.resume(throwing: error)
        }
        continuation = nil
    }

    func presentationAnchor(for controller: ASAuthorizationController) -> ASPresentationAnchor {
        #if canImport(UIKit)
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        return scenes.flatMap(\.windows).first(where: \.isKeyWindow) ?? ASPresentationAnchor()
        #else
        return ASPresentationAnchor()
        #endif
    }

    private static func randomNonce(length: Int = 32) -> String {
        let charset = Array("0123456789ABCDEFGHIJKLMNOPQRSTUVXYZabcdefghijklmnopqrstuvwxyz-._")
        return String((0..<length).map { _ in charset[Int.random(in: 0..<charset.count)] })
    }

    private static func sha256(_ input: String) -> String {
        SHA256.hash(data: Data(input.utf8)).map { String(format: "%02x", $0) }.joined()
    }
}
#endif
