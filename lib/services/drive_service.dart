import 'dart:convert';
import 'package:extension_google_sign_in_as_googleapis_auth/extension_google_sign_in_as_googleapis_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:googleapis/drive/v3.dart' as drive;

/// رفع النسخة الاحتياطية إلى Google Drive صاحب المحل داخل مجلد «ديون»
/// مقسم بمجلدات تاريخ اليوم، واسترجاع أحدث نسخة منه.
/// ملاحظة: تسجيل الدخول يحتاج OAuth Client لأندرويد مسجلًا ببصمة
/// SHA-1 لمفتاح توقيت التطبيق الثابت؛ بدونه يفشل الربط ويبقى
/// النسخ المحلي المؤرخ يعمل كاملًا.
class DriveService {
  static final GoogleSignIn _signIn = GoogleSignIn(
    scopes: [drive.DriveApi.driveFileScope],
  );

  static Future<GoogleSignInAccount?> currentUser() async {
    if (kIsWeb) return null;
    try {
      return await _signIn.signInSilently();
    } catch (_) {
      return null;
    }
  }

  static Future<GoogleSignInAccount?> connect() async {
    if (kIsWeb) return null;
    try {
      return await _signIn.signIn();
    } catch (_) {
      return null;
    }
  }

  static Future<void> disconnect() async {
    try {
      await _signIn.signOut();
    } catch (_) {}
  }

  static Future<drive.DriveApi?> _api({bool interactive = false}) async {
    if (kIsWeb) return null;
    var account = await currentUser();
    if (account == null && interactive) account = await connect();
    if (account == null) return null;
    final client = await _signIn.authenticatedClient();
    if (client == null) return null;
    return drive.DriveApi(client);
  }

  static Future<String?> _folderId(drive.DriveApi api, String name,
      {String? parentId}) async {
    final parentQuery =
        parentId == null ? "'root' in parents" : "'$parentId' in parents";
    final found = await api.files.list(
      q: "name = '$name' and mimeType = 'application/vnd.google-apps.folder' "
          "and $parentQuery and trashed = false",
      spaces: 'drive',
      $fields: 'files(id,name)',
    );
    if (found.files != null && found.files!.isNotEmpty) {
      return found.files!.first.id;
    }
    final created = await api.files.create(drive.File()
      ..name = name
      ..mimeType = 'application/vnd.google-apps.folder'
      ..parents = parentId == null ? null : [parentId]);
    return created.id;
  }

  /// يرفع النسخة إلى: ديون/<تاريخ اليوم>/<اسم الملف المؤرخ>
  static Future<bool> uploadBackup(String contents, String fileName,
      String dateFolder,
      {bool interactive = false}) async {
    try {
      final api = await _api(interactive: interactive);
      if (api == null) return false;
      final rootId = await _folderId(api, 'ديون');
      if (rootId == null) return false;
      final dayId = await _folderId(api, dateFolder, parentId: rootId);
      if (dayId == null) return false;
      final bytes = utf8.encode(contents);
      await api.files.create(
        drive.File()
          ..name = fileName
          ..parents = [dayId],
        uploadMedia: drive.Media(
            Stream.value(bytes), bytes.length,
            contentType: 'application/json'),
      );
      return true;
    } catch (_) {
      return false;
    }
  }

  /// أحدث نسخة احتياطية داخل مجلد «ديون» في Drive.
  static Future<String?> downloadLatestBackup(
      {bool interactive = false}) async {
    try {
      final api = await _api(interactive: interactive);
      if (api == null) return null;
      final rootId = await _folderId(api, 'ديون');
      if (rootId == null) return null;
      final list = await api.files.list(
        q: "name contains 'ديون_' and trashed = false",
        orderBy: 'modifiedTime desc',
        pageSize: 1,
        spaces: 'drive',
        $fields: 'files(id,name,modifiedTime)',
      );
      if (list.files == null || list.files!.isEmpty) return null;
      final media = await api.files.get(list.files!.first.id!,
          downloadOptions: drive.DownloadOptions.fullMedia) as drive.Media;
      final chunks = <int>[];
      await for (final chunk in media.stream) {
        chunks.addAll(chunk);
      }
      return utf8.decode(chunks);
    } catch (_) {
      return null;
    }
  }
}
