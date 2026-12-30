import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shorebird_code_push/shorebird_code_push.dart';

enum OtaPatchStage {
  unavailable,
  upToDate,
  checking,
  available,
  downloading,
  restartRequired,
  error,
}

class OtaPatchState {
  const OtaPatchState({
    this.isAvailable = false,
    this.currentPatchNumber,
    this.stage = OtaPatchStage.unavailable,
    this.errorMessage,
  });

  final bool isAvailable;
  final int? currentPatchNumber;
  final OtaPatchStage stage;
  final String? errorMessage;

  OtaPatchState copyWith({
    bool? isAvailable,
    int? currentPatchNumber,
    bool clearPatchNumber = false,
    OtaPatchStage? stage,
    String? errorMessage,
    bool clearError = false,
  }) {
    return OtaPatchState(
      isAvailable: isAvailable ?? this.isAvailable,
      currentPatchNumber: clearPatchNumber
          ? null
          : (currentPatchNumber ?? this.currentPatchNumber),
      stage: stage ?? this.stage,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

final otaPatchProvider = NotifierProvider<OtaPatchNotifier, OtaPatchState>(
  OtaPatchNotifier.new,
);

/// Manages lightweight Shorebird OTA binary-diff patches (~100 KB - 2 MB)
/// so Dart/UI updates apply inside Astralith with ZERO Android APK reinstall prompt.
/// Gracefully reports `unavailable` when running on a standard non-Shorebird build.
class OtaPatchNotifier extends Notifier<OtaPatchState> {
  final ShorebirdUpdater _updater = ShorebirdUpdater();
  bool _bootstrapped = false;

  @override
  OtaPatchState build() {
    Future<void>.microtask(_bootstrap);
    return const OtaPatchState();
  }

  Future<void> _bootstrap() async {
    if (_bootstrapped) return;
    _bootstrapped = true;
    await checkForPatch(autoDownload: true);
  }

  Future<void> checkForPatch({bool autoDownload = false}) async {
    if (!_updater.isAvailable) {
      state = const OtaPatchState(
        isAvailable: false,
        stage: OtaPatchStage.unavailable,
      );
      return;
    }

    state = state.copyWith(
      isAvailable: true,
      stage: OtaPatchStage.checking,
      clearError: true,
    );

    try {
      final current = await _updater.readCurrentPatch();
      final status = await _updater.checkForUpdate();

      switch (status) {
        case UpdateStatus.upToDate:
          state = state.copyWith(
            isAvailable: true,
            currentPatchNumber: current?.number,
            stage: OtaPatchStage.upToDate,
            clearError: true,
          );
          break;
        case UpdateStatus.restartRequired:
          state = state.copyWith(
            isAvailable: true,
            currentPatchNumber: current?.number,
            stage: OtaPatchStage.restartRequired,
            clearError: true,
          );
          break;
        case UpdateStatus.outdated:
          state = state.copyWith(
            isAvailable: true,
            currentPatchNumber: current?.number,
            stage: OtaPatchStage.available,
            clearError: true,
          );
          if (autoDownload) {
            await downloadPatch();
          }
          break;
        case UpdateStatus.unavailable:
          state = state.copyWith(
            isAvailable: false,
            currentPatchNumber: current?.number,
            stage: OtaPatchStage.unavailable,
            clearError: true,
          );
          break;
      }
    } catch (e) {
      state = state.copyWith(
        isAvailable: _updater.isAvailable,
        stage: OtaPatchStage.error,
        errorMessage: e.toString(),
      );
    }
  }

  Future<bool> downloadPatch() async {
    if (!_updater.isAvailable) return false;
    if (state.stage == OtaPatchStage.downloading) return false;

    state = state.copyWith(
      isAvailable: true,
      stage: OtaPatchStage.downloading,
      clearError: true,
    );

    try {
      await _updater.update();
      final current = await _updater.readCurrentPatch();
      state = state.copyWith(
        isAvailable: true,
        currentPatchNumber: current?.number,
        stage: OtaPatchStage.restartRequired,
        clearError: true,
      );
      return true;
    } catch (e) {
      state = state.copyWith(
        isAvailable: _updater.isAvailable,
        stage: OtaPatchStage.error,
        errorMessage: e.toString(),
      );
      return false;
    }
  }
}
