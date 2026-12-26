// The dashboard of Platforms/Android/MiniApp/swift/Sources/Mini/Dashboard.swift in Flutter, element for element: the same cards, sizes, colours
// and words. Written as Flutter is meant to be: a lazy list, and only the chart listens to what moves.
import 'dart:ffi';
import 'dart:io';
import 'dart:math';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

const palette = [Color(0xFF0A84FF), Color(0xFF34C759), Color(0xFFF28C33), Color(0xFFBF66F2), Color(0xFFF25973)];
const dark = Color(0xFF1D1B20), grey = Color(0xFF5F5F64), panel = Color(0xFFE6E6EB);
const regions = ['us-east', 'eu-west', 'ap-south'];

final tick = ValueNotifier<int>(0);
int frames = 0;

/// Dart's Platform.environment is empty on iOS: the C library knows.
String? setting(String name) {
  final c = DynamicLibrary.process();
  final malloc = c.lookupFunction<Pointer<Uint8> Function(IntPtr), Pointer<Uint8> Function(int)>('malloc');
  final getenv = c.lookupFunction<Pointer<Uint8> Function(Pointer<Uint8>), Pointer<Uint8> Function(Pointer<Uint8>)>('getenv');
  final key = malloc(name.length + 1);
  for (var i = 0; i < name.length; i++) { key[i] = name.codeUnitAt(i); }
  key[name.length] = 0;
  final value = getenv(key);
  if (value == nullptr) return Platform.environment[name];
  final out = StringBuffer();
  for (var i = 0; value[i] != 0; i++) { out.writeCharCode(value[i]); }
  return out.toString();
}

Future<void> main() async {
  final page = setting('MC_SPEED') ?? 'dashboard', still = page == 'dashboardStill';
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  AutoScroll? scroll;
  Widget content = Dashboard(cards: still ? 300 : 60, full: page == 'dashboardFull');
  if (page == 'document') {
    final blocks = parseMarkdown(await rootBundle.loadString('assets/doc.md'));
    stdout.writeln('document blocks=${blocks.length} characters=${shownCharacters(blocks)}');
    await stdout.flush();
    scroll = AutoScroll();
    content = DocumentPage(blocks: blocks, controller: scroll.controller);
  }
  runApp(Directionality(
    textDirection: TextDirection.ltr,
    child: ColoredBox(color: const Color(0xFFFFFFFF), child: content),
  ));
  Ticker((elapsed) {
    frames++;
    if (scroll != null) {
      scroll.frame(elapsed);
    } else if (!still) {
      tick.value++;
    }
  }).start();
  measure();
}

class Dashboard extends StatelessWidget {
  const Dashboard({super.key, required this.cards, required this.full});
  final int cards;
  final bool full;
  @override
  Widget build(BuildContext context) => ListView.separated(
        padding: const EdgeInsets.all(16),
        itemCount: cards,
        separatorBuilder: (_, _) => const SizedBox(height: 12),
        itemBuilder: (_, i) => full ? ValueListenableBuilder(valueListenable: tick, builder: (_, t, _) => DashCard(index: i, now: t)) : DashCard(index: i),
      );
}

class Words extends StatelessWidget {
  const Words(this.text, this.size, this.color, {super.key, this.weight = FontWeight.w400, this.lines});
  final String text;
  final double size;
  final Color color;
  final FontWeight weight;
  final int? lines;
  @override
  Widget build(BuildContext context) => Text(text, maxLines: lines, style: TextStyle(fontFamily: 'CupertinoSystemText', fontSize: size, color: color, fontWeight: weight));
}

BoxDecoration box(Color color, double radius) => BoxDecoration(color: color, borderRadius: BorderRadius.circular(radius));

class DashCard extends StatefulWidget {
  const DashCard({super.key, required this.index, this.now});
  final int index;
  final int? now;
  @override
  State<DashCard> createState() => _DashCardState();
}

