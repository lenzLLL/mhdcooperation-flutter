import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:mhdcooperation/data/constants/official_sources.dart';
import 'package:mhdcooperation/data/models/services.dart';
import 'package:mhdcooperation/widgets/official_sources_card.dart';
import 'package:mhdcooperation/data/services/session_service.dart';
import 'package:mhdcooperation/routes/app_routes.dart';
import 'service_option_selector.dart';

/// Ce que comprend chaque service : identique à la page web /services/[id].
const _included = [
  'Accompagnement personnalisé',
  'Vérification et validation du dossier',
  'Suivi en temps réel',
  "Assistance jusqu'à la finalisation",
];

class ServiceDetailView extends StatelessWidget {
  final Services service;

  const ServiceDetailView({super.key, required this.service});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: CustomScrollView(
        slivers: [
          // Sliver App Bar
          SliverAppBar(
            expandedHeight: 250,
            floating: false,
            pinned: true,
            elevation: 0,
            leading: IconButton(
              onPressed: () => Get.back(),
              icon: const Icon(Icons.arrow_back),
            ),
            flexibleSpace: FlexibleSpaceBar(
              title: Text(
                service.name,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 18,
                  shadows: [
                    Shadow(
                      offset: Offset(0, 2),
                      blurRadius: 6,
                      color: Colors.black87,
                    ),
                    Shadow(
                      offset: Offset(0, 1),
                      blurRadius: 3,
                      color: Colors.black54,
                    ),
                  ],
                ),
              ),
              background: Container(
                color: Theme.of(context).primaryColor,
                child: Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Theme.of(context).primaryColor.withAlpha(217),
                        Theme.of(context).primaryColor.withAlpha(166),
                        Theme.of(context).primaryColor.withAlpha(114),
                        Theme.of(context).primaryColor.withAlpha(64),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
          // Content
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Service Icon
                  Center(
                    child: Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: Theme.of(context).primaryColor.withAlpha(25),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Icon(
                        Icons.business_center,
                        size: 64,
                        color: Theme.of(context).primaryColor,
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),

                  // Title
                  Text(
                    service.name,
                    style: const TextStyle(
                      fontSize: 32,
                      fontWeight: FontWeight.bold,
                      height: 1.2,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 16),

                  // Description
                  Text(
                    service.desc,
                    style: TextStyle(
                      fontSize: 18,
                      color: Colors.grey[600],
                      height: 1.6,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 24),

                  // Délai, garantie et contenu du service : comme la page web.
                  Row(
                    children: [
                      Expanded(
                        child: _infoTile(
                          context,
                          icon: Icons.timer_outlined,
                          label: 'Délai moyen',
                          value: '3-5 jours',
                          color: Theme.of(context).colorScheme.secondary,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _infoTile(
                          context,
                          icon: Icons.verified_outlined,
                          label: 'Garantie',
                          value: 'Satisfaction totale',
                          color: Colors.green.shade600,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  _includedCard(context),
                  const SizedBox(height: 24),

                  // Sources officielles quand il y en a une joignable ; l'encadré
                  // « MhD n'est pas une administration » est toujours affiché
                  // (CNI, passeport et police n'ont pas de source joignable).
                  if ((sourcesByService[service.id] ?? const [])
                      .isNotEmpty) ...[
                    SizedBox(
                      width: double.infinity,
                      child: OfficialSourcesCard(
                        sources: sourcesByService[service.id]!,
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],
                  const NotGovernmentNotice(),
                  const SizedBox(height: 32),

                  // Main Action Button
                  SizedBox(
                    width: double.infinity,
                    height: 64,
                    child: ElevatedButton.icon(
                      onPressed: () {
                        _navigateToPayment(context);
                      },
                      icon: Icon(_isConcours ? Icons.search : Icons.call, size: 28),
                      label: Text(
                        _isConcours ? 'Voir les concours ouverts' : 'Faire appel au service',
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      style: ElevatedButton.styleFrom(
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                        elevation: 4,
                        shadowColor: Theme.of(
                          context,
                        ).primaryColor.withAlpha(77),
                      ),
                    ),
                  ),

                  // Bottom spacing
                  const SizedBox(height: 32),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// « Dossiers Concours et Recrutements » : pas de prix propre, comme le site.
  /// Le service ouvre la liste des concours, et l'on paie les frais du concours choisi.
  bool get _isConcours => service.name.toLowerCase().contains('concours');

  void _navigateToPayment(BuildContext context) {
    if (_isConcours) {
      Get.toNamed(AppRoutes.allConcours);
      return;
    }
    final sessionService = Get.find<SessionService>();
    final currentUser = sessionService.currentUser.value;

    if (currentUser == null || !sessionService.isAuthenticated.value) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Veuillez vous connecter pour continuer.'),
          ),
        );
      }
      return;
    }

    // Même parcours que le site pour TOUS les services : ville et quartier, puis
    // formule (CNI/passeport, police, impôts) ou école et niveau (BTS,
    // inscription, rapport). Le choix part au serveur, qui fixe le prix : sans
    // lui, un passeport partait au prix de base de 15 000 FCFA.
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => ServiceOptionSelector(service: service),
    );
  }

  Widget _infoTile(
    BuildContext context, {
    required IconData icon,
    required String label,
    required String value,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withAlpha(10),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 22),
          const SizedBox(height: 8),
          Text(label, style: TextStyle(fontSize: 12, color: Colors.grey[600])),
          Text(
            value,
            style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: color),
          ),
        ],
      ),
    );
  }

  Widget _includedCard(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withAlpha(10),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Ce service inclut',
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: primary),
          ),
          const SizedBox(height: 10),
          for (final item in _included)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: [
                  Icon(Icons.check_circle_outline, size: 18, color: primary),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(item, style: TextStyle(fontSize: 14, color: Colors.grey[700])),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
