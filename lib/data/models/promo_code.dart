/// Code promo tel que renvoyé par l'API web (/api/admin/promos).
class PromoCode {
  final String code;

  /// Part du prix payé qui revient au détenteur du code. Le client, lui, paie
  /// toujours le prix normal.
  final int percent;
  final bool active;
  final String? description;
  final DateTime? expiresAt;
  final int? maxUses;
  final int uses;
  final int signups;

  /// Encaissé (brut, avant commission du prestataire) sur les dossiers payés avec ce code.
  final double revenue;

  /// Gagné par le détenteur sur ces dossiers.
  final double commissionTotal;
  final bool oncePerUser;

  /// Personne qui gagne le pourcentage ; null quand personne n'a été choisi.
  final String? holderUid;
  final String? holderName;
  final String? holderEmail;

  /// Dossiers concernés : 'concours' ou 'service:ID'. Vide = tous.
  final List<String> scope;

  const PromoCode({
    required this.code,
    required this.percent,
    required this.active,
    this.description,
    this.expiresAt,
    this.maxUses,
    required this.uses,
    this.signups = 0,
    this.revenue = 0,
    this.commissionTotal = 0,
    required this.oncePerUser,
    this.holderUid,
    this.holderName,
    this.holderEmail,
    required this.scope,
  });

  factory PromoCode.fromJson(Map<String, dynamic> json) {
    return PromoCode(
      code: json['code']?.toString() ?? '',
      percent: (json['percent'] as num?)?.toInt() ?? 0,
      active: json['active'] != false,
      description: json['description']?.toString(),
      expiresAt: json['expiresAt'] != null
          ? DateTime.tryParse(json['expiresAt'].toString())?.toLocal()
          : null,
      maxUses: (json['maxUses'] as num?)?.toInt(),
      uses: (json['uses'] as num?)?.toInt() ?? 0,
      signups: (json['signups'] as num?)?.toInt() ?? 0,
      revenue: (json['revenue'] as num?)?.toDouble() ?? 0,
      commissionTotal: (json['commissionTotal'] as num?)?.toDouble() ?? 0,
      oncePerUser: json['oncePerUser'] == true,
      holderUid: json['holderUid']?.toString(),
      holderName: json['holder']?['name']?.toString(),
      holderEmail: json['holder']?['email']?.toString(),
      scope:
          (json['scope'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          const [],
    );
  }

  bool get isExpired =>
      expiresAt != null && !expiresAt!.isAfter(DateTime.now());
  bool get isExhausted => maxUses != null && uses >= maxUses!;
}

/// Une ligne du classement « codes les plus utilisés » (champ `top` de
/// /api/admin/promos) : inscriptions faites avec le code + paiements.
class TopPromo {
  final String code;

  /// Détenteur du code ; null pour un code sans détenteur ou un compte supprimé.
  final String? ownerName;
  final bool hasHolder;
  final int percent;
  final int signups;
  final int uses;
  final double revenue;

  const TopPromo({
    required this.code,
    this.ownerName,
    required this.hasHolder,
    required this.percent,
    required this.signups,
    required this.uses,
    this.revenue = 0,
  });

  factory TopPromo.fromJson(Map<String, dynamic> json) {
    return TopPromo(
      code: json['code']?.toString() ?? '',
      ownerName: json['ownerName']?.toString(),
      hasHolder: json['holderUid'] != null,
      percent: (json['percent'] as num?)?.toInt() ?? 0,
      signups: (json['signups'] as num?)?.toInt() ?? 0,
      uses: (json['uses'] as num?)?.toInt() ?? 0,
      revenue: (json['revenue'] as num?)?.toDouble() ?? 0,
    );
  }
}