class _DashCardState extends State<DashCard> {
  bool starred = false;
  @override
  Widget build(BuildContext context) {
    final index = widget.index, now = widget.now, accent = palette[index % palette.length];
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: box(const Color(0xFFF2F2F7), 16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 12, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, spacing: 12, children: [
          Container(width: 44, height: 44, alignment: Alignment.center, decoration: box(accent, 12), child: Words('${index % 100}', 16, dark, weight: FontWeight.w600)),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 2, children: [
              Words('Service $index · region ${regions[index % 3]}', 17, dark, weight: FontWeight.w600, lines: 1),
              const Words('Latency, throughput and error budget for the last hour. Tap the star to pin this card to the top of your dashboard.', 13, grey),
            ]),
          ),
          GestureDetector(
            onTap: () => setState(() => starred = !starred),
            child: Container(width: 36, height: 36, alignment: Alignment.center, decoration: box(starred ? const Color(0xFFFFEDB3) : panel, 18), child: Words(starred ? '★' : '☆', 18, dark)),
          ),
        ]),
        Row(spacing: 8, children: [
          Tile('p50', '${12 + index % 9} ms', accent),
          Tile('p99', '${80 + index % 40} ms', accent),
          Tile('rps', '${1000 + index * 13 % 900}', accent),
          Tile('errors', '0.${index % 10}%', accent),
        ]),
        now != null ? Chart(index, now, accent) : ValueListenableBuilder(valueListenable: tick, builder: (_, t, _) => Chart(index, t, accent)),
        Row(spacing: 6, children: [
          for (final tag in ['prod', 'k8s', 'v${index % 7}.${index % 4}', index.isEven ? 'canary' : 'stable'])
            Container(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4), decoration: box(panel, 8), child: Words(tag, 12, grey, weight: FontWeight.w500, lines: 1)),
        ]),
        Bar('CPU', index * 37 % 100, accent),
        Bar('Memory', index * 53 % 100, accent),
      ]),
    );
  }
}

class Tile extends StatelessWidget {
  const Tile(this.label, this.value, this.accent, {super.key});
  final String label, value;
  final Color accent;
  @override
  Widget build(BuildContext context) => Expanded(
        child: Container(
          padding: const EdgeInsets.all(10),
          decoration: box(panel, 10),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 2, children: [
            Words(value, 16, dark, weight: FontWeight.w600, lines: 1),
            Words(label, 11, accent, weight: FontWeight.w500, lines: 1),
          ]),
        ),
      );
}

class Chart extends StatelessWidget {
  const Chart(this.index, this.t, this.accent, {super.key});
  final int index, t;
  final Color accent;
  @override
  Widget build(BuildContext context) => Container(
        height: 64,
        padding: const EdgeInsets.all(8),
        decoration: box(panel, 10),
        child: Row(crossAxisAlignment: CrossAxisAlignment.end, spacing: 3, children: [
          for (var i = 0; i < 24; i++)
            Expanded(child: Container(height: 6 + 42 * (0.5 + 0.5 * sin(t * 0.06 + i * 0.45 + index)), decoration: box(accent, 2))),
        ]),
      );
}

class Bar extends StatelessWidget {
  const Bar(this.label, this.percent, this.accent, {super.key});
  final String label;
  final int percent;
  final Color accent;
  @override
  Widget build(BuildContext context) => Row(crossAxisAlignment: CrossAxisAlignment.start, spacing: 10, children: [
        SizedBox(width: 64, child: Words(label, 12, grey, lines: 1)),
        Expanded(
          child: Container(
            height: 8,
            decoration: box(panel, 4),
            alignment: Alignment.centerLeft,
            child: FractionallySizedBox(widthFactor: percent / 100, heightFactor: 1, child: DecoratedBox(decoration: box(accent, 4))),
          ),
        ),
        SizedBox(width: 40, child: Words('$percent%', 12, grey, lines: 1)),
      ]);
}

// The document page of Platforms/Android/MiniApp/swift/Sources/Mini/MarkdownPage.swift: the same parsing rules, blocks, sizes and colours.

enum Kind { h1, h2, h3, text, bullet, quote, code, table }

class Block {
  const Block(this.kind, this.text, [this.rows = const []]);
  final Kind kind;
  final String text;
  final List<List<String>> rows;
}

