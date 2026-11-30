import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setPreferredOrientations([
    DeviceOrientation.landscapeLeft,
    DeviceOrientation.landscapeRight,
  ]);
  runApp(const ChessCompanionApp());
}

class ChessCompanionApp extends StatelessWidget {
  const ChessCompanionApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Hypercheckmate',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(useMaterial3: true),
    home: const TurnScreen(),
  );
}

class GameRule {
  GameRule(Map<String, dynamic> json)
    : id = json['id'],
      name = json['name'],
      description = json['description'],
      duration = json['duration'],
      instant = json['is_instant'],
      permanent = json['permanent'],
      affected = json['affected_player'],
      target = json['random_target'],
      count = json['random_count'],
      resolvedDescription = json['resolved_description'],
      allowedRanks = (json['allowed_ranks'] as List?)?.cast<int>();
  final String id, name, description, affected;
  final int duration, count;
  final bool instant, permanent;
  final String? target;
  final String? resolvedDescription;
  final List<int>? allowedRanks;
}

class ActiveRule {
  ActiveRule(this.rule, this.targets, this.owner) : remaining = rule.duration;
  final GameRule rule;
  final List<String> targets;
  final String owner;
  int remaining;
}

List<String> generateTargets(GameRule rule, Random random) {
  if (rule.target == null) return [];
  final ranks = rule.allowedRanks ?? [1, 2, 3, 4, 5, 6, 7, 8];
  final choices = <String>[];
  if (rule.target == 'RR') {
    choices.addAll(ranks.map((rank) => '$rank'));
  } else {
    for (final file in 'ABCDEFGH'.split('')) {
      if (rule.target == 'RC') {
        choices.add(file);
      } else {
        for (final rank in ranks) {
          choices.add('$file$rank');
        }
      }
    }
  }
  choices.shuffle(random);
  return choices.take(rule.count).toList();
}

Set<String> excludedRuleIds(
  List<ActiveRule> active,
  List<ActiveRule> permanent,
  String? lastRule,
) => {
  ...active.map((r) => r.rule.id),
  ...permanent
      .where((r) => r.rule.id != 'bottomless_pit' && r.rule.id != 'evolution')
      .map((r) => r.rule.id),
  ?lastRule,
};

TextSpan targetDescriptionSpans(String template, List<String> targets) {
  final spans = <TextSpan>[];
  var offset = 0;
  for (final match in RegExp(r'\{(\d+)\}').allMatches(template)) {
    final index = int.parse(match.group(1)!);
    if (index >= targets.length) continue;
    spans.add(TextSpan(text: template.substring(offset, match.start)));
    spans.add(
      TextSpan(
        text: targets[index],
        style: const TextStyle(decoration: TextDecoration.underline),
      ),
    );
    offset = match.end;
  }
  spans.add(TextSpan(text: template.substring(offset)));
  return TextSpan(children: spans);
}

class TurnScreen extends StatefulWidget {
  const TurnScreen({super.key, this.rulesForTesting});
  final List<GameRule>? rulesForTesting;
  @override
  State<TurnScreen> createState() => _TurnScreenState();
}

