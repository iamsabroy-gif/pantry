import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/pantry_repository.dart';
import '../services/reminder_service.dart';
import 'providers.dart';

/// Runs a stock action and offers Undo for it.
///
/// Create it *before* the action: the card or sheet that started it is often
/// gone (moved to Finished, popped) by the time the action completes.
class StockActions {
  StockActions(BuildContext context, WidgetRef ref)
      : _messenger = ScaffoldMessenger.of(context),
        repository = ref.read(repositoryProvider),
        _reminders = ref.read(reminderServiceProvider);

  final ScaffoldMessengerState _messenger;
  final PantryRepository repository;
  final ReminderService _reminders;

  /// Runs [action], refreshes reminders and shows [message] with Undo.
  Future<void> run(
    Future<StockChange> Function(PantryRepository repo) action, {
    required String message,
  }) async {
    final change = await action(repository);
    await _reminders.rescheduleAll();

    _messenger.hideCurrentSnackBar();
    if (change.isEmpty) return;
    _messenger.showSnackBar(
      SnackBar(
        content: Text(message),
        duration: const Duration(seconds: 6),
        // Snackbars with an action stay until dismissed unless told otherwise.
        persist: false,
        action: SnackBarAction(
          label: 'Undo',
          onPressed: () async {
            await repository.undo(change);
            await _reminders.rescheduleAll();
          },
        ),
      ),
    );
  }
}
