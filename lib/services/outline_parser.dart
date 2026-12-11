import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/token.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/source/line_info.dart';
import 'package:fide/constants/code_taxonomy.dart';
import 'package:fide/models/dart_parse.dart';
import 'package:fide/models/outline_kind.dart';
import 'package:fide/models/outline_node.dart';
import 'package:fide/services/file_type_utils.dart';
import 'package:fide/services/widget_creation.dart';
import 'package:yaml/yaml.dart';

part 'outline_parser.dart_outline_parser.dart';
part 'outline_parser.markdown_outline_parser.dart';
part 'outline_parser.outline_parsers.dart';
part 'outline_parser.outline_visitor.dart';
part 'outline_parser.return_collector.dart';
part 'outline_parser.widget_tree.dart';
part 'outline_parser.yaml_outline_parser.dart';

/// Turns a file's text into its outline; [OutlineParsers] picks the one
/// of a file's type.
abstract class OutlineParser {
  /// Base constructor for the const parsers.
  const OutlineParser();

  /// The outline of [content]; throws when it can't be parsed.
  List<OutlineNode> parse(String content);
}