class _TurnScreenState extends State<TurnScreen>
    with WidgetsBindingObserver, SingleTickerProviderStateMixin {
  bool _whiteTurn = true, _busy = false;
  int _moves = 0;
  String? _lastRule;
  List<GameRule> _catalog = [];
  final List<ActiveRule> _active = [], _permanent = [];
  final Random _random = Random();
  Timer? _timer;
  DateTime? _deadline;
  double _timeLeft = 1;
  String? _loadError;
  late final AnimationController _slide;
  bool _pendingHurry = false;

  @override
  void initState() {
    super.initState();
    _slide = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 350),
      animationBehavior: AnimationBehavior.preserve,
    );
    WidgetsBinding.instance.addObserver(this);
    if (widget.rulesForTesting == null) {
      _loadRules();
    } else {
      _catalog = widget.rulesForTesting!;
    }
  }

  Future<void> _loadRules() async {
    try {
      final json = jsonDecode(
        await rootBundle.loadString('hypercheckmate_rules.json'),
      ) as Map<String, dynamic>;
      final rules = (json['rules'] as List)
          .map((r) => GameRule(r as Map<String, dynamic>))
          .toList();
      if (mounted) setState(() => _catalog = rules);
    } catch (_) {
      if (mounted) {
        setState(() => _loadError = 'No se pudieron cargar las reglas.');
      }
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    _slide.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _deadline != null) _tick();
  }

  String get _player => _whiteTurn ? 'Blancas' : 'Negras';
  String _affected(GameRule rule, String chooser) {
    if (rule.affected == 'both') return 'Ambos jugadores';
    if (rule.affected == 'current') return chooser;
    return chooser == 'Blancas' ? 'Negras' : 'Blancas';
  }

  String _resolvedTemplate(ActiveRule active) => _describe(
    active.rule.resolvedDescription ?? active.rule.description,
    active.owner,
  );

  String _describe(String text, String chooser) => text.replaceAll(
    '{player_color}',
    chooser == 'Blancas' ? 'blanco' : 'negro',
  );

  Future<void> _notice(ActiveRule active) => showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (context) => AlertDialog(
      content: Text.rich(
        targetDescriptionSpans(_resolvedTemplate(active), active.targets),
        textAlign: TextAlign.center,
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Continuar'),
        ),
      ],
    ),
  );

  void _startTimer() {
    _timer?.cancel();
    _deadline = DateTime.now().add(const Duration(seconds: 5));
    _timeLeft = 1;
    _timer = Timer.periodic(const Duration(milliseconds: 50), (_) => _tick());
  }

  void _tick() {
    if (!mounted || _deadline == null) return;
    final left = _deadline!.difference(DateTime.now()).inMilliseconds;
    if (left <= 0) {
      _timer?.cancel();
      _deadline = null;
      setState(() => _timeLeft = 0);
      _advance();
    } else {
      setState(() => _timeLeft = (left / 5000).clamp(0, 1));
    }
  }

  Future<void> _message(String title, ActiveRule active) => showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (context) => AlertDialog(
      title: Text(title),
      content: SingleChildScrollView(
        child: Text.rich(
          targetDescriptionSpans(_resolvedTemplate(active), active.targets),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Continuar'),
        ),
      ],
    ),
  );

  Future<void> _advance() async {
    if (_busy || _catalog.isEmpty) return;
    _busy = true;
    _timer?.cancel();
    _deadline = null;
    final chooser = _player;
    final expired = <ActiveRule>[];
    for (final rule in _active) {
      rule.remaining--;
      if (rule.remaining == 0) expired.add(rule);
    }
    _active.removeWhere((r) => r.remaining == 0);
    _moves++;
    const expiryEffects = {
      'bomb_piece',
      'laser_beam',
      'icbm',
      'treasure_chest',
      'cannon',
      'time_traveler_gambit',
      'king_and_executioner',
      'mitosis',
      'summoning_ritual',
    };
    for (final rule in expired) {
      if (expiryEffects.contains(rule.rule.id)) {
        await _message('¡${rule.rule.name} terminó!', rule);
        if (!mounted) return;
      }
    }
    if (_moves % 3 == 0) {
      await _chooseRule(chooser);
      if (!mounted) return;
    }
    setState(() => _whiteTurn = !_whiteTurn);
    if (_whiteTurn) {
      _slide.reverse();
    } else {
      _slide.forward();
    }
    _busy = false;
    if (_pendingHurry) {
      _pendingHurry = false;
      setState(_startTimer);
    }
  }

  Future<void> _chooseRule(String chooser) async {
    final excluded = excludedRuleIds(_active, _permanent, _lastRule);
    final options = _catalog.where((r) => !excluded.contains(r.id)).toList()
      ..shuffle(_random);
    if (options.isEmpty) return;
    final chosen = await showDialog<GameRule>(
      context: context,
      barrierDismissible: false,
      builder: (context) => Dialog(
        backgroundColor: _whiteTurn
            ? const Color(0xFFF1EBF3)
            : const Color(0xFF29272F),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(26)),
        child: LayoutBuilder(
          builder: (context, constraints) => Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '$chooser: elige una regla',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 24,
                    color: _whiteTurn ? const Color(0xFF302C35) : Colors.white,
                  ),
                ),
                const SizedBox(height: 12),
                Flexible(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: options
                        .take(3)
                        .map(
                          (rule) => Expanded(
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 5,
                              ),
                              child: _ruleCard(
                                rule: rule,
                                chooser: chooser,
                                description: _describe(
                                  rule.description,
                                  chooser,
                                ),
                                selection: true,
                                onTap: () => Navigator.pop(context, rule),
                              ),
                            ),
                          ),
                        )
                        .toList(),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    if (chosen == null || !mounted) return;
    _lastRule = chosen.id;
    final active = ActiveRule(
      chosen,
      generateTargets(chosen, _random),
      chooser,
    );
    if (chosen.id == 'bottomless_pit' || chosen.id == 'black_hole') {
      final square = await _askSquare();
      if (!mounted) return;
      active.targets.add(square);
    }
    if (!chosen.instant) _active.add(active);
    if (chosen.permanent) _permanent.add(active);
    setState(() {});
    if (chosen.instant && chosen.target != null) {
      await _notice(active);
      if (!mounted) return;
    }
    if (chosen.id == 'hurry') _pendingHurry = true;
  }

  Future<String> _askSquare() async {
    String value = '';
    return (await showDialog<String>(
      context: context,
      barrierDismissible: false,
      builder: (context) => StatefulBuilder(
        builder: (context, update) => AlertDialog(
          title: const Text('Elige una casilla vacía'),
          content: TextField(
            autofocus: true,
            textCapitalization: TextCapitalization.characters,
            decoration: const InputDecoration(hintText: 'Ej. H4'),
            onChanged: (text) =>
                update(() => value = text.trim().toUpperCase()),
          ),
          actions: [
            TextButton(
              onPressed: RegExp(r'^[A-H][1-8]$').hasMatch(value)
                  ? () => Navigator.pop(context, value)
                  : null,
              child: const Text('Confirmar'),
            ),
          ],
        ),
      ),
    ))!;
  }

  Widget _ruleCard({
    required GameRule rule,
    required String chooser,
    required String description,
    required bool selection,
    List<String> targets = const [],
    int? remaining,
    VoidCallback? onTap,
  }) {
    final isWhite = _whiteTurn;
    final foreground = selection
        ? (isWhite ? const Color(0xFF5F4D84) : const Color(0xFFE3DAF4))
        : (isWhite ? const Color(0xFF22262B) : const Color(0xFFF5F2EA));
    final affected = _affected(rule, chooser);
    final icon = affected == 'Ambos jugadores'
        ? 'dot_black_white.png'
        : affected == 'Blancas'
        ? 'dot_white.png'
        : 'dot_black.png';
    final border = remaining == 1
        ? Colors.red
        : foreground.withValues(alpha: .45);
    final card = Container(
      decoration: BoxDecoration(
        color: isWhite
            ? Colors.black.withValues(alpha: selection ? .04 : .08)
            : Colors.white.withValues(alpha: .06),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: border, width: remaining == 1 ? 3 : 1.5),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final imageHeight = .8 * min(
            constraints.maxHeight / 2,
            max(0.0, constraints.maxHeight - 70),
          );
          return Stack(
            children: [
              Positioned(
                left: 8,
                right: 8,
                top: 26,
                bottom: imageHeight + 32,
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        rule.name,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: foreground,
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text.rich(
                        targetDescriptionSpans(description, targets),
                        textAlign: TextAlign.center,
                        style: TextStyle(color: foreground, fontSize: 13),
                      ),
                    ],
                  ),
                ),
              ),
              Positioned(
                left: 8,
                right: 8,
                bottom: 26,
                height: imageHeight,
                child: Image.asset(
                  'resources/assets/rule_images/${rule.id}.png',
                  fit: BoxFit.contain,
                  alignment: Alignment.bottomCenter,
                  errorBuilder: (context, error, stackTrace) => Image.asset(
                    'resources/assets/rule_images/default_image.png',
                    fit: BoxFit.contain,
                    alignment: Alignment.bottomCenter,
                  ),
                ),
              ),
              Positioned(
                top: 8,
                right: 8,
                child: Container(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: isWhite ? Colors.white : const Color(0xFFF5F2EA),
                      width: 2,
                    ),
                  ),
                  child: Image.asset(
                    'resources/assets/$icon',
                    width: 20,
                    height: 20,
                    semanticLabel: affected,
                  ),
                ),
              ),
              Positioned(
                bottom: 8,
                left: 8,
                child: rule.permanent
                    ? Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          border: Border.all(color: foreground),
                          borderRadius: BorderRadius.circular(5),
                        ),
                        child: Text(
                          'Permanente',
                          style: TextStyle(
                            color: foreground,
                            fontWeight: FontWeight.bold,
                            fontSize: 12,
                          ),
                        ),
                      )
                    : const SizedBox.shrink(),
              ),
              Positioned(
                bottom: 8,
                right: 8,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 7,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    border: Border.all(color: foreground),
                    borderRadius: BorderRadius.circular(5),
                  ),
                  child: Text(
                    rule.instant
                        ? 'Instantáneo'
                        : '${remaining ?? rule.duration}',
                    style: TextStyle(
                      color: foreground,
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
    if (onTap == null) return card;
    return OutlinedButton(
      onPressed: onTap,
      style: OutlinedButton.styleFrom(
        padding: EdgeInsets.zero,
        side: BorderSide.none,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
      child: card,
    );
  }

  @override
  Widget build(BuildContext context) {
    final background = _whiteTurn
        ? const Color(0xFFF5F2EA)
        : const Color(0xFF191C20);
    final foreground = _whiteTurn
        ? const Color(0xFF22262B)
        : const Color(0xFFF5F2EA);
    return Scaffold(
      bottomNavigationBar: _deadline == null
          ? null
          : LinearProgressIndicator(value: _timeLeft, color: Colors.red),
      body: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        color: background,
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Stack(
              children: [
                Align(
                  alignment: Alignment.topCenter,
                  child: Text(
                    'Turno de las $_player',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: foreground,
                      fontSize: 30,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                if (_loadError != null)
                  Center(
                    child: Text(
                      _loadError!,
                      style: TextStyle(color: foreground),
                    ),
                  ),
                if (_active.isNotEmpty)
                  Positioned(
                    left: 0,
                    right: 0,
                    top: 48,
                    bottom: 68,
                    child: Center(
                      child: ListView(
                        scrollDirection: Axis.horizontal,
                        shrinkWrap: true,
                        children: _active
                            .map(
                              (active) => SizedBox(
                                width: 240,
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 4,
                                  ),
                                  child: _ruleCard(
                                    rule: active.rule,
                                    chooser: active.owner,
                                    description: _resolvedTemplate(active),
                                    targets: active.targets,
                                    remaining: active.remaining,
                                    selection: false,
                                  ),
                                ),
                              ),
                            )
                            .toList(),
                      ),
                    ),
                  ),
                if (_permanent.isNotEmpty)
                  Positioned(
                    right: 0,
                    top: 0,
                    child: SizedBox(
                      width: 130,
                      height: 44,
                      child: ListView(
                        scrollDirection: Axis.horizontal,
                        children: _permanent
                            .map(
                              (rule) => Tooltip(
                                message: rule.rule.description,
                                child: Padding(
                                  padding: const EdgeInsets.all(4),
                                  child: Text(
                                    rule.rule.id == 'bottomless_pit'
                                        ? 'Pozo ${rule.targets.join(', ')}'
                                        : rule.rule.name,
                                    style: TextStyle(
                                      color: foreground,
                                      fontSize: 12,
                                    ),
                                  ),
                                ),
                              ),
                            )
                            .toList(),
                      ),
                    ),
                  ),
                AnimatedBuilder(
                  animation: _slide,
                  builder: (context, child) => Align(
                    alignment: Alignment(
                      -1 + 2 * Curves.easeInOut.transform(_slide.value),
                      1,
                    ),
                    child: child,
                  ),
                  child: FilledButton.icon(
                    onPressed: _catalog.isEmpty ? null : _advance,
                    style: FilledButton.styleFrom(
                      backgroundColor: foreground,
                      foregroundColor: background,
                      minimumSize: const Size(190, 56),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 24,
                        vertical: 16,
                      ),
                    ),
                    icon: const Icon(Icons.arrow_forward_rounded),
                    label: const Text('Siguiente turno'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
