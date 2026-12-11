import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/constants.dart';
import 'package:fide/models/byte_size.dart';
import 'package:fide/providers/service_providers.dart';
import 'package:fide/services/file_type_utils.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// A viewer toolbar's caption about the file it shows: [facts] such as a
/// sound's sample rate, then the file's size on disk and its format.
class FileFactsLabel extends ConsumerStatefulWidget {
  /// Creates the caption of [filePath].
  const FileFactsLabel({
    super.key,
    required this.filePath,
    this.facts = const [],
  });

  /// What the viewer knows of the file's content, shown first.
  final List<String> facts;

  /// The file described.
  final String filePath;

  @override
  ConsumerState<FileFactsLabel> createState() => _FileFactsLabelState();
}

class _FileFactsLabelState extends ConsumerState<FileFactsLabel> {
  /// Size of [FileFactsLabel.filePath] on disk, read once per file; null
  /// when it is gone.
  late Future<int?> _fileLength;

  @override
  void initState() {
    super.initState();
    _fileLength = _readLength();
  }

  @override
  void didUpdateWidget(FileFactsLabel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.filePath != widget.filePath) {
      _fileLength = _readLength();
    }
  }

  /// The size of [FileFactsLabel.filePath], read through the
  /// [fileEntryServiceProvider].
  Future<int?> _readLength() async =>
      (await ref.read(fileEntryServiceProvider).stamp(widget.filePath))?.size;

  @override
  Widget build(BuildContext context) {
    final extension = FileTypeUtils.extensionOf(widget.filePath);
    return FutureBuilder<int?>(
      future: _fileLength,
      builder: (context, snapshot) => Text(
        [
          ...widget.facts,
          ?snapshot.data?.readableSize,
          extension.toUpperCase(),
        ].join(AppStrings.factSeparator),
        style: AppTextStyle.secondary(context),
      ),
    );
  }
}
