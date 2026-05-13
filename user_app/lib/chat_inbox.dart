import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:user_app/main.dart';
import 'package:user_app/theme.dart';
import 'package:user_app/widgets/custom_app_bar.dart';
import 'package:user_app/widgets/custom_card.dart';
import 'chat_page.dart';

class ChatInboxPage extends StatefulWidget {
  const ChatInboxPage({super.key});

  @override
  State<ChatInboxPage> createState() => _ChatInboxPageState();
}

class _ChatInboxPageState extends State<ChatInboxPage> {
  List<Map<String, dynamic>> _chatList = [];
  bool _loading = true;

  RealtimeChannel? _channel;

  @override
  void initState() {
    super.initState();
    _loadChats();
    _setupRealtimeSubscription();
  }

  void _setupRealtimeSubscription() {
    _channel = supabase.channel('public:tbl_chat_inbox');
    _channel!
        .onPostgresChanges(
          event: PostgresChangeEvent.insert,
          schema: 'public',
          table: 'tbl_chat',
          callback: (payload) {
            if (mounted) _loadChats();
          },
        )
        .subscribe();
  }

  @override
  void dispose() {
    _channel?.unsubscribe();
    super.dispose();
  }

  Future<void> _loadChats() async {
    try {
      final userId = supabase.auth.currentUser!.id;

      final chatData = await supabase
          .from('tbl_chat')
          .select('sender_id, receiver_id, message, created_at, chat_read')
          .or('sender_id.eq.$userId,receiver_id.eq.$userId')
          .order('created_at', ascending: false);

      final Map<String, Map<String, dynamic>> recentChatsMap = {};

      for (var chat in chatData) {
        final String peerId = chat['sender_id'] == userId
            ? chat['receiver_id']
            : chat['sender_id'];

        if (!recentChatsMap.containsKey(peerId)) {
          recentChatsMap[peerId] = {
            'peer_id': peerId,
            'last_message': chat['message'],
            'created_at': chat['created_at'],
            'unread_count':
                (chat['chat_read'] == false && chat['receiver_id'] == userId)
                ? 1
                : 0,
          };
        } else {
          if (chat['chat_read'] == false && chat['receiver_id'] == userId) {
            recentChatsMap[peerId]!['unread_count'] =
                (recentChatsMap[peerId]!['unread_count'] as int) + 1;
          }
        }
      }

      final List<Map<String, dynamic>> chatList = [];
      for (var peerId in recentChatsMap.keys) {
        try {
          final userResponse = await supabase
              .from('tbl_user')
              .select('user_name, user_photo')
              .eq('id', peerId)
              .maybeSingle();

          if (userResponse != null) {
            chatList.add({
              'peer_id': peerId,
              'peer_name': userResponse['user_name'] ?? 'User',
              'peer_photo': userResponse['user_photo'],
              'last_message': recentChatsMap[peerId]!['last_message'],
              'created_at': recentChatsMap[peerId]!['created_at'],
              'unread_count': recentChatsMap[peerId]!['unread_count'],
            });
          }
        } catch (e) {
          debugPrint("Error fetching user for $peerId: $e");
        }
      }

      chatList.sort((a, b) => b['created_at'].compareTo(a['created_at']));

      if (mounted) {
        setState(() {
          _chatList = chatList;
          _loading = false;
        });
      }
    } catch (e) {
      debugPrint("Error loading chats: $e");
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  String _formatTime(String createdAt) {
    try {
      final dt = DateTime.parse(createdAt).toLocal();
      if (dt.day == DateTime.now().day &&
          dt.month == DateTime.now().month &&
          dt.year == DateTime.now().year) {
        return DateFormat('hh:mm a').format(dt);
      }
      return DateFormat('MMM dd').format(dt);
    } catch (e) {
      return '';
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: const CustomAppBar(title: 'Messages', showBackButton: false),
      body: _loading
          ? const Center(
              child: CircularProgressIndicator(color: AppTheme.primary),
            )
          : _chatList.isEmpty
          ? _buildEmptyState()
          : ListView.separated(
              padding: const EdgeInsets.symmetric(
                horizontal: AppTheme.padding,
                vertical: 16,
              ),
              itemCount: _chatList.length,
              separatorBuilder: (context, index) => const SizedBox(height: 12),
              itemBuilder: (context, index) {
                final chat = _chatList[index];
                final hasUnread = (chat['unread_count'] as int) > 0;

                return CustomCard(
                  padding: const EdgeInsets.all(4),
                  child: ListTile(
                    leading: CircleAvatar(
                      radius: 24,
                      backgroundColor: AppTheme.primary.withOpacity(0.1),
                      backgroundImage:
                          chat['peer_photo'] != null &&
                              chat['peer_photo'].toString().isNotEmpty
                          ? NetworkImage(chat['peer_photo'])
                          : null,
                      child:
                          chat['peer_photo'] == null ||
                              chat['peer_photo'].toString().isEmpty
                          ? Text(
                              (chat['peer_name'] ?? 'U')[0].toUpperCase(),
                              style: const TextStyle(
                                color: AppTheme.primary,
                                fontWeight: FontWeight.bold,
                                fontSize: 18,
                              ),
                            )
                          : null,
                    ),
                    title: Row(
                      children: [
                        Expanded(
                          child: Text(
                            chat['peer_name'] ?? 'User',
                            style: Theme.of(context).textTheme.titleMedium
                                ?.copyWith(
                                  fontWeight: hasUnread
                                      ? FontWeight.bold
                                      : FontWeight.normal,
                                ),
                          ),
                        ),
                        if (hasUnread)
                          Container(
                            padding: const EdgeInsets.all(6),
                            decoration: const BoxDecoration(
                              color: AppTheme.primary,
                              shape: BoxShape.circle,
                            ),
                            child: Text(
                              chat['unread_count'].toString(),
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 10,
                              ),
                            ),
                          ),
                      ],
                    ),
                    subtitle: Text(
                      chat['last_message'] ?? '',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: hasUnread
                            ? AppTheme.textPrimary
                            : AppTheme.textSecondary,
                        fontWeight: hasUnread
                            ? FontWeight.w500
                            : FontWeight.normal,
                      ),
                    ),
                    trailing: Text(
                      _formatTime(chat['created_at']),
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: hasUnread
                            ? AppTheme.primary
                            : AppTheme.textSecondary,
                        fontWeight: hasUnread
                            ? FontWeight.bold
                            : FontWeight.w500,
                      ),
                    ),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 4,
                    ),
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => ChatPage(peerId: chat['peer_id']),
                        ),
                      ).then((_) => _loadChats());
                    },
                  ),
                );
              },
            ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: AppTheme.primary.withOpacity(0.05),
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.forum_outlined,
              size: 64,
              color: AppTheme.primary.withOpacity(0.5),
            ),
          ),
          const SizedBox(height: 24),
          Text(
            "No messages yet",
            style: Theme.of(context).textTheme.headlineMedium,
          ),
          const SizedBox(height: 8),
          Text(
            "When you contact sellers, your messages will appear here",
            textAlign: TextAlign.center,
            style: Theme.of(
              context,
            ).textTheme.bodyMedium?.copyWith(color: AppTheme.textSecondary),
          ),
          const SizedBox(height: 48),
        ],
      ),
    );
  }
}
