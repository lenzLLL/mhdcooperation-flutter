import 'package:flutter/material.dart';
import 'package:mhdcooperation/core/utils/request_key.dart';
import 'package:mhdcooperation/data/models/withdrawal_rates.dart';
import 'package:mhdcooperation/data/services/api_client.dart';

String _fcfa(num v) =>
    '${v.round().toString().replaceAllMapped(RegExp(r'(\d)(?=(\d{3})+$)'), (m) => '${m[1]} ')} FCFA';

/// Retrait de l'argent vers Mobile Money — super-admin uniquement. Même écran que
/// le bouton « Retirer l'argent » du site : tout passe par /api/admin/retraits,
/// qui vérifie le rôle, le solde (y compris chez le prestataire) et le numéro, et
/// détient seul les clés.
class WithdrawSheet extends StatefulWidget {
  const WithdrawSheet({super.key});

  @override
  State<WithdrawSheet> createState() => _WithdrawSheetState();
}

class _WithdrawSheetState extends State<WithdrawSheet> {
  final _api = ApiClient();
  final _requestKey = RequestKey();
  final _amount = TextEditingController();
  final _phone = TextEditingController();
  String _operator = 'MTN_MOMO_CMR';
  Map<String, dynamic>? _wallet;
  WithdrawalRates? _rates;
  String? _error;
  String? _notice;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _loadBalance();
  }

  @override
  void dispose() {
    _amount.dispose();
    _phone.dispose();
    super.dispose();
  }

  Future<void> _loadBalance() async {
    try {
      final res = await _api.get('/api/admin/retraits');
      final wallet = res['balance']?['wallet'] as Map<String, dynamic>?;
      if (!mounted || wallet == null) return;
      setState(() {
        _wallet = wallet;
        _rates = WithdrawalRates.fromJson(wallet['rates'] as Map<String, dynamic>);
      });
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) setState(() => _error = 'Impossible de charger le solde.');
    }
  }

  int? get _available => (_wallet?['available'] as num?)?.toInt();

  /// Même règle que validateCameroonMobile côté web : 9 chiffres commençant par 6.
  String? get _normalizedPhone {
    var digits = _phone.text.replaceAll(RegExp(r'\D'), '');
    if (digits.startsWith('00')) digits = digits.substring(2);
    final national = digits.startsWith('237') ? digits.substring(3) : digits;
    if (!RegExp(r'^6\d{8}$').hasMatch(national)) return null;
    return '237$national';
  }

  /// Même table que operatorForPhone côté web.
  void _detectOperator(String value) {
    var digits = value.replaceAll(RegExp(r'\D'), '');
    if (digits.startsWith('00')) digits = digits.substring(2);
    final national = digits.startsWith('237') ? digits.substring(3) : digits;
    if (national.length < 3) return;
    final p = int.tryParse(national.substring(0, 3));
    if (p == null) return;
    if ((p >= 650 && p <= 654) || (p >= 670 && p <= 685)) {
      setState(() => _operator = 'MTN_MOMO_CMR');
    } else if ((p >= 655 && p <= 659) || (p >= 686 && p <= 699)) {
      setState(() => _operator = 'ORANGE_CMR');
    }
  }

  Future<void> _submit(int receive) async {
    final phone = _normalizedPhone;
    if (phone == null) return;
    setState(() {
      _busy = true;
      _error = null;
      _notice = null;
    });
    try {
      final request = {'amount': receive, 'operator': _operator, 'phoneNumber': phone};
      final res = await _api.post('/api/admin/retraits', {
        ...request,
        'requestKey': _requestKey.keyFor(request),
      });
      _requestKey.done();
      final net = (res['netAmount'] as num?)?.toInt();
      final fee = (res['feeAmount'] as num?)?.toInt();
      setState(() {
        _notice = net != null
            ? 'Retrait lancé : ${_fcfa(net)} seront reçus (commission ${_fcfa(fee ?? 0)}).'
            : 'Retrait lancé. Le bénéficiaire recevra une notification.';
        _amount.clear();
      });
      await _loadBalance();
    } on ApiException catch (e) {
      // Le serveur explique les refus en clair : on relaie le texte.
      setState(() => _error = e.message);
    } catch (_) {
      setState(() => _error = 'Impossible de joindre le service de retrait.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final available = _available;
    final rates = _rates;
    final maxReceivable = available == null ? null : rates?.maxNetForBalance(available);
    final receive = int.tryParse(_amount.text.trim());
    final validAmount = receive != null && receive > 0;
    final sent = validAmount ? rates?.amountToSendForNet(receive) ?? 0 : 0;
    final overBalance = available != null && validAmount && sent > available;
    final phoneOk = _normalizedPhone != null;
    final canSubmit = validAmount && phoneOk && !overBalance && !_busy;
    final wallet = _wallet;
    num amountOf(String field) => (wallet?[field] as num?) ?? 0;

    Widget row(String label, String value, {bool bold = false}) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 2),
          child: Row(
            children: [
              Expanded(child: Text(label, style: TextStyle(fontSize: 12, color: Colors.grey[700]))),
              Text(
                value,
                style: TextStyle(
                  fontSize: 12,
                  fontFamily: 'monospace',
                  fontWeight: bold ? FontWeight.bold : FontWeight.normal,
                ),
              ),
            ],
          ),
        );

    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 20,
        bottom: MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text("Retirer l'argent", style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 12),
            Text(
              'Disponible au retrait : ${available == null ? '…' : _fcfa(available)}',
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            if (wallet != null && rates != null) ...[
              const SizedBox(height: 6),
              row('Payé par les clients', _fcfa(amountOf('collectedGross'))),
              row('Commission ${rates.name} (${rates.collectionLabel})', '− ${_fcfa(amountOf('fees'))}'),
              row('Déjà retiré ou en cours', '− ${_fcfa(amountOf('withdrawn'))}'),
              if (amountOf('reserved') > 0)
                row('Gains des détenteurs de codes', '− ${_fcfa(amountOf('reserved'))}'),
              if (wallet['walletAvailable'] != null)
                row('Solde disponible chez ${rates.name}', _fcfa(amountOf('walletAvailable'))),
            ],
            if (maxReceivable != null && maxReceivable > 0)
              TextButton(
                onPressed: () => setState(() => _amount.text = '$maxReceivable'),
                child: Text('Tout retirer (le bénéficiaire reçoit ${_fcfa(maxReceivable)})'),
              ),
            const SizedBox(height: 8),
            TextField(
              controller: _amount,
              keyboardType: TextInputType.number,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(
                labelText: 'Montant à recevoir (FCFA)',
                border: OutlineInputBorder(),
              ),
            ),
            if (validAmount && rates != null) ...[
              const SizedBox(height: 8),
              row('Le bénéficiaire reçoit', _fcfa(receive), bold: true),
              row('Commission ${rates.name} (${rates.withdrawalLabel})', '+ ${_fcfa(sent - receive)}'),
              row('Retiré de votre solde', _fcfa(sent)),
            ],
            if (overBalance && maxReceivable != null)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  'Solde insuffisant : vous pouvez faire recevoir ${_fcfa(maxReceivable)} au maximum, commission comprise.',
                  style: const TextStyle(color: Colors.red, fontSize: 12),
                ),
              ),
            const SizedBox(height: 12),
            TextField(
              controller: _phone,
              keyboardType: TextInputType.phone,
              onChanged: (v) {
                _detectOperator(v);
                setState(() {});
              },
              decoration: InputDecoration(
                labelText: 'Numéro Mobile Money du bénéficiaire',
                hintText: 'Ex. 237670000000',
                helperText: '9 chiffres commençant par 6, avec l’indicatif 237',
                errorText: _phone.text.trim().isNotEmpty && !phoneOk
                    ? 'Un numéro Mobile Money camerounais compte 9 chiffres et commence par 6.'
                    : null,
                border: const OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              initialValue: _operator,
              key: ValueKey(_operator),
              decoration: const InputDecoration(labelText: 'Opérateur', border: OutlineInputBorder()),
              items: const [
                DropdownMenuItem(value: 'MTN_MOMO_CMR', child: Text('MTN MoMo — Mobile Money')),
                DropdownMenuItem(value: 'ORANGE_CMR', child: Text('Orange — Orange Money')),
              ],
              onChanged: (v) => setState(() => _operator = v ?? _operator),
            ),
            if (_notice != null)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text(_notice!, style: const TextStyle(color: Colors.green)),
              ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text(_error!, style: const TextStyle(color: Colors.red)),
              ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: canSubmit ? () => _submit(receive) : null,
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.orange,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
                child: Text(_busy ? 'Envoi…' : 'Confirmer le retrait'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
