import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../theme/app_theme.dart';
import '../providers/group_provider.dart';
import '../providers/auth_provider.dart';
import '../providers/penalty_provider.dart';
import '../widgets/presence_indicator.dart';

class GroupsScreen extends StatefulWidget {
  const GroupsScreen({super.key});

  @override
  State<GroupsScreen> createState() => _GroupsScreenState();
}

class _GroupsScreenState extends State<GroupsScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<GroupProvider>().loadGroups();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<GroupProvider>(
      builder: (context, groupProvider, child) {
        if (groupProvider.currentGroup != null) {
          return const _GroupDetailView();
        }
        return const _GroupsListView();
      },
    );
  }
}

class _GroupsListView extends StatelessWidget {
  const _GroupsListView();

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header
          Padding(
            padding: const EdgeInsets.all(20),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'ГРУППЫ',
                  style: Theme.of(
                    context,
                  ).textTheme.displaySmall?.copyWith(letterSpacing: 4),
                ),
                Row(
                  children: [
                    IconButton(
                      onPressed: () => _showJoinDialog(context),
                      icon: const Icon(Icons.person_add_outlined),
                      tooltip: 'Присоединиться',
                    ),
                    const SizedBox(width: 4),
                    ElevatedButton.icon(
                      onPressed: () => _showCreateDialog(context),
                      icon: const Icon(Icons.add, size: 20),
                      label: const Text('Создать'),
                    ),
                  ],
                ),
              ],
            ),
          ),

          // Groups list
          Expanded(
            child: Consumer<GroupProvider>(
              builder: (context, groupProvider, child) {
                if (groupProvider.isLoading) {
                  return const Center(child: CircularProgressIndicator());
                }

                if (groupProvider.groups.isEmpty) {
                  return Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.group_outlined,
                          size: 80,
                          color: Theme.of(context).dividerTheme.color,
                        ),
                        const SizedBox(height: 16),
                        Text(
                          'У вас пока нет групп',
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Создайте группу или присоединитесь\nпо коду приглашения',
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.bodyMedium
                              ?.copyWith(
                                color: Theme.of(
                                  context,
                                ).textTheme.bodySmall?.color,
                              ),
                        ),
                        const SizedBox(height: 24),
                        ElevatedButton.icon(
                          onPressed: () => _showCreateDialog(context),
                          icon: const Icon(Icons.add),
                          label: const Text('Создать группу'),
                        ),
                      ],
                    ),
                  );
                }

                return ListView.builder(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  itemCount: groupProvider.groups.length,
                  itemBuilder: (context, index) {
                    final group = groupProvider.groups[index];
                    return _GroupCard(group: group);
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  void _showCreateDialog(BuildContext context) {
    final nameController = TextEditingController();
    final descController = TextEditingController();

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Создать группу'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameController,
              decoration: const InputDecoration(
                labelText: 'Название',
                hintText: 'Например: Семья',
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: descController,
              decoration: const InputDecoration(
                labelText: 'Описание (необязательно)',
              ),
              maxLines: 2,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Отмена'),
          ),
          ElevatedButton(
            onPressed: () async {
              if (nameController.text.trim().isEmpty) return;

              final groupProvider = context.read<GroupProvider>();
              final success = await groupProvider.createGroup(
                nameController.text.trim(),
                description: descController.text.trim(),
              );

              if (context.mounted) {
                Navigator.pop(context);

                if (success) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Группа создана!')),
                  );
                } else {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        groupProvider.error ?? 'Ошибка создания группы',
                      ),
                      backgroundColor: AppColors.error,
                      duration: const Duration(seconds: 4),
                    ),
                  );
                }
              }
            },
            child: const Text('Создать'),
          ),
        ],
      ),
    );
  }

  void _showJoinDialog(BuildContext context) {
    final codeController = TextEditingController();

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Присоединиться'),
        content: TextField(
          controller: codeController,
          textCapitalization: TextCapitalization.characters,
          maxLength: 5,
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 24,
            letterSpacing: 8,
            fontWeight: FontWeight.bold,
          ),
          decoration: const InputDecoration(
            labelText: 'Код приглашения',
            hintText: 'XXXXX',
            counterText: '',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Отмена'),
          ),
          ElevatedButton(
            onPressed: () async {
              if (codeController.text.trim().length != 5) return;

              final groupId = await context.read<GroupProvider>().joinGroup(
                codeController.text.trim().toUpperCase(),
              );

              if (groupId != null && context.mounted) {
                Navigator.pop(context);
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Вы присоединились к группе!')),
                );
                // Автооткрыть группу
                await context.read<GroupProvider>().openGroup(groupId);
              } else if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      context.read<GroupProvider>().error ?? 'Ошибка',
                    ),
                    backgroundColor: AppColors.error,
                  ),
                );
              }
            },
            child: const Text('Присоединиться'),
          ),
        ],
      ),
    );
  }
}

