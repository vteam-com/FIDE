import 'package:yaml/yaml.dart';
import 'package:yaml_edit/yaml_edit.dart';

/// The YAML [text] read as a map, such as a configuration file; null when
/// it isn't YAML, so a file being edited never fails what reads it, or
/// holds anything but a map.
YamlMap? yamlMapOf(String text) {
  try {
    final document = loadYaml(text);
    return document is YamlMap ? document : null;
  } on YamlException {
    return null;
  }
}

/// Edits of a YAML document's sections, keeping its formatting and
/// comments.
extension YamlSectionEdit on YamlEditor {
  /// Sets [key] of the top-level map [section] to [value], adding the
  /// section when it is missing or empty.
  void setIn(String section, String key, Object? value) {
    final current = parseAt([section], orElse: () => wrapAsYamlNode(null));
    if (current is YamlMap) {
      update([section, key], value);
    } else {
      update([section], {key: value});
    }
  }
}
