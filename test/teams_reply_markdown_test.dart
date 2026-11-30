import 'dart:convert';

import 'package:is_shapes/is_shapes.dart' show TrajectoryId;
import 'package:is_teams_module/is_teams_module.dart';
import 'package:test/test.dart';

final trajectory = TrajectoryId.parse('a1' * 32)!;

/// The body elements of [activity]'s card, in order.
List<Map<String, Object?>> _body(Map<String, Object?> activity) {
  final attachment =
      (activity['attachments']! as List<Object?>).single!
          as Map<String, Object?>; // cast-ok: built by this package.
  final card =
      attachment['content']! as Map<String, Object?>; // cast-ok: as above.
  return [
    for (final b in card['body']! as List<Object?>) // cast-ok: as above.
      b! as Map<String, Object?>, // cast-ok: as above.
  ];
}

/// The card body of [text] drawn as one message, no footer.
List<Map<String, Object?>> _drawn(String text) =>
    _body(drawTeamsReply(text, trajectory: trajectory).single);

/// A table element's cell texts, row by row, the header first.
List<List<String>> _cellTexts(Map<String, Object?> table) => [
  for (final row in table['rows']! as List<Object?>) // cast-ok: as above.
    [
      for (final cell
          in (row! as Map<String, Object?>)['cells']! // cast-ok: as above.
              as List<Object?>) // cast-ok: as above.
        '${(((cell! as Map<String, Object?>)['items']! // cast-ok: as above.
        as List<Object?>) // cast-ok: as above.
        .single! as Map<String, Object?>)['text']}', // cast-ok: as above.
    ],
];

int _bytes(Map<String, Object?> activity) =>
    utf8.encode(jsonEncode(activity)).length;