List<Block> parseMarkdown(String s) {
  final out = <Block>[];
  List<String>? code;
  var table = <List<String>>[];
  for (final l in s.split('\n')) {
    if (l.startsWith('```')) {
      if (code != null) {
        out.add(Block(Kind.code, code.join('\n')));
        code = null;
      } else {
        code = [];
      }
      continue;
    }
    if (code != null) {
      code.add(l);
      continue;
    }
    if (l.startsWith('|')) {
      if (!l.startsWith('|-')) table.add([for (final c in l.split('|')) if (c.isNotEmpty) c.length < 2 ? '' : c.substring(1, c.length - 1)]);
      continue;
    }
    if (table.isNotEmpty) {
      out.add(Block(Kind.table, '', table));
      table = [];
    }
    if (l.isEmpty) continue;
    if (l.startsWith('### ')) {
      out.add(Block(Kind.h3, l.substring(4)));
    } else if (l.startsWith('## ')) {
      out.add(Block(Kind.h2, l.substring(3)));
    } else if (l.startsWith('# ')) {
      out.add(Block(Kind.h1, l.substring(2)));
    } else if (l.startsWith('- ')) {
      out.add(Block(Kind.bullet, l.substring(2)));
    } else if (l.startsWith('> ')) {
      out.add(Block(Kind.quote, l.substring(2)));
    } else {
      out.add(Block(Kind.text, l));
    }
  }
  return out;
}

const codeBack = Color(0xFFECE6F0), line = Color(0xFFCAC4D0), soft = Color(0xFF49454F), white = Color(0xFFFFFFFF);
const boldSpan = TextStyle(fontWeight: FontWeight.w700), italicSpan = TextStyle(fontStyle: FontStyle.italic);
const codeSpan = TextStyle(fontSize: 14, fontFamily: 'Menlo', backgroundColor: codeBack);
const linkSpan = TextStyle(color: Color(0xFF0B57D0), decoration: TextDecoration.underline);

/// The text of one paragraph with its bold, italic, code and link runs.
List<TextSpan> inline(String s) {
  final out = <TextSpan>[];
  var i = 0, plain = 0;
  while (i < s.length) {
    final c = s[i];
    TextStyle style;
    int a, b, next, e = -1;
    if (c == '*' && s.startsWith('**', i) && (e = s.indexOf('**', i + 2)) >= 0) {
      (style, a, b, next) = (boldSpan, i + 2, e, e + 2);
    } else if (c == '*' && (e = s.indexOf('*', i + 1)) >= 0) {
      (style, a, b, next) = (italicSpan, i + 1, e, e + 1);
    } else if (c == '`' && (e = s.indexOf('`', i + 1)) >= 0) {
      (style, a, b, next) = (codeSpan, i + 1, e, e + 1);
    } else if (c == '[' && (e = s.indexOf(']', i + 1)) >= 0 && s.indexOf(')', e) >= 0) {
      (style, a, b, next) = (linkSpan, i + 1, e, s.indexOf(')', e) + 1);
    } else {
      i++;
      continue;
    }
    if (plain < i) out.add(TextSpan(text: s.substring(plain, i)));
    out.add(TextSpan(text: s.substring(a, b), style: style));
    i = plain = next;
  }
  if (plain < s.length) out.add(TextSpan(text: s.substring(plain)));
  return out;
}

/// The characters the page shows, without the bullets. The four speed test apps must count the same.
int shownCharacters(List<Block> all) {
  var n = 0;
  for (final b in all) {
    switch (b.kind) {
      case Kind.h1 || Kind.h2 || Kind.h3 || Kind.code:
        n += b.text.length;
      case Kind.text || Kind.bullet || Kind.quote:
        for (final span in inline(b.text)) {
          n += span.text!.length;
        }
      case Kind.table:
        for (final cells in b.rows) {
          for (final c in cells) {
            n += c.length;
          }
        }
    }
  }
  return n;
}

class BlockView extends StatelessWidget {
  const BlockView(this.block, {super.key});
  final Block block;

  Widget rich(Color color) =>
      Text.rich(TextSpan(children: inline(block.text)), style: TextStyle(fontFamily: 'CupertinoSystemText', fontSize: 16, color: color));

