import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

// ---------------------------------------------------------------------------
// Identidade da empresa
// ---------------------------------------------------------------------------
const navy = Color(0xFF1B2A6B);
const orange = Color(0xFFFF8C0A);
const bgGrey = Color(0xFFF4F6FB);
const borderGrey = Color(0xFFE3E7F1);
const green = Color(0xFF1E9E5A);
const red = Color(0xFFD64545);

const companyName = 'CK Prestadora de Serviço';
const companyPhone = '(44) 99812-3614';
const companyCnpj = '30.404.393/0001-60';

SupabaseClient get db => Supabase.instance.client;

ThemeData buildTheme() {
  final scheme = ColorScheme.fromSeed(
    seedColor: navy,
    brightness: Brightness.light,
  ).copyWith(
    primary: navy,
    onPrimary: Colors.white,
    secondary: orange,
    onSecondary: Colors.white,
    surface: Colors.white,
  );
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: bgGrey,
    appBarTheme: const AppBarTheme(
      backgroundColor: navy,
      foregroundColor: Colors.white,
      elevation: 0,
      centerTitle: false,
    ),
    floatingActionButtonTheme: const FloatingActionButtonThemeData(
      backgroundColor: orange,
      foregroundColor: Colors.white,
    ),
  );
}

// ---------------------------------------------------------------------------
// Dinheiro: reais <-> centavos
// ---------------------------------------------------------------------------
String formatBrl(num cents) {
  final negative = cents < 0;
  final abs = cents.abs().round();
  final reais = (abs ~/ 100).toString();
  final c = (abs % 100).toString().padLeft(2, '0');
  final grouped = reais.replaceAllMapped(
    RegExp(r'\B(?=(\d{3})+(?!\d))'),
    (m) => '.',
  );
  return '${negative ? '-' : ''}R\$ $grouped,$c';
}

/// Converte o texto digitado em reais (1500,00 / 1.500,00 / 250,50) em centavos.
/// Retorna null se o texto não for um valor válido.
int? parseBrlToCents(String input) {
  final s = input.replaceAll('R\$', '').replaceAll(RegExp(r'\s'), '');
  if (s.isEmpty || !RegExp(r'^[0-9.,]+$').hasMatch(s)) return null;
  String intPart;
  String decPart = '';
  final lastComma = s.lastIndexOf(',');
  if (lastComma >= 0) {
    intPart = s.substring(0, lastComma).replaceAll('.', '');
    decPart = s.substring(lastComma + 1);
    if (decPart.contains('.')) return null;
  } else {
    final lastDot = s.lastIndexOf('.');
    if (lastDot < 0) {
      intPart = s;
    } else {
      final after = s.substring(lastDot + 1);
      if (after.length == 3) {
        intPart = s.replaceAll('.', '');
      } else if (s.indexOf('.') == lastDot) {
        intPart = s.substring(0, lastDot);
        decPart = after;
      } else {
        return null;
      }
    }
  }
  if (decPart.length > 2) return null;
  if (intPart.isEmpty && decPart.isEmpty) return null;
  if (intPart.isEmpty) intPart = '0';
  if (intPart.length > 12) return null;
  return int.parse(intPart) * 100 + int.parse(decPart.padRight(2, '0'));
}

String centsToInput(num cents) => formatBrl(cents).replaceFirst('R\$ ', '');

int centsOf(Map<String, dynamic> row, String key) {
  final v = row[key];
  if (v is num) return v.round();
  return int.tryParse(v?.toString() ?? '') ?? 0;
}

// ---------------------------------------------------------------------------
// Datas
// ---------------------------------------------------------------------------
String fmtDate(DateTime d) => DateFormat('dd/MM/yyyy').format(d);
String fmtDateTime(DateTime d) => DateFormat('dd/MM/yyyy HH:mm').format(d);
String fmtTime(DateTime d) => DateFormat('HH:mm').format(d);
String fmtLong(DateTime d) => DateFormat("EEE, dd 'de' MMM", 'pt_BR').format(d);
String isoDate(DateTime d) => DateFormat('yyyy-MM-dd').format(d);
DateTime dayOnly(DateTime d) => DateTime(d.year, d.month, d.day);

