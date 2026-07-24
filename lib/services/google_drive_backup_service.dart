import 'dart:convert';

import 'package:extension_google_sign_in_as_googleapis_auth/extension_google_sign_in_as_googleapis_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:googleapis/drive/v3.dart' as drive;

import '../config/google_oauth_config.dart';
import '../models/backup_snapshot.dart';
import 'backup_service.dart';
import 'profile_service.dart';

class DriveBackupResult {
  const DriveBackupResult.success({
    required this.message,
    this.accountEmail,
    this.snapshot,
  }) : error = null;

  const DriveBackupResult.failure(this.message)
      : error = message,
        accountEmail = null,
        snapshot = null;

  final String message;
  final String? error;
  final String? accountEmail;
  final BackupSnapshot? snapshot;

  bool get isSuccess => error == null;
}

/// Uploads/downloads RupeeRadar backup JSON to the signed-in user's Google Drive.
/// Uses drive.file so only files created by this app are accessible.
class GoogleDriveBackupService {
  GoogleDriveBackupService._();
  static final GoogleDriveBackupService instance = GoogleDriveBackupService._();

  static const _backupFileName = 'RupeeRadar_backup.json';
  static const _mimeJson = 'application/json';
  static const _scopes = <String>[
    drive.DriveApi.driveFileScope,
    'email',
  ];

  GoogleSignIn? _signIn;
  GoogleSignInAccount? _account;

  GoogleSignInAccount? get currentAccount => _account;
  bool get isSignedIn => _account != null;

  GoogleSignIn get _client {
    return _signIn ??= GoogleSignIn(
      scopes: _scopes,
      serverClientId: GoogleOAuthConfig.serverClientId.isEmpty
          ? null
          : GoogleOAuthConfig.serverClientId,
    );
  }

  Future<GoogleSignInAccount?> signIn() async {
    final existing = _client.currentUser;
    if (existing != null) {
      _account = existing;
      return existing;
    }
    final silent = await _client.signInSilently();
    if (silent != null) {
      _account = silent;
      return silent;
    }
    final account = await _client.signIn();
    _account = account;
    return account;
  }

  /// Ensures Drive file scope is granted (shows consent UI if needed).
  Future<void> _ensureDriveScopes() async {
    final granted = await _client.requestScopes(_scopes);
    if (!granted) {
      // Force a fresh interactive sign-in so Google can show consent again.
      await _client.signOut();
      _account = null;
      final account = await _client.signIn();
      if (account == null) {
        throw const _UserFacingBackupException(
          'Google Drive permission was not granted. Tap Backup and allow access.',
        );
      }
      _account = account;
      final grantedAgain = await _client.requestScopes(_scopes);
      if (!grantedAgain) {
        throw const _UserFacingBackupException(
          'Google Drive permission was not granted. Tap Backup and allow access.',
        );
      }
    }
  }

  Future<void> signOut() async {
    await _client.signOut();
    _account = null;
  }

  Future<drive.DriveApi> _driveApi() async {
    final account = await signIn();
    if (account == null) {
      throw const _UserFacingBackupException(
        'Google sign-in was cancelled. Tap Backup again when you are ready.',
      );
    }

    await _ensureDriveScopes();

    final httpClient = await _client.authenticatedClient();
    if (httpClient == null) {
      throw const _UserFacingBackupException(
        'Could not open Google Drive. Please try again in a moment.',
      );
    }
    return drive.DriveApi(httpClient);
  }

  Future<String?> _findBackupFileId(drive.DriveApi api) async {
    final response = await api.files.list(
      q: "name = '$_backupFileName' and trashed = false",
      spaces: 'drive',
      $fields: 'files(id, name, modifiedTime)',
      pageSize: 10,
    );
    final files = response.files;
    if (files == null || files.isEmpty) return null;
    files.sort((a, b) {
      final am = a.modifiedTime ?? DateTime.fromMillisecondsSinceEpoch(0);
      final bm = b.modifiedTime ?? DateTime.fromMillisecondsSinceEpoch(0);
      return bm.compareTo(am);
    });
    return files.first.id;
  }

  Future<BackupSnapshot> _downloadSnapshot(
    drive.DriveApi api,
    String fileId,
  ) async {
    final media = await api.files.get(
      fileId,
      downloadOptions: drive.DownloadOptions.fullMedia,
    ) as drive.Media;

    final bytes = <int>[];
    await for (final chunk in media.stream) {
      bytes.addAll(chunk);
    }
    return BackupSnapshot.fromJsonString(utf8.decode(bytes));
  }

  /// If this device has an empty profile after reinstall, adopt name/email/DOB
  /// from the Drive backup so Backup does not wipe those fields.
  Future<bool> _adoptRemoteProfileIfNeeded(BackupSnapshot remote) async {
    final local = ProfileService.instance;
    if (!local.isUnset || remote.profile.isUnset) return false;

    final dob = remote.profile.dateOfBirthMs == null
        ? null
        : DateTime.fromMillisecondsSinceEpoch(remote.profile.dateOfBirthMs!);
    await local.restoreFromBackup(
      name: remote.profile.name,
      email: remote.profile.email,
      dateOfBirth: dob,
      setupComplete: remote.profile.setupComplete,
    );
    return true;
  }

