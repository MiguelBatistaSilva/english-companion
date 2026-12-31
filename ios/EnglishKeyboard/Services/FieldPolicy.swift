import UIKit

/// Decide se o conteúdo do campo pode ser traduzido. Depende de o app informar o tipo do campo.
@MainActor
enum FieldPolicy {
    private static let blockedKeyboards: [UIKeyboardType] = [
        .URL, .emailAddress, .numberPad, .phonePad, .namePhonePad, .decimalPad, .asciiCapableNumberPad,
    ]
    private static let blockedContent: [UITextContentType] = [
        .password, .newPassword, .oneTimeCode, .username, .emailAddress, .URL,
        .telephoneNumber, .creditCardNumber,
    ]

    static func allowsTranslation(_ proxy: any UITextDocumentProxy) -> Bool {
        if proxy.isSecureTextEntry ?? false { return false }
        if let type = proxy.keyboardType, blockedKeyboards.contains(type) { return false }
        if let content = proxy.textContentType ?? nil, blockedContent.contains(content) { return false }
        return true
    }
}