DateTime? parseDate(dynamic v) {
  if (v == null) return null;
  final d = DateTime.tryParse(v.toString());
  return d?.toLocal();
}

DateTime? serviceDate(Map<String, dynamic> s) => parseDate(s['scheduled_at']);

// ---------------------------------------------------------------------------
// Financeiro (campos novos têm padrão para dados antigos)
// ---------------------------------------------------------------------------
bool isIncome(Map<String, dynamic> p) => (p['kind'] ?? 'entrada') == 'entrada';
bool isPaid(Map<String, dynamic> p) => (p['status'] ?? 'pago') == 'pago';
DateTime payDate(Map<String, dynamic> p) =>
    parseDate(p['paid_at'] ?? p['due_date'] ?? p['created_at']) ??
    DateTime.now();

// ---------------------------------------------------------------------------
// Status da agenda
// ---------------------------------------------------------------------------
const serviceStatuses = [
  'Agendado',
  'Confirmado',
  'Em andamento',
  'Concluído',
  'Cancelado',
];

Color statusColor(String status) {
  switch (status) {
    case 'Agendado':
      return const Color(0xFF2F6FDE);
    case 'Confirmado':
      return const Color(0xFF14A3A3);
    case 'Em andamento':
      return orange;
    case 'Concluído':
      return green;
    case 'Cancelado':
      return red;
    default:
      return Colors.blueGrey;
  }
}

// ---------------------------------------------------------------------------
// Texto e contato
// ---------------------------------------------------------------------------
String onlyDigits(String? s) => (s ?? '').replaceAll(RegExp(r'\D'), '');

String str(dynamic v) => v?.toString().trim() ?? '';

Uri waUri(String phone, {String? text}) {
  var d = onlyDigits(phone);
  if (d.length == 10 || d.length == 11) d = '55$d';
  final q = text == null ? '' : '?text=${Uri.encodeComponent(text)}';
  return Uri.parse('https://wa.me/$d$q');
}

Future<void> openExternal(BuildContext context, Uri uri) async {
  try {
    final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!ok && context.mounted) {
      showMsg(context, 'Não foi possível abrir o aplicativo.', error: true);
    }
  } catch (_) {
    if (context.mounted) {
      showMsg(context, 'Não foi possível abrir o aplicativo.', error: true);
    }
  }
}

// ---------------------------------------------------------------------------
// Erros em português
// ---------------------------------------------------------------------------
String friendlyError(Object e) {
  if (e is String) return e;
  if (e is AuthException) {
    final m = e.message.toLowerCase();
    if (m.contains('invalid login')) return 'Usuário ou senha incorretos.';
    if (m.contains('not confirmed')) {
      return 'E-mail ainda não confirmado no Supabase.';
    }
    if (m.contains('failed host lookup') || m.contains('socket')) {
      return 'Sem conexão com a internet. Verifique e tente novamente.';
    }
    return 'Falha no login: ${e.message}';
  }
  if (e is PostgrestException) {
    final code = e.code ?? '';
    if (code == '42501') {
      return 'Sem permissão para esta ação. Verifique o login e as políticas do banco.';
    }
    if (code == '23505') return 'Já existe um cadastro igual a este.';
    if (code == '23503') {
      return 'Este registro está ligado a outros dados e não pôde ser alterado.';
    }
    if (code == '23514') return 'Algum valor informado não é aceito pelo banco.';
    if (code == '42P01' || code == 'PGRST205') {
      return 'Tabela não encontrada. Confira se o SQL do banco foi executado.';
    }
    if (code == '42703' || code == 'PGRST204') {
      return 'O banco está desatualizado. Execute o SQL 002 no Supabase.';
    }
    return 'Erro no banco de dados: ${e.message}';
  }
  final t = e.toString();
  if (e is SocketException ||
      t.contains('SocketException') ||
      t.contains('Failed host lookup') ||
      t.contains('ClientException') ||
      t.contains('Connection closed') ||
      t.contains('Network is unreachable')) {
    return 'Sem conexão com a internet. Verifique e tente novamente.';
  }
  if (t.contains('TimeoutException')) {
    return 'A conexão demorou demais. Tente novamente.';
  }
  return 'Ocorreu um erro inesperado: $t';
}

