import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show AuthChangeEvent;

import '../../Database/database.dart';

abstract class StudentRecoveryGateway {
  Future<bool> restorePending();
  Stream<bool> get recoveryEvents;
  Future<void> requestEmail(String email);
  Future<void> updatePassword(String password);
  Future<void> cancel();
}

class SupabaseStudentRecoveryGateway implements StudentRecoveryGateway {
  SupabaseStudentRecoveryGateway({AuthService? service})
    : _service = service ?? AuthService();
  final AuthService _service;
  final _preferences = SharedPreferencesAsync();
  static const redirectUrl = 'campussafe://auth/recovery';
  static const _marker = 'campussafe.pendingPasswordRecovery';
  @override
  Future<bool> restorePending() async {
    final id = _service.currentUser?.id;
    return id != null && await _preferences.getString(_marker) == id;
  }

  @override
  Stream<bool> get recoveryEvents =>
      _service.authStateChanges.asyncMap((state) async {
        if (state.event == AuthChangeEvent.passwordRecovery &&
            state.session?.user.id == _service.currentUser?.id) {
          await _preferences.setString(_marker, state.session!.user.id);
          return true;
        }
        if (state.event == AuthChangeEvent.signedOut ||
            state.event == AuthChangeEvent.signedIn) {
          await _preferences.remove(_marker);
          return false;
        }
        return restorePending();
      });
  @override
  Future<void> requestEmail(String email) =>
      _service.sendPasswordResetEmail(email, redirectTo: redirectUrl);
  @override
  Future<void> updatePassword(String password) async {
    if (!await restorePending()) throw StateError('Recovery session required.');
    await _service.updateMyPassword(password);
    await _service.signOutLocalSession();
    await _preferences.remove(_marker);
  }

  @override
  Future<void> cancel() async {
    await _service.signOutLocalSession();
    await _preferences.remove(_marker);
  }
}

class StudentRecoveryController extends ChangeNotifier {
  StudentRecoveryController(this.gateway) {
    _subscription = gateway.recoveryEvents.listen(
      _event,
      onError: (Object _) {
        if (!_disposed) {
          failed = true;
          restoring = false;
          notifyListeners();
        }
      },
    );
  }
  final StudentRecoveryGateway gateway;
  StreamSubscription<bool>? _subscription;
  bool required = false,
      restoring = true,
      busy = false,
      completed = false,
      failed = false;
  bool _disposed = false;
  int _generation = 0;
  void _event(bool pending) {
    if (_disposed) return;
    ++_generation;
    required = pending;
    if (pending) completed = false;
    restoring = false;
    failed = false;
    notifyListeners();
  }

  Future<void> restore() async {
    restoring = true;
    failed = false;
    notifyListeners();
    final generation = ++_generation;
    try {
      final pending = await gateway.restorePending();
      if (!_disposed && generation == _generation) {
        required = pending;
        restoring = false;
        notifyListeners();
      }
    } catch (_) {
      if (!_disposed && generation == _generation) {
        failed = true;
        restoring = false;
        notifyListeners();
      }
    }
  }

  Future<void> update(String password) async {
    if (!required || busy || password.length < 8) {
      throw StateError('Recovery unavailable.');
    }
    busy = true;
    failed = false;
    notifyListeners();
    try {
      await gateway.updatePassword(password);
      if (!_disposed) {
        required = false;
        completed = true;
      }
    } catch (_) {
      if (!_disposed) failed = true;
      rethrow;
    } finally {
      if (!_disposed) {
        busy = false;
        notifyListeners();
      }
    }
  }

  Future<void> cancel() async {
    if (busy) return;
    busy = true;
    notifyListeners();
    try {
      await gateway.cancel();
      if (!_disposed) {
        required = false;
        completed = false;
        failed = false;
      }
    } catch (_) {
      if (!_disposed) failed = true;
      rethrow;
    } finally {
      if (!_disposed) {
        busy = false;
        notifyListeners();
      }
    }
  }

  void dismiss() {
    completed = false;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    ++_generation;
    unawaited(_subscription?.cancel());
    super.dispose();
  }
}
