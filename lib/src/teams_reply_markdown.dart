/// A reply's markdown read as blocks, each drawn as the Adaptive Card
/// element Teams renders it with.
///
/// A card's TextBlock renders only bold, italic, lists and links; Teams
/// shows headings, fenced code, tables and block quotes in it as raw text.
/// So those four are taken out of the reply and drawn as elements of their
/// own, and everything else stays TextBlock markdown, as the model wrote it.
library;

import 'teams_reply.dart' show splitToFit;

/// One block of a reply, in the order the reply has them.
sealed class ReplyMarkdownBlock {
  const ReplyMarkdownBlock();

  /// The card element that draws this block.
  Map<String, Object?> get cardElement;

  /// This block cut into blocks of its own kind that each [fits], in order.
  /// Each piece is cut as [splitToFit] cuts text.
  List<ReplyMarkdownBlock> splitToFit(
    bool Function(ReplyMarkdownBlock piece) fits,
  );
}

/// Text TextBlock markdown renders: paragraphs, lists, bold, italic, links.
final class ProseBlock extends ReplyMarkdownBlock {
  const ProseBlock(this.text);

  final String text;

  @override
  Map<String, Object?> get cardElement => _textBlock(text);

  @override
  List<ReplyMarkdownBlock> splitToFit(
    bool Function(ReplyMarkdownBlock piece) fits,
  ) => [
    for (final part in _splitText(text, (s) => fits(ProseBlock(s))))
      ProseBlock(part),
  ];
}

/// A `#` heading, drawn larger and bold by its [level], 1 to 6.
final class HeadingBlock extends ReplyMarkdownBlock {
  const HeadingBlock(this.level, this.text);

  final int level;
  final String text;

  @override
  Map<String, Object?> get cardElement => {
    ..._textBlock(text),
    'weight': 'Bolder',
    'size': switch (level) {
      1 => 'Large',
      2 => 'Medium',
      _ => 'Default',
    },
  };

  @override
  List<ReplyMarkdownBlock> splitToFit(
    bool Function(ReplyMarkdownBlock piece) fits,
  ) => [
    for (final part in _splitText(text, (s) => fits(HeadingBlock(level, s))))
      HeadingBlock(level, part),
  ];
}

/// A fenced code block, drawn as Teams' CodeBlock. A client without
/// CodeBlock, which Teams mobile is, draws the fallback: the same code in
/// a monospace TextRun, which reads no markdown.
final class FencedCodeBlock extends ReplyMarkdownBlock {
  const FencedCodeBlock(this.code, this.language);

  final String code;
  final TeamsCodeLanguage language;

  @override
  Map<String, Object?> get cardElement => {
    'type': 'CodeBlock',
    'codeSnippet': code,
    'language': language.asSent,
    'fallback': {
      'type': 'RichTextBlock',
      'inlines': [
        {'type': 'TextRun', 'text': code, 'fontType': 'Monospace'},
      ],
    },
  };

  /// Cut between lines, blank ones kept, so the pieces joined with `\n`
  /// are the code again. A line too long alone is cut as [splitToFit]
  /// cuts text.
  @override
  List<ReplyMarkdownBlock> splitToFit(
    bool Function(ReplyMarkdownBlock piece) fits,
  ) {
    bool codeFits(String code) => fits(FencedCodeBlock(code, language));
    final runs = <String>[];
    String? run;
    for (final line in code.split('\n')) {
      final joined = run == null ? line : '$run\n$line';
      if (codeFits(joined)) {
        run = joined;
        continue;
      }
      if (run != null) runs.add(run);
      if (codeFits(line)) {
        run = line;
      } else {
        runs.addAll(_splitText(line, codeFits));
        run = null;
      }
    }
    if (run != null) runs.add(run);
    return [for (final run in runs) FencedCodeBlock(run, language)];
  }
}

/// A table, its [header] cells first, each row as many cells as the header.
/// Each cell is TextBlock markdown. A client without tables draws [source],
/// the table as the model wrote it.
final class TableBlock extends ReplyMarkdownBlock {
  const TableBlock(this.header, this.rows, this.source);

  final List<String> header;
  final List<List<String>> rows;
  final String source;

  @override
  Map<String, Object?> get cardElement => {
    'type': 'Table',
    'columns': [
      for (final _ in header) {'width': 1},
    ],
    'firstRowAsHeaders': true,
    'showGridLines': true,
    'rows': [
      for (final row in [header, ...rows])
        {
          'type': 'TableRow',
          'cells': [
            for (final cell in row)
              {
                'type': 'TableCell',
                'items': [_textBlock(cell)],
              },
          ],
        },
    ],
    'fallback': _textBlock(source),
  };