void main() {
  test('each block is drawn as the element Teams renders it with, in '
      'order', () {
    final body = _drawn(
      [
        '# Plan',
        'Two steps:',
        '',
        '- **first**, then',
        '- second',
        '```python',
        'print("*not bold*")',
        '```',
        '| Name | Count |',
        '| --- | ---: |',
        '| a | 1 |',
        '> as you said',
        'Done.',
      ].join('\n'),
    );
    expect(
      [for (final e in body) e['type']],
      [
        'TextBlock',
        'TextBlock',
        'CodeBlock',
        'Table',
        'Container',
        'TextBlock',
      ],
    );
    expect(body[0], containsPair('text', 'Plan'));
    expect(body[0], containsPair('weight', 'Bolder'));
    // Lists, bold and blank lines stay TextBlock markdown, as written.
    expect(body[1]['text'], 'Two steps:\n\n- **first**, then\n- second');
    expect(body[2]['codeSnippet'], 'print("*not bold*")');
    expect(body[2]['language'], 'Python');
    expect(_cellTexts(body[3]), [
      ['Name', 'Count'],
      ['a', '1'],
    ]);
    expect(body[3]['firstRowAsHeaders'], isTrue);
    expect(body[4]['style'], 'emphasis');
    expect(body[5]['text'], 'Done.');
  });

  test('a heading is larger the higher its level, and keeps no closing '
      'hashes', () {
    final body = _drawn('# One\n## Two ##\n#### Four');
    expect([for (final e in body) e['size']], ['Large', 'Medium', 'Default']);
    expect([for (final e in body) e['text']], ['One', 'Two', 'Four']);
    expect(_drawn('#hashtag'), [
      containsPair('text', '#hashtag'),
    ], reason: 'a # with no space after it is not a heading');
  });

  group('fenced code', () {
    test('falls back to the same code in a monospace run, which reads no '
        'markdown', () {
      final [code] = _drawn('```\n**x** _y_\n```');
      expect(code['fallback'], {
        'type': 'RichTextBlock',
        'inlines': [
          {'type': 'TextRun', 'text': '**x** _y_', 'fontType': 'Monospace'},
        ],
      });
    });

    test('names its language by the usual fence names, and any other as '
        'plain text', () {
      String language(String info) =>
          '${_drawn('```$info\nx\n```').single['language']}';
      expect(language('js'), 'JavaScript');
      expect(language('TS'), 'TypeScript');
      expect(language('sh'), 'Bash');
      expect(language('json {"title": "x"}'), 'JSON');
      expect(language('c++'), 'PlainText');
      expect(language('dart'), 'PlainText');
      expect(language(''), 'PlainText');
    });

    test('a ~~~ fence, a longer closing fence and an indented opening all '
        'close it', () {
      expect(_drawn('~~~\na\n~~~~').single['codeSnippet'], 'a');
      expect(_drawn('  ```\n  b\n   c\n  ```').single['codeSnippet'], 'b\n c');
    });

    test('a fence never closed runs to the end of the reply', () {
      final body = _drawn('Here:\n```\nline 1\n\n# not a heading');
      expect(body.last['codeSnippet'], 'line 1\n\n# not a heading');
    });
  });

  group('a table', () {
    test('pads a short row and cuts a long one to the header, and reads '
        r'\| as a pipe', () {
      final [table] = _drawn(
        ['a | b', '-|-', '1', r'2 | x\|y | extra'].join('\n'),
      );
      expect(_cellTexts(table), [
        ['a', 'b'],
        ['1', ''],
        ['2', 'x|y'],
      ]);
    });

    test('falls back to the table as written', () {
      const source = '| a |\n| - |\n| 1 |';
      expect(_drawn(source).single['fallback'], {
        'type': 'TextBlock',
        'text': source,
        'wrap': true,
      });
    });

    test('ends at a list item or a horizontal rule, as at a blank line', () {
      final body = _drawn('| a | b |\n| - | - |\n| 1 | 2 |\n- next\n- then');
      expect([for (final e in body) e['type']], ['Table', 'TextBlock']);
      expect(body[1]['text'], '- next\n- then');
      expect(
        [for (final e in _drawn('| a |\n| - |\n| 1 |\n---\nafter')) e['type']],
        ['Table', 'TextBlock'],
      );
    });

    test('a backslash takes the character after it, so only an unescaped '
        'pipe separates cells', () {
      final [table] = _drawn(
        [
          '| a | b |',
          '| - | - |',
          r'| C:\\| next |',
          r'| x\|y | z\\ |',
        ].join('\n'),
      );
      expect(_cellTexts(table), [
        ['a', 'b'],
        [r'C:\\', 'next'],
        ['x|y', r'z\\'],
      ]);
    });

    test('a rule under a line ending in a pipe stays a rule, not a table', () {
      expect(
        [for (final e in _drawn('ls | grep x |\n---\nafter')) e['type']],
        ['TextBlock'],
      );
    });

    test('lines with pipes but no delimiter row stay prose', () {
      expect(_drawn('a | b\nc | d'), [containsPair('type', 'TextBlock')]);
    });
  });

  test('blank lines before and after a reply are dropped', () {
    expect(_drawn('hi\n'), [containsPair('text', 'hi')]);
    expect(_drawn('\n\nhi\n\n'), [containsPair('text', 'hi')]);
  });

  test(r'reads \r\n as a line break, so a fence and a heading still close', () {
    final body = _drawn('## Two ##\r\n```\r\ncode\r\n```\r\nafter');
    expect(
      [for (final e in body) e['type']],
      ['TextBlock', 'CodeBlock', 'TextBlock'],
    );
    expect(body[0]['text'], 'Two');
    expect(body[1]['codeSnippet'], 'code');
    expect(body[2]['text'], 'after');
    expect(_drawn('```\rcode\r```').single['codeSnippet'], 'code');
  });

  test('splitToFit refuses a fit that no single character meets', () {
    expect(() => splitToFit('xy', (_) => false), throwsArgumentError);
  });

  group('a long reply', () {
    test('cuts fenced code between lines into code blocks of the same '
        'language, blank lines kept, each message under the cap', () {
      final lines = [
        for (var i = 0; i < 200; i++) i % 7 == 0 ? '' : 'x = $i  # ${'y' * 40}',
      ];
      final messages = drawTeamsReply(
        '```py\n${lines.join('\n')}\n```',
        trajectory: trajectory,
        byteCap: 4000,
      );
      expect(messages.length, greaterThan(1));
      final code = [
        for (final m in messages) ...[
          for (final e in _body(m))
            if (e['type'] == 'CodeBlock') e,
        ],
      ];
      for (final m in messages) {
        expect(_bytes(m), lessThanOrEqualTo(4000));
      }
      expect({for (final c in code) c['language']}, {'Python'});
      expect(
        [for (final c in code) c['codeSnippet']].join('\n'),
        lines.join('\n'),
      );
    });

    test('cuts a table between rows, each piece with the header', () {
      final rows = [for (var i = 0; i < 120; i++) '| $i | ${'z' * 40} |'];
      final messages = drawTeamsReply(
        ['| n | text |', '| - | - |', ...rows].join('\n'),
        trajectory: trajectory,
        byteCap: 4000,
      );
      expect(messages.length, greaterThan(1));
      final tables = [
        for (final m in messages) ...[
          for (final e in _body(m))
            if (e['type'] == 'Table') _cellTexts(e),
        ],
      ];
      for (final t in tables) {
        expect(t.first, ['n', 'text']);
      }
      expect([for (final t in tables) ...t.skip(1)].length, rows.length);
      for (final m in messages) {
        expect(_bytes(m), lessThanOrEqualTo(4000));
      }
    });

    test('draws a table whose header alone is over the cap as its text, cut '
        'to fit, header included', () {
      final wide = 'h' * 5000;
      final source = '| $wide | b |\n| - | - |\n| 1 | 2 |';
      final messages = drawTeamsReply(
        source,
        trajectory: trajectory,
        byteCap: 4000,
      );
      final elements = [for (final m in messages) ..._body(m)];
      expect({for (final e in elements) e['type']}, {'TextBlock'});
      for (final m in messages) {
        expect(_bytes(m), lessThanOrEqualTo(4000));
      }
      expect(elements.map((e) => e['text']).join(), contains(wide));
    });

    test('a split table falls back to its rows as written, escapes and '
        'alignment kept', () {
      final rows = [for (var i = 0; i < 120; i++) '| $i | x\\|y ${'z' * 40} |'];
      final messages = drawTeamsReply(
        ['| n | text |', '| :- | --: |', ...rows].join('\n'),
        trajectory: trajectory,
        byteCap: 4000,
      );
      final fallbacks = [
        for (final m in messages) ...[
          for (final e in _body(m))
            if (e['type'] == 'Table')
              '${(e['fallback']! as Map<String, Object?>)['text']}', // cast-ok: built by this package.
        ],
      ];
      expect(fallbacks.length, greaterThan(1));
      for (final f in fallbacks) {
        expect(f, startsWith('| n | text |\n| :- | --: |\n'));
      }
      expect([for (final f in fallbacks) ...f.split('\n').skip(2)], rows);
    });

    test('a table with a row too wide for any message is drawn as its text, '
        'header and all', () {
      final source = '| n | text |\n| - | - |\n| 1 | ${'w' * 6000} |';
      final messages = drawTeamsReply(
        source,
        trajectory: trajectory,
        byteCap: 4000,
      );
      final elements = [for (final m in messages) ..._body(m)];
      expect({for (final e in elements) e['type']}, {'TextBlock'});
      expect(elements.first['text'], startsWith('| n | text |'));
      for (final m in messages) {
        expect(_bytes(m), lessThanOrEqualTo(4000));
      }
    });

    test('refuses a cap on messages below one, and a byte cap the card '
        'itself overfills', () {
      expect(
        () => drawTeamsReply('hi', trajectory: trajectory, maxMessages: 0),
        throwsArgumentError,
      );
      expect(
        () => drawTeamsReply('hi', trajectory: trajectory, byteCap: 100),
        throwsArgumentError,
      );
    });

    test('puts several small blocks in one message', () {
      final messages = drawTeamsReply(
        '# A\ntext\n```\ncode\n```',
        trajectory: trajectory,
      );
      expect(messages, hasLength(1));
      expect(_body(messages.single), hasLength(3));
    });
  });
}
