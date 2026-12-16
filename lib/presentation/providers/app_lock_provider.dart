import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/utils/lockout.dart';
import '../../data/security/app_lock_store.dart';
import '../../data/security/biometric_auth.dart';
import '../../data/security/pin_hasher.dart';

enum PinResult { ok, wrong, lockedOut }

class AppLockState {
  /// Pengaturan sudah selesai dibaca dari perangkat.
  final bool loaded;
  final bool enabled;
  final bool locked;

  /// Tutup tampilan sementara (saat aplikasi di-background) agar isi tidak
  /// terlihat di daftar aplikasi terbaru.
  final bool covered;
  final bool biometricEnabled;
  final int graceSeconds;
  final int failedAttempts;
  final DateTime? lockedUntil;

  const AppLockState({
    this.loaded = false,
    this.enabled = false,
    this.locked = false,
    this.covered = false,
    this.biometricEnabled = false,
    this.graceSeconds = 60,
    this.failedAttempts = 0,
    this.lockedUntil,
  });

  AppLockState copyWith({
    bool? loaded,
    bool? enabled,
    bool? locked,
    bool? covered,
    bool? biometricEnabled,
    int? graceSeconds,
    int? failedAttempts,
    DateTime? lockedUntil,
    bool clearLockedUntil = false,
  }) {
    return AppLockState(
      loaded: loaded ?? this.loaded,
      enabled: enabled ?? this.enabled,
      locked: locked ?? this.locked,
      covered: covered ?? this.covered,
      biometricEnabled: biometricEnabled ?? this.biometricEnabled,
      graceSeconds: graceSeconds ?? this.graceSeconds,
      failedAttempts: failedAttempts ?? this.failedAttempts,
      lockedUntil: clearLockedUntil ? null : (lockedUntil ?? this.lockedUntil),
    );
  }
}

class AppLockController extends StateNotifier<AppLockState> {
  final AppLockStore _store;
  final PinHasher _hasher;
  final BiometricAuth _bio;

  DateTime? _pausedAt;
  bool _guard = false;
  DateTime? _guardUntil;

  AppLockController(this._store, this._hasher, this._bio)
      : super(const AppLockState()) {
    _load();
  }

  Future<void> _load() async {
    final d = await _store.load();
    final enabled = d.hash != null && d.salt != null;
    state = AppLockState(
      loaded: true,
      enabled: enabled,
      locked: enabled, // cold start: selalu mulai terkunci
      biometricEnabled: enabled && d.biometric,
      graceSeconds: d.graceSeconds,
      failedAttempts: d.failedAttempts,
      lockedUntil: d.lockedUntil,
    );
  }

  /// Menjalankan [action] (mis. file picker atau dialog izin sistem) tanpa
  /// membuat aplikasi terkunci saat kembali dari sana.
  Future<T> runWithoutLock<T>(Future<T> Function() action) async {
    _guard = true;
    try {
      return await action();
    } finally {
      _guard = false;
      _guardUntil = DateTime.now().add(const Duration(seconds: 2));
    }
  }

  bool get _guarded =>
      _guard || (_guardUntil?.isAfter(DateTime.now()) ?? false);

  // ---- siklus hidup aplikasi ----

  void onInactive() {
    if (state.enabled && !state.locked && !_guarded && !state.covered) {
      state = state.copyWith(covered: true);
    }
  }

  void onPaused() {
    if (!state.enabled) return;
    _pausedAt = DateTime.now();
    onInactive();
  }

  void onResumed() {
    if (!state.enabled) return;
    final paused = _pausedAt;
    _pausedAt = null;
    var shouldLock = false;
    if (paused != null && !_guarded) {
      final away = DateTime.now().difference(paused);
      shouldLock = state.graceSeconds == 0 || away.inSeconds >= state.graceSeconds;
    }
    state = state.copyWith(covered: false, locked: state.locked || shouldLock);
  }

  void lockNow() {
    if (state.enabled) state = state.copyWith(locked: true);
  }

  // ---- PIN ----

  /// Memeriksa PIN. [unlock] true: jika benar, membuka kunci aplikasi.
  Future<PinResult> verifyPin(String pin, {bool unlock = true}) async {
    final now = DateTime.now();
    final until = state.lockedUntil;
    if (until != null && until.isAfter(now)) return PinResult.lockedOut;

    final data = await _store.load();
    final hash = data.hash;
    final salt = data.salt;
    if (hash == null || salt == null) return PinResult.wrong;

    final candidate = await _hasher.hash(pin, salt);
    if (_hasher.equals(candidate, hash)) {
      await _store.saveAttempts(0, null);
      state = state.copyWith(
        failedAttempts: 0,
        clearLockedUntil: true,
        locked: unlock ? false : state.locked,
      );
      return PinResult.ok;
    }

    final failed = state.failedAttempts + 1;
    final wait = lockoutDuration(failed);
    final lockedUntil = wait == Duration.zero ? null : now.add(wait);
    await _store.saveAttempts(failed, lockedUntil);
    state = state.copyWith(
      failedAttempts: failed,
      lockedUntil: lockedUntil,
      clearLockedUntil: lockedUntil == null,
    );
    return wait == Duration.zero ? PinResult.wrong : PinResult.lockedOut;
  }

  /// Memasang PIN baru (mengaktifkan kunci atau mengganti PIN).
  Future<void> setPin(String pin) async {
    final salt = _hasher.newSalt();
    final hash = await _hasher.hash(pin, salt);
    await _store.savePin(hash, salt);
    await _store.saveAttempts(0, null);
    state = state.copyWith(
      enabled: true,
      locked: false,
      covered: false,
      failedAttempts: 0,
      clearLockedUntil: true,
    );
  }

  Future<void> disable() async {
    await _store.clear();
    state = AppLockState(loaded: true, graceSeconds: state.graceSeconds);
  }

  // ---- biometrik ----

  Future<bool> isBiometricAvailable() => _bio.isAvailable();

  /// Mengaktifkan buka kunci biometrik setelah pengguna membuktikannya sekali.
  Future<bool> enableBiometric() async {
    if (!await _bio.isAvailable()) return false;
    final ok = await runWithoutLock(
      () => _bio.authenticate('Konfirmasi untuk mengaktifkan buka kunci biometrik'),
    );
    if (!ok) return false;
    await _store.saveBiometric(true);
    state = state.copyWith(biometricEnabled: true);
    return true;
  }

  Future<void> disableBiometric() async {
    await _store.saveBiometric(false);
    state = state.copyWith(biometricEnabled: false);
  }

  Future<bool> unlockWithBiometric() async {
    if (!state.biometricEnabled) return false;
    final ok = await runWithoutLock(() => _bio.authenticate('Buka kunci Ledga'));
    if (ok) state = state.copyWith(locked: false, covered: false);
    return ok;
  }

  Future<void> setGraceSeconds(int seconds) async {
    await _store.saveGrace(seconds);
    state = state.copyWith(graceSeconds: seconds);
  }
}

final appLockProvider = StateNotifierProvider<AppLockController, AppLockState>(
  (ref) => AppLockController(AppLockStore(), PinHasher(), BiometricAuth()),
);
