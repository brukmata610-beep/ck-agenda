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
    home: Scaffold(body: Center(child: Padding(
      padding: EdgeInsets.all(24),
      child: Text('CK AGENDA\\n\\nConfigure SUPABASE_URL e SUPABASE_ANON_KEY para iniciar.',
        textAlign: TextAlign.center, style: TextStyle(fontSize: 18)),
    ))),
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
      appBarTheme: const AppBarTheme(backgroundColor: navy, foregroundColor: Colors.white),
    ),
    home: const AuthGate(),
  );
}

final db = Supabase.instance.client;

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
    setState(() { busy = true; error = null; });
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
      setState(() => error = 'Não foi possível entrar. Confira usuário e senha. (${e.message})');
    } catch (e) {
      setState(() => error = e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Center(child: SingleChildScrollView(padding: const EdgeInsets.all(24),
      child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 420),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Container(height: 88, decoration: BoxDecoration(color: navy, borderRadius: BorderRadius.circular(20)),
            child: const Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              Icon(Icons.calendar_month, color: orange, size: 40), SizedBox(width: 12),
              Text('CK AGENDA', style: TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.bold)),
            ])),
          const SizedBox(height: 28),
          const Text('Acesso dos proprietários', style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
          const SizedBox(height: 16),
          TextField(controller: username, decoration: const InputDecoration(labelText: 'Usuário', border: OutlineInputBorder(), prefixIcon: Icon(Icons.person))),
          const SizedBox(height: 12),
          TextField(controller: password, obscureText: true, onSubmitted: (_) => signIn(),
            decoration: const InputDecoration(labelText: 'Senha', border: OutlineInputBorder(), prefixIcon: Icon(Icons.lock))),
          if (error != null) Padding(padding: const EdgeInsets.only(top: 12), child: Text(error!, style: const TextStyle(color: Colors.red))),
          const SizedBox(height: 16),
          FilledButton(onPressed: busy ? null : signIn,
            style: FilledButton.styleFrom(backgroundColor: navy, padding: const EdgeInsets.all(16)),
            child: Text(busy ? 'Entrando...' : 'Entrar')),
          const SizedBox(height: 12),
          const Text('Acesso exclusivo dos administradores da CK.', textAlign: TextAlign.center,
            style: TextStyle(color: Colors.black54, fontSize: 12)),
        ]),
      ),
    )),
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
    final data = await db.from('ck_profiles').select('full_name').eq('id', db.auth.currentUser!.id).maybeSingle();
    if (mounted && data != null) setState(() => owner = data['full_name'] as String);
  }
  @override
  Widget build(BuildContext context) {
    final pages = [
      Dashboard(owner: owner),
      const RecordsPage(table: 'ck_services', title: 'Agenda', fields: ['title','client_name','scheduled_at','status']),
      const RecordsPage(table: 'ck_clients', title: 'Clientes', fields: ['name','phone','address','notes']),
      const FinancePage(),
      const RecordsPage(table: 'ck_quotes', title: 'Orçamentos', fields: ['client_name','description','total_cents','labor_only']),
    ];
    return Scaffold(
      appBar: AppBar(title: const Text('CK AGENDA'), actions: [
        IconButton(onPressed: () async { await db.auth.signOut(); }, icon: const Icon(Icons.logout), tooltip: 'Sair'),
      ]),
      body: pages[tab],
      bottomNavigationBar: NavigationBar(selectedIndex: tab, onDestinationSelected: (v) => setState(() => tab = v),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.dashboard_outlined), label: 'Início'),
          NavigationDestination(icon: Icon(Icons.calendar_month), label: 'Agenda'),
          NavigationDestination(icon: Icon(Icons.people), label: 'Clientes'),
          NavigationDestination(icon: Icon(Icons.account_balance_wallet), label: 'Financeiro'),
          NavigationDestination(icon: Icon(Icons.picture_as_pdf), label: 'Orçamentos'),
        ]),
    );
  }
}