  @override
  Widget build(BuildContext context) => switch (block.kind) {
        Kind.h1 => Words(block.text, 28, dark, weight: FontWeight.w700),
        Kind.h2 => Padding(padding: const EdgeInsets.only(top: 12), child: Words(block.text, 22, dark, weight: FontWeight.w700)),
        Kind.h3 => Padding(padding: const EdgeInsets.only(top: 4), child: Words(block.text, 18, dark, weight: FontWeight.w600)),
        Kind.text => rich(dark),
        Kind.bullet => Row(crossAxisAlignment: CrossAxisAlignment.start, spacing: 8, children: [const Words('•', 16, dark), Expanded(child: rich(dark))]),
        Kind.quote => Container(
            padding: const EdgeInsets.only(left: 12),
            decoration: const BoxDecoration(border: Border(left: BorderSide(color: line, width: 4))),
            child: rich(soft),
          ),
        Kind.code => ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: ColoredBox(
              color: codeBack,
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.all(12),
                child: Text(block.text, softWrap: false, style: const TextStyle(fontFamily: 'Menlo', fontSize: 13, color: dark)),
              ),
            ),
          ),
        Kind.table => Container(
            foregroundDecoration: BoxDecoration(border: Border.all(color: line, width: 1)),
            child: Column(children: [
              for (var r = 0; r < block.rows.length; r++)
                ColoredBox(
                  color: r.isEven ? const Color(0xFFF3EDF7) : white,
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    for (final c in block.rows[r])
                      Expanded(child: Padding(padding: const EdgeInsets.all(8), child: Words(c, 14, dark, weight: r == 0 ? FontWeight.w700 : FontWeight.w400))),
                  ]),
                ),
            ]),
          ),
      };
}

class DocumentPage extends StatelessWidget {
  const DocumentPage({super.key, required this.blocks, required this.controller});
  final List<Block> blocks;
  final ScrollController controller;
  @override
  Widget build(BuildContext context) => ListView.builder(
        controller: controller,
        padding: EdgeInsets.zero,
        itemCount: blocks.length,
        itemBuilder: (_, i) => Padding(padding: EdgeInsets.fromLTRB(16, i == 0 ? 0 : 10, 16, 0), child: BlockView(blocks[i])),
      );
}

/// The speed test's scroll, one step a frame: 360 points a second (6 a frame at 60), down to the end and back.
class AutoScroll {
  final controller = ScrollController();
  Duration? last;
  bool down = true;

  void frame(Duration now) {
    final step = last == null ? 0.0 : (now - last!).inMicroseconds * 360 / 1e6;
    last = now;
    if (!controller.hasClients) return;
    final at = controller.position;
    if (!at.hasContentDimensions) return;
    if (down ? at.pixels >= at.maxScrollExtent : at.pixels <= 0) down = !down;
    controller.jumpTo((at.pixels + (down ? step : -step)).clamp(0.0, at.maxScrollExtent));
  }
}

typedef _RusageC = Int32 Function(Int32, Pointer<Int64>);
typedef _Rusage = int Function(int, Pointer<Int64>);
final _getrusage = DynamicLibrary.process().lookupFunction<_RusageC, _Rusage>('getrusage');
final _malloc = DynamicLibrary.process().lookupFunction<Pointer<Int64> Function(IntPtr), Pointer<Int64> Function(int)>('malloc');
final _usage = _malloc(256);

/// The whole process, as the other apps count it: user and system time, each seconds (64 bit) and microseconds (32 bit).
double cpuSeconds() {
  _getrusage(0, _usage);
  return _usage[0] + _usage[2] + ((_usage[1] & 0xFFFFFFFF) + (_usage[3] & 0xFFFFFFFF)) / 1e6;
}

typedef _WorkC = Int32 Function(Int32, Int32, Pointer<Int64>);
typedef _Work = int Function(int, int, Pointer<Int64>);
final _procUsage = DynamicLibrary.process().lookupFunction<_WorkC, _Work>('proc_pid_rusage');
final _info = _malloc(512);

/// Cycles and instructions of the whole process, in millions: its milliseconds grow when the system slows the processor down, these don't.
(double, double) work() => _procUsage(pid, 4, _info) != 0 ? (0, 0) : (_info[32] / 1e6, _info[31] / 1e6);

/// 15 seconds to warm up, then 10 measured, and the line the other apps print.
Future<void> measure() async {
  for (final (name, seconds) in [('warmup', 15), ('measured', 10)]) {
    final before = work(), first = frames, cpu = cpuSeconds(), clock = Stopwatch()..start();
    await Future<void>.delayed(Duration(seconds: seconds));
    final used = cpuSeconds() - cpu, count = frames - first, percent = (used * 100 / (clock.elapsedMicroseconds / 1e6)).floor(), after = work();
    stdout.writeln('$name frames=$count cpums=${(used * 1000 / max(1, count)).toStringAsFixed(2)} percent=$percent'
        ' mcycles=${((after.$1 - before.$1) / max(1, count)).toStringAsFixed(2)} minstructions=${((after.$2 - before.$2) / max(1, count)).toStringAsFixed(2)}');
    await stdout.flush();
  }
}
