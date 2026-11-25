import 'package:flutter/material.dart';
import 'package:mhdcooperation/core/values/app_colors.dart';
import 'package:mhdcooperation/data/services/api_client.dart';

class _DeletionRequest {
  final String id;
  final String email;
  final String? userName;
  final String reason;
  final bool verified;
  final String source;
  final String status;
  final DateTime? createdAt;
  final String? handledByName;

  _DeletionRequest.fromJson(Map<String, dynamic> json)
      : id = json['id']?.toString() ?? '',
        email = json['email']?.toString() ?? '',
        userName = json['userName']?.toString(),
        reason = json['reason']?.toString() ?? '',
        verified = json['verified'] == true,
        source = json['source']?.toString() ?? 'web',
        status = json['status']?.toString() ?? 'pending',
        createdAt = DateTime.tryParse(json['createdAt']?.toString() ?? '')?.toLocal(),
        handledByName = json['handledByName']?.toString();
}

String _two(int n) => n.toString().padLeft(2, '0');

/// Demandes de suppression de compte : même liste et mêmes actions que la page
/// web /admin/suppressions, via l'API (qui vérifie le rôle et inscrit chaque
/// action au journal d'audit).
class AdminDeletionsView extends StatefulWidget {
  const AdminDeletionsView({super.key});

  @override
  State<AdminDeletionsView> createState() => _AdminDeletionsViewState();
}

class _AdminDeletionsViewState extends State<AdminDeletionsView> {
  List<_DeletionRequest>? _requests;
  String? _error;
  String? _busyId;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final res = await ApiClient().get('/api/admin/suppressions');
      final list = (res['requests'] as List<dynamic>)
          .map((e) => _DeletionRequest.fromJson(e as Map<String, dynamic>))
          .toList();
      if (!mounted) return;
      setState(() {
        _requests = list;
        _error = null;
      });
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) setState(() => _error = 'Impossible de charger les demandes.');
    }
  }

  Future<void> _setStatus(_DeletionRequest request, String status) async {
    setState(() => _busyId = request.id);
    try {
      await ApiClient().patch('/api/admin/suppressions/${request.id}', {'status': status});
      await _load();
    } on ApiException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Une erreur est survenue.')),
        );
      }
    } finally {
      if (mounted) setState(() => _busyId = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Demandes de suppression'),
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
      ),
      body: RefreshIndicator(onRefresh: _load, child: _body()),
    );
  }

  Widget _body() {
    if (_error != null) {
      return ListView(children: [
        Padding(padding: const EdgeInsets.all(24), child: Text(_error!, textAlign: TextAlign.center)),
      ]);
    }
    final requests = _requests;
    if (requests == null) return const Center(child: CircularProgressIndicator());
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppColors.primary.withAlpha(15),
            borderRadius: BorderRadius.circular(12),
          ),
          child: const Text(
            "À traiter sous 30 jours. « À vérifier par email » : écrivez à l'adresse indiquée et "
            "attendez la confirmation avant de supprimer. Supprimez ensuite l'utilisateur dans "
            'Firebase, son profil, ses dossiers et ses pièces ; conservez les transactions. '
            'Puis marquez la demande comme traitée.',
            style: TextStyle(fontSize: 12, height: 1.4),
          ),
        ),
        const SizedBox(height: 12),
        if (requests.isEmpty)
          const Padding(
            padding: EdgeInsets.all(24),
            child: Text('Aucune demande.', textAlign: TextAlign.center),
          )
        else
          for (final r in requests) _card(r),
      ],
    );
  }

  Widget _card(_DeletionRequest r) {
    final busy = _busyId == r.id;
    final (statusLabel, statusColor) = switch (r.status) {
      'done' => ('Traitée', Colors.green),
      'rejected' => ('Refusée', Colors.red),
      _ => ('En attente', Colors.orange),
    };
    final date = r.createdAt == null
        ? ''
        : '${_two(r.createdAt!.day)}/${_two(r.createdAt!.month)}/${r.createdAt!.year}';
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(r.email, style: const TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 2),
            Text(
              '$date · ${r.source == 'mobile' ? 'app mobile' : 'site web'}'
              '${r.userName != null ? ' · compte : ${r.userName}' : ' · aucun compte trouvé'}',
              style: TextStyle(fontSize: 12, color: Colors.grey[600]),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                _chip(
                  r.verified ? 'Identité prouvée (connecté)' : 'À vérifier par email',
                  r.verified ? Colors.green : Colors.orange,
                ),
                _chip(statusLabel, statusColor),
              ],
            ),
            if (r.reason.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text('« ${r.reason} »', style: TextStyle(color: Colors.grey[700])),
            ],
            if (r.status != 'pending' && r.handledByName != null) ...[
              const SizedBox(height: 6),
              Text('Par ${r.handledByName}', style: TextStyle(fontSize: 12, color: Colors.grey[600])),
            ],
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              children: r.status == 'pending'
                  ? [
                      ElevatedButton(
                        onPressed: busy ? null : () => _setStatus(r, 'done'),
                        child: const Text('Marquer comme traitée'),
                      ),
                      OutlinedButton(
                        onPressed: busy ? null : () => _setStatus(r, 'rejected'),
                        child: const Text('Refuser'),
                      ),
                    ]
                  : [
                      OutlinedButton(
                        onPressed: busy ? null : () => _setStatus(r, 'pending'),
                        child: const Text('Remettre en attente'),
                      ),
                    ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _chip(String label, Color color) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(color: color.withAlpha(30), borderRadius: BorderRadius.circular(20)),
        child: Text(label, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: color)),
      );
}
