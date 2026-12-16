import 'package:flutter/material.dart';
import '../models/models.dart';
import '../services/app_update_service.dart';
import '../services/registry_service.dart';
import '../theme/chative_theme.dart';
import '../widgets/admin_clients_view.dart';
import '../widgets/client_form_dialog.dart';
import '../widgets/confirm_dialog.dart';
import '../widgets/profile_info_row.dart';

class AdminClientsScreen extends StatefulWidget {
  final String adminToken;
  final String adminUsername;
  final RegistryService registryService;

  const AdminClientsScreen({
    super.key,
    required this.adminToken,
    this.adminUsername = 'Techative Admin',
    required this.registryService,
  });

  @override
  State<AdminClientsScreen> createState() => _AdminClientsScreenState();
}

class _AdminClientsScreenState extends State<AdminClientsScreen> {
  List<ClientEntry> _clients = [];
  bool _loading = true;
  String? _error;
  bool _isSessionExpired = false;
  bool _allowingPop = false;
  String _versionLabel = 'CHATIVE';

  @override
  void initState() {
    super.initState();
    _loadVersion();
    _loadClients();
  }

  Future<void> _loadVersion() async {
    final label = await AppUpdateService.getVersionLabel();
    if (mounted) setState(() => _versionLabel = label);
  }

  Future<void> _loadClients() async {
    setState(() {
      _loading = true;
      _error = null;
      _isSessionExpired = false;
    });
    try {
      final list = await widget.registryService.listClients(widget.adminToken);
      if (mounted) setState(() => _clients = list);
    } on RegistryException catch (e) {
      if (!mounted) return;
      setState(() {
        _isSessionExpired = e.statusCode == 401;
        _error = _isSessionExpired
            ? 'Admin session expired. Please sign in again.'
            : e.message;
      });
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _confirmLogout() async {
    final confirmed = await showChativeConfirmDialog(
      context,
      title: 'Sign Out of Admin?',
      message:
          'You will be signed out of the Techative Admin Console (${widget.adminUsername}).',
      confirmLabel: 'Sign Out',
      isDestructive: true,
      icon: Icons.logout_rounded,
    );
    if (!confirmed || !mounted) return;
    _performLogout();
  }

  void _performLogout() {
    setState(() => _allowingPop = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) Navigator.of(context).pop();
    });
  }

  void _showAdminProfileDialog() {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: ChativeColors.bgCard,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: const BorderSide(color: ChativeColors.borderInput),
        ),
        title: Row(
          children: [
            CircleAvatar(
              radius: 20,
              backgroundColor: ChativeColors.accent,
              child: Text(
                widget.adminUsername.isNotEmpty
                    ? widget.adminUsername[0].toUpperCase()
                    : 'A',
                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.adminUsername,
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                    overflow: TextOverflow.ellipsis,
                  ),
                  const Text(
                    'Techative Registry Admin',
                    style: TextStyle(fontSize: 12, color: ChativeColors.accentLight),
                  ),
                ],
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const ProfileInfoRow(label: 'Role', value: 'Registry Administrator'),
            const ProfileInfoRow(label: 'Registry URL', value: RegistryService.baseUrl),
            ProfileInfoRow(label: 'Managed Clients', value: '${_clients.length}'),
            ProfileInfoRow(label: 'App Version', value: _versionLabel),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Close', style: TextStyle(color: ChativeColors.textSecondary)),
          ),
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(backgroundColor: ChativeColors.errorRed),
            onPressed: () {
              Navigator.of(ctx).pop();
              _confirmLogout();
            },
            icon: const Icon(Icons.logout_rounded, size: 16),
            label: const Text('Sign Out'),
          ),
        ],
      ),
    );
  }

  Future<void> _showClientDialog({ClientEntry? existing}) async {
    final saved = await showClientFormDialog(
      context,
      existing: existing,
      adminToken: widget.adminToken,
      registryService: widget.registryService,
    );
    if (saved != null) {
      await _loadClients();
    }
  }

  Future<void> _confirmDelete(ClientEntry client) async {
    final confirmed = await showChativeConfirmDialog(
      context,
      title: 'Delete Client?',
      message:
          'Remove "${client.name}" (${client.shortname}_*)? Users for this client will no longer be able to sign in.',
      confirmLabel: 'Delete',
      isDestructive: true,
      icon: Icons.delete_outline_rounded,
    );

    if (!confirmed) return;

    try {
      await widget.registryService.deleteClient(
        token: widget.adminToken,
        id: client.id,
      );
      await _loadClients();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString()), backgroundColor: ChativeColors.errorRed),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: _allowingPop,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && !_allowingPop) {
          _confirmLogout();
        }
      },
      child: Scaffold(
        appBar: AppBar(
          automaticallyImplyLeading: false,
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Techative Admin • Clients',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                overflow: TextOverflow.ellipsis,
              ),
              Text(
                widget.adminUsername,
                style: const TextStyle(fontSize: 11, color: ChativeColors.accentLight),
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
          actions: [
            IconButton(
              onPressed: _showAdminProfileDialog,
              icon: const Icon(Icons.account_circle_outlined),
              tooltip: 'Admin Profile',
            ),
            IconButton(
              onPressed: _loadClients,
              icon: const Icon(Icons.refresh),
              tooltip: 'Refresh',
            ),
            IconButton(
              onPressed: _confirmLogout,
              icon: const Icon(Icons.logout_rounded, color: ChativeColors.errorRed),
              tooltip: 'Sign Out',
            ),
          ],
        ),
        floatingActionButton: FloatingActionButton.extended(
          backgroundColor: ChativeColors.accent,
          foregroundColor: Colors.white,
          onPressed: () => _showClientDialog(),
          icon: const Icon(Icons.add),
          label: const Text('Add Client'),
        ),
        body: AdminClientsView(
          clients: _clients,
          loading: _loading,
          error: _error,
          isSessionExpired: _isSessionExpired,
          onRefresh: _loadClients,
          onSessionExpired: _performLogout,
          onAddClient: () => _showClientDialog(),
          onEditClient: (c) => _showClientDialog(existing: c),
          onDeleteClient: _confirmDelete,
        ),
      ),
    );
  }
}
