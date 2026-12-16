import 'package:flutter/material.dart';
import '../models/models.dart';
import '../theme/chative_theme.dart';

/// Reusable client registry list view for Admin mode (Add, Edit, Delete).
class AdminClientsView extends StatelessWidget {
  final List<ClientEntry> clients;
  final bool loading;
  final String? error;
  final bool isSessionExpired;
  final Future<void> Function() onRefresh;
  final VoidCallback onSessionExpired;
  final VoidCallback onAddClient;
  final ValueChanged<ClientEntry> onEditClient;
  final ValueChanged<ClientEntry> onDeleteClient;

  const AdminClientsView({
    super.key,
    required this.clients,
    required this.loading,
    required this.error,
    required this.isSessionExpired,
    required this.onRefresh,
    required this.onSessionExpired,
    required this.onAddClient,
    required this.onEditClient,
    required this.onDeleteClient,
  });

  @override
  Widget build(BuildContext context) {
    if (loading) {
      return const Center(
        child: CircularProgressIndicator(color: ChativeColors.accentLight),
      );
    }

    if (error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                error!,
                textAlign: TextAlign.center,
                style: const TextStyle(color: ChativeColors.errorRed),
              ),
              const SizedBox(height: 14),
              ElevatedButton(
                onPressed: isSessionExpired ? onSessionExpired : onRefresh,
                child: Text(isSessionExpired ? 'Back to Sign In' : 'Retry'),
              ),
            ],
          ),
        ),
      );
    }

    if (clients.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  color: ChativeColors.badgeBg,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: ChativeColors.badgeBorder),
                ),
                child: const Icon(
                  Icons.business_outlined,
                  color: ChativeColors.accentLight,
                  size: 28,
                ),
              ),
              const SizedBox(height: 14),
              const Text(
                'No clients added yet',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  color: ChativeColors.textPrimary,
                ),
              ),
              const SizedBox(height: 6),
              const Text(
                'Create your first SAP Business One client endpoint.',
                textAlign: TextAlign.center,
                style: TextStyle(color: ChativeColors.textSecondary, fontSize: 13),
              ),
              const SizedBox(height: 18),
              ElevatedButton.icon(
                onPressed: onAddClient,
                icon: const Icon(Icons.add),
                label: const Text('Create Client'),
              ),
            ],
          ),
        ),
      );
    }

    return RefreshIndicator(
      color: ChativeColors.accentLight,
      backgroundColor: ChativeColors.bgCard,
      onRefresh: onRefresh,
      child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 88),
        itemCount: clients.length,
        separatorBuilder: (_, _) => const SizedBox(height: 10),
        itemBuilder: (_, idx) {
          final c = clients[idx];
          return Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: ChativeColors.bgCard,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: ChativeColors.borderInput),
              boxShadow: ChativeColors.cardShadow,
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: ChativeColors.badgeBg,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: ChativeColors.badgeBorder),
                  ),
                  child: Text(
                    c.shortname.toUpperCase(),
                    style: const TextStyle(
                      color: ChativeColors.accentLight,
                      fontWeight: FontWeight.w700,
                      fontSize: 12,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        c.name,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 15,
                          color: ChativeColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        c.url,
                        style: const TextStyle(
                          fontSize: 12,
                          color: ChativeColors.textSecondary,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: () => onEditClient(c),
                  icon: const Icon(
                    Icons.edit_outlined,
                    color: ChativeColors.textSecondary,
                    size: 20,
                  ),
                  tooltip: 'Edit',
                ),
                IconButton(
                  onPressed: () => onDeleteClient(c),
                  icon: const Icon(
                    Icons.delete_outline,
                    color: ChativeColors.errorRed,
                    size: 20,
                  ),
                  tooltip: 'Delete',
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
