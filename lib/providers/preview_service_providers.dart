import 'package:fide/models/preview_frame.dart';
import 'package:fide/models/preview_item.dart';
import 'package:fide/providers/service_providers.dart';
import 'package:fide/services/preview_generator.dart';
import 'package:fide/services/preview_host.dart';
import 'package:fide/services/preview_project_scanner.dart';
import 'package:fide/services/preview_scanner.dart';
import 'package:fide/services/preview_size_fixer.dart';
import 'package:fide/services/preview_sources.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Makes the [PreviewHost] of the project at `projectPath`, reporting to
/// the callbacks given; `start` runs it.
typedef PreviewHostFactory = PreviewHost Function({
  required String projectPath,
  required void Function(int generation, List<PreviewItem> items) onPreviews,
  required void Function(PreviewFrame frame) onFrame,
  required void Function(String message) onLog,
  required void Function(String output) onExit,
});

/// Provides the [PreviewSources] finding a part's library and writing
/// the registry the preview host reads.
final previewSourcesProvider = Provider<PreviewSources>(
  (ref) => PreviewSources(
    ref.watch(fileContentReaderProvider),
    ref.watch(projectConfigReaderProvider),
    ref.watch(previewScannerProvider),
  ),
);

/// Provides the [PreviewScanner] finding a file's previews and widgets.
final previewScannerProvider = Provider<PreviewScanner>(
  (_) => const PreviewScanner(),
);

/// Provides the [PreviewProjectScanner] finding every preview of a
/// project.
final previewProjectScannerProvider = Provider<PreviewProjectScanner>(
  (_) => const PreviewProjectScanner(),
);

/// Provides the [PreviewGenerator] writing previews, by code alone, for a
/// file's widgets without one.
final previewGeneratorProvider = Provider<PreviewGenerator>(
  (_) => const PreviewGenerator(),
);

/// Provides the [PreviewSizeFixer] writing a preview's size in its
/// annotation.
final previewSizeFixerProvider = Provider<PreviewSizeFixer>(
  (_) => const PreviewSizeFixer(),
);

/// Provides the [PreviewHostFactory] making a project's [PreviewHost],
/// run through [processRunnerProvider]; override in tests to fake the
/// host.
final previewHostFactoryProvider = Provider<PreviewHostFactory>(
  (ref) =>
      ({
        required projectPath,
        required onPreviews,
        required onFrame,
        required onLog,
        required onExit,
      }) => PreviewHost(
        runner: ref.read(processRunnerProvider),
        projectPath: projectPath,
        onPreviews: onPreviews,
        onFrame: onFrame,
        onLog: onLog,
        onExit: onExit,
      ),
);