  /// Its rows across tables that each [fits], each table with the header.
  /// A row that fits under no header is drawn as prose, cut to fit, and a
  /// header that doesn't fit alone makes the whole table prose.
  @override
  List<ReplyMarkdownBlock> splitToFit(
    bool Function(ReplyMarkdownBlock piece) fits,
  ) {
    TableBlock of(List<List<String>> rows) =>
        TableBlock(header, rows, _tableSource(header, rows));
    if (!fits(of(const []))) return ProseBlock(source).splitToFit(fits);
    final pieces = <ReplyMarkdownBlock>[];
    var run = <List<String>>[];
    for (final row in rows) {
      if (fits(of([...run, row]))) {
        run = [...run, row];
        continue;
      }
      if (run.isNotEmpty) pieces.add(of(run));
      run = [];
      if (fits(of([row]))) {
        run = [row];
      } else {
        pieces.addAll(ProseBlock(_rowSource(row)).splitToFit(fits));
      }
    }
    if (run.isNotEmpty || pieces.isEmpty) pieces.add(of(run));
    return pieces;
  }
}

/// A `>` block quote, its [text] as TextBlock markdown in a shaded
/// container.
final class QuoteBlock extends ReplyMarkdownBlock {
  const QuoteBlock(this.text);

  final String text;

  @override
  Map<String, Object?> get cardElement => {
    'type': 'Container',
    'style': 'emphasis',
    'items': [_textBlock(text)],
  };

  @override
  List<ReplyMarkdownBlock> splitToFit(
    bool Function(ReplyMarkdownBlock piece) fits,
  ) => [
    for (final part in _splitText(text, (s) => fits(QuoteBlock(s))))
      QuoteBlock(part),
  ];
}

/// The languages Teams' CodeBlock highlights, as its docs spell them, and
/// [plainText] for any other. A fence's language names one by its usual
/// names; C++, C# and Visual Basic, whose sent spelling the docs leave
/// unclear, are drawn as plain text.
enum TeamsCodeLanguage {
  bash('Bash', ['bash', 'sh', 'shell', 'zsh', 'console']),
  c('C', ['c', 'h']),
  css('CSS', ['css']),
  dos('DOS', ['dos', 'bat', 'cmd', 'batch']),
  go('Go', ['go', 'golang']),
  graphQl('GraphQL', ['graphql', 'gql']),
  html('HTML', ['html', 'htm']),
  java('Java', ['java']),
  javaScript('JavaScript', ['javascript', 'js', 'jsx', 'mjs']),
  json('JSON', ['json', 'jsonc']),
  perl('Perl', ['perl', 'pl']),
  php('PHP', ['php']),
  powerShell('PowerShell', ['powershell', 'ps1', 'pwsh']),
  python('Python', ['python', 'py']),
  sql('SQL', ['sql']),
  typeScript('TypeScript', ['typescript', 'ts', 'tsx']),
  verilog('Verilog', ['verilog', 'v']),
  vhdl('VHDL', ['vhdl']),
  xml('XML', ['xml', 'svg']),
  plainText('PlainText', []);

  const TeamsCodeLanguage(this.asSent, this.fenceNames);

  /// As the card's `language` says it.
  final String asSent;

  /// The fence info words, lower case, that name this language.
  final List<String> fenceNames;

  /// The language a fence's info string names, or [plainText].
  static TeamsCodeLanguage ofFence(String info) {
    final word = info.trim().split(RegExp(r'\s+')).first.toLowerCase();
    for (final language in values) {
      if (language.fenceNames.contains(word)) return language;
    }
    return plainText;
  }
}

