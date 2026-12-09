//
//  DeviceAuthenticator.swift
//  Loomy
//
//  The real `Authenticating`: Face ID / Touch ID first, then the iPhone passcode.
//

import LocalAuthentication

struct DeviceAuthenticator: Authenticating {
    var canAuthenticate: Bool {
        LAContext().canEvaluatePolicy(.deviceOwnerAuthentication, error: nil)
    }

    var biometry: Biometry {
        let context = LAContext()
        // biometryType is only filled in after a canEvaluatePolicy call.
        _ = context.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: nil)
        switch context.biometryType {
        case .faceID: return .faceID
        case .touchID: return .touchID
        case .opticID: return .opticID
        default: return .none
        }
    }

    func authenticate(reason: String) async -> AuthenticationResult {
        let context = LAContext()
        do {
            return try await context.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: reason) ? .success : .failed
        } catch let error as LAError {
            switch error.code {
            case .userCancel, .systemCancel, .appCancel: return .cancelled
            case .notInteractive: return .notInFront
            case .passcodeNotSet: return .unavailable
            default: return .failed
            }
        } catch {
            return .failed
        }
    }
}
