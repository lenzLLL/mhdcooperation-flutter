import 'package:flutter/material.dart';

/// Les statuts d'un dossier, dans l'ordre et avec les mots du site
/// (mhd/src/components/admin/admin-dossier-status.tsx, lib/dossier-status.ts).
/// Le serveur les accepte tous (PATCH /api/admin/dossiers/{id}).
const Map<String, String> dossierStatusLabels = {
  'pending': 'En attente',
  'paid': 'Payé',
  'en_cours': 'En cours',
  'valide': 'Validé',
  'incomplet': 'Incomplet',
  'rejete': 'Rejeté',
};

/// « Changer le statut », réservé aux admins sur la page d'un dossier.
///
/// Un dossier tout juste ouvert est « pending » (en attente de paiement) : la
/// liste doit le contenir, sinon Flutter arrête l'écran en mode développement.
/// Un statut qu'elle ne connaît pas s'affiche sans sélection.
class DossierStatusSelector extends StatelessWidget {
  const DossierStatusSelector({super.key, required this.status, required this.onChanged});

  final String status;
  final ValueChanged<String> onChanged;

  static const _white = TextStyle(color: Colors.white);

  @override
  Widget build(BuildContext context) {
    return DropdownButtonFormField<String>(
      initialValue: dossierStatusLabels.containsKey(status) ? status : null,
      decoration: const InputDecoration(
        labelText: 'Changer le statut',
        labelStyle: TextStyle(color: Colors.white70),
        border: InputBorder.none,
        isDense: true,
        contentPadding: EdgeInsets.symmetric(vertical: 12, horizontal: 8),
      ),
      dropdownColor: const Color(0xFF1F4A78),
      style: _white,
      items: [
        for (final entry in dossierStatusLabels.entries)
          DropdownMenuItem(value: entry.key, child: Text(entry.value, style: _white)),
      ],
      onChanged: (value) {
        if (value != null && value != status) onChanged(value);
      },
    );
  }
}
