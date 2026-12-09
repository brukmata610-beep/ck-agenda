
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

const supabaseUrl = String.fromEnvironment('SUPABASE_URL');
const supabaseAnonKey = String.fromEnvironment('SUPABASE_ANON_KEY');

const navy = Color(0xFF142B49);
const orange = Color(0xFFF28C28);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  if (supabaseUrl.isEmpty || supabaseAnonKey.isEmpty) {
    runApp(const SetupRequiredApp());
    return;
  }

  await Supabase.initialize(url: supabaseUrl, anonKey: supabaseAnonKey);
  runApp(const CKAgendaApp());
}

class SetupRequiredApp extends StatelessWidget {
  const SetupRequiredApp({super.key});

  @override
  Widget build(BuildContext context) => const MaterialApp(
    home: Scaffold(
      body: Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            'CK AGENDA\n\nConfigure SUPABASE_URL e SUPABASE_ANON_KEY para iniciar.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 18),
          ),
        ),
      ),
    ),
  );
}

class CKAgendaApp extends StatelessWidget {
  const CKAgendaApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'CK AGENDA',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(seedColor: orange),
      scaffoldBackgroundColor: const Color(0xFFF6F7F9),
      appBarTheme: const AppBarTheme(
        backgroundColor: navy,
        foregroundColor: Colors.white,
      ),
    ),
    home: const AuthGate(),
  );
}

final db = Supabase.instance.client;

// Converte valores digitados em reais para centavos.
int? parseBrlToCents(String input) {
  var value = input
      .trim()
      .replaceAll('R\$', '')
      .replaceAll(' ', '');

  if (value.isEmpty) return null;

  if (value.contains(',')) {
    value = value.replaceAll('.', '').replaceAll(',', '.');
  } else if (value.contains('.')) {
    final parts = value.split('.');
    if (parts.length > 1 && parts.last.length == 3) {
      value = value.replaceAll('.', '');
    }
  }

  final number = double.tryParse(value);
  if (number == null || number < 0) return null;

  return (number * 100).round();
}

// Formata centavos para reais.
String formatBrl(dynamic value) {
  final cents = (num.tryParse(value.toString()) ?? 0).round();
  final negative = cents < 0;
  final absolute = cents.abs();

  final reais = absolute ~/ 100;
  final centavos = (absolute % 100).toString().padLeft(2, '0');

  final formattedReais = reais.toString().replaceAllMapped(
    RegExp(r'\B(?=(\d{3})+(?!\d))'),
    (match) => '.',
  );

  return '${negative ? '-' : ''}R\$ $formattedReais,$centavos';
}

