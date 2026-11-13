import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../theme/app_theme.dart';
import '../providers/auth_provider.dart';
import '../services/local_storage_service.dart';
import '../services/api_service.dart';

class WordsScreen extends StatefulWidget {
  const WordsScreen({super.key});

  @override
  State<WordsScreen> createState() => _WordsScreenState();
}

class _WordsScreenState extends State<WordsScreen> {
  final _controller = TextEditingController();
  List<Map<String, dynamic>> _words = [];
  bool _isLoading = false;
  int _wordLimit = 10;

  @override
  void initState() {
    super.initState();
    _loadWords();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _loadWords() async {
    setState(() => _isLoading = true);

    try {
      final api = context.read<ApiService>();
      final response = await api.getWords();

      if (response['success'] == true) {
        final auth = context.read<AuthProvider>();
        setState(() {
          _words = List<Map<String, dynamic>>.from(
            response['data']['words'] ?? [],
          );
          // Use limit from response, or calculate based on premium status
          _wordLimit = response['data']['limit'] ?? (auth.isPremium ? 30 : 10);
        });

        // Sync to local storage
        final localStorage = context.read<LocalStorageService>();
        await localStorage.setWords(
          _words.map((w) => w['word'] as String).toList(),
        );
      }
    } catch (e) {
      // Load from local storage
      final localStorage = context.read<LocalStorageService>();
      final localWords = localStorage.getWords();
      setState(() {
        _words = localWords.map((w) => {'word': w}).toList();
      });
    }

    setState(() => _isLoading = false);
  }

  Future<void> _addWord() async {
    final word = _controller.text.trim().toLowerCase();
    if (word.isEmpty || word.length < 2) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Слово должно быть минимум 2 символа')),
      );
      return;
    }

    if (_words.length >= _wordLimit) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Достигнут лимит ($_wordLimit слов)')),
      );
      return;
    }

    if (_words.any((w) => w['word'] == word)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Это слово уже есть в списке')),
      );
      return;
    }

    try {
      final api = context.read<ApiService>();
      await api.addWord(word);
      _controller.clear();
      await _loadWords();
    } catch (e) {
      // Add locally
      final localStorage = context.read<LocalStorageService>();
      await localStorage.addWord(word);
      _controller.clear();
      await _loadWords();
    }
  }

  Future<void> _deleteWord(String word) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Удалить слово?'),
        content: Text('Удалить "$word" из списка?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Отмена'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.error),
            child: const Text('Удалить'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    try {
      final api = context.read<ApiService>();
      await api.deleteWord(word);
      await _loadWords();
    } catch (e) {
      // Delete locally
      final localStorage = context.read<LocalStorageService>();
      await localStorage.removeWord(word);
      await _loadWords();
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'СЛОВА',
                  style: Theme.of(
                    context,
                  ).textTheme.displaySmall?.copyWith(letterSpacing: 4),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: Theme.of(context).cardTheme.color,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: _words.length >= _wordLimit
                          ? AppColors.warning
                          : Theme.of(context).dividerTheme.color ?? Colors.grey,
                    ),
                  ),
                  child: Text(
                    '${_words.length} / $_wordLimit',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: _words.length >= _wordLimit
                          ? AppColors.warning
                          : null,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              'Добавьте слова для отслеживания',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: Theme.of(context).textTheme.bodySmall?.color,
              ),
            ),
            const SizedBox(height: 24),

            // Add word form
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _controller,
                    decoration: const InputDecoration(
                      hintText: 'Новое слово...',
                      prefixIcon: Icon(Icons.add),
                    ),
                    textInputAction: TextInputAction.done,
                    onSubmitted: (_) => _addWord(),
                  ),
                ),
                const SizedBox(width: 12),
                ElevatedButton(
                  onPressed: _words.length >= _wordLimit ? null : _addWord,
                  style: ElevatedButton.styleFrom(
                    padding: const EdgeInsets.all(16),
                  ),
                  child: const Icon(Icons.add),
                ),
              ],
            ),
            const SizedBox(height: 24),

            // Words list
            Expanded(
              child: _isLoading
                  ? const Center(child: CircularProgressIndicator())
                  : _words.isEmpty
                  ? Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.edit_note_outlined,
                            size: 80,
                            color: Theme.of(context).dividerTheme.color,
                          ),
                          const SizedBox(height: 16),
                          Text(
                            'Список слов пуст',
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Добавьте слова, которые\nхотите отслеживать',
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.bodyMedium
                                ?.copyWith(
                                  color: Theme.of(
                                    context,
                                  ).textTheme.bodySmall?.color,
                                ),
                          ),
                        ],
                      ),
                    )
                  : ListView.builder(
                      itemCount: _words.length,
                      itemBuilder: (context, index) {
                        final wordData = _words[index];
                        final word = wordData['word'] ?? '';

                        return Card(
                          margin: const EdgeInsets.only(bottom: 8),
                          child: ListTile(
                            leading: Container(
                              width: 40,
                              height: 40,
                              decoration: BoxDecoration(
                                color: AppColors.accent.withOpacity(0.1),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: const Center(
                                child: Icon(
                                  Icons.block,
                                  color: AppColors.accent,
                                  size: 20,
                                ),
                              ),
                            ),
                            title: Text(
                              word,
                              style: const TextStyle(
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            subtitle: wordData['addedAt'] != null
                                ? Text(
                                    'Добавлено ${_formatDate(wordData['addedAt'])}',
                                    style: Theme.of(
                                      context,
                                    ).textTheme.bodySmall,
                                  )
                                : null,
                            trailing: IconButton(
                              icon: const Icon(Icons.delete_outline),
                              color: AppColors.error,
                              onPressed: () => _deleteWord(word),
                            ),
                          ),
                        );
                      },
                    ),
            ),

            // Premium hint
            if (!auth.isPremium && _words.length >= _wordLimit * 0.8)
              Card(
                color: AppColors.accent.withOpacity(0.1),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    children: [
                      const Icon(Icons.star, color: AppColors.warning),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'Premium позволяет добавить до 30 слов',
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  String _formatDate(String? dateStr) {
    if (dateStr == null) return '';
    try {
      final date = DateTime.parse(dateStr);
      return '${date.day}.${date.month}.${date.year}';
    } catch (e) {
      return '';
    }
  }
}
