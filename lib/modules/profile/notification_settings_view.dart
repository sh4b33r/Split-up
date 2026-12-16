import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../app/app_config.dart';
import '../../core/services/auth_service.dart';
import '../../core/utils/ui.dart';
import '../../core/widgets/motion.dart';
import '../../core/widgets/widgets.dart';
import '../../data/repositories/repositories.dart';

/// Which notifications reach the phone. The in-app inbox always gets them all.
class NotificationSettingsView extends StatelessWidget {
  const NotificationSettingsView({super.key});

  static const _kinds = [
    ('requests', Icons.request_quote_rounded, 'Payment requests', 'Someone splits an expense with you, or changes one'),
    ('payments', Icons.payments_rounded, 'Payments', 'Someone marks a share paid, or confirms yours'),
    ('reminders', Icons.alarm_rounded, 'Reminders', 'Before a due date, on it, and when overdue'),
    ('comments', Icons.chat_bubble_outline_rounded, 'Comments', 'Comments on bills you are part of'),
    ('summary', Icons.insights_rounded, 'Monthly summary', 'Last month in each room, on the 1st'),
  ];

  @override
  Widget build(BuildContext context) {
    final auth = Get.find<AuthService>();
    final repo = Get.find<NotificationRepo>();
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final pushReady = !AppConfig.useEmulator && !kIsWeb;
    return Scaffold(
      appBar: AppBar(title: const Text('Notifications')),
      body: SafeArea(
        child: Narrow(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
            children: [
              Text(
                'Choose what reaches your phone. Everything still appears in the bell inbox, and invites or '
                'changes to your rooms always come through.',
                style: theme.textTheme.bodyMedium?.copyWith(color: muted, height: 1.4),
              ).enter(context),
              const SizedBox(height: 12),
              Card(
                clipBehavior: Clip.antiAlias,
                child: Obx(() {
                  final p = auth.profile.value;
                  return Column(
                    children: [
                      for (final (i, k) in _kinds.indexed) ...[
                        if (i > 0) const Divider(indent: 72),
                        SwitchListTile(
                          secondary: CircleAvatar(
                            backgroundColor: theme.colorScheme.primaryContainer,
                            child: Icon(k.$2, color: theme.colorScheme.onPrimaryContainer, size: 20),
                          ),
                          title: Text(k.$3, style: const TextStyle(fontWeight: FontWeight.w700)),
                          subtitle: Text(k.$4),
                          value: p?.wants(k.$1) ?? true,
                          onChanged: (on) => Ui.attempt(() => repo.setPref(auth.uid, k.$1, on)),
                        ),
                      ],
                    ],
                  );
                }),
              ).enter(context, index: 1),
              const SizedBox(height: 14),
              Row(
                children: [
                  Icon(pushReady ? Icons.phone_android_rounded : Icons.info_outline_rounded, size: 16, color: muted),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      pushReady
                          ? 'To mute one room, open it, tap the people icon and turn off its notifications.'
                          : 'Phone notifications work in the Android and iPhone apps. Here you get the in-app banner '
                                'and the bell inbox.',
                      style: theme.textTheme.bodySmall?.copyWith(color: muted),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