class Dashboard extends StatelessWidget {
  final String owner;
  const Dashboard({super.key, required this.owner});
  @override
  Widget build(BuildContext context) => ListView(padding: const EdgeInsets.all(16), children: [
    Text('Olá, $owner!', style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
    const Text('Dados compartilhados da CK Prestadora de Serviço.'),
    const SizedBox(height: 16),
    const Card(child: ListTile(leading: Icon(Icons.sync, color: orange), title: Text('Banco de dados online'), subtitle: Text('Os registros ficam disponíveis aos dois administradores.'))),
    const Card(child: ListTile(leading: Icon(Icons.shield, color: orange), title: Text('Acesso protegido'), subtitle: Text('Somente usuários autenticados podem consultar e alterar os dados.'))),
  ]);
}

class RecordsPage extends StatefulWidget {
  final String table, title;
  final List<String> fields;
  const RecordsPage({super.key, required this.table, required this.title, required this.fields});
  @override
  State<RecordsPage> createState() => _RecordsPageState();
}
class _RecordsPageState extends State<RecordsPage> {
  List<Map<String,dynamic>> rows = [];
  bool loading = true;
  String? error;
  @override
  void initState() { super.initState(); fetch(); }
  Future<void> fetch() async {
    setState(() { loading = true; error = null; });
    try {
      final data = await db.from(widget.table).select().order('created_at', ascending: false);
      rows = List<Map<String,dynamic>>.from(data);
    } catch (e) { error = 'Erro ao carregar: $e'; }
    if (mounted) setState(() => loading = false);
  }
  Future<void> add() async {
    final ctrls = {for (final f in widget.fields) f: TextEditingController()};
    bool laborOnly = false;
    final ok = await showDialog<bool>(context: context, builder: (ctx) => StatefulBuilder(builder: (ctx, refresh) => AlertDialog(
      title: Text('Novo registro · ${widget.title}'),
      content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
        for (final f in widget.fields.where((f) => f != 'labor_only'))
          Padding(padding: const EdgeInsets.only(bottom: 8), child: TextField(controller: ctrls[f],
            keyboardType: f == 'total_cents' ? TextInputType.number : TextInputType.text,
            decoration: InputDecoration(labelText: fieldLabel(f), border: const OutlineInputBorder()))),
        if (widget.fields.contains('labor_only'))
          CheckboxListTile(value: laborOnly, onChanged: (v) => refresh(() => laborOnly = v ?? false), title: const Text('Somente mão de obra')),
      ])),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Salvar')),
      ],
    )));
    if (ok != true) return;
    try {
      final payload = <String,dynamic>{};
      for (final f in widget.fields) {
        if (f == 'labor_only') { payload[f] = laborOnly; continue; }
        final value = ctrls[f]!.text.trim();
        if (value.isEmpty) continue;
        if (f == 'total_cents') { payload[f] = int.tryParse(value) ?? 0; }
        else if (f == 'scheduled_at') { payload[f] = DateTime.tryParse(value)?.toIso8601String() ?? DateTime.now().toIso8601String(); }
        else { payload[f] = value; }
      }
      await db.from(widget.table).insert(payload);
      await fetch();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Não foi possível salvar: $e')));
    }
  }
  String fieldLabel(String f) => {
    'title':'Serviço','client_name':'Cliente','scheduled_at':'Data e hora (AAAA-MM-DDTHH:MM:SS)',
    'status':'Status','name':'Nome','phone':'Telefone','address':'Endereço','notes':'Observações',
    'description':'Descrição dos serviços','total_cents':'Valor em centavos'
  }[f] ?? f;
  @override
  Widget build(BuildContext context) => Scaffold(
    body: loading ? const Center(child: CircularProgressIndicator()) : error != null
      ? Center(child: Text(error!))
      : RefreshIndicator(onRefresh: fetch, child: ListView(padding: const EdgeInsets.all(12), children: [
        Row(children: [Expanded(child: Text(widget.title, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold))), IconButton(onPressed: add, icon: const Icon(Icons.add_circle, color: orange, size: 30))]),
        if (rows.isEmpty) const Padding(padding: EdgeInsets.all(24), child: Text('Nenhum registro cadastrado ainda. Toque em + para adicionar.')),
        ...rows.map((r) => Card(child: ListTile(
          leading: Icon(widget.table == 'ck_clients' ? Icons.person : widget.table == 'ck_quotes' ? Icons.picture_as_pdf : Icons.event, color: orange),
          title: Text((r['title'] ?? r['name'] ?? r['client_name'] ?? r['description'] ?? 'Registro').toString()),
          subtitle: Text(widget.fields.map((f) => '${fieldLabel(f)}: ${r[f] ?? '-'}').join('\\n')),
        ))),
      ])),
    floatingActionButton: FloatingActionButton(backgroundColor: orange, foregroundColor: Colors.white, onPressed: add, child: const Icon(Icons.add)),
  );
}

class FinancePage extends StatefulWidget {
  const FinancePage({super.key});
  @override
  State<FinancePage> createState() => _FinancePageState();
}
class _FinancePageState extends State<FinancePage> {
  List<Map<String,dynamic>> payments = [];
  @override
  void initState() { super.initState(); load(); }
  Future<void> load() async {
    try { final d = await db.from('ck_payments').select().order('created_at', ascending: false); setState(() => payments = List<Map<String,dynamic>>.from(d)); } catch (_) {}
  }
  @override
  Widget build(BuildContext context) {
    final total = payments.fold<int>(0, (sum, p) => sum + ((p['amount_cents'] ?? 0) as int));
    return ListView(padding: const EdgeInsets.all(16), children: [
      const Text('Financeiro', style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
      Card(child: ListTile(title: const Text('Total registrado'), titleTextStyle: const TextStyle(color: Colors.black54), subtitle: Text('R\$ ${(total/100).toStringAsFixed(2).replaceAll('.', ',')}'), subtitleTextStyle: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: navy))),
      const Text('Lançamentos', style: TextStyle(fontWeight: FontWeight.bold)),
      ...payments.map((p) => Card(child: ListTile(title: Text(p['description'] ?? 'Pagamento'), subtitle: Text(p['paid_at'] ?? ''), trailing: Text('R\$ ${((p['amount_cents'] ?? 0)/100).toStringAsFixed(2)}')))),
      if (payments.isEmpty) const Text('Nenhum pagamento cadastrado.'),
    ]);
  }
}
