import 'package:file/memory.dart';
import 'package:mocktail/mocktail.dart';
import 'package:patrol_cli_plus/src/base/logger.dart';
import 'package:patrol_cli_plus/src/coverage/web_lcov_filter.dart';
import 'package:test/test.dart';

class _Logger extends Mock implements Logger {}

// Line numbers matter.
const _source = '''
/// A library doc.
library;

/// What happened.
enum Outcome {
  /// It signed in.
  signedIn,
}

class Req {
  const Req({
    required this.a,
  });

  /// The a.
  final int a;

  static const limit = 5;
}

/// Adds.
Future<int> add(
  int x,
  int y,
) async {
  // comment
  final list = <int>[
    x,
    y,
  ];
  if (x > 0) {
    return list.first +
        list.last;
  }
  await add(
    list.length,
    2,
  );
  return 0;
}

int twice(int z) => z * 2;

final lazy = twice(3);
''';

const _code = {11, 22, 27, 31, 32, 33, 35, 36, 39, 42, 44};

void main() {
  test('dartCodeLines leaves out comments and declarations', () {
    expect(dartCodeLines(_source), _code);
  });

  test('dartCodeLines counts catches, cases, map entries and spreads', () {
    expect(
      dartCodeLines('''
Object? read(Object? value, List<int> more) {
  int? unset;
  try {
    switch (value) {
      case int():
        return {
          'a': value,
        };
      case _:
        return [
          ...more,
        ];
    }
  } on FormatException {
    return unset;
  }
}
'''),
      {1, 4, 5, 6, 7, 9, 10, 11, 14, 15},
    );
  });

  test('dartCodeLines gives null for a file that does not parse', () {
    expect(dartCodeLines('int f( {'), isNull);
  });

  group('filterWebLcov', () {
    late MemoryFileSystem fs;

    setUp(() {
      fs = MemoryFileSystem.test();
      fs.file('/repo/app/lib/a.dart')
        ..createSync(recursive: true)
        ..writeAsStringSync(_source);
      fs.file('/repo/pkg/lib/enum.dart')
        ..createSync(recursive: true)
        ..writeAsStringSync('enum E {\n  one,\n}\n');
    });

    Future<String> filter(String report) async {
      fs.file('/repo/app/coverage/lcov.info')
        ..createSync(recursive: true)
        ..writeAsStringSync(report);
      await filterWebLcov(
        fs: fs,
        lcovPath: '/repo/app/coverage/lcov.info',
        projectRoot: '/repo/app',
        logger: _Logger(),
      );
      return fs.file('/repo/app/coverage/lcov.info').readAsStringSync();
    }

    test('keeps the lines with code and recounts the totals', () async {
      final filtered = await filter(
        'SF:lib/a.dart\n'
        'DA:4,8\nDA:11,3\nDA:12,3\nDA:27,0\n'
        'BRDA:12,0,0,1\nBRDA:31,0,0,0\nBRDA:31,0,1,4\n'
        'LF:4\nLH:3\nBRF:3\nBRH:2\n'
        'end_of_record\n',
      );

      expect(
        filtered,
        'SF:lib/a.dart\n'
        'DA:11,3\nDA:27,0\n'
        'BRDA:31,0,0,0\nBRDA:31,0,1,4\n'
        'LF:2\nLH:1\nBRF:2\nBRH:1\n'
        'end_of_record\n',
      );
    });

    test('drops a file without code', () async {
      expect(
        await filter(
          'SF:../pkg/lib/enum.dart\nDA:1,0\nDA:2,0\nLF:2\nLH:0\n'
          'end_of_record\n',
        ),
        isEmpty,
      );
    });

    test('keeps a record whose source it cannot read', () async {
      const report = 'SF:lib/gone.dart\nDA:1,0\nend_of_record\n';

      expect(await filter(report), report);
    });
  });
}
