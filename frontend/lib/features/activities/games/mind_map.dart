import 'package:material_ui/material_ui.dart';

import '../../../core/utils/json.dart';
import '../../../shared/ui/bs.dart';
import '../activity_kit.dart';

class _Node {
  _Node(Map<String, dynamic> n)
      : id = str(n['id']),
        label = str(n['label']),
        placeholder = truthy(n['isPlaceholder']),
        correct = str(n['correctValue']),
        parent = n['parentId'] == null || str(n['parentId']).isEmpty ? null : str(n['parentId']);

  final String id;
  final String label;
  final bool placeholder;
  final String correct;
  final String? parent;
  final controller = TextEditingController();

  String get value => controller.text;
  bool get ok => !placeholder || value.trim().toLowerCase() == correct.trim().toLowerCase();
}

/// `app-activity-mind-map`: a root idea, branches and leaves, some left blank.
class MindMapActivity extends ActivityWidget {
  const MindMapActivity({super.key, required super.activity, required super.onAnswered});

  @override
  State<MindMapActivity> createState() => _MindMapActivityState();
}

class _MindMapActivityState extends State<MindMapActivity> {
  List<_Node> _nodes = [];
  bool _submitted = false;
  bool _correct = false;

  @override
  void initState() {
    super.initState();
    _init();
  }

  @override
  void dispose() {
    for (final n in _nodes) {
      n.controller.dispose();
    }
    super.dispose();
  }

  void _init() {
    for (final n in _nodes) {
      n.controller.dispose();
    }
    _nodes = asMapList(widget.activity['nodes']).map(_Node.new).toList();
    _submitted = false;
    _correct = false;
  }

  List<_Node> get _roots => _nodes.where((n) => n.parent == null).toList();
  List<_Node> _branches(String rootId) => _nodes.where((n) => n.parent == rootId).toList();
  List<_Node> _leaves(String branchId) {
    final rootIds = _roots.map((r) => r.id).toSet();
    final branchIds = _nodes.where((n) => n.parent != null && rootIds.contains(n.parent)).map((n) => n.id).toSet();
    return branchIds.contains(branchId) ? _nodes.where((n) => n.parent == branchId).toList() : const [];
  }

  void _check() {
    if (_submitted) return;
    final ok = _nodes.every((n) => n.ok);
    setState(() {
      _correct = ok;
      _submitted = true;
    });
    widget.onAnswered({
      'isCorrect': ok,
      'answers': [for (final n in _nodes.where((n) => n.placeholder)) {'id': n.id, 'value': n.value}],
    });
  }

