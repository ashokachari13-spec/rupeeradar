/// OAuth setup for Google Drive backup (user's own Drive only).
///
/// One-time setup in Google Cloud Console:
/// 1. Create a project and enable **Google Drive API**.
/// 2. Configure OAuth consent screen (External / Testing is fine).
/// 3. Create an **Android** OAuth client:
///    - Package: com.example.expense_intelligence
///    - SHA-1: from `cd android; ./gradlew signingReport` (debug keystore)
/// 4. Optional: create a **Web** client and paste its client ID below as
///    [serverClientId] if Android sign-in fails without it.
///
/// Scopes used: drive.file (only files this app creates) + email.
class GoogleOAuthConfig {
  GoogleOAuthConfig._();

  /// Web OAuth client ID (optional on Android; often required for reliable tokens).
  /// Leave empty until you create one in Google Cloud Console.
  static const String serverClientId = '';
}
