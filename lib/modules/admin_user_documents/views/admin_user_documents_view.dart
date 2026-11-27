import 'package:flutter/material.dart';
import 'package:mhdcooperation/core/values/app_colors.dart';
import 'package:mhdcooperation/data/services/api_client.dart';
import 'package:url_launcher/url_launcher.dart';

class _AdminDocument {
  final String id;
  final String userId;
  final String name;
  final String fileName;
  final String? ownerName;
  final String? ownerEmail;
  final DateTime? createdAt;

  _AdminDocument.fromJson(Map<String, dynamic> json)
      : id = json['id']?.toString() ?? '',
        userId = json['userId']?.toString() ?? '',
        name = json['name']?.toString() ?? '',
        fileName = json['fileName']?.toString() ?? '',
        ownerName = json['ownerName']?.toString(),
        ownerEmail = json['ownerEmail']?.toString(),
        createdAt = DateTime.tryParse(json['createdAt']?.toString() ?? '')?.toLocal();
}

String _two(int n) => n.toString().padLeft(2, '0');

/// Documents enregistrés par les clients (« Mes documents »), regroupés par
/// client. Même page que /admin/documents sur le site : l'ouverture passe par le
/// serveur, qui l'inscrit au journal d'audit et renvoie un lien de quelques minutes.
class AdminUserDocumentsView extends StatefulWidget {
  const AdminUserDocumentsView({super.key});

  @override
  State<AdminUserDocumentsView> createState() => _AdminUserDocumentsViewState();
}

class _AdminUserDocumentsViewState extends State<AdminUserDocumentsView> {
  List<_AdminDocument>? _documents;
  String? _error;
  String _query = '';
  String? _openingId;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final res = await ApiClient().get('/api/admin/documents');
      final list = (res['documents'] as List<dynamic>)
          .map((e) => _AdminDocument.fromJson(e as Map<String, dynamic>))
          .toList();
      if (!mounted) return;
      setState(() {
        _documents = list;
        _error = null;
      });
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) setState(() => _error = 'Impossible de charger les documents.');
    }
  }

  Future<void> _open(_AdminDocument doc) async {
    setState(() => _openingId = doc.id);
    try {
      final res = await ApiClient().get('/api/admin/documents/${doc.id}');
      final url = res['url']?.toString();
      if (url == null) throw ApiException("Lien indisponible.");
      final opened = await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
      if (!opened && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("Impossible d'ouvrir le document.")),
        );
      }
    } on ApiException catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("Impossible d'ouvrir le document.")),
        );
      }
    } finally {
      if (mounted) setState(() => _openingId = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Documents des clients'),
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
    final docs = _documents;
    if (docs == null) return const Center(child: CircularProgressIndicator());

    final q = _query.trim().toLowerCase();
    final filtered = docs
        .where((d) =>
            q.isEmpty ||
            '${d.ownerName ?? ''} ${d.ownerEmail ?? ''} ${d.name} ${d.fileName}'.toLowerCase().contains(q))
        .toList();
    final groups = <String, List<_AdminDocument>>{};
    for (final d in filtered) {
      groups.putIfAbsent(d.userId, () => []).add(d);
    }
    final owners = groups.values.toList()
      ..sort((a, b) => (a.first.ownerName ?? a.first.ownerEmail ?? '')
          .toLowerCase()
          .compareTo((b.first.ownerName ?? b.first.ownerEmail ?? '').toLowerCase()));

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        TextField(
          decoration: const InputDecoration(
            hintText: 'Rechercher un client, un document…',
            prefixIcon: Icon(Icons.search),
            border: OutlineInputBorder(),
          ),
          onChanged: (v) => setState(() => _query = v),
        ),
        const SizedBox(height: 8),
        Text(
          "${docs.length} document(s) · chaque ouverture est inscrite au journal d'audit.",
          style: TextStyle(fontSize: 12, color: Colors.grey[600]),
        ),
        const SizedBox(height: 8),
        if (owners.isEmpty)
          const Padding(
            padding: EdgeInsets.all(24),
            child: Text('Aucun document.', textAlign: TextAlign.center),
          )
        else
          for (final group in owners)
            Card(
              margin: const EdgeInsets.only(bottom: 12),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(group.first.ownerName ?? 'Compte sans nom',
                        style: const TextStyle(fontWeight: FontWeight.bold)),
                    Text(group.first.ownerEmail ?? group.first.userId,
                        style: TextStyle(fontSize: 12, color: Colors.grey[600])),
                    const Divider(),
                    for (final d in group)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(Icons.description_outlined, color: AppColors.secondary),
                        title: Text(d.name, style: const TextStyle(fontWeight: FontWeight.w600)),
                        subtitle: Text(
                          '${d.fileName}${d.createdAt == null ? '' : ' · ${_two(d.createdAt!.day)}/${_two(d.createdAt!.month)}/${d.createdAt!.year}'}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        trailing: _openingId == d.id
                            ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                            : TextButton(onPressed: () => _open(d), child: const Text('Ouvrir')),
                      ),
                  ],
                ),
              ),
            ),
      ],
    );
  }
}