  @override
  Widget build(BuildContext context) {
    final a = widget.activity;
    final anyAnswered = _nodes.any((n) => n.placeholder && n.value.trim().isNotEmpty);

    return GlassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Align(alignment: Alignment.centerRight, child: ResetButton(onTap: () => setState(_init))),
          const SizedBox(height: 12),
          QuestionText(str(a['question'], 'Complete the mind map by filling in the missing details:'), size: 19, align: TextAlign.left),
          const SizedBox(height: 24),
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(color: Bs.light, borderRadius: BorderRadius.circular(16), border: Border.all(color: Bs.border)),
            child: Column(
              children: [
                for (final root in _roots) ...[
                  SizedBox(width: 280, child: _node(root, 'MAIN IDEA', Bs.primary, 'Type Central Topic...', bold: true)),
                  Container(width: 2, height: 40, color: const Color(0xFFCBD5E1)),
                  Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 48,
                    runSpacing: 24,
                    children: [
                      for (final b in _branches(root.id))
                        SizedBox(
                          width: 220,
                          child: Column(
                            children: [
                              _node(b, 'SUPPORTING POINT', Bs.info, 'Enter point...'),
                              if (_leaves(b.id).isNotEmpty) Container(width: 2, height: 24, color: const Color(0xFFCBD5E1)),
                              for (final l in _leaves(b.id))
                                Padding(padding: const EdgeInsets.only(bottom: 16), child: _node(l, 'DETAIL / EXAMPLE', Bs.secondary, 'Enter details...')),
                            ],
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 24),
                ],
              ],
            ),
          ),
          if (_submitted && !_correct && _nodes.isNotEmpty)
            FadeIn(
              child: Container(
                margin: const EdgeInsets.only(top: 24),
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(color: Bs.danger.withValues(alpha: 0.05), borderRadius: BorderRadius.circular(16)),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Row(children: [
                      Icon(Icons.cancel, color: Bs.danger, size: 16),
                      SizedBox(width: 8),
                      Text('Correct Map Key:', style: TextStyle(color: Bs.danger, fontWeight: FontWeight.w800, fontSize: 14.4)),
                    ]),
                    const SizedBox(height: 12),
                    for (final n in _nodes.where((n) => !n.ok))
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Text.rich(
                          TextSpan(children: [
                            const TextSpan(text: 'For Node '),
                            TextSpan(text: '"${n.label.isEmpty ? 'Blank' : n.label}"', style: const TextStyle(fontWeight: FontWeight.w800)),
                            const TextSpan(text: ': Correct: '),
                            TextSpan(text: n.correct, style: const TextStyle(color: Bs.success, fontWeight: FontWeight.w800)),
                            TextSpan(text: n.value.isNotEmpty ? ' (you typed: ${n.value})' : ' (left empty)'),
                          ]),
                          style: const TextStyle(color: Bs.muted, fontSize: 14.8, fontWeight: FontWeight.w600),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          const SizedBox(height: 24),
          if (!_submitted)
            GameButton(
              label: 'Check Map',
              gradient: const LinearGradient(colors: [Color(0xFF4F46E5), Color(0xFF3B82F6)]),
              padding: const EdgeInsets.symmetric(vertical: 16),
              expand: true,
              onTap: anyAnswered ? _check : null,
            ),
          if (_submitted && str(a['explanation']).isNotEmpty) ExplanationBox(str(a['explanation']), title: 'Mind Map Summary'),
        ],
      ),
    );
  }

  Widget _node(_Node n, String caption, Color color, String hint, {bool bold = false}) {
    final valid = _submitted && n.ok;
    final invalid = _submitted && !n.ok;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color, width: 2),
        boxShadow: const [BoxShadow(color: Color(0x0D000000), blurRadius: 6, offset: Offset(0, 4))],
      ),
      child: Column(
        children: [
          Text(caption, style: const TextStyle(color: Bs.muted, fontWeight: FontWeight.w800, fontSize: 10.4, letterSpacing: 0.5)),
          const SizedBox(height: 4),
          if (n.placeholder)
            TextField(
              controller: n.controller,
              enabled: !_submitted,
              textAlign: TextAlign.center,
              onChanged: (_) => setState(() {}),
              style: TextStyle(
                fontSize: 14.4,
                fontWeight: bold ? FontWeight.w800 : FontWeight.w600,
                color: valid ? const Color(0xFF10B981) : (invalid ? const Color(0xFFEF4444) : const Color(0xFF334155)),
              ),
              decoration: InputDecoration(
                isDense: true,
                hintText: hint,
                contentPadding: const EdgeInsets.all(4),
                enabledBorder: UnderlineInputBorder(borderSide: BorderSide(color: valid ? const Color(0xFF10B981) : (invalid ? const Color(0xFFEF4444) : Bs.border))),
                disabledBorder: UnderlineInputBorder(borderSide: BorderSide(color: valid ? const Color(0xFF10B981) : (invalid ? const Color(0xFFEF4444) : Bs.border))),
                focusedBorder: const UnderlineInputBorder(borderSide: BorderSide(color: Color(0xFF6366F1))),
              ),
            )
          else
            Text(n.label, textAlign: TextAlign.center, style: TextStyle(fontWeight: bold ? FontWeight.w800 : FontWeight.w600, color: Bs.dark, fontSize: bold ? 18 : 15)),
        ],
      ),
    );
  }
}
