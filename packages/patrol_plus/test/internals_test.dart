// Modified by Bdaya-Dev from the original LeanCode Patrol source (Apache-2.0). See NOTICE.md.
import 'package:flutter_test/flutter_test.dart';
import 'package:patrol_plus/src/common.dart'
    show createDartTestGroup, deduplicateGroupEntryName, namesWithPathSeparator;
import 'package:patrol_plus/src/global_state.dart' show shortenTestName;
import 'package:patrol_plus/src/platform/contracts/contracts.dart';
import 'package:test_api/backend.dart';
import 'package:test_api/src/backend/invoker.dart' show LocalTest;

void main() {
  group('createDartTestGroup()', () {
    // The names the native side builds from the tree: group names joined with
    // a space.
    List<String> flatNames(DartGroupEntry group, [String parent = '']) => [
      for (final entry in group.entries)
        if (entry.type == GroupEntryType.test)
          '$parent ${entry.name}'
        else
          ...flatNames(
            entry,
            parent.isEmpty ? entry.name : '$parent ${entry.name}',
          ),
    ];

    Matcher cutName(String prefix) =>
        matches(RegExp('^${RegExp.escape(prefix)}-[0-9a-f]{8}\$'));

    test('cuts a long non-ASCII name to 190 bytes, between characters', () {
      // 3 and 4 bytes a character in UTF-8.
      final names = ['\uAC00' * 100, '\u{1F600}' * 60];
      final topLevelGroup = Group.root([
        Group('a_test', [for (final name in names) _localTest('a_test $name')]),
      ]);

      final flat = flatNames(createDartTestGroup(topLevelGroup));

      // 'a_test ' takes 7 of the 190 bytes, and the hash 9.
      expect(flat, [
        cutName('a_test ${'\uAC00' * 58}'),
        cutName('a_test ${'\u{1F600}' * 43}'),
      ]);
    });

    test('keeps names that differ only past the limit apart', () {
      final long = 'a_test ${'\uAC00' * 65}';
      final topLevelGroup = Group.root([
        Group('a_test', [_localTest('$long one'), _localTest('$long two')]),
      ]);

      final flat = flatNames(createDartTestGroup(topLevelGroup));

      expect(flat.toSet(), hasLength(2));
    });

    // 70 and 58 characters: over the limit in bytes, and just under it.
    for (final length in [70, 58]) {
      test('lists the tests of a group with $length non-ASCII characters', () {
        final outer = 'a_test ${'\uAC00' * length}';
        final full = ['$outer first', '$outer inner second', '$outer inner'];
        final topLevelGroup = Group.root([
          Group('a_test', [
            Group(outer, [
              _localTest(full[0]),
              Group('$outer inner', [_localTest(full[1])]),
              _localTest(full[2]),
            ]),
          ]),
        ]);

        final flat = flatNames(createDartTestGroup(topLevelGroup));

        // The same names `currentTestFullName` gives, so requests match.
        expect(flat, full.map(shortenTestName));
      });
    }

    test('fails if a test is defined at top-level', () {
      // given
      final topLevelGroup = Group.root([
        LocalTest('patrol_test_explorer', Metadata.empty, () {}),
        LocalTest('some_test', Metadata.empty, () {}),
        Group('example_test', [
          LocalTest('example_test some example test', Metadata.empty, () {}),
        ]),
      ]);

      // when
      DartGroupEntry callback() => createDartTestGroup(topLevelGroup);

      // then
      expect(callback, throwsA(isA<StateError>()));
    });

    test('smoke test 1', () {
      // given
      final topLevelGroup = Group.root([
        LocalTest('patrol_test_explorer', Metadata.empty, () {}),
        Group('example_test', [
          Group('example_test alpha', [
            _localTest('example_test alpha first'),
            _localTest('example_test alpha second'),
          ]),
          Group('example_test bravo', [
            _localTest('example_test bravo first'),
            _localTest('example_test bravo second'),
          ]),
        ]),
        Group('open_app_test', [
          _localTest('open_app_test open maps'),
          _localTest('open_app_test open browser'),
        ]),
      ]);

      // when
      final dartTestGroup = createDartTestGroup(topLevelGroup);

      // then
      expect(
        dartTestGroup,
        equals(
          DartGroupEntry(
            name: '',
            type: GroupEntryType.group,
            skip: false,
            tags: const [],
            entries: [
              DartGroupEntry(
                name: 'example_test',
                type: GroupEntryType.group,
                skip: false,
                tags: const [],
                entries: [
                  DartGroupEntry(
                    name: 'alpha',
                    type: GroupEntryType.group,
                    skip: false,
                    tags: const [],
                    entries: [_testEntry('first'), _testEntry('second')],
                  ),
                  DartGroupEntry(
                    name: 'bravo',
                    type: GroupEntryType.group,
                    skip: false,
                    tags: const [],
                    entries: [_testEntry('first'), _testEntry('second')],
                  ),
                ],
              ),
              DartGroupEntry(
                name: 'open_app_test',
                type: GroupEntryType.group,
                skip: false,
                tags: const [],
                entries: [_testEntry('open maps'), _testEntry('open browser')],
              ),
            ],
          ),
        ),
      );
    });

    test('smoke test 2', () {
      // given
      final topLevelGroup = Group.root([
        LocalTest('patrol_test_explorer', Metadata.empty, () {}),
        Group('example_test', [
          _localTest('example_test alpha'),
          Group('example_test bravo', [
            _localTest('example_test bravo first'),
            _localTest('example_test bravo second'),
          ]),
          _localTest('example_test charlie'),
          Group('example_test delta', [
            _localTest('example_test delta first'),
            _localTest('example_test delta second'),
          ]),
          _localTest('example_test echo'),
        ]),
      ]);

      // when
      final dartTestGroup = createDartTestGroup(topLevelGroup);

      // then
      expect(
        dartTestGroup,
        equals(
          DartGroupEntry(
            name: '',
            type: GroupEntryType.group,
            skip: false,
            tags: const [],
            entries: [
              DartGroupEntry(
                name: 'example_test',
                type: GroupEntryType.group,
                skip: false,
                tags: const [],
                entries: [
                  _testEntry('alpha'),
                  DartGroupEntry(
                    name: 'bravo',
                    type: GroupEntryType.group,
                    skip: false,
                    tags: const [],
                    entries: [_testEntry('first'), _testEntry('second')],
                  ),
                  _testEntry('charlie'),
                  DartGroupEntry(
                    name: 'delta',
                    type: GroupEntryType.group,
                    skip: false,
                    tags: const [],
                    entries: [_testEntry('first'), _testEntry('second')],
                  ),
                  _testEntry('echo'),
                ],
              ),
            ],
          ),
        ),
      );
    });

    test('smoke test 3 (long test names)', () {
      // given
      final topLevelGroup = Group.root([
        LocalTest('patrol_test_explorer', Metadata.empty, () {}),
        Group('example_test', [
          _localTest('example_test alpha'), // 18 chars
          _localTest('example_test zielony kocyk w kratke'), // 5 too many
        ]),
      ]);

      // when
      final dartTestGroup = createDartTestGroup(
        topLevelGroup,
        maxTestCaseLength: 30,
      );

      // then
      expect(
        dartTestGroup,
        equals(
          DartGroupEntry(
            name: '',
            type: GroupEntryType.group,
            skip: false,
            tags: const [],
            entries: [
              DartGroupEntry(
                name: 'example_test',
                type: GroupEntryType.group,
                skip: false,
                tags: const [],
                entries: [
                  _testEntry('alpha'),
                  _testEntry(
                    shortenTestName(
                      'example_test zielony kocyk w kratke',
                      30,
                    ).substring('example_test '.length),
                  ),
                ],
              ),
            ],
          ),
        ),
      );
    });
  });

  group('deduplicateGroupEntryName()', () {
    test('deduplicates group entry names', () {
      // given
      const parentEntryName = 'example_test example_test.dart alpha';
      const currentEntryName = 'example_test example_test.dart alpha first';

      // when
      final result = deduplicateGroupEntryName(
        parentEntryName,
        currentEntryName,
      );

      // then
      expect(result, equals('first'));
    });
  });

  group('skip group of tests', () {
    test('skip test param should be passed in DartGroupEntry', () {
      // given
      final topLevelGroup = Group.root([
        LocalTest('patrol_test_explorer', Metadata.empty, () {}),
        Group('example_test', [
          _localTest('example_test alpha'),
        ], metadata: Metadata(skip: true)),
        Group('example2_test', [
          _localTest('example2_test alpha'),
          _localTest('example2_test bravo first'),
          _localTest('example2_test bravo second'),
        ]),
      ]);

      // when
      final dartTestGroup = createDartTestGroup(topLevelGroup);

      // then
      expect(
        dartTestGroup,
        equals(
          DartGroupEntry(
            name: '',
            type: GroupEntryType.group,
            skip: false,
            tags: const [],
            entries: [
              DartGroupEntry(
                name: 'example_test',
                type: GroupEntryType.group,
                skip: true,
                tags: const [],
                entries: [_testEntry('alpha')],
              ),
              DartGroupEntry(
                name: 'example2_test',
                type: GroupEntryType.group,
                skip: false,
                tags: const [],
                entries: [
                  _testEntry('alpha'),
                  _testEntry('bravo first'),
                  _testEntry('bravo second'),
                ],
              ),
            ],
          ),
        ),
      );
    });
  });

  group('test with tags', () {
    test('filter test, when tags are null', () {
      // given
      final topLevelGroup = Group.root([
        LocalTest('patrol_test_explorer', Metadata.empty, () {}),
        Group('example_test', [
          _localTest('example_test alpha', metadata: Metadata(tags: ['tag1'])),
          _localTest(
            'example_test bravo first',
            metadata: Metadata(tags: ['tag2']),
          ),
          _localTest(
            'example_test bravo second',
            metadata: Metadata(tags: ['tag3']),
          ),
        ]),
      ]);

      // when
      final dartTestGroup = createDartTestGroup(topLevelGroup);

      // then
      expect(
        dartTestGroup,
        equals(
          DartGroupEntry(
            name: '',
            type: GroupEntryType.group,
            skip: false,
            tags: const [],
            entries: [
              DartGroupEntry(
                name: 'example_test',
                type: GroupEntryType.group,
                skip: false,
                tags: const [],
                entries: [
                  _testEntry('alpha', tags: ['tag1']),
                  _testEntry('bravo first', tags: ['tag2']),
                  _testEntry('bravo second', tags: ['tag3']),
                ],
              ),
            ],
          ),
        ),
      );
    });

    test('filter included tags', () {
      // given
      final topLevelGroup = Group.root([
        LocalTest('patrol_test_explorer', Metadata.empty, () {}),
        Group('example_test', [
          _localTest('example_test alpha', metadata: Metadata(tags: ['tag1'])),
          _localTest(
            'example_test bravo first',
            metadata: Metadata(tags: ['tag2']),
          ),
          _localTest(
            'example_test bravo second',
            metadata: Metadata(tags: ['tag3']),
          ),
        ]),
      ]);

      // when
      final dartTestGroup = createDartTestGroup(topLevelGroup, tags: 'tag1');

      // then
      expect(
        dartTestGroup,
        equals(
          DartGroupEntry(
            name: '',
            type: GroupEntryType.group,
            skip: false,
            tags: const [],
            entries: [
              DartGroupEntry(
                name: 'example_test',
                type: GroupEntryType.group,
                skip: false,
                tags: const [],
                entries: [
                  _testEntry('alpha', tags: ['tag1']),
                ],
              ),
            ],
          ),
        ),
      );
    });

    test('filter excluded tags', () {
      // given
      final topLevelGroup = Group.root([
        LocalTest('patrol_test_explorer', Metadata.empty, () {}),
        Group('example_test', [
          _localTest('example_test alpha', metadata: Metadata(tags: ['tag1'])),
          _localTest(
            'example_test bravo first',
            metadata: Metadata(tags: ['tag2']),
          ),
          _localTest(
            'example_test bravo second',
            metadata: Metadata(tags: ['tag3']),
          ),
        ]),
      ]);

      // when
      final dartTestGroup = createDartTestGroup(
        topLevelGroup,
        excludeTags: 'tag1',
      );

      // then
      expect(
        dartTestGroup,
        equals(
          DartGroupEntry(
            name: '',
            type: GroupEntryType.group,
            skip: false,
            tags: const [],
            entries: [
              DartGroupEntry(
                name: 'example_test',
                type: GroupEntryType.group,
                skip: false,
                tags: const [],
                entries: [
                  _testEntry('bravo first', tags: ['tag2']),
                  _testEntry('bravo second', tags: ['tag3']),
                ],
              ),
            ],
          ),
        ),
      );
    });

    test('filter included and excluded tags', () {
      // given
      final topLevelGroup = Group.root([
        LocalTest('patrol_test_explorer', Metadata.empty, () {}),
        Group('example_test', [
          _localTest('example_test alpha', metadata: Metadata(tags: ['tag1'])),
          _localTest(
            'example_test bravo first',
            metadata: Metadata(tags: ['tag1', 'tag2']),
          ),
          _localTest(
            'example_test bravo second',
            metadata: Metadata(tags: ['tag3']),
          ),
        ]),
      ]);

      // when
      final dartTestGroup = createDartTestGroup(
        topLevelGroup,
        tags: 'tag1 || tag3',
        excludeTags: 'tag2',
      );

      // then
      expect(
        dartTestGroup,
        equals(
          DartGroupEntry(
            name: '',
            type: GroupEntryType.group,
            skip: false,
            tags: const [],
            entries: [
              DartGroupEntry(
                name: 'example_test',
                type: GroupEntryType.group,
                skip: false,
                tags: const [],
                entries: [
                  _testEntry('alpha', tags: ['tag1']),
                  _testEntry('bravo second', tags: ['tag3']),
                ],
              ),
            ],
          ),
        ),
      );
    });
  });

  group('namesWithPathSeparator()', () {
    test('accepts a hierarchy without a path separator', () {
      // given
      final group = _group('', [
        _group('example_test', [_testEntry('alpha'), _testEntry('bravo')]),
      ]);

      // when
      final invalid = namesWithPathSeparator(group);

      // then
      expect(invalid, isEmpty);
    });

    test('catches a slash in a test description, reporting the full name', () {
      // given
      final group = _group('', [
        _group('example_test', [
          _testEntry('alpha'),
          _testEntry('testing forward slash / breaking execution'),
        ]),
      ]);

      // when
      final invalid = namesWithPathSeparator(group);

      // then
      expect(
        invalid,
        equals(['example_test testing forward slash / breaking execution']),
      );
    });

    test('catches a slash in a group name, which every test inherits', () {
      // given
      final group = _group('', [
        _group('example_test', [
          _group('group with / slash', [
            _testEntry('first'),
            _testEntry('second'),
          ]),
          _testEntry('outside the group'),
        ]),
      ]);

      // when
      final invalid = namesWithPathSeparator(group);

      // then
      expect(
        invalid,
        equals([
          'example_test group with / slash first',
          'example_test group with / slash second',
        ]),
      );
    });

    test('catches every offending test, not just the first', () {
      // given
      final group = _group('', [
        _group('example_test', [
          _testEntry('a / b'),
          _testEntry('fine'),
          _testEntry('c / d'),
        ]),
      ]);

      // when
      final invalid = namesWithPathSeparator(group);

      // then
      expect(invalid, equals(['example_test a / b', 'example_test c / d']));
    });
  });
}

LocalTest _localTest(String name, {Metadata? metadata}) =>
    LocalTest(name, metadata ?? Metadata.empty, () {});

DartGroupEntry _testEntry(
  String name, {
  bool skip = false,
  List<String> tags = const [],
}) {
  return DartGroupEntry(
    name: name,
    type: GroupEntryType.test,
    entries: const [],
    skip: skip,
    tags: tags,
  );
}

DartGroupEntry _group(String name, List<DartGroupEntry> entries) =>
    DartGroupEntry(
      name: name,
      type: GroupEntryType.group,
      entries: entries,
      skip: false,
      tags: const [],
    );
