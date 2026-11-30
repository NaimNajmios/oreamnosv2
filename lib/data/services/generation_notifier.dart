import 'package:injectable/injectable.dart';

import 'package:oreamnos/data/services/notification_service.dart';

/// Seam over the generation completion/failure notifications.
///
/// The generate view model fires a notification only when the app was
/// backgrounded while the post was being built. Routing that through an
/// interface keeps the "did it notify?" contract testable without a platform
/// channel.
abstract interface class GenerationNotifier {
  Future<void> notifyComplete({
    required String title,
    required String body,
    int id,
  });
}

@LazySingleton(as: GenerationNotifier)
class LocalGenerationNotifier implements GenerationNotifier {
  const LocalGenerationNotifier();

  @override
  Future<void> notifyComplete({
    required String title,
    required String body,
    int id = NotificationService.readyNotificationId,
  }) {
    return NotificationService().showGenerationCompleteNotification(
      title,
      body,
      id: id,
    );
  }
}
