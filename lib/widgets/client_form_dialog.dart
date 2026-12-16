import 'package:flutter/material.dart';
import '../models/models.dart';
import '../services/registry_service.dart';
import '../theme/chative_theme.dart';

/// Shows the Add / Edit Client dialog and returns the saved [ClientEntry] or null if cancelled.
Future<ClientEntry?> showClientFormDialog(
  BuildContext context, {
  ClientEntry? existing,
  required String adminToken,
  required RegistryService registryService,
}) {
  return showDialog<ClientEntry?>(
    context: context,
    barrierDismissible: false,
    builder: (_) => ClientFormDialog(
      existing: existing,
      adminToken: adminToken,
      registryService: registryService,
    ),
  );
}

class ClientFormDialog extends StatefulWidget {
  final ClientEntry? existing;
  final String adminToken;
  final RegistryService registryService;

  const ClientFormDialog({
    super.key,
    required this.existing,
    required this.adminToken,
    required this.registryService,
  });

  @override
  State<ClientFormDialog> createState() => _ClientFormDialogState();
}

class _ClientFormDialogState extends State<ClientFormDialog> {
  late final TextEditingController _nameCtrl;
  late final TextEditingController _shortCtrl;
  late final TextEditingController _urlCtrl;
  final _formKey = GlobalKey<FormState>();
  bool _saving = false;
  String? _dialogError;

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController(text: widget.existing?.name ?? '');
    _shortCtrl = TextEditingController(text: widget.existing?.shortname ?? '');
    _urlCtrl = TextEditingController(text: widget.existing?.url ?? '');
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _shortCtrl.dispose();
    _urlCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _saving = true;
      _dialogError = null;
    });
    try {
      final ClientEntry saved;
      if (widget.existing == null) {
        saved = await widget.registryService.addClient(
          token: widget.adminToken,
          name: _nameCtrl.text,
          shortname: _shortCtrl.text,
          url: _urlCtrl.text,
        );
      } else {
        saved = await widget.registryService.updateClient(
          token: widget.adminToken,
          id: widget.existing!.id,
          name: _nameCtrl.text,
          shortname: _shortCtrl.text,
          url: _urlCtrl.text,
        );
      }
      if (mounted) Navigator.of(context).pop(saved);
    } catch (e) {
      if (mounted) {
        setState(() {
          _saving = false;
          _dialogError = e.toString();
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isNew = widget.existing == null;
    return GestureDetector(
      onTap: () => FocusScope.of(context).unfocus(),
      child: AlertDialog(
        backgroundColor: ChativeColors.bgCard,
        surfaceTintColor: Colors.transparent,
        shadowColor: ChativeColors.accent.withValues(alpha: 0.35),
        elevation: 18,
        insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: const BorderSide(color: ChativeColors.badgeBorder),
        ),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: ChativeColors.badgeBg,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: ChativeColors.badgeBorder),
              ),
              child: Icon(
                isNew ? Icons.add_business_rounded : Icons.edit_note_rounded,
                color: ChativeColors.accentLight,
                size: 20,
              ),
            ),
            const SizedBox(width: 12),
            Text(
              isNew ? 'Create Client' : 'Edit Client',
              style: const TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w700,
                color: ChativeColors.textPrimary,
              ),
            ),
          ],
        ),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Form(
            key: _formKey,
            child: SingleChildScrollView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (_dialogError != null)
                    Container(
                      width: double.infinity,
                      margin: const EdgeInsets.only(bottom: 12),
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: ChativeColors.errorRed.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: ChativeColors.errorRed.withValues(alpha: 0.4),
                        ),
                      ),
                      child: Text(
                        _dialogError!,
                        style: const TextStyle(color: Color(0xFFFCA5A5), fontSize: 12),
                      ),
                    ),
                  TextFormField(
                    controller: _nameCtrl,
                    textInputAction: TextInputAction.next,
                    style: const TextStyle(color: ChativeColors.textPrimary),
                    decoration: const InputDecoration(
                      labelText: 'Client Name',
                      hintText: 'e.g. Pai International',
                    ),
                    validator: (v) =>
                        (v == null || v.trim().isEmpty) ? 'Enter client name' : null,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _shortCtrl,
                    textInputAction: TextInputAction.next,
                    style: const TextStyle(color: ChativeColors.textPrimary),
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
                    controller: _urlCtrl,
                    keyboardType: TextInputType.url,
                    textInputAction: TextInputAction.done,
                    onFieldSubmitted: (_) => _saving ? null : _save(),
                    style: const TextStyle(color: ChativeColors.textPrimary),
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
        ),
        actionsPadding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
        actions: [
          OutlinedButton(
            style: OutlinedButton.styleFrom(
              foregroundColor: ChativeColors.textSecondary,
              side: const BorderSide(color: ChativeColors.borderInput),
              backgroundColor: ChativeColors.bgInput,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            ),
            onPressed: _saving ? null : () => Navigator.of(context).pop(null),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: ChativeColors.accent,
              foregroundColor: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
            ),
            onPressed: _saving ? null : _save,
            child: Text(_saving ? 'Saving...' : (isNew ? 'Create' : 'Save')),
          ),
        ],
      ),
    );
  }
}
