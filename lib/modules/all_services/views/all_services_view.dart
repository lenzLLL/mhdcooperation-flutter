import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:mhdcooperation/core/values/app_colors.dart';
import 'package:mhdcooperation/data/constants/services_catalog.dart';
import 'package:mhdcooperation/modules/all_services/controllers/all_services_controller.dart';
import 'package:mhdcooperation/widgets/official_sources_card.dart';
import 'package:url_launcher/url_launcher.dart';

/// Message pré-rempli de la carte « Autre demande » : identique au site
/// (WHATSAPP_AUTRE_URL, src/lib/catalog-constants.ts).
const _autreMessage = "Bonjour, j'ai besoin d'aide avec un service non listé.";

class AllServicesView extends GetView<AllServicesController> {
  const AllServicesView({super.key});

  IconData _getServiceIcon(String name) {
    switch (name) {
      case 'Dossiers Concours et Recrutements':
        return Icons.school;
      case 'Dossiers BTS, Licence, Bachelor, Master et HND':
        return Icons.library_books;
      case 'Dossiers Passeport/CNI':
        return Icons.badge;
      case 'Certificat de police':
        return Icons.shield;
      case 'Rapport de stage':
        return Icons.work;
      case 'Dossiers inscription et préinscription universitaire':
        return Icons.account_balance;
      default:
        return Icons.build;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Tous les Services'), elevation: 0),
      body: Obx(() {
        if (controller.isLoading.value) {
          return const Center(child: CircularProgressIndicator());
        }

        return RefreshIndicator(
          onRefresh: controller.loadServices,
          child: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              SliverPadding(
                padding: const EdgeInsets.all(16),
                sliver: SliverGrid(
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    crossAxisSpacing: 16,
                    mainAxisSpacing: 16,
                    childAspectRatio: 0.8,
                  ),
                  delegate: SliverChildBuilderDelegate(
                    // + la carte « Autre demande » (WhatsApp), en dernier,
                    // comme sur la page web « Nos services ».
                    childCount: controller.services.length + 1,
                    (context, index) {
                      if (index == controller.services.length) {
                        return _autreCard(context);
                      }
                      final service = controller.services[index];
                      return GestureDetector(
                        onTap: () => controller.onServiceTap(service),
                        child: Container(
                          decoration: BoxDecoration(
                            color: Theme.of(context).colorScheme.surface,
                            borderRadius: BorderRadius.circular(12),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.grey.withAlpha(25),
                                spreadRadius: 1,
                                blurRadius: 5,
                                offset: const Offset(0, 2),
                              ),
                            ],
                          ),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Container(
                                width: 70,
                                height: 70,
                                decoration: BoxDecoration(
                                  color: Theme.of(
                                    context,
                                  ).primaryColor.withAlpha(25),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Icon(
                                  _getServiceIcon(service.name),
                                  color: Theme.of(context).primaryColor,
                                  size: 30,
                                ),
                              ),
                              const SizedBox(height: 12),
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                ),
                                child: Text(
                                  service.name,
                                  style: const TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w500,
                                  ),
                                  textAlign: TextAlign.center,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                ),
                                child: Text(
                                  service.desc,
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: Colors.grey[600],
                                  ),
                                  textAlign: TextAlign.center,
                                  maxLines: 3,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
              const SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.fromLTRB(16, 0, 16, 24),
                  child: NotGovernmentNotice(),
                ),
              ),
            ],
          ),
        );
      }),
    );
  }

  /// Carte « Autre demande » : un besoin hors catalogue part sur WhatsApp, avec
  /// le même numéro et le même message que le site. Pas de prix : rien n'est payé ici.
  Widget _autreCard(BuildContext context) {
    return GestureDetector(
      onTap: () async {
        final url = Uri.parse(
          'https://wa.me/$autreWhatsappNumber?text=${Uri.encodeComponent(_autreMessage)}',
        );
        final opened = await launchUrl(url, mode: LaunchMode.externalApplication);
        if (!opened && context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text("Impossible d'ouvrir WhatsApp. Écrivez-nous au 681 186 114.")),
          );
        }
      },
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [AppColors.primary, AppColors.secondary],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(12),
          boxShadow: [
            BoxShadow(
              color: AppColors.primary.withAlpha(50),
              blurRadius: 8,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 70,
              height: 70,
              decoration: BoxDecoration(
                color: Colors.white.withAlpha(50),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(Icons.chat_rounded, color: Colors.white, size: 30),
            ),
            const SizedBox(height: 12),
            const Text(
              'Autre demande',
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: Colors.white),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              'Contactez-nous sur WhatsApp pour toute autre demande.',
              style: TextStyle(fontSize: 12, color: Colors.white.withAlpha(210)),
              textAlign: TextAlign.center,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 8),
            const Text(
              'WhatsApp →',
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Colors.white),
            ),
          ],
        ),
      ),
    );
  }
}
