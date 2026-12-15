import 'package:flutter/material.dart';
import '../models/models.dart';
import '../services/registry_service.dart';
import '../theme/chative_theme.dart';

class AdminClientsScreen extends StatefulWidget {
  final String adminToken;
  final RegistryService registryService;

  const AdminClientsScreen({
    super.key,
    required this.adminToken,
    required this.registryService,
  });

  @override
  State<AdminClientsScreen> createState() => _AdminClientsScreenState();
}

class _AdminClientsScreenState extends State<AdminClientsScreen> {
  List<ClientEntry> _clients = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadClients();
  }

  Future<void> _loadClients() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final list = await widget.registryService.listClients(widget.adminToken);
      if (mounted) setState(() => _clients = list);
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _showClientDialog({ClientEntry? existing}) async {
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final shortCtrl = TextEditingController(text: existing?.shortname ?? '');
    final urlCtrl = TextEditingController(text: existing?.url ?? '');
    final formKey = GlobalKey<FormState>();
    bool saving = false;
    String? dialogError;

    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            return AlertDialog(
              backgroundColor: ChativeColors.bgSidebar,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: const BorderSide(color: ChativeColors.borderSubtle),
              ),
              title: Text(existing == null ? 'Add Client' : 'Edit Client'),
              content: Form(
                key: formKey,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (dialogError != null)
                        Container(
                          margin: const EdgeInsets.only(bottom: 12),
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: ChativeColors.errorRed.withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            dialogError!,
                            style: const TextStyle(color: ChativeColors.errorRed, fontSize: 12),
                          ),
                        ),
                      TextFormField(
                        controller: nameCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Client Name',
                          hintText: 'e.g. Pai International',
                        ),
                        validator: (v) =>
                            (v == null || v.trim().isEmpty) ? 'Enter client name' : null,
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: shortCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Shortname (prefix before _)',
                          hintText: 'e.g. pai',
                        ),
                        validator: (v) {
                          final clean = (v ?? '').trim().toLowerCase();
                          if (!RegExp(r'^[a-z0-9-]+$').hasMatch(clean)) {
                            return 'Lowercase letters, numbers, or hyphens only';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: urlCtrl,
                        keyboardType: TextInputType.url,
                        decoration: const InputDecoration(
                          labelText: 'Backend URL',
                          hintText: 'https://pai.example.com',
                        ),
                        validator: (v) {
                          final raw = (v ?? '').trim();
                          final uri = Uri.tryParse(raw);
                          if (uri == null ||
                              (uri.scheme != 'http' && uri.scheme != 'https') ||
                              uri.host.isEmpty) {
                            return 'Enter a valid http:// or https:// URL';
                          }
                          return null;
                        },
                      ),
                    ],
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: saving ? null : () => Navigator.of(ctx).pop(),
                  child: const Text('Cancel', style: TextStyle(color: ChativeColors.textSecondary)),
                ),
                ElevatedButton(
                  onPressed: saving
                      ? null
                      : () async {
                          if (!formKey.currentState!.validate()) return;
                          setDialogState(() {
                            saving = true;
                            dialogError = null;
                          });
                          try {
                            if (existing == null) {
                              await widget.registryService.addClient(
                                token: widget.adminToken,
                                name: nameCtrl.text,
                                shortname: shortCtrl.text,
                                url: urlCtrl.text,
                              );
                            } else {
                              await widget.registryService.updateClient(
                                token: widget.adminToken,
                                id: existing.id,
                                name: nameCtrl.text,
                                shortname: shortCtrl.text,
                                url: urlCtrl.text,
                              );
                            }
                            if (ctx.mounted) Navigator.of(ctx).pop();
                            await _loadClients();
                          } catch (e) {
                            setDialogState(() {
                              saving = false;
                              dialogError = e.toString();
                            });
                          }
                        },
                  child: Text(saving ? 'Saving...' : 'Save'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Future<void> _confirmDelete(ClientEntry client) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: ChativeColors.bgSidebar,
        title: const Text('Delete Client?'),
        content: Text(
          'Remove "${client.name}" (${client.shortname}_*)? Users for this client will no longer be able to sign in.',
          style: const TextStyle(color: ChativeColors.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel', style: TextStyle(color: ChativeColors.textSecondary)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: ChativeColors.errorRed),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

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
    return Scaffold(
      appBar: AppBar(
        title: const Text('Techative Admin • Clients'),
        actions: [
          IconButton(
            onPressed: _loadClients,
            icon: const Icon(Icons.refresh),
            tooltip: 'Refresh',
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
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: ChativeColors.accent))
          : _error != null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(_error!, style: const TextStyle(color: ChativeColors.errorRed)),
                        const SizedBox(height: 12),
                        ElevatedButton(onPressed: _loadClients, child: const Text('Retry')),
                      ],
                    ),
                  ),
                )
              : _clients.isEmpty
                  ? const Center(
                      child: Text(
                        'No clients added yet.\nTap "Add Client" to add your first SAP server.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: ChativeColors.textSecondary),
                      ),
                    )
                  : RefreshIndicator(
                      color: ChativeColors.accent,
                      onRefresh: _loadClients,
                      child: ListView.separated(
                        padding: const EdgeInsets.fromLTRB(16, 16, 16, 88),
                        itemCount: _clients.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 10),
                        itemBuilder: (_, idx) {
                          final c = _clients[idx];
                          return Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: ChativeColors.bgCard,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(color: ChativeColors.borderSubtle),
                            ),
                            child: Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                  decoration: BoxDecoration(
                                    color: ChativeColors.accentSubtle,
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(
                                      color: ChativeColors.accent.withValues(alpha: 0.4),
                                    ),
                                  ),
                                  child: Text(
                                    c.shortname.toUpperCase(),
                                    style: const TextStyle(
                                      color: ChativeColors.accent,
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
                                  onPressed: () => _showClientDialog(existing: c),
                                  icon: const Icon(Icons.edit_outlined, color: ChativeColors.textSecondary),
                                  tooltip: 'Edit',
                                ),
                                IconButton(
                                  onPressed: () => _confirmDelete(c),
                                  icon: const Icon(Icons.delete_outline, color: ChativeColors.errorRed),
                                  tooltip: 'Delete',
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                    ),
    );
  }
}
