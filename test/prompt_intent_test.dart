import 'package:fide/models/flutter_platform.dart';
import 'package:fide/models/name_rename.dart';
import 'package:fide/models/platform_request.dart';
import 'package:fide/models/plain_request.dart';
import 'package:fide/models/prompt_intent.dart';
import 'package:fide/models/status_tone.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('a request starting with a change verb asks for a change', () {
    for (final prompt in [
      'fix 1 and 3',
      'Add a reset button',
      'rename _scrollToEnd to _followLatest',
      'please localize this screen',
      'Can you fix the overflow?',
      "let's extract a widget",
      'Now, update the README',
      'run flutter pub upgrade google_sign_in_ios',
      'install the firebase_auth package',
      'we added the new locale Portuguese\nadd it to the language menu',
      'The menu lacks Portuguese. Add it.',
      'Why does it crash? Fix it',
      'we added the Portuguese locale, but the menu UI for language '
          'selection needs to have the new selection added',
      'the settings screen should show the version',
      'Portuguese is missing from the language menu',
      'rename `_scroll` to `_follow`',
      'the menu has to list Portuguese',
    ]) {
      expect(PromptIntent.asksForChange(prompt), isTrue, reason: prompt);
    }
  });

  test('anything else asks for an answer', () {
    for (final prompt in [
      '2+2=',
      'What does this file do?',
      'How do I add a button?',
      'why is the build slow',
      'explain the fix',
      'fixes are slow',
      'is user.update() called anywhere?',
      'what does lib/fix.dart do?',
      'should I use Riverpod here',
      'does the menu need to list Portuguese?',
      'what must a widget test check',
      'why does this crash?\n```\nupdate(user);\n```',
      'what is wrong here\nadd(item);\nremove(x);',
      'tell me what the cache needs to hold',
      'explain why the menu should rebuild',
      'can you explain why the menu should rebuild',
      'this file has to do with routing',
      'what goes in `use_build_context` and must it be async',
      '',
    ]) {
      expect(PromptIntent.asksForChange(prompt), isFalse, reason: prompt);
    }
  });

  test('a prompt pointing at the open file refers to it', () {
    expect(PromptIntent.refersToOpenFile('What does this file do?'), isTrue);
    expect(PromptIntent.refersToOpenFile('Is the bug here?'), isTrue);
    expect(PromptIntent.refersToOpenFile('What does this widget do?'), isTrue);
    expect(PromptIntent.refersToOpenFile('2+2='), isFalse);
  });

  test('a prompt pointing at the whole project leaves the open file out', () {
    for (final prompt in [
      'find a typo in this project',
      'Is there dead code in the current app?',
      'review this entire codebase',
      'what does this whole repo do?',
    ]) {
      expect(PromptIntent.refersToOpenFile(prompt), isFalse, reason: prompt);
    }
  });

  test('a question names the topics its tools read', () {
    expect(PromptIntent.asksAboutUses('Which methods call Cart.add?'), isTrue);
    expect(PromptIntent.asksAboutUses('Where is ProductTile used?'), isTrue);
    expect(PromptIntent.asksAboutProblems('Why does this fail?'), isTrue);
    expect(PromptIntent.asksAboutProblems('any lint in cart.dart'), isTrue);
    expect(PromptIntent.asksAboutChanges('What did I change today?'), isTrue);
    expect(PromptIntent.asksAboutChanges('show the last commits'), isTrue);

    const plain = 'Which class runs dart analyze on a project?';
    expect(PromptIntent.asksAboutUses(plain), isFalse);
    expect(PromptIntent.asksAboutProblems(plain), isFalse);
    expect(PromptIntent.asksAboutChanges(plain), isFalse);
    expect(PromptIntent.asksAboutTests(plain), isFalse);
    expect(PromptIntent.asksAboutTests('Make the cart tests pass'), isTrue);
    expect(PromptIntent.asksAboutTests('Fix the errors of a test run'), isTrue);
  });

  test('a prompt names what the analyses find', () {
    for (final prompt in [
      'Find the typos in this project',
      'Is there dead code?',
      'list the hardcoded strings',
      'which packages are outdated?',
      'What is wrong with this app?',
      'Which code is untested?',
      'Remove the unused methods',
    ]) {
      expect(PromptIntent.asksAboutFindings(prompt), isTrue, reason: prompt);
    }
    for (final prompt in [
      'Which class runs dart analyze on a project?',
      'What is wrong with cart.dart?',
      // An edit fixing errors gets them alone, not all it could change
      'Fix the errors of my app',
      'Remove the unused import of cart.dart',
      'Add a test of Cart.total',
    ]) {
      expect(PromptIntent.asksAboutFindings(prompt), isFalse, reason: prompt);
    }
    expect(PromptIntent.asksAboutSpelling('fix the misspelled name'), isTrue);
    expect(PromptIntent.asksAboutSpelling('Fix the build'), isFalse);
  });

  test('a prompt asks what depends on a file, not on a class', () {
    for (final prompt in [
      'Which files import product.dart?',
      'What depends on lib/models/product.dart?',
      'which files does main.dart depend on',
    ]) {
      expect(
        PromptIntent.asksAboutFileDependencies(prompt),
        isTrue,
        reason: prompt,
      );
    }
    for (final prompt in [
      'Which methods call Cart.add in this app?',
      'What depends on Cart?',
      'Upgrade the dependencies',
      'Create a file for the settings',
    ]) {
      expect(
        PromptIntent.asksAboutFileDependencies(prompt),
        isFalse,
        reason: prompt,
      );
    }
  });

  test('a request to rename something is told apart', () {
    expect(PromptIntent.asksToRename('Rename Cart.add to addItem'), isTrue);
    expect(PromptIntent.asksToRename('_addSample should be called it'), isTrue);
    expect(PromptIntent.asksToRename('Add a reset button'), isFalse);
    // A name holding the word is no request to rename
    expect(PromptIntent.asksToRename('Fix renamer_test.dart'), isFalse);
  });

  test('a request to improve the coverage is told apart', () {
    for (final request in [
      'add a test to improve code coverage',
      'Write tests for better coverage',
      'Increase the test coverage of cart.dart',
    ]) {
      expect(PromptIntent.asksToCover(request), isTrue, reason: request);
    }
    for (final request in [
      'Improve the coverage view',
      'Add a test of Cart.total',
      'What is code coverage?',
    ]) {
      expect(PromptIntent.asksToCover(request), isFalse, reason: request);
    }
  });

  test('a request that is only a rename is read for code to make', () {
    expect(
      PlainRequest.rename(
        'Rename the method _addSample to _addSampleProduct in '
        'lib/screens/home_screen.dart',
      ),
      const NameRename(
        '_addSample',
        '_addSampleProduct',
        path: 'lib/screens/home_screen.dart',
      ),
    );
    expect(
      PlainRequest.rename('Please rename `Cart.add` to `addItem`.'),
      const NameRename('Cart.add', 'addItem'),
    );
    // A file's rename, a request saying more, or several lines are the
    // model's
    for (final prompt in [
      'Rename home_screen.dart to main_screen.dart',
      'Rename lib/a.dart to lib/b.dart',
      'Rename Cart.add to addItem and document it',
      'Rename Cart.add to addItem\nthen add a test',
      'Why was Cart.add renamed to addItem?',
    ]) {
      expect(PlainRequest.rename(prompt), isNull, reason: prompt);
    }
  });

  test('a request that is only a platform is read for code to do', () {
    for (final (prompt, platform, adds) in [
      ('Add web support to this app', FlutterPlatform.web, true),
      ('please add iOS', FlutterPlatform.ios, true),
      ('Enable the Windows platform.', FlutterPlatform.windows, true),
      ('add support for the browser', FlutterPlatform.web, true),
      ('Remove Linux support from this app', FlutterPlatform.linux, false),
      ('can you drop Mac', FlutterPlatform.macos, false),
      ('delete the android folder', FlutterPlatform.android, false),
    ]) {
      expect(
        PlainRequest.platform(prompt),
        PlatformRequest(platform, adds: adds),
        reason: prompt,
      );
    }
    // Two platforms, more work, or something else of a platform's name are
    // the model's
    for (final prompt in [
      'Add Windows and Linux',
      'Add web support and a login page',
      'Add a web view to the home screen',
      'Remove the Android back button handling',
      'Add web support\nthen build it',
      'Why was Linux removed?',
    ]) {
      expect(PlainRequest.platform(prompt), isNull, reason: prompt);
    }
  });

  test('a request that is only to fix the problems is read for code', () {
    const all = {StatusTone.error, StatusTone.warning, StatusTone.info};
    for (final (prompt, tones) in [
      ('Fix the errors', {StatusTone.error}),
      ('please fix all the compile errors in this project', {StatusTone.error}),
      ('fix the build errors', {StatusTone.error}),
      ('can you fix my warnings', {StatusTone.warning}),
      ('Fix all errors and warnings.', {StatusTone.error, StatusTone.warning}),
      ('fix the dart analyzer lints', {StatusTone.info}),
      ('clean up the warnings of this app', {StatusTone.warning}),
      ('Fix every issue', all),
      ('resolve the problems', all),
    ]) {
      expect(PlainRequest.problems(prompt), tones, reason: prompt);
    }
    for (final prompt in [
      'fix the error in main.dart',
      'fix the login errors',
      'fix the errors users see when offline',
      'fix the overflow warning on the home page',
      'why do I get these errors?',
      'fix the build',
      'add error handling',
      'show the errors in red',
    ]) {
      expect(PlainRequest.problems(prompt), isNull, reason: prompt);
    }
  });

  test('the platform tools are offered to requests about platforms', () {
    for (final prompt in [
      'Add Windows and Linux',
      'Add web support and a login page',
      'My app needs web support',
      'Remove the ios platform, then update the README',
      'Make the app support Android too',
      'Create an iOS app',
      'I want desktop support',
    ]) {
      expect(PromptIntent.asksAboutPlatforms(prompt), isTrue, reason: prompt);
    }
    for (final prompt in [
      'Add a web view to the home screen',
      'Add windows blinds to the picture',
      'Create an Android app bundle',
      'Add support for web links',
      'Fix the iOS build',
      'Use the platform channel of the plugin',
      'Remove the unused imports',
    ]) {
      expect(PromptIntent.asksAboutPlatforms(prompt), isFalse, reason: prompt);
    }
  });
}
