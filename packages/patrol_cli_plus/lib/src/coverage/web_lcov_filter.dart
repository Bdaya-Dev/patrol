import 'package:analyzer/dart/analysis/utilities.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/token.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:file/file.dart';
import 'package:patrol_cli_plus/src/base/logger.dart';

/// The lines of [source] that hold code: the declaration of a function,
/// method or constructor that has a body, and the statements and operations
/// inside bodies and initializers. Null when [source] doesn't parse.
///
/// Comments, signatures, parameter lists, type and enum declarations and
/// constants are not code, as in the reports of the Dart VM.
Set<int>? dartCodeLines(String source) {
  final result = parseString(content: source, throwIfDiagnostics: false);
  if (result.errors.isNotEmpty) {
    return null;
  }
  final visitor = _CodeLines(
    (offset) => result.lineInfo.getLocation(offset).lineNumber,
  );
  result.unit.accept(visitor);
  return visitor.lines;
}

/// Rewrites the web coverage report at [lcovPath] so that it lists only the
/// lines [dartCodeLines] finds.
///
/// The browser's coverage is per byte range of the compiled script, so the
/// report lists every line that isn't blank or a comment, and a whole file
/// that never loaded. Paths in the report are relative to [projectRoot].
Future<void> filterWebLcov({
  required FileSystem fs,
  required String lcovPath,
  required String projectRoot,
  required Logger logger,
}) async {
  final report = fs.file(lcovPath);
  if (!report.existsSync()) {
    return;
  }
  final out = <String>[];
  var record = <String>[];
  for (final line in await report.readAsLines()) {
    if (line.isEmpty) {
      continue;
    }
    record.add(line);
    if (line != 'end_of_record') {
      continue;
    }
    final sourcePath = record
        .firstWhere((l) => l.startsWith('SF:'), orElse: () => 'SF:')
        .substring(3);
    final source = fs.file(
      fs.path.normalize(fs.path.join(projectRoot, sourcePath)),
    );
    final code = sourcePath.isNotEmpty && source.existsSync()
        ? dartCodeLines(await source.readAsString())
        : null;
    if (code == null) {
      logger.detail('Kept every line of $sourcePath in the coverage report');
      out.addAll(record);
    } else {
      out.addAll(_keep(record, code));
    }
    record = [];
  }
  // Whatever doesn't end a record is left for the report's reader to refuse.
  out.addAll(record);
  await report.writeAsString(out.map((l) => '$l\n').join());
}

/// [record] with only the `DA` and `BRDA` entries on a line of [code] and the
/// totals to match; empty when no `DA` entry is left.
List<String> _keep(List<String> record, Set<int> code) {
  bool onCode(String entry) => code.contains(
    int.tryParse(entry.substring(entry.indexOf(':') + 1).split(',').first),
  );
  final kept = [
    for (final line in record)
      if (!(line.startsWith('DA:') || line.startsWith('BRDA:')) || onCode(line))
        line,
  ];
  final lines = kept.where((l) => l.startsWith('DA:')).toList();
  if (lines.isEmpty) {
    return const [];
  }
  final branches = kept.where((l) => l.startsWith('BRDA:')).toList();
  int hit(List<String> entries) => entries
      .where((e) => !const ['0', '-'].contains(e.split(',').last))
      .length;
  return [
    for (final line in kept)
      if (line.startsWith('LF:'))
        'LF:${lines.length}'
      else if (line.startsWith('LH:'))
        'LH:${hit(lines)}'
      else if (line.startsWith('BRF:'))
        'BRF:${branches.length}'
      else if (line.startsWith('BRH:'))
        'BRH:${hit(branches)}'
      else
        line,
  ];
}

class _CodeLines extends RecursiveAstVisitor<void> {
  _CodeLines(this._lineOf);

  final int Function(int offset) _lineOf;
  final lines = <int>{};

  /// Above 0 inside a function body or an initializer.
  var _depth = 0;

  void _add(int offset) => lines.add(_lineOf(offset));

  void _code(void Function() visit) {
    _depth++;
    visit();
    _depth--;
  }

  void _operation(Token at) {
    if (_depth > 0) {
      _add(at.offset);
    }
  }

  void _declaration(AnnotatedNode node, FunctionBody? body) {
    if (body != null && body is! EmptyFunctionBody) {
      _add(node.firstTokenAfterCommentAndMetadata.offset);
    }
  }

  @override
  void visitFunctionDeclaration(FunctionDeclaration node) {
    _declaration(node, node.functionExpression.body);
    super.visitFunctionDeclaration(node);
  }

  @override
  void visitMethodDeclaration(MethodDeclaration node) {
    _declaration(node, node.body);
    super.visitMethodDeclaration(node);
  }

  @override
  void visitConstructorDeclaration(ConstructorDeclaration node) {
    // A constructor runs even without a body.
    _add(node.firstTokenAfterCommentAndMetadata.offset);
    super.visitConstructorDeclaration(node);
  }

  @override
  void visitConstructorFieldInitializer(ConstructorFieldInitializer node) {
    _add(node.offset);
    _code(() => super.visitConstructorFieldInitializer(node));
  }

  @override
  void visitSuperConstructorInvocation(SuperConstructorInvocation node) {
    _add(node.offset);
    _code(() => super.visitSuperConstructorInvocation(node));
  }