// ---------------------------------------------------------------------------
// Sincronização em tempo real
// ---------------------------------------------------------------------------
class LiveTables {
  RealtimeChannel? _channel;
  Timer? _debounce;

  LiveTables(List<String> tables, VoidCallback onChange) {
    try {
      var ch = db.channel('live-${DateTime.now().microsecondsSinceEpoch}');
      for (final t in tables) {
        ch = ch.onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: t,
          callback: (_) {
            _debounce?.cancel();
            _debounce = Timer(const Duration(milliseconds: 400), onChange);
          },
        );
      }
      ch.subscribe();
      _channel = ch;
    } catch (_) {
      // Sem tempo real, o app continua funcionando com "puxar para atualizar".
    }
  }

  void dispose() {
    _debounce?.cancel();
    final c = _channel;
    if (c != null) {
      try {
        db.removeChannel(c);
      } catch (_) {}
    }
  }
}

Future<List<Map<String, dynamic>>> loadClientsLite() async {
  final data = await db
      .from('ck_clients')
      .select('id,name,phone,whatsapp,address')
      .order('name');
  return List<Map<String, dynamic>>.from(data);
}

// ---------------------------------------------------------------------------
// Máscaras
// ---------------------------------------------------------------------------
class PhoneFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    var d = onlyDigits(newValue.text);
    if (d.length > 11) d = d.substring(0, 11);
    final b = StringBuffer();
    for (var i = 0; i < d.length; i++) {
      if (i == 0) b.write('(');
      if (i == 2) b.write(') ');
      if (i == (d.length == 11 ? 7 : 6)) b.write('-');
      b.write(d[i]);
    }
    final s = b.toString();
    return TextEditingValue(
      text: s,
      selection: TextSelection.collapsed(offset: s.length),
    );
  }
}

class DocFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    var d = onlyDigits(newValue.text);
    if (d.length > 14) d = d.substring(0, 14);
    final b = StringBuffer();
    if (d.length <= 11) {
      for (var i = 0; i < d.length; i++) {
        if (i == 3 || i == 6) b.write('.');
        if (i == 9) b.write('-');
        b.write(d[i]);
      }
    } else {
      for (var i = 0; i < d.length; i++) {
        if (i == 2 || i == 5) b.write('.');
        if (i == 8) b.write('/');
        if (i == 12) b.write('-');
        b.write(d[i]);
      }
    }
    final s = b.toString();
    return TextEditingValue(
      text: s,
      selection: TextSelection.collapsed(offset: s.length),
    );
  }
}

String? validateDoc(String? v) {
  final d = onlyDigits(v);
  if (d.isEmpty) return null;
  if (d.length != 11 && d.length != 14) {
    return 'CPF deve ter 11 dígitos e CNPJ 14 dígitos';
  }
  return null;
}

// ---------------------------------------------------------------------------
// Componentes visuais
// ---------------------------------------------------------------------------
InputDecoration deco(
  String label, {
  String? hint,
  IconData? icon,
  String? helper,
}) {
  return InputDecoration(
    labelText: label,
    hintText: hint,
    helperText: helper,
    prefixIcon: icon == null ? null : Icon(icon),
    filled: true,
    fillColor: Colors.white,
    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: const BorderSide(color: borderGrey),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: const BorderSide(color: navy, width: 2),
    ),
  );
}

