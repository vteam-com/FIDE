import 'package:fide/models/local_model.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('reads a model name as typed or pasted from ollama.com', () {
    expect(LocalModel.tagFrom('flint-1.1'), 'flint-1.1');
    expect(LocalModel.tagFrom('  qwen3-coder:30b '), 'qwen3-coder:30b');
    expect(LocalModel.tagFrom('ollama pull flint-1.1'), 'flint-1.1');
    expect(LocalModel.tagFrom('ollama run hf.co/a/b:q4'), 'hf.co/a/b:q4');
  });

  test('picks Qwen3 Coder by default where it runs well, else MiMo', () {
    expect(LocalModel.forMemory(48), LocalModel.qwenCoder);
    expect(LocalModel.forMemory(32), LocalModel.qwenCoder);
    expect(LocalModel.forMemory(24), LocalModel.defaultModel);
    expect(LocalModel.forMemory(16), LocalModel.defaultModel);
    expect(LocalModel.forMemory(null), LocalModel.defaultModel);
  });

  test('reads no model name from anything else', () {
    expect(LocalModel.tagFrom(''), isNull);
    expect(LocalModel.tagFrom('two words'), isNull);
    expect(LocalModel.tagFrom('flint; rm -rf ~'), isNull);
    expect(LocalModel.tagFrom('ollama rm flint'), isNull);
  });
}
