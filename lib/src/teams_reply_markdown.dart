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

/// A fenced code block, drawn as Teams' CodeBlock, which Teams desktop and
/// iOS both draw. A client without CodeBlock draws the fallback: the same
/// code in a monospace TextRun, which reads no markdown.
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
  /// are the code again. A line too long for a message alone is cut
  /// between characters, and shows as broken across blocks.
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

/// A table: its [header] row first, then [rows], each row's cells cut or
/// padded to the header's. Each cell is TextBlock markdown, and each row
/// keeps the line it was written as. A client without tables draws
/// [source], those lines as the model wrote them.
final class TableBlock extends ReplyMarkdownBlock {
  const TableBlock(this.header, this.delimiterLine, this.rows);

  final TableRowAsWritten header;

  /// The `| --- | :-: |` line under the header, as written.
  final String delimiterLine;

  final List<TableRowAsWritten> rows;

  /// The table as the model wrote it, line for line.
  String get source =>
      [header.line, delimiterLine, for (final row in rows) row.line].join('\n');

  @override
  Map<String, Object?> get cardElement => {
    'type': 'Table',
    'columns': [
      for (final _ in header.cells) {'width': 1},
    ],
    'firstRowAsHeaders': true,
    'showGridLines': true,
    'rows': [
      for (final row in [header, ...rows])
        {
          'type': 'TableRow',
          'cells': [
            for (final cell in row.cells)
              {
                'type': 'TableCell',
                'items': [_textBlock(cell)],
              },
          ],
        },
    ],
    'fallback': _textBlock(source),
  };

  /// Its rows across tables that each [fits], each with the header. A table
  /// that can't keep that shape, a header or one row too big for any
  /// message, is drawn as its [source] instead, cut as prose.
  @override
  List<ReplyMarkdownBlock> splitToFit(
    bool Function(ReplyMarkdownBlock piece) fits,
  ) {
    TableBlock of(List<TableRowAsWritten> rows) =>
        TableBlock(header, delimiterLine, rows);
    final asProse = ProseBlock(source);
    if (!fits(of(const []))) return asProse.splitToFit(fits);
    final pieces = <ReplyMarkdownBlock>[];
    var run = <TableRowAsWritten>[];
    for (final row in rows) {
      if (fits(of([...run, row]))) {
        run = [...run, row];
        continue;
      }
      if (!fits(of([row]))) return asProse.splitToFit(fits);
      pieces.add(of(run));
      run = [row];
    }
    pieces.add(of(run));
    return pieces;
  }
}

/// A table row: its [cells], and the [line] it was written as.
typedef TableRowAsWritten = ({List<String> cells, String line});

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
  final lines = text
      .replaceAll('\r\n', '\n')
      .replaceAll('\r', '\n')
      .split('\n');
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
      final header = (cells: _cells(line), line: line);
      final delimiterLine = lines[i + 1];
      final rows = <TableRowAsWritten>[];
      i += 2;
      // As GitHub's markdown reads it: a table runs to a blank line or the
      // start of another block, a row with no pipe included.
      while (i < lines.length &&
          lines[i].trim().isNotEmpty &&
          !_startsBlock(lines[i])) {
        rows.add((
          cells: _fitRow(_cells(lines[i]), header.cells.length),
          line: lines[i],
        ));
        i++;
      }
      blocks.add(TableBlock(header, delimiterLine, rows));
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
final _listItem = RegExp(r'^ {0,3}([-+*]|\d{1,9}[.)])([ \t]|$)');
final _thematicBreak = RegExp(r'^ {0,3}([-*_])([ \t]*\1){2,}[ \t]*$');

/// Whether [line] opens another block, which ends a table: a fence, a
/// heading, a quote, a list item or a horizontal rule.
bool _startsBlock(String line) =>
    _fenceOpening.hasMatch(line) ||
    _heading.hasMatch(line) ||
    _quote.hasMatch(line) ||
    _listItem.hasMatch(line) ||
    _thematicBreak.hasMatch(line);

/// Whether [line] is a table's header, which [next] is the delimiter row
/// of: as many cells, each dashes with an optional colon at either end.
bool _isTableStart(String line, String next) {
  // As GitHub's markdown reads it, the delimiter row has a pipe too, so a
  // `---` rule under a line ending in `|` is a rule, not a table.
  if (!line.contains('|') || !next.contains('|') || !next.contains('-')) {
    return false;
  }
  final delimiters = _cells(next);
  return delimiters.isNotEmpty &&
      delimiters.every(_delimiterCell.hasMatch) &&
      _cells(line).length == delimiters.length;
}

/// [line]'s cells: split at each `|` not escaped, less a leading and a
/// trailing one, each trimmed, `\|` read as `|`.
List<String> _cells(String line) {
  final body = line.trim();
  final cells = <String>[];
  final cell = StringBuffer();
  var endsAtPipe = false;
  var i = body.isNotEmpty && body.codeUnitAt(0) == _pipe ? 1 : 0;
  while (i < body.length) {
    final unit = body.codeUnitAt(i);
    // A backslash takes the character after it with it, so only a pipe
    // that no backslash took separates cells.
    if (unit == _backslash && i + 1 < body.length) {
      final next = body.codeUnitAt(i + 1);
      if (next == _pipe) {
        cell.writeCharCode(_pipe);
      } else {
        cell
          ..writeCharCode(unit)
          ..writeCharCode(next);
      }
      endsAtPipe = false;
      i += 2;
    } else if (unit == _pipe) {
      cells.add(cell.toString().trim());
      cell.clear();
      endsAtPipe = true;
      i++;
    } else {
      cell.writeCharCode(unit);
      endsAtPipe = false;
      i++;
    }
  }
  if (!endsAtPipe) cells.add(cell.toString().trim());
  return cells;
}

const _pipe = 0x7C, _backslash = 0x5C;

/// [row] cut or padded with empty cells to [width] cells.
List<String> _fitRow(List<String> row, int width) => [
  for (var c = 0; c < width; c++) c < row.length ? row[c] : '',
];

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