  @override
  void visitVariableDeclaration(VariableDeclaration node) {
    final initializer = node.initializer;
    if (initializer == null || node.isConst) {
      return;
    }
    _add(initializer.offset);
    _code(() => super.visitVariableDeclaration(node));
  }

  @override
  void visitBlockFunctionBody(BlockFunctionBody node) {
    _code(() => super.visitBlockFunctionBody(node));
  }

  @override
  void visitExpressionFunctionBody(ExpressionFunctionBody node) {
    _add(node.expression.offset);
    _code(() => super.visitExpressionFunctionBody(node));
  }

  @override
  void visitBlock(Block node) {
    for (final statement in node.statements) {
      if (!_doesNothingItself(statement)) {
        _operation(statement.beginToken);
      }
    }
    super.visitBlock(node);
  }

  @override
  void visitMethodInvocation(MethodInvocation node) {
    _operation(node.methodName.beginToken);
    super.visitMethodInvocation(node);
  }

  @override
  void visitFunctionExpressionInvocation(FunctionExpressionInvocation node) {
    _operation(node.argumentList.beginToken);
    super.visitFunctionExpressionInvocation(node);
  }

  @override
  void visitInstanceCreationExpression(InstanceCreationExpression node) {
    _operation(node.beginToken);
    super.visitInstanceCreationExpression(node);
  }

  @override
  void visitBinaryExpression(BinaryExpression node) {
    _operation(node.operator);
    _operation(node.rightOperand.beginToken);
    super.visitBinaryExpression(node);
  }

  @override
  void visitAssignmentExpression(AssignmentExpression node) {
    _operation(node.operator);
    super.visitAssignmentExpression(node);
  }

  @override
  void visitPrefixExpression(PrefixExpression node) {
    _operation(node.operator);
    super.visitPrefixExpression(node);
  }

  @override
  void visitPostfixExpression(PostfixExpression node) {
    _operation(node.operator);
    super.visitPostfixExpression(node);
  }

  @override
  void visitPrefixedIdentifier(PrefixedIdentifier node) {
    _operation(node.identifier.beginToken);
    super.visitPrefixedIdentifier(node);
  }

  @override
  void visitPropertyAccess(PropertyAccess node) {
    _operation(node.propertyName.beginToken);
    super.visitPropertyAccess(node);
  }

  @override
  void visitIndexExpression(IndexExpression node) {
    _operation(node.leftBracket);
    super.visitIndexExpression(node);
  }

  @override
  void visitAwaitExpression(AwaitExpression node) {
    _operation(node.awaitKeyword);
    super.visitAwaitExpression(node);
  }

  @override
  void visitThrowExpression(ThrowExpression node) {
    _operation(node.throwKeyword);
    super.visitThrowExpression(node);
  }

  @override
  void visitConditionalExpression(ConditionalExpression node) {
    _operation(node.thenExpression.beginToken);
    _operation(node.elseExpression.beginToken);
    super.visitConditionalExpression(node);
  }

  @override
  void visitIfElement(IfElement node) {
    _operation(node.ifKeyword);
    super.visitIfElement(node);
  }

  @override
  void visitForElement(ForElement node) {
    _operation(node.forKeyword);
    super.visitForElement(node);
  }

  @override
  void visitIfStatement(IfStatement node) {
    _operation(node.ifKeyword);
    super.visitIfStatement(node);
  }

  @override
  void visitCatchClause(CatchClause node) {
    _operation(node.beginToken);
    super.visitCatchClause(node);
  }

  @override
  void visitRedirectingConstructorInvocation(
    RedirectingConstructorInvocation node,
  ) {
    _add(node.offset);
    _code(() => super.visitRedirectingConstructorInvocation(node));
  }

  @override
  void visitSetOrMapLiteral(SetOrMapLiteral node) {
    if (!node.isConst) {
      _operation(node.leftBracket);
    }
    super.visitSetOrMapLiteral(node);
  }

  @override
  void visitMapLiteralEntry(MapLiteralEntry node) {
    _operation(node.beginToken);
    super.visitMapLiteralEntry(node);
  }

  @override
  void visitSpreadElement(SpreadElement node) {
    _operation(node.spreadOperator);
    super.visitSpreadElement(node);
  }

  @override
  void visitSwitchPatternCase(SwitchPatternCase node) {
    _operation(node.keyword);
    super.visitSwitchPatternCase(node);
  }

  @override
  void visitSwitchExpressionCase(SwitchExpressionCase node) {
    _operation(node.arrow);
    _operation(node.guardedPattern.pattern.beginToken);
    super.visitSwitchExpressionCase(node);
  }

  // Also where they are the unbraced branch of an `if`, or in a switch case.
  @override
  void visitReturnStatement(ReturnStatement node) {
    _operation(node.returnKeyword);
    super.visitReturnStatement(node);
  }

  @override
  void visitExpressionStatement(ExpressionStatement node) {
    _operation(node.beginToken);
    super.visitExpressionStatement(node);
  }

  static bool _doesNothingItself(Statement statement) =>
      statement is TryStatement ||
      statement is VariableDeclarationStatement &&
          statement.variables.variables.every((v) => v.initializer == null);
}
