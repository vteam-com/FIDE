import 'package:yaml/yaml.dart';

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