class _GroupCard extends StatelessWidget {
  final Map<String, dynamic> group;

  const _GroupCard({required this.group});

  @override
  Widget build(BuildContext context) {
    final name = group['name'] ?? '';
    final code = group['inviteCode'] ?? '';
    final membersCount = (group['members'] as List?)?.length ?? 0;

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: InkWell(
        onTap: () {
          context.read<PenaltyProvider>().setActiveGroup(group['_id']);
          context.read<GroupProvider>().openGroup(group['_id']);
        },
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  color: AppColors.accent,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Center(
                  child: Text(
                    name.substring(0, 1).toUpperCase(),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(name, style: Theme.of(context).textTheme.titleLarge),
                    const SizedBox(height: 4),
                    Text(
                      '$membersCount участников • $code',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right),
            ],
          ),
        ),
      ),
    );
  }
}

class _GroupDetailView extends StatefulWidget {
  const _GroupDetailView();

  @override
  State<_GroupDetailView> createState() => _GroupDetailViewState();
}

class _GroupDetailViewState extends State<_GroupDetailView>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final _messageController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _tabController.addListener(_handleTabChange);
  }

  @override
  void dispose() {
    _tabController.removeListener(_handleTabChange);
    _tabController.dispose();
    _messageController.dispose();
    super.dispose();
  }

  void _handleTabChange() {
    if (_tabController.index == 2) {
      // Статистика
      context.read<GroupProvider>().loadGroupStats();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<GroupProvider>(
      builder: (context, groupProvider, child) {
        final group = groupProvider.currentGroup!;
        final name = group['name'] ?? 'Группа';
        final code = group['inviteCode'] ?? '';
        final auth = context.read<AuthProvider>();
        final ownerId =
            group['owner']?['_id']?.toString() ?? group['owner']?.toString();
        final isOwner = ownerId == auth.userId;

        return SafeArea(
          child: Column(
            children: [
              // Header
              Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    IconButton(
                      onPressed: () {
                        context.read<PenaltyProvider>().setActiveGroup(null);
                        groupProvider.closeGroup();
                      },
                      icon: const Icon(Icons.arrow_back),
                    ),
                    Expanded(
                      child: Column(
                        children: [
                          Text(
                            name,
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                          GestureDetector(
                            onTap: () {
                              Clipboard.setData(ClipboardData(text: code));
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text('Код скопирован!'),
                                ),
                              );
                            },
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  'Код: $code',
                                  style: TextStyle(
                                    color: AppColors.accent,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const SizedBox(width: 4),
                                const Icon(
                                  Icons.copy,
                                  size: 14,
                                  color: AppColors.accent,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    PopupMenuButton(
                      itemBuilder: (context) {
                        return [
                          if (isOwner)
                            const PopupMenuItem(
                              value: 'delete',
                              child: Row(
                                children: [
                                  Icon(Icons.delete, color: AppColors.error),
                                  SizedBox(width: 8),
                                  Text('Удалить группу'),
                                ],
                              ),
                            ),
                          if (!isOwner)
                            const PopupMenuItem(
                              value: 'leave',
                              child: Row(
                                children: [
                                  Icon(Icons.exit_to_app),
                                  SizedBox(width: 8),
                                  Text('Покинуть группу'),
                                ],
                              ),
                            ),
                        ];
                      },
                      onSelected: (value) async {
                        if (value == 'leave') {
                          final confirmed = await showDialog<bool>(
                            context: context,
                            builder: (context) => AlertDialog(
                              title: const Text('Покинуть группу?'),
                              content: const Text(
                                'Вы уверены, что хотите покинуть эту группу?',
                              ),
                              actions: [
                                TextButton(
                                  onPressed: () =>
                                      Navigator.pop(context, false),
                                  child: const Text('Отмена'),
                                ),
                                ElevatedButton(
                                  onPressed: () => Navigator.pop(context, true),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: AppColors.error,
                                  ),
                                  child: const Text('Покинуть'),
                                ),
                              ],
                            ),
                          );

                          if (confirmed == true && context.mounted) {
                            final success = await groupProvider.leaveGroup();
                            if (success && context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text('Вы покинули группу'),
                                ),
                              );
                            }
                          }
                        } else if (value == 'delete') {
                          final confirmed = await showDialog<bool>(
                            context: context,
                            builder: (context) => AlertDialog(
                              title: const Text('Удалить группу?'),
                              content: const Text(
                                'Вы уверены, что хотите удалить эту группу?\n\n'
                                'Все сообщения и данные группы будут удалены безвозвратно.',
                              ),
                              actions: [
                                TextButton(
                                  onPressed: () =>
                                      Navigator.pop(context, false),
                                  child: const Text('Отмена'),
                                ),
                                ElevatedButton(
                                  onPressed: () => Navigator.pop(context, true),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: AppColors.error,
                                  ),
                                  child: const Text('Удалить'),
                                ),
                              ],
                            ),
                          );

                          if (confirmed == true && context.mounted) {
                            final success = await groupProvider.deleteGroup();
                            if (success && context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(content: Text('Группа удалена')),
                              );
                            } else if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    groupProvider.error ?? 'Ошибка удаления',
                                  ),
                                  backgroundColor: AppColors.error,
                                ),
                              );
                            }
                          }
                        }
                      },
                    ),
                  ],
                ),
              ),

              // Tabs
              TabBar(
                controller: _tabController,
                tabs: const [
                  Tab(text: 'Чат'),
                  Tab(text: 'Участники'),
                  Tab(text: 'Статистика'),
                ],
                labelColor: AppColors.accent,
                indicatorColor: AppColors.accent,
              ),

              // Tab content
              Expanded(
                child: TabBarView(
                  controller: _tabController,
                  children: [
                    // Chat
                    _ChatTab(
                      messages: groupProvider.messages,
                      controller: _messageController,
                      isSending: groupProvider.isSendingMessage,
                      onSend: () async {
                        if (_messageController.text.trim().isEmpty ||
                            groupProvider.isSendingMessage)
                          return;
                        final text = _messageController.text.trim();
                        _messageController.clear();
                        await groupProvider.sendMessage(text);
                      },
                    ),
                    // Members
                    _MembersTab(
                      members: groupProvider.members,
                      stats: groupProvider.groupStats,
                    ),
                    // Stats
                    _GroupStatsTab(
                      stats: groupProvider.groupStats,
                      onRefresh: () => groupProvider.loadGroupStats(),
                      isLoading: groupProvider.isStatsLoading,
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _ChatTab extends StatelessWidget {
  final List<Map<String, dynamic>> messages;
  final TextEditingController controller;
  final bool isSending;
  final VoidCallback onSend;

  const _ChatTab({
    required this.messages,
    required this.controller,
    required this.isSending,
    required this.onSend,
  });

  @override
  Widget build(BuildContext context) {
    final auth = context.read<AuthProvider>();
    final currentUserId = auth.userId;

    return Column(
      children: [
        Expanded(
          child: messages.isEmpty
              ? const Center(child: Text('Нет сообщений'))
              : ListView.builder(
                  reverse: true,
                  padding: const EdgeInsets.all(16),
                  itemCount: messages.length,
                  itemBuilder: (context, index) {
                    final message = messages[messages.length - 1 - index];
                    final senderId =
                        message['sender']?['_id']?.toString() ??
                        message['sender']?['id']?.toString();
                    final isOwn = senderId == (currentUserId?.toString());
                    final isSystem =
                        message['type'] == 'system' ||
                        message['type'] == 'join' ||
                        message['type'] == 'leave';
                    final isPenalty = message['type'] == 'penalty';

                    if (isSystem) {
                      return Center(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          child: Text(
                            message['text'] ?? '',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ),
                      );
                    }

                    return _ChatMessage(
                      message: message,
                      isOwn: isOwn,
                      isPenalty: isPenalty,
                    );
                  },
                ),
        ),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            border: Border(
              top: BorderSide(
                color: Theme.of(context).dividerTheme.color ?? Colors.grey,
              ),
            ),
          ),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: controller,
                  decoration: const InputDecoration(
                    hintText: 'Сообщение...',
                    border: OutlineInputBorder(),
                  ),
                  onSubmitted: (_) => onSend(),
                ),
              ),
              const SizedBox(width: 12),
              IconButton.filled(
                onPressed: isSending ? null : onSend,
                icon: isSending
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          valueColor: AlwaysStoppedAnimation<Color>(
                            Colors.white,
                          ),
                        ),
                      )
                    : const Icon(Icons.send),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ChatMessage extends StatelessWidget {
  final Map<String, dynamic> message;
  final bool isOwn;
  final bool isPenalty;

  const _ChatMessage({
    required this.message,
    required this.isOwn,
    required this.isPenalty,
  });

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: isOwn ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 4),
        padding: const EdgeInsets.all(12),
        constraints: BoxConstraints(
          maxWidth: MediaQuery.of(context).size.width * 0.75,
        ),
        decoration: BoxDecoration(
          color: isPenalty
              ? AppColors.error.withOpacity(0.15)
              : isOwn
              ? AppColors.accent
              : Theme.of(context).cardTheme.color,
          borderRadius: BorderRadius.circular(16),
          border: isPenalty ? Border.all(color: AppColors.error, width: 1.5) : null,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (isPenalty)
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.warning_amber_rounded, color: AppColors.error, size: 16),
                  const SizedBox(width: 4),
                  Text(
                    'НАРУШЕНИЕ',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: AppColors.error,
                      fontSize: 10,
                      letterSpacing: 1,
                    ),
                  ),
                ],
              )
            else if (!isOwn)
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    message['sender']?['name'] ?? 'Unknown',
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                    ),
                  ),
                  const SizedBox(width: 4),
                  PresenceIndicator(
                    status: message['sender']?['status'] ?? 'offline',
                    size: 8,
                  ),
                ],
              ),
            if (isPenalty) const SizedBox(height: 4),
            Text(
              message['text'] ?? '',
              style: TextStyle(
                color: isPenalty ? AppColors.error : (isOwn ? Colors.white : null),
                fontWeight: isPenalty ? FontWeight.w500 : null,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              _formatTime(message['createdAt']),
              style: TextStyle(
                fontSize: 10,
                color: isOwn && !isPenalty
                    ? Colors.white70
                    : Theme.of(context).textTheme.bodySmall?.color,
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _formatTime(dynamic dateTime) {
    if (dateTime == null) return '';

    try {
      final date = dateTime is String
          ? DateTime.parse(dateTime)
          : dateTime as DateTime;
      final now = DateTime.now();
      final difference = now.difference(date);

      if (difference.inMinutes < 1) {
        return 'Только что';
      } else if (difference.inHours < 1) {
        return '${difference.inMinutes} мин назад';
      } else if (difference.inDays < 1) {
        return '${difference.inHours} ч назад';
      } else {
        return '${date.day}.${date.month}.${date.year} ${date.hour}:${date.minute.toString().padLeft(2, '0')}';
      }
    } catch (e) {
      return '';
    }
  }
}

class _MembersTab extends StatelessWidget {
  final List<Map<String, dynamic>> members;
  final List<Map<String, dynamic>> stats;

  const _MembersTab({required this.members, required this.stats});

  @override
  Widget build(BuildContext context) {
    if (members.isEmpty) {
      return const Center(child: Text('Нет участников'));
    }

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: members.length,
      itemBuilder: (context, index) {
        final member = members[index];
        final user = member['user'] ?? {};
        final role = member['role'] ?? 'member';

        final status = user['status'] ?? 'offline';
        
        return GestureDetector(
          onTap: () => _showMemberProfile(context, user, role),
          child: Card(
            margin: const EdgeInsets.only(bottom: 8),
            child: ListTile(
              leading: Stack(
                children: [
                  CircleAvatar(
                    backgroundColor: AppColors.accent,
                    child: Text(
                      (user['name'] ?? '?').substring(0, 1).toUpperCase(),
                      style: const TextStyle(color: Colors.white),
                    ),
                  ),
                  Positioned(
                    right: 0,
                    bottom: 0,
                    child: PresenceIndicator(status: status),
                  ),
                ],
              ),
              title: Text(user['name'] ?? 'Unknown'),
              subtitle: Text(_getRoleName(role)),
              trailing: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    '${user['totalDebt'] ?? 0} ₸',
                    style: const TextStyle(
                      color: AppColors.accent,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Открыть профиль',
                    style: Theme.of(context)
                        .textTheme
                        .bodySmall
                        ?.copyWith(color: Colors.grey[600]),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  String _getRoleName(String role) {
    switch (role) {
      case 'owner':
        return 'Владелец';
      case 'admin':
        return 'Админ';
      default:
        return 'Участник';
    }
  }

  void _showMemberProfile(
    BuildContext context,
    Map<String, dynamic> user,
    String role,
  ) {
    final userId = user['_id']?.toString() ?? user['id']?.toString();
    final stat = stats.firstWhere(
      (s) => s['userId']?.toString() == userId,
      orElse: () => {},
    );
    final topWords = List<Map<String, dynamic>>.from(stat['topWords'] ?? const []);
    final name = user['name'] ?? 'Unknown';
    final debt = user['totalDebt'] ?? stat['totalDebt'] ?? stat['totalAmount'] ?? 0;
    final violations = stat['totalCount'] ?? 0;
    final totalAmount = stat['totalAmount'] ?? 0;
    final avatarUrl = user['avatar'] as String?;
    final isPremium = (user['isPremium'] ?? stat['isPremium']) == true;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) {
        return DraggableScrollableSheet(
          expand: false,
          minChildSize: 0.5,
          initialChildSize: 0.7,
          maxChildSize: 0.9,
          builder: (context, scrollController) {
            return SingleChildScrollView(
              controller: scrollController,
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Stack(
                        children: [
                          CircleAvatar(
                            radius: 32,
                            backgroundColor: AppColors.accent.withOpacity(0.15),
                            backgroundImage:
                                avatarUrl != null && avatarUrl.isNotEmpty ? NetworkImage(avatarUrl) : null,
                            child: avatarUrl == null || avatarUrl.isEmpty
                                ? Text(
                                    name.substring(0, 1).toUpperCase(),
                                    style: const TextStyle(
                                      color: AppColors.accent,
                                      fontSize: 24,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  )
                                : null,
                          ),
                          Positioned(
                            right: 0,
                            bottom: 0,
                            child: PresenceIndicator(
                              status: user['status'] ?? 'offline',
                              size: 16,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              name,
                              style: Theme.of(context)
                                  .textTheme
                                  .titleLarge
                                  ?.copyWith(fontWeight: FontWeight.bold),
                            ),
                            const SizedBox(height: 4),
                            Row(
                              children: [
                                Container(
                                  padding:
                                      const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: AppColors.accent.withOpacity(0.12),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Text(
                                    _getRoleName(role),
                                    style: const TextStyle(
                                      color: AppColors.accent,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Container(
                                  padding:
                                      const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: _getStatusColor(user['status'] ?? 'offline').withOpacity(0.12),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Text(
                                    _getStatusText(user['status'] ?? 'offline'),
                                    style: TextStyle(
                                      color: _getStatusColor(user['status'] ?? 'offline'),
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  GridView.count(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    crossAxisCount: 2,
                    crossAxisSpacing: 12,
                    mainAxisSpacing: 12,
                    childAspectRatio: 1.8,
                    children: [
                      _ProfileStatCard(
                        label: 'Долг',
                        value: '$debt ₸',
                        icon: Icons.account_balance_wallet_outlined,
                        color: AppColors.accent,
                      ),
                      _ProfileStatCard(
                        label: 'Нарушений',
                        value: violations.toString(),
                        icon: Icons.warning_amber_rounded,
                        color: AppColors.error,
                      ),
                      _ProfileStatCard(
                        label: 'Сумма штрафов',
                        value: '$totalAmount ₸',
                        icon: Icons.payments_outlined,
                        color: AppColors.warning,
                      ),
                      _ProfileStatCard(
                        label: 'Подписка',
                        value: isPremium ? 'Premium' : 'Free',
                        icon: Icons.workspace_premium_outlined,
                        color: isPremium ? Colors.purple : Colors.grey,
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  Text(
                    'Популярные слова',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 8),
                  if (topWords.isEmpty)
                    Text(
                      'Нет данных',
                      style: Theme.of(context)
                          .textTheme
                          .bodySmall
                          ?.copyWith(color: Colors.grey[600]),
                    )
                  else
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: topWords.map((w) {
                        final word = _maskWord(w['_id'] ?? '');
                        final count = w['count'] ?? 0;
                        return Chip(
                          avatar: const Icon(Icons.star, size: 18, color: AppColors.accent),
                          label: Text('$word · $count'),
                          backgroundColor: AppColors.accent.withOpacity(0.08),
                          labelStyle: const TextStyle(
                            color: AppColors.accent,
                            fontWeight: FontWeight.w600,
                          ),
                        );
                      }).toList(),
                    ),
                  const SizedBox(height: 18),
                  Text(
                    'Друзья / статус',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Информация друзей пока недоступна. Статус: всегда онлайн 😉',
                    style: Theme.of(context)
                        .textTheme
                        .bodySmall
                        ?.copyWith(color: Colors.grey[600]),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  String _maskWord(String word) {
    if (word.length <= 2) return '*' * word.length;
    return word[0] + '*' * (word.length - 2) + word[word.length - 1];
  }

  String _getStatusText(String status) {
    switch (status) {
      case 'online':
        return 'Онлайн';
      case 'recording':
        return 'Запись';
      case 'offline':
      default:
        return 'Не в сети';
    }
  }

  Color _getStatusColor(String status) {
    switch (status) {
      case 'online':
      case 'recording':
        return const Color(0xFF4CAF50);
      case 'offline':
      default:
        return const Color(0xFF9E9E9E);
    }
  }
}

class _ProfileStatCard extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final Color color;

  const _ProfileStatCard({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: color.withOpacity(0.08),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: color),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: Theme.of(context)
                      .textTheme
                      .bodySmall
                      ?.copyWith(color: Colors.grey[700]),
                ),
                Text(
                  value,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: color,
                      ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _GroupStatsTab extends StatelessWidget {
  final List<Map<String, dynamic>> stats;
  final VoidCallback onRefresh;
  final bool isLoading;

  const _GroupStatsTab({
    required this.stats,
    required this.onRefresh,
    this.isLoading = false,
  });

  @override
  Widget build(BuildContext context) {
    if (isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    return RefreshIndicator(
      onRefresh: () async => onRefresh(),
      child: stats.isEmpty
          ? ListView(
              children: const [
                SizedBox(height: 120),
                Center(child: Text('Нет данных')),
              ],
            )
          : ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: stats.length,
              itemBuilder: (context, index) {
                final stat = stats[index];
                final topWords = List<Map<String, dynamic>>.from(
                  stat['topWords'] ?? const [],
                );

                return GestureDetector(
                  onTap: () => _showMemberProfile(context, stat, index + 1),
                  child: Card(
                    margin: const EdgeInsets.only(bottom: 12),
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                width: 40,
                                height: 40,
                                decoration: BoxDecoration(
                                  color: AppColors.accent.withOpacity(0.1),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Center(
                                  child: Text(
                                    '${index + 1}',
                                    style: const TextStyle(
                                      color: AppColors.accent,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 18,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      stat['name'] ?? 'Unknown',
                                      style: Theme.of(context).textTheme.titleMedium,
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      '${stat['totalCount'] ?? 0} нарушений · ${stat['totalAmount'] ?? 0} ₸',
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodySmall
                                          ?.copyWith(color: Colors.grey[600]),
                                    ),
                                  ],
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 10, vertical: 6),
                                decoration: BoxDecoration(
                                  color: AppColors.accent.withOpacity(0.1),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Row(
                                  children: [
                                    const Icon(Icons.star,
                                        color: AppColors.accent, size: 18),
                                    const SizedBox(width: 6),
                                    Text(
                                      '${stat['totalAmount'] ?? 0} ₸',
                                      style: const TextStyle(
                                        color: AppColors.accent,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          if (topWords.isNotEmpty) ...[
                            const SizedBox(height: 12),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: topWords.map((w) {
                                final word = _maskWord(w['_id'] ?? '');
                                final count = w['count'] ?? 0;
                                return Chip(
                                  backgroundColor: AppColors.accent.withOpacity(0.08),
                                  avatar: const Icon(Icons.star_rate_rounded,
                                      size: 18, color: AppColors.accent),
                                  label: Text(
                                    '$word · $count',
                                    style: const TextStyle(
                                      color: AppColors.accent,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                );
                              }).toList(),
                            ),
                          ] else ...[
                            const SizedBox(height: 8),
                            Text(
                              'Нет популярных слов',
                              style: Theme.of(context)
                                  .textTheme
                                  .bodySmall
                                  ?.copyWith(color: Colors.grey[600]),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
    );
  }

  String _maskWord(String word) {
    if (word.length <= 2) return '*' * word.length;
    return word[0] + '*' * (word.length - 2) + word[word.length - 1];
  }

  void _showMemberProfile(
    BuildContext context,
    Map<String, dynamic> stat,
    int rank,
  ) {
    final topWords = List<Map<String, dynamic>>.from(stat['topWords'] ?? const []);
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (context) {
        return Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: AppColors.accent.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Center(
                      child: Text(
                        '$rank',
                        style: const TextStyle(
                          color: AppColors.accent,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          stat['name'] ?? 'Unknown',
                          style: Theme.of(context)
                              .textTheme
                              .titleMedium
                              ?.copyWith(fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${stat['totalCount'] ?? 0} нарушений · ${stat['totalAmount'] ?? 0} ₸',
                          style: Theme.of(context)
                              .textTheme
                              .bodySmall
                              ?.copyWith(color: Colors.grey[600]),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Text(
                'Топ слова',
                style: Theme.of(context).textTheme.titleSmall,
              ),
              const SizedBox(height: 8),
              if (topWords.isEmpty)
                Text(
                  'Нет данных',
                  style: Theme.of(context)
                      .textTheme
                      .bodySmall
                      ?.copyWith(color: Colors.grey[600]),
                )
              else
                Column(
                  children: topWords.map((w) {
                    final word = _maskWord(w['_id'] ?? '');
                    final count = w['count'] ?? 0;
                    final amount = w['totalAmount'] ?? 0;
                    return ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.star, color: AppColors.accent),
                      title: Text(word),
                      subtitle: Text('$count раз'),
                      trailing: Text(
                        '$amount ₸',
                        style: const TextStyle(
                          color: AppColors.accent,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    );
                  }).toList(),
                ),
            ],
          ),
        );
      },
    );
  }
}
