import 'package:flutter/material.dart';

import 'agenda_screen.dart';
import 'clients_screen.dart';
import 'core.dart';
import 'dashboard_screen.dart';
import 'finance_screen.dart';
import 'quotes_screen.dart';

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _index = 0;

  Future<void> _logout() async {
    final ok = await confirmDialog(
      context,
      title: 'Sair da conta',
      message: 'Deseja realmente sair do CK Agenda?',
      confirmLabel: 'Sair',
    );
    if (ok) await db.auth.signOut();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 12,
        title: Row(
          children: [
            Image.asset(
              'assets/logo.png',
              height: 34,
              errorBuilder: (_, __, ___) =>
                  const Icon(Icons.build_circle, color: orange, size: 32),
            ),
            const SizedBox(width: 10),
            const Text(
              'CK Agenda',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Sair',
            icon: const Icon(Icons.logout),
            onPressed: _logout,
          ),
        ],
      ),
      body: IndexedStack(
        index: _index,
        children: [
          DashboardScreen(onGoTo: (i) => setState(() => _index = i)),
          const AgendaScreen(),
          const ClientsScreen(),
          const FinanceScreen(),
          const QuotesScreen(),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        backgroundColor: Colors.white,
        indicatorColor: orange.withAlpha(70),
        onDestinationSelected: (i) => setState(() => _index = i),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.dashboard_outlined),
            selectedIcon: Icon(Icons.dashboard),
            label: 'Início',
          ),
          NavigationDestination(
            icon: Icon(Icons.calendar_month_outlined),
            selectedIcon: Icon(Icons.calendar_month),
            label: 'Agenda',
          ),
          NavigationDestination(
            icon: Icon(Icons.people_outline),
            selectedIcon: Icon(Icons.people),
            label: 'Clientes',
          ),
          NavigationDestination(
            icon: Icon(Icons.account_balance_wallet_outlined),
            selectedIcon: Icon(Icons.account_balance_wallet),
            label: 'Financeiro',
          ),
          NavigationDestination(
            icon: Icon(Icons.request_quote_outlined),
            selectedIcon: Icon(Icons.request_quote),
            label: 'Orçamentos',
          ),
        ],
      ),
    );
  }
}
