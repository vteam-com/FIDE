import 'dart:convert';

// What `flutter test --reporter=json` prints, for the tests of what reads
// it.

/// The line of the cart's test its failing one is declared on.
const int cartFailureLine = 7;

/// The events of a run of `test/cart_test.dart` of the project at [root],
/// one test passing, one failing and one skipped; without its end when
/// [isRunning], its last test then still running.
List<String> cartRunEvents(String root, {bool isRunning = false}) => [
  suiteEvent(0, '$root/test/cart_test.dart'),
  loadingEvent(1, suite: 0),
  allSuitesEvent(1),
  doneEvent(1, hidden: true),
  groupEvent(suite: 0, tests: 3),
  testEvent(2, 'cart ok', suite: 0),
  doneEvent(2),
  testEvent(3, 'cart bad', suite: 0, line: cartFailureLine),
  errorEvent(
    3,
    'Expected: <2>\n  Actual: <1>\n',
    stack: 'test/cart_test.dart 7:22  main.<fn>\n',
  ),
  doneEvent(3, result: 'failure'),
  testEvent(4, 'cart later', suite: 0),
  if (!isRunning) doneEvent(4, skipped: true),
];

/// How many test files the run holds.
String allSuitesEvent(int count) =>
    jsonEncode({'type': 'allSuites', 'count': count, 'time': 0});

/// The test [id] ended.
String doneEvent(
  int id, {
  String result = 'success',
  bool skipped = false,
  bool hidden = false,
  int time = 0,
}) => jsonEncode({
  'type': 'testDone',
  'testID': id,
  'result': result,
  'skipped': skipped,
  'hidden': hidden,
  'time': time,
});

/// The test [id] threw [error].
String errorEvent(int id, String error, {String stack = ''}) => jsonEncode({
  'type': 'error',
  'testID': id,
  'error': error,
  'stackTrace': stack,
  'isFailure': true,
  'time': 0,
});

/// The outermost group of the file [suite], holding [tests] tests.
String groupEvent({required int suite, required int tests}) => jsonEncode({
  'type': 'group',
  'group': {
    'id': 0,
    'suiteID': suite,
    'parentID': null,
    'name': '',
    'testCount': tests,
  },
  'time': 0,
});

/// The file [suite] starts loading, as the test [id].
String loadingEvent(int id, {required int suite}) => jsonEncode({
  'type': 'testStart',
  'test': {
    'id': id,
    'name': 'loading',
    'suiteID': suite,
    'groupIDs': const <int>[],
    'line': null,
  },
  'time': 0,
});

/// The test [id] printed [message].
String printEvent(int id, String message) => jsonEncode({
  'type': 'print',
  'testID': id,
  'messageType': 'print',
  'message': message,
  'time': 0,
});

/// The test file at [path] is in the run, as [id].
String suiteEvent(int id, String path) => jsonEncode({
  'type': 'suite',
  'suite': {'id': id, 'platform': 'vm', 'path': path},
  'time': 0,
});

/// The test [id], named [name], starts, declared on [line], or called from
/// its file on [rootLine].
String testEvent(
  int id,
  String name, {
  required int suite,
  int line = 1,
  int? rootLine,
}) => jsonEncode({
  'type': 'testStart',
  'test': {
    'id': id,
    'name': name,
    'suiteID': suite,
    'groupIDs': const [0],
    'line': line,
    'root_line': ?rootLine,
  },
  'time': 0,
});