/// [text] read as blocks, in order, a `\r\n` read as `\n`. Fenced code,
/// `#` headings, tables with a delimiter row and `>` quotes are blocks of
/// their own; every run of
/// other lines is prose, kept as written less its blank first and last
/// lines. Text with nothing in it but blank lines is one prose block of it
/// as it is.
List<ReplyMarkdownBlock> replyMarkdownBlocks(String text) {
  final lines = text.replaceAll('\r\n', '\n').split('\n');
  final blocks = <ReplyMarkdownBlock>[];
  final prose = <String>[];
  void endProse() {
    final kept = _trimBlankLines(prose);
    if (kept.isNotEmpty) blocks.add(ProseBlock(kept.join('\n')));
    prose.clear();
  }

  var i = 0;
  while (i < lines.length) {
    final line = lines[i];
    if (_fenceOpening.firstMatch(line) case final open?) {
      endProse();
      final indent = open.group(1)!.length;
      final fence = open.group(2)!;
      final closing = RegExp(
        '^ {0,3}${RegExp.escape(fence[0])}{${fence.length},}[ \\t]*\$',
      );
      final code = <String>[];
      i++;
      while (i < lines.length && !closing.hasMatch(lines[i])) {
        code.add(_unindent(lines[i], indent));
        i++;
      }
      i++; // Past the closing fence, or the end when the fence never closed.
      blocks.add(
        FencedCodeBlock(
          code.join('\n'),
          TeamsCodeLanguage.ofFence(open.group(3)!),
        ),
      );
      continue;
    }
    if (_heading.firstMatch(line) case final heading?) {
      endProse();
      final title = (heading.group(2) ?? '').replaceFirst(_closingHashes, '');
      blocks.add(HeadingBlock(heading.group(1)!.length, title.trim()));
      i++;
      continue;
    }
    if (i + 1 < lines.length && _isTableStart(line, lines[i + 1])) {
      endProse();
      final header = _cells(line);
      final rows = <List<String>>[];
      final source = [line, lines[i + 1]];
      i += 2;
      // As GitHub's markdown reads it: a table runs to a blank line or the
      // start of another block, a row with no pipe included.
      while (i < lines.length &&
          lines[i].trim().isNotEmpty &&
          !_startsBlock(lines[i])) {
        rows.add(_fitRow(_cells(lines[i]), header.length));
        source.add(lines[i]);
        i++;
      }
      blocks.add(TableBlock(header, rows, source.join('\n')));
      continue;
    }
    if (_quote.hasMatch(line)) {
      endProse();
      final quoted = <String>[];
      while (i < lines.length && _quote.firstMatch(lines[i]) != null) {
        quoted.add(_quote.firstMatch(lines[i])!.group(1)!);
        i++;
      }
      blocks.add(QuoteBlock(_trimBlankLines(quoted).join('\n')));
      continue;
    }
    prose.add(line);
    i++;
  }
  endProse();
  return blocks.isEmpty ? [ProseBlock(text)] : blocks;
}

final _fenceOpening = RegExp(r'^( {0,3})(`{3,}(?=[^`]*$)|~{3,})(.*)$');
final _heading = RegExp(r'^ {0,3}(#{1,6})(?:[ \t]+(.*))?$');
final _closingHashes = RegExp(r'[ \t]+#+[ \t]*$');
final _quote = RegExp(r'^ {0,3}> ?(.*)$');
final _delimiterCell = RegExp(r'^:?-+:?$');

/// Whether [line] opens a fence, a heading or a quote, which end a table.
bool _startsBlock(String line) =>
    _fenceOpening.hasMatch(line) ||
    _heading.hasMatch(line) ||
    _quote.hasMatch(line);

/// Whether [line] is a table's header, which [next] is the delimiter row
/// of: as many cells, each dashes with an optional colon at either end.
bool _isTableStart(String line, String next) {
  if (!line.contains('|') || !next.contains('-')) return false;
  final delimiters = _cells(next);
  return delimiters.isNotEmpty &&
      delimiters.every(_delimiterCell.hasMatch) &&
      _cells(line).length == delimiters.length;
}

/// [line]'s cells: split at each `|` not escaped, less a leading and a
/// trailing one, each trimmed, `\|` read as `|`.
List<String> _cells(String line) {
  var body = line.trim();
  if (body.startsWith('|')) body = body.substring(1);
  if (body.endsWith('|') && !body.endsWith(r'\|')) {
    body = body.substring(0, body.length - 1);
  }
  return [
    for (final cell in body.split(RegExp(r'(?<!\\)\|')))
      cell.trim().replaceAll(r'\|', '|'),
  ];
}

/// [row] cut or padded with empty cells to [width] cells.
List<String> _fitRow(List<String> row, int width) => [
  for (var c = 0; c < width; c++) c < row.length ? row[c] : '',
];

String _rowSource(List<String> row) => '| ${row.join(' | ')} |';

String _tableSource(List<String> header, List<List<String>> rows) => [
  _rowSource(header),
  '|${[for (final _ in header) ' --- '].join('|')}|',
  for (final row in rows) _rowSource(row),
].join('\n');

/// [line] less up to [indent] leading spaces.
String _unindent(String line, int indent) =>
    line.replaceFirst(RegExp('^ {0,$indent}'), '');

/// [lines] less the blank ones at the start and the end.
List<String> _trimBlankLines(List<String> lines) {
  var start = 0, end = lines.length;
  while (start < end && lines[start].trim().isEmpty) {
    start++;
  }
  while (end > start && lines[end - 1].trim().isEmpty) {
    end--;
  }
  return lines.sublist(start, end);
}

// Inside a block, `splitToFit` names the block's own method, so the
// top-level one is reached through this.
List<String> _splitText(String text, bool Function(String) fits) =>
    splitToFit(text, fits);

Map<String, Object?> _textBlock(String text) => {
  'type': 'TextBlock',
  'text': text,
  'wrap': true,
};