class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) => StreamBuilder<AuthState>(
    stream: db.auth.onAuthStateChange,
    builder: (context, snapshot) {
      if (db.auth.currentSession == null) return const LoginPage();
      return const MainPage();
    },
  );
}

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final username = TextEditingController();
  final password = TextEditingController();

  bool busy = false;
  String? error;

  Future<void> signIn() async {
    setState(() {
      busy = true;
      error = null;
    });

    try {
      final result = await db.rpc('ck_login_email', params: {
        'p_username': username.text.trim().toLowerCase(),
      });

      if (result == null || result.toString().isEmpty) {
        throw Exception('Usuário não cadastrado. Confira o nome de usuário.');
      }

      await db.auth.signInWithPassword(
        email: result.toString(),
        password: password.text,
      );
    } on AuthException catch (e) {
      if (mounted) {
        setState(() => error =
            'Não foi possível entrar. Confira usuário e senha. (${e.message})');
      }
    } catch (e) {
      if (mounted) {
        setState(() => error = e.toString().replaceFirst('Exception: ', ''));
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  void dispose() {
    username.dispose();
    password.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                height: 88,
                decoration: BoxDecoration(
                  color: navy,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.calendar_month, color: orange, size: 40),
                    SizedBox(width: 12),
                    Text(
                      'CK AGENDA',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 26,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 28),
              const Text(
                'Acesso dos proprietários',
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: username,
                decoration: const InputDecoration(
                  labelText: 'Usuário',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.person),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: password,
                obscureText: true,
                onSubmitted: (_) => signIn(),
                decoration: const InputDecoration(
                  labelText: 'Senha',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.lock),
                ),
              ),
              if (error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Text(error!, style: const TextStyle(color: Colors.red)),
                ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: busy ? null : signIn,
                style: FilledButton.styleFrom(
                  backgroundColor: navy,
                  padding: const EdgeInsets.all(16),
                ),
                child: Text(busy ? 'Entrando...' : 'Entrar'),
              ),
              const SizedBox(height: 12),
              const Text(
                'Acesso exclusivo dos administradores da CK.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.black54, fontSize: 12),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class MainPage extends StatefulWidget {
  const MainPage({super.key});

  @override
  State<MainPage> createState() => _MainPageState();
}

class _MainPageState extends State<MainPage> {
  int tab = 0;
  String owner = 'Administrador';

  @override
  void initState() {
    super.initState();
    loadOwner();
  }

  Future<void> loadOwner() async {
    try {
      final data = await db
          .from('ck_profiles')
          .select('full_name')
          .eq('id', db.auth.currentUser!.id)
          .maybeSingle();

      if (mounted && data != null) {
        setState(() => owner = data['full_name'] as String);
      }
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      Dashboard(owner: owner),
      const RecordsPage(
        table: 'ck_services',
        title: 'Agenda',
        fields: ['title', 'client_name', 'scheduled_at', 'status'],
      ),
      const RecordsPage(
        table: 'ck_clients',
        title: 'Clientes',
        fields: ['name', 'phone', 'address', 'notes'],
      ),
      const FinancePage(),
      const RecordsPage(
        table: 'ck_quotes',
        title: 'Orçamentos',
        fields: ['client_name', 'description', 'total_cents', 'labor_only'],
      ),
    ];

    return Scaffold(
      appBar: AppBar(
        title: const Text('CK AGENDA'),
        actions: [
          IconButton(
            onPressed: () async => db.auth.signOut(),
            icon: const Icon(Icons.logout),
            tooltip: 'Sair',
          ),
        ],
      ),
      body: pages[tab],
      bottomNavigationBar: NavigationBar(
        selectedIndex: tab,
        onDestinationSelected: (v) => setState(() => tab = v),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.dashboard_outlined),
            label: 'Início',
          ),
          NavigationDestination(
            icon: Icon(Icons.calendar_month),
            label: 'Agenda',
          ),
          NavigationDestination(
            icon: Icon(Icons.people),
            label: 'Clientes',
          ),
          NavigationDestination(
            icon: Icon(Icons.account_balance_wallet),
            label: 'Financeiro',
          ),
          NavigationDestination(
            icon: Icon(Icons.picture_as_pdf),
            label: 'Orçamentos',
          ),
        ],
      ),
    );
  }
}

class Dashboard extends StatelessWidget {
  final String owner;

  const Dashboard({super.key, required this.owner});

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.all(16),
    children: [
      Text(
        'Olá, $owner!',
        style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
      ),
      const Text('Dados compartilhados da CK Prestadora de Serviço.'),
      const SizedBox(height: 16),
      const Card(
        child: ListTile(
          leading: Icon(Icons.sync, color: orange),
          title: Text('Banco de dados online'),
          subtitle: Text(
            'Os registros ficam disponíveis aos dois administradores.',
          ),
        ),
      ),
      const Card(
        child: ListTile(
          leading: Icon(Icons.shield, color: orange),
          title: Text('Acesso protegido'),
          subtitle: Text(
            'Somente usuários autenticados podem consultar e alterar os dados.',
          ),
        ),
      ),
    ],
  );
}

class RecordsPage extends StatefulWidget {
  final String table;
  final String title;
  final List<String> fields;

  const RecordsPage({
    super.key,
    required this.table,
    required this.title,
    required this.fields,
  });

  @override
  State<RecordsPage> createState() => _RecordsPageState();
}

class _RecordsPageState extends State<RecordsPage> {
  List<Map<String, dynamic>> rows = [];
  bool loading = true;
  String? error;

  @override
  void initState() {
    super.initState();
    fetch();
  }

  Future<void> fetch() async {
    if (mounted) {
      setState(() {
        loading = true;
        error = null;
      });
    }

    try {
      final data = await db
          .from(widget.table)
          .select()
          .order('created_at', ascending: false);

      rows = List<Map<String, dynamic>>.from(data);
    } catch (e) {
      error = 'Erro ao carregar: $e';
    }

    if (mounted) setState(() => loading = false);
  }

  String fieldLabel(String f) => {
    'title': 'Serviço',
    'client_name': 'Cliente',
    'scheduled_at': 'Data e hora',
    'status': 'Status',
    'name': 'Nome',
    'phone': 'Telefone',
    'address': 'Endereço',
    'notes': 'Observações',
    'description': 'Descrição dos serviços',
    'total_cents': 'Valor do orçamento',
    'labor_only': 'Somente mão de obra',
  }[f] ?? f;

  String fieldValue(String field, dynamic value) {
    if (value == null || value.toString().isEmpty) return '-';

    if (field == 'total_cents') return formatBrl(value);

    if (field == 'labor_only') {
      return value == true ? 'Sim' : 'Não';
    }

    if (field == 'scheduled_at') {
      final date = DateTime.tryParse(value.toString());
      if (date != null) {
        return '${date.day.toString().padLeft(2, '0')}/'
            '${date.month.toString().padLeft(2, '0')}/'
            '${date.year} ${date.hour.toString().padLeft(2, '0')}:'
            '${date.minute.toString().padLeft(2, '0')}';
      }
    }

    return value.toString();
  }

