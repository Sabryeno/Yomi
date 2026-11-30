/// Cleans raw merchant text from bank messages.
///
/// `PLAYTOMIC.IO E00894` -> key `PLAYTOMIC.IO`, display `Playtomic.io`
/// `BOTIM MONEY, AE`     -> key `BOTIM MONEY`,  display `Botim Money`
class Merchant {
  const Merchant(this.key, this.display);
  final String key;
  final String display;

  static Merchant normalize(String raw) {
    var s = raw.trim();
    // Trailing country code such as ", AE".
    s = s.replaceFirst(RegExp(r',\s*[A-Z]{2}$'), '');
    // Trailing terminal / store id such as "E00894" or "#1234" or "123456".
    s = s.replaceFirst(RegExp(r'\s+#?[A-Z]{0,2}\d{3,}$'), '');
    s = s.replaceAll(RegExp(r'\s+'), ' ').replaceAll(RegExp(r'[\s,.]+$'), '');
    final key = s.toUpperCase();
    final display = key
        .split(' ')
        .map((w) => w.isEmpty ? w : w[0] + w.substring(1).toLowerCase())
        .join(' ');
    return Merchant(key, display);
  }
}

/// Money-transfer services. Payments to these are transfers, not shopping,
/// and the review card asks who the money went to.
const transferServices = <String>{
  'BOTIM MONEY',
  'AL ANSARI EXCHANGE',
  'LULU EXCHANGE',
  'WESTERN UNION',
};

bool isTransferService(String merchantKey) =>
    transferServices.any((s) => merchantKey.startsWith(s));
