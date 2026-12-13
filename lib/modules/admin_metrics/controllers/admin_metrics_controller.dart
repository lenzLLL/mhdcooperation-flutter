import 'package:flutter/foundation.dart';
import 'package:get/get.dart';
import 'package:mhdcooperation/data/services/api_client.dart';

/// Tableau de bord admin : les chiffres viennent du serveur (/api/admin/overview),
/// les MÊMES que la page web /admin. L'application lisait Firestore et refaisait
/// ses propres totaux, en comptant les paiements échoués comme revenus.
class AdminMetricsController extends GetxController {
  final _api = ApiClient();

  // Données observables pour les métriques
  final RxInt totalUsers = 0.obs;

  /// Paiements réussis.
  final RxInt totalTransactions = 0.obs;

  /// Revenu encaissé (paiements réussis, avant commission du prestataire).
  final RxInt totalRevenue = 0.obs;
  final RxInt activeDossiers = 0.obs;
  final RxList<Map<String, dynamic>> revenueByService =
      <Map<String, dynamic>>[].obs;
  final RxList<Map<String, dynamic>> userGrowth = <Map<String, dynamic>>[].obs;
  final RxBool isLoading = true.obs;
  final RxnString error = RxnString();

  /// Statuts d'un dossier terminé : tous les autres sont « actifs ».
  static const _closedStatuses = {'valide', 'rejete', 'termine', 'terminé'};

  @override
  void onInit() {
    super.onInit();
    loadMetrics();
  }

  Future<void> loadMetrics() async {
    try {
      isLoading.value = true;
      error.value = null;
      final res = await _api.get('/api/admin/overview');
      final overview = res['overview'] as Map<String, dynamic>? ?? const {};

      totalUsers.value = (overview['totalUsers'] as num?)?.toInt() ?? 0;
      totalTransactions.value =
          (overview['transactionCount'] as num?)?.toInt() ?? 0;
      totalRevenue.value = (overview['totalRevenue'] as num?)?.toInt() ?? 0;

      final byStatus =
          overview['dossiersByStatus'] as Map<String, dynamic>? ?? const {};
      activeDossiers.value = byStatus.entries
          .where((e) => !_closedStatuses.contains(e.key))
          .fold<int>(0, (sum, e) => sum + ((e.value as num?)?.toInt() ?? 0));

      final byType =
          overview['revenueByType'] as Map<String, dynamic>? ?? const {};
      final concours = (byType['concours'] as num?)?.toInt() ?? 0;
      final service = (byType['service'] as num?)?.toInt() ?? 0;
      final total = totalRevenue.value;
      revenueByService.assignAll([
        for (final entry in {'Concours': concours, 'Service': service}.entries)
          {
            'service': entry.key,
            'revenue': entry.value,
            'percentage': total > 0 ? (entry.value / total) * 100 : 0.0,
          },
      ]);

      final monthly = res['monthly'] as List<dynamic>? ?? const [];
      userGrowth.assignAll([
        for (final m in monthly.cast<Map<String, dynamic>>())
          {
            'month': _monthLabel(m['month']?.toString() ?? ''),
            'users': totalUsers.value,
            'transactions': (m['count'] as num?)?.toInt() ?? 0,
            'revenue': (m['revenue'] as num?)?.toInt() ?? 0,
          },
      ]);
    } on ApiException catch (e) {
      error.value = e.message;
      _reset();
    } catch (e) {
      debugPrint('Erreur lors du chargement des métriques: $e');
      error.value = 'Impossible de charger les métriques.';
      _reset();
    } finally {
      isLoading.value = false;
    }
  }

  void _reset() {
    totalUsers.value = 0;
    totalTransactions.value = 0;
    totalRevenue.value = 0;
    activeDossiers.value = 0;
    revenueByService.clear();
    userGrowth.clear();
  }

  /// « 2026-11 » → « Nov 26 ».
  String _monthLabel(String isoMonth) {
    const monthNames = [
      'Jan',
      'Fév',
      'Mar',
      'Avr',
      'Mai',
      'Juin',
      'Juil',
      'Aoû',
      'Sep',
      'Oct',
      'Nov',
      'Déc',
    ];
    final parts = isoMonth.split('-');
    if (parts.length != 2) return isoMonth;
    final month = int.tryParse(parts[1]) ?? 1;
    return '${monthNames[(month - 1).clamp(0, 11)]} ${parts[0].substring(2)}';
  }

  String formatCurrency(int amount) {
    if (amount >= 1000000) {
      return '${(amount / 1000000).toStringAsFixed(1)}M FCFA';
    } else if (amount >= 1000) {
      return '${(amount / 1000).toStringAsFixed(0)}k FCFA';
    }
    return '$amount FCFA';
  }

  String formatNumber(int number) {
    if (number >= 1000000) {
      return '${(number / 1000000).toStringAsFixed(1)}M';
    } else if (number >= 1000) {
      return '${(number / 1000).toStringAsFixed(0)}k';
    }
    return number.toString();
  }

  /// Le nombre d'utilisateurs n'est pas historisé : pas d'évolution à afficher.
  double getGrowthPercentage() => 0.0;

  /// Évolution des paiements réussis entre les deux derniers mois.
  double getTransactionGrowthPercentage() {
    if (userGrowth.length < 2) return 0.0;
    final current = (userGrowth.last['transactions'] as int?) ?? 0;
    final previous =
        (userGrowth[userGrowth.length - 2]['transactions'] as int?) ?? 0;
    if (previous == 0) return 0.0;
    return ((current - previous) / previous) * 100;
  }
}
