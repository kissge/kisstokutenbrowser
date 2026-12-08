import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:wakelock_plus/wakelock_plus.dart';
import 'package:webview_flutter/webview_flutter.dart';

const tokutenUrl = 'https://tokuten.baton8.com/';
const searchUrlPrefix = 'https://www.google.com/search?q=';
const _memoKey = 'memo_words';
const _splitKey = 'split_ratio';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const App());
}

class App extends StatelessWidget {
  const App({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Tokuten Browser',
      theme: ThemeData(
        colorSchemeSeed: const Color(0xFFFF7738),
        useMaterial3: true,
      ),
      home: const HomePage(),
    );
  }
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  late final WebViewController _tokuten;
  late final WebViewController _search;
  final _input = TextEditingController();
  final _inputFocus = FocusNode();

  SharedPreferences? _prefs;
  List<String> _memos = [];
  double _ratio = 0.5; // 上側（Tokuten）が占める割合
  bool _hasSearched = false;
  DateTime? _lastBack;

  @override
  void initState() {
    super.initState();
    // クイズ中に画面が消えて接続が切れないようにする
    WakelockPlus.enable();

    _tokuten = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..loadRequest(Uri.parse(tokutenUrl));
    _search = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted);

    _loadPrefs();
  }

  Future<void> _loadPrefs() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      _prefs = prefs;
      _memos = prefs.getStringList(_memoKey) ?? [];
      _ratio = prefs.getDouble(_splitKey) ?? 0.5;
    });
  }

  @override
  void dispose() {
    WakelockPlus.disable();
    _input.dispose();
    _inputFocus.dispose();
    super.dispose();
  }

  void _submit() {
    final word = _input.text.trim();
    if (word.isEmpty) return;
    _addMemo(word);
    _runSearch(word);
    _input.clear();
  }

  void _addMemo(String word) {
    setState(() {
      _memos = [word, ..._memos.where((w) => w != word)];
    });
    _prefs?.setStringList(_memoKey, _memos);
  }

  void _removeMemo(String word) {
    setState(() => _memos = _memos.where((w) => w != word).toList());
    _prefs?.setStringList(_memoKey, _memos);
  }

  void _runSearch(String word) {
    _inputFocus.unfocus();
    setState(() => _hasSearched = true);
    _search.loadRequest(
      Uri.parse('$searchUrlPrefix${Uri.encodeQueryComponent(word)}'),
    );
  }

  Future<void> _confirmRemove(String word) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        content: Text('「$word」をメモから削除しますか？'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('キャンセル'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('削除'),
          ),
        ],
      ),
    );
    if (ok == true) _removeMemo(word);
  }

  /// 戻るボタン: 検索結果を戻れるなら戻る。そうでなければ2回押しで終了。
  Future<void> _onBack() async {
    if (_hasSearched && await _search.canGoBack()) {
      await _search.goBack();
      return;
    }
    final now = DateTime.now();
    if (_lastBack != null &&
        now.difference(_lastBack!) < const Duration(seconds: 2)) {
      await SystemNavigator.pop();
      return;
    }
    _lastBack = now;
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('もう一度押すと終了します'),
        duration: Duration(seconds: 2),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _onBack();
      },
      child: Scaffold(
        body: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final total = constraints.maxHeight;
              const handleHeight = 20.0;
              final topHeight = (total - handleHeight) * _ratio;
              return Column(
                children: [
                  SizedBox(
                    height: topHeight,
                    child: WebViewWidget(controller: _tokuten),
                  ),
                  _SplitHandle(
                    height: handleHeight,
                    onDrag: (dy) => setState(() {
                      _ratio = ((topHeight + dy) / (total - handleHeight))
                          .clamp(0.15, 0.85);
                    }),
                    onDragEnd: () => _prefs?.setDouble(_splitKey, _ratio),
                  ),
                  Expanded(child: _buildMemoPane()),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildMemoPane() {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 4, 8, 0),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _input,
                  focusNode: _inputFocus,
                  decoration: const InputDecoration(
                    hintText: '知らない単語をメモ',
                    isDense: true,
                    border: OutlineInputBorder(),
                  ),
                  textInputAction: TextInputAction.search,
                  onSubmitted: (_) => _submit(),
                ),
              ),
              IconButton.filled(
                icon: const Icon(Icons.search),
                onPressed: _submit,
              ),
            ],
          ),
        ),
        if (_memos.isNotEmpty)
          SizedBox(
            height: 44,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              itemCount: _memos.length,
              separatorBuilder: (_, __) => const SizedBox(width: 6),
              itemBuilder: (context, i) {
                final word = _memos[i];
                return GestureDetector(
                  onLongPress: () => _confirmRemove(word),
                  child: ActionChip(
                    label: Text(word),
                    onPressed: () => _runSearch(word),
                  ),
                );
              },
            ),
          ),
        Expanded(
          child: _hasSearched
              ? WebViewWidget(controller: _search)
              : const Center(
                  child: Text(
                    '単語を入力して検索すると、ここに結果が表示されます\n'
                    '（メモをタップで再検索、長押しで削除）',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.grey),
                  ),
                ),
        ),
      ],
    );
  }
}

class _SplitHandle extends StatelessWidget {
  const _SplitHandle({
    required this.height,
    required this.onDrag,
    required this.onDragEnd,
  });

  final double height;
  final void Function(double dy) onDrag;
  final VoidCallback onDragEnd;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onVerticalDragUpdate: (d) => onDrag(d.delta.dy),
      onVerticalDragEnd: (_) => onDragEnd(),
      child: Container(
        height: height,
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        alignment: Alignment.center,
        child: Container(
          width: 40,
          height: 4,
          decoration: BoxDecoration(
            color: Colors.grey,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
      ),
    );
  }
}