  Future<void> showDetails(Map<String, dynamic> row) async {
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Row(
          children: [
            const Icon(Icons.description, color: orange),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                widget.title == 'Orçamentos'
                    ? 'Detalhes do orçamento'
                    : 'Detalhes',
              ),
            ),
          ],
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final field in widget.fields)
                if (row[field] != null) ...[
                  Text(
                    fieldLabel(field),
                    style: const TextStyle(
                      color: Colors.black54,
                      fontSize: 12,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    fieldValue(field, row[field]),
                    style: TextStyle(
                      fontSize: field == 'total_cents' ? 20 : 15,
                      fontWeight: field == 'total_cents'
                          ? FontWeight.bold
                          : FontWeight.w500,
                      color: field == 'total_cents' ? navy : Colors.black87,
                    ),
                  ),
                  const SizedBox(height: 14),
                ],
              if (row['created_at'] != null) ...[
                const Divider(),
                const Text(
                  'Criado em',
                  style: TextStyle(color: Colors.black54, fontSize: 12),
                ),
                Text(
                  DateTime.tryParse(row['created_at'].toString())
                          ?.toLocal()
                          .toString()
                          .substring(0, 16) ??
                      row['created_at'].toString(),
                ),
              ],
            ],
          ),
        ),
        actions: [
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: navy),
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Fechar'),
          ),
        ],
      ),
    );
  }

  Future<void> add() async {
    final ctrls = {
      for (final f in widget.fields)
        if (f != 'labor_only') f: TextEditingController(),
    };

    bool laborOnly = false;

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, refresh) => AlertDialog(
          title: Text('Novo registro · ${widget.title}'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final f in widget.fields.where((f) => f != 'labor_only'))
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: TextField(
                      controller: ctrls[f],
                      keyboardType: f == 'total_cents'
                          ? const TextInputType.numberWithOptions(decimal: true)
                          : TextInputType.text,
                      maxLines: f == 'description' || f == 'notes' ? 4 : 1,
                      decoration: InputDecoration(
                        labelText: f == 'total_cents'
                            ? 'Valor do orçamento (R$)'
                            : fieldLabel(f),
                        hintText: f == 'total_cents'
                            ? 'Ex.: 1.500,00'
                            : null,
                        prefixIcon: f == 'total_cents'
                            ? const Icon(Icons.attach_money)
                            : null,
                        border: const OutlineInputBorder(),
                      ),
                    ),
                  ),
                if (widget.fields.contains('labor_only'))
                  CheckboxListTile(
                    value: laborOnly,
                    onChanged: (v) => refresh(() {
                      laborOnly = v ?? false;
                    }),
                    title: const Text('Somente mão de obra'),
                    contentPadding: EdgeInsets.zero,
                  ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: navy),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Salvar'),
            ),
          ],
        ),
      ),
    );

    if (ok != true) {
      for (final controller in ctrls.values) {
        controller.dispose();
      }
      return;
    }

    try {
      final payload = <String, dynamic>{};

      for (final f in widget.fields) {
        if (f == 'labor_only') {
          payload[f] = laborOnly;
          continue;
        }

        final value = ctrls[f]!.text.trim();

        if (value.isEmpty) continue;

        if (f == 'total_cents') {
          final cents = parseBrlToCents(value);

          if (cents == null) {
            throw Exception('Digite um valor válido em reais. Ex.: 1.500,00');
          }

          payload[f] = cents;
        } else if (f == 'scheduled_at') {
          payload[f] = DateTime.tryParse(value)?.toIso8601String() ??
              DateTime.now().toIso8601String();
        } else {
          payload[f] = value;
        }
      }

      if (widget.table == 'ck_quotes' &&
          (payload['total_cents'] == null ||
              payload['client_name'] == null ||
              payload['description'] == null)) {
        throw Exception('Preencha cliente, descrição e valor do orçamento.');
      }

      await db.from(widget.table).insert(payload);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Registro salvo com sucesso!')),
        );
      }

      await fetch();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Não foi possível salvar: ${e.toString().replaceFirst('Exception: ', '')}',
            ),
          ),
        );
      }
    } finally {
      for (final controller in ctrls.values) {
        controller.dispose();
      }
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: loading
        ? const Center(child: CircularProgressIndicator())
        : error != null
            ? Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.error_outline, color: Colors.red, size: 40),
                    const SizedBox(height: 8),
                    Padding(
                      padding: const Edge