  Future<DriveBackupResult> backupNow() async {
    try {
      final api = await _driveApi();
      final existingId = await _findBackupFileId(api);

      BackupSnapshot? remote;
      var recoveredProfile = false;
      if (existingId != null) {
        try {
          remote = await _downloadSnapshot(api, existingId);
          recoveredProfile = await _adoptRemoteProfileIfNeeded(remote);
        } catch (e, st) {
          debugPrint('Could not read existing Drive backup: $e\n$st');
        }
      }

      var snapshot = BackupService.instance.buildSnapshot();

      // After reinstall, avoid wiping Drive transactions/budgets with empty local data.
      if (remote != null) {
        final keepRemoteTx = snapshot.transactions.isEmpty &&
            remote.transactions.isNotEmpty;
        final keepRemoteBudgets = snapshot.categoryBudgets.isEmpty &&
            remote.categoryBudgets.isNotEmpty;
        if (keepRemoteTx || keepRemoteBudgets) {
          snapshot = BackupSnapshot(
            schemaVersion: snapshot.schemaVersion,
            exportedAt: snapshot.exportedAt,
            appName: snapshot.appName,
            transactions:
                keepRemoteTx ? remote.transactions : snapshot.transactions,
            profile: snapshot.profile,
            categoryBudgets: keepRemoteBudgets
                ? remote.categoryBudgets
                : snapshot.categoryBudgets,
            filters: snapshot.filters ?? remote.filters,
            languageCode: snapshot.languageCode ?? remote.languageCode,
            themeMode: snapshot.themeMode ?? remote.themeMode,
          );
        }
      }

      final json = snapshot.toJsonString();
      final media = drive.Media(
        Stream.value(utf8.encode(json)),
        utf8.encode(json).length,
        contentType: _mimeJson,
      );

      if (existingId != null) {
        await api.files.update(
          drive.File()..name = _backupFileName,
          existingId,
          uploadMedia: media,
        );
      } else {
        await api.files.create(
          drive.File()
            ..name = _backupFileName
            ..mimeType = _mimeJson,
          uploadMedia: media,
        );
      }

      final email = _account?.email ?? '';
      await BackupService.instance.recordSuccessfulBackup(accountEmail: email);
      final profileNote = recoveredProfile
          ? ' Restored your name, email, and birthday from Drive.'
          : '';
      return DriveBackupResult.success(
        message:
            'Backup saved to your Google Drive '
            '(${snapshot.transactions.length} transactions).'
            '$profileNote',
        accountEmail: email,
        snapshot: snapshot,
      );
    } catch (e, st) {
      debugPrint('backupNow error: $e\n$st');
      return DriveBackupResult.failure(_friendlyMessage(e, action: 'backup'));
    }
  }

  Future<DriveBackupResult> restoreNow() async {
    try {
      final api = await _driveApi();
      final fileId = await _findBackupFileId(api);
      if (fileId == null) {
        return const DriveBackupResult.failure(
          'No RupeeRadar backup found in your Google Drive yet. '
          'Create one with Backup now first.',
        );
      }

      final snapshot = await _downloadSnapshot(api, fileId);
      await BackupService.instance.restoreSnapshot(snapshot);

      final email = _account?.email ?? '';
      final profileName = snapshot.profile.name.trim().isEmpty
          ? 'profile'
          : snapshot.profile.name;
      return DriveBackupResult.success(
        message:
            'Restored $profileName, email, birthday, and '
            '${snapshot.transactions.length} transactions from Google Drive',
        accountEmail: email,
        snapshot: snapshot,
      );
    } catch (e, st) {
      debugPrint('restoreNow error: $e\n$st');
      return DriveBackupResult.failure(_friendlyMessage(e, action: 'restore'));
    }
  }

  /// Maps platform / Google errors to short user-facing copy.
  static String _friendlyMessage(Object error, {required String action}) {
    if (error is _UserFacingBackupException) return error.message;
    if (error is FormatException) {
      return 'This backup file looks invalid. Try creating a new backup.';
    }

    if (error is PlatformException) {
      final code = (error.code).toLowerCase();
      if (code == 'failed_to_recover_auth' ||
          code == 'user_recoverable_auth' ||
          (error.message ?? '').toLowerCase().contains('need_remote_consent') ||
          (error.message ?? '').toLowerCase().contains('consent')) {
        return 'Please allow Google Drive access when asked, then try Backup again.';
      }
      if (code.contains('deadlock') ||
          (error.message ?? '').toLowerCase().contains('main thread')) {
        return 'Please try Backup again in a moment.';
      }

      final status = _googleApiStatusCode(error);
      switch (status) {
        case 10: // DEVELOPER_ERROR — OAuth not configured for this build
          return 'Google backup is being set up. Please try again later.';
        case 7: // NETWORK_ERROR
          return 'No internet connection. Connect and try again.';
        case 12501: // SIGN_IN_CANCELLED
        case 12502: // SIGN_IN_CURRENTLY_IN_PROGRESS
          return 'Google sign-in was cancelled. Tap again when you are ready.';
        case 8: // INTERNAL_ERROR
        case 15: // TIMEOUT
          return 'Google is taking too long to respond. Please try again.';
      }

      final message = (error.message ?? '').toLowerCase();
      if (message.contains('network') || message.contains('connection')) {
        return 'No internet connection. Connect and try again.';
      }
      if (message.contains('canceled') || message.contains('cancelled')) {
        return 'Google sign-in was cancelled. Tap again when you are ready.';
      }
    }

    final text = error.toString().toLowerCase();
    if (text.contains('socket') ||
        text.contains('network') ||
        text.contains('failed host lookup')) {
      return 'No internet connection. Connect and try again.';
    }

    return action == 'backup'
        ? 'Could not save backup right now. Please try again in a moment.'
        : 'Could not restore right now. Please try again in a moment.';
  }

  static int? _googleApiStatusCode(PlatformException error) {
    final details = error.message ?? '';
    final match = RegExp(r'ApiException:\s*(\d+)').firstMatch(details);
    if (match != null) return int.tryParse(match.group(1)!);
    return int.tryParse(error.code);
  }
}

class _UserFacingBackupException implements Exception {
  const _UserFacingBackupException(this.message);
  final String message;

  @override
  String toString() => message;
}
