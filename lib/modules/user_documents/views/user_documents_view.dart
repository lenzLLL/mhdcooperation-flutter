import 'package:flutter/material.dart';
import 'package:mhdcooperation/core/values/app_colors.dart';
import 'package:mhdcooperation/data/services/api_client.dart';
import 'package:mhdcooperation/widgets/document_file_picker.dart';
import 'package:url_launcher/url_launcher.dart';

class _UserDocument {
  final String id;
  final String name;
  final String fileName;
  final int size;
  final DateTime? createdAt;
  final String? url;

  _UserDocument.fromJson(Map<String, dynamic> json)
      : id = json['id']?.toString() ?? '',
        name = json['name']?.toString() ?? '',
        fileName = json['fileName']?.toString() ?? '',
        size = (json['size'] as num?)?.toInt() ?? 0,
        createdAt = DateTime.tryParse(json['createdAt']?.toString() ?? '')?.toLocal(),
        url = json['url']?.toString();
}

String _two(int n) => n.toString().padLeft(2, '0');
String _size(int bytes) => bytes >= 1024 * 1024
    ? '${(bytes / 1024 / 1024).toStringAsFixed(1)} Mo'
    : '${(bytes / 1024).round().clamp(1, 1024)} Ko';

/// « Mes documents » : les pièces du client (nom + fichier), gardées dans son
/// profil pour ses prochains dossiers. Même fonctionnement que la page web
/// /mon-compte/documents, via la même API.
class UserDocumentsView extends StatefulWidget {
  const UserDocumentsView({super.key});

  @override
  State<UserDocumentsView> createState() => _UserDocumentsViewState();
}