void showMsg(BuildContext context, String message, {bool error = false}) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: error ? red : green,
        behavior: SnackBarBehavior.floating,
      ),
    );
}

Future<bool> confirmDialog(
  BuildContext context, {
  required String title,
  required String message,
  String confirmLabel = 'Confirmar',
  bool destructive = false,
}) async {
  final r = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: destructive ? red : navy,
          ),
          onPressed: () => Navigator.pop(ctx, true),
          child: Text(confirmLabel),
        ),
      ],
    ),
  );
  return r == true;
}

Future<bool> confirmDelete(BuildContext context, String what) {
  return confirmDialog(
    context,
    title: 'Excluir $what',
    message: 'Esta ação não pode ser desfeita. Deseja realmente excluir?',
    confirmLabel: 'Excluir',
    destructive: true,
  );
}

class AppCard extends StatelessWidget {
  final Widget child;
  final EdgeInsets padding;
  final VoidCallback? onTap;
  final Color color;

  const AppCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(14),
    this.onTap,
    this.color = Colors.white,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: color,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Container(
          padding: padding,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: borderGrey),
          ),
          child: child,
        ),
      ),
    );
  }
}

class StatusChip extends StatelessWidget {
  final String label;
  final Color color;
  const StatusChip(this.label, this.color, {super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withAlpha(30),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class EmptyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 48, horizontal: 24),
      child: Column(
        children: [
          CircleAvatar(
            radius: 36,
            backgroundColor: orange.withAlpha(35),
            child: Icon(icon, size: 36, color: orange),
          ),
          const SizedBox(height: 16),
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: navy,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.black54),
          ),
        ],
      ),
    );
  }
}

class ErrorState extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;
  const ErrorState({super.key, required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.cloud_off, size: 48, color: red),
            const SizedBox(height: 12),
            Text(message, textAlign: TextAlign.center),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh),
              label: const Text('Tentar novamente'),
            ),
          ],
        ),
      ),
    );
  }
}

class MoneyField extends StatelessWidget {
  final TextEditingController controller;
  final String label;
  const MoneyField({
    super.key,
    required this.controller,
    this.label = 'Valor (R\$)',
  });

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<TextEditingValue>(
      valueListenable: controller,
      builder: (context, v, _) {
        final cents = parseBrlToCents(v.text);
        return TextFormField(
          controller: controller,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          inputFormatters: [
            FilteringTextInputFormatter.allow(RegExp(r'[0-9.,\s]')),
          ],
          decoration: deco(
            label,
            hint: 'Ex.: 1.500,00',
            icon: Icons.payments_outlined,
            helper: cents == null ? 'Digite em reais, ex.: 1500,00' : 'Valor: ${formatBrl(cents)}',
          ),
          validator: (t) {
            final c = parseBrlToCents(t ?? '');
            if (c == null || c <= 0) {
              return 'Informe um valor válido em reais. Ex.: 1.500,00';
            }
            return null;
          },
        );
      },
    );
  }
}

Widget clientDropdown({
  required List<Map<String, dynamic>> clients,
  required String? value,
  required ValueChanged<String?> onChanged,
  bool required = true,
  String label = 'Cliente',
}) {
  final valid = clients.any((c) => c['id'] == value) ? value : null;
  return DropdownButtonFormField<String>(
    value: valid,
    isExpanded: true,
    decoration: deco(label, icon: Icons.person_outline),
    hint: Text(clients.isEmpty ? 'Cadastre um cliente primeiro' : 'Selecione'),
    items: [
      for (final c in clients)
        DropdownMenuItem<String>(
          value: c['id'].toString(),
          child: Text(str(c['name']), overflow: TextOverflow.ellipsis),
        ),
    ],
    onChanged: onChanged,
    validator: required ? (v) => v == null ? 'Selecione o cliente' : null : null,
  );
}
