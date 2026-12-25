import 'dart:convert';
import 'dart:isolate';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:local_auth/local_auth.dart';

import 'store.dart';

/// Asks the phone to confirm its owner by fingerprint, face or PIN.
abstract interface class OwnerCheck {
  Future<bool> get available;
  Future<bool> confirm();
}

class PhoneOwnerCheck implements OwnerCheck {
  final _auth = LocalAuthentication();

  @override
  Future<bool> get available async {
    try {
      return await _auth.isDeviceSupported();
    } on Exception {
      return false;
    }
  }

  @override
  Future<bool> confirm() async {
    try {
      return await _auth.authenticate(localizedReason: 'Unlock Book Shelf');
    } on LocalAuthException {
      return false;
    }
  }
}

/// The optional password. It keeps people out of the app; it does not encrypt
/// the books.
class AppLock extends ChangeNotifier {
  AppLock(this._store, this.owner);

  final Store _store;
  final OwnerCheck owner;

  static const _setting = 'lock';
  static const _rounds = 60000;

  /// How long the app may be away before it locks again. Picking a file or
  /// answering a message should not ask for the password.
  static const grace = Duration(seconds: 30);

  String? _secret;
  bool _locked = false;
  DateTime? _left;

  bool get enabled => _secret != null;
  bool get locked => _locked;

  Future<void> load() async {
    _secret = await _store.setting(_setting);
    _locked = enabled;
    await _hidePreview();
  }

  Future<void> setPassword(String password) async {
    final random = Random.secure();
    final salt = [for (var i = 0; i < 16; i++) random.nextInt(256)];
    final key = await _derive(password, salt, _rounds);
    final secret = '$_rounds:${base64Encode(salt)}:${base64Encode(key)}';
    await _store.saveSetting(_setting, secret);
    _secret = secret;
    await _hidePreview();
    notifyListeners();
  }

  Future<void> remove() async {
    await _store.clearSetting(_setting);
    _secret = null;
    _locked = false;
    await _hidePreview();
    notifyListeners();
  }

  Future<bool> unlock(String password) async {
    final parts = _secret?.split(':');
    if (parts == null) return true;
    final expected = base64Decode(parts[2]);
    final key = await _derive(
      password,
      base64Decode(parts[1]),
      int.parse(parts[0]),
    );
    var difference = 0;
    for (var i = 0; i < expected.length; i++) {
      difference |= expected[i] ^ key[i];
    }
    if (difference != 0) return false;
    _open();
    return true;
  }

  Future<bool> unlockAsOwner() async {
    if (!await owner.confirm()) return false;
    _open();
    return true;
  }

  void _open() {
    _locked = false;
    _left = null;
    notifyListeners();
  }

  void left([DateTime? now]) => _left ??= now ?? DateTime.now();

  void returned([DateTime? now]) {
    final left = _left;
    _left = null;
    if (!enabled || _locked || left == null) return;
    if ((now ?? DateTime.now()).difference(left) < grace) return;
    _locked = true;
    notifyListeners();
  }

  /// Keeps the shelf out of the list of recent apps.
  Future<void> _hidePreview() async {
    try {
      await const MethodChannel('dev.bookshelf/privacy')
          .invokeMethod<void>('hidePreview', enabled);
    } on MissingPluginException {
      // only Android has this
    } on PlatformException catch (e) {
      debugPrint('Could not change the app preview: $e');
    }
  }

  /// PBKDF2 with HMAC-SHA256, one block.
  static Future<List<int>> _derive(
    String password,
    List<int> salt,
    int rounds,
  ) => Isolate.run(() {
    final hmac = Hmac(sha256, utf8.encode(password));
    var block = hmac.convert([...salt, 0, 0, 0, 1]).bytes;
    final result = Uint8List.fromList(block);
    for (var i = 1; i < rounds; i++) {
      block = hmac.convert(block).bytes;
      for (var j = 0; j < result.length; j++) {
        result[j] ^= block[j];
      }
    }
    return result;
  });
}