class _UserDocumentsViewState extends State<UserDocumentsView> {
  final _api = ApiClient();
  List<_UserDocument>? _documents;
  String? _error;
  bool _busy = false;
  DateTime _loadedAt = DateTime.now();

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final res = await _api.get('/api/users/me/documents');
      final list = (res['documents'] as List<dynamic>)
          .map((e) => _UserDocument.fromJson(e as Map<String, dynamic>))
          .toList();
      if (!mounted) return;
      setState(() {
        _documents = list;
        _error = null;
        _loadedAt = DateTime.now();
      });
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) setState(() => _error = 'Impossible de charger vos documents.');
    }
  }

  void _snack(String message, [Color? color]) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message), backgroundColor: color));
  }

  Future<void> _run(Future<void> Function() action, String success) async {
    setState(() => _busy = true);
    try {
      await action();
      await _load();
      _snack(success, Colors.green);
    } on DocumentPickException catch (e) {
      _snack(e.message, Colors.orange);
    } on ApiException catch (e) {
      _snack(e.message, Colors.red);
    } catch (_) {
      _snack("Échec de l'opération. Vérifiez votre connexion et réessayez.", Colors.red);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<String?> _askName({String initial = '', required String title}) {
    final controller = TextEditingController(text: initial);
    return showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLength: 80,
          decoration: const InputDecoration(
            labelText: 'Nom du document',
            hintText: 'Ex. CNI, acte de naissance, relevé du BAC…',
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Annuler')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, controller.text.trim()),
            child: const Text('Continuer'),
          ),
        ],
      ),
    );
  }

  Future<void> _add() async {
    final name = await _askName(title: 'Ajouter un document');
    if (name == null || name.isEmpty || !mounted) return;
    PickedDocument? picked;
    try {
      picked = await pickDocumentFile(context);
    } on DocumentPickException catch (e) {
      _snack(e.message, Colors.orange);
      return;
    }
    if (picked == null) return;
    final doc = picked;
    await _run(
      () => _api.postFile('/api/users/me/documents',
          file: doc.file, contentType: doc.contentType, fields: {'name': name}),
      'Document « $name » enregistré.',
    );
  }

  Future<void> _rename(_UserDocument doc) async {
    final name = await _askName(initial: doc.name, title: 'Renommer');
    if (name == null || name.isEmpty || name == doc.name) return;
    await _run(() => _api.patch('/api/users/me/documents/${doc.id}', {'name': name}), 'Document renommé.');
  }

  Future<void> _replace(_UserDocument doc) async {
    PickedDocument? picked;
    try {
      picked = await pickDocumentFile(context);
    } on DocumentPickException catch (e) {
      _snack(e.message, Colors.orange);
      return;
    }
    if (picked == null) return;
    final file = picked;
    await _run(
      () => _api.postFile('/api/users/me/documents/${doc.id}/fichier',
          file: file.file, contentType: file.contentType),
      'Fichier remplacé.',
    );
  }

  Future<void> _delete(_UserDocument doc) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Supprimer ce document ?'),
        content: Text('« ${doc.name} » et son fichier seront effacés définitivement.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Annuler')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text('Supprimer'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await _run(() => _api.delete('/api/users/me/documents/${doc.id}'), 'Document supprimé.');
  }

  Future<void> _open(_UserDocument doc) async {
    // Les liens de lecture durent 15 minutes : au-delà, on les renouvelle.
    var url = doc.url;
    if (DateTime.now().difference(_loadedAt).inMinutes >= 10) {
      await _load();
      url = _documents?.firstWhere((d) => d.id == doc.id, orElse: () => doc).url;
    }
    if (url == null) return;
    final opened = await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
    if (!opened) _snack("Impossible d'ouvrir le document.", Colors.red);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Mes documents'), elevation: 0),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _busy ? null : _add,
        backgroundColor: AppColors.primary,
        icon: const Icon(Icons.add, color: Colors.white),
        label: Text(_busy ? 'Envoi…' : 'Ajouter', style: const TextStyle(color: Colors.white)),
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
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
      children: [
        Text(
          'Gardez vos pièces ici (CNI, actes, diplômes…) pour les retrouver à chaque dossier. '
          'PDF, JPG, PNG ou WEBP, 4 Mo maximum.',
          style: TextStyle(fontSize: 13, color: Colors.grey[700]),
        ),
        const SizedBox(height: 12),
        if (docs.isEmpty)
          const Padding(
            padding: EdgeInsets.all(32),
            child: Text('Aucun document pour le moment.', textAlign: TextAlign.center),
          )
        else
          for (final doc in docs) _tile(doc),
        const SizedBox(height: 8),
        Text(
          "Vos documents ne sont visibles que par vous et par l'équipe MhD qui traite vos dossiers.",
          style: TextStyle(fontSize: 11, color: Colors.grey[600]),
        ),
      ],
    );
  }

  Widget _tile(_UserDocument doc) {
    final date = doc.createdAt == null
        ? ''
        : ' · ${_two(doc.createdAt!.day)}/${_two(doc.createdAt!.month)}/${doc.createdAt!.year}';
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: ListTile(
        leading: const Icon(Icons.description_outlined, color: AppColors.secondary),
        title: Text(doc.name, style: const TextStyle(fontWeight: FontWeight.w600)),
        subtitle: Text('${doc.fileName} · ${_size(doc.size)}$date', maxLines: 1, overflow: TextOverflow.ellipsis),
        onTap: _busy ? null : () => _open(doc),
        trailing: PopupMenuButton<String>(
          enabled: !_busy,
          onSelected: (action) {
            switch (action) {
              case 'open':
                _open(doc);
              case 'rename':
                _rename(doc);
              case 'replace':
                _replace(doc);
              case 'delete':
                _delete(doc);
            }
          },
          itemBuilder: (_) => const [
            PopupMenuItem(value: 'open', child: Text('Ouvrir')),
            PopupMenuItem(value: 'rename', child: Text('Renommer')),
            PopupMenuItem(value: 'replace', child: Text('Remplacer le fichier')),
            PopupMenuItem(value: 'delete', child: Text('Supprimer', style: TextStyle(color: Colors.red))),
          ],
        ),
      ),
    );
  }
}
