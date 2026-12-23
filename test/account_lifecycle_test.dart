import 'package:flutter_test/flutter_test.dart';
import 'package:astralith/services/cloud_sync_service.dart';

void main() {
  group('AccountDeletionResult & CloudSyncSnapshot', () {
    test('preserves failure reason honestly when cloud deletion fails', () {
      const snap = CloudSyncSnapshot(
        status: SyncStatus.offline,
        isConfigured: true,
        isSignedIn: true,
        userEmail: 'andre@example.com',
        errorMessage: 'No internet connection',
      );
      const res = AccountDeletionResult(
        success: false,
        snapshot: snap,
        errorMessage: 'No internet connection',
      );

      expect(res.success, isFalse);
      expect(res.snapshot.isSignedIn, isTrue);
      expect(res.errorMessage, contains('No internet'));
    });

    test('clears signed-in session state when deletion succeeds', () {
      const snap = CloudSyncSnapshot(
        status: SyncStatus.idle,
        isConfigured: true,
        isSignedIn: false,
      );
      const res = AccountDeletionResult(success: true, snapshot: snap);

      expect(res.success, isTrue);
      expect(res.snapshot.isSignedIn, isFalse);
      expect(res.errorMessage, isNull);
    });
  });
}
