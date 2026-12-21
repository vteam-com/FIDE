import 'package:fide/models/search_result.dart';
import 'package:fide/models/source_location.dart';
import 'package:fide/services/flutter_sdk.dart';
import 'package:fide/services/reference_finder.dart';

/// A [ReferenceFinder] analyzing nothing, with no Dart SDK: it answers
/// from what the test sets, recording what it was asked.
class FakeReferenceFinder extends ReferenceFinder {
  /// Answers [find] with [references], by default one use at the line
  /// asked, [callees] with [calls], and [definition] with [answer].
  FakeReferenceFinder({this.references, this.calls = const [], this.answer})
    : super(
        projectPath: '',
        dartSdkPath: () async => throw const FlutterSdkNotFoundException(),
      );

  /// The references [find] answers, by default one use at the line asked.
  final List<SearchResult>? references;

  /// What [callees] answers.
  final List<SearchResult> calls;

  /// The place [definition] answers with, or the error it throws.
  Object? answer;

  /// Whether [find] fails, as when the project can't be analyzed.
  bool fail = false;

  /// How many times [find] was asked.
  int finds = 0;

  /// The caret offset and text of each [definition] asked.
  final List<(int, String)> asked = [];

  @override
  Future<List<SearchResult>> find({
    required String filePath,
    required int line,
    required int column,
  }) async {
    finds++;
    if (fail) throw Exception('cannot analyze');
    return references ??
        [
          SearchResult(
            location: SourceLocation(filePath, line),
            lineContent: 'use',
            matchStart: 0,
            matchEnd: 1,
          ),
        ];
  }

  @override
  Future<List<SearchResult>> callees({
    required String filePath,
    required int line,
    required int column,
  }) async => calls;

  @override
  Future<SearchResult> definition({
    required String filePath,
    required int offset,
    required String content,
  }) async {
    asked.add((offset, content));
    return switch (answer) {
      final SearchResult place => place,
      null => throw StateError('No definition set'),
      final error => throw error,
    };
  }

  /// Renames by rewriting the file as the class [newName].
  @override
  Future<Map<String, String>> rename({
    required String filePath,
    required int line,
    required int column,
    required String newName,
  }) async => {filePath: 'class $newName {}\n'};
}
