import 'package:fide/constants/constants.dart';
import 'package:fide/models/test_view.dart';
import 'package:fide/providers/persisted_notifier.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Which view the Test tab shows, persisted; see [TestViewNotifier].
final testViewProvider = NotifierProvider<TestViewNotifier, TestView>(
  TestViewNotifier.new,
);

/// The Test tab's Quality, Tests or Coverage choice, persisted to
/// preferences.
class TestViewNotifier extends PersistedEnumNotifier<TestView> {
  /// Starts on Quality; call [load] to restore the saved choice.
  TestViewNotifier()
    : super(TestView.quality, PrefKeys.testView, TestView.values);
}
